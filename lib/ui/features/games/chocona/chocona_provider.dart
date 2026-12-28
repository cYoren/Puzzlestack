import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'chocona_engine.dart';

part 'chocona_provider.g.dart';

@immutable
class ChoconaState extends PuzzleState {
  const ChoconaState({
    required this.puzzle,
    required this.marks,
    required this.size,
    this.isSolved = false,
    this.hintCell,
  });

  final ChoconaPuzzle puzzle;

  /// Per cell: [kChoconaUnknown], [kChoconaBlack] or [kChoconaWhite].
  /// Unknown is its own state, not white.
  final List<int> marks;

  final ChoconaSize size;
  final bool isSolved;

  /// The cell the hint just proved and wrote.
  final int? hintCell;

  int get rows => puzzle.rows;

  int get cols => puzzle.cols;

  int get decided =>
      marks.where((mark) => mark != kChoconaUnknown).length;

  ChoconaState copyWith({
    List<int>? marks,
    bool? isSolved,
    int? hintCell,
    bool clearHint = false,
  }) {
    return ChoconaState(
      puzzle: puzzle,
      marks: marks ?? this.marks,
      size: size,
      isSolved: isSolved ?? this.isSolved,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
    );
  }
}

@riverpod
class ChoconaNotifier extends _$ChoconaNotifier {
  final ChoconaEngine _engine = const ChoconaEngine();

  /// Marks before each change, oldest first. Undo, restart and solve all
  /// push here, so every move on the board is reversible.
  final List<List<int>> _history = [];

  @override
  ChoconaState build() => _newPuzzle(ChoconaSize.small);

  ChoconaState _newPuzzle(ChoconaSize size) => ChoconaState(
        puzzle: _engine.generate(size),
        marks: List<int>.filled(size.cellCount, kChoconaUnknown),
        size: size,
      );

  bool get canUndo => _history.isNotEmpty;

  void newGame() {
    _history.clear();
    state = _newPuzzle(state.size);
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

  /// Tap cycles unknown, shaded, white, unknown. The first tap shades,
  /// the second records a proved-empty cell, the third clears. The
  /// whole game is playable by tapping one cell at a time: no drag, no
  /// long press.
  void cycle(int cell) {
    if (state.isSolved) return;
    if (cell < 0 || cell >= state.puzzle.cellCount) return;
    _pushHistory();
    final marks = [...state.marks];
    marks[cell] = nextChoconaMark(marks[cell]);
    _apply(marks);
  }

  /// Same tap, under the name the board contract speaks.
  void tap(int cell) => cycle(cell);

  /// Writes one cell propagation has proved, shaded or white. It applies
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
    if (state.marks.every((mark) => mark == kChoconaUnknown)) return;
    _pushHistory();
    _apply(List<int>.filled(state.puzzle.cellCount, kChoconaUnknown));
  }

  /// Drops the answer.
  void solve() {
    if (state.isSolved) return;
    _pushHistory();
    _apply([
      for (final isBlack in state.puzzle.solution)
        choconaMarkOfSolution(isBlack),
    ]);
  }
}
