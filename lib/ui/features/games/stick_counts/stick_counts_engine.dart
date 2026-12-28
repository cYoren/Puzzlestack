import 'dart:math';

/// Stick Counts: lay a stick segment in every white cell.
///
/// This is Sticks, Nikoli Tatebo-Yokobo, under a descriptive name. Black
/// cells are blocks. Every white cell holds a horizontal or vertical
/// segment, and a maximal run of same-direction segments is one stick.
/// Two number meanings share the board, and teaching them apart is the
/// whole cost of the game:
///
/// - a number on a white cell is the length of its stick in cells, and a
///   stick carries at most one number;
/// - a number on a black cell counts stick ends pointing into it. The
///   white neighbour on the left or right counts when horizontal, the
///   neighbour above or below counts when vertical, because that
///   neighbour is then the end of its stick.
///
/// The generator samples blocks and orientations, numbers most sticks and
/// every black cell, then accepts a board only when forced-cell
/// propagation finishes it and an exact counter (propagation plus
/// branching, capped at 2) proves exactly one answer. Clues stay dense on
/// purpose: the stress test found sparse clues fail at 5x5, while the
/// dense configuration (blocks 25 percent, 80 percent of sticks numbered,
/// every block numbered, median 17 clues on 17 white cells) accepted
/// 12.6 percent of attempts with 88.0 percent of unique boards finished
/// by propagation. Rules only, own generator and solvers, no copied code.
enum StickCountsSize {
  small(rows: 5, cols: 5),
  medium(rows: 6, cols: 6),
  large(rows: 7, cols: 7);

  const StickCountsSize({required this.rows, required this.cols});

  final int rows;
  final int cols;

  int get cellCount => rows * cols;
}

/// What the player has laid in a white cell. Three states, three values:
/// unknown is its own state, not a direction. Black cells stay unknown.
const int kStickUnknown = 0;
const int kStickHorizontal = 1;
const int kStickVertical = 2;

/// The mark one tap on [mark] produces: unknown, horizontal, vertical,
/// unknown.
int nextStickMark(int mark) => switch (mark) {
  kStickUnknown => kStickHorizontal,
  kStickHorizontal => kStickVertical,
  _ => kStickUnknown,
};

/// A Stick Counts board: the blocks and clues the player sees, and the one
/// laying of sticks that satisfies them. A missing clue is null, never 0:
/// 0 on a black cell is a real clue that forbids every end pointing in.
class StickCountsPuzzle {
  StickCountsPuzzle({
    required this.size,
    required this.blocks,
    required this.whiteClues,
    required this.blackClues,
    required this.solution,
  }) : assert(blocks.length == size.cellCount),
       assert(whiteClues.length == size.cellCount),
       assert(blackClues.length == size.cellCount),
       assert(solution.length == size.cellCount),
       whiteCells = [
         for (var cell = 0; cell < size.cellCount; cell++)
           if (!blocks[cell]) cell,
       ],
       blockCells = [
         for (var cell = 0; cell < size.cellCount; cell++)
           if (blocks[cell]) cell,
       ];

  final StickCountsSize size;

  /// Per cell: true when the cell is a black block.
  final List<bool> blocks;

  /// Per white cell: the stick length clue, or null. Always null on black
  /// cells in a dealt board.
  final List<int?> whiteClues;

  /// Per black cell: the ends-pointing-in clue, or null. Always null on
  /// white cells in a dealt board, and never null on a dealt black cell:
  /// every block is numbered, which is part of the dense-clue deal.
  final List<int?> blackClues;

  /// Per cell: [kStickHorizontal] or [kStickVertical] on white cells,
  /// [kStickUnknown] on black cells, in the unique answer.
  final List<int> solution;

  final List<int> whiteCells;
  final List<int> blockCells;

  int get rows => size.rows;

  int get cols => size.cols;

  int get cellCount => size.cellCount;

  int get whiteCount => whiteCells.length;

  int get blockCount => blockCells.length;

  int get whiteClueCount => whiteClues.where((clue) => clue != null).length;

  int get blackClueCount => blackClues.where((clue) => clue != null).length;

  int get clueCount => whiteClueCount + blackClueCount;

  bool isBlock(int cell) => blocks[cell];

  int rowOf(int cell) => cell ~/ cols;

  int colOf(int cell) => cell % cols;

  /// The maximal run of same-direction segments through a decided white
  /// [cell] in [marks]: the stick that cell currently belongs to. Empty
  /// when the cell is a block or undecided.
  List<int> stickCells(List<int> marks, int cell) {
    if (blocks[cell] || marks[cell] == kStickUnknown) return const [];
    final value = marks[cell];
    final comp = [cell];
    for (final sign in const [1, -1]) {
      var row = rowOf(cell);
      var col = colOf(cell);
      while (true) {
        if (value == kStickHorizontal) {
          col += sign;
        } else {
          row += sign;
        }
        if (row < 0 || row >= rows || col < 0 || col >= cols) break;
        final other = row * cols + col;
        if (blocks[other] || marks[other] != value) break;
        comp.add(other);
      }
    }
    return comp;
  }

  /// Cells just beyond the two ends of the stick through [cell], in
  /// [marks]. An entry is null when that end runs off the board.
  List<int?> _stickEnds(List<int> marks, int cell) {
    final comp = stickCells(marks, cell);
    if (comp.isEmpty) return const [];
    final value = marks[cell];
    final ends = <int?>[];
    for (final sign in const [1, -1]) {
      var extreme = comp.first;
      for (final other in comp) {
        final along = value == kStickHorizontal ? colOf(other) : rowOf(other);
        final best = value == kStickHorizontal
            ? colOf(extreme)
            : rowOf(extreme);
        if (sign > 0 ? along > best : along < best) extreme = other;
      }
      var row = rowOf(extreme);
      var col = colOf(extreme);
      if (value == kStickHorizontal) {
        col += sign;
      } else {
        row += sign;
      }
      ends.add(
        row < 0 || row >= rows || col < 0 || col >= cols
            ? null
            : row * cols + col,
      );
    }
    return ends;
  }

  bool _endClosed(List<int> marks, int cell, int? end) {
    if (end == null || blocks[end]) return true;
    final opposite = marks[cell] == kStickHorizontal
        ? kStickVertical
        : kStickHorizontal;
    return marks[end] == opposite;
  }

  /// True when the stick through [cell] cannot grow at either end.
  bool isStickClosed(List<int> marks, int cell) {
    final ends = _stickEnds(marks, cell);
    return ends.isNotEmpty && ends.every((end) => _endClosed(marks, cell, end));
  }

  /// Stick ends pointing into the black [cell] among decided neighbours.
  /// The left and right neighbours count when horizontal, the neighbours
  /// above and below when vertical: that neighbour is then the end of
  /// its stick, because the block stops the stick there.
  int endsPointingIn(List<int> marks, int cell) {
    final row = rowOf(cell);
    final col = colOf(cell);
    var count = 0;
    if (col > 0 && !blocks[cell - 1] && marks[cell - 1] == kStickHorizontal) {
      count++;
    }
    if (col + 1 < cols &&
        !blocks[cell + 1] &&
        marks[cell + 1] == kStickHorizontal) {
      count++;
    }
    if (row > 0 &&
        !blocks[cell - cols] &&
        marks[cell - cols] == kStickVertical) {
      count++;
    }
    if (row + 1 < rows &&
        !blocks[cell + cols] &&
        marks[cell + cols] == kStickVertical) {
      count++;
    }
    return count;
  }

  /// White neighbours of a black [cell] the player has not decided yet.
  /// Each one could still turn an end into the block.
  int undecidedNeighbours(List<int> marks, int cell) {
    final row = rowOf(cell);
    final col = colOf(cell);
    var count = 0;
    for (final other in [
      if (col > 0) cell - 1,
      if (col + 1 < cols) cell + 1,
      if (row > 0) cell - cols,
      if (row + 1 < rows) cell + cols,
    ]) {
      if (!blocks[other] && marks[other] == kStickUnknown) count++;
    }
    return count;
  }

  /// True when the player's stick through a white clue cell is closed at
  /// both ends and exactly the clued length. Feedback on the player's own
  /// marks only, so it leaks nothing.
  bool isWhiteClueSatisfied(List<int> marks, int cell) {
    final clue = whiteClues[cell];
    if (clue == null || blocks[cell] || marks[cell] == kStickUnknown) {
      return false;
    }
    return stickCells(marks, cell).length == clue && isStickClosed(marks, cell);
  }

  /// True when every neighbour of a black clue cell is decided and the
  /// ends pointing in match the clue.
  bool isBlackClueSatisfied(List<int> marks, int cell) {
    final clue = blackClues[cell];
    if (clue == null || !blocks[cell]) return false;
    return undecidedNeighbours(marks, cell) == 0 &&
        endsPointingIn(marks, cell) == clue;
  }

  /// True when the player's own marks already break the clue on [cell]:
  /// a stick longer than its white number, two white numbers on one
  /// stick, a closed stick of the wrong length, or a black count that is
  /// already over, or can no longer be reached.
  bool isClueBroken(List<int> marks, int cell) {
    if (blocks[cell]) {
      final clue = blackClues[cell];
      if (clue == null) return false;
      final got = endsPointingIn(marks, cell);
      return got > clue || got + undecidedNeighbours(marks, cell) < clue;
    }
    final clue = whiteClues[cell];
    if (clue == null || marks[cell] == kStickUnknown) return false;
    final comp = stickCells(marks, cell);
    if (comp.length > clue) return true;
    if (comp.where((other) => whiteClues[other] != null).length > 1) {
      return true;
    }
    return isStickClosed(marks, cell) && comp.length != clue;
  }

  /// True when no rule is already broken by the decided cells in [marks].
  ///
  /// Numbered sticks: at most one number, length not over the number,
  /// reachable length at least the number, a closed stick exactly the
  /// number. Reach counts consecutive cells beyond each end that are
  /// white and not decided the other way, including same-direction cells
  /// across a gap, because filling the gap would merge them into this
  /// stick. Black clues: ends already pointing in must not pass the
  /// clue, and ends still possible must be able to reach it.
  ///
  /// With [oneNumberPerStick] false the house rule is dropped and a stick
  /// may carry several numbers, as long as they all equal its length.
  /// That is the bare Tatebo-Yokobo rule; the generator uses it to make
  /// sure a player who solves by the bare rule cannot find a second
  /// answer either.
  bool partialOk(List<int> marks, {bool oneNumberPerStick = true}) {
    final seen = <int>{};
    for (final cell in whiteCells) {
      if (marks[cell] == kStickUnknown || seen.contains(cell)) continue;
      final comp = stickCells(marks, cell);
      seen.addAll(comp);
      final numbers = [
        for (final other in comp)
          if (whiteClues[other] != null) whiteClues[other]!,
      ];
      if (numbers.isEmpty) continue;
      if (numbers.length > 1 &&
          (oneNumberPerStick || numbers.any((n) => n != numbers.first))) {
        return false;
      }
      final length = numbers.first;
      if (comp.length > length) return false;
      final opposite = marks[cell] == kStickHorizontal
          ? kStickVertical
          : kStickHorizontal;
      var reach = comp.length;
      var closed = true;
      final ends = _stickEnds(marks, cell);
      for (var side = 0; side < ends.length; side++) {
        final end = ends[side];
        if (_endClosed(marks, cell, end)) continue;
        closed = false;
        final sign = side == 0 ? 1 : -1;
        var row = rowOf(end!);
        var col = colOf(end);
        while (row >= 0 && row < rows && col >= 0 && col < cols) {
          final other = row * cols + col;
          if (blocks[other] || marks[other] == opposite) break;
          reach++;
          if (marks[cell] == kStickHorizontal) {
            col += sign;
          } else {
            row += sign;
          }
        }
      }
      if (reach < length) return false;
      if (closed && comp.length != length) return false;
    }
    for (final cell in blockCells) {
      final clue = blackClues[cell];
      if (clue == null) continue;
      final got = endsPointingIn(marks, cell);
      if (got > clue) return false;
      if (got + undecidedNeighbours(marks, cell) < clue) return false;
    }
    return true;
  }

  /// True when every white cell is decided and every clue holds: each
  /// stick carries at most one white number and a numbered stick is
  /// exactly that long, and each black number counts the ends pointing
  /// into it.
  ///
  /// Judged by the rule, not by comparing against the stored answer, so
  /// the win test states the game rather than the generator's memory.
  bool isSolvedMarks(List<int> marks) {
    if (marks.length != cellCount) return false;
    for (final cell in whiteCells) {
      if (marks[cell] != kStickHorizontal && marks[cell] != kStickVertical) {
        return false;
      }
    }
    final seen = <int>{};
    for (final cell in whiteCells) {
      if (seen.contains(cell)) continue;
      final comp = stickCells(marks, cell);
      seen.addAll(comp);
      final numbers = [
        for (final other in comp)
          if (whiteClues[other] != null) whiteClues[other]!,
      ];
      if (numbers.length > 1) return false;
      if (numbers.isNotEmpty && numbers.single != comp.length) return false;
    }
    for (final cell in blockCells) {
      final clue = blackClues[cell];
      if (clue != null && endsPointingIn(marks, cell) != clue) return false;
    }
    return true;
  }
}

/// The result of running forced-cell propagation over a clue set.
class StickCountsPropagation {
  const StickCountsPropagation({
    required this.marks,
    required this.consistent,
    required this.rounds,
    required this.whiteCount,
  });

  /// Per cell: [kStickUnknown], [kStickHorizontal] or [kStickVertical]
  /// as proved. Black cells stay unknown.
  final List<int> marks;

  /// False when the clues contradict themselves.
  final bool consistent;

  final int rounds;
  final int whiteCount;

  int get decided => marks.where((mark) => mark != kStickUnknown).length;

  bool get solved => consistent && decided == whiteCount;
}

class StickCountsEngine {
  const StickCountsEngine();

  // --------------------------------------------------------------- generator

  /// One board, or a throw.
  ///
  /// A sampled board is dealt only when both number meanings are visible
  /// on it (at least three white numbers including one of 2 or more, at
  /// least two black numbers including one of 1 or more, so the first
  /// board teaches the difference), forced-cell propagation finishes it
  /// back to the sampled answer, and the exact counter counts exactly
  /// one answer. Anything else is thrown away and resampled rather than
  /// dealt unproved.
  StickCountsPuzzle generate(
    StickCountsSize size, {
    Random? random,
    int attempts = 600,
  }) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final puzzle = _sample(size, rng);
      if (puzzle == null) continue;
      if (!_teachingOk(puzzle)) continue;
      final result = propagate(puzzle);
      if (!result.solved) continue;
      if (!_sameMarks(result.marks, puzzle.solution)) continue;
      final answers = exactSolutions(puzzle, limit: 2);
      if (answers.length != 1) continue;
      if (!_sameMarks(answers.single, puzzle.solution)) continue;
      // The one-number house rule is taught, but Tatebo-Yokobo itself
      // lets a stick carry two equal numbers. A board whose uniqueness
      // leans on the house rule would let a canon player find a second,
      // rejected answer, so it must be unique under the bare rule too.
      if (exactSolutions(puzzle, limit: 2, oneNumberPerStick: false).length !=
          1) {
        continue;
      }
      return puzzle;
    }
    throw StateError(
      'could not build a unique ${size.rows}x${size.cols} Stick Counts '
      'board in $attempts attempts',
    );
  }

  bool _teachingOk(StickCountsPuzzle puzzle) {
    final white = [
      for (final clue in puzzle.whiteClues)
        if (clue != null) clue,
    ];
    final black = [
      for (final clue in puzzle.blackClues)
        if (clue != null) clue,
    ];
    return white.length >= 3 &&
        black.length >= 2 &&
        white.any((clue) => clue >= 2) &&
        black.any((clue) => clue >= 1);
  }

  /// Blocks at 25 percent, orientations biased to continue the run on
  /// the left or above, 80 percent of sticks numbered on one random cell
  /// of the stick, every black cell numbered. Dense clues are the deal:
  /// sparse clues were measured to fail, so no clue is removed here.
  StickCountsPuzzle? _sample(StickCountsSize size, Random rng) {
    final blocks = [
      for (var cell = 0; cell < size.cellCount; cell++) rng.nextDouble() < 0.25,
    ];
    final whiteCount = blocks.where((block) => !block).length;
    if (whiteCount < size.cellCount * 0.55) return null;

    final solution = List<int>.filled(size.cellCount, kStickUnknown);
    for (var cell = 0; cell < size.cellCount; cell++) {
      if (blocks[cell]) continue;
      final row = cell ~/ size.cols;
      final col = cell % size.cols;
      var pHorizontal = 0.5;
      if (col > 0 && solution[cell - 1] == kStickHorizontal) {
        pHorizontal += 0.25;
      }
      if (row > 0 && solution[cell - size.cols] == kStickVertical) {
        pHorizontal -= 0.25;
      }
      solution[cell] = rng.nextDouble() < pHorizontal
          ? kStickHorizontal
          : kStickVertical;
    }

    final whiteClues = List<int?>.filled(size.cellCount, null);
    final blackClues = List<int?>.filled(size.cellCount, null);
    final draft = StickCountsPuzzle(
      size: size,
      blocks: blocks,
      whiteClues: whiteClues,
      blackClues: blackClues,
      solution: solution,
    );
    final seen = <int>{};
    for (final cell in draft.whiteCells) {
      if (seen.contains(cell)) continue;
      final comp = draft.stickCells(solution, cell);
      seen.addAll(comp);
      if (rng.nextDouble() < 0.80) {
        whiteClues[comp[rng.nextInt(comp.length)]] = comp.length;
      }
    }
    for (final cell in draft.blockCells) {
      blackClues[cell] = draft.endsPointingIn(solution, cell);
    }
    return draft;
  }

  bool _sameMarks(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var cell = 0; cell < a.length; cell++) {
      if (a[cell] != b[cell]) return false;
    }
    return true;
  }

  // -------------------------------------------------------------- propagation

  /// Forced-cell propagation over the puzzle's clues, from scratch, or
  /// from [seed] when the exact solver branches.
  ///
  /// A cell is decided when one orientation breaks a local rule given
  /// the cells already decided. No branching: this is the human filter,
  /// and a dealt board must be finished by it, so no guess is needed.
  StickCountsPropagation propagate(
    StickCountsPuzzle puzzle, {
    List<int>? seed,
    bool oneNumberPerStick = true,
  }) {
    final marks = seed == null
        ? List<int>.filled(puzzle.cellCount, kStickUnknown)
        : [...seed];
    var rounds = 0;

    StickCountsPropagation done(bool consistent) => StickCountsPropagation(
      marks: marks,
      consistent: consistent,
      rounds: rounds,
      whiteCount: puzzle.whiteCount,
    );

    while (true) {
      rounds++;
      var changed = false;
      for (final cell in puzzle.whiteCells) {
        if (marks[cell] != kStickUnknown) continue;
        int? viable;
        var viableCount = 0;
        for (final value in const [kStickHorizontal, kStickVertical]) {
          marks[cell] = value;
          if (puzzle.partialOk(marks, oneNumberPerStick: oneNumberPerStick)) {
            viable = value;
            viableCount++;
          }
          marks[cell] = kStickUnknown;
        }
        if (viableCount == 0) return done(false);
        if (viableCount == 1) {
          marks[cell] = viable!;
          changed = true;
        }
      }
      if (!changed) break;
    }
    return done(puzzle.partialOk(marks, oneNumberPerStick: oneNumberPerStick));
  }

  // ------------------------------------------------------------ exact solver

  /// Every answer the clues allow, counted up to [limit].
  ///
  /// Propagation plus branching on the first undecided white cell. The
  /// Python mirror re-checks dealt boards by brute force over every
  /// orientation assignment, so a bug shared by propagation and this
  /// counter cannot bless itself there.
  List<List<int>> exactSolutions(
    StickCountsPuzzle puzzle, {
    int limit = 2,
    bool oneNumberPerStick = true,
  }) {
    final solutions = <List<int>>[];

    void search(List<int> seed) {
      if (solutions.length >= limit) return;
      final result = propagate(
        puzzle,
        seed: seed,
        oneNumberPerStick: oneNumberPerStick,
      );
      if (!result.consistent) return;
      int? unknown;
      for (final cell in puzzle.whiteCells) {
        if (result.marks[cell] == kStickUnknown) {
          unknown = cell;
          break;
        }
      }
      if (unknown == null) {
        solutions.add(result.marks);
        return;
      }
      for (final value in const [kStickHorizontal, kStickVertical]) {
        final next = [...result.marks];
        next[unknown] = value;
        search(next);
        if (solutions.length >= limit) return;
      }
    }

    search(List<int>.filled(puzzle.cellCount, kStickUnknown));
    return solutions;
  }

  /// Answers the clues allow, counted up to [limit].
  int countSolutions(StickCountsPuzzle puzzle, {int limit = 2}) =>
      exactSolutions(puzzle, limit: limit).length;

  // ------------------------------------------------------------------- rules

  bool isSolved(StickCountsPuzzle puzzle, List<int> marks) =>
      puzzle.isSolvedMarks(marks);

  /// A cell propagation proves, in the player's vocabulary, that the
  /// player has not already marked that way. The caller applies it: an
  /// outline cannot say horizontal or vertical, and a second hint must
  /// move on.
  ({int cell, int value})? hint(StickCountsPuzzle puzzle, List<int> marks) {
    final result = propagate(puzzle);
    if (!result.solved) return null;
    for (final cell in puzzle.whiteCells) {
      if (marks[cell] != result.marks[cell]) {
        return (cell: cell, value: result.marks[cell]);
      }
    }
    return null;
  }
}
