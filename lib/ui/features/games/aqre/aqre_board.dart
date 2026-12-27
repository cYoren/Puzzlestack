import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'aqre_engine.dart';
import 'aqre_provider.dart';

/// Aqre on the board contract.
///
/// A shaded cell is a solid block that joins the shaded cells beside
/// it, so the one connected group reads as one shape. A white cell is a
/// pale tile with the house dot, the smallest mark that still says
/// decided: white is a real decision here, because four white in a row
/// breaks the rules just as four shaded does. An unknown cell is a bare
/// tile: a third state, not a paler white.
///
/// The region borders are drawn thick over the thin cell tiles, since
/// the number counts shaded cells inside its region. The clue numeral
/// stays visible on the cell that carries it, inverted on a shaded
/// cell, and dims once the player's own shaded count in that region
/// matches the clue.
class AqreBoard extends GridBoard<AqreState> {
  AqreBoard({required this.state});

  @override
  final AqreState state;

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
      _value(row, col) == kAqreShaded;

  @override
  List<PuzzleMove<AqreState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    return [
      PuzzleMove<AqreState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<AqreState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<AqreState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  void paintCell(PuzzleCanvas canvas, AqreState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final cell = row * cols + col;
    final rect = cellRect(row, col);
    final value = state.marks[cell];
    final hinted = state.hintCell == cell;
    final clue = state.puzzle.clueAt(cell);

    if (value == kAqreShaded) {
      final join = <MarkSide>{
        if (_isShaded(row - 1, col)) MarkSide.up,
        if (_isShaded(row + 1, col)) MarkSide.down,
        if (_isShaded(row, col - 1)) MarkSide.left,
        if (_isShaded(row, col + 1)) MarkSide.right,
      };
      marks.block(rect, role: MarkRole.structure, inset: 0.06, join: join);
    } else {
      marks.tile(
        rect,
        // A white wash, so a decided white clue cell never reads as an
        // unknown clue cell: the numeral alone cannot carry that
        // difference, and white is a decision the no-four rule counts.
        fill: value == kAqreWhite
            ? marks.wash(MarkRole.primary, 0.16)
            : canvas.palette.surface,
        stroke: canvas.palette.line.withValues(alpha: 0.6),
        radius: 6,
      );
      if (value == kAqreWhite && clue == null) {
        marks.dotMark(rect, role: MarkRole.muted, size: 0.14);
      }
    }

    if (clue != null) {
      final region = state.puzzle.regionOf[cell];
      final satisfied = state.puzzle.isRegionSatisfied(state.marks, region);
      // Inverted on shaded: the surface colour is the light side of
      // the palette in light theme and stays readable on the grey
      // structure block in dark theme. A satisfied clue dims on either
      // ground.
      final base = value == kAqreShaded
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

  @override
  void paint(PuzzleCanvas canvas, AqreState state) {
    super.paint(canvas, state);
    // Thick region borders on the true cell edges, over the tiles and
    // over the shaded blocks: a shaded group crosses region borders,
    // and the player still has to read which region each cell is in.
    // A side is a border when the neighbour across it is another
    // region, or there is no neighbour.
    final regions = state.puzzle.regionOf;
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
