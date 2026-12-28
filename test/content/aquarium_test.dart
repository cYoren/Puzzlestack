import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/aquarium/aquarium_engine.dart';

/// What Aquarium owes the bar, checked against its own rule rather than a
/// count.
///
/// The game has no asset pool: every board is generated, so there is nothing
/// to audit row by row. What can break is the shape of the board, the promise
/// that a dealt board is unique, and the promise that it can be finished
/// without a guess. Those are the tests below.
void main() {
  const engine = AquariumEngine();

  test('the board is the stress-tested feed size', () {
    expect(kAquariumSize, 6);
    expect(kAquariumTanks, 10);
  });

  test('every dealt board is 10 connected tanks covering the grid', () {
    final rng = Random(97);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      expect(puzzle.tankCount, kAquariumTanks, reason: '#$i');
      expect(puzzle.tanks.length, kAquariumTanks, reason: '#$i');
      var covered = 0;
      for (var tank = 0; tank < puzzle.tankCount; tank++) {
        final cells = puzzle.tanks[tank];
        covered += cells.length;
        // No singleton tanks, none oversized: the quality filter.
        expect(
          cells.length,
          inInclusiveRange(2, 7),
          reason: '#$i tank $tank size',
        );
        // Connected: a flood fill from one cell reaches the whole tank.
        final seen = <int>{cells.first};
        final queue = [cells.first];
        while (queue.isNotEmpty) {
          final cell = queue.removeLast();
          final row = puzzle.rowOf(cell);
          final col = puzzle.colOf(cell);
          for (final (dr, dc) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            final r = row + dr;
            final c = col + dc;
            if (r < 0 || r >= puzzle.rows || c < 0 || c >= puzzle.cols) {
              continue;
            }
            final neighbour = puzzle.cell(r, c);
            if (puzzle.tankOf[neighbour] == tank && seen.add(neighbour)) {
              queue.add(neighbour);
            }
          }
        }
        expect(
          seen.length,
          cells.length,
          reason: '#$i tank $tank must be one connected region',
        );
      }
      expect(covered, puzzle.cellCount, reason: '#$i covers the grid');
    }
  });

  test('a dealt board is proven unique', () {
    final rng = Random(98);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      // The proof is exact backtracking over tank levels, not the
      // generator's good intentions: it re-derives the answer from the tanks
      // and clues alone, capped at 2 so ambiguity is what it detects.
      final count = engine.countSolutions(puzzle, cap: 2);
      expect(count.solutions, 1, reason: '#$i must have exactly one answer');
      expect(
        count.firstLevels,
        puzzle.solutionLevels,
        reason: '#$i the one answer is the one the app holds',
      );
    }
  });

  test('no dealt board needs a guess', () {
    // Level-elimination propagation only: a level dies when it would make a
    // clue unreachable. If every tank ends forced, the board is deduction
    // all the way down.
    final rng = Random(99);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      final deduction = engine.deduce(puzzle);
      expect(deduction.solved, isTrue, reason: '#$i needs a guess');
      expect(deduction.levels, puzzle.solutionLevels, reason: '#$i');
      expect(
        deduction.rounds,
        greaterThanOrEqualTo(2),
        reason: '#$i falls in one pass, too easy to deal',
      );
    }
  });

  test('the quality filter holds on every dealt board', () {
    final rng = Random(100);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      final fillFraction = puzzle.solutionFilled / puzzle.cellCount;
      expect(fillFraction, inInclusiveRange(0.30, 0.70), reason: '#$i fill');
      var partial = 0;
      for (var tank = 0; tank < puzzle.tankCount; tank++) {
        if (puzzle.isPartialLevel(tank, puzzle.solutionLevels[tank])) {
          partial++;
        }
      }
      expect(
        partial,
        greaterThanOrEqualTo(3),
        reason: '#$i partly filled tanks',
      );
      var extreme = 0;
      for (final clue in [...puzzle.rowClues, ...puzzle.colClues]) {
        if (clue == 0 || clue == puzzle.size) extreme++;
      }
      expect(extreme, lessThanOrEqualTo(3), reason: '#$i extreme clues');
    }
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play. The catalog records the
    // verdict.
    final profile = gameProfiles['aquarium'];
    expect(profile, isNotNull, reason: 'aquarium missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
    expect(profile.reason, isNull);
  });
}
