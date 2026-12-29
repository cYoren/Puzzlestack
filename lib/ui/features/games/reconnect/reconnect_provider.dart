import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'reconnect_engine.dart';

part 'reconnect_provider.g.dart';

@immutable
class ReconnectState extends PuzzleState {
  const ReconnectState({
    required this.puzzle,
    required this.rotations,
    this.history = const [],
    this.clockwise = true,
    this.hintCell,
    this.isSolved = false,
  });

  final ReconnectPuzzle puzzle;

  /// Per cell clockwise quarter turns from the solved position.
  final List<int> rotations;

  /// Past [rotations], oldest first, for undo.
  final List<List<int>> history;

  /// Which way a tap turns a tile. The board contract has no long
  /// press, so the second direction is a screen control that flips
  /// this flag; tap always turns the chosen way.
  final bool clockwise;

  /// The tile the hint just proved and turned.
  final int? hintCell;

  final bool isSolved;

  int get rows => puzzle.rows;
  int get cols => puzzle.cols;

  bool get canUndo => history.isNotEmpty;

  ReconnectState copyWith({
    List<int>? rotations,
    List<List<int>>? history,
    bool? clockwise,
    int? hintCell,
    bool clearHint = false,
    bool? isSolved,
  }) {
    return ReconnectState(
      puzzle: puzzle,
      rotations: rotations ?? this.rotations,
      history: history ?? this.history,
      clockwise: clockwise ?? this.clockwise,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
      isSolved: isSolved ?? this.isSolved,
    );
  }
}

@riverpod
class ReconnectNotifier extends _$ReconnectNotifier {
  final ReconnectEngine _engine = const ReconnectEngine();

  @override
  ReconnectState build() => _newPuzzle();

  ReconnectState _newPuzzle() {
    final puzzle = _engine.generate();
    return ReconnectState(
      puzzle: puzzle,
      rotations: List<int>.of(puzzle.initialRotations),
    );
  }

  void newGame() => state = _newPuzzle();

  /// Back to the dealt scramble on the same board. Undoable, like any
  /// other move.
  void restart() {
    _apply(List<int>.of(state.puzzle.initialRotations));
  }

  /// Flips the tap direction. Not a board move, so no history entry.
  void setClockwise(bool clockwise) {
    if (state.clockwise == clockwise) return;
    state = state.copyWith(clockwise: clockwise);
  }

  /// Tap turns the tile one quarter turn in the chosen direction.
  void tapCell(int cell) => rotate(cell, clockwise: state.clockwise);

  /// Turns one tile one quarter turn. Every state is reversible, so
  /// there is no unwinnable board.
  void rotate(int cell, {required bool clockwise}) {
    if (state.isSolved) return;
    if (cell < 0 || cell >= state.puzzle.cellCount) return;
    final rotations = [...state.rotations];
    rotations[cell] = (rotations[cell] + (clockwise ? 1 : 3)) % 4;
    _apply(rotations);
  }

  void undo() {
    if (state.history.isEmpty) return;
    final rotations = state.history.last;
    final history = [...state.history]..removeLast();
    state = state.copyWith(
      rotations: rotations,
      history: history,
      clearHint: true,
      isSolved: _engine.isSolved(state.puzzle, rotations),
    );
  }

  /// Turns one tile to the rotation the rules prove.
  ///
  /// It applies the turn rather than outlining the tile, so the next
  /// hint is about a different tile and hinting always makes progress.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.rotations);
    if (found == null) return;
    final rotations = [...state.rotations];
    rotations[found.cell] = found.rotation;
    _apply(rotations, hintCell: found.cell);
  }

  /// Drops the answer. Provider only: no button ships this.
  void solve() {
    if (state.isSolved) return;
    _apply(List<int>.filled(state.puzzle.cellCount, 0));
  }

  void _apply(List<int> rotations, {int? hintCell}) {
    final history = [...state.history, state.rotations];
    state = state.copyWith(
      rotations: rotations,
      history: history.length > 200
          ? history.sublist(history.length - 200)
          : history,
      hintCell: hintCell,
      clearHint: hintCell == null,
      isSolved: _engine.isSolved(state.puzzle, rotations),
    );
  }
}
