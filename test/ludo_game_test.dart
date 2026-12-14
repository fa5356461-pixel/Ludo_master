import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_master/main.dart';

void main() {
  group('Ludo rules', () {
    test('a token can leave base only on six and six keeps the turn', () {
      final game = LudoGame();
      game.rolled = true;
      game.dice = 5;
      expect(game.legalMoves, isEmpty);

      game.rolled = true;
      game.dice = 6;
      expect(game.legalMoves, contains(0));
      expect(game.move(0), isFalse);
      expect(game.players[0].tokens[0].progress, 0);
      expect(game.turn, 0);
      expect(game.rolled, isFalse);
    });

    test('a capture returns opponent token to base and grants bonus turn', () {
      final game = LudoGame();
      game.players[0].tokens[0].progress = 4;
      game.players[1].tokens[0].progress = 44;
      game.rolled = true;
      game.dice = 1;

      expect(game.move(0), isTrue);
      expect(game.players[1].tokens[0].progress, -1);
      expect(game.turn, 0);
    });

    test('safe cells protect opponent tokens', () {
      final game = LudoGame();
      game.players[0].tokens[0].progress = 7;
      game.players[1].tokens[0].progress = 47;
      game.rolled = true;
      game.dice = 1;

      expect(game.move(0), isFalse);
      expect(game.players[1].tokens[0].progress, 47);
      expect(game.turn, 1);
    });

    test('a move cannot overshoot the final home cell', () {
      final game = LudoGame();
      game.players[0].tokens[0].progress = 54;
      game.rolled = true;
      game.dice = 3;
      expect(game.legalMoves, isEmpty);
    });

    test('the game ends when all four tokens reach 56', () {
      final game = LudoGame();
      for (var i = 0; i < 4; i++) {
        game.players[0].tokens[i].progress = 56;
      }
      game.players[0].tokens[0].progress = 55;
      game.rolled = true;
      game.dice = 1;

      expect(game.move(0), isFalse);
      expect(game.finished, isTrue);
      expect(game.winner, 0);
    });

    test('a third consecutive six forfeits the turn', () {
      final game = LudoGame();
      for (var i = 0; i < 2; i++) {
        game.rolled = true;
        game.dice = 6;
        game.consecutiveSixes = i + 1;
        game.move(i);
      }
      game.rolled = true;
      game.dice = 6;
      game.consecutiveSixes = 3;
      expect(game.legalMoves, isEmpty);
      game.passTurn();
      expect(game.turn, 1);
      expect(game.consecutiveSixes, 0);
    });

    test('capturing an opponent grants an extra turn', () {
      final game = LudoGame();
      game.players[0].tokens[0].progress = 4;
      game.players[1].tokens[0].progress = 44;
      game.rolled = true;
      game.dice = 1;
      expect(game.move(0), isTrue);
      expect(game.turn, 0);
    });

    test('reaching home grants an extra turn', () {
      final game = LudoGame();
      game.players[0].tokens[0].progress = 55;
      game.rolled = true;
      game.dice = 1;
      expect(game.move(0), isFalse);
      expect(game.turn, 0);
    });

    test('a six grants another turn even when no token can move', () {
      final game = LudoGame();
      for (final token in game.players[0].tokens) {
        token.progress = 56;
      }
      game.rolled = true;
      game.dice = 6;

      expect(game.legalMoves, isEmpty);
      game.passTurn();

      expect(game.turn, 0);
      expect(game.rolled, isFalse);
      expect(game.dice, isNull);
    });

    test('a non-six with no legal move passes to the next player', () {
      final game = LudoGame();
      game.players[0].tokens[0].progress = 54;
      game.rolled = true;
      game.dice = 5;

      expect(game.legalMoves, isEmpty);
      game.passTurn();

      expect(game.turn, 1);
      expect(game.rolled, isFalse);
      expect(game.dice, isNull);
    });

    test('invalid token indices and actions without a roll are rejected', () {
      final game = LudoGame();
      expect(game.move(-1), isFalse);
      expect(game.move(4), isFalse);
      expect(game.players[0].tokens.every((t) => t.progress == -1), isTrue);
      expect(game.turn, 0);
    });

    test('pass turn is ignored unless a valid roll is pending', () {
      final game = LudoGame();
      game.passTurn();
      expect(game.turn, 0);
      expect(game.rolled, isFalse);

      game.rolled = true;
      game.dice = 2;
      game.passTurn();
      expect(game.turn, 1);
      expect(game.dice, isNull);
      expect(game.rolled, isFalse);
    });

    test('completed game rejects further movement and turn passing', () {
      final game = LudoGame();
      game.finished = true;
      game.winner = 0;
      game.rolled = true;
      game.dice = 6;

      expect(game.move(0), isFalse);
      game.passTurn();
      expect(game.turn, 0);
      expect(game.winner, 0);
    });
  });
}
