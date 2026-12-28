import 'dart:math';

/// Yin-Yang: shade every cell black or white.
///
/// Each colour must form one orthogonally connected shape, and no 2x2
/// block may be all one colour. Some cells are given and cannot change.
/// Both colours are symmetric: there are no numbers and no line rules,
/// the decision is the shape of the two regions.
///
/// The generator is the whole game here. Minimising givens for
/// uniqueness alone deals guessy boards (measured in the shed: only
/// 38.6% solvable by human propagation at 6x6), so givens are minimised
/// under propagation instead: a given is removed only while strong
/// propagation still finishes the board. That costs a median of one
/// extra given (8 instead of 7) and every dealt board is unique and
/// finishable without guessing. An independent exact solver (cheap
/// propagation plus branching, count capped at 2) re-verifies every
/// accepted board anyway. Rules only, own generator and solvers, no
/// copied code.
///
/// 6x6 only. 8x8 was measured at 49 decisions and 40dp cells at 320dp,
/// under the tap floor, so it is not dealt here.
const int kYinYangRows = 6;
const int kYinYangCols = 6;
const int kYinYangCells = kYinYangRows * kYinYangCols;

/// What the player has done to a cell. Three states, three values:
/// unknown is not white, or a dealt board would look decided from the
/// first frame.
const int kYinYangUnknown = 0;
const int kYinYangBlack = 1;
const int kYinYangWhite = 2;

/// The mark one tap on [mark] produces: unknown, black, white, unknown.
int nextYinYangMark(int mark) => switch (mark) {
  kYinYangUnknown => kYinYangBlack,
  kYinYangBlack => kYinYangWhite,
  _ => kYinYangUnknown,
};

/// Maps a solution cell to the player vocabulary.
int yinYangMarkOfSolution(bool isBlack) =>
    isBlack ? kYinYangBlack : kYinYangWhite;

/// A Yin-Yang board: the given cells the player sees, and the one
/// shading that satisfies them.
class YinYangPuzzle {
  YinYangPuzzle({required this.givens, required this.solution})
    : assert(givens.length == kYinYangCells),
      assert(solution.length == kYinYangCells);

  /// Per cell: [kYinYangBlack] or [kYinYangWhite] when given,
  /// [kYinYangUnknown] when the player decides.
  final List<int> givens;

  /// Per cell: true when black in the unique answer.
  final List<bool> solution;

  int get rows => kYinYangRows;

  int get cols => kYinYangCols;

  int get cellCount => kYinYangCells;

  int get givenCount => givens.where((mark) => mark != kYinYangUnknown).length;

  int get blackGivenCount =>
      givens.where((mark) => mark == kYinYangBlack).length;

  int get whiteGivenCount =>
      givens.where((mark) => mark == kYinYangWhite).length;

  int get blackCount => solution.where((isBlack) => isBlack).length;

  double get blackShare => blackCount / cellCount;

  bool isGiven(int cell) => givens[cell] != kYinYangUnknown;

  /// Orthogonal neighbours of [cell], clipped at the edges.
  List<int> neighbours(int cell) {
    final row = cell ~/ cols;
    final col = cell % cols;
    return [
      if (row > 0) cell - cols,
      if (row < rows - 1) cell + cols,
      if (col > 0) cell - 1,
      if (col < cols - 1) cell + 1,
    ];
  }

  /// Cells that sit in a 2x2 block the player's own marks have made all
  /// one colour. Feedback on the player's marks only, so it leaks
  /// nothing about the answer.
  Set<int> monoBlockCells(List<int> marks) {
    final cells = <int>{};
    for (var row = 0; row < rows - 1; row++) {
      for (var col = 0; col < cols - 1; col++) {
        final block = [
          row * cols + col,
          row * cols + col + 1,
          (row + 1) * cols + col,
          (row + 1) * cols + col + 1,
        ];
        final first = marks[block.first];
        if (first != kYinYangUnknown &&
            block.every((cell) => marks[cell] == first)) {
          cells.addAll(block);
        }
      }
    }
    return cells;
  }

  /// How many separate shapes [value] forms in the player's marks.
  int componentCount(List<int> marks, int value) {
    final seen = List<bool>.filled(cellCount, false);
    var count = 0;
    for (var cell = 0; cell < cellCount; cell++) {
      if (marks[cell] != value || seen[cell]) continue;
      count++;
      final stack = [cell];
      seen[cell] = true;
      while (stack.isNotEmpty) {
        final current = stack.removeLast();
        for (final next in neighbours(current)) {
          if (!seen[next] && marks[next] == value) {
            seen[next] = true;
            stack.add(next);
          }
        }
      }
    }
    return count;
  }

  /// True when every cell is decided, the givens stand, no 2x2 block is
  /// one colour, and each colour is one connected shape.
  ///
  /// Judged by the rule, not by comparing against the stored answer, so
  /// the win test states the game rather than the generator's memory
  /// of it.
  bool isSolvedMarks(List<int> marks) {
    if (marks.length != cellCount) return false;
    if (marks.any((mark) => mark == kYinYangUnknown)) return false;
    for (var cell = 0; cell < cellCount; cell++) {
      if (isGiven(cell) && marks[cell] != givens[cell]) return false;
    }
    if (monoBlockCells(marks).isNotEmpty) return false;
    return componentCount(marks, kYinYangBlack) == 1 &&
        componentCount(marks, kYinYangWhite) == 1;
  }
}

/// The result of running propagation over a board's givens.
class YinYangPropagation {
  const YinYangPropagation({
    required this.marks,
    required this.consistent,
    required this.rounds,
  });

  /// Per cell: [kYinYangUnknown], [kYinYangBlack] or [kYinYangWhite]
  /// as proved.
  final List<int> marks;

  /// False when the givens contradict themselves.
  final bool consistent;

  final int rounds;

  bool get solved =>
      consistent && marks.every((mark) => mark != kYinYangUnknown);

  int get decided => marks.where((mark) => mark != kYinYangUnknown).length;
}

class YinYangEngine {
  const YinYangEngine();

  static const int _full = (1 << kYinYangCells) - 1;

  /// Random givens sampled to seed a solution. Eight was the measured
  /// sweet spot in the shed: about two attempts per dealt board.
  static const int _seedGivens = 8;

  // --------------------------------------------------------------- generator

  /// One board, or a throw.
  ///
  /// Random seed givens are completed to a solution, then givens are
  /// removed in random order while strong propagation still finishes
  /// the board back to that solution. A board ships only when its
  /// black share is 0.30 to 0.70, both colours keep at least two
  /// givens, propagation solves it, and the exact solver counts
  /// exactly one answer. Anything else is thrown away and resampled
  /// rather than dealt unproved.
  YinYangPuzzle generate({Random? random, int attempts = 200}) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final cells = [for (var cell = 0; cell < cellCount; cell++) cell]
        ..shuffle(rng);
      var black = 0;
      var white = 0;
      for (final cell in cells.take(_seedGivens)) {
        if (rng.nextBool()) {
          black |= 1 << cell;
        } else {
          white |= 1 << cell;
        }
      }
      final completed = _count(black, white, cap: 1, rng: rng, strong: true);
      if (completed.count == 0) continue;
      final solution = completed.solution!;
      if (!_validFull(solution)) continue;
      final blackShare = _popcount(solution) / cellCount;
      if (blackShare < 0.30 || blackShare > 0.70) continue;

      // Minimise givens under propagation, never uniqueness alone.
      var givenBlack = solution;
      var givenWhite = _full & ~solution;
      final order = [for (var cell = 0; cell < cellCount; cell++) cell]
        ..shuffle(rng);
      for (final cell in order) {
        final bit = 1 << cell;
        if (givenBlack & bit != 0) {
          if (_propagationSolves(givenBlack & ~bit, givenWhite, solution)) {
            givenBlack &= ~bit;
          }
        } else {
          if (_propagationSolves(givenBlack, givenWhite & ~bit, solution)) {
            givenWhite &= ~bit;
          }
        }
      }
      final puzzle = YinYangPuzzle(
        givens: [
          for (var cell = 0; cell < cellCount; cell++)
            if (givenBlack & (1 << cell) != 0)
              kYinYangBlack
            else if (givenWhite & (1 << cell) != 0)
              kYinYangWhite
            else
              kYinYangUnknown,
        ],
        solution: [
          for (var cell = 0; cell < cellCount; cell++)
            solution & (1 << cell) != 0,
        ],
      );
      if (puzzle.givenCount < 5 || puzzle.givenCount > 14) continue;
      if (puzzle.blackGivenCount < 2 || puzzle.whiteGivenCount < 2) {
        continue;
      }
      if (!propagate(puzzle).solved) continue;
      final answers = exactSolutions(puzzle, limit: 2);
      if (answers.length != 1) continue;
      if (!_sameSolution(answers.single, puzzle.solution)) continue;
      return puzzle;
    }
    throw StateError(
      'could not build a unique ${kYinYangRows}x$kYinYangCols Yin-Yang '
      'board in $attempts attempts',
    );
  }

  int get cellCount => kYinYangCells;

  bool _sameSolution(List<bool> a, List<bool> b) {
    if (a.length != b.length) return false;
    for (var cell = 0; cell < a.length; cell++) {
      if (a[cell] != b[cell]) return false;
    }
    return true;
  }

  bool _validFull(int black) {
    final white = _full & ~black;
    if (black == 0 || white == 0) return false;
    for (final block in _blocks) {
      if (black & block == block || black & block == 0) return false;
    }
    return _connected(black) && _connected(white);
  }

  bool _propagationSolves(int black, int white, int solution) {
    final result = _propagateMasks(black, white, strong: true);
    return result != null &&
        (result.black | result.white) == _full &&
        result.black == solution;
  }

  // -------------------------------------------------------------- propagation

  /// Strong propagation over the puzzle's givens, from scratch. With
  /// [strong] false only the cheap tier runs: 2x2 forcing and enclosed
  /// unknown components, no border arc and no connectivity forcing.
  YinYangPropagation propagate(YinYangPuzzle puzzle, {bool strong = true}) {
    var black = 0;
    var white = 0;
    for (var cell = 0; cell < cellCount; cell++) {
      if (puzzle.givens[cell] == kYinYangBlack) black |= 1 << cell;
      if (puzzle.givens[cell] == kYinYangWhite) white |= 1 << cell;
    }
    final result = _propagateMasks(black, white, strong: strong);
    if (result == null) {
      return YinYangPropagation(
        marks: [...puzzle.givens],
        consistent: false,
        rounds: 0,
      );
    }
    return YinYangPropagation(
      marks: [
        for (var cell = 0; cell < cellCount; cell++)
          if (result.black & (1 << cell) != 0)
            kYinYangBlack
          else if (result.white & (1 << cell) != 0)
            kYinYangWhite
          else
            kYinYangUnknown,
      ],
      consistent: true,
      rounds: result.rounds,
    );
  }

  /// Constraint propagation, no branching. Null on conflict.
  ///
  /// Cheap tier: 2x2 forcing (three of a colour force the fourth to
  /// the other), enclosed unknown components (an unknown region
  /// touching only one colour is that colour), and a connectivity
  /// sanity check (each colour's placed cells must stay connectable
  /// through unknown cells).
  ///
  /// Strong tier, only when the cheap tier stalls: the border-arc rule
  /// (if both colours appear on the perimeter, each colour's perimeter
  /// cells form one arc, so an unknown perimeter cell whose nearest
  /// placed perimeter neighbours on both sides share a colour is that
  /// colour), then connectivity forcing (an unknown cell whose removal
  /// would split a colour's placed cells is forced to that colour).
  ({int black, int white, int rounds})? _propagateMasks(
    int black,
    int white, {
    required bool strong,
  }) {
    var rounds = 0;
    while (true) {
      final unknown = _full & ~(black | white);
      for (final block in _blocks) {
        if (black & block == block || white & block == block) return null;
      }
      for (final placed in [black, white]) {
        if (placed == 0) continue;
        final reach = _flood(placed | unknown, placed & -placed);
        if (placed & ~reach != 0) return null;
      }
      if (unknown == 0) {
        if (_connected(black) && _connected(white)) {
          return (black: black, white: white, rounds: rounds);
        }
        return null;
      }
      var newBlack = black;
      var newWhite = white;
      // 2x2 forcing.
      for (final block in _blocks) {
        final u = unknown & block;
        if (u != 0 && (u & (u - 1)) == 0) {
          if (_popcount(black & block) == 3) {
            newWhite |= u;
          } else if (_popcount(white & block) == 3) {
            newBlack |= u;
          }
        }
      }
      // Enclosed unknown components. A component walled in by one colour
      // cannot hold the other colour, because that colour would be cut
      // off from its placed cells outside. That needs the other colour
      // to have a placed cell at all: with none placed yet, the whole
      // other region may still lie inside the component.
      for (final component in _components(unknown)) {
        final adjacent = _expand(component) & ~component;
        final touchesBlack = adjacent & black != 0;
        final touchesWhite = adjacent & white != 0;
        if (touchesBlack && !touchesWhite && white != 0) {
          newBlack |= component;
        } else if (touchesWhite && !touchesBlack && black != 0) {
          newWhite |= component;
        }
      }
      if (newBlack & newWhite != 0) return null;
      if (newBlack == black && newWhite == white && strong) {
        // Border-arc rule.
        final colours = [
          for (final cell in _perimeter)
            if (black & (1 << cell) != 0)
              kYinYangBlack
            else if (white & (1 << cell) != 0)
              kYinYangWhite
            else
              kYinYangUnknown,
        ];
        if (colours.contains(kYinYangBlack) &&
            colours.contains(kYinYangWhite)) {
          final length = _perimeter.length;
          for (var index = 0; index < length; index++) {
            if (colours[index] != kYinYangUnknown) continue;
            var left = kYinYangUnknown;
            var right = kYinYangUnknown;
            for (var step = 1; step < length; step++) {
              final colour = colours[(index - step) % length];
              if (colour != kYinYangUnknown) {
                left = colour;
                break;
              }
            }
            for (var step = 1; step < length; step++) {
              final colour = colours[(index + step) % length];
              if (colour != kYinYangUnknown) {
                right = colour;
                break;
              }
            }
            if (left == right && left == kYinYangBlack) {
              newBlack |= 1 << _perimeter[index];
            } else if (left == right && left == kYinYangWhite) {
              newWhite |= 1 << _perimeter[index];
            }
          }
        }
        if (newBlack != black || newWhite != white) {
          black = newBlack;
          white = newWhite;
          rounds++;
          continue;
        }
        // Connectivity forcing, one unknown cell at a time.
        var rest = unknown;
        while (rest != 0) {
          final bit = rest & -rest;
          rest &= ~bit;
          for (final (placed, isBlack) in [(black, true), (white, false)]) {
            if (placed == 0) continue;
            final allowed = (placed | unknown) & ~bit;
            final reach = _flood(allowed, placed & -placed);
            if (placed & ~reach != 0) {
              if (isBlack) {
                newBlack |= bit;
              } else {
                newWhite |= bit;
              }
            }
          }
        }
        if (newBlack & newWhite != 0) return null;
      }
      if (newBlack == black && newWhite == white) {
        return (black: black, white: white, rounds: rounds);
      }
      black = newBlack;
      white = newWhite;
      rounds++;
    }
  }

  // ------------------------------------------------------------ exact solver

  /// Every answer the givens allow, counted up to [limit].
  ///
  /// Independent of the strong tier on purpose: cheap propagation plus
  /// branching, so a bug in border-arc or connectivity reasoning
  /// cannot also bless itself here.
  List<List<bool>> exactSolutions(YinYangPuzzle puzzle, {int limit = 2}) {
    var black = 0;
    var white = 0;
    for (var cell = 0; cell < cellCount; cell++) {
      if (puzzle.givens[cell] == kYinYangBlack) black |= 1 << cell;
      if (puzzle.givens[cell] == kYinYangWhite) white |= 1 << cell;
    }
    final solutions = <List<bool>>[];
    _search(black, white, limit, solutions);
    return solutions;
  }

  void _search(int black, int white, int limit, List<List<bool>> solutions) {
    if (solutions.length >= limit) return;
    final result = _propagateMasks(black, white, strong: false);
    if (result == null) return;
    final unknown = _full & ~(result.black | result.white);
    if (unknown == 0) {
      solutions.add([
        for (var cell = 0; cell < cellCount; cell++)
          result.black & (1 << cell) != 0,
      ]);
      return;
    }
    final cell = _branchCell(unknown, result.black | result.white);
    final bit = 1 << cell;
    _search(result.black | bit, result.white, limit, solutions);
    if (solutions.length >= limit) return;
    _search(result.black, result.white | bit, limit, solutions);
  }

  /// Answers the givens allow, counted up to [limit].
  int countSolutions(YinYangPuzzle puzzle, {int limit = 2}) =>
      exactSolutions(puzzle, limit: limit).length;

  /// Exact count over raw masks, for completing a seed during
  /// generation. Strong propagation is allowed here: the dealt board
  /// is re-verified by the cheap-only counter before it ships.
  ({int count, int? solution}) _count(
    int black,
    int white, {
    required int cap,
    Random? rng,
    required bool strong,
  }) {
    var count = 0;
    int? solution;

    void search(int black, int white) {
      if (count >= cap) return;
      final result = _propagateMasks(black, white, strong: strong);
      if (result == null) return;
      final unknown = _full & ~(result.black | result.white);
      if (unknown == 0) {
        count++;
        solution ??= result.black;
        return;
      }
      final cell = _branchCell(unknown, result.black | result.white);
      final bit = 1 << cell;
      final order = [(bit, 0), (0, bit)];
      if (rng != null && rng.nextBool()) {
        final first = order[0];
        order[0] = order[1];
        order[1] = first;
      }
      for (final (addBlack, addWhite) in order) {
        search(result.black | addBlack, result.white | addWhite);
        if (count >= cap) return;
      }
    }

    search(black, white);
    return (count: count, solution: solution);
  }

  /// The unknown cell touching the most placed cells: branching there
  /// fails fastest.
  int _branchCell(int unknown, int placed) {
    var best = -1;
    var bestScore = -1;
    var rest = unknown;
    while (rest != 0) {
      final bit = rest & -rest;
      rest &= ~bit;
      final cell = bit.bitLength - 1;
      final score = _popcount(_neighbourMasks[cell] & placed);
      if (score > bestScore) {
        best = cell;
        bestScore = score;
      }
    }
    return best;
  }

  // ------------------------------------------------------------------- rules

  bool isSolved(YinYangPuzzle puzzle, List<int> marks) =>
      puzzle.isSolvedMarks(marks);

  /// A cell propagation proves, in the player's vocabulary, that the
  /// player has not already marked that way. The caller applies it: an
  /// outline cannot say black or white, and a second hint must move on.
  ({int cell, int value})? hint(YinYangPuzzle puzzle, List<int> marks) {
    final result = propagate(puzzle);
    if (!result.solved) return null;
    for (var cell = 0; cell < puzzle.cellCount; cell++) {
      if (marks[cell] != result.marks[cell]) {
        return (cell: cell, value: result.marks[cell]);
      }
    }
    return null;
  }

  // -------------------------------------------------------------------- masks

  static final List<int> _blocks = [
    for (var row = 0; row < kYinYangRows - 1; row++)
      for (var col = 0; col < kYinYangCols - 1; col++)
        (1 << (row * kYinYangCols + col)) |
            (1 << (row * kYinYangCols + col + 1)) |
            (1 << ((row + 1) * kYinYangCols + col)) |
            (1 << ((row + 1) * kYinYangCols + col + 1)),
  ];

  /// Perimeter cells in cycle order, for the border-arc rule.
  static final List<int> _perimeter = [
    for (var col = 0; col < kYinYangCols; col++) col,
    for (var row = 1; row < kYinYangRows; row++)
      row * kYinYangCols + kYinYangCols - 1,
    for (var col = kYinYangCols - 2; col >= 0; col--)
      (kYinYangRows - 1) * kYinYangCols + col,
    for (var row = kYinYangRows - 2; row >= 1; row--) row * kYinYangCols,
  ];

  static final List<int> _neighbourMasks = [
    for (var row = 0; row < kYinYangRows; row++)
      for (var col = 0; col < kYinYangCols; col++)
        (row > 0 ? 1 << ((row - 1) * kYinYangCols + col) : 0) |
            (row < kYinYangRows - 1
                ? 1 << ((row + 1) * kYinYangCols + col)
                : 0) |
            (col > 0 ? 1 << (row * kYinYangCols + col - 1) : 0) |
            (col < kYinYangCols - 1 ? 1 << (row * kYinYangCols + col + 1) : 0),
  ];

  static final int _notFirstCol = _columnMask(keepFirst: false);
  static final int _notLastCol = _columnMask(keepFirst: true);

  static int _columnMask({required bool keepFirst}) {
    var mask = 0;
    for (var row = 0; row < kYinYangRows; row++) {
      for (var col = 0; col < kYinYangCols; col++) {
        final keep = keepFirst ? col < kYinYangCols - 1 : col > 0;
        if (keep) mask |= 1 << (row * kYinYangCols + col);
      }
    }
    return mask;
  }

  int _expand(int mask) =>
      (((mask & _notLastCol) << 1) |
          ((mask & _notFirstCol) >> 1) |
          (mask << kYinYangCols) |
          (mask >> kYinYangCols)) &
      _full;

  int _flood(int allowed, int seedBit) {
    var seen = seedBit;
    var frontier = seedBit;
    while (frontier != 0) {
      frontier = _expand(frontier) & allowed & ~seen;
      seen |= frontier;
    }
    return seen;
  }

  List<int> _components(int mask) {
    final components = <int>[];
    var rest = mask;
    while (rest != 0) {
      final component = _flood(mask, rest & -rest);
      components.add(component);
      rest &= ~component;
    }
    return components;
  }

  bool _connected(int mask) => mask != 0 && _flood(mask, mask & -mask) == mask;

  int _popcount(int mask) {
    var count = 0;
    var rest = mask;
    while (rest != 0) {
      rest &= rest - 1;
      count++;
    }
    return count;
  }
}
