import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'cave_engine.dart';
import 'cave_provider.dart';

/// Cave on the board contract.
///
/// A wall is a solid block that joins the walls beside it, so a wall
/// group reads as one mass reaching for the edge, which is the rule
/// that makes Cave a variant of Kurodoko rather than Kurodoko itself.
/// A cave cell is a pale tile with the house dot, the smallest mark
/// that still says decided. An unknown cell is a bare tile: a third
/// state, not a paler cave.
///
/// A clue number dims once the player's own marks close every
/// sightline from it and the cave cells seen add up to the number.
/// That feedback reads the marks only, never the answer.
///
/// Input is tap to cycle unknown, wall, cave. Clue cells do not
/// cycle: a numbered cell is cave by rule.
class CaveBoard extends GridBoard<CaveState> {
  CaveBoard({required this.state});

  @override
  final CaveState state;

  final CaveEngine _engine = const CaveEngine();

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get margin => 0.02;

  /// A hair of gap so joined wall blocks still show the cell grid.
  @override
  double get gapFraction => 0.04;

  @override
  List<ElementRef> get celebrationElements => [
        for (var cell = 0; cell < state.puzzle.cellCount; cell++)
          ElementRef(GridBoard.cellKind, cell ~/ cols, cell % cols),
      ];

  int _index(ElementRef element) => element.a * cols + element.b;

  bool _isWall(int row, int col) =>
      row >= 0 &&
      row < rows &&
      col >= 0 &&
      col < cols &&
      state.marks[row * cols + col] == kCaveBlack;

  bool _tappable(ElementRef element) =>
      isCell(element) &&
      !state.isSolved &&
      state.puzzle.clues[_index(element)] == null;

  @override
  List<PuzzleMove<CaveState>> movesFor(ElementRef element) {
    if (!_tappable(element)) return const [];
    return [
      PuzzleMove<CaveState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<CaveState>? tapMove(ElementRef element) {
    if (!_tappable(element)) return null;
    return PuzzleMove<CaveState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final cell = _index(element);
    final clue = state.puzzle.clues[cell];
    if (clue != null) return 'clue $clue, cave';
    return switch (state.marks[cell]) {
      kCaveBlack => 'wall',
      kCaveWhite => 'cave',
      _ => 'unknown',
    };
  }

  @override
  String get semanticsDetails =>
      'Shade walls so every number sees that many cave cells. '
      'The cave is one connected area and every wall group '
      'touches the edge.';

  @override
  String? describeTap(ElementRef element) =>
      tapMove(element) == null ? null : 'cycle wall, cave, unknown';

  @override
  void paintCell(PuzzleCanvas canvas, CaveState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final cell = row * cols + col;
    final rect = cellRect(row, col);
    final value = state.marks[cell];
    final clue = state.puzzle.clues[cell];

    if (value == kCaveBlack) {
      final join = <MarkSide>{
        if (_isWall(row - 1, col)) MarkSide.up,
        if (_isWall(row + 1, col)) MarkSide.down,
        if (_isWall(row, col - 1)) MarkSide.left,
        if (_isWall(row, col + 1)) MarkSide.right,
      };
      marks.block(rect, role: MarkRole.structure, inset: 0.06, join: join);
    } else {
      marks.tile(
        rect,
        // A cave wash, so a decided cave cell never reads as an
        // unknown cell.
        fill: value == kCaveWhite
            ? marks.wash(MarkRole.primary, 0.16)
            : canvas.palette.surface,
        stroke: canvas.palette.line.withValues(alpha: 0.6),
        radius: 6,
      );
      if (value == kCaveWhite && clue == null) {
        marks.dotMark(rect, role: MarkRole.muted, size: 0.14);
      }
    }

    if (clue != null) {
      final satisfied =
          _engine.clueSatisfied(state.puzzle, state.marks, cell);
      final base = canvas.palette.ink;
      canvas.text(
        '$clue',
        rect,
        color: satisfied ? base.withValues(alpha: 0.38) : base,
        fontSize: canvas.fontSizeForSquare(rect, 0.46),
        weight: FontWeight.w900,
      );
    }
    if (cell == state.hintCell) marks.hint(rect);
  }
}
