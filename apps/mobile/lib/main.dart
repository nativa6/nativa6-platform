// Flutter stable atual sinaliza a biblioteca Material como depreciada durante a transição.
// Mantemos Material 3 para uma interface consistente entre plataformas.
// ignore_for_file: deprecated_member_use, prefer_interpolation_to_compose_strings

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:livekit_client/livekit_client.dart' show LiveKitClient;
import 'profile_page.dart';
import 'social_pages.dart';
import 'voice_room_page.dart';

const projectUrl = 'https://gxjtqltkcfmuerngucba.supabase.co';
const publishableKey = 'sb_publishable_FNWDud1K69a0kGmSz-HGeg_LTlyaapf';
const violet = Color(0xFF9B6BFF);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    await Firebase.initializeApp();
  }
  await LiveKitClient.initialize();
  await Supabase.initialize(url: projectUrl, publishableKey: publishableKey);
  runApp(const Nativa6App());
}

class Nativa6App extends StatelessWidget {
  const Nativa6App({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Nativa6',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(seedColor: violet, brightness: Brightness.dark),
      scaffoldBackgroundColor: const Color(0xFF0D0914),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF100A19),
        foregroundColor: Colors.white,
        centerTitle: false,
        elevation: 0,
        titleTextStyle: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: Colors.white),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF171020),
        indicatorColor: violet.withOpacity(.24),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          color: states.contains(WidgetState.selected) ? const Color(0xFFD7B7FF) : Colors.white60,
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
        )),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1A1324),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: violet.withOpacity(.18))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: violet, width: 1.4)),
      ),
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
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset(
              'assets/branding/nativa6_anonymous.jpg',
              height: 238,
              width: double.infinity,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            ),
          ),
          const SizedBox(height: 22),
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
    ))),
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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkRemoteUpdate());
  }

  Future<void> _checkRemoteUpdate() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final row = await Supabase.instance.client
          .from('app_settings')
          .select('setting_value')
          .eq('setting_key', 'android_update')
          .maybeSingle();
      if (row == null) return;

      final config = Map<String, dynamic>.from(row['setting_value'] as Map);
      final packageInfo = await PackageInfo.fromPlatform();
      final installedBuild = int.tryParse(packageInfo.buildNumber) ?? 0;
      final latestBuild = int.tryParse(config['latest_build']?.toString() ?? '') ?? 0;
      final minimumBuild = int.tryParse(config['minimum_supported_build']?.toString() ?? '') ?? 0;
      final targetUrl = (config['download_url'] ?? config['store_url'] ?? '').toString().trim();
      if (latestBuild <= installedBuild || targetUrl.isEmpty || !mounted) return;

      final uri = Uri.tryParse(targetUrl);
      if (uri == null || uri.scheme != 'https') return;
      final mandatory = installedBuild < minimumBuild;
      final notes = config['release_notes']?.toString().trim() ?? '';
      await showDialog<void>(
        context: context,
        barrierDismissible: !mandatory,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Atualização disponível'),
          content: Text(
            notes.isEmpty
                ? 'Há uma nova versão do Nativa6 disponível.'
                : 'Há uma nova versão do Nativa6.\\n\\n$notes',
          ),
          actions: [
            if (!mandatory)
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Depois'),
              ),
            FilledButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
                if (!opened && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Não foi possível abrir o endereço da atualização.')),
                  );
                }
              },
              child: const Text('Baixar atualização'),
            ),
          ],
        ),
      );
    } catch (_) {
      // Uma falha na consulta de versão nunca deve impedir a abertura do aplicativo.
    }
  }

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
      .select('id, author_id, content, media_url, created_at, post_likes(count), profiles!posts_author_id_fkey(id, username, display_name, avatar_url, public_id)')
      .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> deleteOwnPost(Map<String, dynamic> post) async {
    final db = Supabase.instance.client;
    final userId = db.auth.currentUser?.id;
    if (userId == null || post['author_id'] != userId) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Apagar publicação?'),
        content: const Text('Essa publicação será removida do feed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Apagar')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await db.from('posts').delete().eq('id', post['id']).eq('author_id', userId);
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Publicação apagada.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível apagar a publicação: $e')),
        );
      }
    }
  }

  Future<void> commentOnPost(String postId) async {
    final input = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);
    final content = await showDialog<String>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Comentar publicação'),
      content: TextField(controller: input, autofocus: true, maxLines: 3, maxLength: 2000,
        decoration: const InputDecoration(hintText: 'Escreva um comentário')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, input.text.trim()), child: const Text('Enviar')),
      ],
    ));
    input.dispose();
    if (content == null || content.isEmpty) return;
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
                  Row(children: [const Icon(Icons.favorite, size: 16, color: Colors.pinkAccent), const SizedBox(width: 5), Text('${((post['post_likes'] as List?)?.isNotEmpty == true ? ((post['post_likes'] as List).first['count'] ?? 0) : 0)} curtidas')]),
                ]),
                trailing: Wrap(children: [
                  IconButton(tooltip: 'Curtir', icon: const Icon(Icons.favorite_border), onPressed: () async {
                    try {
                      await Supabase.instance.client.from('post_likes').upsert({
                        'post_id': post['id'], 'user_id': Supabase.instance.client.auth.currentUser!.id,
                      }, onConflict: 'post_id,user_id');
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Publicação curtida.')));
                    } catch (e) {
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao curtir: $e')));
                    }
                  }),
                  IconButton(tooltip: 'Comentar', icon: const Icon(Icons.comment_outlined),
                    onPressed: () => commentOnPost(post['id'].toString())),
                  if (post['author_id'] == Supabase.instance.client.auth.currentUser?.id)
                    IconButton(tooltip: 'Apagar minha publicação', icon: const Icon(Icons.delete_outline),
                      onPressed: () => deleteOwnPost(post)),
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
  final name = TextEditingController();
  final picker = ImagePicker();
  XFile? selectedCover;
  bool busy = false;

  Future<List<Map<String, dynamic>>> load() async {
    final rows = await Supabase.instance.client.from('rooms')
      .select('id, name, description, cover_url, is_live, is_locked, profiles!rooms_owner_id_fkey(username)')
      .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> chooseRoomCover() async {
    final photo = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 900, imageQuality: 85);
    if (photo != null && mounted) setState(() => selectedCover = photo);
  }

  Future<void> openPersonalVoiceRoom() async {
    final db = Supabase.instance.client;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await db.rpc('get_or_create_personal_room');
      final roomId = result.toString();
      await db.rpc('join_voice_room', params: {
        'p_room_id': roomId,
        'p_password': null,
      });
      if (!mounted) return;
      await navigator.push(MaterialPageRoute(
        builder: (_) => VoiceRoomPage(roomId: roomId, roomName: 'Minha sala'),
      ));
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Não foi possível abrir sua sala: $e')),
        );
      }
    }
  }

  Future<void> enterRoom(
    Map<String, dynamic> room, {
    required bool openVoice,
  }) async {
    final db = Supabase.instance.client;
    final roomId = room['id'].toString();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    String? password;

    if (room['is_locked'] == true) {
      final controller = TextEditingController();
      password = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Sala privada'),
          content: TextField(
            controller: controller,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Senha da sala'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text),
              child: const Text('Entrar'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (password == null) return;
    }

    try {
      await db.rpc('join_voice_room', params: {
        'p_room_id': roomId,
        'p_password': password,
      });
      if (!mounted) return;
      if (openVoice) {
        await navigator.push(MaterialPageRoute(
          builder: (_) => VoiceRoomPage(
            roomId: roomId,
            roomName: room['name'].toString(),
          ),
        ));
      } else {
        await navigator.push(MaterialPageRoute(
          builder: (_) => RoomChatPage(
            roomId: roomId,
            roomName: room['name'].toString(),
          ),
        ));
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Não foi possível entrar na sala: $e')),
        );
      }
    }
  }

  Future<void> createRoom() async {
    if (name.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      final db = Supabase.instance.client;
      final userId = db.auth.currentUser!.id;
      String? coverUrl;
      if (selectedCover != null) {
        final bytes = await selectedCover!.readAsBytes();
        if (bytes.length > 8 * 1024 * 1024) throw Exception('A foto da sala deve ter até 8 MB.');
        final ext = selectedCover!.name.split('.').last.toLowerCase();
        if (!['jpg','jpeg','png','webp'].contains(ext)) throw Exception('Formato inválido. Use JPG, PNG ou WEBP.');
        final path = '$userId/${DateTime.now().microsecondsSinceEpoch}.$ext';
        await db.storage.from('room-covers').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg'));
        coverUrl = db.storage.from('room-covers').getPublicUrl(path);
      }
      final room = await db.from('rooms').insert({'owner_id': userId, 'name': name.text.trim(), 'description': '', 'cover_url': coverUrl}).select('id').single();
      await db.rpc('join_voice_room', params: {
        'p_room_id': room['id'],
        'p_password': null,
      });
      name.clear();
      selectedCover = null;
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
    Padding(padding: const EdgeInsets.all(12), child: Column(children: [
      Row(children: [
        Expanded(child: TextField(controller: name, decoration: const InputDecoration(hintText: 'Nome da sala'))),
        IconButton(
          tooltip: 'Minha sala de voz',
          onPressed: openPersonalVoiceRoom,
          icon: const Icon(Icons.mic, color: violet),
        ),
        IconButton(tooltip: 'Foto da sala', onPressed: busy ? null : chooseRoomCover, icon: const Icon(Icons.add_photo_alternate_outlined)),
        IconButton(onPressed: busy ? null : createRoom, icon: const Icon(Icons.add_circle, color: violet)),
      ]),
      if (selectedCover != null) ListTile(dense: true, leading: const Icon(Icons.image), title: Text(selectedCover!.name), trailing: IconButton(onPressed: () => setState(() => selectedCover = null), icon: const Icon(Icons.close))),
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
            leading: room['cover_url'] == null ? const CircleAvatar(child: Icon(Icons.forum_rounded)) : CircleAvatar(backgroundImage: NetworkImage(room['cover_url'].toString())),
            title: Text(room['name'].toString()),
            subtitle: Text(room['description']?.toString() ?? ''),
            trailing: Wrap(
              spacing: 2,
              children: [
                IconButton(
                  tooltip: 'Chat da sala',
                  onPressed: () => enterRoom(room, openVoice: false),
                  icon: const Icon(Icons.chat_bubble_outline),
                ),
                IconButton(
                  tooltip: 'Entrar na sala de voz',
                  onPressed: () => enterRoom(room, openVoice: true),
                  icon: const Icon(Icons.mic, color: violet),
                ),
              ],
            ),
            onTap: () => enterRoom(room, openVoice: true),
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
      .select('id, content, created_at, profiles!messages_sender_id_fkey(id, username, avatar_url)')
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
    appBar: AppBar(
      title: Text(widget.roomName),
      actions: [
        IconButton(
          tooltip: 'Entrar na sala de voz',
          onPressed: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => VoiceRoomPage(roomId: widget.roomId, roomName: widget.roomName),
          )),
          icon: const Icon(Icons.mic, color: violet),
        ),
      ],
    ),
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
            return ListTile(leading: CircleAvatar(backgroundImage: profile?['avatar_url'] == null ? null : NetworkImage(profile!['avatar_url'].toString()), child: profile?['avatar_url'] == null ? const Icon(Icons.person) : null),
              title: Text(msg['content'].toString()),
              subtitle: Text('@${profile?['username'] ?? 'usuário'}'),
              onTap: profile?['id'] == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfilePage(userId: profile!['id'].toString()))));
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
