import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/core/deduction.dart';
import 'package:puzzle/core/latin.dart';
import 'package:puzzle/ui/features/games/futoshiki/futoshiki_engine.dart';

class _LatinPuzzleSample {
  const _LatinPuzzleSample({required this.model, required this.solution});

  final LatinModel model;
  final List<int> solution;
}

class _LatinPuzzleGenerator {
  _LatinPuzzleGenerator(this.random);

  final Random random;

  _LatinPuzzleSample generate() {
    const n = 4;
    final rows = List<int>.generate(n, (i) => i)..shuffle(random);
    final cols = List<int>.generate(n, (i) => i)..shuffle(random);
    final symbols = List<int>.generate(n, (i) => i + 1)..shuffle(random);
    final solution = [
      for (var row = 0; row < n; row++)
        for (var col = 0; col < n; col++) symbols[(rows[row] + cols[col]) % n],
    ];
    final lines = _lines(n);
    final givens = <int, int>{
      for (var cell = 0; cell < solution.length; cell++) cell: solution[cell],
    };
    final cells = [...givens.keys]..shuffle(random);
    final targetOpen = random.nextInt(8) + 1;
    var open = 0;
    for (final cell in cells) {
      if (open == targetOpen) break;
      final value = givens.remove(cell)!;
      final candidate = latinModel(n: n, lines: lines, givens: givens);
      if (countSolutions(candidate, latinRules).isUnique) {
        open++;
      } else {
        givens[cell] = value;
      }
    }
    final model = latinModel(n: n, lines: lines, givens: givens);
    expect(countSolutions(model, latinRules).isUnique, isTrue);
    return _LatinPuzzleSample(model: model, solution: solution);
  }
}

List<LatinLine> _lines(int n) => [
      for (var row = 0; row < n; row++)
        LatinLine(
          cells: [for (var col = 0; col < n; col++) row * n + col],
          accept: (_) => true,
          name: 'row $row',
        ),
      for (var col = 0; col < n; col++)
        LatinLine(
          cells: [for (var row = 0; row < n; row++) row * n + col],
          accept: (_) => true,
          name: 'col $col',
        ),
    ];

LatinModel? _solve(LatinModel model) {
  final candidate = model.copy();
  final outcome = deduce(candidate, latinRules);
  if (!outcome.consistent) return null;
  if (candidate.isComplete) return candidate;
  final choice = candidate.choice;
  if (choice == null) return null;
  for (final value in choice.values) {
    final solved = _solve(candidate.assume(choice.slot, value));
    if (solved != null) return solved;
  }
  return null;
}

/// Independent row/column enumeration, capped at two answers.
int _bruteCount(LatinModel model) {
  final n = model.n;
  final values = [for (var cell = 0; cell < n * n; cell++) model.valueAt(cell)];
  var count = 0;

  void search(int cell) {
    if (count >= 2) return;
    if (cell == values.length) {
      if (model.lines.every((line) =>
          line.accept([for (final index in line.cells) values[index]]))) {
        count++;
      }
      return;
    }
    final row = cell ~/ n;
    final col = cell % n;
    final candidates = values[cell] == 0
        ? List<int>.generate(n, (i) => i + 1)
        : [values[cell]];
    for (final value in candidates) {
      if (List<int>.generate(col, (c) => values[row * n + c]).contains(value) ||
          List<int>.generate(row, (r) => values[r * n + col]).contains(value)) {
        continue;
      }
      final original = values[cell];
      values[cell] = value;
      search(cell + 1);
      values[cell] = original;
    }
  }

  search(0);
  return count;
}

int _difficulty(LatinModel model) {
  final rating = rate(model, latinRules);
  return rating.verdict == PuzzleVerdict.solved ? rating.level : 4;
}

void main() {
  test('Futoshiki generator and solver agree with an independent count', () {
    const engine = FutoshikiEngine();
    for (var seed = 0; seed < 25; seed++) {
      final puzzle =
          engine.generate(FutoshikiDifficulty.easy, random: Random(seed));
      final model = engine.model(puzzle);
      expect(_bruteCount(model), 1, reason: 'seed $seed');
      expect(engine.count(puzzle).isUnique, isTrue, reason: 'seed $seed');
      final solved = _solve(model);
      expect(solved, isNotNull, reason: 'seed $seed');
      expect(solved!.toGrid().expand((row) => row), puzzle.solution,
          reason: 'seed $seed');
    }
  });

  test('complete Latin boards count as solutions only when valid', () {
    const n = 4;
    for (var seed = 0; seed < 100; seed++) {
      final random = Random(seed);
      final values = List<int>.generate(n * n, (_) => random.nextInt(n) + 1);
      final model = latinModel(
        n: n,
        lines: _lines(n),
        givens: {for (var i = 0; i < values.length; i++) i: values[i]},
      );
      final valid = _lines(n).every(
        (line) => line.cells.map((cell) => values[cell]).toSet().length == n,
      );
      expect(countSolutions(model, latinRules).count, valid ? 1 : 0,
          reason: 'seed $seed');
    }
  });

  test('a completed line must satisfy its extra constraint', () {
    final lines = _lines(4);
    lines[0] = LatinLine(
      cells: lines[0].cells,
      accept: (values) => values.first == 4,
      name: 'restricted row',
    );
    final model = latinModel(
      n: 4,
      lines: lines,
      givens: {
        for (var row = 0; row < 4; row++)
          for (var col = 0; col < 4; col++) row * 4 + col: (row + col) % 4 + 1,
      },
    );
    expect(countSolutions(model, latinRules).count, 0);
  });

  test('generated Latin puzzles have one answer and solver agrees', () {
    for (var seed = 0; seed < 100; seed++) {
      final sample = _LatinPuzzleGenerator(Random(seed)).generate();
      expect(_bruteCount(sample.model), 1,
          reason: 'independent oracle, seed $seed');
      final solved = _solve(sample.model);
      expect(solved, isNotNull, reason: 'seed $seed');
      expect(solved!.toGrid().expand((row) => row), sample.solution,
          reason: 'seed $seed');
      expect(rate(sample.model, latinRules).solutions, 1, reason: 'seed $seed');
    }
  });

  test('difficulty does not increase when a clue is added', () {
    for (var seed = 0; seed < 100; seed++) {
      final sample = _LatinPuzzleGenerator(Random(seed)).generate();
      final easier = sample.model.copy();
      final openCell = easier.masks.indexWhere(
        (mask) => !LatinModel.isDecided(mask),
      );
      if (openCell < 0) continue;
      easier.masks[openCell] = easier.bitFor(sample.solution[openCell]);
      expect(_difficulty(easier), lessThanOrEqualTo(_difficulty(sample.model)),
          reason: 'seed $seed');
    }
  });

  test('Latin solver state round-trips through JSON', () {
    for (var seed = 0; seed < 100; seed++) {
      final sample = _LatinPuzzleGenerator(Random(seed)).generate();
      final encoded = jsonEncode(sample.model.toJson());
      final restored = LatinModel.fromJson(
        jsonDecode(encoded) as Map<String, dynamic>,
        lines: sample.model.lines,
      );
      expect(restored.n, sample.model.n, reason: 'seed $seed');
      expect(restored.masks, sample.model.masks, reason: 'seed $seed');
      expect(rate(restored, latinRules).solutions, 1, reason: 'seed $seed');
    }
  });

  test('Latin state rejects malformed sizes and masks', () {
    final lines = _lines(4);
    for (final invalid in [
      {'n': 0, 'masks': <int>[]},
      {
        'n': 4,
        'masks': <int>[1]
      },
      {'n': 4, 'masks': List<int>.filled(16, 0)},
      {'n': 4, 'masks': List<int>.filled(16, 16)},
    ]) {
      expect(() => LatinModel.fromJson(invalid, lines: lines),
          throwsFormatException);
    }
  });
}
