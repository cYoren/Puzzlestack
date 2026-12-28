import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'mosaic_engine.dart';
import 'mosaic_provider.dart';

/// Mosaic on the board contract.
///
/// A black cell is a solid block that joins the black cells beside it, so
/// the picture reads as one shape. A white cell is a pale tile with the
/// house dot, the smallest mark that still says decided. An unknown cell
/// is a bare tile: a third state, not a paler white.
///
/// The clue numeral stays visible on every cell that carries one, inverted
/// on a black cell, and dims once the player's own black count around it
/// matches the clue.
class MosaicBoard extends GridBoard<MosaicState> {
  MosaicBoard({required this.state});

  @override
  final MosaicState state;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get gapFraction => 0.10;

  int _value(int row, int col) => state.marks[row * cols + col];

  bool _isBlack(int row, int col) =>
      row >= 0 &&
      row < rows &&
      col >= 0 &&
      col < cols &&
      _value(row, col) == kMosaicBlack;

  @override
  List<PuzzleMove<MosaicState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    return [
      PuzzleMove<MosaicState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<MosaicState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<MosaicState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  void paintCell(PuzzleCanvas canvas, MosaicState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final cell = row * cols + col;
    final rect = cellRect(row, col);
    final value = state.marks[cell];
    final hinted = state.hintCell == cell;
    final clue = state.puzzle.clues[cell];

    if (value == kMosaicBlack) {
      final join = <MarkSide>{
        if (_isBlack(row - 1, col)) MarkSide.up,
        if (_isBlack(row + 1, col)) MarkSide.down,
        if (_isBlack(row, col - 1)) MarkSide.left,
        if (_isBlack(row, col + 1)) MarkSide.right,
      };
      marks.block(rect, role: MarkRole.structure, inset: 0.06, join: join);
    } else {
      marks.tile(
        rect,
        // A white wash, so a decided white clue cell never reads as an
        // unknown clue cell: the numeral alone cannot carry that difference.
        fill: value == kMosaicWhite
            ? marks.wash(MarkRole.primary, 0.16)
            : canvas.palette.surface,
        stroke: canvas.palette.line.withValues(alpha: 0.6),
        radius: 6,
      );
      if (value == kMosaicWhite && clue == null) {
        marks.dotMark(rect, role: MarkRole.muted, size: 0.14);
      }
    }

    if (clue != null) {
      final satisfied = state.puzzle.isClueSatisfied(state.marks, cell);
      // Inverted on black: the surface colour is the light side of the
      // palette in light theme and stays readable on the grey structure
      // block in dark theme. A satisfied clue dims on either ground.
      final base = value == kMosaicBlack
          ? canvas.palette.surface
          : canvas.palette.ink;
      canvas.text(
        '$clue',
        rect,
        color: satisfied ? base.withValues(alpha: 0.38) : base,
        fontSize: canvas.fontSizeForSquare(rect, 0.46),
        weight: FontWeight.w900,
      );
    }
    if (hinted) marks.hint(rect);
  }
}
