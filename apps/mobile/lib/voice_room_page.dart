// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'cosmetic_frame.dart';
import 'profile_page.dart';
import 'room_games_panel.dart';
import 'room_chat_panel.dart';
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

  String get myId => db.auth.currentUser!.id;
  bool get isOwner => roomData['owner_id'] == myId;
  bool get isModerator => members.any((m) => m['user_id'] == myId && m['role'] == 'moderator');
  int get chairCount => (roomData['chair_count'] as num?)?.toInt() ?? 8;
  List<int> get lockedSeats => (roomData['locked_seats'] as List? ?? []).map((e) => (e as num).toInt()).toList();

  @override
  void initState() {
    super.initState();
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
          .select('user_id,role,seat_number,mic_muted,is_silenced,profiles!room_members_user_id_fkey(id,display_name,username,avatar_url,public_id,role,user_equipped_cosmetics!user_equipped_cosmetics_user_id_fkey(slot,is_active,expires_at,cosmetic_id,cosmetic_catalog!user_equipped_cosmetics_cosmetic_id_fkey(asset_url,animation_key)))')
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
              if (raw is! Map || raw['is_active'] != true || !['entry_effect', 'room_effect'].contains(raw['slot'])) continue;
              final expiry = DateTime.tryParse(raw['expires_at']?.toString() ?? '');
              if (expiry != null && !expiry.isAfter(DateTime.now())) continue;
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
    } catch (e) {
      if (mounted && roomData.isEmpty) setState(() => errorMessage = 'Não foi possível carregar os dados da sala: $e');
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
        await db.rpc('leave_room_seat', params: {'p_room_id': widget.roomId});
      } else if (isOwner || isModerator) {
        await showMemberActions(occupant);
      } else {
        final profile = Map<String, dynamic>.from(occupant['profiles'] as Map? ?? {});
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(profile['display_name']?.toString() ?? 'Cadeira ocupada')));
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

  Future<void> openMemberProfile(Map<String, dynamic> member) async {
    final userId = member['user_id']?.toString();
    if (userId == null || userId.isEmpty || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PublicProfilePage(userId: userId)),
    );
  }

  Future<void> showMemberActions(Map<String, dynamic> member) async {
    final profile = Map<String, dynamic>.from(member['profiles'] as Map? ?? {});
    final id = member['user_id'].toString();
    final role = member['role']?.toString() ?? 'member';
    await showModalBottomSheet(context: context, backgroundColor: const Color(0xFF1A1227), builder: (ctx) => SafeArea(child: Wrap(children: [
      ListTile(title: Text(profile['display_name']?.toString() ?? profile['username']?.toString() ?? 'Participante'), subtitle: Text('Função: $role')),
      if (isOwner && role == 'member') ListTile(leading: const Icon(Icons.shield_outlined), title: const Text('Promover a ADM'), onTap: () async { Navigator.pop(ctx); await moderate(id, 'promote_admin'); }),
      if (isOwner && role == 'moderator') ListTile(leading: const Icon(Icons.shield), title: const Text('Retirar ADM'), onTap: () async { Navigator.pop(ctx); await moderate(id, 'demote_admin'); }),
      if (role != 'host' && (isOwner || (isModerator && role != 'moderator'))) ...[
        ListTile(leading: const Icon(Icons.volume_off), title: const Text('Silenciar'), onTap: () async { Navigator.pop(ctx); await moderate(id, 'silence'); }),
        ListTile(leading: const Icon(Icons.volume_up), title: const Text('Permitir microfone'), onTap: () async { Navigator.pop(ctx); await moderate(id, 'unsilence'); }),
        ListTile(leading: const Icon(Icons.person_remove), title: const Text('Remover da sala'), onTap: () async { Navigator.pop(ctx); await moderate(id, 'remove'); }),
        ListTile(leading: const Icon(Icons.timer_off_outlined), title: const Text('Remover por 24 horas'), onTap: () async { Navigator.pop(ctx); await banMember(id, permanent: false); }),
        ListTile(leading: const Icon(Icons.block), title: const Text('Bloquear entrada permanentemente'), onTap: () async { Navigator.pop(ctx); await banMember(id, permanent: true); }),
      ],
    ])));
  }

  Future<void> banMember(String id, {required bool permanent}) async {
    try {
      await db.rpc('manage_room_ban', params: {
        'p_room_id': widget.roomId,
        'p_target_user_id': id,
        'p_action': 'ban',
        'p_expires_at': permanent ? null : DateTime.now().toUtc().add(const Duration(hours: 24)).toIso8601String(),
        'p_permanent': permanent,
        'p_reason': permanent ? 'Bloqueio permanente pela moderação da sala' : 'Remoção temporária por 24 horas',
      });
      await refreshSnapshot();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(permanent ? 'Acesso à sala bloqueado permanentemente.' : 'Participante removido por 24 horas.'),
        ));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao remover participante: $e')));
    }
  }

  Future<void> showBannedUsers() async {
    try {
      final rows = await db.from('room_bans')
        .select('id,user_id,reason,expires_at,is_permanent,revoked_at,profiles!room_bans_user_id_fkey(display_name,username,public_id)')
        .eq('room_id', widget.roomId).order('created_at', ascending: false).limit(100);
      if (!mounted) return;
      await showModalBottomSheet<void>(context: context, isScrollControlled: true,
        backgroundColor: const Color(0xFF171020),
        builder: (sheetContext) => SafeArea(child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .72,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const Text('Pessoas removidas ou bloqueadas', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            if (rows.isEmpty) const ListTile(title: Text('Nenhuma pessoa foi bloqueada nesta sala.')),
            ...List<Map<String, dynamic>>.from(rows).map((row) {
              final profile = row['profiles'] as Map<String, dynamic>? ?? {};
              final active = row['revoked_at'] == null &&
                (row['is_permanent'] == true ||
                 (DateTime.tryParse(row['expires_at']?.toString() ?? '')?.isAfter(DateTime.now()) ?? false));
              return ListTile(
                leading: Icon(active ? Icons.block : Icons.history, color: active ? Colors.orangeAccent : Colors.white54),
                title: Text('${profile['display_name'] ?? profile['username'] ?? 'Usuário'} • ID ${profile['public_id'] ?? '—'}'),
                subtitle: Text('${row['reason'] ?? ''}\n${row['is_permanent'] == true ? 'Bloqueio permanente' : 'Até ${row['expires_at'] ?? '—'}'}'),
                trailing: active ? TextButton(onPressed: () async {
                  try {
                    await db.rpc('manage_room_ban', params: {
                      'p_room_id': widget.roomId, 'p_target_user_id': row['user_id'],
                      'p_action': 'unban', 'p_expires_at': null, 'p_permanent': false,
                      'p_reason': 'Acesso restaurado pelo administrador da sala',
                    });
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                    await refreshSnapshot();
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Acesso restaurado.')));
                  } catch (e) {
                    if (sheetContext.mounted) ScaffoldMessenger.of(sheetContext).showSnackBar(SnackBar(content: Text('Falha ao restaurar acesso: $e')));
                  }
                }, child: const Text('Restaurar')) : null,
              );
            }),
          ]),
        )));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível carregar bloqueios: $e')));
    }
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

  Future<void> showRoomChat() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _deep,
      builder: (_) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .78,
        child: Nativa6RoomChatPanel(roomId: widget.roomId),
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

  Future<void> showRoomInvites() async {
    if (!isOwner) return;
    try {
      final rows = await db.from('friendships')
          .select('friend_id,profiles!friendships_friend_id_fkey(id,public_id,username,display_name,avatar_url)')
          .eq('user_id', myId)
          .order('created_at', ascending: false);
      if (!mounted) return;
      final friends = List<Map<String, dynamic>>.from(rows);
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFF171020),
        builder: (sheetContext) {
          final searchController = TextEditingController();
          return StatefulBuilder(builder: (context, setSheetState) {
            final term = searchController.text.trim().toLowerCase();
            final filtered = friends.where((row) {
              final p = Map<String, dynamic>.from(row['profiles'] as Map? ?? {});
              return term.isEmpty ||
                  (p['display_name'] ?? '').toString().toLowerCase().contains(term) ||
                  (p['username'] ?? '').toString().toLowerCase().contains(term) ||
                  (p['public_id'] ?? '').toString().contains(term);
            }).toList();
            return SafeArea(child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * .7,
              child: Column(children: [
                const Padding(padding: EdgeInsets.all(16),
                  child: Text('Convidar amigos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(controller: searchController,
                    decoration: const InputDecoration(
                      hintText: 'Buscar por nome ou ID Nativa6',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (_) => setSheetState(() {}))),
                const Divider(),
                Expanded(child: filtered.isEmpty
                  ? const Center(child: Text('Nenhum amigo encontrado.'))
                  : ListView.builder(itemCount: filtered.length, itemBuilder: (_, index) {
                      final p = Map<String, dynamic>.from(filtered[index]['profiles'] as Map? ?? {});
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundImage: p['avatar_url'] == null ? null : NetworkImage(p['avatar_url'].toString()),
                          child: p['avatar_url'] == null ? const Icon(Icons.person) : null),
                        title: Text((p['display_name'] ?? p['username'] ?? 'Pessoa').toString()),
                        subtitle: Text('@${p['username'] ?? ''} • ID Nativa6: ${p['public_id'] ?? '—'}'),
                        trailing: IconButton(
                          tooltip: 'Convidar',
                          icon: const Icon(Icons.person_add_alt_1),
                          onPressed: () async {
                            try {
                              await db.rpc('invite_user_to_room', params: {
                                'p_room_id': widget.roomId,
                                'p_username': p['username'].toString(),
                              });
                              if (sheetContext.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Convite enviado para ${p['display_name'] ?? p['username']}.')),
                                );
                              }
                            } catch (e) {
                              if (sheetContext.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Não foi possível convidar: $e')),
                                );
                              }
                            }
                          },
                        ),
                      );
                    })),
              ]),
            ));
          });
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível carregar amigos: $e')),
        );
      }
    }
  }

  Future<void> openMoreMenu() async {
    await showModalBottomSheet(context: context, backgroundColor: const Color(0xFF1A1227), builder: (ctx) => SafeArea(child: Wrap(children: [
      ListTile(leading: const Icon(Icons.people_outline), title: const Text('Seguidores da sala'), subtitle: Text('$followerCount seguidores'), onTap: () { Navigator.pop(ctx); showFollowers(); }),
      ListTile(leading: const Icon(Icons.emoji_events_outlined), title: const Text('Ranking de apoiadores'), onTap: () { Navigator.pop(ctx); showRanking(); }),
      ListTile(leading: const Icon(Icons.sports_esports_outlined), title: const Text('Jogos da sala'), subtitle: const Text('Jogue enquanto conversa por voz'), onTap: () { Navigator.pop(ctx); showRoomGames(); }),
      ListTile(leading: const Icon(Icons.copy), title: const Text('Copiar convite'), onTap: () { Navigator.pop(ctx); Clipboard.setData(ClipboardData(text: 'Venha para a sala ${roomData['name'] ?? widget.roomName} no Nativa6!')); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Convite copiado.'))); }),
      if (isOwner) ListTile(leading: const Icon(Icons.person_add_alt_1), title: const Text('Convidar amigos'), subtitle: const Text('Nome ou ID Nativa6'), onTap: () { Navigator.pop(ctx); showRoomInvites(); }),
      if (isOwner) ListTile(leading: const Icon(Icons.settings), title: const Text('Configurações da sala'), onTap: () { Navigator.pop(ctx); showRoomSettings(); }),
      if (isOwner || isModerator) ListTile(leading: const Icon(Icons.block_outlined), title: const Text('Removidos e bloqueados'), onTap: () { Navigator.pop(ctx); showBannedUsers(); }),
      if (isOwner || isModerator) ListTile(leading: const Icon(Icons.lock_outline), title: Text(seatManageMode ? 'Concluir edição das cadeiras' : 'Bloquear ou liberar cadeiras'), subtitle: const Text('Depois, toque na cadeira desejada'), onTap: () { Navigator.pop(ctx); setState(() => seatManageMode = !seatManageMode); }),
      ListTile(leading: const Icon(Icons.refresh), title: const Text('Atualizar sala'), onTap: () { Navigator.pop(ctx); refreshSnapshot(); }),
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
          width: double.infinity, margin: const EdgeInsets.fromLTRB(14, 12, 14, 10), padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), gradient: const LinearGradient(colors: [Color(0xFF32135B), Color(0xFF171020), Color(0xFF24113E)]), border: Border.all(color: _violet.withOpacity(.5))),
          child: Column(children: [
            const Icon(Icons.graphic_eq, color: Color(0xFFD7B7FF), size: 36),
            const SizedBox(height: 4),
            Text(roomData['description']?.toString().isNotEmpty == true ? roomData['description'].toString() : 'Conecte-se, converse e faça novas amizades', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.circle, color: Colors.greenAccent, size: 8), const SizedBox(width: 6),
              Text(connected ? 'Áudio conectado' : connecting ? 'Conectando áudio...' : 'Áudio desconectado', style: const TextStyle(fontSize: 12)),
            ]),
          ]),
        ),
        if (errorMessage != null && !connected) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(errorMessage!, style: const TextStyle(color: Colors.orangeAccent), textAlign: TextAlign.center)),
        if (seatManageMode) const Padding(padding: EdgeInsets.symmetric(horizontal: 16, vertical: 3), child: Text('Modo de edição: toque em uma cadeira para bloquear ou liberar.', style: TextStyle(color: Color(0xFFD7B7FF), fontSize: 11))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Row(children: [
          const Expanded(child: Text('PALCO DE VOZ', style: TextStyle(letterSpacing: 1.5, fontWeight: FontWeight.bold))),
          Text('$liveCount presentes', style: const TextStyle(color: Colors.white60, fontSize: 12)),
        ])),
        Expanded(child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: chairCount > 20 ? 6 : chairCount > 12 ? 5 : 4, mainAxisSpacing: 6, crossAxisSpacing: 6, childAspectRatio: 1.0),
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
                  child: locked ? const Icon(Icons.lock, color: Colors.white54, size: 24) : member == null ? const Icon(Icons.add, color: Color(0xFFD7B7FF), size: 30) : GestureDetector(onTap: () => openMemberProfile(member), child: _avatar(profile, 26)),
                )),
                const SizedBox(height: 5),
                GestureDetector(onTap: member == null || locked ? null : () => openMemberProfile(member), child: Text(locked ? 'Bloqueada' : member == null ? 'Cadeira $number' : (profile['display_name']?.toString() ?? profile['username']?.toString() ?? 'Pessoa'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10))),
                if (member?['role'] == 'host') const Text('Anfitrião', style: TextStyle(color: Colors.amber, fontSize: 9))
                else if (member?['role'] == 'moderator') const Text('ADM', style: TextStyle(color: Color(0xFFD7B7FF), fontSize: 9))
                else if (member?['is_silenced'] == true) const Icon(Icons.mic_off, size: 10, color: Colors.orangeAccent),
              ]),
            );
          },
        )),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          decoration: const BoxDecoration(color: Color(0xFF171020), border: Border(top: BorderSide(color: Color(0x332F2140)))),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _control(Icons.people_outline, 'Seguidores', showFollowers),
              _control(Icons.chat_bubble_outline, 'Chat', showRoomChat),
              _control(Icons.card_giftcard, 'Presentes', openGiftShop),
              _control(microphoneMuted ? Icons.mic_off : Icons.mic, microphoneMuted ? 'Ativar mic' : 'Silenciar', toggleMicrophone, primary: true),
              _control(speakerEnabled ? Icons.volume_up : Icons.hearing_disabled, 'Áudio', toggleSpeaker),
              _control(Icons.more_horiz, 'Mais', openMoreMenu),
              IconButton.filled(onPressed: leave, style: IconButton.styleFrom(backgroundColor: Colors.redAccent), icon: const Icon(Icons.call_end)),
            ]),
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

  Widget _control(IconData icon, String label, VoidCallback action, {bool primary = false}) => InkWell(onTap: action, borderRadius: BorderRadius.circular(16), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4), child: Column(mainAxisSize: MainAxisSize.min, children: [
    Container(width: primary ? 52 : 40, height: primary ? 52 : 40, decoration: BoxDecoration(shape: BoxShape.circle, color: primary ? _violet : const Color(0xFF2A2036)), child: Icon(icon, color: Colors.white, size: primary ? 25 : 20)),
    const SizedBox(height: 4), Text(label, style: const TextStyle(fontSize: 9)),
  ])));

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
        final expiry = DateTime.tryParse(raw['expires_at']?.toString() ?? '');
        if (expiry != null && !expiry.isAfter(DateTime.now())) continue;
        if (raw['slot'] == 'frame') frame = Map<String, dynamic>.from(raw);
        if (raw['slot'] == 'entry_effect' || raw['slot'] == 'room_effect') entryEffect = Map<String, dynamic>.from(raw);
      }
    }

    Widget result = avatar;
    if (frame != null) {
      final catalog = Map<String, dynamic>.from(frame['cosmetic_catalog'] as Map? ?? {});
      final animationKey = catalog['animation_key']?.toString();
      final isOfficialAdmin = (profile['public_id'] as num?)?.toInt() == 1 &&
          profile['role'] == 'admin';
      if (animationKey != 'admin_3d_frame_loop' || isOfficialAdmin) {
        result = Nativa6CosmeticFrame(
          size: radius * 2.8,
          assetUrl: catalog['asset_url']?.toString(),
          animationKey: animationKey,
          child: avatar,
        );
      }
    }
    if (entryEffect != null) {
      final catalog = Map<String, dynamic>.from(entryEffect['cosmetic_catalog'] as Map? ?? {});
      final effectUrl = catalog['asset_url']?.toString() ?? '';
      if (effectUrl.isNotEmpty) {
        result = Nativa6EntryEffect(
          key: ValueKey('entry-effect-${profile['id']}'),
          assetUrl: effectUrl,
          size: radius * 2.8,
          child: result,
        );
      }
    }
    return result;
  }
}
