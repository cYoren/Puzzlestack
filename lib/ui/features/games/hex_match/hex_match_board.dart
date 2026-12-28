import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/board/puzzle_board.dart';
import 'hex_match_engine.dart';
import 'hex_match_provider.dart';

/// The six side values as colours, in value order. The number printed
/// on each side is the same information in a second channel, so the
/// game never asks for colour vision alone: a player who cannot tell
/// red from green can play the numbers 1 to 6. The colours are
/// game-local content, not chrome, so they live here rather than in
/// the palette; each is dark enough for the white number on top.
const List<Color> kHexMatchSideColors = [
  Color(0xFFDC2626), // 1 red
  Color(0xFF2563EB), // 2 blue
  Color(0xFF059669), // 3 green
  Color(0xFF9333EA), // 4 purple
  Color(0xFFEA580C), // 5 orange
  Color(0xFF0D9488), // 6 teal
];

/// Hex Match on the board contract.
///
/// Seven pointy-top hexagons, one centre and six around it, touching
/// along shared sides. The board is a [PuzzleBoard] and not a grid
/// because a grid cell is a rectangle, and a rectangle is the one
/// shape this puzzle is not: the neighbours the rules talk about have
/// to be the hexagons the player sees touching. Geometry is worked in
/// units of one hexagon radius and normalised by the board extent, so
/// one unit of x and one unit of y are the same number of pixels
/// because [aspectRatio] gives the box the flower's own proportions.
///
/// What the board paints:
///
///  * each tile as six wedges, one per side, in the side's colour
///    with the side's number printed near the edge: number and colour
///    together, never colour alone;
///  * a mismatched touching pair as a heavy error line along the
///    shared side with an error dot at its midpoint, so a wrong seam
///    is visible at a glance and in greyscale;
///  * a matched touching pair as a small success dot at the shared
///    midpoint, so progress reads as dots replacing lines;
///  * the hinted tile outlined in the error colour, heavier than a
///    mismatch line: one colour, one meaning, look here.
///
/// Input is tap to rotate, in the direction the screen control chose.
/// The board contract has no long press, so counterclockwise is that
/// second control, not a hidden gesture.
class HexMatchBoard extends PuzzleBoard<HexMatchState> {
  HexMatchBoard({required this.state});

  @override
  final HexMatchState state;

  final HexMatchEngine _engine = const HexMatchEngine();

  static const String cellKind = 'cell';

  /// Board extent in hexagon radii: width 3 root 3, height 5.
  static final double _widthUnits = 3 * math.sqrt(3);
  static const double _heightUnits = 5;

  /// Painted radius, a hair under the true radius so neighbouring
  /// tiles read as separate objects with a seam between them.
  static const double _paintRadius = 0.96;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get aspectRatio => _heightUnits / _widthUnits;

  ElementRef cellRef(int tile) => ElementRef(cellKind, tile);

  bool isCell(ElementRef element) => element.kind == cellKind;

  @override
  List<ElementRef> get elements => [
    for (var tile = 0; tile < state.puzzle.tileCount; tile++) cellRef(tile),
  ];

  @override
  List<ElementRef> get celebrationElements => elements;

  // --------------------------------------------------------------- geometry

  /// Unit vector facing direction [dir] on screen: east is 0 degrees,
  /// and the direction list runs counterclockwise, so the screen
  /// angle (clockwise, y down) is -60 degrees per step.
  Offset _dirUnit(int dir) {
    final angle = -dir * math.pi / 3;
    return Offset(math.cos(angle), math.sin(angle));
  }

  /// Centre of [tile] in radius units, board centre at the origin.
  Offset _centreUnits(int tile) {
    if (tile == 0) return Offset.zero;
    final unit = _dirUnit(tile - 1);
    final distance = math.sqrt(3);
    return Offset(unit.dx * distance, unit.dy * distance);
  }

  Offset _normalise(Offset units) =>
      Offset(units.dx / _widthUnits + 0.5, units.dy / _heightUnits + 0.5);

  Offset centreOf(int tile) => _normalise(_centreUnits(tile));

  /// A hexagon vertex at screen angle [degrees] from [centreUnits],
  /// at the painted radius.
  Offset _vertex(Offset centreUnits, double degrees) {
    final angle = degrees * math.pi / 180;
    return _normalise(
      Offset(
        centreUnits.dx + _paintRadius * math.cos(angle),
        centreUnits.dy + _paintRadius * math.sin(angle),
      ),
    );
  }

  Path _hexagonPath(int tile) {
    final centre = _centreUnits(tile);
    final path = Path();
    for (var k = 0; k < 6; k++) {
      final vertex = _vertex(centre, 90 + 60.0 * k);
      if (k == 0) {
        path.moveTo(vertex.dx, vertex.dy);
      } else {
        path.lineTo(vertex.dx, vertex.dy);
      }
    }
    return path..close();
  }

  @override
  Rect? boundsOf(ElementRef element) {
    if (!isCell(element)) return null;
    final centre = centreOf(element.a);
    final halfWidth = math.sqrt(3) / 2 / _widthUnits;
    const halfHeight = 1 / _heightUnits;
    return Rect.fromLTRB(
      centre.dx - halfWidth,
      centre.dy - halfHeight,
      centre.dx + halfWidth,
      centre.dy + halfHeight,
    );
  }

  /// The tile under a point, by nearest centre. Hexagon bounds
  /// rectangles overlap in the corners, so the default rectangle hit
  /// test would hand taps near a seam to the wrong tile; nearest
  /// centre is the hexagon tiling's own rule.
  @override
  ElementRef? hitTest(Offset point) {
    final units = Offset(
      (point.dx - 0.5) * _widthUnits,
      (point.dy - 0.5) * _heightUnits,
    );
    var best = -1;
    var bestDistance = double.infinity;
    for (var tile = 0; tile < state.puzzle.tileCount; tile++) {
      final delta = units - _centreUnits(tile);
      final distance = delta.distance;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = tile;
      }
    }
    return bestDistance <= 1.05 ? cellRef(best) : null;
  }

  // ------------------------------------------------------------------- moves

  @override
  List<PuzzleMove<HexMatchState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    return [
      PuzzleMove<HexMatchState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<HexMatchState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<HexMatchState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  // --------------------------------------------------------------- semantics

  @override
  String get semanticsShape =>
      'seven hexagon tiles, one centre and six around it';

  @override
  String get semanticsDetails =>
      'Rotate tiles so every touching pair of sides shows the same '
      'number and colour. A heavy line on a shared side marks a '
      'mismatch, a dot marks a match.';

  @override
  String describeElement(ElementRef element) {
    if (!isCell(element)) return super.describeElement(element);
    if (element.a == 0) return 'centre tile';
    return '${kHexMatchDirNames[element.a - 1]} tile';
  }

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final tile = element.a;
    final sides = state.puzzle.sidesAt(tile, state.rotations[tile]);
    final tiles = _engine.tilesFor(state.puzzle, state.rotations);
    var mismatches = 0;
    for (final edgeIndex in _engine.mismatchedEdges(tiles)) {
      final edge = kHexMatchEdges[edgeIndex];
      if (edge.$1 == tile || edge.$3 == tile) mismatches++;
    }
    final spoken = [
      for (var dir = 0; dir < kHexMatchSideCount; dir++)
        '${kHexMatchDirNames[dir]} ${sides[dir] + 1}',
    ].join(', ');
    return 'sides $spoken, $mismatches mismatched '
        '${mismatches == 1 ? 'side' : 'sides'}';
  }

  @override
  String? describeTap(ElementRef element) =>
      tapMove(element) == null ? null : 'rotate tile';

  // ------------------------------------------------------------------- paint

  @override
  void paint(PuzzleCanvas canvas, HexMatchState state) {
    canvas.bed();
    for (var tile = 0; tile < state.puzzle.tileCount; tile++) {
      if (canvas.isHidden(cellRef(tile))) continue;
      _paintTile(canvas, state, tile);
    }
    _paintSeams(canvas, state);
  }

  @override
  void paintElement(
    PuzzleCanvas canvas,
    HexMatchState state,
    ElementRef element,
  ) {
    if (isCell(element)) _paintTile(canvas, state, element.a);
  }

  void _paintTile(PuzzleCanvas canvas, HexMatchState state, int tile) {
    final centreUnits = _centreUnits(tile);
    final centre = _normalise(centreUnits);
    final sides = state.puzzle.sidesAt(tile, state.rotations[tile]);
    final bounds = boundsOf(cellRef(tile))!;

    for (var dir = 0; dir < kHexMatchSideCount; dir++) {
      final normal = -60.0 * dir;
      final a = _vertex(centreUnits, normal - 30);
      final b = _vertex(centreUnits, normal + 30);
      final wedge = Path()
        ..moveTo(centre.dx, centre.dy)
        ..lineTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..close();
      canvas.path(wedge, fill: kHexMatchSideColors[sides[dir]]);
    }
    canvas.path(
      _hexagonPath(tile),
      stroke: canvas.palette.line.withValues(alpha: 0.7),
      width: 1.5,
    );

    // The number, near the middle of its side: the second channel
    // that makes colour alone never the only signal.
    final fontSize = canvas.fontSizeFor(bounds, 0.17);
    for (var dir = 0; dir < kHexMatchSideCount; dir++) {
      final unit = _dirUnit(dir);
      final at = _normalise(
        Offset(
          centreUnits.dx + unit.dx * 0.55,
          centreUnits.dy + unit.dy * 0.55,
        ),
      );
      canvas.text(
        '${sides[dir] + 1}',
        Rect.fromCenter(center: at, width: 0.08, height: 0.08),
        color: Colors.white,
        fontSize: fontSize,
      );
    }
    canvas.dot(
      centre,
      canvas.radiusFor(bounds, 0.035),
      color: canvas.palette.surface,
    );
    if (tile == state.hintTile) {
      canvas.path(_hexagonPath(tile), stroke: canvas.palette.error, width: 3.5);
    }
  }

  /// Mismatch lines and match dots on the 12 shared sides, painted
  /// after the tiles so a seam mark is never covered by a wedge.
  void _paintSeams(PuzzleCanvas canvas, HexMatchState state) {
    final tiles = _engine.tilesFor(state.puzzle, state.rotations);
    final mismatched = _engine.mismatchedEdges(tiles).toSet();
    for (var i = 0; i < kHexMatchEdges.length; i++) {
      final edge = kHexMatchEdges[i];
      final a = _centreUnits(edge.$1);
      final b = _centreUnits(edge.$3);
      final midpoint = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      final bounds = boundsOf(cellRef(edge.$1))!;
      if (mismatched.contains(i)) {
        // The shared side segment: midpoint plus or minus half a
        // radius along the side.
        final unit = _dirUnit(edge.$2);
        final along = Offset(-unit.dy, unit.dx);
        final from = _normalise(
          Offset(
            midpoint.dx - along.dx * 0.5 * _paintRadius,
            midpoint.dy - along.dy * 0.5 * _paintRadius,
          ),
        );
        final to = _normalise(
          Offset(
            midpoint.dx + along.dx * 0.5 * _paintRadius,
            midpoint.dy + along.dy * 0.5 * _paintRadius,
          ),
        );
        canvas.line(from, to, color: canvas.palette.error, width: 3.5);
        canvas.dot(
          _normalise(midpoint),
          canvas.radiusFor(bounds, 0.05),
          color: canvas.palette.error,
        );
      } else {
        canvas.dot(
          _normalise(midpoint),
          canvas.radiusFor(bounds, 0.04),
          color: canvas.palette.success,
        );
      }
    }
  }
}
