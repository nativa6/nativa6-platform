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
    final results = await Future.wait([
      db.from('user_cosmetics')
        .select('quantity,expires_at,cosmetic_catalog(id,name,slot,description,asset_url,animation_key,metadata,is_active)')
        .eq('user_id', userId)
        .or('expires_at.is.null,expires_at.gt.${DateTime.now().toUtc().toIso8601String()}'),
      db.from('user_equipped_cosmetics')
        .select('slot,cosmetic_id,is_active')
        .eq('user_id', userId),
      db.from('user_inventory')
        .select('quantity,gift_catalog!user_inventory_gift_id_fkey(id,name,coin_price,diamond_reward,animation_key)')
        .eq('user_id', userId),
    ]);
    final rows = results[0] as List;
    final equipped = results[1] as List;
    final gifts = results[2] as List;
    final active = <String, Map<String, dynamic>>{
      for (final item in equipped)
        item['slot'].toString(): Map<String, dynamic>.from(item),
    };
    final items = List<Map<String, dynamic>>.from(rows).map((row) {
      final item = Map<String, dynamic>.from(row['cosmetic_catalog'] as Map);
      item['quantity'] = row['quantity'];
      item['expires_at'] = row['expires_at'];
      item['equipped'] = active[item['slot']]?['cosmetic_id'] == item['id'] &&
          active[item['slot']]?['is_active'] == true;
      item['isGift'] = false;
      return item;
    }).toList();
    for (final row in gifts) {
      final gift = Map<String, dynamic>.from(row['gift_catalog'] as Map);
      gift['slot'] = 'gift';
      gift['description'] = 'Presente recebido';
      gift['quantity'] = row['quantity'];
      gift['equipped'] = false;
      gift['isGift'] = true;
      items.add(gift);
    }
    return items;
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
          'expires_at': item['expires_at'],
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
            } else if (item['isGift'] == true) {
              preview = const Icon(Icons.card_giftcard_rounded, size: 62, color: Color(0xFFFFC857));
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
                  const SizedBox(height: 5),
                  SizedBox(height: 38, child: item['isGift'] == true
                    ? const OutlinedButton(onPressed: null, child: Text('Presente recebido', style: TextStyle(fontSize: 10)))
                    : FilledButton.tonal(
                      onPressed: busyId == item['id'].toString() ? null : () => toggle(item),
                      child: busyId == item['id'].toString()
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(item['equipped'] == true ? 'Equipado' : 'Equipar', style: const TextStyle(fontSize: 11)),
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
                      DropdownMenuItem(value: 'profile_card', child: Text('Cartão de perfil')),
                      DropdownMenuItem(value: 'vehicle', child: Text('Veículo')),
                      DropdownMenuItem(value: 'room_effect', child: Text('Efeito de sala')),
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

  Future<void> adjustUserWallet() async {
    final id = TextEditingController();
    final amount = TextEditingController();
    final reason = TextEditingController();
    String currency = 'coins';
    String operation = 'credit';
    bool saving = false, lookingUp = false;
    Map<String, dynamic>? walletPreview;
    String? lookupError;
    int lookupSequence = 0;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Gerenciar saldo de usuário'),
            content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: id, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'ID da pessoa'),
                onChanged: (raw) async {
                  final sequence = ++lookupSequence;
                  final publicId = int.tryParse(raw.trim());
                  setDialogState(() { walletPreview = null; lookupError = null; lookingUp = publicId != null && publicId > 0; });
                  if (publicId == null || publicId <= 0) return;
                  try {
                    final result = await db.rpc('admin_get_wallet_by_public_id', params: {'p_target_public_id': publicId});
                    if (!dialogContext.mounted || sequence != lookupSequence || id.text.trim() != raw.trim()) return;
                    setDialogState(() { walletPreview = Map<String, dynamic>.from(result as Map); lookingUp = false; });
                  } catch (e) {
                    if (!dialogContext.mounted || sequence != lookupSequence || id.text.trim() != raw.trim()) return;
                    setDialogState(() { lookupError = e.toString().replaceFirst('Exception: ', ''); lookingUp = false; });
                  }
                },
              ),
              if (lookingUp) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
              if (walletPreview != null) ...[
                const SizedBox(height: 10),
                Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((walletPreview!['display_name'] ?? walletPreview!['username'] ?? 'Conta encontrada').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('Saldo: ${walletPreview!['balance'] ?? 0} moedas'),
                  Text('Diamantes: ${walletPreview!['diamonds'] ?? 0}'),
                ]))),
              ],
              if (lookupError != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(lookupError!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 12))),
              DropdownButtonFormField<String>(initialValue: currency, decoration: const InputDecoration(labelText: 'Tipo de saldo'),
                items: const [DropdownMenuItem(value: 'coins', child: Text('Moedas')), DropdownMenuItem(value: 'diamonds', child: Text('Diamantes'))],
                onChanged: saving ? null : (v) => setDialogState(() => currency = v ?? 'coins')),
              DropdownButtonFormField<String>(initialValue: operation, decoration: const InputDecoration(labelText: 'Operação'),
                items: const [DropdownMenuItem(value: 'credit', child: Text('Adicionar saldo')), DropdownMenuItem(value: 'debit', child: Text('Remover saldo'))],
                onChanged: saving ? null : (v) => setDialogState(() => operation = v ?? 'credit')),
              TextField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantidade')),
              TextField(controller: reason, maxLength: 160, decoration: const InputDecoration(labelText: 'Motivo da alteração')),
            ])),
            actions: [
              TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
              FilledButton(onPressed: saving ? null : () async {
                final publicId = int.tryParse(id.text.trim());
                final value = int.tryParse(amount.text.trim());
                if (publicId == null || publicId <= 0 || value == null || value <= 0 || reason.text.trim().isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Informe ID, quantidade e motivo válidos.'))); return;
                }
                if (walletPreview == null || walletPreview!['public_id'] != publicId) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Digite um ID válido e aguarde o saldo da conta aparecer.'))); return;
                }
                setDialogState(() => saving = true);
                try {
                  await db.rpc('admin_adjust_wallet', params: {
                    'p_target_public_id': publicId, 'p_amount': value, 'p_operation': operation,
                    'p_currency': currency, 'p_description': reason.text.trim(),
                  });
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Saldo atualizado para ${walletPreview!['display_name'] ?? walletPreview!['username'] ?? 'ID $publicId'}.'),
                    ));
                  }
                } catch (e) {
                  if (dialogContext.mounted) { setDialogState(() => saving = false); ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('Falha ao alterar saldo: $e'))); }
                }
              }, child: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Confirmar')),
            ],
          ),
        ),
      );
    } finally { id.dispose(); amount.dispose(); reason.dispose(); }
  }

  Future<void> grantCosmeticToUser(Map<String, dynamic> item) async {
    final id = TextEditingController();
    try {
      final publicId = await showDialog<int>(context: context, builder: (dialogContext) => AlertDialog(
        title: Text('Enviar ${item['name']}'),
        content: TextField(controller: id, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ID público Nativa6')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, int.tryParse(id.text.trim())), child: const Text('Continuar')),
        ],
      ));
      if (publicId == null || publicId <= 0) { return; }
      if (!mounted) return;
      final duration = await showDialog<String>(context: context, builder: (dialogContext) => SimpleDialog(
        title: const Text('Validade do recurso'),
        children: [
          for (final option in const {'Permanente':'permanent','1 dia':'1','7 dias':'7','30 dias':'30','Escolher data e hora':'custom'}.entries)
            SimpleDialogOption(onPressed: () => Navigator.pop(dialogContext, option.value), child: Text(option.key)),
        ],
      ));
      if (duration == null || !mounted) return;
      DateTime? customExpiry;
      if (duration == 'custom') {
        final day = await showDatePicker(context: context, initialDate: DateTime.now().add(const Duration(days: 1)), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 3650)));
        if (day == null || !mounted) return;
        final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(DateTime.now().add(const Duration(hours: 1))));
        if (time == null || !mounted) return;
        customExpiry = DateTime(day.year, day.month, day.day, time.hour, time.minute);
      }
      final expiresAt = duration == 'permanent' ? null : duration == 'custom'
          ? customExpiry!.toUtc().toIso8601String()
          : DateTime.now().toUtc().add(Duration(days: int.parse(duration))).toIso8601String();
      await db.rpc('admin_grant_cosmetic_with_expiry', params: {
        'p_cosmetic_id': item['id'], 'p_target_public_id': publicId, 'p_expires_at': expiresAt,
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Recurso enviado para a bolsa do usuário.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao enviar recurso: $e')));
    } finally { id.dispose(); }
  }

  Future<void> grantGiftToUser() async {
    final id = TextEditingController();
    final quantity = TextEditingController(text: '1');
    try {
      final gifts = await db.from('gift_catalog')
        .select('id,name,coin_price,diamond_reward').eq('is_active', true).order('coin_price');
      if (!mounted) return;
      if (gifts.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não há presentes ativos no catálogo.')));
        return;
      }
      String selectedGift = gifts.first['id'].toString();
      final result = await showDialog<bool>(context: context, builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Enviar presente para um usuário'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: id, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ID público Nativa6')),
            DropdownButtonFormField<String>(
              initialValue: selectedGift,
              decoration: const InputDecoration(labelText: 'Presente'),
              items: gifts.map((gift) => DropdownMenuItem(
                value: gift['id'].toString(),
                child: Text('${gift['name']} • ${gift['coin_price']} moedas'),
              )).toList(),
              onChanged: (value) => setDialogState(() => selectedGift = value ?? selectedGift),
            ),
            TextField(controller: quantity, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantidade (1 a 100)')),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Enviar')),
          ],
        ),
      ));
      if (result != true || !mounted) return;
      final publicId = int.tryParse(id.text.trim());
      final amount = int.tryParse(quantity.text.trim());
      if (publicId == null || publicId <= 0 || amount == null || amount < 1 || amount > 100) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Informe ID e quantidade válidos.')));
        return;
      }
      await db.rpc('admin_grant_virtual_gift', params: {
        'p_target_public_id': publicId, 'p_gift_id': selectedGift, 'p_quantity': amount,
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Presente enviado para a bolsa do usuário.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao enviar presente: $e')));
    } finally {
      id.dispose();
      quantity.dispose();
    }
  }

  Future<void> showAuditLog() async {
    try {
      final rows = await db.from('admin_audit_log')
        .select('action,details,created_at,target_user_id')
        .order('created_at', ascending: false).limit(100);
      if (!mounted) return;
      await showModalBottomSheet<void>(context: context, isScrollControlled: true,
        builder: (sheetContext) => SafeArea(child: SizedBox(height: MediaQuery.sizeOf(sheetContext).height * .78,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text('Auditoria administrativa', style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (rows.isEmpty) const ListTile(title: Text('Nenhuma ação registrada.')),
            ...List<Map<String, dynamic>>.from(rows).map((row) => ListTile(
              leading: const Icon(Icons.history, color: _violet),
              title: Text(row['action']?.toString() ?? 'Ação'),
              subtitle: Text('${row['details'] ?? {}}\n${row['created_at'] ?? ''}', maxLines: 3, overflow: TextOverflow.ellipsis),
            )),
          ]))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao abrir auditoria: $e')));
    }
  }

  Future<void> showReports() async {
    try {
      final rows = await db.from('reports')
        .select('id,reason,status,created_at,reported_user_id,profiles!reports_reported_user_id_fkey(public_id,display_name,username)')
        .order('created_at', ascending: false).limit(100);
      if (!mounted) return;
      await showModalBottomSheet<void>(context: context, isScrollControlled: true,
        builder: (sheetContext) => SafeArea(child: SizedBox(height: MediaQuery.sizeOf(sheetContext).height * .78,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text('Denúncias recebidas', style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (rows.isEmpty) const ListTile(title: Text('Nenhuma denúncia registrada.')),
            ...List<Map<String, dynamic>>.from(rows).map((row) {
              final profile = row['profiles'] as Map<String, dynamic>? ?? {};
              return ListTile(
                leading: const Icon(Icons.flag_outlined, color: Colors.orangeAccent),
                title: Text('${profile['display_name'] ?? profile['username'] ?? 'Usuário'} • ID ${profile['public_id'] ?? '—'}'),
                subtitle: Text('${row['reason'] ?? 'Sem motivo'}\nStatus: ${row['status'] ?? '—'}'),
                trailing: TextButton(onPressed: () async {
                  try {
                    await db.from('reports').update({'status':'resolved'}).eq('id',row['id']);
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                    await showReports();
                  } catch (e) {
                    if (sheetContext.mounted) ScaffoldMessenger.of(sheetContext).showSnackBar(SnackBar(content: Text('Falha ao atualizar denúncia: $e')));
                  }
                }, child: const Text('Revisada')),
              );
            }),
          ]))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao carregar denúncias: $e')));
    }
  }

  Future<void> moderateAccount() async {
    final id = TextEditingController();
    final reason = TextEditingController();
    String action = 'account_ban';
    String duration = '1';
    try {
      await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Moderação de conta e publicações'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: id, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ID público Nativa6')),
            DropdownButtonFormField<String>(initialValue: action, decoration: const InputDecoration(labelText: 'Ação'),
              items: const [
                DropdownMenuItem(value: 'account_ban', child: Text('Suspender conta')),
                DropdownMenuItem(value: 'posting_restriction', child: Text('Impedir novas publicações')),
                DropdownMenuItem(value: 'lift_account_ban', child: Text('Retirar suspensão')),
                DropdownMenuItem(value: 'lift_posting_restriction', child: Text('Liberar publicações')),
              ], onChanged: (v) => setDialogState(() => action = v ?? 'account_ban')),
            if (!action.startsWith('lift_'))
              DropdownButtonFormField<String>(initialValue: duration, decoration: const InputDecoration(labelText: 'Duração'),
                items: const [
                  DropdownMenuItem(value: '1', child: Text('24 horas')),
                  DropdownMenuItem(value: '2', child: Text('2 dias')),
                  DropdownMenuItem(value: '3', child: Text('3 dias')),
                  DropdownMenuItem(value: 'custom', child: Text('Escolher data e hora')),
                  DropdownMenuItem(value: 'permanent', child: Text('Permanente')),
                ], onChanged: (v) => setDialogState(() => duration = v ?? '1')),
            TextField(controller: reason, maxLength: 500, decoration: const InputDecoration(labelText: 'Motivo')),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
            FilledButton(onPressed: () async {
              final publicId = int.tryParse(id.text.trim());
              if (publicId == null || publicId <= 0 || reason.text.trim().length < 3) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Informe ID e motivo válido.')));
                return;
              }
              DateTime? expires;
              if (!action.startsWith('lift_') && duration == 'custom') {
                final day = await showDatePicker(context: dialogContext, initialDate: DateTime.now().add(const Duration(days: 1)), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 3650)));
                if (day == null || !dialogContext.mounted) return;
                final time = await showTimePicker(context: dialogContext, initialTime: TimeOfDay.fromDateTime(DateTime.now().add(const Duration(hours: 1))));
                if (time == null) return;
                expires = DateTime(day.year, day.month, day.day, time.hour, time.minute);
              } else if (!action.startsWith('lift_') && duration != 'permanent') {
                expires = DateTime.now().add(Duration(days: int.parse(duration)));
              }
              try {
                await db.rpc('admin_set_user_moderation', params: {
                  'p_target_public_id': publicId, 'p_action': action,
                  'p_expires_at': expires?.toUtc().toIso8601String(),
                  'p_permanent': duration == 'permanent',
                  'p_reason': reason.text.trim(),
                });
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Moderação aplicada e registrada.')));
              } catch (e) {
                if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('Falha na moderação: $e')));
              }
            }, child: const Text('Aplicar')),
          ],
        ),
      ));
    } finally { id.dispose(); reason.dispose(); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Painel administrativo'), actions: [IconButton(tooltip: 'Enviar presente', onPressed: grantGiftToUser, icon: const Icon(Icons.card_giftcard)), IconButton(tooltip: 'Moderação de contas e publicações', onPressed: moderateAccount, icon: const Icon(Icons.gavel_outlined)), IconButton(tooltip: 'Gerenciar moedas e diamantes', onPressed: adjustUserWallet, icon: const Icon(Icons.account_balance_wallet_outlined)), IconButton(tooltip: 'Publicar recurso', onPressed: publishNewCosmetic, icon: const Icon(Icons.add_photo_alternate_outlined))]),
    body: loading ? const Center(child: CircularProgressIndicator())
      : error != null ? Center(child: Text(error!))
      : ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: ListTile(
          leading: const Icon(Icons.verified_user, color: _violet),
          title: const Text('Administrador oficial'),
          subtitle: const Text('ID Nativa6: 1 • Única conta administrativa'),
        )),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.tonalIcon(onPressed: moderateAccount, icon: const Icon(Icons.gavel_outlined), label: const Text('Moderação')),
          OutlinedButton.icon(onPressed: grantGiftToUser, icon: const Icon(Icons.card_giftcard), label: const Text('Enviar presente')),
          OutlinedButton.icon(onPressed: showReports, icon: const Icon(Icons.flag_outlined), label: const Text('Denúncias')),
          OutlinedButton.icon(onPressed: showAuditLog, icon: const Icon(Icons.history), label: const Text('Auditoria')),
        ]),
        const SizedBox(height: 12),
        Text('Acessórios do aplicativo', style: Theme.of(context).textTheme.titleLarge),
        const Text('Ative ou desative itens do catálogo. A permissão é validada pelo Supabase.'),
        for (final item in cosmetics)
          SwitchListTile(
            secondary: Wrap(spacing: 0, children: [
              IconButton(tooltip: 'Enviar para um usuário pelo ID', onPressed: () => grantCosmeticToUser(item), icon: const Icon(Icons.person_add_alt_1, color: _violet)),
              IconButton(tooltip: 'Atualizar imagem ou GIF', onPressed: () => replaceCosmeticAsset(item), icon: const Icon(Icons.image_outlined, color: _violet)),
            ]),
            title: Text(item['name'].toString()),
            subtitle: Text('${item['slot']} • ${item['animation_key'] ?? 'sem animação configurada'}${item['expires_at'] == null ? '' : ' • válido até ${item['expires_at']}'}'),
            value: item['is_active'] == true,
            onChanged: (value) => setCosmeticActive(item, value),
          ),
      ]),
  );
}
