import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'rule_grids_engine.dart';
import 'rule_grids_provider.dart';

/// The ten paint colours, by the engine's colour numbers. Background is
/// near-black in both themes: the examples, the test input and the
/// canvas all read as the same kind of grid, and a painted colour means
/// the same thing in each. These are game colours, not theme roles, so
/// they are fixed values on purpose.
const List<Color> kRuleGridsColors = [
  Color(0xFF1A1A1E), // 0 background
  Color(0xFF2E7CF6), // 1 blue
  Color(0xFFE5484D), // 2 red
  Color(0xFF30A46C), // 3 green
  Color(0xFFFFC53D), // 4 yellow
  Color(0xFF8B8D98), // 5 grey
  Color(0xFFE93D82), // 6 pink
  Color(0xFFF76B15), // 7 orange
  Color(0xFF53C7E8), // 8 sky
  Color(0xFF8E3B2F), // 9 maroon
];

/// Rule Grids canvas on the board contract.
///
/// The board is only the paintable output grid. Example pairs and the
/// test input are small static grids the screen draws with
/// [RuleGridsMiniGrid]; they are reading material, not board elements,
/// so they take no taps and no celebration. Input is tap to paint with
/// the palette colour the screen selected. Cells the last check found
/// wrong carry the error stroke until the next paint, and the cell a
/// hint revealed carries a ring.
class RuleGridsBoard extends GridBoard<RuleGridsState> {
  RuleGridsBoard({required this.state});

  @override
  final RuleGridsState state;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get gapFraction => 0.08;

  @override
  List<ElementRef> get celebrationElements => [
        for (var cell = 0; cell < state.task.cellCount; cell++)
          ElementRef(GridBoard.cellKind, cell ~/ cols, cell % cols),
      ];

  @override
  List<PuzzleMove<RuleGridsState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    return [
      PuzzleMove<RuleGridsState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<RuleGridsState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<RuleGridsState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final cell = element.a * cols + element.b;
    final name = kRuleGridsColorNames[state.canvas[element.a][element.b]];
    if (cell == state.hintCell) return '$name cell, revealed by hint';
    if (state.wrongCells.contains(cell)) return '$name cell, wrong';
    return '$name cell';
  }

  @override
  String get semanticsDetails =>
      'Study the example pairs, then paint the grid the hidden rule '
      'makes from the test grid. Press check when you think it is exact.';

  @override
  String? describeTap(ElementRef element) => tapMove(element) == null
      ? null
      : 'paint ${kRuleGridsColorNames[state.selectedColor]}';

  @override
  void paintCell(PuzzleCanvas canvas, RuleGridsState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final cell = row * cols + col;
    final rect = cellRect(row, col);
    marks.tile(
      rect,
      fill: kRuleGridsColors[state.canvas[row][col]],
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 6,
    );
    if (state.wrongCells.contains(cell)) marks.hint(rect);
    if (cell == state.hintCell) {
      marks.ringMark(rect, role: MarkRole.primary, size: 0.52, weight: 2.2);
    }
  }
}

/// A small read-only grid: one example side, or the test input.
///
/// Plain containers, not a board: no taps, no state. Cell size is the
/// caller's, sized so the tallest grid on the shelf still fits the
/// examples strip at 320dp.
class RuleGridsMiniGrid extends StatelessWidget {
  const RuleGridsMiniGrid({
    super.key,
    required this.grid,
    required this.cellSize,
    required this.semanticsLabel,
  });

  final RuleGrid grid;
  final double cellSize;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final row in grid)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final value in row)
                  Container(
                    width: cellSize,
                    height: cellSize,
                    margin: const EdgeInsets.all(0.5),
                    decoration: BoxDecoration(
                      color: kRuleGridsColors[value],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
