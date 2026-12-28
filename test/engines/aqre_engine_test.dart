import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/aqre/aqre_engine.dart';
import 'package:puzzle/ui/features/games/aqre/aqre_provider.dart';

const engine = AqreEngine();

/// A hand-checked valid 5x5 shading, S for shaded, W for white:
///
///   W W S W W
///   W W S S S
///   S S S W S
///   S W W W S
///   S S W W W
///
/// Twelve shaded cells, one connected group, no run of four of either
/// colour in any row or column. The canon tests below break exactly
/// one rule at a time from this grid.
const handGrid = ['WWSWW', 'WWSSS', 'SSSWS', 'SWWWS', 'SSWWW'];

List<bool> handSolution() => [
  for (final row in handGrid)
    for (final ch in row.split('')) ch == 'S',
];

List<int> handMarks() => [
  for (final isShaded in handSolution()) aqreMarkOfSolution(isShaded),
];

/// The hand grid as one unnumbered region, so only the shading rules
/// (connection and no-four) decide the win test.
AqrePuzzle handPuzzle({int? clue}) => AqrePuzzle(
  size: AqreSize.small,
  regionCells: [
    [for (var cell = 0; cell < 25; cell++) cell],
  ],
  clues: [clue],
  solution: handSolution(),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AqreEngine', () {
    test('every generated board has exactly one answer', () {
      final rng = Random(3);
      for (final size in AqreSize.values) {
        for (var i = 0; i < 4; i++) {
          final puzzle = engine.generate(size, random: rng);
          expect(
            engine.countSolutions(puzzle, limit: 2),
            1,
            reason: '${size.name} #$i must have one answer',
          );
          expect(
            puzzle.fill,
            inInclusiveRange(0.25, 0.65),
            reason: '${size.name} #$i fill',
          );
        }
      }
    });

    test('the exact counter can find a second answer when one exists', () {
      // One unnumbered region: many shadings fit, so a counter that
      // always says one would be caught here.
      expect(engine.countSolutions(handPuzzle(), limit: 2), 2);
    });

    test('human propagation finishes every dealt board', () {
      final rng = Random(4);
      for (final size in AqreSize.values) {
        for (var i = 0; i < 3; i++) {
          final puzzle = engine.generate(size, random: rng);
          final result = engine.propagate(puzzle);
          expect(result.consistent, isTrue, reason: '${size.name} #$i');
          expect(
            result.solved,
            isTrue,
            reason: '${size.name} #$i needs a guess, so it cannot ship',
          );
          for (var cell = 0; cell < puzzle.cellCount; cell++) {
            expect(
              result.marks[cell],
              aqreMarkOfSolution(puzzle.solution[cell]),
              reason: '${size.name} #$i cell $cell',
            );
          }
        }
      }
    });

    test('no four in a row binds both colours', () {
      final puzzle = handPuzzle(clue: 12);
      expect(puzzle.isSolvedMarks(handMarks()), isTrue);

      // Four white: shade moves from (0,2) to (4,2). Row 0 becomes
      // five white, the count stays 12 and the shaded group stays
      // connected, so the white run is the only broken rule.
      final whiteRun = handMarks();
      whiteRun[0 * 5 + 2] = kAqreWhite;
      whiteRun[4 * 5 + 2] = kAqreShaded;
      expect(
        puzzle.isSolvedMarks(whiteRun),
        isFalse,
        reason: 'four white in a row must lose, not only four shaded',
      );

      // Four shaded: shade moves from (4,1) to (1,1). Row 1 becomes
      // W S S S S, count and connection intact.
      final shadedRun = handMarks();
      shadedRun[4 * 5 + 1] = kAqreWhite;
      shadedRun[1 * 5 + 1] = kAqreShaded;
      expect(
        puzzle.isSolvedMarks(shadedRun),
        isFalse,
        reason: 'four shaded in a row must lose',
      );
    });

    test('three white in a row forces a shade in propagation', () {
      // Singleton regions pin cells 0, 1 and 3 white by a clue of 0.
      // The length-4 window over cells 0 to 3 then forces cell 2
      // shaded, or the row would hold four white.
      AqrePuzzle pinned(int clue) => AqrePuzzle(
        size: AqreSize.small,
        regionCells: [
          for (var cell = 0; cell < 25; cell++) [cell],
        ],
        clues: [
          for (var cell = 0; cell < 25; cell++)
            (cell == 0 || cell == 1 || cell == 3) ? clue : null,
        ],
        solution: handSolution(),
      );
      final whitePinned = engine.propagate(pinned(0));
      expect(
        whitePinned.marks[2],
        kAqreShaded,
        reason: 'three white plus an unknown forces the shade',
      );
      // The mirror image: three shaded forces the unknown white.
      final shadedPinned = engine.propagate(pinned(1));
      expect(
        shadedPinned.marks[2],
        kAqreWhite,
        reason: 'three shaded plus an unknown forces the white',
      );
    });

    test('the shaded cells must form one connected group', () {
      final puzzle = handPuzzle(clue: 12);
      // Shade moves from (2,1) to (3,1): the left blob of shaded cells
      // is cut off from the rest, count and runs intact.
      final split = handMarks();
      split[2 * 5 + 1] = kAqreWhite;
      split[3 * 5 + 1] = kAqreShaded;
      expect(puzzle.isSolvedMarks(split), isFalse);
    });

    test('a region number counts shaded cells in the whole region', () {
      // Region [2, 7, 12] is the shaded column spine of the hand grid.
      // Its number 3 sits on cell 2, which is itself shaded: the
      // numbered cell may be shaded and counts like any other cell.
      final rest = [
        for (var cell = 0; cell < 25; cell++)
          if (cell != 2 && cell != 7 && cell != 12) cell,
      ];
      final puzzle = AqrePuzzle(
        size: AqreSize.small,
        regionCells: [
          [2, 7, 12],
          rest,
        ],
        clues: const [3, 9],
        solution: handSolution(),
      );
      expect(puzzle.clueAt(2), 3);
      expect(
        puzzle.solution[2],
        isTrue,
        reason: 'the numbered cell itself is shaded here',
      );
      expect(
        puzzle.clueAt(7),
        isNull,
        reason: 'only the first cell of a region carries the number',
      );
      expect(puzzle.isSolvedMarks(handMarks()), isTrue);

      // A wrong count loses even when the shading rules all hold.
      final wrongCount = AqrePuzzle(
        size: AqreSize.small,
        regionCells: puzzle.regionCells,
        clues: const [2, 9],
        solution: handSolution(),
      );
      expect(wrongCount.isSolvedMarks(handMarks()), isFalse);

      // An unnumbered region may hold any count.
      final unnumbered = AqrePuzzle(
        size: AqreSize.small,
        regionCells: puzzle.regionCells,
        clues: const [null, 9],
        solution: handSolution(),
      );
      expect(unnumbered.clueAt(2), isNull);
      expect(unnumbered.isSolvedMarks(handMarks()), isTrue);
    });

    test('unknown is its own state, and a tap cycles all three', () {
      expect(kAqreUnknown, isNot(kAqreShaded));
      expect(kAqreUnknown, isNot(kAqreWhite));
      var mark = kAqreUnknown;
      mark = nextAqreMark(mark);
      expect(mark, kAqreShaded);
      mark = nextAqreMark(mark);
      expect(mark, kAqreWhite);
      mark = nextAqreMark(mark);
      expect(mark, kAqreUnknown);
    });

    test('a dealt board with nothing marked is not solved', () {
      final puzzle = engine.generate(AqreSize.medium, random: Random(6));
      expect(
        puzzle.isSolvedMarks(List<int>.filled(puzzle.cellCount, kAqreUnknown)),
        isFalse,
      );
      expect(
        puzzle.isSolvedMarks(List<int>.filled(puzzle.cellCount, kAqreWhite)),
        isFalse,
      );
      // The answer with one cell flipped breaks a count, the group, or
      // a run: uniqueness means no second shading passes every rule.
      final flipped = [
        for (final isShaded in puzzle.solution) aqreMarkOfSolution(isShaded),
      ];
      flipped[0] = flipped[0] == kAqreShaded ? kAqreWhite : kAqreShaded;
      expect(puzzle.isSolvedMarks(flipped), isFalse);
    });

    test('a satisfied region is judged on the player marks alone', () {
      final puzzle = engine.generate(AqreSize.medium, random: Random(7));
      final region = puzzle.clues.indexWhere((clue) => clue != null);
      expect(region, greaterThanOrEqualTo(0));
      final answerMarks = [
        for (final isShaded in puzzle.solution) aqreMarkOfSolution(isShaded),
      ];
      expect(puzzle.isRegionSatisfied(answerMarks, region), isTrue);
      final blank = List<int>.filled(puzzle.cellCount, kAqreUnknown);
      // Blank marks satisfy only a clue that counts zero shaded.
      expect(
        puzzle.isRegionSatisfied(blank, region),
        puzzle.clues[region] == 0,
      );
    });

    test('the hint never disagrees with the one answer', () {
      final rng = Random(8);
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(AqreSize.medium, random: rng);
        final marks = List<int>.filled(puzzle.cellCount, kAqreUnknown);
        final found = engine.hint(puzzle, marks);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(found!.value, aqreMarkOfSolution(puzzle.solution[found.cell]));
      }
    });

    test('the hint is applied, not merely outlined, and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(aqreProvider.notifier);

      notifier.hint();
      final first = container.read(aqreProvider);
      final cell = first.hintCell;
      expect(cell, isNotNull);
      expect(
        first.marks[cell!],
        aqreMarkOfSolution(first.puzzle.solution[cell]),
        reason: 'the hint must write the proved mark',
      );

      notifier.hint();
      final second = container.read(aqreProvider);
      expect(
        second.hintCell,
        isNot(cell),
        reason: 'a second hint is about a different cell',
      );
    });

    test('a board can be finished through the ordinary tap input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(aqreProvider.notifier);
      final start = container.read(aqreProvider);
      // The feed deal is 6x6.
      expect(start.size, AqreSize.medium);
      expect(start.rows, 6);
      expect(start.cols, 6);

      for (var cell = 0; cell < start.puzzle.cellCount; cell++) {
        // One tap for shaded, two for white: unknown, shaded, white.
        notifier.cycle(cell);
        if (!start.puzzle.solution[cell]) notifier.cycle(cell);
      }
      final after = container.read(aqreProvider);
      expect(after.decided, after.puzzle.cellCount);
      expect(after.isSolved, isTrue);
    });

    test('undo takes back a tap, restart blanks the same puzzle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(aqreProvider.notifier);
      final start = container.read(aqreProvider);

      notifier.cycle(0);
      expect(container.read(aqreProvider).marks[0], kAqreShaded);
      notifier.undo();
      expect(container.read(aqreProvider).marks[0], kAqreUnknown);

      notifier.cycle(1);
      notifier.cycle(2);
      notifier.restart();
      final restarted = container.read(aqreProvider);
      expect(restarted.puzzle, same(start.puzzle));
      expect(restarted.decided, 0);
      expect(restarted.isSolved, isFalse);
      // Restart itself is undoable.
      notifier.undo();
      expect(container.read(aqreProvider).decided, 2);
    });

    test('solve drops the answer and undo takes it back', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(aqreProvider.notifier);

      notifier.solve();
      final solved = container.read(aqreProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.decided, solved.puzzle.cellCount);

      notifier.undo();
      final back = container.read(aqreProvider);
      expect(back.isSolved, isFalse);
      expect(back.decided, 0);
    });

    test('the easy tier is a 5x5 deal', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(aqreProvider.notifier);

      notifier.setSize(AqreSize.small);
      final easy = container.read(aqreProvider);
      expect(easy.rows, 5);
      expect(easy.cols, 5);
      expect(easy.decided, 0);
    });
  });
}
