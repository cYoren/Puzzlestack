import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'lits_engine.dart';

part 'lits_provider.g.dart';

@immutable
class LitsState extends PuzzleState {
  const LitsState({
    required this.puzzle,
    required this.marks,
    required this.size,
    this.isSolved = false,
    this.hintCell,
  });

  final LitsPuzzle puzzle;

  /// Per cell: [kLitsUnknown], [kLitsShaded] or [kLitsEmpty].
  /// Unknown is its own state, not empty.
  final List<int> marks;

  final LitsSize size;
  final bool isSolved;

  /// The cell the hint just proved and wrote.
  final int? hintCell;

  int get rows => puzzle.rows;

  int get cols => puzzle.cols;

  /// Shaded cells so far, against the tetromino target in the HUD.
  int get shaded => puzzle.shadedCount(marks);

  /// Cells breaking a visible rule on the player's own marks.
  Set<int> get conflicts => puzzle.conflicts(marks);

  LitsState copyWith({
    List<int>? marks,
    bool? isSolved,
    int? hintCell,
    bool clearHint = false,
  }) {
    return LitsState(
      puzzle: puzzle,
      marks: marks ?? this.marks,
      size: size,
      isSolved: isSolved ?? this.isSolved,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
    );
  }
}

@riverpod
class LitsNotifier extends _$LitsNotifier {
  final LitsEngine _engine = const LitsEngine();

  /// Marks before each change, oldest first. Undo, restart and solve all
  /// push here, so every move on the board is reversible.
  final List<List<int>> _history = [];

  @override
  LitsState build() => _newPuzzle(LitsSize.feed);

  LitsState _newPuzzle(LitsSize size, {String? avoidKey}) {
    var puzzle = _engine.generate(size);
    // A pool deal can repeat by chance. Redraw a few times so a new game
    // is never the board just finished, without looping forever.
    for (var tries = 0; tries < 8 && puzzle.key == avoidKey; tries++) {
      puzzle = _engine.generate(size);
    }
    return LitsState(
      puzzle: puzzle,
      marks: List<int>.filled(size.cellCount, kLitsUnknown),
      size: size,
    );
  }

  bool get canUndo => _history.isNotEmpty;

  void newGame() {
    _history.clear();
    state = _newPuzzle(state.size, avoidKey: state.puzzle.key);
  }

  void setSize(LitsSize size) {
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

  /// Tap cycles unknown, shaded, empty, unknown. The whole game is
  /// playable by tapping one cell at a time: no drag, no long press.
  void cycle(int cell) {
    if (state.isSolved) return;
    if (cell < 0 || cell >= state.puzzle.cellCount) return;
    _pushHistory();
    final marks = [...state.marks];
    marks[cell] = nextLitsMark(marks[cell]);
    _apply(marks);
  }

  /// Same tap, under the name the board contract speaks.
  void tap(int cell) => cycle(cell);

  /// Writes one cell propagation has proved, shaded or empty. It applies
  /// the mark rather than outlining the cell: an outline cannot say
  /// which, and a second hint must be about a different cell.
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
    if (state.marks.every((mark) => mark == kLitsUnknown)) return;
    _pushHistory();
    _apply(List<int>.filled(state.puzzle.cellCount, kLitsUnknown));
  }

  /// Drops the answer.
  void solve() {
    if (state.isSolved) return;
    _pushHistory();
    _apply([
      for (final isShaded in state.puzzle.solution)
        litsMarkOfSolution(isShaded),
    ]);
  }
}
