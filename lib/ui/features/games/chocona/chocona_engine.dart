import 'dart:math';

/// Chocona: shade cells so every shaded group is a rectangle.
///
/// Canon rules (Nikoli): every orthogonally connected shaded group is a
/// solid rectangle, so distinct rectangles never touch orthogonally,
/// diagonal touch is allowed, and a rectangle may cross region borders.
/// A number in a region counts the shaded cells inside that region. It
/// does not count rectangles and it is not an area: that misreading is
/// the Shikaku habit, and a test pins the rule. An unnumbered region may
/// hold any number of shaded cells. White cells have no shape rule.
///
/// The generator places non-touching rectangles, grows 6 balanced
/// regions with a strong same-colour bias so boundaries run along
/// rectangle edges, then repairs non-uniqueness by moving boundary cells
/// between regions instead of splitting regions. Splitting was the old
/// method and it fragmented regions to a median size of 3. A board ships
/// only when the exact solver proves it unique and human propagation
/// finishes it with no branching. Rules only, own generator and solvers,
/// no copied code. The Python mirror and its measured numbers live with
/// the wave files: 12.59 percent unique per attempt at 5x5, median
/// region size 4, 200 distinct boards.
enum ChoconaSize {
  small(rows: 5, cols: 5);

  const ChoconaSize({required this.rows, required this.cols});

  final int rows;
  final int cols;

  int get cellCount => rows * cols;
}

/// What the player has done to a cell. Three states, three values:
/// unknown is not white, or a dealt board would look decided at once.
const int kChoconaUnknown = 0;
const int kChoconaBlack = 1;
const int kChoconaWhite = 2;

/// The mark one tap on [mark] produces: unknown, shaded, white, unknown.
/// The first tap shades, which is the toggle the game is played with;
/// the white state lets a player record a proved-empty cell.
int nextChoconaMark(int mark) => switch (mark) {
  kChoconaUnknown => kChoconaBlack,
  kChoconaBlack => kChoconaWhite,
  _ => kChoconaUnknown,
};

/// Maps a solution cell to the player vocabulary.
int choconaMarkOfSolution(bool isBlack) =>
    isBlack ? kChoconaBlack : kChoconaWhite;

/// A Chocona board: the regions and their numbers, and the one shading
/// that satisfies them. A missing number is null, never 0: 0 is a real
/// clue that forces its whole region white.
class ChoconaPuzzle {
  ChoconaPuzzle({
    required this.size,
    required this.regions,
    required this.clues,
    required this.solution,
  }) : assert(clues.length == regions.length),
       assert(solution.length == size.cellCount),
       regionOf = _regionOf(size, regions),
       clueCells = [
         for (final region in regions) region.reduce((a, b) => a < b ? a : b),
       ];

  final ChoconaSize size;

  /// The regions, each a list of cell indices, connected, sized 3 to 6.
  final List<List<int>> regions;

  /// Per region: the number of shaded cells inside it, or null.
  final List<int?> clues;

  /// Per cell: true when shaded in the unique answer.
  final List<bool> solution;

  /// Per cell: the index of its region.
  final List<int> regionOf;

  /// Per region: the cell that carries the printed number, the
  /// topmost-leftmost cell of the region. That cell may end up shaded.
  final List<int> clueCells;

  int get rows => size.rows;

  int get cols => size.cols;

  int get cellCount => size.cellCount;

  int get clueCount => clues.where((clue) => clue != null).length;

  int get blackCount => solution.where((isBlack) => isBlack).length;

  double get fill => blackCount / cellCount;

  List<int> get regionSizes => [for (final region in regions) region.length];

  static List<int> _regionOf(ChoconaSize size, List<List<int>> regions) {
    final owner = List<int>.filled(size.cellCount, -1);
    for (var i = 0; i < regions.length; i++) {
      for (final cell in regions[i]) {
        owner[cell] = i;
      }
    }
    return owner;
  }

  /// The printed number on [cell], or null when the cell carries none.
  int? clueAt(int cell) {
    final region = regionOf[cell];
    return clueCells[region] == cell ? clues[region] : null;
  }

  /// Shaded cells of [region] in the answer. This is what the number
  /// counts: cells, not rectangles, not area.
  int shadedInSolution(int region) =>
      regions[region].where((cell) => solution[cell]).length;

  /// Shaded marks of [region] in the player's marks.
  int blackMarksIn(List<int> marks, int region) =>
      regions[region].where((cell) => marks[cell] == kChoconaBlack).length;

  /// True when the player's shaded count in [region] already matches its
  /// number. Feedback on the player's own marks only, so it leaks nothing.
  bool isRegionSatisfied(List<int> marks, int region) {
    final clue = clues[region];
    return clue != null && blackMarksIn(marks, region) == clue;
  }

  /// True when every cell is decided, every numbered region holds exactly
  /// its count of shaded cells, and every shaded group is a rectangle.
  ///
  /// Judged by the rule, not by comparing against the stored answer, so
  /// the win test states the game rather than the generator's memory.
  bool isSolvedMarks(List<int> marks) {
    if (marks.length != cellCount) return false;
    if (marks.any((mark) => mark == kChoconaUnknown)) return false;
    for (var region = 0; region < regions.length; region++) {
      final clue = clues[region];
      if (clue != null && blackMarksIn(marks, region) != clue) return false;
    }
    return shadedGroupsAreRectangles(size, [
      for (var cell = 0; cell < cellCount; cell++)
        if (marks[cell] == kChoconaBlack) cell,
    ]);
  }
}

/// Orthogonal neighbours of [cell] on a board of [size].
List<int> choconaNeighbours(ChoconaSize size, int cell) {
  final row = cell ~/ size.cols;
  final col = cell % size.cols;
  return [
    for (final (dr, dc) in const [(1, 0), (-1, 0), (0, 1), (0, -1)])
      if (row + dr >= 0 &&
          row + dr < size.rows &&
          col + dc >= 0 &&
          col + dc < size.cols)
        (row + dr) * size.cols + (col + dc),
  ];
}

/// Orthogonally connected groups within [cells].
List<Set<int>> choconaComponents(ChoconaSize size, Iterable<int> cells) {
  final remaining = {...cells};
  final out = <Set<int>>[];
  while (remaining.isNotEmpty) {
    final seed = remaining.first;
    remaining.remove(seed);
    final comp = {seed};
    final queue = [seed];
    while (queue.isNotEmpty) {
      final x = queue.removeLast();
      for (final y in choconaNeighbours(size, x)) {
        if (remaining.remove(y)) {
          comp.add(y);
          queue.add(y);
        }
      }
    }
    out.add(comp);
  }
  return out;
}

/// True when every orthogonally connected group in [shaded] fills its
/// bounding box exactly, which is what makes it a solid rectangle.
bool shadedGroupsAreRectangles(ChoconaSize size, List<int> shaded) {
  for (final comp in choconaComponents(size, shaded)) {
    var minRow = size.rows, maxRow = -1, minCol = size.cols, maxCol = -1;
    for (final cell in comp) {
      minRow = min(minRow, cell ~/ size.cols);
      maxRow = max(maxRow, cell ~/ size.cols);
      minCol = min(minCol, cell % size.cols);
      maxCol = max(maxCol, cell % size.cols);
    }
    if (comp.length != (maxRow - minRow + 1) * (maxCol - minCol + 1)) {
      return false;
    }
  }
  return true;
}

/// The result of running human-technique propagation over a clue set.
class ChoconaPropagation {
  const ChoconaPropagation({
    required this.marks,
    required this.consistent,
    required this.rounds,
    required this.placementUses,
  });

  /// Per cell: [kChoconaUnknown], [kChoconaBlack] or [kChoconaWhite].
  final List<int> marks;

  /// False when the clues contradict themselves.
  final bool consistent;

  final int rounds;

  /// How many times region placement enumeration had to step in after
  /// the basic rules stalled.
  final int placementUses;

  bool get solved =>
      consistent && marks.every((mark) => mark != kChoconaUnknown);

  int get decided => marks.where((mark) => mark != kChoconaUnknown).length;
}

class ChoconaEngine {
  const ChoconaEngine();

  static const int _regionCount = 6;
  static const int _minRegion = 3;
  static const int _maxRegion = 6;
  static const int _maxRepairs = 14;
  static const int _growBias = 8;
  static const List<(int, int)> _shapes = [
    (2, 2),
    (2, 2),
    (2, 3),
    (3, 2),
    (1, 2),
    (2, 1),
    (1, 3),
    (3, 1),
    (1, 1),
    (2, 2),
    (1, 4),
    (4, 1),
  ];

  // --------------------------------------------------------------- generator

  /// One board, or a throw.
  ///
  /// An attempt places rectangles, grows regions, and repairs by boundary
  /// moves. It is dealt only when every region is sized 3 to 6, the exact
  /// solver counts exactly one answer, and propagation finishes it
  /// without guessing. The mirror measured about 11.5 percent of attempts
  /// accepted, so 80 attempts failing is a one-in-a-thousand event; the
  /// throw is a guard, not an expected path.
  ChoconaPuzzle generate(
    ChoconaSize size, {
    Random? random,
    int attempts = 80,
  }) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final placed = _placeRectangles(size, rng);
      if (placed == null) continue;
      final solution = placed;
      var regions = _growRegions(size, rng, solution);
      if (regions.any(
        (region) => region.length < _minRegion || region.length > _maxRegion,
      )) {
        continue;
      }
      final repaired = _repairByBoundaryMoves(size, rng, solution, regions);
      if (repaired == null) continue;
      regions = repaired.$1;
      var clues = repaired.$2;
      if (!_propagate(size, regions, clues).solved) continue;
      clues = _tryUnclue(size, rng, regions, clues);
      final puzzle = ChoconaPuzzle(
        size: size,
        regions: regions,
        clues: clues,
        solution: solution,
      );
      final answers = exactSolutions(puzzle, limit: 2);
      if (answers.length != 1) continue;
      if (!_sameSolution(answers.single, solution)) continue;
      if (!propagate(puzzle).solved) continue;
      return puzzle;
    }
    throw StateError(
      'could not build a unique ${size.rows}x${size.cols} Chocona board '
      'in $attempts attempts',
    );
  }

  /// Rectangles with no orthogonal touch between distinct ones, covering
  /// about 0.42 of the board, at least three of them.
  List<bool>? _placeRectangles(ChoconaSize size, Random rng) {
    final grid = List<bool>.filled(size.cellCount, false);
    var placed = 0;
    for (var i = 0; i < 400; i++) {
      final (h, w) = _shapes[rng.nextInt(_shapes.length)];
      final r = rng.nextInt(size.rows - h + 1);
      final c = rng.nextInt(size.cols - w + 1);
      final cells = [
        for (var dr = 0; dr < h; dr++)
          for (var dc = 0; dc < w; dc++) (r + dr) * size.cols + (c + dc),
      ];
      final cellSet = {...cells};
      var ok = true;
      for (final cell in cells) {
        if (grid[cell]) ok = false;
        for (final y in choconaNeighbours(size, cell)) {
          if (grid[y] && !cellSet.contains(y)) ok = false;
        }
      }
      if (!ok) continue;
      for (final cell in cells) {
        grid[cell] = true;
      }
      placed++;
      final shaded = grid.where((x) => x).length;
      if (shaded >= 0.42 * size.cellCount && placed >= 3) break;
    }
    final frac = grid.where((x) => x).length / size.cellCount;
    if (placed < 3 || frac < 0.24 || frac > 0.56) return null;
    return grid;
  }

  /// Balanced connected regions grown around rectangle boundaries.
  ///
  /// Seeds are spread out. The smallest region grows first, which keeps
  /// sizes at 4 to 5, and growth strongly prefers cells of the seed
  /// colour, which puts boundaries on rectangle edges.
  List<List<int>> _growRegions(
    ChoconaSize size,
    Random rng,
    List<bool> solution,
  ) {
    final seeds = [rng.nextInt(size.cellCount)];
    while (seeds.length < _regionCount) {
      final candidates = [for (var i = 0; i < size.cellCount; i++) i]
        ..shuffle(rng);
      var best = candidates.first;
      var bestDist = -1;
      for (final cand in candidates.take(12)) {
        var dist = 1 << 30;
        for (final seed in seeds) {
          final d =
              (cand ~/ size.cols - seed ~/ size.cols).abs() +
              (cand % size.cols - seed % size.cols).abs();
          dist = min(dist, d);
        }
        if (dist > bestDist) {
          bestDist = dist;
          best = cand;
        }
      }
      seeds.add(best);
    }
    final owner = List<int>.filled(size.cellCount, -1);
    for (var i = 0; i < seeds.length; i++) {
      owner[seeds[i]] = i;
    }
    final sizes = List<int>.filled(_regionCount, 1);
    while (owner.contains(-1)) {
      final order = [for (var i = 0; i < _regionCount; i++) i]
        ..sort((a, b) => sizes[a].compareTo(sizes[b]));
      var grew = false;
      for (final j in order) {
        if (sizes[j] >= _maxRegion) continue;
        final frontier = <int>[];
        for (var cell = 0; cell < size.cellCount; cell++) {
          if (owner[cell] != j) continue;
          for (final y in choconaNeighbours(size, cell)) {
            if (owner[y] == -1 && !frontier.contains(y)) frontier.add(y);
          }
        }
        if (frontier.isEmpty) continue;
        final weights = [
          for (final y in frontier)
            (solution[y] == solution[seeds[j]] ? _growBias : 1) *
                (1 +
                    0.5 *
                        choconaNeighbours(
                          size,
                          y,
                        ).where((x) => owner[x] == j).length),
        ];
        final total = weights.fold<double>(0, (a, b) => a + b);
        var pick = rng.nextDouble() * total;
        var chosen = frontier.last;
        for (var i = 0; i < frontier.length; i++) {
          pick -= weights[i];
          if (pick <= 0) {
            chosen = frontier[i];
            break;
          }
        }
        owner[chosen] = j;
        sizes[j]++;
        grew = true;
        break;
      }
      if (!grew) {
        for (var cell = 0; cell < size.cellCount; cell++) {
          if (owner[cell] != -1) continue;
          for (final y in choconaNeighbours(size, cell)) {
            if (owner[y] != -1) {
              owner[cell] = owner[y];
              sizes[owner[y]]++;
              break;
            }
          }
        }
      }
    }
    return [
      for (var j = 0; j < _regionCount; j++)
        [
          for (var cell = 0; cell < size.cellCount; cell++)
            if (owner[cell] == j) cell,
        ],
    ]..removeWhere((region) => region.isEmpty);
  }

  List<int?> _cluesOf(List<bool> solution, List<List<int>> regions) => [
    for (final region in regions) region.where((cell) => solution[cell]).length,
  ];

  /// Regions whose clue gives every cell away: 0, or the whole region.
  int _extremeCount(List<bool> solution, List<List<int>> regions) {
    var count = 0;
    for (final region in regions) {
      final shaded = region.where((cell) => solution[cell]).length;
      if (shaded == 0 || shaded == region.length) count++;
    }
    return count;
  }

  /// Move boundary cells until unique. Never splits a region, so the
  /// median region size cannot fragment. Returns the regions and clues,
  /// or null after [_maxRepairs] moves.
  (List<List<int>>, List<int?>)? _repairByBoundaryMoves(
    ChoconaSize size,
    Random rng,
    List<bool> solution,
    List<List<int>> startRegions,
  ) {
    var regions = [
      for (final region in startRegions) [...region],
    ];
    final trueState = [
      for (final isBlack in solution) choconaMarkOfSolution(isBlack),
    ];
    for (var rep = 0; rep <= _maxRepairs; rep++) {
      final clues = _cluesOf(solution, regions);
      final sols = _exactMarks(size, regions, clues, limit: 2);
      if (sols.length == 1) return (regions, clues);
      if (sols.isEmpty) return null;
      List<int>? alt;
      for (final sol in sols) {
        var same = true;
        for (var i = 0; i < size.cellCount; i++) {
          if (sol[i] != trueState[i]) same = false;
        }
        if (!same) alt = sol;
      }
      if (alt == null) return null;
      final owner = List<int>.filled(size.cellCount, -1);
      for (var i = 0; i < regions.length; i++) {
        for (final cell in regions[i]) {
          owner[cell] = i;
        }
      }
      final baseExtreme = _extremeCount(solution, regions);
      final moveCells = <int>{};
      for (var cell = 0; cell < size.cellCount; cell++) {
        if (alt[cell] == trueState[cell]) continue;
        moveCells.add(cell);
        for (final y in choconaNeighbours(size, cell)) {
          if (owner[y] != owner[cell]) moveCells.add(y);
        }
      }
      final candidates = <(bool, int, double, List<List<int>>)>[];
      final seen = <(int, int)>{};
      for (final d in moveCells) {
        final a = owner[d];
        if (regions[a].length <= _minRegion) continue;
        final donorRest = [
          for (final cell in regions[a])
            if (cell != d) cell,
        ];
        if (choconaComponents(size, donorRest).length != 1) continue;
        for (final y in choconaNeighbours(size, d)) {
          final b = owner[y];
          if (b == a || regions[b].length >= _maxRegion) continue;
          if (!seen.add((d, b))) continue;
          final newRegions = [
            for (final region in regions) [...region],
          ];
          newRegions[a].remove(d);
          newRegions[b].add(d);
          final newClues = _cluesOf(solution, newRegions);
          var killsAlt = false;
          for (var i = 0; i < newRegions.length; i++) {
            final altCount = newRegions[i]
                .where((cell) => alt![cell] == kChoconaBlack)
                .length;
            if (altCount != newClues[i]) killsAlt = true;
          }
          final out = _propagate(size, newRegions, newClues);
          final decided = out.consistent ? out.decided : -1;
          final extremeDelta =
              _extremeCount(solution, newRegions) - baseExtreme;
          candidates.add((
            killsAlt,
            decided - 4 * extremeDelta,
            rng.nextDouble(),
            newRegions,
          ));
        }
      }
      if (candidates.isEmpty) return null;
      candidates.sort((x, y) {
        if (x.$1 != y.$1) return x.$1 ? -1 : 1;
        if (x.$2 != y.$2) return y.$2.compareTo(x.$2);
        return y.$3.compareTo(x.$3);
      });
      regions = candidates[rng.nextInt(min(2, candidates.length))].$4;
    }
    return null;
  }

  /// Remove each clue once if uniqueness and propagation both survive.
  /// At 5x5 the mirror never found a removable clue, so dealt boards
  /// are all-numbered; the attempt stays for canon completeness.
  List<int?> _tryUnclue(
    ChoconaSize size,
    Random rng,
    List<List<int>> regions,
    List<int?> startClues,
  ) {
    final clues = [...startClues];
    final order = [for (var i = 0; i < regions.length; i++) i]..shuffle(rng);
    for (final idx in order) {
      if (clues[idx] == null) continue;
      final trial = [...clues];
      trial[idx] = null;
      if (_exactMarks(size, regions, trial, limit: 2).length != 1) continue;
      if (_propagate(size, regions, trial).solved) {
        clues[idx] = null;
      }
    }
    return clues;
  }

  bool _sameSolution(List<bool> a, List<bool> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // -------------------------------------------------------------- propagation

  /// Human-technique propagation over the puzzle's clues, from scratch.
  ChoconaPropagation propagate(ChoconaPuzzle puzzle) =>
      _propagate(puzzle.size, puzzle.regions, puzzle.clues);

  /// Region counts, the 2x2 corner rules, bounding-box fill, and, only
  /// when those stall, region placement enumeration. No branching.
  ChoconaPropagation _propagate(
    ChoconaSize size,
    List<List<int>> regions,
    List<int?> clues, {
    List<int>? seed,
  }) {
    final marks = seed == null
        ? List<int>.filled(size.cellCount, kChoconaUnknown)
        : [...seed];
    var rounds = 0;
    var placementUses = 0;

    ChoconaPropagation done(bool consistent) => ChoconaPropagation(
      marks: marks,
      consistent: consistent,
      rounds: rounds,
      placementUses: placementUses,
    );

    bool setCell(int cell, int value) {
      if (marks[cell] == kChoconaUnknown) {
        marks[cell] = value;
        return true;
      }
      return marks[cell] == value;
    }

    while (true) {
      rounds++;
      var changed = false;
      final before = [...marks];

      // Region counts: a met count whites the rest of the region, a
      // count that needs every unknown shades them all.
      for (var i = 0; i < regions.length; i++) {
        final clue = clues[i];
        if (clue == null) continue;
        var black = 0;
        final unknown = <int>[];
        for (final cell in regions[i]) {
          if (marks[cell] == kChoconaBlack) black++;
          if (marks[cell] == kChoconaUnknown) unknown.add(cell);
        }
        if (black > clue || black + unknown.length < clue) {
          return done(false);
        }
        if (black == clue) {
          for (final cell in unknown) {
            if (!setCell(cell, kChoconaWhite)) return done(false);
          }
        } else if (black + unknown.length == clue) {
          for (final cell in unknown) {
            if (!setCell(cell, kChoconaBlack)) return done(false);
          }
        }
      }

      // 2x2 corners: three shaded forces the fourth, or the group is
      // not a rectangle. A diagonal shaded pair with a white forces the
      // fourth white, or it would make three in the square.
      for (var r = 0; r < size.rows - 1; r++) {
        for (var c = 0; c < size.cols - 1; c++) {
          final sq = [
            r * size.cols + c,
            r * size.cols + c + 1,
            (r + 1) * size.cols + c,
            (r + 1) * size.cols + c + 1,
          ];
          final vals = [for (final cell in sq) marks[cell]];
          final b = vals.where((v) => v == kChoconaBlack).length;
          final w = vals.where((v) => v == kChoconaWhite).length;
          final u = vals.where((v) => v == kChoconaUnknown).length;
          if (b == 3 && u == 1) {
            if (!setCell(sq[vals.indexOf(kChoconaUnknown)], kChoconaBlack)) {
              return done(false);
            }
          } else if (b == 3 && w == 1) {
            return done(false);
          } else if (b == 2 && w == 1 && u == 1) {
            final blacks = [
              for (var j = 0; j < 4; j++)
                if (vals[j] == kChoconaBlack) sq[j],
            ];
            final diagonal =
                blacks[0] ~/ size.cols != blacks[1] ~/ size.cols &&
                blacks[0] % size.cols != blacks[1] % size.cols;
            if (diagonal) {
              if (!setCell(sq[vals.indexOf(kChoconaUnknown)], kChoconaWhite)) {
                return done(false);
              }
            }
          }
        }
      }

      // Bounding-box fill: a shaded group's box must end up solid.
      final shaded = [
        for (var cell = 0; cell < size.cellCount; cell++)
          if (marks[cell] == kChoconaBlack) cell,
      ];
      for (final comp in choconaComponents(size, shaded)) {
        var minRow = size.rows, maxRow = -1, minCol = size.cols, maxCol = -1;
        for (final cell in comp) {
          minRow = min(minRow, cell ~/ size.cols);
          maxRow = max(maxRow, cell ~/ size.cols);
          minCol = min(minCol, cell % size.cols);
          maxCol = max(maxCol, cell % size.cols);
        }
        for (var r = minRow; r <= maxRow; r++) {
          for (var c = minCol; c <= maxCol; c++) {
            if (!setCell(r * size.cols + c, kChoconaBlack)) {
              return done(false);
            }
          }
        }
      }

      for (var i = 0; i < size.cellCount; i++) {
        if (marks[i] != before[i]) changed = true;
      }
      if (changed) {
        if (rounds > 60) break;
        continue;
      }

      // Region placement enumeration, only when the basic rules stall:
      // every way to place one region's count, keep what they agree on.
      var placed = false;
      for (var i = 0; i < regions.length && !placed; i++) {
        final clue = clues[i];
        if (clue == null) continue;
        var black = 0;
        final unknown = <int>[];
        for (final cell in regions[i]) {
          if (marks[cell] == kChoconaBlack) black++;
          if (marks[cell] == kChoconaUnknown) unknown.add(cell);
        }
        final need = clue - black;
        if (unknown.isEmpty || need < 0 || need > unknown.length) continue;
        final viable = <Set<int>>[];
        for (final combo in _combinations(unknown, need)) {
          final trial = [...marks];
          final chosen = {...combo};
          for (final cell in unknown) {
            trial[cell] = chosen.contains(cell) ? kChoconaBlack : kChoconaWhite;
          }
          if (_locallyConsistent(size, regions, clues, trial)) {
            viable.add(chosen);
          }
        }
        if (viable.isEmpty) return done(false);
        for (final cell in unknown) {
          if (viable.every((v) => v.contains(cell))) {
            if (!setCell(cell, kChoconaBlack)) return done(false);
            placed = true;
          } else if (viable.every((v) => !v.contains(cell))) {
            if (!setCell(cell, kChoconaWhite)) return done(false);
            placed = true;
          }
        }
      }
      if (!placed) break;
      placementUses++;
      if (rounds > 60) break;
    }
    return done(true);
  }

  bool _locallyConsistent(
    ChoconaSize size,
    List<List<int>> regions,
    List<int?> clues,
    List<int> marks,
  ) {
    for (var i = 0; i < regions.length; i++) {
      final clue = clues[i];
      if (clue == null) continue;
      var black = 0;
      var unknown = 0;
      for (final cell in regions[i]) {
        if (marks[cell] == kChoconaBlack) black++;
        if (marks[cell] == kChoconaUnknown) unknown++;
      }
      if (black > clue || black + unknown < clue) return false;
    }
    for (var r = 0; r < size.rows - 1; r++) {
      for (var c = 0; c < size.cols - 1; c++) {
        final sq = [
          r * size.cols + c,
          r * size.cols + c + 1,
          (r + 1) * size.cols + c,
          (r + 1) * size.cols + c + 1,
        ];
        final vals = [for (final cell in sq) marks[cell]];
        if (vals.where((v) => v == kChoconaBlack).length == 3 &&
            vals.where((v) => v == kChoconaWhite).length == 1) {
          return false;
        }
      }
    }
    final shaded = [
      for (var cell = 0; cell < size.cellCount; cell++)
        if (marks[cell] == kChoconaBlack) cell,
    ];
    for (final comp in choconaComponents(size, shaded)) {
      var minRow = size.rows, maxRow = -1, minCol = size.cols, maxCol = -1;
      for (final cell in comp) {
        minRow = min(minRow, cell ~/ size.cols);
        maxRow = max(maxRow, cell ~/ size.cols);
        minCol = min(minCol, cell % size.cols);
        maxCol = max(maxCol, cell % size.cols);
      }
      for (var r = minRow; r <= maxRow; r++) {
        for (var c = minCol; c <= maxCol; c++) {
          if (marks[r * size.cols + c] == kChoconaWhite) return false;
        }
      }
    }
    return true;
  }

  List<List<int>> _combinations(List<int> items, int choose) {
    final out = <List<int>>[];
    void build(int start, List<int> current) {
      if (current.length == choose) {
        out.add([...current]);
        return;
      }
      for (var i = start; i < items.length; i++) {
        current.add(items[i]);
        build(i + 1, current);
        current.removeLast();
      }
    }

    build(0, []);
    return out;
  }

  // ------------------------------------------------------------ exact solver

  /// Every answer the clues allow, counted up to [limit].
  List<List<bool>> exactSolutions(ChoconaPuzzle puzzle, {int limit = 2}) {
    return [
      for (final marks in _exactMarks(
        puzzle.size,
        puzzle.regions,
        puzzle.clues,
        limit: limit,
      ))
        [for (final mark in marks) mark == kChoconaBlack],
    ];
  }

  /// Answers the clues allow, counted up to [limit].
  int countSolutions(ChoconaPuzzle puzzle, {int limit = 2}) =>
      exactSolutions(puzzle, limit: limit).length;

  /// Propagation plus branching, capped. The independent uniqueness
  /// proof: a dealt board is re-derived from its clues alone.
  List<List<int>> _exactMarks(
    ChoconaSize size,
    List<List<int>> regions,
    List<int?> clues, {
    required int limit,
  }) {
    final solutions = <List<int>>[];

    void search(List<int> seed) {
      if (solutions.length >= limit) return;
      final result = _propagate(size, regions, clues, seed: seed);
      if (!result.consistent) return;
      final unknown = [
        for (var cell = 0; cell < size.cellCount; cell++)
          if (result.marks[cell] == kChoconaUnknown) cell,
      ];
      if (unknown.isEmpty) {
        if (_validFull(size, regions, clues, result.marks)) {
          solutions.add([...result.marks]);
        }
        return;
      }
      final cell = unknown[unknown.length ~/ 2];
      for (final value in const [kChoconaBlack, kChoconaWhite]) {
        final next = [...result.marks];
        next[cell] = value;
        search(next);
        if (solutions.length >= limit) return;
      }
    }

    search(List<int>.filled(size.cellCount, kChoconaUnknown));
    return solutions;
  }

  bool _validFull(
    ChoconaSize size,
    List<List<int>> regions,
    List<int?> clues,
    List<int> marks,
  ) {
    for (var i = 0; i < regions.length; i++) {
      final clue = clues[i];
      if (clue == null) continue;
      final black = regions[i]
          .where((cell) => marks[cell] == kChoconaBlack)
          .length;
      if (black != clue) return false;
    }
    return shadedGroupsAreRectangles(size, [
      for (var cell = 0; cell < size.cellCount; cell++)
        if (marks[cell] == kChoconaBlack) cell,
    ]);
  }

  // ------------------------------------------------------------------- rules

  bool isSolved(ChoconaPuzzle puzzle, List<int> marks) =>
      puzzle.isSolvedMarks(marks);

  /// A cell propagation proves, in the player's vocabulary, that the
  /// player has not already marked that way. The caller applies it: an
  /// outline cannot say shaded or white, and a second hint must move on.
  ({int cell, int value})? hint(ChoconaPuzzle puzzle, List<int> marks) {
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
