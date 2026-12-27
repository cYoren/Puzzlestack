import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'linjat_engine.dart';

part 'linjat_provider.g.dart';

@immutable
class LinjatState extends PuzzleState {
  const LinjatState({
    required this.puzzle,
    required this.placements,
    this.history = const [],
    this.selectedClue,
    this.hintClue,
    this.isSolved = false,
  });

  final LinjatPuzzle puzzle;

  /// One entry per clue: the line the player grew, or null for not grown
  /// yet. Null is its own state, never a placement with a sentinel offset.
  final List<LinjatPlacement?> placements;

  /// Past [placements], oldest first, for undo.
  final List<List<LinjatPlacement?>> history;

  /// The clue the player last touched, drawn highlighted.
  final int? selectedClue;

  /// The clue the hint just proved and placed.
  final int? hintClue;

  final bool isSolved;

  int get rows => puzzle.rows;

  int get cols => puzzle.cols;

  int get coveredDots => puzzle.coveredDots(placements);

  int get totalDots => puzzle.dots.length;

  int get placedLines => placements.where((p) => p != null).length;

  LinjatState copyWith({
    List<LinjatPlacement?>? placements,
    List<List<LinjatPlacement?>>? history,
    int? selectedClue,
    bool clearSelected = false,
    int? hintClue,
    bool clearHint = false,
    bool? isSolved,
  }) {
    return LinjatState(
      puzzle: puzzle,
      placements: placements ?? this.placements,
      history: history ?? this.history,
      selectedClue: clearSelected ? null : (selectedClue ?? this.selectedClue),
      hintClue: clearHint ? null : (hintClue ?? this.hintClue),
      isSolved: isSolved ?? this.isSolved,
    );
  }
}

@riverpod
class LinjatNotifier extends _$LinjatNotifier {
  final LinjatEngine _engine = const LinjatEngine();

  @override
  LinjatState build() => _newPuzzle();

  LinjatState _newPuzzle() {
    final puzzle = _engine.generate();
    return LinjatState(
      puzzle: puzzle,
      placements: List<LinjatPlacement?>.filled(puzzle.clues.length, null),
    );
  }

  void newGame() => state = _newPuzzle();

  /// Clears every line on the same board. Undoable, like any other move.
  void restart() {
    if (state.placedLines == 0 && !state.isSolved) return;
    _apply(
      List<LinjatPlacement?>.filled(state.puzzle.clues.length, null),
      clearSelected: true,
    );
  }

  /// Tap a number to cycle its line through every legal placement and back
  /// to no line. Tap any other cell to select the clue whose line covers
  /// it, or clear the selection when no line does.
  ///
  /// The whole game is playable by tapping, which is what a Library card
  /// needs: no drag, no long press, and every state is reversible, so there
  /// is no unwinnable board.
  void tapCell(int cell) {
    if (state.isSolved) return;
    final clue = state.puzzle.clueIndexAt(cell);
    if (clue != null) {
      cycleClue(clue);
      return;
    }
    int? owner;
    for (var i = 0; i < state.puzzle.clues.length; i++) {
      final placement = state.placements[i];
      if (placement == null) continue;
      if (placement
          .cellsFor(state.puzzle.clues[i], state.puzzle.cols)
          .contains(cell)) {
        owner = i;
        break;
      }
    }
    state = owner == null
        ? state.copyWith(clearSelected: true, clearHint: true)
        : state.copyWith(selectedClue: owner, clearHint: true);
  }

  /// Cycles one clue: no line, then each legal placement in engine order,
  /// then back to no line.
  void cycleClue(int clue) {
    if (state.isSolved) return;
    final options = <LinjatPlacement?>[
      null,
      ..._engine.placementsFor(state.puzzle, clue),
    ];
    final current = options.indexOf(state.placements[clue]);
    final next = options[(current + 1) % options.length];
    final placements = [...state.placements];
    placements[clue] = next;
    _apply(placements, selectedClue: clue);
  }

  void undo() {
    if (state.history.isEmpty) return;
    final placements = state.history.last;
    final history = [...state.history]..removeLast();
    state = state.copyWith(
      placements: placements,
      history: history,
      clearHint: true,
      isSolved: _engine.isSolved(state.puzzle, placements),
    );
  }

  /// Writes one line the rules have proved.
  ///
  /// It applies the placement rather than outlining the clue, so the next
  /// hint is about a different clue and hinting always makes progress.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.placements);
    if (found == null) return;
    final placements = [...state.placements];
    placements[found.clue] = found.placement;
    _apply(placements, selectedClue: found.clue, hintClue: found.clue);
  }

  /// Drops the answer.
  void solve() {
    if (state.isSolved) return;
    _apply(
      [for (final placement in state.puzzle.solution) placement],
      clearSelected: true,
    );
  }

  void _apply(
    List<LinjatPlacement?> placements, {
    int? selectedClue,
    bool clearSelected = false,
    int? hintClue,
  }) {
    state = state.copyWith(
      placements: placements,
      history: [...state.history, state.placements],
      selectedClue: selectedClue,
      clearSelected: clearSelected,
      hintClue: hintClue,
      clearHint: hintClue == null,
      isSolved: _engine.isSolved(state.puzzle, placements),
    );
  }
}
