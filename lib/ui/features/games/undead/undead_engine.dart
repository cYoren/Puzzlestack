import 'dart:math';

/// Undead: place a ghost, vampire or zombie in every cell that holds no
/// mirror.
///
/// Mirrors are given. Each number outside the grid counts the monsters
/// visible along the sight line that enters there and reflects off the
/// mirrors. A vampire shows only before the first mirror on the line, a
/// ghost only after it, a zombie always. A monster the line passes twice
/// counts twice. Totals per monster type are given. Existing canon (Simon
/// Tatham's Undead, David Millar's Haunted Mirror Maze), rules only, own
/// generator and solvers, no copied code.
///
/// The generator samples a mirror layout and a balanced monster placement,
/// reads every edge clue off it, and deals the board only when human
/// propagation finishes it: exact consistency per sight line and per total,
/// iterated, no branching. That is the basic filter, and it is what the
/// easy and feed sizes use. The hard size uses fewer mirrors, so basic
/// propagation stalls; it is dealt only when basic stalls and one-step
/// lookahead (try a value, propagation contradicts it, so the value is
/// proved impossible) finishes the board. Propagation and lookahead are
/// both sound, so a finished board has exactly one answer. An independent
/// exact solver (basic propagation plus branching, count capped at 2)
/// re-verifies every accepted board anyway.
enum UndeadSize {
  /// Teaching size: 4x4, 4 mirrors, 12 monsters, basic-filtered.
  easy(rows: 4, cols: 4, mirrors: 4, needsTier2: false),

  /// Feed size: 5x5, 10 mirrors, 15 monsters, basic-filtered.
  feed(rows: 5, cols: 5, mirrors: 10, needsTier2: false),

  /// Hard size: 5x5, 8 mirrors, 17 monsters. Fewer mirrors means fewer
  /// reflected segments separating ghosts from vampires, so the board is
  /// harder at the same grid size. Tier 2 filtered, basic rejected.
  hard(rows: 5, cols: 5, mirrors: 8, needsTier2: true);

  const UndeadSize({
    required this.rows,
    required this.cols,
    required this.mirrors,
    required this.needsTier2,
  });

  final int rows;
  final int cols;
  final int mirrors;

  /// True when a dealt board must need the lookahead tier: basic
  /// propagation alone does not finish it, lookahead does.
  final bool needsTier2;

  int get cellCount => rows * cols;

  int get monsterCount => cellCount - mirrors;

  /// Edge clues on all four sides.
  int get edgeClueCount => 2 * (rows + cols);
}

/// What the player has put in a cell. Unknown is its own state: a dealt
/// board must not look decided from the first frame.
const int kUndeadUnknown = 0;
const int kUndeadGhost = 1;
const int kUndeadVampire = 2;
const int kUndeadZombie = 3;

/// What a cell holds before the player touches it.
const int kUndeadNoMirror = 0;

/// A mirror running from bottom-left to top-right.
const int kUndeadSlash = 1;

/// A mirror running from top-left to bottom-right.
const int kUndeadBackslash = 2;

/// The mark one tap on [mark] produces:
/// unknown, ghost, vampire, zombie, unknown.
int nextUndeadMark(int mark) => switch (mark) {
      kUndeadUnknown => kUndeadGhost,
      kUndeadGhost => kUndeadVampire,
      kUndeadVampire => kUndeadZombie,
      _ => kUndeadUnknown,
    };

/// One visit of a sight line to a monster cell. [reflected] is false before
/// the first mirror on the line and true after it. The same cell can appear
/// twice in one line, once in each phase or twice in the same phase.
typedef UndeadVisit = ({int cell, bool reflected});

/// An Undead board: the mirrors, edge clues and totals the player sees, and
/// the one placement that satisfies them.
///
/// [clues] is in entry order: top entries by column, bottom entries by
/// column, left entries by row, right entries by row. [totals] is
/// ghost, vampire, zombie. [solution] holds a monster mark per cell and
/// [kUndeadUnknown] on mirror cells.
class UndeadPuzzle {
  UndeadPuzzle({
    required this.size,
    required this.mirrors,
    required this.clues,
    required this.totals,
    required this.solution,
  })  : lines = UndeadEngine.sightLines(size.rows, size.cols, mirrors).lines,
        assert(mirrors.length == size.cellCount),
        assert(clues.length == size.edgeClueCount),
        assert(totals.length == 3),
        assert(solution.length == size.cellCount);

  final UndeadSize size;

  /// Per cell: [kUndeadNoMirror], [kUndeadSlash] or [kUndeadBackslash].
  final List<int> mirrors;

  /// Per edge entry, in the order documented on the class.
  final List<int> clues;

  /// Monster totals: ghost, vampire, zombie.
  final List<int> totals;

  /// Per cell: the monster in the unique answer, unknown on mirrors.
  final List<int> solution;

  int get rows => size.rows;

  int get cols => size.cols;

  int get cellCount => size.cellCount;

  int get monsterCount => size.monsterCount;

  int get mirrorCount =>
      mirrors.where((mirror) => mirror != kUndeadNoMirror).length;

  int get ghostTotal => totals[0];

  int get vampireTotal => totals[1];

  int get zombieTotal => totals[2];

  bool isMirror(int cell) => mirrors[cell] != kUndeadNoMirror;

  /// The monster cells, in board order.
  List<int> get monsterCells => [
        for (var cell = 0; cell < cellCount; cell++)
          if (!isMirror(cell)) cell,
      ];

  /// Sight lines in clue order, computed once. See
  /// [UndeadEngine.sightLines].
  final List<List<UndeadVisit>> lines;

  /// Monsters visible along [line] in [marks]. A vampire counts only on a
  /// direct visit, a ghost only on a reflected visit, a zombie on every
  /// visit, so a cell visited twice can count twice.
  int visibleCount(List<UndeadVisit> line, List<int> marks) =>
      UndeadEngine.visibleCount(line, marks);

  /// Visible monsters on the sight line for clue [index] in [marks].
  int visibleForClue(List<int> marks, int index) =>
      visibleCount(lines[index], marks);

  /// True when the player's own visible count already matches clue
  /// [index]. Feedback on the player's marks only, so it leaks nothing.
  bool isClueSatisfied(List<int> marks, int index) =>
      visibleForClue(marks, index) == clues[index];

  /// True when the player's own visible count already passes clue [index]:
  /// no completion of the unknown cells can bring it back down.
  bool isClueOver(List<int> marks, int index) =>
      visibleForClue(marks, index) > clues[index];

  /// How many cells hold [mark] in [marks].
  int countMark(List<int> marks, int mark) =>
      marks.where((value) => value == mark).length;

  /// True when every monster cell is decided, the totals match, and every
  /// edge clue counts exactly the monsters visible along its sight line.
  ///
  /// Judged by the rule, not by comparing against the stored answer, so the
  /// win test states the game rather than the generator's memory of it.
  bool isSolvedMarks(List<int> marks) {
    if (marks.length != cellCount) return false;
    for (final cell in monsterCells) {
      if (marks[cell] == kUndeadUnknown) return false;
    }
    if (countMark(marks, kUndeadGhost) != ghostTotal) return false;
    if (countMark(marks, kUndeadVampire) != vampireTotal) return false;
    if (countMark(marks, kUndeadZombie) != zombieTotal) return false;
    final sightLines = lines;
    for (var index = 0; index < clues.length; index++) {
      if (visibleCount(sightLines[index], marks) != clues[index]) {
        return false;
      }
    }
    return true;
  }
}

/// The result of running human-technique propagation over a clue set.
class UndeadPropagation {
  const UndeadPropagation({
    required this.domains,
    required this.consistent,
    required this.rounds,
    required this.tier2Uses,
    required this.monsterCount,
  });

  /// Per cell: a bitmask over ghost (1), vampire (2) and zombie (4) of the
  /// monsters still possible there. Mirror cells hold 0.
  final List<int> domains;

  /// False when the clues contradict themselves.
  final bool consistent;

  final int rounds;

  /// How many values the lookahead tier proved impossible. Zero for a
  /// basic-only run.
  final int tier2Uses;

  final int monsterCount;

  /// Monster cells propagation has decided.
  int get decided => domains
      .where((domain) => domain != 0 && (domain & (domain - 1)) == 0)
      .length;

  bool get solved => consistent && decided == monsterCount;

  /// The proved placement in the player's vocabulary: a decided cell holds
  /// its monster, anything else is unknown.
  List<int> get marks => [
        for (final domain in domains)
          switch (domain) {
            1 => kUndeadGhost,
            2 => kUndeadVampire,
            4 => kUndeadZombie,
            _ => kUndeadUnknown,
          },
      ];
}

class UndeadEngine {
  const UndeadEngine();

  // ------------------------------------------------------------ sight lines

  /// Every sight line, in clue order: top entries by column heading down,
  /// bottom entries by column heading up, left entries by row heading
  /// right, right entries by row heading left.
  ///
  /// A slash mirror turns down to left, left to down, up to right and right
  /// to up. A backslash mirror turns down to right, right to down, up to
  /// left and left to up. The phase flips to reflected at the first mirror
  /// and stays reflected.
  ///
  /// [loops] reports a line that revisits a mirror in the same heading.
  /// A line entering from outside cannot actually loop, because mirror
  /// paths are reversible and the entry heading has a predecessor outside
  /// the grid, but the guard keeps the walk finite whatever layout it is
  /// handed.
  static ({List<List<UndeadVisit>> lines, bool loops}) sightLines(
    int rows,
    int cols,
    List<int> mirrors,
  ) {
    final entries = <({int row, int col, int dr, int dc})>[
      for (var col = 0; col < cols; col++) (row: 0, col: col, dr: 1, dc: 0),
      for (var col = 0; col < cols; col++)
        (row: rows - 1, col: col, dr: -1, dc: 0),
      for (var row = 0; row < rows; row++) (row: row, col: 0, dr: 0, dc: 1),
      for (var row = 0; row < rows; row++)
        (row: row, col: cols - 1, dr: 0, dc: -1),
    ];
    final lines = <List<UndeadVisit>>[];
    var loops = false;
    for (final entry in entries) {
      var row = entry.row;
      var col = entry.col;
      var dr = entry.dr;
      var dc = entry.dc;
      var reflected = false;
      final line = <UndeadVisit>[];
      final seen = <(int, int, int, int)>{};
      while (row >= 0 && row < rows && col >= 0 && col < cols) {
        final cell = row * cols + col;
        final mirror = mirrors[cell];
        if (mirror != kUndeadNoMirror) {
          if (!seen.add((row, col, dr, dc))) {
            loops = true;
            break;
          }
          reflected = true;
          if (mirror == kUndeadSlash) {
            final turn = dr;
            dr = -dc;
            dc = -turn;
          } else {
            final turn = dr;
            dr = dc;
            dc = turn;
          }
        } else {
          line.add((cell: cell, reflected: reflected));
        }
        row += dr;
        col += dc;
      }
      lines.add(line);
    }
    return (lines: lines, loops: loops);
  }

  /// The edge clues a placement produces, in clue order.
  /// Monsters visible along [line] in [marks]: vampires direct only,
  /// ghosts reflected only, zombies on every visit.
  static int visibleCount(List<UndeadVisit> line, List<int> marks) {
    var total = 0;
    for (final visit in line) {
      final mark = marks[visit.cell];
      if (mark == kUndeadZombie ||
          (!visit.reflected && mark == kUndeadVampire) ||
          (visit.reflected && mark == kUndeadGhost)) {
        total++;
      }
    }
    return total;
  }

  static List<int> cluesFor(
    int rows,
    int cols,
    List<int> mirrors,
    List<int> solution,
  ) =>
      [
        for (final line in sightLines(rows, cols, mirrors).lines)
          visibleCount(line, solution),
      ];

  /// Monster totals of a placement: ghost, vampire, zombie.
  static List<int> totalsFor(List<int> solution) => [
        solution.where((mark) => mark == kUndeadGhost).length,
        solution.where((mark) => mark == kUndeadVampire).length,
        solution.where((mark) => mark == kUndeadZombie).length,
      ];

  // --------------------------------------------------------------- generator

  /// One board, or a throw.
  ///
  /// A sampled layout is dealt only when every monster cell sits on some
  /// sight line, the totals are balanced, human propagation finishes the
  /// board at the tier the size promises, and the exact solver counts
  /// exactly one answer, the sampled one. Anything else is thrown away and
  /// resampled rather than dealt unproved.
  UndeadPuzzle generate(
    UndeadSize size, {
    Random? random,
    int attempts = 600,
  }) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final order = [for (var cell = 0; cell < size.cellCount; cell++) cell]
        ..shuffle(rng);
      final mirrors = List<int>.filled(size.cellCount, kUndeadNoMirror);
      for (var i = 0; i < size.mirrors; i++) {
        mirrors[order[i]] = rng.nextBool() ? kUndeadSlash : kUndeadBackslash;
      }
      final sight = sightLines(size.rows, size.cols, mirrors);
      if (sight.loops) continue;
      final visited = <int>{
        for (final line in sight.lines)
          for (final visit in line) visit.cell,
      };
      final cells = [
        for (var cell = 0; cell < size.cellCount; cell++)
          if (mirrors[cell] == kUndeadNoMirror) cell,
      ];
      if (visited.length != cells.length) continue;

      final n = cells.length;
      final totals = [n ~/ 3, n ~/ 3, n - 2 * (n ~/ 3)]..shuffle(rng);
      final bag = <int>[
        for (var i = 0; i < totals[0]; i++) kUndeadGhost,
        for (var i = 0; i < totals[1]; i++) kUndeadVampire,
        for (var i = 0; i < totals[2]; i++) kUndeadZombie,
      ]..shuffle(rng);
      final solution = List<int>.filled(size.cellCount, kUndeadUnknown);
      for (var i = 0; i < cells.length; i++) {
        solution[cells[i]] = bag[i];
      }
      final clues = cluesFor(size.rows, size.cols, mirrors, solution);
      final puzzle = UndeadPuzzle(
        size: size,
        mirrors: mirrors,
        clues: clues,
        totals: totals,
        solution: solution,
      );

      final basic = propagate(puzzle);
      if (!basic.consistent) continue;
      if (size.needsTier2) {
        // Hard means basic reasoning stalls: a basic-solved sample is a
        // feed board wearing the hard label, so it is not dealt here.
        if (basic.solved) continue;
        if (!propagate(puzzle, tier2: true).solved) continue;
      } else if (!basic.solved) {
        continue;
      }

      final answers = exactSolutions(puzzle, limit: 2);
      if (answers.length != 1) continue;
      if (!_sameMarks(answers.single, solution)) continue;
      return puzzle;
    }
    throw StateError(
      'could not build a unique ${size.rows}x${size.cols} Undead board '
      'with ${size.mirrors} mirrors in $attempts attempts',
    );
  }

  bool _sameMarks(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var cell = 0; cell < a.length; cell++) {
      if (a[cell] != b[cell]) return false;
    }
    return true;
  }

  // -------------------------------------------------------------- propagation

  /// Human propagation over the puzzle's clues, from scratch.
  ///
  /// Basic tier: exact consistency per sight line and per total, iterated.
  /// For one sight line, a monster type stays possible in a cell only when
  /// some assignment of the other cells on the line makes the visible
  /// count come out at the clue; that is line-by-line reasoning made exact,
  /// with no branching across lines. With [tier2] true, a stalled board
  /// also gets one-step lookahead: a value that propagation contradicts is
  /// proved impossible and removed. No deeper search either way.
  UndeadPropagation propagate(UndeadPuzzle puzzle, {bool tier2 = false}) {
    final problem = _UndeadProblem(puzzle);
    return tier2 ? problem.solveTier2() : problem.solveBasic();
  }

  /// True when basic propagation alone finishes the board.
  bool isBasicOnly(UndeadPuzzle puzzle) => propagate(puzzle).solved;

  // ------------------------------------------------------------ exact solver

  /// Every placement the clues and totals allow, counted up to [limit],
  /// in the player's vocabulary.
  ///
  /// Independent of the lookahead tier on purpose: basic propagation plus
  /// branching, so a bug in lookahead reasoning cannot also bless itself
  /// here.
  List<List<int>> exactSolutions(UndeadPuzzle puzzle, {int limit = 2}) {
    final problem = _UndeadProblem(puzzle);
    final solutions = <List<int>>[];

    void search(List<int> seed) {
      if (solutions.length >= limit) return;
      final result = problem.propagateDomains(seed);
      if (result == null) return;
      final domains = result.domains;
      var branch = -1;
      var branchSize = 4;
      for (final cell in problem.cells) {
        final size = _domainSize(domains[cell]);
        if (size > 1 && size < branchSize) {
          branch = cell;
          branchSize = size;
        }
      }
      if (branch < 0) {
        solutions.add(_marksOf(domains));
        return;
      }
      for (var type = 0; type < 3; type++) {
        if (domains[branch] & (1 << type) == 0) continue;
        final next = [...domains];
        next[branch] = 1 << type;
        search(next);
        if (solutions.length >= limit) return;
      }
    }

    search(problem.baseDomains);
    return solutions;
  }

  /// Answers the clues and totals allow, counted up to [limit].
  int countSolutions(UndeadPuzzle puzzle, {int limit = 2}) =>
      exactSolutions(puzzle, limit: limit).length;

  // ------------------------------------------------------------------- rules

  bool isSolved(UndeadPuzzle puzzle, List<int> marks) =>
      puzzle.isSolvedMarks(marks);

  /// A cell propagation proves, in the player's vocabulary, that the player
  /// has not already marked that way. The caller applies it: an outline
  /// cannot say ghost, vampire or zombie, and a second hint must move on.
  ///
  /// The proof is the same propagation the generator filtered on, basic for
  /// easy and feed, basic plus one-step lookahead for hard, run from the
  /// clues alone. It never reads the stored answer, so a hint cannot
  /// disagree with the one answer a dealt board has, and it corrects a
  /// wrong mark instead of building on it.
  ({int cell, int value})? hint(UndeadPuzzle puzzle, List<int> marks) {
    final result = propagate(puzzle, tier2: true);
    if (!result.solved) return null;
    final proved = result.marks;
    for (final cell in puzzle.monsterCells) {
      if (marks[cell] != proved[cell]) {
        return (cell: cell, value: proved[cell]);
      }
    }
    return null;
  }
}

int _domainSize(int domain) =>
    (domain & 1) + ((domain >> 1) & 1) + ((domain >> 2) & 1);

List<int> _marksOf(List<int> domains) => [
      for (final domain in domains)
        switch (domain) {
          1 => kUndeadGhost,
          2 => kUndeadVampire,
          4 => kUndeadZombie,
          _ => kUndeadUnknown,
        },
    ];

/// One sight line as a counting constraint: the clue, and per visited cell
/// how much each monster type contributes, ghost, vampire, zombie. A cell
/// visited direct and reflected contributes ghost 1, vampire 1, zombie 2.
typedef _LineConstraint = ({
  int target,
  List<({int cell, List<int> contrib})> items,
});

/// The constraint problem behind one puzzle, built once so the lookahead
/// tier can run propagation many times without rebuilding sight lines.
class _UndeadProblem {
  _UndeadProblem(this.puzzle)
      : cells = puzzle.monsterCells,
        constraints = _buildConstraints(puzzle);

  final UndeadPuzzle puzzle;
  final List<int> cells;
  final List<_LineConstraint> constraints;

  static List<_LineConstraint> _buildConstraints(UndeadPuzzle puzzle) {
    final lines = puzzle.lines;
    return [
      for (var index = 0; index < lines.length; index++)
        (
          target: puzzle.clues[index],
          items: _itemsOf(lines[index]),
        ),
    ];
  }

  static List<({int cell, List<int> contrib})> _itemsOf(
    List<UndeadVisit> line,
  ) {
    final direct = <int, int>{};
    final reflected = <int, int>{};
    for (final visit in line) {
      final counts = visit.reflected ? reflected : direct;
      counts[visit.cell] = (counts[visit.cell] ?? 0) + 1;
    }
    final visited = {...direct.keys, ...reflected.keys}.toList()..sort();
    return [
      for (final cell in visited)
        (
          cell: cell,
          contrib: [
            reflected[cell] ?? 0,
            direct[cell] ?? 0,
            (direct[cell] ?? 0) + (reflected[cell] ?? 0),
          ],
        ),
    ];
  }

  List<int> get baseDomains => [
        for (var cell = 0; cell < puzzle.cellCount; cell++)
          puzzle.isMirror(cell) ? 0 : 7,
      ];

  UndeadPropagation _result(
    List<int>? domains,
    int rounds,
    int tier2Uses,
  ) =>
      UndeadPropagation(
        domains: domains ?? baseDomains,
        consistent: domains != null,
        rounds: rounds,
        tier2Uses: tier2Uses,
        monsterCount: puzzle.monsterCount,
      );

  UndeadPropagation solveBasic() {
    final result = propagateDomains(baseDomains);
    return _result(result?.domains, result?.rounds ?? 0, 0);
  }

  /// Basic propagation, then one-step lookahead until the board is decided
  /// or no single value can be proved impossible.
  UndeadPropagation solveTier2() {
    final first = propagateDomains(baseDomains);
    if (first == null) return _result(null, 0, 0);
    var domains = first.domains;
    var rounds = first.rounds;
    var uses = 0;
    while (true) {
      final candidates = [
        for (final cell in cells)
          if (_domainSize(domains[cell]) > 1) cell,
      ]..sort(
          (a, b) => _domainSize(domains[a]).compareTo(_domainSize(domains[b])),
        );
      if (candidates.isEmpty) return _result(domains, rounds, uses);
      var progressed = false;
      for (final cell in candidates) {
        for (var type = 0; type < 3; type++) {
          if (domains[cell] & (1 << type) == 0) continue;
          final trial = [...domains];
          trial[cell] = 1 << type;
          if (propagateDomains(trial) != null) continue;
          // Propagation contradicts this value, so it is proved impossible.
          domains = [...domains];
          domains[cell] &= ~(1 << type);
          uses++;
          progressed = true;
          final next = propagateDomains(domains);
          if (next == null) return _result(null, rounds, uses);
          domains = next.domains;
          rounds += next.rounds;
          break;
        }
        if (progressed) break;
      }
      if (!progressed) return _result(domains, rounds, uses);
    }
  }

  /// Exact consistency per sight line and per total, iterated to a fixed
  /// point. Returns null on contradiction.
  ///
  /// For a sight line, suffix and prefix bitmasks hold the visible counts
  /// the cells after and before each item can still make. A type survives
  /// in a cell only when some prefix count plus its contribution plus some
  /// suffix count lands exactly on the clue. Totals have a closed form: if
  /// the forced cells of a type already reach its total, no other cell
  /// holds it; if the possible cells only just reach the total, every one
  /// of them holds it.
  ({List<int> domains, int rounds})? propagateDomains(List<int> seed) {
    final domains = [...seed];
    var rounds = 0;
    while (true) {
      rounds++;
      var changed = false;
      for (final constraint in constraints) {
        final items = constraint.items;
        final suffix = List<int>.filled(items.length + 1, 1);
        for (var i = items.length - 1; i >= 0; i--) {
          var bits = 0;
          for (var type = 0; type < 3; type++) {
            if (domains[items[i].cell] & (1 << type) != 0) {
              bits |= suffix[i + 1] << items[i].contrib[type];
            }
          }
          suffix[i] = bits;
        }
        if (suffix[0] & (1 << constraint.target) == 0) return null;
        var prefix = 1;
        for (var i = 0; i < items.length; i++) {
          final cell = items[i].cell;
          var keep = 0;
          for (var type = 0; type < 3; type++) {
            if (domains[cell] & (1 << type) == 0) continue;
            final need = constraint.target - items[i].contrib[type];
            var possible = false;
            var before = 0;
            var prefixBits = prefix;
            while (prefixBits != 0) {
              if (prefixBits & 1 != 0 &&
                  need - before >= 0 &&
                  suffix[i + 1] & (1 << (need - before)) != 0) {
                possible = true;
                break;
              }
              prefixBits >>= 1;
              before++;
            }
            if (possible) keep |= 1 << type;
          }
          if (keep == 0) return null;
          if (keep != domains[cell]) {
            domains[cell] = keep;
            changed = true;
          }
          var bits = 0;
          for (var type = 0; type < 3; type++) {
            if (domains[cell] & (1 << type) != 0) {
              bits |= prefix << items[i].contrib[type];
            }
          }
          prefix = bits;
        }
      }
      for (var type = 0; type < 3; type++) {
        final bit = 1 << type;
        final forced = [
          for (final cell in cells)
            if (domains[cell] == bit) cell,
        ];
        final possible = [
          for (final cell in cells)
            if (domains[cell] & bit != 0) cell,
        ];
        if (forced.length > puzzle.totals[type] ||
            possible.length < puzzle.totals[type]) {
          return null;
        }
        if (forced.length == puzzle.totals[type]) {
          for (final cell in possible) {
            if (domains[cell] == bit) continue;
            domains[cell] &= ~bit;
            changed = true;
            if (domains[cell] == 0) return null;
          }
        } else if (possible.length == puzzle.totals[type]) {
          for (final cell in possible) {
            if (domains[cell] == bit) continue;
            domains[cell] = bit;
            changed = true;
          }
        }
      }
      if (!changed) return (domains: domains, rounds: rounds);
    }
  }
}
