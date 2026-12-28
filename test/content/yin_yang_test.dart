import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/yin_yang/yin_yang_engine.dart';

/// What Yin-Yang owes the bar, checked against its own rule.
///
/// No asset pool: every board is generated, so what can break is the
/// rule itself (each colour connected, no monochromatic 2x2), the
/// promise that a dealt board has exactly one answer, and the promise
/// that propagation finishes it without a guess. That last promise is
/// the generator choice: givens minimised for uniqueness alone deal
/// guessy boards, so the minimisation runs under propagation.
void main() {
  const engine = YinYangEngine();

  test('the only size is 6x6', () {
    // 8x8 measured 49 decisions and 40dp cells at 320dp, under the tap
    // floor, so it is not dealt.
    expect(kYinYangRows, 6);
    expect(kYinYangCols, 6);
    expect(kYinYangCells, 36);
  });

  test('every given matches the answer, and both colours are given', () {
    final rng = Random(41);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      expect(puzzle.givenCount, inInclusiveRange(5, 14), reason: '#$i');
      expect(puzzle.blackGivenCount, greaterThanOrEqualTo(2), reason: '#$i');
      expect(puzzle.whiteGivenCount, greaterThanOrEqualTo(2), reason: '#$i');
      expect(puzzle.blackShare, inInclusiveRange(0.30, 0.70), reason: '#$i');
      for (var cell = 0; cell < puzzle.cellCount; cell++) {
        if (!puzzle.isGiven(cell)) continue;
        expect(
          puzzle.givens[cell],
          yinYangMarkOfSolution(puzzle.solution[cell]),
          reason: '#$i cell $cell',
        );
      }
    }
  });

  test('the answer obeys the rule: connected colours, no 2x2 block', () {
    final rng = Random(42);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      final marks = [
        for (final isBlack in puzzle.solution) yinYangMarkOfSolution(isBlack),
      ];
      expect(puzzle.monoBlockCells(marks), isEmpty, reason: '#$i');
      expect(puzzle.componentCount(marks, kYinYangBlack), 1, reason: '#$i');
      expect(puzzle.componentCount(marks, kYinYangWhite), 1, reason: '#$i');
      expect(puzzle.isSolvedMarks(marks), isTrue, reason: '#$i');
    }
  });

  test('a dealt board is proven unique', () {
    final rng = Random(43);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      // The exact solver re-derives the answer from the givens alone,
      // with cheap propagation plus branching: no border arc, no
      // connectivity forcing, so the strong tier cannot bless itself.
      final answers = engine.exactSolutions(puzzle, limit: 2);
      expect(
        answers,
        hasLength(1),
        reason: '#$i must have exactly one shading',
      );
      expect(
        answers.single,
        puzzle.solution,
        reason: '#$i unique answer is the dealt one',
      );
    }
  });

  test('propagation solves every dealt board, no guessing', () {
    final rng = Random(44);
    for (var i = 0; i < 8; i++) {
      final puzzle = engine.generate(random: rng);
      final result = engine.propagate(puzzle);
      expect(result.consistent, isTrue, reason: '#$i');
      expect(
        result.solved,
        isTrue,
        reason: '#$i needs a guess, so it cannot ship',
      );
      for (var cell = 0; cell < puzzle.cellCount; cell++) {
        expect(
          result.marks[cell],
          yinYangMarkOfSolution(puzzle.solution[cell]),
          reason: '#$i cell $cell',
        );
      }
    }
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play.
    final profile = gameProfiles['yin_yang'];
    expect(profile, isNotNull, reason: 'yin_yang missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
  });
}
