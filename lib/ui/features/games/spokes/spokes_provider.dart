import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'spokes_engine.dart';

part 'spokes_provider.g.dart';

@immutable
class SpokesState extends PuzzleState {
  const SpokesState({
    required this.puzzle,
    required this.spokes,
    this.history = const [],
    this.selectedHub,
    this.hintEdge,
    this.isSolved = false,
  });

  final SpokesPuzzle puzzle;

  /// Edge indices of the spokes the player has placed.
  final Set<int> spokes;

  /// Past [spokes], oldest first, for undo.
  final List<Set<int>> history;

  /// The hub tapped first in a tap-tap move, drawn highlighted.
  final int? selectedHub;

  /// The edge the hint just added or removed, drawn highlighted.
  final int? hintEdge;

  final bool isSolved;

  int get rows => puzzle.rows;
  int get cols => puzzle.cols;

  /// Hubs already holding exactly their number, for the HUD.
  int get satisfiedHubs {
    final degrees = const SpokesEngine().degreesOf(spokes);
    var count = 0;
    for (var hub = 0; hub < puzzle.hubCount; hub++) {
      if (degrees[hub] == puzzle.degrees[hub]) count++;
    }
    return count;
  }

  SpokesState copyWith({
    Set<int>? spokes,
    List<Set<int>>? history,
    int? selectedHub,
    bool clearSelected = false,
    int? hintEdge,
    bool clearHint = false,
    bool? isSolved,
  }) {
    return SpokesState(
      puzzle: puzzle,
      spokes: spokes ?? this.spokes,
      history: history ?? this.history,
      selectedHub:
          clearSelected ? null : (selectedHub ?? this.selectedHub),
      hintEdge: clearHint ? null : (hintEdge ?? this.hintEdge),
      isSolved: isSolved ?? this.isSolved,
    );
  }
}

@riverpod
class SpokesNotifier extends _$SpokesNotifier {
  final SpokesEngine _engine = const SpokesEngine();

  @override
  SpokesState build() => _newPuzzle();

  SpokesState _newPuzzle() {
    return SpokesState(puzzle: _engine.generate(), spokes: const {});
  }

  void newGame() => state = _newPuzzle();

  /// Clears every spoke on the same board. Undoable, like any other move.
  void restart() {
    if (state.spokes.isEmpty && !state.isSolved) return;
    _apply(const {}, clearSelected: true);
  }

  /// Drag from one hub to a neighbouring hub: lay the spoke between them,
  /// or lift it if it is already down. Pairs without a socket dot and
  /// diagonals that would cross a placed diagonal do nothing.
  void drag(int from, int to) {
    if (state.isSolved) return;
    final edge = _engine.edgeBetween(from, to);
    if (edge == null) return;
    final next = _engine.toggle(state.puzzle, state.spokes, edge);
    if (next == null) return;
    _apply(next, clearSelected: true);
  }

  /// Tap-tap alternative to dragging, for players who cannot drag a
  /// diagonal reliably: tap a hub to select it, tap a neighbouring hub to
  /// lay or lift the spoke between them. Tapping the selected hub again,
  /// or a hub with no socket between, just moves the selection.
  void tapHub(int hub) {
    if (state.isSolved) return;
    final selected = state.selectedHub;
    if (selected != null && selected != hub) {
      final edge = _engine.edgeBetween(selected, hub);
      if (edge != null) {
        final next = _engine.toggle(state.puzzle, state.spokes, edge);
        if (next != null) {
          _apply(next, clearSelected: true);
          return;
        }
      }
    }
    state = state.copyWith(
      selectedHub: selected == hub ? null : hub,
      clearSelected: selected == hub,
      clearHint: true,
    );
  }

  void undo() {
    if (state.history.isEmpty) return;
    final spokes = state.history.last;
    final history = [...state.history]..removeLast();
    state = state.copyWith(
      spokes: spokes,
      history: history,
      clearSelected: true,
      clearHint: true,
      isSolved: _engine.isSolved(state.puzzle, spokes),
    );
  }

  /// Writes one correct spoke, or takes one wrong spoke back.
  ///
  /// It applies the move rather than outlining a hub, so the next hint is
  /// about a different spoke and hinting always makes progress.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.spokes);
    if (found == null) return;
    final next = _engine.toggle(state.puzzle, state.spokes, found.edge);
    if (next == null) return;
    _apply(next, clearSelected: true, hintEdge: found.edge);
  }

  /// Drops the answer. Provider only: no button ships this.
  void solve() {
    if (state.isSolved) return;
    _apply({...state.puzzle.solution}, clearSelected: true);
  }

  void _apply(
    Set<int> spokes, {
    bool clearSelected = false,
    int? hintEdge,
  }) {
    final history = [...state.history, state.spokes];
    state = state.copyWith(
      spokes: spokes,
      history:
          history.length > 200
              ? history.sublist(history.length - 200)
              : history,
      clearSelected: clearSelected,
      hintEdge: hintEdge,
      clearHint: hintEdge == null,
      isSolved: _engine.isSolved(state.puzzle, spokes),
    );
  }
}
