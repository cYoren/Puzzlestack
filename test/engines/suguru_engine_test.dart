import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/suguru/suguru_engine.dart';
import 'package:puzzle/ui/features/games/suguru/suguru_provider.dart';

const engine = SuguruEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SuguruEngine', () {
    test('a generated board is a legal 5x5 filling', () {
      final rng = Random(1);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(random: rng);
        expect(puzzle.rows, 5, reason: '#$i feed size');
        expect(puzzle.cols, 5, reason: '#$i feed size');
        expect(
          engine.isLegal(puzzle.regions, puzzle.solution),
          isTrue,
          reason: '#$i solution must obey its own rule',
        );
        // Givens are on the board and agree with the answer.
        for (var cell = 0; cell < puzzle.cellCount; cell++) {
          if (puzzle.isGiven(cell)) {
            expect(
              puzzle.givens[cell],
              puzzle.solution[cell],
              reason: '#$i given $cell',
            );
          }
        }
        expect(puzzle.givensCount, greaterThan(0), reason: '#$i');
        expect(
          puzzle.givensCount,
          lessThan(puzzle.cellCount),
          reason: '#$i must leave decisions to the player',
        );
      }
    });

    test('every region holds exactly 1 to its size', () {
      final rng = Random(2);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(random: rng);
        for (final cells in puzzle.regionCells) {
          expect(
            cells.length,
            inInclusiveRange(3, 5),
            reason: '#$i region size',
          );
          final values = {for (final cell in cells) puzzle.solution[cell]};
          expect(values, {
            for (var v = 1; v <= cells.length; v++) v,
          }, reason: '#$i region of ${cells.length}');
        }
        expect(
          puzzle.regionSizes.fold(0, (a, b) => a + b),
          puzzle.cellCount,
          reason: '#$i regions tile the board',
        );
      }
    });

    test('equal numbers never touch, diagonals included', () {
      final rng = Random(3);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(random: rng);
        for (var row = 0; row < 5; row++) {
          for (var col = 0; col < 5; col++) {
            final value = puzzle.solution[row * 5 + col];
            for (var dr = -1; dr <= 1; dr++) {
              for (var dc = -1; dc <= 1; dc++) {
                if (dr == 0 && dc == 0) continue;
                final r = row + dr;
                final c = col + dc;
                if (r < 0 || r >= 5 || c < 0 || c >= 5) continue;
                expect(
                  puzzle.solution[r * 5 + c],
                  isNot(value),
                  reason: '#$i ($row,$col) touches ($r,$c)',
                );
              }
            }
          }
        }
      }
    });

    test('a diagonal touch is illegal even when regions are right', () {
      // Regions are the rows. (row + col) % 5 + 1 puts 1..5 in every
      // row, but equal numbers touch on the anti-diagonal.
      final regions = [for (var cell = 0; cell < 25; cell++) cell ~/ 5];
      final diagonal = [
        for (var row = 0; row < 5; row++)
          for (var col = 0; col < 5; col++) (row + col) % 5 + 1,
      ];
      expect(engine.isLegal(regions, diagonal), isFalse);
      // Stepping by 2 per row keeps equals apart, diagonals included.
      final legal = [
        for (var row = 0; row < 5; row++)
          for (var col = 0; col < 5; col++) (2 * row + col) % 5 + 1,
      ];
      expect(engine.isLegal(regions, legal), isTrue);
    });

    test('every generated board has exactly one answer', () {
      final rng = Random(4);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        expect(
          engine.countSolutions(puzzle.regions, puzzle.givens, limit: 2),
          1,
          reason: '#$i must have one answer',
        );
      }
    });

    test('no generated board needs a guess', () {
      final rng = Random(5);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        final propagated = engine.propagate(puzzle.regions, puzzle.givens);
        expect(
          propagated,
          isNotNull,
          reason: '#$i propagation stalls, so it cannot ship',
        );
        expect(
          propagated,
          puzzle.solution,
          reason: '#$i propagation must land on the one answer',
        );
        expect(engine.propagationSolves(puzzle), isTrue, reason: '#$i');
      }
    });

    test('empty is its own state, not a digit', () {
      final puzzle = engine.generate(random: Random(6));
      expect(kSuguruEmpty, 0);
      expect(puzzle.solution.contains(kSuguruEmpty), isFalse);
      expect(
        engine.isSolved(puzzle, [...puzzle.givens]),
        isFalse,
        reason: 'the dealt board is not pre-solved',
      );
      expect(engine.isSolved(puzzle, [...puzzle.solution]), isTrue);
    });

    test('conflicts come from own marks only, never the solution', () {
      final puzzle = engine.generate(random: Random(7));
      final marks = [...puzzle.givens];
      expect(
        engine.conflicts(puzzle, marks),
        isEmpty,
        reason: 'givens alone never conflict',
      );

      // A wrong digit that breaks no visible rule is not flagged: the
      // feedback must not leak the answer.
      var placed = -1;
      for (var cell = 0; cell < marks.length && placed == -1; cell++) {
        if (puzzle.isGiven(cell)) continue;
        for (var value = 1; value <= puzzle.regionSizeAt(cell); value++) {
          if (value == puzzle.solution[cell]) continue;
          marks[cell] = value;
          if (engine.conflicts(puzzle, marks).isEmpty) {
            placed = cell;
            break;
          }
          marks[cell] = kSuguruEmpty;
        }
      }
      expect(
        placed,
        isNot(-1),
        reason: 'some wrong digit should be visibly legal',
      );
      expect(marks[placed], isNot(puzzle.solution[placed]));

      // Duplicating a given inside its region flags the player cell,
      // not the given.
      final given = puzzle.givens.indexWhere((v) => v != kSuguruEmpty);
      final region = puzzle.regionCells[puzzle.regions[given]];
      final target = region.firstWhere((cell) => !puzzle.isGiven(cell));
      final clash = [...puzzle.givens];
      clash[target] = puzzle.givens[given];
      final flagged = engine.conflicts(puzzle, clash);
      expect(flagged, contains(target));
      expect(flagged, isNot(contains(given)));
    });

    test('the hint is applied, not merely outlined, and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(suguruProvider.notifier);

      notifier.hint();
      final first = container.read(suguruProvider);
      final cell = first.hintCell;
      expect(cell, isNotNull, reason: 'a fair board always has a step');
      expect(
        first.marks[cell!],
        first.puzzle.solution[cell],
        reason: 'the hint must write the proved digit',
      );
      expect(first.puzzle.isGiven(cell), isFalse);

      notifier.hint();
      final second = container.read(suguruProvider);
      expect(
        second.hintCell,
        isNot(cell),
        reason: 'a second hint is about a different cell',
      );
      expect(
        second.marks[second.hintCell!],
        second.puzzle.solution[second.hintCell!],
      );
    });

    test('tap cycles 1 to region size then empty, givens never move', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(suguruProvider.notifier);
      final start = container.read(suguruProvider);
      final blank = start.marks.indexOf(kSuguruEmpty);
      final size = start.puzzle.regionSizeAt(blank);

      for (var value = 1; value <= size; value++) {
        notifier.cycle(blank);
        expect(container.read(suguruProvider).marks[blank], value);
      }
      notifier.cycle(blank);
      expect(container.read(suguruProvider).marks[blank], kSuguruEmpty);

      final given = start.puzzle.givens.indexWhere((v) => v != kSuguruEmpty);
      notifier.cycle(given);
      expect(
        container.read(suguruProvider).marks[given],
        start.puzzle.givens[given],
      );
    });

    test('undo, restart and solve go through the ordinary path', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(suguruProvider.notifier);
      final start = container.read(suguruProvider);
      final blank = start.marks.indexOf(kSuguruEmpty);

      notifier.cycle(blank);
      expect(container.read(suguruProvider).marks[blank], 1);
      expect(notifier.canUndo, isTrue);
      notifier.undo();
      expect(container.read(suguruProvider).marks, start.puzzle.givens);
      expect(notifier.canUndo, isFalse);

      notifier.cycle(blank);
      notifier.restart();
      final restarted = container.read(suguruProvider);
      expect(restarted.marks, restarted.puzzle.givens);
      expect(restarted.isSolved, isFalse);
      expect(notifier.canUndo, isFalse);

      notifier.solve();
      final solved = container.read(suguruProvider);
      expect(solved.marks, solved.puzzle.solution);
      expect(solved.isSolved, isTrue);
    });

    test('a board can be finished through taps alone', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(suguruProvider.notifier);
      final start = container.read(suguruProvider);
      for (var cell = 0; cell < start.puzzle.cellCount; cell++) {
        if (start.puzzle.isGiven(cell)) continue;
        for (var tap = 0; tap < start.puzzle.solution[cell]; tap++) {
          notifier.cycle(cell);
        }
      }
      final done = container.read(suguruProvider);
      expect(done.marks, done.puzzle.solution);
      expect(done.isSolved, isTrue);
    });
  });
}
