import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'stick_counts_engine.dart';

part 'stick_counts_provider.g.dart';

@immutable
class StickCountsState extends PuzzleState {
  const StickCountsState({
    required this.puzzle,
    required this.marks,
    required this.size,
    this.isSolved = false,
    this.hintCell,
  });

  final StickCountsPuzzle puzzle;

  /// Per cell: [kStickUnknown], [kStickHorizontal] or [kStickVertical].
  /// Black cells always stay unknown: they are blocks, not decisions.
  final List<int> marks;

  final StickCountsSize size;
  final bool isSolved;

  /// The cell the hint just proved and wrote.
  final int? hintCell;

  int get rows => puzzle.rows;

  int get cols => puzzle.cols;

  int get decided =>
      marks.where((mark) => mark != kStickUnknown).length;

  StickCountsState copyWith({
    List<int>? marks,
    bool? isSolved,
    int? hintCell,
    bool clearHint = false,
  }) {
    return StickCountsState(
      puzzle: puzzle,
      marks: marks ?? this.marks,
      size: size,
      isSolved: isSolved ?? this.isSolved,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
    );
  }
}

@riverpod
class StickCountsNotifier extends _$StickCountsNotifier {
  final StickCountsEngine _engine = const StickCountsEngine();

  /// Marks before each change, oldest first. Undo, restart and solve all
  /// push here, so every move on the board is reversible.
  final List<List<int>> _history = [];

  @override
  StickCountsState build() => _newPuzzle(StickCountsSize.small);

  StickCountsState _newPuzzle(StickCountsSize size) => StickCountsState(
        puzzle: _engine.generate(size),
        marks: List<int>.filled(size.cellCount, kStickUnknown),
        size: size,
      );

  bool get canUndo => _history.isNotEmpty;

  void newGame() {
    _history.clear();
    state = _newPuzzle(state.size);
  }

  void setSize(StickCountsSize size) {
    if (size == state.size) return;
    _history.clear();
    state = _newPuzzle(size);
  }

  void _pushHistory() {
    _history.add([...state.marks]);
    if (_history.length > 500) _history.removeAt(0);
  }

  void _apply(List<int> marks, {int? hintCell}) {
    state = state.copyWith(
      marks: marks,
      hintCell: hintCell,
      clearHint: hintCell == null,
      isSolved: _engine.isSolved(state.puzzle, marks),
    );
  }

  /// Tap cycles unknown, horizontal, vertical, unknown. Black cells are
  /// blocks and never cycle. The whole game is playable by tapping one
  /// cell at a time: no drag, no long press.
  void cycle(int cell) {
    if (state.isSolved) return;
    if (cell < 0 || cell >= state.puzzle.cellCount) return;
    if (state.puzzle.isBlock(cell)) return;
    _pushHistory();
    final marks = [...state.marks];
    marks[cell] = nextStickMark(marks[cell]);
    _apply(marks);
  }

  /// Same tap, under the name the board contract speaks.
  void tap(int cell) => cycle(cell);

  /// Writes one cell propagation has proved, horizontal or vertical. It
  /// applies the mark rather than outlining the cell: an outline cannot
  /// say which way the stick runs, and a second hint must be about a
  /// different cell.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.marks);
    if (found == null) return;
    _pushHistory();
    final marks = [...state.marks];
    marks[found.cell] = found.value;
    _apply(marks, hintCell: found.cell);
  }

  /// Takes back the last change, including a restart or a solve.
  void undo() {
    if (_history.isEmpty) return;
    final marks = _history.removeLast();
    _apply(marks);
  }

  /// Same puzzle, blank marks. Undo brings the old marks back.
  void restart() {
    if (state.marks.every((mark) => mark == kStickUnknown)) return;
    _pushHistory();
    _apply(List<int>.filled(state.puzzle.cellCount, kStickUnknown));
  }

  /// Drops the answer.
  void solve() {
    if (state.isSolved) return;
    _pushHistory();
    _apply([...state.puzzle.solution]);
  }
}
