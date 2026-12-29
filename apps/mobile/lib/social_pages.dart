// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'social_services.dart';
import 'direct_chat_page.dart';
import 'profile_page.dart';

class SocialHubPage extends StatefulWidget {
  const SocialHubPage({super.key, this.initialTab = 0});
  final int initialTab;
  @override
  State<SocialHubPage> createState() => _SocialHubPageState();
}
class _SocialHubPageState extends State<SocialHubPage> with SingleTickerProviderStateMixin {
  late final TabController tabs;
  final service = Nativa6SocialService();
  @override
  void initState() { super.initState(); tabs = TabController(length: 5, vsync: this, initialIndex: widget.initialTab < 0 ? 0 : widget.initialTab > 4 ? 4 : widget.initialTab); }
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
      if (s.connectionState == ConnectionState.waiting) {
       return const Center(child: CircularProgressIndicator());
     }
      if(s.hasError) { return Center(child:Text('Falha na busca: ${s.error}')); }
      final rows=s.data??[];
      if(rows.isEmpty)return const Center(child:Text('Nenhuma pessoa encontrada.'));
      return ListView.builder(itemCount:rows.length,itemBuilder:(context,i){
        final p=rows[i]; final avatar=p['avatar_url']?.toString();
        return ListTile(leading:CircleAvatar(backgroundImage:avatar==null?null:NetworkImage(avatar),child:avatar==null?const Icon(Icons.person):null),
          title:Text((p['display_name']??p['username']??'Pessoa').toString()),subtitle:Text('@${p['username']??''} • ID Nativa6: ${p['public_id']??'—'}'),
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
  FutureBuilder<List<Map<String,dynamic>>>(future:requests,builder:(c,s){if(s.hasError)return ListTile(title:Text('Erro: ${s.error}'));final rows=s.data??[];return Column(children:rows.map((r){final p=r['profiles'] as Map<String,dynamic>?;return ListTile(title:Text((p?['display_name']??p?['username']??'Pessoa').toString()),subtitle:Text('ID Nativa6: ${p?['public_id']??'—'} • Quer adicionar você'),trailing:Wrap(children:[IconButton(onPressed:()=>respond(r['id'].toString(),true),icon:const Icon(Icons.check)),IconButton(onPressed:()=>respond(r['id'].toString(),false),icon:const Icon(Icons.close))]));}).toList());}),
  const Divider(),const Padding(padding:EdgeInsets.all(12),child:Text('Meus amigos',style:TextStyle(fontWeight:FontWeight.bold))),
  FutureBuilder<List<Map<String,dynamic>>>(future:friends,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError)return ListTile(title:Text('Erro: ${s.error}'));final rows=s.data??[];if(rows.isEmpty)return const ListTile(title:Text('Você ainda não tem amigos.'));return Column(children:rows.map((r){final p=r['profiles'] as Map<String,dynamic>?;final id=r['friend_id'].toString();return ListTile(leading:const CircleAvatar(child:Icon(Icons.person)),title:Text((p?['display_name']??p?['username']??'Pessoa').toString()),subtitle:Text('ID Nativa6: ${p?['public_id']??'—'}'),trailing:IconButton(icon:const Icon(Icons.chat),onPressed:()async{final chat=await widget.service.openConversation(id);if(context.mounted)await Navigator.push(context,MaterialPageRoute(builder:(_)=>DirectChatPage(conversationId:chat,title:(p?['display_name']??'Conversa').toString(),service:widget.service)));}));}).toList());})
 ]));
}

class ConversationsTab extends StatefulWidget {
  const ConversationsTab({super.key, required this.service});
  final Nativa6SocialService service;

  @override
  State<ConversationsTab> createState() => _ConversationsTabState();
}

class _ConversationsTabState extends State<ConversationsTab> {
  late Future<List<Map<String, dynamic>>> future;
  RealtimeChannel? channel;

  @override
  void initState() {
    super.initState();
    future = widget.service.conversations();
    channel = Supabase.instance.client
        .channel('my-conversations-${Supabase.instance.client.auth.currentUser?.id ?? 'user'}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'conversation_messages',
          callback: (_) {
            if (mounted) {
              setState(() {
                future = widget.service.conversations();
              });
            }
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    final activeChannel = channel;
    if (activeChannel != null) {
      Supabase.instance.client.removeChannel(activeChannel);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) return Center(child: Text('Erro: ${snapshot.error}'));
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('Suas conversas aparecerão aqui.'));
          }
          return ListView(
            children: rows.map((row) {
              final conversation = row['conversations'] as Map<String, dynamic>?;
              final id = row['conversation_id'].toString();
              final title = (conversation?['title'] ?? 'Conversa privada').toString();
              return ListTile(
                leading: const CircleAvatar(child: Icon(Icons.chat)),
                title: Text(title),
                subtitle: const Text('Toque para abrir o histórico'),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DirectChatPage(
                        conversationId: id,
                        title: title,
                        service: widget.service,
                      ),
                    ),
                  );
                  if (mounted) {
                    setState(() {
                      future = widget.service.conversations();
                    });
                  }
                },
              );
            }).toList(),
          );
        },
      );
}

class NotificationsTab extends StatefulWidget {
 const NotificationsTab({super.key,required this.service});final Nativa6SocialService service;
 @override State<NotificationsTab> createState()=>_NotificationsTabState();
}
class _NotificationsTabState extends State<NotificationsTab>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=widget.service.notifications();}
 Future<void> reload() async {
   setState(()=>future=widget.service.notifications());
   await future;
 }
 Future<void> markAllRead(List<Map<String,dynamic>> rows) async {
   final unread=rows.where((n)=>n['is_read']!=true).toList();
   if(unread.isEmpty)return;
   try {
     await widget.service.markAllNotificationsRead();
     if(mounted)setState(()=>future=widget.service.notifications());
   } catch(e) {
     if (mounted) {
       ScaffoldMessenger.of(context).showSnackBar(
         SnackBar(content: Text('Não foi possível marcar os avisos: $e')),
       );
     }
   }
 }
 @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,dynamic>>>(
   future:future,
   builder:(c,s){
     if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
     if (s.hasError) {
       return Center(child: Column(mainAxisSize: MainAxisSize.min, children:[
       Text('Erro ao carregar avisos: ${s.error}'),
       const SizedBox(height:8),
       OutlinedButton.icon(onPressed:()=>setState(()=>future=widget.service.notifications()),icon:const Icon(Icons.refresh),label:const Text('Tentar novamente')),
       ]));
     }
     final rows=s.data??[];
     final unread=rows.where((n)=>n['is_read']!=true).length;
     return RefreshIndicator(onRefresh:reload,child:rows.isEmpty
       ? ListView(children:const [SizedBox(height:100),Center(child:Text('Nenhum aviso por enquanto.'))])
       : ListView(padding:const EdgeInsets.symmetric(vertical:8),children:[
         Padding(padding:const EdgeInsets.fromLTRB(16,8,16,12),child:Row(children:[
           Expanded(child:Text(unread==0?'Todos os avisos foram lidos':'$unread aviso(s) não lido(s)',style:Theme.of(context).textTheme.titleSmall)),
           TextButton.icon(
             onPressed:unread==0?null:()=>markAllRead(rows),
             icon:const Icon(Icons.done_all),
             label:const Text('Marcar todos como lidos'),
           ),
         ])),
         ...rows.map((n)=>ListTile(
           leading:CircleAvatar(
             backgroundColor:n['is_read']==true?Theme.of(context).colorScheme.surfaceContainerHighest:Theme.of(context).colorScheme.primaryContainer,
             child:Icon(n['is_read']==true?Icons.notifications_none:Icons.notifications_active),
           ),
           title:Text(n['title']?.toString()??'Aviso',style:TextStyle(fontWeight:n['is_read']==true?FontWeight.normal:FontWeight.bold)),
           subtitle:Text(n['body']?.toString()??''),
           trailing:n['is_read']==true?null:const Icon(Icons.circle,size:9),
           onTap:()async{
             if(n['is_read']==true)return;
             try {
               await widget.service.markNotificationRead(n['id'].toString());
               if(mounted)setState(()=>future=widget.service.notifications());
             } catch (e) {
               if (!context.mounted) return;
               ScaffoldMessenger.of(context).showSnackBar(
                 SnackBar(content: Text('Não foi possível atualizar o aviso: $e')),
               );
             }
           },
         )),
       ]),
     );
   },
 );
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
 @override Widget build(BuildContext context)=>RefreshIndicator(onRefresh:()async=>setState(reload),child:ListView(padding:const EdgeInsets.all(12),children:[
  FutureBuilder<Map<String,dynamic>>(future:wallet,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();if(s.hasError)return Text('Erro na carteira: ${s.error}');final w=s.data??{};return Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const Text('Minha carteira'),const SizedBox(height:10),
   Text('${w['balance']??0} moedas',style:Theme.of(context).textTheme.headlineMedium),
   Text('${w['diamonds']??0} diamantes',style:Theme.of(context).textTheme.titleMedium),
   const SizedBox(height:8),const Text('Recargas serão ativadas após a integração segura do provedor de pagamentos.')
  ])));}),
  const SizedBox(height:12),Text('Minha mochila',style:Theme.of(context).textTheme.titleLarge),
  FutureBuilder<List<Map<String,dynamic>>>(future:inventory,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();if(s.hasError)return Text('Erro: ${s.error}');final rows=s.data??[];if(rows.isEmpty)return const ListTile(title:Text('Sua mochila está vazia.'));return Column(children:rows.map((r){final gift=r['gift_catalog'] as Map<String,dynamic>?;return ListTile(leading:const Icon(Icons.card_giftcard),title:Text((gift?['name']??'Presente').toString()),trailing:Text('x${r['quantity']}'));}).toList());}),
  const Divider(),Text('Histórico de movimentações',style:Theme.of(context).textTheme.titleLarge),
  FutureBuilder<List<Map<String,dynamic>>>(future:history,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();if(s.hasError)return Text('Erro: ${s.error}');final rows=s.data??[];if(rows.isEmpty)return const ListTile(title:Text('Nenhuma movimentação.'));return Column(children:rows.map((r)=>ListTile(leading:Icon(r['type']=='credit'?Icons.add_circle:Icons.remove_circle),title:Text(r['description']?.toString()??'Movimentação'),subtitle:Text('${r['currency']} • ${r['status']}'),trailing:Text('${r['type']=='credit'?'+':'-'}${r['amount']}'))).toList());})
 ]));
}
