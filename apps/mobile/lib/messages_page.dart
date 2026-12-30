import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'messages_service.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  final _service = MessagesService();
  final _searchController = TextEditingController();

  MessageFilter _filter = MessageFilter.all;
  Timer? _debounce;

  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() {
    return _service.load(
      filter: _filter,
      search: _searchController.text,
      limit: 100,
    );
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  void _selectFilter(MessageFilter filter) {
    setState(() {
      _filter = filter;
      _future = _load();
    });
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();

    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        _refresh();
      }
    });
  }

  Future<void> _open(Map<String, dynamic> row) async {
    final id = row['conversation_id'].toString();

    final profile = Map<String, dynamic>.from(
      row['profile'] as Map? ?? const {},
    );

    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => _ConversationView(
          conversationId: id,
          profile: profile,
        ),
      ),
    );

    if (mounted) {
      _refresh();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Pesquisar conversas...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _searchController.clear();
                        _refresh();
                      },
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          child: Row(
            children: MessageFilter.values.map((filter) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(filter.label),
                  selected: _filter == filter,
                  onSelected: (_) => _selectFilter(filter),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'Não foi possível carregar mensagens.\n'
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                );
              }

              final rows = snapshot.data ?? [];

              if (rows.isEmpty) {
                return RefreshIndicator(
                  onRefresh: () async => _refresh(),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 100),
                      Center(
                        child: Text(
                          'Nenhuma conversa nesta categoria.',
                        ),
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: () async => _refresh(),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: rows.length,
                  itemBuilder: (context, index) {
                    final row = rows[index];

                    final profile = Map<String, dynamic>.from(
                      row['profile'] as Map? ?? const {},
                    );

                    final name = (
                      profile['display_name'] ??
                      profile['username'] ??
                      'Usuário'
                    ).toString();

                    final lastMessage =
                        row['last_message_content']?.toString() ??
                        'Inicie uma conversa';

                    final unreadCount =
                        (row['unread_count'] as num?)?.toInt() ?? 0;

                    final avatar = profile['avatar_url'];

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundImage: avatar == null
                            ? null
                            : NetworkImage(avatar.toString()),
                        child: avatar == null
                            ? const Icon(Icons.person)
                            : null,
                      ),
                      title: Text(name),
                      subtitle: Text(
                        lastMessage,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: unreadCount > 0
                          ? CircleAvatar(
                              radius: 12,
                              backgroundColor: const Color(0xFF63319A),
                              child: Text(
                                unreadCount > 99
                                    ? '99+'
                                    : unreadCount.toString(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                ),
                              ),
                            )
                          : null,
                      onTap: () => _open(row),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ConversationView extends StatefulWidget {
  const _ConversationView({
    required this.conversationId,
    required this.profile,
  });

  final String conversationId;
  final Map<String, dynamic> profile;

  @override
  State<_ConversationView> createState() => _ConversationViewState();
}

class _ConversationViewState extends State<_ConversationView> {
  final _text = TextEditingController();

  bool _sending = false;

  late Future<List<Map<String, dynamic>>> _future = _loadMessages();

  Future<List<Map<String, dynamic>>> _loadMessages() async {
    final rows = await Supabase.instance.client
        .from('conversation_messages')
        .select('id,content,sender_id,created_at')
        .eq('conversation_id', widget.conversationId)
        .isFilter('deleted_at', null)
        .order('created_at');

    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _markRead() async {
    try {
      await MessagesService().markRead(widget.conversationId);
    } catch (_) {
      // A falha ao marcar como lida não deve interromper a conversa.
    }
  }

  void _refreshMessages() {
    setState(() {
      _future = _loadMessages();
    });

    unawaited(_markRead());
  }

  Future<void> _send() async {
    final content = _text.text.trim();

    if (content.isEmpty || _sending) return;

    if (content.length > 5000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'A mensagem ultrapassa o limite de 5000 caracteres.',
          ),
        ),
      );
      return;
    }

    setState(() => _sending = true);

    try {
      await Supabase.instance.client
          .from('conversation_messages')
          .insert({
        'conversation_id': widget.conversationId,
        'sender_id': Supabase.instance.client.auth.currentUser!.id,
        'content': content,
        'message_type': 'text',
      });

      _text.clear();

      if (mounted) {
        _refreshMessages();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Falha ao enviar: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(_markRead());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final client = Supabase.instance.client;

    final title = (
      widget.profile['display_name'] ??
      widget.profile['username'] ??
      'Conversa'
    ).toString();

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
      ),
      body: Column(
        children: [
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Erro ao carregar mensagens: ${snapshot.error}',
                    ),
                  );
                }

                final rows = snapshot.data ?? [];

                if (rows.isEmpty) {
                  return const Center(
                    child: Text('Nenhuma mensagem ainda.'),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => _refreshMessages(),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: rows.length,
                    itemBuilder: (context, index) {
                      final message = rows[index];

                      final mine =
                          message['sender_id'] ==
                          client.auth.currentUser?.id;

                      return Align(
                        alignment: mine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: mine
                                ? const Color(0xFF63319A)
                                : const Color(0xFF21182D),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(message['content'].toString()),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      decoration: const InputDecoration(
                        hintText: 'Mensagem...',
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  IconButton(
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            Icons.send,
                            color: Color(0xFFB77BFF),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
