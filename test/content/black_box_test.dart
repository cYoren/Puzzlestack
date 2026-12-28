import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/black_box/black_box_engine.dart';

/// What Black Box owes the bar, checked against its own rules.
///
/// Existing canon (Tatham), not original. No asset pool: every board is
/// generated, so what can break is the beam physics, the promise that a
/// dealt board has exactly one placement behind its signature, and the
/// teaching sequence that carries the bend, the one idea that must land.
void main() {
  const engine = BlackBoxEngine();

  test('feed is 5x5: 3 balls easy, 4 balls standard', () {
    expect(BlackBoxMode.easy.rows, 5);
    expect(BlackBoxMode.easy.cols, 5);
    expect(BlackBoxMode.easy.ballCount, 3);
    expect(BlackBoxMode.standard.rows, 5);
    expect(BlackBoxMode.standard.cols, 5);
    expect(BlackBoxMode.standard.ballCount, 4);
  });

  test('teaching is visible balls first, then hidden, then easy', () {
    expect(BlackBoxMode.teachingVisibleOne.ballsVisible, isTrue);
    expect(BlackBoxMode.teachingVisibleOne.ballCount, 1);
    expect(BlackBoxMode.teachingVisibleTwo.ballsVisible, isTrue);
    expect(BlackBoxMode.teachingVisibleTwo.ballCount, 2);
    expect(BlackBoxMode.teachingHidden.ballsVisible, isFalse);
    expect(BlackBoxMode.teachingHidden.rows, 4);
    expect(BlackBoxMode.teachingHidden.ballCount, 2);
    expect(
      BlackBoxMode.teachingVisibleOne.nextTeaching,
      BlackBoxMode.teachingVisibleTwo,
    );
    expect(
      BlackBoxMode.teachingVisibleTwo.nextTeaching,
      BlackBoxMode.teachingHidden,
    );
    expect(BlackBoxMode.teachingHidden.nextTeaching, BlackBoxMode.easy);
  });

  test('stage 1 script shows a straight miss, a hit and a bend', () {
    final puzzle = engine.teachingPuzzle(BlackBoxMode.teachingVisibleOne);
    final sequence = engine.teachingSequence(BlackBoxMode.teachingVisibleOne);
    expect(sequence, [0, 2, 1]);
    // Straight: top entry 0 exits bottom entry 8.
    expect(puzzle.outcomeFor(0), 8);
    // Hit: top entry 2 runs into the visible ball.
    expect(puzzle.outcomeFor(2), puzzle.hitCode);
    // Bend: top entry 1 turns away from the ball and exits left entry
    // 12, without touching it.
    expect(puzzle.outcomeFor(1), 12);
  });

  test('stage 2 script shows both reflections', () {
    final puzzle = engine.teachingPuzzle(BlackBoxMode.teachingVisibleTwo);
    final sequence = engine.teachingSequence(BlackBoxMode.teachingVisibleTwo);
    expect(sequence, [13, 0]);
    // Cornered by two balls, left entry 13 bounces back out itself.
    expect(puzzle.outcomeFor(13), 13);
    // A ball beside the door sends top entry 0 straight back out.
    expect(puzzle.outcomeFor(0), 0);
  });

  test('the hidden teaching board is unique', () {
    final puzzle = engine.teachingPuzzle(BlackBoxMode.teachingHidden);
    expect(engine.isUnique(puzzle), isTrue);
    expect(
      engine.countSignatureMatches(
        BlackBoxMode.teachingHidden,
        puzzle.signature,
        limit: 2,
      ),
      1,
    );
  });

  test('a dealt board is proven unique, at both feed sizes', () {
    final rng = Random(42);
    for (final mode in [BlackBoxMode.easy, BlackBoxMode.standard]) {
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(mode, random: rng);
        // The exact counter re-derives the placement count from the
        // signature alone: exactly one placement may produce it.
        expect(
          engine.countSignatureMatches(mode, puzzle.signature, limit: 2),
          1,
          reason: '${mode.name} #$i must have exactly one placement',
        );
        expect(
          puzzle.hitCount,
          greaterThanOrEqualTo(2),
          reason: '${mode.name} #$i hits',
        );
        expect(
          puzzle.reflectionCount,
          greaterThanOrEqualTo(1),
          reason: '${mode.name} #$i reflections',
        );
      }
    }
  });

  test('no beam cap, score bands instead', () {
    // Firing all 20 entries is legal and scores bronze at best, so
    // brute force is self-defeating without being forbidden.
    expect(blackBoxScoreFor(8), BlackBoxScore.gold);
    expect(blackBoxScoreFor(11), BlackBoxScore.silver);
    expect(blackBoxScoreFor(20), BlackBoxScore.bronze);
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play. Black Box also has a
    // cold-player teaching gate before any Deck promotion.
    final profile = gameProfiles['black_box'];
    expect(profile, isNotNull, reason: 'black_box missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
  });
}
