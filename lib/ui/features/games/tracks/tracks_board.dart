import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'tracks_engine.dart';
import 'tracks_provider.dart';

/// Tracks on the board contract.
///
/// A piece is drawn as segments from the cell centre to each linked
/// edge, so straights and corners read as track and parallel pieces
/// that touch without linking stay visibly separate. Given pieces are
/// structure-coloured on a washed tile; pieces the player lays are
/// primary. A and B sit in the margin outside the left and right edges
/// with a stub into their cells. Row counts sit in the left margin and
/// column counts in the top margin, green when the line holds its
/// count and red when it holds too many.
///
/// Input is what the contract supports: a drag from a cell to one
/// neighbouring target lays or lifts that segment, a tap marks blank
/// or erases. There is no continuous stroke in the shared engine, so
/// this board does not pretend to offer one.
class TracksBoard extends GridBoard<TracksState> {
  TracksBoard({required this.state});

  @override
  final TracksState state;

  final TracksEngine _engine = const TracksEngine();

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  /// Room for the counts on the left and top, and for A and B outside
  /// the left and right edges.
  @override
  double get margin => 0.17;

  @override
  double get gapFraction => 0.08;

  @override
  List<ElementRef> get celebrationElements => [
        for (final cell in state.puzzle.path)
          ElementRef(GridBoard.cellKind, cell ~/ cols, cell % cols),
      ];

  int _index(ElementRef element) => element.a * cols + element.b;

  @override
  List<PuzzleMove<TracksState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    final from = _index(element);
    final moves = <PuzzleMove<TracksState>>[];
    for (var dir = 0; dir < 4; dir++) {
      final row = element.a + const [-1, 0, 1, 0][dir];
      final col = element.b + const [0, 1, 0, -1][dir];
      if (!inBounds(row, col)) continue;
      final to = row * cols + col;
      if (_engine.applyDraw(state.puzzle, state.pieces, from, to) == null) {
        continue;
      }
      moves.add(
        PuzzleMove<TracksState>(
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
  PuzzleMove<TracksState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    if (_engine.applyTap(state.puzzle, state.pieces, _index(element)) ==
        null) {
      return null;
    }
    return PuzzleMove<TracksState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final index = _index(element);
    final piece = state.pieces[index];
    if (index == state.puzzle.start) return 'A cell';
    if (index == state.puzzle.goal) return 'B cell';
    if (state.puzzle.isGiven(index)) return 'given track piece';
    if (piece > 0) return 'track piece';
    if (piece == kTracksBlank) return 'blank';
    return null;
  }

  @override
  bool isFixed(ElementRef element) =>
      isCell(element) && state.puzzle.isGiven(_index(element));

  @override
  String get semanticsDetails {
    final puzzle = state.puzzle;
    return 'Lay one track from A at row ${puzzle.rowOf(puzzle.start) + 1} '
        'to B at row ${puzzle.rowOf(puzzle.goal) + 1}. '
        'Row counts ${puzzle.rowCounts.join(', ')}. '
        'Column counts ${puzzle.colCounts.join(', ')}. '
        '${puzzle.givenCount} given pieces.';
  }

  @override
  String? describeTap(ElementRef element) =>
      tapMove(element) == null ? null : 'mark blank or erase';

  void _segment(
    PuzzleCanvas canvas,
    Rect rect,
    int dir,
    Color color,
    double width,
  ) {
    final centre = rect.center;
    final end = switch (dir) {
      kDirNorth => Offset(centre.dx, rect.top - rect.height * 0.08),
      kDirEast => Offset(rect.right + rect.width * 0.08, centre.dy),
      kDirSouth => Offset(centre.dx, rect.bottom + rect.height * 0.08),
      _ => Offset(rect.left - rect.width * 0.08, centre.dy),
    };
    canvas.line(centre, end, color: color, width: width);
  }

  @override
  void paintCell(PuzzleCanvas canvas, TracksState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final index = row * cols + col;
    final rect = cellRect(row, col);
    final piece = state.pieces[index];
    final given = state.puzzle.isGiven(index);
    final hinted = state.hintCell == index;

    marks.tile(
      rect,
      fill: given
          ? marks.wash(MarkRole.structure, 0.22)
          : canvas.palette.surface,
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 6,
    );

    if (piece > 0) {
      final color =
          given ? canvas.palette.structure : canvas.palette.primary;
      final width = rect.width * canvas.size.width * 0.20;
      for (var dir = 0; dir < 4; dir++) {
        if (piece & (1 << dir) != 0) {
          _segment(canvas, rect, dir, color, width);
        }
      }
      canvas.dot(
        rect.center,
        canvas.radiusFor(rect, 0.11),
        color: color,
      );
      if (given) {
        marks.ringMark(rect, role: MarkRole.muted, size: 0.34, weight: 1.6);
      }
    } else if (piece == kTracksBlank) {
      marks.crossMark(rect, role: MarkRole.muted, size: 0.30, weight: 2.0);
    }
    if (hinted) marks.hint(rect);
  }

  @override
  void paint(PuzzleCanvas canvas, TracksState state) {
    super.paint(canvas, state);
    final palette = canvas.palette;
    final puzzle = state.puzzle;
    final fontSize = canvas.fontSizeFor(cellRect(0, 0), 0.42);

    // The stubs from A and B into their cells, always laid: the track
    // enters and leaves here whatever the player does.
    final startRect = cellRect(puzzle.rowOf(puzzle.start), 0);
    final goalRect = cellRect(puzzle.rowOf(puzzle.goal), cols - 1);
    final stubWidth = startRect.width * canvas.size.width * 0.20;
    canvas.line(
      Offset(startRect.left - startRect.width * 0.82, startRect.center.dy),
      Offset(startRect.left - startRect.width * 0.08, startRect.center.dy),
      color: palette.structure,
      width: stubWidth,
    );
    canvas.line(
      Offset(goalRect.right + goalRect.width * 0.08, goalRect.center.dy),
      Offset(goalRect.right + goalRect.width * 0.82, goalRect.center.dy),
      color: palette.structure,
      width: stubWidth,
    );
    canvas.text(
      'A',
      Rect.fromCenter(
        center: Offset(
          startRect.left - startRect.width * 1.15,
          startRect.center.dy,
        ),
        width: startRect.width,
        height: startRect.height,
      ),
      color: palette.primary,
      fontSize: fontSize,
      weight: FontWeight.w900,
    );
    canvas.text(
      'B',
      Rect.fromCenter(
        center: Offset(
          goalRect.right + goalRect.width * 1.15,
          goalRect.center.dy,
        ),
        width: goalRect.width,
        height: goalRect.height,
      ),
      color: palette.primary,
      fontSize: fontSize,
      weight: FontWeight.w900,
    );

    // Row counts in the left margin. The A stub passes behind the
    // start row count, so counts get a bed-coloured halo first.
    for (var row = 0; row < rows; row++) {
      final rect = cellRect(row, 0);
      final count = puzzle.rowCounts[row];
      final laid = _rowLaid(row);
      final centre = Offset(rect.left - rect.width * 0.55, rect.center.dy);
      canvas.dot(
        centre,
        canvas.radiusFor(rect, 0.30),
        color: palette.bed,
      );
      canvas.text(
        '$count',
        Rect.fromCenter(
          center: centre,
          width: rect.width,
          height: rect.height,
        ),
        color: laid == count
            ? palette.success
            : laid > count
                ? palette.error
                : palette.muted,
        fontSize: fontSize,
        weight: FontWeight.w900,
      );
    }

    for (var col = 0; col < cols; col++) {
      final rect = cellRect(0, col);
      final count = puzzle.colCounts[col];
      final laid = _colLaid(col);
      canvas.text(
        '$count',
        Rect.fromCenter(
          center: Offset(rect.center.dx, rect.top - rect.height * 0.62),
          width: rect.width,
          height: rect.height,
        ),
        color: laid == count
            ? palette.success
            : laid > count
                ? palette.error
                : palette.muted,
        fontSize: fontSize,
        weight: FontWeight.w900,
      );
    }
  }

  int _rowLaid(int row) {
    var count = 0;
    for (var col = 0; col < cols; col++) {
      if (state.pieces[row * cols + col] > 0) count++;
    }
    return count;
  }

  int _colLaid(int col) {
    var count = 0;
    for (var row = 0; row < rows; row++) {
      if (state.pieces[row * cols + col] > 0) count++;
    }
    return count;
  }
}
