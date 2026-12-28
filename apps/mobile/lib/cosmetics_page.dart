// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
        .select('quantity, cosmetic_catalog(id,name,slot,description,animation_key,metadata,is_active)')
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
                  if (item['animation_key'] == 'admin_3d_frame_loop') ...[
                    const Center(child: _AdminFramePreview()),
                  ] else ...[
                    const Icon(Icons.auto_awesome, size: 48, color: _violet),
                  ],
                  const SizedBox(height: 10),
                  Text(item['name'].toString(), style: Theme.of(context).textTheme.titleMedium),
                  Text(item['description']?.toString() ?? ''),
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

class _AdminFramePreview extends StatefulWidget {
  const _AdminFramePreview();
  @override
  State<_AdminFramePreview> createState() => _AdminFramePreviewState();
}

class _AdminFramePreviewState extends State<_AdminFramePreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this, duration: const Duration(seconds: 4),
  )..repeat();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, child) => Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0015)
        ..rotateY((controller.value * 6.28318).toDouble() * 0.10)
        ..rotateZ((controller.value * 6.28318).toDouble() * 0.015),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(colors: [Color(0xFFE5C7FF), Color(0xFF8B45FF), Color(0xFF32105F), Color(0xFFC99BFF)]),
          boxShadow: const [BoxShadow(color: Color(0x889B6BFF), blurRadius: 22, spreadRadius: 2)],
        ),
        child: Container(
          width: 150, height: 150,
          decoration: BoxDecoration(
            color: const Color(0xFF171020),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFFFD9FF), width: 1.5),
          ),
          child: const Center(child: Text('ADM', style: TextStyle(
            fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 4,
            color: Color(0xFFE7D2FF),
            shadows: [Shadow(color: _violet, blurRadius: 16), Shadow(color: Colors.white, blurRadius: 4)],
          ))),
        ),
      ),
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
          .select('id,name,slot,description,is_active,animation_key')
          .order('created_at', ascending: false);
      cosmetics = List<Map<String, dynamic>>.from(rows);
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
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
    appBar: AppBar(title: const Text('Painel administrativo')),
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
            title: Text(item['name'].toString()),
            subtitle: Text('${item['slot']} • ${item['animation_key'] ?? 'sem animação configurada'}'),
            value: item['is_active'] == true,
            onChanged: (value) => setCosmeticActive(item, value),
          ),
      ]),
  );
}
