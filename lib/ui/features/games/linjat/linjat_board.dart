import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'linjat_engine.dart';
import 'linjat_provider.dart';

/// Linjat on the board contract.
///
/// A grown line is a band through the middle of each cell it covers, so a
/// run reads as one line and the number and dots stay readable on top of
/// it. The selected clue's line takes the primary role, other lines the
/// structure role, and a cell two lines share shows both bands crossing
/// with the second in the error role. A dot is the house dot: ink while
/// uncovered, success once a line covers it. Numbers sit on a faint wash
/// so they read as the things to tap.
class LinjatBoard extends GridBoard<LinjatState> {
  LinjatBoard({required this.state});

  @override
  final LinjatState state;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get gapFraction => 0.08;

  /// Clue indices whose placed line covers [cell], in clue order.
  List<int> _owners(int cell) {
    return [
      for (var i = 0; i < state.puzzle.clues.length; i++)
        if (state.placements[i] != null &&
            state.placements[i]!
                .cellsFor(state.puzzle.clues[i], cols)
                .contains(cell))
          i,
    ];
  }

  @override
  List<PuzzleMove<LinjatState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    return [
      PuzzleMove<LinjatState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<LinjatState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<LinjatState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  void paintCell(PuzzleCanvas canvas, LinjatState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.98);
    final cell = row * cols + col;
    final rect = cellRect(row, col);
    final clueIndex = state.puzzle.clueIndexAt(cell);
    final owners = _owners(cell);

    marks.tile(
      rect,
      fill: clueIndex != null
          ? marks.wash(MarkRole.primary, 0.12)
          : canvas.palette.surface,
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 6,
    );

    for (var n = 0; n < owners.length; n++) {
      final owner = owners[n];
      final placement = state.placements[owner]!;
      marks.band(
        rect,
        role: n > 0
            ? MarkRole.error
            : owner == state.selectedClue
                ? MarkRole.primary
                : MarkRole.structure,
        thickness: 0.34,
        vertical: placement.direction == LinjatDirection.vertical,
      );
    }

    if (state.puzzle.isDot(cell)) {
      marks.dotMark(
        rect,
        role: owners.isEmpty ? MarkRole.ink : MarkRole.success,
        size: owners.isEmpty ? 0.22 : 0.18,
      );
    }

    if (clueIndex != null) {
      if (clueIndex == state.selectedClue) {
        marks.ringMark(rect, role: MarkRole.primary, size: 0.82, weight: 2.2);
      }
      marks.label(
        rect,
        '${state.puzzle.clues[clueIndex].length}',
        role: MarkRole.ink,
        fraction: 0.5,
        weight: FontWeight.w900,
      );
      if (clueIndex == state.hintClue) marks.hint(rect);
    }
  }
}
