import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'rule_grids_engine.dart';

part 'rule_grids_provider.g.dart';

@immutable
class RuleGridsState extends PuzzleState {
  const RuleGridsState({
    required this.taskIndex,
    required this.canvas,
    required this.selectedColor,
    this.history = const [],
    this.hintCell,
    this.wrongCells = const {},
    this.checks = 0,
    this.isSolved = false,
  });

  /// Position on the curated shelf, 0 to [kRuleGridsTaskCount] - 1.
  final int taskIndex;

  /// The grid being painted, in the answer's shape.
  final RuleGrid canvas;

  /// The palette colour a tap paints with.
  final int selectedColor;

  /// Past canvases, oldest first, for undo.
  final List<RuleGrid> history;

  /// The cell the last hint revealed.
  final int? hintCell;

  /// Cells the last check found wrong. Cleared by the next paint, so
  /// the marks never describe a canvas that has already changed.
  final Set<int> wrongCells;

  /// How many times Check has been pressed on this task.
  final int checks;

  /// True only after a check found the canvas exact. Painting the
  /// answer without checking does not solve the task: check is the
  /// verb that judges, exactly.
  final bool isSolved;

  RuleGridsTask get task => const RuleGridsEngine().taskAt(taskIndex);
  int get rows => task.rows;
  int get cols => task.cols;
  bool get canUndo => history.isNotEmpty;

  RuleGridsState copyWith({
    RuleGrid? canvas,
    int? selectedColor,
    List<RuleGrid>? history,
    int? hintCell,
    bool clearHint = false,
    Set<int>? wrongCells,
    int? checks,
    bool? isSolved,
  }) {
    return RuleGridsState(
      taskIndex: taskIndex,
      canvas: canvas ?? this.canvas,
      selectedColor: selectedColor ?? this.selectedColor,
      history: history ?? this.history,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
      wrongCells: wrongCells ?? this.wrongCells,
      checks: checks ?? this.checks,
      isSolved: isSolved ?? this.isSolved,
    );
  }
}

@riverpod
class RuleGridsNotifier extends _$RuleGridsNotifier {
  final RuleGridsEngine _engine = const RuleGridsEngine();

  @override
  RuleGridsState build() => _deal(0);

  RuleGridsState _deal(int taskIndex) {
    final index = taskIndex % kRuleGridsTaskCount;
    final task = _engine.taskAt(index);
    final palette = task.palette;
    return RuleGridsState(
      taskIndex: index,
      canvas: task.initialCanvas,
      selectedColor: palette.firstWhere((c) => c != 0, orElse: () => 1),
    );
  }

  /// Next task on the shelf, wrapping after the last. Curated order,
  /// easiest first, so a new game is the next lesson, not a reshuffle.
  void newGame() => state = _deal(state.taskIndex + 1);

  /// Deal a named shelf position. For tests and a future shelf picker.
  void loadTask(int taskIndex) => state = _deal(taskIndex);

  /// Back to the starting canvas on the same task. Undoable, like any
  /// other move.
  void restart() {
    if (state.isSolved) return;
    _apply(state.task.initialCanvas);
  }

  /// Picking a colour is not a board move, so no history entry.
  void selectColor(int color) {
    if (!state.task.palette.contains(color)) return;
    if (state.selectedColor == color) return;
    state = state.copyWith(selectedColor: color);
  }

  /// Tap paints one cell with the selected colour. Painting a cell its
  /// current colour is a no-op, so stray taps cost no undo step.
  void paintCell(int cell) {
    if (state.isSolved) return;
    final task = state.task;
    if (cell < 0 || cell >= task.cellCount) return;
    final r = cell ~/ task.cols;
    final c = cell % task.cols;
    if (state.canvas[r][c] == state.selectedColor) return;
    final canvas = ruleGridsCopy(state.canvas);
    canvas[r][c] = state.selectedColor;
    _apply(canvas);
  }

  void undo() {
    if (state.history.isEmpty) return;
    final canvas = state.history.last;
    final history = [...state.history]..removeLast();
    state = state.copyWith(
      canvas: canvas,
      history: history,
      clearHint: true,
      wrongCells: const {},
      isSolved: false,
    );
  }

  /// Reveals one wrong cell: paints it its answer colour and marks it.
  /// One cell only, so the rule still has to be found. On an exact
  /// canvas there is nothing to reveal and hint does nothing; the
  /// player still presses Check to finish.
  void hint() {
    if (state.isSolved) return;
    final cell = _engine.hintCell(state.task, state.canvas);
    if (cell == null) return;
    final canvas = ruleGridsCopy(state.canvas);
    canvas[cell ~/ state.cols][cell % state.cols] =
        state.task.testOutput[cell ~/ state.cols][cell % state.cols];
    _apply(canvas, hintCell: cell);
  }

  /// Judges the canvas exactly. Exact solves the task; anything else
  /// marks the wrong cells and counts the check, so the player learns
  /// how close the guess was without being shown the answer.
  void check() {
    if (state.isSolved) return;
    final wrong = _engine.wrongCells(state.task, state.canvas);
    state = state.copyWith(
      wrongCells: wrong.toSet(),
      checks: state.checks + 1,
      isSolved: wrong.isEmpty,
    );
  }

  /// Drops the answer. Provider only: no button ships this.
  void solve() {
    if (state.isSolved) return;
    _apply(ruleGridsCopy(state.task.testOutput));
  }

  void _apply(RuleGrid canvas, {int? hintCell}) {
    final history = [...state.history, state.canvas];
    state = state.copyWith(
      canvas: canvas,
      history: history.length > 200
          ? history.sublist(history.length - 200)
          : history,
      hintCell: hintCell,
      clearHint: hintCell == null,
      wrongCells: const {},
      isSolved: false,
    );
  }
}
