import 'dart:math';

/// Mosaic: shade every cell black or white.
///
/// A clue number counts the black cells in the 3x3 block around it,
/// including the clue cell itself. A clue cell can end up black or white.
/// That inclusion is the whole difference from a minesweeper count, and it
/// is pinned by a test so it cannot drift.
///
/// The generator samples a smoothed-noise picture, clues every cell, then
/// greedily removes clues while basic plus subset propagation still solves
/// the board. Propagation is sound, so a fully propagated board has exactly
/// one answer. An independent exact solver (basic propagation plus
/// branching, count capped at 2) re-verifies every accepted board anyway:
/// a board ships only when both agree it is unique and finishable without
/// guessing. Rules only, own generator and solvers, no copied code.
enum MosaicSize {
  small(rows: 6, cols: 6),
  medium(rows: 7, cols: 7),
  large(rows: 8, cols: 8);

  const MosaicSize({required this.rows, required this.cols});

  final int rows;
  final int cols;

  int get cellCount => rows * cols;
}

/// What the player has done to a cell. Three states, three values: unknown
/// is not white, or a dealt board would look decided from the first frame.
const int kMosaicUnknown = 0;
const int kMosaicBlack = 1;
const int kMosaicWhite = 2;

/// The mark one tap on [mark] produces: unknown, black, white, unknown.
int nextMosaicMark(int mark) => switch (mark) {
      kMosaicUnknown => kMosaicBlack,
      kMosaicBlack => kMosaicWhite,
      _ => kMosaicUnknown,
    };

/// Maps a solution cell to the player vocabulary.
int mosaicMarkOfSolution(bool isBlack) =>
    isBlack ? kMosaicBlack : kMosaicWhite;

/// A Mosaic board: the clues the player sees, and the one picture that
/// satisfies them. A missing clue is null, never 0: 0 is a real clue that
/// forces its whole block white.
class MosaicPuzzle {
  MosaicPuzzle({
    required this.size,
    required this.clues,
    required this.solution,
  })  : assert(clues.length == size.cellCount),
        assert(solution.length == size.cellCount);

  final MosaicSize size;

  /// Per cell: the clue number, or null when the cell carries no clue.
  final List<int?> clues;

  /// Per cell: true when black in the unique answer.
  final List<bool> solution;

  int get rows => size.rows;

  int get cols => size.cols;

  int get cellCount => size.cellCount;

  int get clueCount => clues.where((clue) => clue != null).length;

  int get blackCount => solution.where((isBlack) => isBlack).length;

  double get fill => blackCount / cellCount;

  /// The 3x3 block around [cell], clipped at the edges, clue cell included.
  List<int> blockCells(int cell) {
    final row = cell ~/ cols;
    final col = cell % cols;
    return [
      for (var dr = -1; dr <= 1; dr++)
        for (var dc = -1; dc <= 1; dc++)
          if (row + dr >= 0 &&
              row + dr < rows &&
              col + dc >= 0 &&
              col + dc < cols)
            (row + dr) * cols + (col + dc),
    ];
  }

  /// Black cells in the block around [cell] in the answer, itself included.
  int countAroundSolution(int cell) =>
      blockCells(cell).where((other) => solution[other]).length;

  /// Black marks in the block around [cell] in the player's marks.
  int blackMarksAround(List<int> marks, int cell) =>
      blockCells(cell).where((other) => marks[other] == kMosaicBlack).length;

  /// True when the player's black count around a clue already matches it.
  /// Feedback on the player's own marks only, so it leaks nothing.
  bool isClueSatisfied(List<int> marks, int cell) {
    final clue = clues[cell];
    return clue != null && blackMarksAround(marks, cell) == clue;
  }

  /// True when every cell is decided and every clue count matches.
  ///
  /// Judged by the rule, not by comparing against the stored answer, so the
  /// win test states the game rather than the generator's memory of it.
  bool isSolvedMarks(List<int> marks) {
    if (marks.length != cellCount) return false;
    if (marks.any((mark) => mark == kMosaicUnknown)) return false;
    for (var cell = 0; cell < cellCount; cell++) {
      final clue = clues[cell];
      if (clue != null && blackMarksAround(marks, cell) != clue) return false;
    }
    return true;
  }
}

/// The result of running human-technique propagation over a clue set.
class MosaicPropagation {
  const MosaicPropagation({
    required this.marks,
    required this.consistent,
    required this.rounds,
    required this.subsetUses,
  });

  /// Per cell: [kMosaicUnknown], [kMosaicBlack] or [kMosaicWhite] as proved.
  final List<int> marks;

  /// False when the clues contradict themselves.
  final bool consistent;

  final int rounds;

  /// How many times the subset tier had to step in after basic stalled.
  final int subsetUses;

  bool get solved =>
      consistent && marks.every((mark) => mark != kMosaicUnknown);

  int get decided =>
      marks.where((mark) => mark != kMosaicUnknown).length;
}

class MosaicEngine {
  const MosaicEngine();

  // --------------------------------------------------------------- generator

  /// One board, or a throw.
  ///
  /// A target picture is accepted only when its fill is 0.30 to 0.70, the
  /// minimised clues still solve by basic plus subset propagation, basic
  /// rules alone do not finish it (that pool is the easy tier, not the feed
  /// deal), and the exact solver counts exactly one answer. Anything else
  /// is thrown away and resampled rather than dealt unproved.
  MosaicPuzzle generate(
    MosaicSize size, {
    Random? random,
    int attempts = 200,
  }) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final solution = _sampleTarget(size, rng);
      final clues = <int?>[
        for (var cell = 0; cell < size.cellCount; cell++)
          _countAround(size, solution, cell),
      ];
      // Greedy clue removal in random order: a clue goes only while the
      // board stays solvable by propagation alone, back to this picture.
      final order = [for (var cell = 0; cell < size.cellCount; cell++) cell]
        ..shuffle(rng);
      for (final cell in order) {
        final trial = [...clues];
        trial[cell] = null;
        final result = _propagate(size, trial, useSubset: true);
        if (result.solved && _matches(result.marks, solution)) {
          clues[cell] = null;
        }
      }
      final puzzle =
          MosaicPuzzle(size: size, clues: clues, solution: solution);
      if (puzzle.fill < 0.30 || puzzle.fill > 0.70) continue;
      if (_propagate(size, clues, useSubset: false).solved) continue;
      if (!_propagate(size, clues, useSubset: true).solved) continue;
      final answers = exactSolutions(puzzle, limit: 2);
      if (answers.length != 1) continue;
      if (!_sameSolution(answers.single, solution)) continue;
      return puzzle;
    }
    throw StateError(
      'could not build a unique ${size.rows}x${size.cols} Mosaic board in '
      '$attempts attempts',
    );
  }

  /// Smoothed noise thresholded to a target fill of 0.35 to 0.60, so the
  /// picture has organic shapes instead of speckle.
  List<bool> _sampleTarget(MosaicSize size, Random rng) {
    var vals = [
      for (var cell = 0; cell < size.cellCount; cell++) rng.nextDouble(),
    ];
    for (var pass = 0; pass < 2; pass++) {
      final out = List<double>.filled(size.cellCount, 0);
      for (var row = 0; row < size.rows; row++) {
        for (var col = 0; col < size.cols; col++) {
          var sum = 0.0;
          var count = 0;
          for (var dr = -1; dr <= 1; dr++) {
            for (var dc = -1; dc <= 1; dc++) {
              final r = row + dr;
              final c = col + dc;
              if (r < 0 || r >= size.rows || c < 0 || c >= size.cols) {
                continue;
              }
              sum += vals[r * size.cols + c];
              count++;
            }
          }
          out[row * size.cols + col] = sum / count;
        }
      }
      vals = out;
    }
    final fill = 0.35 + rng.nextDouble() * 0.25;
    final order = [for (var cell = 0; cell < size.cellCount; cell++) cell]
      ..sort((a, b) => vals[b].compareTo(vals[a]));
    final solution = List<bool>.filled(size.cellCount, false);
    final blackCells = (fill * size.cellCount).round();
    for (var i = 0; i < blackCells; i++) {
      solution[order[i]] = true;
    }
    return solution;
  }

  int _countAround(MosaicSize size, List<bool> solution, int cell) {
    final row = cell ~/ size.cols;
    final col = cell % size.cols;
    var count = 0;
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        final r = row + dr;
        final c = col + dc;
        if (r < 0 || r >= size.rows || c < 0 || c >= size.cols) continue;
        if (solution[r * size.cols + c]) count++;
      }
    }
    return count;
  }

  bool _matches(List<int> marks, List<bool> solution) {
    for (var cell = 0; cell < solution.length; cell++) {
      if (marks[cell] != mosaicMarkOfSolution(solution[cell])) return false;
    }
    return true;
  }

  bool _sameSolution(List<bool> a, List<bool> b) {
    if (a.length != b.length) return false;
    for (var cell = 0; cell < a.length; cell++) {
      if (a[cell] != b[cell]) return false;
    }
    return true;
  }

  // -------------------------------------------------------------- propagation

  /// Basic plus subset propagation over the puzzle's clues, from scratch.
  /// With [useSubset] false only single-clue forcing runs, which is how the
  /// generator (and the tests) tell a feed deal from a basic-only board.
  MosaicPropagation propagate(
    MosaicPuzzle puzzle, {
    bool useSubset = true,
  }) =>
      _propagate(puzzle.size, puzzle.clues, useSubset: useSubset);

  /// True when single-clue rules alone finish the board.
  bool isBasicOnly(MosaicPuzzle puzzle) =>
      _propagate(puzzle.size, puzzle.clues, useSubset: false).solved;

  MosaicPropagation _propagate(
    MosaicSize size,
    List<int?> clues, {
    required bool useSubset,
    List<int>? seed,
  }) {
    final marks = seed == null
        ? List<int>.filled(size.cellCount, kMosaicUnknown)
        : [...seed];
    final blocks = <({List<int> cells, int clue})>[
      for (var cell = 0; cell < size.cellCount; cell++)
        if (clues[cell] != null)
          (cells: _blockCells(size, cell), clue: clues[cell]!),
    ];
    var rounds = 0;
    var subsetUses = 0;

    MosaicPropagation done(bool consistent) => MosaicPropagation(
          marks: marks,
          consistent: consistent,
          rounds: rounds,
          subsetUses: subsetUses,
        );

    while (true) {
      rounds++;
      var changed = false;
      // Basic tier: one clue at a time. Needed blacks of 0 forces the
      // unknown block white; needed equal to the unknown count forces it
      // black.
      for (final block in blocks) {
        var blacks = 0;
        final unknown = <int>[];
        for (final cell in block.cells) {
          if (marks[cell] == kMosaicBlack) blacks++;
          if (marks[cell] == kMosaicUnknown) unknown.add(cell);
        }
        final need = block.clue - blacks;
        if (need < 0 || need > unknown.length) return done(false);
        if (unknown.isEmpty) continue;
        if (need == 0) {
          for (final cell in unknown) {
            marks[cell] = kMosaicWhite;
          }
          changed = true;
        } else if (need == unknown.length) {
          for (final cell in unknown) {
            marks[cell] = kMosaicBlack;
          }
          changed = true;
        }
      }
      if (changed) continue;
      if (!useSubset) break;

      // Subset tier, only reached when basic stalls: bound the blacks in
      // the overlap and in each difference of two clues, and decide a part
      // when its bound is forced to 0 or to its full size. No branching.
      final effective = <({Set<int> unknown, int need})>[];
      for (final block in blocks) {
        var blacks = 0;
        final unknown = <int>{};
        for (final cell in block.cells) {
          if (marks[cell] == kMosaicBlack) blacks++;
          if (marks[cell] == kMosaicUnknown) unknown.add(cell);
        }
        if (unknown.isNotEmpty) {
          effective.add((unknown: unknown, need: block.clue - blacks));
        }
      }
      final decidedBlack = <int>{};
      final decidedWhite = <int>{};
      for (var i = 0; i < effective.length; i++) {
        for (var j = i + 1; j < effective.length; j++) {
          final a = effective[i];
          final b = effective[j];
          final inter = a.unknown.intersection(b.unknown);
          if (inter.isEmpty) continue;
          final onlyA = a.unknown.difference(b.unknown);
          final onlyB = b.unknown.difference(a.unknown);
          final loInter = max(
            0,
            max(a.need - onlyA.length, b.need - onlyB.length),
          );
          final hiInter = min(inter.length, min(a.need, b.need));
          final parts = <({Set<int> cells, int lo, int hi})>[
            (cells: inter, lo: loInter, hi: hiInter),
            (cells: onlyA, lo: a.need - hiInter, hi: a.need - loInter),
            (cells: onlyB, lo: b.need - hiInter, hi: b.need - loInter),
          ];
          for (final part in parts) {
            if (part.cells.isEmpty) continue;
            if (part.hi <= 0) {
              decidedWhite.addAll(part.cells);
            } else if (part.lo >= part.cells.length) {
              decidedBlack.addAll(part.cells);
            }
          }
        }
      }
      if (decidedBlack.intersection(decidedWhite).isNotEmpty) {
        return done(false);
      }
      var applied = false;
      for (final cell in decidedBlack) {
        if (marks[cell] == kMosaicUnknown) {
          marks[cell] = kMosaicBlack;
          applied = true;
        }
      }
      for (final cell in decidedWhite) {
        if (marks[cell] == kMosaicUnknown) {
          marks[cell] = kMosaicWhite;
          applied = true;
        }
      }
      if (!applied) break;
      subsetUses++;
    }
    return done(true);
  }

  List<int> _blockCells(MosaicSize size, int cell) {
    final row = cell ~/ size.cols;
    final col = cell % size.cols;
    return [
      for (var dr = -1; dr <= 1; dr++)
        for (var dc = -1; dc <= 1; dc++)
          if (row + dr >= 0 &&
              row + dr < size.rows &&
              col + dc >= 0 &&
              col + dc < size.cols)
            (row + dr) * size.cols + (col + dc),
    ];
  }

  // ------------------------------------------------------------ exact solver

  /// Every answer the clues allow, counted up to [limit].
  ///
  /// Independent of the subset tier on purpose: basic propagation plus
  /// branching, so a bug in subset reasoning cannot also bless itself here.
  List<List<bool>> exactSolutions(MosaicPuzzle puzzle, {int limit = 2}) {
    final solutions = <List<bool>>[];

    void search(List<int> seed) {
      if (solutions.length >= limit) return;
      final result = _propagate(
        puzzle.size,
        puzzle.clues,
        useSubset: false,
        seed: seed,
      );
      if (!result.consistent) return;
      final unknown = result.marks.indexOf(kMosaicUnknown);
      if (unknown < 0) {
        solutions.add([
          for (final mark in result.marks) mark == kMosaicBlack,
        ]);
        return;
      }
      for (final value in const [kMosaicBlack, kMosaicWhite]) {
        final next = [...result.marks];
        next[unknown] = value;
        search(next);
        if (solutions.length >= limit) return;
      }
    }

    search(List<int>.filled(puzzle.cellCount, kMosaicUnknown));
    return solutions;
  }

  /// Answers the clues allow, counted up to [limit].
  int countSolutions(MosaicPuzzle puzzle, {int limit = 2}) =>
      exactSolutions(puzzle, limit: limit).length;

  // ------------------------------------------------------------------- rules

  bool isSolved(MosaicPuzzle puzzle, List<int> marks) =>
      puzzle.isSolvedMarks(marks);

  /// A cell propagation proves, in the player's vocabulary, that the player
  /// has not already marked that way. The caller applies it: an outline
  /// cannot say black or white, and a second hint must move on.
  ({int cell, int value})? hint(MosaicPuzzle puzzle, List<int> marks) {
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
