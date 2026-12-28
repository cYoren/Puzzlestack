import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/molecule_slide/molecule_slide_engine.dart';
import 'package:puzzle/ui/features/games/molecule_slide/molecule_slide_provider.dart';

const engine = MoleculeSlideEngine();

/// Border walls only, for hand boards.
List<int> borderWalls() => [
  for (var row = 0; row < 7; row++)
    for (var col = 0; col < 7; col++)
      if (row == 0 || row == 6 || col == 0 || col == 6) row * 7 + col,
];

MoleculeSlidePuzzle handBoard(List<int> start, {List<int>? extraWalls}) {
  return MoleculeSlidePuzzle(
    walls: [...borderWalls(), ...?extraWalls]..sort(),
    start: start,
    solution: const [],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MoleculeSlideEngine', () {
    test('a dealt board is 7x7, solvable, par at least 4, not assembled', () {
      final rng = Random(1);
      for (var i = 0; i < 12; i++) {
        final puzzle = engine.generate(random: rng);
        expect(puzzle.start.length, 3);
        expect(puzzle.par, greaterThanOrEqualTo(4), reason: 'board #$i');
        expect(engine.isAssembled(puzzle.start), isFalse, reason: 'board #$i');
        expect(
          engine.solve(puzzle.walls.toSet(), puzzle.start),
          isNotNull,
          reason: 'board #$i',
        );
      }
    });

    test('the molecule is H-O-H horizontal, either H either side', () {
      // O at row 3, col 3 (cell 24), H atoms on both sides.
      expect(engine.isAssembled([24, 23, 25]), isTrue);
      expect(
        engine.isAssembled([24, 25, 23]),
        isTrue,
        reason: 'the H atoms are interchangeable',
      );
      expect(
        engine.isAssembled([24, 17, 31]),
        isFalse,
        reason: 'vertical is not the previewed shape',
      );
      expect(
        engine.isAssembled([24, 23, 26]),
        isFalse,
        reason: 'a gap is not a molecule',
      );
      expect(
        engine.isAssembled([23, 22, 24]),
        isTrue,
        reason: 'anywhere on the board counts',
      );
    });

    test('an atom slides until a wall or another atom stops it', () {
      // O at row 1, col 3 (10); H atoms parked at 40 and 38.
      final puzzle = handBoard([10, 40, 38]);
      expect(
        engine.slideTarget(puzzle, puzzle.start, 0, SlideDirection.left),
        8,
        reason: 'stops in the last free cell before the border wall',
      );
      expect(
        engine.slideTarget(puzzle, puzzle.start, 0, SlideDirection.up),
        isNull,
        reason: 'the border wall is already there, no move',
      );
      // H at 38 (row 5, col 3) slides up its column and stops one
      // cell below the O at 10, which acts as its stopper.
      expect(
        engine.slideTarget(puzzle, puzzle.start, 2, SlideDirection.up),
        17,
        reason: 'the O at 10 stops the H at 17',
      );
    });

    test('atoms stop against each other and act as stoppers', () {
      // O at 22 (row 3, col 1), H at 25 (row 3, col 4), H at 38.
      final puzzle = handBoard([22, 25, 38]);
      expect(
        engine.slideTarget(puzzle, puzzle.start, 0, SlideDirection.right),
        24,
        reason: 'the H at 25 stops the O one cell short',
      );
      final next = engine.applySlide(
        puzzle,
        puzzle.start,
        const MoleculeMove(0, SlideDirection.right),
      );
      expect(next, [24, 25, 38]);
      expect(
        engine.applySlide(
          puzzle,
          puzzle.start,
          const MoleculeMove(1, SlideDirection.right),
        ),
        [22, 26, 38],
        reason: 'the H itself slides to the border wall',
      );
    });

    test('the hint is the first slide of a shortest solution', () {
      final rng = Random(8);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        final found = engine.hint(puzzle, puzzle.start);
        expect(found, isNotNull, reason: 'board #$i');
        final next = engine.applySlide(puzzle, puzzle.start, found!);
        expect(next, isNotNull);
        final rest = engine.solve(puzzle.walls.toSet(), next!);
        expect(rest, isNotNull);
        expect(
          rest!.length,
          puzzle.par - 1,
          reason: 'board #$i: the hint stays on a shortest path',
        );
      }
    });

    test('an unreachable position has no hint and no solution', () {
      // Full interior wall rows at rows 2 and 4 split the board into
      // three one-row bands; the atoms start one per band and can
      // never meet.
      final walls = [
        for (var col = 1; col < 6; col++) 2 * 7 + col,
        for (var col = 1; col < 6; col++) 4 * 7 + col,
      ];
      final puzzle = handBoard([10, 24, 38], extraWalls: walls);
      expect(engine.solve(puzzle.walls.toSet(), puzzle.start), isNull);
      expect(engine.hint(puzzle, puzzle.start), isNull);
    });

    test('the generator throws rather than deal an unproved board', () {
      expect(
        () => engine.generate(random: Random(9), attempts: 0),
        throwsStateError,
      );
    });
  });

  group('MoleculeSlideNotifier', () {
    test('tap atom, tap target line slides it; input path finishes', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(moleculeSlideProvider.notifier);
      final start = container.read(moleculeSlideProvider);
      var positions = start.positions;
      for (final move in start.puzzle.solution) {
        final state = container.read(moleculeSlideProvider);
        if (state.selectedAtom != move.atom) {
          notifier.tapCell(state.positions[move.atom]);
          expect(container.read(moleculeSlideProvider).selectedAtom, move.atom);
        }
        final destination = engine.slideTarget(
          start.puzzle,
          positions,
          move.atom,
          move.direction,
        )!;
        notifier.tapCell(destination);
        positions = engine.applySlide(start.puzzle, positions, move)!;
        expect(
          container.read(moleculeSlideProvider).positions,
          positions,
          reason: 'tap input must land where the engine slide lands',
        );
      }
      expect(container.read(moleculeSlideProvider).isSolved, isTrue);
    });

    test('dragging an atom toward a neighbour slides it that way', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(moleculeSlideProvider.notifier);
      final start = container.read(moleculeSlideProvider);
      final move = start.puzzle.solution.first;
      final from = start.positions[move.atom];
      final neighbour =
          from + move.direction.rowStep * 7 + move.direction.colStep;
      notifier.dragAtom(from, neighbour);
      final state = container.read(moleculeSlideProvider);
      expect(
        state.positions,
        engine.applySlide(start.puzzle, start.positions, move),
      );
      expect(state.history.length, 1);
    });

    test('undo walks back one slide at a time, restart keeps the board', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(moleculeSlideProvider.notifier);
      final start = container.read(moleculeSlideProvider);
      notifier.hint();
      notifier.hint();
      expect(container.read(moleculeSlideProvider).history.length, 2);
      notifier.undo();
      expect(container.read(moleculeSlideProvider).history.length, 1);
      notifier.undo();
      var state = container.read(moleculeSlideProvider);
      expect(state.positions, start.positions);
      notifier.undo();
      expect(
        container.read(moleculeSlideProvider).positions,
        start.positions,
        reason: 'undo with no history is a no-op',
      );

      notifier.solve();
      expect(container.read(moleculeSlideProvider).isSolved, isTrue);
      notifier.restart();
      state = container.read(moleculeSlideProvider);
      expect(state.positions, start.positions);
      expect(state.isSolved, isFalse);
      expect(
        state.puzzle,
        same(start.puzzle),
        reason: 'restart keeps the same board',
      );
      notifier.undo();
      expect(
        container.read(moleculeSlideProvider).isSolved,
        isTrue,
        reason: 'restart itself is undoable',
      );
    });

    test('the hint is applied, and hinting to the end finishes in par', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(moleculeSlideProvider.notifier);
      final par = container.read(moleculeSlideProvider).par;
      for (var i = 0; i < par; i++) {
        notifier.hint();
        final state = container.read(moleculeSlideProvider);
        expect(
          state.hintAtom,
          isNotNull,
          reason: 'hint ${i + 1} must slide an atom',
        );
      }
      final state = container.read(moleculeSlideProvider);
      expect(state.isSolved, isTrue);
      expect(state.history.length, par);
    });

    test('a slide that cannot move pushes no history', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(moleculeSlideProvider.notifier);
      final start = container.read(moleculeSlideProvider);
      var blocked = 0;
      for (var atom = 0; atom < 3; atom++) {
        for (final direction in SlideDirection.values) {
          if (engine.slideTarget(
                start.puzzle,
                start.positions,
                atom,
                direction,
              ) ==
              null) {
            notifier.slide(atom, direction);
            blocked++;
          }
        }
      }
      expect(
        container.read(moleculeSlideProvider).history.length,
        0,
        reason: '$blocked blocked slides changed nothing',
      );
      expect(container.read(moleculeSlideProvider).positions, start.positions);
    });
  });
}
