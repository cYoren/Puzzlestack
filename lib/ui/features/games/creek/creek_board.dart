import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'creek_engine.dart';
import 'creek_provider.dart';

/// Board margin as a fraction of the board, each side. The corner badges
/// sit on intersections, border points included, so half a badge hangs
/// outside the grid: the margin is what keeps it on the board. At 320dp
/// the 6x6 cell is (1 - 2 * 0.038) * 320 / 6 = 49.3dp, past the 44dp tap
/// floor, and the 5x5 cell is 59.1dp.
const double kCreekBoardMargin = 0.038;

/// Badge radius as a fraction of one cell. Diameter 0.44 of a cell is
/// 21.7dp at 320dp on the 6x6: big enough for a heavy numeral, small
/// enough that four badges never cover the cell they describe.
const double kCreekBadgeRadiusFraction = 0.22;

/// Badge numeral size as a fraction of one cell, about 14.8dp at 320dp
/// on the 6x6, set at weight 900.
const double kCreekBadgeFontFraction = 0.30;

/// Creek on the board contract.
///
/// A black cell is a solid block that joins the black cells beside it, so
/// land reads as one shape, 2x2 blocks included. A white cell is a pale
/// wash with the house dot: the creek itself, decided. An unknown cell is
/// a bare tile, a third state, not a paler white.
///
/// The clue badges are drawn last, centred exactly on their intersection
/// points, border points included. Each badge is a bed-coloured disc
/// with a line-coloured rim, so the numeral sits on its own ground and
/// never fights the four cell corners under it, in light theme or dark.
/// The numeral is ink while the count is open, dims once the player's
/// own black count at that corner matches the clue, and turns error when
/// the count is passed. That feedback reads the player's marks only.
class CreekBoard extends GridBoard<CreekState> {
  CreekBoard({required this.state});

  @override
  final CreekState state;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  /// Room for the half badge that hangs past each border intersection.
  @override
  double get margin => kCreekBoardMargin;

  /// Small: the badges sit on slot corners, and a wide gap would pull
  /// the cell tiles away from the point the clue counts.
  @override
  double get gapFraction => 0.04;

  int _value(int row, int col) => state.marks[row * cols + col];

  bool _isBlack(int row, int col) =>
      row >= 0 &&
      row < rows &&
      col >= 0 &&
      col < cols &&
      _value(row, col) == kCreekBlack;

  @override
  List<PuzzleMove<CreekState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    return [
      PuzzleMove<CreekState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<CreekState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<CreekState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  void paintCell(PuzzleCanvas canvas, CreekState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.96);
    final cell = row * cols + col;
    final rect = cellRect(row, col);
    final value = state.marks[cell];
    final hinted = state.hintCell == cell;

    if (value == kCreekBlack) {
      final join = <MarkSide>{
        if (_isBlack(row - 1, col)) MarkSide.up,
        if (_isBlack(row + 1, col)) MarkSide.down,
        if (_isBlack(row, col - 1)) MarkSide.left,
        if (_isBlack(row, col + 1)) MarkSide.right,
      };
      marks.block(rect, role: MarkRole.structure, inset: 0.04, join: join);
    } else {
      marks.tile(
        rect,
        // A white wash plus the dot, so a decided white cell never reads
        // as unknown: the creek has to be visible as one network.
        fill: value == kCreekWhite
            ? marks.wash(MarkRole.primary, 0.16)
            : canvas.palette.surface,
        stroke: canvas.palette.line.withValues(alpha: 0.6),
        radius: 4,
      );
      if (value == kCreekWhite) {
        marks.dotMark(rect, role: MarkRole.muted, size: 0.14);
      }
    }
    if (hinted) marks.hint(rect);
  }

  @override
  void paint(PuzzleCanvas canvas, CreekState state) {
    super.paint(canvas, state);
    _paintBadges(canvas);
  }

  /// One badge per clue, centred on its intersection. The centre comes
  /// from slot edges, not cell rects, so it is the true grid point the
  /// clue counts around, gap or no gap.
  void _paintBadges(PuzzleCanvas canvas) {
    final palette = canvas.palette;
    final cell = cellRect(0, 0);
    final fontSize = canvas.fontSizeFor(cell, kCreekBadgeFontFraction);
    final radius = canvas.radiusFor(cell, kCreekBadgeRadiusFraction);

    for (var pointRow = 0; pointRow < state.puzzle.size.pointRows; pointRow++) {
      for (var pointCol = 0;
          pointCol < state.puzzle.size.pointCols;
          pointCol++) {
        final point = state.puzzle.pointIndex(pointRow, pointCol);
        final clue = state.puzzle.clues[point];
        if (clue == null) continue;
        final centre = Offset(
          pointCol == 0
              ? slotRect(0, 0).left
              : slotRect(0, pointCol - 1).right,
          pointRow == 0
              ? slotRect(0, 0).top
              : slotRect(pointRow - 1, 0).bottom,
        );
        // Rim first, then the bed disc: the numeral always sits on the
        // board ground, never half on a black block and half on white.
        canvas.dot(centre, radius * 1.09, color: palette.line);
        canvas.dot(centre, radius, color: palette.bed);
        final exceeded = state.puzzle.isClueExceeded(state.marks, point);
        final satisfied = state.puzzle.isClueSatisfied(state.marks, point);
        canvas.text(
          '$clue',
          Rect.fromCenter(
            center: centre,
            width: cell.width,
            height: cell.height,
          ),
          color: exceeded
              ? palette.error
              : satisfied
                  ? palette.ink.withValues(alpha: 0.38)
                  : palette.ink,
          fontSize: fontSize,
          weight: FontWeight.w900,
        );
      }
    }
  }
}
