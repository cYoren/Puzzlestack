import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_guides.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/rule_grids/rule_grids_engine.dart';

/// What Rule Grids owes the bar, checked against its own shelf.
///
/// Curated Library material, never a feed card: rule inference time is
/// unbounded and three example pairs plus a paintable grid do not fit
/// a one-minute card. Every grid was authored for Puzzlestack (see
/// NOTES.md in the puzzle shed); the guide carries the format credit.
void main() {
  test('the shelf is small, curated and paintable at phone size', () {
    expect(kRuleGridsTasks.length, 24);
    for (final task in kRuleGridsTasks) {
      // 6 by 6 at most in the shipped shelf: a painted cell stays a
      // comfortable tap target even beside the examples strip.
      expect(task.rows, lessThanOrEqualTo(6), reason: task.id);
      expect(task.cols, lessThanOrEqualTo(6), reason: task.id);
      expect(task.examples.length, inInclusiveRange(2, 3),
          reason: task.id);
    }
  });

  test('the guide says how to play and carries the format credit', () {
    final guide = gameGuides['rule_grids'];
    expect(guide, isNotNull);
    expect(guide!.title, 'Rule Grids');
    expect(guide.category, 'LOGIC');
    expect(guide.objective.toLowerCase(), contains('rule'));
    expect(guide.controls.toLowerCase(), contains('paint'));
    expect(guide.walkthrough.length, greaterThanOrEqualTo(3));
    expect(guide.strategies, isNotEmpty);
    // Descriptive name in the app: no outside branding in the title or
    // objective. The credit line lives in strategies, with the licence.
    expect(guide.title.toUpperCase(), isNot(contains('ARC')));
    expect(guide.objective.toUpperCase(), isNot(contains('ARC')));
    expect(
      guide.strategies.join(' '),
      contains('Apache-2.0'),
      reason: 'guide must carry the format attribution',
    );
  });

  test('the game is in the Library, not the Deck, and says why', () {
    // Curated shelf by verdict, not by promotion queue: finite tasks
    // and unbounded inference time keep it off the feed for good.
    // Integration must add the catalog entry and regenerate
    // game_profiles.dart for this assertion to run.
    final profile = gameProfiles['rule_grids'];
    expect(profile, isNotNull, reason: 'rule_grids missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
    expect(profile.reason, isNull);
  });
}
