import 'dart:math';

/// Returns 'X', 'O', 'draw', or null while the game is still active.
String? ticTacToeOutcome(List<String?> board) {
  if (board.length != 9) throw ArgumentError.value(board.length, 'board.length');
  const lines = <List<int>>[
    [0, 1, 2], [3, 4, 5], [6, 7, 8],
    [0, 3, 6], [1, 4, 7], [2, 5, 8],
    [0, 4, 8], [2, 4, 6],
  ];
  for (final line in lines) {
    final mark = board[line[0]];
    if (mark != null && mark == board[line[1]] && mark == board[line[2]]) {
      return mark;
    }
  }
  return board.every((cell) => cell != null) ? 'draw' : null;
}

/// Bot plays O; the human plays X. Returns null when the board is full.
int? chooseTicTacToeBotMove(
  List<String?> board, {
  required String difficulty,
  Random? random,
}) {
  if (board.length != 9) throw ArgumentError.value(board.length, 'board.length');
  final legal = <int>[
    for (var i = 0; i < board.length; i++)
      if (board[i] == null) i,
  ];
  if (legal.isEmpty || ticTacToeOutcome(board) != null) return null;
  final rng = random ?? Random();

  if (difficulty == 'easy') return legal[rng.nextInt(legal.length)];

  int? immediateMove(String mark) {
    for (final move in legal) {
      board[move] = mark;
      final wins = ticTacToeOutcome(board) == mark;
      board[move] = null;
      if (wins) return move;
    }
    return null;
  }

  if (difficulty == 'medium') {
    final win = immediateMove('O');
    if (win != null) return win;
    final block = immediateMove('X');
    if (block != null) return block;
    if (board[4] == null) return 4;
    final corners = legal.where((i) => const [0, 2, 6, 8].contains(i)).toList();
    if (corners.isNotEmpty) return corners[rng.nextInt(corners.length)];
    return legal[rng.nextInt(legal.length)];
  }

  var bestScore = -1000;
  int? bestMove;
  for (final move in legal) {
    board[move] = 'O';
    final score = _minimax(board, false, 0);
    board[move] = null;
    if (score > bestScore) {
      bestScore = score;
      bestMove = move;
    }
  }
  return bestMove;
}

int _minimax(List<String?> board, bool botTurn, int depth) {
  final outcome = ticTacToeOutcome(board);
  if (outcome == 'O') return 10 - depth;
  if (outcome == 'X') return depth - 10;
  if (outcome == 'draw') return 0;

  var best = botTurn ? -1000 : 1000;
  for (var i = 0; i < board.length; i++) {
    if (board[i] != null) continue;
    board[i] = botTurn ? 'O' : 'X';
    final score = _minimax(board, !botTurn, depth + 1);
    board[i] = null;
    best = botTurn ? max(best, score) : min(best, score);
  }
  return best;
}
