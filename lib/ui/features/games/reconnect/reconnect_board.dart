import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'reconnect_engine.dart';
import 'reconnect_provider.dart';

/// Reconnect on the board contract.
///
/// A tile is drawn as wires from the cell centre to each stub edge, with
/// a node dot in the middle: a network diagram, not plumbing. Tiles
/// joined to the centre tile through matched stubs are powered and take
/// the primary role; the rest stay structure grey, so the lit region
/// growing across the board is the progress meter. The centre tile
/// carries a ring so the source of the power is never in doubt.
///
/// Input is tap to rotate, in the direction the screen control chose.
/// The board contract has no long press, so counterclockwise is that
/// second control, not a hidden gesture.
class ReconnectBoard extends GridBoard<ReconnectState> {
  ReconnectBoard({required this.state});

  @override
  final ReconnectState state;

  final ReconnectEngine _engine = const ReconnectEngine();

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get gapFraction => 0.08;

  @override
  List<ElementRef> get celebrationElements => [
        for (var cell = 0; cell < state.puzzle.cellCount; cell++)
          ElementRef(GridBoard.cellKind, cell ~/ cols, cell % cols),
      ];

  int _index(ElementRef element) => element.a * cols + element.b;

  @override
  List<PuzzleMove<ReconnectState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    return [
      PuzzleMove<ReconnectState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<ReconnectState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<ReconnectState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final cell = _index(element);
    final stubs = reconnectStubCount(
      state.puzzle.maskAt(cell, state.rotations[cell]),
    );
    final powered = _engine
        .connectedCells(_engine.masksFor(state.puzzle, state.rotations))
        .contains(cell);
    if (cell == kReconnectCenter) return 'centre tile, $stubs wires';
    return powered ? 'powered tile, $stubs wires' : 'tile, $stubs wires';
  }

  @override
  String get semanticsDetails =>
      'Rotate tiles so every wire joins one network. '
      'Tiles lit from the centre are connected.';

  @override
  String? describeTap(ElementRef element) =>
      tapMove(element) == null ? null : 'rotate tile';

  void _wire(
    PuzzleCanvas canvas,
    Rect rect,
    int dir,
    Color color,
    double width,
  ) {
    final centre = rect.center;
    final end = switch (dir) {
      kReconnectNorth => Offset(centre.dx, rect.top - rect.height * 0.08),
      kReconnectEast => Offset(rect.right + rect.width * 0.08, centre.dy),
      kReconnectSouth => Offset(centre.dx, rect.bottom + rect.height * 0.08),
      _ => Offset(rect.left - rect.width * 0.08, centre.dy),
    };
    canvas.line(centre, end, color: color, width: width);
  }

  @override
  void paintCell(PuzzleCanvas canvas, ReconnectState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final cell = row * cols + col;
    final rect = cellRect(row, col);
    final mask = state.puzzle.maskAt(cell, state.rotations[cell]);
    final powered = _engine
        .connectedCells(_engine.masksFor(state.puzzle, state.rotations))
        .contains(cell);
    final color = powered ? canvas.palette.primary : canvas.palette.structure;

    marks.tile(
      rect,
      fill: powered
          ? marks.wash(MarkRole.primary, 0.14)
          : canvas.palette.surface,
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 6,
    );

    final width = rect.width * canvas.size.width * 0.20;
    for (var dir = 0; dir < 4; dir++) {
      if (mask & (1 << dir) != 0) _wire(canvas, rect, dir, color, width);
    }
    canvas.dot(rect.center, canvas.radiusFor(rect, 0.13), color: color);
    if (cell == kReconnectCenter) {
      marks.ringMark(rect, role: MarkRole.primary, size: 0.52, weight: 2.2);
    }
    if (cell == state.hintCell) marks.hint(rect);
  }
}
