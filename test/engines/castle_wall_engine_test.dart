import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/castle_wall/castle_wall_board.dart';
import 'package:puzzle/ui/features/games/castle_wall/castle_wall_engine.dart';
import 'package:puzzle/ui/features/games/castle_wall/castle_wall_provider.dart';

const engine = CastleWallEngine();

void main() {
  group('CastleWallEngine', () {
    test('a generated board is one legal closed loop', () {
      final rng = Random(51);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        expect(puzzle.rows, kCastleWallSize, reason: '#$i');
        expect(puzzle.cols, kCastleWallSize, reason: '#$i');
        expect(puzzle.isLegal(puzzle.solutionEdges), isTrue, reason: '#$i');
        expect(
          puzzle.loopCells.toSet().length,
          puzzle.loopLength,
          reason: '#$i loop revisits a cell',
        );
        // Consecutive loop cells are neighbours joined by a segment,
        // and the loop closes back to its start.
        for (var step = 0; step < puzzle.loopLength; step++) {
          final a = puzzle.loopCells[step];
          final b = puzzle.loopCells[(step + 1) % puzzle.loopLength];
          final edge = castleWallEdgeId(a, b);
          expect(edge, greaterThanOrEqualTo(0), reason: '#$i step $step');
          expect(
            puzzle.solutionEdges & (1 << edge),
            isNot(0),
            reason: '#$i step $step',
          );
        }
        // Degree 0 off the loop, 2 on it, and clue cells never on it.
        for (var cell = 0; cell < puzzle.cellCount; cell++) {
          final links = puzzle.solutionMasks[cell];
          var count = 0;
          var rest = links;
          while (rest != 0) {
            count += rest & 1;
            rest >>= 1;
          }
          expect(count, anyOf(0, 2), reason: '#$i cell $cell');
          if (puzzle.isClue(cell)) {
            expect(count, 0, reason: '#$i clue cell $cell');
          }
        }
      }
    });

    test('every generated board has exactly one answer', () {
      final rng = Random(52);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        final result = engine.solve(puzzle, limit: 2);
        expect(result.solutions.length, 1, reason: '#$i one wall');
        expect(
          result.solutions.single,
          puzzle.solutionEdges,
          reason: '#$i the one answer is the dealt wall',
        );
      }
    });

    test('propagation alone finishes every board, no guessing', () {
      final rng = Random(53);
      for (var i = 0; i < 8; i++) {
        final puzzle = engine.generate(random: rng);
        final result = engine.solve(puzzle);
        expect(
          result.propagationSolved,
          isTrue,
          reason: '#$i needs a guess, so it cannot ship',
        );
        expect(result.provedIn, puzzle.solutionEdges, reason: '#$i');
        expect(result.provedIn & result.provedOut, 0, reason: '#$i');
        expect(
          result.provedIn | result.provedOut,
          (1 << kCastleWallEdgeCount) - 1,
          reason: '#$i every segment decided',
        );
      }
    });

    test('an unfinished or wrong wall is not an answer', () {
      final puzzle = engine.generate(random: Random(54));
      expect(puzzle.isSolvedEdges(puzzle.initialEdges()), isFalse);
      // The answer with one segment lifted.
      final almost = engine.solvedEdges(puzzle);
      final drawn = almost.indexWhere((edge) => edge);
      almost[drawn] = false;
      expect(puzzle.isSolvedEdges(almost), isFalse);
      // A lying arrow count rejects the true wall.
      final arrowCell = puzzle.clues.entries
          .firstWhere((entry) => entry.value.hasArrow)
          .key;
      final clue = puzzle.clues[arrowCell]!;
      final lying = CastleWallPuzzle(
        clues: {
          ...puzzle.clues,
          arrowCell: CastleWallClue(
            colour: clue.colour,
            arrow: clue.arrow,
            number: clue.number! + 1,
          ),
        },
        solutionEdges: puzzle.solutionEdges,
      );
      expect(lying.isLegal(puzzle.solutionEdges), isFalse);
      // With no clues at all, the dealt wall is still one loop.
      expect(
        CastleWallEngine.isLegalClues(const {}, puzzle.solutionEdges),
        isTrue,
        reason: 'no clues, the dealt wall is still one loop',
      );
    });

    test('tapping a segment lays and lifts it', () {
      final puzzle = engine.generate(random: Random(55));
      final edges = puzzle.initialEdges();
      final segment = engine.solvedEdges(puzzle).indexWhere((e) => e);
      final laid = engine.applyToggleEdge(puzzle, edges, segment);
      expect(laid, isNotNull);
      expect(laid![segment], isTrue);
      final lifted = engine.applyToggleEdge(puzzle, laid, segment);
      expect(lifted![segment], isFalse);
      // A segment touching a clue cell can never be drawn.
      final clueCell = puzzle.clues.keys.first;
      for (final dir in CastleWallDir.values) {
        final row = puzzle.rowOf(clueCell) + dir.dr;
        final col = puzzle.colOf(clueCell) + dir.dc;
        if (row < 0 || row >= puzzle.rows || col < 0 || col >= puzzle.cols) {
          continue;
        }
        final edge = castleWallEdgeId(clueCell, puzzle.cell(row, col));
        expect(
          engine.applyToggleEdge(puzzle, edges, edge),
          isNull,
          reason: 'segment into a clue cell',
        );
        expect(
          engine.applyDraw(puzzle, edges, clueCell, puzzle.cell(row, col)),
          isNull,
        );
      }
      // Non-neighbours cannot be dragged between.
      expect(engine.applyDraw(puzzle, edges, 0, puzzle.cellCount - 1), isNull);
    });

    test('the wall never branches: no third segment at a cell', () {
      final puzzle = engine.generate(random: Random(56));
      var edges = puzzle.initialEdges();
      // A loop corner already holds two segments in the answer. Lay
      // both, then every other segment at that cell is refused.
      final corner = puzzle.loopCells.first;
      final answerEdges = [
        for (var edge = 0; edge < kCastleWallEdgeCount; edge++)
          if (puzzle.solutionEdges & (1 << edge) != 0 &&
              (castleWallEdgeEnds(edge).$1 == corner ||
                  castleWallEdgeEnds(edge).$2 == corner))
            edge,
      ];
      expect(answerEdges.length, 2);
      for (final edge in answerEdges) {
        edges = engine.applyToggleEdge(puzzle, edges, edge)!;
      }
      for (final dir in CastleWallDir.values) {
        final row = puzzle.rowOf(corner) + dir.dr;
        final col = puzzle.colOf(corner) + dir.dc;
        if (row < 0 || row >= puzzle.rows || col < 0 || col >= puzzle.cols) {
          continue;
        }
        final edge = castleWallEdgeId(corner, puzzle.cell(row, col));
        if (answerEdges.contains(edge)) continue;
        expect(
          engine.applyToggleEdge(puzzle, edges, edge),
          isNull,
          reason: 'third segment at cell $corner',
        );
      }
    });

    test('the whole wall can be laid segment by segment', () {
      final puzzle = engine.generate(random: Random(57));
      var edges = puzzle.initialEdges();
      for (var step = 0; step < puzzle.loopLength; step++) {
        final a = puzzle.loopCells[step];
        final b = puzzle.loopCells[(step + 1) % puzzle.loopLength];
        final next = engine.applyDraw(puzzle, edges, a, b);
        expect(next, isNotNull, reason: 'segment $step');
        edges = next!;
      }
      expect(puzzle.isSolvedEdges(edges), isTrue);
      // And by tapping each segment element directly.
      var tapped = puzzle.initialEdges();
      for (var edge = 0; edge < kCastleWallEdgeCount; edge++) {
        if (puzzle.solutionEdges & (1 << edge) == 0) continue;
        tapped = engine.applyToggleEdge(puzzle, tapped, edge)!;
      }
      expect(puzzle.isSolvedEdges(tapped), isTrue);
    });

    test('tap cycles the inside and outside note, clues take none', () {
      final puzzle = engine.generate(random: Random(58));
      final marks = puzzle.initialMarks();
      final plain = [
        for (var cell = 0; cell < puzzle.cellCount; cell++)
          if (!puzzle.isClue(cell)) cell,
      ].first;
      final inside = engine.applyTapCell(puzzle, marks, plain);
      expect(inside![plain], kCastleWallInside);
      final outside = engine.applyTapCell(puzzle, inside, plain);
      expect(outside![plain], kCastleWallOutside);
      final cleared = engine.applyTapCell(puzzle, outside, plain);
      expect(cleared![plain], kCastleWallUnmarked);
      expect(
        engine.applyTapCell(puzzle, marks, puzzle.clues.keys.first),
        isNull,
      );
      // Notes never decide the win.
      expect(puzzle.isSolvedEdges(engine.solvedEdges(puzzle)), isTrue);
    });

    test('unmarked, inside and outside are three different states', () {
      expect(kCastleWallUnmarked, isNot(kCastleWallInside));
      expect(kCastleWallInside, isNot(kCastleWallOutside));
      expect(nextCastleWallMark(kCastleWallUnmarked), kCastleWallInside);
      expect(nextCastleWallMark(kCastleWallInside), kCastleWallOutside);
      expect(nextCastleWallMark(kCastleWallOutside), kCastleWallUnmarked);
    });

    test('the hint writes a proved segment and moves on', () {
      final puzzle = engine.generate(random: Random(59));
      var edges = puzzle.initialEdges();
      final first = engine.hint(puzzle, edges);
      expect(first, isNotNull, reason: 'a fair board always has a step');
      expect(first!.drawn, isTrue);
      expect(
        puzzle.solutionEdges & (1 << first.edge),
        isNot(0),
        reason: 'the hinted segment is in the one answer',
      );
      edges = engine.applyHint(edges, first);
      final second = engine.hint(puzzle, edges);
      expect(second, isNotNull);
      expect(
        second!.edge,
        isNot(first.edge),
        reason: 'a second hint is about a different segment',
      );
      // Hinting to the end finishes the board through proved segments.
      var guard = 0;
      while (!puzzle.isSolvedEdges(edges) && guard++ < 100) {
        final found = engine.hint(puzzle, edges);
        expect(found, isNotNull, reason: 'hint ran dry before the end');
        edges = engine.applyHint(edges, found!);
      }
      expect(puzzle.isSolvedEdges(edges), isTrue);
      expect(
        engine.hint(puzzle, edges),
        isNull,
        reason: 'nothing left to hint on a finished wall',
      );
    });

    test('the hint lifts a wrong segment eventually', () {
      final puzzle = engine.generate(random: Random(60));
      // Draw one segment propagation proves empty, where degree allows.
      var edges = puzzle.initialEdges();
      var wrong = -1;
      for (var edge = 0; edge < kCastleWallEdgeCount; edge++) {
        if (puzzle.solutionEdges & (1 << edge) != 0) continue;
        final next = engine.applyToggleEdge(puzzle, edges, edge);
        if (next != null) {
          edges = next;
          wrong = edge;
          break;
        }
      }
      expect(wrong, greaterThanOrEqualTo(0));
      var guard = 0;
      var lifted = false;
      while (!puzzle.isSolvedEdges(edges) && guard++ < 100) {
        final found = engine.hint(puzzle, edges);
        expect(found, isNotNull);
        if (found!.edge == wrong && !found.drawn) lifted = true;
        edges = engine.applyHint(edges, found);
      }
      expect(lifted, isTrue, reason: 'the wrong segment gets lifted');
      expect(puzzle.isSolvedEdges(edges), isTrue);
    });

    test('the board offers segment taps, cell taps and neighbour drags', () {
      final puzzle = engine.generate(random: Random(61));
      final state = CastleWallState(
        puzzle: puzzle,
        edges: puzzle.initialEdges(),
        marks: puzzle.initialMarks(),
      );
      final board = CastleWallBoard(state: state);
      // Every element sits inside the board box.
      for (final element in board.elements) {
        final bounds = board.boundsOf(element)!;
        expect(bounds.left, greaterThanOrEqualTo(0));
        expect(bounds.top, greaterThanOrEqualTo(0));
        expect(bounds.right, lessThanOrEqualTo(1.0));
        expect(bounds.bottom, lessThanOrEqualTo(1.0));
      }
      // A segment midpoint hits the segment, a cell centre hits the
      // cell: tap edge for wall, tap centre for the note.
      final segment = engine.solvedEdges(puzzle).indexWhere((e) => e);
      final segmentBounds = board.boundsOf(CastleWallBoard.edgeRef(segment))!;
      expect(
        board.hitTest(segmentBounds.center),
        CastleWallBoard.edgeRef(segment),
      );
      final loopCell = puzzle.loopCells.first;
      final cellRef = board.cell(
        puzzle.rowOf(loopCell),
        puzzle.colOf(loopCell),
      );
      expect(board.hitTest(board.boundsOf(cellRef)!.center), cellRef);
      // Tap moves: segment toggles wall, plain cell cycles the note,
      // clue cell does nothing.
      final segmentTap = board.tapMove(CastleWallBoard.edgeRef(segment));
      expect(segmentTap, isNotNull);
      expect(segmentTap!.target, isNull);
      expect(board.tapMove(cellRef), isNotNull);
      final clueCell = puzzle.clues.keys.first;
      expect(
        board.tapMove(
          board.cell(puzzle.rowOf(clueCell), puzzle.colOf(clueCell)),
        ),
        isNull,
      );
      // Drags from a loop cell go to neighbours only.
      final moves = board.movesFor(cellRef);
      expect(moves, isNotEmpty);
      for (final move in moves) {
        expect(move.target, isNotNull);
        final distance =
            (move.source.a - move.target!.a).abs() +
            (move.source.b - move.target!.b).abs();
        expect(distance, 1, reason: 'drags go to a neighbour only');
      }
      // Semantics teach the arrow rule, not the Yajilin one.
      expect(board.semanticsDetails, contains('never enters a clue'));
      expect(board.semanticsDetails, contains('not cells it sees'));
      expect(
        board.describeTap(CastleWallBoard.edgeRef(segment)),
        'lay wall segment',
      );
    });
  });

  group('CastleWallNotifier', () {
    test('hint applies, undo restores, restart resets, solve finishes', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(castleWallProvider.notifier);
      final start = container.read(castleWallProvider);
      expect(start.isSolved, isFalse);
      expect(start.laid, 0);
      expect(start.canUndo, isFalse);

      notifier.hint();
      final hinted = container.read(castleWallProvider);
      expect(hinted.hintEdge, isNotNull);
      expect(
        hinted.edges[hinted.hintEdge!],
        isTrue,
        reason: 'the hint draws the proved segment',
      );
      expect(hinted.puzzle.solutionEdges & (1 << hinted.hintEdge!), isNot(0));
      expect(hinted.canUndo, isTrue);

      notifier.undo();
      final undone = container.read(castleWallProvider);
      expect(undone.edges, start.edges);
      expect(undone.canUndo, isFalse);

      notifier.hint();
      notifier.restart();
      final restarted = container.read(castleWallProvider);
      expect(restarted.edges, restarted.puzzle.initialEdges());
      expect(restarted.marks, restarted.puzzle.initialMarks());
      expect(restarted.isSolved, isFalse);
      expect(restarted.canUndo, isFalse);

      notifier.solve();
      final solved = container.read(castleWallProvider);
      expect(solved.isSolved, isTrue);
      expect(solved.laid, solved.puzzle.loopLength);
      // Undo still works after solve.
      notifier.undo();
      expect(container.read(castleWallProvider).isSolved, isFalse);
    });

    test('segment tap, drag and cell note through the notifier', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(castleWallProvider.notifier);
      final puzzle = container.read(castleWallProvider).puzzle;
      final segment = engine.solvedEdges(puzzle).indexWhere((e) => e);
      notifier.toggleEdge(segment);
      expect(container.read(castleWallProvider).edges[segment], isTrue);
      notifier.toggleEdge(segment);
      expect(container.read(castleWallProvider).edges[segment], isFalse);

      final a = puzzle.loopCells.first;
      final b = puzzle.loopCells[1];
      notifier.draw(a, b);
      expect(container.read(castleWallProvider).laid, 1);

      notifier.tapCell(a);
      expect(container.read(castleWallProvider).marks[a], kCastleWallInside);
      notifier.tapCell(a);
      expect(container.read(castleWallProvider).marks[a], kCastleWallOutside);
      // Undo walks back through note, note, drag.
      notifier.undo();
      notifier.undo();
      notifier.undo();
      final state = container.read(castleWallProvider);
      expect(state.laid, 0);
      expect(state.marks[a], kCastleWallUnmarked);
    });
  });
}
