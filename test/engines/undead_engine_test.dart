import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/undead/undead_engine.dart';
import 'package:puzzle/ui/features/games/undead/undead_provider.dart';

const engine = UndeadEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UndeadEngine', () {
    test('every generated board has exactly one answer', () {
      final rng = Random(3);
      for (final size in UndeadSize.values) {
        final boards = size == UndeadSize.hard ? 4 : 6;
        for (var i = 0; i < boards; i++) {
          final puzzle = engine.generate(size, random: rng);
          expect(
            engine.countSolutions(puzzle, limit: 2),
            1,
            reason: '${size.name} #$i must have one answer',
          );
          expect(
            puzzle.mirrorCount,
            size.mirrors,
            reason: '${size.name} #$i mirror count',
          );
          expect(
            puzzle.ghostTotal + puzzle.vampireTotal + puzzle.zombieTotal,
            size.monsterCount,
            reason: '${size.name} #$i totals cover every monster cell',
          );
        }
      }
    });

    test('the exact counter can find a second answer when one exists', () {
      // Loose clues on a fixed layout: many placements fit, so a counter
      // that always says one would be caught here.
      final puzzle = UndeadPuzzle(
        size: UndeadSize.easy,
        mirrors: const [
          kUndeadBackslash,
          kUndeadNoMirror,
          kUndeadNoMirror,
          kUndeadSlash,
          kUndeadNoMirror,
          kUndeadBackslash,
          kUndeadBackslash,
          kUndeadNoMirror,
          kUndeadNoMirror,
          kUndeadNoMirror,
          kUndeadNoMirror,
          kUndeadNoMirror,
          kUndeadNoMirror,
          kUndeadNoMirror,
          kUndeadNoMirror,
          kUndeadNoMirror,
        ],
        clues: List<int>.filled(16, 2),
        totals: const [4, 4, 4],
        solution: List<int>.filled(16, kUndeadUnknown),
      );
      expect(engine.countSolutions(puzzle, limit: 2), 2);
    });

    test('basic propagation finishes easy and feed, tier 2 finishes hard', () {
      final rng = Random(4);
      for (final size in UndeadSize.values) {
        final boards = size == UndeadSize.hard ? 4 : 5;
        for (var i = 0; i < boards; i++) {
          final puzzle = engine.generate(size, random: rng);
          final basic = engine.propagate(puzzle);
          expect(basic.consistent, isTrue, reason: '${size.name} #$i');
          if (size.needsTier2) {
            expect(
              basic.solved,
              isFalse,
              reason: 'hard #$i is basic-solved, not a hard deal',
            );
            final tier2 = engine.propagate(puzzle, tier2: true);
            expect(
              tier2.solved,
              isTrue,
              reason: 'hard #$i needs a guess, so it cannot ship',
            );
            expect(
              tier2.tier2Uses,
              greaterThan(0),
              reason: 'hard #$i never needed the lookahead step',
            );
            expect(
              tier2.marks,
              puzzle.solution,
              reason: 'hard #$i propagation lands on the dealt answer',
            );
          } else {
            expect(
              basic.solved,
              isTrue,
              reason: '${size.name} #$i needs a guess, so it cannot ship',
            );
            expect(
              basic.marks,
              puzzle.solution,
              reason: '${size.name} #$i propagation lands on the answer',
            );
          }
        }
      }
    });

    test('ghosts hide direct, vampires hide in mirrors, zombies show', () {
      // 3x3, slash mirror in the centre. The top entry in column 1 goes
      // down, reflects left and exits the left side: cell 1 is visited
      // direct, cell 3 reflected.
      final mirrors = List<int>.filled(9, kUndeadNoMirror);
      mirrors[4] = kUndeadSlash;
      final sight = UndeadEngine.sightLines(3, 3, mirrors);
      expect(sight.loops, isFalse);
      expect(sight.lines[1], [
        (cell: 1, reflected: false),
        (cell: 3, reflected: true),
      ]);

      int countWith(int cell, int mark) {
        final marks = List<int>.filled(9, kUndeadUnknown);
        marks[cell] = mark;
        return UndeadEngine.visibleCount(sight.lines[1], marks);
      }

      // Direct visit: ghost hides, vampire and zombie show.
      expect(countWith(1, kUndeadGhost), 0);
      expect(countWith(1, kUndeadVampire), 1);
      expect(countWith(1, kUndeadZombie), 1);
      // Reflected visit: vampire hides, ghost and zombie show.
      expect(countWith(3, kUndeadGhost), 1);
      expect(countWith(3, kUndeadVampire), 0);
      expect(countWith(3, kUndeadZombie), 1);

      // A backslash centre reflects the same entry right instead.
      mirrors[4] = kUndeadBackslash;
      final backslash = UndeadEngine.sightLines(3, 3, mirrors);
      expect(backslash.lines[1], [
        (cell: 1, reflected: false),
        (cell: 5, reflected: true),
      ]);
    });

    test('a monster passed twice counts twice', () {
      // Hand layout, pinned from the mirror: the bottom entry in column 1
      // (clue index 5) visits cell 5 direct and then reflected.
      final mirrors = List<int>.filled(16, kUndeadNoMirror);
      mirrors[0] = kUndeadSlash;
      mirrors[1] = kUndeadSlash;
      mirrors[2] = kUndeadBackslash;
      mirrors[6] = kUndeadSlash;
      mirrors[10] = kUndeadSlash;
      mirrors[15] = kUndeadSlash;
      final sight = UndeadEngine.sightLines(4, 4, mirrors);
      expect(sight.lines[5], [
        (cell: 13, reflected: false),
        (cell: 9, reflected: false),
        (cell: 5, reflected: false),
        (cell: 5, reflected: true),
        (cell: 4, reflected: true),
      ]);

      int countWith(int mark) {
        final marks = List<int>.filled(16, kUndeadUnknown);
        marks[5] = mark;
        return UndeadEngine.visibleCount(sight.lines[5], marks);
      }

      // Zombie shows on both visits, ghost and vampire on one each.
      expect(countWith(kUndeadZombie), 2);
      expect(countWith(kUndeadGhost), 1);
      expect(countWith(kUndeadVampire), 1);
    });

    test('unknown is its own state, and a tap cycles all four', () {
      expect(kUndeadUnknown, isNot(kUndeadGhost));
      expect(kUndeadGhost, isNot(kUndeadVampire));
      expect(kUndeadVampire, isNot(kUndeadZombie));
      var mark = kUndeadUnknown;
      mark = nextUndeadMark(mark);
      expect(mark, kUndeadGhost);
      mark = nextUndeadMark(mark);
      expect(mark, kUndeadVampire);
      mark = nextUndeadMark(mark);
      expect(mark, kUndeadZombie);
      mark = nextUndeadMark(mark);
      expect(mark, kUndeadUnknown);
    });

    test('a dealt board with nothing marked is not solved', () {
      final puzzle = engine.generate(UndeadSize.feed, random: Random(6));
      expect(
        puzzle.isSolvedMarks(
          List<int>.filled(puzzle.cellCount, kUndeadUnknown),
        ),
        isFalse,
      );
      expect(puzzle.isSolvedMarks(puzzle.solution), isTrue);
      // One monster swapped for another type breaks the totals.
      final flipped = [...puzzle.solution];
      final cell = puzzle.monsterCells.first;
      flipped[cell] = flipped[cell] == kUndeadGhost
          ? kUndeadVampire
          : kUndeadGhost;
      expect(puzzle.isSolvedMarks(flipped), isFalse);
    });

    test('a satisfied clue is judged on the player marks alone', () {
      final puzzle = engine.generate(UndeadSize.feed, random: Random(7));
      for (var index = 0; index < puzzle.clues.length; index++) {
        expect(
          puzzle.isClueSatisfied(puzzle.solution, index),
          isTrue,
          reason: 'clue $index',
        );
        expect(
          puzzle.isClueOver(puzzle.solution, index),
          isFalse,
          reason: 'clue $index',
        );
      }
      final blank = List<int>.filled(puzzle.cellCount, kUndeadUnknown);
      // Blank marks satisfy only a clue that counts zero visible monsters,
      // and pass no clue at all.
      for (var index = 0; index < puzzle.clues.length; index++) {
        expect(
          puzzle.isClueSatisfied(blank, index),
          puzzle.clues[index] == 0,
          reason: 'clue $index',
        );
        expect(puzzle.isClueOver(blank, index), isFalse, reason: 'clue $index');
      }
    });

    test('the hint never disagrees with the one answer', () {
      final rng = Random(8);
      for (final size in UndeadSize.values) {
        for (var i = 0; i < 3; i++) {
          final puzzle = engine.generate(size, random: rng);
          final marks = List<int>.filled(puzzle.cellCount, kUndeadUnknown);
          final found = engine.hint(puzzle, marks);
          expect(
            found,
            isNotNull,
            reason: '${size.name} #$i a fair board always has a step',
          );
          expect(
            found!.value,
            puzzle.solution[found.cell],
            reason: '${size.name} #$i hint is proved, not guessed',
          );
          expect(puzzle.isMirror(found.cell), isFalse);
        }
      }
    });

    test('the hint corrects a wrong mark instead of building on it', () {
      final puzzle = engine.generate(UndeadSize.feed, random: Random(9));
      final cell = puzzle.monsterCells.first;
      final marks = List<int>.filled(puzzle.cellCount, kUndeadUnknown);
      marks[cell] = puzzle.solution[cell] % 3 + 1;
      expect(marks[cell], isNot(puzzle.solution[cell]));
      final found = engine.hint(puzzle, marks);
      expect(found, isNotNull);
      expect(found!.cell, cell);
      expect(found.value, puzzle.solution[cell]);
    });

    test('the hint is applied, not merely outlined, and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(undeadProvider.notifier);

      notifier.hint();
      final first = container.read(undeadProvider);
      final cell = first.hintCell;
      expect(cell, isNotNull);
      expect(
        first.marks[cell!],
        first.puzzle.solution[cell],
        reason: 'the hint must write the proved monster',
      );

      notifier.hint();
      final second = container.read(undeadProvider);
      expect(
        second.hintCell,
        isNot(cell),
        reason: 'a second hint is about a different cell',
      );
    });

    test('a board can be finished through the ordinary tap input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(undeadProvider.notifier);
      final start = container.read(undeadProvider);
      // The deal is the feed board: 5x5 with 10 mirrors.
      expect(start.size, UndeadSize.feed);
      expect(start.rows, 5);
      expect(start.cols, 5);
      expect(start.puzzle.mirrorCount, 10);
      expect(start.puzzle.monsterCount, 15);

      for (final cell in start.puzzle.monsterCells) {
        // One tap for ghost, two for vampire, three for zombie.
        for (var tap = 0; tap < start.puzzle.solution[cell]; tap++) {
          notifier.cycle(cell);
        }
      }
      final after = container.read(undeadProvider);
      expect(after.decided, after.puzzle.monsterCount);
      expect(after.isSolved, isTrue);
    });

    test('tapping a mirror does nothing', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(undeadProvider.notifier);
      final start = container.read(undeadProvider);
      final mirrorCell = start.puzzle.mirrors.indexWhere(
        (mirror) => mirror != kUndeadNoMirror,
      );
      expect(mirrorCell, greaterThanOrEqualTo(0));
      notifier.cycle(mirrorCell);
      final after = container.read(undeadProvider);
      expect(after.decided, 0);
      expect(after.marks[mirrorCell], kUndeadUnknown);
      expect(
        notifier.canUndo,
        isFalse,
        reason: 'a mirror tap is not a move, so undo stays empty',
      );
    });

    test('undo takes back a tap, restart blanks the same puzzle', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(undeadProvider.notifier);
      final start = container.read(undeadProvider);
      final cells = start.puzzle.monsterCells;

      notifier.cycle(cells[0]);
      expect(container.read(undeadProvider).marks[cells[0]], kUndeadGhost);
      notifier.undo();
      expect(container.read(undeadProvider).marks[cells[0]], kUndeadUnknown);

      notifier.cycle(cells[1]);
      notifier.cycle(cells[2]);
      notifier.restart();
      final restarted = container.read(undeadProvider);
      expect(restarted.puzzle, same(start.puzzle));
      expect(restarted.decided, 0);
      expect(restarted.isSolved, isFalse);
      // Restart itself is undoable.
      notifier.undo();
      expect(container.read(undeadProvider).decided, 2);
    });

    test('solve drops the answer and undo takes it back', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(undeadProvider.notifier);

      notifier.solve();
      final solved = container.read(undeadProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.decided, solved.puzzle.monsterCount);
      expect(solved.ghosts, solved.puzzle.ghostTotal);
      expect(solved.vampires, solved.puzzle.vampireTotal);
      expect(solved.zombies, solved.puzzle.zombieTotal);

      notifier.undo();
      final back = container.read(undeadProvider);
      expect(back.isSolved, isFalse);
      expect(back.decided, 0);
    });

    test('easy is the teaching size, hard needs the lookahead tier', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(undeadProvider.notifier);

      notifier.setSize(UndeadSize.easy);
      final easy = container.read(undeadProvider);
      expect(easy.rows, 4);
      expect(easy.cols, 4);
      expect(easy.puzzle.mirrorCount, 4);
      expect(easy.puzzle.monsterCount, 12);
      expect(engine.isBasicOnly(easy.puzzle), isTrue);

      notifier.setSize(UndeadSize.hard);
      final hard = container.read(undeadProvider);
      expect(hard.rows, 5);
      expect(hard.puzzle.mirrorCount, 8);
      expect(hard.puzzle.monsterCount, 17);
      expect(engine.isBasicOnly(hard.puzzle), isFalse);
      expect(engine.propagate(hard.puzzle, tier2: true).solved, isTrue);
    });
  });
}
