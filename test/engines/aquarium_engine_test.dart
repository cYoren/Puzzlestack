import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/aquarium/aquarium_engine.dart';
import 'package:puzzle/ui/features/games/aquarium/aquarium_provider.dart';

const engine = AquariumEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AquariumEngine', () {
    test('a generated board is a legal filling', () {
      final rng = Random(1);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        expect(
          puzzle.isLegalLevels(puzzle.solutionLevels),
          isTrue,
          reason: '#$i',
        );
        // Water never floats: in each tank, every filled cell has only
        // filled tank cells below it, and same-row tank cells agree.
        final marks = puzzle.solutionMarks;
        for (var tank = 0; tank < puzzle.tankCount; tank++) {
          final cut = puzzle.cutOf(tank, puzzle.solutionLevels[tank]);
          for (final cell in puzzle.tanks[tank]) {
            final expected = puzzle.rowOf(cell) >= cut
                ? kAquariumWater
                : kAquariumDry;
            expect(marks[cell], expected, reason: '#$i tank $tank');
          }
        }
      }
    });

    test('the clues are read off the answer, not chosen', () {
      final puzzle = engine.generate(random: Random(2));
      final marks = puzzle.solutionMarks;
      for (var row = 0; row < puzzle.rows; row++) {
        var water = 0;
        for (var col = 0; col < puzzle.cols; col++) {
          if (marks[puzzle.cell(row, col)] == kAquariumWater) water++;
        }
        expect(puzzle.rowClues[row], water, reason: 'row $row');
      }
      for (var col = 0; col < puzzle.cols; col++) {
        var water = 0;
        for (var row = 0; row < puzzle.rows; row++) {
          if (marks[puzzle.cell(row, col)] == kAquariumWater) water++;
        }
        expect(puzzle.colClues[col], water, reason: 'col $col');
      }
      expect(
        puzzle.rowClues.fold(0, (a, b) => a + b),
        puzzle.colClues.fold(0, (a, b) => a + b),
      );
      expect(puzzle.rowClues.fold(0, (a, b) => a + b), puzzle.solutionFilled);
    });

    test('every generated board has exactly one answer', () {
      final rng = Random(3);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        final count = engine.countSolutions(puzzle, cap: 2);
        expect(count.solutions, 1, reason: '#$i must have one answer');
        expect(count.firstLevels, puzzle.solutionLevels, reason: '#$i');
      }
    });

    test('deduction finishes every board the generator ships', () {
      final rng = Random(4);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        final deduction = engine.deduce(puzzle);
        expect(
          deduction.solved,
          isTrue,
          reason: '#$i needs a guess, so it cannot ship',
        );
        expect(deduction.levels, puzzle.solutionLevels, reason: '#$i');
        expect(deduction.rounds, greaterThanOrEqualTo(2), reason: '#$i');
      }
    });

    test('an empty board is not an answer', () {
      final puzzle = engine.generate(random: Random(5));
      final empty = [
        for (var tank = 0; tank < puzzle.tankCount; tank++)
          puzzle.emptyLevel(tank),
      ];
      // The fill filter keeps at least 30% of cells wet, so empty can never
      // accidentally be the solution.
      expect(puzzle.isLegalLevels(empty), isFalse);
      expect(engine.isSolved(puzzle, empty), isFalse);
    });

    test('one tank at the wrong level is not an answer', () {
      final puzzle = engine.generate(random: Random(6));
      final almost = [...puzzle.solutionLevels];
      almost[0] = (almost[0] + 1) % puzzle.levelCuts[0].length;
      expect(puzzle.isLegalLevels(almost), isFalse);
    });

    test('a wrong row clue is not an answer', () {
      final puzzle = engine.generate(random: Random(7));
      final lying = AquariumPuzzle(
        size: puzzle.size,
        tankOf: puzzle.tankOf,
        rowClues: [
          (puzzle.rowClues.first + 1) % (puzzle.cols + 1),
          ...puzzle.rowClues.skip(1),
        ],
        colClues: puzzle.colClues,
        solutionLevels: puzzle.solutionLevels,
      );
      expect(lying.isLegalLevels(lying.solutionLevels), isFalse);
      expect(engine.countSolutions(lying, cap: 2).solutions, 0);
    });

    test('the hint agrees with the answer', () {
      final rng = Random(8);
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(random: rng);
        final empty = [
          for (var tank = 0; tank < puzzle.tankCount; tank++)
            puzzle.emptyLevel(tank),
        ];
        final found = engine.hint(puzzle, empty);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(
          found!.level,
          puzzle.solutionLevels[found.tank],
          reason: 'the hint must be true of the one answer',
        );
      }
    });

    test('a tap fills to that row and tapping water drains below it', () {
      final puzzle = engine.generate(random: Random(9));
      // A tank spanning at least two rows, so fill and drain differ.
      final tank = [
        for (var t = 0; t < puzzle.tankCount; t++)
          if (puzzle.levelCuts[t].length >= 3) t,
      ].first;
      final levels = [
        for (var t = 0; t < puzzle.tankCount; t++) puzzle.emptyLevel(t),
      ];
      final topCell = puzzle.tanks[tank].reduce(
        (a, b) => puzzle.rowOf(a) <= puzzle.rowOf(b) ? a : b,
      );
      final topRow = puzzle.rowOf(topCell);
      final topCol = puzzle.colOf(topCell);

      // Dry slice: fill up to that row, the fullest level.
      final filled = puzzle.levelAfterTap(levels, topRow, topCol);
      expect(filled, 0);
      levels[tank] = filled;

      // Water at the surface: drain to below that row, one level down.
      final drained = puzzle.levelAfterTap(levels, topRow, topCol);
      expect(drained, 1);
      levels[tank] = drained;

      // The same slice is dry now, so tapping it fills back up.
      expect(puzzle.levelAfterTap(levels, topRow, topCol), 0);
    });

    test('the hint is applied, not merely outlined', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(aquariumProvider.notifier);
      final start = container.read(aquariumProvider);
      final puzzle = start.puzzle;

      // Every tank at its solution level except tank 0, set wrong.
      notifier.restart();
      final wrongLevel =
          (puzzle.solutionLevels[0] + 1) % puzzle.levelCuts[0].length;
      notifier.setLevel(0, wrongLevel);
      for (var tank = 1; tank < puzzle.tankCount; tank++) {
        notifier.setLevel(tank, puzzle.solutionLevels[tank]);
      }
      expect(container.read(aquariumProvider).isSolved, isFalse);

      notifier.hint();

      final after = container.read(aquariumProvider);
      expect(
        after.hintTank,
        0,
        reason: 'the only disagreeing tank is the wrong one',
      );
      expect(
        after.levels[0],
        puzzle.solutionLevels[0],
        reason: 'the hint must write the proved level',
      );
      expect(
        after.isSolved,
        isTrue,
        reason: 'the board is complete once fixed',
      );
    });

    test('the hint writes into a fresh board and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(aquariumProvider.notifier);

      notifier.hint();
      final first = container.read(aquariumProvider);
      final tank = first.hintTank;
      expect(tank, isNotNull);
      expect(first.levels[tank!], first.puzzle.solutionLevels[tank]);

      notifier.hint();
      final second = container.read(aquariumProvider);
      // A second hint may still be needed; when it is, it is about a
      // different tank, never the same one outlined again.
      if (second.hintTank != null && !first.isSolved) {
        expect(second.hintTank, isNot(tank));
      }
    });

    test('a board can be finished through the tap input path', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(aquariumProvider.notifier);
      notifier.restart();
      final puzzle = container.read(aquariumProvider).puzzle;

      // One tap per tank that holds water in the solution: tap a dry slice
      // on the solution surface row and the tank fills to exactly there.
      // Empty solution tanks need no tap, they start empty.
      for (var tank = 0; tank < puzzle.tankCount; tank++) {
        final level = puzzle.solutionLevels[tank];
        if (level == puzzle.emptyLevel(tank)) continue;
        final cut = puzzle.cutOf(tank, level);
        final surfaceCell = puzzle.tanks[tank].firstWhere(
          (cell) => puzzle.rowOf(cell) == cut,
        );
        notifier.tapCell(puzzle.rowOf(surfaceCell), puzzle.colOf(surfaceCell));
      }

      final after = container.read(aquariumProvider);
      expect(after.levels, puzzle.solutionLevels);
      expect(after.isSolved, isTrue);
      expect(after.marks, puzzle.solutionMarks);
    });

    test('undo walks back and restart drains the same board', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(aquariumProvider.notifier);
      notifier.restart();
      final puzzle = container.read(aquariumProvider).puzzle;
      final empty = [
        for (var tank = 0; tank < puzzle.tankCount; tank++)
          puzzle.emptyLevel(tank),
      ];

      notifier.setLevel(0, 0);
      expect(container.read(aquariumProvider).canUndo, isTrue);
      notifier.undo();
      final undone = container.read(aquariumProvider);
      expect(undone.levels, empty);
      expect(undone.canUndo, isFalse);

      notifier.solve();
      expect(container.read(aquariumProvider).isSolved, isTrue);
      notifier.restart();
      final restarted = container.read(aquariumProvider);
      expect(restarted.puzzle, same(puzzle));
      expect(restarted.levels, empty);
      expect(restarted.isSolved, isFalse);
      expect(restarted.canUndo, isFalse);
    });
  });
}
