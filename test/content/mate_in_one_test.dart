import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_guides.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/mate_in_one/mate_in_one_engine.dart';

/// What Mate in One owes the bar, checked against its own rule rather
/// than a count.
///
/// Chess is existing canon and the positions are our own: generated
/// offline by a Python mirror of the engine logic, filtered to exactly
/// one mating move, never copied from a puzzle database. What can break
/// is the pool promise (one mate, sparse, a real search among checks)
/// and the Library verdict: chess movement is outside knowledge, so
/// this game must never enter the feed.
void main() {
  const engine = MateInOneEngine();

  test('the board is 8x8 and positions stay sparse', () {
    expect(kMateInOneSize, 8);
    expect(engine.poolSize, greaterThanOrEqualTo(48));
    for (final puzzle in engine.pool) {
      expect(
        puzzle.pieceCount,
        inInclusiveRange(4, 10),
        reason: '${puzzle.placement} must stay sparse',
      );
      expect(puzzle.position.squares.length, 64);
    }
  });

  test('every dealt position has exactly one mating move', () {
    for (final puzzle in engine.pool) {
      expect(
        engine.verifyPuzzle(puzzle),
        isTrue,
        reason:
            '${puzzle.placement} must mate only by '
            '${puzzle.solutionUci}',
      );
    }
  });

  test('no dealt position is already mate, check or stalemate', () {
    for (final puzzle in engine.pool) {
      final position = puzzle.position;
      expect(position.whiteToMove, isTrue);
      expect(
        position.inCheck(false),
        isFalse,
        reason: 'Black may not start in check on White to move',
      );
      expect(position.isCheckmate, isFalse);
      expect(position.isStalemate, isFalse);
      expect(position.legalMoves(), isNotEmpty);
    }
  });

  test('the guide says how to play and how the board ends', () {
    final guide = gameGuides['mate_in_one'];
    expect(guide, isNotNull);
    expect(guide!.category, 'LOGIC');
    expect(guide.objective.toLowerCase(), contains('checkmate'));
    expect(guide.controls.toLowerCase(), contains('tap'));
    expect(guide.walkthrough.length, greaterThanOrEqualTo(3));
    expect(guide.strategies, isNotEmpty);
  });

  test('the game is in the Library, not the Deck, and says why', () {
    // Library only by verdict, not by default: chess piece movement is
    // outside knowledge, so the feed five-second read fails for
    // non-players while players finish in seconds. Integration must add
    // the catalog entry and regenerate game_profiles.dart for this
    // assertion to run.
    final profile = gameProfiles['mate_in_one'];
    expect(profile, isNotNull, reason: 'mate_in_one missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
    expect(profile.reason, isNull);
  });
}
