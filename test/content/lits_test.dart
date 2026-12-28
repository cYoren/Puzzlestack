import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/ui/features/games/lits/lits_engine.dart';

/// What LITS owes the bar, checked against its own rules.
///
/// The pool is the content: 48 pregenerated boards per size, built by
/// the Python mirror with border refinement. What can break is the
/// pool itself, so every entry is re-proved here from its regions
/// alone: regions partition the board and are connected, the stored
/// shading is one L, I, T or S per region with at least three shapes
/// showing, no 2x2, one connected group, no same-shape touching, the
/// exact solver counts exactly that one answer, and no-branching
/// propagation finishes it without a guess.
void main() {
  const engine = LitsEngine();

  test('the feed size is 6x6 with 6 regions, easy is 6x5 with 5', () {
    expect(LitsSize.feed.rows, 6);
    expect(LitsSize.feed.cols, 6);
    expect(LitsSize.feed.regionCount, 6);
    expect(LitsSize.feed.shadedTarget, 24);
    expect(LitsSize.easy.rows, 6);
    expect(LitsSize.easy.cols, 5);
    expect(LitsSize.easy.regionCount, 5);
    expect(LitsSize.easy.shadedTarget, 20);
  });

  test('the pool holds at least 48 distinct boards per size', () {
    for (final size in LitsSize.values) {
      expect(
        engine.poolSize(size),
        greaterThanOrEqualTo(48),
        reason: size.name,
      );
      final boards = engine.pool(size);
      expect(
        boards.map((puzzle) => puzzle.key).toSet(),
        hasLength(boards.length),
        reason: '${size.name} pool has a duplicate board',
      );
      expect(
        boards.map((puzzle) => puzzle.regions.join()).toSet(),
        hasLength(boards.length),
        reason: '${size.name} pool repeats a region partition',
      );
    }
  });

  test('every pool board obeys the region and tetromino rules', () {
    for (final size in LitsSize.values) {
      for (final puzzle in engine.pool(size)) {
        final shapes = <LitsShape>{};
        for (var region = 0; region < puzzle.regionCount; region++) {
          final cells = puzzle.regionCells(region);
          expect(
            cells.length,
            greaterThanOrEqualTo(4),
            reason: '${size.name} region $region cannot hold a tetromino',
          );
          // The region is one connected piece.
          final cellSet = cells.toSet();
          final seen = <int>{cells.first};
          final stack = [cells.first];
          while (stack.isNotEmpty) {
            final cell = stack.removeLast();
            for (final other in puzzle.neighbours(cell)) {
              if (cellSet.contains(other) && seen.add(other)) {
                stack.add(other);
              }
            }
          }
          expect(
            seen,
            cellSet,
            reason: '${size.name} region $region is disconnected',
          );
          final shape = puzzle.solutionShape(region);
          expect(
            shape,
            isNotNull,
            reason: '${size.name} region $region shades no tetromino',
          );
          shapes.add(shape!);
        }
        expect(
          shapes.length,
          greaterThanOrEqualTo(3),
          reason: '${size.name} board shows under three shapes',
        );
        // The stored shading wins by the rules: no 2x2, connected,
        // no same-shape touching, checked in isSolvedMarks.
        final marks = [
          for (final isShaded in puzzle.solution)
            isShaded ? kLitsShaded : kLitsUnknown,
        ];
        expect(
          puzzle.isSolvedMarks(marks),
          isTrue,
          reason: '${size.name} ${puzzle.key} answer breaks a rule',
        );
        expect(
          puzzle.conflicts(marks),
          isEmpty,
          reason: '${size.name} answer flags its own conflicts',
        );
      }
    }
  });

  test('every pool board is proven unique, at every size', () {
    for (final size in LitsSize.values) {
      for (final puzzle in engine.pool(size)) {
        final answers = engine.exactSolutions(puzzle, limit: 2);
        expect(
          answers,
          hasLength(1),
          reason: '${size.name} ${puzzle.key} must have one shading',
        );
        expect(
          answers.single,
          puzzle.solution,
          reason: '${size.name} unique answer is the dealt one',
        );
      }
    }
  });

  test('propagation solves every pool board, no guessing', () {
    for (final size in LitsSize.values) {
      for (final puzzle in engine.pool(size)) {
        final result = engine.propagate(puzzle);
        expect(
          result.solved,
          isTrue,
          reason: '${size.name} ${puzzle.key} needs a guess',
        );
        expect(
          result.rounds,
          greaterThan(0),
          reason: '${size.name} board is decided before play starts',
        );
        for (var cell = 0; cell < puzzle.cellCount; cell++) {
          expect(
            result.marks[cell],
            litsMarkOfSolution(puzzle.solution[cell]),
            reason: '${size.name} cell $cell',
          );
        }
      }
    }
  });

  test('the game is in the Library, not the Deck', () {
    // A new game enters as Library: promoting it needs the ten checks
    // including play, and an agent cannot play.
    final profile = gameProfiles['lits'];
    expect(profile, isNotNull, reason: 'lits missing from the catalog');
    expect(profile!.tier, GameTier.library);
    expect(profile.kind, CardKind.think);
    expect(profile.origin, GameOrigin.puzzle);
  });
}
