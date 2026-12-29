import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_guides.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/subsets/subsets_engine.dart';

/// What Subsets owes the bar, checked against its own rule rather
/// than a count.
///
/// The game deals from a pregenerated pool, because sign-optimised
/// placement plus greedy given choice is too slow to run at deal
/// time. Every pooled board was generated from the Subset Link rules
/// only, never copied from an existing puzzle set, and dealing adds a
/// letter permutation and a grid symmetry. What can break is the
/// shape of the board, the promise that a dealt board is unique, and
/// the promise that it can be finished without a guess.
void main() {
  const engine = SubsetsEngine();

  test('the board is 4x4 and holds all 16 subsets once', () {
    expect(kSubsetsSize, 4);
    expect(kSubsetsEdges.length, 24);
    final puzzle = engine.generate(random: Random(11));
    expect(puzzle.rows, 4);
    expect(puzzle.cols, 4);
    expect(puzzle.solution.toSet(), {
      for (var v = 0; v < 16; v++) v,
    }, reason: 'empty set to full set, each exactly once');
    expect(puzzle.signs.length, 24);
    for (var cell = 0; cell < puzzle.cellCount; cell++) {
      if (puzzle.isGiven(cell)) {
        expect(
          puzzle.givens[cell],
          puzzle.solution[cell],
          reason: 'a given must agree with the answer',
        );
      }
    }
  });

  test('signs are dense and givens stay near the stress median', () {
    // Sign-optimised placement: median 20 horseshoes of 24, median 4
    // givens. Random placement needed a median of 8 givens, so these
    // bounds are the generator contract, not decoration.
    for (var i = 0; i < kSubsetsPool.length; i++) {
      final puzzle = engine.poolPuzzle(i);
      expect(
        puzzle.signCount,
        greaterThanOrEqualTo(20),
        reason: 'pool board #$i lost its sign optimisation',
      );
      expect(
        puzzle.givenCount,
        inInclusiveRange(3, 6),
        reason: 'pool board #$i givens drifted from the median of 4',
      );
    }
    final rng = Random(12);
    for (var i = 0; i < 10; i++) {
      final puzzle = engine.generate(random: rng);
      expect(puzzle.signCount, greaterThanOrEqualTo(20));
      expect(puzzle.givenCount, inInclusiveRange(3, 6));
    }
  });

  test('every pooled board is proven unique', () {
    for (var i = 0; i < kSubsetsPool.length; i++) {
      final puzzle = engine.poolPuzzle(i);
      final result = engine.solve(puzzle.signs, puzzle.givens, limit: 2);
      expect(
        result.solutions.length,
        1,
        reason: 'pool board #$i must have exactly one answer',
      );
      expect(
        result.solutions.single,
        puzzle.solution,
        reason: 'pool board #$i: the proof must land on the answer',
      );
    }
  });

  test('no dealt board needs a guess', () {
    final rng = Random(13);
    for (var i = 0; i < 12; i++) {
      final puzzle = engine.generate(random: rng);
      expect(
        engine.countSolutions(puzzle, limit: 2),
        1,
        reason: 'board #$i must have exactly one answer',
      );
      expect(
        engine.propagationSolves(puzzle),
        isTrue,
        reason: 'board #$i must fall to propagation alone',
      );
      expect(
        engine.solve(puzzle.signs, puzzle.givens).provedMasks,
        puzzle.solution,
        reason: 'board #$i: the proof must land on the stored answer',
      );
    }
  });

  test('a dealt board starts unsolved and its answer obeys the rule', () {
    final rng = Random(14);
    for (var i = 0; i < 10; i++) {
      final puzzle = engine.generate(random: rng);
      expect(
        engine.isSolved(puzzle, puzzle.initialEntries),
        isFalse,
        reason: 'board #$i must not deal solved',
      );
      expect(
        engine.isSolved(puzzle, puzzle.solution),
        isTrue,
        reason: 'board #$i: the stored answer obeys the rule',
      );
      expect(
        puzzle.initialEntries.where((entry) => entry == kSubsetsUnset).length,
        puzzle.cellCount - puzzle.givenCount,
      );
    }
  });

  test('the guide says how to play and how the board ends', () {
    final guide = gameGuides['subsets'];
    expect(guide, isNotNull);
    expect(guide!.category, 'LOGIC');
    expect(guide.objective.toLowerCase(), contains('subset'));
    expect(guide.controls.toLowerCase(), contains('tap'));
    expect(guide.walkthrough.length, greaterThanOrEqualTo(3));
    expect(guide.strategies, isNotEmpty);
  });

  test('the game is in the Library, not the Deck, and says why', () {
    // Library only per the stress verdict: fixed 4x4, notation
    // teaching cost, letter targets solved by cell focus plus a
    // letter row. Integration must add the catalog entry and
    // regenerate game_profiles.dart for this assertion to run.
    final profile = gameProfiles['subsets'];
    expect(profile, isNotNull, reason: 'subsets missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
    expect(profile.reason, isNull);
  });
}
