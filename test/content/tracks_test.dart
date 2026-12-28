import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_guides.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/tracks/tracks_engine.dart';

/// What Tracks owes the bar, checked against its own rule.
///
/// The game has no asset pool: every board is generated, so what can
/// break is the shape of the one size it ships, the promise that a
/// dealt board is unique, and the promise that it can be finished
/// without a guess. Those are the tests below.
void main() {
  const engine = TracksEngine();

  test('the one size is the stress-tested feed board', () {
    // 6x6, track length 17: counts alone are unique two times in
    // three there, and a median of 3 given pieces makes the board
    // unique and propagation-solved. Length 21 collapses the
    // no-guess rate, so it is not this board.
    expect(kTracksSize, 6);
    expect(kTracksLength, 17);
    expect(kTracksMaxGivens, 8);
    expect(kTracksLength, lessThan(kTracksSize * kTracksSize));
  });

  test('a dealt board obeys the rule: one track, counts, givens', () {
    final rng = Random(31);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      expect(puzzle.isLegal(puzzle.solution), isTrue, reason: '#$i');
      expect(puzzle.trackLength, kTracksLength, reason: '#$i');
      expect(
        puzzle.givenCount,
        lessThanOrEqualTo(kTracksMaxGivens),
        reason: '#$i',
      );
      // The clue set is exactly what the rule says: row and column
      // counts of track cells, A left, B right, given pieces on the
      // track and nowhere else.
      expect(puzzle.rowCounts.length, kTracksSize, reason: '#$i');
      expect(puzzle.colCounts.length, kTracksSize, reason: '#$i');
      expect(puzzle.colOf(puzzle.start), 0, reason: '#$i');
      expect(puzzle.colOf(puzzle.goal), kTracksSize - 1, reason: '#$i');
      for (final entry in puzzle.givens.entries) {
        expect(entry.value, puzzle.solution[entry.key], reason: '#$i');
      }
    }
  });

  test('a dealt board is proven unique and needs no guess', () {
    final rng = Random(32);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      final result = engine.solve(puzzle, limit: 2);
      expect(
        result.solutions.length,
        1,
        reason: '#$i must have exactly one track',
      );
      expect(
        result.propagationSolved,
        isTrue,
        reason: '#$i must finish by deduction alone',
      );
    }
  });

  test('the guide says how to play and how the board ends', () {
    final guide = gameGuides['tracks'];
    expect(guide, isNotNull);
    expect(guide!.category, 'LOGIC');
    expect(guide.objective.toLowerCase(), contains('track'));
    expect(guide.controls.toLowerCase(), contains('drag'));
    expect(guide.walkthrough.length, greaterThanOrEqualTo(3));
    expect(guide.strategies, isNotEmpty);
  });

  test('the game is in the Library, not the Deck, and says why', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play. The catalog records
    // the verdict.
    final profile = gameProfiles['tracks'];
    expect(profile, isNotNull, reason: 'tracks missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
    expect(profile.reason, isNull);
  });
}
