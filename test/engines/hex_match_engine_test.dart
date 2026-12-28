import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/hex_match/hex_match_engine.dart';
import 'package:puzzle/ui/features/games/hex_match/hex_match_provider.dart';

const engine = HexMatchEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HexMatchEngine', () {
    test('the board is seven tiles with twelve touching pairs', () {
      expect(kHexMatchRadius, 1);
      expect(kHexMatchTileCount, 7);
      expect(kHexMatchPaletteSize, 6);
      expect(kHexMatchEdges.length, 12);
      // The edge list is re-derived from the axial geometry so the
      // hand-written list cannot drift from the board it describes.
      final derived = <(int, int, int, int)>[];
      for (var tile = 0; tile < kHexMatchTileCount; tile++) {
        for (var dir = 0; dir < kHexMatchSideCount; dir++) {
          final neighbour = hexMatchNeighbour(tile, dir);
          if (neighbour > tile) {
            derived.add((tile, dir, neighbour, hexMatchOpposite(dir)));
          }
        }
      }
      expect(derived.length, kHexMatchEdges.length);
      expect(derived.toSet().containsAll(kHexMatchEdges), isTrue);
      // The centre touches all six ring tiles, each ring tile touches
      // the centre and its two ring neighbours, and the remaining
      // three sides of a ring tile are free boundary.
      for (var dir = 0; dir < kHexMatchSideCount; dir++) {
        expect(hexMatchNeighbour(0, dir), dir + 1);
      }
      final puzzle = engine.generate(random: Random(1));
      expect(puzzle.tileCount, 7);
      expect(engine.isLegalTiles(puzzle.solution), isTrue);
      expect(engine.matchedCount(puzzle.solution), 12);
      for (final tile in puzzle.solution) {
        expect(tile.length, 6);
        for (final value in tile) {
          expect(value, inInclusiveRange(0, 5));
        }
      }
    });

    test('every dealt board has exactly one answer', () {
      final rng = Random(2);
      for (var i = 0; i < 12; i++) {
        final puzzle = engine.generate(random: rng);
        // The exact solver re-derives the answer from the tiles alone.
        expect(
          engine.countSolutions(puzzle, limit: 2),
          1,
          reason: 'board #$i must have one answer',
        );
        expect(
          engine.solve(puzzle.solution).solutions.single,
          puzzle.solution,
          reason: 'board #$i: the one answer is the stored one',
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
          result.provedTiles,
          puzzle.solution,
          reason: 'board #$i: the proof must land on the stored answer',
        );
      }
    });

    test('rotation equivalence: repeating patterns repeat', () {
      final alternating = [0, 1, 0, 1, 0, 1];
      final periodThree = [0, 1, 2, 0, 1, 2];
      final plain = [0, 1, 2, 3, 4, 5];
      expect(engine.distinctTiles(alternating).length, 2);
      expect(engine.distinctTiles(periodThree).length, 3);
      expect(engine.distinctTiles([4, 4, 4, 4, 4, 4]).length, 1);
      expect(engine.distinctTiles(plain).length, 6);
      // One clockwise turn brings the northeast side to face east.
      expect(hexMatchRotateTile(plain, 1), [1, 2, 3, 4, 5, 0]);
      expect(hexMatchRotateTile(plain, 6), plain);
      expect(hexMatchRotateTile(plain, -1), [5, 0, 1, 2, 3, 4]);
    });

    test('a mismatched seam fails and a boundary side is free', () {
      final puzzle = engine.generate(random: Random(4));
      final solved = [for (final tile in puzzle.solution) List<int>.of(tile)];
      expect(engine.isLegalTiles(solved), isTrue);
      expect(engine.mismatchedEdges(solved), isEmpty);

      // Change one side of the centre tile: that seam now mismatches,
      // and the mismatch list names exactly that edge.
      final broken = [for (final tile in puzzle.solution) List<int>.of(tile)];
      broken[0][0] = (broken[0][0] + 1) % kHexMatchPaletteSize;
      expect(engine.isLegalTiles(broken), isFalse);
      expect(engine.mismatchedEdges(broken), [
        0,
      ], reason: 'edge 0 is the centre to east seam');
      expect(engine.matchedCount(broken), 11);

      // Change a boundary side of a ring tile: nothing touches it, so
      // the board still obeys the rule the player is told.
      final boundary = [for (final tile in puzzle.solution) List<int>.of(tile)];
      final freeDir = [
        for (var dir = 0; dir < kHexMatchSideCount; dir++)
          if (hexMatchNeighbour(1, dir) < 0) dir,
      ].first;
      boundary[1][freeDir] = (boundary[1][freeDir] + 1) % kHexMatchPaletteSize;
      expect(
        engine.isLegalTiles(boundary),
        isTrue,
        reason: 'outside sides touch nothing and are not judged',
      );
    });

    test('the hint proves a rotation the answer agrees with', () {
      final rng = Random(5);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(random: rng);
        final found = engine.hint(puzzle, puzzle.initialRotations);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(
          puzzle.sidesAt(found!.tile, found.rotation),
          puzzle.solution[found.tile],
          reason: 'board #$i: the hint must be true of the one answer',
        );
        expect(
          engine.hint(puzzle, List<int>.filled(puzzle.tileCount, 0)),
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

  group('HexMatchNotifier', () {
    test('tap rotates clockwise, the direction control flips it', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(hexMatchProvider.notifier);
      final start = container.read(hexMatchProvider);
      expect(start.clockwise, isTrue);

      notifier.tapTile(0);
      var state = container.read(hexMatchProvider);
      expect(state.rotations[0], (start.rotations[0] + 1) % 6);

      notifier.setClockwise(false);
      notifier.tapTile(0);
      state = container.read(hexMatchProvider);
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
      final notifier = container.read(hexMatchProvider.notifier);
      final start = container.read(hexMatchProvider);

      notifier.tapTile(1);
      notifier.tapTile(2);
      notifier.undo();
      var state = container.read(hexMatchProvider);
      expect(state.rotations[2], start.rotations[2]);
      expect(state.rotations[1], (start.rotations[1] + 1) % 6);

      notifier.restart();
      state = container.read(hexMatchProvider);
      expect(state.rotations, start.puzzle.initialRotations);
      expect(state.isSolved, isFalse);
      expect(
        state.puzzle,
        same(start.puzzle),
        reason: 'restart keeps the same board',
      );

      notifier.undo();
      expect(
        container.read(hexMatchProvider).rotations[1],
        (start.rotations[1] + 1) % 6,
        reason: 'restart is undoable',
      );

      notifier.newGame();
      state = container.read(hexMatchProvider);
      expect(state.history, isEmpty);
      expect(state.isSolved, isFalse);
      expect(state.rotations, state.puzzle.initialRotations);
    });

    test('the hint is applied, and hinting to the end solves', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(hexMatchProvider.notifier);
      notifier.hint();
      final state = container.read(hexMatchProvider);
      expect(state.hintTile, isNotNull);
      expect(
        state.puzzle.sidesAt(state.hintTile!, state.rotations[state.hintTile!]),
        state.puzzle.solution[state.hintTile!],
        reason: 'the proved rotation must be written into the state',
      );
      for (var i = 0; i < state.puzzle.tileCount; i++) {
        notifier.hint();
      }
      expect(container.read(hexMatchProvider).isSolved, isTrue);
    });

    test('tapping every tile to its answer finishes through input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(hexMatchProvider.notifier);
      notifier.setClockwise(true);
      for (var tile = 0; tile < kHexMatchTileCount; tile++) {
        for (var taps = 0; taps < kHexMatchSideCount; taps++) {
          final state = container.read(hexMatchProvider);
          if (state.isSolved) break;
          final shown = state.puzzle.sidesAt(tile, state.rotations[tile]);
          if (shown.join(',') == state.puzzle.solution[tile].join(',')) {
            break;
          }
          notifier.tapTile(tile);
        }
      }
      expect(
        container.read(hexMatchProvider).isSolved,
        isTrue,
        reason: 'the ordinary tap path must be able to finish',
      );
    });
  });
}
