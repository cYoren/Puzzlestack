import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/yin_yang/yin_yang_engine.dart';
import 'package:puzzle/ui/features/games/yin_yang/yin_yang_provider.dart';

const engine = YinYangEngine();

YinYangPuzzle handPuzzle(List<int> givens) => YinYangPuzzle(
  givens: givens,
  solution: List<bool>.filled(kYinYangCells, false),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('YinYangEngine', () {
    test('every generated board has exactly one answer', () {
      final rng = Random(3);
      for (var i = 0; i < 10; i++) {
        final puzzle = engine.generate(random: rng);
        expect(
          engine.countSolutions(puzzle, limit: 2),
          1,
          reason: '#$i must have one answer',
        );
        expect(
          puzzle.blackShare,
          inInclusiveRange(0.30, 0.70),
          reason: '#$i black share',
        );
        expect(
          puzzle.givenCount,
          inInclusiveRange(5, 14),
          reason: '#$i givens',
        );
      }
    });

    test('the exact counter can find a second answer when one exists', () {
      // No givens at all: many shadings fit, so a counter that always
      // says one would be caught here.
      final puzzle = handPuzzle(
        List<int>.filled(kYinYangCells, kYinYangUnknown),
      );
      expect(engine.countSolutions(puzzle, limit: 2), 2);
    });

    test('the exact counter finds no answer for contradictory givens', () {
      // A monochromatic 2x2 block of givens breaks the rule outright.
      final givens = List<int>.filled(kYinYangCells, kYinYangUnknown);
      for (final cell in [0, 1, kYinYangCols, kYinYangCols + 1]) {
        givens[cell] = kYinYangBlack;
      }
      expect(engine.countSolutions(handPuzzle(givens), limit: 2), 0);
      expect(engine.propagate(handPuzzle(givens)).consistent, isFalse);
    });

    test('propagation finishes every dealt board without guessing', () {
      final rng = Random(4);
      for (var i = 0; i < 10; i++) {
        final puzzle = engine.generate(random: rng);
        final result = engine.propagate(puzzle);
        expect(result.consistent, isTrue, reason: '#$i');
        expect(
          result.solved,
          isTrue,
          reason: '#$i needs a guess, so it cannot ship',
        );
        for (var cell = 0; cell < puzzle.cellCount; cell++) {
          expect(
            result.marks[cell],
            yinYangMarkOfSolution(puzzle.solution[cell]),
            reason: '#$i cell $cell propagation disagrees with the answer',
          );
        }
      }
    });

    test('unknown is its own state, and a tap cycles all three', () {
      expect(kYinYangUnknown, isNot(kYinYangBlack));
      expect(kYinYangUnknown, isNot(kYinYangWhite));
      var mark = kYinYangUnknown;
      mark = nextYinYangMark(mark);
      expect(mark, kYinYangBlack);
      mark = nextYinYangMark(mark);
      expect(mark, kYinYangWhite);
      mark = nextYinYangMark(mark);
      expect(mark, kYinYangUnknown);
    });

    test('a dealt board at its givens is not solved', () {
      final puzzle = engine.generate(random: Random(6));
      expect(puzzle.isSolvedMarks([...puzzle.givens]), isFalse);
      expect(
        puzzle.isSolvedMarks(List<int>.filled(puzzle.cellCount, kYinYangWhite)),
        isFalse,
      );
      // The answer with one given flipped breaks the givens.
      final flipped = [
        for (final isBlack in puzzle.solution) yinYangMarkOfSolution(isBlack),
      ];
      final given = puzzle.givens.indexWhere((mark) => mark != kYinYangUnknown);
      flipped[given] = flipped[given] == kYinYangBlack
          ? kYinYangWhite
          : kYinYangBlack;
      expect(puzzle.isSolvedMarks(flipped), isFalse);
    });

    test('a monochromatic 2x2 block is not a solve, and is reported', () {
      final puzzle = handPuzzle(
        List<int>.filled(kYinYangCells, kYinYangUnknown),
      );
      final marks = List<int>.filled(kYinYangCells, kYinYangWhite);
      for (final cell in [0, 1, kYinYangCols, kYinYangCols + 1]) {
        marks[cell] = kYinYangBlack;
      }
      expect(puzzle.isSolvedMarks(marks), isFalse);
      expect(
        puzzle.monoBlockCells(marks),
        containsAll([0, 1, kYinYangCols, kYinYangCols + 1]),
      );
    });

    test('disconnected colours are not a solve, even with no 2x2 block', () {
      // A checkerboard has no monochromatic 2x2, but each colour is
      // 18 separate cells, not one shape.
      final puzzle = handPuzzle(
        List<int>.filled(kYinYangCells, kYinYangUnknown),
      );
      final marks = [
        for (var row = 0; row < kYinYangRows; row++)
          for (var col = 0; col < kYinYangCols; col++)
            (row + col).isEven ? kYinYangBlack : kYinYangWhite,
      ];
      expect(puzzle.monoBlockCells(marks), isEmpty);
      expect(puzzle.componentCount(marks, kYinYangBlack), greaterThan(1));
      expect(puzzle.componentCount(marks, kYinYangWhite), greaterThan(1));
      expect(puzzle.isSolvedMarks(marks), isFalse);
    });

    test('the hint never disagrees with the one answer', () {
      final rng = Random(8);
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(random: rng);
        final found = engine.hint(puzzle, [...puzzle.givens]);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(
          puzzle.isGiven(found!.cell),
          isFalse,
          reason: 'a hint is never about a given cell',
        );
        expect(found.value, yinYangMarkOfSolution(puzzle.solution[found.cell]));
      }
    });

    test('the hint is applied, not merely outlined, and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(yinYangProvider.notifier);

      notifier.hint();
      final first = container.read(yinYangProvider);
      final cell = first.hintCell;
      expect(cell, isNotNull);
      expect(
        first.marks[cell!],
        yinYangMarkOfSolution(first.puzzle.solution[cell]),
        reason: 'the hint must write the proved mark',
      );

      notifier.hint();
      final second = container.read(yinYangProvider);
      expect(
        second.hintCell,
        isNot(cell),
        reason: 'a second hint is about a different cell',
      );
    });

    test('given cells are locked against taps', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(yinYangProvider.notifier);
      final start = container.read(yinYangProvider);
      final given = start.puzzle.givens.indexWhere(
        (mark) => mark != kYinYangUnknown,
      );
      expect(given, greaterThanOrEqualTo(0));

      notifier.cycle(given);
      final after = container.read(yinYangProvider);
      expect(after.marks[given], start.puzzle.givens[given]);
      expect(after.decided, start.decided);
      expect(
        notifier.canUndo,
        isFalse,
        reason: 'a locked tap pushes no history',
      );
    });

    test('a board can be finished through the ordinary tap input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(yinYangProvider.notifier);
      final start = container.read(yinYangProvider);
      expect(start.rows, 6);
      expect(start.cols, 6);
      expect(start.decided, start.puzzle.givenCount);

      for (var cell = 0; cell < start.puzzle.cellCount; cell++) {
        if (start.puzzle.isGiven(cell)) continue;
        // One tap for black, two for white: unknown, black, white.
        notifier.cycle(cell);
        if (!start.puzzle.solution[cell]) notifier.cycle(cell);
      }
      final after = container.read(yinYangProvider);
      expect(after.decided, after.puzzle.cellCount);
      expect(after.isSolved, isTrue);
    });

    test('undo takes back a tap, restart returns to the givens', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(yinYangProvider.notifier);
      final start = container.read(yinYangProvider);
      final free = [
        for (var cell = 0; cell < start.puzzle.cellCount; cell++)
          if (!start.puzzle.isGiven(cell)) cell,
      ];

      notifier.cycle(free[0]);
      expect(container.read(yinYangProvider).marks[free[0]], kYinYangBlack);
      notifier.undo();
      expect(container.read(yinYangProvider).marks[free[0]], kYinYangUnknown);

      notifier.cycle(free[1]);
      notifier.cycle(free[2]);
      notifier.restart();
      final restarted = container.read(yinYangProvider);
      expect(restarted.puzzle, same(start.puzzle));
      expect(restarted.marks, start.puzzle.givens);
      expect(restarted.decided, start.puzzle.givenCount);
      expect(restarted.isSolved, isFalse);
      // Restart itself is undoable.
      notifier.undo();
      expect(
        container.read(yinYangProvider).decided,
        start.puzzle.givenCount + 2,
      );
    });

    test('solve drops the answer and undo takes it back', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(yinYangProvider.notifier);
      final start = container.read(yinYangProvider);

      notifier.solve();
      final solved = container.read(yinYangProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.decided, solved.puzzle.cellCount);

      notifier.undo();
      final back = container.read(yinYangProvider);
      expect(back.isSolved, isFalse);
      expect(back.marks, start.puzzle.givens);
    });
  });
}
