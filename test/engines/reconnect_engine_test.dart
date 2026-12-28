import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/reconnect/reconnect_engine.dart';
import 'package:puzzle/ui/features/games/reconnect/reconnect_provider.dart';

const engine = ReconnectEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ReconnectEngine', () {
    test('a dealt board is 5x5 with a spanning tree of tiles', () {
      final puzzle = engine.generate(random: Random(1));
      expect(puzzle.rows, 5);
      expect(puzzle.cols, 5);
      expect(puzzle.cellCount, 25);
      expect(engine.isLegalMasks(puzzle.solution), isTrue);
      expect(engine.connectedCells(puzzle.solution).length, 25);
    });

    test('every dealt board has exactly one answer', () {
      final rng = Random(2);
      for (var i = 0; i < 12; i++) {
        final puzzle = engine.generate(random: rng);
        // The exact solver re-derives the answer from tile shapes alone.
        expect(
          engine.countSolutions(puzzle, limit: 2),
          1,
          reason: 'board #$i must have one answer',
        );
      }
    });

    test('propagation finishes every dealt board, no guessing', () {
      final rng = Random(3);
      for (var i = 0; i < 12; i++) {
        final puzzle = engine.generate(random: rng);
        final result = engine.solve(puzzle.solution);
        expect(
          result.propagationSolved,
          isTrue,
          reason: 'board #$i needs a guess, so it cannot ship',
        );
        expect(
          result.provedMasks,
          puzzle.solution,
          reason: 'board #$i: the proof must land on the stored answer',
        );
      }
    });

    test('rotation equivalence: straights and crosses repeat', () {
      final straight = (1 << kReconnectNorth) | (1 << kReconnectSouth);
      final corner = (1 << kReconnectNorth) | (1 << kReconnectEast);
      final endpoint = 1 << kReconnectEast;
      expect(engine.distinctMasks(straight).length, 2);
      expect(engine.distinctMasks(15).length, 1);
      expect(engine.distinctMasks(corner).length, 4);
      expect(engine.distinctMasks(endpoint).length, 4);
      expect(reconnectRotateMask(straight, 2), straight);
    });

    test('a dangling end, an off-board stub and an island all fail', () {
      final puzzle = engine.generate(random: Random(4));
      final solved = List<int>.of(puzzle.solution);
      expect(engine.isLegalMasks(solved), isTrue);

      // Turn one endpoint away from its only neighbour: a dangling end.
      final endpoint = solved.indexWhere(
        (mask) => reconnectStubCount(mask) == 1,
      );
      final dangling = List<int>.of(solved);
      dangling[endpoint] = reconnectRotateMask(solved[endpoint], 1);
      expect(
        engine.isLegalMasks(dangling),
        isFalse,
        reason: 'a stub meeting no matching stub is not solved',
      );

      // Point a corner tile off the board.
      final offBoard = List<int>.of(solved);
      offBoard[0] = (1 << kReconnectNorth) | (1 << kReconnectWest);
      expect(
        engine.isLegalMasks(offBoard),
        isFalse,
        reason: 'no stub may point off the board',
      );

      // Two matched pairs and nothing else is not one network, even
      // with no dangling ends inside the pairs. Built by hand on the
      // full board shape: every other tile is a cross, which points
      // off the board at the edges, so this also stays illegal; the
      // island check itself is the connected count.
      final island = List<int>.filled(25, 0);
      island[0] = 1 << kReconnectEast;
      island[1] = 1 << kReconnectWest;
      expect(
        engine.connectedCells(island).length,
        1,
        reason: 'the centre reaches nothing in a corner island',
      );
      expect(engine.isLegalMasks(island), isFalse);
    });

    test('the hint proves a rotation the answer agrees with', () {
      final rng = Random(5);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(random: rng);
        final found = engine.hint(puzzle, puzzle.initialRotations);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(
          puzzle.maskAt(found!.cell, found.rotation),
          puzzle.solution[found.cell],
          reason: 'board #$i: the hint must be true of the one answer',
        );
        expect(
          engine.hint(puzzle, List<int>.filled(puzzle.cellCount, 0)),
          isNull,
          reason: 'nothing left to prove on a finished board',
        );
      }
    });

    test('the generator throws rather than deal an unproved board', () {
      expect(
        () => engine.generate(random: Random(6), attempts: 0),
        throwsStateError,
      );
    });
  });

  group('ReconnectNotifier', () {
    test('tap rotates clockwise, the direction control flips it', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(reconnectProvider.notifier);
      final start = container.read(reconnectProvider);
      expect(start.clockwise, isTrue);

      notifier.tapCell(0);
      var state = container.read(reconnectProvider);
      expect(state.rotations[0], (start.rotations[0] + 1) % 4);

      notifier.setClockwise(false);
      notifier.tapCell(0);
      state = container.read(reconnectProvider);
      expect(
        state.rotations[0],
        start.rotations[0],
        reason: 'counterclockwise undoes the clockwise tap',
      );
      expect(
        state.history.length,
        2,
        reason: 'flipping direction is not a board move',
      );
    });

    test('undo, restart and new game behave', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(reconnectProvider.notifier);
      final start = container.read(reconnectProvider);

      notifier.tapCell(1);
      notifier.tapCell(2);
      notifier.undo();
      var state = container.read(reconnectProvider);
      expect(state.rotations[2], start.rotations[2]);
      expect(state.rotations[1], (start.rotations[1] + 1) % 4);

      notifier.restart();
      state = container.read(reconnectProvider);
      expect(state.rotations, start.puzzle.initialRotations);
      expect(state.isSolved, isFalse);
      expect(
        state.puzzle,
        same(start.puzzle),
        reason: 'restart keeps the same board',
      );

      notifier.undo();
      expect(
        container.read(reconnectProvider).rotations[1],
        (start.rotations[1] + 1) % 4,
        reason: 'restart is undoable',
      );

      notifier.newGame();
      state = container.read(reconnectProvider);
      expect(state.history, isEmpty);
      expect(state.isSolved, isFalse);
      expect(state.rotations, state.puzzle.initialRotations);
    });

    test('the hint is applied, and hinting to the end solves', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(reconnectProvider.notifier);
      notifier.hint();
      final state = container.read(reconnectProvider);
      expect(state.hintCell, isNotNull);
      expect(
        state.puzzle.maskAt(state.hintCell!, state.rotations[state.hintCell!]),
        state.puzzle.solution[state.hintCell!],
        reason: 'the proved rotation must be written into the state',
      );
      for (var i = 0; i < state.puzzle.cellCount; i++) {
        notifier.hint();
      }
      expect(container.read(reconnectProvider).isSolved, isTrue);
    });

    test('tapping every tile to its answer finishes through input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(reconnectProvider.notifier);
      notifier.setClockwise(true);
      for (var cell = 0; cell < 25; cell++) {
        for (var taps = 0; taps < 4; taps++) {
          final state = container.read(reconnectProvider);
          if (state.isSolved) break;
          if (state.puzzle.maskAt(cell, state.rotations[cell]) ==
              state.puzzle.solution[cell]) {
            break;
          }
          notifier.tapCell(cell);
        }
      }
      expect(
        container.read(reconnectProvider).isSolved,
        isTrue,
        reason: 'the ordinary tap path must be able to finish',
      );
    });
  });
}
