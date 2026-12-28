import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'push_boxes_engine.dart';
import 'push_boxes_provider.dart';

/// Push Boxes on the board contract.
///
/// Walls are solid structure blocks, the floor is plain tile, a target is a
/// success ring the box covers when it gets home. A box is a primary block
/// with a cross brace, success once home, and error with a cross the moment
/// it sits in a proven dead place, so the warning on screen and the box
/// itself say the same thing. The player is an ink disc.
///
/// Input is what the contract supports: tap a cell next to the player to
/// step or push that way, or drag the player one cell. There is no
/// tap-to-walk across the room; where the player stands is the puzzle.
class PushBoxesBoard extends GridBoard<PushBoxesState> {
  PushBoxesBoard({required this.state});

  @override
  final PushBoxesState state;

  final PushBoxesEngine _engine = const PushBoxesEngine();

  late final Set<int> _dead = state.deadBoxes;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get gapFraction => 0.05;

  int _index(ElementRef element) => element.a * cols + element.b;

  /// Direction from the player to [cell] when they are neighbours.
  int? _dirTo(int cell) {
    for (var dir = 0; dir < 4; dir++) {
      if (_engine.step(state.player, dir) == cell) return dir;
    }
    return null;
  }

  bool _canMove(int dir) =>
      _engine.move(state.puzzle, state.player, state.boxes, dir) != null;

  @override
  List<PuzzleMove<PushBoxesState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    if (_index(element) != state.player) return const [];
    final moves = <PuzzleMove<PushBoxesState>>[];
    for (var dir = 0; dir < 4; dir++) {
      final next = _engine.step(state.player, dir);
      if (next == null || !_canMove(dir)) continue;
      moves.add(
        PuzzleMove<PushBoxesState>(
          kind: MoveKind.place,
          source: element,
          target: cell(next ~/ cols, next % cols),
          apply: (current) => current,
        ),
      );
    }
    return moves;
  }

  @override
  PuzzleMove<PushBoxesState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    final dir = _dirTo(_index(element));
    if (dir == null || !_canMove(dir)) return null;
    return PuzzleMove<PushBoxesState>(
      kind: MoveKind.place,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final index = _index(element);
    final puzzle = state.puzzle;
    if (index == state.player) return 'player';
    if (state.boxes.contains(index)) {
      if (_dead.contains(index)) {
        return 'box stuck, this room cannot be finished from here';
      }
      return puzzle.goals.contains(index) ? 'box home' : 'box';
    }
    if (puzzle.walls.contains(index)) return 'wall';
    if (puzzle.goals.contains(index)) return 'target square';
    return null;
  }

  @override
  bool isFixed(ElementRef element) =>
      isCell(element) && state.puzzle.walls.contains(_index(element));

  @override
  String get semanticsDetails {
    final puzzle = state.puzzle;
    final dead = state.isDead
        ? ' Warning: a box is stuck and this room cannot be finished '
            'from here. Undo or restart.'
        : '';
    return 'Push every box onto a target square. Push only, never pull. '
        '${state.boxesHome} of ${puzzle.boxCount} boxes home, '
        '${state.pushes} pushes, par ${puzzle.par}.$dead';
  }

  @override
  String? describeTap(ElementRef element) {
    if (tapMove(element) == null) return null;
    return state.boxes.contains(_index(element)) ? 'push box' : 'step';
  }

  @override
  void paintCell(PuzzleCanvas canvas, PushBoxesState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.96);
    final index = row * cols + col;
    final rect = cellRect(row, col);
    final puzzle = state.puzzle;

    if (puzzle.walls.contains(index)) {
      marks.block(rect, role: MarkRole.structure, inset: 0.02);
      return;
    }

    marks.tile(
      rect,
      fill: canvas.palette.surface,
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 6,
    );

    if (puzzle.goals.contains(index) && !state.boxes.contains(index)) {
      marks.ringMark(rect, role: MarkRole.success, size: 0.52, weight: 2.6);
      marks.dotMark(rect, role: MarkRole.success, size: 0.16);
    }

    if (state.boxes.contains(index)) {
      final dead = _dead.contains(index);
      final home = puzzle.goals.contains(index);
      marks.block(
        rect,
        role: dead
            ? MarkRole.error
            : home
                ? MarkRole.success
                : MarkRole.primary,
        inset: 0.10,
      );
      // Cross brace, so a box reads as a crate and not a filled cell.
      final inner = Rect.fromCenter(
        center: rect.center,
        width: rect.width * 0.56,
        height: rect.height * 0.56,
      );
      canvas.line(
        inner.topLeft,
        inner.bottomRight,
        color: canvas.palette.surface.withValues(alpha: 0.75),
        width: 2.0,
      );
      canvas.line(
        inner.topRight,
        inner.bottomLeft,
        color: canvas.palette.surface.withValues(alpha: 0.75),
        width: 2.0,
      );
      if (index == state.hintBox) marks.hint(rect);
    }

    if (index == state.player) {
      canvas.dot(
        rect.center,
        canvas.radiusFor(rect, 0.30),
        color: canvas.palette.ink,
      );
      canvas.dot(
        rect.center,
        canvas.radiusFor(rect, 0.13),
        color: canvas.palette.surface,
      );
    }
  }
}
