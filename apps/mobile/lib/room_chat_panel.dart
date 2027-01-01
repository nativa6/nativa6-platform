// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _roomViolet = Color(0xFF9B6BFF);
const _roomPanel = Color(0xFF171020);

class Nativa6RoomChatPanel extends StatefulWidget {
  const Nativa6RoomChatPanel({super.key, required this.roomId});
  final String roomId;

  @override
  State<Nativa6RoomChatPanel> createState() => _Nativa6RoomChatPanelState();
}

class _Nativa6RoomChatPanelState extends State<Nativa6RoomChatPanel> {
  final db = Supabase.instance.client;
  final controller = TextEditingController();
  final scroll = ScrollController();
  late Future<List<Map<String, dynamic>>> future;
  RealtimeChannel? channel;
  bool sending = false;
  bool didInitialScroll = false;

  @override
  void initState() {
    super.initState();
    future = loadMessages();
    channel = db.channel('room-chat-${widget.roomId}')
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
          if (mounted) {
            setState(() => future = loadMessages());
            _scrollToLatest();
          }
        },
      ).subscribe();
  }

  Future<List<Map<String, dynamic>>> loadMessages() async {
    final rows = await db.from('messages')
      .select('id,sender_id,type,content,created_at,profiles!messages_sender_id_fkey(display_name,username,avatar_url)')
      .eq('room_id', widget.roomId)
      .order('created_at', ascending: false)
      .limit(100);
    return List<Map<String, dynamic>>.from(rows).reversed.toList();
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    });
  }

  Future<void> sendMessage() async {
    final content = controller.text.trim();
    if (content.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      await db.from('messages').insert({
        'sender_id': db.auth.currentUser!.id,
        'room_id': widget.roomId,
        'type': 'text',
        'content': content,
      });
      controller.clear();
      if (mounted) {
        setState(() => future = loadMessages());
        _scrollToLatest();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível enviar a mensagem: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> showQuickEmojis() async {
    const emojis = ['🎲', '😘', '🤗', '💜', '🥰', '😂', '🔥', '👏', '❤️'];
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _roomPanel,
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(18),
        child: Wrap(spacing: 18, runSpacing: 16, children: emojis.map((emoji) =>
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.pop(sheetContext, emoji),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: .7, end: 1),
              duration: const Duration(milliseconds: 420),
              curve: Curves.elasticOut,
              builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
              child: Padding(padding: const EdgeInsets.all(5), child: Text(emoji, style: const TextStyle(fontSize: 34))),
            ),
          ),
        ).toList()),
      )),
    );
    if (selected == null || !mounted) return;
    controller.text = selected;
    await sendMessage();
  }

  Future<void> openGifts() async {
    try {
      final results = await Future.wait<dynamic>([
        db.from('gift_catalog')
          .select('id,name,asset_url,coin_price,animation_key')
          .eq('is_active', true).order('coin_price').limit(60),
        db.from('room_members')
          .select('user_id,profiles!room_members_user_id_fkey(display_name,username)')
          .eq('room_id', widget.roomId).isFilter('left_at', null),
      ]);
      final gifts = List<Map<String, dynamic>>.from(results[0]);
      final members = List<Map<String, dynamic>>.from(results[1]);
      if (!mounted) return;
      if (gifts.isEmpty || members.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(gifts.isEmpty ? 'Nenhum presente disponível.' : 'Não há outro participante para receber o presente.')),
        );
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: _roomPanel,
        builder: (sheetContext) => _RoomGiftSheet(
          gifts: gifts,
          members: members,
          onSend: (gift, receiverId, quantity) async {
            await db.rpc('send_room_gift', params: {
              'p_room_id': widget.roomId,
              'p_receiver_id': receiverId,
              'p_gift_id': gift['id'],
              'p_quantity': quantity,
            });
            final receiver = members.firstWhere((m) => m['user_id'] == receiverId);
            final profile = Map<String, dynamic>.from(receiver['profiles'] as Map? ?? {});
            final receiverName = (profile['display_name'] ?? profile['username'] ?? 'participante').toString();
            await db.from('messages').insert({
              'sender_id': db.auth.currentUser!.id,
              'room_id': widget.roomId,
              'type': 'text',
              'content': receiverId == db.auth.currentUser!.id
                  ? '🎁 ${quantity}x ${gift['name']} adicionado à própria mochila'
                  : '🎁 enviou ${quantity}x ${gift['name']} para $receiverName',
            });
            if (mounted) {
              setState(() => future = loadMessages());
              _scrollToLatest();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Presente enviado!')),
              );
            }
          },
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível abrir os presentes: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    controller.dispose();
    scroll.dispose();
    final active = channel;
    if (active != null) db.removeChannel(active);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
        child: Row(children: [
          const Expanded(child: Text('Chat da sala', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
        ]),
      ),
      const Divider(height: 1, color: Color(0x332F2140)),
      Expanded(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('Erro ao carregar o chat: ${snapshot.error}'));
            }
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) {
              return const Center(child: Text('As mensagens da sala aparecerão aqui.', style: TextStyle(color: Colors.white60)));
            }
            return ListView.builder(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final row = rows[index];
                final own = row['sender_id'] == db.auth.currentUser?.id;
                final profile = Map<String, dynamic>.from(row['profiles'] as Map? ?? {});
                final name = (profile['display_name'] ?? profile['username'] ?? 'Participante').toString();
                final content = row['content']?.toString() ?? '';
                final system = row['type'] == 'system';
                final date = DateTime.tryParse(row['created_at']?.toString() ?? '')?.toLocal();
                final time = date == null ? '' : '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: system ? MainAxisAlignment.center : own ? MainAxisAlignment.end : MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (!own && !system) ...[
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: const Color(0xFF332044),
                          backgroundImage: (profile['avatar_url']?.toString().isNotEmpty ?? false)
                            ? NetworkImage(profile['avatar_url'].toString()) : null,
                          child: profile['avatar_url'] == null ? const Icon(Icons.person, size: 16) : null,
                        ),
                        const SizedBox(width: 7),
                      ],
                      Flexible(
                        child: Container(
                          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(
                            color: system ? const Color(0xFF35234A).withOpacity(.65)
                              : own ? const Color(0xFF7041B5).withOpacity(.95)
                              : const Color(0xFF282033).withOpacity(.96),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(15),
                              topRight: const Radius.circular(15),
                              bottomLeft: Radius.circular(own ? 15 : 4),
                              bottomRight: Radius.circular(own ? 4 : 15),
                            ),
                            border: Border.all(color: system ? _roomViolet.withOpacity(.25) : Colors.white.withOpacity(.06)),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (!own && !system)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(name, style: const TextStyle(color: Color(0xFFD9B8FF), fontSize: 11, fontWeight: FontWeight.w800)),
                              ),
                            Text(content, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.28)),
                            if (time.isNotEmpty)
                              Align(alignment: Alignment.bottomRight, child: Text(time, style: const TextStyle(color: Colors.white54, fontSize: 9))),
                          ]),
                        ),
                      ),
                      if (own) const SizedBox(width: 2),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
      Container(
        padding: EdgeInsets.fromLTRB(10, 8, 10, MediaQuery.viewInsetsOf(context).bottom > 0 ? 8 : 12),
        decoration: const BoxDecoration(color: Color(0xFF100A19), border: Border(top: BorderSide(color: Color(0x332F2140)))),
        child: Row(children: [
          IconButton(tooltip: 'Emojis e reações', onPressed: showQuickEmojis, icon: const Icon(Icons.emoji_emotions_outlined, color: Color(0xFFD7B7FF))),
          IconButton(
            tooltip: 'Enviar presente',
            onPressed: openGifts,
            icon: const Icon(Icons.card_giftcard, color: Color(0xFFD7B7FF)),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => sendMessage(),
              decoration: InputDecoration(
                hintText: 'Escreva uma mensagem...',
                filled: true,
                fillColor: const Color(0xFF21172E),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(width: 7),
          IconButton.filled(
            onPressed: sending ? null : sendMessage,
            style: IconButton.styleFrom(backgroundColor: _roomViolet),
            icon: sending
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.send_rounded),
          ),
        ]),
      ),
    ]),
  );
}

class _RoomGiftSheet extends StatefulWidget {
  const _RoomGiftSheet({required this.gifts, required this.members, required this.onSend});
  final List<Map<String, dynamic>> gifts;
  final List<Map<String, dynamic>> members;
  final Future<void> Function(Map<String, dynamic>, String, int) onSend;

  @override
  State<_RoomGiftSheet> createState() => _RoomGiftSheetState();
}

class _RoomGiftSheetState extends State<_RoomGiftSheet> {
  String? receiverId;
  String? selectedGiftId;
  int quantity = 1;
  bool sending = false;

  @override
  void initState() {
    super.initState();
    receiverId = widget.members.first['user_id'].toString();
    selectedGiftId = widget.gifts.first['id'].toString();
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.gifts.firstWhere((g) => g['id'].toString() == selectedGiftId);
    final receiver = widget.members.firstWhere((m) => m['user_id'].toString() == receiverId);
    final receiverProfile = Map<String, dynamic>.from(receiver['profiles'] as Map? ?? {});
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 14, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Enviar presente', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: receiverId,
            decoration: const InputDecoration(labelText: 'Enviar para'),
            items: widget.members.map((m) {
              final p = Map<String, dynamic>.from(m['profiles'] as Map? ?? {});
              return DropdownMenuItem(value: m['user_id'].toString(), child: Text((p['display_name'] ?? p['username'] ?? 'Participante').toString()));
            }).toList(),
            onChanged: sending ? null : (v) => setState(() => receiverId = v),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 168,
            child: GridView.builder(
              itemCount: widget.gifts.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, childAspectRatio: .82, crossAxisSpacing: 8, mainAxisSpacing: 8),
              itemBuilder: (context, index) {
                final gift = widget.gifts[index];
                final active = gift['id'].toString() == selectedGiftId;
                final url = gift['asset_url']?.toString() ?? '';
                return InkWell(
                  onTap: () => setState(() => selectedGiftId = gift['id'].toString()),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: active ? _roomViolet.withOpacity(.2) : const Color(0xFF241B30),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: active ? _roomViolet : Colors.white12, width: active ? 1.6 : 1),
                    ),
                    child: Column(children: [
                      Expanded(child: url.isEmpty ? const Icon(Icons.card_giftcard, size: 28) : Image.network(url, fit: BoxFit.contain, gaplessPlayback: true)),
                      Text(gift['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9)),
                      Text('${gift['coin_price']} moedas', style: const TextStyle(fontSize: 8, color: Color(0xFFD7B7FF))),
                    ]),
                  ),
                );
              },
            ),
          ),
          Row(children: [
            const Text('Quantidade'),
            const Spacer(),
            IconButton(onPressed: sending || quantity <= 1 ? null : () => setState(() => quantity--), icon: const Icon(Icons.remove_circle_outline)),
            Text('$quantity', style: const TextStyle(fontWeight: FontWeight.bold)),
            IconButton(onPressed: sending || quantity >= 100 ? null : () => setState(() => quantity++), icon: const Icon(Icons.add_circle_outline)),
          ]),
          FilledButton.icon(
            onPressed: sending ? null : () async {
              setState(() => sending = true);
              try {
                await widget.onSend(selected, receiverId!, quantity);
                if (context.mounted) Navigator.pop(context);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao enviar presente: $e')));
                }
              } finally {
                if (mounted) setState(() => sending = false);
              }
            },
            icon: sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.card_giftcard),
            label: Text(sending ? 'Enviando...' : 'Enviar para ${(receiverProfile['display_name'] ?? receiverProfile['username'] ?? 'participante')}'),
          ),
        ]),
      ),
    );
  }
}
