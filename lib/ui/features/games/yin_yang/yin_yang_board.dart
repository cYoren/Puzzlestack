import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'yin_yang_engine.dart';
import 'yin_yang_provider.dart';

/// Yin-Yang on the board contract.
///
/// The two colours are symmetric, so both read as decided ground: a
/// black cell is a solid block that joins the black cells beside it,
/// a white cell is a washed tile with the house dot. An unknown cell
/// is a bare tile: a third state, not a paler white.
///
/// A given cell carries a stronger centre dot than a player's mark,
/// inverted on black, so locked cells are recognisable at a glance.
/// The only conflict feedback is the player's own monochromatic 2x2
/// block, ringed in the error role. Connectivity is never marked:
/// showing it would leak the answer.
class YinYangBoard extends GridBoard<YinYangState> {
  YinYangBoard({required this.state});

  @override
  final YinYangState state;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get gapFraction => 0.10;

  /// Cells in a monochromatic 2x2 block of the player's own marks,
  /// computed once per board rather than once per cell.
  late final Set<int> _monoCells = state.puzzle.monoBlockCells(state.marks);

  int _value(int row, int col) => state.marks[row * cols + col];

  bool _isBlack(int row, int col) =>
      row >= 0 &&
      row < rows &&
      col >= 0 &&
      col < cols &&
      _value(row, col) == kYinYangBlack;

  bool _tappable(ElementRef element) =>
      isCell(element) &&
      !state.isSolved &&
      !state.puzzle.isGiven(element.a * cols + element.b);

  @override
  List<PuzzleMove<YinYangState>> movesFor(ElementRef element) {
    if (!_tappable(element)) return const [];
    return [
      PuzzleMove<YinYangState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<YinYangState>? tapMove(ElementRef element) {
    if (!_tappable(element)) return null;
    return PuzzleMove<YinYangState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  void paintCell(PuzzleCanvas canvas, YinYangState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final cell = row * cols + col;
    final rect = cellRect(row, col);
    final value = state.marks[cell];
    final given = state.puzzle.isGiven(cell);
    final hinted = state.hintCell == cell;

    if (value == kYinYangBlack) {
      final join = <MarkSide>{
        if (_isBlack(row - 1, col)) MarkSide.up,
        if (_isBlack(row + 1, col)) MarkSide.down,
        if (_isBlack(row, col - 1)) MarkSide.left,
        if (_isBlack(row, col + 1)) MarkSide.right,
      };
      marks.block(rect, role: MarkRole.structure, inset: 0.06, join: join);
      if (given) {
        // Inverted centre dot: the surface colour is the light side of
        // the palette in light theme and stays readable on the grey
        // structure block in dark theme.
        canvas.dot(
          rect.center,
          canvas.radiusFor(rect, 0.09),
          color: canvas.palette.surface,
        );
      }
    } else {
      marks.tile(
        rect,
        // A white wash, stronger on a given, so a decided white cell
        // never reads as an unknown cell.
        fill: value == kYinYangWhite
            ? marks.wash(MarkRole.primary, given ? 0.24 : 0.15)
            : canvas.palette.surface,
        stroke: canvas.palette.line.withValues(alpha: 0.6),
        radius: 6,
      );
      if (value == kYinYangWhite) {
        marks.dotMark(
          rect,
          role: given ? MarkRole.ink : MarkRole.muted,
          size: given ? 0.20 : 0.14,
        );
      }
    }

    if (_monoCells.contains(cell)) {
      marks.ringMark(rect, role: MarkRole.error, size: 0.74, weight: 2.0);
    }
    if (hinted) marks.hint(rect);
  }
}
