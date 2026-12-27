import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'black_box_engine.dart';
import 'black_box_provider.dart';

/// Black Box on the board contract.
///
/// The board is the box plus a segmented strip on every side: one segment
/// per row or column, aligned with it, so the tap target is the segment,
/// not a small dot. At 5x5 the margin is one seventh of the board, which
/// makes a strip segment the same size as a cell: 5 cells plus 2 strips
/// at 44dp is 308dp, inside 320dp.
///
/// In real play only markers show. A beam that exits pairs its entry and
/// exit segments with the same letter and colour. A hit is a burst on the
/// entry segment. A reflection is a U-turn arrow on the same segment.
/// The beam path itself is drawn only in the visible teaching stages,
/// where the balls are on screen and cause and effect must be seen
/// together; drawing it in real play would give the game away.
class BlackBoxBoard extends GridBoard<BlackBoxState> {
  BlackBoxBoard({required this.state});

  @override
  final BlackBoxState state;

  static const String entryKind = 'entry';

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  /// One cell of room on every side for the entry strips, so a strip
  /// segment is cell-sized at both 4x4 teaching and 5x5 feed sizes.
  @override
  double get margin => 1 / (cols + 2);

  @override
  double get gapFraction => 0.04;

  ElementRef entryRef(int entry) => ElementRef(entryKind, entry);

  bool isEntry(ElementRef element) => element.kind == entryKind;

  @override
  List<ElementRef> get elements => [
        ...cells,
        for (var entry = 0; entry < state.puzzle.entryCount; entry++)
          entryRef(entry),
      ];

  @override
  Rect? boundsOf(ElementRef element) =>
      isEntry(element) ? entryRect(element.a) : super.boundsOf(element);

  /// The strip segment for [entry], in normalised coordinates.
  Rect entryRect(int entry) {
    const inset = 0.008;
    final strip = margin - 2 * inset;
    if (entry < cols) {
      return Rect.fromLTWH(
        margin + entry * cellWidth,
        inset,
        cellWidth,
        strip,
      );
    }
    if (entry < cols + rows) {
      final row = entry - cols;
      return Rect.fromLTWH(
        1 - margin + inset,
        margin + row * cellHeight,
        strip,
        cellHeight,
      );
    }
    if (entry < 2 * cols + rows) {
      final col = entry - cols - rows;
      return Rect.fromLTWH(
        margin + col * cellWidth,
        1 - margin + inset,
        cellWidth,
        strip,
      );
    }
    final row = entry - 2 * cols - rows;
    return Rect.fromLTWH(
      inset,
      margin + row * cellHeight,
      strip,
      cellHeight,
    );
  }

  @override
  List<PuzzleMove<BlackBoxState>> movesFor(ElementRef element) {
    final move = tapMove(element);
    return move == null ? const [] : [move];
  }

  @override
  PuzzleMove<BlackBoxState>? tapMove(ElementRef element) {
    if (state.isSolved) return null;
    if (isEntry(element)) {
      return PuzzleMove<BlackBoxState>(
        kind: MoveKind.place,
        source: element,
        apply: (current) => current,
      );
    }
    if (isCell(element) && !state.mode.ballsVisible) {
      return PuzzleMove<BlackBoxState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      );
    }
    return null;
  }

  @override
  String get semanticsShape =>
      '$rows by $cols grid, ${state.puzzle.ballCount} '
      '${state.mode.ballsVisible ? 'visible' : 'hidden'} balls, '
      '${state.beamsFired} beams fired';

  @override
  String describeElement(ElementRef element) {
    if (isEntry(element)) return 'beam entry ${element.a + 1}';
    return super.describeElement(element);
  }

  @override
  String? valueOf(ElementRef element) {
    if (isEntry(element)) {
      final beam = _beamAt(element.a);
      if (beam == null) return null;
      return switch (beam.kindFor(state.puzzle)) {
        BlackBoxOutcomeKind.hit => 'hit',
        BlackBoxOutcomeKind.reflection => 'reflection',
        BlackBoxOutcomeKind.exit =>
          'beam ${_letter(state.beams.indexOf(beam))}',
      };
    }
    if (isCell(element)) {
      final cell = element.a * cols + element.b;
      if (state.mode.ballsVisible || state.isSolved) {
        return state.puzzle.isBall(cell) ? 'ball' : null;
      }
      return switch (state.marks[cell]) {
        kBlackBoxBall => 'marked ball',
        kBlackBoxEmpty => 'marked empty',
        _ => null,
      };
    }
    return null;
  }

  /// The beam that owns [entry] as its entry or its exit, if any.
  BlackBoxBeam? _beamAt(int entry) {
    for (final beam in state.beams) {
      if (beam.entry == entry || beam.exitEntryFor(state.puzzle) == entry) {
        return beam;
      }
    }
    return null;
  }

  String _letter(int beamIndex) =>
      String.fromCharCode(0x41 + beamIndex % 26);

  /// Pair colour per beam. The letter is the pair; the colour only helps
  /// the eye follow it across the box.
  Color _pairColor(int beamIndex) => HSLColor.fromAHSL(
        1,
        (beamIndex * 47) % 360,
        0.65,
        0.45,
      ).toColor();

  @override
  void paintCell(PuzzleCanvas canvas, BlackBoxState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final cell = row * cols + col;
    final rect = cellRect(row, col);

    marks.tile(
      rect,
      fill: canvas.palette.surface,
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 4,
    );

    final revealed = state.mode.ballsVisible || state.isSolved;
    if (revealed && state.puzzle.isBall(cell)) {
      // The real ball: a solid ink disc. A player mark is primary, so
      // the two never read as the same thing before the reveal.
      canvas.dot(
        rect.center,
        canvas.radiusFor(rect, 0.34),
        color: canvas.palette.ink,
      );
      canvas.dot(
        rect.center - Offset(rect.width * 0.10, rect.height * 0.10),
        canvas.radiusFor(rect, 0.09),
        color: canvas.palette.surface.withValues(alpha: 0.85),
      );
    } else if (!revealed && state.marks[cell] == kBlackBoxBall) {
      canvas.dot(
        rect.center,
        canvas.radiusFor(rect, 0.34),
        color: canvas.palette.primary,
      );
    } else if (!revealed && state.marks[cell] == kBlackBoxEmpty) {
      marks.dotMark(rect, role: MarkRole.muted, size: 0.16);
    }

    if (state.hintCell == cell) marks.hint(rect);
  }

  @override
  void paintElement(
    PuzzleCanvas canvas,
    BlackBoxState state,
    ElementRef element,
  ) {
    if (isEntry(element)) {
      _paintEntry(canvas, element.a);
    } else {
      super.paintElement(canvas, state, element);
    }
  }

  @override
  void paint(PuzzleCanvas canvas, BlackBoxState state) {
    super.paint(canvas, state);
    if (state.mode.ballsVisible) _paintTeachingPaths(canvas);
    for (var entry = 0; entry < state.puzzle.entryCount; entry++) {
      _paintEntry(canvas, entry);
    }
  }

  /// Beam paths, teaching only. Earlier beams stay faint so the stage
  /// reads as one lesson; the beam just fired is full strength.
  void _paintTeachingPaths(PuzzleCanvas canvas) {
    const engine = BlackBoxEngine();
    for (var i = 0; i < state.beams.length; i++) {
      final trace = engine.trace(state.puzzle, state.beams[i].entry);
      final last = i == state.beams.length - 1;
      final color = canvas.palette.primary
          .withValues(alpha: last ? 1.0 : 0.30);
      for (var p = 1; p < trace.path.length; p++) {
        canvas.line(
          _gridPoint(trace.path[p - 1]),
          _gridPoint(trace.path[p]),
          color: color,
          width: last ? 3.0 : 2.0,
        );
      }
    }
  }

  /// Grid coordinates (cell centres, one step outside for entries) to
  /// normalised board coordinates.
  Offset _gridPoint(({double row, double col}) point) => Offset(
        margin + (point.col + 0.5) * cellWidth,
        margin + (point.row + 0.5) * cellHeight,
      );

  void _paintEntry(PuzzleCanvas canvas, int entry) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final rect = entryRect(entry);
    final beam = _beamAt(entry);
    final beamIndex = beam == null ? -1 : state.beams.indexOf(beam);

    marks.tile(
      rect,
      fill: beam == null
          ? canvas.palette.surface
          : marks.wash(MarkRole.primary, 0.10),
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 4,
    );

    if (beam == null) {
      // Unfired: a small dot. The scripted next teaching entry is ringed
      // so the eye goes to the one segment that fires.
      marks.dotMark(rect, role: MarkRole.muted, size: 0.14);
      final sequence = const BlackBoxEngine().teachingSequence(state.mode);
      if (state.mode.ballsVisible &&
          state.beams.length < sequence.length &&
          sequence[state.beams.length] == entry) {
        marks.hint(rect);
      }
      return;
    }

    switch (beam.kindFor(state.puzzle)) {
      case BlackBoxOutcomeKind.hit:
        _paintBurst(canvas, rect);
      case BlackBoxOutcomeKind.reflection:
        _paintUTurn(canvas, rect, entry);
      case BlackBoxOutcomeKind.exit:
        canvas.text(
          _letter(beamIndex),
          rect,
          color: _pairColor(beamIndex),
          fontSize: canvas.fontSizeForSquare(rect, 0.52),
          weight: FontWeight.w900,
        );
    }
  }

  /// Hit: a burst of short rays, no letter, because there is no pair.
  void _paintBurst(PuzzleCanvas canvas, Rect rect) {
    final center = rect.center;
    final radius = math.min(rect.width, rect.height) * 0.32;
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final inner = radius * 0.35;
      canvas.line(
        center + Offset(math.cos(angle) * inner, math.sin(angle) * inner),
        center + Offset(math.cos(angle) * radius, math.sin(angle) * radius),
        color: canvas.palette.error,
        width: 2.2,
      );
    }
    canvas.dot(
      center,
      canvas.radiusFor(rect, 0.07),
      color: canvas.palette.error,
    );
  }

  /// Reflection: a U-turn arrow pointing back out of the box, drawn
  /// pointing away from the board on whichever side the entry sits.
  void _paintUTurn(PuzzleCanvas canvas, Rect rect, int entry) {
    final center = rect.center;
    final size = math.min(rect.width, rect.height) * 0.30;
    // Outward direction for this side of the box.
    final (ox, oy) = entry < cols
        ? (0.0, -1.0)
        : entry < cols + rows
            ? (1.0, 0.0)
            : entry < 2 * cols + rows
                ? (0.0, 1.0)
                : (-1.0, 0.0);
    // Perpendicular, for the two legs of the U.
    final (px, py) = (oy, ox);
    final legA = center + Offset(px * size * 0.55, py * size * 0.55);
    final legB = center - Offset(px * size * 0.55, py * size * 0.55);
    final bendA = legA - Offset(ox * size, oy * size);
    final bendB = legB - Offset(ox * size, oy * size);
    final color = canvas.palette.ink;
    // In leg, across the bend, out leg with an arrowhead.
    canvas.line(
      legA + Offset(ox * size, oy * size),
      bendA,
      color: color,
      width: 2.2,
    );
    canvas.line(bendA, bendB, color: color, width: 2.2);
    canvas.line(
      bendB,
      legB + Offset(ox * size, oy * size),
      color: color,
      width: 2.2,
    );
    final tip = legB + Offset(ox * size, oy * size);
    canvas.line(
      tip,
      tip - Offset(ox * size * 0.55, oy * size * 0.55) +
          Offset(px * size * 0.45, py * size * 0.45),
      color: color,
      width: 2.2,
    );
    canvas.line(
      tip,
      tip - Offset(ox * size * 0.55, oy * size * 0.55) -
          Offset(px * size * 0.45, py * size * 0.45),
      color: color,
      width: 2.2,
    );
  }
}
