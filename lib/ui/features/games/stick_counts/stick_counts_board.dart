import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'stick_counts_engine.dart';
import 'stick_counts_provider.dart';

/// Stick Counts on the board contract.
///
/// The two number meanings have to read apart at a glance, because mixing
/// them up is the whole teaching cost of the game. A white cell is a pale
/// tile: its number, in ink, is the length of the stick through that cell.
/// A black cell is a solid block: its number, inverted on the block, counts
/// stick ends pointing into it. Deciding a white cell lays a plank across
/// it, horizontal or vertical, and planks of the same direction in a row
/// join into one stick, so a stick length can be counted by eye against
/// the white number on it. The number stays on top of the plank.
///
/// A clue dims once the player's own marks satisfy it and turns to the
/// error colour when the player's own marks already break it. Both are
/// judged on the marks alone, so feedback leaks nothing about the answer.
class StickCountsBoard extends GridBoard<StickCountsState> {
  StickCountsBoard({required this.state});

  @override
  final StickCountsState state;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get gapFraction => 0.08;

  int _index(int row, int col) => row * cols + col;

  bool _sameMark(int row, int col, int value) =>
      inBounds(row, col) && state.marks[_index(row, col)] == value;

  bool _isBlock(int row, int col) =>
      inBounds(row, col) && state.puzzle.isBlock(_index(row, col));

  @override
  List<PuzzleMove<StickCountsState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    if (state.puzzle.isBlock(_index(element.a, element.b))) return const [];
    return [
      PuzzleMove<StickCountsState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<StickCountsState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    if (state.puzzle.isBlock(_index(element.a, element.b))) return null;
    return PuzzleMove<StickCountsState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final index = _index(element.a, element.b);
    final puzzle = state.puzzle;
    if (puzzle.isBlock(index)) {
      final clue = puzzle.blackClues[index];
      return clue == null
          ? 'black block'
          : 'black block, $clue stick ends point in';
    }
    final clue = puzzle.whiteClues[index];
    final mark = state.marks[index];
    final direction = switch (mark) {
      kStickHorizontal => 'horizontal stick',
      kStickVertical => 'vertical stick',
      _ => 'undecided',
    };
    return clue == null ? direction : '$direction, stick length $clue';
  }

  @override
  bool isFixed(ElementRef element) =>
      isCell(element) && state.puzzle.isBlock(_index(element.a, element.b));

  @override
  String get semanticsDetails =>
      'Lay a horizontal or vertical stick segment in every white cell. '
      'A number on a white cell is the length of its stick. '
      'A number on a black cell counts stick ends pointing into it. '
      'Tap a white cell to cycle horizontal, vertical, blank.';

  @override
  String? describeTap(ElementRef element) =>
      tapMove(element) == null ? null : 'cycle horizontal, vertical, blank';

  void _plank(
    PuzzleCanvas canvas,
    PuzzleMarks marks,
    Rect rect,
    int row,
    int col,
    int value,
  ) {
    final centre = rect.center;
    final Rect plank;
    if (value == kStickHorizontal) {
      final joinLeft = _sameMark(row, col - 1, value);
      final joinRight = _sameMark(row, col + 1, value);
      plank = Rect.fromLTRB(
        joinLeft
            ? rect.left - rect.width * 0.06
            : rect.left + rect.width * 0.06,
        centre.dy - rect.height * 0.27,
        joinRight
            ? rect.right + rect.width * 0.06
            : rect.right - rect.width * 0.06,
        centre.dy + rect.height * 0.27,
      );
    } else {
      final joinUp = _sameMark(row - 1, col, value);
      final joinDown = _sameMark(row + 1, col, value);
      plank = Rect.fromLTRB(
        centre.dx - rect.width * 0.27,
        joinUp
            ? rect.top - rect.height * 0.06
            : rect.top + rect.height * 0.06,
        centre.dx + rect.width * 0.27,
        joinDown
            ? rect.bottom + rect.height * 0.06
            : rect.bottom - rect.height * 0.06,
      );
    }
    canvas.cell(plank, fill: marks.color(MarkRole.primary), radius: 6);
  }

  @override
  void paintCell(
    PuzzleCanvas canvas,
    StickCountsState state,
    int row,
    int col,
  ) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final cell = _index(row, col);
    final rect = cellRect(row, col);
    final puzzle = state.puzzle;
    final hinted = state.hintCell == cell;

    if (puzzle.isBlock(cell)) {
      final join = <MarkSide>{
        if (_isBlock(row - 1, col)) MarkSide.up,
        if (_isBlock(row + 1, col)) MarkSide.down,
        if (_isBlock(row, col - 1)) MarkSide.left,
        if (_isBlock(row, col + 1)) MarkSide.right,
      };
      marks.block(rect, role: MarkRole.structure, inset: 0.04, join: join);
      final clue = puzzle.blackClues[cell];
      if (clue != null) {
        final broken = puzzle.isClueBroken(state.marks, cell);
        final satisfied = puzzle.isBlackClueSatisfied(state.marks, cell);
        // Inverted on the block: the surface colour is the light side of
        // the palette in light theme and stays readable on the grey
        // structure block in dark theme.
        final base = broken ? canvas.palette.error : canvas.palette.surface;
        canvas.text(
          '$clue',
          rect,
          color: satisfied && !broken
              ? base.withValues(alpha: 0.45)
              : base,
          fontSize: canvas.fontSizeForSquare(rect, 0.42),
          weight: FontWeight.w900,
        );
      }
      if (hinted) marks.hint(rect);
      return;
    }

    marks.tile(
      rect,
      fill: canvas.palette.surface,
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 6,
    );
    final value = state.marks[cell];
    if (value != kStickUnknown) {
      _plank(canvas, marks, rect, row, col, value);
    }
    final clue = puzzle.whiteClues[cell];
    if (clue != null) {
      final broken = puzzle.isClueBroken(state.marks, cell);
      final satisfied = puzzle.isWhiteClueSatisfied(state.marks, cell);
      // Ink on the pale tile before the cell is decided, inverted on the
      // plank after, so the length number is readable in both states.
      final base = broken
          ? canvas.palette.error
          : value == kStickUnknown
              ? canvas.palette.ink
              : canvas.palette.surface;
      canvas.text(
        '$clue',
        rect,
        color: satisfied && !broken ? base.withValues(alpha: 0.45) : base,
        fontSize: canvas.fontSizeForSquare(rect, 0.42),
        weight: FontWeight.w900,
      );
    }
    if (hinted) marks.hint(rect);
  }
}
