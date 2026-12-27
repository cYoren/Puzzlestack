import 'dart:math';

/// Palisade: wall off regions of five. Numbers count a cell's walls.
///
/// Partition the grid into connected regions, every region exactly
/// [PalisadeSize.regionSize] cells. A clue counts the walls on the four
/// sides of its cell, outer border included, so a corner clue starts at
/// two before any internal wall is drawn. That inclusion is pinned by a
/// test so it cannot drift. Nikoli calls the classic region-five form
/// Five Cells; this is the existing canon, rules only, own generator
/// and solvers, no copied code.
///
/// The generator samples a tiling exactly uniformly over all tilings of
/// the board, clues every cell, then greedily removes clues while basic
/// propagation still solves the board, and restores one removed clue at
/// random. The restored clue keeps the board unique and guess-free, and
/// multiplies the distinct clue sets each tiling can deal: at the feed
/// size the tiling pool alone is only a few hundred, and a compact-biased
/// growth sampler collapsed it further in stress testing. Propagation is
/// sound, so a fully propagated board has exactly one answer. An
/// independent exact solver (propagation with the subset tier off, plus
/// branching, count capped at 2) re-verifies every accepted board
/// anyway: a board ships only when both agree it is unique and
/// finishable without guessing.
enum PalisadeSize {
  small(rows: 4, cols: 5, regionSize: 5),
  medium(rows: 5, cols: 5, regionSize: 5),
  large(rows: 5, cols: 6, regionSize: 5);

  const PalisadeSize({
    required this.rows,
    required this.cols,
    required this.regionSize,
  });

  final int rows;
  final int cols;
  final int regionSize;

  int get cellCount => rows * cols;

  int get regionCount => cellCount ~/ regionSize;
}

/// What propagation has proved about one internal edge. Three states,
/// three values: unknown is not open, or a dealt board would look
/// decided from the first frame. The player only toggles walls; open is
/// the solver's word for a proved non-wall.
const int kPalisadeUnknown = 0;
const int kPalisadeOpen = 1;
const int kPalisadeWall = 2;

/// Maps a solution edge to the solver vocabulary.
int palisadeMarkOfSolution(bool isWall) =>
    isWall ? kPalisadeWall : kPalisadeOpen;

/// One internal edge between two neighbouring cells, [a] before [b].
class PalisadeEdge {
  const PalisadeEdge(this.a, this.b);

  final int a;
  final int b;

  bool get isHorizontal => b == a + 1;
}

/// A Palisade board: the clues the player sees, and the one partition
/// that satisfies them. A missing clue is null, never 0: 0 is a real
/// clue value a cell would carry if it had no walls at all, which the
/// outer border makes impossible on the rim and rare inside.
class PalisadePuzzle {
  PalisadePuzzle({
    required this.size,
    required this.clues,
    required this.solutionWalls,
    required this.solutionOwner,
  })  : assert(clues.length == size.cellCount),
        assert(solutionOwner.length == size.cellCount);

  final PalisadeSize size;

  /// Per cell: the clue number, or null when the cell carries no clue.
  final List<int?> clues;

  /// Per internal edge, in [edges] order: true when the answer walls it.
  final List<bool> solutionWalls;

  /// Per cell: which region of the answer it belongs to.
  final List<int> solutionOwner;

  int get rows => size.rows;

  int get cols => size.cols;

  int get cellCount => size.cellCount;

  int get regionSize => size.regionSize;

  int get regionCount => size.regionCount;

  int get clueCount => clues.where((clue) => clue != null).length;

  int get wallCount => solutionWalls.where((isWall) => isWall).length;

  /// Every internal edge, right and down from each cell, in scan order.
  late final List<PalisadeEdge> edges = [
    for (var row = 0; row < rows; row++)
      for (var col = 0; col < cols; col++) ...[
        if (col + 1 < cols)
          PalisadeEdge(row * cols + col, row * cols + col + 1),
        if (row + 1 < rows)
          PalisadeEdge(row * cols + col, (row + 1) * cols + col),
      ],
  ];

  int get edgeCount => edges.length;

  /// Per cell: the internal edges touching it.
  late final List<List<int>> cellEdges = () {
    final result = [for (var cell = 0; cell < cellCount; cell++) <int>[]];
    for (var i = 0; i < edges.length; i++) {
      result[edges[i].a].add(i);
      result[edges[i].b].add(i);
    }
    return result;
  }();

  /// The index of the edge between two neighbouring cells, or null.
  int? edgeIndexBetween(int a, int b) {
    final lo = min(a, b);
    final hi = max(a, b);
    for (var i = 0; i < edges.length; i++) {
      if (edges[i].a == lo && edges[i].b == hi) return i;
    }
    return null;
  }

  List<int> neighbours(int cell) {
    final row = cell ~/ cols;
    final col = cell % cols;
    return [
      if (col > 0) cell - 1,
      if (col + 1 < cols) cell + 1,
      if (row > 0) cell - cols,
      if (row + 1 < rows) cell + cols,
    ];
  }

  /// Walls the outer border contributes to [cell]: two in a corner, one
  /// on a rim, none inside. Clues count these.
  int outerWalls(int cell) {
    final row = cell ~/ cols;
    final col = cell % cols;
    return (row == 0 ? 1 : 0) +
        (row == rows - 1 ? 1 : 0) +
        (col == 0 ? 1 : 0) +
        (col == cols - 1 ? 1 : 0);
  }

  /// Walls around [cell] in the answer, outer border included.
  int clueOfSolution(int cell) =>
      outerWalls(cell) +
      cellEdges[cell].where((edge) => solutionWalls[edge]).length;

  /// Walls around [cell] in the player's walls, outer border included.
  int wallsAround(List<bool> walls, int cell) =>
      outerWalls(cell) +
      cellEdges[cell].where((edge) => walls[edge]).length;

  /// True when the player's wall count around a clue already matches
  /// it. Feedback on the player's own walls only, so it leaks nothing.
  bool isClueSatisfied(List<bool> walls, int cell) {
    final clue = clues[cell];
    return clue != null && wallsAround(walls, cell) == clue;
  }

  /// The regions the player's walls currently enclose: connected
  /// components of cells joined by non-wall edges.
  List<List<int>> regionsOf(List<bool> walls) {
    final seen = List<bool>.filled(cellCount, false);
    final regions = <List<int>>[];
    for (var start = 0; start < cellCount; start++) {
      if (seen[start]) continue;
      final region = <int>[];
      final stack = [start];
      seen[start] = true;
      while (stack.isNotEmpty) {
        final cell = stack.removeLast();
        region.add(cell);
        for (final edge in cellEdges[cell]) {
          if (walls[edge]) continue;
          final other = edges[edge].a == cell ? edges[edge].b : edges[edge].a;
          if (!seen[other]) {
            seen[other] = true;
            stack.add(other);
          }
        }
      }
      regions.add(region);
    }
    return regions;
  }

  /// Regions already closed at exactly the region size.
  int closedRegions(List<bool> walls) =>
      regionsOf(walls).where((region) => region.length == regionSize).length;

  /// True when every region is exactly the region size and every clue
  /// counts the walls around its cell, outer border included.
  ///
  /// Judged by the rule, not by comparing against the stored answer, so
  /// the win test states the game rather than the generator's memory.
  bool isSolvedWalls(List<bool> walls) {
    if (walls.length != edgeCount) return false;
    for (final region in regionsOf(walls)) {
      if (region.length != regionSize) return false;
    }
    for (var cell = 0; cell < cellCount; cell++) {
      final clue = clues[cell];
      if (clue != null && wallsAround(walls, cell) != clue) return false;
    }
    return true;
  }
}

/// The result of running basic propagation over a clue set.
class PalisadePropagation {
  const PalisadePropagation({
    required this.marks,
    required this.consistent,
    required this.rounds,
  });

  /// Per edge: [kPalisadeUnknown], [kPalisadeOpen] or [kPalisadeWall]
  /// as proved.
  final List<int> marks;

  /// False when the clues contradict themselves.
  final bool consistent;

  final int rounds;

  bool get solved =>
      consistent && marks.every((mark) => mark != kPalisadeUnknown);

  int get decided => marks.where((mark) => mark != kPalisadeUnknown).length;
}

class PalisadeEngine {
  const PalisadeEngine();

  // --------------------------------------------------------------- generator

  /// One board, or a throw.
  ///
  /// A tiling is accepted only when its full clue set is finishable by
  /// basic propagation, the minimised clues (plus one restored clue)
  /// still solve by basic propagation back to that tiling, and the
  /// exact solver counts exactly one answer. Anything else is thrown
  /// away and resampled rather than dealt unproved.
  PalisadePuzzle generate(
    PalisadeSize size, {
    Random? random,
    int attempts = 200,
  }) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final owner = _sampleTiling(size, rng);
      final probe = PalisadePuzzle(
        size: size,
        clues: List<int?>.filled(size.cellCount, null),
        solutionWalls: const [],
        solutionOwner: owner,
      );
      final solutionWalls = [
        for (final edge in probe.edges) owner[edge.a] != owner[edge.b],
      ];
      final full = <int?>[
        for (var cell = 0; cell < size.cellCount; cell++)
          probe.outerWalls(cell) +
              probe
                  .neighbours(cell)
                  .where((other) => owner[other] != owner[cell])
                  .length,
      ];
      if (!_propagate(size, full, useSubset: true).solved) continue;
      // Greedy clue removal in random order: a clue goes only while the
      // board stays solvable by basic propagation alone, back to this
      // tiling.
      final clues = [...full];
      final removed = <int>[];
      final order = [for (var cell = 0; cell < size.cellCount; cell++) cell]
        ..shuffle(rng);
      for (final cell in order) {
        final trial = [...clues];
        trial[cell] = null;
        final result = _propagate(size, trial, useSubset: true);
        if (result.solved && _matches(result.marks, solutionWalls)) {
          clues[cell] = null;
          removed.add(cell);
        }
      }
      // Restore one removed clue at random. It cannot break uniqueness
      // or the no-guess proof, and it widens the pool of distinct clue
      // sets a tiling can deal, which is the freshness bottleneck at
      // the feed size.
      if (removed.isNotEmpty) {
        final restored = removed[rng.nextInt(removed.length)];
        clues[restored] = full[restored];
      }
      final puzzle = PalisadePuzzle(
        size: size,
        clues: clues,
        solutionWalls: solutionWalls,
        solutionOwner: owner,
      );
      if (!_propagate(size, clues, useSubset: true).solved) continue;
      final answers = exactSolutions(puzzle, limit: 2);
      if (answers.length != 1) continue;
      if (!_sameWalls(answers.single, solutionWalls)) continue;
      return puzzle;
    }
    throw StateError(
      'could not build a unique ${size.cols}x${size.rows} Palisade board '
      'in $attempts attempts',
    );
  }

  bool _matches(List<int> marks, List<bool> solutionWalls) {
    for (var edge = 0; edge < solutionWalls.length; edge++) {
      if (marks[edge] != palisadeMarkOfSolution(solutionWalls[edge])) {
        return false;
      }
    }
    return true;
  }

  bool _sameWalls(List<bool> a, List<bool> b) {
    if (a.length != b.length) return false;
    for (var edge = 0; edge < a.length; edge++) {
      if (a[edge] != b[edge]) return false;
    }
    return true;
  }

  // --------------------------------------------------------- tiling sampler

  /// Placement tables per size, built once: every connected region as a
  /// bit mask, grouped by the cells it covers, plus the number of ways
  /// to tile each reachable remainder mask.
  static final Map<PalisadeSize, _TilingTable> _tables = {};

  _TilingTable _tableFor(PalisadeSize size) =>
      _tables.putIfAbsent(size, () => _TilingTable.build(size));

  /// A tiling sampled exactly uniformly over all tilings of the board.
  ///
  /// Each placement covering the first free cell is chosen with
  /// probability proportional to the number of completions of the
  /// remaining cells, counted by bitmask DP. A growth sampler biased
  /// toward compact regions collapsed the feed-size pool in stress
  /// testing; uniform sampling is the widening.
  List<int> _sampleTiling(PalisadeSize size, Random rng) {
    final table = _tableFor(size);
    var mask = (1 << size.cellCount) - 1;
    final owner = List<int>.filled(size.cellCount, -1);
    var label = 0;
    while (mask != 0) {
      var cell = 0;
      while (mask & (1 << cell) == 0) {
        cell++;
      }
      final options = [
        for (final placement in table.byCell[cell])
          if (placement & mask == placement) placement,
      ];
      var total = 0;
      for (final placement in options) {
        total += table.completions[mask ^ placement] ?? 0;
      }
      var pick = rng.nextInt(total);
      var chosen = options.first;
      for (final placement in options) {
        final weight = table.completions[mask ^ placement] ?? 0;
        if (pick < weight) {
          chosen = placement;
          break;
        }
        pick -= weight;
      }
      for (var other = 0; other < size.cellCount; other++) {
        if (chosen & (1 << other) != 0) owner[other] = label;
      }
      label++;
      mask ^= chosen;
    }
    return owner;
  }

  // -------------------------------------------------------------- propagation

  /// Basic propagation over the puzzle's clues, from scratch. Basic is
  /// the human tier here: clue forcing, region-size reasoning, walled
  /// pockets, the vertex rule and pairwise clue subsets. No branching,
  /// no lookahead, so a solved result is a no-guess proof.
  PalisadePropagation propagate(PalisadePuzzle puzzle) =>
      _propagate(puzzle.size, puzzle.clues, useSubset: true);

  PalisadePropagation _propagate(
    PalisadeSize size,
    List<int?> clues, {
    required bool useSubset,
    List<int>? seed,
  }) {
    final probe = PalisadePuzzle(
      size: size,
      clues: clues,
      solutionWalls: const [],
      solutionOwner: List<int>.filled(size.cellCount, 0),
    );
    final edges = probe.edges;
    final cellEdges = probe.cellEdges;
    final marks = seed == null
        ? List<int>.filled(edges.length, kPalisadeUnknown)
        : [...seed];
    var rounds = 0;

    PalisadePropagation done(bool consistent) => PalisadePropagation(
          marks: marks,
          consistent: consistent,
          rounds: rounds,
        );

    // Components of cells joined by edges whose mark is in [want].
    (List<int>, List<List<int>>) components(Set<int> want) {
      final comp = List<int>.filled(size.cellCount, -1);
      final comps = <List<int>>[];
      for (var start = 0; start < size.cellCount; start++) {
        if (comp[start] >= 0) continue;
        final id = comps.length;
        final cells = <int>[];
        final stack = [start];
        comp[start] = id;
        while (stack.isNotEmpty) {
          final cell = stack.removeLast();
          cells.add(cell);
          for (final edge in cellEdges[cell]) {
            if (!want.contains(marks[edge])) continue;
            final other =
                edges[edge].a == cell ? edges[edge].b : edges[edge].a;
            if (comp[other] < 0) {
              comp[other] = id;
              stack.add(other);
            }
          }
        }
        comps.add(cells);
      }
      return (comp, comps);
    }

    while (true) {
      rounds++;
      var changed = false;
      bool setEdge(int edge, int value) {
        if (marks[edge] == value) return true;
        if (marks[edge] != kPalisadeUnknown) return false;
        marks[edge] = value;
        changed = true;
        return true;
      }

      // Clues: a clue already met opens its remaining sides, a clue
      // needing every remaining side walls them all. The outer border
      // is part of the count from the first frame.
      for (var cell = 0; cell < size.cellCount; cell++) {
        final clue = clues[cell];
        if (clue == null) continue;
        var need = clue - probe.outerWalls(cell);
        final unknown = <int>[];
        for (final edge in cellEdges[cell]) {
          if (marks[edge] == kPalisadeWall) need--;
          if (marks[edge] == kPalisadeUnknown) unknown.add(edge);
        }
        if (need < 0 || need > unknown.length) return done(false);
        if (unknown.isEmpty) continue;
        if (need == 0) {
          for (final edge in unknown) {
            if (!setEdge(edge, kPalisadeOpen)) return done(false);
          }
        } else if (need == unknown.length) {
          for (final edge in unknown) {
            if (!setEdge(edge, kPalisadeWall)) return done(false);
          }
        }
      }

      // Open components are region fragments. One over size is a
      // contradiction; an edge inside one fragment is open; an edge
      // joining fragments over size is a wall; a full region closes; a
      // short fragment with one frontier fragment must join it.
      final (comp, comps) = components({kPalisadeOpen});
      if (comps.any((cells) => cells.length > size.regionSize)) {
        return done(false);
      }
      final frontier = <int, List<(int, int)>>{};
      for (var edge = 0; edge < edges.length; edge++) {
        if (marks[edge] != kPalisadeUnknown) continue;
        final ca = comp[edges[edge].a];
        final cb = comp[edges[edge].b];
        if (ca == cb) {
          if (!setEdge(edge, kPalisadeOpen)) return done(false);
        } else if (comps[ca].length + comps[cb].length > size.regionSize) {
          if (!setEdge(edge, kPalisadeWall)) return done(false);
        } else {
          frontier.putIfAbsent(ca, () => []).add((edge, cb));
          frontier.putIfAbsent(cb, () => []).add((edge, ca));
        }
      }
      for (var id = 0; id < comps.length; id++) {
        final cells = comps[id];
        final fr = frontier[id] ?? const <(int, int)>[];
        if (cells.length == size.regionSize) {
          for (final (edge, _) in fr) {
            if (!setEdge(edge, kPalisadeWall)) return done(false);
          }
        } else if (cells.length < size.regionSize) {
          if (fr.isEmpty) return done(false);
          final others = {for (final (_, other) in fr) other};
          if (others.length == 1) {
            for (final (edge, _) in fr) {
              if (!setEdge(edge, kPalisadeOpen)) return done(false);
            }
          }
        }
      }

      // Pairwise clue subsets: bound the walls in the overlap of two
      // clues and in each difference, and decide a part when its bound
      // is forced to none or to its full size. No branching.
      if (useSubset) {
        final info = <({Set<int> unknown, int need})>[];
        for (var cell = 0; cell < size.cellCount; cell++) {
          final clue = clues[cell];
          if (clue == null) continue;
          var need = clue - probe.outerWalls(cell);
          final unknown = <int>{};
          for (final edge in cellEdges[cell]) {
            if (marks[edge] == kPalisadeWall) need--;
            if (marks[edge] == kPalisadeUnknown) unknown.add(edge);
          }
          if (unknown.isNotEmpty) info.add((unknown: unknown, need: need));
        }
        final byEdge = <int, List<int>>{};
        for (var i = 0; i < info.length; i++) {
          for (final edge in info[i].unknown) {
            byEdge.putIfAbsent(edge, () => []).add(i);
          }
        }
        final pairs = <(int, int)>{};
        for (final indexes in byEdge.values) {
          for (final i in indexes) {
            for (final j in indexes) {
              if (i < j) pairs.add((i, j));
            }
          }
        }
        for (final (i, j) in pairs) {
          final a = info[i];
          final b = info[j];
          final inter = a.unknown.intersection(b.unknown);
          if (inter.isEmpty) continue;
          final onlyA = a.unknown.difference(b.unknown);
          final onlyB = b.unknown.difference(a.unknown);
          final loInter = max(
            0,
            max(a.need - onlyA.length, b.need - onlyB.length),
          );
          final hiInter = min(inter.length, min(a.need, b.need));
          if (loInter > hiInter) return done(false);
          final parts = <({Set<int> cells, int lo, int hi})>[
            (cells: inter, lo: loInter, hi: hiInter),
            (cells: onlyA, lo: a.need - hiInter, hi: a.need - loInter),
            (cells: onlyB, lo: b.need - hiInter, hi: b.need - loInter),
          ];
          for (final part in parts) {
            if (part.cells.isEmpty) continue;
            if (part.hi <= 0) {
              for (final edge in part.cells) {
                if (!setEdge(edge, kPalisadeOpen)) return done(false);
              }
            } else if (part.lo >= part.cells.length) {
              for (final edge in part.cells) {
                if (!setEdge(edge, kPalisadeWall)) return done(false);
              }
            }
          }
        }
      }

      // Walled pockets: cells joined by open or unknown edges form a
      // pocket that must hold a whole number of regions. A pocket of
      // exactly one region is that region, so its insides are open.
      final (_, pockets) = components({kPalisadeOpen, kPalisadeUnknown});
      for (final cells in pockets) {
        if (cells.length % size.regionSize != 0) return done(false);
        if (cells.length == size.regionSize) {
          final cellSet = cells.toSet();
          for (var edge = 0; edge < edges.length; edge++) {
            if (marks[edge] == kPalisadeUnknown &&
                cellSet.contains(edges[edge].a) &&
                cellSet.contains(edges[edge].b)) {
              if (!setEdge(edge, kPalisadeOpen)) return done(false);
            }
          }
        }
      }

      // Wall degree at an interior vertex is never exactly one: the
      // boundary network cannot end in the middle of the board.
      for (var row = 1; row < size.rows; row++) {
        for (var col = 1; col < size.cols; col++) {
          final ids = <int>[];
          final corners = [
            ((row - 1) * size.cols + col - 1, (row - 1) * size.cols + col),
            ((row - 1) * size.cols + col, row * size.cols + col),
            (row * size.cols + col - 1, row * size.cols + col),
            ((row - 1) * size.cols + col - 1, row * size.cols + col - 1),
          ];
          for (final (a, b) in corners) {
            final edge = probe.edgeIndexBetween(a, b);
            if (edge != null) ids.add(edge);
          }
          final walls =
              ids.where((edge) => marks[edge] == kPalisadeWall).length;
          final unknown = [
            for (final edge in ids)
              if (marks[edge] == kPalisadeUnknown) edge,
          ];
          if (walls == 1 && unknown.length == 1) {
            if (!setEdge(unknown.single, kPalisadeWall)) return done(false);
          } else if (walls == 0 && unknown.length == 1) {
            if (!setEdge(unknown.single, kPalisadeOpen)) return done(false);
          } else if (walls == 1 && unknown.isEmpty) {
            return done(false);
          }
        }
      }

      if (!changed) break;
    }

    // A fully decided board still has to be a legal partition meeting
    // every clue; decided and wrong is a contradiction, not a solve.
    if (marks.every((mark) => mark != kPalisadeUnknown)) {
      final walls = [for (final mark in marks) mark == kPalisadeWall];
      final legal = PalisadePuzzle(
        size: size,
        clues: clues,
        solutionWalls: walls,
        solutionOwner: List<int>.filled(size.cellCount, 0),
      ).isSolvedWalls(walls);
      if (!legal) return done(false);
    }
    return done(true);
  }

  // ------------------------------------------------------------ exact solver

  /// Every answer the clues allow, counted up to [limit].
  ///
  /// Independent of the subset tier on purpose: propagation without
  /// subset reasoning, plus branching, so a bug in subset reasoning
  /// cannot also bless itself here.
  List<List<bool>> exactSolutions(PalisadePuzzle puzzle, {int limit = 2}) {
    final solutions = <List<bool>>[];

    void search(List<int> seed) {
      if (solutions.length >= limit) return;
      final result = _propagate(
        puzzle.size,
        puzzle.clues,
        useSubset: false,
        seed: seed,
      );
      if (!result.consistent) return;
      final unknown = <int>[
        for (var edge = 0; edge < result.marks.length; edge++)
          if (result.marks[edge] == kPalisadeUnknown) edge,
      ];
      if (unknown.isEmpty) {
        final walls = [
          for (final mark in result.marks) mark == kPalisadeWall,
        ];
        if (puzzle.isSolvedWalls(walls)) solutions.add(walls);
        return;
      }
      int score(int edge) {
        final e = puzzle.edges[edge];
        return (puzzle.clues[e.a] != null ? 1 : 0) +
            (puzzle.clues[e.b] != null ? 1 : 0);
      }

      unknown.sort((a, b) => score(b).compareTo(score(a)));
      final edge = unknown.first;
      for (final value in const [kPalisadeWall, kPalisadeOpen]) {
        final next = [...result.marks];
        next[edge] = value;
        search(next);
        if (solutions.length >= limit) return;
      }
    }

    search(List<int>.filled(puzzle.edgeCount, kPalisadeUnknown));
    return solutions;
  }

  /// Answers the clues allow, counted up to [limit].
  int countSolutions(PalisadePuzzle puzzle, {int limit = 2}) =>
      exactSolutions(puzzle, limit: limit).length;

  // ------------------------------------------------------------------- rules

  bool isSolved(PalisadePuzzle puzzle, List<bool> walls) =>
      puzzle.isSolvedWalls(walls);

  /// An edge propagation proves, wall or open, that the player has not
  /// already set that way. The caller applies it: an outline cannot say
  /// build or remove, and a second hint must move on.
  ({int edge, bool isWall})? hint(PalisadePuzzle puzzle, List<bool> walls) {
    final result = propagate(puzzle);
    if (!result.solved) return null;
    for (var edge = 0; edge < puzzle.edgeCount; edge++) {
      final proved = result.marks[edge] == kPalisadeWall;
      if (walls[edge] != proved) return (edge: edge, isWall: proved);
    }
    return null;
  }
}

/// Every connected region placement of one board size, and how many
/// ways each reachable remainder mask can still be tiled.
class _TilingTable {
  _TilingTable(this.byCell, this.completions);

  /// Per cell: placement masks covering that cell.
  final List<List<int>> byCell;

  /// Remainder mask to number of tilings of exactly those cells.
  final Map<int, int> completions;

  factory _TilingTable.build(PalisadeSize size) {
    List<int> neighbours(int cell) {
      final row = cell ~/ size.cols;
      final col = cell % size.cols;
      return [
        if (col > 0) cell - 1,
        if (col + 1 < size.cols) cell + 1,
        if (row > 0) cell - size.cols,
        if (row + 1 < size.rows) cell + size.cols,
      ];
    }

    // Connected sets by growth with a forbidden set, so each placement
    // is found once however it could have grown.
    final found = <int>{};
    void grow(Set<int> region, Set<int> frontier, Set<int> forbidden) {
      if (region.length == size.regionSize) {
        var mask = 0;
        for (final cell in region) {
          mask |= 1 << cell;
        }
        found.add(mask);
        return;
      }
      final options = frontier.toList();
      for (var i = 0; i < options.length; i++) {
        final cell = options[i];
        final nextFrontier = <int>{
          ...options.sublist(i + 1),
          for (final other in neighbours(cell))
            if (!region.contains(other) && !forbidden.contains(other)) other,
        };
        grow({...region, cell}, nextFrontier, {...forbidden, cell});
      }
    }

    for (var seed = 0; seed < size.cellCount; seed++) {
      grow({seed}, neighbours(seed).toSet(), {seed});
    }

    final byCell = [for (var cell = 0; cell < size.cellCount; cell++) <int>[]];
    for (final mask in found) {
      for (var cell = 0; cell < size.cellCount; cell++) {
        if (mask & (1 << cell) != 0) byCell[cell].add(mask);
      }
    }

    final completions = <int, int>{0: 1};
    int count(int mask) {
      final known = completions[mask];
      if (known != null) return known;
      var cell = 0;
      while (mask & (1 << cell) == 0) {
        cell++;
      }
      var total = 0;
      for (final placement in byCell[cell]) {
        if (placement & mask == placement) {
          total += count(mask ^ placement);
        }
      }
      completions[mask] = total;
      return total;
    }

    count((1 << size.cellCount) - 1);
    return _TilingTable(byCell, completions);
  }
}
