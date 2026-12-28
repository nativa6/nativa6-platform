// ignore_for_file: deprecated_member_use, prefer_interpolation_to_compose_strings

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'cosmetics_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final db = Supabase.instance.client;
  final picker = ImagePicker();
  final displayName = TextEditingController();
  final username = TextEditingController();
  final bio = TextEditingController();
  final country = TextEditingController();
  final city = TextEditingController();
  final interests = TextEditingController();
  final languages = TextEditingController();
  final relationship = TextEditingController();
  bool loading = true, saving = false, uploading = false;
  bool isOfficialAdmin = false;
  bool showGender = true, showCity = true, showInterests = true, showRelationship = false;
  String gender = '';
  String? avatarUrl;
  DateTime? birthDate;
  int balance = 0;
  int? publicId;

  @override
  void initState() { super.initState(); load(); }

  @override
  void dispose() {
    displayName.dispose(); username.dispose(); bio.dispose(); country.dispose();
    city.dispose(); interests.dispose(); languages.dispose(); relationship.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final id = db.auth.currentUser!.id;
      final result = await Future.wait([
        db.from('profiles').select('display_name, username, bio, avatar_url, country, public_id, role').eq('id', id).maybeSingle(),
        db.from('profile_details').select('birth_date, gender, city, interests, relationship_status, languages, show_gender, show_city, show_interests, show_relationship_status').eq('user_id', id).maybeSingle(),
        db.from('wallets').select('balance').eq('user_id', id).maybeSingle(),
      ]);
      final p = result[0];
      final d = result[1];
      final w = result[2];
      if (p != null) {
        displayName.text = p['display_name']?.toString() ?? '';
        username.text = p['username']?.toString() ?? '';
        bio.text = p['bio']?.toString() ?? '';
        country.text = p['country']?.toString() ?? '';
        avatarUrl = p['avatar_url']?.toString();
        publicId = (p['public_id'] as num?)?.toInt();
        isOfficialAdmin = p['public_id'] == 1 && p['role'] == 'admin';
      }
      if (d != null) {
        birthDate = DateTime.tryParse(d['birth_date']?.toString() ?? '');
        gender = d['gender']?.toString() ?? '';
        city.text = d['city']?.toString() ?? '';
        interests.text = d['interests'] is List ? (d['interests'] as List).join(', ') : '';
        languages.text = d['languages'] is List ? (d['languages'] as List).join(', ') : '';
        relationship.text = d['relationship_status']?.toString() ?? '';
        showGender = d['show_gender'] as bool? ?? true;
        showCity = d['show_city'] as bool? ?? true;
        showInterests = d['show_interests'] as bool? ?? true;
        showRelationship = d['show_relationship_status'] as bool? ?? false;
      }
      balance = (w?['balance'] as num?)?.toInt() ?? 0;
    } catch (e) {
      if (mounted) notice('Erro ao carregar perfil: ' + e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  int? get age {
    if (birthDate == null) return null;
    final now = DateTime.now();
    var result = now.year - birthDate!.year;
    if (now.month < birthDate!.month || (now.month == birthDate!.month && now.day < birthDate!.day)) result--;
    return result;
  }

  void notice(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> chooseDate() async {
    final now = DateTime.now();
    final value = await showDatePicker(context: context,
      initialDate: birthDate ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900), lastDate: now);
    if (value != null && mounted) setState(() => birthDate = value);
  }

  Future<void> choosePhoto(ImageSource source) async {
    try {
      final file = await picker.pickImage(source: source, maxWidth: 1200, maxHeight: 1200, imageQuality: 85);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) { notice('A foto deve ter no máximo 5 MB.'); return; }
      final ext = file.name.split('.').last.toLowerCase();
      if (!['jpg', 'jpeg', 'png', 'webp'].contains(ext)) { notice('Formato inválido. Use JPG, PNG ou WEBP.'); return; }
      setState(() => uploading = true);
      final id = db.auth.currentUser!.id;
      final path = id + '/avatar.' + ext;
      final mime = ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg';
      await db.storage.from('avatars').uploadBinary(path, bytes,
        fileOptions: FileOptions(contentType: mime, upsert: true));
      final url = db.storage.from('avatars').getPublicUrl(path) + '?v=' + DateTime.now().millisecondsSinceEpoch.toString();
      await db.from('profiles').update({'avatar_url': url}).eq('id', id);
      if (mounted) setState(() => avatarUrl = url);
      notice('Foto de perfil atualizada.');
    } on StorageException catch (e) {
      notice('Erro no armazenamento: ' + e.message);
    } catch (e) {
      notice('Não foi possível enviar a foto: ' + e.toString());
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  Future<void> photoOptions() async {
    await showModalBottomSheet<void>(context: context, builder: (ctx) => SafeArea(child: Wrap(children: [
      ListTile(leading: const Icon(Icons.photo_library), title: const Text('Galeria'),
        onTap: () { Navigator.pop(ctx); choosePhoto(ImageSource.gallery); }),
      ListTile(leading: const Icon(Icons.camera_alt), title: const Text('Câmera'),
        onTap: () { Navigator.pop(ctx); choosePhoto(ImageSource.camera); }),
    ])));
  }

  List<String> splitList(String value) => value.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toSet().toList();

  Future<void> save() async {
    final name = displayName.text.trim();
    final handle = username.text.trim().toLowerCase().replaceAll(' ', '_');
    if (name.isEmpty || handle.length < 3) { notice('Preencha o nome e um usuário com pelo menos 3 caracteres.'); return; }
    if (birthDate == null) { notice('Informe a data de nascimento.'); return; }
    setState(() => saving = true);
    try {
      final id = db.auth.currentUser!.id;
      await db.from('profiles').update({
        'display_name': name, 'username': handle, 'bio': bio.text.trim(), 'country': country.text.trim(),
      }).eq('id', id);
      final dob = birthDate!.year.toString().padLeft(4, '0') + '-' +
        birthDate!.month.toString().padLeft(2, '0') + '-' + birthDate!.day.toString().padLeft(2, '0');
      await db.from('profile_details').upsert({
        'user_id': id, 'birth_date': dob, 'gender': gender.isEmpty ? null : gender,
        'city': city.text.trim(), 'interests': splitList(interests.text), 'languages': splitList(languages.text),
        'relationship_status': relationship.text.trim().isEmpty ? null : relationship.text.trim(),
        'show_gender': showGender, 'show_city': showCity, 'show_interests': showInterests,
        'show_relationship_status': showRelationship,
      }, onConflict: 'user_id');
      notice('Perfil atualizado.');
    } catch (e) {
      notice('Falha ao salvar perfil: ' + e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    final dateText = birthDate == null ? 'Data de nascimento' :
      birthDate!.day.toString().padLeft(2, '0') + '/' + birthDate!.month.toString().padLeft(2, '0') + '/' + birthDate!.year.toString();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Center(child: Column(children: [
        Stack(alignment: Alignment.bottomRight, children: [
          CircleAvatar(radius: 52, backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl!),
            child: avatarUrl == null ? const Icon(Icons.person, size: 50) : null),
          IconButton.filled(onPressed: uploading ? null : photoOptions,
            icon: uploading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.camera_alt)),
        ]),
        Text(age == null ? 'Complete sua data de nascimento' : age.toString() + ' anos'),
      if (publicId != null) SelectableText('ID Nativa6: $publicId', style: const TextStyle(fontWeight: FontWeight.bold)),
        const Text('Sua data de nascimento não é exibida publicamente.'),
      ])),
      const SizedBox(height: 18),
      TextField(controller: displayName, maxLength: 60, decoration: const InputDecoration(labelText: 'Nome de exibição')),
      TextField(controller: username, maxLength: 24, decoration: const InputDecoration(labelText: 'Nome de usuário')),
      OutlinedButton.icon(onPressed: chooseDate, icon: const Icon(Icons.calendar_month), label: Text(dateText)),
      DropdownButtonFormField<String>(initialValue: gender.isEmpty ? null : gender,
        decoration: const InputDecoration(labelText: 'Sexo'),
        items: const [
          DropdownMenuItem(value: 'Feminino', child: Text('Feminino')),
          DropdownMenuItem(value: 'Masculino', child: Text('Masculino')),
          DropdownMenuItem(value: 'Outro', child: Text('Outro')),
          DropdownMenuItem(value: 'Não informar', child: Text('Prefiro não informar')),
        ], onChanged: (v) => setState(() => gender = v ?? '')),
      TextField(controller: country, decoration: const InputDecoration(labelText: 'País')),
      TextField(controller: city, decoration: const InputDecoration(labelText: 'Cidade')),
      TextField(controller: bio, maxLines: 3, maxLength: 500, decoration: const InputDecoration(labelText: 'Biografia')),
      TextField(controller: interests, decoration: const InputDecoration(labelText: 'Interesses separados por vírgula')),
      TextField(controller: languages, decoration: const InputDecoration(labelText: 'Idiomas separados por vírgula')),
      TextField(controller: relationship, decoration: const InputDecoration(labelText: 'Estado civil (opcional)')),
      const SizedBox(height: 14),
      Text('Privacidade', style: Theme.of(context).textTheme.titleLarge),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Mostrar sexo'), value: showGender, onChanged: (v) => setState(() => showGender = v)),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Mostrar cidade'), value: showCity, onChanged: (v) => setState(() => showCity = v)),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Mostrar interesses'), value: showInterests, onChanged: (v) => setState(() => showInterests = v)),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Mostrar estado civil'), value: showRelationship, onChanged: (v) => setState(() => showRelationship = v)),
      FilledButton(onPressed: saving ? null : save, child: saving ? const CircularProgressIndicator() : const Text('Salvar perfil')),
      OutlinedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(
        builder: (_) => PublicProfilePage(userId: db.auth.currentUser!.id)),
        ), icon: const Icon(Icons.visibility), label: const Text('Visualizar perfil público')),
      Card(child: ListTile(
        leading: const Icon(Icons.backpack_outlined, color: Color(0xFFB78BFF)),
        title: const Text('Minha bolsa'),
        subtitle: const Text('Molduras, efeitos de entrada e acessórios'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CosmeticsBagPage())),
      )),
      if (isOfficialAdmin)
        Card(child: ListTile(
          leading: const Icon(Icons.admin_panel_settings, color: Color(0xFFB78BFF)),
          title: const Text('Painel administrativo'),
          subtitle: const Text('Acesso exclusivo do administrador oficial'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Nativa6AdminPage())),
        )),
      Card(child: ListTile(leading: const Icon(Icons.account_balance_wallet), title: const Text('Saldo de teste'),
        subtitle: Text(balance.toString() + ' moedas (somente leitura)'))),
    ]);
  }
}

class PublicProfilePage extends StatelessWidget {
  const PublicProfilePage({super.key, required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Perfil público')),
    body: FutureBuilder<dynamic>(
      future: Supabase.instance.client.rpc('get_public_profile', params: {'p_user_id': userId}),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError || !snapshot.hasData) return Center(child: Text('Não foi possível abrir o perfil: ' + (snapshot.error?.toString() ?? 'indisponível')));
        final rows = snapshot.data;
        if (rows is! List || rows.isEmpty) return const Center(child: Text('Perfil indisponível.'));
        final p = Map<String, dynamic>.from(rows.first as Map);
        final avatar = p['avatar_url']?.toString();
        final interests = p['interests'] is List ? (p['interests'] as List).join(' • ') : '';
        final languages = p['languages'] is List ? (p['languages'] as List).join(', ') : '';
        return ListView(padding: const EdgeInsets.all(20), children: [
          Center(child: CircleAvatar(radius: 58, backgroundImage: avatar == null ? null : NetworkImage(avatar),
            child: avatar == null ? const Icon(Icons.person, size: 56) : null)),
          const SizedBox(height: 14),
          Center(child: Text(p['display_name']?.toString() ?? 'Usuário Nativa6', style: Theme.of(context).textTheme.headlineSmall)),
          Center(child: Text('@' + (p['username'] ?? '').toString())),
          FutureBuilder<dynamic>(future: Supabase.instance.client.from('profiles').select('public_id').eq('id', userId).maybeSingle(), builder: (context, idSnapshot) {
            final id = (idSnapshot.data?['public_id'] as num?)?.toInt();
            return id == null ? const SizedBox.shrink() : Center(child: SelectableText('ID Nativa6: $id', style: const TextStyle(fontWeight: FontWeight.bold)));
          }),
          if (p['age'] != null) Center(child: Text(p['age'].toString() + ' anos')),
          if ((p['bio'] ?? '').toString().isNotEmpty) Card(child: ListTile(title: const Text('Sobre mim'), subtitle: Text(p['bio'].toString()))),
          if ((p['gender'] ?? '').toString().isNotEmpty) Card(child: ListTile(title: const Text('Sexo'), subtitle: Text(p['gender'].toString()))),
          if ((p['city'] ?? '').toString().isNotEmpty || (p['country'] ?? '').toString().isNotEmpty)
            Card(child: ListTile(title: const Text('Localização'), subtitle: Text([p['city'], p['country']].where((v) => v != null && v.toString().isNotEmpty).join(', ')))),
          if (interests.isNotEmpty) Card(child: ListTile(title: const Text('Interesses'), subtitle: Text(interests))),
          if (languages.isNotEmpty) Card(child: ListTile(title: const Text('Idiomas'), subtitle: Text(languages))),
          if ((p['relationship_status'] ?? '').toString().isNotEmpty) Card(child: ListTile(title: const Text('Estado civil'), subtitle: Text(p['relationship_status'].toString()))),
          const Text('Publicações, fotos adicionais e ações sociais serão conectadas nas próximas etapas.'),
        ]);
      },
    ),
  );
}
