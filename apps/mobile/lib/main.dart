import 'dart:async';
// Flutter stable atual sinaliza a biblioteca Material como depreciada durante a transição.
// Mantemos Material 3 para compatibilidade da beta enquanto o SDK evolui.
// ignore_for_file: deprecated_member_use, prefer_interpolation_to_compose_strings

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:livekit_client/livekit_client.dart' hide ConnectionState;
import 'profile_page.dart';
import 'social_pages.dart';
import 'voice_room_page.dart';
import 'room_games_panel.dart';

const projectUrl = 'https://gxjtqltkcfmuerngucba.supabase.co';
const publishableKey = 'sb_publishable_FNWDud1K69a0kGmSz-HGeg_LTlyaapf';
const violet = Color(0xFF9B6BFF);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: projectUrl, publishableKey: publishableKey);
  await LiveKitClient.initialize();
  runApp(const Nativa6App());
}

class Nativa6App extends StatelessWidget {
  const Nativa6App({super.key});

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
    home: const AuthGate(),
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
  final country = TextEditingController();
  final city = TextEditingController();
  DateTime? birthDate;
  String gender = '';
  bool signup = false;
  bool busy = false;
  String? message;

  @override
  void dispose() {
    email.dispose(); password.dispose(); username.dispose(); displayName.dispose();
    country.dispose(); city.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() { busy = true; message = null; });
    try {
      final auth = Supabase.instance.client.auth;
      if (signup) {
        if (username.text.trim().length < 3 || displayName.text.trim().isEmpty || birthDate == null) {
          throw Exception('Preencha nome, usuário e data de nascimento.');
        }
        await auth.signUp(
          email: email.text.trim(),
          password: password.text,
          emailRedirectTo: 'nativa6://login-callback/',
          data: {
            'username': username.text.trim().toLowerCase().replaceAll(' ', '_'),
            'display_name': displayName.text.trim(),
            'birth_date': birthDate!.year.toString() + '-' + birthDate!.month.toString().padLeft(2, '0') + '-' + birthDate!.day.toString().padLeft(2, '0'),
            'gender': gender,
            'country': country.text.trim(),
            'city': city.text.trim(),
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
            OutlinedButton.icon(onPressed: () async { final now = DateTime.now(); final picked = await showDatePicker(context: context, initialDate: DateTime(now.year - 18, now.month, now.day), firstDate: DateTime(1900), lastDate: now); if (picked != null) setState(() => birthDate = picked); }, icon: const Icon(Icons.calendar_month), label: Text(birthDate == null ? 'Data de nascimento' : birthDate!.day.toString() + '/' + birthDate!.month.toString() + '/' + birthDate!.year.toString())),
            DropdownButtonFormField<String>(initialValue: gender.isEmpty ? null : gender, decoration: const InputDecoration(labelText: 'Sexo'), items: const [DropdownMenuItem(value: 'Feminino', child: Text('Feminino')), DropdownMenuItem(value: 'Masculino', child: Text('Masculino')), DropdownMenuItem(value: 'Outro', child: Text('Outro')), DropdownMenuItem(value: 'Não informar', child: Text('Prefiro não informar'))], onChanged: (v) => setState(() => gender = v ?? '')),
            TextField(controller: country, decoration: const InputDecoration(labelText: 'País')),
            TextField(controller: city, decoration: const InputDecoration(labelText: 'Cidade')),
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
  final pages = const [FeedPage(), RoomsPage(), SocialHubPage(), ProfilePage()];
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
        NavigationDestination(icon: Icon(Icons.groups), label: 'Social'),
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
  final picker = ImagePicker();
  XFile? selectedPhoto;
  bool busy = false;
  Future<void> choosePostPhoto() async {
    final photo = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
    if (photo != null && mounted) setState(() => selectedPhoto = photo);
  }
  Future<List<Map<String, dynamic>>> load() async {
    final rows = await Supabase.instance.client.from('posts')
      .select('id, author_id, content, media_url, created_at, post_likes(user_id), profiles!posts_author_id_fkey(id, username, display_name, avatar_url, public_id)')
      .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> deletePost(String postId) async {
    final confirmed = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Excluir publicação?'),
      content: const Text('Essa ação não pode ser desfeita.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Excluir')),
      ],
    ));
    if (confirmed != true) return;
    try {
      await Supabase.instance.client.from('posts').delete()
        .eq('id', postId)
        .eq('author_id', Supabase.instance.client.auth.currentUser!.id);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível excluir: $e')));
    }
  }

  Future<void> commentOnPost(String postId) async {
    String content = '';
    final messenger = ScaffoldMessenger.of(context);
    final result = await showDialog<String>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Comentar publicação'),
      content: TextField(autofocus: true, maxLines: 3, maxLength: 2000,
        onChanged: (value) => content = value,
        decoration: const InputDecoration(hintText: 'Escreva um comentário')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, content.trim()), child: const Text('Enviar')),
      ],
    ));
    if (result == null || result.isEmpty) return;
    content = result;
    try {
      await Supabase.instance.client.from('post_comments').insert({
        'post_id': postId, 'user_id': Supabase.instance.client.auth.currentUser!.id, 'content': content,
      });
      if (mounted) messenger.showSnackBar(const SnackBar(content: Text('Comentário enviado.')));
    } catch (e) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text('Falha ao comentar: $e')));
    }
  }

  Future<void> publish() async {
    final text = controller.text.trim();
    if (text.isEmpty && selectedPhoto == null) return;
    setState(() => busy = true);
    try {
      final db = Supabase.instance.client;
      final userId = db.auth.currentUser!.id;
      String? mediaUrl;
      if (selectedPhoto != null) {
        final bytes = await selectedPhoto!.readAsBytes();
        if (bytes.length > 10 * 1024 * 1024) throw Exception('A foto deve ter até 10 MB.');
        final ext = selectedPhoto!.name.split('.').last.toLowerCase();
        if (!['jpg','jpeg','png','webp'].contains(ext)) throw Exception('Formato inválido. Use JPG, PNG ou WEBP.');
        final path = '$userId/${DateTime.now().microsecondsSinceEpoch}.$ext';
        await db.storage.from('post-media').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg'));
        mediaUrl = db.storage.from('post-media').getPublicUrl(path);
      }
      await db.from('posts').insert({'author_id': userId, 'content': text, 'media_url': mediaUrl});
      controller.clear();
      selectedPhoto = null;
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
    Padding(padding: const EdgeInsets.all(12), child: Column(children: [
      Row(children: [Expanded(child: TextField(controller: controller, maxLines: 3, minLines: 1,
        decoration: const InputDecoration(hintText: 'Compartilhe uma publicação...'))),
        IconButton(tooltip: 'Adicionar foto', onPressed: busy ? null : choosePostPhoto, icon: const Icon(Icons.photo_library_outlined)),
        IconButton(onPressed: busy ? null : publish, icon: const Icon(Icons.send, color: violet)),
      ]),
      if (selectedPhoto != null) ListTile(dense: true, leading: const Icon(Icons.image), title: Text(selectedPhoto!.name), trailing: IconButton(onPressed: () => setState(() => selectedPhoto = null), icon: const Icon(Icons.close))),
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
                leading: CircleAvatar(backgroundImage: profile?['avatar_url'] == null ? null : NetworkImage(profile!['avatar_url'].toString()), child: profile?['avatar_url'] == null ? const Icon(Icons.person) : null),
                title: Text((profile?['display_name'] ?? profile?['username'] ?? 'Pessoa').toString()),
                subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if ((post['content'] ?? '').toString().isNotEmpty) Text(post['content'].toString()),
                  if ((post['media_url'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(post['media_url'].toString(), fit: BoxFit.cover, errorBuilder: (_, _, _) => const Text('Não foi possível carregar a foto.')))),
                  Row(children: [
                    const Icon(Icons.favorite, size: 16, color: Colors.pinkAccent),
                    const SizedBox(width: 5),
                    Text('${(post['post_likes'] as List? ?? []).length} curtidas'),
                  ]),
                ]),
                trailing: Wrap(children: [
                  if (post['author_id'] == Supabase.instance.client.auth.currentUser!.id)
                    IconButton(tooltip: 'Excluir publicação', icon: const Icon(Icons.delete_outline), onPressed: () => deletePost(post['id'].toString())),
                  Builder(builder: (buttonContext) {
                    final likes = List<Map<String, dynamic>>.from(post['post_likes'] as List? ?? []);
                    final userId = Supabase.instance.client.auth.currentUser!.id;
                    final liked = likes.any((like) => like['user_id'] == userId);
                    return IconButton(
                      tooltip: liked ? 'Retirar curtida' : 'Curtir',
                      icon: Icon(liked ? Icons.favorite : Icons.favorite_border,
                        color: liked ? Colors.pinkAccent : null),
                      onPressed: () async {
                        try {
                          final db = Supabase.instance.client;
                          if (liked) {
                            await db.from('post_likes').delete()
                              .eq('post_id', post['id']).eq('user_id', userId);
                          } else {
                            await db.from('post_likes').insert({
                              'post_id': post['id'], 'user_id': userId,
                            });
                          }
                          if (buttonContext.mounted) setState(() {});
                        } catch (e) {
                          if (buttonContext.mounted) {
                            ScaffoldMessenger.of(buttonContext).showSnackBar(
                              SnackBar(content: Text('Falha ao atualizar curtida: $e')));
                          }
                        }
                      },
                    );
                  }),
                  IconButton(tooltip: 'Comentar', icon: const Icon(Icons.comment_outlined),
                    onPressed: () => commentOnPost(post['id'].toString())),
                ]),
                onTap: profile?['id'] == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfilePage(userId: profile!['id'].toString()))),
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
  Future<List<Map<String, dynamic>>> load() async {
    final db = Supabase.instance.client;
    final uid = db.auth.currentUser!.id;
    final profile = await db.from('profiles').select('role').eq('id', uid).maybeSingle();
    final isAdmin = profile?['role'] == 'admin';
    final visibility = 'room_kind.neq.personal,is_live.eq.true,owner_id.eq.$uid${isAdmin ? ',room_kind.eq.personal' : ''}';
    final rows = await db.from('rooms')
      .select('id, owner_id, name, description, cover_url, is_live, room_kind, is_locked, chair_count, profiles!rooms_owner_id_fkey(username)')
      .eq('is_archived', false)
      .or(visibility)
      .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _createPersonalRoom() async {
    try {
      await Supabase.instance.client.rpc('get_or_create_personal_room');
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível criar sua sala: $e')),
        );
      }
    }
  }

  @override
  void dispose() { super.dispose(); }

  @override
  Widget build(BuildContext context) => Column(children: [
    Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
      future: load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('Erro ao carregar salas: ${snapshot.error}'));
        final rooms = snapshot.data ?? [];
        final uid = Supabase.instance.client.auth.currentUser!.id;
        final hasPersonalRoom = rooms.any((room) =>
          room['owner_id'] == uid && room['room_kind'] == 'personal');
        return ListView.builder(
          itemCount: rooms.length + (hasPersonalRoom ? 0 : 1),
          itemBuilder: (context, index) {
          if (!hasPersonalRoom && index == 0) {
            return Card(
              margin: const EdgeInsets.all(12),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.meeting_room_outlined, color: violet, size: 34),
                  const SizedBox(height: 10),
                  Text('Vamos criar sua sala?', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 6),
                  const Text('Tenha seu próprio espaço para conversar, receber pessoas e usar as cadeiras de voz.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _createPersonalRoom,
                    icon: const Icon(Icons.add_home_work_outlined),
                    label: const Text('Criar minha sala'),
                  ),
                ]),
              ),
            );
          }
          final room = rooms[index - (hasPersonalRoom ? 0 : 1)];
          return Card(child: ListTile(
            leading: room['cover_url'] == null ? const CircleAvatar(child: Icon(Icons.forum_rounded)) : CircleAvatar(backgroundImage: NetworkImage(room['cover_url'].toString())),
            title: Text(room['name'].toString()),
            subtitle: Text([
              room['room_kind'] == 'personal' ? 'Sala pessoal' : (room['description']?.toString() ?? 'Sala'),
              room['is_locked'] == true ? 'Trancada' : 'Pública',
            ].where((v) => v.toString().isNotEmpty).join(' • ')),
            trailing: room['owner_id'] == Supabase.instance.client.auth.currentUser!.id
              ? PopupMenuButton<String>(
                  onSelected: (value) async {
                    final setPassword = value == 'lock';
                    String enteredPassword = '';
                    final password = setPassword ? await showDialog<String>(context: context, builder: (c) => AlertDialog(
                      title: const Text('Trancar sala'),
                      content: TextField(autofocus: true, keyboardType: TextInputType.number,
                        maxLength: 6, obscureText: true, onChanged: (v) => enteredPassword = v,
                        decoration: const InputDecoration(labelText: 'Senha de seis números')),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
                        FilledButton(onPressed: () => Navigator.pop(c, enteredPassword), child: const Text('Salvar')),
                      ],
                    )) : '';
                    if (setPassword && (password == null || !RegExp(r'^[0-9]{6}$').hasMatch(password))) {
                      if (password != null && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('A senha precisa ter exatamente seis números.')));
                      return;
                    }
                    try {
                      await Supabase.instance.client.rpc('set_room_password', params: {
                        'p_room_id': room['id'], 'p_password': setPassword ? password : null,
                      });
                      if (mounted) setState(() {});
                    } catch (e) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível alterar a senha: $e')));
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'lock', child: Text(room['is_locked'] == true ? 'Trocar senha' : 'Trancar com senha')),
                    if (room['is_locked'] == true) const PopupMenuItem(value: 'unlock', child: Text('Destrancar sala')),
                  ],
                  icon: Icon(room['is_locked'] == true ? Icons.lock : Icons.more_vert),
                )
              : Icon(room['is_locked'] == true ? Icons.lock : Icons.chevron_right),
            onTap: () async {
              final db = Supabase.instance.client;
              final roomId = room['id'].toString();
              final navigator = Navigator.of(context);
              final messenger = ScaffoldMessenger.of(context);
              try {
                String? roomPassword;
                if (room['is_locked'] == true && room['owner_id'] != db.auth.currentUser!.id) {
                  String enteredPassword = '';
                  roomPassword = await showDialog<String>(context: context, builder: (c) => AlertDialog(
                    title: const Text('Sala trancada'),
                    content: TextField(autofocus: true, keyboardType: TextInputType.number,
                      maxLength: 6, obscureText: true, onChanged: (v) => enteredPassword = v,
                      decoration: const InputDecoration(labelText: 'Digite a senha de seis números')),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
                      FilledButton(onPressed: () => Navigator.pop(c, enteredPassword), child: const Text('Entrar')),
                    ],
                  ));
                  if (roomPassword == null) return;
                }
                await db.rpc('join_voice_room', params: {'p_room_id': roomId, 'p_password': roomPassword});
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
  final picker = ImagePicker();
  bool busy = false;
  late Future<List<Map<String, dynamic>>> _messagesFuture;
  RealtimeChannel? _roomChannel;
  Timer? _heartbeatTimer;
  final List<String> _activity = [];
  String _roomName = '';
  String? _roomCoverUrl;
  bool _roomLocked = false;

  @override
  void initState() {
    super.initState();
    _roomName = widget.roomName;
    _messagesFuture = load();
    _loadRoomMetadata();
    _subscribeToRoom();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 20), (_) async {
      try {
        await Supabase.instance.client.rpc('heartbeat_voice_room', params: {'p_room_id': widget.roomId});
      } catch (_) {
        // O servidor encerra presenças sem heartbeat após o prazo de tolerância.
      }
    });
  }

  Future<List<Map<String, dynamic>>> load() async {
    final rows = await Supabase.instance.client.from('messages')
      .select('id, content, created_at, profiles!messages_sender_id_fkey(id, username, avatar_url)')
      .eq('room_id', widget.roomId)
      .order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }


  void _subscribeToRoom() {
    final channel = Supabase.instance.client.channel('nativa6-room-${widget.roomId}');
    channel
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'messages',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'room_id', value: widget.roomId),
        callback: (_) {
          if (mounted) setState(() => _messagesFuture = load());
        },
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'room_members',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'room_id', value: widget.roomId),
        callback: _handleMemberChange,
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'rooms',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: widget.roomId),
        callback: (payload) {
          if (!mounted || payload.newRecord.isEmpty) return;
          setState(() {
            _roomName = (payload.newRecord['name'] ?? _roomName).toString();
            _roomCoverUrl = payload.newRecord['cover_url']?.toString();
            _roomLocked = payload.newRecord['is_locked'] == true;
          });
        },
      )
      .subscribe();
    _roomChannel = channel;
  }

  Future<void> _handleMemberChange(PostgresChangePayload payload) async {
    final current = payload.newRecord;
    final previous = payload.oldRecord;
    final entering = payload.eventType == PostgresChangeEvent.insert ||
      (previous['left_at'] != null && current['left_at'] == null);
    final leaving = payload.eventType == PostgresChangeEvent.update &&
      previous['left_at'] == null && current['left_at'] != null;
    if (!entering && !leaving) return;
    final userId = (current['user_id'] ?? previous['user_id'])?.toString();
    if (userId == null) return;
    var username = 'Uma pessoa';
    try {
      final profile = await Supabase.instance.client.from('profiles')
        .select('username,display_name').eq('id', userId).maybeSingle();
      username = (profile?['display_name'] ?? profile?['username'] ?? username).toString();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _activity.insert(0, entering ? '$username entrou na sala' : '$username saiu da sala');
      if (_activity.length > 12) _activity.removeRange(12, _activity.length);
    });
  }

  Future<void> _loadRoomMetadata() async {
    try {
      final row = await Supabase.instance.client.from('rooms')
        .select('name,cover_url,is_locked').eq('id', widget.roomId).maybeSingle();
      if (!mounted || row == null) return;
      setState(() {
        _roomName = (row['name'] ?? _roomName).toString();
        _roomCoverUrl = row['cover_url']?.toString();
        _roomLocked = row['is_locked'] == true;
      });
    } catch (_) {}
  }

  Future<bool> isRoomOwner() async {
    final row = await Supabase.instance.client.from('rooms')
      .select('owner_id').eq('id', widget.roomId).maybeSingle();
    return row?['owner_id'] == Supabase.instance.client.auth.currentUser!.id;
  }

  Future<void> editRoom() async {
    final db = Supabase.instance.client;
    final uid = db.auth.currentUser!.id;
    final current = await db.from('rooms').select('name,cover_url')
      .eq('id', widget.roomId).eq('owner_id', uid).maybeSingle();
    if (current == null || !mounted) return;
    final nameController = TextEditingController(text: (current['name'] ?? '').toString());
    XFile? selectedPhoto;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: const Text('Editar minha sala'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameController, maxLength: 50,
              decoration: const InputDecoration(labelText: 'Nome da sala')),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final photo = await picker.pickImage(source: ImageSource.gallery,
                  maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
                if (photo != null) updateDialog(() => selectedPhoto = photo);
              },
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(selectedPhoto?.name ?? 'Alterar foto da sala'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    final newName = nameController.text.trim();
    nameController.dispose();
    if (confirmed != true) return;
    if (newName.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe um nome para a sala.')));
      return;
    }
    try {
      String? coverUrl = current['cover_url']?.toString();
      if (selectedPhoto != null) {
        final bytes = await selectedPhoto!.readAsBytes();
        if (bytes.length > 10 * 1024 * 1024) throw Exception('A foto deve ter até 10 MB.');
        final ext = selectedPhoto!.name.split('.').last.toLowerCase();
        if (!['jpg', 'jpeg', 'png', 'webp'].contains(ext)) {
          throw Exception('Formato inválido. Use JPG, PNG ou WEBP.');
        }
        final path = '$uid/${widget.roomId}/${DateTime.now().microsecondsSinceEpoch}.$ext';
        await db.storage.from('room-covers').uploadBinary(path, bytes,
          fileOptions: FileOptions(upsert: true, contentType:
            ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg'));
        coverUrl = db.storage.from('room-covers').getPublicUrl(path);
      }
      final saved = await db.from('rooms').update({
        'name': newName,
        'cover_url': coverUrl,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', widget.roomId).eq('owner_id', uid).select('id').maybeSingle();
      if (saved == null) throw Exception('A sala não foi atualizada. Verifique se você é o proprietário.');
      if (mounted) setState(() { _roomName = newName; _roomCoverUrl = coverUrl; });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sala atualizada com sucesso.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível atualizar a sala: $e')));
    }
  }


  Future<void> toggleRoomLock() async {
    final db = Supabase.instance.client;
    if (_roomLocked) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Destrancar sala?'),
          content: const Text('A sala ficará disponível para todos os usuários.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Destrancar')),
          ],
        ),
      );
      if (confirmed != true) return;
      try {
        await db.rpc('set_room_password', params: {'p_room_id': widget.roomId, 'p_password': null});
        if (mounted) setState(() => _roomLocked = false);
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível destrancar: $e')));
      }
      return;
    }
    String enteredPassword = '';
    final password = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Trancar sala'),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          obscureText: true,
          onChanged: (v) => enteredPassword = v,
          decoration: const InputDecoration(labelText: 'Senha de seis números'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, enteredPassword), child: const Text('Trancar')),
        ],
      ),
    );
    if (password == null) return;
    if (!RegExp(r'^[0-9]{6}
    final db = Supabase.instance.client;
    final uid = db.auth.currentUser!.id;
    final room = await db.from('rooms').select('owner_id').eq('id', widget.roomId).maybeSingle();
    if (room?['owner_id'] == uid) return true;
    final member = await db.from('room_members').select('role')
      .eq('room_id', widget.roomId).eq('user_id', uid).isFilter('left_at', null).maybeSingle();
    return member?['role'] == 'moderator';
  }

  Future<void> clearMessages() async {
    final confirmed = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Limpar mensagens da sala?'),
      content: const Text('As mensagens desta sala serão apagadas para todos.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Limpar')),
      ],
    ));
    if (confirmed != true) return;
    try {
      final count = await Supabase.instance.client.rpc('clear_room_messages', params: {'p_room_id': widget.roomId});
      if (mounted) {
        setState(() => _messagesFuture = load());
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$count mensagem(ns) apagada(s).')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível limpar: $e')));
    }
  }

  Future<void> openMemberOptions(String userId, String username) async {
    final db = Supabase.instance.client;
    final currentId = db.auth.currentUser!.id;
    final room = await db.from('rooms').select('owner_id').eq('id', widget.roomId).maybeSingle();
    final ownerId = room?['owner_id']?.toString();
    final actor = await db.from('room_members').select('role')
      .eq('room_id', widget.roomId).eq('user_id', currentId).isFilter('left_at', null).maybeSingle();
    final target = await db.from('room_members').select('role,is_silenced')
      .eq('room_id', widget.roomId).eq('user_id', userId).isFilter('left_at', null).maybeSingle();
    final isOwner = ownerId == currentId;
    final isAdmin = actor?['role'] == 'moderator';
    final targetRole = target?['role']?.toString();
    final isSilenced = target?['is_silenced'] == true;
    if (!mounted) return;
    final action = await showModalBottomSheet<String>(context: context, builder: (c) => SafeArea(child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(title: Text('@$username'), subtitle: const Text('Perfil e opções da sala')),
        ListTile(leading: const Icon(Icons.person_outline), title: const Text('Ver perfil'),
          onTap: () => Navigator.pop(c, 'profile')),
        if (userId != ownerId && targetRole != null && (isOwner || isAdmin)) ...[
          if (isOwner)
            ListTile(leading: Icon(targetRole == 'moderator' ? Icons.remove_moderator : Icons.admin_panel_settings),
              title: Text(targetRole == 'moderator' ? 'Retirar cargo de ADM' : 'Dar cargo de ADM'),
              onTap: () => Navigator.pop(c, targetRole == 'moderator' ? 'demote_admin' : 'promote_admin')),
          if (targetRole != 'moderator' || isOwner)
            ListTile(leading: Icon(isSilenced ? Icons.volume_up : Icons.volume_off),
              title: Text(isSilenced ? 'Remover silêncio' : 'Silenciar'),
              onTap: () => Navigator.pop(c, isSilenced ? 'unsilence' : 'silence')),
          if (targetRole != 'moderator' || isOwner)
            ListTile(leading: const Icon(Icons.person_remove, color: Colors.redAccent),
              title: const Text('Remover da sala'),
              onTap: () => Navigator.pop(c, 'remove')),
        ],
      ],
    )));
    if (action == null || !mounted) return;
    if (action == 'profile') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfilePage(userId: userId)));
      return;
    }
    try {
      final result = await db.functions.invoke('room-moderation', body: {
        'room_id': widget.roomId, 'target_user_id': userId, 'action': action,
      });
      if (result.status < 200 || result.status >= 300) {
        throw Exception('Não foi possível aplicar a moderação.');
      }
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ação aplicada à pessoa na sala.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível aplicar a ação: $e')));
    }
  }

  Future<void> inviteUser() async {
    String enteredUsername = '';
    final username = await showDialog<String>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Convidar para a sala'),
      content: TextField(autofocus: true, onChanged: (v) => enteredUsername = v,
        decoration: const InputDecoration(labelText: 'Nome de usuário')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, enteredUsername.trim()), child: const Text('Convidar')),
      ],
    ));
    if (username == null || username.isEmpty) return;
    try {
      await Supabase.instance.client.rpc('invite_user_to_room', params: {'p_room_id': widget.roomId, 'p_username': username});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Convite enviado.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível convidar: $e')));
    }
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
      if (mounted) setState(() => _messagesFuture = load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao enviar: $e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    _roomChannel?.unsubscribe();
    unawaited(Supabase.instance.client.rpc('leave_voice_room', params: {'p_room_id': widget.roomId}).then((_) {}).catchError((_) {}));
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(children: [
        CircleAvatar(
          radius: 17,
          backgroundImage: _roomCoverUrl == null || _roomCoverUrl!.isEmpty ? null : NetworkImage(_roomCoverUrl!),
          child: _roomCoverUrl == null || _roomCoverUrl!.isEmpty ? const Icon(Icons.forum_rounded, size: 18) : null,
        ),
        const SizedBox(width: 9),
        Expanded(child: Text(_roomName, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
      actions: [
        FutureBuilder<bool>(
          future: isRoomOwner(),
          builder: (context, snapshot) => snapshot.data == true
            ? IconButton(
                tooltip: 'Editar nome e foto da sala',
                icon: const Icon(Icons.edit_outlined),
                onPressed: editRoom,
              )
            : const SizedBox.shrink(),
        ),
        FutureBuilder<bool>(
          future: isRoomOwner(),
          builder: (context, snapshot) => snapshot.data == true
            ? IconButton(
                tooltip: _roomLocked ? 'Destrancar sala' : 'Trancar sala',
                icon: Icon(_roomLocked ? Icons.lock : Icons.lock_open_outlined),
                onPressed: toggleRoomLock,
              )
            : const SizedBox.shrink(),
        ),
        IconButton(
          tooltip: 'Jogos da sala',
          icon: const Icon(Icons.sports_esports),
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor: const Color(0xFF100D16),
            builder: (sheetContext) => SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.86,
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(top: 12, bottom: 24),
                  child: RoomGamesPanel(roomId: widget.roomId),
                ),
              ),
            ),
          ),
        ),
        FutureBuilder<bool>(future: canManageRoom(), builder: (context, snapshot) => snapshot.data == true
          ? IconButton(tooltip: 'Limpar mensagens', icon: const Icon(Icons.delete_sweep_outlined), onPressed: clearMessages)
          : const SizedBox.shrink()),
        IconButton(tooltip: 'Convidar usuário', icon: const Icon(Icons.person_add_alt_1), onPressed: inviteUser),
      ],
    ),
    body: Column(children: [
      VoiceRoomPage(roomId: widget.roomId, roomName: _roomName),
      Container(
        height: 38,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1425),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF6D43A8).withOpacity(.45)),
        ),
        child: _activity.isEmpty
          ? const Row(children: [
              Icon(Icons.people_alt_outlined, size: 16, color: Color(0xFFB78AFF)),
              SizedBox(width: 8),
              Text('A movimentação da sala aparecerá aqui.',
                style: TextStyle(fontSize: 11, color: Colors.white60)),
            ])
          : ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _activity.length,
              separatorBuilder: (_, _) => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.circle, size: 4, color: Color(0xFFB78AFF)),
              ),
              itemBuilder: (context, index) => Center(child: Text(_activity[index],
                style: const TextStyle(fontSize: 11, color: Color(0xFFE5D5FF)))),
            ),
      ),
      Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _messagesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text('Erro: ${snapshot.error}'));
          final messages = snapshot.data ?? [];
          return ListView.builder(itemCount: messages.length, itemBuilder: (context, index) {
            final msg = messages[index];
            final profile = msg['profiles'] as Map<String, dynamic>?;
            return ListTile(leading: CircleAvatar(backgroundImage: profile?['avatar_url'] == null ? null : NetworkImage(profile!['avatar_url'].toString()), child: profile?['avatar_url'] == null ? const Icon(Icons.person) : null),
              title: Text(msg['content'].toString()),
              subtitle: Text('@${profile?['username'] ?? 'usuário'}'),
              onTap: profile?['id'] == null ? null : () => openMemberOptions(profile!['id'].toString(), (profile['username'] ?? 'usuário').toString()));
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
).hasMatch(password)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A senha precisa ter exatamente seis números.')));
      return;
    }
    try {
      await db.rpc('set_room_password', params: {'p_room_id': widget.roomId, 'p_password': password});
      if (mounted) setState(() => _roomLocked = true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível trancar: $e')));
    }
  }

  Future<bool> canManageRoom() async {
    final db = Supabase.instance.client;
    final uid = db.auth.currentUser!.id;
    final room = await db.from('rooms').select('owner_id').eq('id', widget.roomId).maybeSingle();
    if (room?['owner_id'] == uid) return true;
    final member = await db.from('room_members').select('role')
      .eq('room_id', widget.roomId).eq('user_id', uid).isFilter('left_at', null).maybeSingle();
    return member?['role'] == 'moderator';
  }

  Future<void> clearMessages() async {
    final confirmed = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Limpar mensagens da sala?'),
      content: const Text('As mensagens desta sala serão apagadas para todos.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Limpar')),
      ],
    ));
    if (confirmed != true) return;
    try {
      final count = await Supabase.instance.client.rpc('clear_room_messages', params: {'p_room_id': widget.roomId});
      if (mounted) {
        setState(() => _messagesFuture = load());
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$count mensagem(ns) apagada(s).')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível limpar: $e')));
    }
  }

  Future<void> openMemberOptions(String userId, String username) async {
    final db = Supabase.instance.client;
    final currentId = db.auth.currentUser!.id;
    final room = await db.from('rooms').select('owner_id').eq('id', widget.roomId).maybeSingle();
    final ownerId = room?['owner_id']?.toString();
    final actor = await db.from('room_members').select('role')
      .eq('room_id', widget.roomId).eq('user_id', currentId).isFilter('left_at', null).maybeSingle();
    final target = await db.from('room_members').select('role,is_silenced')
      .eq('room_id', widget.roomId).eq('user_id', userId).isFilter('left_at', null).maybeSingle();
    final isOwner = ownerId == currentId;
    final isAdmin = actor?['role'] == 'moderator';
    final targetRole = target?['role']?.toString();
    final isSilenced = target?['is_silenced'] == true;
    if (!mounted) return;
    final action = await showModalBottomSheet<String>(context: context, builder: (c) => SafeArea(child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(title: Text('@$username'), subtitle: const Text('Perfil e opções da sala')),
        ListTile(leading: const Icon(Icons.person_outline), title: const Text('Ver perfil'),
          onTap: () => Navigator.pop(c, 'profile')),
        if (userId != ownerId && targetRole != null && (isOwner || isAdmin)) ...[
          if (isOwner)
            ListTile(leading: Icon(targetRole == 'moderator' ? Icons.remove_moderator : Icons.admin_panel_settings),
              title: Text(targetRole == 'moderator' ? 'Retirar cargo de ADM' : 'Dar cargo de ADM'),
              onTap: () => Navigator.pop(c, targetRole == 'moderator' ? 'demote_admin' : 'promote_admin')),
          if (targetRole != 'moderator' || isOwner)
            ListTile(leading: Icon(isSilenced ? Icons.volume_up : Icons.volume_off),
              title: Text(isSilenced ? 'Remover silêncio' : 'Silenciar'),
              onTap: () => Navigator.pop(c, isSilenced ? 'unsilence' : 'silence')),
          if (targetRole != 'moderator' || isOwner)
            ListTile(leading: const Icon(Icons.person_remove, color: Colors.redAccent),
              title: const Text('Remover da sala'),
              onTap: () => Navigator.pop(c, 'remove')),
        ],
      ],
    )));
    if (action == null || !mounted) return;
    if (action == 'profile') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfilePage(userId: userId)));
      return;
    }
    try {
      final result = await db.functions.invoke('room-moderation', body: {
        'room_id': widget.roomId, 'target_user_id': userId, 'action': action,
      });
      if (result.status < 200 || result.status >= 300) {
        throw Exception('Não foi possível aplicar a moderação.');
      }
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ação aplicada à pessoa na sala.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível aplicar a ação: $e')));
    }
  }

  Future<void> inviteUser() async {
    String enteredUsername = '';
    final username = await showDialog<String>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Convidar para a sala'),
      content: TextField(autofocus: true, onChanged: (v) => enteredUsername = v,
        decoration: const InputDecoration(labelText: 'Nome de usuário')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, enteredUsername.trim()), child: const Text('Convidar')),
      ],
    ));
    if (username == null || username.isEmpty) return;
    try {
      await Supabase.instance.client.rpc('invite_user_to_room', params: {'p_room_id': widget.roomId, 'p_username': username});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Convite enviado.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível convidar: $e')));
    }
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
      if (mounted) setState(() => _messagesFuture = load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao enviar: $e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    _roomChannel?.unsubscribe();
    unawaited(Supabase.instance.client.rpc('leave_voice_room', params: {'p_room_id': widget.roomId}).then((_) {}).catchError((_) {}));
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(children: [
        CircleAvatar(
          radius: 17,
          backgroundImage: _roomCoverUrl == null || _roomCoverUrl!.isEmpty ? null : NetworkImage(_roomCoverUrl!),
          child: _roomCoverUrl == null || _roomCoverUrl!.isEmpty ? const Icon(Icons.forum_rounded, size: 18) : null,
        ),
        const SizedBox(width: 9),
        Expanded(child: Text(_roomName, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
      actions: [
        FutureBuilder<bool>(
          future: isRoomOwner(),
          builder: (context, snapshot) => snapshot.data == true
            ? IconButton(tooltip: 'Editar nome e foto da sala', icon: const Icon(Icons.edit_outlined), onPressed: editRoom)
            : const SizedBox.shrink(),
        ),
        IconButton(
          tooltip: 'Jogos da sala',
          icon: const Icon(Icons.sports_esports),
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor: const Color(0xFF100D16),
            builder: (sheetContext) => SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.86,
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(top: 12, bottom: 24),
                  child: RoomGamesPanel(roomId: widget.roomId),
                ),
              ),
            ),
          ),
        ),
        FutureBuilder<bool>(future: canManageRoom(), builder: (context, snapshot) => snapshot.data == true
          ? IconButton(tooltip: 'Limpar mensagens', icon: const Icon(Icons.delete_sweep_outlined), onPressed: clearMessages)
          : const SizedBox.shrink()),
        IconButton(tooltip: 'Convidar usuário', icon: const Icon(Icons.person_add_alt_1), onPressed: inviteUser),
      ],
    ),
    body: Column(children: [
      VoiceRoomPage(roomId: widget.roomId, roomName: _roomName),
      Container(
        height: 38,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1425),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF6D43A8).withOpacity(.45)),
        ),
        child: _activity.isEmpty
          ? const Row(children: [
              Icon(Icons.people_alt_outlined, size: 16, color: Color(0xFFB78AFF)),
              SizedBox(width: 8),
              Text('A movimentação da sala aparecerá aqui.',
                style: TextStyle(fontSize: 11, color: Colors.white60)),
            ])
          : ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _activity.length,
              separatorBuilder: (_, _) => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.circle, size: 4, color: Color(0xFFB78AFF)),
              ),
              itemBuilder: (context, index) => Center(child: Text(_activity[index],
                style: const TextStyle(fontSize: 11, color: Color(0xFFE5D5FF)))),
            ),
      ),
      Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _messagesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text('Erro: ${snapshot.error}'));
          final messages = snapshot.data ?? [];
          return ListView.builder(itemCount: messages.length, itemBuilder: (context, index) {
            final msg = messages[index];
            final profile = msg['profiles'] as Map<String, dynamic>?;
            return ListTile(leading: CircleAvatar(backgroundImage: profile?['avatar_url'] == null ? null : NetworkImage(profile!['avatar_url'].toString()), child: profile?['avatar_url'] == null ? const Icon(Icons.person) : null),
              title: Text(msg['content'].toString()),
              subtitle: Text('@${profile?['username'] ?? 'usuário'}'),
              onTap: profile?['id'] == null ? null : () => openMemberOptions(profile!['id'].toString(), (profile['username'] ?? 'usuário').toString()));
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
