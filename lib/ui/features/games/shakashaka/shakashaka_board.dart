import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'shakashaka_engine.dart';
import 'shakashaka_provider.dart';

/// Shakashaka on the board contract.
///
/// A black given is a solid block, its number inverted on it when it has
/// one. A triangle is a solid half cell, so neighbouring triangles and
/// black givens read as one black mass and the white rectangles,
/// including tilted diamonds, read as the shapes between them. A decided
/// empty cell is a pale tile with the house dot. An unknown cell is a
/// bare tile: a third state, not a paler empty.
///
/// The gap is kept near zero on purpose: white areas must join across
/// cell borders to read as rectangles, and a tray gap would cut every
/// diamond in four.
///
/// A number dims only once every neighbour is decided and the player's
/// own triangle count matches it. White area shape is never flagged:
/// that would do the puzzle for the player.
class ShakashakaBoard extends GridBoard<ShakashakaState> {
  ShakashakaBoard({required this.state});

  @override
  final ShakashakaState state;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get gapFraction => 0.02;

  @override
  List<PuzzleMove<ShakashakaState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    if (state.puzzle.black[element.a * cols + element.b]) return const [];
    return [
      PuzzleMove<ShakashakaState>(
        kind: MoveKind.select,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<ShakashakaState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    if (state.puzzle.black[element.a * cols + element.b]) return null;
    return PuzzleMove<ShakashakaState>(
      kind: MoveKind.select,
      source: element,
      apply: (current) => current,
    );
  }

  // -------------------------------------------------------------- semantics

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final cell = element.a * cols + element.b;
    if (state.puzzle.black[cell]) {
      final clue = state.puzzle.clues[cell];
      return clue == null ? 'black, no number' : 'black clue $clue';
    }
    final name = shakashakaMarkName(state.marks[cell]);
    return state.selectedCell == cell ? '$name, selected' : name;
  }

  @override
  bool isFixed(ElementRef element) =>
      isCell(element) && state.puzzle.black[element.a * cols + element.b];

  @override
  String? describeTap(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    final cell = element.a * cols + element.b;
    if (state.puzzle.black[cell]) return null;
    return state.selectedCell == cell
        ? 'cycle this cell, or use the corner picker below the board'
        : 'select this cell for the corner picker';
  }

  @override
  String? get semanticsDetails =>
      'Tap a white cell to select it, then tap empty or a triangle corner '
      'in the picker below the board. A number counts triangles in the '
      'cells beside it, any corner. White areas must be rectangles, '
      'tilted diamonds included.';

  // ------------------------------------------------------------------ paint

  @override
  void paintCell(PuzzleCanvas canvas, ShakashakaState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.96);
    final cell = row * cols + col;
    final rect = cellRect(row, col);

    if (state.puzzle.black[cell]) {
      marks.block(rect, role: MarkRole.structure, inset: 0.01);
      final clue = state.puzzle.clues[cell];
      if (clue != null) {
        final satisfied = state.puzzle.isClueSatisfied(state.marks, cell);
        final base = canvas.palette.surface;
        canvas.text(
          '$clue',
          rect,
          color: satisfied ? base.withValues(alpha: 0.38) : base,
          fontSize: canvas.fontSizeForSquare(rect, 0.46),
          weight: FontWeight.w900,
        );
      }
    } else {
      final value = state.marks[cell];
      marks.tile(
        rect,
        fill: value == kShakashakaEmpty
            ? marks.wash(MarkRole.primary, 0.16)
            : canvas.palette.surface,
        stroke: canvas.palette.line.withValues(alpha: 0.6),
        radius: 2,
      );
      if (value == kShakashakaEmpty) {
        marks.dotMark(rect, role: MarkRole.muted, size: 0.14);
      } else if (isShakashakaTriangle(value)) {
        canvas.path(
          _trianglePath(rect, value),
          fill: marks.color(MarkRole.structure),
        );
      }
    }

    if (state.selectedCell == cell && !state.isSolved) {
      canvas.cell(
        rect,
        stroke: canvas.palette.primary,
        strokeWidth: 3,
        radius: 3,
      );
    }
    if (state.hintCell == cell) marks.hint(rect);
  }

  /// The black half of [rect] for a triangle whose right angle sits in
  /// the corner [value] names, in normalised coordinates.
  Path _trianglePath(Rect rect, int value) {
    final corners = [
      rect.topLeft,
      rect.topRight,
      rect.bottomRight,
      rect.bottomLeft,
    ];
    final black = value - kShakashakaTopLeft;
    final points = [
      for (var i = 0; i < 4; i++)
        if (i != (black + 2) % 4) corners[i],
    ];
    return Path()
      ..moveTo(points[0].dx, points[0].dy)
      ..lineTo(points[1].dx, points[1].dy)
      ..lineTo(points[2].dx, points[2].dy)
      ..close();
  }
}
