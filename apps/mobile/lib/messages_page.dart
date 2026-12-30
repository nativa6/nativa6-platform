import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'messages_service.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});
  @override
  State<MessagesPage> createState() => _MessagesPageState();
}
class _MessagesPageState extends State<MessagesPage> {
  final _service = MessagesService();
  int _tab = 0;
  late Future<List<Map<String, dynamic>>> _future = _load();
  Future<List<Map<String, dynamic>>> _load() => _service.load(filter: MessageFilter.values[_tab]);
  void _select(int index) => setState(() { _tab = index; _future = _load(); });
  Future<void> _open(Map<String, dynamic> row) async {
    final id = row['conversation_id'].toString();
    await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => _ConversationView(conversationId: id, profile: row['profile'] as Map<String, dynamic>)));
    if (mounted) setState(() => _future = _load());
  }
  @override
  Widget build(BuildContext context) => Column(children: [
    SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(children: List.generate(4, (i) => Padding(padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(label: Text(['Todos','Online','Chat frequente','Sem resposta'][i]), selected: _tab == i, onSelected: (_) => _select(i)))))),
    Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(future: _future, builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
      if (snapshot.hasError) return Center(child: Text('Não foi possível carregar mensagens.\n${snapshot.error}', textAlign: TextAlign.center));
      final rows = snapshot.data ?? [];
      if (rows.isEmpty) return const Center(child: Text('Nenhuma conversa nesta categoria.'));
      return RefreshIndicator(onRefresh: () async => setState(() => _future = _load()), child: ListView.builder(itemCount: rows.length,
        itemBuilder: (context, i) {
          final row = rows[i], p = row['profile'] as Map<String, dynamic>, latest = row['latest'] as Map<String, dynamic>?;
          final name = (p['display_name'] ?? p['username'] ?? 'Usuário').toString();
          return ListTile(leading: CircleAvatar(backgroundImage: p['avatar_url'] == null ? null : NetworkImage(p['avatar_url'].toString()), child: p['avatar_url'] == null ? const Icon(Icons.person) : null),
            title: Text(name), subtitle: Text(latest?['content']?.toString() ?? 'Inicie uma conversa', maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: row['online'] == true ? const Icon(Icons.circle, size: 10, color: Colors.greenAccent) : null,
            onTap: () => _open(row));
        }));
    })),
  ]);
}

class _ConversationView extends StatefulWidget {
  const _ConversationView({required this.conversationId, required this.profile});
  final String conversationId;
  final Map<String, dynamic> profile;
  @override
  State<_ConversationView> createState() => _ConversationViewState();
}
class _ConversationViewState extends State<_ConversationView> {
  final _text = TextEditingController();
  bool _sending = false;
  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client.from('conversation_messages').select('id,content,sender_id,created_at')
      .eq('conversation_id', widget.conversationId).isFilter('deleted_at', null).order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }
  Future<void> _send() async {
    final content = _text.text.trim(); if (content.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await Supabase.instance.client.from('conversation_messages').insert({'conversation_id':widget.conversationId,'sender_id':Supabase.instance.client.auth.currentUser!.id,'content':content,'message_type':'text'});
      _text.clear(); if (mounted) setState(() {});
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao enviar: $e'))); }
    finally { if (mounted) setState(() => _sending = false); }
  }
  @override
  void dispose() { _text.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text((widget.profile['display_name'] ?? widget.profile['username'] ?? 'Conversa').toString())),
    body: Column(children: [
      Expanded(child: FutureBuilder<List<Map<String,dynamic>>>(future: _load(), builder: (context,s) {
        if (s.connectionState == ConnectionState.waiting) return const Center(child:CircularProgressIndicator());
        if (s.hasError) return Center(child:Text('Erro ao carregar mensagens: ${s.error}'));
        final rows=s.data ?? [];
        return ListView.builder(reverse:false,padding:const EdgeInsets.all(12),itemCount:rows.length,itemBuilder:(context,i) {
          final m=rows[i], mine=m['sender_id']==Supabase.instance.client.auth.currentUser?.id;
          return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(margin:const EdgeInsets.symmetric(vertical:4),padding:const EdgeInsets.all(12),
            decoration:BoxDecoration(color:mine?const Color(0xFF63319A):const Color(0xFF21182D),borderRadius:BorderRadius.circular(14)),child:Text(m['content'].toString())));
        });
      })),
      SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(10),child:Row(children:[
        Expanded(child:TextField(controller:_text,decoration:const InputDecoration(hintText:'Mensagem...'),textInputAction:TextInputAction.send,onSubmitted:(_) => _send())),
        IconButton(onPressed:_sending?_nullSend:_send,icon:_sending?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.send,color:Color(0xFFB77BFF)))
      ])))
    ]));
  VoidCallback? get _nullSend => null;
}
