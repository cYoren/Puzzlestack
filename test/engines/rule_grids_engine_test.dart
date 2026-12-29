import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/rule_grids/rule_grids_engine.dart';

/// Rule Grids engine promises, checked task by task.
///
/// The shelf is curated data, so what can break is the data: a task
/// whose answer needs a colour nobody showed, a canvas that starts
/// solved, an example that does not change, a shape too big to paint.
/// The mirror (mirror/rule_grids_mirror.py in the puzzle shed) computed
/// every output by applying each task's stated rule to its inputs;
/// these tests pin the same promises in Dart so a hand edit that
/// breaks one fails here.
void main() {
  const engine = RuleGridsEngine();

  void checkGrid(RuleGrid grid, String what) {
    expect(
      grid.length,
      inInclusiveRange(1, kRuleGridsMaxSide),
      reason: '$what rows',
    );
    final cols = grid.first.length;
    expect(cols, inInclusiveRange(1, kRuleGridsMaxSide), reason: '$what cols');
    for (final row in grid) {
      expect(row.length, cols, reason: '$what is rectangular');
      for (final value in row) {
        expect(value, inInclusiveRange(0, 9), reason: '$what colour');
      }
    }
  }

  test('the shelf holds 24 tasks with unique ids and stated rules', () {
    expect(kRuleGridsTasks.length, kRuleGridsTaskCount);
    expect(kRuleGridsTaskCount, 24);
    final ids = kRuleGridsTasks.map((t) => t.id).toSet();
    expect(ids.length, 24);
    for (final task in kRuleGridsTasks) {
      expect(task.rule, isNotEmpty, reason: task.id);
      // Descriptive name only: no outside branding in ids or rules.
      expect(task.id.toUpperCase(), isNot(contains('ARC')));
      expect(task.rule.toUpperCase(), isNot(contains('ARC')));
    }
  });

  test('every task shows two or three changing example pairs', () {
    for (final task in kRuleGridsTasks) {
      expect(task.examples.length, inInclusiveRange(2, 3), reason: task.id);
      for (final example in task.examples) {
        checkGrid(example.before, '${task.id} example before');
        checkGrid(example.after, '${task.id} example after');
        expect(
          ruleGridsEqual(example.before, example.after),
          isFalse,
          reason: '${task.id}: an example must show the rule acting',
        );
      }
      checkGrid(task.testInput, '${task.id} test input');
      checkGrid(task.testOutput, '${task.id} test output');
      expect(
        ruleGridsEqual(task.testInput, task.testOutput),
        isFalse,
        reason: '${task.id}: the test must need painting',
      );
    }
  });

  test('the answer is paintable from colours already shown', () {
    for (final task in kRuleGridsTasks) {
      final seen = <int>{};
      for (final example in task.examples) {
        for (final grid in [example.before, example.after]) {
          for (final row in grid) {
            seen.addAll(row);
          }
        }
      }
      for (final row in task.testInput) {
        seen.addAll(row);
      }
      for (final row in task.testOutput) {
        for (final value in row) {
          expect(
            seen,
            contains(value),
            reason: '${task.id}: colour $value appears from nowhere',
          );
          expect(
            task.palette,
            contains(value),
            reason: '${task.id}: palette must offer colour $value',
          );
        }
      }
      expect(
        task.palette,
        contains(0),
        reason: '${task.id}: background is always paintable',
      );
    }
  });

  test('no task starts solved and the canvas has the answer shape', () {
    for (final task in kRuleGridsTasks) {
      final start = task.initialCanvas;
      expect(start.length, task.rows, reason: task.id);
      expect(start.first.length, task.cols, reason: task.id);
      expect(engine.isExact(task, start), isFalse, reason: task.id);
      expect(engine.wrongCells(task, start), isNotEmpty, reason: task.id);
    }
  });

  test('check is exact: one wrong cell is not solved', () {
    for (final task in kRuleGridsTasks) {
      final answer = ruleGridsCopy(task.testOutput);
      expect(engine.isExact(task, answer), isTrue, reason: task.id);
      expect(engine.wrongCells(task, answer), isEmpty, reason: task.id);
      expect(
        engine.correctCount(task, answer),
        task.cellCount,
        reason: task.id,
      );
      expect(engine.hintCell(task, answer), isNull, reason: task.id);

      final offByOne = ruleGridsCopy(task.testOutput);
      offByOne[0][0] = (offByOne[0][0] + 1) % 10;
      expect(engine.isExact(task, offByOne), isFalse, reason: task.id);
      expect(engine.wrongCells(task, offByOne), [0], reason: task.id);
      expect(engine.hintCell(task, offByOne), 0, reason: task.id);
    }
  });

  test('hint reveals one wrong cell at a time until exact', () {
    for (final task in kRuleGridsTasks) {
      final canvas = task.initialCanvas;
      var steps = 0;
      while (!engine.isExact(task, canvas)) {
        final cell = engine.hintCell(task, canvas);
        expect(cell, isNotNull, reason: task.id);
        final before = engine.wrongCells(task, canvas).length;
        canvas[cell! ~/ task.cols][cell % task.cols] =
            task.testOutput[cell ~/ task.cols][cell % task.cols];
        expect(
          engine.wrongCells(task, canvas).length,
          before - 1,
          reason: '${task.id}: one hint fixes exactly one cell',
        );
        steps++;
        expect(steps, lessThanOrEqualTo(task.cellCount), reason: task.id);
      }
      expect(steps, greaterThan(0), reason: task.id);
    }
  });

  test('taskAt walks the shelf in order and wraps', () {
    expect(engine.taskAt(0).id, kRuleGridsTasks.first.id);
    expect(engine.taskAt(23).id, kRuleGridsTasks.last.id);
    expect(engine.taskAt(24).id, kRuleGridsTasks.first.id);
  });
}
