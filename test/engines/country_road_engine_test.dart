import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/country_road/country_road_engine.dart';
import 'package:puzzle/ui/features/games/country_road/country_road_provider.dart';

const engine = CountryRoadEngine();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CountryRoadEngine', () {
    test('a dealt board is 5x5, unique, and minimised', () {
      final rng = Random(1);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(random: rng);
        expect(puzzle.rows, 5);
        expect(puzzle.cols, 5);
        expect(puzzle.isLegal(puzzle.solution), isTrue);
        expect(
          engine.countSolutions(puzzle, limit: 2),
          1,
          reason: 'board #$i must have one answer',
        );
      }
    });

    test('past the attempt cap a proved fallback is dealt', () {
      final puzzle = engine.generate(random: Random(2), attempts: 0);
      expect(puzzle.isLegal(puzzle.solution), isTrue);
      expect(engine.countSolutions(puzzle, limit: 2), 1);
    });

    test('a broken loop, a wrong number and a split segment all fail', () {
      final puzzle = engine.fallbackBoard(0);
      expect(puzzle.isLegal(puzzle.solution), isTrue);

      // Erase one loop cell: its neighbours keep dangling stubs.
      final broken = List<int>.of(puzzle.solution);
      final loopCell = broken.indexWhere((mask) => mask != 0);
      broken[loopCell] = 0;
      expect(
        puzzle.isLegal(broken),
        isFalse,
        reason: 'a loop cell removed breaks the loop',
      );

      // A third link on one cell is a branch, not a loop.
      final branched = List<int>.of(puzzle.solution);
      branched[loopCell] = 15;
      expect(puzzle.isLegal(branched), isFalse);

      // The same loop under a wrong number is not an answer.
      final wrongClue = Map<int, int>.of(puzzle.clues);
      final region = wrongClue.keys.first;
      wrongClue[region] = wrongClue[region]! + 1;
      final probe = CountryRoadPuzzle(
        regions: puzzle.regions,
        clues: wrongClue,
        solution: puzzle.solution,
      );
      expect(
        probe.isLegal(puzzle.solution),
        isFalse,
        reason: 'the number counts the loop cells in its region',
      );

      // Hand board: each row is a region and the loop is the
      // perimeter. Middle regions hold two separate loop cells, so
      // the loop enters them twice: not one visit.
      final regions = [for (var cell = 0; cell < 25; cell++) cell ~/ 5];
      final perimeter = List<int>.filled(25, 0);
      for (var i = 0; i < 5; i++) {
        perimeter[i] =
            (i == 0 ? 1 << kCountryRoadSouth : 1 << kCountryRoadWest) |
            (i == 4 ? 1 << kCountryRoadSouth : 1 << kCountryRoadEast);
        perimeter[20 + i] =
            (i == 0 ? 1 << kCountryRoadNorth : 1 << kCountryRoadWest) |
            (i == 4 ? 1 << kCountryRoadNorth : 1 << kCountryRoadEast);
      }
      for (var row = 1; row < 4; row++) {
        perimeter[row * 5] =
            (1 << kCountryRoadNorth) | (1 << kCountryRoadSouth);
        perimeter[row * 5 + 4] =
            (1 << kCountryRoadNorth) | (1 << kCountryRoadSouth);
      }
      final hand = CountryRoadPuzzle(
        regions: regions,
        clues: const {},
        solution: perimeter,
      );
      expect(
        hand.isLegal(perimeter),
        isFalse,
        reason: 'a region visited twice is not Country Road',
      );
    });

    test('drag lays and lifts a segment, tap marks unused and erases', () {
      final puzzle = engine.fallbackBoard(1);
      final empty = List<int>.filled(puzzle.cellCount, kCountryRoadUntouched);
      // Find a solution segment and lay it by drag.
      var from = -1;
      var to = -1;
      for (var cell = 0; cell < puzzle.cellCount && from < 0; cell++) {
        if (puzzle.solution[cell] & (1 << kCountryRoadEast) != 0 &&
            puzzle.colOf(cell) < 4) {
          from = cell;
          to = cell + 1;
        }
      }
      expect(from, greaterThanOrEqualTo(0));
      final laid = engine.applyDraw(puzzle, empty, from, to);
      expect(laid, isNotNull);
      expect(laid![from] & (1 << kCountryRoadEast), isNot(0));
      expect(laid[to] & (1 << kCountryRoadWest), isNot(0));
      final lifted = engine.applyDraw(puzzle, laid, from, to);
      expect(lifted![from], kCountryRoadUntouched);
      expect(lifted[to], kCountryRoadUntouched);

      expect(
        engine.applyDraw(puzzle, empty, 0, 12),
        isNull,
        reason: 'a drag must land on a neighbour',
      );

      final marked = engine.applyTap(puzzle, empty, 0);
      expect(marked![0], kCountryRoadUnused);
      expect(engine.applyTap(puzzle, marked, 0)![0], kCountryRoadUntouched);
      final erased = engine.applyTap(puzzle, laid, from);
      expect(erased![from], kCountryRoadUntouched);
      expect(
        erased[to],
        kCountryRoadUntouched,
        reason: 'erasing clears the reciprocal link',
      );
    });

    test('the hint segment is proved by the unique answer', () {
      final rng = Random(3);
      for (var i = 0; i < 4; i++) {
        final puzzle = engine.generate(random: rng);
        final empty = List<int>.filled(puzzle.cellCount, kCountryRoadUntouched);
        final found = engine.hint(puzzle, empty);
        expect(found, isNotNull, reason: 'a fair board always has a step');
        expect(found!.lay, isTrue);
        final dir = found.to == found.from + 1
            ? kCountryRoadEast
            : kCountryRoadSouth;
        expect(
          puzzle.solution[found.from] & (1 << dir),
          isNot(0),
          reason: 'board #$i: the hint must be true of the one answer',
        );
        expect(
          engine.hint(puzzle, engine.solvedPieces(puzzle)),
          isNull,
          reason: 'nothing left to prove on a finished board',
        );
      }
    });
  });

  group('CountryRoadNotifier', () {
    test('undo, restart and new game behave', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(countryRoadProvider.notifier);
      final start = container.read(countryRoadProvider);

      notifier.tap(0);
      notifier.tap(1);
      expect(container.read(countryRoadProvider).pieces[0], kCountryRoadUnused);
      notifier.undo();
      var state = container.read(countryRoadProvider);
      expect(state.pieces[1], kCountryRoadUntouched);
      expect(state.pieces[0], kCountryRoadUnused);

      notifier.restart();
      state = container.read(countryRoadProvider);
      expect(state.pieces, everyElement(kCountryRoadUntouched));
      expect(state.history, isEmpty);
      expect(
        state.puzzle,
        same(start.puzzle),
        reason: 'restart keeps the same board',
      );

      notifier.newGame();
      state = container.read(countryRoadProvider);
      expect(state.history, isEmpty);
      expect(state.isSolved, isFalse);
    });

    test('the hint is applied, and hinting to the end solves', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(countryRoadProvider.notifier);
      notifier.hint();
      var state = container.read(countryRoadProvider);
      expect(state.hintCell, isNotNull);
      expect(
        state.laid,
        greaterThan(0),
        reason: 'the proved segment must be written into the state',
      );
      for (var i = 0; i < 30; i++) {
        notifier.hint();
      }
      state = container.read(countryRoadProvider);
      expect(state.isSolved, isTrue);
    });

    test('drawing every solution segment finishes through input', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(countryRoadProvider.notifier);
      final puzzle = container.read(countryRoadProvider).puzzle;
      for (var cell = 0; cell < puzzle.cellCount; cell++) {
        if (puzzle.colOf(cell) < 4 &&
            puzzle.solution[cell] & (1 << kCountryRoadEast) != 0) {
          notifier.draw(cell, cell + 1);
        }
        if (puzzle.rowOf(cell) < 4 &&
            puzzle.solution[cell] & (1 << kCountryRoadSouth) != 0) {
          notifier.draw(cell, cell + 5);
        }
      }
      expect(
        container.read(countryRoadProvider).isSolved,
        isTrue,
        reason: 'the ordinary drag path must be able to finish',
      );
    });
  });
}
