import 'dart:math';

/// Molecule Slide: slide atoms into the water molecule.
///
/// Existing canon under a descriptive name. Push an atom in one of four
/// directions and it slides until a wall or another atom stops it. The
/// board is 7x7 including its border walls, with a few interior walls.
/// The target is the fixed water shape, H-O-H in a horizontal line, in
/// the orientation the preview shows, assembled anywhere on the board.
/// The two H atoms are interchangeable; the O must sit between them.
///
/// The generator deals random walls and atom placement, then proves the
/// board with a breadth-first search: solvable, par at least 4, and not
/// already assembled. Anything else is resampled, never dealt unproved.
/// That matches the stress test: water at 7x7 with 10 percent interior
/// walls is 99 percent solvable before the par filter, par median 5.
enum SlideDirection { up, right, down, left }

extension SlideDirectionStep on SlideDirection {
  int get rowStep => switch (this) {
        SlideDirection.up => -1,
        SlideDirection.down => 1,
        SlideDirection.right || SlideDirection.left => 0,
      };

  int get colStep => switch (this) {
        SlideDirection.right => 1,
        SlideDirection.left => -1,
        SlideDirection.up || SlideDirection.down => 0,
      };
}

/// One slide: which atom moves, and which way. Atom 0 is the O, atoms 1
/// and 2 are the two H atoms.
class MoleculeMove {
  const MoleculeMove(this.atom, this.direction);

  final int atom;
  final SlideDirection direction;

  @override
  bool operator ==(Object other) =>
      other is MoleculeMove &&
      other.atom == atom &&
      other.direction == direction;

  @override
  int get hashCode => Object.hash(atom, direction);

  @override
  String toString() => 'MoleculeMove($atom, ${direction.name})';
}

/// A dealt board: walls, where the atoms start, and the proved answer.
/// Positions are flat cells, row * 7 + col, in atom order [O, H, H].
class MoleculeSlidePuzzle {
  MoleculeSlidePuzzle({
    required this.walls,
    required this.start,
    required this.solution,
  });

  /// Wall cells, border included, sorted.
  final List<int> walls;

  /// Start cell per atom, [O, H, H].
  final List<int> start;

  /// One shortest slide sequence from [start] to the molecule.
  final List<MoleculeMove> solution;

  int get par => solution.length;

  bool isWall(int cell) => walls.contains(cell);
}

class MoleculeSlideEngine {
  const MoleculeSlideEngine();

  static const int size = 7;
  static const int atomCount = 3;

  /// Interior wall probability, the stress-tested density.
  static const double wallProbability = 0.10;

  /// A dealt board needs at least this many slides at best.
  static const int minPar = 4;

  // --------------------------------------------------------------- generator

  /// One proved board, or a throw after [attempts] candidates.
  MoleculeSlidePuzzle generate({Random? random, int attempts = 400}) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < attempts; attempt++) {
      final puzzle = _candidate(rng);
      if (puzzle != null) return puzzle;
    }
    throw StateError(
      'could not build a solvable ${size}x$size Molecule Slide board '
      'with par at least $minPar in $attempts attempts',
    );
  }

  MoleculeSlidePuzzle? _candidate(Random rng) {
    final walls = <int>{};
    for (var row = 0; row < size; row++) {
      for (var col = 0; col < size; col++) {
        final border =
            row == 0 || row == size - 1 || col == 0 || col == size - 1;
        if (border || rng.nextDouble() < wallProbability) {
          walls.add(row * size + col);
        }
      }
    }
    final free = [
      for (var cell = 0; cell < size * size; cell++)
        if (!walls.contains(cell)) cell,
    ];
    if (free.length < 7) return null;
    // A goal placement must exist: three free cells in a horizontal run
    // inside the border, or the molecule can never form.
    var goalExists = false;
    for (var row = 1; row < size - 1 && !goalExists; row++) {
      for (var col = 1; col < size - 3 && !goalExists; col++) {
        final cell = row * size + col;
        goalExists = !walls.contains(cell) &&
            !walls.contains(cell + 1) &&
            !walls.contains(cell + 2);
      }
    }
    if (!goalExists) return null;

    final shuffled = [...free]..shuffle(rng);
    final start = shuffled.sublist(0, atomCount);
    if (isAssembled(start)) return null;
    final solution = solve(walls, start);
    if (solution == null || solution.length < minPar) return null;
    return MoleculeSlidePuzzle(
      walls: walls.toList()..sort(),
      start: start,
      solution: solution,
    );
  }

  // ------------------------------------------------------------------- rules

  /// True when the atoms form H-O-H in a horizontal line: the O with an
  /// H immediately on each side, in the same row. Judged by the rule,
  /// not by equality with a stored answer, so either H can be either
  /// side and the molecule can sit anywhere.
  bool isAssembled(List<int> positions) {
    if (positions.length != atomCount) return false;
    final oxygen = positions[0];
    final col = oxygen % size;
    if (col == 0 || col == size - 1) return false;
    final hydrogens = {positions[1], positions[2]};
    return hydrogens.length == 2 &&
        hydrogens.contains(oxygen - 1) &&
        hydrogens.contains(oxygen + 1);
  }

  bool isSolved(MoleculeSlidePuzzle puzzle, List<int> positions) =>
      positions.length == atomCount &&
      positions.toSet().length == atomCount &&
      positions.every((cell) => !puzzle.isWall(cell)) &&
      isAssembled(positions);

  /// Where [atom] ends up sliding [direction] from [positions], or null
  /// when it cannot move at all. It stops in the last free cell before a
  /// wall, another atom, or the board edge.
  int? slideTarget(
    MoleculeSlidePuzzle puzzle,
    List<int> positions,
    int atom,
    SlideDirection direction,
  ) {
    var row = positions[atom] ~/ size;
    var col = positions[atom] % size;
    final occupied = positions.toSet();
    var moved = false;
    while (true) {
      final nextRow = row + direction.rowStep;
      final nextCol = col + direction.colStep;
      if (nextRow < 0 ||
          nextRow >= size ||
          nextCol < 0 ||
          nextCol >= size) {
        break;
      }
      final cell = nextRow * size + nextCol;
      if (puzzle.isWall(cell) || occupied.contains(cell)) break;
      row = nextRow;
      col = nextCol;
      moved = true;
    }
    return moved ? row * size + col : null;
  }

  /// The positions after one slide, or null when the atom cannot move.
  List<int>? applySlide(
    MoleculeSlidePuzzle puzzle,
    List<int> positions,
    MoleculeMove move,
  ) {
    final target = slideTarget(puzzle, positions, move.atom, move.direction);
    if (target == null) return null;
    final next = [...positions];
    next[move.atom] = target;
    return next;
  }

  /// Every slide that changes the board from [positions].
  List<MoleculeMove> legalMoves(
    MoleculeSlidePuzzle puzzle,
    List<int> positions,
  ) {
    return [
      for (var atom = 0; atom < atomCount; atom++)
        for (final direction in SlideDirection.values)
          if (slideTarget(puzzle, positions, atom, direction) != null)
            MoleculeMove(atom, direction),
    ];
  }

  // ------------------------------------------------------------------ solver

  /// Breadth-first search from [positions] to the molecule. Returns one
  /// shortest slide sequence, an empty list when already assembled, or
  /// null when the molecule cannot be reached from here. The generator
  /// proves boards with it and the hint reads its first slide, so a hint
  /// is always on a shortest path from where the player actually is.
  List<MoleculeMove>? solve(Set<int> walls, List<int> positions) {
    final puzzle = MoleculeSlidePuzzle(
      walls: walls.toList(),
      start: positions,
      solution: const [],
    );
    return solvePuzzle(puzzle, positions);
  }

  List<MoleculeMove>? solvePuzzle(
    MoleculeSlidePuzzle puzzle,
    List<int> positions,
  ) {
    String keyOf(List<int> pos) => pos.join(',');
    if (isAssembled(positions)) return const [];
    final parent = <String, (String, MoleculeMove)>{};
    final seen = <String>{keyOf(positions)};
    final queue = <List<int>>[positions];
    var head = 0;
    while (head < queue.length) {
      final current = queue[head++];
      for (final move in legalMoves(puzzle, current)) {
        final next = applySlide(puzzle, current, move)!;
        final key = keyOf(next);
        if (!seen.add(key)) continue;
        parent[key] = (keyOf(current), move);
        if (isAssembled(next)) {
          final moves = <MoleculeMove>[];
          var node = key;
          while (parent.containsKey(node)) {
            final (previous, step) = parent[node]!;
            moves.add(step);
            node = previous;
          }
          return moves.reversed.toList();
        }
        queue.add(next);
      }
    }
    return null;
  }

  /// The first slide of a shortest solution from [positions], for the
  /// hint. Null when already assembled, or when this position cannot
  /// reach the molecule at all and undo or restart is the way back.
  MoleculeMove? hint(MoleculeSlidePuzzle puzzle, List<int> positions) {
    final solution = solvePuzzle(puzzle, positions);
    if (solution == null || solution.isEmpty) return null;
    return solution.first;
  }
}
