import 'dart:math';

/// Aqre: shade cells so the shaded cells form one connected group.
///
/// Existing canon (Eric Fox, 2020), Library Logic. A numbered region
/// contains exactly that many shaded cells, the numbered cell may itself
/// be shaded, and an unnumbered region may hold any count. There may not
/// be a run of four or more consecutive shaded OR unshaded cells
/// horizontally or vertically. The no-four rule binds both colours:
/// three white in a row forces a shade just as three shaded forces a
/// white. That second half is the genre, and it is pinned by a test so
/// it cannot drift into a shaded-only rule.
///
/// The generator works solution first (local search for a connected
/// shading at density about 0.45 with no four-run of either colour),
/// grows connected regions with a mild same-colour bias, reads the clues
/// off the solution with about 10 percent of regions unnumbered, then
/// repairs non-unique boards by numbering an unnumbered region or
/// splitting a region where two answers differ, at most 14 repairs. A
/// board ships only when the exact solver counts exactly one answer,
/// human propagation (region counts, no-four windows, connectivity
/// reach and bridge cells, region placement enumeration) finishes it
/// with no branching, the median region size is at least 2.5, and at
/// most 5 splits were needed. Feed is 6x6, easy tier is 5x5, nothing
/// above 6x6 until the solver improves. Rules only, own generator and
/// solvers, no copied code.
enum AqreSize {
  small(rows: 5, cols: 5),
  medium(rows: 6, cols: 6);

  const AqreSize({required this.rows, required this.cols});

  final int rows;
  final int cols;

  int get cellCount => rows * cols;

  /// Mean region size the partition aims at before repair splits.
  double get targetRegionSize => this == AqreSize.small ? 3.5 : 4.0;
}

/// What the player has done to a cell. Three states, three values:
/// unknown is not white, or a dealt board would look decided from the
/// first frame, and the no-four rule would read blanks as a white run.
const int kAqreUnknown = 0;
const int kAqreShaded = 1;
const int kAqreWhite = 2;

/// The mark one tap on [mark] produces: unknown, shaded, white, unknown.
int nextAqreMark(int mark) => switch (mark) {
      kAqreUnknown => kAqreShaded,
      kAqreShaded => kAqreWhite,
      _ => kAqreUnknown,
    };

/// Maps a solution cell to the player vocabulary.
int aqreMarkOfSolution(bool isShaded) =>
    isShaded ? kAqreShaded : kAqreWhite;

/// An Aqre board: the regions and clues the player sees, and the one
/// shading that satisfies them. A missing clue is null, never 0: 0 is a
/// real clue that forces its whole region white.
class AqrePuzzle {
  AqrePuzzle({
    required this.size,
    required this.regionCells,
    required this.clues,
    required this.solution,
  })  : assert(clues.length == regionCells.length),
        assert(solution.length == size.cellCount);

  final AqreSize size;

  /// Per region: its cells, sorted. Regions partition the board and
  /// each region is orthogonally connected.
  final List<List<int>> regionCells;

  /// Per region: the exact shaded count, or null when unnumbered.
  final List<int?> clues;

  /// Per cell: true when shaded in the unique answer.
  final List<bool> solution;

  int get rows => size.rows;

  int get cols => size.cols;

  int get cellCount => size.cellCount;

  int get regionCount => regionCells.length;

  int get clueCount => clues.where((clue) => clue != null).length;

  int get shadedCount => solution.where((isShaded) => isShaded).length;

  double get fill => shadedCount / cellCount;

  /// Per cell: the region it belongs to.
  late final List<int> regionOf = () {
    final owner = List<int>.filled(cellCount, 0);
    for (var region = 0; region < regionCells.length; region++) {
      for (final cell in regionCells[region]) {
        owner[cell] = region;
      }
    }
    return owner;
  }();

  /// The cell a region number is printed on: the first cell of the
  /// region, or null when the region is unnumbered. That cell may end
  /// up shaded or white; the count is about the whole region either way.
  int? clueCellOf(int region) =>
      clues[region] == null ? null : regionCells[region].first;

  /// The clue number printed on [cell], or null when it carries none.
  int? clueAt(int cell) {
    final region = regionOf[cell];
    return clueCellOf(region) == cell ? clues[region] : null;
  }

  /// Shaded cells in [region] in the answer.
  int shadedInSolution(int region) =>
      regionCells[region].where((cell) => solution[cell]).length;

  /// Shaded marks in [region] in the player's marks.
  int shadedMarksIn(List<int> marks, int region) => regionCells[region]
      .where((cell) => marks[cell] == kAqreShaded)
      .length;

  /// True when the player's shaded count in a numbered region already
  /// matches its clue. Feedback on the player's own marks only, so it
  /// leaks nothing.
  bool isRegionSatisfied(List<int> marks, int region) {
    final clue = clues[region];
    return clue != null && shadedMarksIn(marks, region) == clue;
  }

  /// True when every cell is decided and every rule holds: region
  /// counts, one connected shaded group, and no run of four shaded or
  /// four white in any row or column.
  ///
  /// Judged by the rules, not by comparing against the stored answer,
  /// so the win test states the game rather than the generator's
  /// memory of it.
  bool isSolvedMarks(List<int> marks) {
    if (marks.length != cellCount) return false;
    if (marks.any((mark) => mark == kAqreUnknown)) return false;
    for (var region = 0; region < regionCells.length; region++) {
      final clue = clues[region];
      if (clue != null && shadedMarksIn(marks, region) != clue) {
        return false;
      }
    }
    final shaded = [
      for (var cell = 0; cell < cellCount; cell++)
        if (marks[cell] == kAqreShaded) cell,
    ];
    if (shaded.isEmpty) return false;
    if (_components(size, shaded).length != 1) return false;
    for (final window in _windows(size)) {
      final first = marks[window.first];
      if (window.every((cell) => marks[cell] == first)) return false;
    }
    return true;
  }
}

/// The result of running human-technique propagation over a clue set.
class AqrePropagation {
  const AqrePropagation({
    required this.marks,
    required this.consistent,
    required this.rounds,
  });

  /// Per cell: [kAqreUnknown], [kAqreShaded] or [kAqreWhite] as proved.
  final List<int> marks;

  /// False when the clues contradict themselves.
  final bool consistent;

  final int rounds;

  bool get solved =>
      consistent && marks.every((mark) => mark != kAqreUnknown);

  int get decided =>
      marks.where((mark) => mark != kAqreUnknown).length;
}

class AqreEngine {
  const AqreEngine();

  // --------------------------------------------------------------- generator

  /// One board, or a throw.
  ///
  /// A candidate is accepted only when the exact solver counts exactly
  /// one answer, human propagation finishes it with no branching, the
  /// median region size is at least 2.5 and at most 5 repair splits
  /// were needed. Anything else is thrown away and resampled rather
  /// than dealt unproved.
  AqrePuzzle generate(
    AqreSize size, {
    Random? random,
    int attempts = 300,
  }) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final solution = _sampleSolution(size, rng);
      if (solution == null) continue;
      final regions = _makeRegions(size, rng, solution);
      final clues = <int?>[
        for (final region in regions)
          rng.nextDouble() < 0.10
              ? null
              : region.where((cell) => solution[cell]).length,
      ];
      var repairs = 0;
      var splits = 0;
      var unique = false;
      while (true) {
        final answers = _exactSolutions(size, regions, clues, limit: 2);
        if (answers.length == 1) {
          unique = true;
          break;
        }
        if (answers.isEmpty || repairs >= 14) break;
        repairs++;
        final diff = [
          for (var cell = 0; cell < size.cellCount; cell++)
            if (answers[0][cell] != answers[1][cell]) cell,
        ];
        // First number an unnumbered region where the answers differ.
        var fixed = false;
        final order = [for (var i = 0; i < regions.length; i++) i]
          ..shuffle(rng);
        for (final idx in order) {
          if (clues[idx] == null &&
              regions[idx].any((cell) => diff.contains(cell))) {
            clues[idx] =
                regions[idx].where((cell) => solution[cell]).length;
            fixed = true;
            break;
          }
        }
        if (fixed) continue;
        // Else split a region where the answers differ, largest first.
        final candidates = [
          for (var i = 0; i < regions.length; i++)
            if (regions[i].any((cell) => diff.contains(cell))) i,
        ]..sort((a, b) => regions[b].length.compareTo(regions[a].length));
        var done = false;
        for (final idx in candidates) {
          final parts = _splitRegion(size, rng, regions[idx], diff);
          if (parts != null) {
            regions[idx] = parts.$1;
            clues[idx] =
                parts.$1.where((cell) => solution[cell]).length;
            regions.add(parts.$2);
            clues.add(parts.$2.where((cell) => solution[cell]).length);
            splits++;
            done = true;
            break;
          }
        }
        if (!done) break;
      }
      if (!unique || splits > 5) continue;
      if (_medianRegionSize(regions) < 2.5) continue;
      final human = _propagate(size, regions, clues);
      if (!human.solved) continue;
      if (!_matches(human.marks, solution)) continue;
      return AqrePuzzle(
        size: size,
        regionCells: regions,
        clues: clues,
        solution: solution,
      );
    }
    throw StateError(
      'could not build a unique ${size.rows}x${size.cols} Aqre board in '
      '$attempts attempts',
    );
  }

  double _medianRegionSize(List<List<int>> regions) {
    final sizes = [for (final region in regions) region.length]..sort();
    final mid = sizes.length ~/ 2;
    if (sizes.length.isOdd) return sizes[mid].toDouble();
    return (sizes[mid - 1] + sizes[mid]) / 2;
  }

  bool _matches(List<int> marks, List<bool> solution) {
    for (var cell = 0; cell < solution.length; cell++) {
      if (marks[cell] != aqreMarkOfSolution(solution[cell])) return false;
    }
    return true;
  }

  /// Local search: connected shaded cells, no four-run of either
  /// colour, density about 0.45.
  List<bool>? _sampleSolution(AqreSize size, Random rng) {
    final windows = _windows(size);

    double cost(List<bool> grid) {
      var bad = 0;
      for (final window in windows) {
        final first = grid[window.first];
        if (window.every((cell) => grid[cell] == first)) bad++;
      }
      final shaded = [
        for (var cell = 0; cell < size.cellCount; cell++)
          if (grid[cell]) cell,
      ];
      final comps = _components(size, shaded);
      final disc = comps.isEmpty ? 10.0 : (comps.length - 1) * 3.0;
      final density = (shaded.length / size.cellCount - 0.45).abs() * 4;
      return bad * 2 + disc + density;
    }

    for (var restart = 0; restart < 60; restart++) {
      final grid = [
        for (var cell = 0; cell < size.cellCount; cell++)
          rng.nextDouble() < 0.45,
      ];
      var current = cost(grid);
      for (var step = 0; step < 4000; step++) {
        if (current <= 0.2) {
          final shaded = [
            for (var cell = 0; cell < size.cellCount; cell++)
              if (grid[cell]) cell,
          ];
          final clean = windows.every((window) {
            final first = grid[window.first];
            return !window.every((cell) => grid[cell] == first);
          });
          if (shaded.isNotEmpty &&
              _components(size, shaded).length == 1 &&
              clean) {
            return grid;
          }
        }
        final cell = rng.nextInt(size.cellCount);
        grid[cell] = !grid[cell];
        final next = cost(grid);
        if (next <= current || rng.nextDouble() < 0.02) {
          current = next;
        } else {
          grid[cell] = !grid[cell];
        }
      }
    }
    return null;
  }

  /// Balanced connected partition by seeded growth, with a mild bias
  /// toward growing into cells of the same colour as the grower.
  List<List<int>> _makeRegions(
    AqreSize size,
    Random rng,
    List<bool> solution,
  ) {
    final total = size.cellCount;
    final k = max(2, (total / size.targetRegionSize).round());
    final seeds = [for (var cell = 0; cell < total; cell++) cell]
      ..shuffle(rng);
    final owner = List<int>.filled(total, -1);
    final frontier = <int>[];
    for (var idx = 0; idx < k; idx++) {
      owner[seeds[idx]] = idx;
      frontier.add(seeds[idx]);
    }
    while (owner.contains(-1)) {
      frontier.shuffle(rng);
      var grew = false;
      for (final cell in [...frontier]) {
        final free = [
          for (final other in _neighbours(size, cell))
            if (owner[other] == -1) other,
        ];
        if (free.isEmpty) continue;
        // Same colour weighs 3, other colour weighs 1.
        var totalWeight = 0;
        for (final other in free) {
          totalWeight += solution[other] == solution[cell] ? 3 : 1;
        }
        var pick = rng.nextInt(totalWeight);
        var chosen = free.first;
        for (final other in free) {
          pick -= solution[other] == solution[cell] ? 3 : 1;
          if (pick < 0) {
            chosen = other;
            break;
          }
        }
        owner[chosen] = owner[cell];
        frontier.add(chosen);
        grew = true;
      }
      if (!grew) {
        // Enclosed pocket: assign to any neighbouring region.
        for (var cell = 0; cell < total; cell++) {
          if (owner[cell] != -1) continue;
          for (final other in _neighbours(size, cell)) {
            if (owner[other] != -1) {
              owner[cell] = owner[other];
              frontier.add(cell);
              break;
            }
          }
        }
      }
    }
    final regions = [for (var idx = 0; idx < k; idx++) <int>[]];
    for (var cell = 0; cell < total; cell++) {
      regions[owner[cell]].add(cell);
    }
    return regions.where((region) => region.isNotEmpty).toList();
  }

  /// Split a connected region into two connected parts, preferring a
  /// split that separates cells where two answers differ.
  (List<int>, List<int>)? _splitRegion(
    AqreSize size,
    Random rng,
    List<int> region,
    List<int> diffCells,
  ) {
    if (region.length < 2) return null;
    final regionSet = region.toSet();
    final seeds = diffCells.where(regionSet.contains).toList();
    final aSeed = seeds.isNotEmpty ? seeds.first : region.first;
    for (var trial = 0; trial < 200; trial++) {
      final target = 1 + rng.nextInt(region.length - 1);
      final a = <int>{aSeed};
      while (a.length < target) {
        final frontier = <int>{
          for (final cell in a)
            for (final other in _neighbours(size, cell))
              if (regionSet.contains(other) && !a.contains(other)) other,
        }.toList();
        if (frontier.isEmpty) break;
        a.add(frontier[rng.nextInt(frontier.length)]);
      }
      final b = regionSet.difference(a);
      if (b.isEmpty) continue;
      if (_components(size, a.toList()).length == 1 &&
          _components(size, b.toList()).length == 1) {
        final da = seeds.where(a.contains).length;
        final db = seeds.where(b.contains).length;
        if (seeds.length < 2 || (da > 0 && db > 0) || trial > 60) {
          return (a.toList()..sort(), b.toList()..sort());
        }
      }
    }
    return null;
  }

  // -------------------------------------------------------------- propagation

  /// Human-technique propagation over the puzzle's clues, from scratch.
  AqrePropagation propagate(AqrePuzzle puzzle) =>
      _propagate(puzzle.size, puzzle.regionCells, puzzle.clues);

  AqrePropagation _propagate(
    AqreSize size,
    List<List<int>> regions,
    List<int?> clues, {
    List<int>? seed,
  }) {
    final marks = seed == null
        ? List<int>.filled(size.cellCount, kAqreUnknown)
        : [...seed];
    final windows = _windows(size);
    var rounds = 0;

    AqrePropagation done(bool consistent) => AqrePropagation(
          marks: marks,
          consistent: consistent,
          rounds: rounds,
        );

    while (true) {
      rounds++;
      var changed = false;

      bool setCell(int cell, int value) {
        if (marks[cell] == kAqreUnknown) {
          marks[cell] = value;
          changed = true;
          return true;
        }
        return marks[cell] == value;
      }

      // Region counts: a met count whites the rest of the region, a
      // count that needs every unknown shades them all.
      for (var region = 0; region < regions.length; region++) {
        final clue = clues[region];
        if (clue == null) continue;
        var shaded = 0;
        final unknown = <int>[];
        for (final cell in regions[region]) {
          if (marks[cell] == kAqreShaded) shaded++;
          if (marks[cell] == kAqreUnknown) unknown.add(cell);
        }
        if (shaded > clue || shaded + unknown.length < clue) {
          return done(false);
        }
        if (shaded == clue) {
          for (final cell in unknown) {
            if (!setCell(cell, kAqreWhite)) return done(false);
          }
        } else if (shaded + unknown.length == clue) {
          for (final cell in unknown) {
            if (!setCell(cell, kAqreShaded)) return done(false);
          }
        }
      }

      // No four in a row, either colour: three of one colour plus an
      // unknown forces the unknown to the other colour. Three white
      // forces a shade exactly as three shaded forces a white.
      for (final window in windows) {
        var shaded = 0;
        var white = 0;
        var unknownCell = -1;
        for (final cell in window) {
          if (marks[cell] == kAqreShaded) shaded++;
          if (marks[cell] == kAqreWhite) white++;
          if (marks[cell] == kAqreUnknown) unknownCell = cell;
        }
        if (shaded == 4 || white == 4) return done(false);
        if (unknownCell >= 0 && shaded == 3) {
          if (!setCell(unknownCell, kAqreWhite)) return done(false);
        }
        if (unknownCell >= 0 && white == 3) {
          if (!setCell(unknownCell, kAqreShaded)) return done(false);
        }
      }

      final shadedCells = [
        for (var cell = 0; cell < size.cellCount; cell++)
          if (marks[cell] == kAqreShaded) cell,
      ];
      if (shadedCells.isNotEmpty) {
        // Reach: an unknown cut off from every shaded cell by white
        // cells cannot be shaded, or the group would split.
        final reach = _reach(size, marks, shadedCells, blocked: -1);
        for (var cell = 0; cell < size.cellCount; cell++) {
          if (marks[cell] == kAqreUnknown && !reach.contains(cell)) {
            if (!setCell(cell, kAqreWhite)) return done(false);
          }
        }
        // Bridge cells: an unknown whose loss would strand a shaded
        // cell must itself be shaded.
        for (var cell = 0; cell < size.cellCount; cell++) {
          if (marks[cell] != kAqreUnknown) continue;
          final without =
              _reach(size, marks, [shadedCells.first], blocked: cell);
          if (shadedCells.any((other) => !without.contains(other))) {
            if (!setCell(cell, kAqreShaded)) return done(false);
          }
        }
      }

      if (!changed) {
        // Rung two, only when the rules above stall: enumerate the
        // placements inside each numbered region and keep what every
        // viable placement agrees on. No branching across regions.
        for (var region = 0; region < regions.length; region++) {
          final clue = clues[region];
          if (clue == null) continue;
          var shaded = 0;
          final unknown = <int>[];
          for (final cell in regions[region]) {
            if (marks[cell] == kAqreShaded) shaded++;
            if (marks[cell] == kAqreUnknown) unknown.add(cell);
          }
          final need = clue - shaded;
          if (unknown.isEmpty || need < 0 || need > unknown.length) {
            continue;
          }
          if (unknown.length > 11) continue;
          final combos = _combinations(unknown, need);
          if (combos.length > 250) continue;
          final viable = <Set<int>>[];
          for (final combo in combos) {
            final trial = [...marks];
            final chosen = combo.toSet();
            for (final cell in unknown) {
              trial[cell] =
                  chosen.contains(cell) ? kAqreShaded : kAqreWhite;
            }
            if (_locallyConsistent(size, regions, clues, trial)) {
              viable.add(chosen);
            }
          }
          if (viable.isEmpty) return done(false);
          for (final cell in unknown) {
            if (viable.every((combo) => combo.contains(cell))) {
              if (!setCell(cell, kAqreShaded)) return done(false);
            } else if (viable.every((combo) => !combo.contains(cell))) {
              if (!setCell(cell, kAqreWhite)) return done(false);
            }
          }
          if (changed) break;
        }
      }
      if (!changed) break;
      if (rounds > 60) break;
    }
    return done(true);
  }

  /// Cells reachable from [starts] through cells that are not white,
  /// never stepping on [blocked]. Pass -1 to block nothing.
  Set<int> _reach(
    AqreSize size,
    List<int> marks,
    List<int> starts, {
    required int blocked,
  }) {
    final reach = <int>{};
    final queue = <int>[];
    for (final start in starts) {
      if (start != blocked && reach.add(start)) queue.add(start);
    }
    var head = 0;
    while (head < queue.length) {
      final cell = queue[head++];
      for (final other in _neighbours(size, cell)) {
        if (other == blocked) continue;
        if (marks[other] == kAqreWhite) continue;
        if (reach.add(other)) queue.add(other);
      }
    }
    return reach;
  }

  /// Necessary conditions only: region count bounds, no complete
  /// four-run of either colour, and every shaded cell reachable from
  /// the first through non-white cells.
  bool _locallyConsistent(
    AqreSize size,
    List<List<int>> regions,
    List<int?> clues,
    List<int> marks,
  ) {
    for (var region = 0; region < regions.length; region++) {
      final clue = clues[region];
      if (clue == null) continue;
      var shaded = 0;
      var unknown = 0;
      for (final cell in regions[region]) {
        if (marks[cell] == kAqreShaded) shaded++;
        if (marks[cell] == kAqreUnknown) unknown++;
      }
      if (shaded > clue || shaded + unknown < clue) return false;
    }
    for (final window in _windows(size)) {
      var shaded = 0;
      var white = 0;
      for (final cell in window) {
        if (marks[cell] == kAqreShaded) shaded++;
        if (marks[cell] == kAqreWhite) white++;
      }
      if (shaded == 4 || white == 4) return false;
    }
    final shadedCells = [
      for (var cell = 0; cell < size.cellCount; cell++)
        if (marks[cell] == kAqreShaded) cell,
    ];
    if (shadedCells.isNotEmpty) {
      final reach = _reach(size, marks, [shadedCells.first], blocked: -1);
      if (shadedCells.any((cell) => !reach.contains(cell))) return false;
    }
    return true;
  }

  List<List<int>> _combinations(List<int> cells, int choose) {
    final out = <List<int>>[];
    final current = <int>[];

    void walk(int start) {
      if (current.length == choose) {
        out.add([...current]);
        return;
      }
      for (var i = start; i < cells.length; i++) {
        if (cells.length - i < choose - current.length) break;
        current.add(cells[i]);
        walk(i + 1);
        current.removeLast();
      }
    }

    walk(0);
    return out;
  }

  // ------------------------------------------------------------ exact solver

  /// Every answer the clues allow, counted up to [limit].
  ///
  /// Human propagation plus branching, and a full board is checked
  /// against every canon rule before it counts, so a propagation slip
  /// cannot bless a board that breaks a rule.
  List<List<bool>> exactSolutions(AqrePuzzle puzzle, {int limit = 2}) =>
      _exactSolutions(puzzle.size, puzzle.regionCells, puzzle.clues,
          limit: limit);

  List<List<bool>> _exactSolutions(
    AqreSize size,
    List<List<int>> regions,
    List<int?> clues, {
    int limit = 2,
  }) {
    final solutions = <List<bool>>[];
    final owner = List<int>.filled(size.cellCount, 0);
    for (var region = 0; region < regions.length; region++) {
      for (final cell in regions[region]) {
        owner[cell] = region;
      }
    }

    void search(List<int> seed) {
      if (solutions.length >= limit) return;
      final result = _propagate(size, regions, clues, seed: seed);
      if (!result.consistent) return;
      final unknown = [
        for (var cell = 0; cell < size.cellCount; cell++)
          if (result.marks[cell] == kAqreUnknown) cell,
      ];
      if (unknown.isEmpty) {
        if (_validFull(size, regions, clues, result.marks)) {
          solutions.add([
            for (final mark in result.marks) mark == kAqreShaded,
          ]);
        }
        return;
      }
      // Branch on an unknown in the smallest numbered region first.
      int branchKey(int cell) {
        final region = owner[cell];
        return clues[region] != null ? regions[region].length : 99;
      }

      var branch = unknown.first;
      for (final cell in unknown) {
        if (branchKey(cell) < branchKey(branch)) branch = cell;
      }
      for (final value in const [kAqreShaded, kAqreWhite]) {
        final next = [...result.marks];
        next[branch] = value;
        search(next);
        if (solutions.length >= limit) return;
      }
    }

    search(List<int>.filled(size.cellCount, kAqreUnknown));
    return solutions;
  }

  bool _validFull(
    AqreSize size,
    List<List<int>> regions,
    List<int?> clues,
    List<int> marks,
  ) {
    for (var region = 0; region < regions.length; region++) {
      final clue = clues[region];
      if (clue == null) continue;
      final shaded = regions[region]
          .where((cell) => marks[cell] == kAqreShaded)
          .length;
      if (shaded != clue) return false;
    }
    final shadedCells = [
      for (var cell = 0; cell < size.cellCount; cell++)
        if (marks[cell] == kAqreShaded) cell,
    ];
    if (shadedCells.isEmpty) return false;
    if (_components(size, shadedCells).length != 1) return false;
    for (final window in _windows(size)) {
      final first = marks[window.first];
      if (window.every((cell) => marks[cell] == first)) return false;
    }
    return true;
  }

  /// Answers the clues allow, counted up to [limit].
  int countSolutions(AqrePuzzle puzzle, {int limit = 2}) =>
      exactSolutions(puzzle, limit: limit).length;

  // ------------------------------------------------------------------- rules

  bool isSolved(AqrePuzzle puzzle, List<int> marks) =>
      puzzle.isSolvedMarks(marks);

  /// A cell propagation proves, in the player's vocabulary, that the
  /// player has not already marked that way. The caller applies it: an
  /// outline cannot say shaded or white, and a second hint must move on.
  ({int cell, int value})? hint(AqrePuzzle puzzle, List<int> marks) {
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

// ------------------------------------------------------------ board geometry

List<int> _neighbours(AqreSize size, int cell) {
  final row = cell ~/ size.cols;
  final col = cell % size.cols;
  return [
    if (row > 0) cell - size.cols,
    if (row + 1 < size.rows) cell + size.cols,
    if (col > 0) cell - 1,
    if (col + 1 < size.cols) cell + 1,
  ];
}

/// Every length-4 straight window, horizontal and vertical. A solved
/// board has no window of one colour, shaded or white.
List<List<int>> _windows(AqreSize size) => [
      for (var row = 0; row < size.rows; row++)
        for (var col = 0; col + 3 < size.cols; col++)
          [for (var j = 0; j < 4; j++) row * size.cols + col + j],
      for (var col = 0; col < size.cols; col++)
        for (var row = 0; row + 3 < size.rows; row++)
          [for (var j = 0; j < 4; j++) (row + j) * size.cols + col],
    ];

List<Set<int>> _components(AqreSize size, List<int> cells) {
  final remaining = cells.toSet();
  final comps = <Set<int>>[];
  while (remaining.isNotEmpty) {
    final seed = remaining.first;
    remaining.remove(seed);
    final comp = <int>{seed};
    final queue = <int>[seed];
    var head = 0;
    while (head < queue.length) {
      final cell = queue[head++];
      for (final other in _neighbours(size, cell)) {
        if (remaining.remove(other)) {
          comp.add(other);
          queue.add(other);
        }
      }
    }
    comps.add(comp);
  }
  return comps;
}
