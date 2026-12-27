// ignore_for_file: deprecated_member_use, unnecessary_brace_in_string_interps

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' hide ConnectionState;
import 'package:supabase_flutter/supabase_flutter.dart';

class VoiceRoomPage extends StatefulWidget {
  const VoiceRoomPage({super.key,required this.roomId,required this.roomName});
  final String roomId,roomName;
  @override State<VoiceRoomPage> createState()=>_VoiceRoomPageState();
}
class _VoiceRoomPageState extends State<VoiceRoomPage>{
  Room? _room; bool _connecting=false,_connected=false,_muted=false,_leaving=false; String? _error; int _chairs=8;
  late Future<List<Map<String,dynamic>>> _members,_times,_contributors;
  SupabaseClient get db=>Supabase.instance.client; String get uid=>db.auth.currentUser!.id;
  @override void initState(){super.initState();_refresh();_connect();}
  void _refresh(){
    _members=db.from('room_members').select('user_id,seat_number,mic_muted,profiles!room_members_user_id_fkey(username,avatar_url)').eq('room_id',widget.roomId).isFilter('left_at',null).order('joined_at');
    _times=_loadTimes();
    _contributors=db.from('room_contributions').select('user_id,contributed_coins,profiles!room_contributions_user_id_fkey(username,avatar_url)').eq('room_id',widget.roomId).order('contributed_coins',ascending:false).limit(10);
    db.from('rooms').select('chair_count').eq('id',widget.roomId).maybeSingle().then((r){if(mounted&&r!=null)setState(()=>_chairs=(r['chair_count'] as num?)?.toInt()??8);});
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
      await db.rpc('join_voice_room',params:{'p_room_id':widget.roomId});
      final res=await db.functions.invoke('livekit-token',body:{'room_id':widget.roomId});
      if(res.status<200||res.status>=300)throw Exception('Não foi possível obter acesso à sala.');
      final p=Map<String,dynamic>.from(res.data as Map),url=p['server_url']?.toString(),token=p['participant_token']?.toString();
      if(url==null||url.isEmpty||token==null||token.isEmpty)throw Exception('Dados de conexão ausentes.');
      final canPublish=p['can_publish']!=false;
      room=Room(roomOptions:RoomOptions(adaptiveStream:true,dynacast:true));await room.connect(url,token);if(canPublish)await room.localParticipant!.setMicrophoneEnabled(true);
      if(!mounted){await room.disconnect();return;}setState((){_room=room;_connected=true;_muted=!canPublish;});
    }catch(e){if(room!=null)await room.disconnect();if(mounted)setState(()=>_error=e.toString().replaceFirst('Exception: ',''));}
    finally{if(mounted)setState(()=>_connecting=false);}
  }
  Future<void> _toggleMic() async{
    final room=_room;if(room==null||!_connected)return;
    try{final enable=_muted;await room.localParticipant!.setMicrophoneEnabled(enable);await db.rpc('set_room_microphone_muted',params:{'p_room_id':widget.roomId,'p_muted':!enable});if(mounted)setState(()=>_muted=!enable);_refresh();}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Falha no microfone: $e')));}
  }
  Future<void> _take(int n) async{try{await db.rpc('take_room_seat',params:{'p_room_id':widget.roomId,'p_seat_number':n});if(mounted)setState(_refresh);}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}}
  Future<void> _unseat() async{await db.rpc('leave_room_seat',params:{'p_room_id':widget.roomId});if(mounted)setState(_refresh);}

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

  Future<void> _leave() async{if(_leaving)return;_leaving=true;final room=_room;_room=null;if(room!=null)await room.disconnect();try{await db.rpc('leave_voice_room',params:{'p_room_id':widget.roomId});}catch(_){}if(mounted)Navigator.of(context).pop();}
  @override void dispose(){final room=_room;if(room!=null)unawaited(room.disconnect());if(!_leaving)unawaited(db.rpc('leave_voice_room',params:{'p_room_id':widget.roomId}).catchError((_)=>null));super.dispose();}
  String _duration(int n){final h=n~/3600,m=(n%3600)~/60;return h>0?'${h}h ${m}min':'${m}min';}
  Widget _ranking(Future<List<Map<String,dynamic>>> f,{required bool time})=>FutureBuilder<List<Map<String,dynamic>>>(future:f,builder:(c,s){
    if(s.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();if(s.hasError)return Text('Ranking indisponível: ${s.error}');
    final rows=s.data??[];if(rows.isEmpty)return ListTile(title:Text(time?'O ranking aparece conforme as pessoas participam.':'Ainda não há contribuições nesta sala.'));
    return Column(children:rows.asMap().entries.map((e){final r=e.value;final p=(r['profiles'] as Map<String,dynamic>?)??{};final a=p['avatar_url']?.toString();
      return ListTile(dense:true,leading:CircleAvatar(radius:16,backgroundImage:a==null?null:NetworkImage(a),child:a==null?Text('${e.key+1}'):null),title:Text((p['username']??'Usuário').toString()),trailing:Text(time?_duration((r['seconds'] as num?)?.toInt()??0):'${r['contributed_coins']??0} moedas'));
    }).toList());});
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.roomName),actions:[IconButton(onPressed:()=>setState(_refresh),icon:const Icon(Icons.refresh))]),body:ListView(padding:const EdgeInsets.all(16),children:[
    Row(children:[Icon(_connected?Icons.graphic_eq:Icons.hourglass_top,color:const Color(0xFF9B6BFF)),const SizedBox(width:8),Expanded(child:Text(_connecting?'Conectando...':_connected?'Conectado à sala':'Áudio desconectado')),if(_connected)IconButton(onPressed:_sendGift,tooltip:'Enviar presente',icon:const Icon(Icons.card_giftcard)),if(_connected)IconButton(onPressed:_toggleMic,icon:Icon(_muted?Icons.mic_off:Icons.mic)),if(_connected)IconButton(onPressed:_leave,icon:const Icon(Icons.call_end,color:Colors.redAccent))]),
    if(_connecting)const LinearProgressIndicator(),if(_error!=null)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[Text(_error!,textAlign:TextAlign.center),TextButton(onPressed:_connect,child:const Text('Tentar novamente'))]))),
    const SizedBox(height:12),Text('Cadeiras de voz',style:Theme.of(context).textTheme.titleLarge),
    FutureBuilder<List<Map<String,dynamic>>>(future:_members,builder:(c,s){
      if(s.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();if(s.hasError)return Text('Falha ao carregar cadeiras: ${s.error}');
      final members=s.data??[];final occupied=<int,Map<String,dynamic>>{};for(final m in members){final n=(m['seat_number'] as num?)?.toInt();if(n!=null)occupied[n]=m;}
      final mine=members.where((m)=>m['user_id']==uid).firstOrNull;
      return Column(children:[
        GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:_chairs,gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,childAspectRatio:2.2,crossAxisSpacing:10,mainAxisSpacing:10),itemBuilder:(c,i){
          final n=i+1,m=occupied[n],p=(m?['profiles'] as Map<String,dynamic>?)??{},own=m?['user_id']==uid;
          return OutlinedButton(onPressed:m==null?()=>_take(n):(own?_unseat:null),style:OutlinedButton.styleFrom(side:BorderSide(color:own?const Color(0xFF9B6BFF):Colors.white24)),child:Row(children:[
            Icon(m==null?Icons.event_seat_outlined:Icons.person,size:22),const SizedBox(width:6),Expanded(child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Cadeira ${n}',style:const TextStyle(fontSize:11)),Text(m==null?'Livre':(p['username']??'Usuário').toString(),maxLines:1,overflow:TextOverflow.ellipsis)])),if(m?['mic_muted']==true)const Icon(Icons.mic_off,size:16)
          ]));
        }),
        if(mine!=null&&mine['seat_number']==null)TextButton.icon(onPressed:(){final free=List.generate(_chairs,(i)=>i+1).firstWhere((n)=>!occupied.containsKey(n),orElse:()=>0);if(free>0)_take(free);},icon:const Icon(Icons.event_seat),label:const Text('Subir em uma cadeira')),
        Text('${members.length} pessoa(s) na sala',style:Theme.of(context).textTheme.bodySmall)
      ]);
    }),
    const Divider(height:28),Text('Ranking de contribuintes',style:Theme.of(context).textTheme.titleLarge),_ranking(_contributors,time:false),
    const Divider(height:28),Text('Ranking de tempo na sala',style:Theme.of(context).textTheme.titleLarge),_ranking(_times,time:true)
  ]));
}
