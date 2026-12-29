import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/push_boxes/push_boxes_engine.dart';
import 'package:puzzle/ui/features/games/push_boxes/push_boxes_provider.dart';

const engine = PushBoxesEngine();

int cell(int row, int col) => row * PushBoxesEngine.cols + col;

/// A bare 7x7 room, border walls plus [extraWalls], for rule fixtures.
PushBoxesPuzzle fixture({
  Set<int> extraWalls = const {},
  required Set<int> goals,
  required int player,
  required Set<int> boxes,
}) {
  final walls = <int>{...extraWalls};
  for (var c = 0; c < PushBoxesEngine.cols; c++) {
    walls.add(cell(0, c));
    walls.add(cell(PushBoxesEngine.rows - 1, c));
  }
  for (var r = 0; r < PushBoxesEngine.rows; r++) {
    walls.add(cell(r, 0));
    walls.add(cell(r, PushBoxesEngine.cols - 1));
  }
  return PushBoxesPuzzle(
    walls: walls,
    goals: goals,
    startPlayer: player,
    startBoxes: boxes,
    par: 6,
    deadSquares: engine.deadSquares(walls, goals),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PushBoxesEngine', () {
    test('a dealt room is 7x7 with 2 or 3 boxes and par at least 6', () {
      expect(PushBoxesEngine.rows, 7);
      expect(PushBoxesEngine.cols, 7);
      final rng = Random(1);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        expect(puzzle.boxCount, inInclusiveRange(2, 3), reason: 'level #$i');
        expect(puzzle.startBoxes.length, puzzle.boxCount);
        expect(puzzle.par, inInclusiveRange(6, 16), reason: 'level #$i');
        for (var c = 0; c < PushBoxesEngine.cols; c++) {
          expect(puzzle.walls, contains(cell(0, c)));
          expect(puzzle.walls, contains(cell(6, c)));
        }
        expect(puzzle.walls.contains(puzzle.startPlayer), isFalse);
        expect(puzzle.startBoxes.contains(puzzle.startPlayer), isFalse);
      }
    });

    test('every dealt level is solvable in exactly its par', () {
      final rng = Random(2);
      for (var i = 0; i < 12; i++) {
        final puzzle = engine.generate(random: rng);
        final solved = engine.pushBfs(
          puzzle.walls,
          puzzle.goals,
          puzzle.startPlayer,
          puzzle.startBoxes,
        );
        expect(solved, isNotNull, reason: 'level #$i must be solvable');
        expect(
          solved!.par,
          puzzle.par,
          reason: 'level #$i par is the push-optimal count',
        );
        expect(
          engine.isSolved(puzzle, puzzle.startBoxes),
          isFalse,
          reason: 'level #$i does not start finished',
        );
        expect(
          engine.deadBoxes(puzzle, puzzle.startBoxes),
          isEmpty,
          reason: 'level #$i does not start dead',
        );
      }
    });

    test('following the hint finishes in exactly par pushes', () {
      final rng = Random(3);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        var player = puzzle.startPlayer;
        var boxes = puzzle.startBoxes;
        var pushes = 0;
        while (!engine.isSolved(puzzle, boxes)) {
          final found = engine.hint(puzzle, player, boxes);
          expect(
            found,
            isNotNull,
            reason: 'level #$i hint #$pushes must exist',
          );
          player = found!.player;
          boxes = found.boxes;
          pushes++;
          expect(pushes, lessThanOrEqualTo(puzzle.par));
        }
        expect(pushes, puzzle.par, reason: 'level #$i');
      }
    });

    test('push only, never pull, and walls stop everything', () {
      // Player at (3,2), box at (3,3), goal at (3,5).
      final puzzle = fixture(
        goals: {cell(3, 5)},
        player: cell(3, 2),
        boxes: {cell(3, 3)},
      );
      // Push right: box and player both step right.
      final pushed = engine.move(puzzle, cell(3, 2), {cell(3, 3)}, 3);
      expect(pushed, isNotNull);
      expect(pushed!.pushed, isTrue);
      expect(pushed.player, cell(3, 3));
      expect(pushed.boxes, {cell(3, 4)});
      // Walking away does not drag the box: there is no pull.
      final walked = engine.move(puzzle, cell(3, 2), {cell(3, 3)}, 2);
      expect(walked!.pushed, isFalse);
      expect(walked.boxes, {cell(3, 3)});
      // A box against the border wall cannot be pushed into it.
      expect(engine.move(puzzle, cell(3, 4), {cell(3, 5)}, 3), isNull);
      // The player cannot walk through a wall.
      expect(engine.move(puzzle, cell(1, 1), {cell(3, 3)}, 0), isNull);
      // Two boxes in a row cannot be pushed together.
      final two = fixture(
        goals: {cell(5, 5), cell(5, 4)},
        player: cell(3, 1),
        boxes: {cell(3, 2), cell(3, 3)},
      );
      expect(
        engine.move(two, cell(3, 1), {cell(3, 2), cell(3, 3)}, 3),
        isNull,
        reason: 'one box at a time',
      );
    });

    test('deadlock detector catches corner and wall-line boxes', () {
      // Box in the corner, goal elsewhere: proven dead, warning owed.
      final corner = fixture(
        goals: {cell(5, 5)},
        player: cell(3, 3),
        boxes: {cell(1, 1)},
      );
      expect(engine.deadBoxes(corner, {cell(1, 1)}), {cell(1, 1)});
      expect(
        engine.pushBfs(corner.walls, corner.goals, cell(3, 3), {cell(1, 1)}),
        isNull,
        reason: 'a cornered box really is unsolvable',
      );
      expect(
        engine.hint(corner, cell(3, 3), {cell(1, 1)}),
        isNull,
        reason: 'no hint out of a dead room',
      );

      // Box flat against the top wall, goal not on that wall: it can slide
      // along the wall but never leave it.
      final wallLine = fixture(
        goals: {cell(5, 5)},
        player: cell(3, 3),
        boxes: {cell(1, 3)},
      );
      expect(engine.deadBoxes(wallLine, {cell(1, 3)}), {cell(1, 3)});

      // The same wall line with the goal on it is live.
      final wallGoal = fixture(
        goals: {cell(1, 5)},
        player: cell(3, 3),
        boxes: {cell(1, 3)},
      );
      expect(engine.deadBoxes(wallGoal, {cell(1, 3)}), isEmpty);

      // A box home in a corner goal is finished, not dead: no warning.
      final home = fixture(
        goals: {cell(1, 1)},
        player: cell(3, 3),
        boxes: {cell(1, 1)},
      );
      expect(engine.deadBoxes(home, {cell(1, 1)}), isEmpty);
      expect(engine.isSolved(home, {cell(1, 1)}), isTrue);

      // A box in open floor is live.
      final open = fixture(
        goals: {cell(5, 5)},
        player: cell(4, 4),
        boxes: {cell(3, 3)},
      );
      expect(engine.deadBoxes(open, {cell(3, 3)}), isEmpty);
    });

    test('deadlock detector catches a 2x2 freeze', () {
      // Pillar at (2,3), boxes filling the rest of the 2x2 at rows 2-3,
      // cols 2-3: none of them can move again.
      final frozen = fixture(
        extraWalls: {cell(2, 3)},
        goals: {cell(5, 5), cell(5, 4)},
        player: cell(4, 4),
        boxes: {cell(2, 2), cell(3, 2), cell(3, 3)},
      );
      expect(engine.deadBoxes(frozen, {cell(2, 2), cell(3, 2), cell(3, 3)}), {
        cell(2, 2),
        cell(3, 2),
        cell(3, 3),
      });
    });

    test('the generator throws rather than deal an unproved room', () {
      expect(
        () => engine.generate(random: Random(9), attempts: 0),
        throwsStateError,
      );
    });
  });

  group('PushBoxesNotifier', () {
    test('tapping next to the player steps, undo steps back', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(pushBoxesProvider.notifier);
      final start = container.read(pushBoxesProvider);
      int? legalDir;
      for (var dir = 0; dir < 4; dir++) {
        if (engine.move(start.puzzle, start.player, start.boxes, dir) != null) {
          legalDir = dir;
          break;
        }
      }
      expect(legalDir, isNotNull, reason: 'the player can always step');
      final target = engine.step(start.player, legalDir!)!;
      notifier.tapCell(target);
      final moved = container.read(pushBoxesProvider);
      expect(moved.player, target);
      notifier.undo();
      final back = container.read(pushBoxesProvider);
      expect(back.player, start.player);
      expect(back.boxes, start.boxes);
      notifier.undo();
      expect(
        container.read(pushBoxesProvider).player,
        start.player,
        reason: 'undo with no history is a no-op',
      );
    });

    test('the hint is applied, and hinting to the end finishes at par', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(pushBoxesProvider.notifier);
      final start = container.read(pushBoxesProvider);
      notifier.hint();
      var state = container.read(pushBoxesProvider);
      expect(state.pushes, 1);
      expect(state.hintBox, isNotNull);
      expect(
        state.boxes,
        contains(state.hintBox),
        reason: 'the pushed box is written into the state',
      );
      for (var i = 1; i < start.puzzle.par; i++) {
        notifier.hint();
      }
      state = container.read(pushBoxesProvider);
      expect(state.isSolved, isTrue);
      expect(state.pushes, start.puzzle.par);
      expect(state.boxesHome, start.puzzle.boxCount);
    });

    test('a dead room reports itself dead, restart recovers', () {
      final corner = fixture(
        goals: {cell(5, 5)},
        player: cell(3, 3),
        boxes: {cell(1, 1)},
      );
      final dead = PushBoxesState(
        puzzle: corner,
        player: cell(3, 3),
        boxes: {cell(1, 1)},
      );
      expect(dead.isDead, isTrue, reason: 'the screen warning reads this flag');
      expect(dead.deadBoxes, {cell(1, 1)});

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(pushBoxesProvider.notifier);
      notifier.solve();
      final solved = container.read(pushBoxesProvider);
      expect(solved.isSolved, isTrue);
      notifier.restart();
      final cleared = container.read(pushBoxesProvider);
      expect(cleared.boxes, cleared.puzzle.startBoxes);
      expect(cleared.player, cleared.puzzle.startPlayer);
      expect(cleared.pushes, 0);
      expect(cleared.isSolved, isFalse);
      expect(
        cleared.puzzle,
        same(solved.puzzle),
        reason: 'restart keeps the same room',
      );
      notifier.undo();
      expect(
        container.read(pushBoxesProvider).isSolved,
        isTrue,
        reason: 'restart itself is undoable',
      );
    });
  });
}
