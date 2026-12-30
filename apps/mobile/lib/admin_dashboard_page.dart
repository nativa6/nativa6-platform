import 'package:flutter/material.dart';
import 'admin_service.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});
  @override
  State<AdminDashboardPage> createState()=>_AdminDashboardPageState();
}
class _AdminDashboardPageState extends State<AdminDashboardPage> with SingleTickerProviderStateMixin{
  final _service=AdminService();late final TabController _tabs=TabController(length:7,vsync:this);
  String _role='';bool _loading=true;
  @override void initState(){super.initState();_init();}
  Future<void> _init()async{try{_role=await _service.currentRole();}catch(_){}if(mounted)setState(()=>_loading=false);}
  @override void dispose(){_tabs.dispose();super.dispose();}
  Future<void> _act(Future<void> Function() action)async{try{await action();if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Ação concluída.')));setState((){});}}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Falha: $e')));}}
  @override Widget build(BuildContext context){
    if(_loading)return const Center(child:CircularProgressIndicator());
    if(_role!='admin'&&_role!='moderator')return const Center(child:Text('Acesso administrativo não autorizado.'));
    final admin=_role=='admin';
    final labels=admin?const ['Usuários','Carteira','Catálogo','Salas','Denúncias','Auditoria','Cargos']:const ['Usuários','Moderação','Salas','Denúncias'];
    return Column(children:[
      Container(width:double.infinity,padding:const EdgeInsets.all(12),color:const Color(0xFF21132F),child:Text(admin?'Painel administrativo':'Painel de moderação',style:const TextStyle(fontWeight:FontWeight.w900))),
      TabBar(controller:_tabs,isScrollable:true,tabs:labels.map((x)=>Tab(text:x)).toList()),
      Expanded(child:TabBarView(controller:_tabs,children:admin?[
        _UsersTab(service:_service,act:_act,allowRoles:true),
        _WalletTab(service:_service,act:_act),
        _CatalogTab(service:_service,act:_act),
        _RoomsTab(service:_service,act:_act,allowClose:true),
        _ReportsTab(service:_service,act:_act),
        _AuditTab(service:_service),
        _RolesTab(service:_service,act:_act),
      ]:[
        _UsersTab(service:_service,act:_act,allowRoles:false),
        _UsersTab(service:_service,act:_act,allowRoles:false),
        _RoomsTab(service:_service,act:_act,allowClose:false),
        _ReportsTab(service:_service,act:_act),
      ]))
    ]);
  }
}
typedef AdminAction=Future<void> Function(Future<void> Function());
class _UsersTab extends StatefulWidget{
  const _UsersTab({required this.service,required this.act,required this.allowRoles});
  final AdminService service;final AdminAction act;final bool allowRoles;
  @override State<_UsersTab> createState()=>_UsersTabState();
}
class _UsersTabState extends State<_UsersTab>{
  final _q=TextEditingController();
  @override void dispose(){_q.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Column(children:[
    Padding(padding:const EdgeInsets.all(10),child:TextField(controller:_q,decoration:InputDecoration(hintText:'Buscar por nome, usuário ou ID',suffixIcon:IconButton(icon:const Icon(Icons.search),onPressed:()=>setState((){}))))),
    Expanded(child:FutureBuilder(future:widget.service.users(query:_q.text),builder:(c,s){
      if(!s.hasData)return const Center(child:CircularProgressIndicator());
      return ListView(children:s.data!.map((u)=>Card(color:const Color(0xFF171020),child:ListTile(
        onTap: () => _showUserDetails((u['public_id'] as num).toInt()),
        title:Text('${u['display_name']}  •  #${u['public_id']}'),
        subtitle:Text('@${u['username']} • ${u['is_active']==true?'Ativo':'Suspenso'}'),
        trailing:PopupMenuButton<String>(onSelected:(v){
          final id=(u['public_id'] as num).toInt();
          if(v=='ban')_applyAccountSuspension(id);
          if(v=='restore')widget.act(()=>widget.service.moderate(id,'lift_account_ban','Reativação administrativa'));
          if(v=='admin'&&widget.allowRoles)widget.act(()=>widget.service.setRole(id,'admin'));
          if(v=='moderator'&&widget.allowRoles)widget.act(()=>widget.service.setRole(id,'moderator'));
          if(v=='user'&&widget.allowRoles)widget.act(()=>widget.service.setRole(id,'user'));
        },itemBuilder:(c)=>[
          const PopupMenuItem(value:'ban',child:Text('Suspender/banir')),
          const PopupMenuItem(value:'restore',child:Text('Reativar')),
          if(widget.allowRoles)...const [
            PopupMenuItem(value:'admin',child:Text('Promover administrador')),
            PopupMenuItem(value:'moderator',child:Text('Promover moderador')),
            PopupMenuItem(value:'user',child:Text('Remover cargo')),
          ],
        ]),
      ))).toList());
    }))
  ]);

  Future<void> _showUserDetails(int publicId) async {
    try {
      final result=await widget.service.userDetails(publicId);
      if(!mounted)return;
      final profile=Map<String,dynamic>.from(result['profile'] as Map);
      final actions=List<Map<String,dynamic>>.from((result['moderation_actions'] as List? ?? []).map((x)=>Map<String,dynamic>.from(x as Map)));
      String field(String key)=>profile[key]?.toString()??'Não informado';
      await showDialog<void>(context:context,builder:(dialogContext)=>AlertDialog(
        title:Text("${field('display_name')} • #${field('public_id')}"),
        content:SizedBox(width:440,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          if(field('avatar_url')!='Não informado')Center(child:CircleAvatar(radius:38,backgroundImage:NetworkImage(field('avatar_url')))),
          const SizedBox(height:12),Text('Usuário: @${field('username')}'),Text('Cargo: ${field('role')}'),Text('País: ${field('country')}'),
          Text('Verificado: ${field('is_verified')}'),Text('Conta ativa: ${field('is_active')}'),Text('Biografia: ${field('bio')}'),Text('Cadastro: ${field('created_at')}'),
          const Divider(height:26),const Text('Histórico de moderação',style:TextStyle(fontWeight:FontWeight.w800)),
          if(actions.isEmpty)const Text('Nenhuma ação registrada.')
          else ...actions.map((x)=>Padding(padding:const EdgeInsets.only(top:10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(x['action_type']?.toString()??'',style:const TextStyle(fontWeight:FontWeight.w700)),Text('Motivo: ${x['reason']??''}'),
            Text('Permanente: ${x['is_permanent']??false}'),Text('Expira: ${x['expires_at']??'—'}'),Text('Revogada: ${x['revoked_at']??'—'}'),Text('Criada: ${x['created_at']??'—'}'),
          ]))),
        ]))),
        actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Fechar'))],
      ));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Falha ao consultar perfil: $e')));}
  }
  Future<void> _applyAccountSuspension(int publicId) async {
    final reason=TextEditingController();String duration='24h';bool permanent=false;
    final selected=await showDialog<bool>(context:context,builder:(dialogContext)=>StatefulBuilder(builder:(context,update)=>AlertDialog(
      title:const Text('Suspender conta'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:reason,maxLength:500,decoration:const InputDecoration(labelText:'Motivo da suspensão')),
        const SizedBox(height:12),
        DropdownButtonFormField<String>(value:duration,decoration:const InputDecoration(labelText:'Duração'),items:const [
          DropdownMenuItem(value:'1h',child:Text('1 hora')),DropdownMenuItem(value:'24h',child:Text('24 horas')),
          DropdownMenuItem(value:'7d',child:Text('7 dias')),DropdownMenuItem(value:'30d',child:Text('30 dias')),
        ],onChanged:permanent?null:(v)=>update(()=>duration=v??'24h')),
        if(widget.allowRoles)CheckboxListTile(contentPadding:EdgeInsets.zero,title:const Text('Suspensão permanente'),value:permanent,onChanged:(v)=>update(()=>permanent=v??false)),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(dialogContext,true),child:const Text('Confirmar suspensão'))],
    )));
    if(selected!=true){reason.dispose();return;}
    final text=reason.text.trim();reason.dispose();
    if(text.length<3){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Informe um motivo válido.')));return;}
    DateTime? expiry;
    if(!permanent){final now=DateTime.now();expiry=duration=='1h'?now.add(const Duration(hours:1)):duration=='7d'?now.add(const Duration(days:7)):duration=='30d'?now.add(const Duration(days:30)):now.add(const Duration(hours:24));}
    await widget.act(()=>widget.service.moderate(publicId,'account_ban',text,expiresAt:expiry,permanent:permanent));
  }

}
class _WalletTab extends StatefulWidget{
  const _WalletTab({required this.service,required this.act});final AdminService service;final AdminAction act;
  @override State<_WalletTab> createState()=>_WalletTabState();
}
class _WalletTabState extends State<_WalletTab>{
  final id=TextEditingController(),amount=TextEditingController(),reason=TextEditingController();
  String operation='credit',currency='coins';
  @override void dispose(){id.dispose();amount.dispose();reason.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(14),children:[
    TextField(controller:id,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'ID público do usuário')),
    TextField(controller:amount,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Quantidade')),
    DropdownButtonFormField<String>(value:operation,items:const [DropdownMenuItem(value:'credit',child:Text('Adicionar')),DropdownMenuItem(value:'debit',child:Text('Retirar'))],onChanged:(v)=>setState(()=>operation=v??'credit')),
    DropdownButtonFormField<String>(value:currency,items:const [DropdownMenuItem(value:'coins',child:Text('Moedas')),DropdownMenuItem(value:'diamonds',child:Text('Diamantes'))],onChanged:(v)=>setState(()=>currency=v??'coins')),
    TextField(controller:reason,decoration:const InputDecoration(labelText:'Motivo obrigatório')),
    const SizedBox(height:12),
    FilledButton(onPressed:()=>widget.act(()=>widget.service.adjustWallet(int.parse(id.text),int.parse(amount.text),operation,currency,reason.text)),child:const Text('Aplicar ajuste administrativo'))
  ]);
}
class _CatalogTab extends StatelessWidget{
  const _CatalogTab({required this.service,required this.act});final AdminService service;final AdminAction act;
  @override Widget build(BuildContext context)=>ListView(children:[
    const ListTile(title:Text('Presentes')),
    FutureBuilder(future:service.gifts(),builder:(c,s)=>Column(children:(s.data??[]).map((x)=>SwitchListTile(title:Text(x['name'].toString()),value:x['is_active']==true,onChanged:(v)=>act(()=>service.setGiftActive(x['id'].toString(),v)))).toList())),
    const Divider(),const ListTile(title:Text('Cosméticos e molduras')),
    FutureBuilder(future:service.cosmetics(),builder:(c,s)=>Column(children:(s.data??[]).map((x)=>SwitchListTile(title:Text(x['name'].toString()),value:x['is_active']==true,onChanged:(v)=>act(()=>service.setCosmeticActive(x['id'].toString(),v)))).toList()))
  ]);
}
class _RoomsTab extends StatelessWidget{
  const _RoomsTab({required this.service,required this.act,required this.allowClose});final AdminService service;final AdminAction act;final bool allowClose;
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(12),children:[
    const Text('Salas ativas e solicitações de capa pendentes.'),
    FutureBuilder(future:service.rooms(),builder:(c,s){
      if(!s.hasData)return const Center(child:CircularProgressIndicator());
      return Column(children:s.data!.map((room)=>Card(color:const Color(0xFF171020),child:ListTile(
        title:Text(room['name'].toString()),subtitle:Text(room['is_live']==true?'Ao vivo':'Inativa'),
        trailing:allowClose?IconButton(tooltip:'Fechar sala',icon:const Icon(Icons.meeting_room_outlined),onPressed:()=>act(()=>service.closeRoom(room['id'].toString()))):null,
      ))).toList());
    }),
    if(allowClose)...[
      const Divider(),const Text('Capas pendentes',style:TextStyle(fontWeight:FontWeight.w800)),
      FutureBuilder(future:service.coverRequests(),builder:(c,s){
        if(!s.hasData)return const Center(child:CircularProgressIndicator());
        return Column(children:s.data!.map((request)=>ListTile(
          title:Text('Solicitação ${request['id']}'),subtitle:Text('Sala: ${request['room_id']}'),
          trailing:Wrap(children:[
            IconButton(onPressed:()=>act(()=>service.reviewCover(request['id'].toString(),true)),icon:const Icon(Icons.check,color:Colors.green)),
            IconButton(onPressed:()=>act(()=>service.reviewCover(request['id'].toString(),false)),icon:const Icon(Icons.close,color:Colors.redAccent)),
          ]),
        )).toList());
      }),
    ],
  ]);
}
class _ReportsTab extends StatelessWidget{
  const _ReportsTab({required this.service,required this.act});final AdminService service;final AdminAction act;
  @override Widget build(BuildContext context)=>FutureBuilder(future:service.reports(),builder:(c,s){
    if(!s.hasData)return const Center(child:CircularProgressIndicator());
    return ListView(children:s.data!.map((r)=>ListTile(title:Text(r['reason'].toString()),subtitle:Text('Status: ${r['status']}'),trailing:Wrap(children:[
      IconButton(onPressed:()=>act(()=>service.reviewReport(r['id'].toString(),true)),icon:const Icon(Icons.check)),
      IconButton(onPressed:()=>act(()=>service.reviewReport(r['id'].toString(),false)),icon:const Icon(Icons.close)),
    ]))).toList());
  });
}
class _AuditTab extends StatelessWidget{
  const _AuditTab({required this.service});final AdminService service;
  @override Widget build(BuildContext context)=>FutureBuilder(future:service.audit(),builder:(c,s){
    if(!s.hasData)return const Center(child:CircularProgressIndicator());
    return ListView(children:s.data!.map((a)=>ListTile(title:Text(a['action'].toString()),subtitle:Text('${a['created_at']}\n${a['details']}'))).toList());
  });
}
class _RolesTab extends StatelessWidget{
  const _RolesTab({required this.service,required this.act});final AdminService service;final AdminAction act;
  @override Widget build(BuildContext context)=>FutureBuilder(future:service.roles(),builder:(c,s){
    if(!s.hasData)return const Center(child:CircularProgressIndicator());
    return ListView(children:s.data!.map((r){
      final p=Map<String,dynamic>.from((r['profiles'] as Map?)??{});
      final publicId=(p['public_id'] as num?)?.toInt();
      return ListTile(title:Text('${p['display_name']??p['username']??r['user_id']}'),subtitle:Text('ID #${p['public_id']} • ${r['role']}'),
        trailing:publicId==null?null:IconButton(icon:const Icon(Icons.remove_circle_outline),onPressed:()=>act(()=>service.setRole(publicId,'user'))));
    }).toList());
  });
}
