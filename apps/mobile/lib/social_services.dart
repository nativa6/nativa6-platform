import 'package:supabase_flutter/supabase_flutter.dart';

/// Backend operations for Nativa6 social features. All sensitive balance changes
/// are delegated to PostgreSQL functions; the mobile client never edits balances.
class Nativa6SocialService {
  Nativa6SocialService([SupabaseClient? client]) : _db = client ?? Supabase.instance.client;
  final SupabaseClient _db;
  String get userId => _db.auth.currentUser!.id;

  Future<List<Map<String, dynamic>>> discover({String query = '', int limit = 30}) async {
    var request = _db.from('profiles').select('id,public_id,username,display_name,avatar_url,bio,country')
      .eq('is_active', true).neq('id', userId);
    final term = query.trim();
    if (term.isNotEmpty) {
      if (RegExp(r'^[0-9]+$').hasMatch(term)) {
        request = request.or('username.ilike.%$term%,display_name.ilike.%$term%,public_id.eq.$term');
      } else {
        request = request.or('username.ilike.%$term%,display_name.ilike.%$term%');
      }
    }
    return List<Map<String, dynamic>>.from(await request.order('created_at', ascending: false).limit(limit));
  }

  Future<void> sendFriendRequest(String receiverId) async {
    await _db.rpc('request_friend', params: {'p_receiver_id': receiverId});
  }

  Future<List<Map<String, dynamic>>> incomingRequests() async =>
    List<Map<String, dynamic>>.from(await _db.from('friend_requests')
      .select('id,sender_id,created_at,profiles!friend_requests_sender_id_fkey(username,display_name,avatar_url)')
      .eq('receiver_id', userId).eq('status', 'pending').order('created_at', ascending: false));

  Future<void> respondFriendRequest(String requestId, {required bool accept}) async {
    await _db.rpc('respond_friend_request', params: {'p_request_id': requestId, 'p_accept': accept});
  }

  Future<List<Map<String, dynamic>>> friends() async =>
    List<Map<String, dynamic>>.from(await _db.from('friendships')
      .select('friend_id,created_at,profiles!friendships_friend_id_fkey(id,username,display_name,avatar_url)')
      .eq('user_id', userId).order('created_at', ascending: false));

  Future<String> openConversation(String otherUserId) async =>
    (await _db.rpc('open_direct_conversation', params: {'p_other_user': otherUserId})).toString();

  Future<List<Map<String, dynamic>>> conversations() async =>
    List<Map<String, dynamic>>.from(await _db.from('conversation_members')
      .select('conversation_id,joined_at,conversations!inner(id,is_group,title,last_message_at)')
      .eq('user_id', userId).order('joined_at', ascending: false));

  Future<List<Map<String, dynamic>>> messages(String conversationId) async =>
    List<Map<String, dynamic>>.from(await _db.from('conversation_messages')
      .select('id,content,sender_id,created_at,message_type,profiles!conversation_messages_sender_id_fkey(username,avatar_url)')
      .eq('conversation_id', conversationId).isFilter('deleted_at', null).order('created_at'));

  Future<void> sendMessage(String conversationId, String content) async {
    final text = content.trim();
    if (text.isEmpty || text.length > 5000) throw ArgumentError('Mensagem deve ter entre 1 e 5000 caracteres.');
    await _db.from('conversation_messages').insert({
      'conversation_id': conversationId, 'sender_id': userId, 'content': text,
    });
    await _db.from('conversations').update({'last_message_at': DateTime.now().toUtc().toIso8601String()}).eq('id', conversationId);
  }

  Future<void> likePost(String postId) async {
    await _db.from('post_likes').upsert({'post_id': postId, 'user_id': userId}, onConflict: 'post_id,user_id');
  }

  Future<void> unlikePost(String postId) async {
    await _db.from('post_likes').delete().eq('post_id', postId).eq('user_id', userId);
  }

  Future<void> commentPost(String postId, String content) async {
    await _db.from('post_comments').insert({'post_id': postId, 'user_id': userId, 'content': content.trim()});
  }

  Future<List<Map<String, dynamic>>> comments(String postId) async =>
    List<Map<String, dynamic>>.from(await _db.from('post_comments')
      .select('id,content,created_at,profiles!post_comments_user_id_fkey(username,avatar_url)')
      .eq('post_id', postId).order('created_at'));

  Future<List<Map<String, dynamic>>> notifications() async =>
    List<Map<String, dynamic>>.from(await _db.from('notifications')
      .select('id,kind,title,body,is_read,created_at').eq('user_id', userId).order('created_at', ascending: false).limit(100));

  Future<void> markNotificationRead(String id) async {
    await _db.from('notifications').update({'is_read': true}).eq('id', id).eq('user_id', userId);
  }

  Future<Map<String, dynamic>> wallet() async =>
    await _db.from('wallets').select('balance,diamonds,updated_at').eq('user_id', userId).single();

  Future<List<Map<String, dynamic>>> walletHistory() async =>
    List<Map<String, dynamic>>.from(await _db.from('wallet_transactions')
      .select('id,type,amount,currency,status,description,created_at').eq('user_id', userId)
      .order('created_at', ascending: false).limit(100));

  Future<List<Map<String, dynamic>>> inventory() async =>
    List<Map<String, dynamic>>.from(await _db.from('user_inventory')
      .select('quantity,gift_catalog!inner(id,name,asset_url,coin_price,animation_key)')
      .eq('user_id', userId).order('updated_at', ascending: false));

  Future<List<Map<String, dynamic>>> giftCatalog() async =>
    List<Map<String, dynamic>>.from(await _db.from('gift_catalog')
      .select('id,name,asset_url,coin_price,diamond_reward,animation_key').eq('is_active', true).order('coin_price'));

  Future<void> sendGift(String receiverId, String giftId, {int quantity = 1}) async {
    await _db.rpc('send_virtual_gift', params: {
      'p_receiver_id': receiverId, 'p_gift_id': giftId, 'p_quantity': quantity,
    });
  }

  Future<Map<String, dynamic>> settings() async =>
    await _db.from('user_settings').upsert({'user_id': userId}, onConflict: 'user_id')
      .select('profile_visibility,allow_friend_requests,allow_messages,push_enabled').single();

  Future<void> updateSettings(Map<String, dynamic> values) async {
    const allowed = {'profile_visibility','allow_friend_requests','allow_messages','push_enabled'};
    final safe = Map<String, dynamic>.fromEntries(values.entries.where((e) => allowed.contains(e.key)));
    await _db.from('user_settings').upsert({'user_id': userId, ...safe}, onConflict: 'user_id');
  }
}

/// Configuration boundary for later provider credentials. No fake token is issued.
class AudioProviderStatus {
  const AudioProviderStatus({required this.provider, required this.enabled, this.endpoint});
  final String provider;
  final bool enabled;
  final String? endpoint;
  factory AudioProviderStatus.fromJson(Map<String, dynamic> json) => AudioProviderStatus(
    provider: json['provider']?.toString() ?? 'unconfigured',
    enabled: json['enabled'] == true,
    endpoint: json['endpoint']?.toString(),
  );
  bool get ready => enabled && endpoint != null && endpoint!.isNotEmpty && provider != 'unconfigured';
}

/// Mercado Pago is intentionally a backend-only adapter. Mobile app only starts
/// a checkout request after a trusted Edge Function has been deployed.
abstract interface class PaymentProviderAdapter {
  Future<Uri> createCheckout({required int packageId, required String idempotencyKey});
}
).hasMatch(term)) {
        request = request.or('username.ilike.%$term%,display_name.ilike.%$term%,public_id.eq.$term');
      } else {
        request = request.or('username.ilike.%$term%,display_name.ilike.%$term%');
      }
    }
    return List<Map<String, dynamic>>.from(await request.order('created_at', ascending: false).limit(limit));
  }

  Future<void> sendFriendRequest(String receiverId) async {
    await _db.rpc('request_friend', params: {'p_receiver_id': receiverId});
  }

  Future<List<Map<String, dynamic>>> incomingRequests() async =>
    List<Map<String, dynamic>>.from(await _db.from('friend_requests')
      .select('id,sender_id,created_at,profiles!friend_requests_sender_id_fkey(username,display_name,avatar_url)')
      .eq('receiver_id', userId).eq('status', 'pending').order('created_at', ascending: false));

  Future<void> respondFriendRequest(String requestId, {required bool accept}) async {
    await _db.rpc('respond_friend_request', params: {'p_request_id': requestId, 'p_accept': accept});
  }

  Future<List<Map<String, dynamic>>> friends() async =>
    List<Map<String, dynamic>>.from(await _db.from('friendships')
      .select('friend_id,created_at,profiles!friendships_friend_id_fkey(id,username,display_name,avatar_url)')
      .eq('user_id', userId).order('created_at', ascending: false));

  Future<String> openConversation(String otherUserId) async =>
    (await _db.rpc('open_direct_conversation', params: {'p_other_user': otherUserId})).toString();

  Future<List<Map<String, dynamic>>> conversations() async =>
    List<Map<String, dynamic>>.from(await _db.from('conversation_members')
      .select('conversation_id,joined_at,conversations!inner(id,is_group,title,last_message_at)')
      .eq('user_id', userId).order('joined_at', ascending: false));

  Future<List<Map<String, dynamic>>> messages(String conversationId) async =>
    List<Map<String, dynamic>>.from(await _db.from('conversation_messages')
      .select('id,content,sender_id,created_at,message_type,profiles!conversation_messages_sender_id_fkey(username,avatar_url)')
      .eq('conversation_id', conversationId).isFilter('deleted_at', null).order('created_at'));

  Future<void> sendMessage(String conversationId, String content) async {
    final text = content.trim();
    if (text.isEmpty || text.length > 5000) throw ArgumentError('Mensagem deve ter entre 1 e 5000 caracteres.');
    await _db.from('conversation_messages').insert({
      'conversation_id': conversationId, 'sender_id': userId, 'content': text,
    });
    await _db.from('conversations').update({'last_message_at': DateTime.now().toUtc().toIso8601String()}).eq('id', conversationId);
  }

  Future<void> likePost(String postId) async {
    await _db.from('post_likes').upsert({'post_id': postId, 'user_id': userId}, onConflict: 'post_id,user_id');
  }

  Future<void> unlikePost(String postId) async {
    await _db.from('post_likes').delete().eq('post_id', postId).eq('user_id', userId);
  }

  Future<void> commentPost(String postId, String content) async {
    await _db.from('post_comments').insert({'post_id': postId, 'user_id': userId, 'content': content.trim()});
  }

  Future<List<Map<String, dynamic>>> comments(String postId) async =>
    List<Map<String, dynamic>>.from(await _db.from('post_comments')
      .select('id,content,created_at,profiles!post_comments_user_id_fkey(username,avatar_url)')
      .eq('post_id', postId).order('created_at'));

  Future<List<Map<String, dynamic>>> notifications() async =>
    List<Map<String, dynamic>>.from(await _db.from('notifications')
      .select('id,kind,title,body,is_read,created_at').eq('user_id', userId).order('created_at', ascending: false).limit(100));

  Future<void> markNotificationRead(String id) async {
    await _db.from('notifications').update({'is_read': true}).eq('id', id).eq('user_id', userId);
  }

  Future<Map<String, dynamic>> wallet() async =>
    await _db.from('wallets').select('balance,diamonds,updated_at').eq('user_id', userId).single();

  Future<List<Map<String, dynamic>>> walletHistory() async =>
    List<Map<String, dynamic>>.from(await _db.from('wallet_transactions')
      .select('id,type,amount,currency,status,description,created_at').eq('user_id', userId)
      .order('created_at', ascending: false).limit(100));

  Future<List<Map<String, dynamic>>> inventory() async =>
    List<Map<String, dynamic>>.from(await _db.from('user_inventory')
      .select('quantity,gift_catalog!inner(id,name,asset_url,coin_price,animation_key)')
      .eq('user_id', userId).order('updated_at', ascending: false));

  Future<List<Map<String, dynamic>>> giftCatalog() async =>
    List<Map<String, dynamic>>.from(await _db.from('gift_catalog')
      .select('id,name,asset_url,coin_price,diamond_reward,animation_key').eq('is_active', true).order('coin_price'));

  Future<void> sendGift(String receiverId, String giftId, {int quantity = 1}) async {
    await _db.rpc('send_virtual_gift', params: {
      'p_receiver_id': receiverId, 'p_gift_id': giftId, 'p_quantity': quantity,
    });
  }

  Future<Map<String, dynamic>> settings() async =>
    await _db.from('user_settings').upsert({'user_id': userId}, onConflict: 'user_id')
      .select('profile_visibility,allow_friend_requests,allow_messages,push_enabled').single();

  Future<void> updateSettings(Map<String, dynamic> values) async {
    const allowed = {'profile_visibility','allow_friend_requests','allow_messages','push_enabled'};
    final safe = Map<String, dynamic>.fromEntries(values.entries.where((e) => allowed.contains(e.key)));
    await _db.from('user_settings').upsert({'user_id': userId, ...safe}, onConflict: 'user_id');
  }
}

/// Configuration boundary for later provider credentials. No fake token is issued.
class AudioProviderStatus {
  const AudioProviderStatus({required this.provider, required this.enabled, this.endpoint});
  final String provider;
  final bool enabled;
  final String? endpoint;
  factory AudioProviderStatus.fromJson(Map<String, dynamic> json) => AudioProviderStatus(
    provider: json['provider']?.toString() ?? 'unconfigured',
    enabled: json['enabled'] == true,
    endpoint: json['endpoint']?.toString(),
  );
  bool get ready => enabled && endpoint != null && endpoint!.isNotEmpty && provider != 'unconfigured';
}

/// Mercado Pago is intentionally a backend-only adapter. Mobile app only starts
/// a checkout request after a trusted Edge Function has been deployed.
abstract interface class PaymentProviderAdapter {
  Future<Uri> createCheckout({required int packageId, required String idempotencyKey});
}
