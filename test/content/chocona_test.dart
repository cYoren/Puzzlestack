import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/chocona/chocona_engine.dart';

/// What Chocona owes the bar, checked against its own rule.
///
/// No asset pool: every board is generated, so what can break is the clue
/// rule itself (the number counts shaded cells in its region, not
/// rectangles and not area), the region partition (connected, sized 3 to
/// 6, median size 4 in the mirror), the promise that a dealt board has
/// exactly one answer, and the promise that propagation finishes it
/// without a guess.
void main() {
  const engine = ChoconaEngine();

  test('the board is 5x5', () {
    expect(ChoconaSize.small.rows, 5);
    expect(ChoconaSize.small.cols, 5);
  });

  test('a number counts shaded cells in its region, not rectangles', () {
    // Two rectangles touch the top row region: a 2x2 at the left and a
    // domino at the right, separated by one white cell. The top region
    // holds 4 shaded cells from 2 rectangles. Its number is 4. Reading
    // it as a rectangle count would say 2, and as an area would say
    // something else again: both misreadings are pinned out here.
    final solution = List<bool>.filled(25, false);
    for (final cell in [0, 1, 5, 6, 3, 4]) {
      solution[cell] = true;
    }
    final regions = [
      [0, 1, 2, 3, 4],
      [5, 6, 7, 8, 9],
      [10, 11, 12, 13, 14],
      [15, 16, 17, 18, 19],
      [20, 21, 22, 23, 24],
    ];
    final puzzle = ChoconaPuzzle(
      size: ChoconaSize.small,
      regions: regions,
      clues: [4, 2, 0, 0, 0],
      solution: solution,
    );
    expect(puzzle.shadedInSolution(0), 4);
    expect(puzzle.clues[0], 4);
    expect(
      puzzle.clues[0],
      isNot(2),
      reason: 'the number is not a rectangle count',
    );
    // The 2x2 rectangle crosses the border between region 0 and region
    // 1, and both numbers count only their own part of it.
    expect(puzzle.shadedInSolution(1), 2);
    expect(
      shadedGroupsAreRectangles(ChoconaSize.small, [0, 1, 5, 6, 3, 4]),
      isTrue,
    );
    // An L shape is not a rectangle, however it is clued.
    expect(shadedGroupsAreRectangles(ChoconaSize.small, [0, 1, 5]), isFalse);
  });

  test('every dealt board is a clean partition with true clues', () {
    final rng = Random(41);
    for (var i = 0; i < 6; i++) {
      final puzzle = engine.generate(ChoconaSize.small, random: rng);
      expect(puzzle.regions, hasLength(6), reason: '#$i region count');
      final seen = <int>{};
      for (var region = 0; region < puzzle.regions.length; region++) {
        final cells = puzzle.regions[region];
        expect(
          cells.length,
          inInclusiveRange(3, 6),
          reason: '#$i region $region size',
        );
        expect(
          choconaComponents(ChoconaSize.small, cells),
          hasLength(1),
          reason: '#$i region $region must be connected',
        );
        for (final cell in cells) {
          expect(
            seen.add(cell),
            isTrue,
            reason: '#$i cell $cell in two regions',
          );
          expect(puzzle.regionOf[cell], region);
        }
        final clue = puzzle.clues[region];
        if (clue != null) {
          expect(
            clue,
            puzzle.shadedInSolution(region),
            reason: '#$i region $region clue counts shaded cells',
          );
        }
      }
      expect(seen, hasLength(25), reason: '#$i regions cover the board');
      expect(puzzle.fill, inInclusiveRange(0.24, 0.56), reason: '#$i fill');
      expect(
        shadedGroupsAreRectangles(ChoconaSize.small, [
          for (var cell = 0; cell < puzzle.cellCount; cell++)
            if (puzzle.solution[cell]) cell,
        ]),
        isTrue,
        reason: '#$i every shaded group is a rectangle',
      );
    }
  });

  test('a dealt board is proven unique and propagation finishes it', () {
    final rng = Random(42);
    for (var i = 0; i < 6; i++) {
      final puzzle = engine.generate(ChoconaSize.small, random: rng);
      // The exact solver re-derives the answer from the clues alone.
      final answers = engine.exactSolutions(puzzle, limit: 2);
      expect(
        answers,
        hasLength(1),
        reason: '#$i must have exactly one shading',
      );
      expect(
        answers.single,
        puzzle.solution,
        reason: '#$i unique answer is the dealt one',
      );
      final result = engine.propagate(puzzle);
      expect(
        result.solved,
        isTrue,
        reason: '#$i needs a guess, so it cannot ship',
      );
      for (var cell = 0; cell < puzzle.cellCount; cell++) {
        expect(
          result.marks[cell],
          choconaMarkOfSolution(puzzle.solution[cell]),
          reason: '#$i cell $cell',
        );
      }
    }
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play.
    final profile = gameProfiles['chocona'];
    expect(profile, isNotNull, reason: 'chocona missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
  });
}
