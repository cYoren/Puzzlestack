import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'stitches_engine.dart';
import 'stitches_provider.dart';

/// Stitches on the board contract.
///
/// The region borders are the puzzle, so they are drawn thick on every
/// edge where the neighbouring cell belongs to a different region: at
/// 320dp the border, not a tint, is what tells two regions apart, and a
/// stitch visibly crosses exactly one thick border. A stitch is a
/// thread from cell centre to cell centre with a hole at each end, a
/// dark ring with the bed showing through, so one hole per cell reads
/// at a glance. A stitch that breaks a visible rule (inside one region,
/// a second stitch for one region pair, a row or column over its clue)
/// turns error red. Row and column clues sit in the left and top
/// margins, green when the line holds its count, red when it holds too
/// many.
///
/// Input is what the contract supports: a drag from a cell to one
/// neighbouring target lays or lifts that stitch, and tapping two
/// neighbouring cells does the same for a player who does not drag.
class StitchesBoard extends GridBoard<StitchesState> {
  StitchesBoard({required this.state});

  @override
  final StitchesState state;

  final StitchesEngine _engine = const StitchesEngine();

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  /// Room for the row and column clues. At a 320dp board the 5x5 feed
  /// cells stay over the 44dp floor with the clue margin beside them.
  @override
  double get margin => 0.11;

  /// Small: the region border lines run on the slot edges, and a wide
  /// gap would leave the thread floating between its holes.
  @override
  double get gapFraction => 0.04;

  int _index(ElementRef element) => element.a * cols + element.b;

  int _region(int row, int col) => state.puzzle.regionOf[row * cols + col];

  @override
  List<PuzzleMove<StitchesState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    final from = _index(element);
    final moves = <PuzzleMove<StitchesState>>[];
    for (var dir = 0; dir < 4; dir++) {
      final row = element.a + const [-1, 0, 1, 0][dir];
      final col = element.b + const [0, 1, 0, -1][dir];
      if (!inBounds(row, col)) continue;
      final to = row * cols + col;
      if (_engine.toggle(state.puzzle, state.partner, from, to) == null) {
        continue;
      }
      moves.add(
        PuzzleMove<StitchesState>(
          kind: MoveKind.place,
          source: element,
          target: cell(row, col),
          apply: (current) => current,
        ),
      );
    }
    return moves;
  }

  @override
  PuzzleMove<StitchesState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<StitchesState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final index = _index(element);
    final other = state.partner[index];
    if (other != -1) {
      return 'hole, stitched to row ${other ~/ cols + 1} '
          'column ${other % cols + 1}';
    }
    if (state.selectedCell == index) return 'picked up';
    return null;
  }

  @override
  String get semanticsDetails {
    final puzzle = state.puzzle;
    return 'Join every pair of neighbouring regions with one stitch. '
        '${puzzle.regionCount} regions, ${puzzle.stitchCount} stitches. '
        'Row hole counts ${puzzle.rowClues.join(', ')}. '
        'Column hole counts ${puzzle.colClues.join(', ')}.';
  }

  @override
  String? describeTap(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    final index = _index(element);
    if (state.partner[index] != -1) return 'lift stitch';
    if (state.selectedCell == index) return 'put down';
    if (state.selectedCell != null &&
        state.puzzle.areNeighbours(state.selectedCell!, index)) {
      return 'stitch here';
    }
    return 'pick up';
  }

  @override
  void paintCell(PuzzleCanvas canvas, StitchesState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.96);
    final rect = cellRect(row, col);
    marks.tile(
      rect,
      fill: canvas.palette.surface,
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 4,
    );
    if (state.selectedCell == row * cols + col) {
      canvas.cell(
        rect,
        stroke: canvas.palette.primary,
        strokeWidth: 2.5,
        radius: 4,
      );
    }
  }

  @override
  void paint(PuzzleCanvas canvas, StitchesState state) {
    super.paint(canvas, state);
    _paintRegionBorders(canvas);
    _paintStitches(canvas);
    _paintClues(canvas);
  }

  /// Thick lines on every region boundary, drawn on slot edges so
  /// neighbouring cells share one line and the outline of a region is
  /// continuous. The outer frame is thick too.
  void _paintRegionBorders(PuzzleCanvas canvas) {
    final border = canvas.palette.ink;
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        final rect = slotRect(row, col);
        final region = _region(row, col);
        if (row == 0 || _region(row - 1, col) != region) {
          canvas.line(rect.topLeft, rect.topRight, color: border, width: 2.4);
        }
        if (col == 0 || _region(row, col - 1) != region) {
          canvas.line(
            rect.topLeft,
            rect.bottomLeft,
            color: border,
            width: 2.4,
          );
        }
        if (row == rows - 1) {
          canvas.line(
            rect.bottomLeft,
            rect.bottomRight,
            color: border,
            width: 2.4,
          );
        }
        if (col == cols - 1) {
          canvas.line(
            rect.topRight,
            rect.bottomRight,
            color: border,
            width: 2.4,
          );
        }
      }
    }
  }

  /// Thread and holes, drawn over the borders so a stitch reads as
  /// crossing the one thick border between its two regions.
  void _paintStitches(PuzzleCanvas canvas) {
    final palette = canvas.palette;
    final marks = PuzzleMarks(canvas, fraction: 0.96);
    final conflicts = state.puzzle.conflictCells(state.partner);
    for (var cell = 0; cell < state.puzzle.cellCount; cell++) {
      final other = state.partner[cell];
      if (other == -1 || cell > other) continue;
      // The engine floats a hidden cell itself during a drag or the win
      // cascade; its stitch waits for the cell to land.
      if (isCellHidden(canvas, cell ~/ cols, cell % cols) ||
          isCellHidden(canvas, other ~/ cols, other % cols)) {
        continue;
      }
      final rect = cellRect(cell ~/ cols, cell % cols);
      final otherRect = cellRect(other ~/ cols, other % cols);
      final color =
          conflicts.contains(cell) ? palette.error : palette.primary;
      canvas.line(
        rect.center,
        otherRect.center,
        color: color,
        width: rect.width * canvas.size.width * 0.14,
      );
      for (final end in [rect, otherRect]) {
        canvas.dot(end.center, canvas.radiusFor(end, 0.16), color: color);
        canvas.dot(
          end.center,
          canvas.radiusFor(end, 0.07),
          color: palette.bed,
        );
      }
      final hint = state.hintEdge;
      if (hint != null && hint.a == cell && hint.b == other) {
        marks.hint(rect);
        marks.hint(otherRect);
      }
    }
  }

  void _paintClues(PuzzleCanvas canvas) {
    final palette = canvas.palette;
    final fontSize = canvas.fontSizeFor(cellRect(0, 0), 0.42);

    Color clueColor(int holes, int clue) => holes == clue
        ? palette.success
        : holes > clue
            ? palette.error
            : palette.muted;

    for (var row = 0; row < rows; row++) {
      final rect = cellRect(row, 0);
      final clue = state.puzzle.rowClues[row];
      // The clue itself, not a running total: these numbers are the
      // counts the row holds, and a number that changes under the
      // finger reads as a different puzzle.
      canvas.text(
        '$clue',
        Rect.fromCenter(
          center: Offset(rect.left - rect.width * 0.55, rect.center.dy),
          width: rect.width,
          height: rect.height,
        ),
        color: clueColor(state.puzzle.rowHoles(state.partner, row), clue),
        fontSize: fontSize,
        weight: FontWeight.w900,
      );
    }

    for (var col = 0; col < cols; col++) {
      final rect = cellRect(0, col);
      final clue = state.puzzle.colClues[col];
      canvas.text(
        '$clue',
        Rect.fromCenter(
          center: Offset(rect.center.dx, rect.top - rect.height * 0.55),
          width: rect.width,
          height: rect.height,
        ),
        color: clueColor(state.puzzle.colHoles(state.partner, col), clue),
        fontSize: fontSize,
        weight: FontWeight.w900,
      );
    }
  }
}
