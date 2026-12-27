import 'dart:math';

/// Suguru (Tectonic): fill each region with 1 to its size, and equal
/// numbers never touch, not even diagonally.
///
/// Pure Dart, no Flutter. The generator tiles the 5x5 feed board with
/// compact polyomino regions of size 3 to 5 (mostly 5, per the stress
/// test: many small regions cannot pack their 1s without touching),
/// finds a solution with an exact solver, minimises the givens under
/// exact uniqueness, and then accepts the board only when a human
/// propagation solver (candidate elimination, naked singles, hidden
/// singles in a region, pointing) finishes it with no guessing. A board
/// that fails any gate is thrown away and the loop retries; after
/// [SuguruEngine.generate] attempts it throws rather than deal an
/// unproved board.

/// Feed board side. 5x5 is the feed size; 6x6 is Library later.
const int kSuguruSize = 5;

/// The one empty value. Marks and givens both use it, and it is never a
/// legal digit, so 0 never means two things.
const int kSuguruEmpty = 0;

class SuguruPuzzle {
  const SuguruPuzzle({
    required this.regions,
    required this.givens,
    required this.solution,
  });

  /// Region id per cell, row major. Ids are 0..regionCount-1.
  final List<int> regions;

  /// Given digit per cell, [kSuguruEmpty] where the player decides.
  final List<int> givens;

  /// The one solution. Givens always agree with it.
  final List<int> solution;

  int get rows => kSuguruSize;
  int get cols => kSuguruSize;
  int get cellCount => kSuguruSize * kSuguruSize;

  int get regionCount => regions.fold(0, (a, b) => a > b ? a : b) + 1;

  List<List<int>> get regionCells {
    final cells = List.generate(regionCount, (_) => <int>[]);
    for (var cell = 0; cell < cellCount; cell++) {
      cells[regions[cell]].add(cell);
    }
    return cells;
  }

  List<int> get regionSizes => [for (final cells in regionCells) cells.length];

  int regionSizeAt(int cell) =>
      regions.where((region) => region == regions[cell]).length;

  bool isGiven(int cell) => givens[cell] != kSuguruEmpty;

  int get givensCount => givens.where((v) => v != kSuguruEmpty).length;
}

class SuguruEngine {
  const SuguruEngine();

  /// Region size compositions for 25 cells: sizes 3 to 5, mostly 5.
  static const List<List<int>> _compositions = [
    [5, 5, 5, 5, 5],
    [5, 5, 5, 4, 3, 3],
    [5, 5, 4, 4, 4, 3],
  ];

  /// One proved board, or a throw.
  ///
  /// A Python mirror of this exact pipeline measured 5.75 attempts per
  /// accepted board over 200 boards, so 200 attempts is a wide margin,
  /// not a hope. (The original stress solver applied forced moves in
  /// batches without checking them against each other and dealt illegal
  /// boards; see _applyMoves. Its acceptance numbers do not carry.)
  SuguruPuzzle generate({Random? random, int attempts = 200}) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final regions = _tile(rng);
      if (regions == null) continue;
      final solver = _Solver(regions);
      final found = solver.count(
        List<int>.filled(kSuguruSize * kSuguruSize, kSuguruEmpty),
        cap: 1,
        rng: rng,
      );
      final solution = found.solution;
      if (solution == null) continue;
      // Belt and braces: the solver must never hand back a filling that
      // breaks its own rule, whatever path it took to find it.
      if (!isLegal(regions, solution)) continue;

      // Minimise givens under exact uniqueness: a given stays only when
      // removing it lets a second answer in.
      final givens = [...solution];
      final order = List<int>.generate(givens.length, (i) => i)..shuffle(rng);
      for (final cell in order) {
        final keep = givens[cell];
        givens[cell] = kSuguruEmpty;
        if (solver.count(givens, cap: 2).count != 1) {
          givens[cell] = keep;
        }
      }

      // No-guess gate: human propagation alone must finish the board.
      final propagated = solver.propagate(givens);
      if (propagated == null) continue;
      // Propagation is sound, so it must land on the one solution.
      var agrees = true;
      for (var cell = 0; cell < solution.length; cell++) {
        if (propagated[cell] != solution[cell]) agrees = false;
      }
      if (!agrees) continue;

      return SuguruPuzzle(
        regions: regions,
        givens: givens,
        solution: solution,
      );
    }
    throw StateError(
      'could not build a unique no-guess Suguru board in $attempts attempts',
    );
  }

  /// Exact solution count for a region layout and givens, capped.
  int countSolutions(List<int> regions, List<int> givens, {int limit = 2}) =>
      _Solver(regions).count(givens, cap: limit).count;

  /// The grid human propagation reaches from the givens, or null when it
  /// stalls or hits a contradiction. No branching, no guessing.
  List<int>? propagate(List<int> regions, List<int> givens) =>
      _Solver(regions).propagate(givens);

  bool propagationSolves(SuguruPuzzle puzzle) =>
      propagate(puzzle.regions, puzzle.givens) != null;

  /// True when [values] is a complete legal filling: each region holds
  /// exactly 1..its size, and equal numbers never touch, diagonals
  /// included.
  bool isLegal(List<int> regions, List<int> values) {
    final puzzle = SuguruPuzzle(
      regions: regions,
      givens: values,
      solution: values,
    );
    for (final cells in puzzle.regionCells) {
      final seen = <int>{};
      for (final cell in cells) {
        final value = values[cell];
        if (value < 1 || value > cells.length) return false;
        if (!seen.add(value)) return false;
      }
      if (seen.length != cells.length) return false;
    }
    for (var cell = 0; cell < values.length; cell++) {
      if (values[cell] == kSuguruEmpty) return false;
      for (final other in _neighbours8(cell)) {
        if (other > cell && values[other] == values[cell]) return false;
      }
    }
    return true;
  }

  /// True when the player's marks finish the puzzle. Marks carry the
  /// givens in them, and a legal filling that disagrees with a given is
  /// not a win even though uniqueness says it cannot happen in play.
  bool isSolved(SuguruPuzzle puzzle, List<int> marks) {
    for (var cell = 0; cell < marks.length; cell++) {
      if (marks[cell] == kSuguruEmpty) return false;
      if (puzzle.isGiven(cell) && marks[cell] != puzzle.givens[cell]) {
        return false;
      }
    }
    return isLegal(puzzle.regions, marks);
  }

  /// Cells whose own mark breaks a visible rule: a duplicate inside its
  /// region, or an equal number touching it, diagonals included.
  ///
  /// Feedback comes from the marks on the board only, never from the
  /// solution: a wrong-but-legal digit is not flagged. Given cells are
  /// never flagged; the player's cell that clashes with a given is.
  Set<int> conflicts(SuguruPuzzle puzzle, List<int> marks) {
    final flagged = <int>{};
    void flagPair(int a, int b) {
      if (!puzzle.isGiven(a)) flagged.add(a);
      if (!puzzle.isGiven(b)) flagged.add(b);
    }

    for (final cells in puzzle.regionCells) {
      for (var i = 0; i < cells.length; i++) {
        for (var j = i + 1; j < cells.length; j++) {
          final a = cells[i];
          final b = cells[j];
          if (marks[a] != kSuguruEmpty && marks[a] == marks[b]) {
            flagPair(a, b);
          }
        }
      }
    }
    for (var cell = 0; cell < marks.length; cell++) {
      if (marks[cell] == kSuguruEmpty) continue;
      for (final other in _neighbours8(cell)) {
        if (other > cell && marks[other] == marks[cell]) {
          flagPair(cell, other);
        }
      }
    }
    return flagged;
  }

  /// One cell the clues prove, with its value, for the hint.
  ///
  /// The board is unique and propagation-solved, so the solution value
  /// of a disagreeing cell is a proved value. The caller applies it:
  /// an outline cannot say which digit, and a second hint must move on.
  ({int cell, int value})? hint(SuguruPuzzle puzzle, List<int> marks) {
    for (var cell = 0; cell < marks.length; cell++) {
      if (puzzle.isGiven(cell)) continue;
      if (marks[cell] != puzzle.solution[cell]) {
        return (cell: cell, value: puzzle.solution[cell]);
      }
    }
    return null;
  }

  static List<int> _neighbours8(int cell) {
    final row = cell ~/ kSuguruSize;
    final col = cell % kSuguruSize;
    final out = <int>[];
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final r = row + dr;
        final c = col + dc;
        if (r < 0 || r >= kSuguruSize || c < 0 || c >= kSuguruSize) continue;
        out.add(r * kSuguruSize + c);
      }
    }
    return out;
  }

  // ------------------------------------------------------------- tiling

  /// Random tiling by compact polyomino regions, or null.
  List<int>? _tile(Random rng) {
    final sizes = _compositions[rng.nextInt(_compositions.length)];
    final region = List<int>.filled(kSuguruSize * kSuguruSize, -1);
    final remaining = <int, int>{};
    for (final size in sizes) {
      remaining[size] = (remaining[size] ?? 0) + 1;
    }
    var nextId = 0;

    bool rec() {
      final first = region.indexOf(-1);
      if (first == -1) return true;
      final row = first ~/ kSuguruSize;
      final col = first % kSuguruSize;
      final candidates = <({int size, List<int> cells})>[];
      for (final entry in remaining.entries) {
        if (entry.value == 0) continue;
        for (final shape in _shapes[entry.key]!) {
          for (final anchor in shape) {
            final cells = <int>[];
            var fits = true;
            for (final point in shape) {
              final r = row + point.$1 - anchor.$1;
              final c = col + point.$2 - anchor.$2;
              if (r < 0 || r >= kSuguruSize || c < 0 || c >= kSuguruSize) {
                fits = false;
                break;
              }
              final cell = r * kSuguruSize + c;
              if (region[cell] != -1) {
                fits = false;
                break;
              }
              cells.add(cell);
            }
            if (fits) candidates.add((size: entry.key, cells: cells));
          }
        }
      }
      candidates.shuffle(rng);
      for (final candidate in candidates) {
        for (final cell in candidate.cells) {
          region[cell] = nextId;
        }
        nextId++;
        remaining[candidate.size] = remaining[candidate.size]! - 1;
        if (rec()) return true;
        nextId--;
        remaining[candidate.size] = remaining[candidate.size]! + 1;
        for (final cell in candidate.cells) {
          region[cell] = -1;
        }
      }
      return false;
    }

    return rec() ? region : null;
  }

  /// All orientations of all free polyominoes of sizes 3, 4 and 5:
  /// 6, 19 and 63 shapes. Generated once, from the shapes themselves,
  /// so no table can drift from the rule.
  static final Map<int, List<List<(int, int)>>> _shapes = {
    for (final size in [3, 4, 5]) size: _orientations(size),
  };

  static List<List<(int, int)>> _orientations(int size) {
    // A shape is a sorted list of encoded cells, row * 8 + col.
    var shapes = <String, List<int>>{
      _key(_canonical(const [(0, 0)])): _canonical(const [(0, 0)]),
    };
    for (var step = 1; step < size; step++) {
      final next = <String, List<int>>{};
      for (final shape in shapes.values) {
        final cells = [for (final v in shape) (v ~/ 8, v % 8)];
        for (final cell in cells) {
          for (final dir in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            final grown = (cell.$1 + dir.$1, cell.$2 + dir.$2);
            if (cells.contains(grown)) continue;
            final canonical = _canonical([...cells, grown]);
            next[_key(canonical)] = canonical;
          }
        }
      }
      shapes = next;
    }
    final orientations = <String, List<int>>{};
    for (final shape in shapes.values) {
      final cells = [for (final v in shape) (v ~/ 8, v % 8)];
      for (final turned in _transforms(cells)) {
        orientations[_key(turned)] = turned;
      }
    }
    return [
      for (final shape in orientations.values)
        [for (final v in shape) (v ~/ 8, v % 8)],
    ];
  }

  static String _key(List<int> shape) => shape.join(',');

  /// The smallest of the 8 rotations and reflections, normalised to
  /// the origin and sorted: one name per free polyomino.
  static List<int> _canonical(List<(int, int)> cells) {
    var best = _transforms(cells).first;
    for (final turned in _transforms(cells)) {
      if (_compare(turned, best) < 0) best = turned;
    }
    return best;
  }

  static List<List<int>> _transforms(List<(int, int)> cells) {
    final out = <List<int>>[];
    for (final a in const [1, -1]) {
      for (final b in const [1, -1]) {
        for (final swap in const [false, true]) {
          final turned = [
            for (final cell in cells)
              swap ? (cell.$2 * b, cell.$1 * a) : (cell.$1 * a, cell.$2 * b),
          ];
          var minRow = turned.first.$1;
          var minCol = turned.first.$2;
          for (final cell in turned) {
            if (cell.$1 < minRow) minRow = cell.$1;
            if (cell.$2 < minCol) minCol = cell.$2;
          }
          out.add(
            [
              for (final cell in turned)
                (cell.$1 - minRow) * 8 + (cell.$2 - minCol),
            ]..sort(),
          );
        }
      }
    }
    return out;
  }

  static int _compare(List<int> a, List<int> b) {
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] != b[i]) return a[i] - b[i];
    }
    return a.length - b.length;
  }
}

/// Exact and human solvers over one region layout.
class _Solver {
  _Solver(this.regions) {
    final count = regions.fold(0, (a, b) => a > b ? a : b) + 1;
    cellsOf = List.generate(count, (_) => <int>[]);
    for (var cell = 0; cell < regions.length; cell++) {
      cellsOf[regions[cell]].add(cell);
    }
    neighbours = [
      for (var cell = 0; cell < regions.length; cell++)
        SuguruEngine._neighbours8(cell),
    ];
    full = [
      for (var cell = 0; cell < regions.length; cell++)
        (1 << (cellsOf[regions[cell]].length + 1)) - 2,
    ];
  }

  final List<int> regions;
  late final List<List<int>> cellsOf;
  late final List<List<int>> neighbours;

  /// Candidate bitmask per cell: bits 1..region size.
  late final List<int> full;

  int _candidates(List<int> grid, int cell) {
    var used = 0;
    for (final other in cellsOf[regions[cell]]) {
      if (grid[other] != kSuguruEmpty) used |= 1 << grid[other];
    }
    for (final other in neighbours[cell]) {
      if (grid[other] != kSuguruEmpty) used |= 1 << grid[other];
    }
    return full[cell] & ~used;
  }

  static int _popCount(int mask) {
    var count = 0;
    var rest = mask;
    while (rest != 0) {
      count += rest & 1;
      rest >>= 1;
    }
    return count;
  }

  static int _onlyValue(int mask) => mask.bitLength - 1;

  /// Naked and hidden singles to a fixpoint. Null on contradiction.
  List<int>? _singles(List<int> start) {
    final grid = [...start];
    if (!_placedConsistent(grid)) return null;
    while (true) {
      final cand = <int, int>{};
      for (var cell = 0; cell < grid.length; cell++) {
        if (grid[cell] != kSuguruEmpty) continue;
        final mask = _candidates(grid, cell);
        if (mask == 0) return null;
        cand[cell] = mask;
      }
      if (cand.isEmpty) return grid;
      final moves = <int, int>{};
      cand.forEach((cell, mask) {
        if (_popCount(mask) == 1) moves[cell] = _onlyValue(mask);
      });
      if (moves.isEmpty) {
        for (final cells in cellsOf) {
          final placed = {
            for (final cell in cells)
              if (grid[cell] != kSuguruEmpty) grid[cell],
          };
          for (var value = 1; value <= cells.length; value++) {
            if (placed.contains(value)) continue;
            final spots = [
              for (final cell in cells)
                if (grid[cell] == kSuguruEmpty &&
                    (cand[cell]! >> value) & 1 == 1)
                  cell,
            ];
            if (spots.isEmpty) return null;
            if (spots.length == 1) {
              final existing = moves[spots.first];
              if (existing != null && existing != value) return null;
              moves[spots.first] = value;
            }
          }
        }
      }
      if (moves.isEmpty) return grid;
      if (!_applyMoves(grid, cand, moves)) return null;
    }
  }

  /// Placed digits break no rule among themselves: no duplicate in a
  /// region, no equal numbers touching, every digit within its region.
  bool _placedConsistent(List<int> grid) {
    for (var cell = 0; cell < grid.length; cell++) {
      final value = grid[cell];
      if (value == kSuguruEmpty) continue;
      if (value < 1 || value > cellsOf[regions[cell]].length) return false;
      for (final other in cellsOf[regions[cell]]) {
        if (other > cell && grid[other] == value) return false;
      }
      for (final other in neighbours[cell]) {
        if (other > cell && grid[other] == value) return false;
      }
    }
    return true;
  }

  /// Applies a batch of forced moves, or returns false.
  ///
  /// The batch check is load-bearing: candidates are computed against
  /// the grid before the batch, so two touching cells can both be
  /// forced to the same digit in one round. That is a contradiction,
  /// not a move, and applying both would deal an illegal board.
  bool _applyMoves(List<int> grid, Map<int, int> cand, Map<int, int> moves) {
    final entries = moves.entries.toList();
    for (var i = 0; i < entries.length; i++) {
      final a = entries[i];
      if ((cand[a.key]! >> a.value) & 1 == 0) return false;
      for (var j = i + 1; j < entries.length; j++) {
        final b = entries[j];
        if (a.value != b.value) continue;
        if (regions[a.key] == regions[b.key]) return false;
        if (neighbours[a.key].contains(b.key)) return false;
      }
    }
    for (final entry in entries) {
      grid[entry.key] = entry.value;
    }
    return true;
  }

  /// Exact count capped at [cap], with the first solution found.
  ({int count, List<int>? solution}) count(
    List<int> start, {
    required int cap,
    Random? rng,
  }) {
    var found = 0;
    List<int>? solution;

    void rec(List<int> grid) {
      if (found >= cap) return;
      final settled = _singles(grid);
      if (settled == null) return;
      var best = -1;
      var bestMask = 0;
      var bestCount = 99;
      for (var cell = 0; cell < settled.length; cell++) {
        if (settled[cell] != kSuguruEmpty) continue;
        final mask = _candidates(settled, cell);
        final count = _popCount(mask);
        if (count < bestCount) {
          best = cell;
          bestMask = mask;
          bestCount = count;
        }
      }
      if (best == -1) {
        found++;
        solution ??= settled;
        return;
      }
      final values = [
        for (var value = 1; value <= 5; value++)
          if ((bestMask >> value) & 1 == 1) value,
      ];
      if (rng != null) values.shuffle(rng);
      for (final value in values) {
        settled[best] = value;
        rec(settled);
        settled[best] = kSuguruEmpty;
        if (found >= cap) return;
      }
    }

    rec([...start]);
    return (count: found, solution: solution);
  }

  /// Human propagation, no branching: candidate elimination, naked
  /// singles, hidden singles in a region, and pointing (when a value's
  /// only cells in a region all touch an outside cell, that cell is not
  /// the value). Null when it stalls or contradicts itself.
  List<int>? propagate(List<int> start) {
    final grid = [...start];
    if (!_placedConsistent(grid)) return null;
    final banned = List<int>.filled(grid.length, 0);
    while (true) {
      final blanks = [
        for (var cell = 0; cell < grid.length; cell++)
          if (grid[cell] == kSuguruEmpty) cell,
      ];
      if (blanks.isEmpty) return grid;
      final cand = <int, int>{};
      for (final cell in blanks) {
        final mask = _candidates(grid, cell) & ~banned[cell];
        if (mask == 0) return null;
        cand[cell] = mask;
      }
      final moves = <int, int>{};
      for (final cell in blanks) {
        if (_popCount(cand[cell]!) == 1) {
          moves[cell] = _onlyValue(cand[cell]!);
        }
      }
      if (moves.isEmpty) {
        for (final cells in cellsOf) {
          final placed = {
            for (final cell in cells)
              if (grid[cell] != kSuguruEmpty) grid[cell],
          };
          for (var value = 1; value <= cells.length; value++) {
            if (placed.contains(value)) continue;
            final spots = [
              for (final cell in cells)
                if (grid[cell] == kSuguruEmpty &&
                    (cand[cell]! >> value) & 1 == 1)
                  cell,
            ];
            if (spots.isEmpty) return null;
            if (spots.length == 1) {
              final existing = moves[spots.first];
              if (existing != null && existing != value) return null;
              moves[spots.first] = value;
            }
          }
        }
      }
      if (moves.isEmpty) {
        var newBans = 0;
        for (var region = 0; region < cellsOf.length; region++) {
          final cells = cellsOf[region];
          final placed = {
            for (final cell in cells)
              if (grid[cell] != kSuguruEmpty) grid[cell],
          };
          for (var value = 1; value <= cells.length; value++) {
            if (placed.contains(value)) continue;
            final spots = [
              for (final cell in cells)
                if (grid[cell] == kSuguruEmpty &&
                    (cand[cell]! >> value) & 1 == 1)
                  cell,
            ];
            if (spots.isEmpty) return null;
            var common = neighbours[spots.first].toSet();
            for (final spot in spots.skip(1)) {
              common = common.intersection(neighbours[spot].toSet());
            }
            for (final cell in common) {
              if (grid[cell] == kSuguruEmpty &&
                  regions[cell] != region &&
                  (cand[cell]! >> value) & 1 == 1 &&
                  (banned[cell] >> value) & 1 == 0) {
                banned[cell] |= 1 << value;
                newBans++;
              }
            }
          }
        }
        if (newBans == 0) return null;
        continue;
      }
      if (!_applyMoves(grid, cand, moves)) return null;
    }
  }
}
