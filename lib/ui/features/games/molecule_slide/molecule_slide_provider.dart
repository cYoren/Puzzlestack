import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'molecule_slide_engine.dart';

part 'molecule_slide_provider.g.dart';

@immutable
class MoleculeSlideState extends PuzzleState {
  const MoleculeSlideState({
    required this.puzzle,
    required this.positions,
    this.history = const [],
    this.selectedAtom,
    this.hintAtom,
    this.isSolved = false,
  });

  final MoleculeSlidePuzzle puzzle;

  /// Current cell per atom, [O, H, H].
  final List<int> positions;

  /// Past [positions], oldest first, for undo.
  final List<List<int>> history;

  /// The atom the player last touched, drawn ringed with its arrows.
  final int? selectedAtom;

  /// The atom the hint just slid.
  final int? hintAtom;

  final bool isSolved;

  int get rows => MoleculeSlideEngine.size;

  int get cols => MoleculeSlideEngine.size;

  /// Slides made on this board, undo included in the count of history.
  int get slides => history.length;

  int get par => puzzle.par;

  int? atomAt(int cell) {
    final index = positions.indexOf(cell);
    return index < 0 ? null : index;
  }

  MoleculeSlideState copyWith({
    List<int>? positions,
    List<List<int>>? history,
    int? selectedAtom,
    bool clearSelected = false,
    int? hintAtom,
    bool clearHint = false,
    bool? isSolved,
  }) {
    return MoleculeSlideState(
      puzzle: puzzle,
      positions: positions ?? this.positions,
      history: history ?? this.history,
      selectedAtom:
          clearSelected ? null : (selectedAtom ?? this.selectedAtom),
      hintAtom: clearHint ? null : (hintAtom ?? this.hintAtom),
      isSolved: isSolved ?? this.isSolved,
    );
  }
}

@riverpod
class MoleculeSlideNotifier extends _$MoleculeSlideNotifier {
  final MoleculeSlideEngine _engine = const MoleculeSlideEngine();

  @override
  MoleculeSlideState build() => _newPuzzle();

  MoleculeSlideState _newPuzzle() {
    final puzzle = _engine.generate();
    return MoleculeSlideState(puzzle: puzzle, positions: puzzle.start);
  }

  void newGame() => state = _newPuzzle();

  /// Atoms back to their dealt cells on the same board. Undoable, like
  /// any other move, so restart is never a trap.
  void restart() {
    if (state.history.isEmpty && !state.isSolved) return;
    _apply(state.puzzle.start, clearSelected: true);
  }

  /// Tap an atom to select it. With an atom selected, tap any cell in
  /// its row or column, an arrow cell included, to slide it that way.
  /// Tap the selected atom again, or anywhere else, to clear.
  ///
  /// The whole game is playable by tapping, which is what a Library card
  /// needs: no drag required, and undo plus restart cover every mistake.
  void tapCell(int cell) {
    if (state.isSolved) return;
    final atom = state.atomAt(cell);
    if (atom != null) {
      state = atom == state.selectedAtom
          ? state.copyWith(clearSelected: true, clearHint: true)
          : state.copyWith(selectedAtom: atom, clearHint: true);
      return;
    }
    final selected = state.selectedAtom;
    if (selected == null) return;
    final from = state.positions[selected];
    final size = MoleculeSlideEngine.size;
    final row = cell ~/ size;
    final col = cell % size;
    final fromRow = from ~/ size;
    final fromCol = from % size;
    SlideDirection? direction;
    if (row == fromRow && col > fromCol) {
      direction = SlideDirection.right;
    } else if (row == fromRow && col < fromCol) {
      direction = SlideDirection.left;
    } else if (col == fromCol && row > fromRow) {
      direction = SlideDirection.down;
    } else if (col == fromCol && row < fromRow) {
      direction = SlideDirection.up;
    }
    if (direction == null) {
      state = state.copyWith(clearSelected: true, clearHint: true);
      return;
    }
    slide(selected, direction);
  }

  /// Drag an atom toward a neighbouring cell: slide it that way. The
  /// board contract resolves one drag to one target cell, so the drag
  /// names a direction and the atom travels until it is stopped.
  void dragAtom(int fromCell, int toCell) {
    if (state.isSolved) return;
    final atom = state.atomAt(fromCell);
    if (atom == null) return;
    final size = MoleculeSlideEngine.size;
    final rowStep = toCell ~/ size - fromCell ~/ size;
    final colStep = toCell % size - fromCell % size;
    for (final direction in SlideDirection.values) {
      if (direction.rowStep == rowStep && direction.colStep == colStep) {
        slide(atom, direction);
        return;
      }
    }
  }

  /// Slides one atom until a wall or another atom stops it. A slide
  /// that cannot move changes nothing and pushes no history.
  void slide(int atom, SlideDirection direction) {
    if (state.isSolved) return;
    final next = _engine.applySlide(
      state.puzzle,
      state.positions,
      MoleculeMove(atom, direction),
    );
    if (next == null) return;
    _apply(next, selectedAtom: atom);
  }

  void undo() {
    if (state.history.isEmpty) return;
    final positions = state.history.last;
    final history = [...state.history]..removeLast();
    state = state.copyWith(
      positions: positions,
      history: history,
      clearHint: true,
      isSolved: _engine.isSolved(state.puzzle, positions),
    );
  }

  /// Slides one atom along a shortest solution from where the player
  /// actually is, found by breadth-first search at hint time. It applies
  /// the slide rather than outlining an atom, so the next hint is the
  /// next slide and hinting always makes progress. From a position that
  /// cannot reach the molecule there is no honest hint; undo or restart
  /// is the way back, and the hint simply does nothing.
  void hint() {
    if (state.isSolved) return;
    final move = _engine.hint(state.puzzle, state.positions);
    if (move == null) return;
    final next = _engine.applySlide(state.puzzle, state.positions, move);
    if (next == null) return;
    _apply(next, selectedAtom: move.atom, hintAtom: move.atom);
  }

  /// Drops the answer: plays the stored shortest solution from the
  /// dealt start. Provider only, no button ships this.
  void solve() {
    if (state.isSolved) return;
    var positions = state.puzzle.start;
    for (final move in state.puzzle.solution) {
      positions = _engine.applySlide(state.puzzle, positions, move)!;
    }
    _apply(positions, clearSelected: true);
  }

  void _apply(
    List<int> positions, {
    int? selectedAtom,
    bool clearSelected = false,
    int? hintAtom,
  }) {
    final history = [...state.history, state.positions];
    state = state.copyWith(
      positions: positions,
      history: history.length > 200
          ? history.sublist(history.length - 200)
          : history,
      selectedAtom: selectedAtom,
      clearSelected: clearSelected,
      hintAtom: hintAtom,
      clearHint: hintAtom == null,
      isSolved: _engine.isSolved(state.puzzle, positions),
    );
  }
}
