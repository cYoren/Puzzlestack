import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'spokes_engine.dart';
import 'spokes_provider.dart';

/// Spokes on the board contract.
///
/// Hubs sit at cell centres with their number inside a disc. A socket is a
/// small muted dot at the midpoint of a pair that may be joined, so the
/// givens read as faint dotted wiring and a placed spoke, drawn hub to hub
/// in the primary role, stands out against them. The number turns success
/// when the hub holds exactly its count and error when it holds too many.
///
/// Input is what the contract supports: a drag from a hub to a neighbouring
/// hub lays or lifts that one spoke, and tap-tap does the same for players
/// who cannot drag a diagonal. Socket dots are never tap targets; at 5x5
/// the hub spacing is about 64dp and the dots are far under the tap floor.
class SpokesBoard extends GridBoard<SpokesState> {
  SpokesBoard({required this.state});

  @override
  final SpokesState state;

  final SpokesEngine _engine = const SpokesEngine();

  late final List<int> _degrees = _engine.degreesOf(state.spokes);

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get margin => 0.03;

  @override
  double get gapFraction => 0.04;

  int _index(ElementRef element) => element.a * cols + element.b;

  Offset _hubCentre(int hub) => cellCenter(hub ~/ cols, hub % cols);

  @override
  List<PuzzleMove<SpokesState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    final from = _index(element);
    final moves = <PuzzleMove<SpokesState>>[];
    for (final edge in SpokesEngine.incident[from]) {
      if (_engine.toggle(state.puzzle, state.spokes, edge) == null) {
        continue;
      }
      final pair = SpokesEngine.edges[edge];
      final to = pair.a == from ? pair.b : pair.a;
      moves.add(
        PuzzleMove<SpokesState>(
          kind: MoveKind.toggle,
          source: element,
          target: cell(to ~/ cols, to % cols),
          apply: (current) => current,
        ),
      );
    }
    return moves;
  }

  @override
  PuzzleMove<SpokesState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<SpokesState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final hub = _index(element);
    final have = _degrees[hub];
    return 'hub needs ${state.puzzle.degrees[hub]} spokes, has $have';
  }

  @override
  String get semanticsDetails =>
      'Drag from a hub to a neighbouring hub to lay or lift a spoke. '
      'Spokes only join pairs marked with a socket dot, diagonals never '
      'cross, every hub must end with exactly its number of spokes, and '
      'all hubs form one connected network.';

  @override
  String? describeTap(ElementRef element) =>
      tapMove(element) == null ? null : 'select hub, then tap a neighbour';

  void _paintTile(PuzzleCanvas canvas, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.98);
    marks.tile(
      cellRect(row, col),
      fill: canvas.palette.surface,
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 6,
    );
  }

  void _paintHub(PuzzleCanvas canvas, SpokesState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.98);
    final hub = row * cols + col;
    final rect = cellRect(row, col);
    final have = _degrees[hub];
    final need = state.puzzle.degrees[hub];
    canvas.dot(
      rect.center,
      canvas.radiusFor(rect, 0.30),
      color: canvas.palette.surface,
    );
    canvas.ring(
      rect.center,
      canvas.radiusFor(rect, 0.30),
      color: hub == state.selectedHub
          ? canvas.palette.primary
          : canvas.palette.structure,
      width: hub == state.selectedHub ? 3.0 : 1.8,
    );
    marks.label(
      rect,
      '$need',
      role: have == need
          ? MarkRole.success
          : have > need
              ? MarkRole.error
              : MarkRole.ink,
      fraction: 0.42,
      weight: FontWeight.w900,
    );
  }

  @override
  void paintCell(PuzzleCanvas canvas, SpokesState state, int row, int col) {
    _paintTile(canvas, row, col);
    _paintHub(canvas, state, row, col);
  }

  @override
  void paint(PuzzleCanvas canvas, SpokesState state) {
    canvas.bed();
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        _paintTile(canvas, row, col);
      }
    }
    final unit = cellRect(0, 0);
    // Socket dots first: the faint wiring a spoke may follow.
    for (final edge in state.puzzle.sockets) {
      if (state.spokes.contains(edge)) continue;
      final pair = SpokesEngine.edges[edge];
      final mid = (_hubCentre(pair.a) + _hubCentre(pair.b)) / 2;
      canvas.dot(
        mid,
        canvas.radiusFor(unit, 0.05),
        color: canvas.palette.muted,
      );
    }
    // Placed spokes hub to hub; the hinted one takes the error role the
    // house hint mark uses, so the eye lands on what just changed.
    for (final edge in state.spokes) {
      final pair = SpokesEngine.edges[edge];
      canvas.line(
        _hubCentre(pair.a),
        _hubCentre(pair.b),
        color: edge == state.hintEdge
            ? canvas.palette.error
            : canvas.palette.primary,
        width: unit.width * canvas.size.width * 0.09,
      );
    }
    if (state.hintEdge != null && !state.spokes.contains(state.hintEdge)) {
      // The hint lifted a wrong spoke: ring the empty socket it left.
      final pair = SpokesEngine.edges[state.hintEdge!];
      final mid = (_hubCentre(pair.a) + _hubCentre(pair.b)) / 2;
      canvas.ring(
        mid,
        canvas.radiusFor(unit, 0.16),
        color: canvas.palette.error,
        width: 2.5,
      );
    }
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        if (canvas.isHidden(cell(row, col))) continue;
        _paintHub(canvas, state, row, col);
      }
    }
  }
}
