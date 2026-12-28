import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/shakashaka/shakashaka_engine.dart';

/// What Shakashaka owes the bar, checked against its own rule.
///
/// No asset pool: every board is generated, so what can break is the
/// canon clue rule (a number counts any triangle in an orthogonally
/// adjacent cell, whatever its orientation), the rectangle rule
/// (tilted diamonds count), the promise that a dealt board has exactly
/// one answer, and the promise that propagation finishes it without a
/// guess after clue minimisation.
void main() {
  const engine = ShakashakaEngine();

  test('the feed size is 5x5, with 6x6 and 7x7 in the Library', () {
    expect(ShakashakaSize.small.rows, 5);
    expect(ShakashakaSize.small.cols, 5);
    expect(ShakashakaSize.small.blackCount, 4);
    expect(ShakashakaSize.medium.rows, 6);
    expect(ShakashakaSize.medium.cols, 6);
    expect(ShakashakaSize.medium.blackCount, 6);
    expect(ShakashakaSize.large.rows, 7);
    expect(ShakashakaSize.large.cols, 7);
    expect(ShakashakaSize.large.blackCount, 8);
  });

  test('every dealt clue counts neighbouring triangles of any corner', () {
    final rng = Random(41);
    for (final size in ShakashakaSize.values) {
      for (var i = 0; i < 3; i++) {
        final puzzle = engine.generate(size, random: rng);
        expect(
          puzzle.numberedCount,
          greaterThanOrEqualTo(4),
          reason: size.name,
        );
        for (var cell = 0; cell < puzzle.cellCount; cell++) {
          final clue = puzzle.clues[cell];
          if (clue == null) continue;
          expect(
            puzzle.black[cell],
            isTrue,
            reason: '${size.name} #$i clue sits on a black cell',
          );
          var triangles = 0;
          for (final other in puzzle.neighbours(cell)) {
            if (!puzzle.black[other] &&
                isShakashakaTriangle(puzzle.solution[other])) {
              triangles++;
            }
          }
          expect(clue, triangles, reason: '${size.name} #$i cell $cell');
        }
        // Unnumbered black cells exist only after minimisation, and the
        // answer still satisfies the full rule by construction.
        expect(
          puzzle.isSolvedMarks(puzzle.solution),
          isTrue,
          reason: '${size.name} #$i answer obeys clues and rectangles',
        );
        expect(
          puzzle.whiteRectangleCount(puzzle.solution),
          greaterThanOrEqualTo(2),
          reason: '${size.name} #$i white areas are real rectangles',
        );
      }
    }
  });

  test('a dealt board is proven unique, at every size', () {
    final rng = Random(42);
    for (final size in ShakashakaSize.values) {
      for (var i = 0; i < 3; i++) {
        final puzzle = engine.generate(size, random: rng);
        final answers = engine.exactSolutions(puzzle, limit: 2);
        expect(
          answers,
          hasLength(1),
          reason: '${size.name} #$i must have exactly one placement',
        );
        expect(
          answers.single,
          puzzle.solution,
          reason: '${size.name} #$i unique answer is the dealt one',
        );
      }
    }
  });

  test('propagation solves every dealt board, minimised clues included', () {
    final rng = Random(43);
    for (final size in ShakashakaSize.values) {
      for (var i = 0; i < 3; i++) {
        final puzzle = engine.generate(size, random: rng);
        final result = engine.propagate(puzzle);
        expect(
          result.solved,
          isTrue,
          reason: '${size.name} #$i needs a guess, so it cannot ship',
        );
        expect(
          result.rounds,
          greaterThanOrEqualTo(2),
          reason: '${size.name} #$i never needed a second round',
        );
        expect(
          result.marks,
          puzzle.solution,
          reason: '${size.name} #$i propagation proves the dealt answer',
        );
      }
    }
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play.
    final profile = gameProfiles['shakashaka'];
    expect(profile, isNotNull, reason: 'shakashaka missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
  });
}
