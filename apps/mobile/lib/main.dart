import 'dart:async';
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
import 'package:video_player/video_player.dart';
import 'package:livekit_client/livekit_client.dart' show LiveKitClient;
import 'profile_page.dart';
import 'social_pages.dart';
import 'voice_room_page.dart';
import 'room_games_panel.dart';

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
      scaffoldBackgroundColor: const Color(0xFF08060E),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF100A19),
        foregroundColor: Colors.white,
        centerTitle: false,
        elevation: 0,
        titleTextStyle: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: Colors.white),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF100B18),
        indicatorColor: violet.withOpacity(.28),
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
  bool passwordVisible = false;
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

  Future<void> resetPassword() async {
    final address = email.text.trim();
    if (address.isEmpty) {
      setState(() => message = 'Informe seu e-mail para receber o link de recuperação.');
      return;
    }
    setState(() { busy = true; message = null; });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        address,
        redirectTo: 'nativa6://login-callback/',
      );
      if (mounted) setState(() => message = 'Se o e-mail estiver cadastrado, você receberá o link de recuperação.');
    } on AuthException catch (e) {
      if (mounted) setState(() => message = e.message);
    } catch (e) {
      if (mounted) setState(() => message = 'Não foi possível enviar o link: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  InputDecoration _loginDecoration(String label, IconData icon, {Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFFE9D8FF)),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xDD0D0914),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 19),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide(color: const Color(0xFFB58AFF).withOpacity(.42), width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: const BorderSide(color: Color(0xFFB64CFF), width: 1.8),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF08050D),
    body: Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topCenter,
              radius: 1.15,
              colors: [Color(0xFF281044), Color(0xFF0B0711), Color(0xFF050408)],
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: signup ? 150 : 245,
                      child: Image.asset(
                        'assets/branding/nativa6_anonymous.jpg',
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(Icons.visibility_off_outlined, size: 100, color: Color(0xFFB64CFF)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('Nativa6', textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 46, height: 1, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, letterSpacing: -1.8)),
                    const SizedBox(height: 9),
                    const Text('CONECTE-SE  •  FAÇA AMIGOS  •  COMPARTILHE', textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFFD9B6FF), fontSize: 11, letterSpacing: 1.15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 28),
                    if (signup) ...[
                      TextField(controller: displayName, textCapitalization: TextCapitalization.words, decoration: _loginDecoration('Nome de exibição', Icons.person_outline)),
                      const SizedBox(height: 12),
                      TextField(controller: username, decoration: _loginDecoration('Nome de usuário', Icons.alternate_email)),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: busy ? null : () async {
                          final now = DateTime.now();
                          final picked = await showDatePicker(context: context, initialDate: DateTime(now.year - 18, now.month, now.day), firstDate: DateTime(1900), lastDate: now);
                          if (picked != null && mounted) setState(() => birthDate = picked);
                        },
                        icon: const Icon(Icons.calendar_month),
                        label: Text(birthDate == null ? 'Data de nascimento' : '${birthDate!.day}/${birthDate!.month}/${birthDate!.year}'),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: gender.isEmpty ? null : gender,
                        decoration: _loginDecoration('Sexo', Icons.people_outline),
                        items: const [
                          DropdownMenuItem(value: 'Feminino', child: Text('Feminino')),
                          DropdownMenuItem(value: 'Masculino', child: Text('Masculino')),
                          DropdownMenuItem(value: 'Outro', child: Text('Outro')),
                          DropdownMenuItem(value: 'Não informar', child: Text('Prefiro não informar')),
                        ],
                        onChanged: busy ? null : (v) => setState(() => gender = v ?? ''),
                      ),
                      const SizedBox(height: 12),
                      TextField(controller: country, decoration: _loginDecoration('País', Icons.public)),
                      const SizedBox(height: 12),
                      TextField(controller: city, decoration: _loginDecoration('Cidade', Icons.location_city)),
                      const SizedBox(height: 12),
                    ],
                    TextField(controller: email, keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.username, AutofillHints.email],
                      decoration: _loginDecoration('E-mail', Icons.mail_outline)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: password,
                      obscureText: !passwordVisible,
                      autofillHints: [signup ? AutofillHints.newPassword : AutofillHints.password],
                      decoration: _loginDecoration('Senha', Icons.lock_outline,
                        suffix: IconButton(
                          tooltip: passwordVisible ? 'Ocultar senha' : 'Mostrar senha',
                          onPressed: () => setState(() => passwordVisible = !passwordVisible),
                          icon: Icon(passwordVisible ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        )),
                    ),
                    if (message != null) ...[
                      const SizedBox(height: 12),
                      Text(message!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFE7C8FF))),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 58,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(30),
                          gradient: const LinearGradient(colors: [Color(0xFFB20BFA), Color(0xFF6500C9), Color(0xFF8B13E8)]),
                          boxShadow: [BoxShadow(color: Color(0xFF9B18F2).withOpacity(.28), blurRadius: 20, offset: Offset(0, 7))],
                        ),
                        child: FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
                          onPressed: busy ? null : submit,
                          child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                            : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                const Icon(Icons.login, size: 25), const SizedBox(width: 12),
                                Text(signup ? 'Criar conta' : 'Entrar', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                              ]),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(children: [
                      Expanded(child: Divider(color: Colors.white30)),
                      const Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: Text('ou', style: TextStyle(fontWeight: FontWeight.bold))),
                      Expanded(child: Divider(color: Colors.white30)),
                    ]),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56), side: const BorderSide(color: Color(0xFFB56AFF), width: 1.5), shape: const StadiumBorder(), foregroundColor: Colors.white),
                      onPressed: busy ? null : () => setState(() { signup = !signup; message = null; }),
                      icon: Icon(signup ? Icons.login : Icons.person_add_alt_1, size: 23),
                      label: Text(signup ? 'Já tenho conta' : 'Criar Conta', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    ),
                    if (!signup)
                      TextButton(onPressed: busy ? null : resetPassword,
                        child: const Text('Esqueceu sua senha?', style: TextStyle(color: Color(0xFFB52AFF), fontWeight: FontWeight.w700))),
                    const SizedBox(height: 18),
                    const Text('Nativa6  •  Conectando pessoas 💜', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFD9D0E5), fontSize: 13)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // Navegação principal enxuta: Pessoas, Publicações, Salas, Mensagens e Perfil.
  int tab = 0;
  late final List<Widget> pages = [
    const SocialHubPage(initialTab: 0),
    const FeedPage(),
    const RoomsPage(),
    const SocialHubPage(initialTab: 2),
    const ProfilePage(),
  ];

  int get pageIndex => tab;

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

  Future<void> _openSocialSection(int initialTab, String title) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: SocialHubPage(initialTab: initialTab),
        ),
      ),
    );
  }

  String get _title => switch (tab) {
    0 => 'Pessoas',
    1 => 'Publicações',
    2 => 'Salas',
    3 => 'Mensagens',
    4 => 'Meu perfil',
    _ => 'Nativa6',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFC857), size: 20),
          const SizedBox(width: 7),
          Text(_title, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: .2)),
        ],
      ),
      actions: [
        if (tab == 0) ...[
          IconButton(
            tooltip: 'Avisos',
            onPressed: () => _openSocialSection(3, 'Avisos'),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          IconButton(
            tooltip: 'Carteira',
            onPressed: () => _openSocialSection(4, 'Carteira'),
            icon: const Icon(Icons.account_balance_wallet_outlined, color: Color(0xFFFFC857)),
          ),
        ],
        if (tab == 4)
          IconButton(
            tooltip: 'Sair da conta',
            onPressed: () => Supabase.instance.client.auth.signOut(),
            icon: const Icon(Icons.logout_rounded),
          ),
      ],
    ),
    body: IndexedStack(index: pageIndex, children: pages),
    bottomNavigationBar: NavigationBar(
      height: 72,
      selectedIndex: tab,
      onDestinationSelected: (value) => setState(() => tab = value),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.people_outline_rounded), selectedIcon: Icon(Icons.people_rounded), label: 'Pessoas'),
        NavigationDestination(icon: Icon(Icons.dynamic_feed_outlined), selectedIcon: Icon(Icons.dynamic_feed_rounded), label: 'Publicações'),
        NavigationDestination(icon: Icon(Icons.graphic_eq_rounded), selectedIcon: Icon(Icons.graphic_eq_rounded), label: 'Salas'),
        NavigationDestination(icon: Icon(Icons.chat_bubble_outline_rounded), selectedIcon: Icon(Icons.chat_rounded), label: 'Mensagens'),
        NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Perfil'),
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
  bool isOfficialAdmin = false;
  String selectedMediaType = 'image';

  @override
  void initState() {
    super.initState();
    _loadAdminStatus();
  }

  Future<void> _loadAdminStatus() async {
    final db = Supabase.instance.client;
    final userId = db.auth.currentUser?.id;
    if (userId == null) return;
    try {
      final profile = await db.from('profiles').select('public_id,role')
          .eq('id', userId).maybeSingle();
      if (mounted) {
        setState(() => isOfficialAdmin =
            profile?['public_id'] == 1 && profile?['role'] == 'admin');
      }
    } catch (_) {
      // A falha ao consultar o perfil nunca concede permissões administrativas.
    }
  }
  Future<void> choosePostPhoto() async {
    final photo = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
    if (photo != null && mounted) setState(() { selectedPhoto = photo; selectedMediaType = 'image'; });
  }

  Future<void> chooseAdminMedia() async {
    if (!isOfficialAdmin) return;
    final media = await picker.pickMedia();
    if (media == null || !mounted) return;
    final ext = media.name.split('.').last.toLowerCase();
    final type = ext == 'gif' ? 'gif' : (['mp4','mov','webm'].contains(ext) ? 'video' : 'image');
    if (type == 'image') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Para fotos comuns, use o botão Foto. GIF ou vídeo são exclusivos do administrador.')));
      return;
    }
    setState(() { selectedPhoto = media; selectedMediaType = type; });
  }
  Future<List<Map<String, dynamic>>> load() async {
    final rows = await Supabase.instance.client.from('posts')
      .select('id, author_id, content, media_url, media_type, created_at, post_likes(count), profiles!posts_author_id_fkey(id, username, display_name, avatar_url, public_id)')
      .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> deletePost(Map<String, dynamic> post) async {
    final db = Supabase.instance.client;
    final userId = db.auth.currentUser?.id;
    final isAuthor = post['author_id'] == userId;
    if (userId == null || (!isAuthor && !isOfficialAdmin)) return;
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
      var deletion = db.from('posts').delete().eq('id', post['id']);
      if (!isOfficialAdmin) deletion = deletion.eq('author_id', userId);
      await deletion;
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
        final allowed = selectedMediaType == 'image'
            ? ['jpg','jpeg','png','webp']
            : selectedMediaType == 'gif' ? ['gif'] : ['mp4','mov','webm'];
        if (!allowed.contains(ext)) throw Exception('Formato de mídia inválido.');
        if (selectedMediaType != 'image' && !isOfficialAdmin) {
          throw Exception('Somente o administrador oficial pode publicar GIFs e vídeos.');
        }
        final maxBytes = selectedMediaType == 'video' ? 50 * 1024 * 1024 : 10 * 1024 * 1024;
        if (bytes.length > maxBytes) throw Exception('Arquivo acima do limite permitido.');
        final path = '$userId/${DateTime.now().microsecondsSinceEpoch}.$ext';
        final mime = ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' :
            ext == 'gif' ? 'image/gif' : ext == 'mp4' ? 'video/mp4' :
            ext == 'mov' ? 'video/quicktime' : ext == 'webm' ? 'video/webm' : 'image/jpeg';
        await db.storage.from('post-media').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mime));
        mediaUrl = db.storage.from('post-media').getPublicUrl(path);
      }
      await db.from('posts').insert({
        'author_id': userId, 'content': text, 'media_url': mediaUrl,
        'media_type': selectedPhoto == null ? 'image' : selectedMediaType,
      });
      controller.clear();
      selectedPhoto = null;
      selectedMediaType = 'image';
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
    Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF21132F), Color(0xFF120D1B)],
          ),
          border: Border.all(color: const Color(0xFF9B6BFF).withOpacity(.30)),
          boxShadow: [BoxShadow(color: const Color(0xFF8B35E8).withOpacity(.10), blurRadius: 18, offset: const Offset(0, 6))],
        ),
        child: Column(children: [
          Row(children: [
            const CircleAvatar(radius: 20, backgroundColor: Color(0xFF4A286E), child: Icon(Icons.person, color: Colors.white70)),
            const SizedBox(width: 10),
            Expanded(child: TextField(
              controller: controller,
              maxLines: 3,
              minLines: 1,
              decoration: InputDecoration(
                hintText: 'No que você está pensando?',
                filled: true,
                fillColor: const Color(0xFF0C0912),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              ),
            )),
          ]),
          if (selectedPhoto != null)
            ListTile(dense: true, leading: Icon(selectedMediaType == 'video' ? Icons.videocam_outlined : selectedMediaType == 'gif' ? Icons.gif_box_outlined : Icons.image_outlined, color: const Color(0xFFD7B7FF)),
              title: Text(selectedPhoto!.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(selectedMediaType == 'video' ? 'Vídeo do administrador' : selectedMediaType == 'gif' ? 'GIF do administrador' : 'Foto'),
              trailing: IconButton(onPressed: () => setState(() { selectedPhoto = null; selectedMediaType = 'image'; }), icon: const Icon(Icons.close))),
          const SizedBox(height: 6),
          Row(children: [
            TextButton.icon(onPressed: busy ? null : choosePostPhoto, icon: const Icon(Icons.photo_library_outlined), label: const Text('Foto')),
            if (isOfficialAdmin)
              TextButton.icon(onPressed: busy ? null : chooseAdminMedia, icon: const Icon(Icons.movie_creation_outlined), label: const Text('GIF/Vídeo')),
            const Spacer(),
            FilledButton.icon(
              onPressed: busy ? null : publish,
              icon: busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_rounded, size: 17),
              label: const Text('Publicar'),
            ),
          ]),
        ]),
      ),
    ),
    Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
      key: ValueKey(tabRefreshKey),
      future: load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('Erro ao carregar feed: ${snapshot.error}'));
        final posts = snapshot.data ?? [];
        if (posts.isEmpty) return const Center(child: Text('Ainda não há publicações.'));
        return RefreshIndicator(onRefresh: () async { setState(() {}); },
          child: ListView.builder(itemCount: posts.length + 1, itemBuilder: (context, index) {
            if (index == 0) {
              return const Padding(
                padding: EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(children: [
                  Icon(Icons.auto_awesome, color: Color(0xFFD7B7FF), size: 18),
                  SizedBox(width: 8),
                  Text('Momentos', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ]),
              );
            }
            final post = posts[index - 1];
            final profile = post['profiles'] as Map<String, dynamic>?;
            return Card(margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                leading: CircleAvatar(backgroundImage: profile?['avatar_url'] == null ? null : NetworkImage(profile!['avatar_url'].toString()), child: profile?['avatar_url'] == null ? const Icon(Icons.person) : null),
                title: Text((profile?['display_name'] ?? profile?['username'] ?? 'Pessoa').toString()),
                subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if ((post['content'] ?? '').toString().isNotEmpty) Text(post['content'].toString()),
                  if ((post['media_url'] ?? '').toString().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: (post['media_type'] ?? 'image') == 'video'
                          ? _NativaPostVideo(url: post['media_url'].toString())
                          : ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(post['media_url'].toString(), fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const Text('Não foi possível carregar a mídia.')),
                            ),
                    ),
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
                  if (isOfficialAdmin || post['author_id'] == Supabase.instance.client.auth.currentUser?.id)
                    PopupMenuButton<String>(
                      tooltip: 'Mais opções',
                      onSelected: (value) {
                        if (value == 'delete') deletePost(post);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'delete', child: Text('Apagar publicação')),
                      ],
                    ),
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
  bool isOfficialAdmin = false;
  late Future<List<Map<String, dynamic>>> pendingCovers;
  RealtimeChannel? coverRequestsChannel;

  @override
  void initState() {
    super.initState();
    _loadAdminStatus();
    pendingCovers = _loadPendingCovers();
    coverRequestsChannel = Supabase.instance.client
      .channel('nativa6-room-cover-requests')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'room_cover_requests',
        callback: (_) {
          if (!mounted) return;
          setState(() { pendingCovers = _loadPendingCovers(); });
          if (isOfficialAdmin) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Nova solicitação de capa de sala.')),
            );
          }
        },
      )
      .subscribe();
  }

  Future<void> _loadAdminStatus() async {
    final db = Supabase.instance.client;
    final uid = db.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final profile = await db.from('profiles').select('public_id,role').eq('id', uid).maybeSingle();
      if (mounted) setState(() => isOfficialAdmin = profile?['public_id'] == 1 && profile?['role'] == 'admin');
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> _loadPendingCovers() async {
    final rows = await Supabase.instance.client.from('room_cover_requests')
      .select('id,room_id,owner_id,cover_url,media_type,created_at,rooms!room_cover_requests_room_id_fkey(name),profiles!room_cover_requests_owner_id_fkey(username)')
      .eq('status', 'pending').order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _reviewCover(String requestId, bool approve) async {
    try {
      await Supabase.instance.client.rpc('review_room_cover_request', params: {
        'p_request_id': requestId, 'p_approve': approve,
      });
      if (!mounted) return;
      setState(() { pendingCovers = _loadPendingCovers(); });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(approve ? 'Capa aprovada e publicada.' : 'Capa recusada.'),
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível analisar a capa: $e')));
    }
  }

  Future<void> _requestRoomCover(Map<String, dynamic> room) async {
    try {
      final media = await ImagePicker().pickMedia();
      if (media == null) return;
      final ext = media.name.split('.').last.toLowerCase();
      if (!['jpg','jpeg','png','webp','gif'].contains(ext)) {
        throw Exception('A capa precisa ser JPG, PNG, WEBP ou GIF.');
      }
      final bytes = await media.readAsBytes();
      if (bytes.length > 8 * 1024 * 1024) throw Exception('A capa deve ter até 8 MB.');
      final uid = Supabase.instance.client.auth.currentUser!.id;
      final path = '$uid/${room['id']}/${DateTime.now().microsecondsSinceEpoch}.$ext';
      final mime = ext == 'gif' ? 'image/gif' : ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg';
      final db = Supabase.instance.client;
      await db.storage.from('room-covers').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mime));
      final url = db.storage.from('room-covers').getPublicUrl(path);
      await db.rpc('submit_room_cover_request', params: {
        'p_room_id': room['id'], 'p_cover_url': url, 'p_media_type': ext == 'gif' ? 'gif' : 'image',
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Capa enviada. Ela ficará visível após a aprovação do administrador.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível enviar a capa: $e')));
    }
  }

  Widget _adminCoverQueue() => FutureBuilder<List<Map<String, dynamic>>>(
    future: pendingCovers,
    builder: (context, snapshot) {
      if (snapshot.hasError) return Padding(padding: const EdgeInsets.all(12), child: Text('Erro nas solicitações de capa: ${snapshot.error}'));
      final requests = snapshot.data ?? [];
      if (snapshot.connectionState == ConnectionState.waiting || requests.isEmpty) return const SizedBox.shrink();
      return Card(
        margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Capas aguardando sua aprovação (${requests.length})', style: const TextStyle(fontWeight: FontWeight.w800)),
            ...requests.map((request) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(request['cover_url'].toString(), width: 66, height: 58, fit: BoxFit.cover)),
              title: Text((request['rooms'] as Map?)?['name']?.toString() ?? 'Sala'),
              subtitle: Text('Solicitada por @${(request['profiles'] as Map?)?['username'] ?? 'usuário'} • ${request['media_type']}'),
              trailing: Wrap(children: [
                IconButton(tooltip: 'Aprovar capa', onPressed: () => _reviewCover(request['id'].toString(), true), icon: const Icon(Icons.check_circle_outline, color: Colors.greenAccent)),
                IconButton(tooltip: 'Recusar capa', onPressed: () => _reviewCover(request['id'].toString(), false), icon: const Icon(Icons.cancel_outlined, color: Colors.redAccent)),
              ]),
            )),
          ]),
        ),
      );
    },
  );

  Future<List<Map<String, dynamic>>> load() async {
    final db = Supabase.instance.client;
    final uid = db.auth.currentUser!.id;
    final visibility = 'and(room_kind.neq.personal,is_live.eq.true),owner_id.eq.$uid';
    final rows = await db.from('rooms')
      .select('id, owner_id, name, description, cover_url, is_live, room_kind, is_locked, chair_count, profiles!rooms_owner_id_fkey(username)')
      .eq('is_archived', false)
      .or(visibility)
      .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _createPublicRoom() async {
    final name = TextEditingController();
    final description = TextEditingController();
    final details = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Criar sala pública'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, autofocus: true, maxLength: 48,
            decoration: const InputDecoration(labelText: 'Nome da sala')),
          const SizedBox(height: 8),
          TextField(controller: description, maxLength: 180, maxLines: 2,
            decoration: const InputDecoration(labelText: 'Descrição (opcional)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, {
            'name': name.text.trim(), 'description': description.text.trim(),
          }), child: const Text('Criar sala')),
        ],
      ),
    );
    name.dispose();
    description.dispose();
    if (details == null || details['name']!.length < 3) return;
    try {
      final db = Supabase.instance.client;
      final roomId = await db.rpc('create_public_voice_room', params: {
        'p_name': details['name'], 'p_description': details['description'],
      });
      await db.rpc('join_voice_room', params: {'p_room_id': roomId});
      if (!mounted) return;
      setState(() {});
      await Navigator.push(context, MaterialPageRoute(
        builder: (_) => RoomChatPage(roomId: roomId.toString(), roomName: details['name']!),
      ));
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível criar a sala: $e')),
      );
    }
  }

  @override
  void dispose() {
    final channel = coverRequestsChannel;
    if (channel != null) Supabase.instance.client.removeChannel(channel);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    if (isOfficialAdmin) _adminCoverQueue(),
    Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
      future: load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('Erro ao carregar salas: ${snapshot.error}'));
        final rooms = snapshot.data ?? [];
        final uid = Supabase.instance.client.auth.currentUser!.id;
        final hasPublicRoom = rooms.any((room) =>
          room['owner_id'] == uid && room['room_kind'] == 'extra');
        return ListView.builder(
          itemCount: rooms.length + (hasPublicRoom ? 0 : 1),
          itemBuilder: (context, index) {
          if (!hasPublicRoom && index == 0) {
            return Card(
              margin: const EdgeInsets.all(12),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.meeting_room_outlined, color: violet, size: 34),
                  const SizedBox(height: 10),
                  Text('Crie sua sala pública', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 6),
                  const Text('Abra uma sala para outras pessoas encontrarem, entrarem e conversarem com você.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _createPublicRoom,
                    icon: const Icon(Icons.add_home_work_outlined),
                    label: const Text('Criar sala pública'),
                  ),
                ]),
              ),
            );
          }
          final room = rooms[index - (hasPersonalRoom ? 0 : 1)];
          return Card(child: ListTile(
            leading: room['cover_url'] == null
              ? const CircleAvatar(child: Icon(Icons.forum_rounded))
              : ClipRRect(borderRadius: BorderRadius.circular(10),
                  child: Image.network(room['cover_url'].toString(), width: 92, height: 72, fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox(width: 92, height: 72, child: Icon(Icons.broken_image_outlined)))),
            title: Text(room['name'].toString()),
            subtitle: Text([
              room['room_kind'] == 'personal' ? 'Sala pessoal' : (room['description']?.toString() ?? 'Sala pública'),
              room['is_live'] == true ? 'Aberta agora' : 'Fechada',
              room['is_locked'] == true ? 'Trancada' : 'Pública',
            ].where((v) => v.toString().isNotEmpty).join(' • ')),
            trailing: room['owner_id'] == Supabase.instance.client.auth.currentUser!.id
              ? PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'cover') {
                      await _requestRoomCover(room);
                      return;
                    }
                    if (value == 'open' || value == 'close') {
                      try {
                        await Supabase.instance.client.rpc('set_voice_room_live', params: {
                          'p_room_id': room['id'], 'p_is_live': value == 'open',
                        });
                        if (mounted) setState(() {});
                      } catch (e) {
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível alterar a sala: $e')));
                      }
                      return;
                    }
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
                    PopupMenuItem(value: room['is_live'] == true ? 'close' : 'open',
                      child: Text(room['is_live'] == true ? 'Fechar sala' : 'Abrir sala')),
                    const PopupMenuItem(value: 'cover', child: Text('Solicitar capa foto/GIF')),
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
                if (room['is_live'] != true && room['owner_id'] == db.auth.currentUser!.id) {
                  await db.rpc('set_voice_room_live', params: {'p_room_id': roomId, 'p_is_live': true});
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

class _NativaPostVideo extends StatefulWidget {
  const _NativaPostVideo({required this.url});
  final String url;

  @override
  State<_NativaPostVideo> createState() => _NativaPostVideoState();
}

class _NativaPostVideoState extends State<_NativaPostVideo> {
  late final VideoPlayerController controller;
  late final Future<void> initialized;

  @override
  void initState() {
    super.initState();
    controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    initialized = controller.initialize();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: initialized,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const SizedBox(height: 190, child: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) return const Text('Não foi possível carregar o vídeo.');
      return AspectRatio(
        aspectRatio: controller.value.aspectRatio == 0 ? 16 / 9 : controller.value.aspectRatio,
        child: Stack(alignment: Alignment.center, children: [
          VideoPlayer(controller),
          IconButton.filled(
            onPressed: () => setState(() {
              controller.value.isPlaying ? controller.pause() : controller.play();
            }),
            icon: Icon(controller.value.isPlaying ? Icons.pause : Icons.play_arrow, size: 34),
          ),
        ]),
      );
    },
  );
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
    final validPassword = password.length == 6 &&
      password.codeUnits.every((digit) => digit >= 48 && digit <= 57);
    if (!validPassword) {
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
