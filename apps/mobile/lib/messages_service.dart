import 'package:supabase_flutter/supabase_flutter.dart';

enum MessageFilter { all, online, frequent, unanswered }

class MessagesService {
  MessagesService([SupabaseClient? client]) : _db = client ?? Supabase.instance.client;
  final SupabaseClient _db;
  String get _uid => _db.auth.currentUser!.id;

  Future<List<Map<String, dynamic>>> load({MessageFilter filter = MessageFilter.all}) async {
    final memberships = await _db.from('conversation_members')
        .select('conversation_id,last_read_at')
        .eq('user_id', _uid);
    final result = <Map<String, dynamic>>[];
    for (final membership in List<Map<String, dynamic>>.from(memberships)) {
      final conversationId = membership['conversation_id'].toString();
      final conversation = await _db.from('conversations').select('id,is_group,title,last_message_at')
          .eq('id', conversationId).maybeSingle();
      if (conversation == null) continue;
      final members = await _db.from('conversation_members').select('user_id')
          .eq('conversation_id', conversationId);
      final otherIds = List<Map<String, dynamic>>.from(members)
          .map((m) => m['user_id'].toString()).where((id) => id != _uid).toList();
      if (otherIds.isEmpty) continue;
      final profiles = await _db.from('profiles').select('id,public_id,username,display_name,avatar_url,is_active')
          .inFilter('id', otherIds);
      if (profiles.isEmpty) continue;
      final profile = Map<String, dynamic>.from(profiles.first);
      final messages = await _db.from('conversation_messages')
          .select('id,content,sender_id,created_at')
          .eq('conversation_id', conversationId).isFilter('deleted_at', null)
          .order('created_at', ascending: false).limit(20);
      final list = List<Map<String, dynamic>>.from(messages);
      final latest = list.isEmpty ? null : list.first;
      final frequent = list.length >= 3;
      final unanswered = latest != null && latest['sender_id'] == _uid;
      var online = false;
      try {
        final presence = await _db.from('room_members').select('user_id')
            .eq('user_id', profile['id']).isFilter('left_at', null)
            .gte('last_seen_at', DateTime.now().toUtc().subtract(const Duration(minutes: 5)).toIso8601String()).limit(1);
        online = presence.isNotEmpty;
      } catch (_) {}
      final row = <String, dynamic>{
        'conversation_id': conversationId, 'conversation': conversation, 'profile': profile,
        'latest': latest, 'message_count': list.length, 'online': online,
        'unanswered': unanswered,
      };
      if (filter == MessageFilter.online && !online) continue;
      if (filter == MessageFilter.frequent && !frequent) continue;
      if (filter == MessageFilter.unanswered && !unanswered) continue;
      result.add(row);
    }
    result.sort((a, b) {
      final at = DateTime.tryParse(a['conversation']['last_message_at']?.toString() ?? '') ?? DateTime(1970);
      final bt = DateTime.tryParse(b['conversation']['last_message_at']?.toString() ?? '') ?? DateTime(1970);
      return bt.compareTo(at);
    });
    return result;
  }
}
