import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/creek/creek_engine.dart';
import 'package:puzzle/ui/features/games/creek/creek_provider.dart';

const engine = CreekEngine();

/// A hand board with every clue derived from [solution], so the marks
/// that match the solution meet every clue by construction and only the
/// connectivity rule can accept or reject them.
CreekPuzzle handPuzzle(CreekSize size, List<bool> solution) {
  final bare = CreekPuzzle(
    size: size,
    clues: List<int?>.filled(size.pointCount, null),
    solution: solution,
  );
  return CreekPuzzle(
    size: size,
    clues: [
      for (var point = 0; point < size.pointCount; point++)
        bare.countAtSolution(point),
    ],
    solution: solution,
  );
}

List<int> marksOf(List<bool> solution) => [
  for (final isBlack in solution) creekMarkOfSolution(isBlack),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CreekEngine', () {
    test('every generated board has exactly one answer', () {
      final rng = Random(3);
      for (final size in CreekSize.values) {
        for (var i = 0; i < 6; i++) {
          final puzzle = engine.generate(size, random: rng);
          expect(
            engine.countSolutions(puzzle, limit: 2),
            1,
            reason: '${size.name} #$i must have one answer',
          );
          expect(
            puzzle.fill,
            inInclusiveRange(0.24, 0.55),
            reason: '${size.name} #$i fill',
          );
          expect(
            puzzle.clueCount,
            lessThanOrEqualTo(size.maxClues),
            reason: '${size.name} #$i badge count stays readable',
          );
          expect(
            puzzle.whiteConnected(marksOf(puzzle.solution)),
            isTrue,
            reason: '${size.name} #$i white creek is one network',
          );
        }
      }
    });

    test('the exact counter can find a second answer when one exists', () {
      // No clues at all: many pictures with a connected creek fit, so a
      // counter that always says one would be caught here.
      final puzzle = CreekPuzzle(
        size: CreekSize.easy,
        clues: List<int?>.filled(CreekSize.easy.pointCount, null),
        solution: List<bool>.filled(CreekSize.easy.cellCount, false),
      );
      expect(engine.countSolutions(puzzle, limit: 2), 2);
    });

    test('propagation finishes every dealt board without guessing', () {
      final rng = Random(4);
      for (final size in CreekSize.values) {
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
            result.rounds,
            greaterThanOrEqualTo(3),
            reason: '${size.name} #$i propagation depth',
          );
          expect(
            result.marks,
            marksOf(puzzle.solution),
            reason: '${size.name} #$i propagation lands on the answer',
          );
        }
      }
      // The feed size is not finished by single clues alone.
      final rng2 = Random(14);
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(CreekSize.standard, random: rng2);
        expect(
          engine.isBasicOnly(puzzle),
          isFalse,
          reason: 'standard #$i is basic-only, not a feed deal',
        );
      }
    });

    test('corner clues count the cells touching the point', () {
      // One black cell at the top left. The board-corner point touches
      // only that cell and counts 1. The edge points beside it touch two
      // cells and count 1. The interior point at its inner corner
      // touches four cells and counts 1. Points away from it count 0.
      final solution = List<bool>.filled(CreekSize.easy.cellCount, false);
      solution[0] = true;
      final puzzle = handPuzzle(CreekSize.easy, solution);
      expect(puzzle.pointCells(puzzle.pointIndex(0, 0)), hasLength(1));
      expect(puzzle.clues[puzzle.pointIndex(0, 0)], 1);
      expect(puzzle.pointCells(puzzle.pointIndex(0, 1)), hasLength(2));
      expect(puzzle.clues[puzzle.pointIndex(0, 1)], 1);
      expect(puzzle.pointCells(puzzle.pointIndex(1, 0)), hasLength(2));
      expect(puzzle.clues[puzzle.pointIndex(1, 0)], 1);
      expect(puzzle.pointCells(puzzle.pointIndex(1, 1)), hasLength(4));
      expect(puzzle.clues[puzzle.pointIndex(1, 1)], 1);
      expect(puzzle.clues[puzzle.pointIndex(3, 3)], 0);
      // Every dealt clue is the black count of its touching cells.
      final rng = Random(5);
      for (final size in CreekSize.values) {
        final dealt = engine.generate(size, random: rng);
        for (var point = 0; point < dealt.pointCount; point++) {
          final clue = dealt.clues[point];
          if (clue == null) continue;
          expect(
            clue,
            dealt.countAtSolution(point),
            reason: '${size.name} point $point',
          );
          expect(
            clue,
            lessThanOrEqualTo(dealt.pointCells(point).length),
            reason: '${size.name} point $point clue fits its cells',
          );
        }
      }
    });

    test('white connects, black need not, and 2x2 black is allowed', () {
      // A 2x2 black block at the top left plus one isolated black cell
      // at the bottom right: black is in two components and holds a 2x2,
      // both legal in Creek and both banned in Nurikabe. White wraps
      // around as one network, so the board is solved.
      final solution = List<bool>.filled(CreekSize.easy.cellCount, false);
      for (final cell in [0, 1, 5, 6, 24]) {
        solution[cell] = true;
      }
      final puzzle = handPuzzle(CreekSize.easy, solution);
      expect(puzzle.isSolvedMarks(marksOf(solution)), isTrue);
      expect(puzzle.whiteConnected(marksOf(solution)), isTrue);
    });

    test('a split creek is not solved even when every clue matches', () {
      // A full black wall down the middle column: every clue derived
      // from this picture matches it, but white is two networks, so the
      // win check must refuse it. This is the rule the clues alone
      // cannot state.
      final solution = List<bool>.filled(CreekSize.easy.cellCount, false);
      for (var row = 0; row < 5; row++) {
        solution[row * 5 + 2] = true;
      }
      final puzzle = handPuzzle(CreekSize.easy, solution);
      final marks = marksOf(solution);
      for (var point = 0; point < puzzle.pointCount; point++) {
        expect(
          puzzle.isClueSatisfied(marks, point),
          isTrue,
          reason: 'point $point clue matches the wall picture',
        );
      }
      expect(puzzle.whiteConnected(marks), isFalse);
      expect(puzzle.isSolvedMarks(marks), isFalse);
      // No white at all is not a creek either.
      final allBlack = List<bool>.filled(CreekSize.easy.cellCount, true);
      expect(
        handPuzzle(CreekSize.easy, allBlack).isSolvedMarks(marksOf(allBlack)),
        isFalse,
      );
    });

    test('unknown is its own state, and a tap cycles all three', () {
      expect(kCreekUnknown, isNot(kCreekBlack));
      expect(kCreekUnknown, isNot(kCreekWhite));
      var mark = kCreekUnknown;
      mark = nextCreekMark(mark);
      expect(mark, kCreekBlack);
      mark = nextCreekMark(mark);
      expect(mark, kCreekWhite);
      mark = nextCreekMark(mark);
      expect(mark, kCreekUnknown);
    });

    test('a dealt board with nothing marked is not solved', () {
      final puzzle = engine.generate(CreekSize.standard, random: Random(6));
      expect(
        puzzle.isSolvedMarks(List<int>.filled(puzzle.cellCount, kCreekUnknown)),
        isFalse,
      );
      expect(
        puzzle.isSolvedMarks(List<int>.filled(puzzle.cellCount, kCreekWhite)),
        isFalse,
      );
      // The answer with one cell flipped breaks a clue or the creek.
      final flipped = marksOf(puzzle.solution);
      flipped[0] = flipped[0] == kCreekBlack ? kCreekWhite : kCreekBlack;
      expect(puzzle.isSolvedMarks(flipped), isFalse);
    });

    test('badge feedback is judged on the player marks alone', () {
      final puzzle = engine.generate(CreekSize.standard, random: Random(7));
      final point = puzzle.clues.indexWhere((clue) => clue != null);
      expect(point, greaterThanOrEqualTo(0));
      final answerMarks = marksOf(puzzle.solution);
      expect(puzzle.isClueSatisfied(answerMarks, point), isTrue);
      expect(puzzle.isClueExceeded(answerMarks, point), isFalse);
      final blank = List<int>.filled(puzzle.cellCount, kCreekUnknown);
      // Blank marks satisfy only a clue that counts zero blacks, and
      // never exceed any clue.
      expect(puzzle.isClueSatisfied(blank, point), puzzle.clues[point] == 0);
      expect(puzzle.isClueExceeded(blank, point), isFalse);
      // Blacking every touching cell passes any clue below the maximum.
      final flooded = [...blank];
      for (final cell in puzzle.pointCells(point)) {
        flooded[cell] = kCreekBlack;
      }
      expect(
        puzzle.isClueExceeded(flooded, point),
        puzzle.clues[point]! < puzzle.pointCells(point).length,
      );
    });

    test('contradictory corner clues are inconsistent, not solved', () {
      // The board-corner clue 1 forces cell 0 black; the edge clue 0
      // beside it forces the same cell white.
      final clues = List<int?>.filled(CreekSize.easy.pointCount, null);
      final bare = CreekPuzzle(
        size: CreekSize.easy,
        clues: clues,
        solution: List<bool>.filled(CreekSize.easy.cellCount, false),
      );
      clues[bare.pointIndex(0, 0)] = 1;
      clues[bare.pointIndex(0, 1)] = 0;
      final puzzle = CreekPuzzle(
        size: CreekSize.easy,
        clues: clues,
        solution: List<bool>.filled(CreekSize.easy.cellCount, false),
      );
      final result = engine.propagate(puzzle);
      expect(result.consistent, isFalse);
      expect(result.solved, isFalse);
      expect(engine.countSolutions(puzzle, limit: 2), 0);
    });

    test('the hint never disagrees with the one answer', () {
      final rng = Random(8);
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(CreekSize.standard, random: rng);
        final marks = List<int>.filled(puzzle.cellCount, kCreekUnknown);
        final found = engine.hint(puzzle, marks);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(found!.value, creekMarkOfSolution(puzzle.solution[found.cell]));
      }
    });

    test('the hint is applied, moves on, and can finish the board', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(creekProvider.notifier);

      notifier.hint();
      final first = container.read(creekProvider);
      final cell = first.hintCell;
      expect(cell, isNotNull);
      expect(
        first.marks[cell!],
        creekMarkOfSolution(first.puzzle.solution[cell]),
        reason: 'the hint must write the proved mark',
      );

      notifier.hint();
      final second = container.read(creekProvider);
      expect(
        second.hintCell,
        isNot(cell),
        reason: 'a second hint is about a different cell',
      );

      // Hints alone finish the board, each one deciding a new cell.
      var guard = 0;
      while (!container.read(creekProvider).isSolved &&
          guard <= first.puzzle.cellCount) {
        notifier.hint();
        guard++;
      }
      final done = container.read(creekProvider);
      expect(done.isSolved, isTrue);
      expect(done.decided, done.puzzle.cellCount);
      expect(done.marks, marksOf(done.puzzle.solution));
    });

    test('a board can be finished through the ordinary tap input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(creekProvider.notifier);
      final start = container.read(creekProvider);
      expect(start.size, CreekSize.standard);
      expect(start.rows, 6);
      expect(start.cols, 6);

      for (var cell = 0; cell < start.puzzle.cellCount; cell++) {
        // One tap for black, two for white: unknown, black, white.
        notifier.cycle(cell);
        if (!start.puzzle.solution[cell]) notifier.cycle(cell);
      }
      final after = container.read(creekProvider);
      expect(after.decided, after.puzzle.cellCount);
      expect(after.isSolved, isTrue);
    });

    test('undo takes back a tap, restart blanks the same puzzle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(creekProvider.notifier);
      final start = container.read(creekProvider);

      notifier.cycle(0);
      expect(container.read(creekProvider).marks[0], kCreekBlack);
      notifier.undo();
      expect(container.read(creekProvider).marks[0], kCreekUnknown);

      notifier.cycle(1);
      notifier.cycle(2);
      notifier.restart();
      final restarted = container.read(creekProvider);
      expect(restarted.puzzle, same(start.puzzle));
      expect(restarted.decided, 0);
      expect(restarted.isSolved, isFalse);
      // Restart itself is undoable.
      notifier.undo();
      expect(container.read(creekProvider).decided, 2);
    });

    test('solve drops the answer and undo takes it back', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(creekProvider.notifier);

      notifier.solve();
      final solved = container.read(creekProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.decided, solved.puzzle.cellCount);

      notifier.undo();
      final back = container.read(creekProvider);
      expect(back.isSolved, isFalse);
      expect(back.decided, 0);
    });

    test('the easy tier deals a 5x5 and switching back keeps working', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(creekProvider.notifier);

      notifier.setSize(CreekSize.easy);
      final easy = container.read(creekProvider);
      expect(easy.rows, 5);
      expect(easy.cols, 5);
      expect(easy.puzzle.pointCount, 36);
      notifier.solve();
      expect(container.read(creekProvider).isSolved, isTrue);

      notifier.setSize(CreekSize.standard);
      final standard = container.read(creekProvider);
      expect(standard.rows, 6);
      expect(standard.puzzle.pointCount, 49);
      expect(standard.decided, 0);
    });
  });
}
