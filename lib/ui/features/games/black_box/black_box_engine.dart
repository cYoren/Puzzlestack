import 'dart:math';

/// Black Box: fire beams in, find the hidden balls.
///
/// Existing canon (Simon Tatham's Portable Puzzle Collection), not
/// original. Rules only, own simulator, generator and solvers, no copied
/// code.
///
/// Physics, one beam at a time from a perimeter entry point:
/// - a ball directly ahead absorbs the beam (a hit);
/// - a ball diagonally ahead on one side bends the beam 90 degrees away
///   from it, without the beam ever touching it;
/// - balls diagonally ahead on both sides reverse the beam (reflection);
/// - a ball beside the entry cell sends the beam straight back out the
///   same point (reflection at the door);
/// - otherwise the beam exits at some other perimeter point, and the two
///   points are a pair.
///
/// Entry points are numbered clockwise from the top: top row left to
/// right, right column top to bottom, bottom row left to right, left
/// column top to bottom. An outcome code is the exit entry index, or
/// [BlackBoxPuzzle.hitCode] for a hit. A reflection is an exit code equal
/// to its own entry, so no separate code is needed. Exhaustive checking
/// in the shed found no looping beam at any shipped size, so there is no
/// loop outcome to draw.
///
/// Fairness is a generator filter, not a player problem: a board is dealt
/// only when its full beam signature (every entry point) belongs to
/// exactly one placement of the ball count. Ambiguous placements exist
/// (about 5 percent at 5x5 with 4 balls) and are rejected, never dealt.
/// There is no beam cap: firing every entry point is legal and simply
/// scores bronze, so brute force defeats itself without ever making the
/// board unwinnable. Submitting answers right or wrong only, never how
/// many balls are correct: a correct count would turn the endgame into a
/// guessing oracle.
enum BlackBoxMode {
  /// Teaching stage 1: one visible ball on 4x4, scripted beams showing a
  /// straight miss, a hit and a bend, path drawn.
  teachingVisibleOne(rows: 4, cols: 4, ballCount: 1, ballsVisible: true),

  /// Teaching stage 2: two visible balls on 4x4, scripted beams showing
  /// both reflections, path drawn.
  teachingVisibleTwo(rows: 4, cols: 4, ballCount: 2, ballsVisible: true),

  /// Teaching stage 3: hidden 4x4 with 2 balls, real rules. This config
  /// is 100 percent unique exhaustive, so a first win is fast.
  teachingHidden(rows: 4, cols: 4, ballCount: 2, ballsVisible: false),

  /// Feed easy card.
  easy(rows: 5, cols: 5, ballCount: 3, ballsVisible: false),

  /// Feed standard card, after teaching.
  standard(rows: 5, cols: 5, ballCount: 4, ballsVisible: false);

  const BlackBoxMode({
    required this.rows,
    required this.cols,
    required this.ballCount,
    required this.ballsVisible,
  });

  final int rows;
  final int cols;
  final int ballCount;

  /// True only in the two scripted teaching stages. In real play the
  /// balls are hidden and only entry and exit markers show.
  final bool ballsVisible;

  int get cellCount => rows * cols;

  int get entryCount => 2 * (rows + cols);

  bool get isTeaching => this != easy && this != standard;

  /// The next teaching stage, or null once teaching is done. Finishing
  /// the hidden teaching board deals the easy card.
  BlackBoxMode? get nextTeaching => switch (this) {
        teachingVisibleOne => teachingVisibleTwo,
        teachingVisibleTwo => teachingHidden,
        teachingHidden => easy,
        easy => null,
        standard => null,
      };
}

/// What the player has done to a cell. Three states, three values:
/// unknown is not empty, or a dealt board would look decided at once.
const int kBlackBoxUnknown = 0;
const int kBlackBoxBall = 1;
const int kBlackBoxEmpty = 2;

/// The mark one tap on [mark] produces: unknown, ball, known-empty dot,
/// unknown.
int nextBlackBoxMark(int mark) => switch (mark) {
      kBlackBoxUnknown => kBlackBoxBall,
      kBlackBoxBall => kBlackBoxEmpty,
      _ => kBlackBoxUnknown,
    };

/// How a fired beam ended.
enum BlackBoxOutcomeKind { exit, hit, reflection }

/// One fired beam: where it went in, and the outcome code it produced.
class BlackBoxBeam {
  const BlackBoxBeam({required this.entry, required this.outcome});

  final int entry;

  /// Exit entry index, or the puzzle hit code.
  final int outcome;

  BlackBoxOutcomeKind kindFor(BlackBoxPuzzle puzzle) {
    if (outcome == puzzle.hitCode) return BlackBoxOutcomeKind.hit;
    if (outcome == entry) return BlackBoxOutcomeKind.reflection;
    return BlackBoxOutcomeKind.exit;
  }

  /// The paired exit point, or null for a hit. A reflection pairs with
  /// itself.
  int? exitEntryFor(BlackBoxPuzzle puzzle) =>
      outcome == puzzle.hitCode ? null : outcome;
}

/// Score bands. No hard cap, so the score is the only pressure: gold at
/// 8 effective beams or fewer, silver at 11 or fewer, bronze for
/// finishing. A wrong submit adds one effective beam, so guessing costs
/// score without ever locking the board.
enum BlackBoxScore { gold, silver, bronze }

BlackBoxScore blackBoxScoreFor(int effectiveBeams) {
  if (effectiveBeams <= 8) return BlackBoxScore.gold;
  if (effectiveBeams <= 11) return BlackBoxScore.silver;
  return BlackBoxScore.bronze;
}

/// A Black Box board: the hidden balls, and the full beam signature they
/// produce. The signature is derived from the balls, never stored
/// separately, so the two can never disagree.
class BlackBoxPuzzle {
  BlackBoxPuzzle({required this.mode, required List<int> balls})
      : balls = List<int>.unmodifiable([...balls]..sort()),
        assert(balls.length == mode.ballCount),
        assert(balls.toSet().length == balls.length),
        assert(balls.every((cell) => cell >= 0 && cell < mode.cellCount)) {
    signature = List<int>.unmodifiable([
      for (var entry = 0; entry < entryCount; entry++)
        BlackBoxEngine.simulate(rows, cols, ballSet, entry).outcome,
    ]);
  }

  final BlackBoxMode mode;

  /// Hidden ball cells, sorted. Cell index is row * cols + col.
  final List<int> balls;

  /// Outcome code per entry point, in entry order.
  late final List<int> signature;

  int get rows => mode.rows;

  int get cols => mode.cols;

  int get ballCount => mode.ballCount;

  int get cellCount => mode.cellCount;

  int get entryCount => mode.entryCount;

  /// Outcome code for a beam absorbed by a ball.
  int get hitCode => entryCount;

  Set<int> get ballSet => balls.toSet();

  bool isBall(int cell) => balls.contains(cell);

  /// Entry points whose beam is absorbed.
  int get hitCount => signature.where((code) => code == hitCode).length;

  /// Entry points whose beam comes straight back out.
  int get reflectionCount => [
        for (var entry = 0; entry < entryCount; entry++)
          if (signature[entry] == entry) entry,
      ].length;

  /// The outcome of firing [entry] at this board.
  int outcomeFor(int entry) => signature[entry];

  /// True only when the player's ball marks are exactly the hidden balls.
  /// This is the whole submit answer: right or wrong, never a count.
  bool isCorrectMarks(List<int> marks) {
    if (marks.length != cellCount) return false;
    var marked = 0;
    for (var cell = 0; cell < cellCount; cell++) {
      if (marks[cell] != kBlackBoxBall) continue;
      marked++;
      if (!isBall(cell)) return false;
    }
    return marked == ballCount;
  }
}

/// The result of walking one beam: its outcome code and the path it took,
/// in grid coordinates where cell (row, col) has centre (row, col) and a
/// point just outside the board is one step beyond the edge. The path is
/// drawn only while teaching; in real play it would give the game away.
class BlackBoxTrace {
  const BlackBoxTrace({required this.outcome, required this.path});

  final int outcome;
  final List<({double row, double col})> path;
}

class BlackBoxEngine {
  const BlackBoxEngine();

  // ---------------------------------------------------------------- physics

  /// Entry point [entry] as a start position just outside the board and a
  /// direction: top row left to right, right column top to bottom,
  /// bottom row left to right, left column top to bottom.
  static ({int row, int col, int dr, int dc}) entryStart(
    int rows,
    int cols,
    int entry,
  ) {
    if (entry < cols) return (row: -1, col: entry, dr: 1, dc: 0);
    if (entry < cols + rows) {
      return (row: entry - cols, col: cols, dr: 0, dc: -1);
    }
    if (entry < 2 * cols + rows) {
      return (row: rows, col: entry - cols - rows, dr: -1, dc: 0);
    }
    return (row: entry - 2 * cols - rows, col: -1, dr: 0, dc: 1);
  }

  /// The entry index of a point just outside the board.
  static int exitIndex(int rows, int cols, int row, int col) {
    if (row == -1) return col;
    if (col == cols) return cols + row;
    if (row == rows) return 2 * cols + col;
    return 2 * cols + rows + row;
  }

  /// Walks one beam through [balls] on a rows by cols board.
  ///
  /// The bend and the reflection turn at the edge midpoint in front of
  /// the beam, not inside the next cell: the beam never enters a cell
  /// with a ball diagonally ahead of it, which is exactly the idea the
  /// teaching stages draw.
  static BlackBoxTrace simulate(
    int rows,
    int cols,
    Set<int> balls,
    int entry,
  ) {
    final start = entryStart(rows, cols, entry);
    var row = start.row;
    var col = start.col;
    var dr = start.dr;
    var dc = start.dc;
    final path = <({double row, double col})>[
      (row: row.toDouble(), col: col.toDouble()),
    ];
    final seen = <(int, int, int, int)>{};

    bool ballAt(int r, int c) =>
        r >= 0 && r < rows && c >= 0 && c < cols && balls.contains(r * cols + c);

    for (var step = 0; step < 500; step++) {
      if (!seen.add((row, col, dr, dc))) {
        // No looping beam exists at any shipped size (exhaustive in the
        // shed). This guard only keeps a future size from hanging.
        return BlackBoxTrace(outcome: 2 * (rows + cols), path: path);
      }
      final nr = row + dr;
      final nc = col + dc;
      if (nr < 0 || nr >= rows || nc < 0 || nc >= cols) {
        path.add((row: nr.toDouble(), col: nc.toDouble()));
        return BlackBoxTrace(
          outcome: exitIndex(rows, cols, nr, nc),
          path: path,
        );
      }
      if (ballAt(nr, nc)) {
        path.add((row: nr.toDouble(), col: nc.toDouble()));
        return BlackBoxTrace(outcome: 2 * (rows + cols), path: path);
      }
      // Perpendicular direction; the two cells diagonally ahead.
      final pr = dc;
      final pc = dr;
      final a = ballAt(nr + pr, nc + pc);
      final b = ballAt(nr - pr, nc - pc);
      final outside = row < 0 || row >= rows || col < 0 || col >= cols;
      if (a || b) {
        // Turn at the edge midpoint in front of the beam.
        path.add((row: (row + nr) / 2, col: (col + nc) / 2));
        if (outside) {
          // A ball beside the entry cell: straight back out.
          path.add((row: row.toDouble(), col: col.toDouble()));
          return BlackBoxTrace(outcome: entry, path: path);
        }
        if (a && b) {
          dr = -dr;
          dc = -dc;
        } else if (a) {
          dr = -pr;
          dc = -pc;
        } else {
          dr = pr;
          dc = pc;
        }
      } else {
        row = nr;
        col = nc;
        path.add((row: row.toDouble(), col: col.toDouble()));
      }
    }
    return BlackBoxTrace(outcome: 2 * (rows + cols), path: path);
  }

  /// The path of firing [entry] at [puzzle], for the teaching stages.
  BlackBoxTrace trace(BlackBoxPuzzle puzzle, int entry) =>
      simulate(puzzle.rows, puzzle.cols, puzzle.ballSet, entry);

  // --------------------------------------------------------------- teaching

  /// The scripted board for a teaching stage. Fixed, so every player sees
  /// the same three lessons in the same order.
  BlackBoxPuzzle teachingPuzzle(BlackBoxMode mode) => switch (mode) {
        // One visible ball at row 2, column 3 (1-based).
        BlackBoxMode.teachingVisibleOne =>
          BlackBoxPuzzle(mode: mode, balls: const [1 * 4 + 2]),
        // Two visible balls in column 2, rows 1 and 3 (1-based): they
        // corner a beam along row 2, and the top one sits beside the
        // top-left entry cell.
        BlackBoxMode.teachingVisibleTwo =>
          BlackBoxPuzzle(mode: mode, balls: const [0 * 4 + 1, 2 * 4 + 1]),
        // Hidden, real rules, unique exhaustive.
        BlackBoxMode.teachingHidden =>
          BlackBoxPuzzle(mode: mode, balls: const [1 * 4 + 1, 2 * 4 + 3]),
        BlackBoxMode.easy || BlackBoxMode.standard =>
          throw ArgumentError('not a teaching mode: $mode'),
      };

  /// Entry points the scripted stages ask for, in order. Stage 1: a
  /// straight miss, a hit, a bend. Stage 2: the double-diagonal
  /// reflection, then the door reflection. Empty outside the visible
  /// stages, where the player fires freely.
  List<int> teachingSequence(BlackBoxMode mode) => switch (mode) {
        BlackBoxMode.teachingVisibleOne => const [0, 2, 1],
        BlackBoxMode.teachingVisibleTwo => const [13, 0],
        _ => const [],
      };

  // -------------------------------------------------------------- generator

  /// One board, or a throw.
  ///
  /// A placement is accepted only when its full signature is unique (no
  /// other placement of the same ball count produces it), at least 2
  /// entry points hit and at least 1 reflects (so the board has
  /// information to find), and an information-greedy solver needs a
  /// reasonable number of beams: 4 to 6 at 3 balls, 5 to 9 at 4 balls.
  /// Anything else is rejected and resampled rather than dealt unfair.
  /// Acceptance is roughly 85 percent of candidates at 5x5 with 4 balls,
  /// so generation cost is a non-issue once the signature table exists.
  BlackBoxPuzzle generate(
    BlackBoxMode mode, {
    Random? random,
    int attempts = 200,
  }) {
    if (mode.ballsVisible) {
      throw ArgumentError('visible teaching boards are scripted: $mode');
    }
    final rng = random ?? Random();
    final (minRays, maxRays) = switch (mode) {
      BlackBoxMode.easy => (4, 6),
      BlackBoxMode.standard => (5, 9),
      _ => (1, mode.entryCount),
    };
    for (var attempt = 0; attempt < attempts; attempt++) {
      final cells = [for (var cell = 0; cell < mode.cellCount; cell++) cell]
        ..shuffle(rng);
      final puzzle =
          BlackBoxPuzzle(mode: mode, balls: cells.take(mode.ballCount).toList());
      if (puzzle.hitCount < 2 || puzzle.reflectionCount < 1) continue;
      if (!isUnique(puzzle)) continue;
      final rays = infoGreedyRays(puzzle);
      if (rays < minRays || rays > maxRays) continue;
      return puzzle;
    }
    throw StateError(
      'could not build a unique ${mode.rows}x${mode.cols} Black Box '
      'board with ${mode.ballCount} balls in $attempts attempts',
    );
  }

  // ------------------------------------------------- placements and solving

  /// Every placement of the mode ball count, as sorted cell lists, with
  /// its full signature. Built once per mode and cached: 12,650
  /// placements at 5x5 with 4 balls. Uniqueness, the information solver
  /// and the hint all read this one table, so they cannot disagree about
  /// what a placement does.
  static final Map<BlackBoxMode, List<({List<int> cells, List<int> signature})>>
      _tables = {};

  List<({List<int> cells, List<int> signature})> _table(BlackBoxMode mode) {
    return _tables.putIfAbsent(mode, () {
      final table = <({List<int> cells, List<int> signature})>[];
      for (final cells in _combinations(mode.cellCount, mode.ballCount)) {
        final balls = cells.toSet();
        table.add((
          cells: cells,
          signature: [
            for (var entry = 0; entry < mode.entryCount; entry++)
              simulate(mode.rows, mode.cols, balls, entry).outcome,
          ],
        ));
      }
      return table;
    });
  }

  Iterable<List<int>> _combinations(int n, int k) sync* {
    final current = <int>[];
    Iterable<List<int>> pick(int start) sync* {
      if (current.length == k) {
        yield [...current];
        return;
      }
      for (var cell = start; cell <= n - (k - current.length); cell++) {
        current.add(cell);
        yield* pick(cell + 1);
        current.removeLast();
      }
    }

    yield* pick(0);
  }

  bool _sameSignature(List<int> a, List<int> b) {
    for (var entry = 0; entry < a.length; entry++) {
      if (a[entry] != b[entry]) return false;
    }
    return true;
  }

  /// How many placements of the ball count produce [signature], counted
  /// up to [limit]. A dealt board must count exactly 1.
  int countSignatureMatches(
    BlackBoxMode mode,
    List<int> signature, {
    int limit = 2,
  }) {
    var count = 0;
    for (final row in _table(mode)) {
      if (_sameSignature(row.signature, signature)) {
        count++;
        if (count >= limit) return count;
      }
    }
    return count;
  }

  /// True when no other placement produces this board signature.
  bool isUnique(BlackBoxPuzzle puzzle) =>
      countSignatureMatches(puzzle.mode, puzzle.signature, limit: 2) == 1;

  /// Placements still consistent with the beams fired so far. This is
  /// the honest state of knowledge: the hint reads it, and nothing else
  /// about the hidden balls is consulted.
  List<List<int>> candidates(
    BlackBoxPuzzle puzzle,
    List<BlackBoxBeam> beams,
  ) {
    return [
      for (final row in _table(puzzle.mode))
        if (beams.every((beam) => row.signature[beam.entry] == beam.outcome))
          row.cells,
    ];
  }

  /// Beams an information-greedy solver needs to identify this board: at
  /// each step it fires the entry point minimising the expected number
  /// of remaining candidates, without peeking at the outcome. Stronger
  /// than a human, so it bands difficulty, it does not set a cap.
  int infoGreedyRays(BlackBoxPuzzle puzzle) {
    final table = _table(puzzle.mode);
    var alive = [for (var i = 0; i < table.length; i++) i];
    final used = List<bool>.filled(puzzle.entryCount, false);
    var rays = 0;
    while (alive.length > 1) {
      var bestEntry = -1;
      var bestScore = double.infinity;
      for (var entry = 0; entry < puzzle.entryCount; entry++) {
        if (used[entry]) continue;
        final counts = <int, int>{};
        for (final i in alive) {
          final outcome = table[i].signature[entry];
          counts[outcome] = (counts[outcome] ?? 0) + 1;
        }
        var score = 0.0;
        for (final count in counts.values) {
          score += count * count;
        }
        score /= alive.length;
        if (score < bestScore) {
          bestScore = score;
          bestEntry = entry;
        }
      }
      if (bestEntry < 0) break;
      used[bestEntry] = true;
      final outcome = puzzle.signature[bestEntry];
      alive = [
        for (final i in alive)
          if (table[i].signature[bestEntry] == outcome) i,
      ];
      rays++;
    }
    return rays;
  }

  // ------------------------------------------------------------------- rules

  /// A ball the fired beams have proved, that the player has not already
  /// marked as a ball. Proved means every placement consistent with the
  /// fired beams holds a ball there, so the hint never guesses and never
  /// reads the answer directly. Null when the beams fired so far prove
  /// no new ball: fire another beam first. The caller applies the mark:
  /// an outline cannot say ball, and a second hint must move on.
  int? hint(
    BlackBoxPuzzle puzzle,
    List<int> marks,
    List<BlackBoxBeam> beams,
  ) {
    final alive = candidates(puzzle, beams);
    if (alive.isEmpty) return null;
    for (var cell = 0; cell < puzzle.cellCount; cell++) {
      if (marks[cell] == kBlackBoxBall) continue;
      if (alive.every((cells) => cells.contains(cell))) return cell;
    }
    return null;
  }
}
