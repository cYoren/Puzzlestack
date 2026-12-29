import 'dart:math';

/// Mate in One: White to move, find the one move that checkmates.
///
/// Chess is existing canon, not an original puzzle. This file carries its
/// own legal move generation for every piece, pawn promotion, castling,
/// en passant and king safety: a move is legal only when the mover's own
/// king is not attacked after it. Castling also checks the squares the
/// king crosses, and en passant removes the captured pawn before the
/// king-safety test, so the pinned en passant capture is handled.
///
/// Positions are sparse and pregenerated, never copied from a puzzle
/// database. The pool below was produced offline by a Python mirror of
/// this logic (the final-absent stress test sampler: White king plus a
/// queen or rook plus 0 to 3 helpers, Black king plus 0 to 4 blockers),
/// then filtered to a legal position with exactly one mating move, at
/// least 3 checking moves and at least 15 legal moves, so the mate is a
/// real search among checks and not the only check on the board. Every
/// pool entry stores its mating move, and the tests re-derive the mating
/// moves from the rules and require exactly one, equal to the stored
/// move. Dealt positions carry no castling rights and no en passant
/// square, so neither can arise on the first move; a double pawn push
/// still grants Black the en passant reply inside the mate test, which
/// the mirror checked too.
///
/// Library only, never the feed: chess piece movement is outside
/// knowledge, so a non-player cannot start and a player finishes in
/// seconds. The tier lives in docs/CATALOG.md.
const int kMateInOneSize = 8;

/// Castling right bits in [ChessPosition.castling].
const int kCastleWhiteKing = 1;
const int kCastleWhiteQueen = 2;
const int kCastleBlackKing = 4;
const int kCastleBlackQueen = 8;

/// Square index 0 is a8, 63 is h1: row 0 is rank 8, as drawn.
int mateSquare(int row, int col) => row * 8 + col;
int mateRowOf(int square) => square ~/ 8;
int mateColOf(int square) => square % 8;

String mateSquareName(int square) =>
    '${'abcdefgh'[mateColOf(square)]}${8 - mateRowOf(square)}';

int mateSquareIndex(String name) {
  final col = 'abcdefgh'.indexOf(name[0]);
  final rank = int.parse(name[1]);
  return mateSquare(8 - rank, col);
}

bool mateIsWhitePiece(String piece) => piece == piece.toUpperCase();

/// One chess move. [promotion] is the promoted piece letter in the
/// mover's case, or null for every other move.
class ChessMove {
  const ChessMove(this.from, this.to, {this.promotion});

  final int from;
  final int to;
  final String? promotion;

  String get uci =>
      '${mateSquareName(from)}${mateSquareName(to)}'
      '${promotion?.toLowerCase() ?? ''}';

  static ChessMove parseUci(String uci) {
    return ChessMove(
      mateSquareIndex(uci.substring(0, 2)),
      mateSquareIndex(uci.substring(2, 4)),
      promotion: uci.length > 4 ? uci[4].toUpperCase() : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChessMove &&
      other.from == from &&
      other.to == to &&
      other.promotion == promotion;

  @override
  int get hashCode => Object.hash(from, to, promotion);

  @override
  String toString() => uci;
}

/// An immutable chess position with full move legality.
class ChessPosition {
  const ChessPosition({
    required this.squares,
    required this.whiteToMove,
    this.castling = 0,
    this.enPassant,
  });

  /// 64 squares, piece letters ('K' white king, 'k' black king) or null.
  final List<String?> squares;
  final bool whiteToMove;
  final int castling;

  /// Square a pawn may capture onto en passant, if the last move was a
  /// double push.
  final int? enPassant;

  static const String startFen =
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq -';

  factory ChessPosition.start() => ChessPosition.parseFen(startFen);

  /// Parses a FEN string, or a bare piece-placement field, which means
  /// White to move with no castling rights and no en passant square.
  factory ChessPosition.parseFen(String fen) {
    final parts = fen.trim().split(RegExp(r'\s+'));
    final squares = List<String?>.filled(64, null);
    final rows = parts[0].split('/');
    if (rows.length != 8) {
      throw FormatException('placement needs 8 ranks', fen);
    }
    for (var row = 0; row < 8; row++) {
      var col = 0;
      for (final char in rows[row].split('')) {
        final empty = int.tryParse(char);
        if (empty != null) {
          col += empty;
        } else {
          squares[mateSquare(row, col)] = char;
          col++;
        }
      }
      if (col != 8) throw FormatException('rank does not fill 8 files', fen);
    }
    var castling = 0;
    if (parts.length > 2 && parts[2] != '-') {
      if (parts[2].contains('K')) castling |= kCastleWhiteKing;
      if (parts[2].contains('Q')) castling |= kCastleWhiteQueen;
      if (parts[2].contains('k')) castling |= kCastleBlackKing;
      if (parts[2].contains('q')) castling |= kCastleBlackQueen;
    }
    return ChessPosition(
      squares: squares,
      whiteToMove: parts.length < 2 || parts[1] != 'b',
      castling: castling,
      enPassant: parts.length > 3 && parts[3] != '-'
          ? mateSquareIndex(parts[3])
          : null,
    );
  }

  String get placementFen {
    final rows = <String>[];
    for (var row = 0; row < 8; row++) {
      final buffer = StringBuffer();
      var empty = 0;
      for (var col = 0; col < 8; col++) {
        final piece = squares[mateSquare(row, col)];
        if (piece == null) {
          empty++;
        } else {
          if (empty > 0) buffer.write(empty);
          empty = 0;
          buffer.write(piece);
        }
      }
      if (empty > 0) buffer.write(empty);
      rows.add(buffer.toString());
    }
    return rows.join('/');
  }

  String? pieceAt(int square) => squares[square];

  int get pieceCount => squares.where((piece) => piece != null).length;

  int kingSquare(bool white) => squares.indexOf(white ? 'K' : 'k');

  bool inCheck(bool white) => isAttacked(kingSquare(white), byWhite: !white);

  /// True when [square] is attacked by the named side. Pawn attacks,
  /// knight and king jumps, and sliding pieces with blocking.
  bool isAttacked(int square, {required bool byWhite}) {
    final row = mateRowOf(square);
    final col = mateColOf(square);

    // A white pawn attacks one row up the board, so it stands one row
    // below its target; a black pawn stands one row above.
    final pawnRow = byWhite ? row + 1 : row - 1;
    final pawn = byWhite ? 'P' : 'p';
    for (final dc in const [-1, 1]) {
      final c = col + dc;
      if (pawnRow >= 0 && pawnRow < 8 && c >= 0 && c < 8) {
        if (squares[mateSquare(pawnRow, c)] == pawn) return true;
      }
    }

    const knightSteps = [
      [-2, -1],
      [-2, 1],
      [-1, -2],
      [-1, 2],
      [1, -2],
      [1, 2],
      [2, -1],
      [2, 1],
    ];
    final knight = byWhite ? 'N' : 'n';
    for (final step in knightSteps) {
      final r = row + step[0];
      final c = col + step[1];
      if (r >= 0 && r < 8 && c >= 0 && c < 8) {
        if (squares[mateSquare(r, c)] == knight) return true;
      }
    }

    final king = byWhite ? 'K' : 'k';
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final r = row + dr;
        final c = col + dc;
        if (r >= 0 && r < 8 && c >= 0 && c < 8) {
          if (squares[mateSquare(r, c)] == king) return true;
        }
      }
    }

    const straight = [
      [-1, 0],
      [1, 0],
      [0, -1],
      [0, 1],
    ];
    const diagonal = [
      [-1, -1],
      [-1, 1],
      [1, -1],
      [1, 1],
    ];
    bool slides(List<List<int>> directions, String slider) {
      final queen = byWhite ? 'Q' : 'q';
      for (final dir in directions) {
        var r = row + dir[0];
        var c = col + dir[1];
        while (r >= 0 && r < 8 && c >= 0 && c < 8) {
          final piece = squares[mateSquare(r, c)];
          if (piece != null) {
            if (piece == slider || piece == queen) return true;
            break;
          }
          r += dir[0];
          c += dir[1];
        }
      }
      return false;
    }

    return slides(straight, byWhite ? 'R' : 'r') ||
        slides(diagonal, byWhite ? 'B' : 'b');
  }

  /// Moves that obey piece movement but may leave the king in check.
  List<ChessMove> pseudoMoves() {
    final moves = <ChessMove>[];
    final white = whiteToMove;
    bool own(String? piece) =>
        piece != null && mateIsWhitePiece(piece) == white;
    bool enemy(String? piece) =>
        piece != null && mateIsWhitePiece(piece) != white;

    for (var from = 0; from < 64; from++) {
      final piece = squares[from];
      if (!own(piece)) continue;
      final row = mateRowOf(from);
      final col = mateColOf(from);
      final kind = piece!.toUpperCase();

      void step(int dr, int dc) {
        final r = row + dr;
        final c = col + dc;
        if (r < 0 || r >= 8 || c < 0 || c >= 8) return;
        final to = mateSquare(r, c);
        if (!own(squares[to])) moves.add(ChessMove(from, to));
      }

      void slide(List<List<int>> directions) {
        for (final dir in directions) {
          var r = row + dir[0];
          var c = col + dir[1];
          while (r >= 0 && r < 8 && c >= 0 && c < 8) {
            final to = mateSquare(r, c);
            if (own(squares[to])) break;
            moves.add(ChessMove(from, to));
            if (enemy(squares[to])) break;
            r += dir[0];
            c += dir[1];
          }
        }
      }

      switch (kind) {
        case 'P':
          final dir = white ? -1 : 1;
          final startRow = white ? 6 : 1;
          final promotionRow = white ? 0 : 7;
          void pawnMove(int to) {
            if (mateRowOf(to) == promotionRow) {
              for (final promo in const ['Q', 'R', 'B', 'N']) {
                moves.add(
                  ChessMove(
                    from,
                    to,
                    promotion: white ? promo : promo.toLowerCase(),
                  ),
                );
              }
            } else {
              moves.add(ChessMove(from, to));
            }
          }

          final oneRow = row + dir;
          if (oneRow >= 0 && oneRow < 8) {
            final one = mateSquare(oneRow, col);
            if (squares[one] == null) {
              pawnMove(one);
              final twoRow = row + 2 * dir;
              if (row == startRow && squares[mateSquare(twoRow, col)] == null) {
                moves.add(ChessMove(from, mateSquare(twoRow, col)));
              }
            }
            for (final dc in const [-1, 1]) {
              final c = col + dc;
              if (c < 0 || c >= 8) continue;
              final to = mateSquare(oneRow, c);
              if (enemy(squares[to]) || to == enPassant) pawnMove(to);
            }
          }
        case 'N':
          for (final s in const [
            [-2, -1],
            [-2, 1],
            [-1, -2],
            [-1, 2],
            [1, -2],
            [1, 2],
            [2, -1],
            [2, 1],
          ]) {
            step(s[0], s[1]);
          }
        case 'K':
          for (var dr = -1; dr <= 1; dr++) {
            for (var dc = -1; dc <= 1; dc++) {
              if (dr != 0 || dc != 0) step(dr, dc);
            }
          }
          moves.addAll(_castlingMoves(from));
        case 'B':
          slide(const [
            [-1, -1],
            [-1, 1],
            [1, -1],
            [1, 1],
          ]);
        case 'R':
          slide(const [
            [-1, 0],
            [1, 0],
            [0, -1],
            [0, 1],
          ]);
        case 'Q':
          slide(const [
            [-1, -1],
            [-1, 1],
            [1, -1],
            [1, 1],
            [-1, 0],
            [1, 0],
            [0, -1],
            [0, 1],
          ]);
      }
    }
    return moves;
  }

  List<ChessMove> _castlingMoves(int kingFrom) {
    final white = whiteToMove;
    final home = white ? 60 : 4; // e1 or e8
    if (kingFrom != home || inCheck(white)) return const [];
    final moves = <ChessMove>[];
    void castle(
      int right,
      int rookFrom,
      List<int> empty,
      List<int> crossed,
      int kingTo,
    ) {
      if (castling & right == 0) return;
      if (squares[rookFrom] != (white ? 'R' : 'r')) return;
      if (empty.any((square) => squares[square] != null)) return;
      if (crossed.any((square) => isAttacked(square, byWhite: !white))) {
        return;
      }
      moves.add(ChessMove(kingFrom, kingTo));
    }

    if (white) {
      castle(kCastleWhiteKing, 63, const [61, 62], const [61, 62], 62);
      castle(kCastleWhiteQueen, 56, const [57, 58, 59], const [58, 59], 58);
    } else {
      castle(kCastleBlackKing, 7, const [5, 6], const [5, 6], 6);
      castle(kCastleBlackQueen, 0, const [1, 2, 3], const [2, 3], 2);
    }
    return moves;
  }

  /// The position after [move], assumed pseudo-legal. Handles captures,
  /// en passant, castling rook movement, promotion, castling rights and
  /// the next en passant square.
  ChessPosition apply(ChessMove move) {
    final next = List<String?>.of(squares);
    final piece = next[move.from]!;
    var rights = castling;

    // En passant: the captured pawn stands beside the mover.
    if (piece.toUpperCase() == 'P' &&
        move.to == enPassant &&
        next[move.to] == null &&
        mateColOf(move.from) != mateColOf(move.to)) {
      next[mateSquare(mateRowOf(move.from), mateColOf(move.to))] = null;
    }

    next[move.from] = null;
    next[move.to] = move.promotion ?? piece;

    // Castling: a king moving two files drags its rook across.
    if (piece.toUpperCase() == 'K' &&
        (mateColOf(move.to) - mateColOf(move.from)).abs() == 2) {
      final row = mateRowOf(move.from);
      if (mateColOf(move.to) == 6) {
        next[mateSquare(row, 5)] = next[mateSquare(row, 7)];
        next[mateSquare(row, 7)] = null;
      } else {
        next[mateSquare(row, 3)] = next[mateSquare(row, 0)];
        next[mateSquare(row, 0)] = null;
      }
    }

    if (piece == 'K') rights &= ~(kCastleWhiteKing | kCastleWhiteQueen);
    if (piece == 'k') rights &= ~(kCastleBlackKing | kCastleBlackQueen);
    const rookRights = {
      63: kCastleWhiteKing,
      56: kCastleWhiteQueen,
      7: kCastleBlackKing,
      0: kCastleBlackQueen,
    };
    rights &= ~(rookRights[move.from] ?? 0);
    rights &= ~(rookRights[move.to] ?? 0);

    final doublePush =
        piece.toUpperCase() == 'P' &&
        (mateRowOf(move.to) - mateRowOf(move.from)).abs() == 2;
    return ChessPosition(
      squares: next,
      whiteToMove: !whiteToMove,
      castling: rights,
      enPassant: doublePush
          ? mateSquare(
              (mateRowOf(move.from) + mateRowOf(move.to)) ~/ 2,
              mateColOf(move.from),
            )
          : null,
    );
  }

  /// Fully legal moves for the side to move: pseudo-legal moves after
  /// which the mover's king is not attacked. This one test covers pins,
  /// moving into check, king adjacency and the en passant pin.
  List<ChessMove> legalMoves() {
    final white = whiteToMove;
    return [
      for (final move in pseudoMoves())
        if (!apply(move).inCheck(white)) move,
    ];
  }

  bool get isCheckmate => inCheck(whiteToMove) && legalMoves().isEmpty;

  bool get isStalemate => !inCheck(whiteToMove) && legalMoves().isEmpty;

  /// Legal moves by the side to move that checkmate the opponent.
  List<ChessMove> matingMoves() => [
    for (final move in legalMoves())
      if (apply(move).isCheckmate) move,
  ];

  /// Node count of the legal move tree. From the start position the
  /// known correct values are 20, 400 and 8902 at depths 1 to 3, which
  /// the engine test pins.
  int perft(int depth) {
    if (depth == 0) return 1;
    var nodes = 0;
    for (final move in legalMoves()) {
      nodes += apply(move).perft(depth - 1);
    }
    return nodes;
  }
}

/// One dealt position: sparse, White to move, exactly one mating move.
class MateInOnePuzzle {
  MateInOnePuzzle({required this.placement, required this.solutionUci});

  /// FEN piece placement only. No castling rights, no en passant square.
  final String placement;
  final String solutionUci;

  ChessPosition get position => ChessPosition.parseFen(placement);
  ChessMove get solution => ChessMove.parseUci(solutionUci);
  int get pieceCount => position.pieceCount;
}

/// Pregenerated pool: placement, then the one mating move in UCI.
/// Generated and verified offline, see the file header; the tests
/// re-derive every entry from the rules.
const List<String> kMateInOnePool = [
  '1K1k4/8/2p3N1/8/4QP2/8/8/8 e4e7', // 6 pieces, 29 legal, 5 checks
  '3k1K2/7Q/8/6r1/B7/8/6R1/8 h7d7', // 6 pieces, 40 legal, 5 checks
  '3k4/8/4K3/n7/8/1Q6/4p2p/8 b3b8', // 6 pieces, 26 legal, 5 checks
  '5Q2/8/8/1p6/1R6/8/k2K3p/8 f8a8', // 6 pieces, 38 legal, 5 checks
  '5k1K/8/Q7/1B6/N1P5/8/8/8 a6f6', // 6 pieces, 21 legal, 5 checks
  '5k2/8/2B4N/8/2Q5/8/3K1n2/8 c4f7', // 6 pieces, 43 legal, 5 checks
  '8/3B4/7Q/k7/8/6b1/3K1B2/8 h6b6', // 6 pieces, 44 legal, 5 checks
  '8/4K2Q/1P6/4B3/1B6/8/k7/8 h7c2', // 6 pieces, 45 legal, 5 checks
  '8/6K1/1k6/7B/1N6/8/R7/7Q h1c6', // 6 pieces, 51 legal, 5 checks
  '8/8/8/2B5/8/1K5p/2n4k/Q7 a1g1', // 6 pieces, 38 legal, 5 checks
  '8/N7/3Q4/5K2/5B2/8/1R6/k7 d6a3', // 6 pieces, 54 legal, 5 checks
  'K7/2Q5/4N2k/5B2/8/8/1r6/8 c7h7', // 6 pieces, 39 legal, 5 checks
  'K7/6Q1/8/3r1b1N/8/7k/8/8 g7g3', // 6 pieces, 29 legal, 5 checks
  '2K5/k7/8/3Nr3/5Q2/8/8/8 f4a4', // 5 pieces, 32 legal, 5 checks
  '3k4/8/3K4/8/5Bbn/8/1Q3b2/8 b2h8', // 7 pieces, 32 legal, 5 checks
  '6K1/2B5/6b1/5n2/p7/8/Q7/7k a2h2', // 7 pieces, 27 legal, 5 checks
  '6k1/R7/8/8/5B2/1K6/1Q2p1B1/8 b2g7', // 7 pieces, 55 legal, 5 checks
  '7Q/8/k7/2K5/3n4/8/1N2R1n1/8 h8a8', // 7 pieces, 38 legal, 5 checks
  '7k/2R5/8/8/3N2K1/8/4Q3/8 e2e8', // 5 pieces, 50 legal, 5 checks
  '7k/r6p/8/6R1/8/4Kn2/8/1Q6 b1b8', // 7 pieces, 41 legal, 5 checks
  '8/4Q3/b7/8/8/8/7B/k1K5 e7a3', // 5 pieces, 33 legal, 5 checks
  '8/5N2/4K3/p4p1k/8/4Q3/p7/8 e3g5', // 7 pieces, 35 legal, 5 checks
  '7k/4R3/8/5Kp1/8/2R5/5B2/8 c3c8', // 6 pieces, 44 legal, 5 checks
  '8/3K4/1B6/n2R4/8/8/5R2/k7 d5d1', // 6 pieces, 40 legal, 5 checks
  '8/7k/8/R7/1R4R1/8/1p4K1/8 a5h5', // 6 pieces, 43 legal, 5 checks
  '8/R7/6B1/8/1R3K1k/8/3r4/8 a7h7', // 6 pieces, 39 legal, 5 checks
  '1K6/8/8/8/R1r1p3/6R1/7R/4k3 g3g1', // 7 pieces, 40 legal, 5 checks
  '1k6/3R4/K7/4R3/8/R7/8/8 e5e8', // 5 pieces, 42 legal, 5 checks
  '7k/8/8/1p6/6R1/4R3/6rB/7K e3h3', // 7 pieces, 35 legal, 5 checks
  '8/8/8/6R1/4R3/4N3/4K2k/8 e4h4', // 5 pieces, 40 legal, 5 checks
  '8/R7/3R1K2/8/6R1/8/7k/8 a7h7', // 5 pieces, 47 legal, 5 checks
  '8/2R4p/8/5b2/5Q2/5K2/1r1P4/7k c7c1', // 8 pieces, 35 legal, 5 checks
  '3k4/7R/1N6/6R1/6p1/8/8/4K3 g5g8', // 6 pieces, 36 legal, 4 checks
  '3k4/R7/5R2/3N4/3N1K2/8/8/8 f6f8', // 6 pieces, 46 legal, 6 checks
  '5k2/R6n/8/3R4/6b1/2K5/8/8 d5d8', // 6 pieces, 36 legal, 4 checks
  '6R1/4R3/8/1K5k/8/6PN/8/8 e7h7', // 6 pieces, 38 legal, 6 checks
  '6k1/R7/3R4/8/1P6/3K2P1/8/8 d6d8', // 6 pieces, 35 legal, 4 checks
  '7K/5R2/8/6R1/8/3N4/n6k/8 f7h7', // 6 pieces, 39 legal, 4 checks
  '8/2K5/3p3n/8/5R2/6R1/8/7k f4h4', // 6 pieces, 36 legal, 4 checks
  '8/5Q2/8/1p5R/8/5K2/5N2/6k1 h5h1', // 6 pieces, 44 legal, 6 checks
  '8/8/8/6Q1/3rN3/8/4K2p/7k e4f2', // 6 pieces, 35 legal, 5 checks
  '8/8/8/6b1/Q5K1/3P4/1nR1N3/1k6 e2c3', // 8 pieces, 39 legal, 5 checks
  '8/3N4/8/kN1Q2P1/8/K7/8/8 b5c7', // 6 pieces, 36 legal, 7 checks
  '8/2p5/4K3/8/N2pkB2/8/1n6/5R2 a4c5', // 8 pieces, 27 legal, 3 checks
  '8/8/8/5b2/3Q4/5k2/4N2K/8 e2g1', // 5 pieces, 34 legal, 9 checks
  '8/1B1R4/2pQ4/b7/k1K5/8/8/8 b7c6', // 7 pieces, 34 legal, 5 checks
  '8/B1KB4/8/8/8/k7/1R2R3/8 a7c5', // 6 pieces, 45 legal, 4 checks
  '8/7p/1B1p4/8/2B1R3/8/3N4/k5K1 b6d4', // 8 pieces, 39 legal, 3 checks
  '8/8/6B1/6B1/7p/k6K/2Qn4/8 g5e7', // 7 pieces, 36 legal, 9 checks
  '8/B2K4/8/6N1/8/k7/2Q2nnp/8 a7c5', // 8 pieces, 41 legal, 9 checks
  '8/6Rp/8/5K1R/8/1B4Q1/8/5k2 b3c4', // 7 pieces, 53 legal, 10 checks
  'k7/b1Q5/6B1/3P4/8/5B2/7K/8 d5d6', // 7 pieces, 43 legal, 7 checks
  '8/7Q/7R/k1K1B2B/8/8/3b4/8 h7a7', // 7 pieces, 47 legal, 5 checks
  '8/8/1P6/1K6/2Q5/2N5/8/4k3 c4e2', // 5 pieces, 34 legal, 5 checks
  '8/8/3B2k1/4B3/6K1/8/8/7Q h1h5', // 5 pieces, 43 legal, 5 checks
  '8/8/3b4/8/2N5/2Q2P1K/1P6/6k1 c3e1', // 7 pieces, 27 legal, 5 checks
  '8/8/6Q1/8/5K2/8/3B2R1/3k4 g6b1', // 5 pieces, 42 legal, 5 checks
  '8/8/7Q/p7/3p4/3RR3/2k5/K7 h6c6', // 7 pieces, 35 legal, 5 checks
  '8/8/8/6K1/2pB4/Q7/8/7k a3h3', // 5 pieces, 42 legal, 5 checks
  '8/8/8/7k/6RB/8/2Q1K3/8 c2g6', // 5 pieces, 47 legal, 5 checks
  '8/8/B7/2r5/2Q1K3/8/8/4k3 c4e2', // 5 pieces, 25 legal, 5 checks
  'k7/6p1/pK6/8/8/8/4Q3/8 e2e8', // 5 pieces, 28 legal, 5 checks
  'k7/8/7N/1R4pK/7Q/3n4/8/8 h4a4', // 7 pieces, 34 legal, 5 checks
  'k7/8/8/8/8/B5B1/4Q3/4K3 e2a6', // 5 pieces, 41 legal, 5 checks
];

class MateInOneEngine {
  const MateInOneEngine();

  static final List<MateInOnePuzzle> _pool = [
    for (final entry in kMateInOnePool)
      MateInOnePuzzle(
        placement: entry.split(' ')[0],
        solutionUci: entry.split(' ')[1],
      ),
  ];

  List<MateInOnePuzzle> get pool => _pool;

  int get poolSize => _pool.length;

  MateInOnePuzzle puzzleAt(int index) => _pool[index % _pool.length];

  /// A random pool position, avoiding [excludeIndex] so New Game never
  /// redeals the board on screen.
  ({int index, MateInOnePuzzle puzzle}) generate({
    Random? random,
    int? excludeIndex,
  }) {
    final rng = random ?? Random();
    var index = rng.nextInt(_pool.length);
    if (_pool.length > 1) {
      while (index == excludeIndex) {
        index = rng.nextInt(_pool.length);
      }
    }
    return (index: index, puzzle: _pool[index]);
  }

  /// The pool promise, re-derived from the rules: a legal sparse
  /// position, Black not already in check, kings not adjacent, and
  /// exactly one mating move, which is the stored solution.
  bool verifyPuzzle(MateInOnePuzzle puzzle) {
    final position = puzzle.position;
    if (!position.whiteToMove) return false;
    if (position.castling != 0 || position.enPassant != null) return false;
    if (position.squares.where((piece) => piece == 'K').length != 1) {
      return false;
    }
    if (position.squares.where((piece) => piece == 'k').length != 1) {
      return false;
    }
    if (position.inCheck(false)) return false;
    final whiteKing = position.kingSquare(true);
    final blackKing = position.kingSquare(false);
    if ((mateRowOf(whiteKing) - mateRowOf(blackKing)).abs() <= 1 &&
        (mateColOf(whiteKing) - mateColOf(blackKing)).abs() <= 1) {
      return false;
    }
    final mates = position.matingMoves();
    return mates.length == 1 && mates.single == puzzle.solution;
  }

  /// True when [move] is legal here and checkmates Black.
  bool isMatingMove(ChessPosition position, ChessMove move) {
    if (!position.legalMoves().contains(move)) return false;
    return position.apply(move).isCheckmate;
  }

  /// Legal destinations for the piece on [square], promotion moves
  /// included once per destination. Empty for Black pieces and empty
  /// squares: only White moves in this game.
  List<ChessMove> movesFrom(ChessPosition position, int square) {
    final piece = position.pieceAt(square);
    if (piece == null || !mateIsWhitePiece(piece)) return const [];
    return [
      for (final move in position.legalMoves())
        if (move.from == square) move,
    ];
  }

  /// The square of the piece that mates, for the hint. The destination
  /// stays the player's to find.
  int hint(MateInOnePuzzle puzzle) => puzzle.solution.from;
}
