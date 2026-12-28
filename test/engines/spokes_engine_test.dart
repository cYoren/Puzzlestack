import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/spokes/spokes_engine.dart';
import 'package:puzzle/ui/features/games/spokes/spokes_provider.dart';

const engine = SpokesEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SpokesEngine', () {
    test('the lattice is 5x5 hubs with 72 neighbouring pairs', () {
      expect(SpokesEngine.rows, 5);
      expect(SpokesEngine.cols, 5);
      expect(SpokesEngine.hubCount, 25);
      // 20 horizontal, 20 vertical, 32 diagonal.
      expect(SpokesEngine.edges.length, 72);
      final puzzle = engine.generate(random: Random(1));
      expect(puzzle.degrees.length, 25);
      for (final degree in puzzle.degrees) {
        expect(
          degree,
          inInclusiveRange(1, 6),
          reason: 'a hub numbered 0, 7 or 8 is noise, not a decision',
        );
      }
      expect(
        puzzle.sockets.containsAll(puzzle.solution),
        isTrue,
        reason: 'every answer spoke sits on a socket dot',
      );
    });

    test('every dealt board has exactly one answer', () {
      final rng = Random(2);
      for (var i = 0; i < 12; i++) {
        final puzzle = engine.generate(random: rng);
        // The exact solver re-derives the answer from numbers and sockets.
        expect(
          engine.countSolutions(puzzle, limit: 2),
          1,
          reason: 'board #$i must have one answer',
        );
      }
    });

    test('the answer obeys the rule the player is told', () {
      final rng = Random(3);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        expect(
          engine.isSolved(puzzle, puzzle.solution),
          isTrue,
          reason: 'board #$i',
        );
        expect(
          engine.isConnected(puzzle.solution),
          isTrue,
          reason: 'board #$i is one network',
        );
        expect(
          engine.degreesOf(puzzle.solution),
          puzzle.degrees,
          reason: 'board #$i numbers are the answer degrees',
        );
        for (final edge in puzzle.solution) {
          final partner = SpokesEngine.crossPartner[edge];
          expect(
            partner == null || !puzzle.solution.contains(partner),
            isTrue,
            reason: 'board #$i diagonals never cross',
          );
        }
      }
    });

    test('a missing spoke, an extra spoke and an empty board all fail', () {
      final puzzle = engine.generate(random: Random(4));
      expect(engine.isSolved(puzzle, const {}), isFalse);
      final missing = {...puzzle.solution}..remove(puzzle.solution.first);
      expect(
        engine.isSolved(puzzle, missing),
        isFalse,
        reason: 'two hubs are short of their number',
      );
      final decoys = puzzle.sockets.difference(puzzle.solution);
      if (decoys.isNotEmpty) {
        expect(
          engine.isSolved(puzzle, {...puzzle.solution, decoys.first}),
          isFalse,
          reason: 'a decoy spoke puts two hubs over their number',
        );
      }
    });

    test('toggle refuses pairs with no socket and crossing diagonals', () {
      final puzzle = engine.generate(random: Random(5));
      final noSocket = [
        for (var i = 0; i < SpokesEngine.edges.length; i++)
          if (!puzzle.sockets.contains(i)) i,
      ];
      expect(noSocket, isNotEmpty);
      expect(
        engine.toggle(puzzle, const {}, noSocket.first),
        isNull,
        reason: 'no socket dot, no spoke',
      );
      final diagonal = puzzle.solution.firstWhere(
        (edge) => SpokesEngine.edges[edge].isDiagonal,
        orElse: () => -1,
      );
      if (diagonal >= 0) {
        final partner = SpokesEngine.crossPartner[diagonal]!;
        final withPartner = engine.toggle(puzzle, const {}, partner);
        if (withPartner != null) {
          expect(
            engine.toggle(puzzle, withPartner, diagonal),
            isNull,
            reason: 'diagonals never cross',
          );
          // Lifting the blocker frees the diagonal again.
          final lifted = engine.toggle(puzzle, withPartner, partner)!;
          expect(engine.toggle(puzzle, lifted, diagonal), isNotNull);
        }
      }
      // Toggling a placed spoke lifts it.
      final placed = engine.toggle(puzzle, const {}, puzzle.solution.first)!;
      expect(engine.toggle(puzzle, placed, puzzle.solution.first), isEmpty);
    });

    test('the hint adds a correct spoke, and unblocks a crossed one', () {
      final rng = Random(6);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(random: rng);
        final found = engine.hint(puzzle, const {});
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(found!.add, isTrue);
        expect(
          puzzle.solution.contains(found.edge),
          isTrue,
          reason: 'board #$i: the hinted spoke is in the one answer',
        );
        expect(
          engine.hint(puzzle, puzzle.solution),
          isNull,
          reason: 'nothing left to prove on a finished board',
        );
      }
      // Every answer spoke down except one diagonal, blocked by its
      // crossing partner: the hint takes the blocker back.
      final puzzle = engine.generate(random: Random(7));
      final diagonal = puzzle.solution.firstWhere(
        (edge) => SpokesEngine.edges[edge].isDiagonal,
        orElse: () => -1,
      );
      if (diagonal >= 0) {
        final partner = SpokesEngine.crossPartner[diagonal]!;
        final blocked = {...puzzle.solution}
          ..remove(diagonal)
          ..add(partner);
        final found = engine.hint(puzzle, blocked);
        expect(found, isNotNull);
        expect(found!.add, isFalse);
        expect(
          found.edge,
          partner,
          reason: 'the crossing spoke comes back first',
        );
      }
    });

    test('the fallback boards are proved boards, not a shrug', () {
      // Attempt cap exhausted: the engine deals an embedded fallback.
      final rng = Random(8);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng, attempts: 0);
        expect(
          engine.countSolutions(puzzle, limit: 2),
          1,
          reason: 'fallback #$i must have one answer',
        );
        expect(engine.isSolved(puzzle, puzzle.solution), isTrue);
      }
    });
  });

  group('SpokesNotifier', () {
    test('dragging hub to hub lays and lifts a spoke', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(spokesProvider.notifier);
      final start = container.read(spokesProvider);
      final edge = start.puzzle.solution.first;
      final pair = SpokesEngine.edges[edge];

      notifier.drag(pair.a, pair.b);
      expect(container.read(spokesProvider).spokes, contains(edge));
      notifier.drag(pair.b, pair.a);
      expect(
        container.read(spokesProvider).spokes,
        isEmpty,
        reason: 'dragging the same pair again lifts the spoke',
      );
    });

    test('tap-tap does the same move without a drag', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(spokesProvider.notifier);
      final start = container.read(spokesProvider);
      final edge = start.puzzle.solution.first;
      final pair = SpokesEngine.edges[edge];

      notifier.tapHub(pair.a);
      expect(container.read(spokesProvider).selectedHub, pair.a);
      notifier.tapHub(pair.b);
      final state = container.read(spokesProvider);
      expect(state.spokes, contains(edge));
      expect(state.selectedHub, isNull);
    });

    test('the whole board finishes through the drag path', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(spokesProvider.notifier);
      final puzzle = container.read(spokesProvider).puzzle;
      for (final edge in puzzle.solution) {
        final pair = SpokesEngine.edges[edge];
        notifier.drag(pair.a, pair.b);
      }
      final state = container.read(spokesProvider);
      expect(
        state.isSolved,
        isTrue,
        reason: 'every answer spoke dragged in solves the board',
      );
      expect(state.satisfiedHubs, puzzle.hubCount);
    });

    test('undo walks back one spoke at a time, restart clears', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(spokesProvider.notifier);
      notifier.solve();
      final solved = container.read(spokesProvider);
      expect(solved.isSolved, isTrue);
      notifier.restart();
      final cleared = container.read(spokesProvider);
      expect(cleared.spokes, isEmpty);
      expect(cleared.isSolved, isFalse);
      expect(
        cleared.puzzle,
        same(solved.puzzle),
        reason: 'restart keeps the same board',
      );
      notifier.undo();
      expect(
        container.read(spokesProvider).isSolved,
        isTrue,
        reason: 'restart itself is undoable',
      );
    });

    test('the hint is applied, and hinting to the end finishes', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(spokesProvider.notifier);
      notifier.hint();
      final state = container.read(spokesProvider);
      expect(state.hintEdge, isNotNull);
      expect(
        state.spokes,
        contains(state.hintEdge),
        reason: 'the correct spoke is written into the state',
      );
      for (var i = 0; i < state.puzzle.solution.length; i++) {
        notifier.hint();
      }
      expect(container.read(spokesProvider).isSolved, isTrue);
    });
  });
}
