import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EarningsPage extends StatefulWidget {
  const EarningsPage({super.key});
  @override
  State<EarningsPage> createState()=>_EarningsPageState();
}
class _EarningsPageState extends State<EarningsPage>{
  Future<Map<String,dynamic>> _load() async {
    final db=Supabase.instance.client;final id=db.auth.currentUser!.id;
    final now=DateTime.now().toUtc();final start=DateTime.utc(now.year,now.month,now.day);
    final gifts=await db.from('gift_transfers').select('total_coins,quantity').eq('receiver_id',id).gte('created_at',start.toIso8601String());
    final total=List<Map<String,dynamic>>.from(gifts).fold<int>(0,(sum,row)=>sum+((row['total_coins'] as num?)?.toInt()??0));
    final points=await db.from('room_contributions').select('contributed_coins').eq('user_id',id);
    final score=List<Map<String,dynamic>>.from(points).fold<int>(0,(sum,row)=>sum+((row['contributed_coins'] as num?)?.toInt()??0));
    final wallet=await db.from('wallets').select('diamonds').eq('user_id',id).maybeSingle();
    return {'gifts':gifts.length,'points':score,'diamonds':wallet?['diamonds']??0,'predicted':null,'bonus':null};
  }
  @override
  Widget build(BuildContext context)=>FutureBuilder<Map<String,dynamic>>(future:_load(),builder:(context,s){
    if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
    if(s.hasError)return Center(child:Text('Não foi possível carregar os ganhos: ${s.error}'));
    final d=s.data!;
    final cards=[('Presentes recebidos hoje','${d['gifts']}',Icons.card_giftcard),('Pontos','${d['points']}',Icons.stars),('Nível atual','Ainda não calculado',Icons.military_tech),('Pagamento previsto','Não configurado',Icons.payments_outlined),('Bônus','Não configurado',Icons.redeem)];
    return RefreshIndicator(onRefresh:()async{setState((){});await _load();},child:ListView(padding:const EdgeInsets.all(14),children:[
      ...cards.map((c)=>Card(color:const Color(0xFF171020),child:ListTile(leading:Icon(c.$3,color:const Color(0xFFFFC857),size:28),title:Text(c.$1,style:const TextStyle(color:Colors.white60)),subtitle:Text(c.$2,style:const TextStyle(fontWeight:FontWeight.w900,fontSize:19))))),
      const Padding(padding:EdgeInsets.all(12),child:Text('Os valores de pagamento e bônus não são estimativas financeiras: ainda dependem de regras de conversão e comissão aprovadas. Nenhum pagamento é realizado por esta tela.',style:TextStyle(color:Colors.white54))),
    ]));
  });
}
