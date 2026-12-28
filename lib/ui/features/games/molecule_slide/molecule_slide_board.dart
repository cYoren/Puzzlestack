import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'molecule_slide_engine.dart';
import 'molecule_slide_provider.dart';

/// Molecule Slide on the board contract.
///
/// Walls are solid structure blocks, border included, so the room the
/// atoms slide in reads at a glance. An atom is a disc with its element
/// letter on it, never colour alone: the O is primary and larger, the
/// two H atoms are structure coloured. The selected atom wears a ring
/// and the four cells beside it show arrows for the slides it can make,
/// so tap atom, tap arrow is discoverable without a drag. Dragging an
/// atom toward a neighbour slides it that way too.
class MoleculeSlideBoard extends GridBoard<MoleculeSlideState> {
  MoleculeSlideBoard({required this.state});

  @override
  final MoleculeSlideState state;

  final MoleculeSlideEngine _engine = const MoleculeSlideEngine();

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
        for (final cell in state.positions)
          ElementRef(GridBoard.cellKind, cell ~/ cols, cell % cols),
      ];

  @override
  List<PuzzleMove<MoleculeSlideState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    final atom = state.atomAt(element.a * cols + element.b);
    if (atom == null) return const [];
    final moves = <PuzzleMove<MoleculeSlideState>>[];
    for (final direction in SlideDirection.values) {
      final row = element.a + direction.rowStep;
      final col = element.b + direction.colStep;
      if (!inBounds(row, col)) continue;
      if (_engine.slideTarget(state.puzzle, state.positions, atom,
              direction) ==
          null) {
        continue;
      }
      moves.add(
        PuzzleMove<MoleculeSlideState>(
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
  PuzzleMove<MoleculeSlideState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    if (state.puzzle.isWall(element.a * cols + element.b)) return null;
    return PuzzleMove<MoleculeSlideState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final cell = element.a * cols + element.b;
    if (state.puzzle.isWall(cell)) return 'wall';
    final atom = state.atomAt(cell);
    if (atom == 0) return 'oxygen atom';
    if (atom != null) return 'hydrogen atom';
    return null;
  }

  @override
  bool isFixed(ElementRef element) =>
      isCell(element) && state.puzzle.isWall(element.a * cols + element.b);

  @override
  String get semanticsDetails =>
      'Slide atoms until a wall or another atom stops them. '
      'Assemble H O H in a horizontal line, oxygen in the middle. '
      'Par is ${state.par} slides.';

  @override
  String? describeTap(ElementRef element) {
    if (tapMove(element) == null) return null;
    final atom = state.atomAt(element.a * cols + element.b);
    if (atom != null) return 'select atom';
    if (state.selectedAtom != null) return 'slide selected atom this way';
    return 'select an atom first';
  }

  MarkDirection _markDirection(SlideDirection direction) =>
      switch (direction) {
        SlideDirection.up => MarkDirection.up,
        SlideDirection.right => MarkDirection.right,
        SlideDirection.down => MarkDirection.down,
        SlideDirection.left => MarkDirection.left,
      };

  /// True when [cell] sits beside the selected atom in a direction it
  /// can actually slide, so the arrow never promises a dead tap.
  SlideDirection? _arrowAt(int cell) {
    final selected = state.selectedAtom;
    if (selected == null || state.isSolved) return null;
    final from = state.positions[selected];
    for (final direction in SlideDirection.values) {
      final row = from ~/ cols + direction.rowStep;
      final col = from % cols + direction.colStep;
      if (!inBounds(row, col) || row * cols + col != cell) continue;
      if (_engine.slideTarget(state.puzzle, state.positions, selected,
              direction) !=
          null) {
        return direction;
      }
    }
    return null;
  }

  @override
  void paintCell(
    PuzzleCanvas canvas,
    MoleculeSlideState state,
    int row,
    int col,
  ) {
    final marks = PuzzleMarks(canvas, fraction: 0.98);
    final cell = row * cols + col;
    final rect = cellRect(row, col);

    if (state.puzzle.isWall(cell)) {
      marks.block(rect, role: MarkRole.structure, inset: 0.04);
      return;
    }

    marks.tile(
      rect,
      fill: canvas.palette.surface,
      stroke: canvas.palette.line.withValues(alpha: 0.6),
      radius: 6,
    );

    final arrow = _arrowAt(cell);
    if (arrow != null) {
      marks.arrow(rect, _markDirection(arrow), role: MarkRole.primary);
    }

    final atom = state.atomAt(cell);
    if (atom == null) return;
    final oxygen = atom == 0;
    canvas.dot(
      rect.center,
      canvas.radiusFor(rect, oxygen ? 0.40 : 0.32),
      color: state.isSolved
          ? canvas.palette.success
          : oxygen
              ? canvas.palette.primary
              : canvas.palette.structure,
    );
    canvas.text(
      oxygen ? 'O' : 'H',
      rect,
      color: canvas.palette.bed,
      fontSize: canvas.fontSizeForSquare(rect, oxygen ? 0.44 : 0.36),
      weight: FontWeight.w900,
    );
    if (atom == state.selectedAtom) {
      marks.ringMark(rect, role: MarkRole.primary, size: 0.92, weight: 2.2);
    }
    if (atom == state.hintAtom) marks.hint(rect);
  }
}
