import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'lits_engine.dart';
import 'lits_provider.dart';

/// LITS on the board contract.
///
/// A shaded cell is a solid block that joins the shaded cells beside
/// it, across region borders too, so the one connected group reads as
/// one body. A finished region, four shaded cells forming a valid
/// tetromino, turns primary: the player can see which regions are done
/// without being told whether they are right. A cell breaking a visible
/// rule (a full 2x2, a region past four shaded, four shaded that are
/// not a tetromino, same shapes touching) turns error. Both signals
/// come from the player's own marks, never from the solution. An empty
/// note is the house dot, an unknown cell is a bare tile.
///
/// The region borders are the puzzle, so they are drawn thick over the
/// tiles last: a player reads the partition first and the shading
/// second.
class LitsBoard extends GridBoard<LitsState> {
  LitsBoard({required this.state});

  @override
  final LitsState state;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get margin => 0.02;

  /// A hair of gap so the thin tile stroke and the thick region border
  /// do not fight over the same pixels.
  @override
  double get gapFraction => 0.04;

  int _value(int row, int col) => state.marks[row * cols + col];

  bool _isShaded(int row, int col) =>
      row >= 0 &&
      row < rows &&
      col >= 0 &&
      col < cols &&
      _value(row, col) == kLitsShaded;

  @override
  List<PuzzleMove<LitsState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    return [
      PuzzleMove<LitsState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<LitsState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<LitsState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  void paintCell(PuzzleCanvas canvas, LitsState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final cell = row * cols + col;
    final rect = cellRect(row, col);
    final value = state.marks[cell];
    final region = state.puzzle.regions[cell];
    final conflict = state.conflicts.contains(cell);
    final regionDone = state.puzzle.shapeOfRegion(state.marks, region) != null;

    if (value == kLitsShaded) {
      final join = <MarkSide>{
        if (_isShaded(row - 1, col)) MarkSide.up,
        if (_isShaded(row + 1, col)) MarkSide.down,
        if (_isShaded(row, col - 1)) MarkSide.left,
        if (_isShaded(row, col + 1)) MarkSide.right,
      };
      marks.block(
        rect,
        role: conflict
            ? MarkRole.error
            : (regionDone ? MarkRole.primary : MarkRole.structure),
        inset: 0.06,
        join: join,
      );
    } else {
      marks.tile(
        rect,
        fill: canvas.palette.surface,
        stroke: canvas.palette.line.withValues(alpha: 0.6),
        radius: 4,
      );
      if (value == kLitsEmpty) {
        marks.dotMark(rect, role: MarkRole.muted, size: 0.14);
      }
    }

    if (state.hintCell == cell) marks.hint(rect);
  }

  @override
  void paint(PuzzleCanvas canvas, LitsState state) {
    super.paint(canvas, state);
    // Thick region borders on the true cell edges, over the tiles.
    // A side is a border when the neighbour across it is another
    // region, or there is no neighbour.
    final regions = state.puzzle.regions;
    int? regionAt(int row, int col) =>
        (row < 0 || row >= rows || col < 0 || col >= cols)
            ? null
            : regions[row * cols + col];
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        final left = margin + col * cellWidth;
        final top = margin + row * cellHeight;
        final right = left + cellWidth;
        final bottom = top + cellHeight;
        final region = regions[row * cols + col];
        void border(Offset from, Offset to) => canvas.line(
              from,
              to,
              color: canvas.palette.ink,
              width: 3.0,
              cap: StrokeCap.square,
            );
        if (regionAt(row - 1, col) != region) {
          border(Offset(left, top), Offset(right, top));
        }
        if (regionAt(row + 1, col) != region) {
          border(Offset(left, bottom), Offset(right, bottom));
        }
        if (regionAt(row, col - 1) != region) {
          border(Offset(left, top), Offset(left, bottom));
        }
        if (regionAt(row, col + 1) != region) {
          border(Offset(right, top), Offset(right, bottom));
        }
      }
    }
  }
}
