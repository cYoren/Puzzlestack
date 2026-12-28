import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'subsets_engine.dart';

part 'subsets_provider.g.dart';

@immutable
class SubsetsState extends PuzzleState {
  const SubsetsState({
    required this.puzzle,
    required this.entries,
    this.history = const [],
    this.focusedCell,
    this.hintCell,
    this.isSolved = false,
  });

  final SubsetsPuzzle puzzle;

  /// Per cell set mask, or [kSubsetsUnset] while undecided. The empty
  /// set is mask 0, a decided entry, never the same as unset.
  final List<int> entries;

  /// Past [entries], oldest first, for undo.
  final List<List<int>> history;

  /// The cell the letter row edits. Tapping a cell moves focus; the
  /// letter chips below the board toggle letters in this cell, which
  /// keeps every tap target full size where in-cell letter targets
  /// would be about 40dp.
  final int? focusedCell;

  /// The cell the hint just proved and filled.
  final int? hintCell;

  final bool isSolved;

  int get rows => puzzle.rows;
  int get cols => puzzle.cols;

  bool get canUndo => history.isNotEmpty;

  int get decided =>
      entries.where((entry) => entry != kSubsetsUnset).length;

  SubsetsState copyWith({
    List<int>? entries,
    List<List<int>>? history,
    int? focusedCell,
    bool clearFocus = false,
    int? hintCell,
    bool clearHint = false,
    bool? isSolved,
  }) {
    return SubsetsState(
      puzzle: puzzle,
      entries: entries ?? this.entries,
      history: history ?? this.history,
      focusedCell: clearFocus ? null : (focusedCell ?? this.focusedCell),
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
      isSolved: isSolved ?? this.isSolved,
    );
  }
}

@riverpod
class SubsetsNotifier extends _$SubsetsNotifier {
  final SubsetsEngine _engine = const SubsetsEngine();

  @override
  SubsetsState build() => _newPuzzle();

  SubsetsState _newPuzzle() {
    final puzzle = _engine.generate();
    return SubsetsState(
      puzzle: puzzle,
      entries: puzzle.initialEntries,
      focusedCell: _firstOpen(puzzle),
    );
  }

  int? _firstOpen(SubsetsPuzzle puzzle) {
    for (var cell = 0; cell < puzzle.cellCount; cell++) {
      if (!puzzle.isGiven(cell)) return cell;
    }
    return null;
  }

  void newGame() => state = _newPuzzle();

  /// Back to the givens on the same board. Undoable, like any other
  /// move.
  void restart() {
    _apply(state.puzzle.initialEntries, focusedCell: _firstOpen(state.puzzle));
  }

  /// Tap focuses a cell. Focus is not a board move, so no history
  /// entry. Givens can take focus so the player can inspect them, but
  /// the letter row will not edit them.
  void focusCell(int cell) {
    if (cell < 0 || cell >= state.puzzle.cellCount) return;
    if (state.focusedCell == cell) return;
    state = state.copyWith(focusedCell: cell);
  }

  /// Toggles one letter, 0 for A to 3 for D, in the focused cell. An
  /// unset cell starts from the empty set, so the first toggle
  /// decides it; toggling the last letter off leaves the decided
  /// empty set, and Clear is what returns a cell to unset.
  void toggleLetter(int letter) {
    final cell = state.focusedCell;
    if (cell == null || letter < 0 || letter > 3) return;
    if (state.isSolved || state.puzzle.isGiven(cell)) return;
    final entries = [...state.entries];
    final current =
        entries[cell] == kSubsetsUnset ? 0 : entries[cell];
    entries[cell] = current ^ (1 << letter);
    _apply(entries);
  }

  /// Decides the focused cell holds no letters: the empty set.
  void setEmpty() {
    final cell = state.focusedCell;
    if (cell == null) return;
    if (state.isSolved || state.puzzle.isGiven(cell)) return;
    if (state.entries[cell] == 0) return;
    final entries = [...state.entries];
    entries[cell] = 0;
    _apply(entries);
  }

  /// Returns the focused cell to unset, undecided.
  void clearCell() {
    final cell = state.focusedCell;
    if (cell == null) return;
    if (state.isSolved || state.puzzle.isGiven(cell)) return;
    if (state.entries[cell] == kSubsetsUnset) return;
    final entries = [...state.entries];
    entries[cell] = kSubsetsUnset;
    _apply(entries);
  }

  void undo() {
    if (state.history.isEmpty) return;
    final entries = state.history.last;
    final history = [...state.history]..removeLast();
    state = state.copyWith(
      entries: entries,
      history: history,
      clearHint: true,
      isSolved: _engine.isSolved(state.puzzle, entries),
    );
  }

  /// Fills one cell with the set the rules prove, and focuses it.
  ///
  /// It applies the set rather than outlining the cell, so the next
  /// hint is about a different cell and hinting always makes
  /// progress.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.entries);
    if (found == null) return;
    final entries = [...state.entries];
    entries[found.cell] = found.mask;
    _apply(entries, focusedCell: found.cell, hintCell: found.cell);
  }

  /// Drops the answer. Provider only: no button ships this.
  void solve() {
    if (state.isSolved) return;
    _apply(List<int>.of(state.puzzle.solution));
  }

  void _apply(
    List<int> entries, {
    int? focusedCell,
    int? hintCell,
  }) {
    final history = [...state.history, state.entries];
    state = state.copyWith(
      entries: entries,
      history: history.length > 200
          ? history.sublist(history.length - 200)
          : history,
      focusedCell: focusedCell,
      hintCell: hintCell,
      clearHint: hintCell == null,
      isSolved: _engine.isSolved(state.puzzle, entries),
    );
  }
}
