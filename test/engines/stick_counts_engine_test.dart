import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/stick_counts/stick_counts_engine.dart';
import 'package:puzzle/ui/features/games/stick_counts/stick_counts_provider.dart';

const engine = StickCountsEngine();

/// A hand board that pins the two number meanings apart.
///
/// Row 0 is one horizontal stick of length 5 carrying a white 5. The
/// black cell at row 1, col 2 carries a black 2: the horizontal cells on
/// its left and right point their stick ends into it, while the
/// horizontal cells above and below do not, because their ends point
/// sideways. Same numeral family, different meaning, decided by the
/// colour of the cell it sits on.
StickCountsPuzzle handPuzzle() {
  const h = kStickHorizontal;
  const v = kStickVertical;
  const u = kStickUnknown;
  final blocks = List<bool>.filled(25, false);
  blocks[1 * 5 + 2] = true;
  blocks[3 * 5 + 2] = true;
  final whiteClues = List<int?>.filled(25, null);
  whiteClues[0] = 5;
  whiteClues[1 * 5 + 0] = 4;
  whiteClues[1 * 5 + 1] = 1;
  whiteClues[1 * 5 + 3] = 2;
  whiteClues[2 * 5 + 1] = 3;
  whiteClues[3 * 5 + 3] = 1;
  whiteClues[4 * 5 + 1] = 3;
  final blackClues = List<int?>.filled(25, null);
  blackClues[1 * 5 + 2] = 2;
  blackClues[3 * 5 + 2] = 2;
  return StickCountsPuzzle(
    size: StickCountsSize.small,
    blocks: blocks,
    whiteClues: whiteClues,
    blackClues: blackClues,
    solution: const [
      h, h, h, h, h, //
      v, h, u, h, h, //
      v, h, h, h, v, //
      v, h, u, h, v, //
      v, h, h, h, v, //
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('StickCountsEngine', () {
    test('every generated board has exactly one answer', () {
      final rng = Random(3);
      for (final size in StickCountsSize.values) {
        for (var i = 0; i < 6; i++) {
          final puzzle = engine.generate(size, random: rng);
          expect(
            engine.countSolutions(puzzle, limit: 2),
            1,
            reason: '${size.name} #$i must have one answer',
          );
          expect(
            puzzle.isSolvedMarks(puzzle.solution),
            isTrue,
            reason: '${size.name} #$i answer must satisfy the rules',
          );
        }
      }
    });

    test('a dealt board is unique even if a stick may carry two numbers', () {
      // Tatebo-Yokobo itself lets one stick hold two equal numbers; the
      // one-number rule is ours. Seeds 6005 and 6022 on 7x7 used to deal
      // boards with a second answer under the bare rule.
      for (final seed in [6005, 6022, 1, 2, 3]) {
        for (final size in StickCountsSize.values) {
          final puzzle = engine.generate(size, random: Random(seed));
          expect(
            engine
                .exactSolutions(puzzle, limit: 2, oneNumberPerStick: false)
                .length,
            1,
            reason: '${size.name} seed $seed',
          );
        }
      }
    });

    test('the exact counter can find a second answer when one exists', () {
      // No blocks and no clues: many layings fit, so a counter that
      // always says one would be caught here.
      final puzzle = StickCountsPuzzle(
        size: StickCountsSize.small,
        blocks: List<bool>.filled(25, false),
        whiteClues: List<int?>.filled(25, null),
        blackClues: List<int?>.filled(25, null),
        solution: List<int>.filled(25, kStickHorizontal),
      );
      expect(engine.countSolutions(puzzle, limit: 2), 2);
    });

    test('forced-cell propagation finishes every dealt board', () {
      final rng = Random(4);
      for (final size in StickCountsSize.values) {
        for (var i = 0; i < 4; i++) {
          final puzzle = engine.generate(size, random: rng);
          final result = engine.propagate(puzzle);
          expect(result.consistent, isTrue, reason: '${size.name} #$i');
          expect(
            result.solved,
            isTrue,
            reason: '${size.name} #$i needs a guess, so it cannot ship',
          );
          expect(
            result.marks,
            puzzle.solution,
            reason: '${size.name} #$i propagation lands on the answer',
          );
        }
      }
    });

    test('a white number is a stick length, a black number counts ends', () {
      final puzzle = handPuzzle();
      // White 5 on row 0: the stick through it is 5 cells long.
      expect(puzzle.whiteClues[0], 5);
      expect(puzzle.stickCells(puzzle.solution, 0), hasLength(5));
      // Black 2 at row 1, col 2: left and right ends point in, the
      // horizontal cells above and below do not.
      const black = 1 * 5 + 2;
      expect(puzzle.blackClues[black], 2);
      expect(puzzle.endsPointingIn(puzzle.solution, black), 2);
      expect(puzzle.isSolvedMarks(puzzle.solution), isTrue);
      expect(engine.countSolutions(puzzle, limit: 2), 1);

      // Turning the cell above the black cell vertical points a third
      // end into it and breaks the black 2.
      final turned = [...puzzle.solution];
      turned[0 * 5 + 2] = kStickVertical;
      expect(puzzle.endsPointingIn(turned, black), 3);
      expect(puzzle.isSolvedMarks(turned), isFalse);

      // A second white number on the row 0 stick breaks the rule even
      // when both numbers agree with the length.
      final twoNumbers = StickCountsPuzzle(
        size: puzzle.size,
        blocks: puzzle.blocks,
        whiteClues: [...puzzle.whiteClues]..[1] = 5,
        blackClues: puzzle.blackClues,
        solution: puzzle.solution,
      );
      expect(twoNumbers.isSolvedMarks(twoNumbers.solution), isFalse);
    });

    test('unknown is its own state, and a tap cycles all three', () {
      expect(kStickUnknown, isNot(kStickHorizontal));
      expect(kStickUnknown, isNot(kStickVertical));
      var mark = kStickUnknown;
      mark = nextStickMark(mark);
      expect(mark, kStickHorizontal);
      mark = nextStickMark(mark);
      expect(mark, kStickVertical);
      mark = nextStickMark(mark);
      expect(mark, kStickUnknown);
    });

    test('a dealt board with nothing marked is not solved', () {
      final puzzle = engine.generate(StickCountsSize.small, random: Random(6));
      expect(
        puzzle.isSolvedMarks(List<int>.filled(puzzle.cellCount, kStickUnknown)),
        isFalse,
      );
      // The answer with one white cell flipped breaks a clue.
      final flipped = [...puzzle.solution];
      final cell = puzzle.whiteCells.first;
      flipped[cell] = flipped[cell] == kStickHorizontal
          ? kStickVertical
          : kStickHorizontal;
      expect(puzzle.isSolvedMarks(flipped), isFalse);
    });

    test('clue feedback is judged on the player marks alone', () {
      final puzzle = handPuzzle();
      final blank = List<int>.filled(25, kStickUnknown);
      expect(puzzle.isWhiteClueSatisfied(blank, 0), isFalse);
      expect(puzzle.isBlackClueSatisfied(blank, 1 * 5 + 2), isFalse);
      expect(puzzle.isWhiteClueSatisfied(puzzle.solution, 0), isTrue);
      expect(puzzle.isBlackClueSatisfied(puzzle.solution, 1 * 5 + 2), isTrue);
      // A black clue that can no longer be reached reads as broken:
      // turn both side neighbours vertical and no end can point in.
      final starved = [...blank];
      starved[1 * 5 + 1] = kStickVertical;
      starved[1 * 5 + 3] = kStickVertical;
      starved[0 * 5 + 2] = kStickHorizontal;
      starved[2 * 5 + 2] = kStickHorizontal;
      expect(puzzle.isClueBroken(starved, 1 * 5 + 2), isTrue);
    });

    test('the hint never disagrees with the one answer', () {
      final rng = Random(8);
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(StickCountsSize.small, random: rng);
        final marks = List<int>.filled(puzzle.cellCount, kStickUnknown);
        final found = engine.hint(puzzle, marks);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(found!.value, puzzle.solution[found.cell]);
        expect(
          puzzle.isBlock(found.cell),
          isFalse,
          reason: 'a hint never writes on a black block',
        );
      }
    });

    test('the hint is applied, not merely outlined, and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(stickCountsProvider.notifier);

      notifier.hint();
      final first = container.read(stickCountsProvider);
      final cell = first.hintCell;
      expect(cell, isNotNull);
      expect(
        first.marks[cell!],
        first.puzzle.solution[cell],
        reason: 'the hint must write the proved direction',
      );

      notifier.hint();
      final second = container.read(stickCountsProvider);
      expect(
        second.hintCell,
        isNot(cell),
        reason: 'a second hint is about a different cell',
      );
    });

    test('a board can be finished through the ordinary tap input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(stickCountsProvider.notifier);
      final start = container.read(stickCountsProvider);
      expect(start.size, StickCountsSize.small);
      expect(start.rows, 5);
      expect(start.cols, 5);

      for (final cell in start.puzzle.whiteCells) {
        // One tap for horizontal, two for vertical.
        notifier.cycle(cell);
        if (start.puzzle.solution[cell] == kStickVertical) {
          notifier.cycle(cell);
        }
      }
      final after = container.read(stickCountsProvider);
      expect(after.decided, after.puzzle.whiteCount);
      expect(after.isSolved, isTrue);
    });

    test('black cells never cycle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(stickCountsProvider.notifier);
      final start = container.read(stickCountsProvider);
      final block = start.puzzle.blockCells.first;
      notifier.cycle(block);
      expect(container.read(stickCountsProvider).marks[block], kStickUnknown);
      expect(container.read(stickCountsProvider).decided, 0);
      expect(
        notifier.canUndo,
        isFalse,
        reason: 'tapping a block is not a move',
      );
    });

    test('undo takes back a tap, restart blanks the same puzzle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(stickCountsProvider.notifier);
      final start = container.read(stickCountsProvider);
      final first = start.puzzle.whiteCells[0];
      final second = start.puzzle.whiteCells[1];
      final third = start.puzzle.whiteCells[2];

      notifier.cycle(first);
      expect(
        container.read(stickCountsProvider).marks[first],
        kStickHorizontal,
      );
      notifier.undo();
      expect(container.read(stickCountsProvider).marks[first], kStickUnknown);

      notifier.cycle(second);
      notifier.cycle(third);
      notifier.restart();
      final restarted = container.read(stickCountsProvider);
      expect(restarted.puzzle, same(start.puzzle));
      expect(restarted.decided, 0);
      expect(restarted.isSolved, isFalse);
      // Restart itself is undoable.
      notifier.undo();
      expect(container.read(stickCountsProvider).decided, 2);
    });

    test('solve drops the answer and undo takes it back', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(stickCountsProvider.notifier);

      notifier.solve();
      final solved = container.read(stickCountsProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.decided, solved.puzzle.whiteCount);

      notifier.undo();
      final back = container.read(stickCountsProvider);
      expect(back.isSolved, isFalse);
      expect(back.decided, 0);
    });
  });
}
