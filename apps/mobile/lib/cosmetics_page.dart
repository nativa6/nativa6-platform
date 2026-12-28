// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'admin_frame.dart';
import 'cosmetic_frame.dart';

const _violet = Color(0xFF9B6BFF);

class CosmeticsBagPage extends StatefulWidget {
  const CosmeticsBagPage({super.key});
  @override
  State<CosmeticsBagPage> createState() => _CosmeticsBagPageState();
}

class _CosmeticsBagPageState extends State<CosmeticsBagPage> {
  final db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> future;
  String? busyId;

  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<List<Map<String, dynamic>>> load() async {
    final userId = db.auth.currentUser!.id;
    final rows = await db.from('user_cosmetics')
        .select('quantity, cosmetic_catalog(id,name,slot,description,asset_url,animation_key,metadata,is_active)')
        .eq('user_id', userId);
    final equipped = await db.from('user_equipped_cosmetics')
        .select('slot,cosmetic_id,is_active')
        .eq('user_id', userId);
    final active = <String, Map<String, dynamic>>{
      for (final item in equipped)
        item['slot'].toString(): Map<String, dynamic>.from(item),
    };
    return List<Map<String, dynamic>>.from(rows).map((row) {
      final item = Map<String, dynamic>.from(row['cosmetic_catalog'] as Map);
      item['quantity'] = row['quantity'];
      item['equipped'] = active[item['slot']]?['cosmetic_id'] == item['id'] &&
          active[item['slot']]?['is_active'] == true;
      return item;
    }).toList();
  }

  Future<void> toggle(Map<String, dynamic> item) async {
    final id = item['id'].toString();
    final slot = item['slot'].toString();
    setState(() => busyId = id);
    try {
      final userId = db.auth.currentUser!.id;
      final current = await db.from('user_equipped_cosmetics')
          .select('cosmetic_id,is_active')
          .eq('user_id', userId).eq('slot', slot).maybeSingle();
      if (current != null && current['cosmetic_id'] == id && current['is_active'] == true) {
        await db.from('user_equipped_cosmetics').update({
          'is_active': false, 'updated_at': DateTime.now().toUtc().toIso8601String(),
        }).eq('user_id', userId).eq('slot', slot);
      } else {
        await db.from('user_equipped_cosmetics').upsert({
          'user_id': userId, 'slot': slot, 'cosmetic_id': id, 'is_active': true,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }, onConflict: 'user_id,slot');
      }
      if (mounted) {
        setState(() { future = load(); });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(item['equipped'] == true ? 'Acessório desativado.' : 'Acessório ativado.'),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível atualizar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Minha bolsa')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) return Center(child: Text('Erro ao carregar bolsa: ${snapshot.error}'));
        final items = snapshot.data ?? [];
        if (items.isEmpty) return const Center(child: Text('Sua bolsa está vazia.'));
        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('ACESSÓRIOS', style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          for (final item in items)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (item['asset_url'] != null &&
                      item['asset_url'].toString().trim().isNotEmpty) ...[
                    Center(
                      child: item['slot'] == 'frame'
                        ? Nativa6CosmeticFrame(
                            size: 176,
                            assetUrl: item['asset_url'].toString(),
                            animationKey: item['animation_key']?.toString(),
                            child: const CircleAvatar(
                              radius: 43,
                              backgroundColor: Color(0xFF21172E),
                              child: Icon(Icons.person, size: 42, color: Colors.white70),
                            ),
                          )
                        : Image.network(
                            item['asset_url'].toString(),
                            height: 180,
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                            filterQuality: FilterQuality.high,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.broken_image_outlined, size: 64, color: _violet,
                            ),
                          ),
                    ),
                  ] else if (item['animation_key'] == 'admin_3d_frame_loop') ...[
                    Center(child: Nativa6AdminFrame(
                      size: 180,
                      child: Container(
                        color: const Color(0xFF171020),
                        alignment: Alignment.center,
                        child: const Icon(Icons.shield_moon, size: 48, color: Color(0xFFE7D2FF)),
                      ),
                    )),
                  ] else ...[
                    const Icon(Icons.auto_awesome, size: 48, color: _violet),
                  ],
                  const SizedBox(height: 10),
                  Text(item['name'].toString(), style: Theme.of(context).textTheme.titleMedium),
                  Text(item['description']?.toString() ?? ''),
                  if (item['slot'] == 'entry_effect') ...[
                    const SizedBox(height: 6),
                    const Text(
                      'Quando você entrar em uma sala de voz, a animação será exibida para os participantes com seu nome.',
                      style: TextStyle(color: Color(0xFFD7B7FF), fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text('Quantidade: ${item['quantity']}'),
                  FilledButton.tonal(
                    onPressed: busyId == item['id'].toString() ? null : () => toggle(item),
                    child: busyId == item['id'].toString()
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(item['equipped'] == true ? 'Desativar' : 'Ativar'),
                  ),
                ]),
              ),
            ),
        ]);
      },
    ),
  );
}

class Nativa6AdminPage extends StatefulWidget {
  const Nativa6AdminPage({super.key});
  @override
  State<Nativa6AdminPage> createState() => _Nativa6AdminPageState();
}

class _Nativa6AdminPageState extends State<Nativa6AdminPage> {
  final db = Supabase.instance.client;
  final picker = ImagePicker();
  bool loading = true;
  List<Map<String, dynamic>> cosmetics = [];
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final me = await db.from('profiles').select('public_id,role')
          .eq('id', db.auth.currentUser!.id).maybeSingle();
      if (me == null || me['public_id'] != 1 || me['role'] != 'admin') {
        throw Exception('Acesso restrito ao administrador oficial.');
      }
      final rows = await db.from('cosmetic_catalog')
          .select('id,name,slot,description,is_active,animation_key,asset_url')
          .order('created_at', ascending: false);
      cosmetics = List<Map<String, dynamic>>.from(rows);
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> publishNewCosmetic() async {
    final messenger = ScaffoldMessenger.of(context);
    final name = TextEditingController();
    final description = TextEditingController();
    final animationKey = TextEditingController();
    String slot = 'frame';
    bool grantToAll = true;
    bool saving = false;
    XFile? selectedFile;

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Publicar recurso na bolsa'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: name, maxLength: 80, decoration: const InputDecoration(labelText: 'Nome do recurso')),
                  TextField(controller: description, maxLines: 2, decoration: const InputDecoration(labelText: 'Descrição')),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: slot,
                    decoration: const InputDecoration(labelText: 'Categoria'),
                    items: const [
                      DropdownMenuItem(value: 'frame', child: Text('Moldura')),
                      DropdownMenuItem(value: 'entry_effect', child: Text('Efeito de entrada')),
                      DropdownMenuItem(value: 'banner', child: Text('Banner de perfil')),
                      DropdownMenuItem(value: 'profile_badge', child: Text('Emblema de perfil')),
                    ],
                    onChanged: saving ? null : (value) => setDialogState(() => slot = value ?? 'frame'),
                  ),
                  TextField(controller: animationKey, decoration: const InputDecoration(labelText: 'Chave de animação (opcional)')),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Entregar a todos os usuários'),
                    subtitle: const Text('O recurso aparecerá automaticamente na bolsa deles.'),
                    value: grantToAll,
                    onChanged: saving ? null : (value) => setDialogState(() => grantToAll = value),
                  ),
                  OutlinedButton.icon(
                    onPressed: saving ? null : () async {
                      final file = await picker.pickMedia();
                      if (file != null) setDialogState(() => selectedFile = file);
                    },
                    icon: const Icon(Icons.image_outlined),
                    label: Text(selectedFile?.name ?? 'Escolher imagem ou GIF'),
                  ),
                  const Text('PNG, JPG, WEBP ou GIF • até 10 MB', style: TextStyle(fontSize: 11, color: Colors.white60)),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: saving || selectedFile == null ? null : () async {
                  if (name.text.trim().isEmpty) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(content: Text('Informe o nome do recurso.')),
                    );
                    return;
                  }
                  setDialogState(() => saving = true);
                  String? uploadedPath;
                  try {
                    final bytes = await selectedFile!.readAsBytes();
                    if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
                      throw Exception('O arquivo precisa ter até 10 MB.');
                    }
                    final extension = selectedFile!.name.split('.').last.toLowerCase();
                    const allowed = ['png', 'jpg', 'jpeg', 'webp', 'gif'];
                    if (!allowed.contains(extension)) {
                      throw Exception('Formato não permitido. Use PNG, JPG, WEBP ou GIF.');
                    }
                    final contentType = switch (extension) {
                      'png' => 'image/png',
                      'webp' => 'image/webp',
                      'gif' => 'image/gif',
                      _ => 'image/jpeg',
                    };
                    final path = 'catalog/${db.auth.currentUser!.id}/${DateTime.now().microsecondsSinceEpoch}.$extension';
                    await db.storage.from('cosmetics').uploadBinary(
                      path,
                      bytes,
                      fileOptions: FileOptions(contentType: contentType, upsert: false),
                    );
                    uploadedPath = path;
                    final assetUrl = db.storage.from('cosmetics').getPublicUrl(path);
                    await db.rpc('publish_cosmetic', params: {
                      'p_name': name.text.trim(),
                      'p_slot': slot,
                      'p_description': description.text.trim(),
                      'p_asset_url': assetUrl,
                      'p_animation_key': animationKey.text.trim().isEmpty ? null : animationKey.text.trim(),
                      'p_metadata': {'source': 'nativa6_admin_panel'},
                      'p_grant_to_all': grantToAll,
                    });
                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext);
                    if (mounted) {
                      setState(() => loading = true);
                      await load();
                      messenger.showSnackBar(
                        const SnackBar(content: Text('Recurso publicado e sincronizado com a bolsa.')),
                      );
                    }
                  } catch (e) {
                    if (uploadedPath != null) {
                      try { await db.storage.from('cosmetics').remove([uploadedPath]); } catch (_) {}
                    }
                    if (dialogContext.mounted) {
                      setDialogState(() => saving = false);
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(content: Text('Não foi possível publicar: $e')),
                      );
                    }
                  }
                },
                child: saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Publicar'),
              ),
            ],
          ),
        ),
      );
    } finally {
      name.dispose();
      description.dispose();
      animationKey.dispose();
    }
  }

  Future<void> replaceCosmeticAsset(Map<String, dynamic> item) async {
    try {
      final file = await picker.pickMedia();
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
        throw Exception('O arquivo precisa ter até 10 MB.');
      }
      final extension = file.name.split('.').last.toLowerCase();
      const allowed = ['png', 'jpg', 'jpeg', 'webp', 'gif'];
      if (!allowed.contains(extension)) {
        throw Exception('Formato não permitido. Use PNG, JPG, WEBP ou GIF.');
      }
      final contentType = switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/jpeg',
      };
      final path = 'catalog/${db.auth.currentUser!.id}/replacement_${item['id']}_${DateTime.now().microsecondsSinceEpoch}.$extension';
      await db.storage.from('cosmetics').uploadBinary(
        path, bytes,
        fileOptions: FileOptions(contentType: contentType, upsert: false),
      );
      final assetUrl = db.storage.from('cosmetics').getPublicUrl(path);
      await db.from('cosmetic_catalog').update({
        'asset_url': assetUrl,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', item['id']);
      if (!mounted) return;
      setState(() {
        item['asset_url'] = assetUrl;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imagem de "${item['name']}" atualizada.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível atualizar a imagem: $e')),
        );
      }
    }
  }

  Future<void> setCosmeticActive(Map<String, dynamic> item, bool value) async {
    try {
      await db.from('cosmetic_catalog').update({
        'is_active': value, 'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', item['id']);
      await db.from('admin_audit_log').insert({
        'actor_id': db.auth.currentUser!.id,
        'action': value ? 'cosmetic_enabled' : 'cosmetic_disabled',
        'details': {'cosmetic_id': item['id'], 'name': item['name']},
      });
      if (mounted) setState(() => item['is_active'] = value);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao alterar acessório: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Painel administrativo'), actions: [IconButton(tooltip: 'Publicar recurso', onPressed: publishNewCosmetic, icon: const Icon(Icons.add_photo_alternate_outlined))]),
    body: loading ? const Center(child: CircularProgressIndicator())
      : error != null ? Center(child: Text(error!))
      : ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: ListTile(
          leading: const Icon(Icons.verified_user, color: _violet),
          title: const Text('Administrador oficial'),
          subtitle: const Text('ID Nativa6: 1 • Única conta administrativa'),
        )),
        const SizedBox(height: 12),
        Text('Acessórios do aplicativo', style: Theme.of(context).textTheme.titleLarge),
        const Text('Ative ou desative itens do catálogo. A permissão é validada pelo Supabase.'),
        for (final item in cosmetics)
          SwitchListTile(
            secondary: IconButton(
              tooltip: 'Atualizar imagem ou GIF',
              onPressed: () => replaceCosmeticAsset(item),
              icon: const Icon(Icons.image_outlined, color: _violet),
            ),
            title: Text(item['name'].toString()),
            subtitle: Text('${item['slot']} • ${item['animation_key'] ?? 'sem animação configurada'}'),
            value: item['is_active'] == true,
            onChanged: (value) => setCosmeticActive(item, value),
          ),
      ]),
  );
}
