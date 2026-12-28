import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'cave_engine.dart';

part 'cave_provider.g.dart';

@immutable
class CaveState extends PuzzleState {
  const CaveState({
    required this.puzzle,
    required this.marks,
    this.history = const [],
    this.hintCell,
    this.isSolved = false,
  });

  final CavePuzzle puzzle;

  /// Per cell: [kCaveUnknown], [kCaveBlack] (wall) or [kCaveWhite]
  /// (cave). Unknown is its own state, not cave. Clue cells start as
  /// cave and never change.
  final List<int> marks;

  /// Past [marks], oldest first, for undo.
  final List<List<int>> history;

  /// The cell the hint just proved and wrote.
  final int? hintCell;

  final bool isSolved;

  int get rows => puzzle.rows;
  int get cols => puzzle.cols;

  bool get canUndo => history.isNotEmpty;

  int get decided =>
      marks.where((mark) => mark != kCaveUnknown).length;

  CaveState copyWith({
    List<int>? marks,
    List<List<int>>? history,
    int? hintCell,
    bool clearHint = false,
    bool? isSolved,
  }) {
    return CaveState(
      puzzle: puzzle,
      marks: marks ?? this.marks,
      history: history ?? this.history,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
      isSolved: isSolved ?? this.isSolved,
    );
  }
}

@riverpod
class CaveNotifier extends _$CaveNotifier {
  final CaveEngine _engine = const CaveEngine();

  @override
  CaveState build() => _newPuzzle();

  CaveState _newPuzzle() {
    final puzzle = _engine.generate();
    return CaveState(puzzle: puzzle, marks: puzzle.initialMarks);
  }

  void newGame() => state = _newPuzzle();

  /// Back to the dealt marks on the same board: clues as cave, the
  /// rest unknown. Undoable, like any other move.
  void restart() {
    _apply(state.puzzle.initialMarks);
  }

  /// Tap cycles unknown, wall, cave, unknown. Clue cells are cave by
  /// rule and do not cycle. Every state is reversible, so there is
  /// no unwinnable board.
  void tapCell(int cell) {
    if (state.isSolved) return;
    if (cell < 0 || cell >= state.puzzle.cellCount) return;
    if (state.puzzle.clues[cell] != null) return;
    final marks = [...state.marks];
    marks[cell] = nextCaveMark(marks[cell]);
    _apply(marks);
  }

  void undo() {
    if (state.history.isEmpty) return;
    final marks = state.history.last;
    final history = [...state.history]..removeLast();
    state = state.copyWith(
      marks: marks,
      history: history,
      clearHint: true,
      isSolved: _engine.isSolved(state.puzzle, marks),
    );
  }

  /// Writes one cell the rules prove, wall or cave.
  ///
  /// It applies the mark rather than outlining the cell, so the next
  /// hint is about a different cell and hinting always makes
  /// progress. The proof comes from the clues alone, so a wrong mark
  /// elsewhere cannot poison it.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.marks);
    if (found == null) return;
    final marks = [...state.marks];
    marks[found.cell] = found.value;
    _apply(marks, hintCell: found.cell);
  }

  /// Drops the answer. Provider only: no button ships this.
  void solve() {
    if (state.isSolved) return;
    _apply([
      for (final isBlack in state.puzzle.solution)
        caveMarkOfSolution(isBlack),
    ]);
  }

  void _apply(List<int> marks, {int? hintCell}) {
    final history = [...state.history, state.marks];
    state = state.copyWith(
      marks: marks,
      history: history.length > 200
          ? history.sublist(history.length - 200)
          : history,
      hintCell: hintCell,
      clearHint: hintCell == null,
      isSolved: _engine.isSolved(state.puzzle, marks),
    );
  }
}
