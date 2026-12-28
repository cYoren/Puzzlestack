import 'dart:math';

/// Aquarium: fill each tank to one water level.
///
/// The grid is partitioned into connected tanks. Each tank has one horizontal
/// water level: its filled cells are exactly the tank cells on or below a
/// cutoff row, or none when the tank is empty. Same-tank cells on one row fill
/// together and water never floats. The numbers outside the grid count the
/// filled cells in that row or column.
///
/// The generator grows balanced connected tanks, picks a level per tank and
/// reads the clues off that filling. A board ships only when exact
/// backtracking over tank levels finds exactly one answer, level-elimination
/// propagation reaches that answer with no guessing, and the quality filter
/// from the stress test passes. Anything else is thrown away and retried.

/// The one board this game ships: 6x6 with 10 tanks.
///
/// The stress test verdict: 95.0% of raw boards are already unique, 99.3% of
/// unique boards fall to deduction, and 51.7% pass the full quality filter,
/// so about two attempts deal a board. 5x5 is a warm-up and 8x8 is a longer
/// sit with a readability risk at 320dp, so neither ships yet.
const int kAquariumSize = 6;
const int kAquariumTanks = 10;

/// What a cell holds in a filling. Dry is not "untouched": every tank always
/// has a level, so a dry cell is a decided cell above the waterline.
const int kAquariumDry = 0;
const int kAquariumWater = 1;

/// An Aquarium board: the tanks, the clues, and the levels that satisfy them.
///
/// A tank level is an option index into [levelCuts]: option 0 is the fullest
/// level (cutoff at the tank's top row), the last option is empty (cutoff at
/// [size], one row below the grid, so no cell is on or below it). Keeping the
/// empty cutoff as a row number instead of a sentinel like -1 means the
/// filled test is one comparison everywhere: cell row >= cutoff.
class AquariumPuzzle {
  AquariumPuzzle({
    this.size = kAquariumSize,
    required this.tankOf,
    required this.rowClues,
    required this.colClues,
    required this.solutionLevels,
  });

  final int size;

  /// Per cell, the id of the tank it belongs to.
  final List<int> tankOf;

  /// Filled cells in each row, read off the solution.
  final List<int> rowClues;

  /// Filled cells in each column, read off the solution.
  final List<int> colClues;

  /// Per tank, the option index of its solution level.
  final List<int> solutionLevels;

  int get rows => size;
  int get cols => size;
  int get cellCount => size * size;
  int get tankCount => solutionLevels.length;

  int cell(int row, int col) => row * cols + col;
  int rowOf(int cell) => cell ~/ cols;
  int colOf(int cell) => cell % cols;

  /// Cells of each tank, in tank id order.
  late final List<List<int>> tanks = () {
    final byId = <int, List<int>>{};
    for (var cell = 0; cell < cellCount; cell++) {
      byId.putIfAbsent(tankOf[cell], () => []).add(cell);
    }
    final ids = byId.keys.toList()..sort();
    return [for (final id in ids) byId[id]!];
  }();

  /// Per tank, every distinct cutoff row, fullest first and empty last.
  ///
  /// A tank that spans rows 1, 2 and 4 has cuts [1, 2, 4, size]: there is no
  /// level with cutoff 3, because no tank cell sits on row 3 to hold the
  /// surface.
  late final List<List<int>> levelCuts = [
    for (final tank in tanks)
      () {
        final rows = {for (final cell in tank) rowOf(cell)}.toList()..sort();
        return [...rows, size];
      }(),
  ];

  /// The cutoff row of [level] in [tank].
  int cutOf(int tank, int level) => levelCuts[tank][level];

  /// The option index of the empty level in [tank].
  int emptyLevel(int tank) => levelCuts[tank].length - 1;

  /// True when [level] is neither full nor empty for [tank].
  bool isPartialLevel(int tank, int level) =>
      level > 0 && level < emptyLevel(tank);

  /// Per cell, [kAquariumWater] or [kAquariumDry] under [levels].
  List<int> marksFor(List<int> levels) {
    final marks = List<int>.filled(cellCount, kAquariumDry);
    for (var tank = 0; tank < tankCount; tank++) {
      final cut = cutOf(tank, levels[tank]);
      for (final cell in tanks[tank]) {
        if (rowOf(cell) >= cut) marks[cell] = kAquariumWater;
      }
    }
    return marks;
  }

  /// The solution as per-cell marks.
  List<int> get solutionMarks => marksFor(solutionLevels);

  /// Filled cells in the solution.
  int get solutionFilled =>
      solutionMarks.where((mark) => mark == kAquariumWater).length;

  /// True when [marks] (per cell, water or dry) fits every clue.
  bool matchesClues(List<int> marks) {
    if (marks.length != cellCount) return false;
    for (var row = 0; row < rows; row++) {
      var count = 0;
      for (var col = 0; col < cols; col++) {
        if (marks[cell(row, col)] == kAquariumWater) count++;
      }
      if (count != rowClues[row]) return false;
    }
    for (var col = 0; col < cols; col++) {
      var count = 0;
      for (var row = 0; row < rows; row++) {
        if (marks[cell(row, col)] == kAquariumWater) count++;
      }
      if (count != colClues[col]) return false;
    }
    return true;
  }

  /// True when [levels] is a legal answer: one level per tank, which is
  /// legal by construction, and the clues hold. The generator proves the
  /// answer is unique, so legal and equal-to-solution are the same board.
  bool isLegalLevels(List<int> levels) {
    if (levels.length != tankCount) return false;
    for (var tank = 0; tank < tankCount; tank++) {
      if (levels[tank] < 0 || levels[tank] >= levelCuts[tank].length) {
        return false;
      }
    }
    return matchesClues(marksFor(levels));
  }

  /// The level one tap on ([row], [col]) gives that cell's tank.
  ///
  /// Tap model, from the stress test: tap a dry slice of a tank to fill the
  /// tank up to that row, tap water to drain the tank to below that row. One
  /// decision is one tap, and tapping the topmost water slice repeatedly
  /// walks the level down one slice at a time until the tank is empty.
  int levelAfterTap(List<int> levels, int row, int col) {
    final tank = tankOf[cell(row, col)];
    final cut = cutOf(tank, levels[tank]);
    if (row < cut) {
      // Dry slice: fill up to this row. The row holds a tank cell (the one
      // tapped), so it is always one of the tank's cuts.
      return levelCuts[tank].indexOf(row);
    }
    // Water: drain to below this row, the next cut down, or empty.
    for (var level = 0; level < levelCuts[tank].length; level++) {
      if (levelCuts[tank][level] > row) return level;
    }
    return emptyLevel(tank);
  }
}

/// The result of counting the level assignments that fit a set of clues.
class AquariumCount {
  const AquariumCount({required this.solutions, required this.firstLevels});

  /// Answers found, capped at the limit asked for.
  final int solutions;

  /// The first answer found, as per-tank option indices, or null.
  final List<int>? firstLevels;

  bool get isUnique => solutions == 1;
}

/// The result of the no-guessing solver.
class AquariumDeduction {
  const AquariumDeduction({
    required this.solved,
    required this.levels,
    required this.rounds,
    required this.eliminations,
  });

  /// True when every tank domain ended as a singleton.
  final bool solved;

  /// The deduced level per tank when [solved], otherwise null.
  final List<int>? levels;

  /// Propagation rounds run. The quality filter wants at least 2, so a board
  /// that falls in one pass is too easy to deal.
  final int rounds;

  /// Tank levels eliminated along the way.
  final int eliminations;
}

class AquariumEngine {
  const AquariumEngine();

  // --------------------------------------------------------------- generator

  /// One board, or a throw.
  ///
  /// Retrying is the whole design: a board that is ambiguous, needs a guess,
  /// or fails the quality filter is thrown away instead of being patched with
  /// extra clues until it looks fair.
  AquariumPuzzle generate({Random? random, int attempts = 400}) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final puzzle = _candidate(rng);
      if (puzzle == null) continue;
      if (!_acceptable(puzzle)) continue;
      return puzzle;
    }
    throw StateError(
      'could not build a unique ${kAquariumSize}x$kAquariumSize Aquarium '
      'board with $kAquariumTanks tanks in $attempts attempts',
    );
  }

  /// A legal board with no uniqueness or quality gate, for testing the rules
  /// themselves.
  AquariumPuzzle generateUngated(Random rng) {
    while (true) {
      final puzzle = _candidate(rng);
      if (puzzle != null) return puzzle;
    }
  }

  /// One raw board: balanced connected tanks, a level per tank, clues read
  /// off. Null only if the partition somehow fails to cover the grid.
  AquariumPuzzle? _candidate(Random rng) {
    final tankOf = _partition(rng);
    if (tankOf == null) return null;

    // Levels need the tank shapes, so build a shell first and read the clues
    // off its own marks. The shell's clues are replaced before it escapes.
    final shell = AquariumPuzzle(
      tankOf: tankOf,
      rowClues: List<int>.filled(kAquariumSize, 0),
      colClues: List<int>.filled(kAquariumSize, 0),
      solutionLevels: List<int>.filled(kAquariumTanks, 0),
    );
    final levels = [
      for (var tank = 0; tank < kAquariumTanks; tank++)
        _pickLevel(shell.levelCuts[tank].length, rng),
    ];
    final marks = shell.marksFor(levels);
    final rowClues = List<int>.filled(kAquariumSize, 0);
    final colClues = List<int>.filled(kAquariumSize, 0);
    for (var cell = 0; cell < shell.cellCount; cell++) {
      if (marks[cell] != kAquariumWater) continue;
      rowClues[shell.rowOf(cell)]++;
      colClues[shell.colOf(cell)]++;
    }
    return AquariumPuzzle(
      tankOf: tankOf,
      rowClues: rowClues,
      colClues: colClues,
      solutionLevels: levels,
    );
  }

  /// Grow [kAquariumTanks] connected tanks from random seeds, smallest tank
  /// first so sizes stay balanced and singleton tanks are rare.
  List<int>? _partition(Random rng) {
    const n = kAquariumSize;
    final cells = [for (var cell = 0; cell < n * n; cell++) cell]..shuffle(rng);
    final owner = List<int>.filled(n * n, -1);
    final sizes = List<int>.filled(kAquariumTanks, 1);
    // Frontier edges as (owned cell, unowned neighbour) pairs.
    final frontier = <(int, int)>[];

    void addFrontier(int cell) {
      final row = cell ~/ n;
      final col = cell % n;
      for (final (dr, dc) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final r = row + dr;
        final c = col + dc;
        if (r < 0 || r >= n || c < 0 || c >= n) continue;
        final neighbour = r * n + c;
        if (owner[neighbour] == -1) frontier.add((cell, neighbour));
      }
    }

    for (var tank = 0; tank < kAquariumTanks; tank++) {
      owner[cells[tank]] = tank;
    }
    for (var tank = 0; tank < kAquariumTanks; tank++) {
      addFrontier(cells[tank]);
    }

    var owned = kAquariumTanks;
    while (owned < n * n) {
      frontier.removeWhere((edge) => owner[edge.$2] != -1);
      if (frontier.isEmpty) return null;
      var smallest = sizes[owner[frontier.first.$1]];
      for (final edge in frontier) {
        final size = sizes[owner[edge.$1]];
        if (size < smallest) smallest = size;
      }
      final choices = [
        for (final edge in frontier)
          if (sizes[owner[edge.$1]] == smallest) edge,
      ];
      final (from, to) = choices[rng.nextInt(choices.length)];
      owner[to] = owner[from];
      sizes[owner[to]]++;
      owned++;
      addFrontier(to);
    }
    return owner;
  }

  /// A level option index, with full and empty at half weight: they are the
  /// least interesting levels, so partly filled tanks should be common.
  int _pickLevel(int options, Random rng) {
    if (options <= 2) return rng.nextInt(options);
    // Weights: 0.5, then 1.0 per middle option, then 0.5.
    var roll = rng.nextDouble() * (options - 1);
    for (var option = 0; option < options; option++) {
      roll -= (option == 0 || option == options - 1) ? 0.5 : 1.0;
      if (roll < 0) return option;
    }
    return options - 1;
  }

  /// The acceptance filter from the stress test, on top of unique and
  /// deduction-solved.
  bool _acceptable(AquariumPuzzle puzzle) {
    final count = countSolutions(puzzle, cap: 2);
    if (!count.isUnique) return false;
    final first = count.firstLevels!;
    for (var tank = 0; tank < puzzle.tankCount; tank++) {
      if (first[tank] != puzzle.solutionLevels[tank]) return false;
    }

    final deduction = deduce(puzzle);
    if (!deduction.solved) return false;
    for (var tank = 0; tank < puzzle.tankCount; tank++) {
      if (deduction.levels![tank] != puzzle.solutionLevels[tank]) {
        return false;
      }
    }
    if (deduction.rounds < 2) return false;

    final fillFraction = puzzle.solutionFilled / puzzle.cellCount;
    if (fillFraction < 0.30 || fillFraction > 0.70) return false;

    var partial = 0;
    for (var tank = 0; tank < puzzle.tankCount; tank++) {
      if (puzzle.isPartialLevel(tank, puzzle.solutionLevels[tank])) {
        partial++;
      }
      final tankSize = puzzle.tanks[tank].length;
      if (tankSize <= 1 || tankSize > 7) return false;
    }
    if (partial < 3) return false;

    var extreme = 0;
    for (final clue in [...puzzle.rowClues, ...puzzle.colClues]) {
      if (clue == 0 || clue == puzzle.size) extreme++;
    }
    if (extreme > 3) return false;

    return true;
  }

  // ----------------------------------------------------------------- solvers

  /// Per tank, per level: the (row counts, column counts) it contributes.
  List<List<(List<int>, List<int>)>> _contributions(AquariumPuzzle puzzle) {
    return [
      for (var tank = 0; tank < puzzle.tankCount; tank++)
        [
          for (var level = 0; level < puzzle.levelCuts[tank].length; level++)
            () {
              final rowCounts = List<int>.filled(puzzle.size, 0);
              final colCounts = List<int>.filled(puzzle.size, 0);
              final cut = puzzle.cutOf(tank, level);
              for (final cell in puzzle.tanks[tank]) {
                if (puzzle.rowOf(cell) < cut) continue;
                rowCounts[puzzle.rowOf(cell)]++;
                colCounts[puzzle.colOf(cell)]++;
              }
              return (rowCounts, colCounts);
            }(),
        ],
    ];
  }

  /// Counts the answers that fit the clues, by exact backtracking over tank
  /// levels with row and column pruning, independent of the generator's
  /// chosen levels. Stops at [cap]: 2 is enough to prove a board ambiguous.
  AquariumCount countSolutions(AquariumPuzzle puzzle, {int cap = 2}) {
    final n = puzzle.size;
    final contrib = _contributions(puzzle);
    // Fewest options first prunes hardest.
    final order = [for (var tank = 0; tank < puzzle.tankCount; tank++) tank]
      ..sort(
        (a, b) =>
            puzzle.levelCuts[a].length.compareTo(puzzle.levelCuts[b].length),
      );
    // Suffix maxima: the most each remaining tank can still add to a line.
    final suffixRow = List.generate(
      order.length + 1,
      (_) => List<int>.filled(n, 0),
    );
    final suffixCol = List.generate(
      order.length + 1,
      (_) => List<int>.filled(n, 0),
    );
    for (var i = order.length - 1; i >= 0; i--) {
      final tank = order[i];
      for (var line = 0; line < n; line++) {
        var maxRow = 0;
        var maxCol = 0;
        for (final (rowCounts, colCounts) in contrib[tank]) {
          if (rowCounts[line] > maxRow) maxRow = rowCounts[line];
          if (colCounts[line] > maxCol) maxCol = colCounts[line];
        }
        suffixRow[i][line] = suffixRow[i + 1][line] + maxRow;
        suffixCol[i][line] = suffixCol[i + 1][line] + maxCol;
      }
    }

    final rowUsed = List<int>.filled(n, 0);
    final colUsed = List<int>.filled(n, 0);
    final choice = List<int>.filled(puzzle.tankCount, -1);
    var solutions = 0;
    List<int>? firstLevels;

    void dfs(int index) {
      if (solutions >= cap) return;
      if (index == order.length) {
        for (var line = 0; line < n; line++) {
          if (rowUsed[line] != puzzle.rowClues[line]) return;
          if (colUsed[line] != puzzle.colClues[line]) return;
        }
        solutions++;
        firstLevels ??= [...choice];
        return;
      }
      for (var line = 0; line < n; line++) {
        if (rowUsed[line] > puzzle.rowClues[line] ||
            rowUsed[line] + suffixRow[index][line] < puzzle.rowClues[line]) {
          return;
        }
        if (colUsed[line] > puzzle.colClues[line] ||
            colUsed[line] + suffixCol[index][line] < puzzle.colClues[line]) {
          return;
        }
      }
      final tank = order[index];
      for (var level = 0; level < contrib[tank].length; level++) {
        final (rowCounts, colCounts) = contrib[tank][level];
        var fits = true;
        for (var line = 0; line < n; line++) {
          if (rowUsed[line] + rowCounts[line] > puzzle.rowClues[line] ||
              colUsed[line] + colCounts[line] > puzzle.colClues[line]) {
            fits = false;
            break;
          }
        }
        if (!fits) continue;
        for (var line = 0; line < n; line++) {
          rowUsed[line] += rowCounts[line];
          colUsed[line] += colCounts[line];
        }
        choice[tank] = level;
        dfs(index + 1);
        for (var line = 0; line < n; line++) {
          rowUsed[line] -= rowCounts[line];
          colUsed[line] -= colCounts[line];
        }
        if (solutions >= cap) return;
      }
    }

    dfs(0);
    return AquariumCount(solutions: solutions, firstLevels: firstLevels);
  }

  /// The human-technique solver: no branching, no guessing.
  ///
  /// One repeated technique: a tank level is eliminated when it would make a
  /// row or column clue unreachable, even with every other tank helping as
  /// much or as little as its remaining levels allow. Repeat until nothing
  /// changes. Solved by deduction only if every tank domain ends a singleton.
  AquariumDeduction deduce(AquariumPuzzle puzzle) {
    final n = puzzle.size;
    final contrib = _contributions(puzzle);
    final domains = [
      for (var tank = 0; tank < puzzle.tankCount; tank++)
        {
          for (var level = 0; level < puzzle.levelCuts[tank].length; level++)
            level,
        },
    ];
    var eliminations = 0;
    var rounds = 0;

    while (true) {
      rounds++;
      var changed = false;
      for (var tank = 0; tank < puzzle.tankCount; tank++) {
        for (final level in [...domains[tank]]) {
          final (rowCounts, colCounts) = contrib[tank][level];
          var feasible = true;
          for (var line = 0; line < n && feasible; line++) {
            var minRow = 0;
            var maxRow = 0;
            var minCol = 0;
            var maxCol = 0;
            for (var other = 0; other < puzzle.tankCount; other++) {
              if (other == tank) continue;
              var otherMinRow = n + 1;
              var otherMaxRow = -1;
              var otherMinCol = n + 1;
              var otherMaxCol = -1;
              for (final otherLevel in domains[other]) {
                final (otherRows, otherCols) = contrib[other][otherLevel];
                if (otherRows[line] < otherMinRow) {
                  otherMinRow = otherRows[line];
                }
                if (otherRows[line] > otherMaxRow) {
                  otherMaxRow = otherRows[line];
                }
                if (otherCols[line] < otherMinCol) {
                  otherMinCol = otherCols[line];
                }
                if (otherCols[line] > otherMaxCol) {
                  otherMaxCol = otherCols[line];
                }
              }
              minRow += otherMinRow;
              maxRow += otherMaxRow;
              minCol += otherMinCol;
              maxCol += otherMaxCol;
            }
            if (rowCounts[line] + minRow > puzzle.rowClues[line] ||
                rowCounts[line] + maxRow < puzzle.rowClues[line] ||
                colCounts[line] + minCol > puzzle.colClues[line] ||
                colCounts[line] + maxCol < puzzle.colClues[line]) {
              feasible = false;
            }
          }
          if (!feasible) {
            domains[tank].remove(level);
            eliminations++;
            changed = true;
          }
        }
        if (domains[tank].isEmpty) {
          return AquariumDeduction(
            solved: false,
            levels: null,
            rounds: rounds,
            eliminations: eliminations,
          );
        }
      }
      if (!changed || domains.every((domain) => domain.length == 1)) break;
    }

    final solved = domains.every((domain) => domain.length == 1);
    return AquariumDeduction(
      solved: solved,
      levels: solved ? [for (final domain in domains) domain.first] : null,
      rounds: rounds,
      eliminations: eliminations,
    );
  }

  // ------------------------------------------------------------------- rules

  /// True when the player's levels are a legal answer.
  bool isSolved(AquariumPuzzle puzzle, List<int> levels) =>
      puzzle.isLegalLevels(levels);

  /// A tank level the rules have proved, for the hint.
  ///
  /// The value comes from [deduce], not from the stored solution, so a hint
  /// is a deduction the player could in principle have made. It is applied
  /// by the caller, never merely outlined: a player who had set a tank wrong
  /// would otherwise see the same outline twice and learn nothing.
  ({int tank, int level})? hint(AquariumPuzzle puzzle, List<int> levels) {
    final deduction = deduce(puzzle);
    if (!deduction.solved) return null;
    for (var tank = 0; tank < puzzle.tankCount; tank++) {
      if (levels[tank] != deduction.levels![tank]) {
        return (tank: tank, level: deduction.levels![tank]);
      }
    }
    return null;
  }
}
