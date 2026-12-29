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
        .select('cosmetic_id,quantity,cosmetic_catalog(id,name,slot,description,asset_url,animation_key,metadata,is_active)')
        .eq('user_id', userId);
    final equipped = await db.from('user_equipped_cosmetics')
        .select('slot,cosmetic_id,is_active')
        .eq('user_id', userId);
    final active = <String, Map<String, dynamic>>{
      for (final item in equipped)
        item['slot'].toString(): Map<String, dynamic>.from(item),
    };
    return List<Map<String, dynamic>>.from(rows).map((row) {
      final catalog = row['cosmetic_catalog'];
      final item = catalog is Map
          ? Map<String, dynamic>.from(catalog)
          : <String, dynamic>{
              'id': row['cosmetic_id'],
              'name': 'Acessório indisponível',
              'slot': 'unknown',
              'description': 'Este item não está disponível no catálogo.',
              'asset_url': null,
              'animation_key': null,
              'is_active': false,
            };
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
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 22),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: MediaQuery.sizeOf(context).width >= 700 ? 3 : 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: .68,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            Widget preview;
            if (item['asset_url'] != null && item['asset_url'].toString().trim().isNotEmpty) {
              preview = item['slot'] == 'frame'
                  ? Nativa6CosmeticFrame(
                      size: 112,
                      assetUrl: item['asset_url'].toString(),
                      animationKey: item['animation_key']?.toString(),
                      child: const CircleAvatar(radius: 31, backgroundColor: Color(0xFF21172E),
                        child: Icon(Icons.person, size: 30, color: Colors.white70)),
                    )
                  : Image.network(item['asset_url'].toString(), height: 112, fit: BoxFit.contain,
                      gaplessPlayback: true, filterQuality: FilterQuality.high,
                      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, size: 48, color: _violet));
            } else if (item['animation_key'] == 'admin_3d_frame_loop') {
              preview = Nativa6AdminFrame(size: 116,
                child: const CircleAvatar(radius: 31, backgroundColor: Color(0xFF171020),
                  child: Icon(Icons.shield_moon, size: 30, color: Color(0xFFE7D2FF))));
            } else {
              preview = const Icon(Icons.auto_awesome, size: 48, color: _violet);
            }
            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: const Color(0xFF171020),
                border: Border.all(color: (item['equipped'] == true ? _violet : Colors.white)
                    .withValues(alpha: item['equipped'] == true ? .55 : .08)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(11),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: Center(child: preview)),
                  const SizedBox(height: 5),
                  Text(item['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  Text(item['description']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white60, fontSize: 10)),
                  const SizedBox(height: 5),
                  Text('Qtd. ${item['quantity']}', style: const TextStyle(color: Color(0xFFD7B7FF), fontSize: 10)),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Icon(
                        item['equipped'] == true ? Icons.check_circle : Icons.radio_button_unchecked,
                        size: 14,
                        color: item['equipped'] == true ? const Color(0xFFB78AFF) : Colors.white54,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          item['equipped'] == true ? 'Equipado' : 'Desequipado',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: item['equipped'] == true ? const Color(0xFFD7B7FF) : Colors.white70,
                          ),
                        ),
                      ),
                      if (item['is_active'] != true)
                        const Text('Indisponível', style: TextStyle(fontSize: 9, color: Colors.orangeAccent)),
                    ],
                  ),
                  const SizedBox(height: 5),
                  SizedBox(height: 38, child: FilledButton.tonal(
                    onPressed: busyId == item['id'].toString() ||
                            (item['is_active'] != true && item['equipped'] != true)
                        ? null
                        : () => toggle(item),
                    child: busyId == item['id'].toString()
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(item['equipped'] == true ? 'Desequipar' : 'Equipar', style: const TextStyle(fontSize: 11)),
                  )),
                ]),
              ),
            );
          },
        );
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
    final targetPublicId = TextEditingController();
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
                    subtitle: const Text('Desative para enviar somente ao usuário informado abaixo.'),
                    value: grantToAll,
                    onChanged: saving ? null : (value) => setDialogState(() => grantToAll = value),
                  ),
                  if (!grantToAll)
                    TextField(
                      controller: targetPublicId,
                      enabled: !saving,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'ID do usuário que receberá o item',
                        hintText: 'Digite o ID numérico',
                        prefixIcon: Icon(Icons.person_search_outlined),
                      ),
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
                  final targetId = int.tryParse(targetPublicId.text.trim());
                  if (!grantToAll && (targetId == null || targetId <= 0)) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(content: Text('Informe um ID numérico válido para o usuário.')),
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
                    await db.rpc('publish_cosmetic_for_user', params: {
                      'p_name': name.text.trim(),
                      'p_slot': slot,
                      'p_description': description.text.trim(),
                      'p_asset_url': assetUrl,
                      'p_animation_key': animationKey.text.trim().isEmpty ? null : animationKey.text.trim(),
                      'p_metadata': {'source': 'nativa6_admin_panel'},
                      'p_grant_to_all': grantToAll,
                      'p_target_public_id': grantToAll ? null : targetId,
                    });
                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext);
                    if (mounted) {
                      setState(() => loading = true);
                      await load();
                      messenger.showSnackBar(
                        SnackBar(content: Text(grantToAll
                          ? 'Recurso publicado e entregue a todos os usuários.'
                          : 'Recurso publicado e enviado para a bolsa do ID $targetId.')),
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
      targetPublicId.dispose();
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

  Future<void> grantCosmeticToAll(Map<String, dynamic> item) async {
    try {
      final result = await db.rpc('grant_cosmetic_to_all', params: {
        'p_cosmetic_id': item['id'],
      });
      final count = result is num ? result.toInt() : 0;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(
            count > 0
                ? 'Acessório entregue a $count contas. Novos usuários também receberão esse item.'
                : 'As contas já possuíam esse acessório. Novos usuários também receberão esse item.',
          )),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível distribuir o acessório: $e')),
        );
      }
    }
  }

  Future<void> grantCosmeticToUser(Map<String, dynamic> item) async {
    final targetIdController = TextEditingController();
    try {
      final targetId = await showDialog<int>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Enviar acessório para um usuário'),
          content: TextField(
            controller: targetIdController,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'ID do usuário',
              hintText: 'Digite o ID numérico',
              prefixIcon: Icon(Icons.person_search_outlined),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final id = int.tryParse(targetIdController.text.trim());
                if (id == null || id <= 0) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(content: Text('Informe um ID numérico válido.')),
                  );
                  return;
                }
                Navigator.pop(dialogContext, id);
              },
              child: const Text('Continuar'),
            ),
          ],
        ),
      );
      if (targetId == null) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Confirmar envio'),
          content: Text('Enviar "' + item['name'].toString() + '" para a bolsa do usuário ID $targetId?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Enviar acessório'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;

      await db.rpc('grant_cosmetic_to_user', params: {
        'p_cosmetic_id': item['id'],
        'p_target_public_id': targetId,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Acessório enviado para a bolsa do usuário ID $targetId.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível enviar o acessório: $e')),
        );
      }
    } finally {
      targetIdController.dispose();
    }
  }

  Future<void> deleteCosmetic(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir acessório de todos?'),
        content: Text(
          'O item "${item['name']}" será removido do catálogo, da bolsa e dos equipamentos de todos os usuários. Essa ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Excluir de todos'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final assetUrl = await db.rpc('delete_cosmetic_from_platform', params: {
        'p_cosmetic_id': item['id'],
      });

      var assetRemoved = true;
      final url = assetUrl?.toString() ?? '';
      const marker = '/storage/v1/object/public/cosmetics/';
      if (url.contains(marker)) {
        final path = Uri.decodeComponent(url.split(marker).last);
        try {
          await db.storage.from('cosmetics').remove([path]);
        } catch (_) {
          assetRemoved = false;
        }
      }

      if (!mounted) return;
      setState(() => cosmetics.removeWhere((entry) => entry['id'] == item['id']));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(assetRemoved
              ? 'Acessório removido do servidor e das bolsas de todos os usuários.'
              : 'Acessório removido do catálogo e das bolsas. O arquivo de imagem permaneceu no armazenamento e precisa de limpeza.'),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível excluir o acessório: $e')),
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
          subtitle: const Text('ID: 1 • Única conta administrativa'),
        )),
        Card(
          child: ListTile(
            leading: const Icon(Icons.account_balance_wallet_outlined, color: Color(0xFFFFC857)),
            title: const Text('Gerenciar saldo de usuários'),
            subtitle: const Text('Depositar ou remover moedas e diamantes pelo ID'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => const Nativa6AdminWalletPage(),
            )),
          ),
        ),
        const SizedBox(height: 12),
        Text('Acessórios do aplicativo', style: Theme.of(context).textTheme.titleLarge),
        const Text('Ative ou desative itens do catálogo. A permissão é validada pelo Supabase.'),
        for (final item in cosmetics)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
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
                  Padding(
                    padding: const EdgeInsets.only(right: 10, bottom: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: item['is_active'] == true
                              ? () => grantCosmeticToUser(item)
                              : null,
                          icon: const Icon(Icons.person_add_alt_1, size: 18),
                          label: const Text('Enviar por ID'),
                        ),
                        TextButton.icon(
                          onPressed: item['is_active'] == true
                              ? () => grantCosmeticToAll(item)
                              : null,
                          icon: const Icon(Icons.card_giftcard, size: 18),
                          label: const Text('Entregar a todos'),
                        ),
                        IconButton(
                          tooltip: 'Excluir de todos os usuários',
                          onPressed: () => deleteCosmetic(item),
                          color: Colors.redAccent,
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ]),
  );
}


class Nativa6AdminWalletPage extends StatefulWidget {
  const Nativa6AdminWalletPage({super.key});
  @override
  State<Nativa6AdminWalletPage> createState() => _Nativa6AdminWalletPageState();
}

class _Nativa6AdminWalletPageState extends State<Nativa6AdminWalletPage> {
  final db = Supabase.instance.client;
  final idController = TextEditingController();
  final amountController = TextEditingController();
  final reasonController = TextEditingController();
  bool loading = false;
  bool applying = false;
  String operation = 'credit';
  String currency = 'coins';
  Map<String, dynamic>? target;
  String? error;

  @override
  void dispose() {
    idController.dispose();
    amountController.dispose();
    reasonController.dispose();
    super.dispose();
  }

  Future<void> findUser() async {
    final id = int.tryParse(idController.text.trim());
    if (id == null || id <= 0) {
      setState(() { target = null; error = 'Digite um ID numérico válido.'; });
      return;
    }
    setState(() { loading = true; target = null; error = null; });
    try {
      final profile = await db.from('profiles')
          .select('id,public_id,username,display_name')
          .eq('public_id', id).eq('is_active', true).maybeSingle();
      if (profile == null) throw Exception('Não existe uma conta ativa com esse ID.');
      final wallet = await db.from('wallets')
          .select('balance,diamonds').eq('user_id', profile['id']).maybeSingle();
      if (!mounted) return;
      setState(() {
        target = {
          ...Map<String, dynamic>.from(profile),
          'balance': wallet?['balance'] ?? 0,
          'diamonds': wallet?['diamonds'] ?? 0,
        };
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> applyAdjustment() async {
    final amount = int.tryParse(amountController.text.trim());
    if (target == null) {
      setState(() => error = 'Primeiro localize uma conta pelo ID.');
      return;
    }
    if (amount == null || amount <= 0 || amount > 1000000000) {
      setState(() => error = 'Informe uma quantidade entre 1 e 1.000.000.000.');
      return;
    }
    if (reasonController.text.trim().isEmpty) {
      setState(() => error = 'Informe o motivo da alteração.');
      return;
    }
    final id = target!['public_id'];
    final label = operation == 'credit' ? 'depositar' : 'remover';
    final currencyLabel = currency == 'coins' ? 'moedas' : 'diamantes';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirmar alteração de saldo'),
        content: Text('Deseja ' + label + ' ' + amount.toString() + ' ' + currencyLabel + ' da conta ID ' + id.toString() + '? Esta ação ficará registrada no histórico administrativo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Confirmar')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() { applying = true; error = null; });
    try {
      final result = await db.rpc('admin_adjust_wallet', params: {
        'p_target_public_id': id,
        'p_amount': amount,
        'p_operation': operation,
        'p_currency': currency,
        'p_description': reasonController.text.trim(),
      });
      if (!mounted) return;
      final data = Map<String, dynamic>.from(result as Map);
      setState(() {
        target = {
          ...target!,
          'balance': data['coins_balance'],
          'diamonds': data['diamonds_balance'],
        };
        amountController.clear();
        reasonController.clear();
      });
      final current = currency == 'coins' ? data['coins_balance'] : data['diamonds_balance'];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saldo atualizado. Novo saldo: ' + current.toString() + '.')),
      );
    } catch (e) {
      if (mounted) setState(() => error = 'Não foi possível alterar o saldo: ' + e.toString());
    } finally {
      if (mounted) setState(() => applying = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saldo dos usuários')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Localize a conta pelo ID público para consultar e ajustar a carteira.'),
        const SizedBox(height: 12),
        TextField(
          controller: idController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'ID do usuário',
            prefixIcon: Icon(Icons.person_search_outlined),
          ),
          onSubmitted: (_) => findUser(),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: loading ? null : findUser,
          icon: loading
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.search),
          label: const Text('Buscar usuário'),
        ),
        if (error != null) ...[
          const SizedBox(height: 10),
          Text(error!, style: const TextStyle(color: Colors.redAccent)),
        ],
        if (target != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    target!['display_name']?.toString().isNotEmpty == true
                        ? target!['display_name'].toString()
                        : '@' + target!['username'].toString(),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text('ID: ' + target!['public_id'].toString() + ' • @' + target!['username'].toString()),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _balanceTile('Moedas', target!['balance'], Icons.monetization_on_outlined)),
                    const SizedBox(width: 8),
                    Expanded(child: _balanceTile('Diamantes', target!['diamonds'], Icons.diamond_outlined)),
                  ]),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: operation,
            decoration: const InputDecoration(labelText: 'Ação'),
            items: const [
              DropdownMenuItem(value: 'credit', child: Text('Depositar saldo')),
              DropdownMenuItem(value: 'debit', child: Text('Remover saldo')),
            ],
            onChanged: applying ? null : (value) => setState(() => operation = value ?? 'credit'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: currency,
            decoration: const InputDecoration(labelText: 'Tipo de saldo'),
            items: const [
              DropdownMenuItem(value: 'coins', child: Text('Moedas')),
              DropdownMenuItem(value: 'diamonds', child: Text('Diamantes')),
            ],
            onChanged: applying ? null : (value) => setState(() => currency = value ?? 'coins'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: amountController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Quantidade', prefixIcon: Icon(Icons.numbers)),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: reasonController,
            maxLength: 160,
            decoration: const InputDecoration(labelText: 'Motivo do ajuste'),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: applying ? null : applyAdjustment,
            icon: applying
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(operation == 'credit' ? Icons.add_circle_outline : Icons.remove_circle_outline),
            label: Text(operation == 'credit' ? 'Depositar saldo' : 'Remover saldo'),
          ),
        ],
      ],
    ),
  );

  Widget _balanceTile(String label, dynamic value, IconData icon) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF21182D),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFF9B6BFF).withOpacity(.25)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFFFFC857)),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
        Text((value ?? 0).toString(), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      ],
    ),
  );
}
