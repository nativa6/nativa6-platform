import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EarningsPage extends StatefulWidget {
  const EarningsPage({super.key});
  @override
  State<EarningsPage> createState()=>_EarningsPageState();
}
class _EarningsPageState extends State<EarningsPage>{
  String _period='today';
  late Future<Map<String,dynamic>> _data;

  @override
  void initState(){ super.initState(); _data=_load(); }

  DateTime _periodStart(){
    final now=DateTime.now().toUtc();
    if(_period=='7d')return now.subtract(const Duration(days:7));
    if(_period=='30d')return now.subtract(const Duration(days:30));
    return DateTime.utc(now.year,now.month,now.day);
  }

  Future<Map<String,dynamic>> _load() async {
    final db=Supabase.instance.client;
    final user=db.auth.currentUser;
    if(user==null)throw StateError('Usuário não autenticado.');
    final id=user.id;
    final start=_periodStart().toIso8601String();
    final gifts=await db.from('gift_transfers').select('total_coins,quantity')
      .eq('receiver_id',id).gte('created_at',start);
    final giftRows=List<Map<String,dynamic>>.from(gifts);
    final giftQuantity=giftRows.fold<int>(0,(sum,row)=>sum+((row['quantity'] as num?)?.toInt()??0));
    final giftCoins=giftRows.fold<int>(0,(sum,row)=>sum+((row['total_coins'] as num?)?.toInt()??0));
    final transactions=await db.from('wallet_transactions').select('amount')
      .eq('user_id',id).eq('currency','diamonds').eq('type','credit')
      .eq('status','completed').gte('created_at',start);
    final transactionRows=List<Map<String,dynamic>>.from(transactions);
    final earnedDiamonds=transactionRows.fold<int>(0,(sum,row)=>sum+((row['amount'] as num?)?.toInt()??0));
    final contributions=await db.from('room_contributions').select('contributed_coins').eq('user_id',id);
    final contributionRows=List<Map<String,dynamic>>.from(contributions);
    final contributionTotal=contributionRows.fold<int>(0,(sum,row)=>sum+((row['contributed_coins'] as num?)?.toInt()??0));
    final wallet=await db.from('wallets').select('diamonds').eq('user_id',id).maybeSingle();
    return {
      'gift_quantity':giftQuantity,
      'gift_coins':giftCoins,
      'earned_diamonds':earnedDiamonds,
      'contributions':contributionTotal,
      'wallet_diamonds':wallet?['diamonds']??0,
    };
  }

  void _changePeriod(String value){
    setState(() {
      _period=value;
      _data=_load();
    });
  }

  String _periodLabel()=>_period=='7d'?'Últimos 7 dias':_period=='30d'?'Últimos 30 dias':'Hoje';

  Widget _metric(String title,String value,IconData icon)=>Card(
    color:const Color(0xFF171020),
    child:ListTile(
      leading:Icon(icon,color:const Color(0xFFFFC857),size:28),
      title:Text(title,style:const TextStyle(color:Colors.white60)),
      subtitle:Text(value,style:const TextStyle(fontWeight:FontWeight.w900,fontSize:19)),
    ),
  );

  @override
  Widget build(BuildContext context)=>FutureBuilder<Map<String,dynamic>>(
    future:_data,
    builder:(context,s){
      if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Center(child:Text('Não foi possível carregar os ganhos: ${s.error}'));
      final d=s.data!;
      return RefreshIndicator(
        onRefresh:()async{final next=_load();setState(()=>_data=next);await next;},
        child:ListView(padding:const EdgeInsets.all(14),children:[
          DropdownButtonFormField<String>(
            initialValue:_period,
            decoration:const InputDecoration(labelText:'Período',border:OutlineInputBorder()),
            items:const[
              DropdownMenuItem(value:'today',child:Text('Hoje')),
              DropdownMenuItem(value:'7d',child:Text('Últimos 7 dias')),
              DropdownMenuItem(value:'30d',child:Text('Últimos 30 dias')),
            ],
            onChanged:(value){if(value!=null)_changePeriod(value);},
          ),
          const SizedBox(height:12),
          _metric('Presentes recebidos (${_periodLabel()})','${d['gift_quantity']}',Icons.card_giftcard),
          _metric('Moedas recebidas em presentes','${d['gift_coins']}',Icons.monetization_on_outlined),
          _metric('Diamantes creditados (${_periodLabel()})','${d['earned_diamonds']}',Icons.diamond_outlined),
          _metric('Diamantes disponíveis na carteira','${d['wallet_diamonds']}',Icons.account_balance_wallet_outlined),
          _metric('Contribuições acumuladas nas salas','${d['contributions']}',Icons.stars),
          const Card(
            color:Color(0xFF171020),
            child:ListTile(
              leading:Icon(Icons.info_outline,color:Colors.white60),
              title:Text('Pagamento previsto'),
              subtitle:Text('Não calculado: ainda não há uma regra de conversão e comissão confirmada para estimar pagamentos.'),
            ),
          ),
          const Card(
            color:Color(0xFF171020),
            child:ListTile(
              leading:Icon(Icons.redeem,color:Colors.white60),
              title:Text('Bônus'),
              subtitle:Text('Nenhum bônus é estimado ou creditado por esta tela.'),
            ),
          ),
          const Padding(
            padding:EdgeInsets.all(12),
            child:Text(
              'As contribuições de sala são exibidas de forma acumulada, pois a tabela atual não registra uma data individual para cada contribuição. Os números apresentados são consultas de dados existentes; não representam promessa de pagamento.',
              style:TextStyle(color:Colors.white54),
            ),
          ),
        ]),
      );
    },
  );
}