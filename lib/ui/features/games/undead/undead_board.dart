import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'undead_engine.dart';
import 'undead_provider.dart';

/// Undead on the board contract.
///
/// A mirror is a thick diagonal on a shaded tile, with a thin parallel line
/// beside it so it reads as a mirror surface and not as a scratch. The
/// diagonal direction is the rule, so it is drawn corner to corner and
/// never shrinks to a glyph.
///
/// A decided monster is its initial, G, V or Z, on a tinted tile: the
/// letter matches the name in the guide and the totals row, which is the
/// teaching link a cold player needs. An unknown cell is a bare tile, a
/// fourth state, not a paler monster.
///
/// Edge clues sit on all four sides. A clue turns success when the player's
/// own visible count matches it and error when it already passes it: both
/// are judged on the player's marks alone and leak nothing.
class UndeadBoard extends GridBoard<UndeadState> {
  UndeadBoard({required this.state});

  @override
  final UndeadState state;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  /// Room for the edge clues on all four sides. At 320dp the feed board
  /// keeps about 46dp per cell, just over the tap floor.
  @override
  double get margin => 0.14;

  @override
  double get gapFraction => 0.08;

  bool _isMirrorCell(int row, int col) =>
      state.puzzle.isMirror(row * cols + col);

  @override
  List<PuzzleMove<UndeadState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    if (_isMirrorCell(element.a, element.b)) return const [];
    return [
      PuzzleMove<UndeadState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<UndeadState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    if (_isMirrorCell(element.a, element.b)) return null;
    return PuzzleMove<UndeadState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  void paintCell(PuzzleCanvas canvas, UndeadState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final cell = row * cols + col;
    final rect = cellRect(row, col);
    final mirror = state.puzzle.mirrors[cell];

    if (mirror != kUndeadNoMirror) {
      marks.tile(
        rect,
        fill: marks.wash(MarkRole.structure, 0.22),
        stroke: canvas.palette.line.withValues(alpha: 0.6),
        radius: 6,
      );
      _paintMirror(canvas, rect, mirror);
      return;
    }

    final value = state.marks[cell];
    final role = switch (value) {
      kUndeadGhost => MarkRole.primary,
      kUndeadVampire => MarkRole.error,
      kUndeadZombie => MarkRole.success,
      _ => null,
    };
    marks.tile(
      rect,
      fill: role == null
          ? canvas.palette.surface
          : marks.wash(role, 0.16),
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 6,
    );
    if (role != null) {
      canvas.text(
        switch (value) {
          kUndeadGhost => 'G',
          kUndeadVampire => 'V',
          _ => 'Z',
        },
        rect,
        color: marks.color(role),
        fontSize: canvas.fontSizeForSquare(rect, 0.52),
        weight: FontWeight.w900,
      );
    }
    if (state.hintCell == cell) marks.hint(rect);
  }

  /// The mirror diagonal, corner to corner inside the tile, plus a thin
  /// parallel line offset to one side: the offset line is what makes it a
  /// reflective surface rather than a division sign.
  void _paintMirror(PuzzleCanvas canvas, Rect rect, int mirror) {
    final insetX = rect.width * 0.16;
    final insetY = rect.height * 0.16;
    final offsetX = rect.width * 0.09;
    final offsetY = rect.height * 0.09;
    if (mirror == kUndeadSlash) {
      canvas.line(
        Offset(rect.left + insetX, rect.bottom - insetY),
        Offset(rect.right - insetX, rect.top + insetY),
        color: canvas.palette.ink,
        width: 3.2,
      );
      canvas.line(
        Offset(rect.left + insetX + offsetX, rect.bottom - insetY + offsetY),
        Offset(rect.right - insetX + offsetX, rect.top + insetY + offsetY),
        color: canvas.palette.muted,
        width: 1.2,
      );
    } else {
      canvas.line(
        Offset(rect.left + insetX, rect.top + insetY),
        Offset(rect.right - insetX, rect.bottom - insetY),
        color: canvas.palette.ink,
        width: 3.2,
      );
      canvas.line(
        Offset(rect.left + insetX + offsetX, rect.top + insetY - offsetY),
        Offset(rect.right - insetX + offsetX, rect.bottom - insetY - offsetY),
        color: canvas.palette.muted,
        width: 1.2,
      );
    }
  }

  @override
  void paint(PuzzleCanvas canvas, UndeadState state) {
    super.paint(canvas, state);
    _paintClues(canvas);
  }

  void _paintClues(PuzzleCanvas canvas) {
    final palette = canvas.palette;
    final fontSize = canvas.fontSizeFor(cellRect(0, 0), 0.42);

    void clue(int index, Offset center, Rect cell) {
      final color = state.puzzle.isClueOver(state.marks, index)
          ? palette.error
          : state.puzzle.isClueSatisfied(state.marks, index)
              ? palette.success
              : palette.muted;
      // The clue itself, not a running total: a number that changes under
      // the finger reads as a different puzzle.
      canvas.text(
        '${state.puzzle.clues[index]}',
        Rect.fromCenter(
          center: center,
          width: cell.width,
          height: cell.height,
        ),
        color: color,
        fontSize: fontSize,
        weight: FontWeight.w900,
      );
    }

    for (var col = 0; col < cols; col++) {
      final top = cellRect(0, col);
      clue(col, Offset(top.center.dx, top.top - top.height * 0.62), top);
      final bottom = cellRect(rows - 1, col);
      clue(
        cols + col,
        Offset(bottom.center.dx, bottom.bottom + bottom.height * 0.62),
        bottom,
      );
    }
    for (var row = 0; row < rows; row++) {
      final left = cellRect(row, 0);
      clue(
        2 * cols + row,
        Offset(left.left - left.width * 0.62, left.center.dy),
        left,
      );
      final right = cellRect(row, cols - 1);
      clue(
        2 * cols + rows + row,
        Offset(right.right + right.width * 0.62, right.center.dy),
        right,
      );
    }
  }
}
