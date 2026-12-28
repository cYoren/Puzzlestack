import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/lits/lits_engine.dart';
import 'package:puzzle/ui/features/games/lits/lits_provider.dart';

const engine = LitsEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LitsEngine', () {
    test('every pool board has exactly one answer', () {
      for (final size in LitsSize.values) {
        for (final puzzle in engine.pool(size)) {
          final answers = engine.exactSolutions(puzzle, limit: 2);
          expect(
            answers,
            hasLength(1),
            reason: '${size.name} ${puzzle.key} must have one answer',
          );
          expect(
            answers.single,
            puzzle.solution,
            reason: '${size.name} unique answer is the dealt one',
          );
        }
      }
    });

    test('the exact counter can find a second answer when one exists', () {
      // Six 2x3 block regions: many shadings fit, so a counter that
      // always says one would be caught here.
      final regions = <int>[];
      for (var row = 0; row < 6; row++) {
        for (var col = 0; col < 6; col++) {
          regions.add((row ~/ 2) * 2 + (col ~/ 3));
        }
      }
      final puzzle = LitsPuzzle(
        size: LitsSize.feed,
        regions: regions,
        solution: List<bool>.filled(36, false),
      );
      expect(engine.countSolutions(puzzle, limit: 2), 2);
    });

    test('propagation finishes every pool board without guessing', () {
      for (final size in LitsSize.values) {
        for (final puzzle in engine.pool(size)) {
          final result = engine.propagate(puzzle);
          expect(result.consistent, isTrue, reason: size.name);
          expect(
            result.solved,
            isTrue,
            reason: '${size.name} ${puzzle.key} needs a guess',
          );
          for (var cell = 0; cell < puzzle.cellCount; cell++) {
            expect(
              result.marks[cell],
              litsMarkOfSolution(puzzle.solution[cell]),
              reason: '${size.name} cell $cell',
            );
          }
        }
      }
    });

    test('reflections are the same shape, and O is not a shape', () {
      // Z classifies as S, J classifies as L: the same-shape touching
      // ban covers mirror images, pinned here so it cannot drift.
      expect(
        LitsEngine.shapeOfCoords([(0, 0), (0, 1), (1, 1), (1, 2)]),
        LitsShape.s,
      );
      expect(
        LitsEngine.shapeOfCoords([(0, 1), (0, 2), (1, 0), (1, 1)]),
        LitsShape.s,
      );
      expect(
        LitsEngine.shapeOfCoords([(0, 1), (1, 1), (2, 1), (2, 0)]),
        LitsShape.l,
      );
      expect(
        LitsEngine.shapeOfCoords([(0, 0), (1, 0), (2, 0), (2, 1)]),
        LitsShape.l,
      );
      expect(
        LitsEngine.shapeOfCoords([(0, 0), (0, 1), (0, 2), (1, 1)]),
        LitsShape.t,
      );
      expect(
        LitsEngine.shapeOfCoords([(0, 0), (1, 0), (2, 0), (3, 0)]),
        LitsShape.i,
      );
      // The O tetromino is a 2x2 block and never appears.
      expect(
        LitsEngine.shapeOfCoords([(0, 0), (0, 1), (1, 0), (1, 1)]),
        isNull,
      );
      // Disconnected and wrong-count sets are not tetrominoes.
      expect(
        LitsEngine.shapeOfCoords([(0, 0), (0, 2), (2, 0), (2, 2)]),
        isNull,
      );
      expect(LitsEngine.shapeOfCoords([(0, 0), (0, 1), (0, 2)]), isNull);
    });

    test('unknown is its own state, and a tap cycles all three', () {
      expect(kLitsUnknown, isNot(kLitsShaded));
      expect(kLitsUnknown, isNot(kLitsEmpty));
      var mark = kLitsUnknown;
      mark = nextLitsMark(mark);
      expect(mark, kLitsShaded);
      mark = nextLitsMark(mark);
      expect(mark, kLitsEmpty);
      mark = nextLitsMark(mark);
      expect(mark, kLitsUnknown);
    });

    test('the answer solves by the rules, blank and flipped do not', () {
      final puzzle = engine.generate(LitsSize.feed, random: Random(6));
      final answerMarks = [
        for (final isShaded in puzzle.solution)
          isShaded ? kLitsShaded : kLitsUnknown,
      ];
      // Empty notes are not required: shading the tetrominoes alone,
      // with every other cell still unknown, is a win.
      expect(puzzle.isSolvedMarks(answerMarks), isTrue);
      expect(
        puzzle.isSolvedMarks(List<int>.filled(puzzle.cellCount, kLitsUnknown)),
        isFalse,
      );
      // One shaded cell moved breaks its region tetromino.
      final flipped = [...answerMarks];
      final shadedCell = puzzle.solution.indexWhere((b) => b);
      final emptyCell = puzzle.solution.indexWhere((b) => !b);
      flipped[shadedCell] = kLitsUnknown;
      flipped[emptyCell] = kLitsShaded;
      expect(puzzle.isSolvedMarks(flipped), isFalse);
    });

    test('conflicts flag a full 2x2 on the player marks alone', () {
      final puzzle = engine.generate(LitsSize.feed, random: Random(7));
      final marks = List<int>.filled(puzzle.cellCount, kLitsUnknown);
      for (final cell in [0, 1, 6, 7]) {
        marks[cell] = kLitsShaded;
      }
      expect(puzzle.conflicts(marks), containsAll([0, 1, 6, 7]));
      expect(
        puzzle.conflicts(List<int>.filled(puzzle.cellCount, kLitsUnknown)),
        isEmpty,
      );
    });

    test('conflicts flag same shapes touching orthogonally', () {
      // Left half region 0, right half region 1, the rest unused.
      // Region 0 shades an L along row 2 with a foot up at column 2.
      // Region 1 shades an L down column 4 with a foot left at row 2.
      // They touch at (2,2) and (2,3), form no 2x2, and both are L,
      // so exactly the touching cells are flagged.
      final regions = [
        for (var cell = 0; cell < 36; cell++) cell % 6 < 3 ? 0 : 1,
      ];
      final puzzle = LitsPuzzle(
        size: LitsSize.feed,
        regions: regions,
        solution: List<bool>.filled(36, false),
      );
      final marks = List<int>.filled(36, kLitsUnknown);
      for (final (row, col) in [
        (2, 0), (2, 1), (2, 2), (1, 2), // region 0, L
        (0, 4), (1, 4), (2, 4), (2, 3), // region 1, L
      ]) {
        marks[row * 6 + col] = kLitsShaded;
      }
      expect(puzzle.shapeOfRegion(marks, 0), LitsShape.l);
      expect(puzzle.shapeOfRegion(marks, 1), LitsShape.l);
      expect(puzzle.conflicts(marks), {2 * 6 + 2, 2 * 6 + 3});
      // Diagonal touching is fine: unshade the touching cell of
      // region 1 and the flag clears, leaving an unfinished region.
      marks[2 * 6 + 3] = kLitsUnknown;
      expect(puzzle.conflicts(marks), isEmpty);
    });

    test('the hint never disagrees with the one answer', () {
      final rng = Random(8);
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(LitsSize.feed, random: rng);
        final marks = List<int>.filled(puzzle.cellCount, kLitsUnknown);
        final found = engine.hint(puzzle, marks);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(found!.value, litsMarkOfSolution(puzzle.solution[found.cell]));
      }
    });

    test('the hint is applied, not merely outlined, and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(litsProvider.notifier);

      notifier.hint();
      final first = container.read(litsProvider);
      final cell = first.hintCell;
      expect(cell, isNotNull);
      expect(
        first.marks[cell!],
        litsMarkOfSolution(first.puzzle.solution[cell]),
        reason: 'the hint must write the proved mark',
      );

      notifier.hint();
      final second = container.read(litsProvider);
      expect(
        second.hintCell,
        isNot(cell),
        reason: 'a second hint is about a different cell',
      );
    });

    test('a board can be finished through the ordinary tap input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(litsProvider.notifier);
      final start = container.read(litsProvider);
      expect(start.size, LitsSize.feed);
      expect(start.rows, 6);
      expect(start.cols, 6);

      // One tap shades. Only the tetromino cells need tapping: empty
      // notes are optional, so the rest stay unknown at the win.
      for (var cell = 0; cell < start.puzzle.cellCount; cell++) {
        if (start.puzzle.solution[cell]) notifier.cycle(cell);
      }
      final after = container.read(litsProvider);
      expect(after.shaded, after.size.shadedTarget);
      expect(after.isSolved, isTrue);
    });

    test('easy is 6x5 with 5 regions, and setSize deals it', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(litsProvider.notifier);

      notifier.setSize(LitsSize.easy);
      final easy = container.read(litsProvider);
      expect(easy.rows, 6);
      expect(easy.cols, 5);
      expect(easy.puzzle.regionCount, 5);
      expect(easy.size.shadedTarget, 20);
    });

    test('undo takes back a tap, restart blanks the same puzzle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(litsProvider.notifier);
      final start = container.read(litsProvider);

      notifier.cycle(0);
      expect(container.read(litsProvider).marks[0], kLitsShaded);
      notifier.undo();
      expect(container.read(litsProvider).marks[0], kLitsUnknown);

      notifier.cycle(1);
      notifier.cycle(2);
      notifier.restart();
      final restarted = container.read(litsProvider);
      expect(restarted.puzzle, same(start.puzzle));
      expect(restarted.shaded, 0);
      expect(restarted.isSolved, isFalse);
      // Restart itself is undoable.
      notifier.undo();
      expect(container.read(litsProvider).shaded, 2);
    });

    test('solve drops the answer and undo takes it back', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(litsProvider.notifier);

      notifier.solve();
      final solved = container.read(litsProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.shaded, solved.size.shadedTarget);

      notifier.undo();
      final back = container.read(litsProvider);
      expect(back.isSolved, isFalse);
      expect(back.shaded, 0);
    });
  });
}
