// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'social_services.dart';

class DirectChatPage extends StatefulWidget {
  const DirectChatPage({super.key, required this.conversationId, required this.title, required this.service});
  final String conversationId;
  final String title;
  final Nativa6SocialService service;
  @override
  State<DirectChatPage> createState() => _DirectChatPageState();
}

class _DirectChatPageState extends State<DirectChatPage> {
  final controller = TextEditingController();
  final scroll = ScrollController();
  bool busy = false;
  bool didInitialScroll = false;
  late Future<List<Map<String, dynamic>>> future;
  RealtimeChannel? channel;

  @override
  void initState() {
    super.initState();
    future = widget.service.messages(widget.conversationId);
    channel = Supabase.instance.client.channel('direct-chat-${widget.conversationId}')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert, schema: 'public', table: 'conversation_messages',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'conversation_id', value: widget.conversationId),
        callback: (_) {
          if (mounted) {
            setState(() => future = widget.service.messages(widget.conversationId));
            _scrollToLatest();
          }
        },
      ).subscribe();
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    });
  }

  @override
  void dispose() {
    controller.dispose();
    scroll.dispose();
    final active = channel;
    if (active != null) {
      Supabase.instance.client.removeChannel(active);
    }
    super.dispose();
  }

  Future<void> showQuickEmojis() async {
    const emojis = ['🎲', '😘', '🤗', '💜', '🥰', '😂', '🔥', '👏', '❤️'];
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF171020),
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
    await send();
  }

  Future<void> send() async {
    final text = controller.text.trim();
    if (text.isEmpty || busy) return;
    setState(() => busy = true);
    try {
      await widget.service.sendMessage(widget.conversationId, text);
      controller.clear();
      if (mounted) {
        setState(() => future = widget.service.messages(widget.conversationId));
        _scrollToLatest();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao enviar mensagem: $e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: Column(children: [
      Expanded(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return Center(child: Text('Erro ao carregar conversa: ${snapshot.error}'));
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return const Center(child: Text('Envie a primeira mensagem.'));
            if (!didInitialScroll) {
              didInitialScroll = true;
              _scrollToLatest();
            }
            return ListView.builder(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 18),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final message = rows[index];
                final own = message['sender_id'] == Supabase.instance.client.auth.currentUser?.id;
                final profile = Map<String, dynamic>.from(message['profiles'] as Map? ?? {});
                final date = DateTime.tryParse(message['created_at']?.toString() ?? '')?.toLocal();
                final time = date == null ? '' : '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: own ? MainAxisAlignment.end : MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (!own) ...[
                        CircleAvatar(radius: 15, backgroundColor: const Color(0xFF332044),
                          backgroundImage: (profile['avatar_url']?.toString().isNotEmpty ?? false) ? NetworkImage(profile['avatar_url'].toString()) : null,
                          child: profile['avatar_url'] == null ? const Icon(Icons.person, size: 16) : null),
                        const SizedBox(width: 7),
                      ],
                      Flexible(
                        child: Container(
                          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            gradient: own ? const LinearGradient(colors: [Color(0xFF8754D6), Color(0xFF6338A6)]) : null,
                            color: own ? null : const Color(0xFF211A2C),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(17), topRight: const Radius.circular(17),
                              bottomLeft: Radius.circular(own ? 17 : 5), bottomRight: Radius.circular(own ? 5 : 17),
                            ),
                            border: Border.all(color: own ? const Color(0xFFB78BFF).withOpacity(.4) : Colors.white.withOpacity(.07)),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (!own)
                              Padding(padding: const EdgeInsets.only(bottom: 3),
                                child: Text((profile['username'] ?? 'Pessoa').toString(),
                                  style: const TextStyle(color: Color(0xFFD9B8FF), fontSize: 11, fontWeight: FontWeight.w800))),
                            Text(message['content']?.toString() ?? '', style: const TextStyle(color: Colors.white, height: 1.3)),
                            if (time.isNotEmpty) Align(alignment: Alignment.bottomRight,
                              child: Text(time, style: const TextStyle(color: Colors.white60, fontSize: 9))),
                          ]),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
      SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          decoration: const BoxDecoration(color: Color(0xFF171020), border: Border(top: BorderSide(color: Color(0x332F2140)))),
          child: Row(children: [
            IconButton(tooltip: 'Emojis e reações', onPressed: busy ? null : showQuickEmojis, icon: const Icon(Icons.emoji_emotions_outlined, color: Color(0xFFD7B7FF))),
            Expanded(child: TextField(
              controller: controller, minLines: 1, maxLines: 5, textInputAction: TextInputAction.send,
              onSubmitted: (_) => send(),
              decoration: InputDecoration(
                hintText: 'Escreva uma mensagem...', filled: true, fillColor: const Color(0xFF21172E),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
              ),
            )),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: busy ? null : send,
              style: IconButton.styleFrom(backgroundColor: const Color(0xFF9B6BFF)),
              icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_rounded),
            ),
          ]),
        ),
      ),
    ]),
  );
}
