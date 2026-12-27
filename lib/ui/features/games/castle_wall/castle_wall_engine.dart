import 'dart:math';

/// Castle Wall: wall in the white clues, keep the black clues out.
///
/// Existing canon by Palmer Mebane (2009), spread through puzzle blogs
/// and championships. It is Nikoli-style loop canon, not a Nikoli
/// invention and not original to Puzzlestack. Rules only, own generator
/// and solvers, no copied code. The board ships at feed size, 5x5, in
/// the Library: the stress test measured a median 14 loop segments, 6
/// clues and 4 propagation rounds there, with 6x6 held back for the
/// Library shelf on arrow readability at 320dp.
///
/// The rules: draw one closed loop through cell centres. The loop never
/// enters a clue cell and does not have to visit every cell. A white
/// clue cell ends inside the loop, a black clue cell outside, a grey
/// clue cell either way. A number with an arrow counts collinear loop
/// segments in that direction along the clue row or column, all the way
/// to the edge, past other clues. Perpendicular segments do not count.
///
/// That arrow is the teaching trap, because Yajilin is already in the
/// Deck with the same look: blocked clue cells, number plus arrow. A
/// Yajilin arrow counts shaded cells it sees. A Castle Wall arrow counts
/// wall running the same way as the arrow, and says nothing about the
/// cells in between. The first card has to show a segment parallel to
/// the arrow counting and a perpendicular segment not counting, or a
/// Yajilin player reads every arrow wrong.
///
/// The generator places white clues on interior cells and black clues
/// away from them, finds one loop with an exact search, derives the
/// full clue set on every non-loop cell (true colour, most constraining
/// arrow), then minimises under the propagator: remove the clue, drop
/// the arrow keeping the colour, or turn it grey keeping the arrow,
/// each kept only while propagation alone still finishes the board.
/// A grey clue with no arrow is never dealt, it would say nothing but
/// "blocked". Minimisation is the generator here: the stress control,
/// same clue cells with randomised arrows, was unique only 6% of the
/// time. An exact branching solver re-verifies every accepted board
/// anyway, so a board ships only when it is unique and no-guess.
///
/// Input: tap an edge to lay or lift that wall segment, or drag from a
/// cell to a neighbour to toggle the segment between them. Tap a cell
/// centre to cycle an inside mark, an outside mark, and no mark. Marks
/// are notes only: the win is judged on the wall, so a player who draws
/// the loop and never marks a cell still wins. Segments touching a clue
/// cell cannot be drawn at all, and no cell takes a third segment, so
/// the wall can never branch or enter a clue.

/// The one board this game ships: feed size, Library tier.
const int kCastleWallSize = 5;

/// Segments between orthogonal neighbours on the shipped board.
const int kCastleWallEdgeCount =
    2 * kCastleWallSize * (kCastleWallSize - 1);

/// What the player has noted about a cell. Three states, three values:
/// unmarked is not outside, or a dealt board would look decided.
const int kCastleWallUnmarked = 0;
const int kCastleWallInside = 1;
const int kCastleWallOutside = 2;

/// The mark one tap on [mark] produces: unmarked, inside, outside,
/// unmarked.
int nextCastleWallMark(int mark) => switch (mark) {
      kCastleWallUnmarked => kCastleWallInside,
      kCastleWallInside => kCastleWallOutside,
      _ => kCastleWallUnmarked,
    };

/// Clue colour: white inside the loop, black outside, grey either.
enum CastleWallColour { white, black, grey }

/// Arrow direction. Index order matches the mirror: north, east, south,
/// west.
enum CastleWallDir { north, east, south, west }

extension CastleWallDirGeometry on CastleWallDir {
  int get dr => switch (this) {
        CastleWallDir.north => -1,
        CastleWallDir.east => 0,
        CastleWallDir.south => 1,
        CastleWallDir.west => 0,
      };

  int get dc => switch (this) {
        CastleWallDir.north => 0,
        CastleWallDir.east => 1,
        CastleWallDir.south => 0,
        CastleWallDir.west => -1,
      };

  CastleWallDir get opposite => switch (this) {
        CastleWallDir.north => CastleWallDir.south,
        CastleWallDir.east => CastleWallDir.west,
        CastleWallDir.south => CastleWallDir.north,
        CastleWallDir.west => CastleWallDir.east,
      };

  String get label => name;
}

/// One clue cell: a colour, and optionally an arrow with its count.
/// The arrow and the number come together or not at all, and a grey
/// clue always carries an arrow.
class CastleWallClue {
  CastleWallClue({required this.colour, this.arrow, this.number})
      : assert((arrow == null) == (number == null)),
        assert(colour != CastleWallColour.grey || arrow != null);

  final CastleWallColour colour;
  final CastleWallDir? arrow;
  final int? number;

  bool get isWhite => colour == CastleWallColour.white;
  bool get isBlack => colour == CastleWallColour.black;
  bool get isGrey => colour == CastleWallColour.grey;
  bool get hasArrow => arrow != null;

  CastleWallClue withoutArrow() => CastleWallClue(colour: colour);

  CastleWallClue asGrey() => CastleWallClue(
        colour: CastleWallColour.grey,
        arrow: arrow,
        number: number,
      );

  @override
  bool operator ==(Object other) =>
      other is CastleWallClue &&
      other.colour == colour &&
      other.arrow == arrow &&
      other.number == number;

  @override
  int get hashCode => Object.hash(colour, arrow, number);

  @override
  String toString() => hasArrow
      ? '${colour.name} ${number}${arrow!.name}'
      : colour.name;
}

/// The segment joining two neighbouring cells, or -1 when they are not
/// neighbours. Horizontal segments come first: id `r * (n - 1) + c`
/// joins (r, c) to (r, c + 1). Then vertical segments:
/// `n * (n - 1) + r * n + c` joins (r, c) to (r + 1, c).
int castleWallEdgeId(int a, int b) {
  const n = kCastleWallSize;
  final ra = a ~/ n;
  final ca = a % n;
  final rb = b ~/ n;
  final cb = b % n;
  if (ra == rb && (ca - cb).abs() == 1) {
    return ra * (n - 1) + min(ca, cb);
  }
  if (ca == cb && (ra - rb).abs() == 1) {
    return n * (n - 1) + min(ra, rb) * n + ca;
  }
  return -1;
}

/// The two cells a segment joins.
(int, int) castleWallEdgeEnds(int edge) {
  const n = kCastleWallSize;
  const horizontal = n * (n - 1);
  if (edge < horizontal) {
    final row = edge ~/ (n - 1);
    final col = edge % (n - 1);
    return (row * n + col, row * n + col + 1);
  }
  final rest = edge - horizontal;
  final row = rest ~/ n;
  final col = rest % n;
  return (row * n + col, (row + 1) * n + col);
}

int _popcount(int mask) {
  var count = 0;
  var rest = mask;
  while (rest != 0) {
    count += rest & 1;
    rest >>= 1;
  }
  return count;
}

/// Loop cells in cycle order for an edge mask, or null when the mask is
/// not one closed loop of degree 0-or-2 cells.
List<int>? _loopOrder(int edgeMask) {
  const n = kCastleWallSize;
  final degree = List<int>.filled(n * n, 0);
  for (var edge = 0; edge < kCastleWallEdgeCount; edge++) {
    if (edgeMask & (1 << edge) == 0) continue;
    final (a, b) = castleWallEdgeEnds(edge);
    degree[a]++;
    degree[b]++;
  }
  if (degree.any((d) => d != 0 && d != 2)) return null;
  final on = [
    for (var cell = 0; cell < n * n; cell++)
      if (degree[cell] == 2) cell,
  ];
  if (on.length < 4) return null;
  final order = [on.first];
  var prev = -1;
  var cur = on.first;
  while (true) {
    var next = -1;
    for (var dir = 0; dir < 4; dir++) {
      final d = CastleWallDir.values[dir];
      final row = cur ~/ n + d.dr;
      final col = cur % n + d.dc;
      if (row < 0 || row >= n || col < 0 || col >= n) continue;
      final other = row * n + col;
      final edge = castleWallEdgeId(cur, other);
      if (edgeMask & (1 << edge) != 0 && other != prev) next = other;
    }
    if (next < 0) return null;
    if (next == on.first) break;
    order.add(next);
    prev = cur;
    cur = next;
    if (order.length > on.length) return null;
  }
  return order.length == on.length ? order : null;
}

/// Independent inside test: ray casting against the polygon through the
/// loop cell centres, offset above the centre. Shares no code with the
/// parity masks the propagator uses, so a parity bug cannot bless
/// itself in the legality check.
bool _insideByPolygon(List<int> order, int cell) {
  const n = kCastleWallSize;
  final row = cell ~/ n;
  final col = cell % n;
  final y = row - 0.25;
  var crossings = 0;
  for (var i = 0; i < order.length; i++) {
    final a = order[i];
    final b = order[(i + 1) % order.length];
    if (a % n != b % n) continue;
    final lo = min(a ~/ n, b ~/ n);
    final hi = max(a ~/ n, b ~/ n);
    if (lo < y && y < hi && a % n > col) crossings++;
  }
  return crossings.isOdd;
}

/// Collinear segments an arrow counts: same row or column, in the arrow
/// direction from the clue cell, past other clues, to the edge. The
/// segment touching the clue cell is in the mask but can never be
/// drawn, because the loop never enters a clue cell.
int _arrowMask(int cell, CastleWallDir dir) {
  const n = kCastleWallSize;
  final row = cell ~/ n;
  final col = cell % n;
  var mask = 0;
  for (var edge = 0; edge < kCastleWallEdgeCount; edge++) {
    final (a, b) = castleWallEdgeEnds(edge);
    final ra = a ~/ n;
    final ca = a % n;
    final rb = b ~/ n;
    final cb = b % n;
    final counts = switch (dir) {
      CastleWallDir.east =>
        ra == row && rb == row && min(ca, cb) >= col,
      CastleWallDir.west =>
        ra == row && rb == row && max(ca, cb) <= col,
      CastleWallDir.south =>
        ca == col && cb == col && min(ra, rb) >= row,
      CastleWallDir.north =>
        ca == col && cb == col && max(ra, rb) <= row,
    };
    if (counts) mask |= 1 << edge;
  }
  return mask;
}

/// Four rays out of a clue cell. The loop crossings on any one ray have
/// odd parity exactly when the cell is inside. Each ray is offset to
/// one side of the centre so it never runs along the loop: right ray
/// below the centre, left ray above, down ray right of centre, up ray
/// left of centre.
List<int> _parityMasks(int cell) {
  const n = kCastleWallSize;
  final row = cell ~/ n;
  final col = cell % n;
  final masks = <int>[];
  var mask = 0;
  for (var cc = col + 1; cc < n; cc++) {
    if (row + 1 < n) {
      mask |= 1 << castleWallEdgeId(row * n + cc, (row + 1) * n + cc);
    }
  }
  masks.add(mask);
  mask = 0;
  for (var cc = 0; cc < col; cc++) {
    if (row - 1 >= 0) {
      mask |= 1 << castleWallEdgeId((row - 1) * n + cc, row * n + cc);
    }
  }
  masks.add(mask);
  mask = 0;
  for (var rr = row + 1; rr < n; rr++) {
    if (col + 1 < n) {
      mask |= 1 << castleWallEdgeId(rr * n + col, rr * n + col + 1);
    }
  }
  masks.add(mask);
  mask = 0;
  for (var rr = 0; rr < row; rr++) {
    if (col - 1 >= 0) {
      mask |= 1 << castleWallEdgeId(rr * n + col - 1, rr * n + col);
    }
  }
  masks.add(mask);
  return masks;
}

/// A dealt Castle Wall board: the clues, and the one loop that fits
/// them. Derived facts (loop order, inside cells, per-cell link masks)
/// are computed from the solution edge mask once, here.
class CastleWallPuzzle {
  CastleWallPuzzle({
    required Map<int, CastleWallClue> clues,
    required this.solutionEdges,
    this.rounds = 0,
  })  : clues = Map<int, CastleWallClue>.unmodifiable(clues),
        loopCells = _loopOrder(solutionEdges) ?? const [],
        solutionMasks = _masksOf(solutionEdges),
        inside = _insideOf(solutionEdges);

  /// Clue cells. The loop never enters these.
  final Map<int, CastleWallClue> clues;

  /// The answer as an edge mask over [kCastleWallEdgeCount] segments.
  final int solutionEdges;

  /// Propagation rounds the minimised board took to finish. A shipped
  /// board takes at least 3, so it is never a one-step card.
  final int rounds;

  /// Loop cells in cycle order.
  final List<int> loopCells;

  /// Per cell link mask in the answer: 0 off the loop, two links on it.
  final List<int> solutionMasks;

  /// Per cell: true when the cell centre ends inside the loop. Loop
  /// cells themselves are false, they are the wall, not inside it.
  final List<bool> inside;

  static List<int> _masksOf(int edgeMask) {
    const n = kCastleWallSize;
    final masks = List<int>.filled(n * n, 0);
    for (var edge = 0; edge < kCastleWallEdgeCount; edge++) {
      if (edgeMask & (1 << edge) == 0) continue;
      final (a, b) = castleWallEdgeEnds(edge);
      for (final (from, to) in [(a, b), (b, a)]) {
        final dr = to ~/ n - from ~/ n;
        final dc = to % n - from % n;
        for (final dir in CastleWallDir.values) {
          if (dir.dr == dr && dir.dc == dc) {
            masks[from] |= 1 << dir.index;
          }
        }
      }
    }
    return masks;
  }

  static List<bool> _insideOf(int edgeMask) {
    const n = kCastleWallSize;
    final order = _loopOrder(edgeMask);
    if (order == null) return List<bool>.filled(n * n, false);
    final on = order.toSet();
    return [
      for (var cell = 0; cell < n * n; cell++)
        !on.contains(cell) && _insideByPolygon(order, cell),
    ];
  }

  int get size => kCastleWallSize;
  int get rows => size;
  int get cols => size;
  int get cellCount => size * size;
  int get clueCount => clues.length;
  int get loopLength => loopCells.length;
  int get whiteCount => clues.values.where((clue) => clue.isWhite).length;
  int get blackCount => clues.values.where((clue) => clue.isBlack).length;
  int get greyCount => clues.values.where((clue) => clue.isGrey).length;
  int get arrowCount => clues.values.where((clue) => clue.hasArrow).length;

  int cell(int row, int col) => row * size + col;
  int rowOf(int cell) => cell ~/ size;
  int colOf(int cell) => cell % size;
  bool isClue(int cell) => clues.containsKey(cell);
  CastleWallClue? clueAt(int cell) => clues[cell];
  bool isLoopCell(int cell) => solutionMasks[cell] != 0;

  /// Segments the clue at [cell] counts, or empty when it has no arrow.
  /// Collinear segments in the arrow direction, past other clues.
  List<int> arrowSegments(int cell) {
    final clue = clues[cell];
    if (clue == null || !clue.hasArrow) return const [];
    final mask = _arrowMask(cell, clue.arrow!);
    return [
      for (var edge = 0; edge < kCastleWallEdgeCount; edge++)
        if (mask & (1 << edge) != 0) edge,
    ];
  }

  /// How many of the counted segments are drawn in [edgeMask].
  int arrowCountIn(int cell, int edgeMask) {
    final clue = clues[cell];
    if (clue == null || !clue.hasArrow) return 0;
    return _popcount(edgeMask & _arrowMask(cell, clue.arrow!));
  }

  /// The wall the player starts with: nothing drawn.
  List<bool> initialEdges() =>
      List<bool>.filled(kCastleWallEdgeCount, false);

  /// The notes the player starts with: nothing marked.
  List<int> initialMarks() =>
      List<int>.filled(cellCount, kCastleWallUnmarked);

  /// True when [edgeMask] is a legal answer to the printed clues: one
  /// closed loop, never through a clue cell, white clues inside, black
  /// clues outside, every arrow count met. This checks the rule, not
  /// equality with [solutionEdges]; uniqueness makes the two the same.
  bool isLegal(int edgeMask) =>
      CastleWallEngine.isLegalClues(clues, edgeMask);

  /// True when the player's drawn segments finish the board. Marks are
  /// notes and play no part.
  bool isSolvedEdges(List<bool> edges) {
    if (edges.length != kCastleWallEdgeCount) return false;
    var mask = 0;
    for (var edge = 0; edge < edges.length; edge++) {
      if (edges[edge]) mask |= 1 << edge;
    }
    return isLegal(mask);
  }
}

/// The result of running human-technique propagation over a clue set.
class CastleWallPropagation {
  const CastleWallPropagation({
    required this.inMask,
    required this.outMask,
    required this.onMask,
    required this.offMask,
    required this.rounds,
    required this.consistent,
  });

  /// Segments proved drawn, and segments proved empty.
  final int inMask;
  final int outMask;

  /// Cells proved on the loop, and cells proved off it.
  final int onMask;
  final int offMask;

  final int rounds;

  /// False when the clues contradict themselves.
  final bool consistent;

  bool get complete =>
      consistent &&
      (inMask | outMask) == (1 << kCastleWallEdgeCount) - 1;

  int get decidedEdges => _popcount(inMask | outMask);
}

/// The result of solving a set of clues exactly.
class CastleWallSolveResult {
  const CastleWallSolveResult({
    required this.solutions,
    required this.propagationSolved,
    required this.provedIn,
    required this.provedOut,
    required this.rounds,
  });

  /// Answer edge masks found, capped at the limit asked for.
  final List<int> solutions;

  /// True when propagation alone, with no branching, decided every
  /// segment and that board is the one answer. The no-guess gate.
  final bool propagationSolved;

  /// Segments propagation proved drawn or empty before any branching.
  final int provedIn;
  final int provedOut;
  final int rounds;

  bool get isUnique => solutions.length == 1;
}

class _Conflict implements Exception {
  const _Conflict();
}

class CastleWallEngine {
  const CastleWallEngine();

  static const int _allEdges = (1 << kCastleWallEdgeCount) - 1;

  static List<List<int>> get _cellEdges {
    final cellEdges = List.generate(
      kCastleWallSize * kCastleWallSize,
      (_) => <int>[],
    );
    for (var edge = 0; edge < kCastleWallEdgeCount; edge++) {
      final (a, b) = castleWallEdgeEnds(edge);
      cellEdges[a].add(edge);
      cellEdges[b].add(edge);
    }
    return cellEdges;
  }

  // ------------------------------------------------------------- legality

  /// Full rule check for a clue set and an edge mask, independent of
  /// the propagator where it matters: inside comes from the polygon,
  /// arrow counts from a direct scan.
  static bool isLegalClues(Map<int, CastleWallClue> clues, int edgeMask) {
    final order = _loopOrder(edgeMask);
    if (order == null) return false;
    final on = order.toSet();
    for (final entry in clues.entries) {
      final cell = entry.key;
      final clue = entry.value;
      if (on.contains(cell)) return false;
      if (clue.isWhite && !_insideByPolygon(order, cell)) return false;
      if (clue.isBlack && _insideByPolygon(order, cell)) return false;
      if (clue.hasArrow &&
          _popcount(edgeMask & _arrowMask(cell, clue.arrow!)) !=
              clue.number) {
        return false;
      }
    }
    return true;
  }

  // ---------------------------------------------------------- propagation

  /// No-branching human techniques over [clues], optionally seeded with
  /// segments already decided. Cell degree 0-or-2 with clue cells off,
  /// premature cycle closing, arrow segment counts, inside/outside
  /// parity on four rays from each coloured clue, and connectivity
  /// articulation: a possible cell whose removal disconnects known loop
  /// cells must itself be on the loop. A board this finishes is
  /// no-guess by construction.
  CastleWallPropagation propagate(
    Map<int, CastleWallClue> clues, {
    int inMask = 0,
    int outMask = 0,
    int onMask = 0,
    int offMask = 0,
  }) {
    const n = kCastleWallSize;
    final cellEdges = _cellEdges;
    var inM = inMask;
    var outM = outMask;
    var onM = onMask;
    var offM = offMask;
    for (final cell in clues.keys) {
      offM |= 1 << cell;
    }
    final parity = <({int mask, int target})>[];
    final arrows = <({int mask, int number})>[];
    for (final entry in clues.entries) {
      final clue = entry.value;
      if (clue.isWhite || clue.isBlack) {
        final target = clue.isWhite ? 1 : 0;
        for (final mask in _parityMasks(entry.key)) {
          parity.add((mask: mask, target: target));
        }
      }
      if (clue.hasArrow) {
        arrows.add((
          mask: _arrowMask(entry.key, clue.arrow!),
          number: clue.number!,
        ));
      }
    }

    CastleWallPropagation done(int rounds, bool consistent) =>
        CastleWallPropagation(
          inMask: inM,
          outMask: outM,
          onMask: onM,
          offMask: offM,
          rounds: rounds,
          consistent: consistent,
        );

    var rounds = 0;
    while (true) {
      rounds++;
      if (rounds > 200) return done(rounds, false);
      var changed = false;

      void setIn(int edge) {
        if (outM & (1 << edge) != 0) throw const _Conflict();
        if (inM & (1 << edge) == 0) {
          inM |= 1 << edge;
          changed = true;
        }
      }

      void setOut(int edge) {
        if (inM & (1 << edge) != 0) throw const _Conflict();
        if (outM & (1 << edge) == 0) {
          outM |= 1 << edge;
          changed = true;
        }
      }

      void setOn(int cell) {
        if (offM & (1 << cell) != 0) throw const _Conflict();
        if (onM & (1 << cell) == 0) {
          onM |= 1 << cell;
          changed = true;
        }
      }

      void setOff(int cell) {
        if (onM & (1 << cell) != 0) throw const _Conflict();
        if (offM & (1 << cell) == 0) {
          offM |= 1 << cell;
          changed = true;
        }
      }

      int degreeIn(int cell) =>
          cellEdges[cell].where((e) => inM & (1 << e) != 0).length;

      try {
        for (var cell = 0; cell < n * n; cell++) {
          final di = degreeIn(cell);
          final unk = [
            for (final e in cellEdges[cell])
              if (inM & (1 << e) == 0 && outM & (1 << e) == 0) e,
          ];
          if (di > 2) throw const _Conflict();
          if (di > 0) setOn(cell);
          if (offM & (1 << cell) != 0) {
            if (di > 0) throw const _Conflict();
            for (final e in unk) {
              setOut(e);
            }
            continue;
          }
          if (di == 2) {
            for (final e in unk) {
              setOut(e);
            }
          } else if (onM & (1 << cell) != 0) {
            if (di + unk.length < 2) throw const _Conflict();
            if (di + unk.length == 2) {
              for (final e in unk) {
                setIn(e);
              }
            }
          } else if (di == 0 && unk.length <= 1) {
            for (final e in unk) {
              setOut(e);
            }
            setOff(cell);
          }
        }

        // Premature cycle closing: a finished ring ends the board, a
        // segment closing a path early is forbidden while other loop
        // work remains.
        final unknown = _allEdges & ~inM & ~outM;
        final comp = <int, int>{};
        final compCells = <List<int>>[];
        for (var cell = 0; cell < n * n; cell++) {
          if (comp.containsKey(cell) || degreeIn(cell) == 0) continue;
          final cid = compCells.length;
          final stack = [cell];
          comp[cell] = cid;
          final members = <int>[];
          while (stack.isNotEmpty) {
            final x = stack.removeLast();
            members.add(x);
            for (final e in cellEdges[x]) {
              if (inM & (1 << e) == 0) continue;
              final (a, b) = castleWallEdgeEnds(e);
              final y = a == x ? b : a;
              if (!comp.containsKey(y)) {
                comp[y] = cid;
                stack.add(y);
              }
            }
          }
          compCells.add(members);
        }
        final cycleComps = [
          for (var cid = 0; cid < compCells.length; cid++)
            if (compCells[cid].every((x) => degreeIn(x) == 2)) cid,
        ];
        if (cycleComps.length > 1) throw const _Conflict();
        if (cycleComps.isNotEmpty) {
          final members = compCells[cycleComps.first].toSet();
          for (var e = 0; e < kCastleWallEdgeCount; e++) {
            if (unknown & (1 << e) != 0) setOut(e);
          }
          for (var cell = 0; cell < n * n; cell++) {
            if (!members.contains(cell)) setOff(cell);
          }
        } else {
          final otherWork = compCells.length > 1 ||
              [
                for (var cell = 0; cell < n * n; cell++)
                  if (onM & (1 << cell) != 0 && !comp.containsKey(cell))
                    cell,
              ].isNotEmpty;
          if (otherWork) {
            for (var e = 0; e < kCastleWallEdgeCount; e++) {
              if (unknown & (1 << e) == 0) continue;
              final (a, b) = castleWallEdgeEnds(e);
              if (comp[a] != null &&
                  comp[a] == comp[b] &&
                  degreeIn(a) == 1 &&
                  degreeIn(b) == 1) {
                setOut(e);
              }
            }
          }
        }

        for (final arrow in arrows) {
          final got = _popcount(inM & arrow.mask);
          final unk = [
            for (var e = 0; e < kCastleWallEdgeCount; e++)
              if (arrow.mask & (1 << e) != 0 &&
                  inM & (1 << e) == 0 &&
                  outM & (1 << e) == 0)
                e,
          ];
          if (got > arrow.number || got + unk.length < arrow.number) {
            throw const _Conflict();
          }
          if (got == arrow.number) {
            for (final e in unk) {
              setOut(e);
            }
          } else if (got + unk.length == arrow.number) {
            for (final e in unk) {
              setIn(e);
            }
          }
        }

        for (final ray in parity) {
          final parityNow = _popcount(inM & ray.mask) % 2;
          final unk = [
            for (var e = 0; e < kCastleWallEdgeCount; e++)
              if (ray.mask & (1 << e) != 0 &&
                  inM & (1 << e) == 0 &&
                  outM & (1 << e) == 0)
                e,
          ];
          if (unk.isEmpty && parityNow != ray.target) {
            throw const _Conflict();
          }
          if (unk.length == 1) {
            if (parityNow == ray.target) {
              setOut(unk.single);
            } else {
              setIn(unk.single);
            }
          }
        }
      } on _Conflict {
        return done(rounds, false);
      }

      if (!changed) {
        // Connectivity articulation, only once the cheap rules stall.
        final onCells = [
          for (var cell = 0; cell < n * n; cell++)
            if (onM & (1 << cell) != 0) cell,
        ];
        if (onCells.length >= 2) {
          final possible = [
            for (var cell = 0; cell < n * n; cell++)
              if (offM & (1 << cell) == 0) cell,
          ];
          final adj = <int, List<int>>{
            for (final cell in possible) cell: <int>[],
          };
          for (var e = 0; e < kCastleWallEdgeCount; e++) {
            if (outM & (1 << e) != 0) continue;
            final (a, b) = castleWallEdgeEnds(e);
            if (adj.containsKey(a) && adj.containsKey(b)) {
              adj[a]!.add(b);
              adj[b]!.add(a);
            }
          }
          bool connectedWithout(int banned) {
            final start = onCells.firstWhere((c) => c != banned);
            final seen = {start};
            final stack = [start];
            while (stack.isNotEmpty) {
              final x = stack.removeLast();
              for (final y in adj[x] ?? const <int>[]) {
                if (y != banned && seen.add(y)) stack.add(y);
              }
            }
            return onCells.every((c) => c == banned || seen.contains(c));
          }

          if (!connectedWithout(-1)) return done(rounds, false);
          final forced = [
            for (final cell in possible)
              if (onM & (1 << cell) == 0 && !connectedWithout(cell))
                cell,
          ];
          if (forced.isNotEmpty) {
            for (final cell in forced) {
              onM |= 1 << cell;
            }
            continue;
          }
        }
        break;
      }
    }
    return done(rounds, true);
  }

  // ------------------------------------------------------------ exact solver

  int _branchEdge(CastleWallPropagation state) {
    final cellEdges = _cellEdges;
    int degreeIn(int cell) =>
        cellEdges[cell].where((e) => state.inMask & (1 << e) != 0).length;
    var first = -1;
    for (var e = 0; e < kCastleWallEdgeCount; e++) {
      if ((state.inMask | state.outMask) & (1 << e) != 0) continue;
      if (first < 0) first = e;
      final (a, b) = castleWallEdgeEnds(e);
      if (degreeIn(a) == 1 || degreeIn(b) == 1) return e;
    }
    return first;
  }

  /// Solves a clue set exactly: propagation first, then branching only
  /// when propagation stalls, counting answers up to [limit]. The
  /// propagation verdict is the no-guess proof, branching is only the
  /// uniqueness count.
  CastleWallSolveResult solveClues(
    Map<int, CastleWallClue> clues, {
    int limit = 2,
  }) {
    final proved = propagate(clues);
    if (!proved.consistent) {
      return const CastleWallSolveResult(
        solutions: [],
        propagationSolved: false,
        provedIn: 0,
        provedOut: 0,
        rounds: 0,
      );
    }
    final solutions = <int>[];
    var nodes = 0;

    void search(int inM, int outM, int onM, int offM) {
      if (solutions.length >= limit || ++nodes > 20000) return;
      final state = propagate(
        clues,
        inMask: inM,
        outMask: outM,
        onMask: onM,
        offMask: offM,
      );
      if (!state.consistent) return;
      if (state.complete) {
        if (isLegalClues(clues, state.inMask)) {
          solutions.add(state.inMask);
        }
        return;
      }
      final choice = _branchEdge(state);
      if (choice < 0) return;
      search(state.inMask | (1 << choice), state.outMask, state.onMask,
          state.offMask);
      if (solutions.length >= limit) return;
      search(state.inMask, state.outMask | (1 << choice), state.onMask,
          state.offMask);
    }

    search(0, 0, 0, 0);
    return CastleWallSolveResult(
      solutions: solutions,
      propagationSolved: proved.complete && solutions.length == 1,
      provedIn: proved.inMask,
      provedOut: proved.outMask,
      rounds: proved.rounds,
    );
  }

  CastleWallSolveResult solve(CastleWallPuzzle puzzle, {int limit = 2}) =>
      solveClues(puzzle.clues, limit: limit);

  int countSolutions(CastleWallPuzzle puzzle, {int limit = 2}) =>
      solve(puzzle, limit: limit).solutions.length;

  bool propagationSolves(CastleWallPuzzle puzzle) =>
      solve(puzzle).propagationSolved;

  /// One valid loop for a colour-only clue set, randomised branch
  /// order, or null when the node budget runs out. Used to seed a
  /// board before the full clue set is derived from the loop.
  int? _findFirst(Map<int, CastleWallClue> clues, Random rng) {
    final cellEdges = _cellEdges;
    var nodes = 0;

    int? search(int inM, int outM, int onM, int offM) {
      if (++nodes > 6000) return null;
      final state = propagate(
        clues,
        inMask: inM,
        outMask: outM,
        onMask: onM,
        offMask: offM,
      );
      if (!state.consistent) return null;
      if (state.complete) {
        return isLegalClues(clues, state.inMask) ? state.inMask : null;
      }
      int degreeIn(int cell) =>
          cellEdges[cell].where((e) => state.inMask & (1 << e) != 0).length;
      final unknown = [
        for (var e = 0; e < kCastleWallEdgeCount; e++)
          if ((state.inMask | state.outMask) & (1 << e) == 0) e,
      ]..shuffle(rng);
      var choice = unknown.first;
      for (final e in unknown) {
        final (a, b) = castleWallEdgeEnds(e);
        if (degreeIn(a) == 1 || degreeIn(b) == 1) {
          choice = e;
          break;
        }
      }
      final order = rng.nextDouble() < 0.3
          ? const [false, true]
          : const [true, false];
      for (final take in order) {
        final got = search(
          take ? state.inMask | (1 << choice) : state.inMask,
          take ? state.outMask : state.outMask | (1 << choice),
          state.onMask,
          state.offMask,
        );
        if (got != null) return got;
        if (nodes > 6000) return null;
      }
      return null;
    }

    return search(0, 0, 0, 0);
  }

  // ------------------------------------------------------------- generator

  /// One proved board, or a throw. A board that does not pass the
  /// acceptance filters (4 to 12 clues, at least one white, one black
  /// and two arrows, at least 3 propagation rounds, unique, no-guess)
  /// is thrown away rather than dealt unproved.
  CastleWallPuzzle generate({Random? random, int attempts = 200}) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final puzzle = _tryGenerate(rng);
      if (puzzle != null) return puzzle;
    }
    throw StateError(
      'could not build a unique ${kCastleWallSize}x$kCastleWallSize '
      'Castle Wall board in $attempts attempts',
    );
  }

  CastleWallPuzzle? _tryGenerate(Random rng) {
    const n = kCastleWallSize;
    final interior = [
      for (var row = 1; row < n - 1; row++)
        for (var col = 1; col < n - 1; col++) row * n + col,
    ]..shuffle(rng);
    final whites = interior.take(const [2, 2, 3][rng.nextInt(3)]).toList();
    final blackTarget = const [3, 4, 4, 5][rng.nextInt(4)];
    final blacks = <int>[];
    var tries = 0;
    while (blacks.length < blackTarget && tries < 100) {
      tries++;
      final cell = rng.nextInt(n * n);
      if (whites.contains(cell) || blacks.contains(cell)) continue;
      final nearWhite = whites.any(
        (w) =>
            (cell ~/ n - w ~/ n).abs() <= 1 &&
            (cell % n - w % n).abs() <= 1,
      );
      if (nearWhite) continue;
      blacks.add(cell);
    }
    final seedClues = <int, CastleWallClue>{
      for (final cell in whites)
        cell: CastleWallClue(colour: CastleWallColour.white),
      for (final cell in blacks)
        cell: CastleWallClue(colour: CastleWallColour.black),
    };
    final solution = _findFirst(seedClues, rng);
    if (solution == null) return null;
    if (_popcount(solution) < 10) return null;
    final order = _loopOrder(solution);
    if (order == null) return null;
    final rows = order.map((cell) => cell ~/ n);
    final cols = order.map((cell) => cell % n);
    if (rows.reduce(max) - rows.reduce(min) < 3) return null;
    if (cols.reduce(max) - cols.reduce(min) < 3) return null;

    // Derive the full clue set on every non-loop cell: true colour,
    // and the arrow whose count constrains most (closest to 0 or to
    // every segment counted). Tie break up, down, left, right, as
    // measured in the stress test.
    final on = order.toSet();
    final clues = <int, CastleWallClue>{};
    for (var cell = 0; cell < n * n; cell++) {
      if (on.contains(cell)) continue;
      final colour = _insideByPolygon(order, cell)
          ? CastleWallColour.white
          : CastleWallColour.black;
      ({int score, CastleWallDir dir, int number})? best;
      for (final dir in const [
        CastleWallDir.north,
        CastleWallDir.south,
        CastleWallDir.west,
        CastleWallDir.east,
      ]) {
        final mask = _arrowMask(cell, dir);
        if (mask == 0) continue;
        final number = _popcount(solution & mask);
        final score = min(number, _popcount(mask) - number);
        if (best == null || score < best.score) {
          best = (score: score, dir: dir, number: number);
        }
      }
      clues[cell] = best == null
          ? CastleWallClue(colour: colour)
          : CastleWallClue(
              colour: colour,
              arrow: best.dir,
              number: best.number,
            );
    }
    if (!isLegalClues(clues, solution)) return null;
    final full = propagate(clues);
    if (!full.complete || full.inMask != solution) return null;

    // Minimise under the propagator, in random order. Each downgrade
    // is kept only while propagation still finishes the board, so the
    // dealt board is no-guess and every remaining clue earns its place:
    // removing or downgrading any one of them later still breaks
    // propagation, because later steps only weaken the clue set.
    bool stillFinishes() {
      final state = propagate(clues);
      return state.complete && state.inMask == solution;
    }

    final cells = clues.keys.toList()..shuffle(rng);
    for (final cell in cells) {
      final saved = clues[cell];
      if (saved == null) continue;
      clues.remove(cell);
      if (stillFinishes()) continue;
      clues[cell] = saved;
      if (saved.hasArrow && !saved.isGrey) {
        clues[cell] = saved.withoutArrow();
        if (stillFinishes()) continue;
        clues[cell] = saved;
        clues[cell] = saved.asGrey();
        if (stillFinishes()) continue;
        clues[cell] = saved;
      }
    }

    final state = propagate(clues);
    if (!state.complete || state.inMask != solution) return null;
    final puzzle = CastleWallPuzzle(
      clues: clues,
      solutionEdges: solution,
      rounds: state.rounds,
    );
    if (puzzle.clueCount < 4 || puzzle.clueCount > 12) return null;
    if (puzzle.whiteCount < 1 || puzzle.blackCount < 1) return null;
    if (puzzle.arrowCount < 2) return null;
    if (state.rounds < 3) return null;
    final exact = solveClues(clues, limit: 2);
    if (!exact.isUnique || !exact.propagationSolved) return null;
    return puzzle;
  }

  // ---------------------------------------------------------- player moves

  /// True when the player's drawn segments finish the board.
  bool isSolved(CastleWallPuzzle puzzle, List<bool> edges) =>
      puzzle.isSolvedEdges(edges);

  int _degreeOf(List<bool> edges, int cell) {
    var degree = 0;
    for (final edge in _cellEdges[cell]) {
      if (edges[edge]) degree++;
    }
    return degree;
  }

  /// Tap a segment, or drag between its cells: lay it, or lift it when
  /// already drawn. Returns the new edges, or null when the move is not
  /// legal: a segment touching a clue cell (the loop never enters a
  /// clue), or a third segment at either end (the wall never branches).
  /// Lifting a drawn segment is always legal, so no state is unwinnable.
  List<bool>? applyToggleEdge(
    CastleWallPuzzle puzzle,
    List<bool> edges,
    int edge,
  ) {
    if (edge < 0 || edge >= kCastleWallEdgeCount) return null;
    final (a, b) = castleWallEdgeEnds(edge);
    if (puzzle.isClue(a) || puzzle.isClue(b)) return null;
    if (!edges[edge] &&
        (_degreeOf(edges, a) >= 2 || _degreeOf(edges, b) >= 2)) {
      return null;
    }
    final next = [...edges];
    next[edge] = !next[edge];
    return next;
  }

  /// Drag from [from] to a neighbouring [to]: toggle the segment
  /// between them. Null when they are not neighbours or the segment
  /// itself is not legal.
  List<bool>? applyDraw(
    CastleWallPuzzle puzzle,
    List<bool> edges,
    int from,
    int to,
  ) {
    if (from < 0 || from >= puzzle.cellCount) return null;
    if (to < 0 || to >= puzzle.cellCount) return null;
    final edge = castleWallEdgeId(from, to);
    if (edge < 0) return null;
    return applyToggleEdge(puzzle, edges, edge);
  }

  /// Tap a cell centre: cycle the inside/outside note. Clue cells
  /// already say where they end up, so they take no note. Returns null
  /// when the tap does nothing.
  List<int>? applyTapCell(
    CastleWallPuzzle puzzle,
    List<int> marks,
    int cell,
  ) {
    if (cell < 0 || cell >= puzzle.cellCount) return null;
    if (puzzle.isClue(cell)) return null;
    final next = [...marks];
    next[cell] = nextCastleWallMark(next[cell]);
    return next;
  }

  /// A segment the clues prove, for the hint: a proved segment the
  /// player has not drawn yet, drawn for them, or failing that a drawn
  /// segment propagation proves empty, lifted for them. Read off the
  /// propagator, not the stored answer. Drawing is hinted before
  /// lifting: laying wall is the move the player came for.
  ({int edge, bool drawn})? hint(
    CastleWallPuzzle puzzle,
    List<bool> edges,
  ) {
    final result = solve(puzzle);
    ({int edge, bool drawn})? lift;
    for (var edge = 0; edge < kCastleWallEdgeCount; edge++) {
      if (result.provedIn & (1 << edge) != 0 && !edges[edge]) {
        return (edge: edge, drawn: true);
      }
      if (result.provedOut & (1 << edge) != 0 && edges[edge]) {
        lift ??= (edge: edge, drawn: false);
      }
    }
    return lift;
  }

  /// Applies a hint segment.
  List<bool> applyHint(
    List<bool> edges,
    ({int edge, bool drawn}) found,
  ) {
    final next = [...edges];
    next[found.edge] = found.drawn;
    return next;
  }

  /// The finished wall.
  List<bool> solvedEdges(CastleWallPuzzle puzzle) => [
        for (var edge = 0; edge < kCastleWallEdgeCount; edge++)
          puzzle.solutionEdges & (1 << edge) != 0,
      ];
}
