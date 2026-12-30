import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'earnings_page.dart';
import 'admin_dashboard_page.dart';

class MyPage extends StatelessWidget {
  const MyPage({super.key});
  static const _items=[
    ('Recarga',Icons.account_balance_wallet_outlined,'A recarga real permanece desativada.'),
    ('SVIP',Icons.diamond_outlined,'Benefício ainda não configurado.'),
    ('VIP',Icons.workspace_premium_outlined,'Benefício ainda não configurado.'),
    ('Nobreza',Icons.military_tech_outlined,'Benefício ainda não configurado.'),
    ('Moedas Grátis',Icons.card_giftcard_outlined,'Consulte campanhas disponíveis.'),
    ('Tribo',Icons.groups_outlined,'Área de tribos em preparação.'),
    ('Jogos',Icons.sports_esports_outlined,'Jogos disponíveis no Nativa6.'),
    ('Receita',Icons.trending_up_outlined,'Consulte seus ganhos e contribuições.'),
    ('Centro comercial de adereços',Icons.auto_awesome_outlined,'Acesse o catálogo de cosméticos.'),
    ('Convide amigos',Icons.person_add_alt_1_outlined,'Compartilhe seu convite.'),
    ('Autenticação',Icons.verified_user_outlined,'Verificação da conta.'),
  ];
  @override
  Widget build(BuildContext context)=>FutureBuilder<Map<String,dynamic>?>(
    future:() async {final db=Supabase.instance.client;final id=db.auth.currentUser!.id;return await db.from('wallets').select('balance,diamonds').eq('user_id',id).maybeSingle();}(),
    builder:(context,s)=>ListView(padding:const EdgeInsets.all(14),children:[
      Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),gradient:const LinearGradient(colors:[Color(0xFF32164F),Color(0xFF171020)])),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Minha carteira',style:TextStyle(fontWeight:FontWeight.w800,fontSize:17)),
          const SizedBox(height:10),
          if(s.connectionState==ConnectionState.waiting) const LinearProgressIndicator()
          else if(s.hasError) const Text('Saldo indisponível')
          else Row(children:[const Icon(Icons.monetization_on,color:Color(0xFFFFC857)),Text(' ${s.data?['balance']??0} moedas',style:const TextStyle(fontWeight:FontWeight.w800)),const SizedBox(width:18),const Icon(Icons.diamond,color:Color(0xFF8DDCFF)),Text(' ${s.data?['diamonds']??0} diamantes',style:const TextStyle(fontWeight:FontWeight.w800))])
        ])),
      const SizedBox(height:12),
      ..._items.map((item)=>Card(color:const Color(0xFF171020),child:ListTile(leading:Icon(item.$2,color:const Color(0xFFB77BFF)),title:Text(item.$1,style:const TextStyle(fontWeight:FontWeight.w700)),subtitle:Text(item.$3,style:const TextStyle(color:Colors.white54)),trailing:const Icon(Icons.chevron_right),onTap:(){
        if(item.$1=='Recarga') {ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Pagamentos reais continuam bloqueados.')));}
        else if(item.$1=='Receita') {Navigator.push(context,MaterialPageRoute(builder:(_)=>const EarningsPage()));}
        else if(item.$1=='Centro comercial de adereços') {ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('O catálogo de adereços já está disponível na área de cosméticos.')));}
        else ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(item.$3)));
      }))),
      const SizedBox(height:8),
      Card(color:const Color(0xFF171020),child:ListTile(leading:const Icon(Icons.admin_panel_settings_outlined,color:Color(0xFFFFC857)),title:const Text('Painel administrativo'),subtitle:const Text('Disponível apenas para cargos autorizados'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>Scaffold(appBar:AppBar(title:const Text('Administração')),body:const AdminDashboardPage()))))),
      OutlinedButton.icon(onPressed:()=>Supabase.instance.client.auth.signOut(),icon:const Icon(Icons.logout),label:const Text('Sair da conta')),
    ]),
  );
}
