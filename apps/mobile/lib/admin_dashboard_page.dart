import 'package:flutter/material.dart';
import 'admin_service.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});
  @override
  State<AdminDashboardPage> createState()=>_AdminDashboardPageState();
}
class _AdminDashboardPageState extends State<AdminDashboardPage> with SingleTickerProviderStateMixin{
  final _service=AdminService();TabController? _tabs;
  String _role='';bool _loading=true;
  @override void initState(){super.initState();_init();}
  Future<void> _init()async{try{_role=await _service.currentRole();}catch(_){}if(!mounted)return;if(_role=='admin'||_role=='moderator'){_tabs=TabController(length:_role=='admin'?7:4,vsync:this);}setState(()=>_loading=false);}
  @override void dispose(){_tabs?.dispose();super.dispose();}
  Future<void> _act(Future<void> Function() action)async{try{await action();if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Ação concluída.')));setState((){});}}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Falha: $e')));}}
  @override Widget build(BuildContext context){
    if(_loading)return const Center(child:CircularProgressIndicator());
    if(_role!='admin'&&_role!='moderator')return const Center(child:Text('Acesso administrativo não autorizado.'));
    final tabs=_tabs;if(tabs==null)return const Center(child:Text('Acesso administrativo não autorizado.'));
    final admin=_role=='admin';
    final labels=admin?const ['Usuários','Carteira','Catálogo','Salas','Denúncias','Auditoria','Cargos']:const ['Usuários','Moderação','Salas','Denúncias'];
    return Column(children:[
      Container(width:double.infinity,padding:const EdgeInsets.all(12),color:const Color(0xFF21132F),child:Text(admin?'Painel administrativo':'Painel de moderação',style:const TextStyle(fontWeight:FontWeight.w900))),
      TabBar(controller:tabs,isScrollable:true,tabs:labels.map((x)=>Tab(text:x)).toList()),
      Expanded(child:TabBarView(controller:tabs,children:admin?[
        _UsersTab(service:_service,act:_act,allowRoles:true),
        _WalletTab(service:_service,act:_act),
        _CatalogTab(service:_service,act:_act),
        _RoomsTab(service:_service,act:_act,allowClose:true,allowModeration:true),
        _ReportsTab(service:_service,act:_act),
        _AuditTab(service:_service),
        _RolesTab(service:_service,act:_act),
      ]:[
        _UsersTab(service:_service,act:_act,allowRoles:false),
        _UsersTab(service:_service,act:_act,allowRoles:false),
        _RoomsTab(service:_service,act:_act,allowClose:false,allowModeration:true),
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
        DropdownButtonFormField<String>(initialValue:duration,decoration:const InputDecoration(labelText:'Duração'),items:const [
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
    DropdownButtonFormField<String>(initialValue:operation,items:const [DropdownMenuItem(value:'credit',child:Text('Adicionar')),DropdownMenuItem(value:'debit',child:Text('Retirar'))],onChanged:(v)=>setState(()=>operation=v??'credit')),
    DropdownButtonFormField<String>(initialValue:currency,items:const [DropdownMenuItem(value:'coins',child:Text('Moedas')),DropdownMenuItem(value:'diamonds',child:Text('Diamantes'))],onChanged:(v)=>setState(()=>currency=v??'coins')),
    TextField(controller:reason,decoration:const InputDecoration(labelText:'Motivo obrigatório')),
    const SizedBox(height:12),
    FilledButton(onPressed:()=>widget.act(()=>widget.service.adjustWallet(int.parse(id.text),int.parse(amount.text),operation,currency,reason.text)),child:const Text('Aplicar ajuste administrativo'))
  ]);
}
class _CatalogTab extends StatefulWidget {
  const _CatalogTab({required this.service, required this.act});
  final AdminService service;
  final AdminAction act;
  @override State<_CatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends State<_CatalogTab> {
  Future<void> _giftForm([Map<String, dynamic>? gift]) async {
    final name=TextEditingController(text:gift?['name']?.toString()??'');
    final price=TextEditingController(text:gift?['coin_price']?.toString()??'1');
    final diamonds=TextEditingController(text:gift?['diamond_reward']?.toString()??'0');
    final asset=TextEditingController(text:gift?['asset_url']?.toString()??'');
    final animation=TextEditingController(text:gift?['animation_key']?.toString()??'');
    bool active=gift?['is_active']==true;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(
      title:Text(gift==null?'Cadastrar presente':'Editar presente'),
      content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,maxLength:80,decoration:const InputDecoration(labelText:'Nome')),
        TextField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Preço em moedas')),
        TextField(controller:diamonds,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Diamantes recebidos')),
        TextField(controller:asset,decoration:const InputDecoration(labelText:'URL do recurso (opcional)')),
        TextField(controller:animation,decoration:const InputDecoration(labelText:'Chave da animação (opcional)')),
        SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Ativo no catálogo'),value:active,onChanged:(v)=>update(()=>active=v)),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Salvar'))],
    )));
    if(ok==true){
      final p=int.tryParse(price.text),d=int.tryParse(diamonds.text);
      if(name.text.trim().isEmpty||p==null||p<1||d==null||d<0){
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Confira nome, preço e recompensa.')));
      }else{
        await widget.act(()=>widget.service.saveGift(id:gift?['id']?.toString(),name:name.text,coinPrice:p,diamondReward:d,assetUrl:asset.text.trim().isEmpty?null:asset.text.trim(),animationKey:animation.text.trim().isEmpty?null:animation.text.trim(),isActive:active));
      }
    }
    name.dispose();price.dispose();diamonds.dispose();asset.dispose();animation.dispose();
  }

  Future<void> _cosmeticForm([Map<String,dynamic>? item]) async {
    final name=TextEditingController(text:item?['name']?.toString()??'');
    final description=TextEditingController(text:item?['description']?.toString()??'');
    final asset=TextEditingController(text:item?['asset_url']?.toString()??'');
    final animation=TextEditingController(text:item?['animation_key']?.toString()??'');
    String slot=item?['slot']?.toString()??'frame';
    bool active=item?['is_active']==true;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(
      title:Text(item==null?'Publicar cosmético':'Editar cosmético'),
      content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,maxLength:80,decoration:const InputDecoration(labelText:'Nome')),
        DropdownButtonFormField<String>(initialValue:slot,decoration:const InputDecoration(labelText:'Categoria'),items:const[
          DropdownMenuItem(value:'frame',child:Text('Moldura')),DropdownMenuItem(value:'entry_effect',child:Text('Efeito de entrada')),
          DropdownMenuItem(value:'profile_badge',child:Text('Emblema de perfil')),DropdownMenuItem(value:'banner',child:Text('Banner')),
        ],onChanged:(v)=>update(()=>slot=v??'frame')),
        TextField(controller:description,maxLines:2,decoration:const InputDecoration(labelText:'Descrição')),
        TextField(controller:asset,decoration:const InputDecoration(labelText:'URL pública do arquivo em /cosmetics/')),
        TextField(controller:animation,decoration:const InputDecoration(labelText:'Chave da animação (opcional)')),
        if(item!=null)SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Ativo no catálogo'),value:active,onChanged:(v)=>update(()=>active=v)),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Salvar'))],
    )));
    if(ok==true){
      if(name.text.trim().isEmpty||asset.text.trim().isEmpty){
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Informe nome e URL do arquivo.')));
      }else{
        await widget.act(() async {
          if(item==null){
            await widget.service.publishCosmetic(name:name.text,slot:slot,description:description.text,assetUrl:asset.text,animationKey:animation.text.trim().isEmpty?null:animation.text.trim());
          }else{
            await widget.service.updateCosmetic(item['id'].toString(),{'name':name.text.trim(),'slot':slot,'description':description.text.trim(),'asset_url':asset.text.trim(),'animation_key':animation.text.trim().isEmpty?null:animation.text.trim(),'is_active':active});
          }
        });
      }
    }
    name.dispose();description.dispose();asset.dispose();animation.dispose();
  }

  Future<void> _grant(Map<String,dynamic> item,{required bool cosmetic}) async {
    final publicId=TextEditingController();
    final quantity=TextEditingController(text:'1');
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(cosmetic?'Distribuir cosmético':'Distribuir presente'),
      content:SizedBox(width:360,child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text('Item: ${item['name']?.toString()??''}'),
        TextField(controller:publicId,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'ID público do usuário')),
        if(!cosmetic)TextField(controller:quantity,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Quantidade (1 a 100)')),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Distribuir'))],
    ));
    if(ok==true){
      final id=int.tryParse(publicId.text),count=int.tryParse(quantity.text);
      if(id==null||id<1||(!cosmetic&&(count==null||count<1||count>100))){
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('ID ou quantidade inválida.')));
      }else{
        await widget.act(() async {
          if(cosmetic){await widget.service.grantCosmetic(item['id'].toString(),id);}
          else{await widget.service.grantGift(item['id'].toString(),id,count!);}
        });
      }
    }
    publicId.dispose();quantity.dispose();
  }

  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(12),children:[
    Row(children:[const Expanded(child:Text('Presentes',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17))),FilledButton.tonalIcon(onPressed:()=>_giftForm(),icon:const Icon(Icons.add),label:const Text('Novo presente'))]),
    FutureBuilder<List<Map<String,dynamic>>>(future:widget.service.gifts(),builder:(context,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Text('Falha ao carregar presentes: ${s.error}');
      final gifts=s.data??[];
      if(gifts.isEmpty)return const ListTile(title:Text('Nenhum presente cadastrado.'));
      return Column(children:gifts.map((gift)=>Card(color:const Color(0xFF171020),child:ListTile(
        title:Text(gift['name']?.toString()??'Presente'),
        subtitle:Text('${gift['coin_price']} moedas • ${gift['diamond_reward']} diamantes • ${gift['is_active']==true?'Ativo':'Inativo'}'),
        trailing:Wrap(children:[
          IconButton(tooltip:'Distribuir',onPressed:()=>_grant(gift,cosmetic:false),icon:const Icon(Icons.card_giftcard)),
          IconButton(tooltip:'Editar',onPressed:()=>_giftForm(gift),icon:const Icon(Icons.edit_outlined)),
          Switch(value:gift['is_active']==true,onChanged:(v)=>widget.act(()=>widget.service.setGiftActive(gift['id'].toString(),v))),
        ]),
      ))).toList());
    }),
    const Divider(height:32),
    Row(children:[const Expanded(child:Text('Cosméticos e molduras',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17))),FilledButton.tonalIcon(onPressed:()=>_cosmeticForm(),icon:const Icon(Icons.add),label:const Text('Novo cosmético'))]),
    FutureBuilder<List<Map<String,dynamic>>>(future:widget.service.cosmetics(),builder:(context,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Text('Falha ao carregar cosméticos: ${s.error}');
      final items=s.data??[];
      if(items.isEmpty)return const ListTile(title:Text('Nenhum cosmético cadastrado.'));
      return Column(children:items.map((item)=>Card(color:const Color(0xFF171020),child:ListTile(
        title:Text(item['name']?.toString()??'Cosmético'),
        subtitle:Text('${item['slot']} • ${item['is_active']==true?'Ativo':'Inativo'}'),
        trailing:Wrap(children:[
          IconButton(tooltip:'Distribuir',onPressed:()=>_grant(item,cosmetic:true),icon:const Icon(Icons.redeem_outlined)),
          IconButton(tooltip:'Editar',onPressed:()=>_cosmeticForm(item),icon:const Icon(Icons.edit_outlined)),
          Switch(value:item['is_active']==true,onChanged:(v)=>widget.act(()=>widget.service.setCosmeticActive(item['id'].toString(),v))),
        ]),
      ))).toList());
    }),
  ]);
}
class _RoomsTab extends StatefulWidget {
  const _RoomsTab({required this.service, required this.act, required this.allowClose, required this.allowModeration});
  final AdminService service; final AdminAction act; final bool allowClose; final bool allowModeration;
  @override State<_RoomsTab> createState() => _RoomsTabState();
}
class _RoomsTabState extends State<_RoomsTab> {
  Future<void> _manageRoom(Map<String,dynamic> room) async {
    final roomId=room['id'].toString();
    List<Map<String,dynamic>> members=[],messages=[],bans=[];
    bool loading=true; String? error;
    Future<void> load() async {
      loading=true;
      try {
        final results=await Future.wait<List<Map<String,dynamic>>>([
          widget.service.roomMembers(roomId),
          widget.service.roomMessages(roomId,limit:50),
          widget.allowClose?widget.service.roomBans(roomId):Future.value(<Map<String,dynamic>>[]),
        ]);
        members=results[0];messages=results[1];bans=results[2];error=null;
      } catch(e){error=e.toString();}
      loading=false;
    }
    Future<void> banMember(Map<String,dynamic> member) async {
      final reason=TextEditingController();String duration='24h';bool permanent=false;
      final ok=await showDialog<bool>(context:context,builder:(dc)=>StatefulBuilder(builder:(dc,update)=>AlertDialog(
        title:Text('Bloquear ${member['display_name']??member['username']??'participante'}'),
        content:SizedBox(width:380,child:Column(mainAxisSize:MainAxisSize.min,children:[
          TextField(controller:reason,maxLength:300,decoration:const InputDecoration(labelText:'Motivo obrigatório')),
          DropdownButtonFormField<String>(initialValue:duration,decoration:const InputDecoration(labelText:'Duração'),items:const [
            DropdownMenuItem(value:'1h',child:Text('1 hora')),DropdownMenuItem(value:'24h',child:Text('24 horas')),
            DropdownMenuItem(value:'7d',child:Text('7 dias')),DropdownMenuItem(value:'30d',child:Text('30 dias')),
          ],onChanged:permanent?null:(v)=>update(()=>duration=v??'24h')),
          CheckboxListTile(contentPadding:EdgeInsets.zero,title:const Text('Bloqueio permanente'),value:permanent,onChanged:(v)=>update(()=>permanent=v??false)),
        ])),
        actions:[TextButton(onPressed:()=>Navigator.pop(dc,false),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(dc,true),child:const Text('Confirmar bloqueio'))],
      )));
      if(ok!=true){reason.dispose();return;}
      final why=reason.text.trim();reason.dispose();
      if(why.length<3){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Informe um motivo com pelo menos 3 caracteres.')));return;}
      final now=DateTime.now();
      final expiry=permanent?null:duration=='1h'?now.add(const Duration(hours:1)):duration=='7d'?now.add(const Duration(days:7)):duration=='30d'?now.add(const Duration(days:30)):now.add(const Duration(hours:24));
      await widget.act(()=>widget.service.manageRoomBan(roomId:roomId,targetUserId:member['user_id'].toString(),action:'ban',expiresAt:expiry,permanent:permanent,reason:why));
      await load();
    }
    await load();if(!mounted)return;
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(dc,update)=>AlertDialog(
      title:Text('Gerenciar sala: ${room['name']}'),
      content:SizedBox(width:520,height:520,child:loading?const Center(child:CircularProgressIndicator()):error!=null?Text('Falha ao carregar dados: $error'):ListView(children:[
        const Text('Participantes ativos',style:TextStyle(fontWeight:FontWeight.w800)),
        if(members.isEmpty)const ListTile(title:Text('Nenhum participante ativo.')),
        ...members.map((member){
          final name=member['display_name']??member['username']??'Usuário';
          return ListTile(title:Text('$name'),subtitle:Text('ID #${member['public_id']??'—'} • ${member['room_role']??'participante'}'),
            trailing:Wrap(children:[
              if(widget.allowClose)IconButton(tooltip:'Bloquear participante',icon:const Icon(Icons.block,color:Colors.redAccent),onPressed:()async{await banMember(member);if(mounted)update((){});}),
              IconButton(tooltip:'Remover participante',icon:const Icon(Icons.person_remove_outlined,color:Colors.redAccent),onPressed:()async{
                final ok=await showDialog<bool>(context:dc,builder:(cc)=>AlertDialog(title:const Text('Remover participante?'),content:Text('Deseja remover $name desta sala?'),actions:[
                  TextButton(onPressed:()=>Navigator.pop(cc,false),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(cc,true),child:const Text('Remover'))]));
                if(ok!=true)return;await widget.act(()=>widget.service.removeRoomMember(roomId,member['user_id'].toString()));await load();if(mounted)update((){});
              }),
            ]));
        }),
        if(widget.allowClose)...[
          const Divider(height:28),const Text('Bloqueios da sala',style:TextStyle(fontWeight:FontWeight.w800)),
          if(bans.isEmpty)const ListTile(title:Text('Nenhum bloqueio registrado.')),
          ...bans.map((ban){
            final permanent=ban['is_permanent']==true;final expiry=DateTime.tryParse(ban['expires_at']?.toString()??'');
            final active=permanent||(expiry!=null&&expiry.isAfter(DateTime.now()));
            final label=permanent?'Permanente':active?'Ativo até ${expiry?.toLocal()}':'Expirado';
            return ListTile(title:Text('Usuário: ${ban['user_id']} • $label'),subtitle:Text('Motivo: ${ban['reason']??'—'}'),
              trailing:active?TextButton(onPressed:()async{
                await widget.act(()=>widget.service.manageRoomBan(roomId:roomId,targetUserId:ban['user_id'].toString(),action:'unban'));
                await load();if(mounted)update((){});
              },child:const Text('Desbloquear')):null);
          }),
        ],
        const Divider(height:28),const Text('Mensagens recentes',style:TextStyle(fontWeight:FontWeight.w800)),
        if(messages.isEmpty)const ListTile(title:Text('Nenhuma mensagem encontrada.')),
        ...messages.map((message){
          final sender=message['sender_username']??'Usuário';final content=message['content']?.toString()??'';
          return ListTile(title:Text('@$sender'),subtitle:Text(content,maxLines:3,overflow:TextOverflow.ellipsis),
            trailing:IconButton(tooltip:'Apagar mensagem',icon:const Icon(Icons.delete_outline,color:Colors.redAccent),onPressed:()async{
              final ok=await showDialog<bool>(context:dc,builder:(cc)=>AlertDialog(title:const Text('Apagar mensagem?'),content:const Text('Esta ação não poderá ser desfeita.'),actions:[
                TextButton(onPressed:()=>Navigator.pop(cc,false),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(cc,true),child:const Text('Apagar'))]));
              if(ok!=true)return;await widget.act(()=>widget.service.deleteRoomMessage(message['message_id'].toString()));await load();if(mounted)update((){});
            }));
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(dc),child:const Text('Fechar'))],
    )));
  }
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(12),children:[
    const Text('Salas ativas e solicitações de capa pendentes.'),
    FutureBuilder(future:widget.service.rooms(),builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Text('Falha ao carregar salas: ${s.error}');
      final rooms=s.data??[];
      return Column(children:rooms.map((room)=>Card(color:const Color(0xFF171020),child:ListTile(
        title:Text(room['name'].toString()),subtitle:Text(room['is_live']==true?'Ao vivo':'Inativa'),
        trailing:Wrap(children:[
          if(widget.allowModeration)IconButton(tooltip:'Gerenciar participantes e mensagens',icon:const Icon(Icons.manage_accounts_outlined),onPressed:()=>_manageRoom(room)),
          if(widget.allowClose)IconButton(tooltip:'Fechar sala',icon:const Icon(Icons.meeting_room_outlined),onPressed:()=>widget.act(()=>widget.service.closeRoom(room['id'].toString()))),
        ]),
      ))).toList());
    }),
    if(widget.allowClose)...[
      const Divider(),const Text('Capas pendentes',style:TextStyle(fontWeight:FontWeight.w800)),
      FutureBuilder(future:widget.service.coverRequests(),builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
        if(s.hasError)return Text('Falha ao carregar solicitações: ${s.error}');
        final requests=s.data??[];
        return Column(children:requests.map((request)=>ListTile(title:Text('Solicitação ${request['id']}'),subtitle:Text('Sala: ${request['room_id']}'),
          trailing:Wrap(children:[
            IconButton(onPressed:()=>widget.act(()=>widget.service.reviewCover(request['id'].toString(),true)),icon:const Icon(Icons.check,color:Colors.green)),
            IconButton(onPressed:()=>widget.act(()=>widget.service.reviewCover(request['id'].toString(),false)),icon:const Icon(Icons.close,color:Colors.redAccent)),
          ]))).toList());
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
