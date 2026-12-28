import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nativa6_mobile/solo_tic_tac_toe_logic.dart';

void main() {
  group('ticTacToeOutcome', () {
    test('detects horizontal and diagonal wins', () {
      expect(ticTacToeOutcome(['X', 'X', 'X', null, 'O', null, null, null, 'O']), 'X');
      expect(ticTacToeOutcome(['O', null, 'X', null, 'O', 'X', 'X', null, 'O']), 'O');
    });

    test('detects draw and unfinished game', () {
      expect(ticTacToeOutcome(['X','O','X','X','O','O','O','X','X']), 'draw');
      expect(ticTacToeOutcome(['X', null, null, null, 'O', null, null, null, null]), isNull);
    });
  });

  group('chooseTicTacToeBotMove', () {
    test('hard bot takes a winning move', () {
      final board = <String?>['O', 'O', null, 'X', 'X', null, null, null, null];
      expect(chooseTicTacToeBotMove(board, difficulty: 'hard'), 2);
    });

    test('hard bot blocks an immediate human win', () {
      final board = <String?>['X', 'X', null, 'O', null, null, null, null, null];
      expect(chooseTicTacToeBotMove(board, difficulty: 'hard'), 2);
    });

    test('easy bot always chooses an empty cell', () {
      final board = <String?>['X', null, 'O', null, 'X', null, null, null, null];
      final move = chooseTicTacToeBotMove(board, difficulty: 'easy', random: Random(1));
      expect(move, isNotNull);
      expect(board[move!], isNull);
    });

    test('returns null for a completed board', () {
      expect(chooseTicTacToeBotMove(
        ['X','O','X','X','O','O','O','X','X'],
        difficulty: 'hard',
      ), isNull);
    });
  });
}
