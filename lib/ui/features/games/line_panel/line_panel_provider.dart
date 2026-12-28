import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'line_panel_engine.dart';

part 'line_panel_provider.g.dart';

@immutable
class LinePanelState extends PuzzleState {
  const LinePanelState({
    required this.puzzle,
    required this.drawn,
    this.history = const [],
    this.hintEdge,
    this.isSolved = false,
  });

  final LinePanelPuzzle puzzle;

  /// Edge ids the player has drawn. Broken edges are never in here:
  /// the notifier refuses them, so this set is always drawable.
  final Set<int> drawn;

  /// Past [drawn] sets, oldest first, for undo.
  final List<Set<int>> history;

  /// The edge the hint just drew or erased.
  final int? hintEdge;

  final bool isSolved;

  int get visitedDots =>
      const LinePanelEngine().visitedDots(puzzle, drawn);

  int get totalDots => puzzle.dots.length;

  LinePanelState copyWith({
    Set<int>? drawn,
    List<Set<int>>? history,
    int? hintEdge,
    bool clearHint = false,
    bool? isSolved,
  }) {
    return LinePanelState(
      puzzle: puzzle,
      drawn: drawn ?? this.drawn,
      history: history ?? this.history,
      hintEdge: clearHint ? null : (hintEdge ?? this.hintEdge),
      isSolved: isSolved ?? this.isSolved,
    );
  }
}

@riverpod
class LinePanelNotifier extends _$LinePanelNotifier {
  final LinePanelEngine _engine = const LinePanelEngine();

  @override
  LinePanelState build() => _newPuzzle();

  LinePanelState _newPuzzle() {
    return LinePanelState(puzzle: _engine.generate(), drawn: const {});
  }

  void newGame() => state = _newPuzzle();

  /// Clears the drawn path on the same panel. Undoable, like any other
  /// move, so restart is never a trap.
  void restart() {
    if (state.drawn.isEmpty && !state.isSolved) return;
    _apply(const {});
  }

  /// Tap an edge to draw it, tap it again to erase it. Broken edges
  /// refuse: they are missing, not merely undrawn. Dragging from one
  /// vertex to its neighbour lands here too, through [toggleVertices],
  /// so the path is drawn segment by segment with no unwinnable state.
  void toggleEdge(int edge) {
    if (state.isSolved) return;
    if (state.puzzle.isBroken(edge)) return;
    final drawn = {...state.drawn};
    if (!drawn.remove(edge)) drawn.add(edge);
    _apply(drawn);
  }

  /// Drag from vertex [a] to neighbouring vertex [b]: toggle the edge
  /// between them. Non-neighbours and broken edges change nothing.
  void toggleVertices(int a, int b) {
    final rowStep = (a ~/ LinePanelEngine.vertices) -
        (b ~/ LinePanelEngine.vertices);
    final colStep =
        (a % LinePanelEngine.vertices) - (b % LinePanelEngine.vertices);
    if (rowStep.abs() + colStep.abs() != 1) return;
    toggleEdge(LinePanelEngine.edgeId(a, b));
  }

  void undo() {
    if (state.history.isEmpty) return;
    final drawn = state.history.last;
    final history = [...state.history]..removeLast();
    state = state.copyWith(
      drawn: drawn,
      history: history,
      clearHint: true,
      isSolved: _engine.isSolved(state.puzzle, drawn),
    );
  }

  /// Draws one correct edge, the first solution edge not yet drawn, so
  /// the next hint is a different edge and hinting always makes
  /// progress. When the whole answer is drawn but extra edges spoil
  /// it, the hint erases one of those instead.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.drawn);
    if (found == null) return;
    final drawn = {...state.drawn};
    if (found.add) {
      drawn.add(found.edge);
    } else {
      drawn.remove(found.edge);
    }
    _apply(drawn, hintEdge: found.edge);
  }

  /// Drops the answer. Provider only: no button ships this, because a
  /// solve button next to the hint would make the completion dialog a
  /// formality. Undo still works after it.
  void solve() {
    if (state.isSolved) return;
    _apply(state.puzzle.solution.toSet());
  }

  void _apply(Set<int> drawn, {int? hintEdge}) {
    final history = [...state.history, state.drawn];
    state = state.copyWith(
      drawn: drawn,
      history: history.length > 200
          ? history.sublist(history.length - 200)
          : history,
      hintEdge: hintEdge,
      clearHint: hintEdge == null,
      isSolved: _engine.isSolved(state.puzzle, drawn),
    );
  }
}
