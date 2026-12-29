// ignore_for_file: deprecated_member_use, unnecessary_brace_in_string_interps

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' hide ConnectionState;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'cosmetic_frame.dart';

class VoiceRoomPage extends StatefulWidget {
  const VoiceRoomPage({super.key,required this.roomId,required this.roomName});
  final String roomId,roomName;
  @override State<VoiceRoomPage> createState()=>_VoiceRoomPageState();
}
class _VoiceRoomPageState extends State<VoiceRoomPage>{
  Room? _room; bool _connecting=false,_connected=false,_muted=true,_leaving=false,_canPublish=true; String? _error; int _chairs=8; Set<int> _lockedSeats=<int>{}; bool _canManageSeats=false;
  late Future<List<Map<String,dynamic>>> _members,_times,_contributors;
  RealtimeChannel? _membersChannel;
  RealtimeChannel? _cosmeticsChannel;
  Timer? _entryEffectTimer;
  String? _entryEffectUrl;
  String? _entryDisplayName;
  int _entryEffectSequence = 0;
  SupabaseClient get db=>Supabase.instance.client; String get uid=>db.auth.currentUser!.id;
  @override void initState(){
    super.initState();
    _refresh();
    _connect();
    final channel=db.channel('voice-room-members-${widget.roomId}');
    channel.onPostgresChanges(
      event:PostgresChangeEvent.all,
      schema:'public',
      table:'room_members',
      filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'room_id',value:widget.roomId),
      callback:(payload){
        if(!mounted)return;
        setState(_refresh);
        if(payload.eventType==PostgresChangeEvent.insert){
          final joinedUserId=payload.newRecord['user_id']?.toString();
          if(joinedUserId!=null&&joinedUserId.isNotEmpty){
            unawaited(_showRoomEntry(joinedUserId));
          }
        }
      },
    ).subscribe();
    _membersChannel=channel;
    // Atualiza molduras e efeitos sem exigir que a pessoa saia e entre novamente.
    final cosmeticsChannel = db.channel('voice-room-cosmetics-${widget.roomId}')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'user_equipped_cosmetics',
        callback: (_) {
          if (mounted) setState(_refresh);
        },
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'cosmetic_catalog',
        callback: (_) {
          if (mounted) setState(_refresh);
        },
      )
      .subscribe();
    _cosmeticsChannel = cosmeticsChannel;
    // O evento INSERT da própria entrada pode ocorrer antes da assinatura realtime.
    unawaited(_showRoomEntry(uid));
  }
  void _refresh(){
    _members=_loadMembers();
    _times=_loadTimes();
    _contributors=db.from('room_contributions').select('user_id,contributed_coins,profiles!room_contributions_user_id_fkey(username,avatar_url)').eq('room_id',widget.roomId).order('contributed_coins',ascending:false).limit(10);
    unawaited(_loadRoomSettings());
  }

  Future<void> _loadRoomSettings() async {
    try {
      final r=await db.from('rooms').select('chair_count,locked_seats,owner_id').eq('id',widget.roomId).maybeSingle();
      if(!mounted||r==null)return;
      final role=await db.from('room_members').select('role').eq('room_id',widget.roomId).eq('user_id',uid).isFilter('left_at',null).maybeSingle();
      if(!mounted)return;
      setState((){
        _chairs=(r['chair_count'] as num?)?.toInt()??8;
        _lockedSeats=Set<int>.from((r['locked_seats'] as List? ?? []).map((x)=>(x as num).toInt()));
        _canManageSeats=r['owner_id']==uid||role?['role']=='moderator';
      });
    } catch (_) {
      // A falha ao carregar as configurações não deve derrubar a sala.
    }
  }

  Future<List<Map<String,dynamic>>> _loadMembers() async {
    final rows=await db.from('room_members')
      .select('user_id,seat_number,mic_muted,is_silenced,profiles!room_members_user_id_fkey(username,display_name,avatar_url)')
      .eq('room_id',widget.roomId)
      .isFilter('left_at',null)
      .order('joined_at');
    final members=List<Map<String,dynamic>>.from(rows);
    if(members.isEmpty)return members;

    final userIds=members.map((m)=>m['user_id'].toString()).toList();
    List<Map<String,dynamic>> equippedRows=[];
    try {
      equippedRows=List<Map<String,dynamic>>.from(await db.from('user_equipped_cosmetics')
        .select('user_id,slot,cosmetic_catalog!user_equipped_cosmetics_cosmetic_id_fkey(asset_url,animation_key)')
        .inFilter('user_id',userIds)
        .eq('is_active',true));
    } catch (_) {
      // Falha ao buscar cosméticos nunca deve impedir a entrada ou as cadeiras da sala.
      return members;
    }
    final byUser=<String,Map<String,dynamic>>{};
    for(final row in List<Map<String,dynamic>>.from(equippedRows)){
      final userId=row['user_id'].toString();
      final slot=row['slot'].toString();
      final catalog=row['cosmetic_catalog'];
      if(catalog is Map){
        byUser.putIfAbsent(userId,()=>{})[slot]=Map<String,dynamic>.from(catalog);
      }
    }
    for(final member in members){
      member['equipped_cosmetics']=byUser[member['user_id'].toString()]??<String,dynamic>{};
    }
    return members;
  }

  Future<void> _showRoomEntry(String userId) async {
    try {
      final results=await Future.wait<dynamic>([
        db.from('user_equipped_cosmetics')
          .select('cosmetic_catalog!user_equipped_cosmetics_cosmetic_id_fkey(asset_url)')
          .eq('user_id',userId)
          .eq('slot','entry_effect')
          .eq('is_active',true)
          .maybeSingle(),
        db.from('profiles').select('display_name,username').eq('id',userId).maybeSingle(),
      ]);
      final equipped=results[0];
      final catalog=equipped is Map ? equipped['cosmetic_catalog'] : null;
      final assetUrl=catalog is Map ? catalog['asset_url']?.toString() : null;
      if(assetUrl==null||assetUrl.trim().isEmpty||!mounted)return;
      final profile=results[1] is Map ? Map<String,dynamic>.from(results[1] as Map) : <String,dynamic>{};
      final displayName=(profile['display_name']??profile['username']??'Alguém').toString();
      _entryEffectTimer?.cancel();
      setState((){
        _entryEffectUrl=assetUrl;
        _entryDisplayName=displayName;
        _entryEffectSequence++;
      });
      _entryEffectTimer=Timer(const Duration(seconds:3),(){
        if(mounted)setState(()=>_entryEffectUrl=null);
      });
    } catch (_) {
      // A entrada continua normal se a pessoa não tiver efeito personalizado.
    }
  }
  Future<List<Map<String,dynamic>>> _loadTimes() async{
    final rows=await db.from('room_visit_sessions').select('user_id,joined_at,left_at,duration_seconds,profiles!room_visit_sessions_user_id_fkey(username,avatar_url)').eq('room_id',widget.roomId);
    final totals=<String,Map<String,dynamic>>{};final now=DateTime.now().toUtc();
    for(final r in List<Map<String,dynamic>>.from(rows)){
      final id=r['user_id'].toString(),joined=DateTime.tryParse(r['joined_at']?.toString()??''),left=DateTime.tryParse(r['left_at']?.toString()??'');
      final sec=left==null&&joined!=null?now.difference(joined).inSeconds:((r['duration_seconds'] as num?)?.toInt()??0);
      final item=totals.putIfAbsent(id,()=>{'seconds':0,'profiles':r['profiles']});
      item['seconds']=(item['seconds'] as int)+(sec<0?0:sec);
    }
    final result=totals.entries.map((e)=>{'user_id':e.key,...e.value}).toList()..sort((a,b)=>(b['seconds'] as int).compareTo(a['seconds'] as int));
    return result.take(10).toList();
  }
  Future<void> _connect() async{
    if(_connecting||_connected)return;setState((){_connecting=true;_error=null;});Room? room;
    try{
      final res=await db.functions.invoke('livekit-token',body:{'room_id':widget.roomId});
      if(res.status<200||res.status>=300)throw Exception('Não foi possível obter acesso à sala.');
      final p=Map<String,dynamic>.from(res.data as Map),url=p['server_url']?.toString(),token=p['participant_token']?.toString();
      if(url==null||url.isEmpty||token==null||token.isEmpty)throw Exception('Dados de conexão ausentes.');
      final canPublish=p['can_publish']!=false;
      room=Room(roomOptions:RoomOptions(adaptiveStream:true,dynacast:true));await room.connect(url,token);
      if(!mounted){await room.disconnect();return;}setState((){_room=room;_connected=true;_muted=true;_canPublish=canPublish;});
    }catch(e){if(room!=null)await room.disconnect();if(mounted)setState(()=>_error=e.toString().replaceFirst('Exception: ',''));}
    finally{if(mounted)setState(()=>_connecting=false);}
  }
  Future<void> _toggleMic() async{
    final room=_room;if(room==null||!_connected)return;
    try{final members=await _members;final mine=members.where((m)=>m['user_id']==uid).firstOrNull;if(mine==null||mine['seat_number']==null)throw Exception('Suba em uma cadeira para liberar o microfone.');if(mine['is_silenced']==true)throw Exception('Seu microfone está bloqueado pela moderação.');if(!_canPublish)throw Exception('O microfone está bloqueado pela moderação da sala.');final enable=_muted;await room.localParticipant!.setMicrophoneEnabled(enable);await db.rpc('set_room_microphone_muted',params:{'p_room_id':widget.roomId,'p_muted':!enable});if(mounted)setState(()=>_muted=!enable);_refresh();}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Falha no microfone: $e')));}
  }
  Future<void> _take(int n) async {
    try {
      await db.rpc('take_room_seat', params: {
        'p_room_id': widget.roomId,
        'p_seat_number': n,
      });
      // Ocupar uma cadeira nunca ativa o microfone automaticamente.
      // A pessoa precisa tocar no controle do microfone para começar a transmitir.
      final room = _room;
      if (room != null) {
        await room.localParticipant?.setMicrophoneEnabled(false);
      }
      await db.rpc('set_room_microphone_muted', params: {
        'p_room_id': widget.roomId,
        'p_muted': true,
      });
      if (!mounted) return;
      setState(() {
        _muted = true;
        _refresh();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }
  Future<void> _unseat() async {
    try {
      final room = _room;
      if (room != null) {
        await room.localParticipant?.setMicrophoneEnabled(false);
      }
      await db.rpc('set_room_microphone_muted', params: {
        'p_room_id': widget.roomId,
        'p_muted': true,
      });
      await db.rpc('leave_room_seat', params: {
        'p_room_id': widget.roomId,
      });
      if (!mounted) return;
      setState(() {
        _muted = true;
        _refresh();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }
  Future<void> _toggleSeatLock(int n) async{try{final lock=!_lockedSeats.contains(n);await db.rpc('set_room_seat_lock',params:{'p_room_id':widget.roomId,'p_seat_number':n,'p_locked':lock});if(mounted)_refresh();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}}
  Future<void> _setChairCount(int count) async{try{await db.rpc('set_room_chair_count',params:{'p_room_id':widget.roomId,'p_count':count});if(mounted)_refresh();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}}

  Future<void> _sendGift() async {
    try {
      final members = await _members;
      final recipients = members.where((m) => m['user_id'] != uid).toList();
      if (recipients.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ainda não há outra pessoa na sala para receber um presente.')));
        return;
      }
      final gifts = List<Map<String,dynamic>>.from(await db.from('gift_catalog').select('id,name,coin_price').eq('is_active',true).order('coin_price'));
      if (gifts.isEmpty) throw Exception('O catálogo de presentes está vazio.');
      String? receiver = recipients.first['user_id'].toString();
      String? giftId = gifts.first['id'].toString();
      if (!mounted) return;
      await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, updateDialog) => AlertDialog(
        title: const Text('Enviar presente para a sala'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            initialValue: receiver,
            decoration: const InputDecoration(labelText: 'Quem vai receber'),
            items: recipients.map((m) {
              final profile = (m['profiles'] as Map<String,dynamic>?) ?? {};
              return DropdownMenuItem(value: m['user_id'].toString(), child: Text((profile['username'] ?? 'Usuário').toString()));
            }).toList(),
            onChanged: (v) => updateDialog(() => receiver = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: giftId,
            decoration: const InputDecoration(labelText: 'Presente'),
            items: gifts.map((g) => DropdownMenuItem(value: g['id'].toString(), child: Text('${g['name']} • ${g['coin_price']} moedas'))).toList(),
            onChanged: (v) => updateDialog(() => giftId = v),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
          FilledButton(onPressed: receiver == null || giftId == null ? null : () async {
            Navigator.pop(dialogContext);
            await db.rpc('send_room_gift',params:{'p_room_id':widget.roomId,'p_receiver_id':receiver,'p_gift_id':giftId,'p_quantity':1});
            if (mounted) {
              setState(_refresh);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Presente enviado. Ranking atualizado.')));
            }
          }, child: const Text('Enviar')),
        ],
      )));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível enviar o presente: $e')));
    }
  }

  Future<void> _leave() async{if(_leaving)return;_leaving=true;final room=_room;_room=null;if(room!=null)await room.disconnect();try{await db.rpc('leave_room_seat',params:{'p_room_id':widget.roomId});await db.rpc('set_room_microphone_muted',params:{'p_room_id':widget.roomId,'p_muted':true});}catch(_){}if(mounted)setState((){_connected=false;_muted=true;_leaving=false;});}
  @override void dispose(){
    _membersChannel?.unsubscribe();
    _cosmeticsChannel?.unsubscribe();
    _entryEffectTimer?.cancel();
    final room=_room;
    if(room!=null)unawaited(room.disconnect());
    super.dispose();
  }
  String _duration(int n){final h=n~/3600,m=(n%3600)~/60;return h>0?'${h}h ${m}min':'${m}min';}
  Widget _ranking(Future<List<Map<String,dynamic>>> f,{required bool time})=>FutureBuilder<List<Map<String,dynamic>>>(future:f,builder:(c,s){
    if(s.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();if(s.hasError)return Text('Ranking indisponível: ${s.error}');
    final rows=s.data??[];if(rows.isEmpty)return ListTile(title:Text(time?'O ranking aparece conforme as pessoas participam.':'Ainda não há contribuições nesta sala.'));
    return Column(children:rows.asMap().entries.map((e){final r=e.value;final p=(r['profiles'] as Map<String,dynamic>?)??{};final a=p['avatar_url']?.toString();
      return ListTile(dense:true,leading:CircleAvatar(radius:16,backgroundImage:a==null?null:NetworkImage(a),child:a==null?Text('${e.key+1}'):null),title:Text((p['username']??'Usuário').toString()),trailing:Text(time?_duration((r['seconds'] as num?)?.toInt()??0):'${r['contributed_coins']??0} moedas'));
    }).toList());});
  @override Widget build(BuildContext context)=>Container(
    margin: const EdgeInsets.fromLTRB(12,8,12,4),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color:const Color(0xFF191324),borderRadius:BorderRadius.circular(18),border:Border.all(color:const Color(0xFF6D43A8).withOpacity(.65))),
    child: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(_entryEffectUrl!=null&&_entryDisplayName!=null)
        Padding(
          padding:const EdgeInsets.only(bottom:10),
          child: Center(
            child:Nativa6RoomEntryAnnouncement(
              key:ValueKey(_entryEffectSequence),
              assetUrl:_entryEffectUrl!,
              displayName:_entryDisplayName!,
            ),
          ),
        ),
      Row(children:[
        const Icon(Icons.graphic_eq,color:Color(0xFFB78AFF)),const SizedBox(width:8),
        Expanded(child:Text(widget.roomName,style:const TextStyle(fontWeight:FontWeight.w700))),
        if(_connecting)const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)),
        if(!_connected&&!_connecting)IconButton(tooltip:'Conectar áudio',onPressed:_connect,icon:const Icon(Icons.headphones)),
        if(_connected)IconButton(tooltip:_muted?'Ativar microfone':'Silenciar microfone',onPressed:_toggleMic,icon:Icon(_muted?Icons.mic_off:Icons.mic,color:_muted?Colors.white70:const Color(0xFFB78AFF))),
        if(_connected)IconButton(tooltip:'Sair do áudio',onPressed:_leave,icon:const Icon(Icons.call_end,color:Colors.redAccent)),
        IconButton(tooltip:'Enviar presente',onPressed:_connected?_sendGift:null,icon:const Icon(Icons.card_giftcard,color:Color(0xFFB78AFF))),
      ]),
      if(_error!=null)Text(_error!,style:const TextStyle(color:Colors.redAccent,fontSize:12)),
      Row(children:[
        const Expanded(child:Text('CADEIRAS DE VOZ',style:TextStyle(fontWeight:FontWeight.bold,letterSpacing:1,color:Color(0xFFCDB6F4),fontSize:12))),
        if(_canManageSeats)PopupMenuButton<int>(tooltip:'Quantidade de cadeiras',onSelected:_setChairCount,itemBuilder:(c)=>List.generate(29,(i)=>i+2).map((n)=>PopupMenuItem(value:n,child:Text('$n cadeiras'))).toList(),child:Padding(padding:const EdgeInsets.all(8),child:Text('$_chairs lugares  ⚙',style:const TextStyle(color:Color(0xFFB78AFF))))),
      ]),
      FutureBuilder<List<Map<String,dynamic>>>(future:_members,builder:(c,s){
        if(s.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();
        if(s.hasError)return Text('Falha ao carregar cadeiras: ${s.error}');
        final members=s.data??[];final occupied=<int,Map<String,dynamic>>{};
        for(final m in members){final n=(m['seat_number'] as num?)?.toInt();if(n!=null)occupied[n]=m;}
        return GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:_chairs,gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:4,childAspectRatio:.78,crossAxisSpacing:5,mainAxisSpacing:8),itemBuilder:(c,i){
          final n=i+1,m=occupied[n],p=(m?['profiles'] as Map<String,dynamic>?)??{},own=m?['user_id']==uid,locked=_lockedSeats.contains(n);
          final avatar=p['avatar_url']?.toString();
          final equipped=Map<String,dynamic>.from(m?['equipped_cosmetics'] as Map? ?? {});
          final frame=Map<String,dynamic>.from(equipped['frame'] as Map? ?? {});
          final frameUrl=frame['asset_url']?.toString();
          final frameAnimation=frame['animation_key']?.toString();
          final hasFrame=hasRenderableCosmeticFrame(assetUrl:frameUrl,animationKey:frameAnimation);
          Widget seatFace;
          if(locked){
            seatFace=const Icon(Icons.lock_rounded,color:Colors.white70,size:24);
          }else if(m==null){
            seatFace=const Icon(Icons.add,color:Color(0xFFB78AFF),size:28);
          }else if(hasFrame){
            seatFace=Nativa6CosmeticFrame(
              size:70,
              assetUrl:frameUrl,
              animationKey:frameAnimation,
              child:CircleAvatar(
                radius:22,
                backgroundColor:const Color(0xFF241B32),
                backgroundImage:avatar==null||avatar.isEmpty?null:NetworkImage(avatar),
                child:avatar==null||avatar.isEmpty?const Icon(Icons.person,color:Colors.white70,size:22):null,
              ),
            );
          }else{
            seatFace=CircleAvatar(
              radius:27,
              backgroundColor:const Color(0xFF241B32),
              backgroundImage:avatar==null||avatar.isEmpty?null:NetworkImage(avatar),
              child:avatar==null||avatar.isEmpty?const Icon(Icons.person,color:Colors.white70,size:26):null,
            );
          }
          return GestureDetector(
            onTap:locked?(_canManageSeats?()=>_toggleSeatLock(n):null):(m==null?()=>_take(n):(own?_unseat:null)),
            onLongPress:_canManageSeats&&m==null?()=>_toggleSeatLock(n):null,
            child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
              Container(
                width:72,
                height:72,
                decoration:BoxDecoration(
                  shape:BoxShape.circle,
                  color:const Color(0xFF241B32),
                  border:Border.all(color:locked?Colors.white30:(own?const Color(0xFFB78AFF):const Color(0xFF7545A8)),width:2),
                  boxShadow:own?[const BoxShadow(color:Color(0x557B42C5),blurRadius:10)]:null,
                ),
                child:Center(child:seatFace),
              ),
              const SizedBox(height:4),
              Text(locked?'Bloqueada':m==null?'Livre':(p['username']??'Pessoa').toString(),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:10,color:Colors.white)),
              if(m!=null&&m['mic_muted']==true)const Icon(Icons.mic_off,size:11,color:Colors.white54),
            ]),
          );
        });
      }),
      if(_canManageSeats)const Padding(padding:EdgeInsets.only(top:4),child:Text('Toque em + para ocupar. Segure uma cadeira vazia para bloquear; toque no cadeado para destrancar.',style:TextStyle(fontSize:10,color:Colors.white54))),
      const Divider(color:Colors.white12,height:18),
      ExpansionTile(tilePadding:EdgeInsets.zero,childrenPadding:EdgeInsets.zero,title:const Text('Ranking de contribuintes',style:TextStyle(fontSize:13)),children:[_ranking(_contributors,time:false)]),
      ExpansionTile(tilePadding:EdgeInsets.zero,childrenPadding:EdgeInsets.zero,title:const Text('Ranking de tempo na sala',style:TextStyle(fontSize:13)),children:[_ranking(_times,time:true)]),
    ]),
  );
}
