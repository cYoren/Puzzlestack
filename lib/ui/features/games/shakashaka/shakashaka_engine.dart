import 'dart:math';

/// Shakashaka (Nikoli): place black triangles so every white area is a
/// rectangle.
///
/// Black cells are given, some numbered. Each white cell stays empty or
/// holds one black right triangle filling half the cell, right angle in
/// one corner. Every remaining white area must be a rectangle or square,
/// axis aligned or tilted 45 degrees, so diamonds count. A number counts
/// the triangles in the orthogonally adjacent cells, whatever their
/// orientation: a triangle whose legs do not touch the clue still counts.
/// That is the canon reading, and a test pins it. Unnumbered black cells
/// set no count but still block white areas.
///
/// The rectangle rule is encoded exactly as a local vertex condition:
/// around every grid point, each maximal run of white spans 90 degrees (a
/// rectangle corner, axis or tilted), 180 (a straight side) or 360
/// (interior). Runs of 45, 135, 225, 270 or 315 are pointed or concave
/// corners, which no rectangle has. The win check uses that condition
/// directly, so a tilted diamond wins and a concave white area does not.
///
/// The generator scatters black cells, derives a solution by propagation
/// plus scan-order search preferring empty cells, numbers every black
/// cell, then greedily unnumbers black cells while the no-branching
/// propagator (arc consistency on vertex constraints plus clue counts)
/// still solves the board, keeping at least four numbered clues. A board
/// ships only when propagation finishes it without guessing and an exact
/// solver (propagation plus branching, count capped at 2) re-verifies
/// exactly one answer after minimisation. Rules only, own generator and
/// solvers, no copied code.
enum ShakashakaSize {
  /// The feed deal.
  small(rows: 5, cols: 5, blackCount: 4),

  /// Library.
  medium(rows: 6, cols: 6, blackCount: 6),

  /// Library.
  large(rows: 7, cols: 7, blackCount: 8);

  const ShakashakaSize({
    required this.rows,
    required this.cols,
    required this.blackCount,
  });

  final int rows;
  final int cols;
  final int blackCount;

  int get cellCount => rows * cols;

  int get whiteCount => cellCount - blackCount;
}

/// What a cell holds. Unknown is the player's undecided state, and the
/// solution sentinel on black cells. It is not empty: empty is a decision
/// the player makes and the answer can prove.
const int kShakashakaUnknown = 0;
const int kShakashakaEmpty = 1;
const int kShakashakaTopLeft = 2;
const int kShakashakaTopRight = 3;
const int kShakashakaBottomRight = 4;
const int kShakashakaBottomLeft = 5;

/// Every decided value a white cell can take, picker order.
const List<int> kShakashakaValues = [
  kShakashakaEmpty,
  kShakashakaTopLeft,
  kShakashakaTopRight,
  kShakashakaBottomRight,
  kShakashakaBottomLeft,
];

bool isShakashakaTriangle(int mark) => mark >= kShakashakaTopLeft;

/// The mark one cycle step produces. Triangles come first because dealt
/// boards are triangle dense; the corner picker is the primary input and
/// cycling is only the fallback on the selected cell.
int nextShakashakaMark(int mark) => switch (mark) {
      kShakashakaUnknown => kShakashakaTopLeft,
      kShakashakaTopLeft => kShakashakaTopRight,
      kShakashakaTopRight => kShakashakaBottomRight,
      kShakashakaBottomRight => kShakashakaBottomLeft,
      kShakashakaBottomLeft => kShakashakaEmpty,
      _ => kShakashakaUnknown,
    };

/// The mark in words, for semantics labels and picker buttons.
String shakashakaMarkName(int mark) => switch (mark) {
      kShakashakaEmpty => 'empty',
      kShakashakaTopLeft => 'triangle top left',
      kShakashakaTopRight => 'triangle top right',
      kShakashakaBottomRight => 'triangle bottom right',
      kShakashakaBottomLeft => 'triangle bottom left',
      _ => 'undecided',
    };

/// A Shakashaka board: the black givens the player sees, and the one
/// placement that satisfies them.
class ShakashakaPuzzle {
  ShakashakaPuzzle({
    required this.size,
    required this.black,
    required this.clues,
    required this.solution,
  })  : assert(black.length == size.cellCount),
        assert(clues.length == size.cellCount),
        assert(solution.length == size.cellCount);

  final ShakashakaSize size;

  /// Per cell: true when the cell is a black given.
  final List<bool> black;

  /// Per cell: the clue number on a numbered black cell, else null. A
  /// missing clue is null, never 0: 0 is a real clue that forbids every
  /// neighbouring triangle.
  final List<int?> clues;

  /// Per cell: the decided value in the unique answer, or
  /// [kShakashakaUnknown] on black cells.
  final List<int> solution;

  int get rows => size.rows;

  int get cols => size.cols;

  int get cellCount => size.cellCount;

  int get blackCount => black.where((isBlack) => isBlack).length;

  int get whiteCount => cellCount - blackCount;

  int get numberedCount => clues.where((clue) => clue != null).length;

  int get triangleCount => solution.where(isShakashakaTriangle).length;

  bool isWhite(int cell) => !black[cell];

  /// The orthogonally adjacent cells of [cell], clipped at the edges.
  List<int> neighbours(int cell) {
    final row = cell ~/ cols;
    final col = cell % cols;
    return [
      for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)])
        if (row + dr >= 0 && row + dr < rows && col + dc >= 0 && col + dc < cols)
          (row + dr) * cols + (col + dc),
    ];
  }

  /// Triangles in the cells orthogonally adjacent to [cell] in [marks],
  /// whatever their orientation. This is the clue count.
  int trianglesAround(List<int> marks, int cell) => neighbours(cell)
      .where((other) => !black[other] && isShakashakaTriangle(marks[other]))
      .length;

  /// True when every neighbour of a numbered clue is decided and the
  /// player's triangle count matches it. Feedback on the player's own
  /// marks only, so it leaks nothing. Requiring decided neighbours keeps
  /// the dim honest: a count that matches early can still be exceeded.
  bool isClueSatisfied(List<int> marks, int cell) {
    final clue = clues[cell];
    if (clue == null) return false;
    final around = neighbours(cell).where((other) => !black[other]);
    if (around.any((other) => marks[other] == kShakashakaUnknown)) {
      return false;
    }
    return trianglesAround(marks, cell) == clue;
  }

  /// True when every white cell is decided, every clue count matches, and
  /// every white run around every grid point is a rectangle corner, a
  /// straight side or interior.
  ///
  /// Judged by the rule, not by comparing against the stored answer, so
  /// the win test states the game rather than the generator's memory of
  /// it. A tilted diamond passes; a concave white area does not.
  bool isSolvedMarks(List<int> marks) {
    if (marks.length != cellCount) return false;
    for (var cell = 0; cell < cellCount; cell++) {
      if (!black[cell] && marks[cell] == kShakashakaUnknown) return false;
      final clue = clues[cell];
      if (clue != null && trianglesAround(marks, cell) != clue) return false;
    }
    return ShakashakaEngine.whiteRunsAreRectangular(rows, cols, black, marks);
  }

  /// White areas in [marks], joined through a shared edge the white part
  /// covers on both sides. Touching at a point does not join two areas.
  int whiteRectangleCount(List<int> marks) {
    final seen = <int>{};
    var count = 0;
    for (var cell = 0; cell < cellCount; cell++) {
      if (black[cell] || seen.contains(cell)) continue;
      count++;
      final stack = [cell];
      seen.add(cell);
      while (stack.isNotEmpty) {
        final current = stack.removeLast();
        final row = current ~/ cols;
        final col = current % cols;
        // Direction, opposite direction, row step, col step. N E S W.
        for (final (dir, opposite, dr, dc) in const [
          (0, 2, -1, 0),
          (1, 3, 0, 1),
          (2, 0, 1, 0),
          (3, 1, 0, -1),
        ]) {
          final r = row + dr;
          final c = col + dc;
          if (r < 0 || r >= rows || c < 0 || c >= cols) continue;
          final other = r * cols + c;
          if (black[other] || seen.contains(other)) continue;
          if (ShakashakaEngine._coversEdge(marks[current], dir) &&
              ShakashakaEngine._coversEdge(marks[other], opposite)) {
            seen.add(other);
            stack.add(other);
          }
        }
      }
    }
    return count;
  }
}

/// The result of running no-branching propagation over a clue set.
class ShakashakaPropagation {
  const ShakashakaPropagation({
    required this.marks,
    required this.consistent,
    required this.rounds,
    required this.blackCount,
  });

  /// Per cell: the value propagation proves, or [kShakashakaUnknown] when
  /// it proves nothing yet. Black cells stay unknown.
  final List<int> marks;

  /// False when the clues contradict themselves.
  final bool consistent;

  /// Queue waves in which at least one domain shrank.
  final int rounds;

  /// Black cells are unknown in [marks] by design, so solved means only
  /// they are left undecided.
  bool get solved =>
      consistent &&
      marks.where((mark) => mark == kShakashakaUnknown).length == blackCount;

  int get decided =>
      marks.where((mark) => mark != kShakashakaUnknown).length;

  final int blackCount;
}

class ShakashakaEngine {
  const ShakashakaEngine();

  // --------------------------------------------------------------- generator

  /// One board, or a throw.
  ///
  /// A candidate ships only when its triangles cover at least 22 percent
  /// of the white cells, the minimised clues still solve by propagation
  /// alone in at least two rounds, at least four clues stay numbered, and
  /// the exact solver counts exactly one answer. Anything else is thrown
  /// away and resampled rather than dealt unproved.
  ShakashakaPuzzle generate(
    ShakashakaSize size, {
    Random? random,
    int attempts = 400,
  }) {
    final rng = random ?? Random();
    final allCells = [for (var cell = 0; cell < size.cellCount; cell++) cell];
    for (var attempt = 0; attempt < attempts; attempt++) {
      final shuffled = [...allCells]..shuffle(rng);
      final blackCells = shuffled.take(size.blackCount).toSet();
      final black = [
        for (var cell = 0; cell < size.cellCount; cell++)
          blackCells.contains(cell),
      ];
      final noClues = List<int?>.filled(size.cellCount, null);
      final derived = _exactSolutions(
        size.rows,
        size.cols,
        black,
        noClues,
        limit: 1,
        rng: rng,
        scan: true,
      );
      if (derived.isEmpty) continue;
      final solution = derived.single;
      final triangles = solution.where(isShakashakaTriangle).length;
      if (triangles < 0.22 * size.whiteCount) continue;

      final clues = List<int?>.filled(size.cellCount, null);
      for (final cell in blackCells) {
        clues[cell] = _trianglesAround(size, black, solution, cell);
      }
      if (_exactSolutions(size.rows, size.cols, black, clues, limit: 2)
              .length !=
          1) {
        continue;
      }
      if (!_propagate(size.rows, size.cols, black, clues).solved) continue;

      // Greedy clue removal in random order: a number goes only while
      // propagation alone still finishes the board.
      final order = blackCells.toList()..shuffle(rng);
      for (final cell in order) {
        if (clues.where((clue) => clue != null).length <= 4) break;
        final trial = [...clues];
        trial[cell] = null;
        if (_propagate(size.rows, size.cols, black, trial).solved) {
          clues[cell] = null;
        }
      }
      if (clues.where((clue) => clue != null).length < 3) continue;
      final propagation = _propagate(size.rows, size.cols, black, clues);
      if (!propagation.solved || propagation.rounds < 2) continue;
      final answers =
          _exactSolutions(size.rows, size.cols, black, clues, limit: 2);
      if (answers.length != 1) continue;
      if (!_sameSolution(answers.single, solution)) continue;
      return ShakashakaPuzzle(
        size: size,
        black: black,
        clues: clues,
        solution: solution,
      );
    }
    throw StateError(
      'could not build a unique ${size.rows}x${size.cols} Shakashaka '
      'board in $attempts attempts',
    );
  }

  int _trianglesAround(
    ShakashakaSize size,
    List<bool> black,
    List<int> marks,
    int cell,
  ) {
    final row = cell ~/ size.cols;
    final col = cell % size.cols;
    var count = 0;
    for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
      final r = row + dr;
      final c = col + dc;
      if (r < 0 || r >= size.rows || c < 0 || c >= size.cols) continue;
      final other = r * size.cols + c;
      if (!black[other] && isShakashakaTriangle(marks[other])) count++;
    }
    return count;
  }

  bool _sameSolution(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var cell = 0; cell < a.length; cell++) {
      if (a[cell] != b[cell]) return false;
    }
    return true;
  }

  // -------------------------------------------------------------- propagation

  /// No-branching propagation over the puzzle's clues, from scratch.
  ShakashakaPropagation propagate(ShakashakaPuzzle puzzle) =>
      _propagate(puzzle.rows, puzzle.cols, puzzle.black, puzzle.clues);

  ShakashakaPropagation _propagate(
    int rows,
    int cols,
    List<bool> black,
    List<int?> clues,
  ) {
    final solver = _Solver(rows, cols, black, clues);
    final domains = solver.freshDomains();
    final rounds = solver.propagate(domains);
    final blackCount = black.where((isBlack) => isBlack).length;
    if (rounds == null) {
      return ShakashakaPropagation(
        marks: List<int>.filled(rows * cols, kShakashakaUnknown),
        consistent: false,
        rounds: 0,
        blackCount: blackCount,
      );
    }
    return ShakashakaPropagation(
      marks: solver.marksOf(domains),
      consistent: true,
      rounds: rounds,
      blackCount: blackCount,
    );
  }

  // ------------------------------------------------------------ exact solver

  /// Every answer the clues allow, counted up to [limit].
  List<List<int>> exactSolutions(ShakashakaPuzzle puzzle, {int limit = 2}) =>
      _exactSolutions(
        puzzle.rows,
        puzzle.cols,
        puzzle.black,
        puzzle.clues,
        limit: limit,
      );

  /// Answers the clues allow, counted up to [limit].
  int countSolutions(ShakashakaPuzzle puzzle, {int limit = 2}) =>
      exactSolutions(puzzle, limit: limit).length;

  List<List<int>> _exactSolutions(
    int rows,
    int cols,
    List<bool> black,
    List<int?> clues, {
    required int limit,
    Random? rng,
    bool scan = false,
  }) {
    final solver = _Solver(rows, cols, black, clues);
    final solutions = <List<int>>[];

    void search(Map<int, Set<int>> domains) {
      if (solutions.length >= limit) return;
      if (solver.propagate(domains) == null) return;
      final open = [
        for (final cell in solver.whiteCells)
          if (domains[cell]!.length > 1) cell,
      ];
      if (open.isEmpty) {
        solutions.add(solver.marksOf(domains));
        return;
      }
      final int cell;
      final List<int> values;
      if (scan) {
        // Derive a solution the way the stress generator did: first open
        // cell in reading order, empty preferred, corners shuffled.
        cell = open.first;
        final corners = domains[cell]!
            .where(isShakashakaTriangle)
            .toList()
          ..shuffle(rng);
        values = [
          if (domains[cell]!.contains(kShakashakaEmpty)) kShakashakaEmpty,
          ...corners,
        ];
      } else {
        cell = open.reduce(
          (a, b) => domains[a]!.length <= domains[b]!.length ? a : b,
        );
        values = domains[cell]!.toList()..sort();
      }
      for (final value in values) {
        final next = {
          for (final white in solver.whiteCells)
            white: {...domains[white]!},
        };
        next[cell] = {value};
        search(next);
        if (solutions.length >= limit) return;
      }
    }

    search(solver.freshDomains());
    return solutions;
  }

  // ------------------------------------------------------------------- rules

  bool isSolved(ShakashakaPuzzle puzzle, List<int> marks) =>
      puzzle.isSolvedMarks(marks);

  /// A cell propagation proves, that the player has not already marked
  /// that way. A proved triangle comes first: triangles are the move the
  /// game is about, and an empty hint early teaches little. The caller
  /// applies it, so a second hint moves on.
  ({int cell, int value})? hint(ShakashakaPuzzle puzzle, List<int> marks) {
    final result = propagate(puzzle);
    if (!result.solved) return null;
    for (final wantTriangle in const [true, false]) {
      for (var cell = 0; cell < puzzle.cellCount; cell++) {
        if (puzzle.black[cell]) continue;
        final proved = result.marks[cell];
        if (marks[cell] == proved) continue;
        if (isShakashakaTriangle(proved) == wantTriangle) {
          return (cell: cell, value: proved);
        }
      }
    }
    return null;
  }

  // ------------------------------------------------------------ vertex rule

  /// Corners of a unit cell as (row, col) offsets: TL, TR, BR, BL.
  static const List<(int, int)> _corners = [(0, 0), (0, 1), (1, 1), (1, 0)];

  /// White part of a unit cell as (x, y) points, y down.
  static List<(int, int)> _whitePolygon(int mark) {
    if (mark == kShakashakaEmpty) {
      return const [(0, 0), (1, 0), (1, 1), (0, 1)];
    }
    final blackCorner = _corners[mark - kShakashakaTopLeft];
    return [
      for (final corner in _corners)
        if (corner != blackCorner) (corner.$2, corner.$1),
    ];
  }

  static final Map<String, (double, double)?> _intervalCache = {};

  /// Angular interval in degrees, clockwise from east with y down, of the
  /// white part of the cell at ([row], [col]) around grid vertex
  /// ([vertexRow], [vertexCol]), or null when white does not reach it.
  static (double, double)? _whiteIntervalAtVertex(
    int mark,
    int row,
    int col,
    int vertexRow,
    int vertexCol,
  ) {
    final key = '$mark,${vertexRow - row},${vertexCol - col}';
    if (_intervalCache.containsKey(key)) return _intervalCache[key];
    final lx = vertexCol - col;
    final ly = vertexRow - row;
    final polygon = _whitePolygon(mark);
    (double, double)? result;
    if (polygon.contains((lx, ly))) {
      final angles = <double>[
        for (final (x, y) in polygon)
          if (x != lx || y != ly)
            (atan2(y - ly, x - lx) * 180 / pi) % 360,
      ]..sort();
      var bestSpan = double.infinity;
      var bestStart = 0.0;
      for (var i = 0; i < angles.length; i++) {
        final start = angles[i];
        final span = (angles[(i + angles.length - 1) % angles.length] -
                start) %
            360;
        if (span < bestSpan) {
          bestSpan = span;
          bestStart = start;
        }
      }
      result = (bestStart, bestStart + bestSpan);
    }
    _intervalCache[key] = result;
    return result;
  }

  /// True when every maximal white run in [intervals] spans 90, 180 or
  /// 360 degrees.
  static bool _vertexOk(List<(double, double)?> intervals) {
    final present = [
      for (final interval in intervals)
        if (interval != null) interval,
    ];
    if (present.isEmpty) return true;
    final norm = [
      for (final (a, b) in present) (a % 360, a % 360 + (b - a)),
    ]..sort((x, y) => x.$1.compareTo(y.$1));
    final merged = <(double, double)>[];
    for (final (a, b) in norm) {
      if (merged.isNotEmpty && a <= merged.last.$2 + 1e-9) {
        merged[merged.length - 1] =
            (merged.last.$1, max(merged.last.$2, b));
      } else {
        merged.add((a, b));
      }
    }
    if (merged.length > 1 &&
        merged.first.$1 <= 1e-9 &&
        merged.last.$2 >= 360 - 1e-9) {
      final first = merged.removeAt(0);
      merged[merged.length - 1] = (merged.last.$1, first.$2 + 360);
    }
    for (final (a, b) in merged) {
      final run = (b - a).round();
      if (run != 90 && run != 180 && run != 360) return false;
    }
    return true;
  }

  /// True when the white runs around every grid point are rectangle
  /// corners, straight sides or interior. Public so tests can pin the
  /// diamond, concave and pointed cases on hand boards of any size.
  static bool whiteRunsAreRectangular(
    int rows,
    int cols,
    List<bool> black,
    List<int> marks,
  ) {
    for (var vr = 0; vr <= rows; vr++) {
      for (var vc = 0; vc <= cols; vc++) {
        final intervals = <(double, double)?>[];
        for (final (dr, dc) in const [(-1, -1), (-1, 0), (0, 0), (0, -1)]) {
          final r = vr + dr;
          final c = vc + dc;
          if (r < 0 || r >= rows || c < 0 || c >= cols) continue;
          final cell = r * cols + c;
          if (!black[cell]) {
            intervals.add(_whiteIntervalAtVertex(marks[cell], r, c, vr, vc));
          }
        }
        if (!_vertexOk(intervals)) return false;
      }
    }
    return true;
  }

  /// True when the white part of a cell with [mark] covers both endpoints
  /// of edge [direction] (0 north, 1 east, 2 south, 3 west).
  static bool _coversEdge(int mark, int direction) {
    final polygon = _whitePolygon(mark).toSet();
    final edges = const [
      {(0, 0), (1, 0)},
      {(1, 0), (1, 1)},
      {(0, 1), (1, 1)},
      {(0, 0), (0, 1)},
    ];
    return edges[direction].every(polygon.contains);
  }
}

/// Arc consistency on vertex constraints plus clue counts. No branching.
class _Solver {
  _Solver(this.rows, this.cols, this.black, this.clues) {
    whiteCells = [
      for (var cell = 0; cell < rows * cols; cell++)
        if (!black[cell]) cell,
    ];
    for (var vr = 0; vr <= rows; vr++) {
      for (var vc = 0; vc <= cols; vc++) {
        final cells = <int>[];
        for (final (dr, dc) in const [(-1, -1), (-1, 0), (0, 0), (0, -1)]) {
          final r = vr + dr;
          final c = vc + dc;
          if (r >= 0 && r < rows && c >= 0 && c < cols && !black[r * cols + c]) {
            cells.add(r * cols + c);
          }
        }
        if (cells.isEmpty) continue;
        final pattern = [
          for (final cell in cells) '${cell ~/ cols - vr},${cell % cols - vc}',
        ].join(';');
        final allowed = _allowedCache.putIfAbsent(pattern, () {
          final combos = <List<int>>[];
          void build(int index, List<int> current) {
            if (index == cells.length) {
              final intervals = [
                for (var i = 0; i < cells.length; i++)
                  ShakashakaEngine._whiteIntervalAtVertex(
                    current[i],
                    cells[i] ~/ cols,
                    cells[i] % cols,
                    vr,
                    vc,
                  ),
              ];
              if (ShakashakaEngine._vertexOk(intervals)) {
                combos.add([...current]);
              }
              return;
            }
            for (final value in kShakashakaValues) {
              current.add(value);
              build(index + 1, current);
              current.removeLast();
            }
          }

          build(0, []);
          return combos;
        });
        vertexCons.add((cells: cells, allowed: allowed));
      }
    }
    for (var i = 0; i < vertexCons.length; i++) {
      for (final cell in vertexCons[i].cells) {
        consByCell.putIfAbsent(cell, () => []).add(i);
      }
    }
    for (var cell = 0; cell < rows * cols; cell++) {
      final clue = clues[cell];
      if (clue == null) continue;
      final row = cell ~/ cols;
      final col = cell % cols;
      clueCons.add((
        clue: clue,
        neighbours: [
          for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)])
            if (row + dr >= 0 &&
                row + dr < rows &&
                col + dc >= 0 &&
                col + dc < cols &&
                !black[(row + dr) * cols + (col + dc)])
              (row + dr) * cols + (col + dc),
        ],
      ));
    }
  }

  final int rows;
  final int cols;
  final List<bool> black;
  final List<int?> clues;

  late final List<int> whiteCells;
  final List<({List<int> cells, List<List<int>> allowed})> vertexCons = [];
  final Map<int, List<int>> consByCell = {};
  final List<({int clue, List<int> neighbours})> clueCons = [];

  static final Map<String, List<List<int>>> _allowedCache = {};

  Map<int, Set<int>> freshDomains() => {
        for (final cell in whiteCells) cell: {...kShakashakaValues},
      };

  List<int> marksOf(Map<int, Set<int>> domains) {
    final marks = List<int>.filled(rows * cols, kShakashakaUnknown);
    for (final cell in whiteCells) {
      if (domains[cell]!.length == 1) marks[cell] = domains[cell]!.single;
    }
    return marks;
  }

  /// Shrinks [domains] in place. Returns the rounds used, or null when
  /// the clues contradict themselves.
  int? propagate(Map<int, Set<int>> domains) {
    final queue = [for (var i = 0; i < vertexCons.length; i++) i];
    final inQueue = List<bool>.filled(vertexCons.length, true);
    var head = 0;
    var rounds = 0;
    while (head < queue.length) {
      final waveEnd = queue.length;
      final changed = <int>{};
      while (head < waveEnd) {
        final index = queue[head++];
        inQueue[index] = false;
        final (cells: cells, allowed: allowed) = vertexCons[index];
        final supports = [for (final _ in cells) <int>{}];
        for (final combo in allowed) {
          var fits = true;
          for (var i = 0; i < cells.length; i++) {
            if (!domains[cells[i]]!.contains(combo[i])) {
              fits = false;
              break;
            }
          }
          if (!fits) continue;
          for (var i = 0; i < cells.length; i++) {
            supports[i].add(combo[i]);
          }
        }
        for (var i = 0; i < cells.length; i++) {
          final cell = cells[i];
          final kept = domains[cell]!.intersection(supports[i]);
          if (kept.isEmpty) return null;
          if (kept.length != domains[cell]!.length) {
            domains[cell] = kept;
            changed.add(cell);
          }
        }
      }
      for (final (clue: clue, neighbours: neighbours) in clueCons) {
        var must = 0;
        var can = 0;
        for (final cell in neighbours) {
          if (!domains[cell]!.contains(kShakashakaEmpty)) must++;
          if (domains[cell]!.any(isShakashakaTriangle)) can++;
        }
        if (clue < must || clue > can) return null;
        for (final cell in neighbours) {
          final domain = domains[cell]!;
          final othersMust =
              must - (domain.contains(kShakashakaEmpty) ? 0 : 1);
          final othersCan =
              can - (domain.any(isShakashakaTriangle) ? 1 : 0);
          final kept = {
            for (final value in domain)
              if (othersMust + (isShakashakaTriangle(value) ? 1 : 0) <= clue &&
                  clue <=
                      othersCan + (isShakashakaTriangle(value) ? 1 : 0))
                value,
          };
          if (kept.isEmpty) return null;
          if (kept.length != domain.length) {
            domains[cell] = kept;
            changed.add(cell);
          }
        }
      }
      if (changed.isNotEmpty) {
        rounds++;
        for (final cell in changed) {
          for (final index in consByCell[cell] ?? const <int>[]) {
            if (!inQueue[index]) {
              queue.add(index);
              inQueue[index] = true;
            }
          }
        }
      }
      if (rounds > 80) break;
    }
    return rounds;
  }
}
