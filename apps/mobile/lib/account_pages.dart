// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String _formatNativaDate(DateTime? date) {
  if (date == null) return '';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class Nativa6WalletPage extends StatefulWidget {
  const Nativa6WalletPage({super.key});
  @override
  State<Nativa6WalletPage> createState() => _Nativa6WalletPageState();
}

class _Nativa6WalletPageState extends State<Nativa6WalletPage> {
  Future<Map<String, dynamic>> load() async {
    final db = Supabase.instance.client;
    final id = db.auth.currentUser!.id;
    final rows = await Future.wait([
      db.from('wallets').select('balance,diamonds,updated_at').eq('user_id', id).maybeSingle(),
      db.from('wallet_transactions').select('id,type,amount,description,currency,status,created_at,source_type')
        .eq('user_id', id).order('created_at', ascending: false).limit(100),
    ]);
    return {'wallet': rows[0] ?? {'balance': 0, 'diamonds': 0}, 'transactions': rows[1]};
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Carteira')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('Não foi possível carregar a carteira: ${snapshot.error}'));
        final data = snapshot.data ?? {};
        final wallet = Map<String, dynamic>.from(data['wallet'] as Map? ?? {});
        final transactions = List<Map<String, dynamic>>.from(data['transactions'] as List? ?? []);
        return RefreshIndicator(onRefresh: () async { setState(() {}); }, child: ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding: const EdgeInsets.all(18), child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Saldo de moedas', style: TextStyle(color: Colors.white70)),
              Text('${wallet['balance'] ?? 0}', style: Theme.of(context).textTheme.headlineMedium),
            ])),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Diamantes', style: TextStyle(color: Colors.white70)),
              Text('${wallet['diamonds'] ?? 0}', style: Theme.of(context).textTheme.headlineMedium),
            ])),
          ]))),
          const SizedBox(height: 12),
          Text('Histórico de movimentações', style: Theme.of(context).textTheme.titleLarge),
          if (transactions.isEmpty) const ListTile(title: Text('Nenhuma movimentação registrada.')),
          ...transactions.map((tx) {
            final credit = tx['type'] == 'credit';
            final currency = tx['currency'] == 'diamonds' ? 'diamantes' : 'moedas';
            final date = DateTime.tryParse(tx['created_at']?.toString() ?? '')?.toLocal();
            final dateText = _formatNativaDate(date);
            final source = tx['source_type'] == 'room_gift_purchase' ? 'presente enviado na sala' : tx['source_type'] == 'private_gift_purchase' ? 'presente enviado no privado' : tx['source_type']?.toString();
            return ListTile(
              leading: Icon(credit ? Icons.add_circle_outline : Icons.remove_circle_outline, color: credit ? Colors.greenAccent : Colors.orangeAccent),
              title: Text(tx['description']?.toString() ?? 'Movimentação'),
              subtitle: Text('$currency • $dateText${source == null ? '' : ' • $source'}'),
              trailing: Text('${credit ? '+' : '-'}${tx['amount'] ?? 0}'),
            );
          }),
        ]));
      },
    ),
  );
}

class Nativa6EarningsPage extends StatefulWidget {
  const Nativa6EarningsPage({super.key});
  @override
  State<Nativa6EarningsPage> createState() => _Nativa6EarningsPageState();
}

class _Nativa6EarningsPageState extends State<Nativa6EarningsPage> {
  Future<List<Map<String, dynamic>>> load() async {
    final db = Supabase.instance.client;
    final rows = await db.from('wallet_transactions')
      .select('id,amount,description,reference_id,status,created_at,source_type')
      .eq('user_id', db.auth.currentUser!.id)
      .eq('currency', 'diamonds').eq('type', 'credit')
      .order('created_at', ascending: false).limit(200);
    final result = List<Map<String, dynamic>>.from(rows);
    final transferIds = result.map((row) => row['reference_id']?.toString() ?? '')
      .where((value) => value.isNotEmpty).toList();
    if (transferIds.isNotEmpty) {
      final transfers = await db.from('gift_transfers')
        .select('id,quantity,total_coins,gift_catalog!gift_transfers_gift_id_fkey(name,coin_price,diamond_reward)')
        .inFilter('id', transferIds);
      final byId = {for (final row in List<Map<String, dynamic>>.from(transfers)) row['id'].toString(): row};
      for (final row in result) {
        final transfer = byId[row['reference_id']?.toString()];
        if (transfer == null) continue;
        final gift = transfer['gift_catalog'] as Map<String, dynamic>? ?? {};
        final coinPrice = (gift['coin_price'] as num?)?.toDouble() ?? 0;
        final diamondReward = (gift['diamond_reward'] as num?)?.toDouble() ?? 0;
        row['gift_name'] = gift['name'];
        row['earning_percent'] = coinPrice > 0 ? (diamondReward / coinPrice) * 100 : null;
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Renda')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('Não foi possível carregar sua renda: ${snapshot.error}'));
        final rows = snapshot.data ?? [];
        final total = rows.fold<int>(0, (sum, row) => sum + ((row['amount'] as num?)?.toInt() ?? 0));
        return RefreshIndicator(onRefresh: () async { setState(() {}); }, child: ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: ListTile(
            leading: const Icon(Icons.diamond_outlined, color: Color(0xFFD7B7FF), size: 32),
            title: const Text('Diamantes recebidos'),
            subtitle: const Text('Presentes recebidos em conversas e salas'),
            trailing: Text('$total', style: Theme.of(context).textTheme.titleLarge),
          )),
          const SizedBox(height: 12),
          Text('Detalhamento dos ganhos', style: Theme.of(context).textTheme.titleLarge),
          if (rows.isEmpty) const ListTile(title: Text('Você ainda não recebeu diamantes.')),
          ...rows.map((row) {
            final date = DateTime.tryParse(row['created_at']?.toString() ?? '')?.toLocal();
            final dateText = _formatNativaDate(date);
            final percent = row['earning_percent'] as num?;
            final percentText = percent == null ? 'percentual indisponível' : '${percent.toStringAsFixed(1)}%';
            final sourceText = row['source_type'] == 'room_gift' ? 'Presente em sala' : 'Presente privado';
            return ListTile(
              leading: const Icon(Icons.card_giftcard, color: Color(0xFFD7B7FF)),
              title: Text(row['gift_name'] == null ? (row['description']?.toString() ?? 'Diamantes recebidos') : 'Presente: ${row['gift_name']}'),
              subtitle: Text('$sourceText • $dateText • ${row['status'] ?? '—'} • $percentText'),
              trailing: Text('+ ${row['amount'] ?? 0}'),
            );
          }),
          const Padding(padding: EdgeInsets.all(12), child: Text('Os lançamentos antigos, anteriores ao vínculo com o presente, podem não apresentar o percentual.', style: TextStyle(color: Colors.white60, fontSize: 12))),
        ]));
      },
    ),
  );
}

class Nativa6PoliciesPage extends StatelessWidget {
  const Nativa6PoliciesPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Políticas do Nativa6')),
    body: ListView(padding: const EdgeInsets.all(18), children: const [
      Text('Regras de convivência', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      SizedBox(height: 8),
      Text('Use o Nativa6 com respeito. Não são permitidos assédio, ameaças, discriminação, racismo, perseguição, fraude, spam ou conteúdo ilegal.'),
      SizedBox(height: 18),
      Text('Privacidade e segurança', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      SizedBox(height: 8),
      Text('Respeite a privacidade de outras pessoas. Não compartilhe dados pessoais, imagens ou conversas de terceiros sem autorização. Denúncias podem ser analisadas pela moderação.'),
      SizedBox(height: 18),
      Text('Presentes, moedas e diamantes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      SizedBox(height: 8),
      Text('Saldos e movimentações são registrados no aplicativo. Não tente explorar falhas, duplicar transações ou manipular presentes. Regras de conversão e eventuais retiradas serão informadas quando os recursos correspondentes estiverem disponíveis.'),
      SizedBox(height: 18),
      Text('Medidas de moderação', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      SizedBox(height: 8),
      Text('Violações podem resultar em remoção de publicações, restrição temporária de postagem, suspensão por prazo definido ou bloqueio permanente, conforme a gravidade e a análise da equipe.'),
    ]),
  );
}
