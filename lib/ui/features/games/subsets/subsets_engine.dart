import 'dart:math';

/// Subsets: place all 16 subsets of four letters on a 4x4 grid.
///
/// Existing canon, not original: Subset Link (Inaba Naoki), under the
/// x-sheep name Subsets. Four letters A to D have exactly 16 subsets,
/// from the empty set to the full set, and each subset goes in one
/// cell, once each. Between side-adjacent cells a horseshoe sign
/// stands if and only if the two sets are comparable, with the open
/// end toward the superset: the smaller set sits at the closed end.
/// No sign means neither set contains the other, and that negative
/// rule is load bearing, not an absence of clue. Some sets are given.
/// The size is fixed by the bijection, so there is no smaller board.
///
/// A set is a 4-bit mask, bit 0 for A through bit 3 for D, so the
/// empty set is 0 and the full set is 15. An untouched cell is
/// [kSubsetsUnset], which is not the empty set: deciding a cell holds
/// no letters is a move, leaving it blank is not.
///
/// Boards are pregenerated, because building one is slow: the shed
/// stress test measured sign-optimised placement plus greedy given
/// choice at about 100 ms a board in Python (median 4 givens, median
/// 20 horseshoes of 24 adjacencies, where random placement needed a
/// median of 8 givens), and the mirror that built this pool measured
/// 0.235 s a board. The pool below was generated from the rules only,
/// never copied from any existing puzzle set, and every pooled board
/// was proved to have exactly one answer that propagation alone
/// finishes, so no dealt board needs a guess. Dealing applies a
/// letter permutation and a grid symmetry to a pooled board; both
/// preserve every sign, the givens count, uniqueness and the
/// propagation proof, and the engine tests re-prove dealt boards.
const int kSubsetsSize = 4;
const int kSubsetsCells = 16;
const int kSubsetsUnset = -1;

/// Sign between two adjacent cells, read from the first cell of an
/// edge toward the second.
const int kSubsetsIncomparable = 0;
const int kSubsetsSubset = 1;
const int kSubsetsSuperset = 2;

const List<String> kSubsetsLetters = ['A', 'B', 'C', 'D'];

/// Adjacencies in canonical order: right neighbour, then down
/// neighbour, cell by cell. 24 edges on a 4x4 grid.
final List<(int, int)> kSubsetsEdges = [
  for (var cell = 0; cell < kSubsetsCells; cell++) ...[
    if (cell % kSubsetsSize + 1 < kSubsetsSize) (cell, cell + 1),
    if (cell ~/ kSubsetsSize + 1 < kSubsetsSize)
      (cell, cell + kSubsetsSize),
  ],
];

/// The sign between set masks [a] and [b], from [a] toward [b]:
/// subset when [a] is strictly inside [b], superset when [b] is
/// strictly inside [a], incomparable otherwise. Equal sets are
/// incomparable here, and the all-different rule bans them anyway.
int subsetsRelation(int a, int b) {
  if (a != b && a & ~b == 0) return kSubsetsSubset;
  if (a != b && b & ~a == 0) return kSubsetsSuperset;
  return kSubsetsIncomparable;
}

bool subsetsRelOk(int sign, int a, int b) => subsetsRelation(a, b) == sign;

int subsetsLetterCount(int mask) {
  var count = 0;
  var rest = mask;
  while (rest != 0) {
    count += rest & 1;
    rest >>= 1;
  }
  return count;
}

/// A dealt Subsets board: the one answer, the givens the player
/// starts from, and the signs read off the answer.
class SubsetsPuzzle {
  SubsetsPuzzle({required this.solution, required this.givens})
      : signs = [
          for (final edge in kSubsetsEdges)
            subsetsRelation(solution[edge.$1], solution[edge.$2]),
        ];

  /// Per cell set mask in the solved position: a permutation of
  /// 0 to 15, every subset exactly once.
  final List<int> solution;

  /// Per cell given mask, or [kSubsetsUnset] where the player decides.
  final List<int> givens;

  /// Per edge sign, parallel to [kSubsetsEdges].
  final List<int> signs;

  int get rows => kSubsetsSize;
  int get cols => kSubsetsSize;
  int get cellCount => kSubsetsCells;

  int rowOf(int cell) => cell ~/ kSubsetsSize;
  int colOf(int cell) => cell % kSubsetsSize;

  bool isGiven(int cell) => givens[cell] != kSubsetsUnset;

  int get givenCount => givens.where((g) => g != kSubsetsUnset).length;

  int get signCount =>
      signs.where((s) => s != kSubsetsIncomparable).length;

  /// The entries the player starts from: givens in place, the rest
  /// unset.
  List<int> get initialEntries => List<int>.of(givens);
}

/// The result of solving a set of signs and givens.
class SubsetsSolveResult {
  const SubsetsSolveResult({
    required this.solutions,
    required this.propagationSolved,
    required this.provedMasks,
  });

  /// Answers found, capped at the limit asked for. Each answer is a
  /// per-cell mask list.
  final List<List<int>> solutions;

  /// True when propagation alone, with no branching, decided every
  /// cell and that board is the one answer. This is the no-guess gate.
  final bool propagationSolved;

  /// Per cell mask when propagation decided it, else [kSubsetsUnset].
  /// On a shipped board every cell is decided and this is the answer.
  final List<int> provedMasks;

  bool get isUnique => solutions.length == 1;
}

/// Pregenerated pool: 16 hex digits of solution masks in cell order, a
/// slash, then 4 hex digits of given-cell bits, bit i set when cell i
/// is given. Signs are derived from the solution, so they are not
/// stored. Built and re-verified by mirror/subsets_mirror.py.
const List<String> kSubsetsPool = [
  'd72c906e15483bfa/02a2',
  '8b13cfe7d546902a/0051',
  '91dc57240f6e3ba8/1016',
  '15c874da2f93e60b/2421',
  '8ea3b027156f9dc4/021c',
  '4e6203fa91dcb758/0425',
  '19d83f5ab4670ce2/008f',
  'eab04891cdf53627/1042',
  '3b10f9456ecd72a8/3007',
  '37def54601b2c98a/2003',
  '1d923fba64c8750e/0704',
  '2a93c8b7e01546fd/8012',
  'e8c92b310afd7564/2870',
  'f91bcd53a47026e8/0107',
  '2315b0d68c479fae/421a',
  '62f97310a8dcbe45/2d00',
  'd76e91f8054cab32/4220',
  '5d4c98e1b0fa3762/00d2',
  '451b67d8e20a93fc/a060',
  '754a1d6e20fc3b98/0407',
  'd49b8cf3176250ea/0824',
  '673de209ca8f45b1/0292',
  '23cd7b801ae69f45/7200',
  'f5d6c4e087a291b3/4208',
  '51b9403de62fa7c8/0409',
  'd5acf4e8760b9132/9024',
  'eabf6278035c91d4/0421',
  '89d3cf45ae07b261/4b02',
  '132b54ec07f8a69d/001b',
  '091de8f5ca26b374/1293',
  'be2698a70c3154fd/8348',
  '52760efda8c4b913/0609',
  '06b35471d8f9ce2a/2069',
  'ca8be29346f170d5/320a',
  'de26cf308b19a574/22d2',
  'a8ecb964fd372015/0428',
  'cea2d5891f40b376/64a0',
  '9d1b8f7ae623540c/0ac1',
  'fbae1984d50c3762/9202',
  '4cd5b097831fa2e6/100a',
  '4e27c8f3a9d5b106/8310',
  '98d30b17caf62e45/0b43',
  'e4d3ab57f916c802/0016',
  '98f31e07bac426d5/064d',
  '15763042ac8befd9/8183',
  '98abdef25c174036/8290',
  '9075b134af2e6d8c/2009',
  '3fa17c8d62e49b05/b041',
];

class SubsetsEngine {
  const SubsetsEngine();

  // --------------------------------------------------------------- dealing

  /// One proved board from the pool, under a random letter
  /// permutation and grid symmetry.
  SubsetsPuzzle generate({Random? random}) {
    final rng = random ?? Random();
    final entry = kSubsetsPool[rng.nextInt(kSubsetsPool.length)];
    final parsed = parsePoolEntry(entry);
    final perm = _letterPerms[rng.nextInt(_letterPerms.length)];
    final symmetry = rng.nextInt(8);
    return transform(parsed.$1, parsed.$2, perm, symmetry);
  }

  /// A pooled board exactly as stored, for tests and the mirror
  /// cross-check.
  SubsetsPuzzle poolPuzzle(int index) {
    final parsed = parsePoolEntry(kSubsetsPool[index]);
    return SubsetsPuzzle(solution: parsed.$1, givens: parsed.$2);
  }

  (List<int>, List<int>) parsePoolEntry(String entry) {
    final parts = entry.split('/');
    final solution = [
      for (var i = 0; i < kSubsetsCells; i++)
        int.parse(parts[0][i], radix: 16),
    ];
    final bits = int.parse(parts[1], radix: 16);
    final givens = [
      for (var i = 0; i < kSubsetsCells; i++)
        bits & (1 << i) != 0 ? solution[i] : kSubsetsUnset,
    ];
    return (solution, givens);
  }

  /// All 24 letter permutations, generated once.
  static final List<List<int>> _letterPerms = [
    for (var a = 0; a < 4; a++)
      for (var b = 0; b < 4; b++)
        if (b != a)
          for (var c = 0; c < 4; c++)
            if (c != a && c != b)
              [a, b, c, 6 - a - b - c],
  ];

  int permuteLetters(int mask, List<int> perm) {
    var out = 0;
    for (var letter = 0; letter < 4; letter++) {
      if (mask & (1 << letter) != 0) out |= 1 << perm[letter];
    }
    return out;
  }

  /// Where [cell] moves under one of the 8 grid symmetries.
  int dihedral(int cell, int symmetry) {
    final r = cell ~/ kSubsetsSize;
    final c = cell % kSubsetsSize;
    final n = kSubsetsSize;
    final (nr, nc) = switch (symmetry) {
      0 => (r, c),
      1 => (c, n - 1 - r),
      2 => (n - 1 - r, n - 1 - c),
      3 => (n - 1 - c, r),
      4 => (r, n - 1 - c),
      5 => (n - 1 - r, c),
      6 => (c, r),
      _ => (n - 1 - c, n - 1 - r),
    };
    return nr * n + nc;
  }

  /// [solution] and [givens] under a letter permutation and a grid
  /// symmetry. Containment survives relabelling letters and adjacency
  /// survives the symmetry, so signs, uniqueness and the propagation
  /// proof carry over unchanged.
  SubsetsPuzzle transform(
    List<int> solution,
    List<int> givens,
    List<int> perm,
    int symmetry,
  ) {
    final newSolution = List<int>.filled(kSubsetsCells, 0);
    final newGivens = List<int>.filled(kSubsetsCells, kSubsetsUnset);
    for (var cell = 0; cell < kSubsetsCells; cell++) {
      final moved = dihedral(cell, symmetry);
      newSolution[moved] = permuteLetters(solution[cell], perm);
      if (givens[cell] != kSubsetsUnset) {
        newGivens[moved] = newSolution[moved];
      }
    }
    return SubsetsPuzzle(solution: newSolution, givens: newGivens);
  }

  // ---------------------------------------------------------------- solver

  /// Exact solver over signs and givens: propagation (candidate arc
  /// consistency on every sign, all-different singles, hidden
  /// singles), then branching only when propagation stalls. A leaf
  /// counts only when it obeys the full rule.
  SubsetsSolveResult solve(
    List<int> signs,
    List<int> givens, {
    int limit = 2,
  }) {
    final domains = [
      for (var cell = 0; cell < kSubsetsCells; cell++)
        givens[cell] != kSubsetsUnset
            ? {givens[cell]}
            : {for (var v = 0; v < 16; v++) v},
    ];
    if (!_propagate(signs, domains)) {
      return SubsetsSolveResult(
        solutions: const [],
        propagationSolved: false,
        provedMasks: List<int>.filled(kSubsetsCells, kSubsetsUnset),
      );
    }
    final provedMasks = [
      for (final domain in domains)
        domain.length == 1 ? domain.first : kSubsetsUnset,
    ];
    final decided = domains.every((domain) => domain.length == 1);
    final solutions = <List<int>>[];

    void search(List<Set<int>> dom) {
      if (solutions.length >= limit) return;
      final next = [for (final domain in dom) Set<int>.of(domain)];
      if (!_propagate(signs, next)) return;
      var best = -1;
      var bestLength = 99;
      for (var cell = 0; cell < kSubsetsCells; cell++) {
        final length = next[cell].length;
        if (length > 1 && length < bestLength) {
          bestLength = length;
          best = cell;
        }
      }
      if (best < 0) {
        final chosen = [for (final domain in next) domain.first];
        if (isLegalEntries(signs, chosen)) solutions.add(chosen);
        return;
      }
      final values = next[best].toList()..sort();
      for (final value in values) {
        final branch = [for (final domain in next) Set<int>.of(domain)];
        branch[best] = {value};
        search(branch);
        if (solutions.length >= limit) return;
      }
    }

    search(domains);
    return SubsetsSolveResult(
      solutions: solutions,
      propagationSolved: decided && solutions.length == 1,
      provedMasks: provedMasks,
    );
  }

  int countSolutions(SubsetsPuzzle puzzle, {int limit = 2}) =>
      solve(puzzle.signs, puzzle.givens, limit: limit).solutions.length;

  bool propagationSolves(SubsetsPuzzle puzzle) =>
      solve(puzzle.signs, puzzle.givens).propagationSolved;

  bool _propagate(List<int> signs, List<Set<int>> domains) {
    var changed = true;
    while (changed) {
      changed = false;
      final placed = <int>[];
      for (final domain in domains) {
        if (domain.length == 1) placed.add(domain.first);
      }
      if (placed.toSet().length != placed.length) return false;
      final placedSet = placed.toSet();
      for (var cell = 0; cell < kSubsetsCells; cell++) {
        if (domains[cell].length > 1) {
          final before = domains[cell].length;
          domains[cell].removeAll(placedSet);
          if (domains[cell].length != before) changed = true;
        }
      }
      for (var e = 0; e < kSubsetsEdges.length; e++) {
        final (a, b) = kSubsetsEdges[e];
        final sign = signs[e];
        final keepA = {
          for (final v in domains[a])
            if (domains[b].any((w) => subsetsRelOk(sign, v, w))) v,
        };
        final keepB = {
          for (final w in domains[b])
            if (domains[a].any((v) => subsetsRelOk(sign, v, w))) w,
        };
        if (keepA.length != domains[a].length) {
          domains[a] = keepA;
          changed = true;
        }
        if (keepB.length != domains[b].length) {
          domains[b] = keepB;
          changed = true;
        }
        if (domains[a].isEmpty || domains[b].isEmpty) return false;
      }
      for (var value = 0; value < 16; value++) {
        var homes = 0;
        var home = -1;
        for (var cell = 0; cell < kSubsetsCells; cell++) {
          if (domains[cell].contains(value)) {
            homes++;
            home = cell;
          }
        }
        if (homes == 0) return false;
        if (homes == 1 && domains[home].length > 1) {
          domains[home] = {value};
          changed = true;
        }
      }
      for (final domain in domains) {
        if (domain.isEmpty) return false;
      }
    }
    return true;
  }

  // ----------------------------------------------------------------- rules

  /// True when [entries] obey the rule the player is told: every cell
  /// decided, all 16 subsets exactly once, and every adjacency
  /// matching its sign, horseshoe if and only if comparable with the
  /// open end at the superset, no sign if and only if incomparable.
  /// Judged by the rules, not by equality with a stored answer.
  bool isLegalEntries(List<int> signs, List<int> entries) {
    if (entries.length != kSubsetsCells) return false;
    if (entries.any((v) => v < 0 || v > 15)) return false;
    if (entries.toSet().length != kSubsetsCells) return false;
    for (var e = 0; e < kSubsetsEdges.length; e++) {
      final (a, b) = kSubsetsEdges[e];
      if (!subsetsRelOk(signs[e], entries[a], entries[b])) return false;
    }
    return true;
  }

  bool isSolved(SubsetsPuzzle puzzle, List<int> entries) =>
      isLegalEntries(puzzle.signs, entries) &&
      [
        for (var cell = 0; cell < kSubsetsCells; cell++)
          if (puzzle.isGiven(cell)) entries[cell] == puzzle.givens[cell],
      ].every((ok) => ok);

  /// Cells whose entry repeats another decided cell. The board marks
  /// these, because each subset may be used once.
  Set<int> duplicateCells(List<int> entries) {
    final seen = <int, int>{};
    final duplicates = <int>{};
    for (var cell = 0; cell < entries.length; cell++) {
      final value = entries[cell];
      if (value == kSubsetsUnset) continue;
      final first = seen[value];
      if (first != null) {
        duplicates.add(first);
        duplicates.add(cell);
      } else {
        seen[value] = cell;
      }
    }
    return duplicates;
  }

  /// Edges whose two decided cells break their sign, including a
  /// comparable pair across a no-sign edge. The board colours these,
  /// so the negative rule gives feedback too.
  Set<int> brokenEdges(SubsetsPuzzle puzzle, List<int> entries) {
    final broken = <int>{};
    for (var e = 0; e < kSubsetsEdges.length; e++) {
      final (a, b) = kSubsetsEdges[e];
      if (entries[a] == kSubsetsUnset || entries[b] == kSubsetsUnset) {
        continue;
      }
      if (!subsetsRelOk(puzzle.signs[e], entries[a], entries[b])) {
        broken.add(e);
      }
    }
    return broken;
  }

  /// One cell the rules prove, for the hint: the first cell whose
  /// entry disagrees with the propagation proof, with the proved
  /// mask. The caller applies it, so a second hint is about a
  /// different cell. On a shipped board propagation decides every
  /// cell, so the proved mask is the answer.
  ({int cell, int mask})? hint(SubsetsPuzzle puzzle, List<int> entries) {
    final proved = solve(puzzle.signs, puzzle.givens).provedMasks;
    for (var cell = 0; cell < kSubsetsCells; cell++) {
      if (proved[cell] == kSubsetsUnset) continue;
      if (entries[cell] != proved[cell]) {
        return (cell: cell, mask: proved[cell]);
      }
    }
    return null;
  }
}
