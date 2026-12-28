import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/palisade/palisade_engine.dart';
import 'package:puzzle/ui/features/games/palisade/palisade_provider.dart';

const engine = PalisadeEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PalisadeEngine', () {
    test('every generated board has exactly one answer', () {
      final rng = Random(3);
      for (final size in PalisadeSize.values) {
        for (var i = 0; i < 5; i++) {
          final puzzle = engine.generate(size, random: rng);
          expect(
            engine.countSolutions(puzzle, limit: 2),
            1,
            reason: '${size.name} #$i must have one answer',
          );
          expect(
            puzzle.clueCount,
            greaterThan(0),
            reason: '${size.name} #$i clues',
          );
        }
      }
    });

    test('the exact counter can find a second answer when one exists', () {
      // No clues at all: many partitions into regions of five fit, so a
      // counter that always says one would be caught here.
      final probe = PalisadePuzzle(
        size: PalisadeSize.small,
        clues: List<int?>.filled(20, null),
        solutionWalls: const [],
        solutionOwner: List<int>.filled(20, 0),
      );
      final puzzle = PalisadePuzzle(
        size: PalisadeSize.small,
        clues: List<int?>.filled(20, null),
        solutionWalls: List<bool>.filled(probe.edgeCount, false),
        solutionOwner: List<int>.filled(20, 0),
      );
      expect(engine.countSolutions(puzzle, limit: 2), 2);
    });

    test('basic propagation finishes every dealt board', () {
      final rng = Random(4);
      for (final size in PalisadeSize.values) {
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
            result.decided,
            puzzle.edgeCount,
            reason: '${size.name} #$i every edge proved',
          );
        }
      }
    });

    test('clue counts include the outer border', () {
      final rng = Random(5);
      final puzzle = engine.generate(PalisadeSize.small, random: rng);
      for (var cell = 0; cell < puzzle.cellCount; cell++) {
        final clue = puzzle.clues[cell];
        if (clue == null) continue;
        expect(clue, puzzle.clueOfSolution(cell), reason: 'cell $cell');
        // A rim clue can never read below its outer walls.
        expect(
          clue,
          greaterThanOrEqualTo(puzzle.outerWalls(cell)),
          reason: 'cell $cell',
        );
      }
      expect(puzzle.outerWalls(0), 2, reason: 'corner counts two');
      expect(puzzle.outerWalls(4), 2, reason: 'corner counts two');
    });

    test('unknown is its own state, apart from open and wall', () {
      expect(kPalisadeUnknown, isNot(kPalisadeOpen));
      expect(kPalisadeUnknown, isNot(kPalisadeWall));
      expect(palisadeMarkOfSolution(true), kPalisadeWall);
      expect(palisadeMarkOfSolution(false), kPalisadeOpen);
    });

    test('a dealt board with no walls built is not solved', () {
      final puzzle = engine.generate(PalisadeSize.small, random: Random(6));
      expect(
        puzzle.isSolvedWalls(List<bool>.filled(puzzle.edgeCount, false)),
        isFalse,
      );
      expect(
        puzzle.isSolvedWalls(List<bool>.filled(puzzle.edgeCount, true)),
        isFalse,
      );
      // The answer with one edge flipped breaks a region or a clue.
      final flipped = [...puzzle.solutionWalls];
      flipped[0] = !flipped[0];
      expect(puzzle.isSolvedWalls(flipped), isFalse);
      expect(puzzle.isSolvedWalls(puzzle.solutionWalls), isTrue);
    });

    test('a satisfied clue is judged on the player walls alone', () {
      final puzzle = engine.generate(PalisadeSize.small, random: Random(7));
      final clueCell = puzzle.clues.indexWhere((clue) => clue != null);
      expect(clueCell, greaterThanOrEqualTo(0));
      expect(puzzle.isClueSatisfied(puzzle.solutionWalls, clueCell), isTrue);
      final blank = List<bool>.filled(puzzle.edgeCount, false);
      // Blank walls satisfy only a clue that counts the border alone.
      expect(
        puzzle.isClueSatisfied(blank, clueCell),
        puzzle.clues[clueCell] == puzzle.outerWalls(clueCell),
      );
    });

    test('the hint never disagrees with the one answer', () {
      final rng = Random(8);
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(PalisadeSize.small, random: rng);
        final walls = List<bool>.filled(puzzle.edgeCount, false);
        final found = engine.hint(puzzle, walls);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(found!.isWall, puzzle.solutionWalls[found.edge]);
        expect(
          found.isWall,
          isTrue,
          reason: 'from blank, the first proved step builds a wall',
        );
      }
    });

    test('the hint is applied, not merely outlined, and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(palisadeProvider.notifier);

      notifier.hint();
      final first = container.read(palisadeProvider);
      final edge = first.hintEdge;
      expect(edge, isNotNull);
      expect(
        first.walls[edge!],
        first.puzzle.solutionWalls[edge],
        reason: 'the hint must write the proved value',
      );

      notifier.hint();
      final second = container.read(palisadeProvider);
      expect(
        second.hintEdge,
        isNot(edge),
        reason: 'a second hint is about a different edge',
      );
      expect(
        second.walls[second.hintEdge!],
        second.puzzle.solutionWalls[second.hintEdge!],
      );
    });

    test('a board can be finished through the ordinary tap input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(palisadeProvider.notifier);
      final start = container.read(palisadeProvider);
      expect(start.size, PalisadeSize.small);
      expect(start.rows, 4);
      expect(start.cols, 5);

      for (var edge = 0; edge < start.puzzle.edgeCount; edge++) {
        if (start.puzzle.solutionWalls[edge]) notifier.toggle(edge);
      }
      final after = container.read(palisadeProvider);
      expect(after.wallsPlaced, after.puzzle.wallCount);
      expect(after.closedRegions, after.puzzle.regionCount);
      expect(after.isSolved, isTrue);
    });

    test('undo takes back a tap, restart clears the same puzzle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(palisadeProvider.notifier);
      final start = container.read(palisadeProvider);

      notifier.toggle(0);
      expect(container.read(palisadeProvider).walls[0], isTrue);
      notifier.undo();
      expect(container.read(palisadeProvider).walls[0], isFalse);

      notifier.toggle(1);
      notifier.toggle(2);
      notifier.restart();
      final restarted = container.read(palisadeProvider);
      expect(restarted.puzzle, same(start.puzzle));
      expect(restarted.wallsPlaced, 0);
      expect(restarted.isSolved, isFalse);
      // Restart itself is undoable.
      notifier.undo();
      expect(container.read(palisadeProvider).wallsPlaced, 2);
    });

    test('solve drops the answer and undo takes it back', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(palisadeProvider.notifier);

      notifier.solve();
      final solved = container.read(palisadeProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.closedRegions, solved.puzzle.regionCount);

      notifier.undo();
      final back = container.read(palisadeProvider);
      expect(back.isSolved, isFalse);
      expect(back.wallsPlaced, 0);
    });
  });
}
