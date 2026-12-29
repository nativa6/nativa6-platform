// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _giftViolet = Color(0xFF9B6BFF);

class _AnimatedGiftBadge extends StatefulWidget {
  const _AnimatedGiftBadge({required this.emoji, required this.color});
  final String emoji;
  final Color color;
  @override
  State<_AnimatedGiftBadge> createState() => _AnimatedGiftBadgeState();
}

class _AnimatedGiftBadgeState extends State<_AnimatedGiftBadge> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final phase = controller.value * math.pi * 2;
      final scale = 1 + math.sin(phase) * .055;
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, .0015)
          ..rotateY(math.sin(phase) * .18)
          ..rotateZ(math.sin(phase * .5) * .035)
          ..scale(scale),
        child: Container(
          width: 66, height: 66,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [widget.color.withOpacity(.42), widget.color.withOpacity(.10)]),
            border: Border.all(color: widget.color.withOpacity(.5)),
            boxShadow: [BoxShadow(color: widget.color.withOpacity(.28), blurRadius: 20, spreadRadius: 2)],
          ),
          alignment: Alignment.center,
          child: Text(widget.emoji, style: const TextStyle(fontSize: 35, shadows: [Shadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 3))])),
        ),
      );
    },
  );
}

class GiftShopPage extends StatefulWidget {
  const GiftShopPage({
    super.key,
    required this.receiverId,
    required this.receiverName,
    this.roomId,
  });

  final String receiverId;
  final String receiverName;
  final String? roomId;

  @override
  State<GiftShopPage> createState() => _GiftShopPageState();
}

class _GiftShopPageState extends State<GiftShopPage> {
  final db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> gifts;
  late Future<Map<String, dynamic>?> wallet;
  int quantity = 1;
  String? sendingGiftId;

  @override
  void initState() {
    super.initState();
    reload();
  }

  void reload() {
    gifts = db.from('gift_catalog')
        .select('id,name,coin_price,diamond_reward,animation_key')
        .eq('is_active', true)
        .order('coin_price');
    wallet = db.from('wallets')
        .select('balance,diamonds')
        .eq('user_id', db.auth.currentUser!.id)
        .maybeSingle();
  }

  String _giftEmoji(String name) {
    final value = name.toLowerCase();
    if (value.contains('rosa')) return '🌹';
    if (value.contains('cora')) return '💗';
    if (value.contains('estrela')) return '⭐';
    if (value.contains('coroa')) return '👑';
    if (value.contains('diamante')) return '💎';
    if (value.contains('troféu') || value.contains('trofeu')) return '🏆';
    if (value.contains('castelo')) return '🏰';
    if (value.contains('casamento')) return '💍';
    if (value.contains('carro')) return '🏎️';
    if (value.contains('jato') || value.contains('avião')) return '✈️';
    return '🎁';
  }

  IconData _giftIcon(String name) {
    final value = name.toLowerCase();
    if (value.contains('rosa')) return Icons.local_florist_rounded;
    if (value.contains('cora')) return Icons.favorite_rounded;
    if (value.contains('coroa')) return Icons.workspace_premium_rounded;
    if (value.contains('estrela')) return Icons.star_rounded;
    if (value.contains('diamante')) return Icons.diamond_rounded;
    if (value.contains('troféu') || value.contains('trofeu')) return Icons.emoji_events_rounded;
    return Icons.card_giftcard_rounded;
  }

  Color _giftColor(String name) {
    final value = name.toLowerCase();
    if (value.contains('rosa')) return const Color(0xFFFF6EAA);
    if (value.contains('cora')) return const Color(0xFFFF5D83);
    if (value.contains('coroa')) return const Color(0xFFFFC857);
    if (value.contains('estrela')) return const Color(0xFFFFD76A);
    if (value.contains('diamante')) return const Color(0xFF68C9FF);
    return const Color(0xFFD7B7FF);
  }

  Future<void> showGiftCelebration(Map<String, dynamic> gift) async {
    if (!mounted) return;
    final asset = gift['asset_url']?.toString() ?? '';
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar animação do presente',
      barrierColor: Colors.black.withOpacity(.78),
      transitionDuration: const Duration(milliseconds: 420),
      pageBuilder: (dialogContext, _, _) => SafeArea(child: Material(
        color: Colors.transparent,
        child: Stack(children: [
          Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: .35, end: 1),
              duration: const Duration(milliseconds: 650),
              curve: Curves.elasticOut,
              builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
              child: Container(
                width: 260, height: 260,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  gradient: const RadialGradient(colors: [Color(0xFF563078), Color(0xFF160D22)]),
                  border: Border.all(color: const Color(0xFFD7B7FF), width: 1.5),
                  boxShadow: [BoxShadow(color: const Color(0xFF9B6BFF).withOpacity(.55), blurRadius: 40, spreadRadius: 8)],
                ),
                child: asset.isEmpty
                  ? Text(_giftEmoji(gift['name']?.toString() ?? ''), style: const TextStyle(fontSize: 112))
                  : ClipRRect(borderRadius: BorderRadius.circular(30), child: Image.network(asset, fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Text(_giftEmoji(gift['name']?.toString() ?? ''), style: const TextStyle(fontSize: 112)))),
              ),
            ),
            const SizedBox(height: 20),
            Text(gift['name']?.toString() ?? 'Presente', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
            Text('Presente enviado • x$quantity', style: const TextStyle(color: Color(0xFFE4CFFF), fontSize: 14)),
          ])),
          Positioned(top: 12, right: 12, child: IconButton.filledTonal(
            onPressed: () => Navigator.pop(dialogContext),
            icon: const Icon(Icons.close),
          )),
        ]),
      )),
    );
  }

  Future<void> send(Map<String, dynamic> gift) async {
    if (widget.receiverId == db.auth.currentUser?.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escolha outra pessoa para enviar um presente.')),
      );
      return;
    }
    final giftId = gift['id'].toString();
    setState(() => sendingGiftId = giftId);
    try {
      final params = <String, dynamic>{
        'p_receiver_id': widget.receiverId,
        'p_gift_id': giftId,
        'p_quantity': quantity,
      };
      final function = widget.roomId == null ? 'send_virtual_gift' : 'send_room_gift';
      if (widget.roomId != null) params['p_room_id'] = widget.roomId;
      await db.rpc(function, params: params);
      if (!mounted) return;
      setState(reload);
      await showGiftCelebration(gift);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível enviar o presente: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => sendingGiftId = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Presentes')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: gifts,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Não foi possível carregar os presentes: ${snapshot.error}'));
        }
        final items = snapshot.data ?? [];
        if (items.isEmpty) return const Center(child: Text('Nenhum presente disponível no momento.'));
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(colors: [Color(0xFF42205F), Color(0xFF171020)]),
                border: Border.all(color: _giftViolet.withValues(alpha: .35)),
              ),
              child: Row(children: [
                const Icon(Icons.card_giftcard_rounded, color: Color(0xFFFFC857), size: 28),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Para ${widget.receiverName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  const Text('Escolha um presente com preço definido.', style: TextStyle(color: Colors.white60, fontSize: 11)),
                ])),
                FutureBuilder<Map<String, dynamic>?>(
                  future: wallet,
                  builder: (context, balance) {
                    if (balance.connectionState == ConnectionState.waiting) {
                      return const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));
                    }
                    return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      const Icon(Icons.monetization_on_rounded, color: Color(0xFFFFC857), size: 19),
                      Text('${balance.data?['balance'] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w900)),
                    ]);
                  },
                ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(children: [
              const Expanded(child: Text('Quantidade', style: TextStyle(fontWeight: FontWeight.w700))),
              IconButton(
                tooltip: 'Diminuir quantidade',
                onPressed: quantity <= 1 || sendingGiftId != null ? null : () => setState(() => quantity--),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text('$quantity', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              IconButton(
                tooltip: 'Aumentar quantidade',
                onPressed: quantity >= 10 || sendingGiftId != null ? null : () => setState(() => quantity++),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ]),
          ),
          Expanded(child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.sizeOf(context).width >= 650 ? 4 : 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: .78,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final gift = items[index];
              final name = gift['name'].toString();
              final price = (gift['coin_price'] as num?)?.toInt() ?? 0;
              final reward = (gift['diamond_reward'] as num?)?.toInt() ?? 0;
              final id = gift['id'].toString();
              final color = _giftColor(name);
              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: const Color(0xFF171020),
                  border: Border.all(color: color.withValues(alpha: .24)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(children: [
                    Expanded(child: Center(
                      child: Container(
                        width: 66, height: 66,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color.withValues(alpha: .12),
                          boxShadow: [BoxShadow(color: color.withValues(alpha: .13), blurRadius: 18)],
                        ),
                        child: _AnimatedGiftBadge(emoji: _giftEmoji(name), color: color),
                      ),
                    )),
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                    const SizedBox(height: 4),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.monetization_on_rounded, color: Color(0xFFFFC857), size: 14),
                      const SizedBox(width: 3),
                      Text('$price', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                    ]),
                    if (reward > 0)
                      Text('+$reward diamantes', style: const TextStyle(color: Colors.white54, fontSize: 9)),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      height: 34,
                      child: FilledButton(
                        onPressed: sendingGiftId != null ? null : () => send(gift),
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF7936C6), padding: EdgeInsets.zero),
                        child: sendingGiftId == id
                            ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Enviar', style: TextStyle(fontSize: 11)),
                      ),
                    ),
                  ]),
                ),
              );
            },
          )),
        ]);
      },
    ),
  );
}
