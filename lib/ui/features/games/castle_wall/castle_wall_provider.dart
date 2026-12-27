import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'castle_wall_engine.dart';

part 'castle_wall_provider.g.dart';

@immutable
class CastleWallState extends PuzzleState {
  const CastleWallState({
    required this.puzzle,
    required this.edges,
    required this.marks,
    this.history = const [],
    this.isSolved = false,
    this.hintEdge,
  });

  final CastleWallPuzzle puzzle;

  /// Per segment: drawn or not. Segments touching a clue cell are
  /// always false, the loop never enters a clue.
  final List<bool> edges;

  /// Per cell inside/outside note: [kCastleWallUnmarked],
  /// [kCastleWallInside] or [kCastleWallOutside]. Notes only, the win
  /// is judged on the wall.
  final List<int> marks;

  /// Earlier wall and note layouts, oldest first, for undo.
  final List<({List<bool> edges, List<int> marks})> history;

  final bool isSolved;

  /// The segment the hint just proved and wrote.
  final int? hintEdge;

  int get rows => puzzle.rows;
  int get cols => puzzle.cols;

  /// Wall segments drawn so far.
  int get laid => edges.where((edge) => edge).length;

  bool get canUndo => history.isNotEmpty;

  CastleWallState copyWith({
    List<bool>? edges,
    List<int>? marks,
    List<({List<bool> edges, List<int> marks})>? history,
    bool? isSolved,
    int? hintEdge,
    bool clearHint = false,
  }) {
    return CastleWallState(
      puzzle: puzzle,
      edges: edges ?? this.edges,
      marks: marks ?? this.marks,
      history: history ?? this.history,
      isSolved: isSolved ?? this.isSolved,
      hintEdge: clearHint ? null : (hintEdge ?? this.hintEdge),
    );
  }
}

@riverpod
class CastleWallNotifier extends _$CastleWallNotifier {
  final CastleWallEngine _engine = const CastleWallEngine();

  @override
  CastleWallState build() => _newPuzzle();

  CastleWallState _newPuzzle() {
    final puzzle = _engine.generate();
    return CastleWallState(
      puzzle: puzzle,
      edges: puzzle.initialEdges(),
      marks: puzzle.initialMarks(),
    );
  }

  void newGame() => state = _newPuzzle();

  /// Back to the dealt board: no wall, no notes. Restart is not a new
  /// deal, and undo history does not survive it.
  void restart() {
    state = CastleWallState(
      puzzle: state.puzzle,
      edges: state.puzzle.initialEdges(),
      marks: state.puzzle.initialMarks(),
    );
  }

  void undo() {
    if (state.history.isEmpty) return;
    final last = state.history.last;
    state = state.copyWith(
      edges: last.edges,
      marks: last.marks,
      history: state.history.sublist(0, state.history.length - 1),
      isSolved: _engine.isSolved(state.puzzle, last.edges),
      clearHint: true,
    );
  }

  void _commit({
    List<bool>? edges,
    List<int>? marks,
    int? hintEdge,
  }) {
    final nextEdges = edges ?? state.edges;
    final history = [
      ...state.history,
      (edges: state.edges, marks: state.marks),
    ];
    state = state.copyWith(
      edges: nextEdges,
      marks: marks ?? state.marks,
      history: history.length > 200
          ? history.sublist(history.length - 200)
          : history,
      isSolved: _engine.isSolved(state.puzzle, nextEdges),
      hintEdge: hintEdge,
      clearHint: hintEdge == null,
    );
  }

  /// Tap a segment: lay it, or lift it. Segments touching a clue cell
  /// and third segments at a cell are refused by the engine.
  void toggleEdge(int edge) {
    if (state.isSolved) return;
    final next = _engine.applyToggleEdge(state.puzzle, state.edges, edge);
    if (next == null) return;
    _commit(edges: next);
  }

  /// Drag from one cell to a neighbour: toggle the segment between
  /// them. The board contract resolves one drag to one target cell, so
  /// the wall is drawn segment by segment; tapping the segment itself
  /// does the same thing without the drag.
  void draw(int from, int to) {
    if (state.isSolved) return;
    final next = _engine.applyDraw(state.puzzle, state.edges, from, to);
    if (next == null) return;
    _commit(edges: next);
  }

  /// Tap a cell centre: cycle the inside/outside note.
  void tapCell(int cell) {
    if (state.isSolved) return;
    final next = _engine.applyTapCell(state.puzzle, state.marks, cell);
    if (next == null) return;
    _commit(marks: next);
  }

  /// Writes one segment the clues prove: draws a proved segment, or
  /// lifts a drawn segment propagation proves empty.
  ///
  /// It applies the segment rather than outlining it: an outline
  /// cannot say draw or lift, and a second hint must be about a
  /// different segment, not the same outline again.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.edges);
    if (found == null) return;
    _commit(
      edges: _engine.applyHint(state.edges, found),
      hintEdge: found.edge,
    );
  }

  /// Drops the answer. Provider only: no button ships this, because a
  /// solve button next to the hint would make the completion dialog a
  /// formality. Undo still works after it.
  void solve() {
    if (state.isSolved) return;
    _commit(edges: _engine.solvedEdges(state.puzzle));
  }
}
