import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'push_boxes_engine.dart';

part 'push_boxes_provider.g.dart';

@immutable
class PushBoxesState extends PuzzleState {
  const PushBoxesState({
    required this.puzzle,
    required this.player,
    required this.boxes,
    this.history = const [],
    this.pushes = 0,
    this.hintBox,
    this.isSolved = false,
  });

  final PushBoxesPuzzle puzzle;
  final int player;
  final Set<int> boxes;

  /// Past positions, oldest first, for undo. Undo is not optional in this
  /// game: most pushes that look fine are fatal, so every step back must
  /// be one tap.
  final List<({int player, Set<int> boxes, int pushes})> history;

  /// Pushes made so far, against [PushBoxesPuzzle.par].
  final int pushes;

  /// The cell the hint just pushed a box onto, drawn highlighted.
  final int? hintBox;

  final bool isSolved;

  int get rows => puzzle.rows;
  int get cols => puzzle.cols;

  int get boxesHome => boxes.where(puzzle.goals.contains).length;

  /// Boxes in a proven dead place. Non-empty means the room cannot be
  /// finished from here and the screen must say so.
  Set<int> get deadBoxes =>
      const PushBoxesEngine().deadBoxes(puzzle, boxes);

  bool get isDead => deadBoxes.isNotEmpty;

  PushBoxesState copyWith({
    int? player,
    Set<int>? boxes,
    List<({int player, Set<int> boxes, int pushes})>? history,
    int? pushes,
    int? hintBox,
    bool clearHint = false,
    bool? isSolved,
  }) {
    return PushBoxesState(
      puzzle: puzzle,
      player: player ?? this.player,
      boxes: boxes ?? this.boxes,
      history: history ?? this.history,
      pushes: pushes ?? this.pushes,
      hintBox: clearHint ? null : (hintBox ?? this.hintBox),
      isSolved: isSolved ?? this.isSolved,
    );
  }
}

@riverpod
class PushBoxesNotifier extends _$PushBoxesNotifier {
  final PushBoxesEngine _engine = const PushBoxesEngine();

  @override
  PushBoxesState build() => _newPuzzle();

  PushBoxesState _newPuzzle() {
    final puzzle = _engine.generate();
    return PushBoxesState(
      puzzle: puzzle,
      player: puzzle.startPlayer,
      boxes: {...puzzle.startBoxes},
    );
  }

  void newGame() => state = _newPuzzle();

  /// Back to the dealt room, same level. Undoable, like any other move, so
  /// an accidental restart costs one undo, not the level.
  void restart() {
    if (state.pushes == 0 &&
        state.player == state.puzzle.startPlayer &&
        !state.isSolved) {
      return;
    }
    _apply(
      state.puzzle.startPlayer,
      {...state.puzzle.startBoxes},
      pushes: 0,
    );
  }

  /// One step in direction [dir] (0 up, 1 down, 2 left, 3 right): walk, or
  /// push the box in the way if the cell beyond it is free.
  void move(int dir) {
    if (state.isSolved) return;
    final next = _engine.move(state.puzzle, state.player, state.boxes, dir);
    if (next == null) return;
    _apply(
      next.player,
      next.boxes,
      pushes: state.pushes + (next.pushed ? 1 : 0),
    );
  }

  /// Tap a cell next to the player to step or push that way. Tapping the
  /// box beside the player pushes it; tapping anywhere else does nothing,
  /// so a stray tap never walks the player across the room.
  void tapCell(int cell) {
    if (state.isSolved) return;
    for (var dir = 0; dir < 4; dir++) {
      if (_engine.step(state.player, dir) == cell) {
        move(dir);
        return;
      }
    }
  }

  void undo() {
    if (state.history.isEmpty) return;
    final last = state.history.last;
    final history = [...state.history]..removeLast();
    state = state.copyWith(
      player: last.player,
      boxes: last.boxes,
      pushes: last.pushes,
      history: history,
      clearHint: true,
      isSolved: _engine.isSolved(state.puzzle, last.boxes),
    );
  }

  /// Applies the next push of an optimal line: the player walks to the box
  /// and pushes it, as one undoable move. In a dead room there is no line
  /// and the hint does nothing; the warning banner is already up.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.player, state.boxes);
    if (found == null) return;
    _apply(
      found.player,
      found.boxes,
      pushes: state.pushes + 1,
      hintBox: found.boxTo,
    );
  }

  /// Drops the answer, push by push through the hint path, as one move.
  /// Provider only: no button ships this.
  void solve() {
    if (state.isSolved) return;
    var player = state.player;
    var boxes = state.boxes;
    var pushes = state.pushes;
    while (!_engine.isSolved(state.puzzle, boxes)) {
      final found = _engine.hint(state.puzzle, player, boxes);
      if (found == null) return;
      player = found.player;
      boxes = found.boxes;
      pushes++;
    }
    _apply(player, boxes, pushes: pushes);
  }

  void _apply(
    int player,
    Set<int> boxes, {
    required int pushes,
    int? hintBox,
  }) {
    final history = [
      ...state.history,
      (player: state.player, boxes: state.boxes, pushes: state.pushes),
    ];
    state = state.copyWith(
      player: player,
      boxes: boxes,
      pushes: pushes,
      history:
          history.length > 400
              ? history.sublist(history.length - 400)
              : history,
      hintBox: hintBox,
      clearHint: hintBox == null,
      isSolved: _engine.isSolved(state.puzzle, boxes),
    );
  }
}
