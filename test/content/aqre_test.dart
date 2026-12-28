import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/aqre/aqre_engine.dart';

/// What Aqre owes the bar, checked against its own rules.
///
/// No asset pool: every board is generated, so what can break is the
/// canon itself (one connected shaded group, a region number counting
/// shaded cells in its region, and no run of four shaded OR four white
/// in a row), the promise that a dealt board has exactly one answer,
/// and the promise that human propagation finishes it without a guess.
void main() {
  const engine = AqreEngine();

  test('the feed size is 6x6, with 5x5 as the easy tier', () {
    expect(AqreSize.medium.rows, 6);
    expect(AqreSize.medium.cols, 6);
    expect(AqreSize.small.rows, 5);
    expect(AqreSize.small.cols, 5);
    // Nothing above 6x6 until the solver improves.
    expect(AqreSize.values, hasLength(2));
  });

  test('regions partition the board and each region is connected', () {
    final rng = Random(41);
    for (final size in AqreSize.values) {
      for (var i = 0; i < 3; i++) {
        final puzzle = engine.generate(size, random: rng);
        final seen = <int>{};
        for (final region in puzzle.regionCells) {
          expect(region, isNotEmpty, reason: size.name);
          for (final cell in region) {
            expect(
              seen.add(cell),
              isTrue,
              reason: '${size.name} #$i cell $cell in two regions',
            );
          }
          // Flood fill inside the region reaches every cell of it.
          final regionSet = region.toSet();
          final reached = <int>{region.first};
          final queue = <int>[region.first];
          while (queue.isNotEmpty) {
            final cell = queue.removeLast();
            final row = cell ~/ puzzle.cols;
            final col = cell % puzzle.cols;
            for (final other in [
              if (row > 0) cell - puzzle.cols,
              if (row + 1 < puzzle.rows) cell + puzzle.cols,
              if (col > 0) cell - 1,
              if (col + 1 < puzzle.cols) cell + 1,
            ]) {
              if (regionSet.contains(other) && reached.add(other)) {
                queue.add(other);
              }
            }
          }
          expect(
            reached,
            regionSet,
            reason: '${size.name} #$i region $region is split',
          );
        }
        expect(seen, hasLength(puzzle.cellCount), reason: size.name);
      }
    }
  });

  test('every dealt clue is the shaded count of its region', () {
    final rng = Random(42);
    for (final size in AqreSize.values) {
      for (var i = 0; i < 3; i++) {
        final puzzle = engine.generate(size, random: rng);
        expect(puzzle.clueCount, greaterThan(0), reason: size.name);
        expect(puzzle.fill, inInclusiveRange(0.25, 0.65), reason: size.name);
        for (var region = 0; region < puzzle.regionCount; region++) {
          final clue = puzzle.clues[region];
          if (clue == null) continue;
          var shaded = 0;
          for (final cell in puzzle.regionCells[region]) {
            if (puzzle.solution[cell]) shaded++;
          }
          expect(clue, shaded, reason: '${size.name} #$i region $region');
          // The number is printed on the first cell of the region,
          // and that cell may itself be shaded or white.
          expect(puzzle.clueCellOf(region), puzzle.regionCells[region].first);
          expect(puzzle.clueAt(puzzle.clueCellOf(region)!), clue);
        }
      }
    }
  });

  test('the answer obeys every canon rule, checked raw', () {
    final rng = Random(43);
    for (final size in AqreSize.values) {
      for (var i = 0; i < 3; i++) {
        final puzzle = engine.generate(size, random: rng);
        // No run of four of either colour, horizontal or vertical.
        for (var row = 0; row < puzzle.rows; row++) {
          for (var col = 0; col + 3 < puzzle.cols; col++) {
            final window = [
              for (var j = 0; j < 4; j++)
                puzzle.solution[row * puzzle.cols + col + j],
            ];
            expect(
              window.toSet(),
              hasLength(2),
              reason: '${size.name} #$i row $row col $col runs four',
            );
          }
        }
        for (var col = 0; col < puzzle.cols; col++) {
          for (var row = 0; row + 3 < puzzle.rows; row++) {
            final window = [
              for (var j = 0; j < 4; j++)
                puzzle.solution[(row + j) * puzzle.cols + col],
            ];
            expect(
              window.toSet(),
              hasLength(2),
              reason: '${size.name} #$i col $col row $row runs four',
            );
          }
        }
        // One connected shaded group, flood filled from the first
        // shaded cell through shaded cells only.
        final shaded = [
          for (var cell = 0; cell < puzzle.cellCount; cell++)
            if (puzzle.solution[cell]) cell,
        ];
        expect(shaded, isNotEmpty, reason: size.name);
        final reached = <int>{shaded.first};
        final queue = <int>[shaded.first];
        while (queue.isNotEmpty) {
          final cell = queue.removeLast();
          final row = cell ~/ puzzle.cols;
          final col = cell % puzzle.cols;
          for (final other in [
            if (row > 0) cell - puzzle.cols,
            if (row + 1 < puzzle.rows) cell + puzzle.cols,
            if (col > 0) cell - 1,
            if (col + 1 < puzzle.cols) cell + 1,
          ]) {
            if (puzzle.solution[other] && reached.add(other)) {
              queue.add(other);
            }
          }
        }
        expect(
          reached,
          shaded.toSet(),
          reason: '${size.name} #$i shaded group is split',
        );
      }
    }
  });

  test('a dealt board is proven unique, at every size', () {
    final rng = Random(44);
    for (final size in AqreSize.values) {
      for (var i = 0; i < 3; i++) {
        final puzzle = engine.generate(size, random: rng);
        // The exact solver re-derives the answer from the clues alone.
        final answers = engine.exactSolutions(puzzle, limit: 2);
        expect(
          answers,
          hasLength(1),
          reason: '${size.name} #$i must have exactly one shading',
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
    final rng = Random(45);
    for (final size in AqreSize.values) {
      for (var i = 0; i < 3; i++) {
        final puzzle = engine.generate(size, random: rng);
        final result = engine.propagate(puzzle);
        expect(
          result.solved,
          isTrue,
          reason: '${size.name} #$i needs a guess, so it cannot ship',
        );
        for (var cell = 0; cell < puzzle.cellCount; cell++) {
          expect(
            result.marks[cell],
            aqreMarkOfSolution(puzzle.solution[cell]),
            reason: '${size.name} #$i cell $cell',
          );
        }
      }
    }
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play.
    final profile = gameProfiles['aqre'];
    expect(profile, isNotNull, reason: 'aqre missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
  });
}
