// ignore_for_file: deprecated_member_use, prefer_interpolation_to_compose_strings

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'cosmetics_page.dart';
import 'cosmetic_frame.dart';
import 'direct_chat_page.dart';
import 'social_services.dart';
import 'gift_shop_page.dart';
import 'account_pages.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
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
  bool adminFrameActive = false;
  String? frameAssetUrl;
  String? frameAnimationKey;
  String? bannerAssetUrl;
  bool showGender = true, showCity = true, showInterests = true, showRelationship = false;
  String gender = '';
  String? avatarUrl;
  DateTime? birthDate;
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
      final result = await Future.wait<dynamic>([
        db.from('profiles').select('display_name, username, bio, avatar_url, country, public_id, role').eq('id', id).maybeSingle(),
        db.from('profile_details').select('birth_date, gender, city, interests, relationship_status, languages, show_gender, show_city, show_interests, show_relationship_status').eq('user_id', id).maybeSingle(),
        db.from('user_equipped_cosmetics').select('slot,is_active,expires_at,cosmetic_catalog!user_equipped_cosmetics_cosmetic_id_fkey(asset_url,animation_key)').eq('user_id', id).eq('is_active', true).or('expires_at.is.null,expires_at.gt.${DateTime.now().toUtc().toIso8601String()}'),
      ]);
      final p = result[0];
      final d = result[1];
      final equippedRows = List<Map<String, dynamic>>.from(result[2] as List);
      for (final equipped in equippedRows) {
        final catalog = Map<String, dynamic>.from(equipped['cosmetic_catalog'] as Map? ?? {});
        if (equipped['slot'] == 'frame') {
          adminFrameActive = true;
          frameAssetUrl = catalog['asset_url']?.toString();
          frameAnimationKey = catalog['animation_key']?.toString();
        } else if (equipped['slot'] == 'banner' || equipped['slot'] == 'profile_card') {
          bannerAssetUrl = catalog['asset_url']?.toString();
        }
      }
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
      if (bannerAssetUrl != null && bannerAssetUrl!.isNotEmpty)
        ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.network(bannerAssetUrl!, height: 150, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink())),
      Container(
        margin: const EdgeInsets.only(bottom: 18),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFF35204C), Color(0xFF171020), Color(0xFF100B17)]),
          border: Border.all(color: const Color(0xFF9B6BFF).withOpacity(.34)),
        ),
        child: Center(child: Column(children: [
        Stack(alignment: Alignment.bottomRight, children: [
          if (adminFrameActive && (frameAnimationKey != 'admin_3d_frame_loop' || isOfficialAdmin))
            Nativa6CosmeticFrame(
              size: 144,
              assetUrl: frameAssetUrl,
              animationKey: frameAnimationKey,
              child: CircleAvatar(
                backgroundColor: const Color(0xFF171020),
                backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl!),
                child: avatarUrl == null ? const Icon(Icons.person, size: 42, color: Colors.white) : null,
              ),
            )
          else
            CircleAvatar(radius: 52, backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl!),
              child: avatarUrl == null ? const Icon(Icons.person, size: 50) : null),
          IconButton.filled(onPressed: uploading ? null : photoOptions,
            icon: uploading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.camera_alt)),
        ]),
        Text(age == null ? 'Complete sua data de nascimento' : age.toString() + ' anos'),
      if (publicId != null)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            SelectableText('$publicId', style: const TextStyle(fontWeight: FontWeight.bold)),
            IconButton(tooltip: 'Copiar ID', visualDensity: VisualDensity.compact,
              onPressed: () { Clipboard.setData(ClipboardData(text: publicId.toString())); notice('ID copiado.'); },
              icon: const Icon(Icons.copy, size: 17)),
          ]),
        const Text('Sua data de nascimento não é exibida publicamente.', style: TextStyle(color: Colors.white60, fontSize: 11)),
        ])),
      ),
      const SizedBox(height: 4),
      TextField(controller: displayName, maxLength: 60, decoration: const InputDecoration(labelText: 'Nome de exibição')),
      TextField(controller: username, maxLength: 24, decoration: const InputDecoration(labelText: 'Nome de usuário')),
      OutlinedButton.icon(onPressed: null, icon: const Icon(Icons.calendar_month), label: Text(dateText)),
      const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Data de nascimento e idade não podem ser alteradas após o cadastro.', style: TextStyle(color: Colors.white54, fontSize: 11))),
      DropdownButtonFormField<String>(initialValue: gender.isEmpty ? null : gender,
        decoration: const InputDecoration(labelText: 'Sexo'),
        items: const [
          DropdownMenuItem(value: 'Feminino', child: Text('Feminino')),
          DropdownMenuItem(value: 'Masculino', child: Text('Masculino')),
          DropdownMenuItem(value: 'Outro', child: Text('Outro')),
          DropdownMenuItem(value: 'Não informar', child: Text('Prefiro não informar')),
        ], onChanged: (v) => setState(() => gender = v ?? '')),
      TextField(controller: country, readOnly: true, decoration: const InputDecoration(labelText: 'País', helperText: 'O país fica fixo após o cadastro.')),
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
      Card(child: ListTile(
        leading: const Icon(Icons.account_balance_wallet_outlined, color: Color(0xFFB78BFF)),
        title: const Text('Carteira'),
        subtitle: const Text('Saldo de moedas, diamantes e movimentações'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Nativa6WalletPage())),
      )),
      Card(child: ListTile(
        leading: const Icon(Icons.diamond_outlined, color: Color(0xFFB78BFF)),
        title: const Text('Renda'),
        subtitle: const Text('Diamantes recebidos e histórico de ganhos'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Nativa6EarningsPage())),
      )),
      Card(child: ListTile(
        leading: const Icon(Icons.policy_outlined, color: Color(0xFFB78BFF)),
        title: const Text('Políticas'),
        subtitle: const Text('Regras, privacidade e medidas de moderação'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Nativa6PoliciesPage())),
      )),
      if (isOfficialAdmin)
        Card(child: ListTile(
          leading: const Icon(Icons.admin_panel_settings, color: Color(0xFFB78BFF)),
          title: const Text('Painel administrativo'),
          subtitle: const Text('Acesso exclusivo do administrador oficial'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Nativa6AdminPage())),
        )),
    ]);
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      return const Scaffold(body: Center(child: Text('Entre novamente para visualizar seu perfil.')));
    }
    return PublicProfilePage(userId: userId, embedded: true);
  }
}

class PublicProfilePage extends StatefulWidget {
  const PublicProfilePage({super.key, required this.userId, this.embedded = false});
  final String userId;
  final bool embedded;

  @override
  State<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage> {
  final db = Supabase.instance.client;
  final social = Nativa6SocialService();
  late Future<dynamic> profileFuture;
  late Future<List<Map<String, dynamic>>> postsFuture;
  late Future<List<Map<String, dynamic>>> photosFuture;
  bool following = false;
  bool friends = false;
  bool actionBusy = false;
  int followersCount = 0;
  int followingCount = 0;
  bool publicFrameActive = false;
  String? publicFrameAssetUrl;
  String? publicFrameAnimationKey;
  String? publicBannerAssetUrl;

  bool get isSelf => db.auth.currentUser?.id == widget.userId;

  @override
  void initState() {
    super.initState();
    profileFuture = db.rpc('get_public_profile', params: {'p_user_id': widget.userId});
    postsFuture = db.from('posts')
        .select('id,content,media_url,created_at,post_likes(count)')
        .eq('author_id', widget.userId)
        .order('created_at', ascending: false)
        .limit(30)
        .then((rows) => List<Map<String, dynamic>>.from(rows));
    photosFuture = db.from('profile_photos')
        .select('id,photo_url,caption')
        .eq('user_id', widget.userId)
        .order('sort_order')
        .order('created_at', ascending: false)
        .limit(20)
        .then((rows) => List<Map<String, dynamic>>.from(rows));
    loadSocialState();
    loadPublicCosmetics();
    if (!isSelf) {
      social.registerProfileVisit(widget.userId).catchError((_) {});
    }
  }

  Future<void> loadPublicCosmetics() async {
    try {
      final rows = await db.from('user_equipped_cosmetics')
          .select('slot,expires_at,cosmetic_catalog!user_equipped_cosmetics_cosmetic_id_fkey(asset_url,animation_key)')
          .eq('user_id', widget.userId)
          .eq('is_active', true)
          .or('expires_at.is.null,expires_at.gt.${DateTime.now().toUtc().toIso8601String()}');
      for (final row in List<Map<String, dynamic>>.from(rows)) {
        final catalog = Map<String, dynamic>.from(row['cosmetic_catalog'] as Map? ?? {});
        if (row['slot'] == 'frame') {
          publicFrameActive = true;
          publicFrameAssetUrl = catalog['asset_url']?.toString();
          publicFrameAnimationKey = catalog['animation_key']?.toString();
        } else if (row['slot'] == 'banner' || row['slot'] == 'profile_card') {
          publicBannerAssetUrl = catalog['asset_url']?.toString();
        }
      }
      if (mounted) setState(() {});
    } catch (_) {
      // Perfil continua disponível mesmo quando não há acessórios ativos.
    }
  }

  Future<void> loadSocialState() async {
    final myId = db.auth.currentUser?.id;
    if (myId == null) return;
    try {
      final followerRows = await db.from('follows')
          .select('follower_id').eq('following_id', widget.userId);
      final followingRows = await db.from('follows')
          .select('following_id').eq('follower_id', widget.userId);
      final ownFollow = isSelf ? null : await db.from('follows')
          .select('follower_id')
          .eq('follower_id', myId)
          .eq('following_id', widget.userId)
          .maybeSingle();
      final friendship = isSelf ? null : await db.from('friendships')
          .select('friend_id')
          .eq('user_id', myId)
          .eq('friend_id', widget.userId)
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        followersCount = followerRows.length;
        followingCount = followingRows.length;
        following = ownFollow != null;
        friends = friendship != null;
      });
    } catch (_) {}
  }

  Future<void> _openProfilePeople(String title, bool showFollowers) async {
    try {
      final rows = showFollowers
          ? await social.followersOf(widget.userId)
          : await social.followingOf(widget.userId);
      if (!mounted) return;
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFF171020),
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .65,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('$title (${rows.length})',
                    style: Theme.of(sheetContext).textTheme.titleLarge),
              ),
              const Divider(height: 1),
              Expanded(
                child: rows.isEmpty
                    ? const Center(child: Text('Nenhuma pessoa por aqui.'))
                    : ListView.builder(
                        itemCount: rows.length,
                        itemBuilder: (_, index) {
                          final row = rows[index];
                          final key = showFollowers ? 'profiles' : 'profiles';
                          final person = Map<String, dynamic>.from(row[key] as Map? ?? {});
                          final avatar = person['avatar_url']?.toString();
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundImage: avatar == null || avatar.isEmpty ? null : NetworkImage(avatar),
                              child: avatar == null || avatar.isEmpty ? const Icon(Icons.person) : null,
                            ),
                            title: Text((person['display_name'] ?? person['username'] ?? 'Pessoa').toString()),
                            subtitle: Text('ID Nativa6: ${person['public_id'] ?? '—'}'),
                            onTap: () {
                              final id = person['id']?.toString();
                              if (id == null) return;
                              Navigator.pop(sheetContext);
                              Navigator.push(context, MaterialPageRoute(
                                builder: (_) => PublicProfilePage(userId: id),
                              ));
                            },
                          );
                        },
                      ),
              ),
            ]),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível carregar $title: $e')),
        );
      }
    }
  }

  Future<void> _openVisitors() async {
    try {
      final rows = await social.profileVisitors();
      if (!mounted) return;
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFF171020),
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .65,
            child: Column(children: [
              Padding(padding: const EdgeInsets.all(16),
                child: Text('Visitantes recentes (${rows.length})',
                  style: Theme.of(sheetContext).textTheme.titleLarge)),
              const Divider(height: 1),
              Expanded(child: rows.isEmpty
                ? const Center(child: Text('Ainda não há visitantes.'))
                : ListView(children: rows.map((row) {
                    final person = Map<String, dynamic>.from(row['profiles'] as Map? ?? {});
                    return ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                      title: Text((person['display_name'] ?? person['username'] ?? 'Pessoa').toString()),
                      subtitle: Text('ID Nativa6: ${person['public_id'] ?? '—'}'),
                      onTap: () {
                        final id = person['id']?.toString();
                        if (id == null) return;
                        Navigator.pop(sheetContext);
                        Navigator.push(context, MaterialPageRoute(
                          builder: (_) => PublicProfilePage(userId: id),
                        ));
                      },
                    );
                  }).toList())),
            ]),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível carregar visitantes: $e')),
        );
      }
    }
  }

  Future<void> toggleFollow() async {
    final myId = db.auth.currentUser?.id;
    if (myId == null || actionBusy) return;
    setState(() => actionBusy = true);
    try {
      if (following) {
        await db.from('follows').delete()
            .eq('follower_id', myId).eq('following_id', widget.userId);
        if (mounted) {
          setState(() {
            following = false;
            followersCount = (followersCount - 1).clamp(0, 1 << 30).toInt();
          });
        }
      } else {
        await db.from('follows').insert({
          'follower_id': myId,
          'following_id': widget.userId,
        });
        if (mounted) {
          setState(() {
            following = true;
            followersCount++;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível atualizar o seguimento: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  }

  Future<void> addFriend() async {
    if (actionBusy || friends) return;
    setState(() => actionBusy = true);
    try {
      await social.sendFriendRequest(widget.userId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Solicitação de amizade enviada.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível enviar a solicitação: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  }

  Future<void> openMessage() async {
    if (actionBusy) return;
    setState(() => actionBusy = true);
    try {
      final conversationId = await social.openConversation(widget.userId);
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(
        builder: (_) => DirectChatPage(
          conversationId: conversationId,
          title: 'Conversa privada',
          service: social,
        ),
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível abrir a DM: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.embedded ? null : AppBar(title: const Text('Perfil')),
    body: FutureBuilder<dynamic>(
      future: profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Center(child: Text('Não foi possível abrir o perfil: ${snapshot.error ?? 'indisponível'}'));
        }
        final rows = snapshot.data;
        if (rows is! List || rows.isEmpty) {
          return const Center(child: Text('Perfil indisponível ou privado.'));
        }
        final p = Map<String, dynamic>.from(rows.first as Map);
        final avatar = p['avatar_url']?.toString();
        final interests = p['interests'] is List ? (p['interests'] as List).join(' • ') : '';
        final languages = p['languages'] is List ? (p['languages'] as List).join(', ') : '';
        final registered = DateTime.tryParse(p['created_at']?.toString() ?? '')?.toLocal();
        final publicIdFuture = db.from('profiles').select('public_id,is_verified')
            .eq('id', widget.userId).maybeSingle();

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            SizedBox(
              height: 112,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (publicBannerAssetUrl != null && publicBannerAssetUrl!.isNotEmpty)
                    Image.network(publicBannerAssetUrl!, fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink()),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xAA241638), Color(0x885A348B), Color(0xAA171020)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (publicFrameActive)
                      Nativa6CosmeticFrame(
                        size: 150,
                        assetUrl: publicFrameAssetUrl,
                        animationKey: publicFrameAnimationKey,
                        child: CircleAvatar(
                          radius: 54,
                          backgroundColor: const Color(0xFF21182D),
                          backgroundImage: avatar == null ? null : NetworkImage(avatar),
                          child: avatar == null ? const Icon(Icons.person, size: 52) : null,
                        ),
                      )
                    else
                      CircleAvatar(
                        radius: 54,
                        backgroundColor: const Color(0xFF21182D),
                        backgroundImage: avatar == null ? null : NetworkImage(avatar),
                        child: avatar == null ? const Icon(Icons.person, size: 52) : null,
                      ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            p['display_name']?.toString() ?? 'Usuário Nativa6',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        if (p['is_verified'] == true)
                          const Icon(Icons.verified, color: Color(0xFFB78BFF)),
                      ],
                    ),
                    Text('@${p['username'] ?? ''}', style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    FutureBuilder<dynamic>(
                      future: publicIdFuture,
                      builder: (context, idSnapshot) {
                        final id = (idSnapshot.data?['public_id'] as num?)?.toInt();
                        return id == null ? const SizedBox.shrink() : Row(mainAxisSize: MainAxisSize.min, children: [
                          SelectableText('$id', style: const TextStyle(fontWeight: FontWeight.w600)),
                          IconButton(tooltip: 'Copiar ID', visualDensity: VisualDensity.compact,
                            onPressed: () { Clipboard.setData(ClipboardData(text: id.toString())); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ID copiado.'))); },
                            icon: const Icon(Icons.copy, size: 16)),
                        ]);
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: InkWell(
                          onTap: () => _openProfilePeople('Seguidores', true),
                          child: _ProfileMetric(value: followersCount, label: 'Seguidores'),
                        )),
                        Expanded(child: InkWell(
                          onTap: () => _openProfilePeople('Seguindo', false),
                          child: _ProfileMetric(value: followingCount, label: 'Seguindo'),
                        )),
                        Expanded(
                          child: FutureBuilder<List<Map<String, dynamic>>>(
                            future: postsFuture,
                            builder: (context, s) => _ProfileMetric(
                              value: s.data?.length ?? 0,
                              label: 'Publicações',
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (isSelf) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _openVisitors,
                          icon: const Icon(Icons.visibility_outlined),
                          label: const Text('Ver visitantes do perfil'),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => Scaffold(
                                appBar: AppBar(title: const Text('Editar perfil')),
                                body: const EditProfilePage(),
                              ),
                            )),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Editar perfil'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => const CosmeticsBagPage(),
                            )),
                            icon: const Icon(Icons.auto_awesome),
                            label: const Text('Acessórios'),
                          ),
                        ),
                      ]),
                    ] else ...[
                      const SizedBox(height: 16),
                      Row(children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: actionBusy ? null : toggleFollow,
                            icon: Icon(following ? Icons.person_remove : Icons.person_add_alt_1),
                            label: Text(following ? 'Seguindo' : 'Seguir'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: actionBusy ? null : addFriend,
                            icon: Icon(friends ? Icons.people : Icons.person_add),
                            label: Text(friends ? 'Amigos' : 'Adicionar'),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: actionBusy ? null : openMessage,
                          icon: const Icon(Icons.chat_bubble_outline),
                          label: const Text('Enviar mensagem'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: actionBusy ? null : () => Navigator.push(context, MaterialPageRoute(
                            builder: (_) => GiftShopPage(
                              receiverId: widget.userId,
                              receiverName: p['display_name']?.toString() ?? 'Pessoa',
                            ),
                          )),
                          icon: const Icon(Icons.card_giftcard),
                          label: const Text('Enviar presente'),
                        ),
                      ),
                    ],
                    if ((p['bio'] ?? '').toString().isNotEmpty)
                      _ProfileSection(title: 'Apresentação', child: Text(p['bio'].toString())),
                    _ProfileSection(
                      title: 'Sobre mim',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if ((p['country'] ?? '').toString().isNotEmpty)
                            _ProfileInfoRow(icon: Icons.flag_outlined, label: 'País', value: p['country'].toString()),
                          if ((p['gender'] ?? '').toString().isNotEmpty)
                            _ProfileInfoRow(icon: Icons.person_outline, label: 'Sexo', value: p['gender'].toString()),
                          if ((p['city'] ?? '').toString().isNotEmpty)
                            _ProfileInfoRow(icon: Icons.location_on_outlined, label: 'Cidade', value: p['city'].toString()),
                          if (interests.isNotEmpty)
                            _ProfileInfoRow(icon: Icons.interests_outlined, label: 'Interesses', value: interests),
                          if (languages.isNotEmpty)
                            _ProfileInfoRow(icon: Icons.language, label: 'Idiomas', value: languages),
                          if ((p['relationship_status'] ?? '').toString().isNotEmpty)
                            _ProfileInfoRow(icon: Icons.favorite_border, label: 'Estado civil', value: p['relationship_status'].toString()),
                          if (registered != null)
                            _ProfileInfoRow(
                              icon: Icons.calendar_month_outlined,
                              label: 'No Nativa6 desde',
                              value: '${registered.day.toString().padLeft(2, '0')}/${registered.month.toString().padLeft(2, '0')}/${registered.year}',
                            ),
                        ],
                      ),
                    ),
                    _ProfileSection(
                      title: 'Fotos',
                      child: FutureBuilder<List<Map<String, dynamic>>>(
                        future: photosFuture,
                        builder: (context, s) {
                          if (s.hasError) { return Text('Não foi possível carregar as fotos: ${s.error}'); }
                          final photos = s.data ?? [];
                          if (photos.isEmpty) { return const Text('Nenhuma foto adicional.'); }
                          return SizedBox(
                            height: 118,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: photos.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 8),
                              itemBuilder: (context, index) => ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(
                                  photos[index]['photo_url'].toString(),
                                  width: 112,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const SizedBox(
                                    width: 112,
                                    child: Icon(Icons.broken_image_outlined),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    _ProfileSection(
                      title: 'Publicações',
                      child: FutureBuilder<List<Map<String, dynamic>>>(
                        future: postsFuture,
                        builder: (context, s) {
                          if (s.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          if (s.hasError) { return Text('Não foi possível carregar publicações: ${s.error}'); }
                          final posts = s.data ?? [];
                          if (posts.isEmpty) { return const Text('Ainda não há publicações.'); }
                          return Column(
                            children: posts.map((post) => Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if ((post['content'] ?? '').toString().isNotEmpty)
                                      Text(post['content'].toString()),
                                    if ((post['media_url'] ?? '').toString().isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(12),
                                          child: Image.network(
                                            post['media_url'].toString(),
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) => const Text('Foto indisponível.'),
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 6),
                                    Text('${((post['post_likes'] as List?)?.isNotEmpty == true ? ((post['post_likes'] as List).first['count'] ?? 0) : 0)} curtidas'),
                                  ],
                                ),
                              ),
                            )).toList(),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _ProfileMetric extends StatelessWidget {
  const _ProfileMetric({required this.value, required this.label});
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(value.toString(), style: Theme.of(context).textTheme.titleLarge),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _ProfileSection extends StatelessWidget {
  const _ProfileSection({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 16),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          child,
        ],
      ),
    ),
  );
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: const Color(0xFFB78BFF)),
        const SizedBox(width: 10),
        Text('$label: ', style: const TextStyle(fontWeight: FontWeight.w600)),
        Expanded(child: Text(value)),
      ],
    ),
  );
}
