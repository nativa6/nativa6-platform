// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'solo_tic_tac_toe_page.dart';

const _gamePurple = Color(0xFF9B6BFF);
const _gamePanel = Color(0xFF191321);

class RoomGamesPanel extends StatefulWidget {
  const RoomGamesPanel({super.key, required this.roomId});
  final String roomId;
  @override
  State<RoomGamesPanel> createState() => _RoomGamesPanelState();
}

class _RoomGamesPanelState extends State<RoomGamesPanel> {
  final _db = Supabase.instance.client;
  RealtimeChannel? _channel;
  List<Map<String, dynamic>> _games = [];
  List<Map<String, dynamic>> _players = [];
  String? _selectedGameId;
  bool _loading = true;
  bool _busy = false;
  String? _loadError;
  String get _uid => _db.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    _load();
    _channel = _db.channel('room-games-${widget.roomId}')
      ..onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public',
        table: 'room_games',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq,
          column: 'room_id', value: widget.roomId),
        callback: (_) => _load())
      ..onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public',
        table: 'room_game_players', callback: (_) => _load())
      ..subscribe();
  }

  @override
  void dispose() {
    final channel = _channel;
    if (channel != null) unawaited(_db.removeChannel(channel).then((_) {}));
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await _db.from('room_games')
        .select('id,room_id,game_type,status,host_id,max_players,state,created_at')
        .eq('room_id', widget.roomId)
        .inFilter('status', ['waiting', 'in_progress', 'completed'])
        .order('created_at', ascending: false).limit(8);
      final games = List<Map<String, dynamic>>.from(rows);
      String? selected = _selectedGameId;
      if (selected == null || !games.any((g) => g['id'].toString() == selected)) {
        selected = games.isEmpty ? null : games.first['id'].toString();
      }
      List<Map<String, dynamic>> players = [];
      if (selected != null) {
        final playerRows = await _db.from('room_game_players')
          .select('game_id,user_id,seat,profiles!room_game_players_user_id_fkey(username,display_name,avatar_url)')
          .eq('game_id', selected).order('seat');
        players = List<Map<String, dynamic>>.from(playerRows);
      }
      if (!mounted) return;
      setState(() { _games = games; _selectedGameId = selected; _players = players; _loading = false; _loadError = null; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _loadError = e.toString(); });
    }
  }

  Future<void> _run(Future<dynamic> Function() action, {String? success}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await _load();
      if (success != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(success)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createTicTacToe() async {
    await _run(() async {
      final id = await _db.rpc('create_room_game', params: {
        'p_room_id': widget.roomId, 'p_game_type': 'tic_tac_toe',
      });
      if (id != null) _selectedGameId = id.toString();
    }, success: 'Partida criada. Outra pessoa da sala pode entrar.');
  }

  Future<void> _join(String gameId) async {
    await _run(() => _db.rpc('join_room_game', params: {'p_game_id': gameId}),
      success: 'Você entrou na partida.');
    if (mounted) setState(() => _selectedGameId = gameId);
    await _load();
  }

  Future<void> _leave(String gameId) async {
    await _run(() => _db.rpc('leave_room_game', params: {'p_game_id': gameId}),
      success: 'Você saiu da partida.');
  }

  Future<void> _play(String gameId, int cell) async {
    await _run(() => _db.rpc('play_tic_tac_toe', params: {
      'p_game_id': gameId, 'p_cell': cell,
    }));
  }

  String _gameName(String type) {
    switch (type) {
      case 'tic_tac_toe': return 'Jogo da Velha';
      case 'uno': return 'UNO';
      case 'ludo': return 'Ludo';
      case 'domino': return 'Dominó';
      case 'checkers': return 'Damas';
      case 'chess': return 'Xadrez';
      case 'memory': return 'Memória';
      default: return 'Jogo';
    }
  }

  Widget _gameCard(Map<String, dynamic> game) {
    final id = game['id'].toString();
    final type = game['game_type'].toString();
    final status = game['status'].toString();
    final state = Map<String, dynamic>.from(game['state'] as Map? ?? {});
    final isSelected = id == _selectedGameId;
    final isPlayer = _players.any((p) => p['user_id'] == _uid);
    final isHost = game['host_id'] == _uid;
    final canJoin = status == 'waiting' && !isPlayer;
    return Card(
      color: _gamePanel, margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        initiallyExpanded: isSelected,
        onExpansionChanged: (open) async {
          if (open) { setState(() => _selectedGameId = id); await _load(); }
        },
        leading: const Icon(Icons.sports_esports, color: _gamePurple),
        title: Text(_gameName(type), style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(status == 'waiting' ? 'Aguardando jogadores' :
          status == 'in_progress' ? 'Partida em andamento' :
          status == 'completed' ? 'Partida encerrada' : 'Partida encerrada',
          style: const TextStyle(color: Colors.white60, fontSize: 12)),
        children: [
          if (isSelected) ...[
            if (_loading) const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())
            else ...[
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(children: [
                  Text('Participantes (${_players.length}/${game['max_players']})'),
                  const Spacer(),
                  if (isPlayer) TextButton(onPressed: _busy ? null : () => _leave(id), child: const Text('Sair da partida'))
                  else if (canJoin) FilledButton.tonal(onPressed: _busy ? null : () => _join(id), child: const Text('Entrar')),
                ])),
              ..._players.map((p) {
                final profile = p['profiles'] as Map<String, dynamic>? ?? {};
                final name = (profile['display_name'] ?? profile['username'] ?? 'Jogador').toString();
                return ListTile(dense: true,
                  leading: CircleAvatar(radius: 15,
                    backgroundImage: profile['avatar_url'] == null ? null : NetworkImage(profile['avatar_url'].toString()),
                    child: profile['avatar_url'] == null ? const Icon(Icons.person, size: 16) : null),
                  title: Text(name),
                  trailing: Text(p['seat'] == 1 ? 'X' : p['seat'] == 2 ? 'O' : 'Lugar ${p['seat']}'));
              }),
              if (type == 'tic_tac_toe') _ticTacToeBoard(game, state, isPlayer),
              if (type != 'tic_tac_toe') const Padding(padding: EdgeInsets.all(16),
                child: Text('Este jogo está no catálogo e será liberado depois que a partida e as regras forem implementadas.')),
              if (isHost && status == 'waiting') const Padding(padding: EdgeInsets.only(bottom: 10),
                child: Text('Outra pessoa que já esteja nesta sala pode entrar.', style: TextStyle(color: Colors.white54, fontSize: 11))),
            ],
          ],
        ],
      ),
    );
  }

  Widget _ticTacToeBoard(Map<String, dynamic> game, Map<String, dynamic> state, bool isPlayer) {
    final board = List<dynamic>.from(state['board'] as List? ?? List.filled(9, null));
    final winner = state['winner']?.toString();
    final draw = state['draw'] == true;
    final nextUser = state['next_user']?.toString();
    final status = game['status'].toString();
    final mySeat = _players.where((p) => p['user_id'] == _uid).map((p) => p['seat']).firstOrNull;
    final myMark = mySeat == 1 ? 'X' : mySeat == 2 ? 'O' : null;
    final isMyTurn = isPlayer && nextUser == _uid && status == 'in_progress';
    final message = winner != null ? 'Vitória de $winner!' :
      draw ? 'Deu velha! Empate.' :
      status == 'waiting' ? 'Aguardando a segunda pessoa entrar.' :
      isMyTurn ? 'Sua vez (${myMark ?? ''}).' : 'Aguardando a jogada do outro participante.';
    return Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
      child: Column(children: [
        Text(message, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 280),
          child: GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            itemCount: 9,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3, crossAxisSpacing: 7, mainAxisSpacing: 7),
            itemBuilder: (context, index) {
              final mark = board.length > index ? board[index]?.toString() : null;
              return FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2B2038),
                  foregroundColor: mark == 'X' ? const Color(0xFFD2B5FF) : Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: EdgeInsets.zero),
                onPressed: mark == null && isMyTurn && !_busy ? () => _play(game['id'].toString(), index) : null,
                child: Text(mark ?? '', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)));
            })),
        if (status == 'completed') TextButton.icon(
          onPressed: _busy ? null : _createTicTacToe,
          icon: const Icon(Icons.replay), label: const Text('Criar outra partida')),
      ]));
  }

  @override
  Widget build(BuildContext context) => Card(
    color: _gamePanel, margin: const EdgeInsets.fromLTRB(10, 6, 10, 6),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: const [Icon(Icons.sports_esports, color: _gamePurple), SizedBox(width: 8),
          Expanded(child: Text('Jogos da sala', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)))]),
        const SizedBox(height: 4),
        const Text('Jogue enquanto continua conversando por voz.', style: TextStyle(fontSize: 11, color: Colors.white60)),
        const SizedBox(height: 10),
        FilledButton.icon(onPressed: _busy ? null : _createTicTacToe, icon: const Icon(Icons.add), label: const Text('Criar Jogo da Velha')),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy ? null : () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SoloTicTacToePage()),
            );
          },
          icon: const Icon(Icons.smart_toy_outlined),
          label: const Text('Jogar sozinho contra o bot'),
        ),
        const SizedBox(height: 6),
        const Text(
          'Disponível agora: Jogo da Velha solo contra bot e partidas multiplayer. Outros jogos só serão exibidos quando estiverem implementados.',
          style: TextStyle(fontSize: 11, color: Colors.white60),
        ),
        const SizedBox(height: 8),
        if (_loading) const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
        else if (_loadError != null) Column(children: [
          Text('Falha ao carregar jogos: $_loadError', style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
          TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Tentar novamente')),
        ])
        else if (_games.isEmpty) const Text('Ainda não há partidas nesta sala.', style: TextStyle(color: Colors.white54, fontSize: 12))
        else ..._games.map(_gameCard),
      ]),
    ),
  );
}
