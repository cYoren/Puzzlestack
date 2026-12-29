import 'dart:math';

/// Line Panel: draw one path that separates black from white.
///
/// Existing panel rules under a descriptive name, own generated panels,
/// own look. The board is 4x4 cells with a 5x5 lattice of vertices. Draw
/// one path along the lattice from the start vertex, bottom left, to the
/// exit vertex, top right. Broken edges are missing and cannot be used.
/// The path must visit every dot, and the regions it cuts must never mix
/// black and white squares. Squares and dots are the only symbols.
///
/// The generator is solution-first, exactly as stress tested: a random
/// biased simple path, each non-path edge present with probability 0.5
/// and broken otherwise, every cell squared in its region colour, dots
/// on the interior path vertices, then clue minimisation while an exact
/// solver still counts exactly one answer. A panel ships only with both
/// square colours, at least 4 squares and at least 1 dot: that clue
/// floor is what keeps it a panel puzzle instead of a plain maze.
/// Acceptance is about 2 percent, so generation caps its attempts and
/// falls back to embedded panels the mirror proved unique.
class LinePanelPuzzle {
  LinePanelPuzzle({
    required this.presentEdges,
    required this.dots,
    required this.squares,
    required this.solution,
  });

  /// Edge ids the path may use, sorted. Every other lattice edge is
  /// broken. An edge id is minVertex * 25 + maxVertex.
  final List<int> presentEdges;

  /// Vertices the path must visit, sorted. Never the start or exit.
  final List<int> dots;

  /// Cell to square colour: true is black, false is white. Cells are
  /// row * 4 + col. Only clued cells appear.
  final Map<int, bool> squares;

  /// The one answer, edge ids in path order from start to exit.
  final List<int> solution;

  bool isPresent(int edge) => presentEdges.contains(edge);

  bool isBroken(int edge) => !isPresent(edge);

  int get brokenCount => LinePanelEngine.allEdges.length - presentEdges.length;
}

class LinePanelEngine {
  const LinePanelEngine();

  /// Cells per side. The lattice has one more vertex per side.
  static const int cells = 4;
  static const int vertices = cells + 1;

  /// Bottom-left vertex, row 4, col 0.
  static const int start = cells * vertices;

  /// Top-right vertex, row 0, col 4.
  static const int exit = cells;

  /// Clue floor: the minimiser may not strip a panel below this.
  static const int minSquares = 4;
  static const int minDots = 1;

  static int vertex(int row, int col) => row * vertices + col;

  static int edgeId(int a, int b) =>
      a < b ? a * vertices * vertices + b : b * vertices * vertices + a;

  /// Every lattice edge id, sorted: 40 on a 4x4 panel.
  static final List<int> allEdges = () {
    final edges = <int>{};
    for (var v = 0; v < vertices * vertices; v++) {
      for (final next in neighbours(v)) {
        edges.add(edgeId(v, next));
      }
    }
    return edges.toList()..sort();
  }();

  static List<int> neighbours(int v) {
    final row = v ~/ vertices;
    final col = v % vertices;
    return [
      if (row > 0) v - vertices,
      if (col < cells) v + 1,
      if (row < cells) v + vertices,
      if (col > 0) v - 1,
    ];
  }

  // --------------------------------------------------------------- generator

  /// One proved panel. After [attempts] candidates with no acceptance,
  /// deals one of the embedded fallback panels instead of throwing: at
  /// about 2 percent acceptance, 400 attempts fail roughly once in
  /// seven thousand deals, and a Library card must always open.
  LinePanelPuzzle generate({Random? random, int attempts = 400}) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final puzzle = _candidate(rng);
      if (puzzle != null) return puzzle;
    }
    return _fallbacks[rng.nextInt(_fallbacks.length)];
  }

  LinePanelPuzzle? _candidate(Random rng) {
    // Random simple path from start to exit, biased toward the exit so
    // panels stay panel-like instead of Hamiltonian snakes.
    final path = <int>[start];
    final visited = <int>{start};

    bool dfs(int node) {
      if (node == exit) return true;
      final options = [
        for (final next in neighbours(node))
          if (!visited.contains(next)) next,
      ]..shuffle(rng);
      options.sort((a, b) {
        double score(int v) =>
            (v % vertices - cells).abs() +
            (v ~/ vertices) +
            rng.nextDouble() * 3;
        return score(a).compareTo(score(b));
      });
      for (final next in options) {
        visited.add(next);
        path.add(next);
        if (dfs(next)) return true;
        path.removeLast();
        visited.remove(next);
      }
      return false;
    }

    if (!dfs(start)) return null;
    final solution = [
      for (var i = 0; i + 1 < path.length; i++) edgeId(path[i], path[i + 1]),
    ];
    final present = {...solution};
    for (final edge in allEdges) {
      if (!present.contains(edge) && rng.nextBool()) present.add(edge);
    }

    final regionOf = _regions(solution.toSet());
    final regionColour = <int, bool>{};
    final squares = <int, bool>{};
    for (var cell = 0; cell < cells * cells; cell++) {
      final colour = regionColour.putIfAbsent(
        regionOf[cell],
        () => rng.nextBool(),
      );
      squares[cell] = colour;
    }
    final dots = {...path.sublist(1, path.length - 1)};

    if (countSolutions(present, dots, squares) != 1) return null;

    // Clue minimisation under uniqueness: drop each square and dot the
    // answer does not need, in random order.
    final items = <(bool, int)>[
      for (final cell in squares.keys) (true, cell),
      for (final dot in dots) (false, dot),
    ]..shuffle(rng);
    for (final (isSquare, key) in items) {
      if (isSquare) {
        final saved = squares.remove(key)!;
        if (countSolutions(present, dots, squares) != 1) {
          squares[key] = saved;
        }
      } else {
        dots.remove(key);
        if (countSolutions(present, dots, squares) != 1) dots.add(key);
      }
    }

    // Clue floor, checked after minimisation, never waived.
    if (squares.values.toSet().length != 2 ||
        squares.length < minSquares ||
        dots.length < minDots) {
      return null;
    }
    return LinePanelPuzzle(
      presentEdges: present.toList()..sort(),
      dots: dots.toList()..sort(),
      squares: squares,
      solution: solution,
    );
  }

  // ------------------------------------------------------------------- rules

  /// Region id per cell when [pathEdges] cut the board: cells join
  /// across a side the path does not use.
  List<int> _regions(Set<int> pathEdges) {
    final parent = List<int>.generate(cells * cells, (i) => i);

    int find(int x) {
      while (parent[x] != x) {
        parent[x] = parent[parent[x]];
        x = parent[x];
      }
      return x;
    }

    void union(int a, int b) {
      final ra = find(a);
      final rb = find(b);
      if (ra != rb) parent[ra] = rb;
    }

    for (var row = 0; row < cells; row++) {
      for (var col = 0; col < cells; col++) {
        final cell = row * cells + col;
        if (col + 1 < cells &&
            !pathEdges.contains(
              edgeId(vertex(row, col + 1), vertex(row + 1, col + 1)),
            )) {
          union(cell, cell + 1);
        }
        if (row + 1 < cells &&
            !pathEdges.contains(
              edgeId(vertex(row + 1, col), vertex(row + 1, col + 1)),
            )) {
          union(cell, cell + cells);
        }
      }
    }
    return [for (var cell = 0; cell < cells * cells; cell++) find(cell)];
  }

  /// True when no region [pathEdges] cuts mixes black and white squares.
  bool separationOk(Set<int> pathEdges, Map<int, bool> squares) {
    final regionOf = _regions(pathEdges);
    final seen = <int, bool>{};
    for (final entry in squares.entries) {
      final region = regionOf[entry.key];
      final known = seen[region];
      if (known != null && known != entry.value) return false;
      seen[region] = entry.value;
    }
    return true;
  }

  /// True when [drawn] is one simple path from start to exit along
  /// present edges, visiting every dot, separating the squares. Judged
  /// by the rules, not by equality with the stored answer: branches,
  /// loops, loose segments, broken edges and mixed regions all fail.
  bool isSolved(LinePanelPuzzle puzzle, Set<int> drawn) {
    if (drawn.isEmpty) return false;
    final degree = <int, int>{};
    final adjacency = <int, List<int>>{};
    for (final edge in drawn) {
      if (puzzle.isBroken(edge)) return false;
      final a = edge ~/ (vertices * vertices);
      final b = edge % (vertices * vertices);
      degree[a] = (degree[a] ?? 0) + 1;
      degree[b] = (degree[b] ?? 0) + 1;
      adjacency.putIfAbsent(a, () => []).add(b);
      adjacency.putIfAbsent(b, () => []).add(a);
    }
    if (degree[start] != 1 || degree[exit] != 1) return false;
    for (final entry in degree.entries) {
      if (entry.key == start || entry.key == exit) continue;
      if (entry.value != 2) return false;
    }
    final seen = <int>{start};
    final queue = <int>[start];
    var head = 0;
    while (head < queue.length) {
      final node = queue[head++];
      for (final next in adjacency[node] ?? const <int>[]) {
        if (seen.add(next)) queue.add(next);
      }
    }
    if (seen.length != degree.length) return false;
    if (!puzzle.dots.every(seen.contains)) return false;
    return separationOk(drawn, puzzle.squares);
  }

  /// Dots the drawn path already touches, for the HUD.
  int visitedDots(LinePanelPuzzle puzzle, Set<int> drawn) {
    final touched = <int>{};
    for (final edge in drawn) {
      touched.add(edge ~/ (vertices * vertices));
      touched.add(edge % (vertices * vertices));
    }
    return puzzle.dots.where(touched.contains).length;
  }

  // ------------------------------------------------------------------ solver

  /// Exact simple-path count from start to exit, capped at [limit].
  /// Prune: the exit and every unvisited dot must stay reachable
  /// through unvisited vertices. This is the uniqueness proof the
  /// generator gates on.
  int countSolutions(
    Set<int> present,
    Set<int> dots,
    Map<int, bool> squares, {
    int limit = 2,
  }) {
    final adjacency = <int, List<int>>{
      for (var v = 0; v < vertices * vertices; v++) v: [],
    };
    for (final edge in present) {
      final a = edge ~/ (vertices * vertices);
      final b = edge % (vertices * vertices);
      adjacency[a]!.add(b);
      adjacency[b]!.add(a);
    }
    var count = 0;
    final visited = <int>{start};
    final pathEdges = <int>{};

    bool reachableOk(int node) {
      final seen = <int>{node};
      final queue = <int>[node];
      var head = 0;
      while (head < queue.length) {
        final current = queue[head++];
        for (final next in adjacency[current]!) {
          if (!visited.contains(next) && seen.add(next)) queue.add(next);
        }
      }
      if (!seen.contains(exit)) return false;
      return dots.every((dot) => visited.contains(dot) || seen.contains(dot));
    }

    void dfs(int node) {
      if (count >= limit) return;
      if (node == exit) {
        if (dots.every(visited.contains) && separationOk(pathEdges, squares)) {
          count++;
        }
        return;
      }
      if (!reachableOk(node)) return;
      for (final next in adjacency[node]!) {
        if (visited.contains(next)) continue;
        visited.add(next);
        pathEdges.add(edgeId(node, next));
        dfs(next);
        pathEdges.remove(edgeId(node, next));
        visited.remove(next);
        if (count >= limit) return;
      }
    }

    dfs(start);
    return count;
  }

  /// One edge for the hint: the first solution edge not yet drawn, in
  /// path order, so hinting walks the answer from the start. When every
  /// solution edge is drawn but the panel is not solved, the hint names
  /// one drawn edge that is not in the answer, to erase. The record says
  /// which: [add] true draws the edge, false erases it.
  ({int edge, bool add})? hint(LinePanelPuzzle puzzle, Set<int> drawn) {
    for (final edge in puzzle.solution) {
      if (!drawn.contains(edge)) return (edge: edge, add: true);
    }
    for (final edge in drawn) {
      if (!puzzle.solution.contains(edge)) return (edge: edge, add: false);
    }
    return null;
  }

  /// Embedded fallback panels, generated and proved unique by the
  /// Python mirror (mirror/line_panel_mirror.py, results.json). They
  /// exist so a freak run of rejected candidates can never stop the
  /// card opening; ordinary deals never reach them.
  static final List<LinePanelPuzzle> _fallbacks = [
    LinePanelPuzzle(
      presentEdges: const [
        53,
        57,
        79,
        83,
        109,
        131,
        135,
        157,
        187,
        209,
        213,
        261,
        287,
        291,
        313,
        317,
        343,
        369,
        391,
        417,
        421,
        443,
        469,
        473,
        499,
        521,
        547,
        573,
        599,
      ],
      dots: const [7, 17],
      squares: const {3: true, 4: true, 8: true, 10: false, 14: false},
      solution: const [521, 421, 417, 317, 187, 57, 53, 83, 209, 109],
    ),
    LinePanelPuzzle(
      presentEdges: const [
        1,
        31,
        53,
        83,
        109,
        157,
        161,
        183,
        187,
        209,
        239,
        261,
        265,
        287,
        291,
        313,
        317,
        339,
        369,
        395,
        417,
        447,
        469,
        473,
        499,
        521,
        547,
        573,
      ],
      dots: const [14],
      squares: const {4: true, 9: true, 11: false, 12: true},
      solution: const [521, 547, 447, 317, 313, 339, 239, 109],
    ),
    LinePanelPuzzle(
      presentEdges: const [
        1,
        5,
        27,
        53,
        57,
        79,
        109,
        161,
        187,
        213,
        239,
        261,
        287,
        317,
        339,
        343,
        369,
        391,
        395,
        417,
        421,
        443,
        447,
        469,
        473,
        499,
        521,
        547,
        573,
        599,
      ],
      dots: const [9, 19],
      squares: const {7: false, 12: false, 13: true, 14: true, 15: true},
      solution: const [521, 421, 417, 443, 469, 369, 239, 109],
    ),
    LinePanelPuzzle(
      presentEdges: const [
        5,
        31,
        53,
        57,
        109,
        157,
        161,
        183,
        187,
        209,
        213,
        265,
        291,
        313,
        317,
        339,
        369,
        391,
        395,
        417,
        421,
        443,
        469,
        473,
        499,
        521,
        599,
      ],
      dots: const [13],
      squares: const {9: false, 11: true, 12: false, 13: true},
      solution: const [521, 421, 417, 317, 313, 213, 209, 109],
    ),
    LinePanelPuzzle(
      presentEdges: const [
        31,
        53,
        57,
        79,
        109,
        131,
        135,
        157,
        161,
        183,
        187,
        209,
        239,
        287,
        291,
        313,
        317,
        339,
        343,
        391,
        395,
        417,
        421,
        443,
        473,
        499,
        521,
        573,
      ],
      dots: const [2],
      squares: const {5: false, 8: true, 9: false, 12: true},
      solution: const [521, 421, 291, 161, 157, 57, 53, 79],
    ),
    LinePanelPuzzle(
      presentEdges: const [
        1,
        27,
        53,
        79,
        83,
        109,
        131,
        135,
        157,
        161,
        183,
        187,
        209,
        239,
        287,
        291,
        313,
        317,
        339,
        343,
        369,
        395,
        417,
        421,
        443,
        447,
        469,
        473,
        521,
        547,
        573,
      ],
      dots: const [7, 9],
      squares: const {
        2: false,
        5: false,
        9: false,
        10: true,
        13: false,
        14: true,
      },
      solution: const [521, 547, 447, 317, 187, 183, 209, 109],
    ),
    LinePanelPuzzle(
      presentEdges: const [
        27,
        53,
        57,
        79,
        109,
        135,
        157,
        161,
        183,
        187,
        209,
        239,
        261,
        265,
        291,
        313,
        317,
        339,
        343,
        369,
        395,
        417,
        421,
        443,
        447,
        469,
        473,
        521,
        547,
        573,
      ],
      dots: const [3, 12],
      squares: const {0: false, 7: true, 8: false, 10: true, 13: true},
      solution: const [521, 421, 417, 317, 187, 57, 53, 79],
    ),
    LinePanelPuzzle(
      presentEdges: const [
        27,
        31,
        53,
        57,
        79,
        83,
        109,
        131,
        135,
        161,
        209,
        213,
        239,
        261,
        265,
        291,
        313,
        391,
        395,
        417,
        421,
        447,
        469,
        521,
        547,
        573,
      ],
      dots: const [8],
      squares: const {2: true, 4: false, 8: false, 12: true},
      solution: const [395, 391, 291, 161, 31, 27, 53, 83, 209, 109],
    ),
  ];

  /// The embedded fallbacks, exposed so tests can prove every one of
  /// them unique and solvable by the same solver the generator uses.
  static List<LinePanelPuzzle> get fallbacks => _fallbacks;
}
