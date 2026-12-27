import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'castle_wall_engine.dart';
import 'castle_wall_provider.dart';

/// Castle Wall on the board contract.
///
/// The wall is drawn centre to centre, one segment per edge element.
/// Tap a segment to lay or lift it, drag from a cell to a neighbour to
/// toggle the segment between them, tap a cell centre to cycle an
/// inside note, an outside note, and no note. Edge elements sit above
/// cells in hit order, but their bounds are trimmed away from the cell
/// centres, so the middle of a cell always means the note and the
/// middle of a segment always means the wall. At 320dp a cell is about
/// 64dp, so both targets stay thumb sized.
///
/// Clue colour never rests on fill alone, which is the dark-mode trap:
/// a white clue is a surface tile with a heavy ink outline, a black
/// clue is a solid structure block, a grey clue is a muted wash with a
/// thin muted outline. Number and arrow sit side by side along the
/// arrow direction, number behind, arrow ahead, so the pair reads as
/// "this many wall segments running this way". That reading is the
/// whole difference from Yajilin, whose arrow counts cells it sees.
class CastleWallBoard extends GridBoard<CastleWallState> {
  CastleWallBoard({required this.state});

  @override
  final CastleWallState state;

  final CastleWallEngine _engine = const CastleWallEngine();

  static const String edgeKind = 'edge';

  /// The element for one wall segment, by engine edge id.
  static ElementRef edgeRef(int edge) => ElementRef(edgeKind, edge);

  bool _isEdge(ElementRef element) => element.kind == edgeKind;

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get gapFraction => 0.08;

  /// Cells first, segments last: hit testing walks the list backwards,
  /// so a segment wins where its trimmed bounds overlap a cell.
  @override
  List<ElementRef> get elements => [
        ...cells,
        for (var edge = 0; edge < kCastleWallEdgeCount; edge++)
          edgeRef(edge),
      ];

  @override
  List<ElementRef> get celebrationElements => [
        for (final cell in state.puzzle.loopCells)
          cell(cell ~/ cols, cell % cols),
      ];

  int _index(ElementRef element) => element.a * cols + element.b;

  Offset _centre(int cellIndex) =>
      cellRect(cellIndex ~/ cols, cellIndex % cols).center;

  @override
  Rect? boundsOf(ElementRef element) {
    if (isCell(element)) return cellRect(element.a, element.b);
    if (!_isEdge(element)) return null;
    final (a, b) = castleWallEdgeEnds(element.a);
    final from = _centre(a);
    final to = _centre(b);
    // The middle stretch of the segment, widened across it. Trimming
    // the ends keeps both cell centres for the inside/outside note.
    final start = Offset.lerp(from, to, 0.24)!;
    final end = Offset.lerp(from, to, 0.76)!;
    final halfWidth = cellWidth * 0.31;
    if (a ~/ cols == b ~/ cols) {
      return Rect.fromLTRB(
        start.dx,
        start.dy - halfWidth,
        end.dx,
        end.dy + halfWidth,
      );
    }
    return Rect.fromLTRB(
      start.dx - halfWidth,
      start.dy,
      end.dx + halfWidth,
      end.dy,
    );
  }

  @override
  List<PuzzleMove<CastleWallState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    final from = _index(element);
    final moves = <PuzzleMove<CastleWallState>>[];
    for (final dir in CastleWallDir.values) {
      final row = element.a + dir.dr;
      final col = element.b + dir.dc;
      if (!inBounds(row, col)) continue;
      final to = row * cols + col;
      if (_engine.applyDraw(state.puzzle, state.edges, from, to) == null) {
        continue;
      }
      final edge = castleWallEdgeId(from, to);
      moves.add(
        PuzzleMove<CastleWallState>(
          kind: state.edges[edge] ? MoveKind.clear : MoveKind.place,
          source: element,
          target: cell(row, col),
          apply: (current) => current,
        ),
      );
    }
    return moves;
  }

  @override
  PuzzleMove<CastleWallState>? tapMove(ElementRef element) {
    if (state.isSolved) return null;
    if (_isEdge(element)) {
      if (_engine.applyToggleEdge(state.puzzle, state.edges, element.a) ==
          null) {
        return null;
      }
      return PuzzleMove<CastleWallState>(
        kind: state.edges[element.a] ? MoveKind.clear : MoveKind.place,
        source: element,
        apply: (current) => current,
      );
    }
    if (!isCell(element)) return null;
    if (_engine.applyTapCell(state.puzzle, state.marks, _index(element)) ==
        null) {
      return null;
    }
    return PuzzleMove<CastleWallState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  String? valueOf(ElementRef element) {
    if (_isEdge(element)) {
      return state.edges[element.a] ? 'wall segment' : null;
    }
    if (!isCell(element)) return null;
    final index = _index(element);
    final clue = state.puzzle.clueAt(index);
    if (clue != null) return _clueWords(clue);
    return switch (state.marks[index]) {
      kCastleWallInside => 'marked inside',
      kCastleWallOutside => 'marked outside',
      _ => null,
    };
  }

  String _clueWords(CastleWallClue clue) {
    final colour = switch (clue.colour) {
      CastleWallColour.white => 'white clue, inside the wall',
      CastleWallColour.black => 'black clue, outside the wall',
      CastleWallColour.grey => 'grey clue, either side of the wall',
    };
    if (!clue.hasArrow) return colour;
    return '$colour, arrow ${clue.arrow!.label} counts ${clue.number} '
        'wall segments running ${clue.arrow!.label}';
  }

  @override
  bool isFixed(ElementRef element) =>
      isCell(element) && state.puzzle.isClue(_index(element));

  @override
  String get semanticsDetails {
    final puzzle = state.puzzle;
    final clues = [
      for (final entry in puzzle.clues.entries)
        '${_clueWords(entry.value)} at row ${puzzle.rowOf(entry.key) + 1}, '
            'column ${puzzle.colOf(entry.key) + 1}',
    ];
    return 'Draw one closed wall. It never enters a clue cell. '
        'White clues end inside, black clues outside. An arrow counts '
        'wall segments running the same way as the arrow, past other '
        'clues, not cells it sees. Clues: ${clues.join('; ')}.';
  }

  @override
  String? describeTap(ElementRef element) {
    if (tapMove(element) == null) return null;
    if (_isEdge(element)) {
      return state.edges[element.a]
          ? 'lift wall segment'
          : 'lay wall segment';
    }
    return switch (state.marks[_index(element)]) {
      kCastleWallUnmarked => 'mark inside',
      kCastleWallInside => 'mark outside',
      _ => 'clear mark',
    };
  }

  @override
  void paintCell(
    PuzzleCanvas canvas,
    CastleWallState state,
    int row,
    int col,
  ) {
    final marks = PuzzleMarks(canvas, fraction: 0.92);
    final index = row * cols + col;
    final rect = cellRect(row, col);
    final clue = state.puzzle.clueAt(index);
    final mark = state.marks[index];

    if (clue == null) {
      marks.tile(
        rect,
        fill: mark == kCastleWallInside
            ? marks.wash(MarkRole.primary, 0.16)
            : canvas.palette.surface,
        stroke: canvas.palette.line.withValues(alpha: 0.6),
        radius: 6,
      );
      if (mark == kCastleWallInside) {
        marks.dotMark(rect, role: MarkRole.primary, size: 0.20);
      } else if (mark == kCastleWallOutside) {
        marks.crossMark(rect, role: MarkRole.muted, size: 0.30, weight: 2.0);
      }
      return;
    }

    // Colour carried by outline weight and fill together, so white
    // inside and black outside survive AMOLED dark.
    switch (clue.colour) {
      case CastleWallColour.white:
        marks.tile(
          rect,
          fill: canvas.palette.surface,
          stroke: canvas.palette.ink,
          strokeWidth: 2.5,
          radius: 6,
        );
      case CastleWallColour.black:
        marks.tile(
          rect,
          fill: canvas.palette.structure,
          stroke: canvas.palette.structure,
          strokeWidth: 2.5,
          radius: 6,
        );
      case CastleWallColour.grey:
        marks.tile(
          rect,
          fill: marks.wash(MarkRole.muted, 0.20),
          stroke: canvas.palette.muted,
          strokeWidth: 1.5,
          radius: 6,
        );
    }

    final ink = clue.isBlack ? canvas.palette.surface : canvas.palette.ink;
    if (!clue.hasArrow) {
      // A colour-only clue still needs a centre glyph: a ring for the
      // white tower inside, a dot for the black ground outside.
      if (clue.isWhite) {
        marks.ringMark(rect, role: MarkRole.ink, size: 0.34, weight: 2.5);
      } else {
        canvas.dot(
          rect.center,
          canvas.radiusFor(rect, 0.10),
          color: ink,
        );
      }
      return;
    }

    final dir = clue.arrow!;
    final shift = Offset(dir.dc * rect.width, dir.dr * rect.height);
    final numberRect = rect.shift(shift * -0.17);
    canvas.text(
      '${clue.number}',
      numberRect,
      color: ink,
      fontSize: canvas.fontSizeForSquare(rect, 0.44),
      weight: FontWeight.w900,
    );
    // The arrowhead is drawn by hand in the clue ink: no mark role is
    // the surface colour a black clue needs in both themes.
    final arrowCentre = rect.center + shift * 0.27;
    final along = Offset(dir.dc.toDouble(), dir.dr.toDouble());
    final across = Offset(-along.dy, along.dx);
    final half = rect.width * 0.17;
    final tip = arrowCentre + along * half;
    final base = arrowCentre - along * (half * 0.7);
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        base.dx + across.dx * half * 0.85,
        base.dy + across.dy * half * 0.85,
      )
      ..lineTo(
        base.dx - across.dx * half * 0.85,
        base.dy - across.dy * half * 0.85,
      )
      ..close();
    canvas.path(path, fill: ink);
  }

  void _paintSegment(PuzzleCanvas canvas, int edge) {
    final (a, b) = castleWallEdgeEnds(edge);
    final rect = cellRect(0, 0);
    final width = rect.width * canvas.size.width * 0.16;
    canvas.line(
      _centre(a),
      _centre(b),
      color: state.isSolved
          ? canvas.palette.success
          : canvas.palette.primary,
      width: width,
    );
  }

  @override
  void paint(PuzzleCanvas canvas, CastleWallState state) {
    super.paint(canvas, state);
    for (var edge = 0; edge < kCastleWallEdgeCount; edge++) {
      if (!state.edges[edge]) continue;
      if (canvas.isHidden(edgeRef(edge))) continue;
      _paintSegment(canvas, edge);
    }
    // A dot where the wall turns or runs through, so corners read as
    // one wall and a degree-1 end reads as unfinished.
    for (var cellIndex = 0; cellIndex < state.puzzle.cellCount; cellIndex++) {
      final degree = CastleWallDir.values.where((dir) {
        final row = cellIndex ~/ cols + dir.dr;
        final col = cellIndex % cols + dir.dc;
        if (!inBounds(row, col)) return false;
        final edge = castleWallEdgeId(cellIndex, row * cols + col);
        return edge >= 0 && state.edges[edge];
      }).length;
      if (degree == 0) continue;
      canvas.dot(
        _centre(cellIndex),
        canvas.radiusFor(cellRect(0, 0), 0.10),
        color: state.isSolved
            ? canvas.palette.success
            : canvas.palette.primary,
      );
    }
    final hintEdge = state.hintEdge;
    if (hintEdge != null) {
      final (a, b) = castleWallEdgeEnds(hintEdge);
      canvas.ring(
        Offset.lerp(_centre(a), _centre(b), 0.5)!,
        canvas.radiusFor(cellRect(0, 0), 0.20),
        color: canvas.palette.success,
        width: 2.5,
      );
    }
  }

  @override
  void paintElement(
    PuzzleCanvas canvas,
    CastleWallState state,
    ElementRef element,
  ) {
    if (_isEdge(element)) {
      if (state.edges[element.a]) _paintSegment(canvas, element.a);
      return;
    }
    super.paintElement(canvas, state, element);
  }
}
