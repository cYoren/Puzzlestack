import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/chocona/chocona_engine.dart';
import 'package:puzzle/ui/features/games/chocona/chocona_provider.dart';

const engine = ChoconaEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ChoconaEngine', () {
    test('every generated board has exactly one answer', () {
      final rng = Random(3);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(ChoconaSize.small, random: rng);
        expect(
          engine.countSolutions(puzzle, limit: 2),
          1,
          reason: '#$i must have one answer',
        );
        expect(puzzle.fill, inInclusiveRange(0.24, 0.56), reason: '#$i fill');
        expect(
          puzzle.regionSizes.every((s) => s >= 3 && s <= 6),
          isTrue,
          reason: '#$i region sizes stay 3 to 6',
        );
      }
    });

    test('the exact counter can find a second answer when one exists', () {
      // No numbers at all: many shadings fit, so a counter that always
      // says one would be caught here.
      final puzzle = ChoconaPuzzle(
        size: ChoconaSize.small,
        regions: [
          [0, 1, 2, 3, 4],
          [5, 6, 7, 8, 9],
          [10, 11, 12, 13, 14],
          [15, 16, 17, 18, 19],
          [20, 21, 22, 23, 24],
        ],
        clues: List<int?>.filled(5, null),
        solution: List<bool>.filled(25, false),
      );
      expect(engine.countSolutions(puzzle, limit: 2), 2);
    });

    test('propagation finishes every dealt board', () {
      final rng = Random(4);
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(ChoconaSize.small, random: rng);
        final result = engine.propagate(puzzle);
        expect(result.consistent, isTrue, reason: '#$i');
        expect(
          result.solved,
          isTrue,
          reason: '#$i needs a guess, so it cannot ship',
        );
      }
    });

    test('a number counts shaded cells, and its cell may be shaded', () {
      final rng = Random(5);
      final puzzle = engine.generate(ChoconaSize.small, random: rng);
      for (var region = 0; region < puzzle.regions.length; region++) {
        final clue = puzzle.clues[region];
        if (clue == null) continue;
        expect(clue, puzzle.shadedInSolution(region), reason: 'region $region');
        // The printed number sits on one cell of its region.
        expect(puzzle.clueAt(puzzle.clueCells[region]), clue);
        expect(puzzle.regionOf[puzzle.clueCells[region]], region);
      }
    });

    test('unknown is its own state, and a tap cycles all three', () {
      expect(kChoconaUnknown, isNot(kChoconaBlack));
      expect(kChoconaUnknown, isNot(kChoconaWhite));
      var mark = kChoconaUnknown;
      mark = nextChoconaMark(mark);
      expect(mark, kChoconaBlack);
      mark = nextChoconaMark(mark);
      expect(mark, kChoconaWhite);
      mark = nextChoconaMark(mark);
      expect(mark, kChoconaUnknown);
    });

    test('a dealt board with nothing marked is not solved', () {
      final puzzle = engine.generate(ChoconaSize.small, random: Random(6));
      expect(
        puzzle.isSolvedMarks(
          List<int>.filled(puzzle.cellCount, kChoconaUnknown),
        ),
        isFalse,
      );
      // The answer with one cell flipped breaks a count or a rectangle.
      final flipped = [
        for (final isBlack in puzzle.solution) choconaMarkOfSolution(isBlack),
      ];
      flipped[0] = flipped[0] == kChoconaBlack ? kChoconaWhite : kChoconaBlack;
      expect(puzzle.isSolvedMarks(flipped), isFalse);
      // The answer itself, judged by the rule, is solved.
      final answer = [
        for (final isBlack in puzzle.solution) choconaMarkOfSolution(isBlack),
      ];
      expect(puzzle.isSolvedMarks(answer), isTrue);
    });

    test('a satisfied region is judged on the player marks alone', () {
      final puzzle = engine.generate(ChoconaSize.small, random: Random(7));
      final region = puzzle.clues.indexWhere((clue) => clue != null);
      expect(region, greaterThanOrEqualTo(0));
      final answerMarks = [
        for (final isBlack in puzzle.solution) choconaMarkOfSolution(isBlack),
      ];
      expect(puzzle.isRegionSatisfied(answerMarks, region), isTrue);
      final blank = List<int>.filled(puzzle.cellCount, kChoconaUnknown);
      // Blank marks satisfy only a region that counts zero shaded cells.
      expect(
        puzzle.isRegionSatisfied(blank, region),
        puzzle.clues[region] == 0,
      );
    });

    test('the hint never disagrees with the one answer', () {
      final rng = Random(8);
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(ChoconaSize.small, random: rng);
        final marks = List<int>.filled(puzzle.cellCount, kChoconaUnknown);
        final found = engine.hint(puzzle, marks);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(
          found!.value,
          choconaMarkOfSolution(puzzle.solution[found.cell]),
        );
      }
    });

    test('the hint is applied, not merely outlined, and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(choconaProvider.notifier);

      notifier.hint();
      final first = container.read(choconaProvider);
      final cell = first.hintCell;
      expect(cell, isNotNull);
      expect(
        first.marks[cell!],
        choconaMarkOfSolution(first.puzzle.solution[cell]),
        reason: 'the hint must write the proved mark',
      );

      notifier.hint();
      final second = container.read(choconaProvider);
      expect(
        second.hintCell,
        isNot(cell),
        reason: 'a second hint is about a different cell',
      );
    });

    test('a board can be finished through the ordinary tap input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(choconaProvider.notifier);
      final start = container.read(choconaProvider);
      expect(start.size, ChoconaSize.small);
      expect(start.rows, 5);
      expect(start.cols, 5);

      for (var cell = 0; cell < start.puzzle.cellCount; cell++) {
        // One tap for shaded, two for white: unknown, shaded, white.
        notifier.cycle(cell);
        if (!start.puzzle.solution[cell]) notifier.cycle(cell);
      }
      final after = container.read(choconaProvider);
      expect(after.decided, after.puzzle.cellCount);
      expect(after.isSolved, isTrue);
    });

    test('undo takes back a tap, restart blanks the same puzzle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(choconaProvider.notifier);
      final start = container.read(choconaProvider);

      notifier.cycle(0);
      expect(container.read(choconaProvider).marks[0], kChoconaBlack);
      notifier.undo();
      expect(container.read(choconaProvider).marks[0], kChoconaUnknown);

      notifier.cycle(1);
      notifier.cycle(2);
      notifier.restart();
      final restarted = container.read(choconaProvider);
      expect(restarted.puzzle, same(start.puzzle));
      expect(restarted.decided, 0);
      expect(restarted.isSolved, isFalse);
      // Restart itself is undoable.
      notifier.undo();
      expect(container.read(choconaProvider).decided, 2);
    });

    test('solve drops the answer and undo takes it back', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(choconaProvider.notifier);

      notifier.solve();
      final solved = container.read(choconaProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.decided, solved.puzzle.cellCount);

      notifier.undo();
      final back = container.read(choconaProvider);
      expect(back.isSolved, isFalse);
      expect(back.decided, 0);
    });

    test('newGame deals a fresh 5x5 board', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(choconaProvider.notifier);
      notifier.cycle(0);
      notifier.newGame();
      final fresh = container.read(choconaProvider);
      expect(fresh.rows, 5);
      expect(fresh.cols, 5);
      expect(fresh.decided, 0);
      expect(fresh.isSolved, isFalse);
      expect(notifier.canUndo, isFalse);
    });
  });
}
