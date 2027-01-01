// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'cosmetic_frame.dart';
import 'room_games_panel.dart';
import 'gift_shop_page.dart';

const _violet = Color(0xFF9B6BFF);
const _deep = Color(0xFF100A19);

class VoiceRoomPage extends StatefulWidget {
  const VoiceRoomPage({super.key, required this.roomId, required this.roomName});
  final String roomId;
  final String roomName;
  @override
  State<VoiceRoomPage> createState() => _VoiceRoomPageState();
}

class _VoiceRoomPageState extends State<VoiceRoomPage> {
  final db = Supabase.instance.client;
  Room? liveRoom;
  EventsListener<RoomEvent>? listener;
  Timer? refreshTimer;
  bool connecting = true, connected = false, microphoneMuted = true;
  bool _syncingSeatMicrophone = false;
  int? _autoMicSeatNumber;
  bool speakerEnabled = true, leaving = false, following = false, busy = false, seatManageMode = false;
  String? errorMessage;
  Map<String, dynamic> roomData = {};
  List<Map<String, dynamic>> members = [];
  int followerCount = 0;
  List<Map<String, dynamic>> followers = [];
  List<Map<String, dynamic>> ranking = [];
  final Set<String> _knownMemberIds = {};
  bool _initialMemberSnapshotLoaded = false;
  Map<String, String>? _entryAnnouncement;
  Timer? _entryAnnouncementTimer;
  final TextEditingController _chatController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();
  final FocusNode _chatFocusNode = FocusNode();
  RealtimeChannel? _chatChannel;
  List<Map<String, dynamic>> _chatMessages = [];
  bool _chatLoading = true;
  bool _chatSending = false;
  int _chatLoadVersion = 0;
  String? _selectedAudioName;

  String get myId => db.auth.currentUser!.id;
  bool get isOwner => roomData['owner_id'] == myId;
  bool get isModerator => members.any((m) => m['user_id'] == myId && m['role'] == 'moderator');
  int get chairCount => (roomData['chair_count'] as num?)?.toInt() ?? 8;
  List<int> get lockedSeats => (roomData['locked_seats'] as List? ?? []).map((e) => (e as num).toInt()).toList();

  @override
  void initState() {
    super.initState();
    unawaited(_loadRoomMessages());
    _chatChannel = db.channel('voice-room-inline-chat-${widget.roomId}')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'messages',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'room_id',
          value: widget.roomId,
        ),
        callback: (_) {
          unawaited(_loadRoomMessages());
        },
      )
      .subscribe();
    connect();
    refreshSnapshot();
    refreshTimer = Timer.periodic(const Duration(seconds: 8), (_) => refreshSnapshot());
  }

  Future<void> connect() async {
    Room? pending;
    try {
      final response = await db.functions.invoke('livekit-token', body: {'room_id': widget.roomId});
      final data = Map<String, dynamic>.from(response.data as Map);
      final url = data['server_url']?.toString() ?? '';
      final token = data['participant_token']?.toString() ?? '';
      if (url.isEmpty || token.isEmpty) throw Exception('O servidor não retornou os dados da conexão de voz.');
      final active = Room(roomOptions: RoomOptions(adaptiveStream: true, dynacast: true));
      liveRoom = active; pending = active;
      active.addListener(onRoomChanged);
      listener = active.createListener()
        ..on<ParticipantConnectedEvent>((_) { onRoomChanged(); refreshSnapshot(); })
        ..on<ParticipantDisconnectedEvent>((_) => onRoomChanged())
        ..on<RoomDisconnectedEvent>((_) { if (mounted) setState(() => connected = false); });
      await active.connect(url, token);
      await active.localParticipant!.setMicrophoneEnabled(false);
      await AudioManager.instance.setSpeakerOutputPreferred(true);
      if (mounted) setState(() { connecting = false; connected = true; microphoneMuted = true; errorMessage = null; });
    } catch (e) {
      listener?.dispose(); listener = null; pending?.removeListener(onRoomChanged);
      try { await pending?.disconnect(); } catch (_) {}
      if (identical(liveRoom, pending)) liveRoom = null;
      if (mounted) setState(() { connecting = false; connected = false; errorMessage = e.toString(); });
    }
  }

  void onRoomChanged() { if (mounted) setState(() {}); }

  Future<void> refreshSnapshot() async {
    try {
      final room = await db.from('rooms').select('id,owner_id,name,description,cover_url,is_live,is_locked,chair_count,locked_seats')
          .eq('id', widget.roomId).single();
      final rows = await db.from('room_members')
          .select('user_id,role,seat_number,mic_muted,is_silenced,profiles!room_members_user_id_fkey(id,display_name,username,avatar_url,public_id,role,user_equipped_cosmetics!user_equipped_cosmetics_user_id_fkey(slot,is_active,cosmetic_id,cosmetic_catalog!user_equipped_cosmetics_cosmetic_id_fkey(asset_url,animation_key)))')
          .eq('room_id', widget.roomId).isFilter('left_at', null).order('joined_at');
      final followerRows = await db.from('room_followers').select('user_id').eq('room_id', widget.roomId);
      final mine = await db.from('room_followers').select('user_id').eq('room_id', widget.roomId).eq('user_id', myId).maybeSingle();
      if (!mounted) return;
      Map<String, String>? newAnnouncement;
      final currentIds = <String>{};
      for (final member in rows) {
        final userId = member['user_id']?.toString() ?? '';
        if (userId.isEmpty) continue;
        currentIds.add(userId);
        if (_initialMemberSnapshotLoaded && !_knownMemberIds.contains(userId)) {
          final profile = Map<String, dynamic>.from(member['profiles'] as Map? ?? {});
          final equipped = profile['user_equipped_cosmetics'];
          if (equipped is List) {
            for (final raw in equipped) {
              if (raw is! Map || raw['is_active'] != true || raw['slot'] != 'entry_effect') continue;
              final catalog = Map<String, dynamic>.from(raw['cosmetic_catalog'] as Map? ?? {});
              final assetUrl = catalog['asset_url']?.toString() ?? '';
              if (assetUrl.isNotEmpty) {
                newAnnouncement = {
                  'asset_url': assetUrl,
                  'display_name': (profile['display_name'] ?? profile['username'] ?? 'Novo participante').toString(),
                };
                break;
              }
            }
          }
        }
      }
      if (_initialMemberSnapshotLoaded && newAnnouncement != null) {
        _entryAnnouncementTimer?.cancel();
        setState(() => _entryAnnouncement = newAnnouncement);
        _entryAnnouncementTimer = Timer(const Duration(milliseconds: 4200), () {
          if (mounted) setState(() => _entryAnnouncement = null);
        });
      }
      if (_initialMemberSnapshotLoaded) {
        _knownMemberIds.removeWhere((id) => !currentIds.contains(id));
      }
      _knownMemberIds.addAll(currentIds);
      _initialMemberSnapshotLoaded = true;
      setState(() {
        roomData = Map<String, dynamic>.from(room);
        members = List<Map<String, dynamic>>.from(rows);
        followerCount = followerRows.length;
        following = mine != null;
      });
      Map<String, dynamic>? mySeatMember;
      for (final member in members) {
        if (member['user_id'] == myId) {
          mySeatMember = member;
          break;
        }
      }
      await _syncMicrophoneForSeat(mySeatMember);
    } catch (e) {
      if (mounted && roomData.isEmpty) setState(() => errorMessage = 'Não foi possível carregar os dados da sala: $e');
    }
  }

  Future<void> _syncMicrophoneForSeat(Map<String, dynamic>? member) async {
    if (!connected || liveRoom?.localParticipant == null ||
        _syncingSeatMicrophone) return;

    final seat = (member?['seat_number'] as num?)?.toInt();
    if (seat == null) {
      _autoMicSeatNumber = null;
      return;
    }

    _syncingSeatMicrophone = true;
    try {
      if (member?['is_silenced'] == true) {
        _autoMicSeatNumber = seat;
        await liveRoom!.localParticipant!.setMicrophoneEnabled(false);
        if (mounted) setState(() => microphoneMuted = true);
        return;
      }

      if (_autoMicSeatNumber != seat) {
        _autoMicSeatNumber = seat;
        await liveRoom!.localParticipant!.setMicrophoneEnabled(true);
        if (mounted) setState(() => microphoneMuted = false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível ativar o microfone: $e')),
        );
      }
    } finally {
      _syncingSeatMicrophone = false;
    }
  }

  Future<void> toggleMicrophone() async {
    final active = liveRoom;
    if (active == null || !connected) return;
    try {
      final enable = microphoneMuted;
      if (enable && members.any((m) => m['user_id'] == myId && m['is_silenced'] == true)) {
        throw Exception('Seu microfone está bloqueado pela moderação.');
      }
      await active.localParticipant!.setMicrophoneEnabled(enable);
      if (mounted) setState(() => microphoneMuted = !enable);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível alterar o microfone: $e')));
    }
  }

  Future<void> toggleSpeaker() async {
    final enable = !speakerEnabled;
    try {
      await AudioManager.instance.setSpeakerOutputPreferred(enable);
      if (mounted) setState(() => speakerEnabled = enable);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível alterar o áudio: $e')));
    }
  }

  Future<void> toggleFollow() async {
    try {
      setState(() => busy = true);
      await db.rpc(following ? 'unfollow_room' : 'follow_room', params: {'p_room_id': widget.roomId});
      await refreshSnapshot();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível atualizar o acompanhamento: $e')));
    } finally { if (mounted) setState(() => busy = false); }
  }

  Map<String, dynamic>? _memberAtSeat(int number) {
    for (final member in members) { if (member['seat_number'] == number) return member; }
    return null;
  }

  Future<void> selectSeat(int number) async {
    final occupant = _memberAtSeat(number);
    try {
      if (lockedSeats.contains(number)) {
        if (isOwner || isModerator) {
          await db.rpc('manage_room_seat', params: {'p_room_id': widget.roomId, 'p_seat_number': number, 'p_locked': false});
        } else {
          throw Exception('Esta cadeira está bloqueada.');
        }
      } else if (occupant == null) {
        await db.rpc('take_room_seat', params: {'p_room_id': widget.roomId, 'p_seat_number': number});
      } else if (occupant['user_id'] == myId) {
        _autoMicSeatNumber = null;
        await db.rpc('leave_room_seat', params: {'p_room_id': widget.roomId});
      } else {
        await showMemberActions(occupant);
      }
      await refreshSnapshot();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> toggleSeatLock(int number) async {
    try {
      await db.rpc('manage_room_seat', params: {'p_room_id': widget.roomId, 'p_seat_number': number, 'p_locked': !lockedSeats.contains(number)});
      await refreshSnapshot();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> showMemberActions(Map<String, dynamic> member) async {
    final profile = Map<String, dynamic>.from(member['profiles'] as Map? ?? {});
    final id = member['user_id'].toString();
    final role = member['role']?.toString() ?? 'member';
    final silenced = member['is_silenced'] == true;
    await showModalBottomSheet(context: context, backgroundColor: const Color(0xFF1A1227), builder: (ctx) => SafeArea(child: Wrap(children: [
      ListTile(title: Text(profile['display_name']?.toString() ?? profile['username']?.toString() ?? 'Participante'), subtitle: Text('Função: $role')),
      if (isOwner && role == 'member') ListTile(leading: const Icon(Icons.shield_outlined), title: const Text('Definir permissões — promover moderador'), onTap: () async { Navigator.pop(ctx); await moderate(id, 'promote_admin'); }),
      if (isOwner && role == 'moderator') ListTile(leading: const Icon(Icons.shield), title: const Text('Definir permissões — retirar moderador'), onTap: () async { Navigator.pop(ctx); await moderate(id, 'demote_admin'); }),
      if (role != 'host' && (isOwner || (isModerator && role != 'moderator'))) ...[
        ListTile(leading: Icon(silenced ? Icons.volume_up : Icons.volume_off), title: Text(silenced ? 'Mudo — liberar microfone' : 'Mudo — silenciar'), onTap: () async { Navigator.pop(ctx); await moderate(id, silenced ? 'unsilence' : 'silence'); }),
        ListTile(leading: const Icon(Icons.person_remove), title: const Text('Remover assento — remover da sala'), onTap: () async { Navigator.pop(ctx); await moderate(id, 'remove'); }),
      ],
      const Divider(),
      const ListTile(enabled: false, leading: Icon(Icons.chat_bubble_outline), title: Text('Banir mensagem da sala'), subtitle: Text('Em breve — recurso ainda sem suporte confirmado no backend')),
      const ListTile(enabled: false, leading: Icon(Icons.block), title: Text('Colocar sala na lista negra'), subtitle: Text('Em breve — recurso ainda sem suporte confirmado no backend')),
    ])));
  }

  Future<void> moderate(String id, String action) async {
    try { await db.rpc('manage_room_member', params: {'p_room_id': widget.roomId, 'p_target_user_id': id, 'p_action': action}); await refreshSnapshot(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha na moderação: $e'))); }
  }

  Future<void> showFollowers() async {
    try {
      final rows = await db.from('room_followers').select('created_at,profiles!room_followers_user_id_fkey(id,display_name,username,avatar_url)')
          .eq('room_id', widget.roomId).order('created_at', ascending: false).limit(100);
      followers = List<Map<String, dynamic>>.from(rows);
      if (!mounted) return;
      await showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: const Color(0xFF171020),
        builder: (ctx) => SafeArea(child: SizedBox(height: MediaQuery.of(ctx).size.height * .68, child: Column(children: [
          Padding(padding: const EdgeInsets.all(18), child: Row(children: [const Expanded(child: Text('Pessoas que seguem a sala', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),), Text('${followers.length}') ])),
          const Divider(height: 1),
          Expanded(child: followers.isEmpty ? const Center(child: Text('Ainda não há seguidores.')) : ListView.builder(itemCount: followers.length, itemBuilder: (_, i) {
            final p = Map<String, dynamic>.from(followers[i]['profiles'] as Map? ?? {});
            return ListTile(leading: _avatar(p, 22), title: Text(p['display_name']?.toString() ?? p['username']?.toString() ?? 'Pessoa'), subtitle: Text('@${p['username'] ?? ''}'));
          })),
        ]))));
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível carregar seguidores: $e'))); }
  }

  Future<void> showRanking() async {
    try {
      final rows = await db.from('room_contributions')
          .select('user_id,contributed_coins,profiles!room_contributions_user_id_fkey(display_name,username,avatar_url)')
          .eq('room_id', widget.roomId).order('contributed_coins', ascending: false).limit(20);
      ranking = List<Map<String, dynamic>>.from(rows);
      if (!mounted) return;
      await showModalBottomSheet(context: context, backgroundColor: const Color(0xFF171020), builder: (ctx) => SafeArea(child: SizedBox(height: 420, child: Column(children: [
        const Padding(padding: EdgeInsets.all(18), child: Text('Ranking de apoiadores', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        Expanded(child: ranking.isEmpty ? const Center(child: Text('Ainda não há contribuições.')) : ListView.builder(itemCount: ranking.length, itemBuilder: (_, i) {
          final row = ranking[i]; final p = Map<String, dynamic>.from(row['profiles'] as Map? ?? {});
          return ListTile(leading: CircleAvatar(backgroundColor: _violet.withOpacity(.18), child: Text('${i + 1}')), title: Text(p['display_name']?.toString() ?? p['username']?.toString() ?? 'Pessoa'), trailing: Text('${row['contributed_coins']} 💎'));
        })),
      ]))));
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível carregar o ranking: $e'))); }
  }

  Future<void> showRoomSettings() async {
    final controller = TextEditingController(text: chairCount.toString());
    final selected = await showDialog<int>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Configurações da sala'),
      content: TextField(controller: controller, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantidade de cadeiras (2 a 30)')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')), FilledButton(onPressed: () { final n = int.tryParse(controller.text); if (n != null && n >= 2 && n <= 30) Navigator.pop(ctx, n); }, child: const Text('Salvar'))],
    ));
    controller.dispose();
    if (selected == null) return;
    try {
      await db.rpc('set_room_chair_count', params: {'p_room_id': widget.roomId, 'p_count': selected});
      await refreshSnapshot();
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível salvar: $e'))); }
  }

  Future<void> showRoomFunctions() async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1227),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: [
              _functionItem(Icons.people_outline, 'Seguidores', () {
                Navigator.pop(ctx);
                showFollowers();
              }),
              _functionItem(Icons.emoji_events_outlined, 'Ranking', () {
                Navigator.pop(ctx);
                showRanking();
              }),
              _functionItem(Icons.sports_esports_outlined, 'Jogos', () {
                Navigator.pop(ctx);
                showRoomGames();
              }),
              _functionItem(Icons.volume_up, 'Áudio', () {
                Navigator.pop(ctx);
                toggleSpeaker();
              }),
              if (isOwner || isModerator)
                _functionItem(Icons.lock_outline, 'Cadeiras', () {
                  Navigator.pop(ctx);
                  setState(() => seatManageMode = !seatManageMode);
                }),
              if (isOwner)
                _functionItem(Icons.settings, 'Configurações', () {
                  Navigator.pop(ctx);
                  showRoomSettings();
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _functionItem(IconData icon, String label, VoidCallback action) {
    return InkWell(
      onTap: action,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF2A2036),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 24),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Future<void> _loadRoomMessages() async {
    final version = ++_chatLoadVersion;
    try {
      final rows = await db
          .from('messages')
          .select(
            'id,sender_id,type,content,created_at,'
            'profiles!messages_sender_id_fkey(display_name,username,avatar_url)',
          )
          .eq('room_id', widget.roomId)
          .order('created_at', ascending: false)
          .limit(40);
      if (!mounted || version != _chatLoadVersion) return;
      setState(() {
        _chatMessages = List<Map<String, dynamic>>.from(rows).reversed.toList();
        _chatLoading = false;
      });
      _scrollChatToLatest();
    } catch (e) {
      if (!mounted || version != _chatLoadVersion) return;
      setState(() => _chatLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível carregar o chat: $e')),
      );
    }
  }

  void _scrollChatToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_chatScrollController.hasClients) return;
      _chatScrollController.jumpTo(
        _chatScrollController.position.maxScrollExtent,
      );
    });
  }

  Future<void> _sendRoomMessage() async {
    final content = _chatController.text.trim();
    if (content.isEmpty || _chatSending) return;
    setState(() => _chatSending = true);
    try {
      await db.from('messages').insert({
        'sender_id': myId,
        'room_id': widget.roomId,
        'type': 'text',
        'content': content,
      });
      if (!mounted) return;
      _chatController.clear();
      await _loadRoomMessages();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível enviar a mensagem: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _chatSending = false);
    }
  }

  Widget _buildRoomChatBar() {
    return Container(
      height: 174,
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xFF171020),
        border: Border(top: BorderSide(color: Color(0x332F2140))),
      ),
      child: Column(
        children: [
          Expanded(
            child: _chatLoading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : _chatMessages.isEmpty
                    ? const Center(
                        child: Text(
                          'As mensagens da sala aparecerão aqui.',
                          style: TextStyle(color: Colors.white60, fontSize: 11),
                        ),
                      )
                    : ListView.builder(
                        controller: _chatScrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        itemCount: _chatMessages.length,
                        itemBuilder: (context, index) {
                          final message = _chatMessages[index];
                          final profile = Map<String, dynamic>.from(
                            message['profiles'] as Map? ?? {},
                          );
                          final own = message['sender_id'] == myId;
                          final name = (
                            profile['display_name'] ??
                            profile['username'] ??
                            'Participante'
                          ).toString();
                          final content = message['content']?.toString() ?? '';
                          final system = message['type'] == 'system';
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  if (system)
                                    const TextSpan(
                                      text: 'Sistema: ',
                                      style: TextStyle(
                                        color: Color(0xFFD7B7FF),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    )
                                  else
                                    TextSpan(
                                      text: own ? 'Você: ' : '$name: ',
                                      style: TextStyle(
                                        color: own ? const Color(0xFFD7B7FF) : Colors.white70,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  TextSpan(
                                    text: content,
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        },
                      ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 5, 8, 7),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0x332F2140))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _chatController,
                    focusNode: _chatFocusNode,
                    minLines: 1,
                    maxLines: 1,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendRoomMessage(),
                    decoration: InputDecoration(
                      hintText: 'Escreva uma mensagem...',
                      hintStyle: const TextStyle(color: Colors.white54, fontSize: 12),
                      filled: true,
                      fillColor: const Color(0xFF21172E),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Enviar mensagem',
                  onPressed: _chatSending ? null : _sendRoomMessage,
                  constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                  padding: EdgeInsets.zero,
                  icon: _chatSending
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded, color: Color(0xFFD7B7FF), size: 21),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> showRoomGames() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _deep,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .92,
        minChildSize: .55,
        maxChildSize: .96,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: RoomGamesPanel(roomId: widget.roomId),
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _openExternalMusic(String url, String service) async {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );

    if (!mounted) return opened;

    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível abrir $service no navegador externo.')),
      );
    }

    return opened;
  }

  Future<void> _pickLocalAudio() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );

      if (!mounted || result == null || result.files.isEmpty) return;

      setState(() {
        _selectedAudioName = result.files.single.name;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'A seleção NÃO reproduz nem transmite o áudio na sala.',
          ),
          duration: Duration(seconds: 5),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível selecionar o arquivo: $e')),
      );
    }
  }

  Future<void> _openSpotifyLogin() async {
    final opened = await _openExternalMusic(
      'https://accounts.spotify.com/login',
      'Spotify',
    );

    if (!mounted || !opened) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'O login do Spotify foi aberto no navegador externo. '
          'O aplicativo NÃO confirma a conexão com sua conta.',
        ),
        duration: Duration(seconds: 5),
      ),
    );
  }

  Future<void> openMusicPanel() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A1227),
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Row(
                children: [
                  Icon(Icons.music_note, color: Color(0xFFD7B7FF)),
                  SizedBox(width: 8),
                  Text(
                    'Música da sala',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'A reprodução e o compartilhamento de áudio ainda não estão integrados.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: const Text('Arquivos do dispositivo'),
                subtitle: Text(
                  _selectedAudioName ??
                      'Escolha um arquivo de áudio do seu dispositivo',
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickLocalAudio();
                },
              ),
              ListTile(
                leading: const Icon(Icons.music_video),
                title: const Text('YouTube Music'),
                subtitle: const Text('Abrir dentro do Nativa6'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const YouTubeMusicPage(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.open_in_browser),
                title: const Text('Spotify'),
                subtitle: const Text('Login no navegador externo'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _openSpotifyLogin();
                },
              ),
              const SizedBox(height: 8),
              const Text(
                'Selecionar um arquivo ou abrir um serviço externo não '
                'inicia a reprodução na sala nem transmite música aos participantes.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> openMoreMenu() async {
    await showModalBottomSheet(context: context, backgroundColor: const Color(0xFF1A1227), builder: (ctx) => SafeArea(child: Wrap(children: [
      ListTile(leading: const Icon(Icons.people_outline), title: const Text('Seguidores da sala'), subtitle: Text('$followerCount seguidores'), onTap: () { Navigator.pop(ctx); showFollowers(); }),
      ListTile(leading: const Icon(Icons.emoji_events_outlined), title: const Text('Ranking de apoiadores'), onTap: () { Navigator.pop(ctx); showRanking(); }),
      ListTile(leading: const Icon(Icons.sports_esports_outlined), title: const Text('Jogos da sala'), subtitle: const Text('Jogue enquanto conversa por voz'), onTap: () { Navigator.pop(ctx); showRoomGames(); }),
      ListTile(leading: const Icon(Icons.copy), title: const Text('Copiar convite'), onTap: () { Navigator.pop(ctx); Clipboard.setData(ClipboardData(text: 'Venha para a sala ${roomData['name'] ?? widget.roomName} no Nativa6!')); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Convite copiado.'))); }),
      ListTile(leading: const Icon(Icons.music_note), title: const Text('Música da sala'), subtitle: const Text('Atalhos externos e controles visuais'), onTap: () { Navigator.pop(ctx); openMusicPanel(); }),
      if (isOwner) ListTile(leading: const Icon(Icons.settings), title: const Text('Configurações da sala'), onTap: () { Navigator.pop(ctx); showRoomSettings(); }),
      if (isOwner || isModerator) ListTile(leading: const Icon(Icons.lock_outline), title: Text(seatManageMode ? 'Concluir edição das cadeiras' : 'Bloquear ou liberar cadeiras'), subtitle: const Text('Depois, toque na cadeira dese jada'), onTap: () { Navigator.pop(ctx); setState(() => seatManageMode = !seatManageMode); }),
      ListTile(leading: Icon(speakerEnabled ? Icons.volume_up : Icons.hearing_disabled), title: Text(speakerEnabled ? 'Desativar áudio do alto-falante' : 'Ativar áudio do alto-falante'), onTap: () { Navigator.pop(ctx); toggleSpeaker(); }),
      ListTile(leading: const Icon(Icons.refresh), title: const Text('Atualizar sala'), onTap: () { Navigator.pop(ctx); refreshSnapshot(); }),
      const Divider(),
      ListTile(leading: const Icon(Icons.call_end, color: Colors.redAccent), title: const Text('Sair da sala', style: TextStyle(color: Colors.redAccent)), onTap: () { Navigator.pop(ctx); leave(); }),
    ])));
  }

  Future<void> leaveMembership() async { try { await db.rpc('leave_voice_room', params: {'p_room_id': widget.roomId}); } catch (_) {} }
  Future<void> leave() async {
    if (leaving) return; leaving = true;
    try { await liveRoom?.disconnect(); } catch (_) {}
    await leaveMembership();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    refreshTimer?.cancel(); _entryAnnouncementTimer?.cancel(); listener?.dispose(); liveRoom?.removeListener(onRoomChanged);
    _chatController.dispose();
    _chatScrollController.dispose();
    _chatFocusNode.dispose();
    final chatChannel = _chatChannel;
    if (chatChannel != null) {
      unawaited(db.removeChannel(chatChannel).then((_) {}));
    }
    final active = liveRoom; if (active != null) unawaited(active.disconnect());
    if (!leaving) unawaited(leaveMembership());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final participants = liveRoom?.remoteParticipants.values.toList() ?? [];
    final liveCount = participants.length + (connected ? 1 : 0);
    return Scaffold(
      backgroundColor: _deep,
      appBar: AppBar(
        backgroundColor: _deep, titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(roomData['name']?.toString() ?? widget.roomName, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text('$liveCount online • $followerCount seguidores', style: const TextStyle(fontSize: 11, color: Colors.white70)),
        ]),
        actions: [
          IconButton(tooltip: following ? 'Deixar de seguir' : 'Seguir sala', onPressed: busy ? null : toggleFollow, icon: Icon(following ? Icons.favorite : Icons.favorite_border, color: _violet)),
          IconButton(tooltip: 'Mais opções', onPressed: openMoreMenu, icon: const Icon(Icons.more_vert)),
        ],
      ),
      body: SafeArea(child: Stack(children: [
        Column(children: [
        if ((roomData['cover_url'] ?? '').toString().isNotEmpty)
          SizedBox(height: 92, width: double.infinity, child: Image.network(roomData['cover_url'].toString(), fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink())),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(12, 3, 12, 3),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: const LinearGradient(
              colors: [Color(0xFF32135B), Color(0xFF171020)],
            ),
            border: Border.all(color: _violet.withOpacity(.4)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.graphic_eq, color: Color(0xFFD7B7FF), size: 18),
              const SizedBox(width: 7),
              Icon(
                Icons.circle,
                color: connected
                    ? Colors.greenAccent
                    : connecting
                        ? Colors.orangeAccent
                        : Colors.redAccent,
                size: 7,
              ),
              const SizedBox(width: 5),
              Text(
                connected
                    ? 'Áudio conectado'
                    : connecting
                        ? 'Conectando áudio...'
                        : 'Áudio desconectado',
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
        ),
        if (errorMessage != null && !connected) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(errorMessage!, style: const TextStyle(color: Colors.orangeAccent), textAlign: TextAlign.center)),
        if (seatManageMode) const Padding(padding: EdgeInsets.symmetric(horizontal: 16, vertical: 3), child: Text('Modo de edição: toque em uma cadeira para bloquear ou liberar.', style: TextStyle(color: Color(0xFFD7B7FF), fontSize: 11))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Row(children: [
          const Expanded(child: Text('PALCO DE VOZ', style: TextStyle(letterSpacing: 1.5, fontWeight: FontWeight.bold))),
          Text('$liveCount presentes', style: const TextStyle(color: Colors.white60, fontSize: 12)),
        ])),
        Expanded(
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = (constraints.maxWidth / 64)
                        .floor()
                        .clamp(3, 6)
                        .toInt();
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(6, 3, 6, 6),
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisExtent: 76,
                        mainAxisSpacing: 3,
                        crossAxisSpacing: 3,
                      ),
                      itemCount: chairCount,
                      itemBuilder: (context, index) {
            final number = index + 1;
            final member = _memberAtSeat(number);
            final locked = lockedSeats.contains(number);
            final profile = Map<String, dynamic>.from(member?['profiles'] as Map? ?? {});
            final mine = member?['user_id'] == myId;
            return GestureDetector(
              onTap: () => seatManageMode ? toggleSeatLock(number) : selectSeat(number),
              onLongPress: (isOwner || isModerator) ? () => toggleSeatLock(number) : null,
              child: Column(children: [
                Expanded(child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF21172E), border: Border.all(color: locked ? Colors.white24 : mine ? Colors.amber : _violet.withOpacity(.7), width: mine ? 2.5 : 1.4), boxShadow: [BoxShadow(color: _violet.withOpacity(.12), blurRadius: 12)]),
                  child: locked
                      ? const Icon(Icons.lock, color: Colors.white54, size: 17)
                      : member == null
                          ? const Icon(Icons.add, color: Color(0xFFD7B7FF), size: 20)
                          : _avatar(profile, 15),
                )),
                const SizedBox(height: 2),
                Text(locked ? 'Bloqueada' : member == null ? 'Cadeira $number' : (profile['display_name']?.toString() ?? profile['username']?.toString() ?? 'Pessoa'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10)),
                if (member?['role'] == 'host') const Text('Anfitrião', style: TextStyle(color: Colors.amber, fontSize: 9))
                else if (member?['role'] == 'moderator') const Text('ADM', style: TextStyle(color: Color(0xFFD7B7FF), fontSize: 9))
                else if (member?['is_silenced'] == true) const Icon(Icons.mic_off, size: 10, color: Colors.orangeAccent),
              ]),
            );
                      },
                    );
                  },
                ),
              ),
              _buildRoomChatBar(),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
          decoration: const BoxDecoration(
            color: Color(0xFF171020),
            border: Border(top: BorderSide(color: Color(0x332F2140))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _control(Icons.chat_bubble_outline, () => _chatFocusNode.requestFocus()),
              _control(Icons.grid_view_rounded, showRoomFunctions),
              _control(
                microphoneMuted ? Icons.mic_off : Icons.mic,
                toggleMicrophone,
                color: microphoneMuted ? Colors.white38 : Colors.white,
              ),
              _control(Icons.card_giftcard, openGiftShop),
              _control(Icons.more_horiz, openMoreMenu),
            ],
          ),
        ),
        ]),
        if (_entryAnnouncement != null)
          Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: Center(
              child: Nativa6RoomEntryAnnouncement(
                key: ValueKey('${_entryAnnouncement!['display_name']}-${_entryAnnouncement!['asset_url']}'),
                assetUrl: _entryAnnouncement!['asset_url']!,
                displayName: _entryAnnouncement!['display_name']!,
              ),
            ),
          ),
      ])),
    );
  }

  Future<void> openGiftShop() async {
    final recipients = members.where((member) => member['user_id'] != myId).toList();
    if (recipients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aguarde alguém entrar na sala para enviar um presente.')),
      );
      return;
    }
    final selected = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: const Color(0xFF171020),
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 4, 18, 12),
              child: Text('Escolha quem vai receber', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            for (final member in recipients)
              Builder(builder: (_) {
                final profile = Map<String, dynamic>.from(member['profiles'] as Map? ?? {});
                final avatarUrl = profile['avatar_url']?.toString() ?? '';
                return ListTile(
                  leading: CircleAvatar(
                    backgroundImage: avatarUrl.isEmpty ? null : NetworkImage(avatarUrl),
                    child: avatarUrl.isEmpty ? const Icon(Icons.person) : null,
                  ),
                  title: Text((profile['display_name'] ?? profile['username'] ?? 'Pessoa').toString()),
                  subtitle: Text('ID: ${member['user_id']}'),
                  onTap: () => Navigator.pop(sheetContext, member),
                );
              }),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    final profile = Map<String, dynamic>.from(selected['profiles'] as Map? ?? {});
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => GiftShopPage(
          receiverId: selected['user_id'].toString(),
          receiverName: (profile['display_name'] ?? profile['username'] ?? 'Pessoa').toString(),
          roomId: widget.roomId,
        ),
      ),
    );
  }

  Widget _control(
    IconData icon,
    VoidCallback action, {
    Color color = Colors.white,
  }) {
    return IconButton(
      onPressed: action,
      icon: Icon(icon, size: 21, color: color),
      padding: const EdgeInsets.all(8),
      constraints: const BoxConstraints(minWidth: 42, minHeight: 42),
      splashRadius: 22,
    );
  }

  Widget _avatar(Map<String, dynamic> profile, double radius) {
    final url = profile['avatar_url']?.toString();
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFF21172E),
      backgroundImage: url != null && url.isNotEmpty ? NetworkImage(url) : null,
      child: url == null || url.isEmpty
          ? const Icon(Icons.person, color: Colors.white70)
          : null,
    );
    final equipped = profile['user_equipped_cosmetics'];
    Map<String, dynamic>? frame;
    Map<String, dynamic>? entryEffect;
    if (equipped is List) {
      for (final raw in equipped) {
        if (raw is! Map || raw['is_active'] != true) continue;
        if (raw['slot'] == 'frame') frame = Map<String, dynamic>.from(raw);
        if (raw['slot'] == 'entry_effect') entryEffect = Map<String, dynamic>.from(raw);
      }
    }

    Widget result = avatar;
    if (frame != null) {
      final catalog = Map<String, dynamic>.from(frame['cosmetic_catalog'] as Map? ?? {});
      final animationKey = catalog['animation_key']?.toString();
      final assetUrl = catalog['asset_url']?.toString() ?? '';
      final isOfficialAdmin = (profile['public_id'] as num?)?.toInt() == 1 &&
          profile['role'] == 'admin';
      if (animationKey != 'admin_3d_frame_loop' || isOfficialAdmin) {
        final frameSize = radius * 3;
        final avatarSize = radius * 2;
        if (animationKey == 'admin_3d_frame_loop' || assetUrl.isEmpty) {
          result = Nativa6CosmeticFrame(
            size: frameSize,
            assetUrl: assetUrl,
            animationKey: animationKey,
            avatarInset: 1 / 6,
            child: avatar,
          );
        } else {
          result = SizedBox(
            width: frameSize,
            height: frameSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: Image.network(
                    assetUrl,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                SizedBox(
                  width: avatarSize,
                  height: avatarSize,
                  child: ClipOval(child: avatar),
                ),
              ],
            ),
          );
        }
      }
    }
    if (entryEffect != null) {
      final catalog = Map<String, dynamic>.from(entryEffect['cosmetic_catalog'] as Map? ?? {});
      final effectUrl = catalog['asset_url']?.toString() ?? '';
      if (effectUrl.isNotEmpty) {
        result = Nativa6EntryEffect(
          key: ValueKey('entry-effect-${profile['id']}'),
          assetUrl: effectUrl,
          size: radius * 3,
          child: result,
        );
      }
    }
    return result;
  }
}


class YouTubeMusicPage extends StatefulWidget {
  const YouTubeMusicPage({super.key});

  @override
  State<YouTubeMusicPage> createState() => _YouTubeMusicPageState();
}

class _YouTubeMusicPageState extends State<YouTubeMusicPage> {
  late final WebViewController _controller;

  int _progress = 0;
  String? _loadError;

  static final Uri _musicUri = Uri.parse('https://music.youtube.com');

  @override
  void initState() {
    super.initState();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (mounted) {
              setState(() => _progress = progress);
            }
          },
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _loadError = null;
                _progress = 0;
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) {
              setState(() => _progress = 100);
            }
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true && mounted) {
              setState(() {
                _loadError =
                    'Não foi possível carregar o YouTube Music nesta tela.';
              });
            }
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);

            if (uri == null) {
              return NavigationDecision.prevent;
            }

            if (uri.scheme == 'https' || uri.scheme == 'http') {
              return NavigationDecision.navigate;
            }

            unawaited(_openExternal(uri));
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(_musicUri);
  }

  Future<void> _openExternal(Uri uri) async {
    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!mounted) return;

    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível abrir o endereço externamente.'),
        ),
      );
    }
  }

  Future<void> _openYouTubeMusicExternally() async {
    await _openExternal(_musicUri);
  }

  Future<void> _goBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF100A19),
      appBar: AppBar(
        backgroundColor: const Color(0xFF100A19),
        title: const Text('YouTube Music'),
        leading: IconButton(
          tooltip: 'Voltar',
          icon: const Icon(Icons.arrow_back),
          onPressed: _goBack,
        ),
        actions: [
          IconButton(
            tooltip: 'Abrir no navegador externo',
            icon: const Icon(Icons.open_in_browser),
            onPressed: _openYouTubeMusicExternally,
          ),
        ],
        bottom: _progress < 100 && _loadError == null
            ? PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: LinearProgressIndicator(
                  value: _progress / 100,
                  minHeight: 3,
                ),
              )
            : null,
      ),
      body: _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.wifi_off,
                      size: 42,
                      color: Colors.white70,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _loadError!,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _openYouTubeMusicExternally,
                      icon: const Icon(Icons.open_in_browser),
                      label: const Text('Abrir no navegador'),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _loadError = null;
                          _progress = 0;
                        });
                        _controller.loadRequest(_musicUri);
                      },
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            )
          : WebViewWidget(controller: _controller),
    );
  }
}
