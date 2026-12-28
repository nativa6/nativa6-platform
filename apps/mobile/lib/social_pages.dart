// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'social_services.dart';
import 'profile_page.dart';

class SocialHubPage extends StatefulWidget {
  const SocialHubPage({super.key});
  @override
  State<SocialHubPage> createState() => _SocialHubPageState();
}
class _SocialHubPageState extends State<SocialHubPage> with SingleTickerProviderStateMixin {
  late final TabController tabs;
  final service = Nativa6SocialService();
  @override
  void initState() { super.initState(); tabs = TabController(length: 5, vsync: this); }
  @override
  void dispose() { tabs.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Column(children: [
    Material(color: Theme.of(context).colorScheme.surface, child: TabBar(controller: tabs, isScrollable: true,
      tabs: const [Tab(text:'Descobrir'),Tab(text:'Amigos'),Tab(text:'Conversas'),Tab(text:'Avisos'),Tab(text:'Carteira')])),
    Expanded(child: TabBarView(controller: tabs, children: [
      DiscoverTab(service: service),
      FriendsTab(service: service),
      ConversationsTab(service: service),
      NotificationsTab(service: service),
      WalletTab(service: service),
    ])),
  ]);
}

class DiscoverTab extends StatefulWidget {
  const DiscoverTab({super.key, required this.service});
  final Nativa6SocialService service;
  @override State<DiscoverTab> createState()=>_DiscoverTabState();
}
class _DiscoverTabState extends State<DiscoverTab> {
  final search=TextEditingController(); Future<List<Map<String,dynamic>>>? future;
  @override void initState(){super.initState(); future=widget.service.discover();}
  @override void dispose(){search.dispose();super.dispose();}
  void reload()=>setState(()=>future=widget.service.discover(query:search.text));
  @override Widget build(BuildContext context)=>Column(children:[
    Padding(padding:const EdgeInsets.all(12),child:TextField(controller:search,decoration:InputDecoration(hintText:'Buscar pessoas',prefixIcon:const Icon(Icons.search),suffixIcon:IconButton(onPressed:reload,icon:const Icon(Icons.arrow_forward))),onSubmitted:(_)=>reload())),
    Expanded(child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){
      if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(s.hasError) { return Center(child:Text('Falha na busca: ${s.error}')); }
      final rows=s.data??[];
      if(rows.isEmpty)return const Center(child:Text('Nenhuma pessoa encontrada.'));
      return ListView.builder(itemCount:rows.length,itemBuilder:(context,i){
        final p=rows[i]; final avatar=p['avatar_url']?.toString();
        return ListTile(leading:CircleAvatar(backgroundImage:avatar==null?null:NetworkImage(avatar),child:avatar==null?const Icon(Icons.person):null),
          title:Text((p['display_name']??p['username']??'Pessoa').toString()),subtitle:Text('@${p['username']??''}'),
          trailing: PopupMenuButton<String>(
            onSelected: (v) async {
              try {
                if (v == 'friend') {
                  await widget.service.sendFriendRequest(p['id'].toString());
                } else {
                  final id = await widget.service.openConversation(p['id'].toString());
                  if (context.mounted) {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) =>
                      DirectChatPage(conversationId: id, title: (p['display_name'] ?? p['username'] ?? 'Conversa').toString(), service: widget.service)));
                  }
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ação concluída.')));
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível concluir: $e')));
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'friend', child: Text('Adicionar aos amigos')),
              PopupMenuItem(value: 'chat', child: Text('Enviar mensagem')),
            ],
          ),
          onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>PublicProfilePage(userId:p['id'].toString()))));
      });
    }))
  ]);
}

class FriendsTab extends StatefulWidget {
  const FriendsTab({super.key,required this.service}); final Nativa6SocialService service;
  @override State<FriendsTab> createState()=>_FriendsTabState();
}
class _FriendsTabState extends State<FriendsTab>{
 Future<List<Map<String,dynamic>>>? friends,requests;
 @override void initState(){super.initState();reload();}
 void reload(){friends=widget.service.friends();requests=widget.service.incomingRequests();}
 Future<void> respond(String id,bool accept)async{await widget.service.respondFriendRequest(id,accept:accept);setState(reload);}
 @override Widget build(BuildContext context)=>RefreshIndicator(onRefresh:()async=>setState(reload),child:ListView(children:[
  const Padding(padding:EdgeInsets.all(12),child:Text('Solicitações recebidas',style:TextStyle(fontWeight:FontWeight.bold))),
  FutureBuilder<List<Map<String,dynamic>>>(future:requests,builder:(c,s){if(s.hasError)return ListTile(title:Text('Erro: ${s.error}'));final rows=s.data??[];return Column(children:rows.map((r){final p=r['profiles'] as Map<String,dynamic>?;return ListTile(title:Text((p?['display_name']??p?['username']??'Pessoa').toString()),subtitle:const Text('Quer adicionar você'),trailing:Wrap(children:[IconButton(onPressed:()=>respond(r['id'].toString(),true),icon:const Icon(Icons.check)),IconButton(onPressed:()=>respond(r['id'].toString(),false),icon:const Icon(Icons.close))]));}).toList());}),
  const Divider(),const Padding(padding:EdgeInsets.all(12),child:Text('Meus amigos',style:TextStyle(fontWeight:FontWeight.bold))),
  FutureBuilder<List<Map<String,dynamic>>>(future:friends,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError)return ListTile(title:Text('Erro: ${s.error}'));final rows=s.data??[];if(rows.isEmpty)return const ListTile(title:Text('Você ainda não tem amigos.'));return Column(children:rows.map((r){final p=r['profiles'] as Map<String,dynamic>?;final id=r['friend_id'].toString();return ListTile(leading:const CircleAvatar(child:Icon(Icons.person)),title:Text((p?['display_name']??p?['username']??'Pessoa').toString()),trailing:IconButton(icon:const Icon(Icons.chat),onPressed:()async{final chat=await widget.service.openConversation(id);if(context.mounted)await Navigator.push(context,MaterialPageRoute(builder:(_)=>DirectChatPage(conversationId:chat,title:(p?['display_name']??'Conversa').toString(),service:widget.service)));}));}).toList());})
 ]));
}

class ConversationsTab extends StatefulWidget {
 const ConversationsTab({super.key,required this.service});final Nativa6SocialService service;
 @override State<ConversationsTab> createState()=>_ConversationsTabState();
}
class _ConversationsTabState extends State<ConversationsTab>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=widget.service.conversations();}
 @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError)return Center(child:Text('Erro: ${s.error}'));final rows=s.data??[];if(rows.isEmpty)return const Center(child:Text('Suas conversas aparecerão aqui.'));return ListView(children:rows.map((r){final conv=r['conversations'] as Map<String,dynamic>?;final id=r['conversation_id'].toString();return ListTile(leading:const CircleAvatar(child:Icon(Icons.chat)),title:Text((conv?['title']??'Conversa privada').toString()),subtitle:Text('Toque para abrir o histórico'),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DirectChatPage(conversationId:id,title:(conv?['title']??'Conversa').toString(),service:widget.service))));}).toList());});
}

class DirectChatPage extends StatefulWidget {
 const DirectChatPage({super.key,required this.conversationId,required this.title,required this.service});
 final String conversationId,title;final Nativa6SocialService service;
 @override State<DirectChatPage> createState()=>_DirectChatPageState();
}
class _DirectChatPageState extends State<DirectChatPage>{
 final controller=TextEditingController();bool busy=false;late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=widget.service.messages(widget.conversationId);}
 @override void dispose(){controller.dispose();super.dispose();}
 Future<void> send()async{final text=controller.text.trim();if(text.isEmpty)return;setState(()=>busy=true);try{await widget.service.sendMessage(widget.conversationId,text);controller.clear();setState(()=>future=widget.service.messages(widget.conversationId));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Falha ao enviar: $e')));}finally{if(mounted)setState(()=>busy=false);}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.title)),body:Column(children:[
  Expanded(child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError)return Center(child:Text('Erro: ${s.error}'));final rows=s.data??[];return ListView.builder(reverse:false,itemCount:rows.length,itemBuilder:(c,i){final m=rows[i];final own=m['sender_id']==Supabase.instance.client.auth.currentUser?.id;return Align(alignment:own?Alignment.centerRight:Alignment.centerLeft,child:Card(child:Padding(padding:const EdgeInsets.all(12),child:Text(m['content'].toString()))));});})),
  SafeArea(child:Padding(padding:const EdgeInsets.all(8),child:Row(children:[Expanded(child:TextField(controller:controller,decoration:const InputDecoration(hintText:'Mensagem'))),IconButton(onPressed:busy?null:send,icon:const Icon(Icons.send))])))
 ]));
}

class NotificationsTab extends StatefulWidget {
 const NotificationsTab({super.key,required this.service});final Nativa6SocialService service;
 @override State<NotificationsTab> createState()=>_NotificationsTabState();
}
class _NotificationsTabState extends State<NotificationsTab>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=widget.service.notifications();}
 @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError)return Center(child:Text('Erro: ${s.error}'));final rows=s.data??[];if(rows.isEmpty)return const Center(child:Text('Nenhuma notificação.'));return ListView(children:rows.map((n)=>ListTile(leading:Icon(n['is_read']==true?Icons.notifications_none:Icons.notifications_active),title:Text(n['title'].toString()),subtitle:Text(n['body'].toString()),onTap:()async{await widget.service.markNotificationRead(n['id'].toString());setState(()=>future=widget.service.notifications());})).toList());});
}

class WalletTab extends StatefulWidget {
 const WalletTab({super.key,required this.service});final Nativa6SocialService service;
 @override State<WalletTab> createState()=>_WalletTabState();
}
class _WalletTabState extends State<WalletTab>{
 late Future<Map<String,dynamic>> wallet;
 late Future<List<Map<String,dynamic>>> history,inventory;
 @override void initState(){super.initState();reload();}
 void reload(){wallet=widget.service.wallet();history=widget.service.walletHistory();inventory=widget.service.inventory();}
  bool _selfGiftBusy = false;

  Future<void> _openSelfGiftShop() async {
    try {
      final gifts = await widget.service.giftCatalog();
      if (!mounted) return;
      if (gifts.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('O catálogo de presentes está vazio.')),
        );
        return;
      }

      var selectedGiftId = gifts.first['id'].toString();
      var quantity = 1;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Presentear a mim mesmo'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedGiftId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Presente'),
                  items: gifts.map((gift) => DropdownMenuItem(
                    value: gift['id'].toString(),
                    child: Text(
                      '${gift['name']} • ${gift['coin_price']} moedas',
                      overflow: TextOverflow.ellipsis,
                    ),
                  )).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selectedGiftId = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  initialValue: '1',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Quantidade',
                    helperText: 'Máximo de 100 por compra',
                  ),
                  onChanged: (value) {
                    final parsed = int.tryParse(value);
                    setDialogState(() {
                      quantity = parsed == null ? 1 : parsed.clamp(1, 100).toInt();
                    });
                  },
                ),
                const SizedBox(height: 8),
                const Text(
                  'O presente vai para sua mochila. Compras para si mesmo não geram diamantes.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: _selfGiftBusy
                    ? null
                    : () => Navigator.pop(dialogContext),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: _selfGiftBusy ? null : () async {
                  setDialogState(() => _selfGiftBusy = true);
                  try {
                    await widget.service.purchaseGiftForSelf(
                      selectedGiftId,
                      quantity: quantity,
                    );
                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                    if (mounted) {
                      setState(reload);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Presente adicionado à sua mochila.'),
                        ),
                      );
                    }
                  } catch (error) {
                    if (dialogContext.mounted) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(content: Text('Não foi possível comprar: $error')),
                      );
                    }
                  } finally {
                    _selfGiftBusy = false;
                  }
                },
                child: const Text('Comprar para mim'),
              ),
            ],
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível abrir os presentes: $error')),
        );
      }
    }
  }


 @override Widget build(BuildContext context)=>RefreshIndicator(onRefresh:()async=>setState(reload),child:ListView(padding:const EdgeInsets.all(12),children:[
  FutureBuilder<Map<String,dynamic>>(future:wallet,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();if(s.hasError)return Text('Erro na carteira: ${s.error}');final w=s.data??{};return Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const Text('Minha carteira'),const SizedBox(height:10),
   Text('${w['balance']??0} moedas',style:Theme.of(context).textTheme.headlineMedium),
   Text('${w['diamonds']??0} diamantes',style:Theme.of(context).textTheme.titleMedium),
   const SizedBox(height:8),const Text('Recargas serão ativadas após a integração segura do provedor de pagamentos.')
  ])));}),
  const SizedBox(height:12),
  FilledButton.icon(
    onPressed: _selfGiftBusy ? null : _openSelfGiftShop,
    icon: const Icon(Icons.card_giftcard),
    label: const Text('Presentear a mim mesmo'),
  ),
  const SizedBox(height:12),
  Text('Minha mochila',style:Theme.of(context).textTheme.titleLarge),
  FutureBuilder<List<Map<String,dynamic>>>(future:inventory,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();if(s.hasError)return Text('Erro: ${s.error}');final rows=s.data??[];if(rows.isEmpty)return const ListTile(title:Text('Sua mochila está vazia.'));return Column(children:rows.map((r){final gift=r['gift_catalog'] as Map<String,dynamic>?;return ListTile(leading:const Icon(Icons.card_giftcard),title:Text((gift?['name']??'Presente').toString()),trailing:Text('x${r['quantity']}'));}).toList());}),
  const Divider(),Text('Histórico de movimentações',style:Theme.of(context).textTheme.titleLarge),
  FutureBuilder<List<Map<String,dynamic>>>(future:history,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();if(s.hasError)return Text('Erro: ${s.error}');final rows=s.data??[];if(rows.isEmpty)return const ListTile(title:Text('Nenhuma movimentação.'));return Column(children:rows.map((r)=>ListTile(leading:Icon(r['type']=='credit'?Icons.add_circle:Icons.remove_circle),title:Text(r['description']?.toString()??'Movimentação'),subtitle:Text('${r['currency']} • ${r['status']}'),trailing:Text('${r['type']=='credit'?'+':'-'}${r['amount']}'))).toList());})
 ]));
}
