// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'solo_tic_tac_toe_logic.dart';

const _purple = Color(0xFF9B6BFF);
const _panel = Color(0xFF191321);

class SoloTicTacToePage extends StatefulWidget {
  const SoloTicTacToePage({super.key});

  @override
  State<SoloTicTacToePage> createState() => _SoloTicTacToePageState();
}

class _SoloTicTacToePageState extends State<SoloTicTacToePage> {
  List<String?> _board = List<String?>.filled(9, null);
  String _difficulty = 'medium';
  bool _botThinking = false;
  bool _recorded = false;
  int _wins = 0;
  int _losses = 0;
  int _draws = 0;

  String? get _outcome => ticTacToeOutcome(_board);

  @override
  void initState() {
    super.initState();
    unawaited(_loadStats());
  }

  Future<void> _loadStats() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _wins = prefs.getInt('n6_solo_ttt_wins') ?? 0;
      _losses = prefs.getInt('n6_solo_ttt_losses') ?? 0;
      _draws = prefs.getInt('n6_solo_ttt_draws') ?? 0;
    });
  }

  Future<void> _recordResult(String outcome) async {
    if (_recorded) return;
    _recorded = true;
    if (outcome == 'X') {
      _wins++;
    } else if (outcome == 'O') {
      _losses++;
    } else {
      _draws++;
    }
    if (mounted) setState(() {});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('n6_solo_ttt_wins', _wins);
    await prefs.setInt('n6_solo_ttt_losses', _losses);
    await prefs.setInt('n6_solo_ttt_draws', _draws);
  }

  Future<void> _play(int index) async {
    if (_botThinking || _outcome != null || _board[index] != null) return;
    setState(() => _board[index] = 'X');
    final afterHuman = _outcome;
    if (afterHuman != null) {
      await _recordResult(afterHuman);
      return;
    }

    setState(() => _botThinking = true);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;

    final next = List<String?>.from(_board);
    final move = chooseTicTacToeBotMove(next, difficulty: _difficulty);
    if (move != null) next[move] = 'O';
    final result = ticTacToeOutcome(next);
    setState(() {
      _board = next;
      _botThinking = false;
    });
    if (result != null) await _recordResult(result);
  }

  void _restart() {
    setState(() {
      _board = List<String?>.filled(9, null);
      _botThinking = false;
      _recorded = false;
    });
  }

  String _resultLabel(String result) {
    if (result == 'X') return 'Você venceu!';
    if (result == 'O') return 'O bot venceu desta vez.';
    return 'A partida terminou empatada.';
  }

  @override
  Widget build(BuildContext context) {
    final outcome = _outcome;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Jogo da Velha • Solo'),
        backgroundColor: const Color(0xFF100D16),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF171020), Color(0xFF09070D)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      color: _panel,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Jogue contra o bot',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            const Text('Você joga com X. O bot joga com O. A partida funciona sem outro participante.'),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                const Text('Dificuldade'),
                                const Spacer(),
                                DropdownButton<String>(
                                  value: _difficulty,
                                  dropdownColor: _panel,
                                  items: const [
                                    DropdownMenuItem(value: 'easy', child: Text('Fácil')),
                                    DropdownMenuItem(value: 'medium', child: Text('Média')),
                                    DropdownMenuItem(value: 'hard', child: Text('Difícil')),
                                  ],
                                  onChanged: _botThinking || outcome != null
                                      ? null
                                      : (value) {
                                          if (value != null) setState(() => _difficulty = value);
                                        },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      color: _panel,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Text(
                              outcome == null
                                  ? (_botThinking ? 'Bot está pensando…' : 'Sua vez • X')
                                  : _resultLabel(outcome),
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 14),
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: 9,
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                              itemBuilder: (context, index) {
                                final mark = _board[index];
                                return FilledButton(
                                  onPressed: mark == null && outcome == null && !_botThinking
                                      ? () => _play(index)
                                      : null,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF2A2037),
                                    disabledBackgroundColor: const Color(0xFF241C30),
                                    foregroundColor: mark == 'X' ? const Color(0xFFD5BCFF) : Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      side: const BorderSide(color: Color(0xFF69439B)),
                                    ),
                                    padding: EdgeInsets.zero,
                                  ),
                                  child: Text(mark ?? '',
                                    style: const TextStyle(fontSize: 42, fontWeight: FontWeight.bold)),
                                );
                              },
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: _botThinking ? null : _restart,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Nova partida'),
                                style: FilledButton.styleFrom(backgroundColor: _purple),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      color: _panel,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _stat('Vitórias', _wins),
                            _stat('Derrotas', _losses),
                            _stat('Empates', _draws),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Estatísticas salvas neste aparelho.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, int value) => Column(
    children: [
      Text('$value', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: _purple)),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
    ],
  );
}
