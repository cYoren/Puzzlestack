import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/palisade/palisade_engine.dart';

/// What Palisade owes the bar, checked against its own rule.
///
/// No asset pool: every board is generated, so what can break is the
/// clue rule itself (the count includes the outer border), the promise
/// that every region is exactly five cells, the promise that a dealt
/// board has exactly one answer, and the promise that basic propagation
/// finishes it without a guess.
void main() {
  const engine = PalisadeEngine();

  test('the feed size is 5 wide by 4 high, regions of five', () {
    expect(PalisadeSize.small.cols, 5);
    expect(PalisadeSize.small.rows, 4);
    expect(PalisadeSize.small.regionSize, 5);
    expect(PalisadeSize.small.regionCount, 4);
    expect(PalisadeSize.medium.rows, 5);
    expect(PalisadeSize.medium.cols, 5);
    expect(PalisadeSize.large.rows, 5);
    expect(PalisadeSize.large.cols, 6);
    for (final size in PalisadeSize.values) {
      expect(size.regionSize, 5, reason: size.name);
      expect(size.cellCount % size.regionSize, 0, reason: size.name);
    }
  });

  test('a clue counts the outer border', () {
    // Four horizontal strips of five. Internal walls run between the
    // strips and nowhere else, so every count below is outer border
    // plus strip walls, and the corner counts prove the border is in.
    final owner = [
      for (var row = 0; row < 4; row++)
        for (var col = 0; col < 5; col++) row,
    ];
    final probe = PalisadePuzzle(
      size: PalisadeSize.small,
      clues: List<int?>.filled(20, null),
      solutionWalls: const [],
      solutionOwner: owner,
    );
    final walls = [
      for (final edge in probe.edges) owner[edge.a] != owner[edge.b],
    ];
    final puzzle = PalisadePuzzle(
      size: PalisadeSize.small,
      clues: List<int?>.filled(20, null),
      solutionWalls: walls,
      solutionOwner: owner,
    );
    expect(puzzle.outerWalls(0), 2, reason: 'corner');
    expect(puzzle.outerWalls(1), 1, reason: 'rim');
    expect(puzzle.outerWalls(6), 0, reason: 'inside');
    // Corner: two outer walls plus the strip wall below.
    expect(puzzle.clueOfSolution(0), 3);
    // Rim: one outer wall plus the strip wall below.
    expect(puzzle.clueOfSolution(1), 2);
    // Inside: strip walls above and below, no outer wall.
    expect(puzzle.clueOfSolution(6), 2);
    // Bottom corner: two outer walls plus the strip wall above.
    expect(puzzle.clueOfSolution(19), 3);
    expect(puzzle.isSolvedWalls(walls), isTrue);
  });

  test('every dealt clue is the wall count of its cell, border included', () {
    final rng = Random(41);
    for (final size in PalisadeSize.values) {
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(size, random: rng);
        expect(puzzle.clueCount, greaterThan(0), reason: size.name);
        // Regions are connected and exactly five cells: the answer
        // walls enclose regionCount regions of regionSize.
        final regions = puzzle.regionsOf(puzzle.solutionWalls);
        expect(regions, hasLength(puzzle.regionCount), reason: size.name);
        for (final region in regions) {
          expect(region, hasLength(puzzle.regionSize), reason: size.name);
        }
        for (var cell = 0; cell < puzzle.cellCount; cell++) {
          final clue = puzzle.clues[cell];
          if (clue == null) continue;
          var walls = puzzle.outerWalls(cell);
          for (final other in puzzle.neighbours(cell)) {
            if (puzzle.solutionOwner[other] != puzzle.solutionOwner[cell]) {
              walls++;
            }
          }
          expect(clue, walls, reason: '${size.name} #$i cell $cell');
          expect(
            clue,
            puzzle.clueOfSolution(cell),
            reason: '${size.name} #$i cell $cell',
          );
        }
      }
    }
  });

  test('a dealt board is proven unique, at every size', () {
    final rng = Random(42);
    for (final size in PalisadeSize.values) {
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(size, random: rng);
        // The exact solver re-derives the answer from the clues alone.
        final answers = engine.exactSolutions(puzzle, limit: 2);
        expect(
          answers,
          hasLength(1),
          reason: '${size.name} #$i must have exactly one partition',
        );
        expect(
          answers.single,
          puzzle.solutionWalls,
          reason: '${size.name} #$i unique answer is the dealt one',
        );
      }
    }
  });

  test('basic propagation solves every dealt board without guessing', () {
    final rng = Random(43);
    for (final size in PalisadeSize.values) {
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(size, random: rng);
        final result = engine.propagate(puzzle);
        expect(
          result.solved,
          isTrue,
          reason: '${size.name} #$i needs a guess, so it cannot ship',
        );
        for (var edge = 0; edge < puzzle.edgeCount; edge++) {
          expect(
            result.marks[edge],
            palisadeMarkOfSolution(puzzle.solutionWalls[edge]),
            reason: '${size.name} #$i edge $edge',
          );
        }
      }
    }
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play.
    final profile = gameProfiles['palisade'];
    expect(profile, isNotNull, reason: 'palisade missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
  });
}
