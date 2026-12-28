import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/tracks/tracks_board.dart';
import 'package:puzzle/ui/features/games/tracks/tracks_engine.dart';
import 'package:puzzle/ui/features/games/tracks/tracks_provider.dart';

const engine = TracksEngine();

void main() {
  group('TracksEngine', () {
    test('a generated board is one legal track from A to B', () {
      final rng = Random(11);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        expect(puzzle.rows, kTracksSize, reason: '#$i');
        expect(puzzle.cols, kTracksSize, reason: '#$i');
        expect(puzzle.trackLength, kTracksLength, reason: '#$i');
        expect(puzzle.isLegal(puzzle.solution), isTrue, reason: '#$i');
        // A on the left edge, B on the right edge, path ends agree.
        expect(puzzle.colOf(puzzle.start), 0, reason: '#$i');
        expect(puzzle.colOf(puzzle.goal), kTracksSize - 1, reason: '#$i');
        expect(puzzle.path.first, puzzle.start, reason: '#$i');
        expect(puzzle.path.last, puzzle.goal, reason: '#$i');
        expect(
          puzzle.path.toSet().length,
          kTracksLength,
          reason: '#$i path revisits a cell',
        );
        // Consecutive path cells are neighbours and link to each other.
        for (var step = 0; step + 1 < puzzle.path.length; step++) {
          final a = puzzle.path[step];
          final b = puzzle.path[step + 1];
          final distance =
              (puzzle.rowOf(a) - puzzle.rowOf(b)).abs() +
              (puzzle.colOf(a) - puzzle.colOf(b)).abs();
          expect(distance, 1, reason: '#$i step $step');
        }
        // Endpoints hold one in-grid link, the rest of the track two,
        // and no piece points off the grid.
        for (var cell = 0; cell < puzzle.cellCount; cell++) {
          final links = linkCount(puzzle.solution[cell]);
          if (puzzle.isEndpoint(cell)) {
            expect(links, 1, reason: '#$i endpoint $cell');
          } else {
            expect(links, anyOf(0, 2), reason: '#$i cell $cell');
          }
        }
      }
    });

    test('the counts are read off the track, not chosen', () {
      final rng = Random(12);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        for (var row = 0; row < puzzle.rows; row++) {
          var laid = 0;
          for (var col = 0; col < puzzle.cols; col++) {
            if (puzzle.solution[puzzle.cell(row, col)] != 0) laid++;
          }
          expect(puzzle.rowCounts[row], laid, reason: '#$i row $row');
        }
        for (var col = 0; col < puzzle.cols; col++) {
          var laid = 0;
          for (var row = 0; row < puzzle.rows; row++) {
            if (puzzle.solution[puzzle.cell(row, col)] != 0) laid++;
          }
          expect(puzzle.colCounts[col], laid, reason: '#$i col $col');
        }
        expect(puzzle.rowCounts.fold(0, (a, b) => a + b), kTracksLength);
        expect(puzzle.colCounts.fold(0, (a, b) => a + b), kTracksLength);
      }
    });

    test('every generated board has exactly one answer', () {
      final rng = Random(13);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        final result = engine.solve(puzzle, limit: 2);
        expect(result.solutions.length, 1, reason: '#$i must have one track');
        expect(
          result.solutions.single,
          puzzle.solution,
          reason: '#$i the one answer is the dealt track',
        );
      }
    });

    test('propagation alone finishes every board, no guessing', () {
      final rng = Random(14);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        final result = engine.solve(puzzle);
        expect(
          result.propagationSolved,
          isTrue,
          reason: '#$i needs a guess, so it cannot ship',
        );
        expect(result.forcedCells, puzzle.cellCount, reason: '#$i');
        expect(
          result.provedMasks,
          puzzle.solution,
          reason: '#$i propagation proves the dealt track',
        );
      }
    });

    test('givens stay inside the cap and match the track', () {
      final rng = Random(15);
      for (var i = 0; i < 12; i++) {
        final puzzle = engine.generate(random: rng);
        expect(
          puzzle.givenCount,
          lessThanOrEqualTo(kTracksMaxGivens),
          reason: '#$i',
        );
        for (final entry in puzzle.givens.entries) {
          expect(
            puzzle.isEndpoint(entry.key),
            isFalse,
            reason: '#$i given on an endpoint',
          );
          expect(
            entry.value,
            puzzle.solution[entry.key],
            reason: '#$i given at ${entry.key}',
          );
          expect(linkCount(entry.value), 2, reason: '#$i');
        }
        // The dealt pieces are exactly the givens, nothing pre-laid
        // that the clues did not print.
        final pieces = puzzle.initialPieces();
        for (var cell = 0; cell < puzzle.cellCount; cell++) {
          expect(
            pieces[cell],
            puzzle.givens[cell] ?? kTracksUntouched,
            reason: '#$i cell $cell',
          );
        }
      }
    });

    test('an unfinished or wrong board is not an answer', () {
      final puzzle = engine.generate(random: Random(16));
      expect(puzzle.isSolvedPieces(puzzle.initialPieces()), isFalse);
      expect(
        puzzle.isSolvedPieces(List<int>.filled(puzzle.cellCount, kTracksBlank)),
        isFalse,
      );
      // The answer with one track piece erased.
      final almost = engine.solvedPieces(puzzle);
      final interior = puzzle.path[3];
      almost[interior] = kTracksBlank;
      expect(puzzle.isSolvedPieces(almost), isFalse);
      // The answer with one extra piece on empty ground: counts break.
      final extra = engine.solvedPieces(puzzle);
      final empty = puzzle.solution.indexOf(0);
      extra[empty] = (1 << kDirNorth) | (1 << kDirSouth);
      expect(puzzle.isSolvedPieces(extra), isFalse);
      // A lying row count rejects the true track.
      final lying = TracksPuzzle(
        rowCounts: [
          (puzzle.rowCounts.first + 1) % (puzzle.cols + 1),
          ...puzzle.rowCounts.skip(1),
        ],
        colCounts: puzzle.colCounts,
        start: puzzle.start,
        goal: puzzle.goal,
        solution: puzzle.solution,
        path: puzzle.path,
        givens: puzzle.givens,
      );
      expect(lying.isLegal(puzzle.solution), isFalse);
    });

    test('dragging lays and lifts one segment between neighbours', () {
      final puzzle = engine.generate(random: Random(17));
      final pieces = puzzle.initialPieces();
      // Lay the first path segment whose two cells are both free: a
      // given's links are printed, so they can be neither laid nor
      // lifted by the player.
      var at = 0;
      while (puzzle.isGiven(puzzle.path[at]) ||
          puzzle.isGiven(puzzle.path[at + 1])) {
        at++;
      }
      final first = puzzle.path[at];
      final second = puzzle.path[at + 1];
      final laid = engine.applyDraw(puzzle, pieces, first, second);
      expect(laid, isNotNull);
      expect(laid![first], greaterThan(0));
      expect(laid[second], greaterThan(0));
      // The same drag lifts it again.
      final lifted = engine.applyDraw(puzzle, laid, first, second);
      expect(lifted, isNotNull);
      expect(lifted![first], kTracksUntouched);
      expect(lifted[second], kTracksUntouched);
      // Non-neighbours cannot be dragged between.
      expect(engine.applyDraw(puzzle, pieces, 0, puzzle.cellCount - 1), isNull);
      // A given cannot be changed: dragging along a link it does not
      // hold is refused, and its segment cannot be lifted.
      if (puzzle.givens.isNotEmpty) {
        final given = puzzle.givens.keys.first;
        final mask = puzzle.givens[given]!;
        for (var dir = 0; dir < 4; dir++) {
          final row = puzzle.rowOf(given) + const [-1, 0, 1, 0][dir];
          final col = puzzle.colOf(given) + const [0, 1, 0, -1][dir];
          if (row < 0 || row >= puzzle.rows || col < 0 || col >= puzzle.cols) {
            continue;
          }
          final neighbour = puzzle.cell(row, col);
          final result = engine.applyDraw(puzzle, pieces, given, neighbour);
          if (mask & (1 << dir) == 0) {
            expect(
              result,
              isNull,
              reason: 'drag off a given link must be refused',
            );
          } else if (result != null) {
            expect(result[given], mask, reason: 'the given itself is fixed');
          }
        }
      }
    });

    test('the whole track can be laid through the drag path', () {
      final puzzle = engine.generate(random: Random(18));
      var pieces = puzzle.initialPieces();
      for (var step = 0; step + 1 < puzzle.path.length; step++) {
        final next = engine.applyDraw(
          puzzle,
          pieces,
          puzzle.path[step],
          puzzle.path[step + 1],
        );
        // A segment between two givens, or already laid by an earlier
        // drag into a given, is already down and needs no move.
        if (next != null) pieces = next;
      }
      expect(puzzle.isSolvedPieces(pieces), isTrue);
    });

    test('tap marks blank, clears, and erases a piece', () {
      final puzzle = engine.generate(random: Random(19));
      final pieces = puzzle.initialPieces();
      final empty = [
        for (var cell = 0; cell < puzzle.cellCount; cell++)
          if (puzzle.solution[cell] == 0) cell,
      ].first;
      final marked = engine.applyTap(puzzle, pieces, empty);
      expect(marked![empty], kTracksBlank);
      final cleared = engine.applyTap(puzzle, marked, empty);
      expect(cleared![empty], kTracksUntouched);
      // The A cell never takes a blank mark.
      expect(engine.applyTap(puzzle, pieces, puzzle.start), isNull);
      // Erasing a laid piece removes the links into it.
      final solved = engine.solvedPieces(puzzle);
      final interior = puzzle.path.firstWhere(
        (cell) => !puzzle.isEndpoint(cell) && !puzzle.isGiven(cell),
      );
      final erased = engine.applyTap(puzzle, solved, interior);
      expect(erased![interior], kTracksUntouched);
      expect(puzzle.isSolvedPieces(erased), isFalse);
    });

    test('untouched, blank and track are three different states', () {
      expect(kTracksUntouched, isNot(kTracksBlank));
      expect(kTracksBlank, isNot(0));
      expect(kTracksUntouched, isNot(0));
    });

    test('the hint writes a proved piece and moves on', () {
      final puzzle = engine.generate(random: Random(20));
      var pieces = puzzle.initialPieces();
      final first = engine.hint(puzzle, pieces);
      expect(first, isNotNull, reason: 'a fair board always has a step');
      // The proved value is true of the one answer.
      final answerValue = puzzle.solution[first!.cell] == 0
          ? kTracksBlank
          : puzzle.solution[first.cell];
      expect(first.value, answerValue);
      pieces = engine.applyHint(puzzle, pieces, first);
      expect(pieces[first.cell], first.value);
      final second = engine.hint(puzzle, pieces);
      if (second != null) {
        expect(
          second.cell,
          isNot(first.cell),
          reason: 'a second hint is about a different cell',
        );
      }
      // Hinting to the end finishes the board through proved pieces.
      var guard = 0;
      while (!puzzle.isSolvedPieces(pieces) && guard++ < 100) {
        final found = engine.hint(puzzle, pieces);
        expect(found, isNotNull, reason: 'hint ran dry before the end');
        pieces = engine.applyHint(puzzle, pieces, found!);
      }
      expect(puzzle.isSolvedPieces(pieces), isTrue);
    });

    test('the board offers neighbour drags and a tap, nothing else', () {
      final puzzle = engine.generate(random: Random(21));
      final state = TracksState(puzzle: puzzle, pieces: puzzle.initialPieces());
      final board = TracksBoard(state: state);
      final startRef = board.cell(puzzle.rowOf(puzzle.start), 0);
      final moves = board.movesFor(startRef);
      expect(moves, isNotEmpty);
      for (final move in moves) {
        expect(
          move.target,
          isNotNull,
          reason: 'a drag move names its target cell',
        );
        final distance =
            (move.source.a - move.target!.a).abs() +
            (move.source.b - move.target!.b).abs();
        expect(distance, 1, reason: 'drags go to a neighbour only');
      }
      final empty = puzzle.solution.indexOf(0);
      final tap = board.tapMove(
        board.cell(puzzle.rowOf(empty), puzzle.colOf(empty)),
      );
      expect(tap, isNotNull);
      expect(tap!.target, isNull, reason: 'a tap has no target');
    });
  });

  group('TracksNotifier', () {
    test('hint applies, undo restores, restart resets, solve finishes', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(tracksProvider.notifier);
      final start = container.read(tracksProvider);
      expect(start.isSolved, isFalse);
      expect(start.laid, start.puzzle.givenCount);

      notifier.hint();
      final hinted = container.read(tracksProvider);
      expect(hinted.hintCell, isNotNull);
      final cell = hinted.hintCell!;
      final answerValue = hinted.puzzle.solution[cell] == 0
          ? kTracksBlank
          : hinted.puzzle.solution[cell];
      expect(
        hinted.pieces[cell],
        answerValue,
        reason: 'the hint writes the proved piece, not an outline',
      );

      notifier.undo();
      final undone = container.read(tracksProvider);
      expect(undone.pieces, start.pieces);
      expect(undone.canUndo, isFalse);

      notifier.hint();
      notifier.restart();
      final restarted = container.read(tracksProvider);
      expect(restarted.pieces, restarted.puzzle.initialPieces());
      expect(restarted.isSolved, isFalse);
      expect(restarted.canUndo, isFalse);

      notifier.solve();
      final solved = container.read(tracksProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.laid, kTracksLength);
      // Undo still works after solve.
      notifier.undo();
      expect(container.read(tracksProvider).isSolved, isFalse);
    });

    test('drawing through the notifier lays track', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(tracksProvider.notifier);
      final puzzle = container.read(tracksProvider).puzzle;
      notifier.draw(puzzle.start, puzzle.path[1]);
      final state = container.read(tracksProvider);
      expect(state.pieces[puzzle.start], puzzle.solution[puzzle.start]);
      expect(state.canUndo, isTrue);
    });
  });
}
