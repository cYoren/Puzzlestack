import 'package:flutter/material.dart';

import '../../../../utils/design_system.dart';
import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'edge_match_engine.dart';
import 'edge_match_provider.dart';

/// Edge Match on the board contract.
///
/// One grid, two zones: the 3x3 board on top, the tray of nine tiles
/// under it, a divider line between. Stacked, a 320dp screen still
/// gives every tile a full-size cell, which side by side would not.
///
/// A tile is four triangles meeting at the centre, one per edge. Each
/// triangle carries its number as well as its colour, never colour
/// alone, so the board reads the same for a player who cannot tell
/// the colours apart. The picked-up tray tile takes the primary ring,
/// and while one is picked up the board cells it may legally enter
/// take a primary wash: a mismatched cell is never offered, in the
/// wash, in the drag targets, or in the tap.
class EdgeMatchBoard extends GridBoard<EdgeMatchState> {
  EdgeMatchBoard({required this.state});

  @override
  final EdgeMatchState state;

  final EdgeMatchEngine _engine = const EdgeMatchEngine();

  /// Board rows plus tray rows. The tray is the same width as the
  /// board, so a tile is the same size in both zones.
  @override
  int get rows => state.size * 2;

  @override
  int get cols => state.size;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get gapFraction => 0.08;

  @override
  String get semanticsShape =>
      '${state.size} by ${state.size} board over a tray of '
      '${state.totalTiles} tiles';

  @override
  List<ElementRef> get celebrationElements => [
        for (var row = 0; row < state.size; row++)
          for (var col = 0; col < cols; col++) cell(row, col),
      ];

  bool _isBoardRow(int row) => row < state.size;

  /// Tray slot index for a tray row, which is also the tile index:
  /// slot i holds tile i while it is unplaced.
  int _trayTile(int row, int col) => (row - state.size) * cols + col;

  @override
  String describeElement(ElementRef element) {
    if (!_isBoardRow(element.a)) {
      return 'tray tile ${element.b + 1} of row '
          '${element.a - state.size + 1}';
    }
    return 'board row ${element.a + 1} column ${element.b + 1}';
  }

  @override
  String? valueOf(ElementRef element) {
    final tile = _tileAt(element.a, element.b);
    if (tile == null) {
      return _isBoardRow(element.a) ? 'empty' : null;
    }
    final edges = state.puzzle.tiles[tile];
    return 'top ${edges.top} right ${edges.right} '
        'bottom ${edges.bottom} left ${edges.left}';
  }

  /// The tile drawn at this grid position, or null for an empty board
  /// cell or an empty tray slot.
  int? _tileAt(int row, int col) {
    if (_isBoardRow(row)) return state.placements[row * cols + col];
    final tile = _trayTile(row, col);
    return state.puzzle.cellOf(state.placements, tile) == null ? tile : null;
  }

  @override
  List<PuzzleMove<EdgeMatchState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    final row = element.a;
    final col = element.b;
    if (_isBoardRow(row)) {
      // A placed tile can be dragged back to its tray slot. An empty
      // board cell starts no drag: tiles come from the tray.
      final tile = state.placements[row * cols + col];
      if (tile == null) return const [];
      return [
        PuzzleMove<EdgeMatchState>(
          kind: MoveKind.clear,
          source: element,
          target: cell(state.size + tile ~/ cols, tile % cols),
          apply: (current) => current,
        ),
      ];
    }
    final tile = _trayTile(row, col);
    if (state.puzzle.cellOf(state.placements, tile) != null) {
      return const [];
    }
    // Only legal cells are drop zones. A mismatched placement is not
    // a move the board offers, so the drag cannot land there.
    return [
      for (final target in _engine.legalCells(
        state.puzzle,
        state.placements,
        tile,
      ))
        PuzzleMove<EdgeMatchState>(
          kind: MoveKind.place,
          source: element,
          target: cell(target ~/ cols, target % cols),
          apply: (current) => current,
        ),
    ];
  }

  @override
  PuzzleMove<EdgeMatchState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    // An empty tray slot has nothing to tap. Every board cell and
    // every tray tile resolves through the notifier, which forbids a
    // mismatched placement and returns a placed tile to the tray.
    if (!_isBoardRow(element.a) && _tileAt(element.a, element.b) == null) {
      return null;
    }
    return PuzzleMove<EdgeMatchState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  void paint(PuzzleCanvas canvas, EdgeMatchState state) {
    super.paint(canvas, state);
    // The divider between board and tray, in the gap the grid leaves.
    final y = margin + state.size * cellHeight;
    canvas.line(
      Offset(margin, y),
      Offset(1 - margin, y),
      color: canvas.palette.line,
      width: 1.5,
    );
  }

  /// One colour per number, always paired with the number itself.
  static const List<Color> _valueColors = [
    DesignSystem.gameBlue,
    DesignSystem.gameOrange,
    DesignSystem.gameGreen,
    DesignSystem.gamePurple,
    DesignSystem.gameRose,
    DesignSystem.gameAmber,
  ];

  void _paintTile(
    PuzzleCanvas canvas,
    Rect rect,
    EdgeMatchTile tile, {
    required bool selected,
    required bool hinted,
  }) {
    final marks = PuzzleMarks(canvas, fraction: 0.98);
    final centre = rect.center;
    final corners = [
      rect.topLeft,
      rect.topRight,
      rect.bottomRight,
      rect.bottomLeft,
    ];
    // Triangle per edge: top, right, bottom, left, each from the two
    // corners of that edge to the centre.
    final values = tile.edges;
    for (var edge = 0; edge < 4; edge++) {
      final a = corners[edge];
      final b = corners[(edge + 1) % 4];
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(centre.dx, centre.dy)
        ..close();
      canvas.path(path, fill: _valueColors[values[edge] - 1]);
    }
    // Stroke only, through the canvas: PuzzleMarks.tile would fill
    // over the triangles with the surface colour.
    canvas.cell(
      rect,
      stroke: selected
          ? canvas.palette.primary
          : canvas.palette.line.withValues(alpha: 0.6),
      strokeWidth: selected ? 3 : 1.5,
      radius: 6,
    );
    // The number sits in its triangle, nearer the edge than the
    // centre, in whichever of white or ink reads on that colour.
    final spots = [
      Offset(centre.dx, rect.top + rect.height * 0.24),
      Offset(rect.right - rect.width * 0.24, centre.dy),
      Offset(centre.dx, rect.bottom - rect.height * 0.24),
      Offset(rect.left + rect.width * 0.24, centre.dy),
    ];
    for (var edge = 0; edge < 4; edge++) {
      final spot = spots[edge];
      final box = Rect.fromCenter(
        center: spot,
        width: rect.width * 0.4,
        height: rect.height * 0.4,
      );
      canvas.text(
        '${values[edge]}',
        box,
        color: values[edge] == 6 ? const Color(0xFF1E1E1E) : Colors.white,
        fontSize: canvas.fontSizeForSquare(rect, 0.3),
        weight: FontWeight.w900,
      );
    }
    if (hinted) marks.hint(rect);
  }

  @override
  void paintCell(PuzzleCanvas canvas, EdgeMatchState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.98);
    final rect = cellRect(row, col);
    final tile = _tileAt(row, col);

    if (tile == null) {
      // Empty board cell: surface, with a primary wash while the
      // picked-up tile may legally enter it. Empty tray slot: a faint
      // muted wash, so the tray keeps its shape as tiles leave it.
      var fill = canvas.palette.surface;
      if (!_isBoardRow(row)) {
        fill = marks.wash(MarkRole.muted, 0.1);
      } else if (state.selectedTile != null &&
          _engine.canPlace(
            state.puzzle,
            state.placements,
            state.selectedTile!,
            row * cols + col,
          )) {
        fill = marks.wash(MarkRole.primary, 0.14);
      }
      marks.tile(
        rect,
        fill: fill,
        stroke: canvas.palette.line.withValues(alpha: 0.6),
        radius: 6,
      );
      return;
    }

    _paintTile(
      canvas,
      rect,
      state.puzzle.tiles[tile],
      selected: tile == state.selectedTile,
      hinted: _isBoardRow(row) && row * cols + col == state.hintCell,
    );
  }
}
