import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/mosaic/mosaic_engine.dart';

/// What Mosaic owes the bar, checked against its own rule.
///
/// No asset pool: every board is generated, so what can break is the clue
/// rule itself (the count includes the clue cell), the promise that a dealt
/// board has exactly one answer, and the promise that basic plus subset
/// propagation finishes it without a guess, while basic rules alone do not.
void main() {
  const engine = MosaicEngine();

  test('the feed size is 6x6, with 7x7 and 8x8 behind it', () {
    expect(MosaicSize.small.rows, 6);
    expect(MosaicSize.small.cols, 6);
    expect(MosaicSize.medium.rows, 7);
    expect(MosaicSize.large.rows, 8);
  });

  test('a clue counts its own cell', () {
    // One black cell in the middle of the board and nothing else. The clue
    // on that cell is 1, not 0: the count includes the clue cell itself,
    // which is the rule that separates Mosaic from a minesweeper count.
    final solution = List<bool>.filled(36, false);
    const centre = 2 * 6 + 2;
    solution[centre] = true;
    final puzzle = MosaicPuzzle(
      size: MosaicSize.small,
      clues: List<int?>.filled(36, null),
      solution: solution,
    );
    expect(puzzle.countAroundSolution(centre), 1);
    expect(puzzle.blockCells(centre), contains(centre));
    // A corner block is clipped to 4 cells and still includes its clue cell.
    expect(puzzle.blockCells(0), hasLength(4));
    expect(puzzle.blockCells(0), contains(0));
  });

  test('every dealt clue is the black count of its block, itself included', () {
    final rng = Random(41);
    for (final size in MosaicSize.values) {
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(size, random: rng);
        expect(puzzle.clueCount, greaterThan(0), reason: size.name);
        expect(puzzle.fill, inInclusiveRange(0.30, 0.70), reason: size.name);
        for (var cell = 0; cell < puzzle.cellCount; cell++) {
          final clue = puzzle.clues[cell];
          if (clue == null) continue;
          var blacks = 0;
          for (final other in puzzle.blockCells(cell)) {
            if (puzzle.solution[other]) blacks++;
          }
          expect(clue, blacks, reason: '${size.name} #$i cell $cell');
        }
      }
    }
  });

  test('a dealt board is proven unique, at every size', () {
    final rng = Random(42);
    for (final size in MosaicSize.values) {
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(size, random: rng);
        // The exact solver re-derives the answer from the clues alone.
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

  test('propagation solves every dealt board, basic alone does not', () {
    final rng = Random(43);
    for (final size in MosaicSize.values) {
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(size, random: rng);
        final result = engine.propagate(puzzle);
        expect(
          result.solved,
          isTrue,
          reason: '${size.name} #$i needs a guess, so it cannot ship',
        );
        expect(
          result.subsetUses,
          greaterThan(0),
          reason: '${size.name} #$i never needed the subset step',
        );
        for (var cell = 0; cell < puzzle.cellCount; cell++) {
          expect(
            result.marks[cell],
            mosaicMarkOfSolution(puzzle.solution[cell]),
            reason: '${size.name} #$i cell $cell',
          );
        }
        expect(
          engine.isBasicOnly(puzzle),
          isFalse,
          reason: '${size.name} #$i is a basic-only board, not a feed deal',
        );
      }
    }
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play.
    final profile = gameProfiles['mosaic'];
    expect(profile, isNotNull, reason: 'mosaic missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
  });
}
