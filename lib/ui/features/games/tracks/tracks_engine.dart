import 'dart:math';

/// Tracks: lay one track from A to B matching the counts.
///
/// Tatham canon, built from the rules only. A sits outside the left edge
/// and B outside the right edge. The numbers outside the grid count the
/// track cells in each row and column. Some pieces are given. Parallel
/// track cells may touch without linking, so the piece shape is part of
/// the state: a cell is not just track or empty, it is a set of links.
///
/// The generator makes a random A to B path first, reads the counts off
/// it, then adds given pieces greedily in random order until the board
/// is unique and propagation alone solves it, capped at [kTracksMaxGivens]
/// givens. That is the exact gate the stress test measured at this size:
/// 6x6, track length 17, givens median 3, cap 8. A board that does not
/// pass inside the cap is thrown away, and after [attempts] boards the
/// generator throws rather than deal an unproved one.
///
/// Input, honestly: the board contract (`PuzzleBoard`) supports one drag
/// from a source cell to one target cell, resolved on finger up. It has
/// no pan-through-cells stroke, so a continuous drag-to-draw path is not
/// available without changing the shared engine. What the contract does
/// support, and what this game uses, is drag segment by segment: drag
/// from a cell to a neighbour to lay (or lift) the link between them,
/// and the piece shapes follow from the links. Tap marks a cell blank,
/// tap again clears the mark, tap on a laid piece erases it. No cell
/// ever needs tap-cycling through six piece shapes.

/// The one board this game ships: feed size, Library tier.
const int kTracksSize = 6;
const int kTracksLength = 17;
const int kTracksMaxGivens = 8;

/// Link directions, as bit positions in a piece mask.
const int kDirNorth = 0;
const int kDirEast = 1;
const int kDirSouth = 2;
const int kDirWest = 3;

const List<int> _dr = [-1, 0, 1, 0];
const List<int> _dc = [0, 1, 0, -1];

int oppositeDir(int dir) => (dir + 2) % 4;

int linkCount(int mask) {
  var count = 0;
  var rest = mask;
  while (rest != 0) {
    count += rest & 1;
    rest >>= 1;
  }
  return count;
}

/// What the *player* has done to a cell.
///
/// Three questions, three spellings, the Boats lesson: the answer mask
/// uses 0 for "no track here", so the player's untouched and blank mark
/// must not also be 0. A player value is [kTracksUntouched],
/// [kTracksBlank], or a link mask above zero. A mask of 0 is never a
/// player piece: a decided empty cell is the blank mark.
const int kTracksUntouched = -2;
const int kTracksBlank = -1;

/// A dealt Tracks board: the clues, and the one track that fits them.
class TracksPuzzle {
  TracksPuzzle({
    required this.rowCounts,
    required this.colCounts,
    required this.start,
    required this.goal,
    required this.solution,
    required this.path,
    required Map<int, int> givens,
  }) : givens = Map<int, int>.unmodifiable(givens);

  final List<int> rowCounts;
  final List<int> colCounts;

  /// The A cell, on the left edge. A itself sits outside the grid.
  final int start;

  /// The B cell, on the right edge.
  final int goal;

  /// Per cell link mask: 0 for no track, one link at the A and B cells
  /// (the other link leaves the grid), two links everywhere else on the
  /// track.
  final List<int> solution;

  /// The track cells in A to B order.
  final List<int> path;

  /// Given pieces, cell to link mask. Never the A or B cell.
  final Map<int, int> givens;

  int get size => rowCounts.length;
  int get rows => size;
  int get cols => size;
  int get cellCount => size * size;
  int get trackLength => path.length;
  int get givenCount => givens.length;

  int cell(int row, int col) => row * size + col;
  int rowOf(int cell) => cell ~/ size;
  int colOf(int cell) => cell % size;
  bool isGiven(int cell) => givens.containsKey(cell);
  bool isEndpoint(int cell) => cell == start || cell == goal;

  /// The pieces the player starts with: the givens laid, the rest
  /// untouched.
  List<int> initialPieces() => [
        for (var cell = 0; cell < cellCount; cell++)
          givens[cell] ?? kTracksUntouched,
      ];

  /// True when [masks] is a legal answer to the printed clues: counts
  /// match, givens hold, links match between neighbours, no piece points
  /// off the grid except at A and B, and the track is one path from A
  /// to B covering every track cell. This checks the rule, not equality
  /// with [solution]; uniqueness is what makes the two the same.
  bool isLegal(List<int> masks) {
    if (masks.length != cellCount) return false;
    for (var cell = 0; cell < cellCount; cell++) {
      final mask = masks[cell];
      if (mask < 0 || mask > 15) return false;
      final given = givens[cell];
      if (given != null && mask != given) return false;
      final links = linkCount(mask);
      if (isEndpoint(cell)) {
        if (links != 1) return false;
      } else if (links != 0 && links != 2) {
        return false;
      }
      final row = rowOf(cell);
      final col = colOf(cell);
      for (var dir = 0; dir < 4; dir++) {
        final stub = mask & (1 << dir) != 0;
        final nr = row + _dr[dir];
        final nc = col + _dc[dir];
        if (nr < 0 || nr >= size || nc < 0 || nc >= size) {
          // Only the A cell may point west and only the B cell east,
          // and their degree is already one, so any off-grid stub at
          // all is illegal in the mask vocabulary: A and B live
          // outside the mask.
          if (stub) return false;
        } else {
          final back = masks[cell + _dr[dir] * size + _dc[dir]] &
              (1 << oppositeDir(dir));
          if (stub != (back != 0)) return false;
        }
      }
    }
    if (masks[start] & (1 << kDirWest) != 0) return false;
    if (masks[goal] & (1 << kDirEast) != 0) return false;
    for (var row = 0; row < size; row++) {
      var count = 0;
      for (var col = 0; col < size; col++) {
        if (masks[cell(row, col)] != 0) count++;
      }
      if (count != rowCounts[row]) return false;
    }
    for (var col = 0; col < size; col++) {
      var count = 0;
      for (var row = 0; row < size; row++) {
        if (masks[cell(row, col)] != 0) count++;
      }
      if (count != colCounts[col]) return false;
    }
    // One track: walk the links from A and cover every track cell.
    final trackCells = masks.where((mask) => mask != 0).length;
    final seen = <int>{start};
    final stack = [start];
    while (stack.isNotEmpty) {
      final cell = stack.removeLast();
      for (var dir = 0; dir < 4; dir++) {
        if (masks[cell] & (1 << dir) == 0) continue;
        final next = cell + _dr[dir] * size + _dc[dir];
        if (next < 0 || next >= cellCount) return false;
        if (seen.add(next)) stack.add(next);
      }
    }
    return seen.length == trackCells && seen.contains(goal);
  }

  /// True when the player's pieces finish the board. Untouched and
  /// blank both mean no track, so a player who lays the track and never
  /// marks the empty cells still wins.
  bool isSolvedPieces(List<int> pieces) {
    if (pieces.length != cellCount) return false;
    return isLegal([
      for (final piece in pieces) piece > 0 ? piece : 0,
    ]);
  }
}

/// The result of solving a set of clues.
class TracksSolveResult {
  const TracksSolveResult({
    required this.solutions,
    required this.propagationSolved,
    required this.forcedCells,
    required this.provedMasks,
  });

  /// Answers found, capped at the limit asked for.
  final List<List<int>> solutions;

  /// True when propagation alone, with no branching, decided every cell
  /// and that board is the one answer. This is the no-guess gate.
  final bool propagationSolved;

  /// Cells propagation decided before any branching.
  final int forcedCells;

  /// Per cell mask when propagation decided it, else -1. On a shipped
  /// board every cell is decided and this equals the solution.
  final List<int> provedMasks;

  bool get isUnique => solutions.length == 1;
}

class TracksEngine {
  const TracksEngine();

  // ------------------------------------------------------------- generator

  /// One proved board, or a throw.
  TracksPuzzle generate({Random? random, int attempts = 100}) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final puzzle = _tryGenerate(rng);
      if (puzzle != null) return puzzle;
    }
    throw StateError(
      'could not build a unique ${kTracksSize}x$kTracksSize Tracks board '
      'of length $kTracksLength in $attempts attempts',
    );
  }

  TracksPuzzle? _tryGenerate(Random rng) {
    final path = _randomPath(rng, kTracksSize, kTracksLength);
    if (path == null) return null;
    final rowCounts = List<int>.filled(kTracksSize, 0);
    final colCounts = List<int>.filled(kTracksSize, 0);
    final solution = List<int>.filled(kTracksSize * kTracksSize, 0);
    for (var i = 0; i < path.length; i++) {
      final cell = path[i];
      rowCounts[cell ~/ kTracksSize]++;
      colCounts[cell % kTracksSize]++;
      var mask = 0;
      for (final j in [i - 1, i + 1]) {
        if (j < 0 || j >= path.length) continue;
        final other = path[j];
        final dr = other ~/ kTracksSize - cell ~/ kTracksSize;
        final dc = other % kTracksSize - cell % kTracksSize;
        for (var dir = 0; dir < 4; dir++) {
          if (_dr[dir] == dr && _dc[dir] == dc) mask |= 1 << dir;
        }
      }
      solution[cell] = mask;
    }
    final start = path.first;
    final goal = path.last;

    TracksPuzzle build(Map<int, int> givens) => TracksPuzzle(
          rowCounts: rowCounts,
          colCounts: colCounts,
          start: start,
          goal: goal,
          solution: solution,
          path: path,
          givens: givens,
        );

    bool proved(Map<int, int> givens) {
      final result = solveClues(
        rowCounts: rowCounts,
        colCounts: colCounts,
        start: start,
        goal: goal,
        givens: givens,
      );
      return result.isUnique && result.propagationSolved;
    }

    // Counts alone first, then givens added greedily in random order
    // until unique and propagation-solved, capped. The stress numbers
    // say the median board needs 3 givens at this size; a board still
    // unproved at the cap is discarded, not dealt with more help.
    final givens = <int, int>{};
    if (proved(givens)) return build(givens);
    final order = [
      for (final cell in path)
        if (cell != start && cell != goal) cell,
    ]..shuffle(rng);
    for (final cell in order) {
      if (givens.length >= kTracksMaxGivens) break;
      givens[cell] = solution[cell];
      if (proved(givens)) return build(givens);
    }
    return null;
  }

  /// A random self-avoiding path of [length] cells, entering on the left
  /// edge and leaving on the right edge.
  ///
  /// Backtracking with a parity check on the exit row and a
  /// Warnsdorff-ish candidate order (fewest onward moves first, with
  /// noise so the path is not biased to hug walls). A node budget keeps
  /// one pathological search from stalling the deal; running out just
  /// retries, and the proof gate is untouched.
  List<int>? _randomPath(Random rng, int n, int length) {
    for (var attempt = 0; attempt < 200; attempt++) {
      final startRow = rng.nextInt(n);
      final exits = [
        for (var row = 0; row < n; row++)
          if (((row - startRow).abs() + (n - 1)) % 2 == (length - 1) % 2)
            row,
      ];
      if (exits.isEmpty) continue;
      final goal = exits[rng.nextInt(exits.length)] * n + (n - 1);
      final path = [startRow * n];
      final used = <int>{startRow * n};
      var nodes = 0;

      bool dfs() {
        if (path.length == length) return path.last == goal;
        if (++nodes > 20000) return false;
        final cell = path.last;
        final row = cell ~/ n;
        final col = cell % n;
        final left = length - path.length;
        final dist = (goal ~/ n - row).abs() + (goal % n - col).abs();
        if (dist > left || (left - dist) % 2 != 0) return false;
        final candidates = <({int cell, double key})>[];
        for (var dir = 0; dir < 4; dir++) {
          final nr = row + _dr[dir];
          final nc = col + _dc[dir];
          if (nr < 0 || nr >= n || nc < 0 || nc >= n) continue;
          final next = nr * n + nc;
          if (used.contains(next)) continue;
          var onward = 0;
          for (var d2 = 0; d2 < 4; d2++) {
            final ar = nr + _dr[d2];
            final ac = nc + _dc[d2];
            if (ar < 0 || ar >= n || ac < 0 || ac >= n) continue;
            if (!used.contains(ar * n + ac)) onward++;
          }
          candidates.add((cell: next, key: onward + rng.nextDouble() * 30));
        }
        candidates.sort((a, b) => a.key.compareTo(b.key));
        for (final candidate in candidates) {
          if (candidate.cell == goal && path.length != length - 1) continue;
          path.add(candidate.cell);
          used.add(candidate.cell);
          if (dfs()) return true;
          path.removeLast();
          used.remove(candidate.cell);
        }
        return false;
      }

      if (dfs()) return List<int>.of(path);
    }
    return null;
  }

  // ---------------------------------------------------------------- solver

  /// Solves a set of clues exactly as the stress solver did: a domain
  /// per cell (0 for empty, else a link mask), propagation by link
  /// matching between neighbours, row and column count completion, and
  /// a connectivity cut (possible track must reach B and cover every
  /// definite track cell), then branching only when propagation stalls.
  /// Nothing is simplified away: the propagation verdict is the
  /// no-guess proof, and branching is only the uniqueness count.
  TracksSolveResult solveClues({
    required List<int> rowCounts,
    required List<int> colCounts,
    required int start,
    required int goal,
    required Map<int, int> givens,
    int limit = 2,
  }) {
    final n = rowCounts.length;
    final pieces = [
      for (var mask = 0; mask < 16; mask++)
        if (linkCount(mask) == 2) mask,
    ];
    final domains = <List<int>>[
      for (var cell = 0; cell < n * n; cell++)
        if (givens.containsKey(cell))
          [givens[cell]!]
        else if (cell == start)
          [1 << kDirNorth, 1 << kDirEast, 1 << kDirSouth]
        else if (cell == goal)
          [1 << kDirNorth, 1 << kDirSouth, 1 << kDirWest]
        else
          [0, ...pieces],
    ];

    if (!_propagate(domains, n, rowCounts, colCounts, start, goal)) {
      return TracksSolveResult(
        solutions: const [],
        propagationSolved: false,
        forcedCells: 0,
        provedMasks: List<int>.filled(n * n, -1),
      );
    }
    final forced = domains.where((domain) => domain.length == 1).length;
    final provedMasks = [
      for (final domain in domains) domain.length == 1 ? domain.first : -1,
    ];
    final solutions = <List<int>>[];

    void search(List<List<int>> dom) {
      if (solutions.length >= limit) return;
      var best = -1;
      var bestLength = 99;
      for (var cell = 0; cell < n * n; cell++) {
        final length = dom[cell].length;
        if (length > 1 && length < bestLength) {
          best = cell;
          bestLength = length;
        }
      }
      if (best < 0) {
        final chosen = [for (final domain in dom) domain.first];
        if (_validSolution(chosen, n, rowCounts, colCounts, start, goal)) {
          solutions.add(chosen);
        }
        return;
      }
      for (final mask in dom[best]) {
        final next = [for (final domain in dom) List<int>.of(domain)];
        next[best] = [mask];
        if (_propagate(next, n, rowCounts, colCounts, start, goal)) {
          search(next);
        }
        if (solutions.length >= limit) return;
      }
    }

    search(domains);
    return TracksSolveResult(
      solutions: solutions,
      propagationSolved: forced == n * n && solutions.length == 1,
      forcedCells: forced,
      provedMasks: provedMasks,
    );
  }

  TracksSolveResult solve(TracksPuzzle puzzle, {int limit = 2}) => solveClues(
        rowCounts: puzzle.rowCounts,
        colCounts: puzzle.colCounts,
        start: puzzle.start,
        goal: puzzle.goal,
        givens: puzzle.givens,
        limit: limit,
      );

  int countSolutions(TracksPuzzle puzzle, {int limit = 2}) =>
      solve(puzzle, limit: limit).solutions.length;

  bool propagationSolves(TracksPuzzle puzzle) =>
      solve(puzzle).propagationSolved;

  bool _propagate(
    List<List<int>> dom,
    int n,
    List<int> rowCounts,
    List<int> colCounts,
    int start,
    int goal,
  ) {
    var changed = true;
    while (changed) {
      changed = false;
      // Link matching: a stub needs a neighbour that can point back,
      // and a missing stub needs a neighbour that can leave it missing.
      for (var cell = 0; cell < n * n; cell++) {
        final row = cell ~/ n;
        final col = cell % n;
        final keep = <int>[];
        for (final mask in dom[cell]) {
          var ok = true;
          for (var dir = 0; dir < 4 && ok; dir++) {
            final stub = mask & (1 << dir) != 0;
            final nr = row + _dr[dir];
            final nc = col + _dc[dir];
            if (nr < 0 || nr >= n || nc < 0 || nc >= n) {
              if (stub) ok = false;
            } else {
              final back = 1 << oppositeDir(dir);
              final neighbour = dom[nr * n + nc];
              if (stub && !neighbour.any((m) => m & back != 0)) ok = false;
              if (!stub && !neighbour.any((m) => m & back == 0)) ok = false;
            }
          }
          if (ok) keep.add(mask);
        }
        if (keep.isEmpty) return false;
        if (keep.length != dom[cell].length) {
          dom[cell] = keep;
          changed = true;
        }
      }
      // Row and column counts: a line that already holds its count
      // empties the rest, a line whose possible cells equal its count
      // fills them all.
      final lines = <({List<int> cells, int clue})>[
        for (var row = 0; row < n; row++)
          (
            cells: [for (var col = 0; col < n; col++) row * n + col],
            clue: rowCounts[row],
          ),
        for (var col = 0; col < n; col++)
          (
            cells: [for (var row = 0; row < n; row++) row * n + col],
            clue: colCounts[col],
          ),
      ];
      for (final line in lines) {
        final definite = [
          for (final cell in line.cells)
            if (!dom[cell].contains(0)) cell,
        ];
        final possible = [
          for (final cell in line.cells)
            if (dom[cell].any((mask) => mask != 0)) cell,
        ];
        if (definite.length > line.clue || possible.length < line.clue) {
          return false;
        }
        if (definite.length == line.clue) {
          for (final cell in possible) {
            if (dom[cell].contains(0) && dom[cell].length > 1) {
              dom[cell] = [0];
              changed = true;
            }
          }
        } else if (possible.length == line.clue) {
          for (final cell in possible) {
            if (dom[cell].contains(0)) {
              dom[cell] = [
                for (final mask in dom[cell])
                  if (mask != 0) mask,
              ];
              if (dom[cell].isEmpty) return false;
              changed = true;
            }
          }
        }
      }
      // Connectivity cut over possible-track cells.
      final seen = <int>{start};
      final queue = [start];
      while (queue.isNotEmpty) {
        final cell = queue.removeAt(0);
        final row = cell ~/ n;
        final col = cell % n;
        for (var dir = 0; dir < 4; dir++) {
          final nr = row + _dr[dir];
          final nc = col + _dc[dir];
          if (nr < 0 || nr >= n || nc < 0 || nc >= n) continue;
          final next = nr * n + nc;
          if (seen.contains(next)) continue;
          if (dom[next].any((mask) => mask != 0)) {
            seen.add(next);
            queue.add(next);
          }
        }
      }
      if (!seen.contains(goal)) return false;
      for (var cell = 0; cell < n * n; cell++) {
        if (!dom[cell].contains(0) && !seen.contains(cell)) return false;
        if (!seen.contains(cell) &&
            !(dom[cell].length == 1 && dom[cell].first == 0)) {
          dom[cell] = [0];
          changed = true;
        }
      }
    }
    return true;
  }

  bool _validSolution(
    List<int> chosen,
    int n,
    List<int> rowCounts,
    List<int> colCounts,
    int start,
    int goal,
  ) {
    for (var row = 0; row < n; row++) {
      var count = 0;
      for (var col = 0; col < n; col++) {
        if (chosen[row * n + col] != 0) count++;
      }
      if (count != rowCounts[row]) return false;
    }
    for (var col = 0; col < n; col++) {
      var count = 0;
      for (var row = 0; row < n; row++) {
        if (chosen[row * n + col] != 0) count++;
      }
      if (count != colCounts[col]) return false;
    }
    final trackCells = chosen.where((mask) => mask != 0).length;
    final seen = <int>{start};
    final queue = [start];
    while (queue.isNotEmpty) {
      final cell = queue.removeAt(0);
      for (var dir = 0; dir < 4; dir++) {
        if (chosen[cell] & (1 << dir) == 0) continue;
        final next = cell + _dr[dir] * n + _dc[dir];
        if (next < 0 || next >= n * n) return false;
        if (seen.add(next)) queue.add(next);
      }
    }
    return seen.length == trackCells && seen.contains(goal);
  }

  // ---------------------------------------------------------- player moves

  /// True when the player's pieces finish the board.
  bool isSolved(TracksPuzzle puzzle, List<int> pieces) =>
      puzzle.isSolvedPieces(pieces);

  /// Drag from [from] to a neighbouring [to]: lay the link between
  /// them, or lift it when both cells already hold it. Returns the new
  /// pieces, or null when the drag is not a legal move (not neighbours,
  /// a given would change, or a piece would gain a third link, a second
  /// at A or B). Dragging out of a blank-marked cell lays track there:
  /// the player changed their mind, and the mark should not fight them.
  List<int>? applyDraw(
    TracksPuzzle puzzle,
    List<int> pieces,
    int from,
    int to,
  ) {
    final n = puzzle.size;
    if (from < 0 || from >= puzzle.cellCount) return null;
    if (to < 0 || to >= puzzle.cellCount) return null;
    final dr = to ~/ n - from ~/ n;
    final dc = to % n - from % n;
    var dir = -1;
    for (var d = 0; d < 4; d++) {
      if (_dr[d] == dr && _dc[d] == dc) dir = d;
    }
    if (dir < 0) return null;
    final back = oppositeDir(dir);
    final fromMask = pieces[from] > 0 ? pieces[from] : 0;
    final toMask = pieces[to] > 0 ? pieces[to] : 0;
    final linked = fromMask & (1 << dir) != 0 && toMask & (1 << back) != 0;

    int? nextMask(int cell, int mask, int linkDir) {
      final given = puzzle.givens[cell];
      if (linked) {
        // Lifting a link a given holds is changing the given.
        if (given != null) return null;
        return mask & ~(1 << linkDir);
      }
      if (given != null) {
        // A given can be dragged out of, but only along its own links.
        return given & (1 << linkDir) != 0 ? mask : null;
      }
      final next = mask | (1 << linkDir);
      final cap = puzzle.isEndpoint(cell) ? 1 : 2;
      if (linkCount(next) > cap) return null;
      return next;
    }

    final nextFrom = nextMask(from, fromMask, dir);
    final nextTo = nextMask(to, toMask, back);
    if (nextFrom == null || nextTo == null) return null;
    if (nextFrom == fromMask && nextTo == toMask) return null;
    final next = [...pieces];
    next[from] = nextFrom == 0 ? kTracksUntouched : nextFrom;
    next[to] = nextTo == 0 ? kTracksUntouched : nextTo;
    return next;
  }

  /// Tap on a cell: untouched becomes a blank mark, a blank mark
  /// clears, a laid piece is erased along with the links its neighbours
  /// hold into it (a given neighbour keeps its stub: it is printed, and
  /// it says the track belongs here). Givens do not move, and the A and
  /// B cells are known track, so they never take a blank mark. Returns
  /// null when the tap does nothing.
  List<int>? applyTap(TracksPuzzle puzzle, List<int> pieces, int cell) {
    if (cell < 0 || cell >= puzzle.cellCount) return null;
    if (puzzle.isGiven(cell)) return null;
    final piece = pieces[cell];
    final next = [...pieces];
    if (piece == kTracksUntouched) {
      if (puzzle.isEndpoint(cell)) return null;
      next[cell] = kTracksBlank;
      return next;
    }
    if (piece == kTracksBlank) {
      next[cell] = kTracksUntouched;
      return next;
    }
    // Erase the piece and the reciprocal links.
    final n = puzzle.size;
    final row = cell ~/ n;
    final col = cell % n;
    for (var dir = 0; dir < 4; dir++) {
      if (piece & (1 << dir) == 0) continue;
      final nr = row + _dr[dir];
      final nc = col + _dc[dir];
      if (nr < 0 || nr >= n || nc < 0 || nc >= n) continue;
      final neighbour = nr * n + nc;
      if (puzzle.isGiven(neighbour)) continue;
      final neighbourPiece = next[neighbour];
      if (neighbourPiece <= 0) continue;
      final cleared = neighbourPiece & ~(1 << oppositeDir(dir));
      next[neighbour] = cleared == 0 ? kTracksUntouched : cleared;
    }
    next[cell] = kTracksUntouched;
    return next;
  }

  /// A cell the clues prove, in the player's vocabulary, for the hint.
  ///
  /// Propagation on a shipped board decides every cell, so the proved
  /// piece is read off the solver, not off the stored answer. Track
  /// pieces are hinted before blank marks: laying track is the move the
  /// player came for. A partial stub that is part of the proved piece
  /// still counts as disagreeing, so the hint completes it.
  ({int cell, int value})? hint(TracksPuzzle puzzle, List<int> pieces) {
    final proved = solve(puzzle).provedMasks;
    ({int cell, int value})? blank;
    for (var cell = 0; cell < puzzle.cellCount; cell++) {
      if (puzzle.isGiven(cell)) continue;
      final mask = proved[cell];
      if (mask < 0) continue;
      final value = mask == 0 ? kTracksBlank : mask;
      if (pieces[cell] == value) continue;
      if (mask != 0) return (cell: cell, value: value);
      blank ??= (cell: cell, value: value);
    }
    return blank;
  }

  /// Applies a hint: writes the proved piece, and the reciprocal links
  /// into its neighbours, so the segment joins up instead of pointing
  /// at a cell that does not point back. Every link written this way is
  /// part of the proved piece, so nothing unproved is laid.
  List<int> applyHint(
    TracksPuzzle puzzle,
    List<int> pieces,
    ({int cell, int value}) found,
  ) {
    final next = [...pieces];
    next[found.cell] = found.value;
    if (found.value <= 0) return next;
    final n = puzzle.size;
    final row = found.cell ~/ n;
    final col = found.cell % n;
    for (var dir = 0; dir < 4; dir++) {
      if (found.value & (1 << dir) == 0) continue;
      final nr = row + _dr[dir];
      final nc = col + _dc[dir];
      if (nr < 0 || nr >= n || nc < 0 || nc >= n) continue;
      final neighbour = nr * n + nc;
      if (puzzle.isGiven(neighbour)) continue;
      final neighbourPiece = next[neighbour];
      final base = neighbourPiece > 0 ? neighbourPiece : 0;
      next[neighbour] = base | (1 << oppositeDir(dir));
    }
    return next;
  }

  /// The finished board in the player's vocabulary.
  List<int> solvedPieces(TracksPuzzle puzzle) => [
        for (final mask in puzzle.solution)
          mask == 0 ? kTracksBlank : mask,
      ];
}
