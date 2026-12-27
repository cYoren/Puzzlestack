import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/deal_preferences.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/repositories/game_stats_repository.dart';
import 'package:puzzle/providers/deal_preferences_provider.dart';
import 'package:puzzle/ui/features/feed/deal_order.dart';

void _expectRhythmInvariant(List<CardKind> rhythm, {String reason = ''}) {
  expect(rhythm.length, 8, reason: reason);
  for (int i = 0; i < rhythm.length; i++) {
    final CardKind current = rhythm[i];
    final CardKind next = rhythm[(i + 1) % rhythm.length];
    if (current == CardKind.word) {
      expect(
        next,
        isNot(CardKind.word),
        reason: '$reason: word beat $i is adjacent to word beat ${(i + 1) % 8}',
      );
    }
    if (current == CardKind.snap) {
      expect(
        next,
        isNot(CardKind.snap),
        reason: '$reason: snap beat $i is adjacent to snap beat ${(i + 1) % 8}',
      );
    }
  }
}

GameStat _stat({
  int solves = 0,
  int assisted = 0,
  List<int> times = const <int>[],
  List<int>? unassistedTimes,
}) => GameStat(
  solves: solves,
  assisted: assisted,
  times: times,
  unassistedTimes: unassistedTimes,
);

void main() {
  group('tastes and catalog mapping', () {
    test('enum ids and parsing tolerate unknown values', () {
      expect(PuzzleTaste.logic.id, 'logic');
      expect(PuzzleTaste.word.id, 'word');
      expect(PuzzleTaste.spatial.id, 'spatial');
      expect(PuzzleTaste.math.id, 'math');
      expect(PuzzleTaste.quick.id, 'quick');
      expect(PuzzleTaste.fromId('word'), PuzzleTaste.word);
      expect(PuzzleTaste.fromId('unknown'), isNull);
      expect(PuzzleTaste.fromId(42), isNull);
      expect(PuzzleTaste.fromId(null), isNull);

      expect(DifficultyPreference.gentle.id, 'gentle');
      expect(DifficultyPreference.balanced.id, 'balanced');
      expect(DifficultyPreference.challenging.id, 'challenging');
      expect(
        DifficultyPreference.fromId('challenging'),
        DifficultyPreference.challenging,
      );
      expect(
        DifficultyPreference.fromId('extreme'),
        DifficultyPreference.balanced,
      );
      expect(DifficultyPreference.fromId(123), DifficultyPreference.balanced);
      expect(DifficultyPreference.fromId(null), DifficultyPreference.balanced);
    });

    test('available tastes include word only for English', () {
      expect(availablePuzzleTastes(supportsWordCards: true), <PuzzleTaste>[
        PuzzleTaste.logic,
        PuzzleTaste.word,
        PuzzleTaste.spatial,
        PuzzleTaste.math,
        PuzzleTaste.quick,
      ]);
      expect(availablePuzzleTastes(supportsWordCards: false), <PuzzleTaste>[
        PuzzleTaste.logic,
        PuzzleTaste.spatial,
        PuzzleTaste.math,
        PuzzleTaste.quick,
      ]);
    });

    test('maps catalog categories and falls back to card kind', () {
      expect(puzzleTasteForGame('akari'), PuzzleTaste.logic);
      expect(puzzleTasteForGame('find_word'), PuzzleTaste.word);
      expect(puzzleTasteForGame('classic_maze'), PuzzleTaste.spatial);
      expect(puzzleTasteForGame('game_2048'), PuzzleTaste.math);
      expect(puzzleTasteForGame('color_match'), PuzzleTaste.quick);
      expect(puzzleTasteForGame('simon_sequence'), PuzzleTaste.quick);

      // Unknown category falls back to the card kind from gameProfiles.
      String? unknownCategory(String id) => 'UNKNOWN';
      expect(
        puzzleTasteForGame('find_word', categoryOf: unknownCategory),
        PuzzleTaste.word,
      );
      expect(
        puzzleTasteForGame('color_match', categoryOf: unknownCategory),
        PuzzleTaste.quick,
      );
      expect(
        puzzleTasteForGame('akari', categoryOf: unknownCategory),
        PuzzleTaste.logic,
      );
      expect(puzzleTasteForGame('not_a_real_game_id'), PuzzleTaste.logic);
    });
  });

  group('DealPreferences serialization and store', () {
    test('defaults are empty, balanced and not onboarded', () {
      const DealPreferences prefs = DealPreferences();
      expect(prefs.onboardingCompleted, isFalse);
      expect(prefs.preferredTastes, isEmpty);
      expect(prefs.difficulty, DifficultyPreference.balanced);
      expect(prefs.dislikedGameIds, isEmpty);
      expect(prefs.quickSkips, isEmpty);
      expect(prefs.cardsSeen, 0);
      expect(prefs.hasLearnedSignals, isFalse);
    });

    test('round trips through JSON unchanged', () {
      const DealPreferences original = DealPreferences(
        onboardingCompleted: true,
        preferredTastes: <PuzzleTaste>{
          PuzzleTaste.logic,
          PuzzleTaste.word,
          PuzzleTaste.quick,
        },
        difficulty: DifficultyPreference.challenging,
        dislikedGameIds: <String>{'akari', 'find_word'},
        quickSkips: <String, int>{'akari': 3, 'bridges': 20},
        cardsSeen: 42,
      );
      final DealPreferences decoded = DealPreferences.fromJson(
        original.toJson(),
      );
      expect(decoded, original);
      expect(decoded.hashCode, original.hashCode);
      expect(decoded.hasLearnedSignals, isTrue);
      expect(original.copyWith(cardsSeen: 10).cardsSeen, 10);
      expect(original.copyWith(cardsSeen: 10).difficulty, original.difficulty);
    });

    test('sanitizes corrupt and partial JSON without throwing', () {
      for (final Object? bad in <Object?>[
        null,
        'corrupt',
        42,
        <String, Object?>{},
        <int, int>{1: 2},
      ]) {
        expect(DealPreferences.fromJson(bad), const DealPreferences());
      }

      final DealPreferences decoded = DealPreferences.fromJson(
        <String, Object?>{
          'onboardingCompleted': 'yes',
          'preferredTastes': <Object?>[
            'logic',
            'bogus',
            3,
            null,
            'word',
            'logic',
          ],
          'difficulty': 'extreme',
          'dislikedGameIds': <Object?>['akari', '', 5, null],
          'quickSkips': <Object?, Object?>{
            'zero': 0,
            'negative': -4,
            'huge': 999,
            'valid': 4,
            'badType': 'many',
            '': 2,
            7: 3,
          },
          'cardsSeen': -12,
        },
      );
      expect(decoded.onboardingCompleted, isFalse);
      expect(decoded.preferredTastes, <PuzzleTaste>{
        PuzzleTaste.logic,
        PuzzleTaste.word,
      });
      expect(decoded.difficulty, DifficultyPreference.balanced);
      expect(decoded.dislikedGameIds, <String>{'akari'});
      expect(decoded.quickSkips, <String, int>{'huge': 20, 'valid': 4});
      expect(decoded.cardsSeen, 0);

      final DealPreferences wrongCollections = DealPreferences.fromJson(
        <String, Object?>{
          'preferredTastes': 'logic',
          'dislikedGameIds': 'akari',
          'quickSkips': <Object?>['not', 'a', 'map'],
          'cardsSeen': 'lots',
        },
      );
      expect(wrongCollections.preferredTastes, isEmpty);
      expect(wrongCollections.dislikedGameIds, isEmpty);
      expect(wrongCollections.quickSkips, isEmpty);
      expect(wrongCollections.cardsSeen, 0);
    });

    test('store reads, writes, clears and tolerates a corrupt row', () async {
      final MemoryKeyValueStore rows = MemoryKeyValueStore();
      final DealPreferencesStore store = DealPreferencesStore(rows);
      expect(store.read(), const DealPreferences());

      const DealPreferences prefs = DealPreferences(
        onboardingCompleted: true,
        preferredTastes: <PuzzleTaste>{PuzzleTaste.math},
        difficulty: DifficultyPreference.gentle,
        dislikedGameIds: <String>{'sudoku'},
        quickSkips: <String, int>{'sudoku': 2},
        cardsSeen: 7,
      );
      await store.write(prefs);
      expect(store.read(), prefs);
      expect(rows.read(DealPreferencesStore.storageKey), isA<Map>());

      await store.clear();
      expect(store.read(), const DealPreferences());

      final MemoryKeyValueStore corrupt = MemoryKeyValueStore(<String, Object?>{
        DealPreferencesStore.storageKey: <String, Object?>{
          'cardsSeen': -3,
          'preferredTastes': <String>['nope'],
        },
      });
      final DealPreferences read = DealPreferencesStore(corrupt).read();
      expect(read.cardsSeen, 0);
      expect(read.preferredTastes, isEmpty);
    });
  });

  group('DealPreferenceModel.gameWeight', () {
    test('applies exact per-game multipliers', () {
      double weight(
        String id, {
        Set<String> liked = const <String>{},
        Set<String> disliked = const <String>{},
        Set<String> solved = const <String>{},
        Map<String, int> quickSkips = const <String, int>{},
        Set<String> seen = const <String>{},
        int cardsSeen = 0,
        Map<String, int> solveCounts = const <String, int>{},
      }) {
        return DealPreferenceModel.gameWeight(
          gameId: id,
          liked: liked,
          disliked: disliked,
          solved: solved,
          quickSkips: quickSkips,
          seen: seen,
          cardsSeen: cardsSeen,
          solveCounts: solveCounts,
        );
      }

      // Unseen early and veteran.
      expect(weight('sudoku'), closeTo(2.0, 1e-9));
      expect(weight('sudoku', cardsSeen: 99), closeTo(2.0, 1e-9));
      expect(weight('sudoku', cardsSeen: 100), closeTo(1.2, 1e-9));
      expect(weight('sudoku', cardsSeen: 150), closeTo(1.2, 1e-9));

      // Seen neutral.
      expect(weight('sudoku', seen: <String>{'sudoku'}), closeTo(1.0, 1e-9));

      // Liked, disliked, and the disliked override.
      expect(
        weight('akari', liked: <String>{'akari'}, seen: <String>{'akari'}),
        closeTo(3.0, 1e-9),
      );
      expect(
        weight('akari', disliked: <String>{'akari'}, seen: <String>{'akari'}),
        closeTo(0.2, 1e-9),
      );
      expect(
        weight(
          'akari',
          liked: <String>{'akari'},
          disliked: <String>{'akari'},
          seen: <String>{'akari'},
        ),
        closeTo(0.2, 1e-9),
      );

      // Solved without skips: 1.5 rising to 1.8 on repeat solves.
      expect(
        weight(
          'bridges',
          solved: <String>{'bridges'},
          seen: <String>{'bridges'},
        ),
        closeTo(1.5, 1e-9),
      );
      expect(
        weight(
          'bridges',
          solved: <String>{'bridges'},
          seen: <String>{'bridges'},
          solveCounts: <String, int>{'bridges': 2},
        ),
        closeTo(1.6, 1e-9),
      );
      expect(
        weight(
          'bridges',
          solved: <String>{'bridges'},
          seen: <String>{'bridges'},
          solveCounts: <String, int>{'bridges': 3},
        ),
        closeTo(1.7, 1e-9),
      );
      expect(
        weight(
          'bridges',
          solved: <String>{'bridges'},
          seen: <String>{'bridges'},
          solveCounts: <String, int>{'bridges': 4},
        ),
        closeTo(1.8, 1e-9),
      );
      expect(
        weight(
          'bridges',
          solved: <String>{'bridges'},
          seen: <String>{'bridges'},
          solveCounts: <String, int>{'bridges': 9},
        ),
        closeTo(1.8, 1e-9),
      );
      expect(
        weight(
          'bridges',
          liked: <String>{'bridges'},
          solved: <String>{'bridges'},
          seen: <String>{'bridges'},
        ),
        closeTo(4.5, 1e-9),
      );

      // Quick skips suppress the solve boost and floor at 0.1.
      expect(
        weight(
          'futoshiki',
          solved: <String>{'futoshiki'},
          quickSkips: <String, int>{'futoshiki': 2},
          seen: <String>{'futoshiki'},
        ),
        closeTo(0.25, 1e-9),
      );
      expect(
        weight(
          'dominosa',
          quickSkips: <String, int>{'dominosa': 5},
          seen: <String>{'dominosa'},
        ),
        closeTo(0.1, 1e-9),
      );
      expect(
        weight(
          'dominosa',
          quickSkips: <String, int>{'dominosa': 1},
          seen: <String>{'dominosa'},
        ),
        closeTo(0.5, 1e-9),
      );
      expect(
        weight(
          'dominosa',
          quickSkips: <String, int>{'dominosa': 5},
          seen: <String>{'dominosa'},
          cardsSeen: 20,
        ),
        closeTo(0.1, 1e-9),
      );
    });
  });

  group('DealPreferenceModel.tasteMultiplier', () {
    test('onboarding boosts chosen tastes and cools unchosen ones', () {
      final double boosted = DealPreferenceModel.tasteMultiplier(
        gameId: 'game_2048',
        preferredTastes: <PuzzleTaste>{PuzzleTaste.math},
        supportsWordCards: true,
        liked: const <String>{},
        solved: const <String>{},
        quickSkips: const <String, int>{},
      );
      expect(boosted, closeTo(exp(2.0 * 0.28), 1e-9));

      final double cooled = DealPreferenceModel.tasteMultiplier(
        gameId: 'akari',
        preferredTastes: <PuzzleTaste>{PuzzleTaste.math},
        supportsWordCards: true,
        liked: const <String>{},
        solved: const <String>{},
        quickSkips: const <String, int>{},
      );
      expect(cooled, closeTo(exp(-0.8 * 0.28), 1e-9));

      // Selecting every available taste is the same as not filtering.
      final double all = DealPreferenceModel.tasteMultiplier(
        gameId: 'game_2048',
        preferredTastes: PuzzleTaste.values.toSet(),
        supportsWordCards: true,
        liked: const <String>{},
        solved: const <String>{},
        quickSkips: const <String, int>{},
      );
      expect(all, closeTo(1.0, 1e-9));

      final double none = DealPreferenceModel.tasteMultiplier(
        gameId: 'game_2048',
        preferredTastes: const <PuzzleTaste>{},
        supportsWordCards: true,
        liked: const <String>{},
        solved: const <String>{},
        quickSkips: const <String, int>{},
      );
      expect(none, closeTo(1.0, 1e-9));
    });

    test('non-English excludes word from onboarding bias', () {
      // Word alone is not an eligible chosen taste outside English.
      final double wordOnly = DealPreferenceModel.tasteMultiplier(
        gameId: 'find_word',
        preferredTastes: <PuzzleTaste>{PuzzleTaste.word},
        supportsWordCards: false,
        liked: const <String>{},
        solved: const <String>{},
        quickSkips: const <String, int>{},
      );
      expect(wordOnly, closeTo(1.0, 1e-9));

      // The chosen logic taste still boosts logic cards.
      final double logic = DealPreferenceModel.tasteMultiplier(
        gameId: 'akari',
        preferredTastes: <PuzzleTaste>{PuzzleTaste.logic},
        supportsWordCards: false,
        liked: const <String>{},
        solved: const <String>{},
        quickSkips: const <String, int>{},
      );
      expect(logic, closeTo(exp(2.0 * 0.28), 1e-9));

      // Word drops out of the intersection, so word cards are cooled.
      final double mixed = DealPreferenceModel.tasteMultiplier(
        gameId: 'find_word',
        preferredTastes: <PuzzleTaste>{PuzzleTaste.word, PuzzleTaste.logic},
        supportsWordCards: false,
        liked: const <String>{},
        solved: const <String>{},
        quickSkips: const <String, int>{},
      );
      expect(mixed, closeTo(exp(-0.8 * 0.28), 1e-9));
    });

    test('learns from other games in the same taste only', () {
      double taste({
        String gameId = 'akari',
        Set<String> liked = const <String>{},
        Set<String> disliked = const <String>{},
        Set<String> blocked = const <String>{},
        Set<String> solved = const <String>{},
        Map<String, int> quickSkips = const <String, int>{},
        Map<String, int> solveCounts = const <String, int>{},
      }) {
        return DealPreferenceModel.tasteMultiplier(
          gameId: gameId,
          preferredTastes: const <PuzzleTaste>{},
          supportsWordCards: true,
          liked: liked,
          disliked: disliked,
          blocked: blocked,
          solved: solved,
          quickSkips: quickSkips,
          solveCounts: solveCounts,
        );
      }

      // Self is excluded because gameWeight already counted it.
      expect(taste(liked: <String>{'akari'}), closeTo(1.0, 1e-9));
      expect(taste(disliked: <String>{'akari'}), closeTo(1.0, 1e-9));

      // Same taste liked, disliked, blocked, skipped and solved.
      expect(taste(liked: <String>{'bridges'}), closeTo(exp(0.28), 1e-9));
      expect(taste(disliked: <String>{'bridges'}), closeTo(exp(-0.28), 1e-9));
      expect(
        taste(blocked: <String>{'bridges'}),
        closeTo(exp(-0.9 * 0.28), 1e-9),
      );
      expect(
        taste(quickSkips: <String, int>{'bridges': 2}),
        closeTo(exp(-0.5 * 0.28), 1e-9),
      );
      expect(
        taste(quickSkips: <String, int>{'bridges': 5}),
        closeTo(exp(-0.75 * 0.28), 1e-9),
      );
      expect(
        taste(solved: <String>{'bridges'}),
        closeTo(exp(0.35 * 0.28), 1e-9),
      );
      expect(
        taste(
          solved: <String>{'bridges'},
          solveCounts: <String, int>{'bridges': 4},
        ),
        closeTo(exp(0.65 * 0.28), 1e-9),
      );

      // Solved with skips or dislike/block does not get the solve boost.
      expect(
        taste(
          solved: <String>{'bridges'},
          quickSkips: <String, int>{'bridges': 2},
        ),
        closeTo(exp(-0.5 * 0.28), 1e-9),
      );
      expect(
        taste(solved: <String>{'bridges'}, disliked: <String>{'bridges'}),
        closeTo(exp(-1.0 * 0.28), 1e-9),
      );
      expect(
        taste(solved: <String>{'bridges'}, blocked: <String>{'bridges'}),
        closeTo(exp(-0.9 * 0.28), 1e-9),
      );

      // Other tastes do not leak in.
      expect(taste(liked: <String>{'find_word'}), closeTo(1.0, 1e-9));

      // Combined signals add on the taste axis.
      expect(
        taste(liked: <String>{'bridges'}, solved: <String>{'futoshiki'}),
        closeTo(exp(1.35 * 0.28), 1e-9),
      );

      // A liked cousin that is also blocked cools, never nets positive.
      final double blockedLikedTaste = taste(
        liked: <String>{'bridges'},
        blocked: <String>{'bridges'},
      );
      expect(blockedLikedTaste, closeTo(exp(-0.9 * 0.28), 1e-9));
      expect(blockedLikedTaste, lessThan(1.0));

      final double blockedLikedFamily = DealPreferenceModel.familyMultiplier(
        gameId: 'masyu',
        familyOf: dealFamilyOf,
        liked: <String>{'slitherlink'},
        blocked: <String>{'slitherlink'},
        solved: const <String>{},
        quickSkips: const <String, int>{},
      );
      expect(blockedLikedFamily, closeTo(exp(-0.9 * 0.25), 1e-9));
      expect(blockedLikedFamily, lessThan(1.0));

      // Onboarding and learned signals combine.
      final double combined = DealPreferenceModel.tasteMultiplier(
        gameId: 'akari',
        preferredTastes: <PuzzleTaste>{PuzzleTaste.logic},
        supportsWordCards: true,
        liked: <String>{'bridges'},
        solved: const <String>{},
        quickSkips: const <String, int>{},
      );
      // 2.0 + 1.0 = 3.0 on the score axis clamps to the 0.81 exponent cap.
      expect(combined, closeTo(exp(0.81), 1e-9));
    });

    test('clamps extreme taste scores to the bounded range', () {
      String? allLogic(String id) => 'LOGIC';
      const Set<String> many = <String>{
        'a1',
        'a2',
        'a3',
        'a4',
        'a5',
        'a6',
        'a7',
        'a8',
      };
      final double high = DealPreferenceModel.tasteMultiplier(
        gameId: 'target',
        preferredTastes: const <PuzzleTaste>{},
        supportsWordCards: true,
        liked: many,
        solved: const <String>{},
        quickSkips: const <String, int>{},
        categoryOf: allLogic,
      );
      expect(high, closeTo(exp(0.81), 1e-9));

      final double low = DealPreferenceModel.tasteMultiplier(
        gameId: 'target',
        preferredTastes: const <PuzzleTaste>{},
        supportsWordCards: true,
        liked: const <String>{},
        disliked: many,
        solved: const <String>{},
        quickSkips: const <String, int>{},
        categoryOf: allLogic,
      );
      expect(low, closeTo(exp(-0.80), 1e-9));
    });
  });

  group('DealPreferenceModel.familyMultiplier', () {
    test('lifts and cools cousins but never self or unrelated games', () {
      double family({
        String gameId = 'masyu',
        Set<String> liked = const <String>{},
        Set<String> disliked = const <String>{},
        Set<String> blocked = const <String>{},
        Set<String> solved = const <String>{},
        Map<String, int> quickSkips = const <String, int>{},
      }) {
        return DealPreferenceModel.familyMultiplier(
          gameId: gameId,
          familyOf: dealFamilyOf,
          liked: liked,
          disliked: disliked,
          blocked: blocked,
          solved: solved,
          quickSkips: quickSkips,
        );
      }

      expect(family(liked: <String>{'slitherlink'}), closeTo(exp(0.25), 1e-9));
      expect(
        family(disliked: <String>{'slitherlink'}),
        closeTo(exp(-0.25), 1e-9),
      );
      expect(
        family(blocked: <String>{'slitherlink'}),
        closeTo(exp(-0.9 * 0.25), 1e-9),
      );
      expect(
        family(quickSkips: <String, int>{'slitherlink': 2}),
        closeTo(exp(-0.5 * 0.25), 1e-9),
      );
      expect(
        family(quickSkips: <String, int>{'slitherlink': 5}),
        closeTo(exp(-0.75 * 0.25), 1e-9),
      );
      expect(family(solved: <String>{'slitherlink'}), closeTo(exp(0.1), 1e-9));

      // Self and unrelated games leave the multiplier neutral.
      expect(family(liked: <String>{'masyu'}), closeTo(1.0, 1e-9));
      expect(family(liked: <String>{'akari'}), closeTo(1.0, 1e-9));
      expect(family(disliked: <String>{'akari'}), closeTo(1.0, 1e-9));

      // Solved with skips does not get the family solve boost.
      expect(
        family(
          solved: <String>{'slitherlink'},
          quickSkips: <String, int>{'slitherlink': 1},
        ),
        closeTo(exp(-0.25 * 0.25), 1e-9),
      );
    });

    test('clamps extreme family scores to the bounded range', () {
      final double high = DealPreferenceModel.familyMultiplier(
        gameId: 'masyu',
        familyOf: dealFamilyOf,
        liked: const <String>{'slitherlink', 'yajilin', 'gokigen_naname'},
        solved: const <String>{},
        quickSkips: const <String, int>{},
      );
      expect(high, closeTo(exp(0.55), 1e-9));

      final double low = DealPreferenceModel.familyMultiplier(
        gameId: 'masyu',
        familyOf: dealFamilyOf,
        liked: const <String>{},
        disliked: const <String>{'slitherlink', 'yajilin', 'gokigen_naname'},
        blocked: const <String>{'slitherlink', 'yajilin', 'gokigen_naname'},
        solved: const <String>{},
        quickSkips: const <String, int>{},
      );
      expect(low, closeTo(exp(-0.55), 1e-9));
    });
  });

  group('DealPreferenceModel.rhythmForPreferences', () {
    test('returns the exact onboarding patterns', () {
      List<CardKind> rhythm(
        Set<PuzzleTaste> prefs, {
        bool supportsWordCards = true,
      }) {
        return DealPreferenceModel.rhythmForPreferences(
          preferredTastes: prefs,
          supportsWordCards: supportsWordCards,
          liked: const <String>{},
          quickSkips: const <String, int>{},
        );
      }

      expect(rhythm(const <PuzzleTaste>{}), dealRhythm);
      expect(rhythm(<PuzzleTaste>{PuzzleTaste.word}), <CardKind>[
        CardKind.word,
        CardKind.think,
        CardKind.word,
        CardKind.snap,
        CardKind.word,
        CardKind.think,
        CardKind.word,
        CardKind.think,
      ]);
      expect(rhythm(<PuzzleTaste>{PuzzleTaste.quick}), <CardKind>[
        CardKind.snap,
        CardKind.think,
        CardKind.word,
        CardKind.think,
        CardKind.snap,
        CardKind.think,
        CardKind.snap,
        CardKind.think,
      ]);
      expect(rhythm(<PuzzleTaste>{PuzzleTaste.logic}), <CardKind>[
        CardKind.think,
        CardKind.word,
        CardKind.think,
        CardKind.think,
        CardKind.think,
        CardKind.snap,
        CardKind.think,
        CardKind.think,
      ]);
      expect(
        rhythm(<PuzzleTaste>{PuzzleTaste.spatial, PuzzleTaste.math}),
        <CardKind>[
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.think,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
          CardKind.think,
        ],
      );
      expect(
        rhythm(<PuzzleTaste>{PuzzleTaste.logic, PuzzleTaste.word}),
        <CardKind>[
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
          CardKind.word,
        ],
      );
      expect(
        rhythm(<PuzzleTaste>{PuzzleTaste.logic, PuzzleTaste.quick}),
        <CardKind>[
          CardKind.think,
          CardKind.snap,
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
          CardKind.think,
        ],
      );
      expect(
        rhythm(<PuzzleTaste>{PuzzleTaste.word, PuzzleTaste.quick}),
        <CardKind>[
          CardKind.word,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
        ],
      );
      // All available tastes selected falls back to the baseline.
      expect(rhythm(PuzzleTaste.values.toSet()), dealRhythm);
      // Non-English ignores word and a word-only pick is neutral.
      expect(
        rhythm(<PuzzleTaste>{PuzzleTaste.word}, supportsWordCards: false),
        dealRhythm,
      );
      expect(
        rhythm(<PuzzleTaste>{
          PuzzleTaste.word,
          PuzzleTaste.quick,
        }, supportsWordCards: false),
        <CardKind>[
          CardKind.snap,
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
        ],
      );
    });

    test('learned signals shift slots only at index 5 or 7', () {
      List<CardKind> learned({
        Set<String> liked = const <String>{},
        Set<String> disliked = const <String>{},
        Set<String> blocked = const <String>{},
        Map<String, int> quickSkips = const <String, int>{},
      }) {
        return DealPreferenceModel.rhythmForPreferences(
          preferredTastes: const <PuzzleTaste>{},
          supportsWordCards: true,
          liked: liked,
          disliked: disliked,
          blocked: blocked,
          quickSkips: quickSkips,
        );
      }

      // Strong dislike for word cards drops the second word beat.
      final List<CardKind> wordDown = learned(
        disliked: <String>{'find_word', 'word_scramble', 'word_ladder'},
      );
      expect(wordDown, <CardKind>[
        CardKind.think,
        CardKind.word,
        CardKind.think,
        CardKind.snap,
        CardKind.think,
        CardKind.think,
        CardKind.think,
        CardKind.snap,
      ]);
      _expectRhythmInvariant(wordDown, reason: 'wordDown');

      // Strong love for word cards turns the trailing snap into a word.
      final List<CardKind> wordUp = learned(
        liked: <String>{'find_word', 'word_scramble', 'word_ladder'},
      );
      expect(wordUp, <CardKind>[
        CardKind.think,
        CardKind.word,
        CardKind.think,
        CardKind.snap,
        CardKind.think,
        CardKind.word,
        CardKind.think,
        CardKind.word,
      ]);
      _expectRhythmInvariant(wordUp, reason: 'wordUp');

      // Strong dislike for quick cards drops the trailing snap.
      final List<CardKind> snapDown = learned(
        disliked: <String>{'color_match', 'schulte_table', 'simon_sequence'},
      );
      expect(snapDown, <CardKind>[
        CardKind.think,
        CardKind.word,
        CardKind.think,
        CardKind.snap,
        CardKind.think,
        CardKind.word,
        CardKind.think,
        CardKind.think,
      ]);
      _expectRhythmInvariant(snapDown, reason: 'snapDown');

      // Strong love for quick cards turns the second word into a snap.
      final List<CardKind> snapUp = learned(
        liked: <String>{'color_match', 'schulte_table', 'simon_sequence'},
      );
      expect(snapUp, <CardKind>[
        CardKind.think,
        CardKind.word,
        CardKind.think,
        CardKind.snap,
        CardKind.think,
        CardKind.snap,
        CardKind.think,
        CardKind.snap,
      ]);
      _expectRhythmInvariant(snapUp, reason: 'snapUp');

      // Both strong: neither half swaps.
      final List<CardKind> both = learned(
        liked: <String>{
          'find_word',
          'word_scramble',
          'word_ladder',
          'color_match',
          'schulte_table',
          'simon_sequence',
        },
      );
      expect(both, dealRhythm);

      // Both strongly negative drops both optional slots.
      final List<CardKind> bothDown = learned(
        disliked: <String>{
          'find_word',
          'word_scramble',
          'word_ladder',
          'color_match',
          'schulte_table',
          'simon_sequence',
        },
      );
      expect(bothDown, <CardKind>[
        CardKind.think,
        CardKind.word,
        CardKind.think,
        CardKind.snap,
        CardKind.think,
        CardKind.think,
        CardKind.think,
        CardKind.think,
      ]);
      _expectRhythmInvariant(bothDown, reason: 'bothDown');
    });

    test('every taste combination keeps word and snap beats apart', () {
      for (int mask = 0; mask < 32; mask++) {
        final Set<PuzzleTaste> prefs = <PuzzleTaste>{
          for (int i = 0; i < PuzzleTaste.values.length; i++)
            if ((mask & (1 << i)) != 0) PuzzleTaste.values[i],
        };
        for (final bool supportsWordCards in <bool>[true, false]) {
          final List<CardKind> rhythm =
              DealPreferenceModel.rhythmForPreferences(
                preferredTastes: prefs,
                supportsWordCards: supportsWordCards,
                liked: const <String>{},
                quickSkips: const <String, int>{},
              );
          _expectRhythmInvariant(
            rhythm,
            reason: 'prefs=$prefs english=$supportsWordCards',
          );
        }
      }
    });
  });

  group('DealPreferenceModel.tuneFirstTen', () {
    test('defaults to the exact first-ten hand', () {
      final List<String> tuned = DealPreferenceModel.tuneFirstTen(
        baseFirstTen: firstTenIds,
        preferredTastes: const <PuzzleTaste>{},
        supportsWordCards: true,
        difficulty: DifficultyPreference.balanced,
      );
      expect(tuned, firstTenIds);
    });

    test(
      'leading choices put math, word, quick, spatial and challenging first',
      () {
        List<String> tune({
          Set<PuzzleTaste> prefs = const <PuzzleTaste>{},
          DifficultyPreference difficulty = DifficultyPreference.balanced,
          bool supportsWordCards = true,
        }) {
          return DealPreferenceModel.tuneFirstTen(
            baseFirstTen: firstTenIds,
            preferredTastes: prefs,
            supportsWordCards: supportsWordCards,
            difficulty: difficulty,
            familyOf: dealFamilyOf,
          );
        }

        final List<String> math = tune(prefs: <PuzzleTaste>{PuzzleTaste.math});
        expect(math.first, 'game_2048');
        expect(math.toSet(), firstTenIds.toSet());

        final List<String> word = tune(prefs: <PuzzleTaste>{PuzzleTaste.word});
        expect(word.first, 'find_word');
        expect(word.toSet(), firstTenIds.toSet());

        final List<String> quick = tune(
          prefs: <PuzzleTaste>{PuzzleTaste.quick},
        );
        expect(quick.first, 'color_match');
        expect(quick.toSet(), firstTenIds.toSet());

        final List<String> spatial = tune(
          prefs: <PuzzleTaste>{PuzzleTaste.spatial},
        );
        expect(spatial.first, 'water_sort');
        expect(spatial.toSet(), firstTenIds.toSet());

        final List<String> challenging = tune(
          difficulty: DifficultyPreference.challenging,
        );
        expect(challenging.first, 'lights_out');
        expect(challenging.toSet(), firstTenIds.toSet());

        // Math plus challenging still leads with the chosen taste.
        final List<String> mathChallenging = tune(
          prefs: <PuzzleTaste>{PuzzleTaste.math},
          difficulty: DifficultyPreference.challenging,
        );
        expect(mathChallenging.first, 'game_2048');
        expect(mathChallenging.toSet(), firstTenIds.toSet());
      },
    );

    test('every preference and difficulty keeps permutation and spacing', () {
      for (int mask = 0; mask < 32; mask++) {
        final Set<PuzzleTaste> prefs = <PuzzleTaste>{
          for (int i = 0; i < PuzzleTaste.values.length; i++)
            if ((mask & (1 << i)) != 0) PuzzleTaste.values[i],
        };
        for (final DifficultyPreference difficulty
            in DifficultyPreference.values) {
          for (final bool supportsWordCards in <bool>[true, false]) {
            final List<String> tuned = DealPreferenceModel.tuneFirstTen(
              baseFirstTen: firstTenIds,
              preferredTastes: prefs,
              supportsWordCards: supportsWordCards,
              difficulty: difficulty,
              familyOf: dealFamilyOf,
            );
            final String label =
                'prefs=$prefs difficulty=$difficulty english=$supportsWordCards';
            expect(tuned.length, firstTenIds.length, reason: label);
            expect(tuned.toSet(), firstTenIds.toSet(), reason: label);
            expect(tuned.toSet().length, tuned.length, reason: label);
            for (int i = 1; i < tuned.length; i++) {
              final String prev = tuned[i - 1];
              final String current = tuned[i];
              expect(
                dealFamilyOf(current),
                isNot(dealFamilyOf(prev)),
                reason: '$label: $prev and $current share a family',
              );
              final CardKind prevKind = cardKindOf(prev);
              final CardKind currentKind = cardKindOf(current);
              if (prevKind == CardKind.word) {
                expect(
                  currentKind,
                  isNot(CardKind.word),
                  reason: '$label: two word cards adjacent at $i',
                );
              }
              if (prevKind == CardKind.snap) {
                expect(
                  currentKind,
                  isNot(CardKind.snap),
                  reason: '$label: two snap cards adjacent at $i',
                );
              }
            }
          }
        }
      }
    });
  });

  group('DealPreferenceModel.overallFastSolvesFromStats', () {
    test('counts fast unassisted solves across games', () {
      final Map<String, GameStat> stats = <String, GameStat>{
        'a': _stat(
          solves: 3,
          assisted: 1,
          times: const <int>[50000, 60000, 200000],
          unassistedTimes: const <int>[50000, 60000],
        ),
        'b': _stat(solves: 2, assisted: 2, times: const <int>[45000, 30000]),
        'c': _stat(solves: 5, times: const <int>[0, 120000, 120001, 5000]),
        'd': _stat(solves: 1, assisted: 3, times: const <int>[5000]),
        // Legacy row with assisted solves and no unassistedTimes stays
        // conservative (0) so fast assisted solves cannot falsely promote.
        'legacy_mixed': _stat(
          solves: 4,
          assisted: 2,
          times: const <int>[40000, 40000, 200000, 200000],
        ),
      };
      expect(DealPreferenceModel.overallFastSolvesFromStats(stats), 4);
      expect(
        DealPreferenceModel.overallFastSolvesFromStats(stats, targetMs: 60000),
        3,
      );
      expect(
        DealPreferenceModel.resolveFeedTierIndex(
          tierCount: 3,
          fixedFeedSize: false,
          preference: DifficultyPreference.balanced,
          gameStat: stats['legacy_mixed']!,
        ),
        0,
      );
    });

    test('mixed fast assisted and slow unassisted solves never promote', () {
      GameStat mixed = const GameStat();
      for (int i = 0; i < 3; i++) {
        mixed = mixed.record(40000, assisted: true);
      }
      mixed = mixed.record(200000).record(200000);

      final Map<String, GameStat> stats = <String, GameStat>{
        'futoshiki': mixed,
      };
      expect(DealPreferenceModel.overallFastSolvesFromStats(stats), 0);
      expect(
        DealPreferenceModel.resolveFeedTierIndex(
          tierCount: 3,
          fixedFeedSize: false,
          preference: DifficultyPreference.balanced,
          gameStat: mixed,
        ),
        0,
      );
    });
  });

  group('DealPreferenceModel.resolveFeedTierIndex', () {
    int resolve({
      int tierCount = 3,
      bool fixedFeedSize = false,
      DifficultyPreference preference = DifficultyPreference.balanced,
      GameStat gameStat = const GameStat(),
      int overallFastSolves = 0,
      int gameQuickSkips = 0,
      bool isLiked = false,
      int targetMs = 120000,
      int briskMs = 75000,
    }) {
      return DealPreferenceModel.resolveFeedTierIndex(
        tierCount: tierCount,
        fixedFeedSize: fixedFeedSize,
        preference: preference,
        gameStat: gameStat,
        overallFastSolves: overallFastSolves,
        gameQuickSkips: gameQuickSkips,
        isLiked: isLiked,
        targetMs: targetMs,
        briskMs: briskMs,
      );
    }

    test('ambiguous ladders and Daily Five always start at index 0', () {
      final GameStat strong = _stat(
        solves: 20,
        times: List<int>.filled(20, 30000),
      );
      for (final DifficultyPreference pref in DifficultyPreference.values) {
        expect(
          resolve(
            tierCount: 3,
            fixedFeedSize: true,
            preference: pref,
            gameStat: strong,
            overallFastSolves: 100,
            isLiked: true,
          ),
          0,
        );
      }
      expect(
        resolve(
          tierCount: 1,
          preference: DifficultyPreference.challenging,
          gameStat: strong,
        ),
        0,
      );
      expect(
        resolve(
          tierCount: 0,
          preference: DifficultyPreference.challenging,
          gameStat: strong,
        ),
        0,
      );
    });

    test('Gentle stays easy until four fast solves and backs off on skips', () {
      int gentle(GameStat stat, {int skips = 0, int tierCount = 3}) {
        return resolve(
          tierCount: tierCount,
          preference: DifficultyPreference.gentle,
          gameStat: stat,
          gameQuickSkips: skips,
        );
      }

      expect(
        gentle(_stat(solves: 3, times: const <int>[50000, 60000, 70000])),
        0,
      );
      expect(
        gentle(
          _stat(solves: 4, times: const <int>[50000, 60000, 70000, 80000]),
        ),
        1,
      );
      expect(
        gentle(
          _stat(solves: 4, times: const <int>[50000, 60000, 70000, 80000]),
          skips: 1,
        ),
        1,
      );
      expect(
        gentle(
          _stat(solves: 4, times: const <int>[50000, 60000, 70000, 80000]),
          skips: 2,
        ),
        0,
      );
      // Gentle caps at one rung even on longer ladders.
      expect(
        gentle(
          _stat(solves: 8, times: List<int>.filled(8, 40000)),
          tierCount: 4,
        ),
        1,
      );
      // Assisted fast solves do not count.
      expect(
        gentle(
          _stat(
            solves: 4,
            assisted: 4,
            times: const <int>[40000, 40000, 40000, 40000],
          ),
        ),
        0,
      );
    });

    test('Balanced steps easy to medium to hard with speed and guards', () {
      int balanced(
        GameStat stat, {
        int tierCount = 3,
        int overall = 0,
        int skips = 0,
        bool liked = false,
      }) {
        return resolve(
          tierCount: tierCount,
          preference: DifficultyPreference.balanced,
          gameStat: stat,
          overallFastSolves: overall,
          gameQuickSkips: skips,
          isLiked: liked,
        );
      }

      expect(balanced(const GameStat()), 0);
      expect(balanced(_stat(solves: 1, times: const <int>[80000])), 0);
      expect(balanced(_stat(solves: 2, times: const <int>[80000, 80000])), 1);
      expect(
        balanced(
          _stat(solves: 4, times: const <int>[80000, 80000, 80000, 80000]),
        ),
        1,
      );
      expect(
        balanced(
          _stat(
            solves: 5,
            times: const <int>[80000, 80000, 80000, 80000, 80000],
          ),
        ),
        2,
      );

      // Liked bonus at four fast solves.
      expect(
        balanced(
          _stat(solves: 4, times: const <int>[80000, 80000, 80000, 80000]),
          liked: true,
        ),
        2,
      );
      expect(
        balanced(
          _stat(solves: 3, times: const <int>[80000, 80000, 80000]),
          liked: true,
        ),
        1,
      );

      // Brisk solves accelerate the climb.
      expect(
        balanced(_stat(solves: 3, times: const <int>[60000, 60000, 60000])),
        2,
      );
      expect(
        balanced(_stat(solves: 3, times: const <int>[80000, 80000, 80000])),
        1,
      );

      // Cross-game fast solves lift a single brisk solve to medium.
      expect(
        balanced(_stat(solves: 1, times: const <int>[50000]), overall: 10),
        1,
      );
      expect(
        balanced(_stat(solves: 1, times: const <int>[50000]), overall: 9),
        0,
      );

      // Quick-skip guardrail cools early steps but not a solid record.
      expect(
        balanced(
          _stat(solves: 3, times: const <int>[80000, 80000, 80000]),
          skips: 2,
        ),
        0,
      );
      expect(
        balanced(
          _stat(solves: 4, times: const <int>[80000, 80000, 80000, 80000]),
          skips: 2,
        ),
        1,
      );
      expect(
        balanced(
          _stat(
            solves: 5,
            times: const <int>[80000, 80000, 80000, 80000, 80000],
          ),
          skips: 2,
        ),
        2,
      );

      // Longer ladders keep climbing and clamp at the top.
      expect(
        balanced(
          _stat(solves: 8, times: List<int>.filled(8, 80000)),
          tierCount: 5,
        ),
        3,
      );
      expect(
        balanced(
          _stat(solves: 10, times: List<int>.filled(10, 80000)),
          tierCount: 3,
        ),
        2,
      );

      // Target boundary is inclusive at 120 seconds.
      expect(balanced(_stat(solves: 2, times: const <int>[120000, 120000])), 1);
      expect(balanced(_stat(solves: 2, times: const <int>[120000, 120001])), 0);

      // Assisted solves never escalate the tier.
      expect(
        balanced(
          _stat(
            solves: 5,
            assisted: 5,
            times: const <int>[40000, 40000, 40000, 40000, 40000],
          ),
        ),
        0,
      );
      expect(
        balanced(
          _stat(
            solves: 5,
            assisted: 4,
            times: const <int>[40000, 40000, 40000, 40000, 40000],
          ),
        ),
        0,
      );
      expect(
        balanced(
          _stat(
            solves: 5,
            assisted: 3,
            times: const <int>[40000, 40000, 40000, 40000, 40000],
            unassistedTimes: const <int>[40000, 40000],
          ),
        ),
        1,
      );
    });

    test('Challenging starts medium, steps to hard, and guards its floor', () {
      int challenging(
        GameStat stat, {
        int tierCount = 3,
        int overall = 0,
        int skips = 0,
        bool liked = false,
      }) {
        return resolve(
          tierCount: tierCount,
          preference: DifficultyPreference.challenging,
          gameStat: stat,
          overallFastSolves: overall,
          gameQuickSkips: skips,
          isLiked: liked,
        );
      }

      expect(challenging(const GameStat()), 1);
      // A fast solve that is not brisk keeps medium.
      expect(challenging(_stat(solves: 1, times: const <int>[90000])), 1);
      // A brisk solve steps straight to hard.
      expect(challenging(_stat(solves: 1, times: const <int>[50000])), 2);
      // Two fast solves step to hard.
      expect(
        challenging(_stat(solves: 2, times: const <int>[90000, 90000])),
        2,
      );
      // Liked bonus at one fast solve.
      expect(
        challenging(_stat(solves: 1, times: const <int>[90000]), liked: true),
        2,
      );
      // Cross-game fast solves bonus.
      expect(
        challenging(_stat(solves: 1, times: const <int>[90000]), overall: 6),
        2,
      );
      expect(
        challenging(_stat(solves: 1, times: const <int>[90000]), overall: 5),
        1,
      );

      // Quick-skip floor guardrail.
      expect(challenging(const GameStat(), skips: 3), 0);
      expect(challenging(const GameStat(), skips: 2), 1);
      expect(
        challenging(_stat(solves: 1, times: const <int>[90000]), skips: 3),
        0,
      );
      expect(
        challenging(
          _stat(solves: 1, times: const <int>[90000]),
          skips: 3,
          liked: true,
        ),
        1,
      );

      // Assisted solves do not escalate.
      expect(
        challenging(
          _stat(solves: 2, assisted: 2, times: const <int>[50000, 50000]),
        ),
        1,
      );

      // Longer ladders climb and clamp.
      expect(
        challenging(
          _stat(solves: 3, times: const <int>[90000, 90000, 90000]),
          tierCount: 4,
        ),
        2,
      );
      expect(
        challenging(
          _stat(solves: 4, times: const <int>[90000, 90000, 90000, 90000]),
          tierCount: 4,
        ),
        3,
      );
    });
  });

  group('DealPreferencesNotifier', () {
    test(
      'reads, completes onboarding and persists through the store',
      () async {
        final MemoryKeyValueStore rows = MemoryKeyValueStore();
        final ProviderContainer container = ProviderContainer(
          overrides: [
            dealPreferencesStoreProvider.overrideWithValue(
              DealPreferencesStore(rows),
            ),
          ],
        );
        addTearDown(container.dispose);
        expect(
          container.read(dealPreferencesProvider),
          const DealPreferences(),
        );

        final DealPreferencesNotifier notifier = container.read(
          dealPreferencesProvider.notifier,
        );
        await notifier.completeOnboarding(
          preferredTastes: <PuzzleTaste>{PuzzleTaste.math, PuzzleTaste.quick},
          difficulty: DifficultyPreference.challenging,
        );
        final DealPreferences state = container.read(dealPreferencesProvider);
        expect(state.onboardingCompleted, isTrue);
        expect(state.preferredTastes, <PuzzleTaste>{
          PuzzleTaste.math,
          PuzzleTaste.quick,
        });
        expect(state.difficulty, DifficultyPreference.challenging);
        expect(DealPreferencesStore(rows).read(), state);
      },
    );

    test(
      'skip and mark keep existing choices and set onboarding done',
      () async {
        final MemoryKeyValueStore rows = MemoryKeyValueStore();
        await DealPreferencesStore(rows).write(
          const DealPreferences(
            preferredTastes: <PuzzleTaste>{PuzzleTaste.logic},
            difficulty: DifficultyPreference.gentle,
          ),
        );
        final ProviderContainer container = ProviderContainer(
          overrides: [
            dealPreferencesStoreProvider.overrideWithValue(
              DealPreferencesStore(rows),
            ),
          ],
        );
        addTearDown(container.dispose);
        final DealPreferencesNotifier notifier = container.read(
          dealPreferencesProvider.notifier,
        );

        await notifier.skipOnboarding();
        expect(
          container.read(dealPreferencesProvider).onboardingCompleted,
          isTrue,
        );
        expect(
          container.read(dealPreferencesProvider).preferredTastes,
          <PuzzleTaste>{PuzzleTaste.logic},
        );
        expect(
          container.read(dealPreferencesProvider).difficulty,
          DifficultyPreference.gentle,
        );

        final MemoryKeyValueStore rows2 = MemoryKeyValueStore();
        final ProviderContainer container2 = ProviderContainer(
          overrides: [
            dealPreferencesStoreProvider.overrideWithValue(
              DealPreferencesStore(rows2),
            ),
          ],
        );
        addTearDown(container2.dispose);
        await container2
            .read(dealPreferencesProvider.notifier)
            .markOnboardingCompleted();
        expect(
          container2.read(dealPreferencesProvider).onboardingCompleted,
          isTrue,
        );
        expect(
          container2.read(dealPreferencesProvider).difficulty,
          DifficultyPreference.balanced,
        );
      },
    );

    test(
      'updates preferences, dislikes, skips, cards seen and reset',
      () async {
        final MemoryKeyValueStore rows = MemoryKeyValueStore();
        final ProviderContainer container = ProviderContainer(
          overrides: [
            dealPreferencesStoreProvider.overrideWithValue(
              DealPreferencesStore(rows),
            ),
          ],
        );
        addTearDown(container.dispose);
        final DealPreferencesNotifier notifier = container.read(
          dealPreferencesProvider.notifier,
        );

        await notifier.updatePreferences(
          preferredTastes: <PuzzleTaste>{PuzzleTaste.spatial},
        );
        expect(
          container.read(dealPreferencesProvider).preferredTastes,
          <PuzzleTaste>{PuzzleTaste.spatial},
        );
        expect(
          container.read(dealPreferencesProvider).difficulty,
          DifficultyPreference.balanced,
        );

        await notifier.updatePreferences(
          difficulty: DifficultyPreference.challenging,
        );
        expect(
          container.read(dealPreferencesProvider).preferredTastes,
          <PuzzleTaste>{PuzzleTaste.spatial},
        );
        expect(
          container.read(dealPreferencesProvider).difficulty,
          DifficultyPreference.challenging,
        );

        await notifier.toggleDislike('akari');
        expect(
          container.read(dealPreferencesProvider).dislikedGameIds,
          <String>{'akari'},
        );
        expect(
          container.read(dealPreferencesProvider).hasLearnedSignals,
          isTrue,
        );
        await notifier.clearDislike('akari');
        expect(
          container.read(dealPreferencesProvider).dislikedGameIds,
          isEmpty,
        );
        // Clearing a missing dislike is a no-op.
        await notifier.clearDislike('akari');

        for (int i = 0; i < 25; i++) {
          await notifier.recordQuickSkip('bridges');
        }
        expect(
          container.read(dealPreferencesProvider).quickSkips['bridges'],
          DealPreferences.maxQuickSkipsPerGame,
        );

        for (int i = 0; i < 3; i++) {
          await notifier.recordCardSeen();
        }
        expect(container.read(dealPreferencesProvider).cardsSeen, 3);

        await notifier.toggleDislike('sudoku');
        await notifier.resetLearnedSignals();
        final DealPreferences afterReset = container.read(
          dealPreferencesProvider,
        );
        expect(afterReset.dislikedGameIds, isEmpty);
        expect(afterReset.quickSkips, isEmpty);
        expect(afterReset.hasLearnedSignals, isFalse);
        expect(afterReset.preferredTastes, <PuzzleTaste>{PuzzleTaste.spatial});
        expect(afterReset.difficulty, DifficultyPreference.challenging);
        expect(afterReset.cardsSeen, 3);
        expect(DealPreferencesStore(rows).read(), afterReset);
      },
    );

    test('build reads an existing stored row synchronously', () async {
      final MemoryKeyValueStore rows = MemoryKeyValueStore();
      await DealPreferencesStore(rows).write(
        const DealPreferences(
          onboardingCompleted: true,
          preferredTastes: <PuzzleTaste>{PuzzleTaste.word},
          difficulty: DifficultyPreference.gentle,
          dislikedGameIds: <String>{'sudoku'},
          quickSkips: <String, int>{'sudoku': 2},
          cardsSeen: 9,
        ),
      );
      final ProviderContainer container = ProviderContainer(
        overrides: [
          dealPreferencesStoreProvider.overrideWithValue(
            DealPreferencesStore(rows),
          ),
        ],
      );
      addTearDown(container.dispose);
      final DealPreferences state = container.read(dealPreferencesProvider);
      expect(state.onboardingCompleted, isTrue);
      expect(state.preferredTastes, <PuzzleTaste>{PuzzleTaste.word});
      expect(state.difficulty, DifficultyPreference.gentle);
      expect(state.dislikedGameIds, <String>{'sudoku'});
      expect(state.quickSkips, <String, int>{'sudoku': 2});
      expect(state.cardsSeen, 9);
    });
  });
}
