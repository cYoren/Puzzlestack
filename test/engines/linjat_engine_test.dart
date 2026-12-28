import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/linjat/linjat_engine.dart';
import 'package:puzzle/ui/features/games/linjat/linjat_provider.dart';

const engine = LinjatEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LinjatEngine', () {
    test('a dealt board is 6x6 with seven lines', () {
      final puzzle = engine.generate(random: Random(1));
      expect(puzzle.rows, 6);
      expect(puzzle.cols, 6);
      expect(puzzle.clues.length, 7);
      expect(puzzle.solution.length, 7);
    });

    test('every dealt board has exactly one answer', () {
      final rng = Random(2);
      for (var i = 0; i < 12; i++) {
        final puzzle = engine.generate(random: rng);
        // The exact solver re-derives the answer from clues and dots alone.
        expect(
          engine.countSolutions(puzzle, limit: 2),
          1,
          reason: 'board #$i must have one answer',
        );
      }
    });

    test('propagation finishes every dealt board, no guessing', () {
      final rng = Random(3);
      for (var i = 0; i < 12; i++) {
        final puzzle = engine.generate(random: rng);
        final proved = engine.propagationSolution(puzzle);
        expect(
          proved,
          isNotNull,
          reason: 'board #$i needs a guess, so it cannot ship',
        );
        expect(
          proved,
          puzzle.solution,
          reason: 'board #$i: the proof must land on the stored answer',
        );
      }
    });

    test(
      'each solution line is exactly its number long, counting the clue',
      () {
        final rng = Random(4);
        for (var i = 0; i < 8; i++) {
          final puzzle = engine.generate(random: rng);
          for (var clue = 0; clue < puzzle.clues.length; clue++) {
            final cells = puzzle.solution[clue].cellsFor(
              puzzle.clues[clue],
              puzzle.cols,
            );
            expect(
              cells.length,
              puzzle.clues[clue].length,
              reason: 'board #$i clue $clue length',
            );
            expect(
              cells,
              contains(puzzle.clues[clue].cell(puzzle.cols)),
              reason: 'board #$i clue $clue must sit on its own line',
            );
            final straight =
                cells.every(
                  (c) => c ~/ puzzle.cols == cells.first ~/ puzzle.cols,
                ) ||
                cells.every(
                  (c) => c % puzzle.cols == cells.first % puzzle.cols,
                );
            expect(
              straight,
              isTrue,
              reason: 'board #$i clue $clue is straight',
            );
          }
        }
      },
    );

    test('the solution covers every dot and no two lines share a cell', () {
      final rng = Random(5);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        final used = <int>{};
        for (var clue = 0; clue < puzzle.clues.length; clue++) {
          for (final cell in puzzle.solution[clue].cellsFor(
            puzzle.clues[clue],
            puzzle.cols,
          )) {
            expect(
              used.add(cell),
              isTrue,
              reason: 'board #$i cell $cell is shared by two lines',
            );
          }
        }
        for (final dot in puzzle.dots) {
          expect(
            used,
            contains(dot),
            reason: 'board #$i dot $dot is uncovered',
          );
        }
        expect(engine.isSolved(puzzle, puzzle.solution), isTrue);
      }
    });

    test('dots never sit on a clue and clues never share a cell', () {
      final rng = Random(6);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        final clueCells = {
          for (final clue in puzzle.clues) clue.cell(puzzle.cols),
        };
        expect(clueCells.length, puzzle.clues.length);
        expect(puzzle.dots.toSet().intersection(clueCells), isEmpty);
      }
    });

    test('no legal placement covers another number or leaves the board', () {
      final rng = Random(7);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        for (var clue = 0; clue < puzzle.clues.length; clue++) {
          final options = engine.placementsFor(puzzle, clue);
          expect(
            options,
            contains(puzzle.solution[clue]),
            reason: 'board #$i clue $clue: the answer must be reachable',
          );
          for (final placement in options) {
            final cells = placement.cellsFor(puzzle.clues[clue], puzzle.cols);
            for (final cell in cells) {
              expect(cell, inInclusiveRange(0, puzzle.cellCount - 1));
              final owner = puzzle.clueIndexAt(cell);
              expect(
                owner == null || owner == clue,
                isTrue,
                reason: 'board #$i clue $clue covers clue $owner',
              );
            }
          }
        }
      }
    });

    test('an ungrown line, a shared cell and an uncovered dot all fail', () {
      // Two 2s whose lines can cross on cell 6 without touching a number.
      final puzzle = LinjatPuzzle(
        rows: 6,
        cols: 6,
        clues: const [
          LinjatClue(row: 0, col: 0, length: 2),
          LinjatClue(row: 1, col: 1, length: 2),
        ],
        dots: const [1, 7, 8],
        solution: const [
          LinjatPlacement(LinjatDirection.horizontal, 0),
          LinjatPlacement(LinjatDirection.horizontal, 0),
        ],
      );
      expect(engine.isSolved(puzzle, puzzle.solution), isTrue);
      expect(
        engine.isSolved(puzzle, [puzzle.solution.first, null]),
        isFalse,
        reason: 'a clue with no line is not solved',
      );
      expect(
        engine.isSolved(puzzle, const [
          LinjatPlacement(LinjatDirection.vertical, 0),
          LinjatPlacement(LinjatDirection.horizontal, 1),
        ]),
        isFalse,
        reason: 'both lines cover cell 6, so they cross',
      );
      final extraDot = LinjatPuzzle(
        rows: 6,
        cols: 6,
        clues: puzzle.clues,
        dots: const [1, 7, 8, 35],
        solution: puzzle.solution,
      );
      expect(
        engine.isSolved(extraDot, extraDot.solution),
        isFalse,
        reason: 'dot 35 is covered by no line',
      );
    });

    test('the hint proves a placement the answer agrees with', () {
      final rng = Random(8);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(random: rng);
        final empty = List<LinjatPlacement?>.filled(puzzle.clues.length, null);
        final found = engine.hint(puzzle, empty);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(
          found!.placement,
          puzzle.solution[found.clue],
          reason: 'board #$i: the hint must be true of the one answer',
        );
        expect(
          engine.hint(puzzle, puzzle.solution),
          isNull,
          reason: 'nothing left to prove on a finished board',
        );
      }
    });

    test('the generator throws rather than deal an unproved board', () {
      expect(
        () => engine.generate(random: Random(9), attempts: 0),
        throwsStateError,
      );
    });
  });

  group('LinjatNotifier', () {
    test('tapping a clue cycles placements and back to no line', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(linjatProvider.notifier);
      final start = container.read(linjatProvider);
      final clue = start.puzzle.clues.first;
      final options = engine.placementsFor(start.puzzle, 0);

      notifier.tapCell(clue.cell(start.puzzle.cols));
      var state = container.read(linjatProvider);
      expect(state.selectedClue, 0);
      expect(state.placements[0], options.first);

      for (var i = 0; i < options.length; i++) {
        notifier.tapCell(clue.cell(start.puzzle.cols));
      }
      state = container.read(linjatProvider);
      expect(
        state.placements[0],
        isNull,
        reason: 'cycling past the last placement clears the line',
      );
    });

    test('tapping a covered cell selects its clue', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(linjatProvider.notifier);
      notifier.solve();
      final solved = container.read(linjatProvider);
      expect(solved.isSolved, isTrue);
      notifier.restart();
      final cleared = container.read(linjatProvider);
      expect(cleared.placedLines, 0);
      expect(cleared.isSolved, isFalse);
      expect(
        cleared.puzzle,
        same(solved.puzzle),
        reason: 'restart keeps the same board',
      );

      notifier.cycleClue(0);
      final placed = container.read(linjatProvider);
      final covered = placed.placements[0]!
          .cellsFor(placed.puzzle.clues[0], placed.puzzle.cols)
          .firstWhere(
            (cell) => placed.puzzle.clueIndexAt(cell) == null,
            orElse: () => -1,
          );
      if (covered >= 0) {
        notifier.tapCell(covered);
        expect(container.read(linjatProvider).selectedClue, 0);
      }
    });

    test('undo walks back one move at a time', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(linjatProvider.notifier);
      notifier.cycleClue(0);
      notifier.cycleClue(1);
      expect(container.read(linjatProvider).placedLines, 2);
      notifier.undo();
      var state = container.read(linjatProvider);
      expect(state.placements[1], isNull);
      expect(state.placements[0], isNotNull);
      notifier.undo();
      state = container.read(linjatProvider);
      expect(state.placedLines, 0);
      notifier.undo();
      expect(
        container.read(linjatProvider).placedLines,
        0,
        reason: 'undo with no history is a no-op',
      );
    });

    test('the hint is applied, not merely outlined', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(linjatProvider.notifier);
      notifier.hint();
      final state = container.read(linjatProvider);
      expect(state.hintClue, isNotNull);
      expect(
        state.placements[state.hintClue!],
        state.puzzle.solution[state.hintClue!],
        reason: 'the proved placement must be written into the state',
      );
      // Hinting to the end finishes the board through the ordinary path.
      for (var i = 0; i < state.puzzle.clues.length; i++) {
        notifier.hint();
      }
      expect(container.read(linjatProvider).isSolved, isTrue);
    });
  });
}
