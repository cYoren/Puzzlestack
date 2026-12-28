import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/undead/undead_engine.dart';

/// What Undead owes the bar, checked against its own rule.
///
/// No asset pool: every board is generated, so what can break is the
/// visibility rule itself (ghosts hide direct, vampires hide reflected,
/// zombies always show, a double visit counts twice), the promise that a
/// dealt board has exactly one answer, and the promise that propagation
/// finishes it without a guess at the tier its size promises.
void main() {
  const engine = UndeadEngine();

  test('the feed size is 5x5 with 10 mirrors, easy is 4x4 with 4', () {
    expect(UndeadSize.feed.rows, 5);
    expect(UndeadSize.feed.cols, 5);
    expect(UndeadSize.feed.mirrors, 10);
    expect(UndeadSize.feed.monsterCount, 15);
    expect(UndeadSize.feed.needsTier2, isFalse);
    expect(UndeadSize.easy.rows, 4);
    expect(UndeadSize.easy.cols, 4);
    expect(UndeadSize.easy.mirrors, 4);
    expect(UndeadSize.easy.monsterCount, 12);
    expect(UndeadSize.easy.needsTier2, isFalse);
    // Hard keeps the feed grid and drops two mirrors: fewer reflected
    // segments separate ghosts from vampires, so basic reasoning stalls
    // and the lookahead tier has to finish the board.
    expect(UndeadSize.hard.rows, 5);
    expect(UndeadSize.hard.mirrors, 8);
    expect(UndeadSize.hard.monsterCount, 17);
    expect(UndeadSize.hard.needsTier2, isTrue);
  });

  test('visibility flips at the first mirror', () {
    // Slash mirror in the centre of a 3x3: the top entry in column 1
    // visits cell 1 direct and cell 3 reflected. That flip is the whole
    // game, and it is pinned here so it cannot drift.
    final mirrors = List<int>.filled(9, kUndeadNoMirror);
    mirrors[4] = kUndeadSlash;
    final line = UndeadEngine.sightLines(3, 3, mirrors).lines[1];
    int countWith(int cell, int mark) {
      final marks = List<int>.filled(9, kUndeadUnknown);
      marks[cell] = mark;
      return UndeadEngine.visibleCount(line, marks);
    }

    expect(countWith(1, kUndeadGhost), 0, reason: 'ghost hides direct');
    expect(countWith(1, kUndeadVampire), 1, reason: 'vampire shows direct');
    expect(countWith(3, kUndeadGhost), 1, reason: 'ghost shows reflected');
    expect(countWith(3, kUndeadVampire), 0, reason: 'vampire hides reflected');
    expect(countWith(1, kUndeadZombie), 1);
    expect(countWith(3, kUndeadZombie), 1);
  });

  test('every dealt clue is the visible count of its sight line', () {
    final rng = Random(41);
    for (final size in UndeadSize.values) {
      final boards = size == UndeadSize.hard ? 3 : 4;
      for (var i = 0; i < boards; i++) {
        final puzzle = engine.generate(size, random: rng);
        expect(puzzle.mirrorCount, size.mirrors, reason: size.name);
        expect(puzzle.clues, hasLength(size.edgeClueCount), reason: size.name);
        // Totals are balanced and cover every monster cell.
        final sortedTotals = [...puzzle.totals]..sort();
        expect(
          sortedTotals.last - sortedTotals.first,
          lessThanOrEqualTo(2),
          reason: '${size.name} #$i totals stay balanced',
        );
        expect(
          puzzle.totals,
          UndeadEngine.totalsFor(puzzle.solution),
          reason: '${size.name} #$i totals match the answer',
        );
        // Every monster cell sits on some sight line: a cell no line
        // visits would be decided by totals alone.
        final sight = UndeadEngine.sightLines(
          puzzle.rows,
          puzzle.cols,
          puzzle.mirrors,
        );
        expect(sight.loops, isFalse, reason: '${size.name} #$i');
        final visited = <int>{
          for (final line in sight.lines)
            for (final visit in line) visit.cell,
        };
        expect(
          visited,
          puzzle.monsterCells.toSet(),
          reason: '${size.name} #$i every monster is seen by some line',
        );
        for (var index = 0; index < puzzle.clues.length; index++) {
          expect(
            puzzle.clues[index],
            puzzle.visibleCount(sight.lines[index], puzzle.solution),
            reason: '${size.name} #$i clue $index',
          );
        }
        expect(
          puzzle.isSolvedMarks(puzzle.solution),
          isTrue,
          reason: '${size.name} #$i the answer satisfies its own clues',
        );
      }
    }
  });

  test('a dealt board is proven unique, at every size', () {
    final rng = Random(42);
    for (final size in UndeadSize.values) {
      final boards = size == UndeadSize.hard ? 3 : 5;
      for (var i = 0; i < boards; i++) {
        final puzzle = engine.generate(size, random: rng);
        // The exact solver re-derives the answer from the clues alone.
        final answers = engine.exactSolutions(puzzle, limit: 2);
        expect(
          answers,
          hasLength(1),
          reason: '${size.name} #$i must have exactly one placement',
        );
        expect(
          answers.single,
          puzzle.solution,
          reason: '${size.name} #$i unique answer is the dealt one',
        );
      }
    }
  });

  test('propagation solves every dealt board at its promised tier', () {
    final rng = Random(43);
    for (final size in UndeadSize.values) {
      final boards = size == UndeadSize.hard ? 3 : 4;
      for (var i = 0; i < boards; i++) {
        final puzzle = engine.generate(size, random: rng);
        final result = engine.propagate(puzzle, tier2: size.needsTier2);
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
        if (size.needsTier2) {
          expect(
            engine.isBasicOnly(puzzle),
            isFalse,
            reason: 'hard #$i is a basic-only board, not a hard deal',
          );
          expect(
            result.tier2Uses,
            greaterThan(0),
            reason: 'hard #$i never needed the lookahead step',
          );
        } else {
          expect(
            engine.isBasicOnly(puzzle),
            isTrue,
            reason: '${size.name} #$i must be basic-filtered',
          );
        }
      }
    }
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play.
    final profile = gameProfiles['undead'];
    expect(profile, isNotNull, reason: 'undead missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
  });
}
