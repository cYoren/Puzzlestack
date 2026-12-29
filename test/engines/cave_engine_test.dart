import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/cave/cave_engine.dart';
import 'package:puzzle/ui/features/games/cave/cave_provider.dart';

const engine = CaveEngine();

/// A shading from rows of text: '#' is a wall, '.' is cave.
List<bool> shading(List<String> rows) => [
  for (final row in rows)
    for (var col = 0; col < row.length; col++) row[col] == '#',
];

List<int?> noClues() => List<int?>.filled(36, null);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CaveEngine rules', () {
    test('a sightline counts the clue cell itself and stops at walls', () {
      // Top row all walls, the rest cave.
      final solution = shading([
        '######',
        '......',
        '......',
        '......',
        '......',
        '......',
      ]);
      // Cell (1,0): itself, 5 to the right, 4 below, wall above.
      expect(engine.sightlineCount(solution, 6), 10);
      // Cell (5,5): itself, 5 to the left, 4 above, wall beyond.
      expect(engine.sightlineCount(solution, 35), 10);
      // Cell (3,3): itself, 2 up, 2 down, 3 left, 2 right.
      expect(engine.sightlineCount(solution, 21), 10);
    });

    test('2x2 cave and touching walls are legal, only checkerboard is not', () {
      // Canon check: Cave bans the 2x2 checkerboard, not 2x2 cave
      // and not 2x2 walls. Walls may touch, unlike Kurodoko.
      final solution = shading([
        '######',
        '......',
        '......',
        '......',
        '......',
        '......',
      ]);
      expect(
        engine.isLegalShape(solution),
        isTrue,
        reason: 'a wall row and 2x2 cave blocks obey every rule',
      );
      expect(engine.isLegalSolution(noClues(), solution), isTrue);
    });

    test('an interior wall group is illegal, the Kurodoko delta', () {
      // One wall in the middle: cave stays connected and there is no
      // checkerboard, so Kurodoko-style wall rules would allow it.
      // Cave does not: the wall group never reaches the edge.
      final solution = shading([
        '......',
        '......',
        '..#...',
        '......',
        '......',
        '......',
      ]);
      expect(
        engine.isLegalShape(solution),
        isFalse,
        reason: 'walls must reach the edge, unlike Kurodoko',
      );
    });

    test('a 2x2 checkerboard is illegal even with walls reaching the edge', () {
      // Checkerboard at rows 1-2, cols 1-2. Both walls connect to
      // the edge through other walls and the cave stays connected,
      // so the checkerboard is the only broken rule.
      final solution = shading([
        '.#....',
        '.#.#..',
        '..####',
        '......',
        '......',
        '......',
      ]);
      // Walls at (1,1) and (2,2), cave at (1,2) and (2,1).
      expect(
        engine.isLegalShape(solution),
        isFalse,
        reason: 'no 2x2 checkerboard',
      );
    });

    test('a split cave is illegal', () {
      // A full wall column: walls reach the edge, no checkerboard,
      // but the cave is two areas.
      final solution = shading([
        '..#...',
        '..#...',
        '..#...',
        '..#...',
        '..#...',
        '..#...',
      ]);
      expect(
        engine.isLegalShape(solution),
        isFalse,
        reason: 'the cave is one connected area',
      );
    });

    test('a clue on a wall or with the wrong count is illegal', () {
      final solution = shading([
        '######',
        '......',
        '......',
        '......',
        '......',
        '......',
      ]);
      final onWall = noClues();
      onWall[0] = 1;
      expect(
        engine.isLegalSolution(onWall, solution),
        isFalse,
        reason: 'a numbered cell is cave',
      );
      final wrongCount = noClues();
      wrongCount[6] = 9;
      expect(
        engine.isLegalSolution(wrongCount, solution),
        isFalse,
        reason: 'cell (1,0) sees 10, not 9',
      );
      final rightCount = noClues();
      rightCount[6] = 10;
      expect(engine.isLegalSolution(rightCount, solution), isTrue);
    });

    test('every dealt board has exactly one answer, no guessing', () {
      final rng = Random(2);
      for (var i = 0; i < 12; i++) {
        final puzzle = engine.generate(random: rng);
        expect(
          engine.countSolutions(puzzle, limit: 2),
          1,
          reason: 'board #$i must have one answer',
        );
        expect(
          engine.propagationSolves(puzzle),
          isTrue,
          reason: 'board #$i needs a guess, so it cannot ship',
        );
        expect(engine.isLegalSolution(puzzle.clues, puzzle.solution), isTrue);
      }
    });

    test('the hint proves a mark the answer agrees with', () {
      final rng = Random(5);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(random: rng);
        final found = engine.hint(puzzle, puzzle.initialMarks);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(
          found!.value,
          caveMarkOfSolution(puzzle.solution[found.cell]),
          reason: 'board #$i: the hint must be true of the one answer',
        );
        expect(
          puzzle.clues[found.cell],
          isNull,
          reason: 'board #$i: clues are already cave, never hinted',
        );
        final finished = [
          for (final isBlack in puzzle.solution) caveMarkOfSolution(isBlack),
        ];
        expect(
          engine.hint(puzzle, finished),
          isNull,
          reason: 'nothing left to prove on a finished board',
        );
      }
    });

    test('the generator throws rather than deal an unproved board', () {
      expect(
        () => engine.generate(random: Random(6), attempts: 0),
        throwsStateError,
      );
    });
  });

  group('CaveNotifier', () {
    int firstNonClue(CaveState state) =>
        state.puzzle.clues.indexWhere((clue) => clue == null);

    test('tap cycles unknown, wall, cave, unknown; clues do not cycle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(caveProvider.notifier);
      final start = container.read(caveProvider);
      final cell = firstNonClue(start);
      final clueCell = start.puzzle.clues.indexWhere((clue) => clue != null);

      notifier.tapCell(clueCell);
      var state = container.read(caveProvider);
      expect(state.marks[clueCell], kCaveWhite);
      expect(state.history, isEmpty, reason: 'tapping a clue is not a move');

      notifier.tapCell(cell);
      state = container.read(caveProvider);
      expect(state.marks[cell], kCaveBlack);
      notifier.tapCell(cell);
      state = container.read(caveProvider);
      expect(state.marks[cell], kCaveWhite);
      notifier.tapCell(cell);
      state = container.read(caveProvider);
      expect(state.marks[cell], kCaveUnknown);
      expect(state.history.length, 3);
    });

    test('undo, restart and new game behave', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(caveProvider.notifier);
      final start = container.read(caveProvider);
      final cell = firstNonClue(start);
      final other = start.puzzle.clues.indexWhere(
        (clue) => clue == null,
        cell + 1,
      );

      notifier.tapCell(cell);
      notifier.tapCell(other);
      notifier.undo();
      var state = container.read(caveProvider);
      expect(state.marks[other], kCaveUnknown);
      expect(state.marks[cell], kCaveBlack);

      notifier.restart();
      state = container.read(caveProvider);
      expect(state.marks, start.puzzle.initialMarks);
      expect(state.isSolved, isFalse);
      expect(
        state.puzzle,
        same(start.puzzle),
        reason: 'restart keeps the same board',
      );

      notifier.undo();
      expect(
        container.read(caveProvider).marks[cell],
        kCaveBlack,
        reason: 'restart is undoable',
      );

      notifier.newGame();
      state = container.read(caveProvider);
      expect(state.history, isEmpty);
      expect(state.isSolved, isFalse);
      expect(state.marks, state.puzzle.initialMarks);
    });

    test('the hint is applied, and hinting to the end solves', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(caveProvider.notifier);
      notifier.hint();
      final state = container.read(caveProvider);
      expect(state.hintCell, isNotNull);
      expect(
        state.marks[state.hintCell!],
        caveMarkOfSolution(state.puzzle.solution[state.hintCell!]),
        reason: 'the proved mark must be written into the state',
      );
      for (var i = 0; i < state.puzzle.cellCount; i++) {
        notifier.hint();
      }
      expect(container.read(caveProvider).isSolved, isTrue);
    });

    test('tapping every cell to its answer finishes through input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(caveProvider.notifier);
      for (var cell = 0; cell < 36; cell++) {
        for (var taps = 0; taps < 3; taps++) {
          final state = container.read(caveProvider);
          if (state.isSolved) break;
          if (state.marks[cell] ==
              caveMarkOfSolution(state.puzzle.solution[cell])) {
            break;
          }
          notifier.tapCell(cell);
        }
      }
      expect(
        container.read(caveProvider).isSolved,
        isTrue,
        reason: 'the ordinary tap path must be able to finish',
      );
    });
  });
}
