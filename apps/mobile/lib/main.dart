// Flutter stable atual sinaliza a biblioteca Material como depreciada durante a transição.
// Mantemos Material 3 para compatibilidade da beta enquanto o SDK evolui.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const projectUrl = 'https://gxjtqltkcfmuerngucba.supabase.co';
const violet = Color(0xFF9B6BFF);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Nativa6App());
}

class Nativa6App extends StatefulWidget {
  const Nativa6App({super.key});
  @override
  State<Nativa6App> createState() => _Nativa6AppState();
}

class _Nativa6AppState extends State<Nativa6App> {
  bool loading = true;
  bool connected = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getString('nativa6_publishable_key');
    if (key != null && key.isNotEmpty) {
      try {
        await Supabase.initialize(url: projectUrl, publishableKey: key);
        connected = true;
      } catch (_) {}
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _connect(String key) async {
    await Supabase.initialize(url: projectUrl, publishableKey: key.trim());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('nativa6_publishable_key', key.trim());
    if (mounted) setState(() => connected = true);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Nativa6 Beta',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(seedColor: violet, brightness: Brightness.dark),
      scaffoldBackgroundColor: const Color(0xFF100D16),
      useMaterial3: true,
    ),
    home: loading
        ? const Scaffold(body: Center(child: CircularProgressIndicator()))
        : connected
            ? const AuthGate()
            : SetupPage(onConnect: _connect),
  );
}

class SetupPage extends StatefulWidget {
  const SetupPage({super.key, required this.onConnect});
  final Future<void> Function(String) onConnect;
  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  final keyController = TextEditingController();
  String? error;
  bool busy = false;

  @override
  void dispose() {
    keyController.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() { busy = true; error = null; });
    try {
      if (keyController.text.trim().isEmpty) {
        throw Exception('Informe a publishable key do Supabase.');
      }
      await widget.onConnect(keyController.text);
    } catch (_) {
      if (mounted) setState(() => error = 'Não foi possível conectar. Confira a chave pública.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.forum_rounded, size: 68, color: violet),
        const SizedBox(height: 12),
        const Text('NATIVA6', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, letterSpacing: 3)),
        const SizedBox(height: 8),
        const Text('Conectar ao banco de testes'),
        const SizedBox(height: 24),
        TextField(controller: keyController, obscureText: true,
          decoration: const InputDecoration(labelText: 'Publishable key do Supabase')),
        if (error != null) Padding(
          padding: const EdgeInsets.all(8),
          child: Text(error!, style: const TextStyle(color: Colors.redAccent)),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: busy ? null : submit,
          child: busy ? const CircularProgressIndicator() : const Text('Conectar')),
        const SizedBox(height: 12),
        const Text('Não use service_role nem chave secreta neste aplicativo.',
          textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 12)),
      ]),
    )),
  );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) {
    final client = Supabase.instance.client;
    return StreamBuilder<AuthState>(
      stream: client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        return client.auth.currentUser == null ? const LoginPage() : const HomePage();
      },
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final username = TextEditingController();
  final displayName = TextEditingController();
  bool signup = false;
  bool busy = false;
  String? message;

  @override
  void dispose() {
    email.dispose(); password.dispose(); username.dispose(); displayName.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() { busy = true; message = null; });
    try {
      final auth = Supabase.instance.client.auth;
      if (signup) {
        if (username.text.trim().isEmpty || displayName.text.trim().isEmpty) {
          throw Exception('Preencha nome e nome de usuário.');
        }
        await auth.signUp(
          email: email.text.trim(),
          password: password.text,
          data: {
            'username': username.text.trim().toLowerCase().replaceAll(' ', '_'),
            'display_name': displayName.text.trim(),
          },
        );
        if (mounted) setState(() => message = 'Cadastro enviado. Se for solicitado, confirme seu e-mail.');
      } else {
        await auth.signInWithPassword(email: email.text.trim(), password: password.text);
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => message = e.message);
    } catch (e) {
      if (mounted) setState(() => message = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nativa6')),
    body: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(signup ? 'Criar conta' : 'Entrar', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 18),
          if (signup) ...[
            TextField(controller: displayName, decoration: const InputDecoration(labelText: 'Nome de exibição')),
            const SizedBox(height: 12),
            TextField(controller: username, decoration: const InputDecoration(labelText: 'Nome de usuário')),
            const SizedBox(height: 12),
          ],
          TextField(controller: email, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'E-mail')),
          const SizedBox(height: 12),
          TextField(controller: password, obscureText: true,
            decoration: const InputDecoration(labelText: 'Senha')),
          if (message != null) Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(message!),
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: busy ? null : submit,
            child: busy ? const CircularProgressIndicator() : Text(signup ? 'Cadastrar' : 'Entrar')),
          TextButton(onPressed: busy ? null : () => setState(() { signup = !signup; message = null; }),
            child: Text(signup ? 'Já tenho conta' : 'Criar uma conta')),
        ]),
      ),
    )),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  final pages = const [FeedPage(), RoomsPage(), ProfilePage()];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('NATIVA6'), actions: [
      IconButton(tooltip: 'Sair', onPressed: () => Supabase.instance.client.auth.signOut(),
        icon: const Icon(Icons.logout)),
    ]),
    body: pages[tab],
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab,
      onDestinationSelected: (value) => setState(() => tab = value),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.dynamic_feed), label: 'Feed'),
        NavigationDestination(icon: Icon(Icons.forum), label: 'Salas'),
        NavigationDestination(icon: Icon(Icons.person), label: 'Perfil'),
      ],
    ),
  );
}

class FeedPage extends StatefulWidget {
  const FeedPage({super.key});
  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  final controller = TextEditingController();
  bool busy = false;
  Future<List<Map<String, dynamic>>> load() async {
    final rows = await Supabase.instance.client.from('posts')
      .select('id, content, created_at, profiles!posts_author_id_fkey(username, display_name)')
      .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> publish() async {
    final text = controller.text.trim();
    if (text.isEmpty) return;
    setState(() => busy = true);
    try {
      await Supabase.instance.client.from('posts').insert({
        'author_id': Supabase.instance.client.auth.currentUser!.id,
        'content': text,
      });
      controller.clear();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao publicar: $e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() { controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.all(12), child: Row(children: [
      Expanded(child: TextField(controller: controller, maxLines: 3, minLines: 1,
        decoration: const InputDecoration(hintText: 'Compartilhe uma publicação...'))),
      IconButton(onPressed: busy ? null : publish, icon: const Icon(Icons.send, color: violet)),
    ])),
    Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
      key: ValueKey(tabRefreshKey),
      future: load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('Erro ao carregar feed: ${snapshot.error}'));
        final posts = snapshot.data ?? [];
        if (posts.isEmpty) return const Center(child: Text('Ainda não há publicações.'));
        return RefreshIndicator(onRefresh: () async { setState(() {}); },
          child: ListView.builder(itemCount: posts.length, itemBuilder: (context, index) {
            final post = posts[index];
            final profile = post['profiles'] as Map<String, dynamic>?;
            return Card(margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text((profile?['display_name'] ?? profile?['username'] ?? 'Pessoa').toString()),
                subtitle: Text(post['content'].toString()),
              ));
          }),
        );
      },
    )),
  ]);
  int get tabRefreshKey => DateTime.now().minute;
}

class RoomsPage extends StatefulWidget {
  const RoomsPage({super.key});
  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage> {
  final name = TextEditingController();
  bool busy = false;

  Future<List<Map<String, dynamic>>> load() async {
    final rows = await Supabase.instance.client.from('rooms')
      .select('id, name, description, is_live, profiles!rooms_owner_id_fkey(username)')
      .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> createRoom() async {
    if (name.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      final db = Supabase.instance.client;
      final userId = db.auth.currentUser!.id;
      final room = await db.from('rooms').insert({
        'owner_id': userId,
        'name': name.text.trim(),
        'description': '',
      }).select('id').single();
      await db.from('room_members').insert({
        'room_id': room['id'],
        'user_id': userId,
        'role': 'member',
      });
      name.clear();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao criar sala: $e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() { name.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.all(12), child: Row(children: [
      Expanded(child: TextField(controller: name, decoration: const InputDecoration(hintText: 'Nome da sala de texto'))),
      IconButton(onPressed: busy ? null : createRoom, icon: const Icon(Icons.add_circle, color: violet)),
    ])),
    Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
      future: load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('Erro ao carregar salas: ${snapshot.error}'));
        final rooms = snapshot.data ?? [];
        if (rooms.isEmpty) return const Center(child: Text('Nenhuma sala criada ainda.'));
        return ListView.builder(itemCount: rooms.length, itemBuilder: (context, index) {
          final room = rooms[index];
          return Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.forum_rounded)),
            title: Text(room['name'].toString()),
            subtitle: Text(room['description']?.toString() ?? ''),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final db = Supabase.instance.client;
              final userId = db.auth.currentUser!.id;
              final roomId = room['id'].toString();
              final navigator = Navigator.of(context);
              final messenger = ScaffoldMessenger.of(context);
              try {
                final membership = await db.from('room_members')
                    .select('left_at')
                    .eq('room_id', roomId)
                    .eq('user_id', userId)
                    .maybeSingle();
                if (membership == null) {
                  await db.from('room_members').insert({
                    'room_id': roomId,
                    'user_id': userId,
                    'role': 'member',
                  });
                } else if (membership['left_at'] != null) {
                  await db.from('room_members').delete()
                      .eq('room_id', roomId)
                      .eq('user_id', userId);
                  await db.from('room_members').insert({
                    'room_id': roomId,
                    'user_id': userId,
                    'role': 'member',
                  });
                }
                if (!mounted) return;
                await navigator.push(MaterialPageRoute(
                  builder: (_) => RoomChatPage(roomId: roomId, roomName: room['name'].toString()),
                ));
              } catch (e) {
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Não foi possível entrar na sala: $e')),
                  );
                }
              }
            },
          ));
        });
      },
    )),
  ]);
}

class RoomChatPage extends StatefulWidget {
  const RoomChatPage({super.key, required this.roomId, required this.roomName});
  final String roomId;
  final String roomName;
  @override
  State<RoomChatPage> createState() => _RoomChatPageState();
}

class _RoomChatPageState extends State<RoomChatPage> {
  final controller = TextEditingController();
  bool busy = false;

  Future<List<Map<String, dynamic>>> load() async {
    final rows = await Supabase.instance.client.from('messages')
      .select('id, content, created_at, profiles!messages_sender_id_fkey(username)')
      .eq('room_id', widget.roomId)
      .order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> send() async {
    final content = controller.text.trim();
    if (content.isEmpty) return;
    setState(() => busy = true);
    try {
      await Supabase.instance.client.from('messages').insert({
        'sender_id': Supabase.instance.client.auth.currentUser!.id,
        'room_id': widget.roomId,
        'type': 'text',
        'content': content,
      });
      controller.clear();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao enviar: $e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() { controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.roomName)),
    body: Column(children: [
      Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
        future: load(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text('Erro: ${snapshot.error}'));
          final messages = snapshot.data ?? [];
          return ListView.builder(itemCount: messages.length, itemBuilder: (context, index) {
            final msg = messages[index];
            final profile = msg['profiles'] as Map<String, dynamic>?;
            return ListTile(title: Text(msg['content'].toString()),
              subtitle: Text('@${profile?['username'] ?? 'usuário'}'));
          });
        },
      )),
      SafeArea(child: Padding(padding: const EdgeInsets.all(8), child: Row(children: [
        Expanded(child: TextField(controller: controller, decoration: const InputDecoration(hintText: 'Mensagem'))),
        IconButton(onPressed: busy ? null : send, icon: const Icon(Icons.send, color: violet)),
      ]))),
    ]),
  );
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final displayName = TextEditingController();
  final username = TextEditingController();
  final bio = TextEditingController();
  bool loading = true;
  bool saving = false;
  int balance = 0;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    final db = Supabase.instance.client;
    final id = db.auth.currentUser!.id;
    try {
      final profile = await db.from('profiles').select('display_name, username, bio').eq('id', id).maybeSingle();
      if (profile != null) {
        displayName.text = profile['display_name']?.toString() ?? '';
        username.text = profile['username']?.toString() ?? '';
        bio.text = profile['bio']?.toString() ?? '';
      }
      final wallet = await db.from('wallets').select('balance').eq('user_id', id).maybeSingle();
      balance = (wallet?['balance'] as num?)?.toInt() ?? 0;
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> save() async {
    setState(() => saving = true);
    try {
      await Supabase.instance.client.from('profiles').update({
        'display_name': displayName.text.trim(),
        'username': username.text.trim().toLowerCase().replaceAll(' ', '_'),
        'bio': bio.text.trim(),
      }).eq('id', Supabase.instance.client.auth.currentUser!.id);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Perfil atualizado.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao salvar: $e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() { displayName.dispose(); username.dispose(); bio.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.all(16), children: [
      const CircleAvatar(radius: 38, child: Icon(Icons.person, size: 40)),
      const SizedBox(height: 14),
      TextField(controller: displayName, decoration: const InputDecoration(labelText: 'Nome de exibição')),
      const SizedBox(height: 12),
      TextField(controller: username, decoration: const InputDecoration(labelText: 'Nome de usuário')),
      const SizedBox(height: 12),
      TextField(controller: bio, maxLines: 3, decoration: const InputDecoration(labelText: 'Biografia')),
      const SizedBox(height: 16),
      FilledButton(onPressed: saving ? null : save,
        child: saving ? const CircularProgressIndicator() : const Text('Salvar perfil')),
      const SizedBox(height: 24),
      Card(child: ListTile(
        leading: const Icon(Icons.account_balance_wallet),
        title: const Text('Saldo de teste'),
        subtitle: Text('$balance moedas (somente leitura)'),
      )),
    ]);
  }
}
