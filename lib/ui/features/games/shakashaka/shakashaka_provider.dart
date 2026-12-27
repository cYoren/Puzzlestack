import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'shakashaka_engine.dart';

part 'shakashaka_provider.g.dart';

@immutable
class ShakashakaState extends PuzzleState {
  const ShakashakaState({
    required this.puzzle,
    required this.marks,
    required this.size,
    this.isSolved = false,
    this.hintCell,
    this.selectedCell,
  });

  final ShakashakaPuzzle puzzle;

  /// Per cell: [kShakashakaUnknown], [kShakashakaEmpty] or a triangle
  /// corner. Unknown is its own state, not empty. Black cells stay
  /// unknown here; they are givens, not marks.
  final List<int> marks;

  final ShakashakaSize size;
  final bool isSolved;

  /// The cell the hint just proved and wrote.
  final int? hintCell;

  /// The white cell the corner picker writes to. Tapping a cell selects
  /// it; the picker then sets its corner in one tap, so no cell ever
  /// needs five-state cycling to reach a corner.
  final int? selectedCell;

  int get rows => puzzle.rows;

  int get cols => puzzle.cols;

  int get decided => marks.where((mark) => mark != kShakashakaUnknown).length;

  int? get selectedMark =>
      selectedCell == null ? null : marks[selectedCell!];

  ShakashakaState copyWith({
    List<int>? marks,
    bool? isSolved,
    int? hintCell,
    bool clearHint = false,
    int? selectedCell,
  }) {
    return ShakashakaState(
      puzzle: puzzle,
      marks: marks ?? this.marks,
      size: size,
      isSolved: isSolved ?? this.isSolved,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
      selectedCell: selectedCell ?? this.selectedCell,
    );
  }
}

@riverpod
class ShakashakaNotifier extends _$ShakashakaNotifier {
  final ShakashakaEngine _engine = const ShakashakaEngine();

  /// Marks before each change, oldest first. Undo, restart and solve all
  /// push here, so every move on the board is reversible.
  final List<List<int>> _history = [];

  @override
  ShakashakaState build() => _newPuzzle(ShakashakaSize.small);

  ShakashakaState _newPuzzle(ShakashakaSize size) {
    final puzzle = _engine.generate(size);
    return ShakashakaState(
      puzzle: puzzle,
      marks: List<int>.filled(size.cellCount, kShakashakaUnknown),
      size: size,
      selectedCell: puzzle.black.indexOf(false),
    );
  }

  bool get canUndo => _history.isNotEmpty;

  void newGame() {
    _history.clear();
    state = _newPuzzle(state.size);
  }

  void setSize(ShakashakaSize size) {
    if (size == state.size) return;
    _history.clear();
    state = _newPuzzle(size);
  }

  void _pushHistory() {
    _history.add([...state.marks]);
    if (_history.length > 500) _history.removeAt(0);
  }

  void _apply(List<int> marks, {int? hintCell, int? selectedCell}) {
    state = state.copyWith(
      marks: marks,
      hintCell: hintCell,
      clearHint: hintCell == null,
      selectedCell: selectedCell,
      isSolved: _engine.isSolved(state.puzzle, marks),
    );
  }

  bool _isWhite(int cell) =>
      cell >= 0 && cell < state.puzzle.cellCount && !state.puzzle.black[cell];

  /// Selects a white cell for the corner picker. Selection is not a move:
  /// it pushes no history and changes no mark.
  void select(int cell) {
    if (state.isSolved || !_isWhite(cell)) return;
    if (state.selectedCell == cell) return;
    state = state.copyWith(selectedCell: cell);
  }

  /// Tap a cell to select it. Tapping the already selected cell cycles
  /// its mark as a fallback; the picker is the fast path and cycling is
  /// never the only way to reach a corner.
  void tap(int cell) {
    if (state.isSolved || !_isWhite(cell)) return;
    if (state.selectedCell != cell) {
      select(cell);
      return;
    }
    cycle(cell);
  }

  /// Cycles one cell: unknown, four corners, empty, unknown.
  void cycle(int cell) {
    if (state.isSolved || !_isWhite(cell)) return;
    _pushHistory();
    final marks = [...state.marks];
    marks[cell] = nextShakashakaMark(marks[cell]);
    _apply(marks, selectedCell: cell);
  }

  /// Writes [value] into the selected cell in one picker tap. Tapping
  /// the value the cell already holds clears it back to unknown.
  void setSelectedMark(int value) {
    final cell = state.selectedCell;
    if (cell == null) return;
    setMark(cell, state.marks[cell] == value ? kShakashakaUnknown : value);
  }

  /// Writes one decided value, or unknown, into a white cell.
  void setMark(int cell, int value) {
    if (state.isSolved || !_isWhite(cell)) return;
    if (value != kShakashakaUnknown && !kShakashakaValues.contains(value)) {
      return;
    }
    if (state.marks[cell] == value) return;
    _pushHistory();
    final marks = [...state.marks];
    marks[cell] = value;
    _apply(marks, selectedCell: cell);
  }

  /// Writes one cell propagation has proved, a triangle when one is
  /// proved. It applies the mark rather than outlining the cell: an
  /// outline cannot say which corner, and a second hint must be about a
  /// different cell. The hinted cell becomes the selection, so the
  /// picker shows the value that was just proved.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.marks);
    if (found == null) return;
    _pushHistory();
    final marks = [...state.marks];
    marks[found.cell] = found.value;
    _apply(marks, hintCell: found.cell, selectedCell: found.cell);
  }

  /// Takes back the last change, including a restart or a solve.
  void undo() {
    if (_history.isEmpty) return;
    final marks = _history.removeLast();
    _apply(marks);
  }

  /// Same puzzle, blank marks. Undo brings the old marks back.
  void restart() {
    if (state.marks.every((mark) => mark == kShakashakaUnknown)) return;
    _pushHistory();
    _apply(List<int>.filled(state.puzzle.cellCount, kShakashakaUnknown));
  }

  /// Drops the answer.
  void solve() {
    if (state.isSolved) return;
    _pushHistory();
    _apply([...state.puzzle.solution]);
  }
}
