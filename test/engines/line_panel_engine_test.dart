import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/line_panel/line_panel_engine.dart';
import 'package:puzzle/ui/features/games/line_panel/line_panel_provider.dart';

const engine = LinePanelEngine();

int edge(int a, int b) => LinePanelEngine.edgeId(a, b);

/// The border path: up the left side, across the top to the exit.
/// It cuts no region, so every cell stays in one region.
Set<int> borderPath() => {
  edge(20, 15),
  edge(15, 10),
  edge(10, 5),
  edge(5, 0),
  edge(0, 1),
  edge(1, 2),
  edge(2, 3),
  edge(3, 4),
};

LinePanelPuzzle handPanel({
  Set<int>? dots,
  Map<int, bool>? squares,
  List<int>? present,
}) {
  return LinePanelPuzzle(
    presentEdges: present ?? LinePanelEngine.allEdges,
    dots: (dots ?? const <int>{}).toList()..sort(),
    squares: squares ?? const {},
    solution: borderPath().toList(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LinePanelEngine', () {
    test('a dealt panel has exactly one answer above the clue floor', () {
      final rng = Random(1);
      for (var i = 0; i < 6; i++) {
        final puzzle = engine.generate(random: rng);
        expect(
          engine.countSolutions(
            puzzle.presentEdges.toSet(),
            puzzle.dots.toSet(),
            puzzle.squares,
            limit: 2,
          ),
          1,
          reason: 'panel #$i',
        );
        expect(puzzle.squares.length, greaterThanOrEqualTo(4));
        expect(puzzle.dots.length, greaterThanOrEqualTo(1));
        expect(puzzle.squares.values.toSet().length, 2);
        expect(puzzle.brokenCount, greaterThan(0));
        expect(engine.isSolved(puzzle, puzzle.solution.toSet()), isTrue);
      }
    });

    test('separation, dots and broken edges are all judged', () {
      // Black and white in one uncut region: mixed, fails.
      final mixed = handPanel(squares: {0: true, 1: false});
      expect(
        engine.isSolved(mixed, borderPath()),
        isFalse,
        reason: 'one region holds both colours',
      );
      // Same colour only: fine.
      final oneColour = handPanel(squares: {0: true, 1: true});
      expect(engine.isSolved(oneColour, borderPath()), isTrue);
      // A dot the border path never visits: fails.
      final dotted = handPanel(dots: {12});
      expect(
        engine.isSolved(dotted, borderPath()),
        isFalse,
        reason: 'dot 12 is unvisited',
      );
      final dotOnPath = handPanel(dots: {10});
      expect(engine.isSolved(dotOnPath, borderPath()), isTrue);
      // A broken edge in the drawn set: fails even on the answer.
      final broken = handPanel(
        present: [
          for (final e in LinePanelEngine.allEdges)
            if (e != edge(20, 15)) e,
        ],
      );
      expect(
        engine.isSolved(broken, borderPath()),
        isFalse,
        reason: 'edge 20-15 is broken',
      );
    });

    test('branches, loops, loose segments and short paths all fail', () {
      final puzzle = LinePanelEngine.fallbacks.first;
      final answer = puzzle.solution.toSet();
      expect(engine.isSolved(puzzle, answer), isTrue);
      final missing = {...answer}..remove(puzzle.solution.first);
      expect(
        engine.isSolved(puzzle, missing),
        isFalse,
        reason: 'the start has no line',
      );
      final extraEdge = puzzle.presentEdges.firstWhere(
        (e) => !answer.contains(e),
      );
      expect(
        engine.isSolved(puzzle, {...answer, extraEdge}),
        isFalse,
        reason: 'an extra segment branches or loops',
      );
      expect(engine.isSolved(puzzle, const {}), isFalse);
      expect(
        engine.isSolved(puzzle, {puzzle.solution.first}),
        isFalse,
        reason: 'one segment is not a path to the exit',
      );
    });

    test('the hint adds one correct edge, then erases a wrong one', () {
      final puzzle = LinePanelEngine.fallbacks.first;
      final first = engine.hint(puzzle, const {});
      expect(first, isNotNull);
      expect(first!.add, isTrue);
      expect(
        first.edge,
        puzzle.solution.first,
        reason: 'hinting walks the answer from the start',
      );
      final extraEdge = puzzle.presentEdges.firstWhere(
        (e) => !puzzle.solution.contains(e),
      );
      final spoiled = {...puzzle.solution, extraEdge};
      final erase = engine.hint(puzzle, spoiled);
      expect(erase, isNotNull);
      expect(erase!.add, isFalse);
      expect(erase.edge, extraEdge);
      expect(
        engine.hint(puzzle, puzzle.solution.toSet()),
        isNull,
        reason: 'nothing left to hint on a finished panel',
      );
    });

    test('generation falls back instead of failing to open', () {
      // Zero attempts forces the embedded pool: the card always opens,
      // and what it opens is still proved unique.
      final puzzle = engine.generate(random: Random(9), attempts: 0);
      expect(LinePanelEngine.fallbacks, contains(puzzle));
      expect(
        engine.countSolutions(
          puzzle.presentEdges.toSet(),
          puzzle.dots.toSet(),
          puzzle.squares,
          limit: 2,
        ),
        1,
      );
    });
  });

  group('LinePanelNotifier', () {
    test('tap edge toggles, broken edge refuses, input path finishes', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(linePanelProvider.notifier);
      final start = container.read(linePanelProvider);

      final brokenEdge = LinePanelEngine.allEdges.firstWhere(
        (e) => start.puzzle.isBroken(e),
      );
      notifier.toggleEdge(brokenEdge);
      expect(
        container.read(linePanelProvider).drawn,
        isEmpty,
        reason: 'a broken edge cannot be drawn',
      );
      expect(container.read(linePanelProvider).history, isEmpty);

      // Draw the answer segment by segment through the drag verb:
      // vertex to neighbouring vertex.
      for (final e in start.puzzle.solution) {
        notifier.toggleVertices(e ~/ 25, e % 25);
      }
      expect(container.read(linePanelProvider).isSolved, isTrue);
      expect(
        container.read(linePanelProvider).drawn,
        start.puzzle.solution.toSet(),
      );
    });

    test('toggling a drawn edge erases it', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(linePanelProvider.notifier);
      final edgeId = container.read(linePanelProvider).puzzle.solution.first;
      notifier.toggleEdge(edgeId);
      expect(container.read(linePanelProvider).drawn, {edgeId});
      notifier.toggleEdge(edgeId);
      expect(container.read(linePanelProvider).drawn, isEmpty);
    });

    test('undo walks back one segment at a time, restart keeps panel', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(linePanelProvider.notifier);
      final start = container.read(linePanelProvider);
      notifier.hint();
      notifier.hint();
      expect(container.read(linePanelProvider).drawn.length, 2);
      notifier.undo();
      expect(container.read(linePanelProvider).drawn.length, 1);
      notifier.undo();
      expect(container.read(linePanelProvider).drawn, isEmpty);
      notifier.undo();
      expect(
        container.read(linePanelProvider).drawn,
        isEmpty,
        reason: 'undo with no history is a no-op',
      );

      notifier.solve();
      expect(container.read(linePanelProvider).isSolved, isTrue);
      notifier.restart();
      final cleared = container.read(linePanelProvider);
      expect(cleared.drawn, isEmpty);
      expect(cleared.isSolved, isFalse);
      expect(
        cleared.puzzle,
        same(start.puzzle),
        reason: 'restart keeps the same panel',
      );
      notifier.undo();
      expect(
        container.read(linePanelProvider).isSolved,
        isTrue,
        reason: 'restart itself is undoable',
      );
    });

    test('the hint is applied, and hinting to the end finishes', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(linePanelProvider.notifier);
      final length = container.read(linePanelProvider).puzzle.solution.length;
      for (var i = 0; i < length; i++) {
        notifier.hint();
        final state = container.read(linePanelProvider);
        expect(
          state.hintEdge,
          isNotNull,
          reason: 'hint ${i + 1} must draw an edge',
        );
        expect(state.drawn.length, i + 1);
      }
      expect(container.read(linePanelProvider).isSolved, isTrue);
    });

    test('hint erases the one wrong edge spoiling a finished answer', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(linePanelProvider.notifier);
      final puzzle = container.read(linePanelProvider).puzzle;
      final extraEdge = puzzle.presentEdges.firstWhere(
        (e) => !puzzle.solution.contains(e),
      );
      notifier.toggleEdge(extraEdge);
      for (final e in puzzle.solution) {
        notifier.toggleEdge(e);
      }
      expect(container.read(linePanelProvider).isSolved, isFalse);
      notifier.hint();
      final state = container.read(linePanelProvider);
      expect(state.hintEdge, extraEdge);
      expect(state.isSolved, isTrue);
    });
  });
}
