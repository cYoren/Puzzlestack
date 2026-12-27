import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'suguru_engine.dart';
import 'suguru_provider.dart';

/// Suguru on the board contract.
///
/// The region borders are the puzzle, so they are drawn thick over the
/// thin cell tiles: a player reads the partition first and the digits
/// second. Givens are ink and heavy, player digits are primary, and a
/// digit that breaks a visible rule (duplicate in its region, or an
/// equal number touching it, diagonals included) turns error. That
/// feedback comes from the marks alone, never from the solution.
class SuguruBoard extends GridBoard<SuguruState> {
  SuguruBoard({required this.state});

  @override
  final SuguruState state;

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

  bool _tappable(int row, int col) =>
      !state.isSolved && !state.puzzle.isGiven(row * cols + col);

  @override
  List<PuzzleMove<SuguruState>> movesFor(ElementRef element) {
    if (!isCell(element) || !_tappable(element.a, element.b)) return const [];
    return [
      PuzzleMove<SuguruState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<SuguruState>? tapMove(ElementRef element) {
    if (!isCell(element) || !_tappable(element.a, element.b)) return null;
    return PuzzleMove<SuguruState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  void paintCell(PuzzleCanvas canvas, SuguruState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final cell = row * cols + col;
    final rect = cellRect(row, col);
    final value = state.marks[cell];
    final given = state.puzzle.isGiven(cell);

    marks.tile(
      rect,
      fill: given
          ? marks.wash(MarkRole.structure, 0.16)
          : canvas.palette.surface,
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 4,
    );
    if (value != kSuguruEmpty) {
      final conflict = state.conflicts.contains(cell);
      marks.label(
        rect,
        '$value',
        role: conflict
            ? MarkRole.error
            : (given ? MarkRole.ink : MarkRole.primary),
        fraction: 0.52,
        weight: given ? FontWeight.w900 : FontWeight.w800,
      );
    }
    if (state.hintCell == cell) marks.hint(rect);
  }

  @override
  void paint(PuzzleCanvas canvas, SuguruState state) {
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
