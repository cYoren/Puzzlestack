import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/subsets/subsets_engine.dart';
import 'package:puzzle/ui/features/games/subsets/subsets_provider.dart';

const engine = SubsetsEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SubsetsEngine', () {
    test('relations: horseshoe iff comparable, open end superset', () {
      // Masks: bit 0 is A, bit 1 is B, bit 2 is C, bit 3 is D.
      expect(
        subsetsRelation(0, 15),
        kSubsetsSubset,
        reason: 'the empty set sits inside the full set',
      );
      expect(subsetsRelation(15, 0), kSubsetsSuperset);
      expect(subsetsRelation(1, 3), kSubsetsSubset, reason: 'A inside AB');
      expect(subsetsRelation(3, 1), kSubsetsSuperset);
      expect(
        subsetsRelation(1, 2),
        kSubsetsIncomparable,
        reason: 'A and B contain neither each other: no sign',
      );
      expect(
        subsetsRelation(3, 5),
        kSubsetsIncomparable,
        reason: 'AB and AC share A but neither contains the other',
      );
      expect(
        subsetsRelation(7, 7),
        kSubsetsIncomparable,
        reason: 'equal sets are not a strict containment',
      );
      expect(
        subsetsRelation(0, 1),
        kSubsetsSubset,
        reason:
            'the empty set is inside every non-empty set, so it '
            'can never sit across a no-sign edge from one',
      );
    });

    test('every pooled board is unique and propagation-solved', () {
      for (var i = 0; i < kSubsetsPool.length; i++) {
        final puzzle = engine.poolPuzzle(i);
        final result = engine.solve(puzzle.signs, puzzle.givens, limit: 2);
        expect(result.isUnique, isTrue, reason: 'pool board #$i');
        expect(
          result.propagationSolved,
          isTrue,
          reason: 'pool board #$i needs a guess, so it cannot ship',
        );
        expect(result.provedMasks, puzzle.solution, reason: 'pool #$i');
        expect(engine.isLegalEntries(puzzle.signs, puzzle.solution), isTrue);
      }
    });

    test('dealt transforms keep the proof', () {
      final rng = Random(2);
      for (var i = 0; i < 16; i++) {
        final puzzle = engine.generate(random: rng);
        expect(
          engine.countSolutions(puzzle, limit: 2),
          1,
          reason: 'board #$i must have one answer',
        );
        expect(engine.propagationSolves(puzzle), isTrue, reason: '#$i');
        expect(puzzle.solution.toSet().length, 16);
      }
    });

    test('the negative rule is load bearing', () {
      final puzzle = engine.generate(random: Random(3));
      expect(engine.isLegalEntries(puzzle.signs, puzzle.solution), isTrue);
      // Flipping any single sign, horseshoe to no sign or no sign to
      // horseshoe, must break the stored answer. If a no-sign edge
      // could flip freely, the negative rule would be decoration.
      for (var e = 0; e < puzzle.signs.length; e++) {
        final flipped = [...puzzle.signs];
        flipped[e] = puzzle.signs[e] == kSubsetsIncomparable
            ? kSubsetsSubset
            : kSubsetsIncomparable;
        expect(
          engine.isLegalEntries(flipped, puzzle.solution),
          isFalse,
          reason: 'edge #$e sign must matter',
        );
      }
      // A repeat, an undecided cell and an out-of-range mask all fail.
      final repeated = [...puzzle.solution];
      repeated[0] = repeated[1];
      expect(engine.isLegalEntries(puzzle.signs, repeated), isFalse);
      final undecided = [...puzzle.solution];
      undecided[0] = kSubsetsUnset;
      expect(engine.isLegalEntries(puzzle.signs, undecided), isFalse);
      expect(engine.duplicateCells(repeated), containsAll([0, 1]));
      expect(engine.brokenEdges(puzzle, puzzle.solution), isEmpty);
    });

    test('the hint proves a set the answer agrees with', () {
      final rng = Random(5);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(random: rng);
        final found = engine.hint(puzzle, puzzle.initialEntries);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(
          found!.mask,
          puzzle.solution[found.cell],
          reason: 'board #$i: the hint must be true of the one answer',
        );
        expect(
          engine.hint(puzzle, puzzle.solution),
          isNull,
          reason: 'nothing left to prove on a finished board',
        );
      }
    });
  });

  group('SubsetsNotifier', () {
    test('focus plus letter row edits one cell, givens stay locked', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(subsetsProvider.notifier);
      final start = container.read(subsetsProvider);
      final open = start.focusedCell!;
      expect(
        start.puzzle.isGiven(open),
        isFalse,
        reason: 'focus starts on a cell the player decides',
      );

      notifier.toggleLetter(0);
      var state = container.read(subsetsProvider);
      expect(state.entries[open], 1, reason: 'first toggle decides: {A}');
      notifier.toggleLetter(2);
      state = container.read(subsetsProvider);
      expect(state.entries[open], 5, reason: '{A, C}');
      notifier.toggleLetter(0);
      notifier.toggleLetter(2);
      state = container.read(subsetsProvider);
      expect(
        state.entries[open],
        0,
        reason:
            'toggling the last letter off leaves the empty set, '
            'decided, not unset',
      );
      notifier.clearCell();
      state = container.read(subsetsProvider);
      expect(
        state.entries[open],
        kSubsetsUnset,
        reason: 'Clear is what returns a cell to undecided',
      );
      notifier.setEmpty();
      expect(container.read(subsetsProvider).entries[open], 0);

      final given = [
        for (var cell = 0; cell < 16; cell++)
          if (start.puzzle.isGiven(cell)) cell,
      ].first;
      final historyBefore = container.read(subsetsProvider).history.length;
      notifier.focusCell(given);
      notifier.toggleLetter(1);
      notifier.clearCell();
      state = container.read(subsetsProvider);
      expect(
        state.entries[given],
        start.puzzle.givens[given],
        reason: 'a given cannot be edited',
      );
      expect(
        state.history.length,
        historyBefore,
        reason: 'focus and locked edits are not board moves',
      );
    });

    test('undo, restart and new game behave', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(subsetsProvider.notifier);
      final start = container.read(subsetsProvider);
      final open = start.focusedCell!;

      notifier.toggleLetter(1);
      notifier.toggleLetter(3);
      notifier.undo();
      var state = container.read(subsetsProvider);
      expect(state.entries[open], 2, reason: 'undo drops the D toggle');

      notifier.restart();
      state = container.read(subsetsProvider);
      expect(state.entries, start.puzzle.initialEntries);
      expect(state.isSolved, isFalse);
      expect(
        state.puzzle,
        same(start.puzzle),
        reason: 'restart keeps the same board',
      );

      notifier.undo();
      expect(
        container.read(subsetsProvider).entries[open],
        2,
        reason: 'restart is undoable',
      );

      notifier.newGame();
      state = container.read(subsetsProvider);
      expect(state.history, isEmpty);
      expect(state.isSolved, isFalse);
      expect(state.entries, state.puzzle.initialEntries);
    });

    test('the hint is applied, and hinting to the end solves', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(subsetsProvider.notifier);
      notifier.hint();
      final state = container.read(subsetsProvider);
      expect(state.hintCell, isNotNull);
      expect(
        state.entries[state.hintCell!],
        state.puzzle.solution[state.hintCell!],
        reason: 'the proved set must be written into the state',
      );
      expect(state.focusedCell, state.hintCell);
      for (var i = 0; i < state.puzzle.cellCount; i++) {
        notifier.hint();
      }
      expect(container.read(subsetsProvider).isSolved, isTrue);
    });

    test('the letter row alone can finish a board', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(subsetsProvider.notifier);
      final puzzle = container.read(subsetsProvider).puzzle;
      for (var cell = 0; cell < puzzle.cellCount; cell++) {
        if (puzzle.isGiven(cell)) continue;
        notifier.focusCell(cell);
        final target = puzzle.solution[cell];
        if (target == 0) {
          notifier.setEmpty();
        } else {
          for (var letter = 0; letter < 4; letter++) {
            if (target & (1 << letter) != 0) {
              notifier.toggleLetter(letter);
            }
          }
        }
      }
      final state = container.read(subsetsProvider);
      expect(state.entries, puzzle.solution);
      expect(
        state.isSolved,
        isTrue,
        reason: 'the ordinary input path must be able to finish',
      );
    });
  });
}
