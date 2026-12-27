import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'undead_engine.dart';

part 'undead_provider.g.dart';

@immutable
class UndeadState extends PuzzleState {
  const UndeadState({
    required this.puzzle,
    required this.marks,
    required this.size,
    this.isSolved = false,
    this.hintCell,
  });

  final UndeadPuzzle puzzle;

  /// Per cell: [kUndeadUnknown], [kUndeadGhost], [kUndeadVampire] or
  /// [kUndeadZombie]. Mirror cells always stay unknown.
  final List<int> marks;

  final UndeadSize size;
  final bool isSolved;

  /// The cell the hint just proved and wrote.
  final int? hintCell;

  int get rows => puzzle.rows;

  int get cols => puzzle.cols;

  /// Monster cells the player has decided.
  int get decided =>
      marks.where((mark) => mark != kUndeadUnknown).length;

  int get ghosts => puzzle.countMark(marks, kUndeadGhost);

  int get vampires => puzzle.countMark(marks, kUndeadVampire);

  int get zombies => puzzle.countMark(marks, kUndeadZombie);

  UndeadState copyWith({
    List<int>? marks,
    bool? isSolved,
    int? hintCell,
    bool clearHint = false,
  }) {
    return UndeadState(
      puzzle: puzzle,
      marks: marks ?? this.marks,
      size: size,
      isSolved: isSolved ?? this.isSolved,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
    );
  }
}

@riverpod
class UndeadNotifier extends _$UndeadNotifier {
  final UndeadEngine _engine = const UndeadEngine();

  /// Marks before each change, oldest first. Undo, restart and solve all
  /// push here, so every move on the board is reversible.
  final List<List<int>> _history = [];

  /// The feed board is the deal: 5x5, 10 mirrors, basic-filtered. Easy is
  /// the teaching size behind its chip.
  @override
  UndeadState build() => _newPuzzle(UndeadSize.feed);

  UndeadState _newPuzzle(UndeadSize size) => UndeadState(
        puzzle: _engine.generate(size),
        marks: List<int>.filled(size.cellCount, kUndeadUnknown),
        size: size,
      );

  bool get canUndo => _history.isNotEmpty;

  void newGame() {
    _history.clear();
    state = _newPuzzle(state.size);
  }

  void setSize(UndeadSize size) {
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

  /// Tap cycles unknown, ghost, vampire, zombie, unknown. Mirror cells do
  /// nothing: the mirrors are given, not placed. The whole game is playable
  /// by tapping one cell at a time: no drag, no long press.
  void cycle(int cell) {
    if (state.isSolved) return;
    if (cell < 0 || cell >= state.puzzle.cellCount) return;
    if (state.puzzle.isMirror(cell)) return;
    _pushHistory();
    final marks = [...state.marks];
    marks[cell] = nextUndeadMark(marks[cell]);
    _apply(marks);
  }

  /// Same tap, under the name the board contract speaks.
  void tap(int cell) => cycle(cell);

  /// Writes one cell propagation has proved, ghost, vampire or zombie. It
  /// applies the mark rather than outlining the cell: an outline cannot say
  /// which monster, and a second hint must be about a different cell.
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
    if (state.marks.every((mark) => mark == kUndeadUnknown)) return;
    _pushHistory();
    _apply(List<int>.filled(state.puzzle.cellCount, kUndeadUnknown));
  }

  /// Drops the answer.
  void solve() {
    if (state.isSolved) return;
    _pushHistory();
    _apply([...state.puzzle.solution]);
  }
}
