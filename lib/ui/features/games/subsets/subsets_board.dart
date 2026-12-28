import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'subsets_engine.dart';
import 'subsets_provider.dart';

/// Subsets on the board contract.
///
/// Each cell holds its four letter slots in a fixed 2x2, A B over C D:
/// a letter in the set is bold ink, a letter out of the set stays as
/// a faint placeholder, so absence is visible and comparable at a
/// glance. An undecided cell is a bare tile with only the faint
/// placeholders. The decided empty set wears a ring in the middle, so
/// it never reads as undecided. Givens sit on a primary wash, decided
/// player cells on a paler one, and the focused cell takes a primary
/// stroke.
///
/// The horseshoe signs live in the gaps between cells, drawn as an
/// open bracket whose open end faces the superset cell and whose
/// closed back faces the subset. No sign is drawn where the sets
/// must be incomparable. Feedback follows the player's own entries:
/// a sign between two decided cells turns success when the pair
/// obeys it and error when it breaks it, and a comparable pair
/// across a no-sign edge earns an error dot, so the negative rule is
/// taught by the board and not only by the guide. A repeated set
/// takes an error stroke, since each subset may be used once.
///
/// Input is cell focus plus a letter row, per the stress test: at
/// 320dp a 4x4 cell is about 80dp, so in-cell letter targets would
/// be about 40dp, under the tap floor. Tap a cell to focus it, then
/// the chips below the board toggle its letters.
class SubsetsBoard extends GridBoard<SubsetsState> {
  SubsetsBoard({required this.state});

  @override
  final SubsetsState state;

  final SubsetsEngine _engine = const SubsetsEngine();

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get margin => 0.03;

  /// Room in the gaps for the horseshoe signs.
  @override
  double get gapFraction => 0.10;

  @override
  List<ElementRef> get celebrationElements => [
        for (var cell = 0; cell < state.puzzle.cellCount; cell++)
          ElementRef(GridBoard.cellKind, cell ~/ cols, cell % cols),
      ];

  int _index(ElementRef element) => element.a * cols + element.b;

  @override
  List<PuzzleMove<SubsetsState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    return [
      PuzzleMove<SubsetsState>(
        kind: MoveKind.toggle,
        source: element,
        apply: (current) => current,
      ),
    ];
  }

  @override
  PuzzleMove<SubsetsState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<SubsetsState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  String _describe(int cell) {
    final entry = state.entries[cell];
    final given = state.puzzle.isGiven(cell) ? 'given, ' : '';
    if (entry == kSubsetsUnset) return '${given}undecided';
    if (entry == 0) return '${given}empty set';
    final letters = [
      for (var letter = 0; letter < 4; letter++)
        if (entry & (1 << letter) != 0) kSubsetsLetters[letter],
    ].join(' ');
    return '${given}set $letters';
  }

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final cell = _index(element);
    final focus = cell == state.focusedCell ? ', focused' : '';
    return '${_describe(cell)}$focus';
  }

  @override
  String get semanticsDetails =>
      'Place all 16 subsets of the letters A, B, C and D, each once, '
      'including the empty set and the full set. A horseshoe between '
      'two cells means one set contains the other, with the open end '
      'toward the larger set. No sign means neither set contains the '
      'other. Tap a cell to focus it, then use the letter row below '
      'the board to toggle its letters.';

  @override
  String? describeTap(ElementRef element) =>
      tapMove(element) == null ? null : 'focus cell';

  @override
  void paintCell(PuzzleCanvas canvas, SubsetsState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.94);
    final cell = row * cols + col;
    final rect = cellRect(row, col);
    final entry = state.entries[cell];
    final decided = entry != kSubsetsUnset;
    final duplicate = _engine.duplicateCells(state.entries).contains(cell);

    marks.tile(
      rect,
      fill: state.puzzle.isGiven(cell)
          ? marks.wash(MarkRole.primary, 0.16)
          : decided
              ? marks.wash(MarkRole.primary, 0.07)
              : canvas.palette.surface,
      stroke: duplicate
          ? canvas.palette.error
          : cell == state.focusedCell
              ? canvas.palette.primary
              : canvas.palette.line.withValues(alpha: 0.6),
      radius: 6,
    );

    for (var letter = 0; letter < 4; letter++) {
      final centre = Offset(
        rect.left + rect.width * (letter % 2 == 0 ? 0.27 : 0.73),
        rect.top + rect.height * (letter < 2 ? 0.27 : 0.73),
      );
      final present = decided && entry & (1 << letter) != 0;
      canvas.text(
        kSubsetsLetters[letter],
        Rect.fromCenter(
          center: centre,
          width: rect.width * 0.5,
          height: rect.height * 0.5,
        ),
        color: present
            ? canvas.palette.ink
            : canvas.palette.ink.withValues(alpha: 0.16),
        fontSize: canvas.fontSizeForSquare(rect, 0.30),
        weight: present ? FontWeight.w900 : FontWeight.w700,
      );
    }

    if (entry == 0) {
      marks.ringMark(rect, role: MarkRole.structure, size: 0.30, weight: 2.2);
    }
    if (cell == state.hintCell) marks.hint(rect);
  }

  @override
  void paint(PuzzleCanvas canvas, SubsetsState state) {
    super.paint(canvas, state);
    final broken = _engine.brokenEdges(state.puzzle, state.entries);
    for (var e = 0; e < kSubsetsEdges.length; e++) {
      final (a, b) = kSubsetsEdges[e];
      final sign = state.puzzle.signs[e];
      final bothDecided = state.entries[a] != kSubsetsUnset &&
          state.entries[b] != kSubsetsUnset;
      final centreA = cellCenter(a ~/ cols, a % cols);
      final centreB = cellCenter(b ~/ cols, b % cols);
      final mid = Offset(
        (centreA.dx + centreB.dx) / 2,
        (centreA.dy + centreB.dy) / 2,
      );
      if (sign == kSubsetsIncomparable) {
        // No sign is the clue. Only a broken pair is marked, with an
        // error dot, so a clean board shows nothing here.
        if (broken.contains(e)) {
          canvas.dot(mid, 3.5, color: canvas.palette.error);
        }
        continue;
      }
      // The open end faces the superset: toward b for a subset sign,
      // toward a for a superset sign.
      final superset = sign == kSubsetsSubset ? centreB : centreA;
      final subset = sign == kSubsetsSubset ? centreA : centreB;
      final delta = superset - subset;
      final length = delta.distance;
      final toward = Offset(delta.dx / length, delta.dy / length);
      final across = Offset(-toward.dy, toward.dx);
      final unit = cellRect(0, 0).width;
      final s = unit * 0.11;
      Offset point(double along, double side) => Offset(
            mid.dx + toward.dx * along + across.dx * side,
            mid.dy + toward.dy * along + across.dy * side,
          );
      final points = [
        point(s, s),
        point(-s * 0.55, s),
        point(-s, 0),
        point(-s * 0.55, -s),
        point(s, -s),
      ];
      final color = broken.contains(e)
          ? canvas.palette.error
          : bothDecided
              ? canvas.palette.success
              : canvas.palette.ink;
      for (var i = 0; i + 1 < points.length; i++) {
        canvas.line(points[i], points[i + 1], color: color, width: 2.4);
      }
    }
  }
}
