import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/stick_counts/stick_counts_engine.dart';

/// What Stick Counts owes the bar, checked against its own rules.
///
/// No asset pool: every board is generated, so what can break is the two
/// clue rules themselves (a white number is a stick length, a black
/// number counts ends pointing in), the dense-clue deal the stress test
/// measured as necessary, the promise that both number meanings show on
/// every dealt board, and the promise that a dealt board has exactly one
/// answer that forced-cell propagation finishes without a guess.
void main() {
  const engine = StickCountsEngine();

  test('the feed size is 5x5, with 6x6 and 7x7 behind it', () {
    expect(StickCountsSize.small.rows, 5);
    expect(StickCountsSize.small.cols, 5);
    expect(StickCountsSize.medium.rows, 6);
    expect(StickCountsSize.medium.cols, 6);
    expect(StickCountsSize.large.rows, 7);
    expect(StickCountsSize.large.cols, 7);
  });

  test('every dealt clue matches its own meaning in the answer', () {
    final rng = Random(41);
    for (final size in StickCountsSize.values) {
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(size, random: rng);
        // White clues: stick length, recomputed by walking the answer.
        for (final cell in puzzle.whiteCells) {
          final clue = puzzle.whiteClues[cell];
          if (clue == null) continue;
          final value = puzzle.solution[cell];
          var length = 1;
          for (final sign in const [1, -1]) {
            var row = puzzle.rowOf(cell);
            var col = puzzle.colOf(cell);
            while (true) {
              if (value == kStickHorizontal) {
                col += sign;
              } else {
                row += sign;
              }
              if (row < 0 ||
                  row >= puzzle.rows ||
                  col < 0 ||
                  col >= puzzle.cols) {
                break;
              }
              final other = row * puzzle.cols + col;
              if (puzzle.blocks[other] || puzzle.solution[other] != value) {
                break;
              }
              length++;
            }
          }
          expect(
            clue,
            length,
            reason: '${size.name} #$i white clue at $cell is a length',
          );
        }
        // Black clues: ends pointing in, recomputed neighbour by
        // neighbour. Left and right count when horizontal, above and
        // below when vertical.
        for (final cell in puzzle.blockCells) {
          final clue = puzzle.blackClues[cell];
          expect(
            clue,
            isNotNull,
            reason: '${size.name} #$i every black cell is numbered',
          );
          final row = puzzle.rowOf(cell);
          final col = puzzle.colOf(cell);
          var ends = 0;
          if (col > 0 && puzzle.solution[cell - 1] == kStickHorizontal) {
            ends++;
          }
          if (col + 1 < puzzle.cols &&
              puzzle.solution[cell + 1] == kStickHorizontal) {
            ends++;
          }
          if (row > 0 &&
              puzzle.solution[cell - puzzle.cols] == kStickVertical) {
            ends++;
          }
          if (row + 1 < puzzle.rows &&
              puzzle.solution[cell + puzzle.cols] == kStickVertical) {
            ends++;
          }
          expect(
            clue,
            ends,
            reason: '${size.name} #$i black clue at $cell counts ends',
          );
        }
        // No stick in the answer carries two white numbers.
        final seen = <int>{};
        for (final cell in puzzle.whiteCells) {
          if (seen.contains(cell)) continue;
          final comp = puzzle.stickCells(puzzle.solution, cell);
          seen.addAll(comp);
          expect(
            comp.where((other) => puzzle.whiteClues[other] != null).length,
            lessThanOrEqualTo(1),
            reason: '${size.name} #$i one number per stick',
          );
        }
      }
    }
  });

  test('clues stay dense and both meanings show on every board', () {
    final rng = Random(42);
    for (final size in StickCountsSize.values) {
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(size, random: rng);
        // Dense is the measured deal, not decoration: sparse clues fail.
        // Every black cell is numbered and most sticks are numbered, so
        // the clue count stays close to the white cell count.
        expect(
          puzzle.blackClueCount,
          puzzle.blockCount,
          reason: '${size.name} #$i every block numbered',
        );
        // Measured median is about one clue per white cell at 5x5; the
        // floor here only guards against a sparse-clue regression.
        expect(
          puzzle.clueCount,
          greaterThanOrEqualTo(puzzle.whiteCount * 2 ~/ 5),
          reason: '${size.name} #$i clues stay dense',
        );
        // Teaching filter: both meanings visible on the first board.
        expect(
          puzzle.whiteClueCount,
          greaterThanOrEqualTo(3),
          reason: '${size.name} #$i white numbers show',
        );
        expect(
          puzzle.blackClueCount,
          greaterThanOrEqualTo(2),
          reason: '${size.name} #$i black numbers show',
        );
        expect(
          puzzle.whiteClues.any((clue) => clue != null && clue >= 2),
          isTrue,
          reason: '${size.name} #$i a stick length above 1 shows',
        );
        expect(
          puzzle.blackClues.any((clue) => clue != null && clue >= 1),
          isTrue,
          reason: '${size.name} #$i an end count above 0 shows',
        );
      }
    }
  });

  test('a dealt board is proven unique, at every size', () {
    final rng = Random(43);
    for (final size in StickCountsSize.values) {
      for (var i = 0; i < 5; i++) {
        final puzzle = engine.generate(size, random: rng);
        final answers = engine.exactSolutions(puzzle, limit: 2);
        expect(
          answers,
          hasLength(1),
          reason: '${size.name} #$i must have exactly one laying',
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
    final rng = Random(44);
    for (final size in StickCountsSize.values) {
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(size, random: rng);
        final result = engine.propagate(puzzle);
        expect(
          result.solved,
          isTrue,
          reason: '${size.name} #$i needs a guess, so it cannot ship',
        );
        expect(
          result.marks,
          puzzle.solution,
          reason: '${size.name} #$i propagation lands on the answer',
        );
      }
    }
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play. The two number meanings
    // are also a teaching gate before any Deck promotion.
    final profile = gameProfiles['stick_counts'];
    expect(profile, isNotNull, reason: 'stick_counts missing from catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
  });
}
