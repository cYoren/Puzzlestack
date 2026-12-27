import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'aquarium_engine.dart';
import 'aquarium_provider.dart';

/// Aquarium on the board contract.
///
/// Water is a solid block that joins the water cells of the same tank beside
/// it, so one tank's water reads as one body with a flat surface, not as
/// separate tiles. A dry cell is a plain tile. The tank borders are the
/// puzzle, so they are drawn last and thick on every edge where the
/// neighbouring cell belongs to a different tank: at 320dp the border, not a
/// tint, is what tells two tanks apart.
class AquariumBoard extends GridBoard<AquariumState> {
  AquariumBoard({required this.state});

  @override
  final AquariumState state;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  /// Room for the row and column clues.
  @override
  double get margin => 0.13;

  /// Small: the tank border lines run on the slot edges, and a wide gap
  /// would leave the water floating inside its own tank.
  @override
  double get gapFraction => 0.04;

  int _tank(int row, int col) => state.puzzle.tankOf[row * cols + col];

  bool _isWater(int row, int col) =>
      row >= 0 &&
      row < rows &&
      col >= 0 &&
      col < cols &&
      state.marks[row * cols + col] == kAquariumWater;

  /// Water joins only inside its own tank: two tanks filled side by side are
  /// two bodies of water, and the border between them must stay visible.
  bool _joins(int row, int col, int otherRow, int otherCol) =>
      _isWater(otherRow, otherCol) &&
      _tank(otherRow, otherCol) == _tank(row, col);

  @override
  List<PuzzleMove<AquariumState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    return [
      PuzzleMove<AquariumState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<AquariumState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<AquariumState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  void paintCell(PuzzleCanvas canvas, AquariumState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.96);
    final rect = cellRect(row, col);

    if (_isWater(row, col)) {
      final join = <MarkSide>{
        if (_joins(row, col, row - 1, col)) MarkSide.up,
        if (_joins(row, col, row + 1, col)) MarkSide.down,
        if (_joins(row, col, row, col - 1)) MarkSide.left,
        if (_joins(row, col, row, col + 1)) MarkSide.right,
      };
      marks.block(rect, role: MarkRole.primary, inset: 0.03, join: join);
    } else {
      marks.tile(
        rect,
        fill: canvas.palette.surface,
        stroke: canvas.palette.line.withValues(alpha: 0.6),
        radius: 4,
      );
    }

    if (state.hintTank == _tank(row, col)) marks.hint(rect);
  }

  @override
  void paint(PuzzleCanvas canvas, AquariumState state) {
    super.paint(canvas, state);
    _paintTankBorders(canvas);
    _paintClues(canvas);
  }

  /// Thick lines on every tank boundary, drawn on slot edges so neighbouring
  /// cells share one line and the outline of a tank is continuous.
  void _paintTankBorders(PuzzleCanvas canvas) {
    final border = canvas.palette.ink;
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        final rect = slotRect(row, col);
        final tank = _tank(row, col);
        if (row == 0 || _tank(row - 1, col) != tank) {
          canvas.line(rect.topLeft, rect.topRight, color: border, width: 2.4);
        }
        if (col == 0 || _tank(row, col - 1) != tank) {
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

  void _paintClues(PuzzleCanvas canvas) {
    final palette = canvas.palette;
    final fontSize = canvas.fontSizeFor(cellRect(0, 0), 0.42);

    for (var row = 0; row < rows; row++) {
      final rect = cellRect(row, 0);
      final clue = state.puzzle.rowClues[row];
      final done = _rowWater(row) == clue;
      // The clue itself, not a running total: the guide says these numbers
      // are the counts the row holds, and a number that changes under the
      // finger reads as a different puzzle.
      canvas.text(
        '$clue',
        Rect.fromCenter(
          center: Offset(rect.left - rect.width * 0.62, rect.center.dy),
          width: rect.width,
          height: rect.height,
        ),
        color: done ? palette.success : palette.muted,
        fontSize: fontSize,
        weight: FontWeight.w900,
      );
    }

    for (var col = 0; col < cols; col++) {
      final rect = cellRect(0, col);
      final clue = state.puzzle.colClues[col];
      final done = _colWater(col) == clue;
      canvas.text(
        '$clue',
        Rect.fromCenter(
          center: Offset(rect.center.dx, rect.top - rect.height * 0.62),
          width: rect.width,
          height: rect.height,
        ),
        color: done ? palette.success : palette.muted,
        fontSize: fontSize,
        weight: FontWeight.w900,
      );
    }
  }

  int _rowWater(int row) {
    var count = 0;
    for (var col = 0; col < cols; col++) {
      if (_isWater(row, col)) count++;
    }
    return count;
  }

  int _colWater(int col) {
    var count = 0;
    for (var row = 0; row < rows; row++) {
      if (_isWater(row, col)) count++;
    }
    return count;
  }
}
