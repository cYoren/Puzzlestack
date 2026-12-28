import 'package:flutter/material.dart';

import '../../../core/board/puzzle_board.dart';
import 'line_panel_engine.dart';
import 'line_panel_provider.dart';

/// Line Panel on the board contract.
///
/// The lattice is faint where an edge exists and visibly broken where it
/// does not: two short stubs and a cross, so a missing edge never reads
/// as an undrawn one. Squares sit in the middle of their cells, black
/// filled, white outlined, never colour alone. A dot is a ring on its
/// vertex that fills once the path visits it. The start is a filled
/// disc, the exit a double ring. The drawn path is one thick primary
/// line, success coloured once the panel solves.
///
/// Input is what the contract supports, the same shape as the loop
/// boards: tap an edge to draw or erase it, drag from one vertex to its
/// neighbour to toggle the edge between them. There is no continuous
/// stroke in the shared engine, so this board does not pretend to offer
/// one; segment by segment is honest and every state is reversible.
class LinePanelBoard extends PuzzleBoard<LinePanelState> {
  LinePanelBoard({required this.state});

  /// Board margin, in normalised units, so the outer vertices and the
  /// start and exit markers are not clipped.
  static const double margin = 0.08;

  /// The vertices are the drag handles; the edges are the tap targets.
  static const double vertexHit = 0.09;
  static const double edgeHit = 0.07;

  @override
  final LinePanelState state;

  int get cells => LinePanelEngine.cells;

  double get step => (1 - 2 * margin) / cells;

  @override
  bool get isSolved => state.isSolved;

  @override
  String get semanticsShape => '4 by 4 panel';

  @override
  String? valueOf(ElementRef element) {
    if (_isEdge(element)) {
      final edge = _edgeOf(element);
      if (state.puzzle.isBroken(edge)) return 'broken edge';
      return state.drawn.contains(edge) ? 'line' : 'empty edge';
    }
    if (element.kind == 'vertex') {
      final v = LinePanelEngine.vertex(element.a, element.b);
      if (v == LinePanelEngine.start) return 'start';
      if (v == LinePanelEngine.exit) return 'exit';
      if (state.puzzle.dots.contains(v)) return 'dot';
    }
    return null;
  }

  @override
  bool isFixed(ElementRef element) =>
      _isEdge(element) && state.puzzle.isBroken(_edgeOf(element));

  /// The squares live inside cells, which are not tap targets, so a
  /// listener would otherwise never hear them.
  @override
  String? get semanticsDetails {
    final squares = <String>[
      for (final entry in state.puzzle.squares.entries)
        '${entry.value ? 'black' : 'white'} square at row '
            '${entry.key ~/ cells + 1}, column ${entry.key % cells + 1}',
    ];
    final dots = <String>[
      for (final dot in state.puzzle.dots)
        'dot at row ${dot ~/ LinePanelEngine.vertices + 1}, '
            'column ${dot % LinePanelEngine.vertices + 1}',
    ];
    return 'Draw one path from the start at bottom left to the exit at '
        'top right. Visit every dot. Keep black and white squares in '
        'separate regions. ${squares.join('; ')}. ${dots.join('; ')}.';
  }

  @override
  String? describeTap(ElementRef element) {
    if (!_isEdge(element)) return null;
    final edge = _edgeOf(element);
    if (state.puzzle.isBroken(edge)) return null;
    return state.drawn.contains(edge) ? 'erase line' : 'draw line';
  }

  bool _isEdge(ElementRef element) =>
      element.kind == 'edgeH' || element.kind == 'edgeV';

  // --------------------------------------------------------------- geometry

  Offset _vertex(int row, int col) =>
      Offset(margin + col * step, margin + row * step);

  static ElementRef vertexRef(int row, int col) =>
      ElementRef('vertex', row, col);

  static ElementRef hEdge(int row, int col) => ElementRef('edgeH', row, col);

  static ElementRef vEdge(int row, int col) => ElementRef('edgeV', row, col);

  /// The engine edge id an edge element names.
  int _edgeOf(ElementRef element) {
    final a = LinePanelEngine.vertex(element.a, element.b);
    final b = element.kind == 'edgeH'
        ? LinePanelEngine.vertex(element.a, element.b + 1)
        : LinePanelEngine.vertex(element.a + 1, element.b);
    return LinePanelEngine.edgeId(a, b);
  }

  @override
  List<ElementRef> get elements => [
        for (var row = 0; row <= cells; row++)
          for (var col = 0; col < cells; col++) hEdge(row, col),
        for (var row = 0; row < cells; row++)
          for (var col = 0; col <= cells; col++) vEdge(row, col),
        for (var row = 0; row <= cells; row++)
          for (var col = 0; col <= cells; col++) vertexRef(row, col),
      ];

  @override
  Rect? boundsOf(ElementRef element) {
    switch (element.kind) {
      case 'vertex':
        return Rect.fromCenter(
          center: _vertex(element.a, element.b),
          width: vertexHit,
          height: vertexHit,
        );
      case 'edgeH':
        final from = _vertex(element.a, element.b);
        final to = _vertex(element.a, element.b + 1);
        return Rect.fromLTRB(
          from.dx,
          from.dy - edgeHit / 2,
          to.dx,
          to.dy + edgeHit / 2,
        );
      case 'edgeV':
        final from = _vertex(element.a, element.b);
        final to = _vertex(element.a + 1, element.b);
        return Rect.fromLTRB(
          from.dx - edgeHit / 2,
          from.dy,
          to.dx + edgeHit / 2,
          to.dy,
        );
    }
    return null;
  }

  // ------------------------------------------------------------------- rules

  @override
  List<PuzzleMove<LinePanelState>> movesFor(ElementRef element) {
    if (element.kind != 'vertex' || state.isSolved) return const [];
    final row = element.a;
    final col = element.b;
    final moves = <PuzzleMove<LinePanelState>>[];

    void add(ElementRef edge, ElementRef target) {
      final id = _edgeOf(edge);
      if (state.puzzle.isBroken(id)) return;
      final drawn = state.drawn.contains(id);
      moves.add(
        PuzzleMove<LinePanelState>(
          kind: drawn ? MoveKind.clear : MoveKind.place,
          source: element,
          target: target,
          apply: (current) => current,
        ),
      );
    }

    if (row > 0) add(vEdge(row - 1, col), vertexRef(row - 1, col));
    if (row < cells) add(vEdge(row, col), vertexRef(row + 1, col));
    if (col > 0) add(hEdge(row, col - 1), vertexRef(row, col - 1));
    if (col < cells) add(hEdge(row, col), vertexRef(row, col + 1));
    return moves;
  }

  @override
  PuzzleMove<LinePanelState>? tapMove(ElementRef element) {
    if (!_isEdge(element) || state.isSolved) return null;
    final id = _edgeOf(element);
    if (state.puzzle.isBroken(id)) return null;
    final drawn = state.drawn.contains(id);
    return PuzzleMove<LinePanelState>(
      kind: drawn ? MoveKind.clear : MoveKind.place,
      source: element,
      apply: (current) => current,
    );
  }

  // ------------------------------------------------------------------- paint

  @override
  void paint(PuzzleCanvas canvas, LinePanelState state) {
    final palette = canvas.palette;
    canvas.bed();

    // Cell beds, so the squares sit on something and regions read.
    for (var row = 0; row < cells; row++) {
      for (var col = 0; col < cells; col++) {
        final topLeft = _vertex(row, col);
        canvas.cell(
          Rect.fromLTWH(topLeft.dx, topLeft.dy, step, step),
          fill: palette.surface,
          stroke: palette.line.withValues(alpha: 0.35),
          radius: 2,
        );
      }
    }

    // Squares: black filled, white outlined, centred in the cell.
    for (final entry in state.puzzle.squares.entries) {
      final row = entry.key ~/ cells;
      final col = entry.key % cells;
      final centre = _vertex(row, col) + Offset(step / 2, step / 2);
      final side = step * 0.34;
      final rect = Rect.fromCenter(center: centre, width: side, height: side);
      if (entry.value) {
        canvas.cell(rect, fill: palette.structure, radius: 3);
      } else {
        canvas.cell(
          rect,
          fill: palette.bed,
          stroke: palette.ink,
          strokeWidth: 2,
          radius: 3,
        );
      }
    }

    for (final element in elements) {
      if (!_isEdge(element) || canvas.isHidden(element)) continue;
      _paintEdge(canvas, element);
    }

    // Vertices, dots, start and exit, drawn last over the line ends.
    final touched = <int>{};
    for (final edge in state.drawn) {
      touched.add(edge ~/ 25);
      touched.add(edge % 25);
    }
    for (var row = 0; row <= cells; row++) {
      for (var col = 0; col <= cells; col++) {
        final ref = vertexRef(row, col);
        if (canvas.isHidden(ref)) continue;
        final v = LinePanelEngine.vertex(row, col);
        final centre = _vertex(row, col);
        final cellPx = canvas.size.width * step;
        if (v == LinePanelEngine.start) {
          canvas.dot(centre, cellPx * 0.13, color: palette.primary);
          canvas.ring(centre, cellPx * 0.13,
              color: palette.bed, width: 2);
        } else if (v == LinePanelEngine.exit) {
          canvas.ring(centre, cellPx * 0.16,
              color: palette.primary, width: 3);
          canvas.ring(centre, cellPx * 0.08,
              color: palette.primary, width: 2);
        } else if (state.puzzle.dots.contains(v)) {
          final visited = touched.contains(v);
          canvas.ring(
            centre,
            cellPx * 0.11,
            color: visited ? palette.success : palette.ink,
            width: 2.5,
          );
          if (visited) {
            canvas.dot(centre, cellPx * 0.055, color: palette.success);
          }
        } else {
          canvas.dot(centre, cellPx * 0.035, color: palette.muted);
        }
      }
    }
  }

  void _paintEdge(PuzzleCanvas canvas, ElementRef element) {
    final palette = canvas.palette;
    final bounds = boundsOf(element)!;
    final zone = canvas.highlight.targetAlpha(element);
    if (zone > 0) {
      canvas.cell(
        bounds,
        fill: palette.primary.withValues(alpha: 0.08 * zone * 2),
        radius: 4,
      );
    }

    final vertical = element.kind == 'edgeV';
    final startPoint = vertical ? bounds.topCenter : bounds.centerLeft;
    final endPoint = vertical ? bounds.bottomCenter : bounds.centerRight;
    final id = _edgeOf(element);

    if (state.puzzle.isBroken(id)) {
      // Two stubs and a cross at the gap: missing, not undrawn.
      final gap = 0.30;
      final stubA = Offset.lerp(startPoint, endPoint, 0.5 - gap / 2)!;
      final stubB = Offset.lerp(startPoint, endPoint, 0.5 + gap / 2)!;
      canvas.line(startPoint, stubA, color: palette.line, width: 1.5);
      canvas.line(stubB, endPoint, color: palette.line, width: 1.5);
      final centre = bounds.center;
      final half = step * 0.07;
      canvas.line(
        Offset(centre.dx - half, centre.dy - half),
        Offset(centre.dx + half, centre.dy + half),
        color: palette.muted,
        width: 1.8,
      );
      canvas.line(
        Offset(centre.dx + half, centre.dy - half),
        Offset(centre.dx - half, centre.dy + half),
        color: palette.muted,
        width: 1.8,
      );
      return;
    }

    final drawn = state.drawn.contains(id);
    final hinted = state.hintEdge == id;
    if (drawn) {
      canvas.line(
        startPoint,
        endPoint,
        color: state.isSolved || hinted
            ? palette.success
            : palette.primary,
        width: 5,
      );
    } else {
      // A hinted undrawn edge is one the hint just erased: error
      // coloured, so it reads as the segment that had to go.
      canvas.line(
        startPoint,
        endPoint,
        color: hinted ? palette.error : palette.line,
        width: hinted ? 4 : 1.5,
      );
    }
  }

  @override
  void paintElement(
    PuzzleCanvas canvas,
    LinePanelState state,
    ElementRef element,
  ) {
    if (element.kind == 'vertex') {
      canvas.dot(
        _vertex(element.a, element.b),
        canvas.size.width * step * 0.09,
        color: canvas.palette.primary,
      );
      return;
    }
    _paintEdge(canvas, element);
  }
}
