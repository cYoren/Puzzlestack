import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/mate_in_one/mate_in_one_engine.dart';
import 'package:puzzle/ui/features/games/mate_in_one/mate_in_one_provider.dart';

const engine = MateInOneEngine();

/// Deals a fixed position so the promotion picker can be tested even
/// though the shipped pool holds no promotion mate yet.
class _FixedNotifier extends MateInOneNotifier {
  _FixedNotifier(this.fixed);

  final MateInOnePuzzle fixed;

  @override
  MateInOneState build() =>
      MateInOneState(puzzle: fixed, poolIndex: -1, position: fixed.position);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ChessPosition move generation', () {
    test('perft from the start position is 20, 400, 8902', () {
      final start = ChessPosition.start();
      expect(start.perft(1), 20);
      expect(start.perft(2), 400);
      expect(start.perft(3), 8902);
    });

    test('every piece moves, and a pinned piece stays on the pin line', () {
      // White rook e2 is pinned to king e1 by black rook e8.
      final position = ChessPosition.parseFen('4r2k/8/8/8/8/8/4R3/4K3 w - -');
      final rookMoves = engine.movesFrom(position, mateSquareIndex('e2'));
      expect(rookMoves, isNotEmpty);
      for (final move in rookMoves) {
        expect(
          mateColOf(move.to),
          mateColOf(mateSquareIndex('e2')),
          reason: 'a pinned rook may only move along the e file',
        );
      }
      expect(
        rookMoves.map((move) => move.uci),
        containsAll(<String>['e2e8', 'e2e3']),
      );
    });

    test('the king may not move into check or beside the other king', () {
      final position = ChessPosition.parseFen('8/8/8/8/8/3k4/8/3K4 w - -');
      final kingMoves = engine
          .movesFrom(position, mateSquareIndex('d1'))
          .map((move) => move.uci)
          .toSet();
      expect(kingMoves, {'d1c1', 'd1e1'});
    });

    test('pawn promotion offers all four pieces and can mate', () {
      final position = ChessPosition.parseFen('7k/5P2/6K1/8/8/8/8/8 w - -');
      final pawnMoves = engine.movesFrom(position, mateSquareIndex('f7'));
      expect(pawnMoves.map((move) => move.uci).toSet(), {
        'f7f8q',
        'f7f8r',
        'f7f8b',
        'f7f8n',
      });
      expect(
        engine.isMatingMove(position, ChessMove.parseUci('f7f8q')),
        isTrue,
      );
      expect(
        engine.isMatingMove(position, ChessMove.parseUci('f7f8n')),
        isFalse,
        reason: 'underpromotion to knight gives no check here',
      );
    });

    test('castling works, and not through check', () {
      final open = ChessPosition.parseFen('r3k2r/8/8/8/8/8/8/R3K2R w KQkq -');
      final moves = open.legalMoves().map((move) => move.uci).toSet();
      expect(moves, containsAll(<String>['e1g1', 'e1c1']));
      final castled = open.apply(ChessMove.parseUci('e1g1'));
      expect(castled.pieceAt(mateSquareIndex('g1')), 'K');
      expect(castled.pieceAt(mateSquareIndex('f1')), 'R');
      expect(castled.castling & kCastleWhiteKing, 0);

      // Black rook f8 covers f1, the square the king crosses.
      final throughCheck = ChessPosition.parseFen(
        '5rk1/8/8/8/8/8/8/4K2R w K -',
      );
      expect(
        throughCheck.legalMoves().map((move) => move.uci),
        isNot(contains('e1g1')),
      );
    });

    test('en passant captures, and the en passant pin is illegal', () {
      final capture = ChessPosition.parseFen('4k3/8/8/3pP3/8/8/8/4K3 w - d6');
      expect(capture.legalMoves().map((move) => move.uci), contains('e5d6'));
      final after = capture.apply(ChessMove.parseUci('e5d6'));
      expect(after.pieceAt(mateSquareIndex('d6')), 'P');
      expect(after.pieceAt(mateSquareIndex('d5')), isNull);

      // Capturing en passant removes both pawns and opens the rook
      // line from a5 to the white king on e5.
      final pinned = ChessPosition.parseFen('8/8/8/rPp1K3/8/8/8/4k3 w - c6');
      expect(
        pinned.legalMoves().map((move) => move.uci),
        isNot(contains('b5c6')),
      );
    });

    test('checkmate and stalemate are told apart', () {
      final mate = ChessPosition.parseFen('7k/6Q1/6K1/8/8/8/8/8 b - -');
      expect(mate.isCheckmate, isTrue);
      expect(mate.isStalemate, isFalse);

      final stalemate = ChessPosition.parseFen('7k/5Q2/7K/8/8/8/8/8 b - -');
      expect(stalemate.isStalemate, isTrue);
      expect(stalemate.isCheckmate, isFalse);
    });

    test('fen placement round trips', () {
      for (final puzzle in engine.pool) {
        expect(puzzle.position.placementFen, puzzle.placement);
      }
      expect(
        ChessPosition.start().placementFen,
        'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR',
      );
    });
  });

  group('MateInOneEngine pool', () {
    test('the pool holds at least 48 distinct sparse positions', () {
      expect(engine.poolSize, greaterThanOrEqualTo(48));
      final placements = engine.pool.map((puzzle) => puzzle.placement).toSet();
      expect(
        placements.length,
        engine.poolSize,
        reason: 'no duplicate positions in the pool',
      );
      for (final puzzle in engine.pool) {
        expect(
          puzzle.pieceCount,
          inInclusiveRange(4, 10),
          reason: '${puzzle.placement} must stay sparse',
        );
      }
    });

    test('every pool position has exactly one mating move', () {
      for (final puzzle in engine.pool) {
        expect(
          engine.verifyPuzzle(puzzle),
          isTrue,
          reason:
              '${puzzle.placement} must have one mate, '
              '${puzzle.solutionUci}',
        );
        expect(puzzle.position.matingMoves(), [puzzle.solution]);
      }
    });

    test('the mate is a search among checks, not the only check', () {
      for (final puzzle in engine.pool) {
        final position = puzzle.position;
        final legal = position.legalMoves();
        final checks = legal
            .where((move) => position.apply(move).inCheck(false))
            .length;
        expect(
          legal.length,
          greaterThanOrEqualTo(15),
          reason: '${puzzle.placement} is too thin',
        );
        expect(
          checks,
          greaterThanOrEqualTo(3),
          reason: '${puzzle.placement} must offer decoy checks',
        );
      }
    });

    test('dealt positions need no castling or en passant ruling', () {
      for (final puzzle in engine.pool) {
        expect(puzzle.position.castling, 0);
        expect(puzzle.position.enPassant, isNull);
        expect(puzzle.position.whiteToMove, isTrue);
        expect(
          puzzle.position.inCheck(false),
          isFalse,
          reason: 'Black may not start in check on White to move',
        );
      }
    });

    test('generate never redeals the excluded position', () {
      final rng = Random(7);
      for (var i = 0; i < 40; i++) {
        final dealt = engine.generate(random: rng, excludeIndex: 3);
        expect(dealt.index, isNot(3));
        expect(engine.verifyPuzzle(dealt.puzzle), isTrue);
      }
    });
  });

  group('MateInOneNotifier', () {
    test('tap piece, tap destination, mate solves', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mateInOneProvider.notifier);
      final start = container.read(mateInOneProvider);
      final solution = start.puzzle.solution;

      notifier.tapCell(solution.from);
      expect(container.read(mateInOneProvider).selectedCell, solution.from);
      notifier.tapCell(solution.to);

      final state = container.read(mateInOneProvider);
      expect(state.isSolved, isTrue);
      expect(state.position.isCheckmate, isTrue);
      expect(state.attempts, 0);
    });

    test('a wrong legal move is feedback only, never unwinnable', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mateInOneProvider.notifier);
      final start = container.read(mateInOneProvider);
      final wrong = start.position.legalMoves().firstWhere(
        (move) => move != start.puzzle.solution,
      );

      notifier.tapCell(wrong.from);
      notifier.tapCell(wrong.to);
      var state = container.read(mateInOneProvider);
      expect(state.isSolved, isFalse);
      expect(state.attempts, 1);
      expect(state.feedback, isNot(MateInOneFeedback.none));
      expect(state.wrongFrom, wrong.from);
      expect(state.wrongTo, wrong.to);
      expect(
        state.position.placementFen,
        start.puzzle.placement,
        reason: 'the board must not change on a wrong move',
      );

      // The same position still solves after the mistake.
      final solution = start.puzzle.solution;
      notifier.tapCell(solution.from);
      notifier.tapCell(solution.to);
      state = container.read(mateInOneProvider);
      expect(state.isSolved, isTrue);
      expect(state.attempts, 1);
    });

    test('check that is not mate says so', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mateInOneProvider.notifier);
      final start = container.read(mateInOneProvider);
      final decoyCheck = start.position.legalMoves().firstWhere(
        (move) =>
            move != start.puzzle.solution &&
            start.position.apply(move).inCheck(false),
      );

      notifier.tapCell(decoyCheck.from);
      notifier.tapCell(decoyCheck.to);
      expect(
        container.read(mateInOneProvider).feedback,
        MateInOneFeedback.checkNotMate,
      );
    });

    test('an illegal destination keeps the selection and costs nothing', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mateInOneProvider.notifier);
      final start = container.read(mateInOneProvider);
      final from = start.puzzle.solution.from;
      final destinations = engine
          .movesFrom(start.position, from)
          .map((move) => move.to)
          .toSet();
      final illegal = List<int>.generate(64, (cell) => cell).firstWhere(
        (cell) =>
            cell != from &&
            !destinations.contains(cell) &&
            (start.position.pieceAt(cell) == null ||
                !mateIsWhitePiece(start.position.pieceAt(cell)!)),
      );

      notifier.tapCell(from);
      notifier.tapCell(illegal);
      final state = container.read(mateInOneProvider);
      expect(state.feedback, MateInOneFeedback.illegal);
      expect(state.selectedCell, from);
      expect(state.attempts, 0);
      expect(state.isSolved, isFalse);
    });

    test('the hint selects the mating piece without solving', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mateInOneProvider.notifier);
      final start = container.read(mateInOneProvider);

      notifier.hint();
      final state = container.read(mateInOneProvider);
      expect(state.hintCell, start.puzzle.solution.from);
      expect(state.selectedCell, start.puzzle.solution.from);
      expect(state.isSolved, isFalse);
    });

    test('undo, restart and new game behave', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mateInOneProvider.notifier);
      final start = container.read(mateInOneProvider);

      notifier.solve();
      expect(container.read(mateInOneProvider).isSolved, isTrue);
      notifier.undo();
      var state = container.read(mateInOneProvider);
      expect(state.isSolved, isFalse);
      expect(state.position.placementFen, start.puzzle.placement);

      notifier.restart();
      state = container.read(mateInOneProvider);
      expect(state.poolIndex, start.poolIndex);
      expect(state.attempts, 0);
      expect(state.isSolved, isFalse);

      notifier.newGame();
      state = container.read(mateInOneProvider);
      expect(state.poolIndex, isNot(start.poolIndex));
      expect(state.attempts, 0);
      expect(state.isSolved, isFalse);
    });

    test('promotion waits for the piece choice', () {
      final puzzle = MateInOnePuzzle(
        placement: '7k/5P2/6K1/8/8/8/8/8',
        solutionUci: 'f7f8q',
      );
      final container = ProviderContainer(
        overrides: [
          mateInOneProvider.overrideWith(() => _FixedNotifier(puzzle)),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(mateInOneProvider.notifier);

      notifier.tapCell(mateSquareIndex('f7'));
      notifier.tapCell(mateSquareIndex('f8'));
      var state = container.read(mateInOneProvider);
      expect(state.awaitingPromotion, isTrue);
      expect(state.isSolved, isFalse);

      // Knight gives no check: feedback, board unchanged, try again.
      notifier.choosePromotion('N');
      state = container.read(mateInOneProvider);
      expect(state.awaitingPromotion, isFalse);
      expect(state.feedback, MateInOneFeedback.notCheck);
      expect(state.position.placementFen, puzzle.placement);

      notifier.tapCell(mateSquareIndex('f7'));
      notifier.tapCell(mateSquareIndex('f8'));
      notifier.choosePromotion('Q');
      state = container.read(mateInOneProvider);
      expect(state.isSolved, isTrue);
      expect(state.position.pieceAt(mateSquareIndex('f8')), 'Q');
    });
  });
}
