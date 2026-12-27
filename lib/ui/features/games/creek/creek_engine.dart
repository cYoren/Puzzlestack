import 'dart:math';

/// Creek: shade cells black or leave them white, the creek.
///
/// A clue number sits on a grid intersection, a corner where cells meet,
/// and counts the black cells among the cells touching that point: four
/// cells at an interior point, two on an edge, one at a board corner.
/// The white cells must form one connected network. Black cells need not
/// connect to each other, and a 2x2 block of black is allowed. That is
/// true Creek, and it is the opposite of Nurikabe, where the black sea
/// connects and 2x2 black is banned. The tests pin both halves so the
/// rules cannot drift into the twin.
///
/// The generator samples a black shape whose white cells stay connected,
/// clues every intersection, then greedily removes clues while
/// human-technique propagation still solves the board: single-clue
/// counts, clue-pair local enumeration, and white-connectivity forcing.
/// Propagation is sound, so a fully propagated board has exactly one
/// answer. An independent exact solver (single-clue propagation plus
/// branching, white connectivity checked at the leaf, count capped at 2)
/// re-verifies every accepted board anyway: a board ships only when both
/// agree it is unique and finishable without guessing. Rules only, own
/// generator and solvers, no copied code.
enum CreekSize {
  /// Easy tier, and the onboarding size.
  easy(rows: 5, cols: 5),

  /// The feed size. 7x7 fails the 44dp tap floor once the corner badge
  /// padding is included, so there is no larger size.
  standard(rows: 6, cols: 6);

  const CreekSize({required this.rows, required this.cols});

  final int rows;
  final int cols;

  int get cellCount => rows * cols;

  /// Intersections carry the clues, so there is one more row and column
  /// of clue points than of cells.
  int get pointRows => rows + 1;

  int get pointCols => cols + 1;

  int get pointCount => pointRows * pointCols;

  /// Most clues a dealt board may keep. The cap is badge readability:
  /// past it the intersections read as a field of numbers, not a creek.
  int get maxClues => switch (this) {
        CreekSize.easy => 18,
        CreekSize.standard => 25,
      };
}

/// What the player has done to a cell. Three states, three values: unknown
/// is not white, or a dealt board would look decided from the first frame.
const int kCreekUnknown = 0;
const int kCreekBlack = 1;
const int kCreekWhite = 2;

/// The mark one tap on [mark] produces: unknown, black, white, unknown.
int nextCreekMark(int mark) => switch (mark) {
      kCreekUnknown => kCreekBlack,
      kCreekBlack => kCreekWhite,
      _ => kCreekUnknown,
    };

/// Maps a solution cell to the player vocabulary.
int creekMarkOfSolution(bool isBlack) => isBlack ? kCreekBlack : kCreekWhite;

/// A Creek board: the corner clues the player sees, and the one picture
/// that satisfies them. A missing clue is null, never 0: 0 is a real clue
/// that forces every touching cell white.
class CreekPuzzle {
  CreekPuzzle({
    required this.size,
    required this.clues,
    required this.solution,
  })  : assert(clues.length == size.pointCount),
        assert(solution.length == size.cellCount);

  final CreekSize size;

  /// Per intersection point, row-major over (rows + 1) x (cols + 1):
  /// the clue number, or null when the point carries no clue.
  final List<int?> clues;

  /// Per cell: true when black in the unique answer.
  final List<bool> solution;

  int get rows => size.rows;

  int get cols => size.cols;

  int get cellCount => size.cellCount;

  int get pointCount => size.pointCount;

  int get clueCount => clues.where((clue) => clue != null).length;

  int get blackCount => solution.where((isBlack) => isBlack).length;

  double get fill => blackCount / cellCount;

  /// Index of intersection ([pointRow], [pointCol]).
  int pointIndex(int pointRow, int pointCol) =>
      pointRow * size.pointCols + pointCol;

  /// The cells touching intersection [point]: four inside the board, two
  /// on an edge, one at a board corner. This is the whole clue geometry.
  List<int> pointCells(int point) {
    final pointRow = point ~/ size.pointCols;
    final pointCol = point % size.pointCols;
    return [
      for (final (row, col) in [
        (pointRow - 1, pointCol - 1),
        (pointRow - 1, pointCol),
        (pointRow, pointCol - 1),
        (pointRow, pointCol),
      ])
        if (row >= 0 && row < rows && col >= 0 && col < cols)
          row * cols + col,
    ];
  }

  /// Black cells touching [point] in the answer.
  int countAtSolution(int point) =>
      pointCells(point).where((cell) => solution[cell]).length;

  /// Black marks touching [point] in the player's marks.
  int blackMarksAt(List<int> marks, int point) =>
      pointCells(point).where((cell) => marks[cell] == kCreekBlack).length;

  /// True when the player's black count at a clue already matches it.
  /// Feedback on the player's own marks only, so it leaks nothing: any
  /// touching cell still unknown must then be white, by the clue itself.
  bool isClueSatisfied(List<int> marks, int point) {
    final clue = clues[point];
    return clue != null && blackMarksAt(marks, point) == clue;
  }

  /// True when the player's black count at a clue already passes it.
  bool isClueExceeded(List<int> marks, int point) {
    final clue = clues[point];
    return clue != null && blackMarksAt(marks, point) > clue;
  }

  /// True when the white marks form one connected network. No white at
  /// all is not a creek, so it is false, not vacuously true.
  bool whiteConnected(List<int> marks) {
    final whites = [
      for (var cell = 0; cell < cellCount; cell++)
        if (marks[cell] == kCreekWhite) cell,
    ];
    if (whites.isEmpty) return false;
    final seen = <int>{whites.first};
    final queue = [whites.first];
    while (queue.isNotEmpty) {
      final cell = queue.removeLast();
      for (final other in _neighbours(cell)) {
        if (marks[other] == kCreekWhite && seen.add(other)) {
          queue.add(other);
        }
      }
    }
    return seen.length == whites.length;
  }

  /// True when every cell is decided, every corner clue counts its black
  /// cells, and the white cells are one network.
  ///
  /// Black is deliberately not checked for connection and no 2x2 black
  /// block is rejected: both are legal in Creek. Judged by the rule, not
  /// by comparing against the stored answer, so the win test states the
  /// game rather than the generator's memory of it.
  bool isSolvedMarks(List<int> marks) {
    if (marks.length != cellCount) return false;
    if (marks.any((mark) => mark == kCreekUnknown)) return false;
    for (var point = 0; point < pointCount; point++) {
      final clue = clues[point];
      if (clue != null && blackMarksAt(marks, point) != clue) return false;
    }
    return whiteConnected(marks);
  }

  List<int> _neighbours(int cell) {
    final row = cell ~/ cols;
    final col = cell % cols;
    return [
      if (row > 0) cell - cols,
      if (row < rows - 1) cell + cols,
      if (col > 0) cell - 1,
      if (col < cols - 1) cell + 1,
    ];
  }
}

/// The result of running human-technique propagation over a clue set.
class CreekPropagation {
  const CreekPropagation({
    required this.marks,
    required this.consistent,
    required this.rounds,
    required this.pairUses,
    required this.connectivityUses,
  });

  /// Per cell: [kCreekUnknown], [kCreekBlack] or [kCreekWhite] as proved.
  final List<int> marks;

  /// False when the clues contradict themselves.
  final bool consistent;

  final int rounds;

  /// How many times the clue-pair tier had to step in after single
  /// clues stalled.
  final int pairUses;

  /// How many times white-connectivity forcing had to step in.
  final int connectivityUses;

  bool get solved =>
      consistent && marks.every((mark) => mark != kCreekUnknown);

  int get decided => marks.where((mark) => mark != kCreekUnknown).length;
}

class CreekEngine {
  const CreekEngine();

  // --------------------------------------------------------------- generator

  /// One board, or a throw.
  ///
  /// A target picture is accepted only when its black fill is 0.24 to
  /// 0.55, the minimised clues number at most [CreekSize.maxClues] and
  /// still solve by propagation in at least 3 rounds, the standard size
  /// is not finished by single clues alone (that pool is the easy tier,
  /// not the feed deal), and the exact solver counts exactly one answer.
  /// Anything else is thrown away and resampled rather than dealt
  /// unproved.
  CreekPuzzle generate(
    CreekSize size, {
    Random? random,
    int attempts = 200,
  }) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final solution = _sampleTarget(size, rng);
      if (solution == null) continue;
      final clues = <int?>[
        for (var point = 0; point < size.pointCount; point++)
          _countAt(size, solution, point),
      ];
      // Greedy clue removal in random order: a clue goes only while the
      // board stays solvable by propagation alone, back to this picture.
      final order = [
        for (var point = 0; point < size.pointCount; point++) point,
      ]..shuffle(rng);
      for (final point in order) {
        final trial = [...clues];
        trial[point] = null;
        final result = _propagate(size, trial);
        if (result.solved && _matches(result.marks, solution)) {
          clues[point] = null;
        }
      }
      final puzzle =
          CreekPuzzle(size: size, clues: clues, solution: solution);
      if (puzzle.fill < 0.24 || puzzle.fill > 0.55) continue;
      if (puzzle.clueCount > size.maxClues) continue;
      final propagated = _propagate(size, clues);
      if (!propagated.solved || propagated.rounds < 3) continue;
      if (size == CreekSize.standard && isBasicOnly(puzzle)) continue;
      final answers = exactSolutions(puzzle, limit: 2);
      if (answers.length != 1) continue;
      if (!_sameSolution(answers.single, solution)) continue;
      return puzzle;
    }
    throw StateError(
      'could not build a unique ${size.rows}x${size.cols} Creek board in '
      '$attempts attempts',
    );
  }

  /// Flip cells black one by one in random order, keeping the white
  /// cells one connected network after every flip, until the black
  /// target of 30 to 50 percent is reached. Null when too few cells
  /// could flip, so the caller resamples instead of dealing a pale
  /// board. 2x2 black is allowed, so nothing stops a block forming.
  List<bool>? _sampleTarget(CreekSize size, Random rng) {
    final target = (0.30 * size.cellCount).toInt() +
        rng.nextInt((0.20 * size.cellCount).toInt() + 1);
    final solution = List<bool>.filled(size.cellCount, false);
    final order = [for (var cell = 0; cell < size.cellCount; cell++) cell]
      ..shuffle(rng);
    var blacks = 0;
    for (final cell in order) {
      if (blacks >= target) break;
      solution[cell] = true;
      final whites = size.cellCount - blacks - 1;
      if (whites < size.cellCount ~/ 3 ||
          !_whiteConnected(size, solution)) {
        solution[cell] = false;
      } else {
        blacks++;
      }
    }
    if (blacks < (0.24 * size.cellCount).toInt()) return null;
    return solution;
  }

  bool _whiteConnected(CreekSize size, List<bool> solution) {
    final marks = [
      for (final isBlack in solution) creekMarkOfSolution(isBlack),
    ];
    return CreekPuzzle(
      size: size,
      clues: List<int?>.filled(size.pointCount, null),
      solution: solution,
    ).whiteConnected(marks);
  }

  int _countAt(CreekSize size, List<bool> solution, int point) =>
      _pointCells(size, point).where((cell) => solution[cell]).length;

  bool _matches(List<int> marks, List<bool> solution) {
    for (var cell = 0; cell < solution.length; cell++) {
      if (marks[cell] != creekMarkOfSolution(solution[cell])) return false;
    }
    return true;
  }

  bool _sameSolution(List<bool> a, List<bool> b) {
    if (a.length != b.length) return false;
    for (var cell = 0; cell < a.length; cell++) {
      if (a[cell] != b[cell]) return false;
    }
    return true;
  }

  // -------------------------------------------------------------- propagation

  /// Full human-technique propagation over the puzzle's clues, from
  /// scratch: single clues, then clue pairs, then white connectivity.
  CreekPropagation propagate(CreekPuzzle puzzle) =>
      _propagate(puzzle.size, puzzle.clues);

  /// True when single-clue rules alone finish the board.
  bool isBasicOnly(CreekPuzzle puzzle) => _propagate(
        puzzle.size,
        puzzle.clues,
        usePair: false,
        useConnectivity: false,
      ).solved;

  CreekPropagation _propagate(
    CreekSize size,
    List<int?> clues, {
    bool usePair = true,
    bool useConnectivity = true,
    List<int>? seed,
  }) {
    final marks = seed == null
        ? List<int>.filled(size.cellCount, kCreekUnknown)
        : [...seed];
    final points = <({List<int> cells, int clue})>[
      for (var point = 0; point < size.pointCount; point++)
        if (clues[point] != null)
          (cells: _pointCells(size, point), clue: clues[point]!),
    ];
    // Clue pairs sharing at least two cells: side by side intersections
    // share the two cells along their common edge, and crossing their
    // counts is the decision a player actually makes.
    final pairs = <(int, int)>[];
    if (usePair) {
      for (var i = 0; i < points.length; i++) {
        for (var j = i + 1; j < points.length; j++) {
          final shared = points[i]
              .cells
              .where((cell) => points[j].cells.contains(cell))
              .length;
          if (shared >= 2) pairs.add((i, j));
        }
      }
    }
    var rounds = 0;
    var pairUses = 0;
    var connectivityUses = 0;

    CreekPropagation done(bool consistent) => CreekPropagation(
          marks: marks,
          consistent: consistent,
          rounds: rounds,
          pairUses: pairUses,
          connectivityUses: connectivityUses,
        );

    while (true) {
      rounds++;
      var changed = false;
      // Single-clue tier: needed blacks of 0 forces the unknown touching
      // cells white; needed equal to the unknown count forces them black.
      for (final point in points) {
        var blacks = 0;
        final unknown = <int>[];
        for (final cell in point.cells) {
          if (marks[cell] == kCreekBlack) blacks++;
          if (marks[cell] == kCreekUnknown) unknown.add(cell);
        }
        final need = point.clue - blacks;
        if (need < 0 || need > unknown.length) return done(false);
        if (unknown.isEmpty) continue;
        if (need == 0) {
          for (final cell in unknown) {
            marks[cell] = kCreekWhite;
          }
          changed = true;
        } else if (need == unknown.length) {
          for (final cell in unknown) {
            marks[cell] = kCreekBlack;
          }
          changed = true;
        }
      }
      if (changed) continue;

      // Clue-pair tier, only reached when single clues stall: enumerate
      // every assignment of the pair's unknown cells that meets both
      // counts, and decide a cell when all assignments agree on it.
      // At most six unknown cells, so at most 64 assignments. No
      // branching beyond the pair a player is looking at.
      if (usePair) {
        final decidedBlack = <int>{};
        final decidedWhite = <int>{};
        for (final (i, j) in pairs) {
          final a = points[i];
          final b = points[j];
          final union = {...a.cells, ...b.cells}.toList()..sort();
          final unknown = [
            for (final cell in union)
              if (marks[cell] == kCreekUnknown) cell,
          ];
          if (unknown.isEmpty || unknown.length > 6) continue;
          final baseA =
              a.cells.where((cell) => marks[cell] == kCreekBlack).length;
          final baseB =
              b.cells.where((cell) => marks[cell] == kCreekBlack).length;
          final assignments = <Set<int>>[];
          for (var mask = 0; mask < (1 << unknown.length); mask++) {
            final added = <int>{
              for (var k = 0; k < unknown.length; k++)
                if (mask & (1 << k) != 0) unknown[k],
            };
            final countA =
                baseA + added.where((cell) => a.cells.contains(cell)).length;
            final countB =
                baseB + added.where((cell) => b.cells.contains(cell)).length;
            if (countA == a.clue && countB == b.clue) {
              assignments.add(added);
            }
          }
          if (assignments.isEmpty) return done(false);
          for (final cell in unknown) {
            if (assignments.every((added) => added.contains(cell))) {
              decidedBlack.add(cell);
            } else if (assignments.every((added) => !added.contains(cell))) {
              decidedWhite.add(cell);
            }
          }
        }
        if (decidedBlack.intersection(decidedWhite).isNotEmpty) {
          return done(false);
        }
        var applied = false;
        for (final cell in decidedBlack) {
          if (marks[cell] == kCreekUnknown) {
            marks[cell] = kCreekBlack;
            applied = true;
          }
        }
        for (final cell in decidedWhite) {
          if (marks[cell] == kCreekUnknown) {
            marks[cell] = kCreekWhite;
            applied = true;
          }
        }
        if (applied) {
          pairUses++;
          continue;
        }
      }

      // White-connectivity tier: an unknown cell cut off from every
      // known white cell by black can only be black, and an unknown
      // cell whose blacking would strand a known white cell from the
      // rest of the creek can only be white. Black connectivity is
      // never forced, because Creek does not ask for it.
      if (useConnectivity) {
        final whites = <int>{
          for (var cell = 0; cell < size.cellCount; cell++)
            if (marks[cell] == kCreekWhite) cell,
        };
        final unknown = [
          for (var cell = 0; cell < size.cellCount; cell++)
            if (marks[cell] == kCreekUnknown) cell,
        ];
        if (whites.isNotEmpty && unknown.isNotEmpty) {
          Set<int> reachable({int? exclude}) {
            final seen = {...whites};
            final queue = [...whites];
            while (queue.isNotEmpty) {
              final cell = queue.removeLast();
              for (final other in _neighbours(size, cell)) {
                if (other == exclude) continue;
                if (marks[other] != kCreekBlack && seen.add(other)) {
                  queue.add(other);
                }
              }
            }
            return seen;
          }

          final reachAll = reachable();
          final decidedBlack = <int>{
            for (final cell in unknown)
              if (!reachAll.contains(cell)) cell,
          };
          final decidedWhite = <int>{};
          for (final cell in unknown) {
            if (decidedBlack.contains(cell)) continue;
            if (!reachable(exclude: cell).containsAll(whites)) {
              decidedWhite.add(cell);
            }
          }
          if (decidedBlack.intersection(decidedWhite).isNotEmpty) {
            return done(false);
          }
          if (decidedBlack.isNotEmpty || decidedWhite.isNotEmpty) {
            for (final cell in decidedBlack) {
              marks[cell] = kCreekBlack;
            }
            for (final cell in decidedWhite) {
              marks[cell] = kCreekWhite;
            }
            connectivityUses++;
            continue;
          }
        }
      }
      break;
    }
    return done(true);
  }

  List<int> _pointCells(CreekSize size, int point) {
    final pointRow = point ~/ size.pointCols;
    final pointCol = point % size.pointCols;
    return [
      for (final (row, col) in [
        (pointRow - 1, pointCol - 1),
        (pointRow - 1, pointCol),
        (pointRow, pointCol - 1),
        (pointRow, pointCol),
      ])
        if (row >= 0 && row < size.rows && col >= 0 && col < size.cols)
          row * size.cols + col,
    ];
  }

  List<int> _neighbours(CreekSize size, int cell) {
    final row = cell ~/ size.cols;
    final col = cell % size.cols;
    return [
      if (row > 0) cell - size.cols,
      if (row < size.rows - 1) cell + size.cols,
      if (col > 0) cell - 1,
      if (col < size.cols - 1) cell + 1,
    ];
  }

  // ------------------------------------------------------------ exact solver

  /// Every answer the clues allow, counted up to [limit].
  ///
  /// Independent of the pair and connectivity tiers on purpose: single
  /// clues plus branching, with every clue and the white network checked
  /// in full at the leaf, so a bug in the clever tiers cannot also bless
  /// itself here. White is branched first: a black-first search spends
  /// its time in leaves the creek rule rejects.
  List<List<bool>> exactSolutions(CreekPuzzle puzzle, {int limit = 2}) {
    final solutions = <List<bool>>[];

    void search(List<int> seed) {
      if (solutions.length >= limit) return;
      final result = _propagate(
        puzzle.size,
        puzzle.clues,
        usePair: false,
        useConnectivity: false,
        seed: seed,
      );
      if (!result.consistent) return;
      final marks = result.marks;
      var branch = -1;
      for (var cell = 0; cell < puzzle.cellCount; cell++) {
        if (marks[cell] != kCreekUnknown) continue;
        if (branch < 0) branch = cell;
        final touchesDecided = _neighbours(puzzle.size, cell)
            .any((other) => marks[other] != kCreekUnknown);
        if (touchesDecided) {
          branch = cell;
          break;
        }
      }
      if (branch < 0) {
        if (puzzle.isSolvedMarks(marks)) {
          solutions.add([
            for (final mark in marks) mark == kCreekBlack,
          ]);
        }
        return;
      }
      for (final value in const [kCreekWhite, kCreekBlack]) {
        final next = [...marks];
        next[branch] = value;
        search(next);
        if (solutions.length >= limit) return;
      }
    }

    search(List<int>.filled(puzzle.cellCount, kCreekUnknown));
    return solutions;
  }

  /// Answers the clues allow, counted up to [limit].
  int countSolutions(CreekPuzzle puzzle, {int limit = 2}) =>
      exactSolutions(puzzle, limit: limit).length;

  // ------------------------------------------------------------------- rules

  bool isSolved(CreekPuzzle puzzle, List<int> marks) =>
      puzzle.isSolvedMarks(marks);

  /// A cell propagation proves, in the player's vocabulary, that the player
  /// has not already marked that way. The caller applies it: an outline
  /// cannot say black or white, and a second hint must move on.
  ({int cell, int value})? hint(CreekPuzzle puzzle, List<int> marks) {
    final result = propagate(puzzle);
    if (!result.solved) return null;
    for (var cell = 0; cell < puzzle.cellCount; cell++) {
      if (marks[cell] != result.marks[cell]) {
        return (cell: cell, value: result.marks[cell]);
      }
    }
    return null;
  }
}
