import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/castle_wall/castle_wall_engine.dart';

/// What Castle Wall owes the bar, checked against its own rule.
///
/// The game has no asset pool: every board is generated, so what can
/// break is the shape of the one size it ships, the promise that a
/// dealt board is unique, and the promise that it can be finished
/// without a guess. The arrow semantics are pinned by hand below,
/// because that is the rule a Yajilin player will misread.
///
/// Guide, profile, registry and localisation entries are shared-file
/// integration work and are not checked here: this game enters as
/// Library, Logic, id castle_wall, and promoting it needs cold plays.
void main() {
  const engine = CastleWallEngine();

  test('the one size is the stress-tested feed board', () {
    // 5x5 measured a median 14 loop segments, 6 clues and 4
    // propagation rounds. 6x6 is Library on arrow readability at
    // 320dp, so it is not this board.
    expect(kCastleWallSize, 5);
    expect(kCastleWallEdgeCount, 40);
  });

  test('a dealt board obeys the rule and the acceptance filters', () {
    final rng = Random(41);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      expect(puzzle.isLegal(puzzle.solutionEdges), isTrue, reason: '#$i');
      expect(puzzle.loopLength, greaterThanOrEqualTo(10), reason: '#$i');
      expect(puzzle.clueCount, inInclusiveRange(4, 12), reason: '#$i');
      expect(puzzle.whiteCount, greaterThanOrEqualTo(1), reason: '#$i');
      expect(puzzle.blackCount, greaterThanOrEqualTo(1), reason: '#$i');
      expect(puzzle.arrowCount, greaterThanOrEqualTo(2), reason: '#$i');
      expect(puzzle.rounds, greaterThanOrEqualTo(3), reason: '#$i');
      for (final entry in puzzle.clues.entries) {
        // The loop never enters a clue cell.
        expect(puzzle.isLoopCell(entry.key), isFalse, reason: '#$i');
        // White inside, black outside, grey either.
        if (entry.value.isWhite) {
          expect(puzzle.inside[entry.key], isTrue, reason: '#$i');
        }
        if (entry.value.isBlack) {
          expect(puzzle.inside[entry.key], isFalse, reason: '#$i');
        }
        // A grey clue always carries its arrow, and every arrow count
        // is the collinear segment count in the answer.
        if (entry.value.isGrey) {
          expect(entry.value.hasArrow, isTrue, reason: '#$i');
        }
        if (entry.value.hasArrow) {
          expect(
            puzzle.arrowCountIn(entry.key, puzzle.solutionEdges),
            entry.value.number,
            reason: '#$i clue at ${entry.key}',
          );
        }
      }
    }
  });

  test('a dealt board is proven unique and needs no guess', () {
    final rng = Random(42);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      final result = engine.solve(puzzle, limit: 2);
      expect(
        result.solutions.length,
        1,
        reason: '#$i must have exactly one wall',
      );
      expect(result.solutions.single, puzzle.solutionEdges, reason: '#$i');
      expect(
        result.propagationSolved,
        isTrue,
        reason: '#$i must finish by deduction alone',
      );
      expect(result.provedIn, puzzle.solutionEdges, reason: '#$i');
    }
  });

  test('every clue earns its place under the propagator', () {
    // Minimisation kept a downgrade only while propagation still
    // finished, and later steps only weaken the clue set, so removing
    // or downgrading any dealt clue must now break propagation.
    final rng = Random(43);
    for (var i = 0; i < 3; i++) {
      final puzzle = engine.generate(random: rng);
      for (final entry in puzzle.clues.entries) {
        final removed = {...puzzle.clues}..remove(entry.key);
        expect(
          engine.propagate(removed).complete,
          isFalse,
          reason: '#$i removing clue at ${entry.key}',
        );
        final clue = entry.value;
        if (clue.hasArrow && !clue.isGrey) {
          final dropped = {...puzzle.clues, entry.key: clue.withoutArrow()};
          expect(
            engine.propagate(dropped).complete,
            isFalse,
            reason: '#$i dropping arrow at ${entry.key}',
          );
          final greyed = {...puzzle.clues, entry.key: clue.asGrey()};
          expect(
            engine.propagate(greyed).complete,
            isFalse,
            reason: '#$i greying clue at ${entry.key}',
          );
        }
      }
    }
  });

  group('the arrow rule, pinned by hand', () {
    // A ring around (2,3): loop cells (1,2) to (3,4), centre inside.
    int ringMask() {
      const ring = [
        (1, 2),
        (1, 3),
        (1, 4),
        (2, 4),
        (3, 4),
        (3, 3),
        (3, 2),
        (2, 2),
      ];
      var mask = 0;
      for (var i = 0; i < ring.length; i++) {
        final a = ring[i].$1 * kCastleWallSize + ring[i].$2;
        final b =
            ring[(i + 1) % ring.length].$1 * kCastleWallSize +
            ring[(i + 1) % ring.length].$2;
        mask |= 1 << castleWallEdgeId(a, b);
      }
      return mask;
    }

    CastleWallPuzzle withClues(Map<int, CastleWallClue> clues) =>
        CastleWallPuzzle(clues: clues, solutionEdges: ringMask());

    int at(int row, int col) => row * kCastleWallSize + col;

    test('white inside, black outside, loop never on a clue', () {
      final puzzle = withClues({
        at(2, 3): CastleWallClue(colour: CastleWallColour.white),
        at(0, 0): CastleWallClue(colour: CastleWallColour.black),
      });
      expect(puzzle.inside[at(2, 3)], isTrue);
      expect(puzzle.inside[at(0, 0)], isFalse);
      expect(puzzle.isLegal(puzzle.solutionEdges), isTrue);

      final swapped = withClues({
        at(2, 3): CastleWallClue(colour: CastleWallColour.black),
      });
      expect(swapped.isLegal(swapped.solutionEdges), isFalse);

      final onLoop = withClues({
        at(1, 2): CastleWallClue(
          colour: CastleWallColour.grey,
          arrow: CastleWallDir.east,
          number: 2,
        ),
      });
      expect(
        onLoop.isLegal(onLoop.solutionEdges),
        isFalse,
        reason: 'the loop enters this clue cell',
      );
    });

    test('an arrow counts collinear wall past other clues', () {
      // From (1,0) east the wall segments (1,2)-(1,3) and (1,3)-(1,4)
      // count, past the clue at (1,1). Both clues say 2.
      final puzzle = withClues({
        at(1, 0): CastleWallClue(
          colour: CastleWallColour.grey,
          arrow: CastleWallDir.east,
          number: 2,
        ),
        at(1, 1): CastleWallClue(
          colour: CastleWallColour.black,
          arrow: CastleWallDir.east,
          number: 2,
        ),
      });
      expect(puzzle.arrowCountIn(at(1, 0), puzzle.solutionEdges), 2);
      expect(puzzle.isLegal(puzzle.solutionEdges), isTrue);
    });

    test('perpendicular wall does not count, unlike Yajilin', () {
      // From (2,0) east there is no horizontal wall in row 2. The
      // vertical wall at column 2 runs across the arrow and must not
      // count, and the cells the arrow sees are irrelevant.
      final puzzle = withClues({
        at(2, 0): CastleWallClue(
          colour: CastleWallColour.grey,
          arrow: CastleWallDir.east,
          number: 0,
        ),
      });
      expect(puzzle.arrowCountIn(at(2, 0), puzzle.solutionEdges), 0);
      expect(puzzle.isLegal(puzzle.solutionEdges), isTrue);

      final yajilinReading = withClues({
        at(2, 0): CastleWallClue(
          colour: CastleWallColour.grey,
          arrow: CastleWallDir.east,
          number: 2,
        ),
      });
      expect(yajilinReading.isLegal(yajilinReading.solutionEdges), isFalse);
    });
  });
}
