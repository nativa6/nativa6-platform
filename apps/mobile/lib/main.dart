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

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
    home: const AppStartupGate(),
  );
}

class AppStartupGate extends StatefulWidget {
  const AppStartupGate({super.key});

  @override
  State<AppStartupGate> createState() => _AppStartupGateState();
}

class _AppStartupGateState extends State<AppStartupGate> {
  Object? startupError;
  bool ready = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await Firebase.initializeApp();
      }
      await LiveKitClient.initialize();
      await Supabase.initialize(url: projectUrl, publishableKey: publishableKey);
      if (mounted) setState(() => ready = true);
    } catch (error) {
      if (mounted) setState(() => startupError = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ready) return const AuthGate();

    return Scaffold(
      backgroundColor: const Color(0xFF08050D),
      body: SizedBox.expand(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/branding/nativa6_anonymous.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const ColoredBox(
                color: Color(0xFF08050D),
                child: Center(child: Icon(Icons.visibility_off_outlined, size: 96, color: violet)),
              ),
            ),
            if (startupError == null)
              const Positioned(
                left: 0,
                right: 0,
                bottom: 48,
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFD7B7FF)),
                  ),
                ),
              )
            else
              Positioned(
                left: 24,
                right: 24,
                bottom: 36,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Não foi possível iniciar o Nativa6.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () => setState(() {
                        startupError = null;
                        ready = false;
                        _initialize();
                      }),
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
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
  // Índices: Início, Salas, Criar (ação), Mensagens e Perfil.
  int tab = 0;
  late final List<Widget> pages = [
    const FeedPage(),
    const RoomsPage(),
    const SocialHubPage(initialTab: 2),
    const ProfilePage(),
  ];

  int get pageIndex => switch (tab) {
    0 => 0,
    1 => 1,
    3 => 2,
    4 => 3,
    _ => 0,
  };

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

  Future<void> _showCreateMenu() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF171020),
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Criar no Nativa6', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const CircleAvatar(backgroundColor: Color(0xFF54218C), child: Icon(Icons.add_photo_alternate_outlined)),
                title: const Text('Nova publicação'),
                subtitle: const Text('Compartilhe um momento no feed'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (mounted) setState(() => tab = 0);
                },
              ),
              ListTile(
                leading: const CircleAvatar(backgroundColor: Color(0xFF54218C), child: Icon(Icons.graphic_eq)),
                title: const Text('Criar sala de voz'),
                subtitle: const Text('Abra sua própria sala'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (mounted) setState(() => tab = 1);
                },
              ),
              ListTile(
                leading: const CircleAvatar(backgroundColor: Color(0xFF54218C), child: Icon(Icons.chat_bubble_outline)),
                title: const Text('Nova conversa'),
                subtitle: const Text('Encontre alguém para conversar'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (mounted) setState(() => tab = 3);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _title => switch (tab) {
    0 => 'Nativa6',
    1 => 'Salas de voz',
    3 => 'Conversas',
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
            tooltip: 'Descobrir pessoas',
            onPressed: () => _openSocialSection(0, 'Descobrir'),
            icon: const Icon(Icons.search_rounded),
          ),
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
      onDestinationSelected: (value) {
        if (value == 2) {
          _showCreateMenu();
        } else {
          setState(() => tab = value);
        }
      },
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Início'),
        NavigationDestination(icon: Icon(Icons.graphic_eq_rounded), selectedIcon: Icon(Icons.graphic_eq_rounded), label: 'Salas'),
        NavigationDestination(icon: Icon(Icons.add_circle_rounded, size: 38, color: Color(0xFFB77BFF)), label: 'Criar'),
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
            ListTile(dense: true, leading: const Icon(Icons.image_outlined, color: Color(0xFFD7B7FF)),
              title: Text(selectedPhoto!.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: IconButton(onPressed: () => setState(() => selectedPhoto = null), icon: const Icon(Icons.close))),
          const SizedBox(height: 6),
          Row(children: [
            TextButton.icon(onPressed: busy ? null : choosePostPhoto, icon: const Icon(Icons.photo_library_outlined), label: const Text('Foto')),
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
    Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF512080), Color(0xFF21122F), Color(0xFF120D1A)],
          ),
          border: Border.all(color: const Color(0xFFB77BFF).withOpacity(.38)),
        ),
        child: Row(children: [
          const Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Entre na resenha', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              SizedBox(height: 5),
              Text('Encontre pessoas, converse ao vivo e crie sua própria sala.', style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          )),
          const SizedBox(width: 10),
          IconButton.filled(
            tooltip: 'Abrir minha sala',
            onPressed: openPersonalVoiceRoom,
            style: IconButton.styleFrom(backgroundColor: const Color(0xFF9B45F2), minimumSize: const Size(52, 52)),
            icon: const Icon(Icons.mic_rounded, size: 25),
          ),
        ]),
      ),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
      child: Row(children: [
        const Expanded(child: Text('Criar uma sala', style: TextStyle(fontWeight: FontWeight.w800))),
        IconButton(tooltip: 'Adicionar capa', onPressed: busy ? null : chooseRoomCover,
          icon: const Icon(Icons.add_photo_alternate_outlined, color: Color(0xFFD7B7FF))),
        FilledButton.tonalIcon(
          onPressed: busy ? null : createRoom,
          icon: busy ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add_rounded),
          label: const Text('Criar'),
        ),
      ]),
    ),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: TextField(controller: name, decoration: const InputDecoration(
        hintText: 'Nome da sua nova sala', prefixIcon: Icon(Icons.graphic_eq_rounded))),
    ),
    if (selectedCover != null)
      ListTile(dense: true, leading: const Icon(Icons.image_outlined),
        title: Text(selectedCover!.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: IconButton(onPressed: () => setState(() => selectedCover = null), icon: const Icon(Icons.close))),
    const Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Align(alignment: Alignment.centerLeft,
        child: Text('Salas disponíveis', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
    ),
    Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
      future: load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('Erro ao carregar salas: ${snapshot.error}'));
        final rooms = snapshot.data ?? [];
        if (rooms.isEmpty) return const Center(child: Text('Ainda não há salas. Crie a primeira e convide seus amigos.'));
        return RefreshIndicator(
          onRefresh: () async { setState(() {}); },
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 18),
            itemCount: rooms.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final room = rooms[index];
              final owner = Map<String, dynamic>.from(room['profiles'] as Map? ?? {});
              final isLive = room['is_live'] == true;
              final cover = room['cover_url']?.toString() ?? '';
              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: const Color(0xFF171020),
                  border: Border.all(color: isLive ? const Color(0xFF9B6BFF).withOpacity(.55) : Colors.white.withOpacity(.07)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => enterRoom(room, openVoice: true),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Container(
                        width: 66, height: 66,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: const Color(0xFF2B1B3B),
                          image: cover.isEmpty ? null : DecorationImage(image: NetworkImage(cover), fit: BoxFit.cover),
                        ),
                        child: cover.isEmpty ? const Icon(Icons.graphic_eq_rounded, color: Color(0xFFD7B7FF), size: 30) : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(room['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        const SizedBox(height: 4),
                        Text(room['description']?.toString().isNotEmpty == true ? room['description'].toString() : 'Sala de voz do Nativa6',
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 11)),
                        const SizedBox(height: 6),
                        Row(children: [
                          if (isLive) ...[
                            const Icon(Icons.circle, color: Colors.greenAccent, size: 8),
                            const SizedBox(width: 5),
                            const Text('AO VIVO', style: TextStyle(color: Color(0xFF9DE7B0), fontSize: 10, fontWeight: FontWeight.w800)),
                            const SizedBox(width: 8),
                          ],
                          if (room['is_locked'] == true) const Icon(Icons.lock_outline, size: 12, color: Colors.white54),
                          if (owner['username'] != null) ...[
                            const SizedBox(width: 5),
                            Text('@${owner['username']}', style: const TextStyle(color: Colors.white54, fontSize: 10)),
                          ],
                        ]),
                      ])),
                      const SizedBox(width: 4),
                      Column(children: [
                        IconButton(tooltip: 'Abrir chat da sala', visualDensity: VisualDensity.compact,
                          onPressed: () => enterRoom(room, openVoice: false), icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20)),
                        IconButton.filled(tooltip: 'Entrar na sala de voz', visualDensity: VisualDensity.compact,
                          onPressed: () => enterRoom(room, openVoice: true),
                          style: IconButton.styleFrom(backgroundColor: const Color(0xFF7B36C8)),
                          icon: const Icon(Icons.headphones_rounded, size: 19)),
                      ]),
                    ]),
                  ),
                ),
              );
            },
          ),
        );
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
