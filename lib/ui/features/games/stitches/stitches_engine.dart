import 'dart:math';

/// Stitches: sew neighbouring regions together.
///
/// The grid is divided into regions. Every pair of side-adjacent regions
/// is joined by exactly one stitch across a shared border, k=1 in the
/// Nikoli canon. A stitch puts a hole in each of its two cells and no
/// cell holds more than one hole, so the stitches form a matching. The
/// numbers outside count holes in their row or column. Regions that only
/// touch at a corner need no stitch: that is the rule players get wrong,
/// and it is pinned by a test so it cannot drift.
///
/// The generator grows connected regions from random seeds, finds a
/// matching that realises every adjacent region pair, and reads the row
/// and column clues off it. A board is dealt only when an exact solver
/// counts exactly one answer and propagation (forced pair, used-cell
/// exclusion, full row and column exclusion, no branching) finishes it.
/// Anything else is thrown away and resampled rather than dealt unproved.
/// Rules only, own generator and solvers, no copied code.
enum StitchesSize {
  /// The feed deal: 5x5, 6 regions, about 9 stitches.
  small(rows: 5, cols: 5, regions: 6),

  /// The Library depth behind it: 6x6, 8 regions, about 13 stitches.
  large(rows: 6, cols: 6, regions: 8);

  const StitchesSize({
    required this.rows,
    required this.cols,
    required this.regions,
  });

  final int rows;
  final int cols;
  final int regions;

  int get cellCount => rows * cols;
}

/// One stitch: the two cells it joins, [a] before [b] in reading order.
/// The cells are always side neighbours.
typedef StitchEdge = ({int a, int b});

/// One pair of side-adjacent regions and every border edge a stitch
/// joining them could sit on.
class StitchesPair {
  const StitchesPair({
    required this.regionA,
    required this.regionB,
    required this.edges,
  });

  /// The two regions, [regionA] the smaller id.
  final int regionA;
  final int regionB;

  /// Candidate stitches across their shared border, in reading order.
  final List<StitchEdge> edges;
}

/// A Stitches board: the regions and clues the player sees, and the one
/// set of stitches that satisfies them.
class StitchesPuzzle {
  StitchesPuzzle({
    required this.size,
    required this.regionOf,
    required this.rowClues,
    required this.colClues,
    required this.solution,
  }) : assert(regionOf.length == size.cellCount),
       assert(rowClues.length == size.rows),
       assert(colClues.length == size.cols),
       pairs = _derivePairs(size, regionOf),
       assert(solution.length == _derivePairs(size, regionOf).length);

  final StitchesSize size;

  /// Per cell: the id of the region it belongs to.
  final List<int> regionOf;

  /// Per row: how many holes the row holds.
  final List<int> rowClues;

  /// Per column: how many holes the column holds.
  final List<int> colClues;

  /// One stitch per entry in [pairs], in the same order: the answer.
  final List<StitchEdge> solution;

  /// Every pair of side-adjacent regions, ordered by region ids.
  /// Corner-only contact produces no entry.
  final List<StitchesPair> pairs;

  int get rows => size.rows;

  int get cols => size.cols;

  int get cellCount => size.cellCount;

  int get regionCount => size.regions;

  /// Stitches to place: one per adjacent region pair.
  int get stitchCount => pairs.length;

  int rowOf(int cell) => cell ~/ cols;

  int colOf(int cell) => cell % cols;

  bool areNeighbours(int a, int b) =>
      (rowOf(a) - rowOf(b)).abs() + (colOf(a) - colOf(b)).abs() == 1;

  static List<StitchesPair> _derivePairs(
    StitchesSize size,
    List<int> regionOf,
  ) {
    final byKey = <int, List<StitchEdge>>{};
    for (var cell = 0; cell < size.cellCount; cell++) {
      final row = cell ~/ size.cols;
      final col = cell % size.cols;
      for (final other in [
        if (col + 1 < size.cols) cell + 1,
        if (row + 1 < size.rows) cell + size.cols,
      ]) {
        if (regionOf[cell] == regionOf[other]) continue;
        final lo = min(regionOf[cell], regionOf[other]);
        final hi = max(regionOf[cell], regionOf[other]);
        byKey.putIfAbsent(lo * 100 + hi, () => []).add((a: cell, b: other));
      }
    }
    final keys = byKey.keys.toList()..sort();
    return [
      for (final key in keys)
        StitchesPair(
          regionA: key ~/ 100,
          regionB: key % 100,
          edges: byKey[key]!,
        ),
    ];
  }

  /// The index in [pairs] of the region pair a stitch between [a] and [b]
  /// would join, or -1 when they share a region or are not neighbours.
  int pairIndexOf(int a, int b) {
    if (!areNeighbours(a, b)) return -1;
    if (regionOf[a] == regionOf[b]) return -1;
    final lo = min(regionOf[a], regionOf[b]);
    final hi = max(regionOf[a], regionOf[b]);
    for (var i = 0; i < pairs.length; i++) {
      if (pairs[i].regionA == lo && pairs[i].regionB == hi) return i;
    }
    return -1;
  }

  /// The answer in the player's vocabulary: per cell, the other end of
  /// its stitch, or -1 when the cell holds no hole.
  List<int> get solutionPartner {
    final partner = List<int>.filled(cellCount, -1);
    for (final edge in solution) {
      partner[edge.a] = edge.b;
      partner[edge.b] = edge.a;
    }
    return partner;
  }

  /// Holes in [row] in the player's marks.
  int rowHoles(List<int> partner, int row) {
    var count = 0;
    for (var col = 0; col < cols; col++) {
      if (partner[row * cols + col] != -1) count++;
    }
    return count;
  }

  /// Holes in [col] in the player's marks.
  int colHoles(List<int> partner, int col) {
    var count = 0;
    for (var row = 0; row < rows; row++) {
      if (partner[row * cols + col] != -1) count++;
    }
    return count;
  }

  /// Stitches currently placed, counting each once.
  int placedCount(List<int> partner) =>
      partner.where((other) => other != -1).length ~/ 2;

  /// Cells whose stitch breaks a rule the player can see: inside one
  /// region, a second stitch for a region pair that already has one, or
  /// a hole in a row or column that already holds more than its clue.
  /// Judged on the player's own marks only, so it leaks nothing.
  Set<int> conflictCells(List<int> partner) {
    final conflicts = <int>{};
    // The first stitch seen for each region pair, so a second stitch
    // flags both: neither one is the "right" one from the marks alone.
    final firstOfPair = <int, int>{};
    for (var cell = 0; cell < cellCount; cell++) {
      final other = partner[cell];
      if (other == -1 || cell > other) continue;
      final pair = pairIndexOf(cell, other);
      if (pair == -1) {
        conflicts.add(cell);
        conflicts.add(other);
        continue;
      }
      final first = firstOfPair[pair];
      if (first == null) {
        firstOfPair[pair] = cell;
      } else {
        conflicts
          ..add(cell)
          ..add(other)
          ..add(first)
          ..add(partner[first]);
      }
    }
    for (var row = 0; row < rows; row++) {
      if (rowHoles(partner, row) <= rowClues[row]) continue;
      for (var col = 0; col < cols; col++) {
        final cell = row * cols + col;
        if (partner[cell] != -1) conflicts.add(cell);
      }
    }
    for (var col = 0; col < cols; col++) {
      if (colHoles(partner, col) <= colClues[col]) continue;
      for (var row = 0; row < rows; row++) {
        final cell = row * cols + col;
        if (partner[cell] != -1) conflicts.add(cell);
      }
    }
    return conflicts;
  }

  /// True when every adjacent region pair holds exactly one stitch, no
  /// stitch sits inside a region, and every row and column clue matches.
  ///
  /// Judged by the rule, not by comparing against the stored answer, so
  /// the win test states the game rather than the generator's memory.
  bool isSolvedPartner(List<int> partner) {
    if (partner.length != cellCount) return false;
    final seenPairs = <int>{};
    for (var cell = 0; cell < cellCount; cell++) {
      final other = partner[cell];
      if (other == -1) continue;
      if (other < 0 || other >= cellCount) return false;
      if (partner[other] != cell) return false;
      if (!areNeighbours(cell, other)) return false;
      if (cell < other) {
        final pair = pairIndexOf(cell, other);
        if (pair == -1) return false;
        if (!seenPairs.add(pair)) return false;
      }
    }
    if (seenPairs.length != pairs.length) return false;
    for (var row = 0; row < rows; row++) {
      if (rowHoles(partner, row) != rowClues[row]) return false;
    }
    for (var col = 0; col < cols; col++) {
      if (colHoles(partner, col) != colClues[col]) return false;
    }
    return true;
  }
}

/// The result of running human-technique propagation over a board.
class StitchesPropagation {
  const StitchesPropagation({
    required this.placed,
    required this.consistent,
    required this.rounds,
  });

  /// Per region pair: the stitch propagation proved, or null.
  final List<StitchEdge?> placed;

  /// False when the clues contradict themselves.
  final bool consistent;

  final int rounds;

  bool get solved => consistent && placed.every((edge) => edge != null);

  int get decided => placed.where((edge) => edge != null).length;
}

class StitchesEngine {
  const StitchesEngine();

  // --------------------------------------------------------------- generator

  /// One board, or a throw.
  ///
  /// A layout is accepted only when a matching realises every region
  /// pair, the exact solver counts exactly one answer to the clues read
  /// off that matching, and propagation finishes the board at the same
  /// answer with no guessing. At 5x5 roughly one layout in eight passes,
  /// at 6x6 roughly one in forty-five, so the attempt budget is sized
  /// for the large board and the small one returns in a few tries.
  StitchesPuzzle generate(
    StitchesSize size, {
    Random? random,
    int attempts = 4000,
  }) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final regionOf = _growRegions(size, rng);
      final pairs = StitchesPuzzle._derivePairs(size, regionOf);
      // More stitches than holes can fit: no matching exists.
      if (2 * pairs.length > size.cellCount) continue;
      final solution = _findMatching(size, pairs, rng);
      if (solution == null) continue;
      final rowClues = List<int>.filled(size.rows, 0);
      final colClues = List<int>.filled(size.cols, 0);
      for (final edge in solution) {
        for (final cell in [edge.a, edge.b]) {
          rowClues[cell ~/ size.cols]++;
          colClues[cell % size.cols]++;
        }
      }
      final puzzle = StitchesPuzzle(
        size: size,
        regionOf: regionOf,
        rowClues: rowClues,
        colClues: colClues,
        solution: solution,
      );
      final answers = exactSolutions(puzzle, limit: 2);
      if (answers.length != 1) continue;
      if (!_sameEdges(answers.single, solution)) continue;
      final result = propagate(puzzle);
      if (!result.solved) continue;
      if (!_sameEdges([for (final edge in result.placed) edge!], solution)) {
        continue;
      }
      return puzzle;
    }
    throw StateError(
      'could not build a unique ${size.rows}x${size.cols} Stitches board '
      'in $attempts attempts',
    );
  }

  /// Connected regions grown from random seeds. Shuffled frontier cells
  /// each claim their first unfilled neighbour in a fixed direction
  /// order, one claim per frontier cell per pass. This shape bias is
  /// what the stress test measured; uniform frontier-edge growth gave
  /// fewer stitches and a lower acceptance rate.
  List<int> _growRegions(StitchesSize size, Random rng) {
    final cells = [for (var cell = 0; cell < size.cellCount; cell++) cell]
      ..shuffle(rng);
    final regionOf = List<int>.filled(size.cellCount, -1);
    final frontier = cells.sublist(0, size.regions);
    for (var i = 0; i < frontier.length; i++) {
      regionOf[frontier[i]] = i;
    }
    var filled = size.regions;
    const dirs = [(1, 0), (0, 1), (0, -1), (-1, 0)];
    while (filled < size.cellCount) {
      frontier.shuffle(rng);
      var grew = false;
      for (final cell in [...frontier]) {
        final row = cell ~/ size.cols;
        final col = cell % size.cols;
        for (final (dr, dc) in dirs) {
          final r = row + dr;
          final c = col + dc;
          if (r < 0 || r >= size.rows || c < 0 || c >= size.cols) continue;
          final other = r * size.cols + c;
          if (regionOf[other] != -1) continue;
          regionOf[other] = regionOf[cell];
          frontier.add(other);
          filled++;
          grew = true;
          break;
        }
      }
      if (!grew) break;
    }
    return regionOf;
  }

  /// One stitch per region pair, no cell reused, or null when the layout
  /// admits no such matching. Pairs with fewest border edges go first,
  /// candidates in random order, so the answer is not always the first
  /// border the scan meets.
  List<StitchEdge>? _findMatching(
    StitchesSize size,
    List<StitchesPair> pairs,
    Random rng,
  ) {
    final order = [for (var i = 0; i < pairs.length; i++) i]
      ..sort((a, b) => pairs[a].edges.length.compareTo(pairs[b].edges.length));
    final chosen = List<StitchEdge?>.filled(pairs.length, null);
    final used = List<bool>.filled(size.cellCount, false);

    bool search(int index) {
      if (index == order.length) return true;
      final pair = order[index];
      final candidates = [...pairs[pair].edges]..shuffle(rng);
      for (final edge in candidates) {
        if (used[edge.a] || used[edge.b]) continue;
        used[edge.a] = true;
        used[edge.b] = true;
        chosen[pair] = edge;
        if (search(index + 1)) return true;
        used[edge.a] = false;
        used[edge.b] = false;
        chosen[pair] = null;
      }
      return false;
    }

    if (!search(0)) return null;
    return [for (final edge in chosen) edge!];
  }

  bool _sameEdges(List<StitchEdge> a, List<StitchEdge> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // -------------------------------------------------------------- propagation

  /// Human-tier propagation over the puzzle's clues, from scratch.
  ///
  /// A candidate stitch is excluded when either cell already holds a
  /// hole, or when a hole in either cell would overflow its row or
  /// column clue (both cells in one row or column need room for two).
  /// A region pair left with one candidate is placed. No branching: a
  /// board this cannot finish is not dealt, however unique it is.
  StitchesPropagation propagate(StitchesPuzzle puzzle) {
    final pairs = puzzle.pairs;
    final candidates = <Set<int>>[
      for (final pair in pairs) {for (var i = 0; i < pair.edges.length; i++) i},
    ];
    final placed = List<StitchEdge?>.filled(pairs.length, null);
    final used = List<bool>.filled(puzzle.cellCount, false);
    var rounds = 0;

    StitchesPropagation done(bool consistent) => StitchesPropagation(
      placed: placed,
      consistent: consistent,
      rounds: rounds,
    );

    while (true) {
      rounds++;
      var changed = false;
      final rowHoles = List<int>.filled(puzzle.rows, 0);
      final colHoles = List<int>.filled(puzzle.cols, 0);
      for (final edge in placed) {
        if (edge == null) continue;
        for (final cell in [edge.a, edge.b]) {
          rowHoles[puzzle.rowOf(cell)]++;
          colHoles[puzzle.colOf(cell)]++;
        }
      }
      for (var i = 0; i < pairs.length; i++) {
        if (placed[i] != null) continue;
        final keep = <int>{};
        for (final j in candidates[i]) {
          final edge = pairs[i].edges[j];
          if (used[edge.a] || used[edge.b]) continue;
          final ra = puzzle.rowOf(edge.a);
          final ca = puzzle.colOf(edge.a);
          final rb = puzzle.rowOf(edge.b);
          final cb = puzzle.colOf(edge.b);
          if (rowHoles[ra] >= puzzle.rowClues[ra]) continue;
          if (rowHoles[rb] >= puzzle.rowClues[rb]) continue;
          if (colHoles[ca] >= puzzle.colClues[ca]) continue;
          if (colHoles[cb] >= puzzle.colClues[cb]) continue;
          if (ra == rb && rowHoles[ra] + 2 > puzzle.rowClues[ra]) continue;
          if (ca == cb && colHoles[ca] + 2 > puzzle.colClues[ca]) continue;
          keep.add(j);
        }
        if (keep.length != candidates[i].length) {
          candidates[i] = keep;
          changed = true;
        }
        if (candidates[i].isEmpty) return done(false);
        if (candidates[i].length == 1) {
          final edge = pairs[i].edges[candidates[i].single];
          placed[i] = edge;
          used[edge.a] = true;
          used[edge.b] = true;
          changed = true;
        }
      }
      if (placed.every((edge) => edge != null)) return done(true);
      // Stalled, not contradicted: the board needs a guess, so the
      // generator will not deal it, but the clues agree with each other.
      if (!changed) return done(true);
    }
  }

  // ------------------------------------------------------------ exact solver

  /// Every answer the clues allow, counted up to [limit].
  ///
  /// Independent of propagation on purpose: plain backtracking over
  /// region pairs with row and column caps, so a bug in the human tier
  /// cannot also bless itself here.
  List<List<StitchEdge>> exactSolutions(
    StitchesPuzzle puzzle, {
    int limit = 2,
  }) {
    final pairs = puzzle.pairs;
    final order = [for (var i = 0; i < pairs.length; i++) i]
      ..sort((a, b) => pairs[a].edges.length.compareTo(pairs[b].edges.length));
    final used = List<bool>.filled(puzzle.cellCount, false);
    final rowHoles = List<int>.filled(puzzle.rows, 0);
    final colHoles = List<int>.filled(puzzle.cols, 0);
    final chosen = List<StitchEdge?>.filled(pairs.length, null);
    final solutions = <List<StitchEdge>>[];

    bool fits(StitchEdge edge) {
      if (used[edge.a] || used[edge.b]) return false;
      final ra = puzzle.rowOf(edge.a);
      final ca = puzzle.colOf(edge.a);
      final rb = puzzle.rowOf(edge.b);
      final cb = puzzle.colOf(edge.b);
      if (rowHoles[ra] + 1 > puzzle.rowClues[ra]) return false;
      if (rowHoles[rb] + 1 > puzzle.rowClues[rb]) return false;
      if (colHoles[ca] + 1 > puzzle.colClues[ca]) return false;
      if (colHoles[cb] + 1 > puzzle.colClues[cb]) return false;
      if (ra == rb && rowHoles[ra] + 2 > puzzle.rowClues[ra]) return false;
      if (ca == cb && colHoles[ca] + 2 > puzzle.colClues[ca]) return false;
      return true;
    }

    void search(int index) {
      if (solutions.length >= limit) return;
      if (index == order.length) {
        for (var row = 0; row < puzzle.rows; row++) {
          if (rowHoles[row] != puzzle.rowClues[row]) return;
        }
        for (var col = 0; col < puzzle.cols; col++) {
          if (colHoles[col] != puzzle.colClues[col]) return;
        }
        solutions.add([for (final edge in chosen) edge!]);
        return;
      }
      final pair = order[index];
      for (final edge in pairs[pair].edges) {
        if (!fits(edge)) continue;
        used[edge.a] = true;
        used[edge.b] = true;
        rowHoles[puzzle.rowOf(edge.a)]++;
        rowHoles[puzzle.rowOf(edge.b)]++;
        colHoles[puzzle.colOf(edge.a)]++;
        colHoles[puzzle.colOf(edge.b)]++;
        chosen[pair] = edge;
        search(index + 1);
        chosen[pair] = null;
        rowHoles[puzzle.rowOf(edge.a)]--;
        rowHoles[puzzle.rowOf(edge.b)]--;
        colHoles[puzzle.colOf(edge.a)]--;
        colHoles[puzzle.colOf(edge.b)]--;
        used[edge.a] = false;
        used[edge.b] = false;
        if (solutions.length >= limit) return;
      }
    }

    search(0);
    return solutions;
  }

  /// Answers the clues allow, counted up to [limit].
  int countSolutions(StitchesPuzzle puzzle, {int limit = 2}) =>
      exactSolutions(puzzle, limit: limit).length;

  // ------------------------------------------------------------------- rules

  bool isSolved(StitchesPuzzle puzzle, List<int> partner) =>
      puzzle.isSolvedPartner(partner);

  /// The marks after toggling the stitch between [a] and [b], or null
  /// when that stitch cannot be toggled: the cells are not neighbours,
  /// or one of them already holds a hole from another stitch. A stitch
  /// inside one region or a second stitch for one region pair is
  /// allowed and painted as a conflict, because forbidding it would do
  /// the player's reasoning for them. Lifting a stitch is the same
  /// toggle backwards.
  List<int>? toggle(StitchesPuzzle puzzle, List<int> partner, int a, int b) {
    if (a < 0 || a >= puzzle.cellCount) return null;
    if (b < 0 || b >= puzzle.cellCount) return null;
    if (!puzzle.areNeighbours(a, b)) return null;
    final next = [...partner];
    if (partner[a] == b && partner[b] == a) {
      next[a] = -1;
      next[b] = -1;
      return next;
    }
    if (partner[a] != -1 || partner[b] != -1) return null;
    next[a] = b;
    next[b] = a;
    return next;
  }

  /// A stitch propagation proves that the player has not placed. The
  /// caller applies it, clearing any wrong stitch that holds one of its
  /// cells: an outline cannot say where the thread goes, and a second
  /// hint must move on to a different stitch.
  StitchEdge? hint(StitchesPuzzle puzzle, List<int> partner) {
    final result = propagate(puzzle);
    if (!result.solved) return null;
    for (final edge in result.placed) {
      if (partner[edge!.a] != edge.b) return edge;
    }
    return null;
  }
}
