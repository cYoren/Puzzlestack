import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/mosaic/mosaic_engine.dart';
import 'package:puzzle/ui/features/games/mosaic/mosaic_provider.dart';

const engine = MosaicEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MosaicEngine', () {
    test('every generated board has exactly one answer', () {
      final rng = Random(3);
      for (final size in MosaicSize.values) {
        for (var i = 0; i < 6; i++) {
          final puzzle = engine.generate(size, random: rng);
          expect(
            engine.countSolutions(puzzle, limit: 2),
            1,
            reason: '${size.name} #$i must have one answer',
          );
          expect(
            puzzle.fill,
            inInclusiveRange(0.30, 0.70),
            reason: '${size.name} #$i fill',
          );
        }
      }
    });

    test('the exact counter can find a second answer when one exists', () {
      // No clues at all: many pictures fit, so a counter that always says
      // one would be caught here.
      final puzzle = MosaicPuzzle(
        size: MosaicSize.small,
        clues: List<int?>.filled(36, null),
        solution: List<bool>.filled(36, false),
      );
      expect(engine.countSolutions(puzzle, limit: 2), 2);
    });

    test('basic plus subset propagation finishes every dealt board', () {
      final rng = Random(4);
      for (final size in MosaicSize.values) {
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
            engine.isBasicOnly(puzzle),
            isFalse,
            reason: '${size.name} #$i is basic-only, not a feed deal',
          );
        }
      }
    });

    test('clue counts include the clue cell itself', () {
      final rng = Random(5);
      final puzzle = engine.generate(MosaicSize.small, random: rng);
      for (var cell = 0; cell < puzzle.cellCount; cell++) {
        final clue = puzzle.clues[cell];
        if (clue == null) continue;
        expect(clue, puzzle.countAroundSolution(cell), reason: 'cell $cell');
      }
      // A clue cell can be black, and then it counts itself: one black
      // centre cell carries a clue of 1, not 0.
      final solution = List<bool>.filled(36, false);
      const centre = 2 * 6 + 2;
      solution[centre] = true;
      final clues = List<int?>.filled(36, null);
      clues[centre] = 1;
      final hand = MosaicPuzzle(
        size: MosaicSize.small,
        clues: clues,
        solution: solution,
      );
      expect(hand.solution[centre], isTrue);
      expect(hand.clues[centre], hand.countAroundSolution(centre));
    });

    test('unknown is its own state, and a tap cycles all three', () {
      expect(kMosaicUnknown, isNot(kMosaicBlack));
      expect(kMosaicUnknown, isNot(kMosaicWhite));
      var mark = kMosaicUnknown;
      mark = nextMosaicMark(mark);
      expect(mark, kMosaicBlack);
      mark = nextMosaicMark(mark);
      expect(mark, kMosaicWhite);
      mark = nextMosaicMark(mark);
      expect(mark, kMosaicUnknown);
    });

    test('a dealt board with nothing marked is not solved', () {
      final puzzle = engine.generate(MosaicSize.small, random: Random(6));
      expect(
        puzzle.isSolvedMarks(
          List<int>.filled(puzzle.cellCount, kMosaicUnknown),
        ),
        isFalse,
      );
      expect(
        puzzle.isSolvedMarks(List<int>.filled(puzzle.cellCount, kMosaicWhite)),
        isFalse,
      );
      // The answer with one cell flipped breaks a clue or the picture.
      final flipped = [
        for (final isBlack in puzzle.solution) mosaicMarkOfSolution(isBlack),
      ];
      flipped[0] = flipped[0] == kMosaicBlack ? kMosaicWhite : kMosaicBlack;
      expect(puzzle.isSolvedMarks(flipped), isFalse);
    });

    test('a satisfied clue is judged on the player marks alone', () {
      final puzzle = engine.generate(MosaicSize.small, random: Random(7));
      final clueCell = puzzle.clues.indexWhere((clue) => clue != null);
      expect(clueCell, greaterThanOrEqualTo(0));
      final answerMarks = [
        for (final isBlack in puzzle.solution) mosaicMarkOfSolution(isBlack),
      ];
      expect(puzzle.isClueSatisfied(answerMarks, clueCell), isTrue);
      final blank = List<int>.filled(puzzle.cellCount, kMosaicUnknown);
      // Blank marks satisfy only a clue that counts zero blacks.
      expect(
        puzzle.isClueSatisfied(blank, clueCell),
        puzzle.clues[clueCell] == 0,
      );
    });

    test('the hint never disagrees with the one answer', () {
      final rng = Random(8);
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(MosaicSize.small, random: rng);
        final marks = List<int>.filled(puzzle.cellCount, kMosaicUnknown);
        final found = engine.hint(puzzle, marks);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(found!.value, mosaicMarkOfSolution(puzzle.solution[found.cell]));
      }
    });

    test('the hint is applied, not merely outlined, and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mosaicProvider.notifier);

      notifier.hint();
      final first = container.read(mosaicProvider);
      final cell = first.hintCell;
      expect(cell, isNotNull);
      expect(
        first.marks[cell!],
        mosaicMarkOfSolution(first.puzzle.solution[cell]),
        reason: 'the hint must write the proved mark',
      );

      notifier.hint();
      final second = container.read(mosaicProvider);
      expect(
        second.hintCell,
        isNot(cell),
        reason: 'a second hint is about a different cell',
      );
    });

    test('a board can be finished through the ordinary tap input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mosaicProvider.notifier);
      final start = container.read(mosaicProvider);
      expect(start.size, MosaicSize.small);
      expect(start.rows, 6);
      expect(start.cols, 6);

      for (var cell = 0; cell < start.puzzle.cellCount; cell++) {
        // One tap for black, two for white: unknown, black, white.
        notifier.cycle(cell);
        if (!start.puzzle.solution[cell]) notifier.cycle(cell);
      }
      final after = container.read(mosaicProvider);
      expect(after.decided, after.puzzle.cellCount);
      expect(after.isSolved, isTrue);
    });

    test('undo takes back a tap, restart blanks the same puzzle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mosaicProvider.notifier);
      final start = container.read(mosaicProvider);

      notifier.cycle(0);
      expect(container.read(mosaicProvider).marks[0], kMosaicBlack);
      notifier.undo();
      expect(container.read(mosaicProvider).marks[0], kMosaicUnknown);

      notifier.cycle(1);
      notifier.cycle(2);
      notifier.restart();
      final restarted = container.read(mosaicProvider);
      expect(restarted.puzzle, same(start.puzzle));
      expect(restarted.decided, 0);
      expect(restarted.isSolved, isFalse);
      // Restart itself is undoable.
      notifier.undo();
      expect(container.read(mosaicProvider).decided, 2);
    });

    test('solve drops the answer and undo takes it back', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mosaicProvider.notifier);

      notifier.solve();
      final solved = container.read(mosaicProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.decided, solved.puzzle.cellCount);

      notifier.undo();
      final back = container.read(mosaicProvider);
      expect(back.isSolved, isFalse);
      expect(back.decided, 0);
    });
  });
}
