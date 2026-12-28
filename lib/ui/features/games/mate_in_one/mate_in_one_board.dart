import 'package:flutter/material.dart';

import '../../../core/board/grid_board.dart';
import '../../../core/board/puzzle_board.dart';
import '../../../core/board/puzzle_marks.dart';
import 'mate_in_one_engine.dart';
import 'mate_in_one_provider.dart';

/// Mate in One on the board contract.
///
/// A chessboard first: light and dark squares in the palette surface and
/// structure wash, White pieces as pale discs with dark glyphs, Black
/// pieces as dark discs with pale glyphs, so the side reads by disc and
/// glyph together, never colour alone. The selected White piece wears a
/// ring and its legal destinations are dotted, captures ringed, so tap
/// piece then tap destination is discoverable. The last wrong move is
/// crossed at both ends, the hint rings the piece that mates, and the
/// mated Black king wears a success ring.
///
/// Glyphs are the standard chess unicode set drawn in the system font.
/// If a device font lacks them, swap [_glyph] for piece letters: the
/// discs already carry the side. See NOTES.md.
class MateInOneBoard extends GridBoard<MateInOneState> {
  MateInOneBoard({required this.state});

  @override
  final MateInOneState state;

  final MateInOneEngine _engine = const MateInOneEngine();

  @override
  int get rows => state.rows;

  @override
  int get cols => state.cols;

  @override
  bool get isSolved => state.isSolved;

  @override
  double get gapFraction => 0.02;

  @override
  List<ElementRef> get celebrationElements => [
        for (var cell = 0; cell < 64; cell++)
          if (state.position.pieceAt(cell) != null)
            ElementRef(GridBoard.cellKind, cell ~/ cols, cell % cols),
      ];

  int _index(ElementRef element) => element.a * cols + element.b;

  @override
  List<PuzzleMove<MateInOneState>> movesFor(ElementRef element) {
    if (!isCell(element) || state.isSolved) return const [];
    final from = _index(element);
    final destinations = <int>{
      for (final move in _engine.movesFrom(state.position, from)) move.to,
    };
    return [
      for (final to in destinations)
        PuzzleMove<MateInOneState>(
          kind: MoveKind.place,
          source: element,
          target: cell(to ~/ cols, to % cols),
          apply: (current) => current,
        ),
    ];
  }

  @override
  PuzzleMove<MateInOneState>? tapMove(ElementRef element) {
    if (!isCell(element) || state.isSolved) return null;
    return PuzzleMove<MateInOneState>(
      kind: MoveKind.toggle,
      source: element,
      apply: (current) => current,
    );
  }

  static const Map<String, String> _names = {
    'K': 'king',
    'Q': 'queen',
    'R': 'rook',
    'B': 'bishop',
    'N': 'knight',
    'P': 'pawn',
  };

  @override
  String? valueOf(ElementRef element) {
    if (!isCell(element)) return null;
    final square = _index(element);
    final piece = state.position.pieceAt(square);
    if (piece == null) return mateSquareName(square);
    final side = mateIsWhitePiece(piece) ? 'white' : 'black';
    return '$side ${_names[piece.toUpperCase()]} '
        'on ${mateSquareName(square)}';
  }

  @override
  String get semanticsDetails =>
      'White to move. Tap a white piece, then tap a dotted square. '
      'Find the one move that checkmates the black king. '
      'A wrong move is not played, so try again.';

  @override
  String? describeTap(ElementRef element) {
    if (tapMove(element) == null) return null;
    final square = _index(element);
    final piece = state.position.pieceAt(square);
    if (piece != null && mateIsWhitePiece(piece)) return 'select piece';
    if (state.selectedCell != null) return 'move selected piece here';
    return 'select a white piece first';
  }

  static String _glyph(String piece) => switch (piece.toUpperCase()) {
        'K' => '\u265A',
        'Q' => '\u265B',
        'R' => '\u265C',
        'B' => '\u265D',
        'N' => '\u265E',
        _ => '\u265F',
      };

  @override
  void paintCell(PuzzleCanvas canvas, MateInOneState state, int row, int col) {
    final marks = PuzzleMarks(canvas, fraction: 0.98);
    final square = row * cols + col;
    final rect = cellRect(row, col);
    final dark = (row + col).isOdd;

    marks.tile(
      rect,
      fill: dark
          ? marks.wash(MarkRole.structure, 0.38)
          : canvas.palette.surface,
      stroke: canvas.palette.line.withValues(alpha: 0.45),
      radius: 2,
    );

    // Legal destinations of the selected piece: dots on empty squares,
    // rings on captures, so the tap target is never a guess.
    final selected = state.selectedCell;
    if (selected != null && !state.isSolved) {
      final isDestination = _engine
          .movesFrom(state.position, selected)
          .any((move) => move.to == square);
      if (isDestination) {
        if (state.position.pieceAt(square) == null) {
          marks.dotMark(rect, role: MarkRole.primary, size: 0.30);
        } else {
          marks.ringMark(rect, role: MarkRole.primary, size: 0.92, weight: 2.4);
        }
      }
    }

    final piece = state.position.pieceAt(square);
    if (piece != null) {
      final white = mateIsWhitePiece(piece);
      canvas.dot(
        rect.center,
        canvas.radiusFor(rect, 0.42),
        color: white ? canvas.palette.surface : canvas.palette.ink,
      );
      canvas.ring(
        rect.center,
        canvas.radiusFor(rect, 0.42),
        color: canvas.palette.ink.withValues(alpha: white ? 0.85 : 0.35),
        width: 1.6,
      );
      canvas.text(
        _glyph(piece),
        rect,
        color: white ? canvas.palette.ink : canvas.palette.bed,
        fontSize: canvas.fontSizeForSquare(rect, 0.62),
        weight: FontWeight.w900,
      );
    }

    if (square == state.selectedCell) {
      marks.ringMark(rect, role: MarkRole.primary, size: 0.96, weight: 2.6);
    }
    if (square == state.pendingTo) {
      marks.ringMark(rect, role: MarkRole.primary, size: 0.96, weight: 2.6);
    }
    if (square == state.hintCell) marks.hint(rect);
    if (square == state.wrongFrom || square == state.wrongTo) {
      marks.crossMark(rect, role: MarkRole.error, size: 0.72, weight: 2.4);
    }
    if (state.isSolved && piece == 'k') {
      marks.ringMark(rect, role: MarkRole.success, size: 0.96, weight: 3.0);
    }
  }
}
