import 'package:supabase_flutter/supabase_flutter.dart';

class AdminService {
  AdminService([SupabaseClient? client]):_db=client??Supabase.instance.client;
  final SupabaseClient _db;
  Future<String> currentRole() async {
    final role = await _db.rpc('get_my_admin_role');
    final value = role?.toString() ?? 'user';
    return const {'admin', 'moderator'}.contains(value) ? value : 'user';
  }
  Future<List<Map<String,dynamic>>> users({String query=''}) async {
    var q=_db.from('profiles').select('id,public_id,username,display_name,avatar_url,is_active,role,created_at');
    final term=query.trim();
    if(term.isNotEmpty){final id=int.tryParse(term);q=q.or('username.ilike.%$term%,display_name.ilike.%$term%${id==null?'':',public_id.eq.$id'}');}
    final rows=await q.order('public_id').limit(100);return List<Map<String,dynamic>>.from(rows);
  }
  Future<List<Map<String,dynamic>>> gifts() async=>List<Map<String,dynamic>>.from(await _db.from('gift_catalog').select().order('name'));
  Future<List<Map<String,dynamic>>> cosmetics() async=>List<Map<String,dynamic>>.from(await _db.from('cosmetic_catalog').select().order('name'));
  Future<List<Map<String,dynamic>>> rooms() async=>List<Map<String,dynamic>>.from(await _db.from('rooms').select('id,name,owner_id,is_live,is_archived').eq('is_archived',false).order('created_at',ascending:false).limit(100));
  Future<List<Map<String,dynamic>>> coverRequests() async=>List<Map<String,dynamic>>.from(await _db.from('room_cover_requests').select('id,room_id,owner_id,cover_url,status,created_at').eq('status','pending').order('created_at',ascending:false).limit(100));
  Future<List<Map<String,dynamic>>> reports() async=>List<Map<String,dynamic>>.from(await _db.from('reports').select().order('created_at',ascending:false).limit(100));
  Future<List<Map<String,dynamic>>> audit() async=>List<Map<String,dynamic>>.from(await _db.from('admin_audit_log').select().order('created_at',ascending:false).limit(100));
  Future<List<Map<String,dynamic>>> roles() async=>List<Map<String,dynamic>>.from(await _db.from('user_roles').select('user_id,role,created_at,profiles!user_roles_user_id_fkey(public_id,username,display_name)').order('created_at'));
  Future<Map<String,int>> stats() async {
    final active=await _db.from('profiles').select('id').eq('is_active',true);
    final rooms=await _db.from('rooms').select('id').eq('is_live',true).eq('is_archived',false);
    final gifts=await _db.from('gift_transfers').select('id');
    final tx=await _db.from('wallet_transactions').select('id');
    return {'users':active.length,'rooms':rooms.length,'gifts':gifts.length,'transactions':tx.length};
  }
  Future<void> adjustWallet(int publicId,int amount,String operation,String currency,String reason) async {await _db.rpc('admin_adjust_wallet',params:{'p_target_public_id':publicId,'p_amount':amount,'p_operation':operation,'p_currency':currency,'p_description':reason});}
  Future<Map<String,dynamic>> userDetails(int publicId) async {
    final result=await _db.rpc('admin_get_user_details',params:{'p_target_public_id':publicId});
    return Map<String,dynamic>.from(result as Map);
  }
  Future<void> moderate(int publicId,String action,String reason,{DateTime? expiresAt,bool permanent=false}) async {
    final role=await currentRole();
    if(role=='moderator'){
      if(permanent) throw StateError('Moderadores não podem aplicar suspensão permanente.');
      await _db.rpc('moderator_set_user_moderation',params:{'p_target_public_id':publicId,'p_action':action,'p_reason':reason,'p_expires_at':expiresAt?.toUtc().toIso8601String()});
      return;
    }
    if(role!='admin') throw StateError('Acesso administrativo não autorizado.');
    await _db.rpc('admin_set_user_moderation',params:{'p_target_public_id':publicId,'p_action':action,'p_expires_at':expiresAt?.toUtc().toIso8601String(),'p_permanent':permanent,'p_reason':reason});
  }
  Future<void> setRole(int publicId,String role) async {await _db.rpc('admin_set_user_role',params:{'p_target_public_id':publicId,'p_role':role});}
  Future<void> reviewReport(String id,bool resolve) async {await _db.rpc('admin_review_report',params:{'p_report_id':id,'p_resolve':resolve});}
  Future<void> closeRoom(String id) async {await _db.rpc('admin_close_room',params:{'p_room_id':id});}
  Future<void> removeRoomMember(String roomId,String userId) async {await _db.rpc('admin_remove_room_member',params:{'p_room_id':roomId,'p_target_user_id':userId});}
  Future<void> deleteRoomMessage(String id) async {await _db.rpc('admin_delete_room_message',params:{'p_message_id':id});}
  Future<List<Map<String,dynamic>>> roomMembers(String roomId) async {
    return List<Map<String,dynamic>>.from(await _db.rpc(
      'admin_list_room_members', params:{'p_room_id':roomId},
    ));
  }
  Future<List<Map<String,dynamic>>> roomMessages(String roomId,{int limit=50}) async {
    return List<Map<String,dynamic>>.from(await _db.rpc(
      'admin_list_room_messages', params:{'p_room_id':roomId,'p_limit':limit},
    ));
  }
  Future<void> manageRoomBan({
    required String roomId, required String targetUserId, required String action,
    DateTime? expiresAt, bool permanent=false, String reason='Moderação da sala',
  }) async {
    if(await currentRole()!='admin') throw StateError('Somente o administrador oficial pode gerenciar bloqueios de sala.');
    final normalizedAction=action.trim().toLowerCase();
    if(normalizedAction!='ban'&&normalizedAction!='unban') throw ArgumentError('Ação de bloqueio inválida.');
    final normalizedReason=reason.trim();
    if(normalizedAction=='ban'&&(normalizedReason.length<3||normalizedReason.length>300)) throw ArgumentError('O motivo deve ter entre 3 e 300 caracteres.');
    if(normalizedAction=='ban'&&!permanent&&(expiresAt==null||!expiresAt.isAfter(DateTime.now()))) throw ArgumentError('Informe uma data futura para o bloqueio temporário.');
    await _db.rpc('manage_room_ban',params:{
      'p_room_id':roomId,'p_target_user_id':targetUserId,'p_action':normalizedAction,
      'p_expires_at':expiresAt?.toUtc().toIso8601String(),'p_permanent':permanent,'p_reason':normalizedReason,
    });
  }
  Future<List<Map<String,dynamic>>> roomBans(String roomId) async {
    if(await currentRole()!='admin') throw StateError('Somente o administrador oficial pode consultar os bloqueios da sala.');
    final rows=await _db.from('room_bans').select('id,room_id,user_id,banned_by,reason,is_permanent,expires_at,revoked_at,created_at')
      .eq('room_id',roomId).isFilter('revoked_at',null).order('created_at',ascending:false);
    return List<Map<String,dynamic>>.from(rows);
  }
  Future<void> reviewCover(String id,bool approve) async {await _db.rpc('review_room_cover_request',params:{'p_request_id':id,'p_approve':approve});}
  Future<String> saveGift({String? id, required String name, required int coinPrice, required int diamondReward, String? assetUrl, String? animationKey, required bool isActive}) async {
    if (await currentRole() != 'admin') throw StateError('Somente o administrador oficial pode editar presentes.');
    final result = await _db.rpc('admin_save_gift_catalog', params: {'p_gift_id': id, 'p_name': name.trim(), 'p_coin_price': coinPrice, 'p_diamond_reward': diamondReward, 'p_asset_url': assetUrl, 'p_animation_key': animationKey, 'p_is_active': isActive});
    return result.toString();
  }
  Future<String> publishCosmetic({required String name, required String slot, required String description, required String assetUrl, String? animationKey}) async {
    if (await currentRole() != 'admin') throw StateError('Somente o administrador oficial pode publicar cosméticos.');
    final result = await _db.rpc('publish_cosmetic', params: {'p_name': name.trim(), 'p_slot': slot, 'p_description': description.trim(), 'p_asset_url': assetUrl.trim(), 'p_animation_key': animationKey, 'p_metadata': <String, dynamic>{}, 'p_grant_to_all': false});
    return result.toString();
  }
  Future<void> updateCosmetic(String id, Map<String, dynamic> changes) async {
    if (await currentRole() != 'admin') throw StateError('Somente o administrador oficial pode editar cosméticos.');
    const allowed = {'name', 'slot', 'description', 'asset_url', 'animation_key', 'is_active'};
    if (changes.keys.any((key) => !allowed.contains(key))) throw ArgumentError('Campo de cosmético não permitido.');
    await _db.from('cosmetic_catalog').update({...changes, 'updated_at': DateTime.now().toUtc().toIso8601String()}).eq('id', id);
  }
  Future<void> grantCosmetic(String cosmeticId, int publicId) async {
    if (await currentRole() != 'admin') throw StateError('Operação exclusiva do administrador oficial.');
    await _db.rpc('grant_cosmetic_to_user', params: {'p_cosmetic_id': cosmeticId, 'p_target_public_id': publicId});
  }
  Future<void> grantGift(String giftId, int publicId, int quantity) async {
    if (await currentRole() != 'admin') throw StateError('Operação exclusiva do administrador oficial.');
    await _db.rpc('admin_grant_virtual_gift', params: {'p_gift_id': giftId, 'p_target_public_id': publicId, 'p_quantity': quantity});
  }
  Future<void> setGiftActive(String id,bool active) async {
    if (await currentRole() != 'admin') throw StateError('Acesso exclusivo do administrador oficial.');await _db.from('gift_catalog').update({'is_active':active}).eq('id',id);}
  Future<void> setCosmeticActive(String id,bool active) async {
    if (await currentRole() != 'admin') throw StateError('Acesso exclusivo do administrador oficial.');await _db.from('cosmetic_catalog').update({'is_active':active}).eq('id',id);}
}
