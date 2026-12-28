import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'palisade_engine.dart';

part 'palisade_provider.g.dart';

@immutable
class PalisadeState extends PuzzleState {
  const PalisadeState({
    required this.puzzle,
    required this.walls,
    required this.size,
    this.isSolved = false,
    this.hintEdge,
  });

  final PalisadePuzzle puzzle;

  /// Per internal edge, in puzzle edge order: true when the player has
  /// built a wall there. No wall is the open side of the toggle.
  final List<bool> walls;

  final PalisadeSize size;
  final bool isSolved;

  /// The edge the hint just proved and wrote.
  final int? hintEdge;

  int get rows => puzzle.rows;

  int get cols => puzzle.cols;

  int get wallsPlaced => walls.where((isWall) => isWall).length;

  /// Regions already closed at exactly five cells.
  int get closedRegions => puzzle.closedRegions(walls);

  PalisadeState copyWith({
    List<bool>? walls,
    bool? isSolved,
    int? hintEdge,
    bool clearHint = false,
  }) {
    return PalisadeState(
      puzzle: puzzle,
      walls: walls ?? this.walls,
      size: size,
      isSolved: isSolved ?? this.isSolved,
      hintEdge: clearHint ? null : (hintEdge ?? this.hintEdge),
    );
  }
}

@riverpod
class PalisadeNotifier extends _$PalisadeNotifier {
  final PalisadeEngine _engine = const PalisadeEngine();

  /// Walls before each change, oldest first. Undo, restart and solve
  /// all push here, so every move on the board is reversible.
  final List<List<bool>> _history = [];

  @override
  PalisadeState build() => _newPuzzle(PalisadeSize.small);

  PalisadeState _newPuzzle(PalisadeSize size) {
    final puzzle = _engine.generate(size);
    return PalisadeState(
      puzzle: puzzle,
      walls: List<bool>.filled(puzzle.edgeCount, false),
      size: size,
    );
  }

  bool get canUndo => _history.isNotEmpty;

  void newGame() {
    _history.clear();
    state = _newPuzzle(state.size);
  }

  void setSize(PalisadeSize size) {
    if (size == state.size) return;
    _history.clear();
    state = _newPuzzle(size);
  }

  void _pushHistory() {
    _history.add([...state.walls]);
    if (_history.length > 500) _history.removeAt(0);
  }

  void _apply(List<bool> walls, {int? hintEdge}) {
    state = state.copyWith(
      walls: walls,
      hintEdge: hintEdge,
      clearHint: hintEdge == null,
      isSolved: _engine.isSolved(state.puzzle, walls),
    );
  }

  /// Tap an edge to toggle its wall. The whole game is playable by
  /// tapping one edge at a time: no drag, no long press.
  void toggle(int edge) {
    if (state.isSolved) return;
    if (edge < 0 || edge >= state.puzzle.edgeCount) return;
    _pushHistory();
    final walls = [...state.walls];
    walls[edge] = !walls[edge];
    _apply(walls);
  }

  /// Same tap, under the name the board contract speaks.
  void tap(int edge) => toggle(edge);

  /// Writes one edge propagation has proved, wall or open. It applies
  /// the value rather than outlining the edge: an outline cannot say
  /// build or remove, and a second hint must be about a different edge.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.walls);
    if (found == null) return;
    _pushHistory();
    final walls = [...state.walls];
    walls[found.edge] = found.isWall;
    _apply(walls, hintEdge: found.edge);
  }

  /// Takes back the last change, including a restart or a solve.
  void undo() {
    if (_history.isEmpty) return;
    final walls = _history.removeLast();
    _apply(walls);
  }

  /// Same puzzle, no walls. Undo brings the old walls back.
  void restart() {
    if (state.walls.every((isWall) => !isWall)) return;
    _pushHistory();
    _apply(List<bool>.filled(state.puzzle.edgeCount, false));
  }

  /// Drops the answer.
  void solve() {
    if (state.isSolved) return;
    _pushHistory();
    _apply([...state.puzzle.solutionWalls]);
  }
}
