import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'profile_page.dart';

class ProfileHubPage extends StatefulWidget {
  const ProfileHubPage({super.key});
  @override
  State<ProfileHubPage> createState() => _ProfileHubPageState();
}
class _ProfileHubPageState extends State<ProfileHubPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  Future<Map<String,dynamic>> _profile() async {
    final id=Supabase.instance.client.auth.currentUser!.id;
    return await Supabase.instance.client.from('profiles').select('username,display_name,bio,avatar_url,country').eq('id',id).single();
  }
  @override
  void dispose(){_tabs.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>Column(children:[
    FutureBuilder<Map<String,dynamic>>(future:_profile(),builder:(context,s){
      final p=s.data ?? {};
      final fields=['username','display_name','bio','avatar_url','country'];
      final complete=fields.where((f)=>(p[f]?.toString().trim().isNotEmpty ?? false)).length;
      final percent=(complete*100/fields.length).round();
      return Padding(padding:const EdgeInsets.fromLTRB(16,12,16,8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Conclusão do perfil',style:TextStyle(fontWeight:FontWeight.w700)),Text('$percent%',style:const TextStyle(color:Color(0xFFD7B7FF),fontWeight:FontWeight.w900))]),
        const SizedBox(height:7),ClipRRect(borderRadius:BorderRadius.circular(8),child:LinearProgressIndicator(value:percent/100,minHeight:8,backgroundColor:Colors.white12,color:const Color(0xFF9B6BFF))),
      ]));
    }),
    TabBar(controller:_tabs,isScrollable:true,tabs:const [Tab(text:'Perfil'),Tab(text:'Dinâmica'),Tab(text:'Honra'),Tab(text:'Relacionamento')]),
    Expanded(child:TabBarView(controller:_tabs,children:[
      const ProfilePage(),
      const _ProfileInfoTab(title:'Dinâmica',description:'Suas publicações, atividades e interações aparecerão aqui.'),
      const _ProfileInfoTab(title:'Honra',description:'Seu nível de honra e conquistas serão exibidos aqui quando disponíveis.'),
      const _ProfileInfoTab(title:'Relacionamento',description:'Informações de relacionamento e vínculos do perfil.'),
    ]))
  ]);
}
class _ProfileInfoTab extends StatelessWidget {
  const _ProfileInfoTab({required this.title,required this.description});
  final String title,description;
  @override
  Widget build(BuildContext context)=>Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
    Icon(title=='Honra'?Icons.workspace_premium_outlined:title=='Dinâmica'?Icons.bolt_outlined:Icons.favorite_border,color:const Color(0xFFB77BFF),size:42),
    const SizedBox(height:12),Text(title,style:const TextStyle(fontSize:19,fontWeight:FontWeight.w800)),
    const SizedBox(height:8),Text(description,textAlign:TextAlign.center,style:const TextStyle(color:Colors.white60)),
  ])));
}
