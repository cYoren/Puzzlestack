import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'yin_yang_engine.dart';

part 'yin_yang_provider.g.dart';

@immutable
class YinYangState extends PuzzleState {
  const YinYangState({
    required this.puzzle,
    required this.marks,
    this.isSolved = false,
    this.hintCell,
  });

  final YinYangPuzzle puzzle;

  /// Per cell: [kYinYangUnknown], [kYinYangBlack] or [kYinYangWhite].
  /// Unknown is its own state, not white. Given cells start decided
  /// and never change.
  final List<int> marks;

  final bool isSolved;

  /// The cell the hint just proved and wrote.
  final int? hintCell;

  int get rows => puzzle.rows;

  int get cols => puzzle.cols;

  int get decided =>
      marks.where((mark) => mark != kYinYangUnknown).length;

  YinYangState copyWith({
    List<int>? marks,
    bool? isSolved,
    int? hintCell,
    bool clearHint = false,
  }) {
    return YinYangState(
      puzzle: puzzle,
      marks: marks ?? this.marks,
      isSolved: isSolved ?? this.isSolved,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
    );
  }
}

@riverpod
class YinYangNotifier extends _$YinYangNotifier {
  final YinYangEngine _engine = const YinYangEngine();

  /// Marks before each change, oldest first. Undo, restart and solve
  /// all push here, so every move on the board is reversible.
  final List<List<int>> _history = [];

  @override
  YinYangState build() => _newPuzzle();

  YinYangState _newPuzzle() {
    final puzzle = _engine.generate();
    return YinYangState(puzzle: puzzle, marks: [...puzzle.givens]);
  }

  bool get canUndo => _history.isNotEmpty;

  void newGame() {
    _history.clear();
    state = _newPuzzle();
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

  /// Tap cycles unknown, black, white, unknown. Given cells are
  /// locked. The whole game is playable by tapping one cell at a time:
  /// no drag, no long press.
  void cycle(int cell) {
    if (state.isSolved) return;
    if (cell < 0 || cell >= state.puzzle.cellCount) return;
    if (state.puzzle.isGiven(cell)) return;
    _pushHistory();
    final marks = [...state.marks];
    marks[cell] = nextYinYangMark(marks[cell]);
    _apply(marks);
  }

  /// Same tap, under the name the board contract speaks.
  void tap(int cell) => cycle(cell);

  /// Writes one cell propagation has proved, black or white. It
  /// applies the mark rather than outlining the cell: an outline
  /// cannot say which, and a second hint must be about a different
  /// cell.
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

  /// Same puzzle, back to the givens. Undo brings the old marks back.
  void restart() {
    var atGivens = true;
    for (var cell = 0; cell < state.puzzle.cellCount; cell++) {
      if (state.marks[cell] != state.puzzle.givens[cell]) {
        atGivens = false;
        break;
      }
    }
    if (atGivens) return;
    _pushHistory();
    _apply([...state.puzzle.givens]);
  }

  /// Drops the answer.
  void solve() {
    if (state.isSolved) return;
    _pushHistory();
    _apply([
      for (final isBlack in state.puzzle.solution)
        yinYangMarkOfSolution(isBlack),
    ]);
  }
}
