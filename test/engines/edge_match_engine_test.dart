import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/edge_match/edge_match_engine.dart';
import 'package:puzzle/ui/features/games/edge_match/edge_match_provider.dart';

const engine = EdgeMatchEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('EdgeMatchEngine', () {
    test('a dealt board is 3x3 with nine tiles, palette six', () {
      final puzzle = engine.generate(random: Random(1));
      expect(puzzle.size, 3);
      expect(puzzle.palette, 6);
      expect(puzzle.tiles.length, 9);
      expect(puzzle.solution.length, 9);
      for (final tile in puzzle.tiles) {
        for (final edge in tile.edges) {
          expect(edge, inInclusiveRange(1, 6));
        }
      }
    });

    test('every dealt board has exactly one answer', () {
      final rng = Random(2);
      for (var i = 0; i < 12; i++) {
        final puzzle = engine.generate(random: rng);
        // The exact solver re-derives the answer from the tile set
        // alone, with no stored solution to lean on.
        expect(
          engine.countSolutions(puzzle.tiles, limit: 2),
          1,
          reason: 'board #$i must have one answer',
        );
      }
    });

    test('the solution matches every touching edge', () {
      final rng = Random(3);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        expect(
          puzzle.solution.toSet().length,
          9,
          reason: 'board #$i uses each tile once',
        );
        expect(
          engine.isSolved(puzzle, puzzle.solution),
          isTrue,
          reason: 'board #$i',
        );
      }
    });

    test('a mismatched placement is forbidden, a matching one allowed', () {
      // Place the answer tile for cell 0, then read cell 1 against
      // it: the tile that belongs there may enter, a tile whose left
      // edge disagrees may not.
      final rng = Random(4);
      var checked = 0;
      for (var i = 0; i < 20 && checked < 5; i++) {
        final puzzle = engine.generate(random: rng);
        final placements = List<int?>.filled(puzzle.cellCount, null);
        placements[0] = puzzle.solution[0];
        expect(
          engine.canPlace(puzzle, placements, puzzle.solution[1], 1),
          isTrue,
          reason: 'board #$i: the answer tile fits beside its neighbour',
        );
        final wanted = puzzle.tiles[puzzle.solution[0]].right;
        for (var tile = 0; tile < puzzle.tiles.length; tile++) {
          if (tile == puzzle.solution[0]) continue;
          if (puzzle.tiles[tile].left == wanted) continue;
          expect(
            engine.canPlace(puzzle, placements, tile, 1),
            isFalse,
            reason: 'board #$i tile $tile left edge disagrees',
          );
          expect(
            engine.legalCells(puzzle, placements, tile),
            isNot(contains(1)),
            reason: 'board #$i: a forbidden cell is never offered',
          );
          checked++;
          break;
        }
      }
      expect(
        checked,
        greaterThan(0),
        reason: 'the test must actually meet a mismatch',
      );
    });

    test('an occupied cell and a placed tile both refuse placement', () {
      final puzzle = engine.generate(random: Random(5));
      final placements = List<int?>.filled(puzzle.cellCount, null);
      placements[4] = puzzle.solution[4];
      expect(
        engine.canPlace(puzzle, placements, puzzle.solution[0], 4),
        isFalse,
        reason: 'cell 4 is occupied',
      );
      expect(
        engine.canPlace(puzzle, placements, puzzle.solution[4], 0),
        isFalse,
        reason: 'that tile is already on the board, not in the tray',
      );
      expect(
        engine.canPlace(puzzle, placements, puzzle.solution[0], -1),
        isFalse,
      );
      expect(
        engine.canPlace(
          puzzle,
          placements,
          puzzle.solution[0],
          puzzle.cellCount,
        ),
        isFalse,
      );
    });

    test('an empty cell, a repeated tile and a mismatch all fail', () {
      final puzzle = engine.generate(random: Random(6));
      final empty = <int?>[...puzzle.solution];
      empty[0] = null;
      expect(
        engine.isSolved(puzzle, empty),
        isFalse,
        reason: 'a cell with no tile is not solved',
      );
      final repeated = <int?>[...puzzle.solution];
      repeated[0] = repeated[1];
      expect(
        engine.isSolved(puzzle, repeated),
        isFalse,
        reason: 'one tile cannot sit in two cells',
      );
      // Swap two answer tiles: uniqueness means the result cannot
      // also satisfy every edge, whichever pair is swapped.
      final swapped = [...puzzle.solution];
      final first = swapped[0];
      swapped[0] = swapped[8];
      swapped[8] = first;
      expect(
        engine.isSolved(puzzle, swapped),
        isFalse,
        reason: 'a second full placement would break uniqueness',
      );
    });

    test('the hint proves a placement the answer agrees with', () {
      final rng = Random(7);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(random: rng);
        final empty = List<int?>.filled(puzzle.cellCount, null);
        final found = engine.hint(puzzle, empty);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(
          found!.tile,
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

    test('the generator throws rather than deal an unproved board', () {
      expect(
        () => engine.generate(random: Random(8), attempts: 0),
        throwsStateError,
      );
    });
  });

  group('EdgeMatchNotifier', () {
    test('tap a tray tile, tap a legal cell, the tile lands', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(edgeMatchProvider.notifier);
      final start = container.read(edgeMatchProvider);
      final tile = start.puzzle.solution[0];

      notifier.tapTrayTile(tile);
      expect(container.read(edgeMatchProvider).selectedTile, tile);
      notifier.tapTrayTile(tile);
      expect(
        container.read(edgeMatchProvider).selectedTile,
        isNull,
        reason: 'tapping the picked-up tile puts it down',
      );

      notifier.tapTrayTile(tile);
      notifier.tapBoardCell(0);
      final state = container.read(edgeMatchProvider);
      expect(state.placements[0], tile);
      expect(state.placedTiles, 1);
      expect(state.selectedTile, isNull);
    });

    test('a mismatched tap is forbidden and keeps the tile picked up', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(edgeMatchProvider.notifier);
      // Restart with fresh boards until one offers a mismatch beside
      // the first answer tile. Palette six makes this near certain.
      var state = container.read(edgeMatchProvider);
      int? mismatched;
      for (var tries = 0; tries < 20 && mismatched == null; tries++) {
        notifier.newGame();
        state = container.read(edgeMatchProvider);
        final wanted = state.puzzle.tiles[state.puzzle.solution[0]].right;
        for (var tile = 0; tile < state.puzzle.tiles.length; tile++) {
          if (tile == state.puzzle.solution[0]) continue;
          if (state.puzzle.tiles[tile].left != wanted) {
            mismatched = tile;
            break;
          }
        }
      }
      expect(mismatched, isNotNull);

      expect(notifier.placeTile(state.puzzle.solution[0], 0), isTrue);
      notifier.tapTrayTile(mismatched!);
      notifier.tapBoardCell(1);
      state = container.read(edgeMatchProvider);
      expect(
        state.placements[1],
        isNull,
        reason: 'the mismatched tile must not land',
      );
      expect(state.placedTiles, 1);
      expect(
        state.selectedTile,
        mismatched,
        reason: 'a forbidden tap does not drop the tile',
      );
      expect(
        notifier.placeTile(mismatched, 1),
        isFalse,
        reason: 'the drag path is forbidden the same way',
      );
    });

    test('tapping a placed tile returns it to the tray', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(edgeMatchProvider.notifier);
      final start = container.read(edgeMatchProvider);
      expect(notifier.placeTile(start.puzzle.solution[4], 4), isTrue);
      expect(container.read(edgeMatchProvider).placedTiles, 1);

      notifier.tapBoardCell(4);
      final state = container.read(edgeMatchProvider);
      expect(state.placements[4], isNull);
      expect(state.placedTiles, 0);
      expect(
        state.puzzle.cellOf(state.placements, start.puzzle.solution[4]),
        isNull,
        reason: 'the tile is back in its tray slot',
      );
    });

    test('undo walks back one move at a time, restart clears the board', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(edgeMatchProvider.notifier);
      final start = container.read(edgeMatchProvider);
      expect(notifier.placeTile(start.puzzle.solution[0], 0), isTrue);
      expect(notifier.placeTile(start.puzzle.solution[1], 1), isTrue);
      expect(container.read(edgeMatchProvider).placedTiles, 2);

      notifier.undo();
      var state = container.read(edgeMatchProvider);
      expect(state.placements[1], isNull);
      expect(state.placements[0], isNotNull);
      notifier.undo();
      expect(container.read(edgeMatchProvider).placedTiles, 0);
      notifier.undo();
      expect(
        container.read(edgeMatchProvider).placedTiles,
        0,
        reason: 'undo with no history is a no-op',
      );

      expect(notifier.placeTile(start.puzzle.solution[0], 0), isTrue);
      notifier.restart();
      state = container.read(edgeMatchProvider);
      expect(state.placedTiles, 0);
      expect(state.isSolved, isFalse);
      expect(
        state.puzzle,
        same(start.puzzle),
        reason: 'restart keeps the same board',
      );
    });

    test('the hint is applied, not merely outlined, and finishes', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(edgeMatchProvider.notifier);
      notifier.hint();
      var state = container.read(edgeMatchProvider);
      expect(state.hintCell, isNotNull);
      expect(
        state.placements[state.hintCell!],
        state.puzzle.solution[state.hintCell!],
        reason: 'the proved placement must be written into the state',
      );
      // Hinting to the end finishes the board through the ordinary
      // path, evicting wrong tiles back to the tray as it goes.
      for (var i = 0; i < state.puzzle.cellCount; i++) {
        notifier.hint();
      }
      state = container.read(edgeMatchProvider);
      expect(state.isSolved, isTrue);
      expect(state.placedTiles, state.totalTiles);
    });

    test('solve drops the answer and locks the board', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(edgeMatchProvider.notifier);
      notifier.solve();
      final state = container.read(edgeMatchProvider);
      expect(state.isSolved, isTrue);
      notifier.tapBoardCell(0);
      expect(
        container.read(edgeMatchProvider).placedTiles,
        9,
        reason: 'a solved board does not take moves',
      );
    });
  });
}
