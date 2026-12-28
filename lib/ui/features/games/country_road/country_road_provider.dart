import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'country_road_engine.dart';

part 'country_road_provider.g.dart';

@immutable
class CountryRoadState extends PuzzleState {
  const CountryRoadState({
    required this.puzzle,
    required this.pieces,
    this.history = const [],
    this.isSolved = false,
    this.hintCell,
  });

  final CountryRoadPuzzle puzzle;

  /// Per cell: [kCountryRoadUntouched], [kCountryRoadUnused], or a
  /// link mask. Untouched is its own state, not an unused mark and not
  /// empty loop.
  final List<int> pieces;

  /// Earlier piece layouts, oldest first, for undo.
  final List<List<int>> history;

  final bool isSolved;

  /// The cell the hint segment starts from.
  final int? hintCell;

  int get rows => puzzle.rows;
  int get cols => puzzle.cols;

  /// Loop cells laid so far.
  int get laid => pieces.where((piece) => piece > 0).length;

  bool get canUndo => history.isNotEmpty;

  CountryRoadState copyWith({
    List<int>? pieces,
    List<List<int>>? history,
    bool? isSolved,
    int? hintCell,
    bool clearHint = false,
  }) {
    return CountryRoadState(
      puzzle: puzzle,
      pieces: pieces ?? this.pieces,
      history: history ?? this.history,
      isSolved: isSolved ?? this.isSolved,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
    );
  }
}

@riverpod
class CountryRoadNotifier extends _$CountryRoadNotifier {
  final CountryRoadEngine _engine = const CountryRoadEngine();

  @override
  CountryRoadState build() => _newPuzzle();

  CountryRoadState _newPuzzle() {
    final puzzle = _engine.generate();
    return CountryRoadState(
      puzzle: puzzle,
      pieces: List<int>.filled(puzzle.cellCount, kCountryRoadUntouched),
    );
  }

  void newGame() => state = _newPuzzle();

  /// Back to the dealt board, nothing laid. Restart is not a new deal,
  /// and undo history does not survive it.
  void restart() {
    state = CountryRoadState(
      puzzle: state.puzzle,
      pieces:
          List<int>.filled(state.puzzle.cellCount, kCountryRoadUntouched),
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

  /// Drag from one cell to a neighbour: lay or lift the segment
  /// between them. The board contract resolves one drag to one target
  /// cell, so the loop is drawn segment by segment; see the engine
  /// header.
  void draw(int from, int to) {
    if (state.isSolved) return;
    final next = _engine.applyDraw(state.puzzle, state.pieces, from, to);
    if (next == null) return;
    _commit(next);
  }

  /// Tap: unused mark on, unused mark off, or erase a laid piece.
  void tap(int cell) {
    if (state.isSolved) return;
    final next = _engine.applyTap(state.puzzle, state.pieces, cell);
    if (next == null) return;
    _commit(next);
  }

  /// Lays one segment the proved answer holds, or lifts one it does
  /// not.
  ///
  /// It applies the segment rather than outlining a cell: an outline
  /// cannot say which segment belongs there, and a second hint must be
  /// about a different segment, not the same outline again.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.pieces);
    if (found == null) return;
    _commit(
      _engine.applyHint(state.puzzle, state.pieces, found),
      hintCell: found.from,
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
