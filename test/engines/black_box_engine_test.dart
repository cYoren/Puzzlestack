import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/black_box/black_box_engine.dart';
import 'package:puzzle/ui/features/games/black_box/black_box_provider.dart';

const engine = BlackBoxEngine();

int outcome(int n, Set<int> balls, int entry) =>
    BlackBoxEngine.simulate(n, n, balls, entry).outcome;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BlackBoxEngine physics', () {
    test('straight through an empty box', () {
      // Top column 3 (entry 2) exits at bottom column 3 (entry 12).
      expect(outcome(5, {}, 2), 12);
    });

    test('a ball directly ahead absorbs the beam', () {
      // Ball at row 3, column 3: top entry 2 is a hit, code 20.
      expect(outcome(5, {2 * 5 + 2}, 2), 20);
      // A ball in the entry cell itself is also a hit.
      expect(outcome(5, {0 * 5 + 2}, 2), 20);
    });

    test('one diagonal ball bends the beam away from it', () {
      // Ball at row 3, column 4. Top entry 2 bends west and exits at
      // left row 2 (entry 16), never touching the ball.
      expect(outcome(5, {2 * 5 + 3}, 2), 16);
    });

    test('two diagonal balls reflect the beam back out', () {
      // Balls at row 3, columns 2 and 4 corner top entry 2.
      expect(outcome(5, {2 * 5 + 1, 2 * 5 + 3}, 2), 2);
    });

    test('a ball beside the entry cell reflects at the door', () {
      // Ball at row 1, column 2 sits beside the top entry 2 cell.
      expect(outcome(5, {0 * 5 + 1}, 2), 2);
    });

    test('a corner ball reflects one side and hits the other', () {
      // Ball at row 1, column 1: top entry 1 reflects at the door,
      // left entry 15 runs straight into it.
      expect(outcome(5, {0}, 1), 1);
      expect(outcome(5, {0}, 15), 20);
    });
  });

  group('BlackBoxEngine generator', () {
    test('every generated board is unique, with information to find', () {
      final rng = Random(3);
      for (final mode in [BlackBoxMode.easy, BlackBoxMode.standard]) {
        for (var i = 0; i < 6; i++) {
          final puzzle = engine.generate(mode, random: rng);
          expect(
            engine.isUnique(puzzle),
            isTrue,
            reason: '${mode.name} #$i must have one placement',
          );
          expect(
            engine.countSignatureMatches(mode, puzzle.signature, limit: 2),
            1,
            reason: '${mode.name} #$i signature must be unique',
          );
          expect(
            puzzle.hitCount,
            greaterThanOrEqualTo(2),
            reason: '${mode.name} #$i hits',
          );
          expect(
            puzzle.reflectionCount,
            greaterThanOrEqualTo(1),
            reason: '${mode.name} #$i reflections',
          );
          final rays = engine.infoGreedyRays(puzzle);
          if (mode == BlackBoxMode.easy) {
            expect(rays, inInclusiveRange(4, 6), reason: 'easy #$i info rays');
          } else {
            expect(
              rays,
              inInclusiveRange(5, 9),
              reason: 'standard #$i info rays',
            );
          }
        }
      }
    });

    test('the uniqueness counter can find a second placement', () {
      // Known ambiguous pair at 5x5 with 4 balls: cells 0, 2, 4, 20 and
      // 0, 2, 4, 22 produce the identical full signature, so a counter
      // that always says one would be caught here. The generator must
      // reject both.
      final a = BlackBoxPuzzle(
        mode: BlackBoxMode.standard,
        balls: const [0, 2, 4, 20],
      );
      final b = BlackBoxPuzzle(
        mode: BlackBoxMode.standard,
        balls: const [0, 2, 4, 22],
      );
      expect(a.signature, b.signature);
      expect(engine.isUnique(a), isFalse);
      expect(
        engine.countSignatureMatches(
          BlackBoxMode.standard,
          a.signature,
          limit: 2,
        ),
        2,
      );
    });

    test('score bands are gold to 8, silver to 11, then bronze', () {
      expect(blackBoxScoreFor(0), BlackBoxScore.gold);
      expect(blackBoxScoreFor(8), BlackBoxScore.gold);
      expect(blackBoxScoreFor(9), BlackBoxScore.silver);
      expect(blackBoxScoreFor(11), BlackBoxScore.silver);
      expect(blackBoxScoreFor(12), BlackBoxScore.bronze);
      expect(blackBoxScoreFor(20), BlackBoxScore.bronze);
    });

    test('unknown is its own state, and a tap cycles all three', () {
      expect(kBlackBoxUnknown, isNot(kBlackBoxBall));
      expect(kBlackBoxUnknown, isNot(kBlackBoxEmpty));
      var mark = kBlackBoxUnknown;
      mark = nextBlackBoxMark(mark);
      expect(mark, kBlackBoxBall);
      mark = nextBlackBoxMark(mark);
      expect(mark, kBlackBoxEmpty);
      mark = nextBlackBoxMark(mark);
      expect(mark, kBlackBoxUnknown);
    });
  });

  group('BlackBoxNotifier', () {
    test('first boards are the teaching sequence, visible then hidden', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(blackBoxProvider.notifier);

      var state = container.read(blackBoxProvider);
      expect(state.mode, BlackBoxMode.teachingVisibleOne);
      expect(state.mode.ballsVisible, isTrue);
      expect(state.rows, 4);
      expect(state.puzzle.ballCount, 1);

      // Only the scripted entry fires, in order.
      notifier.fire(5);
      expect(container.read(blackBoxProvider).beamsFired, 0);
      for (final entry in engine.teachingSequence(state.mode)) {
        notifier.fire(entry);
      }
      state = container.read(blackBoxProvider);
      expect(state.isSolved, isTrue);
      expect(
        [for (final beam in state.beams) beam.outcome],
        [8, 16, 12],
        reason: 'straight miss, hit, bend',
      );

      notifier.advanceTeaching();
      state = container.read(blackBoxProvider);
      expect(state.mode, BlackBoxMode.teachingVisibleTwo);
      for (final entry in engine.teachingSequence(state.mode)) {
        notifier.fire(entry);
      }
      state = container.read(blackBoxProvider);
      expect(state.isSolved, isTrue);
      expect(
        [for (final beam in state.beams) beam.outcome],
        [13, 0],
        reason: 'both beams reflect back out their own entry',
      );

      notifier.advanceTeaching();
      state = container.read(blackBoxProvider);
      expect(state.mode, BlackBoxMode.teachingHidden);
      expect(state.mode.ballsVisible, isFalse);
      expect(state.puzzle.ballCount, 2);
      expect(engine.isUnique(state.puzzle), isTrue);

      notifier.advanceTeaching();
      state = container.read(blackBoxProvider);
      expect(state.mode, BlackBoxMode.easy);
      expect(state.rows, 5);
      expect(state.puzzle.ballCount, 3);
    });

    test('easy is 5x5 with 3 balls, standard is 5x5 with 4', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(blackBoxProvider.notifier);

      notifier.setMode(BlackBoxMode.easy);
      var state = container.read(blackBoxProvider);
      expect(state.rows, 5);
      expect(state.cols, 5);
      expect(state.puzzle.ballCount, 3);

      notifier.setMode(BlackBoxMode.standard);
      state = container.read(blackBoxProvider);
      expect(state.rows, 5);
      expect(state.cols, 5);
      expect(state.puzzle.ballCount, 4);
    });

    test('no beam cap: firing everything still submits, for bronze', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(blackBoxProvider.notifier);
      notifier.setMode(BlackBoxMode.standard);

      for (var entry = 0; entry < 20; entry++) {
        notifier.fire(entry);
      }
      var state = container.read(blackBoxProvider);
      expect(state.beamsFired, greaterThan(11));
      expect(state.isSolved, isFalse);
      expect(state.score, BlackBoxScore.bronze);

      // Refiring a known entry or exit does not count again.
      final fired = state.beamsFired;
      notifier.fire(state.beams.first.entry);
      expect(container.read(blackBoxProvider).beamsFired, fired);

      for (final cell in state.puzzle.balls) {
        notifier.cycle(cell);
      }
      notifier.submit();
      state = container.read(blackBoxProvider);
      expect(state.isSolved, isTrue);
    });

    test('submit answers right or wrong only, wrong stays editable', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(blackBoxProvider.notifier);
      notifier.setMode(BlackBoxMode.easy);
      final start = container.read(blackBoxProvider);

      // Submit needs exactly the ball count marked.
      notifier.submit();
      expect(container.read(blackBoxProvider).wrongSubmits, 0);

      // Mark the right count in the wrong places.
      final wrongCells = [
        for (var cell = 0; cell < start.puzzle.cellCount; cell++)
          if (!start.puzzle.isBall(cell)) cell,
      ].take(start.puzzle.ballCount);
      for (final cell in wrongCells) {
        notifier.cycle(cell);
      }
      notifier.submit();
      var state = container.read(blackBoxProvider);
      expect(state.isSolved, isFalse);
      expect(state.lastSubmitWrong, isTrue);
      expect(state.wrongSubmits, 1);
      expect(state.effectiveBeams, state.beamsFired + 1);
      expect(
        state.ballMarks,
        start.puzzle.ballCount,
        reason: 'marks stay editable after a wrong submit',
      );

      // Fix the marks through ordinary taps and submit again.
      for (final cell in wrongCells) {
        notifier.cycle(cell);
        notifier.cycle(cell);
      }
      for (final cell in start.puzzle.balls) {
        notifier.cycle(cell);
      }
      notifier.submit();
      state = container.read(blackBoxProvider);
      expect(state.isSolved, isTrue);
      expect(state.lastSubmitWrong, isFalse);
    });

    test('the hint applies a proved ball, and moves on', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(blackBoxProvider.notifier);
      notifier.setMode(BlackBoxMode.standard);

      // No beams fired: nothing is proved, so the hint does nothing
      // rather than reading the answer.
      notifier.hint();
      expect(container.read(blackBoxProvider).hintCell, isNull);
      expect(container.read(blackBoxProvider).ballMarks, 0);

      for (var entry = 0; entry < 20; entry++) {
        notifier.fire(entry);
      }
      final proved = <int>{};
      for (var i = 0; i < 4; i++) {
        notifier.hint();
        final state = container.read(blackBoxProvider);
        expect(
          state.hintCell,
          isNotNull,
          reason: 'full signature proves every ball',
        );
        expect(state.puzzle.isBall(state.hintCell!), isTrue);
        expect(
          state.marks[state.hintCell!],
          kBlackBoxBall,
          reason: 'the hint writes the proved mark',
        );
        expect(
          proved.add(state.hintCell!),
          isTrue,
          reason: 'a second hint is about a different cell',
        );
      }
      expect(container.read(blackBoxProvider).ballMarks, 4);
      notifier.submit();
      expect(container.read(blackBoxProvider).isSolved, isTrue);
    });

    test('undo takes back a mark, restart blanks the same board', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(blackBoxProvider.notifier);
      notifier.setMode(BlackBoxMode.easy);
      final start = container.read(blackBoxProvider);

      notifier.fire(0);
      notifier.cycle(0);
      expect(container.read(blackBoxProvider).marks[0], kBlackBoxBall);
      notifier.undo();
      var state = container.read(blackBoxProvider);
      expect(state.marks[0], kBlackBoxUnknown);
      expect(state.beamsFired, 1, reason: 'beams are never undone');

      notifier.cycle(1);
      notifier.cycle(2);
      notifier.restart();
      state = container.read(blackBoxProvider);
      expect(state.puzzle, same(start.puzzle));
      expect(state.ballMarks, 0);
      expect(state.beamsFired, 0);
      expect(state.wrongSubmits, 0);
      expect(state.isSolved, isFalse);
      expect(state.canUndo, isFalse);
    });

    test('solve drops the answer marks, submit still solves', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(blackBoxProvider.notifier);
      notifier.setMode(BlackBoxMode.standard);

      notifier.solve();
      var state = container.read(blackBoxProvider);
      expect(state.ballMarks, state.puzzle.ballCount);
      expect(state.isSolved, isFalse);
      notifier.submit();
      state = container.read(blackBoxProvider);
      expect(state.isSolved, isTrue);

      notifier.undo();
      state = container.read(blackBoxProvider);
      expect(state.isSolved, isFalse);
    });
  });
}
