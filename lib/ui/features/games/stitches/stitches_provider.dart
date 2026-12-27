import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'stitches_engine.dart';

part 'stitches_provider.g.dart';

@immutable
class StitchesState extends PuzzleState {
  const StitchesState({
    required this.puzzle,
    required this.partner,
    required this.size,
    this.isSolved = false,
    this.selectedCell,
    this.hintEdge,
  });

  final StitchesPuzzle puzzle;

  /// Per cell: the other end of its stitch, or -1 when it holds no hole.
  /// One hole per cell is structural here, not a rule to police: a cell
  /// names at most one partner.
  final List<int> partner;

  final StitchesSize size;
  final bool isSolved;

  /// The empty cell a tap has picked up, waiting for its other end.
  /// Tap a neighbour to stitch, tap the cell again to put it down.
  final int? selectedCell;

  /// The stitch the hint just proved and placed.
  final StitchEdge? hintEdge;

  int get rows => puzzle.rows;

  int get cols => puzzle.cols;

  int get placed => puzzle.placedCount(partner);

  StitchesState copyWith({
    List<int>? partner,
    bool? isSolved,
    int? selectedCell,
    bool clearSelected = false,
    StitchEdge? hintEdge,
    bool clearHint = false,
  }) {
    return StitchesState(
      puzzle: puzzle,
      partner: partner ?? this.partner,
      size: size,
      isSolved: isSolved ?? this.isSolved,
      selectedCell:
          clearSelected ? null : (selectedCell ?? this.selectedCell),
      hintEdge: clearHint ? null : (hintEdge ?? this.hintEdge),
    );
  }
}

@riverpod
class StitchesNotifier extends _$StitchesNotifier {
  final StitchesEngine _engine = const StitchesEngine();

  /// Marks before each change, oldest first. Undo, restart and solve all
  /// push here, so every stitch on the board is reversible.
  final List<List<int>> _history = [];

  @override
  StitchesState build() => _newPuzzle(StitchesSize.small);

  StitchesState _newPuzzle(StitchesSize size) => StitchesState(
        puzzle: _engine.generate(size),
        partner: List<int>.filled(size.cellCount, -1),
        size: size,
      );

  bool get canUndo => _history.isNotEmpty;

  void newGame() {
    _history.clear();
    state = _newPuzzle(state.size);
  }

  void setSize(StitchesSize size) {
    if (size == state.size) return;
    _history.clear();
    state = _newPuzzle(size);
  }

  void _pushHistory() {
    _history.add([...state.partner]);
    if (_history.length > 500) _history.removeAt(0);
  }

  void _apply(List<int> partner, {StitchEdge? hintEdge}) {
    state = state.copyWith(
      partner: partner,
      hintEdge: hintEdge,
      clearHint: hintEdge == null,
      clearSelected: true,
      isSolved: _engine.isSolved(state.puzzle, partner),
    );
  }

  /// Drag one cell onto its neighbour: lay the stitch between them, or
  /// lift it when it is already there. A drag onto a cell that already
  /// holds a hole from another stitch does nothing, so a stitch is
  /// never silently stolen from its region pair.
  void drag(int from, int to) {
    if (state.isSolved) return;
    final next = _engine.toggle(state.puzzle, state.partner, from, to);
    if (next == null) return;
    _pushHistory();
    _apply(next);
  }

  /// The same stitch without the drag, for a player tapping two cells:
  /// tap an empty cell to pick it up, tap a neighbour to stitch, tap
  /// the picked cell again to put it down, tap a stitched cell to lift
  /// its stitch. Tapping a far empty cell moves the pick-up there.
  void tap(int cell) {
    if (state.isSolved) return;
    if (cell < 0 || cell >= state.puzzle.cellCount) return;
    final partner = state.partner[cell];
    if (partner != -1) {
      drag(cell, partner);
      return;
    }
    final selected = state.selectedCell;
    if (selected == null) {
      state = state.copyWith(selectedCell: cell, clearHint: true);
      return;
    }
    if (selected == cell) {
      state = state.copyWith(clearSelected: true);
      return;
    }
    if (state.puzzle.areNeighbours(selected, cell)) {
      drag(selected, cell);
      return;
    }
    state = state.copyWith(selectedCell: cell, clearHint: true);
  }

  /// Places one stitch propagation has proved. A wrong stitch holding
  /// one of its cells is lifted as part of the same move, so the hint
  /// always lands and undo takes the whole thing back. It applies the
  /// stitch rather than outlining the cells: an outline cannot say
  /// where the thread goes, and a second hint must be a different one.
  void hint() {
    if (state.isSolved) return;
    final edge = _engine.hint(state.puzzle, state.partner);
    if (edge == null) return;
    _pushHistory();
    final partner = [...state.partner];
    for (final cell in [edge.a, edge.b]) {
      final other = partner[cell];
      if (other != -1) partner[other] = -1;
      partner[cell] = -1;
    }
    partner[edge.a] = edge.b;
    partner[edge.b] = edge.a;
    _apply(partner, hintEdge: edge);
  }

  /// Takes back the last change, including a restart or a solve.
  void undo() {
    if (_history.isEmpty) return;
    final partner = _history.removeLast();
    _apply(partner);
  }

  /// Same puzzle, no stitches. Undo brings the old stitches back.
  void restart() {
    if (state.partner.every((other) => other == -1)) return;
    _pushHistory();
    _apply(List<int>.filled(state.puzzle.cellCount, -1));
  }

  /// Drops the answer.
  void solve() {
    if (state.isSolved) return;
    _pushHistory();
    _apply(state.puzzle.solutionPartner);
  }
}
