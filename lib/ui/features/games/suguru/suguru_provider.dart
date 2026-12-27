import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'suguru_engine.dart';

part 'suguru_provider.g.dart';

@immutable
class SuguruState extends PuzzleState {
  const SuguruState({
    required this.puzzle,
    required this.marks,
    this.isSolved = false,
    this.hintCell,
  });

  final SuguruPuzzle puzzle;

  /// Per cell: the digit on the board, [kSuguruEmpty] for untouched.
  /// Givens are in here from the deal and never change; empty is its
  /// own state, distinct from every digit.
  final List<int> marks;

  final bool isSolved;

  /// The cell the hint just proved and wrote.
  final int? hintCell;

  int get rows => puzzle.rows;

  int get cols => puzzle.cols;

  int get filled => marks.where((mark) => mark != kSuguruEmpty).length;

  /// Own-mark conflicts only: duplicates in a region and equal numbers
  /// touching, diagonals included. Never a verdict against the solution.
  Set<int> get conflicts => const SuguruEngine().conflicts(puzzle, marks);

  SuguruState copyWith({
    List<int>? marks,
    bool? isSolved,
    int? hintCell,
    bool clearHint = false,
  }) {
    return SuguruState(
      puzzle: puzzle,
      marks: marks ?? this.marks,
      isSolved: isSolved ?? this.isSolved,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
    );
  }
}

@riverpod
class SuguruNotifier extends _$SuguruNotifier {
  final SuguruEngine _engine = const SuguruEngine();
  final List<List<int>> _undoStack = [];

  @override
  SuguruState build() => _newPuzzle();

  SuguruState _newPuzzle() {
    final puzzle = _engine.generate();
    return SuguruState(puzzle: puzzle, marks: [...puzzle.givens]);
  }

  bool get canUndo => _undoStack.isNotEmpty;

  void newGame() {
    _undoStack.clear();
    state = _newPuzzle();
  }

  /// Back to the givens of the same board.
  void restart() {
    _undoStack.clear();
    state = SuguruState(
      puzzle: state.puzzle,
      marks: [...state.puzzle.givens],
    );
  }

  /// Tap cycles 1..region size, then empty. Givens never move.
  void cycle(int cell) {
    if (state.isSolved || state.puzzle.isGiven(cell)) return;
    _undoStack.add([...state.marks]);
    final marks = [...state.marks];
    final size = state.puzzle.regionSizeAt(cell);
    marks[cell] = marks[cell] >= size ? kSuguruEmpty : marks[cell] + 1;
    _apply(marks);
  }

  void undo() {
    if (_undoStack.isEmpty) return;
    final marks = _undoStack.removeLast();
    state = state.copyWith(
      marks: marks,
      isSolved: _engine.isSolved(state.puzzle, marks),
      clearHint: true,
    );
  }

  /// Writes one digit the clues have proved.
  ///
  /// It applies the digit rather than outlining the cell: an outline
  /// cannot say which number, and a player who tapped hint twice would
  /// get the same outline twice. Applying means the next hint is about
  /// a different cell.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.marks);
    if (found == null) return;
    _undoStack.add([...state.marks]);
    final marks = [...state.marks];
    marks[found.cell] = found.value;
    _apply(marks, hintCell: found.cell);
  }

  /// Drops the answer.
  void solve() {
    if (state.isSolved) return;
    _undoStack.add([...state.marks]);
    state = state.copyWith(
      marks: [...state.puzzle.solution],
      isSolved: true,
      clearHint: true,
    );
  }

  void _apply(List<int> marks, {int? hintCell}) {
    final next = state.copyWith(
      marks: marks,
      hintCell: hintCell,
      clearHint: hintCell == null,
    );
    state = next.copyWith(isSolved: _engine.isSolved(state.puzzle, marks));
  }
}
