import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'aquarium_engine.dart';

part 'aquarium_provider.g.dart';

@immutable
class AquariumState extends PuzzleState {
  const AquariumState({
    required this.puzzle,
    required this.levels,
    this.history = const [],
    this.isSolved = false,
    this.hintTank,
  });

  final AquariumPuzzle puzzle;

  /// Per tank, the option index of the level the player has set. Every tank
  /// starts empty, which is a real level, not an untouched state: the board
  /// the player sees is always a legal filling, just usually the wrong one.
  final List<int> levels;

  /// Previous [levels], oldest first, one snapshot per move. Undo pops the
  /// last one. Snapshots are whole level lists because a move is one tank:
  /// ten small integers are cheaper than a diff format.
  final List<List<int>> history;

  final bool isSolved;

  /// The tank the hint just proved and set.
  final int? hintTank;

  int get rows => puzzle.rows;

  int get cols => puzzle.cols;

  /// Per cell, [kAquariumWater] or [kAquariumDry], derived from [levels] so
  /// the marks can never disagree with the tank levels they paint.
  List<int> get marks => puzzle.marksFor(levels);

  /// Filled cells right now, for the HUD.
  int get filled => marks.where((mark) => mark == kAquariumWater).length;

  bool get canUndo => history.isNotEmpty;

  AquariumState copyWith({
    List<int>? levels,
    List<List<int>>? history,
    bool? isSolved,
    int? hintTank,
    bool clearHint = false,
  }) {
    return AquariumState(
      puzzle: puzzle,
      levels: levels ?? this.levels,
      history: history ?? this.history,
      isSolved: isSolved ?? this.isSolved,
      hintTank: clearHint ? null : (hintTank ?? this.hintTank),
    );
  }
}

@riverpod
class AquariumNotifier extends _$AquariumNotifier {
  final AquariumEngine _engine = const AquariumEngine();

  @override
  AquariumState build() => _newPuzzle();

  AquariumState _newPuzzle() {
    final puzzle = _engine.generate();
    return AquariumState(
      puzzle: puzzle,
      levels: [
        for (var tank = 0; tank < puzzle.tankCount; tank++)
          puzzle.emptyLevel(tank),
      ],
    );
  }

  void newGame() => state = _newPuzzle();

  /// Same board, every tank drained, history cleared.
  void restart() {
    state = AquariumState(
      puzzle: state.puzzle,
      levels: [
        for (var tank = 0; tank < state.puzzle.tankCount; tank++)
          state.puzzle.emptyLevel(tank),
      ],
    );
  }

  /// One tap on a cell sets its whole tank.
  ///
  /// Tap a dry slice to fill the tank up to that row; tap water to drain the
  /// tank to below that row. One decision is one tap, which is what a card
  /// in the feed needs: no drag, no long press, no cycling through levels.
  void tapCell(int row, int col) {
    if (state.isSolved) return;
    final tank = state.puzzle.tankOf[state.puzzle.cell(row, col)];
    final level = state.puzzle.levelAfterTap(state.levels, row, col);
    setLevel(tank, level);
  }

  /// Sets one tank to one level, through the same path a tap takes.
  void setLevel(int tank, int level) {
    if (state.isSolved) return;
    if (state.levels[tank] == level) return;
    final levels = [...state.levels];
    levels[tank] = level;
    _apply(levels);
  }

  /// Writes one tank level the rules have proved.
  ///
  /// It *applies* the level rather than outlining the tank. An outline
  /// cannot say how full the tank should be, and a player who had set the
  /// tank wrong would press hint and see the same outline again, learning
  /// nothing. Applying also means the next hint is about a different tank,
  /// so hinting makes progress instead of repeating itself.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.levels);
    if (found == null) return;
    final levels = [...state.levels];
    levels[found.tank] = found.level;
    _apply(levels, hintTank: found.tank);
  }

  /// Back one move. Works after solving too, so a finished board can be
  /// reopened instead of being a dead end.
  void undo() {
    if (state.history.isEmpty) return;
    final levels = state.history.last;
    state = state.copyWith(
      levels: levels,
      history: state.history.sublist(0, state.history.length - 1),
      isSolved: _engine.isSolved(state.puzzle, levels),
      clearHint: true,
    );
  }

  /// Drops the answer.
  void solve() {
    if (state.isSolved) return;
    _apply([...state.puzzle.solutionLevels]);
  }

  void _apply(List<int> levels, {int? hintTank}) {
    final next = state.copyWith(
      levels: levels,
      history: [...state.history, state.levels],
      hintTank: hintTank,
      clearHint: hintTank == null,
    );
    state = next.copyWith(isSolved: _engine.isSolved(state.puzzle, levels));
  }
}
