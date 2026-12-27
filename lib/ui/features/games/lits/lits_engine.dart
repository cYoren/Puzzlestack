import 'dart:math';

/// LITS: shade one tetromino in every outlined region.
///
/// The tetromino is an L, I, T or S. Rotations and reflections count as
/// the same shape, so S includes Z and L includes J. The O tetromino
/// never appears, it is a 2x2 block. All shaded cells form one
/// orthogonally connected group, no 2x2 block is fully shaded anywhere,
/// including across region borders, and two tetrominoes of the same
/// shape may not touch orthogonally. Diagonal touching is fine.
///
/// Boards are a pregenerated pool, not dealt by a live generator.
/// Border refinement is mandatory for LITS: random tight regions around
/// a valid solution are essentially never unique (0 of 35 unrefined 6x6
/// candidates in the stress test), and the hill-climb that fixes the
/// borders costs about a second per board in the Python mirror. That is
/// a build-time cost, not a deal-time cost. So the mirror generated the
/// pool below with border refinement, accepted only boards the exact
/// solver counts as unique and the no-branching propagator finishes,
/// and embedded them as compact strings. This engine carries the same
/// propagator and exact solver, and the tests re-prove every pool board
/// from its regions alone, so the pool cannot quietly rot. Rules only,
/// own generator and solvers, no copied code.
enum LitsSize {
  /// Easy tier: 6 rows by 5 cols, 5 regions, 20 shaded cells.
  easy(rows: 6, cols: 5, regionCount: 5),

  /// Feed deal: 6x6, 6 regions, 24 shaded cells.
  feed(rows: 6, cols: 6, regionCount: 6);

  const LitsSize({
    required this.rows,
    required this.cols,
    required this.regionCount,
  });

  final int rows;
  final int cols;
  final int regionCount;

  int get cellCount => rows * cols;

  /// Shaded cells in the answer: one tetromino per region.
  int get shadedTarget => regionCount * 4;
}

/// The four tetromino shapes that may appear. Reflections are the same
/// shape: S covers Z, L covers J. There is no O.
enum LitsShape { l, i, t, s }

/// What the player has done to a cell. Three states: unknown is not
/// empty, or a dealt board would look decided from the first frame.
/// Empty is a note the player makes, never a requirement: the win check
/// reads the shaded cells only.
const int kLitsUnknown = 0;
const int kLitsShaded = 1;
const int kLitsEmpty = 2;

/// The mark one tap on [mark] produces: unknown, shaded, empty, unknown.
int nextLitsMark(int mark) => switch (mark) {
      kLitsUnknown => kLitsShaded,
      kLitsShaded => kLitsEmpty,
      _ => kLitsUnknown,
    };

/// Maps a solution cell to the player vocabulary.
int litsMarkOfSolution(bool isShaded) =>
    isShaded ? kLitsShaded : kLitsEmpty;

/// A LITS board: the region partition the player sees, and the one
/// shading that satisfies the rules inside it.
class LitsPuzzle {
  LitsPuzzle({
    required this.size,
    required this.regions,
    required this.solution,
  })  : assert(regions.length == size.cellCount),
        assert(solution.length == size.cellCount);

  /// Parses one pool entry: region digits, a slash, then solution bits,
  /// both row-major. Region ids are single digits, which holds while a
  /// board has at most 10 regions.
  factory LitsPuzzle.fromEncoded(LitsSize size, String encoded) {
    final parts = encoded.split('/');
    assert(parts.length == 2);
    assert(parts[0].length == size.cellCount);
    assert(parts[1].length == size.cellCount);
    return LitsPuzzle(
      size: size,
      regions: [
        for (final ch in parts[0].split('')) int.parse(ch),
      ],
      solution: [
        for (final ch in parts[1].split('')) ch == '1',
      ],
    );
  }

  final LitsSize size;

  /// Per cell: the region it belongs to, 0 to regionCount - 1.
  final List<int> regions;

  /// Per cell: true when shaded in the unique answer.
  final List<bool> solution;

  int get rows => size.rows;

  int get cols => size.cols;

  int get cellCount => size.cellCount;

  int get regionCount => size.regionCount;

  /// Stable identity of the dealt board, for avoiding immediate repeats.
  String get key =>
      '${regions.join()}/${solution.map((b) => b ? 1 : 0).join()}';

  List<int> regionCells(int region) => [
        for (var cell = 0; cell < cellCount; cell++)
          if (regions[cell] == region) cell,
      ];

  int regionSize(int region) => regionCells(region).length;

  List<int> neighbours(int cell) {
    final row = cell ~/ cols;
    final col = cell % cols;
    return [
      if (row > 0) cell - cols,
      if (row + 1 < rows) cell + cols,
      if (col > 0) cell - 1,
      if (col + 1 < cols) cell + 1,
    ];
  }

  /// Shaded cells of [region] in the player's marks.
  List<int> shadedInRegion(List<int> marks, int region) => [
        for (final cell in regionCells(region))
          if (marks[cell] == kLitsShaded) cell,
      ];

  int shadedCount(List<int> marks) =>
      marks.where((mark) => mark == kLitsShaded).length;

  /// The shape [cells] forms, or null when they are not one L, I, T or S
  /// tetromino. Reflections classify as the same shape, and the O
  /// tetromino (a 2x2 block) classifies as null on purpose.
  LitsShape? shapeOfCells(List<int> cells) {
    if (cells.length != 4) return null;
    final coords = [
      for (final cell in cells) (cell ~/ cols, cell % cols),
    ];
    return LitsEngine.shapeOfCoords(coords);
  }

  /// The shape the player has shaded in [region], when it is exactly one
  /// valid tetromino, else null.
  LitsShape? shapeOfRegion(List<int> marks, int region) =>
      shapeOfCells(shadedInRegion(marks, region));

  /// The shape of [region] in the stored answer.
  LitsShape? solutionShape(int region) => shapeOfCells([
        for (final cell in regionCells(region))
          if (solution[cell]) cell,
      ]);

  /// Cells that break a visible rule on the player's own marks: a full
  /// 2x2 block, a region shaded past four cells, a region whose four
  /// shaded cells are not a tetromino, or the touching cells of two
  /// same-shape tetrominoes. Feedback on the marks alone, so it leaks
  /// nothing about the answer.
  Set<int> conflicts(List<int> marks) {
    final bad = <int>{};
    for (var row = 0; row + 1 < rows; row++) {
      for (var col = 0; col + 1 < cols; col++) {
        final block = [
          row * cols + col,
          row * cols + col + 1,
          (row + 1) * cols + col,
          (row + 1) * cols + col + 1,
        ];
        if (block.every((cell) => marks[cell] == kLitsShaded)) {
          bad.addAll(block);
        }
      }
    }
    final shapes = <int, LitsShape?>{};
    for (var region = 0; region < regionCount; region++) {
      final shaded = shadedInRegion(marks, region);
      shapes[region] = shapeOfCells(shaded);
      if (shaded.length > 4 || (shaded.length == 4 && shapes[region] == null)) {
        bad.addAll(shaded);
      }
    }
    for (var a = 0; a < regionCount; a++) {
      for (var b = a + 1; b < regionCount; b++) {
        final shape = shapes[a];
        if (shape == null || shape != shapes[b]) continue;
        for (final cell in shadedInRegion(marks, a)) {
          for (final other in neighbours(cell)) {
            if (regions[other] == b && marks[other] == kLitsShaded) {
              bad.add(cell);
              bad.add(other);
            }
          }
        }
      }
    }
    return bad;
  }

  /// True when the shaded cells satisfy every rule: one L, I, T or S
  /// tetromino per region, no full 2x2, all shaded connected, and no
  /// two same-shape tetrominoes touching orthogonally.
  ///
  /// Judged by the rules, not by comparing against the stored answer,
  /// so the win test states the game rather than the pool's memory of
  /// it. Empty notes are not required: four shaded cells per region
  /// already pin every other cell empty.
  bool isSolvedMarks(List<int> marks) {
    if (marks.length != cellCount) return false;
    final shapes = <LitsShape>[];
    final shaded = <int>[];
    for (var region = 0; region < regionCount; region++) {
      final cells = shadedInRegion(marks, region);
      final shape = shapeOfCells(cells);
      if (shape == null) return false;
      shapes.add(shape);
      shaded.addAll(cells);
    }
    for (var row = 0; row + 1 < rows; row++) {
      for (var col = 0; col + 1 < cols; col++) {
        final block = [
          row * cols + col,
          row * cols + col + 1,
          (row + 1) * cols + col,
          (row + 1) * cols + col + 1,
        ];
        if (block.every((cell) => marks[cell] == kLitsShaded)) return false;
      }
    }
    for (var a = 0; a < regionCount; a++) {
      for (var b = a + 1; b < regionCount; b++) {
        if (shapes[a] != shapes[b]) continue;
        for (final cell in shadedInRegion(marks, a)) {
          for (final other in neighbours(cell)) {
            if (regions[other] == b && marks[other] == kLitsShaded) {
              return false;
            }
          }
        }
      }
    }
    // One orthogonally connected group of shaded cells.
    final shadedSet = shaded.toSet();
    final seen = <int>{shaded.first};
    final stack = [shaded.first];
    while (stack.isNotEmpty) {
      final cell = stack.removeLast();
      for (final other in neighbours(cell)) {
        if (shadedSet.contains(other) && seen.add(other)) {
          stack.add(other);
        }
      }
    }
    return seen.length == shadedSet.length;
  }
}

/// The result of running no-branching propagation over a board.
class LitsPropagation {
  const LitsPropagation({
    required this.marks,
    required this.consistent,
    required this.rounds,
    required this.domainSizes,
  });

  /// Per cell: [kLitsShaded] when every surviving placement of its
  /// region shades it, [kLitsEmpty] when no surviving placement does,
  /// [kLitsUnknown] while the region is still undecided there.
  final List<int> marks;

  /// False when some region has no placement left.
  final bool consistent;

  final int rounds;

  /// Surviving placements per region when propagation stopped.
  final List<int> domainSizes;

  bool get solved =>
      consistent && domainSizes.every((count) => count == 1);

  int get decided =>
      marks.where((mark) => mark != kLitsUnknown).length;
}

/// One tetromino placement inside one region.
class _Placement {
  const _Placement(this.shape, this.cells, this.mask, this.adjMask);

  final LitsShape shape;
  final List<int> cells;

  /// Bitmask of [cells]. BigInt, not int: a 36-cell board overflows
  /// the 32-bit bitwise ops Dart compiles to on the web.
  final BigInt mask;

  /// Bitmask of the cells orthogonally next to [cells], outside it.
  final BigInt adjMask;
}

class LitsEngine {
  const LitsEngine();

  // ------------------------------------------------------------- pool deal

  static final Map<LitsSize, List<LitsPuzzle>> _pools = {};

  /// Every pregenerated board of [size], parsed once.
  List<LitsPuzzle> pool(LitsSize size) => _pools.putIfAbsent(
        size,
        () => [
          for (final encoded in _encodedPool(size))
            LitsPuzzle.fromEncoded(size, encoded),
        ],
      );

  int poolSize(LitsSize size) => _encodedPool(size).length;

  /// One board from the pool. Dealing never generates: the border
  /// refinement that makes a board unique already ran at build time in
  /// the mirror, and the tests re-prove each pool entry.
  LitsPuzzle generate(LitsSize size, {Random? random}) {
    final boards = pool(size);
    final rng = random ?? Random();
    return boards[rng.nextInt(boards.length)];
  }

  List<String> _encodedPool(LitsSize size) => switch (size) {
        LitsSize.easy => _easyPool,
        LitsSize.feed => _feedPool,
      };

  // ------------------------------------------------------- shape vocabulary

  static const Map<LitsShape, List<(int, int)>> _baseShapes = {
    LitsShape.l: [(0, 0), (1, 0), (2, 0), (2, 1)],
    LitsShape.i: [(0, 0), (1, 0), (2, 0), (3, 0)],
    LitsShape.t: [(0, 0), (0, 1), (0, 2), (1, 1)],
    LitsShape.s: [(0, 1), (0, 2), (1, 0), (1, 1)],
  };

  /// Every orientation of every shape, reflections included, normalised
  /// to the origin and deduplicated. S and its mirror Z land in the
  /// same set, which is the same-shape rule stated as data.
  static final Map<LitsShape, List<List<(int, int)>>> orientations = {
    for (final entry in _baseShapes.entries)
      entry.key: _orientationsOf(entry.value),
  };

  static List<List<(int, int)>> _orientationsOf(List<(int, int)> cells) {
    final seen = <String>{};
    final out = <List<(int, int)>>[];
    var current = cells;
    for (var turn = 0; turn < 4; turn++) {
      for (final variant in [
        current,
        [for (final (r, c) in current) (r, -c)],
      ]) {
        final minRow = variant.map((p) => p.$1).reduce(min);
        final minCol = variant.map((p) => p.$2).reduce(min);
        final norm = [
          for (final (r, c) in variant) (r - minRow, c - minCol),
        ]..sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
        if (seen.add(norm.toString())) out.add(norm);
      }
      current = [for (final (r, c) in current) (c, -r)];
    }
    return out;
  }

  /// The shape four coordinates form, or null for anything else,
  /// including the O tetromino and disconnected sets.
  static LitsShape? shapeOfCoords(List<(int, int)> coords) {
    if (coords.length != 4) return null;
    final minRow = coords.map((p) => p.$1).reduce(min);
    final minCol = coords.map((p) => p.$2).reduce(min);
    final norm = [
      for (final (r, c) in coords) (r - minRow, c - minCol),
    ]..sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
    for (final entry in orientations.entries) {
      for (final orient in entry.value) {
        var same = true;
        for (var i = 0; i < 4; i++) {
          if (orient[i] != norm[i]) {
            same = false;
            break;
          }
        }
        if (same) return entry.key;
      }
    }
    return null;
  }

  // -------------------------------------------------------------- placements

  /// Every tetromino placement that fits inside each region.
  List<List<_Placement>> _domains(LitsPuzzle puzzle) {
    final domains = <List<_Placement>>[
      for (var region = 0; region < puzzle.regionCount; region++)
        <_Placement>[],
    ];
    for (final entry in orientations.entries) {
      for (final orient in entry.value) {
        final height = orient.map((p) => p.$1).reduce(max) + 1;
        final width = orient.map((p) => p.$2).reduce(max) + 1;
        for (var row = 0; row + height <= puzzle.rows; row++) {
          for (var col = 0; col + width <= puzzle.cols; col++) {
            final cells = [
              for (final (dr, dc) in orient)
                (row + dr) * puzzle.cols + (col + dc),
            ];
            final region = puzzle.regions[cells.first];
            if (!cells.every((cell) => puzzle.regions[cell] == region)) {
              continue;
            }
            var mask = BigInt.zero;
            var adjMask = BigInt.zero;
            for (final cell in cells) {
              mask |= BigInt.one << cell;
            }
            for (final cell in cells) {
              for (final other in puzzle.neighbours(cell)) {
                if (mask & (BigInt.one << other) == BigInt.zero) {
                  adjMask |= BigInt.one << other;
                }
              }
            }
            domains[region].add(_Placement(entry.key, cells, mask, adjMask));
          }
        }
      }
    }
    return domains;
  }

  List<BigInt> _blockMasks(LitsPuzzle puzzle) => [
        for (var row = 0; row + 1 < puzzle.rows; row++)
          for (var col = 0; col + 1 < puzzle.cols; col++)
            (BigInt.one << (row * puzzle.cols + col)) |
                (BigInt.one << (row * puzzle.cols + col + 1)) |
                (BigInt.one << ((row + 1) * puzzle.cols + col)) |
                (BigInt.one << ((row + 1) * puzzle.cols + col + 1)),
      ];

  bool _hasFullBlock(BigInt mask, List<BigInt> blocks) =>
      blocks.any((block) => mask & block == block);

  /// Two placements from different regions can coexist when they are
  /// not the same shape touching orthogonally and together fill no 2x2.
  bool _compatible(_Placement a, _Placement b, List<BigInt> blocks) {
    if (a.shape == b.shape && a.adjMask & b.mask != BigInt.zero) {
      return false;
    }
    return !_hasFullBlock(a.mask | b.mask, blocks);
  }

  /// True when every shaded cell of [shadedMask] reaches every other
  /// through [ground]. Used as the exact solver connectivity prune.
  bool _connectedWithin(BigInt shadedMask, BigInt ground, LitsPuzzle puzzle) {
    var start = 0;
    while (start < puzzle.cellCount &&
        shadedMask & (BigInt.one << start) == BigInt.zero) {
      start++;
    }
    if (start >= puzzle.cellCount) return true;
    final seen = <int>{start};
    final stack = [start];
    while (stack.isNotEmpty) {
      final cell = stack.removeLast();
      for (final other in puzzle.neighbours(cell)) {
        if (ground & (BigInt.one << other) != BigInt.zero &&
            seen.add(other)) {
          stack.add(other);
        }
      }
    }
    for (var cell = 0; cell < puzzle.cellCount; cell++) {
      if (shadedMask & (BigInt.one << cell) != BigInt.zero &&
          !seen.contains(cell)) {
        return false;
      }
    }
    return true;
  }

  // -------------------------------------------------------------- propagation

  /// No-branching candidate elimination: a placement survives only when
  /// every other region still has a placement compatible with it, and
  /// when it fills no 2x2 against cells other regions shade in every
  /// surviving placement. This is the propagator the pool was accepted
  /// by, ported from the mirror, so a dealt board finishes by logic
  /// alone with no guessing.
  LitsPropagation propagate(LitsPuzzle puzzle) {
    final blocks = _blockMasks(puzzle);
    var domains = _domains(puzzle);
    var rounds = 0;

    LitsPropagation done(bool consistent) {
      final marks = List<int>.filled(puzzle.cellCount, kLitsUnknown);
      for (var region = 0; region < puzzle.regionCount; region++) {
        final domain = domains[region];
        if (domain.isEmpty) continue;
        var forced = domain.first.mask;
        var possible = BigInt.zero;
        for (final placement in domain) {
          forced &= placement.mask;
          possible |= placement.mask;
        }
        for (final cell in puzzle.regionCells(region)) {
          if (forced & (BigInt.one << cell) != BigInt.zero) {
            marks[cell] = kLitsShaded;
          } else if (possible & (BigInt.one << cell) == BigInt.zero) {
            marks[cell] = kLitsEmpty;
          }
        }
      }
      return LitsPropagation(
        marks: marks,
        consistent: consistent,
        rounds: rounds,
        domainSizes: [for (final domain in domains) domain.length],
      );
    }

    while (true) {
      if (domains.any((domain) => domain.isEmpty)) return done(false);
      final forced = <BigInt>[];
      for (final domain in domains) {
        var mask = domain.first.mask;
        for (final placement in domain) {
          mask &= placement.mask;
        }
        forced.add(mask);
      }
      var changed = false;
      final next = <List<_Placement>>[];
      for (var region = 0; region < puzzle.regionCount; region++) {
        var othersForced = BigInt.zero;
        for (var other = 0; other < puzzle.regionCount; other++) {
          if (other != region) othersForced |= forced[other];
        }
        final keep = <_Placement>[];
        for (final placement in domains[region]) {
          if (_hasFullBlock(placement.mask | othersForced, blocks)) {
            continue;
          }
          var supported = true;
          for (var other = 0; other < puzzle.regionCount; other++) {
            if (other == region) continue;
            if (!domains[other]
                .any((q) => _compatible(placement, q, blocks))) {
              supported = false;
              break;
            }
          }
          if (supported) keep.add(placement);
        }
        if (keep.length != domains[region].length) changed = true;
        next.add(keep);
      }
      domains = next;
      if (!changed) return done(true);
      rounds++;
      if (rounds > 60) return done(true);
    }
  }

  // ------------------------------------------------------------ exact solver

  /// Every shading the regions allow, counted up to [limit].
  ///
  /// Backtracking over region placements with pairwise compatibility,
  /// the 2x2 ban, and a connectivity prune: the shaded cells so far
  /// must stay in one piece of the ground still open to shading (the
  /// shaded cells plus every cell of an unassigned region), or the
  /// finished shading can never connect. The prune asks only about
  /// shaded cells, not the whole open ground: open ground can be cut
  /// off in a corner no tetromino needs, and pruning on that would
  /// throw away real answers. Independent of the propagator on
  /// purpose, so a propagation bug cannot bless itself.
  List<List<bool>> exactSolutions(LitsPuzzle puzzle, {int limit = 2}) {
    final blocks = _blockMasks(puzzle);
    final domains = _domains(puzzle);
    final regionMasks = <BigInt>[];
    for (var region = 0; region < puzzle.regionCount; region++) {
      var mask = BigInt.zero;
      for (final cell in puzzle.regionCells(region)) {
        mask |= BigInt.one << cell;
      }
      regionMasks.add(mask);
    }
    final solutions = <List<bool>>[];
    final assigned = <int, _Placement>{};

    bool maskConnected(BigInt mask) {
      if (mask == BigInt.zero) return false;
      var start = 0;
      while (mask & (BigInt.one << start) == BigInt.zero) {
        start++;
      }
      final seen = <int>{start};
      final stack = [start];
      while (stack.isNotEmpty) {
        final cell = stack.removeLast();
        for (final other in puzzle.neighbours(cell)) {
          if (mask & (BigInt.one << other) != BigInt.zero &&
              seen.add(other)) {
            stack.add(other);
          }
        }
      }
      var total = 0;
      for (var cell = 0; cell < puzzle.cellCount; cell++) {
        if (mask & (BigInt.one << cell) != BigInt.zero) total++;
      }
      return seen.length == total;
    }

    void search(BigInt shadedMask) {
      if (solutions.length >= limit) return;
      if (assigned.length == puzzle.regionCount) {
        if (maskConnected(shadedMask)) {
          solutions.add([
            for (var cell = 0; cell < puzzle.cellCount; cell++)
              shadedMask & (BigInt.one << cell) != BigInt.zero,
          ]);
        }
        return;
      }
      var bestRegion = -1;
      List<_Placement>? bestOptions;
      for (var region = 0; region < puzzle.regionCount; region++) {
        if (assigned.containsKey(region)) continue;
        final options = [
          for (final placement in domains[region])
            if (!_hasFullBlock(shadedMask | placement.mask, blocks) &&
                assigned.values
                    .every((q) => _compatible(placement, q, blocks)))
              placement,
        ];
        if (bestOptions == null || options.length < bestOptions.length) {
          bestRegion = region;
          bestOptions = options;
          if (options.length <= 1) break;
        }
      }
      if (bestOptions == null || bestOptions.isEmpty) return;
      for (final placement in bestOptions) {
        assigned[bestRegion] = placement;
        final nextMask = shadedMask | placement.mask;
        var potential = nextMask;
        for (var region = 0; region < puzzle.regionCount; region++) {
          if (!assigned.containsKey(region)) {
            potential |= regionMasks[region];
          }
        }
        if (_connectedWithin(nextMask, potential, puzzle)) {
          search(nextMask);
        }
        assigned.remove(bestRegion);
        if (solutions.length >= limit) return;
      }
    }

    search(BigInt.zero);
    return solutions;
  }

  /// Answers the regions allow, counted up to [limit].
  int countSolutions(LitsPuzzle puzzle, {int limit = 2}) =>
      exactSolutions(puzzle, limit: limit).length;

  // ------------------------------------------------------------------- rules

  bool isSolved(LitsPuzzle puzzle, List<int> marks) =>
      puzzle.isSolvedMarks(marks);

  /// A cell propagation proves, in the player's vocabulary, that the
  /// player has not already marked that way. The caller applies it: an
  /// outline cannot say shaded or empty, and a second hint must move on.
  ({int cell, int value})? hint(LitsPuzzle puzzle, List<int> marks) {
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

// Pregenerated pool, embedded as compact data. Each entry is region
// digits, a slash, then solution bits, row-major. Generated at build
// time by the Python mirror with border refinement, accepted only when
// unique, no-guess by propagation, and showing at least three shapes.
// The mirror script and its numbers are recorded in NOTES.md.

const List<String> _easyPool = [
  '344443402233002000120111201222/111111010011111001010111101001',
  '111441133410034002342023422233/111110100101111110101001011110',
  '444424112201123001230112311133/111011001110110111011010100111',
  '333440331400114200142001422214/111110100111011011101001011110',
  '333443311400014020140201422214/111110100111111100100101011110',
  '233312233142231402214000144400/011100101111101101011111110010',
  '333243322412204102041000411114/111011011111101100111111010000',
  '444334413241132113321000211022/111110101001111110010111100101',
  '144331143310443004032000222222/101011110110111110010110100111',
  '111132003322003224034440343333/111101010011110100111110110011',
  '444440044210022110021300013333/011111100101111110011000011111',
  '400224022340023400234111341133/000110101011111101011111110101',
  '333341131421114221042200400044/111100001010111111011010111101',
  '444441222410244100041300313333/000011111110101111111001001111',
  '444004340043301333112111222222/111101001101110110111011011100',
  '223332033120011201142041400444/111111001011011011100100101111',
  '333303110011004122241222422244/111100001111110101011110100111',
  '334443322432204321041210411100/110111010111111010101001011110',
  '000004011144441433213322133221/111101001111101010111111010010',
  '111441000410204122043222433334/100001111010011111011011111101',
  '444004000311103111031220322333/111101001011110010110110111011',
  '333224432243321400014410111111/111011011110010111101001001111',
  '332223221131111344013400144001/101101110110111110100111011010',
  '402114022140201400014033144333/101011011110101111110101000111',
  '444324433214032100321100211222/110100111001011111011011111001',
  '444442224420223000030013311113/001110110100111111011010101111',
  '112221422214442000443000333333/111111001010110110110110100111',
  '444444224412223111230012300023/001110110110111111010100111101',
  '444004400324413221132311323333/010111111001010111101001011111',
  '400114400143301332013220132221/101001111010011110011010111111',
  '444331441311113002230002322222/111110100111111010101111000011',
  '222442224300043000130111311333/111110101001111110010111101001',
  '221114220144201442013320133301/010111110110111110100101011110',
  '444004440341103110031222311233/111110101001111110010111100101',
  '333113322142201422014000144411/111011011111101100111111010000',
  '333223311230112000124041244411/011111100101011111101001011110',
  '000110201422014322143331433344/111101001011010011110100111111',
  '144441442312223120031000333333/011111001011111101011111100001',
  '444444211132211332013220022200/111001011110010110101011111101',
  '133331103241002444024240242222/101111101001110110101001011111',
  '444441114410112000220032233332/001110110100111111011010101111',
  '334441334211342111421010210002/110110111001011111010100101111',
  '000042201421114221143221433334/011111010110101111110001011110',
  '333334111344100411004400222222/011111010010101111111001001111',
  '400134001340113411234122342223/011000101011111101011010111111',
  '222142111422104000040334433344/110101011010100111110100111111',
  '222222114411004100441104433333/111100100111111101010010111110',
  '000000113011133122234224344443/001110110111001011111010111101',
];

const List<String> _feedPool = [
  '333333300004004444102554122255112255/001111011001110111101010101111111001',
  '555555111445331444300224300022333332/001111111010101111101010111111100001',
  '221105221005211005213335414335444555/101010101110111011101101100111111001',
  '333333111113502244500244505224555524/000111111101010101011101010111111101',
  '444440531100533102533102511122555552/111101010011011110110101101111110001',
  '444555442253422203112003111033000033/111111101010011101110111011101000101',
  '334222304422300422300441550111555555/111001101111110101011001101111111000',
  '444455404335003355003155111112222222/111101010111111101010001111101000111',
  '555555524444522433002213001213011113/111100010111011101101001111001101111',
  '300111330001352211552114522414522444/101000111110101011111110101001101111',
  '114444211454221155200153200053333333/001111111010101111101010111101000111',
  '540003540013544113541123542223442233/101110101010100111110101011111110101',
  '122225111225101115003315044335444435/011110001001011111110101101111111010',
  '200004222044212034511034515033555553/100101111111010101011110010011111101',
  '555555543333441223411122400112400002/111000101111101010111111101001101110',
  '443332544322544312501112500111550001/111111010101110001101111111010101100',
  '333332302222300024311044115544111554/111101010011011110010011111101010111',
  '311114331044300044002004222225555555/101111111001101101000111111101000111',
  '335555311245310244310224310044311004/111111100100110101010111011101010111',
  '005555300455330444330224100224111122/000111101010111111101001101110111011',
  '553333551113511222511224500044550044/111111101000111111010101011111001010',
  '332222302211300114330014350554555544/101111100010111110101011001001111111',
  '322222333112443311400015405005445555/101111111010100011111110100100101111',
  '333555132445112244011224011024000024/111111010001111101010111010001111101',
  '555544511144322114332104322104332004/111011101101100111101010111010101110',
  '333344331145221445211145200005222055/111111001010101011111001101111100101',
  '102244100234102234111234551133555553/010111011101010101111110001011111101',
  '144444111044221003222003533333555555/100111111101010110111010101111111000',
  '555553254443224403221103111003000033/111101100111111101101011111110000100',
  '444442400142550122550112500332500333/111101000101110101101111111010010111',
  '355555330052430222440211400111440000/101111110001011111101010101111111000',
  '444444555533533330222300223300211111/001111111010100111111101010011011110',
  '533332535532555522000221440011444441/111111100001110011011001101111111001',
  '000444033334013224011124551122555552/100111111101101010111010101111111000',
  '555222115233115233015223000244044444/111000101101110111010101111101100111',
  '201155200115200115222255433335444433/010101011101010111111101100110111011',
  '333355303115000115040125040225440022/111101010111111101010101010110110011',
  '333333300553000255012255014222114444/001111011010110111011101010100111111',
  '444443000433104423111223551123555122/000111111101010101011011101110111011',
  '555214522214552114000114300314333314/110101101101101001111111010010111110',
  '444455422055220005211115111315333311/111111010101111111100010000010111111',
  '000255002225033555133445133345113345/010101111111101001101111101010111010',
  '554444552233522203511103511003110033/111111101000111101010001010111111101',
  '555555500000222110332110332214344444/111000101111011010101110111010101111',
  '333333221113220013250013550443555444/111100010110111010101110101010111111',
  '444433425553222503122203111203111003/111001101111110101011011010010111110',
  '244444222000200005100155111115333333/101111110100101101101011111001001111',
  '335555355002315022311002311442344442/111111100100110101011111010101001111',
];
