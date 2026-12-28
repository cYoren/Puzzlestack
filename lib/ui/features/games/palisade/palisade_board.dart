import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'palisade_engine.dart';
import 'palisade_provider.dart';

/// Palisade on the board contract.
///
/// The elements are the internal edges: tap one to toggle its wall. The
/// outer border is drawn as a wall from the first frame, because clues
/// count it. An undecided edge is a faint grid line, a built wall is a
/// thick primary segment, and a region already closed at five cells
/// takes a pale wash so progress reads at a glance. The clue numeral
/// dims once the player's own wall count around it matches the clue.
class PalisadeBoard extends GridBoard<PalisadeState> {
  PalisadeBoard({required this.state});

  @override
  final PalisadeState state;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get margin => 0.04;

  @override
  double get gapFraction => 0.04;

  PalisadePuzzle get puzzle => state.puzzle;

  // --------------------------------------------------------------- elements

  /// A horizontal internal edge below cell (row, col).
  static ElementRef hEdge(int row, int col) => ElementRef('edgeH', row, col);

  /// A vertical internal edge right of cell (row, col).
  static ElementRef vEdge(int row, int col) => ElementRef('edgeV', row, col);

  bool _isEdge(ElementRef element) =>
      element.kind == 'edgeH' || element.kind == 'edgeV';

  /// The puzzle edge index an element names, or null.
  int? edgeIndexOf(ElementRef element) {
    if (!_isEdge(element)) return null;
    final a = element.a * cols + element.b;
    final b = element.kind == 'edgeH' ? a + cols : a + 1;
    if (element.a < 0 || element.a >= rows) return null;
    if (element.b < 0 || element.b >= cols) return null;
    return puzzle.edgeIndexBetween(a, b);
  }

  ElementRef _elementOf(int edge) {
    final e = puzzle.edges[edge];
    final row = e.a ~/ cols;
    final col = e.a % cols;
    return e.isHorizontal ? vEdge(row, col) : hEdge(row, col);
  }

  @override
  List<ElementRef> get elements => [
    for (var edge = 0; edge < puzzle.edgeCount; edge++) _elementOf(edge),
  ];

  /// The segment an edge occupies, in normalised coordinates.
  (Offset, Offset) _segment(ElementRef element) {
    final row = element.a;
    final col = element.b;
    if (element.kind == 'edgeH') {
      final y = margin + (row + 1) * cellHeight;
      return (
        Offset(margin + col * cellWidth, y),
        Offset(margin + (col + 1) * cellWidth, y),
      );
    }
    final x = margin + (col + 1) * cellWidth;
    return (
      Offset(x, margin + row * cellHeight),
      Offset(x, margin + (row + 1) * cellHeight),
    );
  }

  @override
  Rect? boundsOf(ElementRef element) {
    if (!_isEdge(element)) return null;
    final (from, to) = _segment(element);
    // A thick strip centred on the segment: long enough to tap along
    // its length, narrow enough not to swallow the parallel edge.
    final thickness = math.min(cellWidth, cellHeight) * 0.44;
    return Rect.fromLTRB(
      math.min(from.dx, to.dx) - (from.dx == to.dx ? thickness / 2 : 0),
      math.min(from.dy, to.dy) - (from.dy == to.dy ? thickness / 2 : 0),
      math.max(from.dx, to.dx) + (from.dx == to.dx ? thickness / 2 : 0),
      math.max(from.dy, to.dy) + (from.dy == to.dy ? thickness / 2 : 0),
    );
  }

  /// The nearest edge to a point, within a third of a cell. Edge strips
  /// overlap near corners, where the last element in paint order would
  /// win by accident; nearest segment is what a finger means.
  @override
  ElementRef? hitTest(Offset point) {
    ElementRef? best;
    var bestDistance = 0.34;
    for (final element in elements) {
      final (from, to) = _segment(element);
      // Distance in cell units, so x and y weigh the same on screen
      // however the board box is stretched.
      final px = (point.dx - margin) / cellWidth;
      final py = (point.dy - margin) / cellHeight;
      final ax = (from.dx - margin) / cellWidth;
      final ay = (from.dy - margin) / cellHeight;
      final bx = (to.dx - margin) / cellWidth;
      final by = (to.dy - margin) / cellHeight;
      final dx = bx - ax;
      final dy = by - ay;
      final lengthSquared = dx * dx + dy * dy;
      final t = lengthSquared == 0
          ? 0.0
          : (((px - ax) * dx + (py - ay) * dy) / lengthSquared).clamp(0.0, 1.0);
      final nearestX = ax + t * dx;
      final nearestY = ay + t * dy;
      final distance = math.sqrt(
        (px - nearestX) * (px - nearestX) + (py - nearestY) * (py - nearestY),
      );
      if (distance < bestDistance) {
        bestDistance = distance;
        best = element;
      }
    }
    return best;
  }

  // ------------------------------------------------------------------- rules

  @override
  List<PuzzleMove<PalisadeState>> movesFor(ElementRef element) {
    final move = tapMove(element);
    return move == null ? const [] : [move];
  }

  @override
  PuzzleMove<PalisadeState>? tapMove(ElementRef element) {
    final edge = edgeIndexOf(element);
    if (edge == null || state.isSolved) return null;
    final built = state.walls[edge];
    return PuzzleMove<PalisadeState>(
      kind: built ? MoveKind.clear : MoveKind.place,
      source: element,
      apply: (current) => current,
    );
  }

  // --------------------------------------------------------------- semantics

  @override
  String? valueOf(ElementRef element) {
    final edge = edgeIndexOf(element);
    if (edge == null) return null;
    return state.walls[edge] ? 'wall' : null;
  }

  /// The clues live inside cells, which are not tap targets, so a
  /// listener would otherwise never hear them, or that the count
  /// includes the outer border.
  @override
  String? get semanticsDetails {
    final clues = <String>[];
    for (var cell = 0; cell < puzzle.cellCount; cell++) {
      final clue = puzzle.clues[cell];
      if (clue != null) {
        clues.add(
          '$clue at row ${cell ~/ cols + 1}, column ${cell % cols + 1}',
        );
      }
    }
    final head =
        'wall off regions of ${puzzle.regionSize} cells; '
        'numbers count walls including the outer border';
    return clues.isEmpty ? head : '$head; clues: ${clues.join('; ')}';
  }

  /// The verb for an edge tap is build or remove, not the contract's
  /// "toggle".
  @override
  String? describeTap(ElementRef element) {
    final edge = edgeIndexOf(element);
    if (edge == null || state.isSolved) return null;
    return state.walls[edge] ? 'remove wall' : 'build wall';
  }

  // ------------------------------------------------------------------- paint

  @override
  void paint(PuzzleCanvas canvas, PalisadeState state) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    canvas.bed();

    final closed = <int>{
      for (final region in puzzle.regionsOf(state.walls))
        if (region.length == puzzle.regionSize) ...region,
    };

    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        final cell = row * cols + col;
        final rect = cellRect(row, col);
        marks.tile(
          rect,
          fill: closed.contains(cell)
              ? marks.wash(MarkRole.primary, 0.14)
              : canvas.palette.surface,
          stroke: canvas.palette.line.withValues(alpha: 0.45),
          radius: 6,
        );
        final clue = puzzle.clues[cell];
        if (clue != null) {
          final satisfied = puzzle.isClueSatisfied(state.walls, cell);
          canvas.text(
            '$clue',
            rect,
            color: satisfied
                ? canvas.palette.ink.withValues(alpha: 0.38)
                : canvas.palette.ink,
            fontSize: canvas.fontSizeForSquare(rect, 0.46),
            weight: FontWeight.w900,
          );
        }
      }
    }

    for (final element in elements) {
      if (canvas.isHidden(element)) continue;
      _paintEdge(canvas, element);
    }

    // The outer border is a wall the clues already count, so it is
    // drawn at wall weight from the first frame.
    final left = margin;
    final top = margin;
    final right = 1 - margin;
    final bottom = 1 - margin;
    final border = state.isSolved
        ? canvas.palette.success
        : canvas.palette.structure;
    canvas.line(Offset(left, top), Offset(right, top), color: border, width: 3);
    canvas.line(
      Offset(left, bottom),
      Offset(right, bottom),
      color: border,
      width: 3,
    );
    canvas.line(
      Offset(left, top),
      Offset(left, bottom),
      color: border,
      width: 3,
    );
    canvas.line(
      Offset(right, top),
      Offset(right, bottom),
      color: border,
      width: 3,
    );
  }

  void _paintEdge(PuzzleCanvas canvas, ElementRef element) {
    final edge = edgeIndexOf(element);
    if (edge == null) return;
    final (from, to) = _segment(element);
    final built = state.walls[edge];
    if (built) {
      canvas.line(
        from,
        to,
        color: state.isSolved ? canvas.palette.success : canvas.palette.primary,
        width: 3,
      );
    } else {
      canvas.line(
        from,
        to,
        color: canvas.palette.line.withValues(alpha: 0.55),
        width: 1.5,
      );
    }
    if (state.hintEdge == edge) {
      // A ring at the midpoint points at the proved edge without
      // implying a wall: the hint may have removed one.
      final midpoint = Offset((from.dx + to.dx) / 2, (from.dy + to.dy) / 2);
      canvas.ring(
        midpoint,
        canvas.radiusFor(cellRect(0, 0), 0.18),
        color: canvas.palette.error,
        width: 2.5,
      );
    }
  }

  @override
  void paintElement(
    PuzzleCanvas canvas,
    PalisadeState state,
    ElementRef element,
  ) {
    if (_isEdge(element)) _paintEdge(canvas, element);
  }
}
