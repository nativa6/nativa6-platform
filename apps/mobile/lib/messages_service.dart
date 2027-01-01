import 'package:supabase_flutter/supabase_flutter.dart';

enum MessageFilter {
  all('all', 'Todas'),
  unread('unread', 'Não lidas'),
  unanswered('unanswered', 'Não respondidas'),
  groups('groups', 'Grupos'),
  direct('direct', 'Diretas');

  const MessageFilter(this.value, this.label);

  final String value;
  final String label;
}

class MessagesService {
  MessagesService([SupabaseClient? client])
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  Future<List<Map<String, dynamic>>> load({
    MessageFilter filter = MessageFilter.all,
    String? search,
    int limit = 100,
    int offset = 0,
  }) async {
    final normalizedSearch = search?.trim() ?? '';

    final response = await _db.rpc(
      'list_my_message_conversations',
      params: {
        'p_filter': filter.value,
        'p_search': normalizedSearch.isEmpty ? null : normalizedSearch,
        'p_limit': limit,
        'p_offset': offset,
      },
    );

    return List<Map<String, dynamic>>.from(response as List);
  }

  Future<void> markRead(String conversationId) async {
    await _db.rpc(
      'mark_conversation_read',
      params: {
        'p_conversation_id': conversationId,
      },
    );
  }
}
