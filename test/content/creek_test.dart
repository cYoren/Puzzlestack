import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/creek/creek_board.dart';
import 'package:puzzle/ui/features/games/creek/creek_engine.dart';

/// What Creek owes the bar, checked against its own rule.
///
/// No asset pool: every board is generated, so what can break is the clue
/// rule itself (corner clues count the touching cells, white connects,
/// black is free), the promise that a dealt board has exactly one
/// answer, the promise that propagation finishes it without a guess,
/// and the badge geometry that keeps 6x6 readable at 320dp.
void main() {
  const engine = CreekEngine();

  test('the feed size is 6x6, with the easy 5x5 behind it', () {
    expect(CreekSize.standard.rows, 6);
    expect(CreekSize.standard.cols, 6);
    expect(CreekSize.easy.rows, 5);
    expect(CreekSize.easy.cols, 5);
    // No 7x7: with badge padding its cell falls under the tap floor.
    expect(CreekSize.values, hasLength(2));
  });

  test('badge geometry keeps the 6x6 cell past the tap floor at 320dp', () {
    const boardDp = 320.0;
    final cell6 = (1 - 2 * kCreekBoardMargin) * boardDp / 6;
    final cell5 = (1 - 2 * kCreekBoardMargin) * boardDp / 5;
    expect(
      cell6,
      greaterThanOrEqualTo(44),
      reason: '6x6 cell $cell6 dp must clear the 44dp tap floor',
    );
    expect(cell5, greaterThan(cell6));
    // The badge fits inside the margin it hangs into, and its numeral
    // stays a readable size at weight 900.
    final badgeRadiusDp = kCreekBadgeRadiusFraction * cell6;
    expect(
      badgeRadiusDp,
      lessThanOrEqualTo(kCreekBoardMargin * boardDp),
      reason: 'a border badge must not leave the board',
    );
    expect(
      kCreekBadgeFontFraction * cell6,
      greaterThanOrEqualTo(13),
      reason: 'badge numeral size at 320dp',
    );
    expect(
      2 * badgeRadiusDp,
      lessThan(cell6 / 2),
      reason: 'four badges must not cover the cell they describe',
    );
  });

  test('a corner clue counts its touching cells, one to four', () {
    final solution = List<bool>.filled(CreekSize.standard.cellCount, false);
    // A 2x2 black block in the middle: the point at its centre touches
    // four black cells and counts 4, which only Creek geometry allows
    // to be a satisfied clue.
    for (final cell in [14, 15, 20, 21]) {
      solution[cell] = true;
    }
    final bare = CreekPuzzle(
      size: CreekSize.standard,
      clues: List<int?>.filled(CreekSize.standard.pointCount, null),
      solution: solution,
    );
    expect(bare.pointCells(bare.pointIndex(0, 0)), hasLength(1));
    expect(bare.pointCells(bare.pointIndex(0, 3)), hasLength(2));
    expect(bare.pointCells(bare.pointIndex(3, 3)), hasLength(4));
    expect(bare.countAtSolution(bare.pointIndex(3, 3)), 4);
    expect(bare.countAtSolution(bare.pointIndex(2, 2)), 1);
  });

  test('every dealt clue is the black count of its touching cells', () {
    final rng = Random(41);
    for (final size in CreekSize.values) {
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(size, random: rng);
        expect(puzzle.clueCount, greaterThan(0), reason: size.name);
        expect(
          puzzle.clueCount,
          lessThanOrEqualTo(size.maxClues),
          reason: '${size.name} #$i badge cap',
        );
        expect(puzzle.fill, inInclusiveRange(0.24, 0.55), reason: size.name);
        for (var point = 0; point < puzzle.pointCount; point++) {
          final clue = puzzle.clues[point];
          if (clue == null) continue;
          var blacks = 0;
          for (final cell in puzzle.pointCells(point)) {
            if (puzzle.solution[cell]) blacks++;
          }
          expect(clue, blacks, reason: '${size.name} #$i point $point');
        }
        // The dealt white cells are one creek.
        expect(
          puzzle.whiteConnected([
            for (final isBlack in puzzle.solution) creekMarkOfSolution(isBlack),
          ]),
          isTrue,
          reason: '${size.name} #$i white network',
        );
      }
    }
  });

  test('a dealt board is proven unique, at every size', () {
    final rng = Random(42);
    for (final size in CreekSize.values) {
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(size, random: rng);
        // The exact solver re-derives the answer from the clues alone,
        // white connectivity included.
        final answers = engine.exactSolutions(puzzle, limit: 2);
        expect(
          answers,
          hasLength(1),
          reason: '${size.name} #$i must have exactly one picture',
        );
        expect(
          answers.single,
          puzzle.solution,
          reason: '${size.name} #$i unique answer is the dealt one',
        );
      }
    }
  });

  test('propagation solves every dealt board, feed is not basic-only', () {
    final rng = Random(43);
    for (final size in CreekSize.values) {
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(size, random: rng);
        final result = engine.propagate(puzzle);
        expect(
          result.solved,
          isTrue,
          reason: '${size.name} #$i needs a guess, so it cannot ship',
        );
        for (var cell = 0; cell < puzzle.cellCount; cell++) {
          expect(
            result.marks[cell],
            creekMarkOfSolution(puzzle.solution[cell]),
            reason: '${size.name} #$i cell $cell',
          );
        }
        if (size == CreekSize.standard) {
          expect(
            engine.isBasicOnly(puzzle),
            isFalse,
            reason: 'standard #$i is a basic-only board, not a feed deal',
          );
        }
      }
    }
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play.
    final profile = gameProfiles['creek'];
    expect(profile, isNotNull, reason: 'creek missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
  });
}
