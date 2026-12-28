import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/stitches/stitches_engine.dart';
import 'package:puzzle/ui/features/games/stitches/stitches_provider.dart';

const engine = StitchesEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('StitchesEngine', () {
    test('every generated board has exactly one answer', () {
      final rng = Random(3);
      for (final size in StitchesSize.values) {
        for (var i = 0; i < 6; i++) {
          final puzzle = engine.generate(size, random: rng);
          expect(
            engine.countSolutions(puzzle, limit: 2),
            1,
            reason: '${size.name} #$i must have one answer',
          );
          expect(
            puzzle.stitchCount,
            greaterThanOrEqualTo(6),
            reason: '${size.name} #$i stitch count',
          );
        }
      }
    });

    test('the exact counter can find a second answer when one exists', () {
      // A real layout whose clues admit two sewings: the counter that
      // always said one would be caught here. The generator rejects
      // boards like this one.
      final puzzle = StitchesPuzzle(
        size: StitchesSize.small,
        regionOf: const [
          4, 0, 0, 0, 2, //
          4, 4, 3, 2, 2,
          3, 3, 3, 2, 1,
          5, 5, 5, 2, 1,
          5, 5, 5, 2, 1,
        ],
        rowClues: const [3, 4, 4, 3, 2],
        colClues: const [2, 4, 4, 5, 1],
        solution: const [
          (a: 3, b: 8),
          (a: 2, b: 7),
          (a: 1, b: 6),
          (a: 18, b: 19),
          (a: 12, b: 13),
          (a: 22, b: 23),
          (a: 5, b: 10),
          (a: 11, b: 16),
        ],
      );
      expect(engine.countSolutions(puzzle, limit: 2), 2);
    });

    test('propagation finishes every dealt board', () {
      final rng = Random(4);
      for (final size in StitchesSize.values) {
        for (var i = 0; i < 4; i++) {
          final puzzle = engine.generate(size, random: rng);
          final result = engine.propagate(puzzle);
          expect(result.consistent, isTrue, reason: '${size.name} #$i');
          expect(
            result.solved,
            isTrue,
            reason: '${size.name} #$i needs a guess, so it cannot ship',
          );
        }
      }
    });

    test('a stitch toggles, and a holed cell cannot be stolen', () {
      final puzzle = engine.generate(StitchesSize.small, random: Random(5));
      final blank = List<int>.filled(puzzle.cellCount, -1);
      final edge = puzzle.solution.first;

      final placed = engine.toggle(puzzle, blank, edge.a, edge.b);
      expect(placed, isNotNull);
      expect(placed![edge.a], edge.b);
      expect(placed[edge.b], edge.a);

      // The same toggle lifts it.
      expect(engine.toggle(puzzle, placed, edge.b, edge.a), blank);

      // One hole per cell: a second stitch through either end is
      // refused, not silently swapped in.
      for (final cell in [edge.a, edge.b]) {
        final neighbour = [
          if (puzzle.rowOf(cell) > 0) cell - puzzle.cols,
          if (puzzle.rowOf(cell) + 1 < puzzle.rows) cell + puzzle.cols,
          if (puzzle.colOf(cell) > 0) cell - 1,
          if (puzzle.colOf(cell) + 1 < puzzle.cols) cell + 1,
        ].firstWhere((other) => other != placed[cell]);
        expect(
          engine.toggle(puzzle, placed, cell, neighbour),
          isNull,
          reason: 'cell $cell already holds a hole',
        );
      }

      // Not neighbours, no stitch: far cells and diagonals alike.
      expect(engine.toggle(puzzle, blank, 0, puzzle.cellCount - 1), isNull);
      expect(engine.toggle(puzzle, blank, 0, puzzle.cols + 1), isNull);
    });

    test('a stitch inside one region is a conflict, never a solve', () {
      final puzzle = engine.generate(StitchesSize.small, random: Random(6));
      // Find two neighbouring cells of one region.
      var inside = -1;
      for (var cell = 0; cell + 1 < puzzle.cellCount; cell++) {
        if (puzzle.colOf(cell) + 1 < puzzle.cols &&
            puzzle.regionOf[cell] == puzzle.regionOf[cell + 1]) {
          inside = cell;
          break;
        }
      }
      expect(
        inside,
        greaterThanOrEqualTo(0),
        reason: 'a 6-region 5x5 always has a same-region border',
      );
      final blank = List<int>.filled(puzzle.cellCount, -1);
      final placed = engine.toggle(puzzle, blank, inside, inside + 1)!;
      expect(puzzle.conflictCells(placed), containsAll([inside, inside + 1]));
      expect(puzzle.isSolvedPartner(placed), isFalse);
    });

    test('a second stitch for one region pair is a conflict', () {
      final puzzle = engine.generate(StitchesSize.small, random: Random(7));
      // A pair with at least two border edges that can both be laid.
      StitchesPair? wide;
      for (final pair in puzzle.pairs) {
        if (pair.edges.length < 2) continue;
        final cells = <int>{};
        var disjoint = true;
        for (final edge in pair.edges.take(2)) {
          if (!cells.add(edge.a) || !cells.add(edge.b)) disjoint = false;
        }
        if (disjoint) {
          wide = pair;
          break;
        }
      }
      if (wide == null) return; // This deal has no such pair to abuse.
      var partner = List<int>.filled(puzzle.cellCount, -1);
      for (final edge in wide.edges.take(2)) {
        partner = engine.toggle(puzzle, partner, edge.a, edge.b)!;
      }
      final conflicts = puzzle.conflictCells(partner);
      for (final edge in wide.edges.take(2)) {
        expect(conflicts, containsAll([edge.a, edge.b]));
      }
      expect(puzzle.isSolvedPartner(partner), isFalse);
    });

    test('a dealt board with nothing stitched is not solved', () {
      final puzzle = engine.generate(StitchesSize.small, random: Random(8));
      final blank = List<int>.filled(puzzle.cellCount, -1);
      expect(puzzle.isSolvedPartner(blank), isFalse);
      // The answer with one stitch lifted breaks its region pair.
      final lifted = [...puzzle.solutionPartner];
      final edge = puzzle.solution.first;
      lifted[edge.a] = -1;
      lifted[edge.b] = -1;
      expect(puzzle.isSolvedPartner(lifted), isFalse);
      expect(puzzle.isSolvedPartner(puzzle.solutionPartner), isTrue);
    });

    test('the hint never disagrees with the one answer', () {
      final rng = Random(9);
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(StitchesSize.small, random: rng);
        final blank = List<int>.filled(puzzle.cellCount, -1);
        final found = engine.hint(puzzle, blank);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(puzzle.solution, contains(found));
      }
    });

    test('the hint is applied, not merely outlined, and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(stitchesProvider.notifier);

      notifier.hint();
      final first = container.read(stitchesProvider);
      final edge = first.hintEdge;
      expect(edge, isNotNull);
      expect(
        first.partner[edge!.a],
        edge.b,
        reason: 'the hint must place the proved stitch',
      );
      expect(first.partner[edge.b], edge.a);
      expect(first.puzzle.solution, contains(edge));

      notifier.hint();
      final second = container.read(stitchesProvider);
      expect(
        second.hintEdge,
        isNot(edge),
        reason: 'a second hint is about a different stitch',
      );
      expect(second.placed, 2);
    });

    test('a board can be finished through the ordinary drag input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(stitchesProvider.notifier);
      final start = container.read(stitchesProvider);
      expect(start.size, StitchesSize.small);
      expect(start.rows, 5);
      expect(start.cols, 5);

      for (final edge in start.puzzle.solution) {
        notifier.drag(edge.a, edge.b);
      }
      final after = container.read(stitchesProvider);
      expect(after.placed, after.puzzle.stitchCount);
      expect(after.isSolved, isTrue);
    });

    test('tapping two neighbours stitches, tapping one lifts', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(stitchesProvider.notifier);
      final start = container.read(stitchesProvider);
      final edge = start.puzzle.solution.first;

      notifier.tap(edge.a);
      expect(container.read(stitchesProvider).selectedCell, edge.a);
      notifier.tap(edge.a);
      expect(
        container.read(stitchesProvider).selectedCell,
        isNull,
        reason: 'tapping the picked cell puts it down',
      );

      notifier.tap(edge.a);
      notifier.tap(edge.b);
      var state = container.read(stitchesProvider);
      expect(state.partner[edge.a], edge.b);
      expect(state.selectedCell, isNull);

      notifier.tap(edge.b);
      state = container.read(stitchesProvider);
      expect(state.partner[edge.a], -1, reason: 'tap lifts the stitch');
      expect(state.placed, 0);
    });

    test('undo takes back a stitch, restart blanks the same puzzle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(stitchesProvider.notifier);
      final start = container.read(stitchesProvider);
      final first = start.puzzle.solution[0];
      final second = start.puzzle.solution[1];

      notifier.drag(first.a, first.b);
      expect(container.read(stitchesProvider).placed, 1);
      notifier.undo();
      expect(container.read(stitchesProvider).placed, 0);

      notifier.drag(first.a, first.b);
      notifier.drag(second.a, second.b);
      notifier.restart();
      final restarted = container.read(stitchesProvider);
      expect(restarted.puzzle, same(start.puzzle));
      expect(restarted.placed, 0);
      expect(restarted.isSolved, isFalse);
      // Restart itself is undoable.
      notifier.undo();
      expect(container.read(stitchesProvider).placed, 2);
    });

    test('solve drops the answer and undo takes it back', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(stitchesProvider.notifier);

      notifier.solve();
      final solved = container.read(stitchesProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.placed, solved.puzzle.stitchCount);

      notifier.undo();
      final back = container.read(stitchesProvider);
      expect(back.isSolved, isFalse);
      expect(back.placed, 0);
    });
  });
}
