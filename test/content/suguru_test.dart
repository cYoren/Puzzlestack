import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_guides.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/suguru/suguru_engine.dart';

/// What Suguru owes the bar, checked against its own rule.
///
/// There is no asset pool: every board is generated, so what can break
/// is the shape of the deal. Regions of size 3 to 5 tiling a 5x5 feed
/// board, givens that agree with a legal answer, exactly one answer,
/// and no guess needed. Those are the tests below.
void main() {
  const engine = SuguruEngine();

  test('the feed board is 5x5 with compact regions of 3 to 5', () {
    final rng = Random(97);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      expect(puzzle.rows, 5, reason: '#$i');
      expect(puzzle.cols, 5, reason: '#$i');
      var sizeFive = 0;
      for (final cells in puzzle.regionCells) {
        expect(cells.length, inInclusiveRange(3, 5), reason: '#$i');
        if (cells.length == 5) sizeFive++;
        // A region is one connected shape, not scattered cells that
        // happen to share an id.
        final seen = <int>{cells.first};
        final queue = [cells.first];
        while (queue.isNotEmpty) {
          final cell = queue.removeLast();
          final row = cell ~/ 5;
          final col = cell % 5;
          for (final dir in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            final r = row + dir.$1;
            final c = col + dir.$2;
            if (r < 0 || r >= 5 || c < 0 || c >= 5) continue;
            final next = r * 5 + c;
            if (cells.contains(next) && seen.add(next)) queue.add(next);
          }
        }
        expect(
          seen.length,
          cells.length,
          reason: '#$i region must be connected',
        );
      }
      // Mostly 5s: many small regions cannot pack their 1s without
      // touching, which is how the stress test measured unsolvable
      // tilings. Every composition deals at least two size-5 regions.
      expect(sizeFive, greaterThanOrEqualTo(2), reason: '#$i');
    }
  });

  test('a dealt board is proven unique and needs no guess', () {
    final rng = Random(98);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      expect(
        engine.countSolutions(puzzle.regions, puzzle.givens, limit: 2),
        1,
        reason: '#$i must have exactly one answer',
      );
      expect(
        engine.propagationSolves(puzzle),
        isTrue,
        reason: '#$i needs a guess, so it cannot ship',
      );
      expect(
        engine.isLegal(puzzle.regions, puzzle.solution),
        isTrue,
        reason: '#$i',
      );
      // Givens are minimised, not padded: a mirror of the generator
      // measured 2 to 11 givens, median 6, over 200 boards, so a deal
      // outside a wide band is a smell.
      expect(puzzle.givensCount, inInclusiveRange(2, 15), reason: '#$i');
    }
  });

  test('the guide says how to play and how the board ends', () {
    final guide = gameGuides['suguru'];
    expect(guide, isNotNull);
    expect(guide!.category, 'LOGIC');
    expect(guide.objective.toLowerCase(), contains('region'));
    expect(guide.controls.toLowerCase(), contains('tap'));
    expect(guide.walkthrough.length, greaterThanOrEqualTo(3));
    expect(guide.strategies, isNotEmpty);
  });

  test('the game is in the Library, not the Deck, and says why', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play.
    final profile = gameProfiles['suguru'];
    expect(profile, isNotNull, reason: 'suguru missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
    expect(profile.reason, isNull);
  });
}
