import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'tracks_engine.dart';

part 'tracks_provider.g.dart';

@immutable
class TracksState extends PuzzleState {
  const TracksState({
    required this.puzzle,
    required this.pieces,
    this.history = const [],
    this.isSolved = false,
    this.hintCell,
  });

  final TracksPuzzle puzzle;

  /// Per cell: [kTracksUntouched], [kTracksBlank], or a link mask.
  /// Untouched is its own state, not a blank mark and not empty track.
  final List<int> pieces;

  /// Earlier piece layouts, oldest first, for undo.
  final List<List<int>> history;

  final bool isSolved;

  /// The cell the hint just proved and wrote.
  final int? hintCell;

  int get rows => puzzle.rows;
  int get cols => puzzle.cols;

  /// Track cells laid so far, givens included.
  int get laid => pieces.where((piece) => piece > 0).length;

  bool get canUndo => history.isNotEmpty;

  TracksState copyWith({
    List<int>? pieces,
    List<List<int>>? history,
    bool? isSolved,
    int? hintCell,
    bool clearHint = false,
  }) {
    return TracksState(
      puzzle: puzzle,
      pieces: pieces ?? this.pieces,
      history: history ?? this.history,
      isSolved: isSolved ?? this.isSolved,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
    );
  }
}

@riverpod
class TracksNotifier extends _$TracksNotifier {
  final TracksEngine _engine = const TracksEngine();

  @override
  TracksState build() => _newPuzzle();

  TracksState _newPuzzle() {
    final puzzle = _engine.generate();
    return TracksState(puzzle: puzzle, pieces: puzzle.initialPieces());
  }

  void newGame() => state = _newPuzzle();

  /// Back to the dealt board: givens laid, everything else untouched.
  /// Restart is not a new deal, and undo history does not survive it.
  void restart() {
    state = TracksState(
      puzzle: state.puzzle,
      pieces: state.puzzle.initialPieces(),
    );
  }

  void undo() {
    if (state.history.isEmpty) return;
    final pieces = state.history.last;
    state = state.copyWith(
      pieces: pieces,
      history: state.history.sublist(0, state.history.length - 1),
      isSolved: _engine.isSolved(state.puzzle, pieces),
      clearHint: true,
    );
  }

  void _commit(List<int> pieces, {int? hintCell}) {
    final history = [...state.history, state.pieces];
    state = state.copyWith(
      pieces: pieces,
      history: history.length > 200
          ? history.sublist(history.length - 200)
          : history,
      isSolved: _engine.isSolved(state.puzzle, pieces),
      hintCell: hintCell,
      clearHint: hintCell == null,
    );
  }

  /// Drag from one cell to a neighbour: lay or lift the link between
  /// them. The board contract resolves one drag to one target cell, so
  /// the track is drawn segment by segment; see the engine header.
  void draw(int from, int to) {
    if (state.isSolved) return;
    final next = _engine.applyDraw(state.puzzle, state.pieces, from, to);
    if (next == null) return;
    _commit(next);
  }

  /// Tap: blank mark on, blank mark off, or erase a laid piece.
  void tap(int cell) {
    if (state.isSolved) return;
    final next = _engine.applyTap(state.puzzle, state.pieces, cell);
    if (next == null) return;
    _commit(next);
  }

  /// Writes one piece the clues prove, reciprocal links included.
  ///
  /// It applies the piece rather than outlining the cell: an outline
  /// cannot say which shape belongs there, and a second hint must be
  /// about a different cell, not the same outline again.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.pieces);
    if (found == null) return;
    _commit(
      _engine.applyHint(state.puzzle, state.pieces, found),
      hintCell: found.cell,
    );
  }

  /// Drops the answer. Provider only: no button ships this, because a
  /// solve button next to the hint would make the completion dialog a
  /// formality. Undo still works after it.
  void solve() {
    if (state.isSolved) return;
    _commit(_engine.solvedPieces(state.puzzle));
  }
}
