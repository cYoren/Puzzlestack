import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/shakashaka/shakashaka_engine.dart';
import 'package:puzzle/ui/features/games/shakashaka/shakashaka_provider.dart';

const engine = ShakashakaEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ShakashakaEngine', () {
    test('every generated board has exactly one answer', () {
      final rng = Random(3);
      for (final size in ShakashakaSize.values) {
        for (var i = 0; i < 4; i++) {
          final puzzle = engine.generate(size, random: rng);
          expect(
            engine.countSolutions(puzzle, limit: 2),
            1,
            reason: '${size.name} #$i must have one answer',
          );
          expect(puzzle.blackCount, size.blackCount);
          expect(
            puzzle.numberedCount,
            greaterThanOrEqualTo(4),
            reason: '${size.name} #$i keeps at least four clues',
          );
          expect(
            puzzle.triangleCount,
            greaterThanOrEqualTo((0.22 * puzzle.whiteCount).ceil()),
            reason: '${size.name} #$i triangle density',
          );
        }
      }
    });

    test('the exact counter can find a second answer when one exists', () {
      // No black cells and no clues: many placements fit, so a counter
      // that always says one would be caught here.
      final puzzle = ShakashakaPuzzle(
        size: ShakashakaSize.small,
        black: List<bool>.filled(25, false),
        clues: List<int?>.filled(25, null),
        solution: List<int>.filled(25, kShakashakaEmpty),
      );
      expect(engine.countSolutions(puzzle, limit: 2), 2);
    });

    test('propagation finishes every dealt board without guessing', () {
      final rng = Random(4);
      for (final size in ShakashakaSize.values) {
        for (var i = 0; i < 3; i++) {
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
            greaterThanOrEqualTo(2),
            reason: '${size.name} #$i is a one-round board',
          );
          expect(
            result.marks,
            puzzle.solution,
            reason: '${size.name} #$i propagation proves the answer',
          );
        }
      }
    });

    test('a number counts any neighbouring triangle, any orientation', () {
      // Canon: the count is triangles in orthogonally adjacent cells,
      // whatever their orientation. Each triangle here points away from
      // the clue, with no leg on the edge facing it, and still counts.
      final black = List<bool>.filled(25, false);
      const centre = 2 * 5 + 2;
      black[centre] = true;
      final clues = List<int?>.filled(25, null);
      clues[centre] = 4;
      final marks = List<int>.filled(25, kShakashakaUnknown);
      marks[centre - 5] = kShakashakaTopLeft;
      marks[centre - 1] = kShakashakaTopLeft;
      marks[centre + 1] = kShakashakaBottomRight;
      marks[centre + 5] = kShakashakaBottomRight;
      final puzzle = ShakashakaPuzzle(
        size: ShakashakaSize.small,
        black: black,
        clues: clues,
        solution: marks,
      );
      expect(puzzle.trianglesAround(marks, centre), 4);
      expect(puzzle.isClueSatisfied(marks, centre), isTrue);
      // Diagonal triangles never count.
      marks[centre - 6] = kShakashakaTopLeft;
      marks[centre + 6] = kShakashakaBottomRight;
      expect(puzzle.trianglesAround(marks, centre), 4);
      // An unnumbered black cell sets no count.
      final unnumbered = ShakashakaPuzzle(
        size: ShakashakaSize.small,
        black: black,
        clues: List<int?>.filled(25, null),
        solution: marks,
      );
      expect(unnumbered.isClueSatisfied(marks, centre), isFalse);
    });

    test('tilted diamonds are rectangles, concave and pointed are not', () {
      const noBlack = [false, false, false, false];
      // Four white corners meeting at the centre: one tilted diamond.
      expect(
        // Cells in reading order: each triangle fills its outer corner.
        ShakashakaEngine.whiteRunsAreRectangular(2, 2, noBlack, const [
          kShakashakaTopLeft,
          kShakashakaTopRight,
          kShakashakaBottomLeft,
          kShakashakaBottomRight,
        ]),
        isTrue,
      );
      // Three empty cells and one triangle at the centre: a concave
      // 270 degree white run, which no rectangle has.
      expect(
        ShakashakaEngine.whiteRunsAreRectangular(2, 2, noBlack, const [
          kShakashakaEmpty,
          kShakashakaEmpty,
          kShakashakaEmpty,
          kShakashakaBottomRight,
        ]),
        isFalse,
      );
      // A pointed 45 degree tip at a board corner is illegal; an empty
      // corner cell is a clean 90.
      expect(
        ShakashakaEngine.whiteRunsAreRectangular(
          1,
          1,
          const [false],
          const [kShakashakaTopRight],
        ),
        isFalse,
      );
      expect(
        ShakashakaEngine.whiteRunsAreRectangular(
          1,
          1,
          const [false],
          const [kShakashakaEmpty],
        ),
        isTrue,
      );
    });

    test('unknown is its own state, and cycling reaches every value', () {
      expect(kShakashakaUnknown, isNot(kShakashakaEmpty));
      var mark = kShakashakaUnknown;
      final seen = <int>{};
      for (var i = 0; i < 6; i++) {
        mark = nextShakashakaMark(mark);
        seen.add(mark);
      }
      expect(seen, containsAll(kShakashakaValues));
      expect(mark, kShakashakaUnknown);
    });

    test('a dealt board with nothing marked is not solved', () {
      final puzzle = engine.generate(ShakashakaSize.small, random: Random(6));
      expect(
        puzzle.isSolvedMarks(
          List<int>.filled(puzzle.cellCount, kShakashakaUnknown),
        ),
        isFalse,
      );
      expect(puzzle.isSolvedMarks(puzzle.solution), isTrue);
      // The answer with one white cell changed breaks a clue or a white
      // rectangle: the answer is unique, so no change can still win.
      final changed = [...puzzle.solution];
      final cell = puzzle.black.indexOf(false);
      changed[cell] = changed[cell] == kShakashakaEmpty
          ? kShakashakaTopLeft
          : kShakashakaEmpty;
      expect(puzzle.isSolvedMarks(changed), isFalse);
    });

    test('a clue dims only when its neighbours are all decided', () {
      final puzzle = engine.generate(ShakashakaSize.small, random: Random(7));
      final clueCell = puzzle.clues.indexWhere((clue) => clue != null);
      expect(clueCell, greaterThanOrEqualTo(0));
      expect(puzzle.isClueSatisfied(puzzle.solution, clueCell), isTrue);
      final blank = List<int>.filled(puzzle.cellCount, kShakashakaUnknown);
      expect(puzzle.isClueSatisfied(blank, clueCell), isFalse);
    });

    test('the hint proves a triangle and never disagrees with the answer', () {
      final rng = Random(8);
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(ShakashakaSize.small, random: rng);
        final marks = List<int>.filled(puzzle.cellCount, kShakashakaUnknown);
        final found = engine.hint(puzzle, marks);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(
          isShakashakaTriangle(found!.value),
          isTrue,
          reason: 'the first hint is a proved triangle',
        );
        expect(found.value, puzzle.solution[found.cell]);
      }
    });

    test('the hint is applied, not merely outlined, and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(shakashakaProvider.notifier);

      notifier.hint();
      final first = container.read(shakashakaProvider);
      final cell = first.hintCell;
      expect(cell, isNotNull);
      expect(
        first.marks[cell!],
        first.puzzle.solution[cell],
        reason: 'the hint must write the proved mark',
      );
      expect(isShakashakaTriangle(first.marks[cell]), isTrue);
      expect(first.selectedCell, cell);

      notifier.hint();
      final second = container.read(shakashakaProvider);
      expect(
        second.hintCell,
        isNot(cell),
        reason: 'a second hint is about a different cell',
      );
    });

    test('the corner picker writes a corner in one tap after selecting', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(shakashakaProvider.notifier);
      final start = container.read(shakashakaProvider);
      expect(start.size, ShakashakaSize.small);
      expect(start.rows, 5);
      expect(start.cols, 5);

      final white = [
        for (var cell = 0; cell < start.puzzle.cellCount; cell++)
          if (!start.puzzle.black[cell]) cell,
      ];
      // Tap selects without marking; one picker tap writes the corner.
      notifier.tap(white[1]);
      var state = container.read(shakashakaProvider);
      expect(state.selectedCell, white[1]);
      expect(state.marks[white[1]], kShakashakaUnknown);
      notifier.setSelectedMark(kShakashakaBottomLeft);
      state = container.read(shakashakaProvider);
      expect(state.marks[white[1]], kShakashakaBottomLeft);
      // Picking the same value again clears back to unknown.
      notifier.setSelectedMark(kShakashakaBottomLeft);
      state = container.read(shakashakaProvider);
      expect(state.marks[white[1]], kShakashakaUnknown);
      // Tapping the selected cell cycles as the fallback.
      notifier.tap(white[1]);
      state = container.read(shakashakaProvider);
      expect(state.marks[white[1]], kShakashakaTopLeft);
      // Black givens never select or mark.
      final blackCell = start.puzzle.black.indexOf(true);
      notifier.tap(blackCell);
      notifier.setMark(blackCell, kShakashakaTopLeft);
      state = container.read(shakashakaProvider);
      expect(state.selectedCell, white[1]);
      expect(state.marks[blackCell], kShakashakaUnknown);
    });

    test('a board can be finished through select plus picker input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(shakashakaProvider.notifier);
      final start = container.read(shakashakaProvider);

      for (var cell = 0; cell < start.puzzle.cellCount; cell++) {
        if (start.puzzle.black[cell]) continue;
        notifier.select(cell);
        notifier.setSelectedMark(start.puzzle.solution[cell]);
      }
      final after = container.read(shakashakaProvider);
      expect(after.decided, after.puzzle.whiteCount);
      expect(after.isSolved, isTrue);
    });

    test('undo takes back a picker write, restart blanks the same puzzle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(shakashakaProvider.notifier);
      final start = container.read(shakashakaProvider);
      final white = start.puzzle.black.indexOf(false);

      notifier.select(white);
      notifier.setSelectedMark(kShakashakaTopRight);
      expect(
        container.read(shakashakaProvider).marks[white],
        kShakashakaTopRight,
      );
      notifier.undo();
      expect(
        container.read(shakashakaProvider).marks[white],
        kShakashakaUnknown,
      );

      notifier.setSelectedMark(kShakashakaEmpty);
      notifier.restart();
      final restarted = container.read(shakashakaProvider);
      expect(restarted.puzzle, same(start.puzzle));
      expect(restarted.decided, 0);
      expect(restarted.isSolved, isFalse);
      // Restart itself is undoable.
      notifier.undo();
      expect(container.read(shakashakaProvider).decided, 1);
    });

    test('solve drops the answer and undo takes it back', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(shakashakaProvider.notifier);

      notifier.solve();
      final solved = container.read(shakashakaProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.decided, solved.puzzle.whiteCount);

      notifier.undo();
      final back = container.read(shakashakaProvider);
      expect(back.isSolved, isFalse);
      expect(back.decided, 0);
    });

    test('size chips deal the Library sizes', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(shakashakaProvider.notifier);

      notifier.setSize(ShakashakaSize.medium);
      var state = container.read(shakashakaProvider);
      expect(state.rows, 6);
      expect(state.cols, 6);
      expect(state.puzzle.blackCount, 6);

      notifier.setSize(ShakashakaSize.large);
      state = container.read(shakashakaProvider);
      expect(state.rows, 7);
      expect(state.cols, 7);
      expect(state.puzzle.blackCount, 8);
    });
  });
}
