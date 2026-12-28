import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'country_road_engine.dart';
import 'country_road_provider.dart';

/// Country Road on the board contract.
///
/// Regions carry a faint alternating wash and bold borders, because
/// the region is the unit the player reasons about: which two borders
/// the loop crosses, and how many of the region cells it takes. A loop
/// piece is drawn as segments from the cell centre to each linked
/// edge, primary coloured, so the road reads as one line through the
/// regions. A region number sits in a badge in the top-left corner of
/// its cell, clear of the loop segments, and dims once the player's
/// loop count in that region matches it. An unused mark is the house
/// cross.
///
/// Input is what the contract supports: a drag from a cell to one
/// neighbouring target lays or lifts that segment, a tap marks unused
/// or erases. There is no continuous stroke in the shared engine, so
/// this board does not pretend to offer one.
class CountryRoadBoard extends GridBoard<CountryRoadState> {
  CountryRoadBoard({required this.state});

  @override
  final CountryRoadState state;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get gapFraction => 0.04;

  @override
  List<ElementRef> get celebrationElements => [
    for (var cell = 0; cell < state.puzzle.cellCount; cell++)
      if (state.puzzle.solution[cell] != 0)
        ElementRef(GridBoard.cellKind, cell ~/ cols, cell % cols),
  ];

  int _index(ElementRef element) => element.a * cols + element.b;

  @override
  List<PuzzleMove<CountryRoadState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    final from = _index(element);
    const engine = CountryRoadEngine();
    final moves = <PuzzleMove<CountryRoadState>>[];
    for (var dir = 0; dir < 4; dir++) {
      final row = element.a + const [-1, 0, 1, 0][dir];
      final col = element.b + const [0, 1, 0, -1][dir];
      if (!inBounds(row, col)) continue;
      final to = row * cols + col;
      if (engine.applyDraw(state.puzzle, state.pieces, from, to) == null) {
        continue;
      }
      moves.add(
        PuzzleMove<CountryRoadState>(
          kind: MoveKind.place,
          source: element,
          target: cell(row, col),
          apply: (current) => current,
        ),
      );
    }
    return moves;
  }

  @override
  PuzzleMove<CountryRoadState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    const engine = CountryRoadEngine();
    if (engine.applyTap(state.puzzle, state.pieces, _index(element)) == null) {
      return null;
    }
    return PuzzleMove<CountryRoadState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final index = _index(element);
    final region = state.puzzle.regions[index];
    final clueRegion = state.puzzle.clueRegionAt(index);
    final piece = state.pieces[index];
    if (clueRegion != null) {
      return 'region ${region + 1}, number '
          '${state.puzzle.clues[clueRegion]}';
    }
    if (piece > 0) return 'region ${region + 1}, loop';
    if (piece == kCountryRoadUnused) {
      return 'region ${region + 1}, unused';
    }
    return 'region ${region + 1}';
  }

  @override
  String get semanticsDetails {
    final numbers = [
      for (final entry in state.puzzle.clues.entries)
        'region ${entry.key + 1} holds ${entry.value}',
    ].join(', ');
    return 'Draw one loop through every region once. $numbers. '
        'Two unused cells may not touch across a region border.';
  }

  @override
  String? describeTap(ElementRef element) =>
      tapMove(element) == null ? null : 'mark unused or erase';

  void _segment(
    PuzzleCanvas canvas,
    Rect rect,
    int dir,
    Color color,
    double width,
  ) {
    final centre = rect.center;
    final end = switch (dir) {
      kCountryRoadNorth => Offset(centre.dx, rect.top - rect.height * 0.04),
      kCountryRoadEast => Offset(rect.right + rect.width * 0.04, centre.dy),
      kCountryRoadSouth => Offset(centre.dx, rect.bottom + rect.height * 0.04),
      _ => Offset(rect.left - rect.width * 0.04, centre.dy),
    };
    canvas.line(centre, end, color: color, width: width);
  }

  @override
  void paintCell(
    PuzzleCanvas canvas,
    CountryRoadState state,
    int row,
    int col,
  ) {
    final marks = PuzzleMarks(canvas, fraction: 0.96);
    final index = row * cols + col;
    final rect = cellRect(row, col);
    final region = state.puzzle.regions[index];
    final piece = state.pieces[index];

    marks.tile(
      rect,
      fill: region.isEven
          ? marks.wash(MarkRole.primary, 0.10)
          : marks.wash(MarkRole.structure, 0.12),
      stroke: canvas.palette.line.withValues(alpha: 0.45),
      radius: 4,
    );

    if (piece > 0) {
      final color = canvas.palette.primary;
      final width = rect.width * canvas.size.width * 0.20;
      for (var dir = 0; dir < 4; dir++) {
        if (piece & (1 << dir) != 0) {
          _segment(canvas, rect, dir, color, width);
        }
      }
      canvas.dot(rect.center, canvas.radiusFor(rect, 0.11), color: color);
    } else if (piece == kCountryRoadUnused) {
      marks.crossMark(rect, role: MarkRole.muted, size: 0.30, weight: 2.0);
    }

    // Bold region borders over the wash and the loop, so the partition
    // stays readable where the road crosses it.
    final border = canvas.palette.structure;
    const borderWidth = 3.0;
    bool otherRegion(int r, int c) =>
        !inBounds(r, c) || state.puzzle.regions[r * cols + c] != region;
    if (otherRegion(row - 1, col)) {
      canvas.line(
        rect.topLeft,
        rect.topRight,
        color: border,
        width: borderWidth,
      );
    }
    if (otherRegion(row + 1, col)) {
      canvas.line(
        rect.bottomLeft,
        rect.bottomRight,
        color: border,
        width: borderWidth,
      );
    }
    if (otherRegion(row, col - 1)) {
      canvas.line(
        rect.topLeft,
        rect.bottomLeft,
        color: border,
        width: borderWidth,
      );
    }
    if (otherRegion(row, col + 1)) {
      canvas.line(
        rect.topRight,
        rect.bottomRight,
        color: border,
        width: borderWidth,
      );
    }

    final clueRegion = state.puzzle.clueRegionAt(index);
    if (clueRegion != null) {
      final satisfied = state.puzzle.isClueSatisfied(state.pieces, clueRegion);
      final badgeCentre = Offset(
        rect.left + rect.width * 0.24,
        rect.top + rect.height * 0.24,
      );
      canvas.dot(
        badgeCentre,
        canvas.radiusFor(rect, 0.20),
        color: canvas.palette.surface,
      );
      canvas.ring(
        badgeCentre,
        canvas.radiusFor(rect, 0.20),
        color: canvas.palette.structure,
        width: 1.6,
      );
      canvas.text(
        '${state.puzzle.clues[clueRegion]}',
        Rect.fromCenter(
          center: badgeCentre,
          width: rect.width * 0.44,
          height: rect.height * 0.44,
        ),
        color: satisfied
            ? canvas.palette.muted.withValues(alpha: 0.55)
            : canvas.palette.ink,
        fontSize: canvas.fontSizeForSquare(rect, 0.30),
        weight: FontWeight.w900,
      );
    }
    if (index == state.hintCell) marks.hint(rect);
  }
}
