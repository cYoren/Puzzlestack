import 'dart:math';

/// Country Road: draw one loop through every region once.
///
/// Nikoli canon. The board is split into bold regions. Draw one closed
/// loop through cell centres, orthogonal steps, no branch, no crossing,
/// no cell twice. The loop visits every region exactly once: it enters
/// once and exits once, so exactly two loop edges cross each region
/// border and the loop cells inside a region form one contiguous
/// segment. A number in a region counts the loop cells in that region;
/// a region without a number is still visited, count open. Two unused
/// cells may not touch orthogonally across a region border. That last
/// rule is easy to miss and does real work, so the guide and the board
/// both teach it.
///
/// The generator is layout-first: random balanced regions (5 regions of
/// 3 to 8 cells on a 5x5 board), an exact solver finds a loop of 16 to
/// 20 cells, region counts are read off it, then numbers are removed
/// one at a time while the exact solver still counts exactly one
/// answer. A board ships only with 2 to 4 numbers left. Generation is
/// capped at [kCountryRoadMaxAttempts] layouts; past the cap the
/// engine deals one of the embedded fallback boards, each generated
/// and proved unique by the Python mirror in the puzzle shed, rather
/// than stall the deal or ship an unproved board. Boards here are
/// generated from the rules only, never copied from Nikoli puzzles.
///
/// Input follows Tracks: drag from a cell to a neighbour to lay or lift
/// that loop segment, tap to mark a cell unused or erase it. The board
/// contract resolves one drag to one target cell, so the loop is drawn
/// segment by segment; there is no continuous stroke to pretend at.
const int kCountryRoadSize = 5;
const int kCountryRoadRegions = 5;
const int kCountryRoadMinLoop = 16;
const int kCountryRoadMaxLoop = 20;
const int kCountryRoadMinClues = 2;
const int kCountryRoadMaxClues = 4;
const int kCountryRoadMaxAttempts = 40;
const int kCountryRoadNodeCap = 50000;

/// Link directions, as bit positions in a piece mask.
const int kCountryRoadNorth = 0;
const int kCountryRoadEast = 1;
const int kCountryRoadSouth = 2;
const int kCountryRoadWest = 3;

const List<int> _dr = [-1, 0, 1, 0];
const List<int> _dc = [0, 1, 0, -1];

int countryRoadOpposite(int dir) => (dir + 2) % 4;

int countryRoadLinkCount(int mask) {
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
/// Three questions, three spellings, the Tracks lesson: the answer mask
/// uses 0 for "no loop here", so the player's untouched and unused
/// mark must not also be 0. A player value is
/// [kCountryRoadUntouched], [kCountryRoadUnused], or a link mask above
/// zero. A mask of 0 is never a player piece: a decided unused cell is
/// the unused mark.
const int kCountryRoadUntouched = -2;
const int kCountryRoadUnused = -1;

/// Fallback boards, own boards from the shed mirror, each proved to
/// have exactly one answer with minimised numbers. Encoding:
/// region id per cell as digits, solution mask per cell as hex digits,
/// numbered region ids as digits, separated by bars. The number in a
/// numbered region is read off the solution, and it is printed on the
/// first cell of the region, exactly as generated boards do.
const List<String> kCountryRoadFallbackBoards = [
  '0011120034233342223422444|6c6ac539695005056a9039000|04',
  '0111201122033440033403344|6c6c0539505003c3c6a903900|24',
  '0000120001222213441133411|6c6c05393c500053ac6900390|03',
  '0000011222122331443344443|06c00693ac500693ac3c003a9|234',
  '0011201112034120342233442|6aaac5000556c055556939390|13',
  '0001123011230412344423344|6ac6c503953c0690569003900|13',
  '0111102211022223334433444|6aac056a9053aac56aa939000|124',
  '0000011110221132243322444|6aaac3c005690053ac6900390|012',
];

/// A dealt Country Road board: the regions and numbers the player
/// sees, plus the one loop the generator proved.
class CountryRoadPuzzle {
  CountryRoadPuzzle({
    required this.regions,
    required Map<int, int> clues,
    required this.solution,
  }) : clues = Map<int, int>.unmodifiable(clues);

  /// Per cell region id, 0 to [kCountryRoadRegions] - 1, normalised by
  /// first cell in row-major order.
  final List<int> regions;

  /// Region id to number: how many loop cells that region holds.
  /// Regions absent here are unnumbered, count open.
  final Map<int, int> clues;

  /// Per cell link mask: 0 for unused, two links on every loop cell.
  final List<int> solution;

  int get rows => kCountryRoadSize;
  int get cols => kCountryRoadSize;
  int get cellCount => kCountryRoadSize * kCountryRoadSize;
  int get loopLength => solution.where((mask) => mask != 0).length;
  int get clueCount => clues.length;

  int rowOf(int cell) => cell ~/ kCountryRoadSize;
  int colOf(int cell) => cell % kCountryRoadSize;

  List<int> cellsOfRegion(int region) => [
        for (var cell = 0; cell < cellCount; cell++)
          if (regions[cell] == region) cell,
      ];

  /// The cell a region number is printed on: the first cell of the
  /// region in row-major order. The number counts the whole region,
  /// and its cell may or may not carry loop.
  int clueCell(int region) => cellsOfRegion(region).first;

  /// Region of the number printed on [cell], or null.
  int? clueRegionAt(int cell) {
    for (final region in clues.keys) {
      if (clueCell(region) == cell) return region;
    }
    return null;
  }

  /// True when the player's loop cells in [region] already match its
  /// number, for dimming the printed number.
  bool isClueSatisfied(List<int> pieces, int region) {
    final clue = clues[region];
    if (clue == null) return false;
    var count = 0;
    for (final cell in cellsOfRegion(region)) {
      if (pieces[cell] > 0) count++;
    }
    return count == clue;
  }

  /// True when [masks] obey the rule the player is told: degree 0 or 2
  /// everywhere, links match between neighbours, nothing points off
  /// the board, one closed loop, each region visited exactly once as
  /// one contiguous segment with exactly two border crossings, numbers
  /// matched, and no two unused cells touching across a region border.
  /// Judged by the rules, not by equality with [solution]; uniqueness
  /// is what makes the two the same.
  bool isLegal(List<int> masks) {
    final n = kCountryRoadSize;
    if (masks.length != cellCount) return false;
    for (var cell = 0; cell < cellCount; cell++) {
      final mask = masks[cell];
      if (mask < 0 || mask > 15) return false;
      final links = countryRoadLinkCount(mask);
      if (links != 0 && links != 2) return false;
      final row = rowOf(cell);
      final col = colOf(cell);
      for (var dir = 0; dir < 4; dir++) {
        final stub = mask & (1 << dir) != 0;
        final nr = row + _dr[dir];
        final nc = col + _dc[dir];
        if (nr < 0 || nr >= n || nc < 0 || nc >= n) {
          if (stub) return false;
        } else {
          final back =
              masks[nr * n + nc] & (1 << countryRoadOpposite(dir));
          if (stub != (back != 0)) return false;
        }
      }
    }
    final loopCells = [
      for (var cell = 0; cell < cellCount; cell++)
        if (masks[cell] != 0) cell,
    ];
    if (loopCells.length < 8) return false;
    // One loop: walk the links and cover every loop cell.
    final seen = <int>{loopCells.first};
    final stack = [loopCells.first];
    while (stack.isNotEmpty) {
      final cell = stack.removeLast();
      for (var dir = 0; dir < 4; dir++) {
        if (masks[cell] & (1 << dir) == 0) continue;
        final next = cell + _dr[dir] * n + _dc[dir];
        if (seen.add(next)) stack.add(next);
      }
    }
    if (seen.length != loopCells.length) return false;
    for (var region = 0; region < kCountryRoadRegions; region++) {
      final cells = cellsOfRegion(region);
      final loopInRegion = [
        for (final cell in cells)
          if (masks[cell] != 0) cell,
      ];
      if (loopInRegion.isEmpty) return false;
      final clue = clues[region];
      if (clue != null && loopInRegion.length != clue) return false;
      var doors = 0;
      for (final cell in loopInRegion) {
        for (var dir = 0; dir < 4; dir++) {
          if (masks[cell] & (1 << dir) == 0) continue;
          final next = cell + _dr[dir] * n + _dc[dir];
          if (regions[next] != region) doors++;
        }
      }
      if (doors != 2) return false;
      // One contiguous segment inside the region.
      final segment = <int>{loopInRegion.first};
      final segmentStack = [loopInRegion.first];
      while (segmentStack.isNotEmpty) {
        final cell = segmentStack.removeLast();
        for (var dir = 0; dir < 4; dir++) {
          if (masks[cell] & (1 << dir) == 0) continue;
          final next = cell + _dr[dir] * n + _dc[dir];
          if (regions[next] == region && segment.add(next)) {
            segmentStack.add(next);
          }
        }
      }
      if (segment.length != loopInRegion.length) return false;
    }
    for (var cell = 0; cell < cellCount; cell++) {
      for (final dir in const [kCountryRoadEast, kCountryRoadSouth]) {
        final nr = rowOf(cell) + _dr[dir];
        final nc = colOf(cell) + _dc[dir];
        if (nr >= n || nc >= n) continue;
        final next = nr * n + nc;
        if (regions[next] == regions[cell]) continue;
        if (masks[cell] == 0 && masks[next] == 0) return false;
      }
    }
    return true;
  }

  /// True when the player's pieces finish the board. Untouched and
  /// unused both mean no loop, so a player who draws the loop and
  /// never marks the empty cells still wins.
  bool isSolvedPieces(List<int> pieces) {
    if (pieces.length != cellCount) return false;
    return isLegal([
      for (final piece in pieces) piece > 0 ? piece : 0,
    ]);
  }
}

/// The result of solving a set of regions and numbers.
class CountryRoadSolveResult {
  const CountryRoadSolveResult({
    required this.solutions,
    required this.nodes,
    required this.complete,
  });

  /// Answers found, capped at the limit asked for.
  final List<List<int>> solutions;

  /// Branching nodes spent. The mirror measured a median of 14 and a
  /// max of 76 to re-verify a shipped board, far under the cap.
  final int nodes;

  /// False when the node cap stopped the search: the count is not
  /// proved and the candidate must be rejected, never dealt.
  final bool complete;

  bool get isUnique => complete && solutions.length == 1;
}

class CountryRoadEngine {
  const CountryRoadEngine();

  // --------------------------------------------------------------- generator

  /// One proved board. Layout attempts are capped; past the cap a
  /// proved fallback board is dealt instead of stalling. With the
  /// mirror acceptance near 15 percent, 40 attempts fail about one
  /// deal in a thousand, and the fallback is still a proved board.
  CountryRoadPuzzle generate({Random? random, int attempts = kCountryRoadMaxAttempts}) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final puzzle = _tryGenerate(rng);
      if (puzzle != null) return puzzle;
    }
    return fallbackBoard(rng.nextInt(kCountryRoadFallbackBoards.length));
  }

  /// Decodes one embedded fallback board by index.
  CountryRoadPuzzle fallbackBoard(int index) {
    final parts =
        kCountryRoadFallbackBoards[index % kCountryRoadFallbackBoards.length]
            .split('|');
    final regions = [
      for (final digit in parts[0].split('')) int.parse(digit),
    ];
    final solution = [
      for (final digit in parts[1].split('')) int.parse(digit, radix: 16),
    ];
    final clues = <int, int>{};
    for (final digit in parts[2].split('')) {
      final region = int.parse(digit);
      clues[region] = [
        for (var cell = 0; cell < regions.length; cell++)
          if (regions[cell] == region && solution[cell] != 0) cell,
      ].length;
    }
    return CountryRoadPuzzle(
      regions: regions,
      clues: clues,
      solution: solution,
    );
  }

  CountryRoadPuzzle? _tryGenerate(Random rng) {
    final regions = _makeRegions(rng);
    if (regions == null) return null;
    final found = solve(regions, const {}, limit: 1, random: rng);
    if (!found.complete || found.solutions.isEmpty) return null;
    final solution = found.solutions.first;
    final loop = solution.where((mask) => mask != 0).length;
    if (loop < kCountryRoadMinLoop || loop > kCountryRoadMaxLoop) {
      return null;
    }
    final clues = <int, int>{
      for (var region = 0; region < kCountryRoadRegions; region++)
        region: [
          for (var cell = 0; cell < regions.length; cell++)
            if (regions[cell] == region && solution[cell] != 0) cell,
        ].length,
    };
    // Minimise numbers under uniqueness: drop each number the answer
    // does not need, in random order, keeping exactly one answer.
    final order = List<int>.generate(kCountryRoadRegions, (i) => i)
      ..shuffle(rng);
    for (final region in order) {
      final trial = Map<int, int>.of(clues)..remove(region);
      if (solve(regions, trial, limit: 2).isUnique) {
        clues.remove(region);
      }
    }
    if (clues.length < kCountryRoadMinClues ||
        clues.length > kCountryRoadMaxClues) {
      return null;
    }
    final verify = solve(regions, clues, limit: 2);
    if (!verify.isUnique) return null;
    return CountryRoadPuzzle(
      regions: regions,
      clues: clues,
      solution: solution,
    );
  }

  /// Random balanced regions: five seeds grown one cell at a time,
  /// smallest region first, sizes capped at 8 and floored at 3.
  List<int>? _makeRegions(Random rng) {
    final n = kCountryRoadSize;
    final seeds = List<int>.generate(n * n, (i) => i)..shuffle(rng);
    final regions = List<int>.filled(n * n, -1);
    final sizes = List<int>.filled(kCountryRoadRegions, 1);
    for (var region = 0; region < kCountryRoadRegions; region++) {
      regions[seeds[region]] = region;
    }
    bool touches(int cell, int region) {
      for (var dir = 0; dir < 4; dir++) {
        final nr = cell ~/ n + _dr[dir];
        final nc = cell % n + _dc[dir];
        if (nr < 0 || nr >= n || nc < 0 || nc >= n) continue;
        if (regions[nr * n + nc] == region) return true;
      }
      return false;
    }

    while (regions.contains(-1)) {
      final order = List<int>.generate(kCountryRoadRegions, (i) => i)
        ..shuffle(rng)
        ..sort((a, b) => sizes[a].compareTo(sizes[b]));
      var grew = false;
      for (final region in order) {
        if (sizes[region] >= 8) continue;
        final frontier = [
          for (var cell = 0; cell < n * n; cell++)
            if (regions[cell] == -1 && touches(cell, region)) cell,
        ];
        if (frontier.isEmpty) continue;
        final cell = frontier[rng.nextInt(frontier.length)];
        regions[cell] = region;
        sizes[region]++;
        grew = true;
        break;
      }
      if (!grew) return null;
    }
    if (sizes.any((size) => size < 3)) return null;
    // Normalise region ids by first cell in row-major order.
    final remap = <int, int>{};
    return [
      for (final region in regions)
        remap.putIfAbsent(region, () => remap.length),
    ];
  }

  // ------------------------------------------------------------------ solver

  /// Exact solver: a domain per cell (0 for unused, else a two-link
  /// mask), propagation by stub matching, region number counts,
  /// exactly-two-doors per region, and the unused-across-border rule,
  /// then branching only when propagation stalls. Leaves are rechecked
  /// against every canon rule, including one loop and one segment per
  /// region, which propagation alone does not prove. When [random] is
  /// given the branch order is shuffled and loop masks are tried
  /// first, which is how the generator hunts a first loop; counting
  /// passes no random and stays deterministic.
  CountryRoadSolveResult solve(
    List<int> regions,
    Map<int, int> clues, {
    int limit = 2,
    Random? random,
  }) {
    final masks = [
      for (var mask = 0; mask < 16; mask++)
        if (countryRoadLinkCount(mask) == 0 ||
            countryRoadLinkCount(mask) == 2)
          mask,
    ];
    final solutions = <List<int>>[];
    var nodes = 0;
    var complete = true;

    void search(List<Set<int>> dom) {
      if (solutions.length >= limit || !complete) return;
      final next = [for (final domain in dom) Set<int>.of(domain)];
      if (!_propagate(next, regions, clues)) return;
      var best = -1;
      var bestLength = 99;
      for (var cell = 0; cell < next.length; cell++) {
        final length = next[cell].length;
        if (length > 1 && length < bestLength) {
          bestLength = length;
          best = cell;
        }
      }
      if (best < 0) {
        final chosen = [for (final domain in next) domain.first];
        final probe = CountryRoadPuzzle(
          regions: regions,
          clues: clues,
          solution: chosen,
        );
        if (probe.isLegal(chosen)) solutions.add(chosen);
        return;
      }
      nodes++;
      if (nodes > kCountryRoadNodeCap) {
        complete = false;
        return;
      }
      final values = next[best].toList();
      if (random != null) {
        values.shuffle(random);
        values.sort((a, b) => (a == 0 ? 1 : 0).compareTo(b == 0 ? 1 : 0));
      }
      for (final mask in values) {
        final branch = [for (final domain in next) Set<int>.of(domain)];
        branch[best] = {mask};
        search(branch);
        if (solutions.length >= limit || !complete) return;
      }
    }

    search([
      for (var cell = 0; cell < regions.length; cell++) masks.toSet(),
    ]);
    return CountryRoadSolveResult(
      solutions: solutions,
      nodes: nodes,
      complete: complete,
    );
  }

  int countSolutions(CountryRoadPuzzle puzzle, {int limit = 2}) =>
      solve(puzzle.regions, puzzle.clues, limit: limit).solutions.length;

  bool _propagate(
    List<Set<int>> dom,
    List<int> regions,
    Map<int, int> clues,
  ) {
    final n = kCountryRoadSize;
    var changed = true;
    while (changed) {
      changed = false;
      // Stub matching between neighbours, nothing off the board.
      for (var cell = 0; cell < n * n; cell++) {
        final row = cell ~/ n;
        final col = cell % n;
        final keep = <int>{};
        for (final mask in dom[cell]) {
          var ok = true;
          for (var dir = 0; dir < 4 && ok; dir++) {
            final stub = mask & (1 << dir) != 0;
            final nr = row + _dr[dir];
            final nc = col + _dc[dir];
            if (nr < 0 || nr >= n || nc < 0 || nc >= n) {
              if (stub) ok = false;
            } else {
              final back = 1 << countryRoadOpposite(dir);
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
      // Region numbers and exactly two doors per region.
      for (var region = 0; region < kCountryRoadRegions; region++) {
        final cells = [
          for (var cell = 0; cell < n * n; cell++)
            if (regions[cell] == region) cell,
        ];
        final definite = [
          for (final cell in cells)
            if (!dom[cell].contains(0)) cell,
        ];
        final possible = [
          for (final cell in cells)
            if (dom[cell].any((mask) => mask != 0)) cell,
        ];
        if (possible.isEmpty) return false;
        final clue = clues[region];
        if (clue != null) {
          if (definite.length > clue || possible.length < clue) {
            return false;
          }
          if (definite.length == clue) {
            for (final cell in possible) {
              if (!definite.contains(cell) && dom[cell].length != 1) {
                dom[cell] = {0};
                changed = true;
              }
            }
          } else if (possible.length == clue) {
            for (final cell in possible) {
              if (dom[cell].contains(0)) {
                dom[cell] = {
                  for (final mask in dom[cell])
                    if (mask != 0) mask,
                };
                changed = true;
                if (dom[cell].isEmpty) return false;
              }
            }
          }
        } else if (possible.length == 1 && dom[possible.first].contains(0)) {
          // The loop visits every region, numbered or not.
          dom[possible.first] = {
            for (final mask in dom[possible.first])
              if (mask != 0) mask,
          };
          changed = true;
        }
        final doors = <(int, int)>[];
        for (final cell in cells) {
          for (var dir = 0; dir < 4; dir++) {
            final nr = cell ~/ n + _dr[dir];
            final nc = cell % n + _dc[dir];
            if (nr < 0 || nr >= n || nc < 0 || nc >= n) continue;
            if (regions[nr * n + nc] != region) doors.add((cell, dir));
          }
        }
        final definiteDoors = [
          for (final door in doors)
            if (dom[door.$1].every((mask) => mask & (1 << door.$2) != 0))
              door,
        ];
        final possibleDoors = [
          for (final door in doors)
            if (dom[door.$1].any((mask) => mask & (1 << door.$2) != 0))
              door,
        ];
        if (definiteDoors.length > 2 || possibleDoors.length < 2) {
          return false;
        }
        if (definiteDoors.length == 2) {
          for (final door in possibleDoors) {
            if (definiteDoors.contains(door)) continue;
            final keep = {
              for (final mask in dom[door.$1])
                if (mask & (1 << door.$2) == 0) mask,
            };
            if (keep.isEmpty) return false;
            if (keep.length != dom[door.$1].length) {
              dom[door.$1] = keep;
              changed = true;
            }
          }
        } else if (possibleDoors.length == 2) {
          for (final door in possibleDoors) {
            final keep = {
              for (final mask in dom[door.$1])
                if (mask & (1 << door.$2) != 0) mask,
            };
            if (keep.isEmpty) return false;
            if (keep.length != dom[door.$1].length) {
              dom[door.$1] = keep;
              changed = true;
            }
          }
        }
      }
      // No two unused cells touch across a region border.
      for (var cell = 0; cell < n * n; cell++) {
        for (final dir in const [kCountryRoadEast, kCountryRoadSouth]) {
          final nr = cell ~/ n + _dr[dir];
          final nc = cell % n + _dc[dir];
          if (nr >= n || nc >= n) continue;
          final next = nr * n + nc;
          if (regions[next] == regions[cell]) continue;
          if (dom[cell].length == 1 &&
              dom[cell].first == 0 &&
              dom[next].contains(0)) {
            dom[next] = {
              for (final mask in dom[next])
                if (mask != 0) mask,
            };
            changed = true;
            if (dom[next].isEmpty) return false;
          }
          if (dom[next].length == 1 &&
              dom[next].first == 0 &&
              dom[cell].contains(0)) {
            dom[cell] = {
              for (final mask in dom[cell])
                if (mask != 0) mask,
            };
            changed = true;
            if (dom[cell].isEmpty) return false;
          }
        }
      }
    }
    return true;
  }

  // ------------------------------------------------------------ player moves

  bool isSolved(CountryRoadPuzzle puzzle, List<int> pieces) =>
      puzzle.isSolvedPieces(pieces);

  /// Drag from [from] to a neighbouring [to]: lay the segment between
  /// them, or lift it when both cells already hold it. Returns the new
  /// pieces, or null when the drag is not a legal move (not
  /// neighbours, or a piece would gain a third link). Dragging out of
  /// an unused-marked cell lays loop there: the player changed their
  /// mind, and the mark should not fight them.
  List<int>? applyDraw(
    CountryRoadPuzzle puzzle,
    List<int> pieces,
    int from,
    int to,
  ) {
    final n = kCountryRoadSize;
    if (from < 0 || from >= puzzle.cellCount) return null;
    if (to < 0 || to >= puzzle.cellCount) return null;
    final dr = to ~/ n - from ~/ n;
    final dc = to % n - from % n;
    var dir = -1;
    for (var d = 0; d < 4; d++) {
      if (_dr[d] == dr && _dc[d] == dc) dir = d;
    }
    if (dir < 0) return null;
    final back = countryRoadOpposite(dir);
    final fromMask = pieces[from] > 0 ? pieces[from] : 0;
    final toMask = pieces[to] > 0 ? pieces[to] : 0;
    final linked =
        fromMask & (1 << dir) != 0 && toMask & (1 << back) != 0;

    int? nextMask(int mask, int linkDir) {
      if (linked) return mask & ~(1 << linkDir);
      final next = mask | (1 << linkDir);
      if (countryRoadLinkCount(next) > 2) return null;
      return next;
    }

    final nextFrom = nextMask(fromMask, dir);
    final nextTo = nextMask(toMask, back);
    if (nextFrom == null || nextTo == null) return null;
    if (nextFrom == fromMask && nextTo == toMask) return null;
    final next = [...pieces];
    next[from] = nextFrom == 0 ? kCountryRoadUntouched : nextFrom;
    next[to] = nextTo == 0 ? kCountryRoadUntouched : nextTo;
    return next;
  }

  /// Tap on a cell: untouched becomes an unused mark, an unused mark
  /// clears, a laid piece is erased along with the links its
  /// neighbours hold into it. Returns null when the tap does nothing.
  List<int>? applyTap(
    CountryRoadPuzzle puzzle,
    List<int> pieces,
    int cell,
  ) {
    if (cell < 0 || cell >= puzzle.cellCount) return null;
    final piece = pieces[cell];
    final next = [...pieces];
    if (piece == kCountryRoadUntouched) {
      next[cell] = kCountryRoadUnused;
      return next;
    }
    if (piece == kCountryRoadUnused) {
      next[cell] = kCountryRoadUntouched;
      return next;
    }
    final n = kCountryRoadSize;
    final row = cell ~/ n;
    final col = cell % n;
    for (var dir = 0; dir < 4; dir++) {
      if (piece & (1 << dir) == 0) continue;
      final nr = row + _dr[dir];
      final nc = col + _dc[dir];
      if (nr < 0 || nr >= n || nc < 0 || nc >= n) continue;
      final neighbour = nr * n + nc;
      final neighbourPiece = next[neighbour];
      if (neighbourPiece <= 0) continue;
      final cleared = neighbourPiece & ~(1 << countryRoadOpposite(dir));
      next[neighbour] = cleared == 0 ? kCountryRoadUntouched : cleared;
    }
    next[cell] = kCountryRoadUntouched;
    return next;
  }

  /// One proved segment for the hint, as the two cells it joins, with
  /// [lay] true to lay it and false to lift a segment the answer does
  /// not hold. The board is proved unique at deal time, so every
  /// segment of the stored loop, and the absence of every other
  /// segment, is a proved fact; the hint reads that proof rather than
  /// re-solving. Missing segments are hinted before wrong ones: laying
  /// loop is the move the player came for.
  ({int from, int to, bool lay})? hint(
    CountryRoadPuzzle puzzle,
    List<int> pieces,
  ) {
    final n = kCountryRoadSize;
    ({int from, int to, bool lay})? wrong;
    for (var cell = 0; cell < puzzle.cellCount; cell++) {
      for (final dir in const [kCountryRoadEast, kCountryRoadSouth]) {
        final nr = cell ~/ n + _dr[dir];
        final nc = cell % n + _dc[dir];
        if (nr >= n || nc >= n) continue;
        final next = nr * n + nc;
        final inAnswer = puzzle.solution[cell] & (1 << dir) != 0;
        final laid = pieces[cell] > 0 &&
            pieces[cell] & (1 << dir) != 0 &&
            pieces[next] > 0 &&
            pieces[next] & (1 << countryRoadOpposite(dir)) != 0;
        if (inAnswer && !laid) return (from: cell, to: next, lay: true);
        if (!inAnswer && laid) {
          wrong ??= (from: cell, to: next, lay: false);
        }
      }
    }
    return wrong;
  }

  /// Applies a hint segment. Laying writes both reciprocal links, and
  /// clears an unused mark on either cell; lifting removes both links.
  /// A cell that would gain a third link keeps the two it has plus the
  /// proved one only when the player first lifts something: to stay
  /// honest the hint instead replaces the piece with its proved links
  /// when it is already full of wrong links. Every link written is
  /// part of the proved loop.
  List<int> applyHint(
    CountryRoadPuzzle puzzle,
    List<int> pieces,
    ({int from, int to, bool lay}) found,
  ) {
    final n = kCountryRoadSize;
    final dr = found.to ~/ n - found.from ~/ n;
    final dc = found.to % n - found.from % n;
    var dir = -1;
    for (var d = 0; d < 4; d++) {
      if (_dr[d] == dr && _dc[d] == dc) dir = d;
    }
    final next = [...pieces];
    if (!found.lay) {
      for (final entry in [(found.from, dir), (found.to, countryRoadOpposite(dir))]) {
        final piece = next[entry.$1];
        if (piece <= 0) continue;
        final cleared = piece & ~(1 << entry.$2);
        next[entry.$1] = cleared == 0 ? kCountryRoadUntouched : cleared;
      }
      return next;
    }
    for (final entry in [(found.from, dir), (found.to, countryRoadOpposite(dir))]) {
      final cell = entry.$1;
      final piece = next[cell] > 0 ? next[cell] : 0;
      final laid = piece | (1 << entry.$2);
      next[cell] = countryRoadLinkCount(laid) <= 2
          ? laid
          : puzzle.solution[cell];
    }
    return next;
  }

  /// The finished board in the player's vocabulary.
  List<int> solvedPieces(CountryRoadPuzzle puzzle) => [
        for (final mask in puzzle.solution)
          mask == 0 ? kCountryRoadUnused : mask,
      ];
}
