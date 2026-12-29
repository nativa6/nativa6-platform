import 'package:supabase_flutter/supabase_flutter.dart';

/// Backend operations for Nativa6 social features.
class Nativa6SocialService {
  Nativa6SocialService([SupabaseClient? client])
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;
  String get userId => _db.auth.currentUser!.id;

  Future<List<Map<String, dynamic>>> discover({
    String query = '',
    int limit = 30,
  }) async {
    var request = _db
        .from('profiles')
        .select('id,public_id,username,display_name,avatar_url,bio,country')
        .eq('is_active', true)
        .neq('id', userId);
    final term = query.trim();
    if (term.isNotEmpty && RegExp(r'^[0-9]+
  }

  Future<void> sendFriendRequest(String receiverId) async {
    await _db.rpc('request_friend', params: {'p_receiver_id': receiverId});
  }

  Future<List<Map<String, dynamic>>> incomingRequests() async {
    final rows = await _db
        .from('friend_requests')
        .select('id,sender_id,created_at,profiles!friend_requests_sender_id_fkey(id,public_id,username,display_name,avatar_url)')
        .eq('receiver_id', userId)
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> respondFriendRequest(
    String requestId, {
    required bool accept,
  }) async {
    await _db.rpc('respond_friend_request', params: {
      'p_request_id': requestId,
      'p_accept': accept,
    });
  }

  Future<List<Map<String, dynamic>>> friends() async {
    final rows = await _db
        .from('friendships')
        .select('friend_id,created_at,profiles!friendships_friend_id_fkey(id,public_id,username,display_name,avatar_url)')
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> followersOf(String profileId) async {
    final rows = await _db.from('follows')
        .select('follower_id,profiles!follows_follower_id_fkey(id,public_id,username,display_name,avatar_url)')
        .eq('following_id', profileId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> followingOf(String profileId) async {
    final rows = await _db.from('follows')
        .select('following_id,profiles!follows_following_id_fkey(id,public_id,username,display_name,avatar_url)')
        .eq('follower_id', profileId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> profileVisitors() async {
    final rows = await _db.from('profile_visits')
        .select('visitor_id,visited_at,profiles!profile_visits_visitor_id_fkey(id,public_id,username,display_name,avatar_url)')
        .eq('profile_id', userId)
        .neq('visitor_id', userId)
        .order('visited_at', ascending: false)
        .limit(100);
    final seen = <String>{};
    return List<Map<String, dynamic>>.from(rows)
        .where((row) => seen.add(row['visitor_id'].toString())).toList();
  }

  Future<void> registerProfileVisit(String profileId) async {
    if (profileId == userId) return;
    await _db.from('profile_visits').insert({
      'profile_id': profileId,
      'visitor_id': userId,
    });
  }

  Future<String> openConversation(String otherUserId) async {
    final result = await _db.rpc(
      'open_direct_conversation',
      params: {'p_other_user': otherUserId},
    );
    return result.toString();
  }

  Future<List<Map<String, dynamic>>> conversations() async {
    final rows = await _db
        .from('conversation_members')
        .select('conversation_id,joined_at,conversations!inner(id,is_group,title,last_message_at)')
        .eq('user_id', userId);
    final result = List<Map<String, dynamic>>.from(rows);
    result.sort((a, b) {
      final aConversation = a['conversations'] as Map<String, dynamic>? ?? {};
      final bConversation = b['conversations'] as Map<String, dynamic>? ?? {};
      final aTime = DateTime.tryParse(aConversation['last_message_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = DateTime.tryParse(bConversation['last_message_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bTime.compareTo(aTime);
    });
    return result;
  }

  Future<List<Map<String, dynamic>>> messages(String conversationId) async {
    final rows = await _db
        .from('conversation_messages')
        .select('id,content,sender_id,created_at,message_type,profiles!conversation_messages_sender_id_fkey(username,avatar_url)')
        .eq('conversation_id', conversationId)
        .isFilter('deleted_at', null)
        .order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> sendMessage(String conversationId, String content) async {
    final message = content.trim();
    if (message.isEmpty || message.length > 5000) {
      throw ArgumentError('Mensagem deve ter entre 1 e 5000 caracteres.');
    }
    await _db.from('conversation_messages').insert({
      'conversation_id': conversationId,
      'sender_id': userId,
      'content': message,
    });
    // The database trigger updates conversations.last_message_at securely.
    // The client intentionally does not UPDATE conversations directly because
    // members have read-only access to that table.
  }

  Future<void> likePost(String postId) async {
    await _db.from('post_likes').upsert(
      {'post_id': postId, 'user_id': userId},
      onConflict: 'post_id,user_id',
    );
  }

  Future<void> unlikePost(String postId) async {
    await _db
        .from('post_likes')
        .delete()
        .eq('post_id', postId)
        .eq('user_id', userId);
  }

  Future<void> commentPost(String postId, String content) async {
    final message = content.trim();
    if (message.isEmpty || message.length > 2000) {
      throw ArgumentError('Comentário deve ter entre 1 e 2000 caracteres.');
    }
    await _db.from('post_comments').insert({
      'post_id': postId,
      'user_id': userId,
      'content': message,
    });
  }

  Future<List<Map<String, dynamic>>> comments(String postId) async {
    final rows = await _db
        .from('post_comments')
        .select('id,content,created_at,profiles!post_comments_user_id_fkey(username,avatar_url)')
        .eq('post_id', postId)
        .order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> notifications() async {
    final rows = await _db
        .from('notifications')
        .select('id,kind,title,body,is_read,created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(100);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> markNotificationRead(String id) async {
    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('id', id)
        .eq('user_id', userId);
  }

  Future<void> markAllNotificationsRead() async {
    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  Future<Map<String, dynamic>> wallet() async {
    return await _db
        .from('wallets')
        .select('balance,diamonds,updated_at')
        .eq('user_id', userId)
        .single();
  }

  Future<List<Map<String, dynamic>>> walletHistory() async {
    final rows = await _db
        .from('wallet_transactions')
        .select('id,type,amount,currency,status,description,created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(100);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> inventory() async {
    final rows = await _db
        .from('user_inventory')
        .select('quantity,gift_catalog!inner(id,name,asset_url,coin_price,animation_key)')
        .eq('user_id', userId)
        .order('updated_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> giftCatalog() async {
    final rows = await _db
        .from('gift_catalog')
        .select('id,name,asset_url,coin_price,diamond_reward,animation_key')
        .eq('is_active', true)
        .order('coin_price');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> sendGift(
    String receiverId,
    String giftId, {
    int quantity = 1,
  }) async {
    if (quantity < 1 || quantity > 100) {
      throw ArgumentError('Quantidade de presentes inválida.');
    }
    await _db.rpc('send_virtual_gift', params: {
      'p_receiver_id': receiverId,
      'p_gift_id': giftId,
      'p_quantity': quantity,
    });
  }

  Future<Map<String, dynamic>> settings() async {
    return await _db
        .from('user_settings')
        .upsert({'user_id': userId}, onConflict: 'user_id')
        .select(
          'profile_visibility,allow_friend_requests,allow_messages,push_enabled',
        )
        .single();
  }

  Future<void> updateSettings(Map<String, dynamic> values) async {
    const allowed = {
      'profile_visibility',
      'allow_friend_requests',
      'allow_messages',
      'push_enabled',
    };
    final safe = Map<String, dynamic>.fromEntries(
      values.entries.where((entry) => allowed.contains(entry.key)),
    );
    await _db.from('user_settings').upsert(
      {'user_id': userId, ...safe},
      onConflict: 'user_id',
    );
  }
}

/// Configuration boundary for later audio-provider credentials.
class AudioProviderStatus {
  const AudioProviderStatus({
    required this.provider,
    required this.enabled,
    this.endpoint,
  });

  final String provider;
  final bool enabled;
  final String? endpoint;

  factory AudioProviderStatus.fromJson(Map<String, dynamic> json) {
    return AudioProviderStatus(
      provider: json['provider']?.toString() ?? 'unconfigured',
      enabled: json['enabled'] == true,
      endpoint: json['endpoint']?.toString(),
    );
  }

  bool get ready =>
      enabled &&
      endpoint != null &&
      endpoint!.isNotEmpty &&
      provider != 'unconfigured';
}

/// Payment checkout is handled by a trusted backend function.
abstract interface class PaymentProviderAdapter {
  Future<Uri> createCheckout({
    required int packageId,
    required String idempotencyKey,
  });
}
).hasMatch(term)) {
      // Public IDs are numeric and must be matched as numbers, not as text.
      // This avoids PostgREST OR-filter parsing issues for short IDs such as "2".
      final exact = await _db
          .from('profiles')
          .select('id,public_id,username,display_name,avatar_url,bio,country')
          .eq('is_active', true)
          .neq('id', userId)
          .eq('public_id', int.parse(term))
          .limit(1);
      if (exact.isNotEmpty) return List<Map<String, dynamic>>.from(exact);
      request = request.or(
        'username.ilike.%$term%,display_name.ilike.%$term%',
      );
    } else if (term.isNotEmpty) {
      request = request.or(
        'username.ilike.%$term%,display_name.ilike.%$term%',
      );
    }
    final rows = await request
        .order('created_at', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> sendFriendRequest(String receiverId) async {
    await _db.rpc('request_friend', params: {'p_receiver_id': receiverId});
  }

  Future<List<Map<String, dynamic>>> incomingRequests() async {
    final rows = await _db
        .from('friend_requests')
        .select('id,sender_id,created_at,profiles!friend_requests_sender_id_fkey(username,display_name,avatar_url)')
        .eq('receiver_id', userId)
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> respondFriendRequest(
    String requestId, {
    required bool accept,
  }) async {
    await _db.rpc('respond_friend_request', params: {
      'p_request_id': requestId,
      'p_accept': accept,
    });
  }

  Future<List<Map<String, dynamic>>> friends() async {
    final rows = await _db
        .from('friendships')
        .select('friend_id,created_at,profiles!friendships_friend_id_fkey(id,username,display_name,avatar_url)')
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> followersOf(String profileId) async {
    final rows = await _db.from('follows')
        .select('follower_id,profiles!follows_follower_id_fkey(id,public_id,username,display_name,avatar_url)')
        .eq('following_id', profileId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> followingOf(String profileId) async {
    final rows = await _db.from('follows')
        .select('following_id,profiles!follows_following_id_fkey(id,public_id,username,display_name,avatar_url)')
        .eq('follower_id', profileId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> profileVisitors() async {
    final rows = await _db.from('profile_visits')
        .select('visitor_id,visited_at,profiles!profile_visits_visitor_id_fkey(id,public_id,username,display_name,avatar_url)')
        .eq('profile_id', userId)
        .neq('visitor_id', userId)
        .order('visited_at', ascending: false)
        .limit(100);
    final seen = <String>{};
    return List<Map<String, dynamic>>.from(rows)
        .where((row) => seen.add(row['visitor_id'].toString())).toList();
  }

  Future<void> registerProfileVisit(String profileId) async {
    if (profileId == userId) return;
    await _db.from('profile_visits').insert({
      'profile_id': profileId,
      'visitor_id': userId,
    });
  }

  Future<String> openConversation(String otherUserId) async {
    final result = await _db.rpc(
      'open_direct_conversation',
      params: {'p_other_user': otherUserId},
    );
    return result.toString();
  }

  Future<List<Map<String, dynamic>>> conversations() async {
    final rows = await _db
        .from('conversation_members')
        .select('conversation_id,joined_at,conversations!inner(id,is_group,title,last_message_at)')
        .eq('user_id', userId);
    final result = List<Map<String, dynamic>>.from(rows);
    result.sort((a, b) {
      final aConversation = a['conversations'] as Map<String, dynamic>? ?? {};
      final bConversation = b['conversations'] as Map<String, dynamic>? ?? {};
      final aTime = DateTime.tryParse(aConversation['last_message_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = DateTime.tryParse(bConversation['last_message_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bTime.compareTo(aTime);
    });
    return result;
  }

  Future<List<Map<String, dynamic>>> messages(String conversationId) async {
    final rows = await _db
        .from('conversation_messages')
        .select('id,content,sender_id,created_at,message_type,profiles!conversation_messages_sender_id_fkey(username,avatar_url)')
        .eq('conversation_id', conversationId)
        .isFilter('deleted_at', null)
        .order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> sendMessage(String conversationId, String content) async {
    final message = content.trim();
    if (message.isEmpty || message.length > 5000) {
      throw ArgumentError('Mensagem deve ter entre 1 e 5000 caracteres.');
    }
    await _db.from('conversation_messages').insert({
      'conversation_id': conversationId,
      'sender_id': userId,
      'content': message,
    });
    // The database trigger updates conversations.last_message_at securely.
    // The client intentionally does not UPDATE conversations directly because
    // members have read-only access to that table.
  }

  Future<void> likePost(String postId) async {
    await _db.from('post_likes').upsert(
      {'post_id': postId, 'user_id': userId},
      onConflict: 'post_id,user_id',
    );
  }

  Future<void> unlikePost(String postId) async {
    await _db
        .from('post_likes')
        .delete()
        .eq('post_id', postId)
        .eq('user_id', userId);
  }

  Future<void> commentPost(String postId, String content) async {
    final message = content.trim();
    if (message.isEmpty || message.length > 2000) {
      throw ArgumentError('Comentário deve ter entre 1 e 2000 caracteres.');
    }
    await _db.from('post_comments').insert({
      'post_id': postId,
      'user_id': userId,
      'content': message,
    });
  }

  Future<List<Map<String, dynamic>>> comments(String postId) async {
    final rows = await _db
        .from('post_comments')
        .select('id,content,created_at,profiles!post_comments_user_id_fkey(username,avatar_url)')
        .eq('post_id', postId)
        .order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> notifications() async {
    final rows = await _db
        .from('notifications')
        .select('id,kind,title,body,is_read,created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(100);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> markNotificationRead(String id) async {
    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('id', id)
        .eq('user_id', userId);
  }

  Future<void> markAllNotificationsRead() async {
    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  Future<Map<String, dynamic>> wallet() async {
    return await _db
        .from('wallets')
        .select('balance,diamonds,updated_at')
        .eq('user_id', userId)
        .single();
  }

  Future<List<Map<String, dynamic>>> walletHistory() async {
    final rows = await _db
        .from('wallet_transactions')
        .select('id,type,amount,currency,status,description,created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(100);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> inventory() async {
    final rows = await _db
        .from('user_inventory')
        .select('quantity,gift_catalog!inner(id,name,asset_url,coin_price,animation_key)')
        .eq('user_id', userId)
        .order('updated_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> giftCatalog() async {
    final rows = await _db
        .from('gift_catalog')
        .select('id,name,asset_url,coin_price,diamond_reward,animation_key')
        .eq('is_active', true)
        .order('coin_price');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> sendGift(
    String receiverId,
    String giftId, {
    int quantity = 1,
  }) async {
    if (quantity < 1 || quantity > 100) {
      throw ArgumentError('Quantidade de presentes inválida.');
    }
    await _db.rpc('send_virtual_gift', params: {
      'p_receiver_id': receiverId,
      'p_gift_id': giftId,
      'p_quantity': quantity,
    });
  }

  Future<Map<String, dynamic>> settings() async {
    return await _db
        .from('user_settings')
        .upsert({'user_id': userId}, onConflict: 'user_id')
        .select(
          'profile_visibility,allow_friend_requests,allow_messages,push_enabled',
        )
        .single();
  }

  Future<void> updateSettings(Map<String, dynamic> values) async {
    const allowed = {
      'profile_visibility',
      'allow_friend_requests',
      'allow_messages',
      'push_enabled',
    };
    final safe = Map<String, dynamic>.fromEntries(
      values.entries.where((entry) => allowed.contains(entry.key)),
    );
    await _db.from('user_settings').upsert(
      {'user_id': userId, ...safe},
      onConflict: 'user_id',
    );
  }
}

/// Configuration boundary for later audio-provider credentials.
class AudioProviderStatus {
  const AudioProviderStatus({
    required this.provider,
    required this.enabled,
    this.endpoint,
  });

  final String provider;
  final bool enabled;
  final String? endpoint;

  factory AudioProviderStatus.fromJson(Map<String, dynamic> json) {
    return AudioProviderStatus(
      provider: json['provider']?.toString() ?? 'unconfigured',
      enabled: json['enabled'] == true,
      endpoint: json['endpoint']?.toString(),
    );
  }

  bool get ready =>
      enabled &&
      endpoint != null &&
      endpoint!.isNotEmpty &&
      provider != 'unconfigured';
}

/// Payment checkout is handled by a trusted backend function.
abstract interface class PaymentProviderAdapter {
  Future<Uri> createCheckout({
    required int packageId,
    required String idempotencyKey,
  });
}
