import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'hex_match_engine.dart';

part 'hex_match_provider.g.dart';

@immutable
class HexMatchState extends PuzzleState {
  const HexMatchState({
    required this.puzzle,
    required this.rotations,
    this.history = const [],
    this.clockwise = true,
    this.hintTile,
    this.isSolved = false,
  });

  final HexMatchPuzzle puzzle;

  /// Per tile clockwise 60 degree turns from the solved position.
  final List<int> rotations;

  /// Past [rotations], oldest first, for undo.
  final List<List<int>> history;

  /// Which way a tap turns a tile. The board contract has no long
  /// press, so the second direction is a screen control that flips
  /// this flag; tap always turns the chosen way.
  final bool clockwise;

  /// The tile the hint just proved and turned.
  final int? hintTile;

  final bool isSolved;

  bool get canUndo => history.isNotEmpty;

  HexMatchState copyWith({
    List<int>? rotations,
    List<List<int>>? history,
    bool? clockwise,
    int? hintTile,
    bool clearHint = false,
    bool? isSolved,
  }) {
    return HexMatchState(
      puzzle: puzzle,
      rotations: rotations ?? this.rotations,
      history: history ?? this.history,
      clockwise: clockwise ?? this.clockwise,
      hintTile: clearHint ? null : (hintTile ?? this.hintTile),
      isSolved: isSolved ?? this.isSolved,
    );
  }
}

@riverpod
class HexMatchNotifier extends _$HexMatchNotifier {
  final HexMatchEngine _engine = const HexMatchEngine();

  @override
  HexMatchState build() => _newPuzzle();

  HexMatchState _newPuzzle() {
    final puzzle = _engine.generate();
    return HexMatchState(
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

  /// Tap turns the tile one step in the chosen direction.
  void tapTile(int tile) => rotate(tile, clockwise: state.clockwise);

  /// Turns one tile one 60 degree step. Every state is reversible, so
  /// there is no unwinnable board.
  void rotate(int tile, {required bool clockwise}) {
    if (state.isSolved) return;
    if (tile < 0 || tile >= state.puzzle.tileCount) return;
    final rotations = [...state.rotations];
    rotations[tile] =
        (rotations[tile] + (clockwise ? 1 : kHexMatchSideCount - 1)) %
            kHexMatchSideCount;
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
    rotations[found.tile] = found.rotation;
    _apply(rotations, hintTile: found.tile);
  }

  /// Drops the answer. Provider only: no button ships this.
  void solve() {
    if (state.isSolved) return;
    _apply(List<int>.filled(state.puzzle.tileCount, 0));
  }

  void _apply(List<int> rotations, {int? hintTile}) {
    final history = [...state.history, state.rotations];
    state = state.copyWith(
      rotations: rotations,
      history: history.length > 200
          ? history.sublist(history.length - 200)
          : history,
      hintTile: hintTile,
      clearHint: hintTile == null,
      isSolved: _engine.isSolved(state.puzzle, rotations),
    );
  }
}
