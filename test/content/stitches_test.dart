import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/stitches/stitches_engine.dart';

/// What Stitches owes the bar, checked against its own rule.
///
/// No asset pool: every board is generated, so what can break is the rule
/// itself (one stitch per side-adjacent region pair, one hole per cell,
/// corner-only contact needs no stitch), the promise that a dealt board
/// has exactly one answer, and the promise that propagation finishes it
/// without a guess.
void main() {
  const engine = StitchesEngine();

  test('the feed size is 5x5 with 6 regions, 6x6 behind it', () {
    expect(StitchesSize.small.rows, 5);
    expect(StitchesSize.small.cols, 5);
    expect(StitchesSize.small.regions, 6);
    expect(StitchesSize.large.rows, 6);
    expect(StitchesSize.large.cols, 6);
    expect(StitchesSize.large.regions, 8);
  });

  test('corner-only contact needs no stitch', () {
    // Region 1 at the top-left corner and region 2 one step diagonally
    // in touch only at a corner. The pairs are (0, 1) and (0, 2): there
    // is no (1, 2) pair to stitch, however close they look.
    final regionOf = List<int>.filled(25, 0);
    regionOf[0] = 1;
    regionOf[6] = 2;
    final puzzle = StitchesPuzzle(
      size: StitchesSize.small,
      regionOf: regionOf,
      rowClues: List<int>.filled(5, 0),
      colClues: List<int>.filled(5, 0),
      solution: const [(a: 0, b: 1), (a: 1, b: 6)],
    );
    expect(puzzle.pairs, hasLength(2));
    expect(
      puzzle.pairs.map((pair) => (pair.regionA, pair.regionB)),
      containsAll([(0, 1), (0, 2)]),
    );
    expect(puzzle.pairIndexOf(0, 6), -1, reason: 'diagonal is not a stitch');
  });

  test('every region is present and connected, clues count the holes', () {
    final rng = Random(41);
    for (final size in StitchesSize.values) {
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(size, random: rng);
        final seenRegions = puzzle.regionOf.toSet();
        expect(seenRegions, hasLength(size.regions), reason: size.name);
        for (final region in seenRegions) {
          final cells = [
            for (var cell = 0; cell < puzzle.cellCount; cell++)
              if (puzzle.regionOf[cell] == region) cell,
          ];
          final reached = <int>{cells.first};
          final stack = [cells.first];
          while (stack.isNotEmpty) {
            final cell = stack.removeLast();
            for (final other in [
              if (puzzle.rowOf(cell) > 0) cell - puzzle.cols,
              if (puzzle.rowOf(cell) + 1 < puzzle.rows) cell + puzzle.cols,
              if (puzzle.colOf(cell) > 0) cell - 1,
              if (puzzle.colOf(cell) + 1 < puzzle.cols) cell + 1,
            ]) {
              if (puzzle.regionOf[other] == region && reached.add(other)) {
                stack.add(other);
              }
            }
          }
          expect(
            reached,
            hasLength(cells.length),
            reason: '${size.name} #$i region $region is split',
          );
        }
        // The answer itself: one stitch per pair, one hole per cell,
        // and the clues are its hole counts.
        final partner = puzzle.solutionPartner;
        expect(
          puzzle.isSolvedPartner(partner),
          isTrue,
          reason: '${size.name} #$i answer must solve its own board',
        );
        for (var row = 0; row < puzzle.rows; row++) {
          expect(
            puzzle.rowHoles(partner, row),
            puzzle.rowClues[row],
            reason: '${size.name} #$i row $row',
          );
        }
        for (var col = 0; col < puzzle.cols; col++) {
          expect(
            puzzle.colHoles(partner, col),
            puzzle.colClues[col],
            reason: '${size.name} #$i col $col',
          );
        }
        final holes = partner.where((other) => other != -1).length;
        expect(holes, 2 * puzzle.stitchCount, reason: size.name);
      }
    }
  });

  test('a dealt board is proven unique, at every size', () {
    final rng = Random(42);
    for (final size in StitchesSize.values) {
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(size, random: rng);
        // The exact solver re-derives the answer from the clues alone.
        final answers = engine.exactSolutions(puzzle, limit: 2);
        expect(
          answers,
          hasLength(1),
          reason: '${size.name} #$i must have exactly one sewing',
        );
        expect(
          answers.single,
          puzzle.solution,
          reason: '${size.name} #$i unique answer is the dealt one',
        );
      }
    }
  });

  test('propagation solves every dealt board without a guess', () {
    final rng = Random(43);
    for (final size in StitchesSize.values) {
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(size, random: rng);
        final result = engine.propagate(puzzle);
        expect(result.consistent, isTrue, reason: '${size.name} #$i');
        expect(
          result.solved,
          isTrue,
          reason: '${size.name} #$i needs a guess, so it cannot ship',
        );
        expect(
          [for (final edge in result.placed) edge!],
          puzzle.solution,
          reason: '${size.name} #$i propagation lands on the answer',
        );
      }
    }
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play.
    final profile = gameProfiles['stitches'];
    expect(profile, isNotNull, reason: 'stitches missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
  });
}
