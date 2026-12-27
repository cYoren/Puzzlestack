import 'dart:math';

import 'package:flutter/foundation.dart';

import 'game_categories.dart';
import 'game_profiles.dart';
import 'key_value_store.dart';
import 'repositories/game_stats_repository.dart';

/// Broad puzzle tastes a player can choose during onboarding or change in
/// Settings.
enum PuzzleTaste {
  logic,
  word,
  spatial,
  math,
  quick;

  String get id => name;

  static PuzzleTaste? fromId(Object? raw) {
    if (raw is! String) return null;
    for (final PuzzleTaste taste in PuzzleTaste.values) {
      if (taste.id == raw) return taste;
    }
    return null;
  }
}

/// The tastes available for the active locale. Word cards only exist in
/// English, so other locales never ask about them.
List<PuzzleTaste> availablePuzzleTastes({required bool supportsWordCards}) {
  return <PuzzleTaste>[
    PuzzleTaste.logic,
    if (supportsWordCards) PuzzleTaste.word,
    PuzzleTaste.spatial,
    PuzzleTaste.math,
    PuzzleTaste.quick,
  ];
}

/// Maps a game id to its broad puzzle taste.
///
/// [categoryOf] lets tests supply categories without touching the registry.
/// The catalog category wins; when a game has no usable category, its card
/// kind decides between Word, Snap (quick) and Think (logic).
PuzzleTaste puzzleTasteForGame(
  String gameId, {
  String? Function(String id)? categoryOf,
}) {
  final String? category =
      categoryOf?.call(gameId) ?? GameFeed.find(gameId)?.category;
  switch (category) {
    case 'LOGIC':
      return PuzzleTaste.logic;
    case 'WORD':
      return PuzzleTaste.word;
    case 'SPATIAL':
      return PuzzleTaste.spatial;
    case 'MATH':
      return PuzzleTaste.math;
    case 'ATTENTION':
    case 'MEMORY':
      return PuzzleTaste.quick;
  }
  final CardKind? kind = gameProfiles[gameId]?.kind;
  if (kind == CardKind.word) return PuzzleTaste.word;
  if (kind == CardKind.snap) return PuzzleTaste.quick;
  return PuzzleTaste.logic;
}

/// How briskly the player wants the feed to step challenge up.
enum DifficultyPreference {
  gentle,
  balanced,
  challenging;

  String get id => name;

  static DifficultyPreference fromId(Object? raw) {
    if (raw is String) {
      for (final DifficultyPreference value in DifficultyPreference.values) {
        if (value.id == raw) return value;
      }
    }
    return DifficultyPreference.balanced;
  }
}

/// The persisted preference row: onboarding answers plus learned signals and
/// feed counters. Pure data, stored through [KeyValueStore] so no Hive
/// adapter or schema migration is needed.
@immutable
class DealPreferences {
  const DealPreferences({
    this.onboardingCompleted = false,
    this.preferredTastes = const <PuzzleTaste>{},
    this.difficulty = DifficultyPreference.balanced,
    this.dislikedGameIds = const <String>{},
    this.quickSkips = const <String, int>{},
    this.cardsSeen = 0,
  });

  static const int maxQuickSkipsPerGame = 20;

  final bool onboardingCompleted;
  final Set<PuzzleTaste> preferredTastes;
  final DifficultyPreference difficulty;

  /// Games the player explicitly asked to see less of ("Less like this").
  final Set<String> dislikedGameIds;

  /// Persisted count of skips under five seconds, capped per game.
  final Map<String, int> quickSkips;

  /// Persisted total feed advances, clamped to zero or more.
  final int cardsSeen;

  bool get hasLearnedSignals =>
      dislikedGameIds.isNotEmpty || quickSkips.isNotEmpty;

  DealPreferences copyWith({
    bool? onboardingCompleted,
    Set<PuzzleTaste>? preferredTastes,
    DifficultyPreference? difficulty,
    Set<String>? dislikedGameIds,
    Map<String, int>? quickSkips,
    int? cardsSeen,
  }) {
    return DealPreferences(
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      preferredTastes: preferredTastes ?? this.preferredTastes,
      difficulty: difficulty ?? this.difficulty,
      dislikedGameIds: dislikedGameIds ?? this.dislikedGameIds,
      quickSkips: quickSkips ?? this.quickSkips,
      cardsSeen: cardsSeen ?? this.cardsSeen,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'onboardingCompleted': onboardingCompleted,
    'preferredTastes': <String>[
      for (final PuzzleTaste taste in preferredTastes) taste.id,
    ],
    'difficulty': difficulty.id,
    'dislikedGameIds': dislikedGameIds.toList(growable: false),
    'quickSkips': <String, int>{...quickSkips},
    'cardsSeen': cardsSeen,
  };

  /// Reads a stored row while tolerating corrupt or partial data. Unknown
  /// tastes, wrong types, empty ids and out-of-range values are sanitized so a
  /// bad row never breaks the feed.
  static DealPreferences fromJson(Object? raw) {
    if (raw is! Map) return const DealPreferences();

    final bool onboardingCompleted = raw['onboardingCompleted'] is bool
        ? raw['onboardingCompleted'] as bool
        : false;

    final Set<PuzzleTaste> preferredTastes = <PuzzleTaste>{};
    final Object? rawTastes = raw['preferredTastes'];
    if (rawTastes is List) {
      for (final Object? item in rawTastes) {
        final PuzzleTaste? taste = PuzzleTaste.fromId(item);
        if (taste != null) preferredTastes.add(taste);
      }
    }

    final DifficultyPreference difficulty = DifficultyPreference.fromId(
      raw['difficulty'],
    );

    final Set<String> dislikedGameIds = <String>{};
    final Object? rawDisliked = raw['dislikedGameIds'];
    if (rawDisliked is List) {
      for (final Object? item in rawDisliked) {
        if (item is String && item.isNotEmpty) dislikedGameIds.add(item);
      }
    }

    final Map<String, int> quickSkips = <String, int>{};
    final Object? rawSkips = raw['quickSkips'];
    if (rawSkips is Map) {
      rawSkips.forEach((Object? key, Object? value) {
        if (key is! String || key.isEmpty || value is! int || value <= 0) {
          return;
        }
        quickSkips[key] = value.clamp(1, maxQuickSkipsPerGame).toInt();
      });
    }

    final int cardsSeen;
    final Object? rawCardsSeen = raw['cardsSeen'];
    if (rawCardsSeen is int) {
      cardsSeen = rawCardsSeen < 0 ? 0 : rawCardsSeen;
    } else {
      cardsSeen = 0;
    }

    return DealPreferences(
      onboardingCompleted: onboardingCompleted,
      preferredTastes: Set<PuzzleTaste>.unmodifiable(preferredTastes),
      difficulty: difficulty,
      dislikedGameIds: Set<String>.unmodifiable(dislikedGameIds),
      quickSkips: Map<String, int>.unmodifiable(quickSkips),
      cardsSeen: cardsSeen,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DealPreferences &&
            other.onboardingCompleted == onboardingCompleted &&
            setEquals(other.preferredTastes, preferredTastes) &&
            other.difficulty == difficulty &&
            setEquals(other.dislikedGameIds, dislikedGameIds) &&
            mapEquals(other.quickSkips, quickSkips) &&
            other.cardsSeen == cardsSeen;
  }

  @override
  int get hashCode => Object.hash(
    onboardingCompleted,
    Object.hashAllUnordered(preferredTastes),
    difficulty,
    Object.hashAllUnordered(dislikedGameIds),
    Object.hashAllUnordered(
      quickSkips.entries.map(
        (MapEntry<String, int> entry) => Object.hash(entry.key, entry.value),
      ),
    ),
    cardsSeen,
  );
}

/// One row in the shared pick store, beside today's picks and ledger rows.
class DealPreferencesStore {
  DealPreferencesStore(this._store);

  static const String storageKey = 'deal.preferences';

  final KeyValueStore _store;

  DealPreferences read() => DealPreferences.fromJson(_store.read(storageKey));

  Future<void> write(DealPreferences prefs) =>
      _store.write(storageKey, prefs.toJson());

  Future<void> clear() => _store.delete(storageKey);
}

/// Pure scoring, rhythm and difficulty rules. One source of truth shared by
/// the feed order, the deck refill and the game tier start.
class DealPreferenceModel {
  const DealPreferenceModel._();

  /// Per-game weight inside its card kind.
  static double gameWeight({
    required String gameId,
    required Set<String> liked,
    Set<String> disliked = const <String>{},
    required Set<String> solved,
    required Map<String, int> quickSkips,
    required Set<String> seen,
    required int cardsSeen,
    Map<String, int> solveCounts = const <String, int>{},
  }) {
    double w = 1.0;
    final bool isDisliked = disliked.contains(gameId);
    if (liked.contains(gameId) && !isDisliked) {
      w *= 3.0;
    }
    if (isDisliked) {
      w *= 0.2;
    }
    final int skips = quickSkips[gameId] ?? 0;
    if (solved.contains(gameId) && skips == 0 && !isDisliked) {
      final int count = max(1, solveCounts[gameId] ?? 1);
      final double solveBoost = 1.5 + 0.1 * min(count - 1, 3);
      w *= solveBoost;
    }
    if (skips > 0) {
      w *= max(0.1, pow(0.5, skips).toDouble());
    }
    if (!seen.contains(gameId)) {
      w *= cardsSeen < 100 ? 2.0 : 1.2;
    }
    return w;
  }

  /// Cross-game taste multiplier: onboarding answers plus behavioral signals
  /// from other games in the same taste. Smoothly bounded around 1.
  static double tasteMultiplier({
    required String gameId,
    required Set<PuzzleTaste> preferredTastes,
    required bool supportsWordCards,
    required Set<String> liked,
    Set<String> disliked = const <String>{},
    Set<String> blocked = const <String>{},
    required Set<String> solved,
    required Map<String, int> quickSkips,
    Map<String, int> solveCounts = const <String, int>{},
    String? Function(String id)? categoryOf,
  }) {
    final PuzzleTaste target = puzzleTasteForGame(
      gameId,
      categoryOf: categoryOf,
    );
    double score = 0.0;

    final Set<PuzzleTaste> eligible = availablePuzzleTastes(
      supportsWordCards: supportsWordCards,
    ).toSet();
    final Set<PuzzleTaste> chosen = preferredTastes.intersection(eligible);
    if (chosen.isNotEmpty && chosen.length < eligible.length) {
      score += chosen.contains(target) ? 2.0 : -0.8;
    }

    final Set<String> others = <String>{
      ...liked,
      ...disliked,
      ...blocked,
      ...solved,
      ...quickSkips.keys,
    };
    for (final String other in others) {
      if (other == gameId) continue;
      if (puzzleTasteForGame(other, categoryOf: categoryOf) != target) {
        continue;
      }
      if (blocked.contains(other)) score -= 0.9;
      if (disliked.contains(other)) {
        score -= 1.0;
      } else if (liked.contains(other) && !blocked.contains(other)) {
        score += 1.0;
      }
      final int skips = quickSkips[other] ?? 0;
      if (skips > 0) {
        score -= min(0.75, 0.25 * skips);
      }
      if (solved.contains(other) &&
          skips == 0 &&
          !disliked.contains(other) &&
          !blocked.contains(other)) {
        final int count = max(1, solveCounts[other] ?? 1);
        score += 0.35 + 0.1 * min(count - 1, 3);
      }
    }
    if (score == 0.0) return 1.0;
    return exp((score * 0.28).clamp(-0.80, 0.81).toDouble());
  }

  /// Cross-game family multiplier: cousins in the same family lift or cool
  /// each other. Self is excluded because its direct weight already ran.
  static double familyMultiplier({
    required String gameId,
    required String Function(String id) familyOf,
    required Set<String> liked,
    Set<String> disliked = const <String>{},
    Set<String> blocked = const <String>{},
    required Set<String> solved,
    required Map<String, int> quickSkips,
  }) {
    final String targetFamily = familyOf(gameId);
    double score = 0.0;
    final Set<String> others = <String>{
      ...liked,
      ...disliked,
      ...blocked,
      ...solved,
      ...quickSkips.keys,
    };
    for (final String other in others) {
      if (other == gameId) continue;
      if (familyOf(other) != targetFamily) continue;
      if (blocked.contains(other)) score -= 0.9;
      if (disliked.contains(other)) {
        score -= 1.0;
      } else if (liked.contains(other) && !blocked.contains(other)) {
        score += 1.0;
      }
      final int skips = quickSkips[other] ?? 0;
      if (skips > 0) {
        score -= min(0.75, 0.25 * skips);
      }
      if (solved.contains(other) &&
          skips == 0 &&
          !disliked.contains(other) &&
          !blocked.contains(other)) {
        score += 0.4;
      }
    }
    if (score == 0.0) return 1.0;
    return exp((score * 0.25).clamp(-0.55, 0.55).toDouble());
  }

  /// Combined multiplier used by the deal order.
  static double totalWeight({
    required String gameId,
    required Set<String> liked,
    Set<String> disliked = const <String>{},
    Set<String> blocked = const <String>{},
    required Set<String> solved,
    required Map<String, int> quickSkips,
    required Set<String> seen,
    required int cardsSeen,
    Map<String, int> solveCounts = const <String, int>{},
    required Set<PuzzleTaste> preferredTastes,
    required bool supportsWordCards,
    String? Function(String id)? categoryOf,
    required String Function(String id) familyOf,
  }) {
    return gameWeight(
          gameId: gameId,
          liked: liked,
          disliked: disliked,
          solved: solved,
          quickSkips: quickSkips,
          seen: seen,
          cardsSeen: cardsSeen,
          solveCounts: solveCounts,
        ) *
        tasteMultiplier(
          gameId: gameId,
          preferredTastes: preferredTastes,
          supportsWordCards: supportsWordCards,
          liked: liked,
          disliked: disliked,
          blocked: blocked,
          solved: solved,
          quickSkips: quickSkips,
          solveCounts: solveCounts,
          categoryOf: categoryOf,
        ) *
        familyMultiplier(
          gameId: gameId,
          familyOf: familyOf,
          liked: liked,
          disliked: disliked,
          blocked: blocked,
          solved: solved,
          quickSkips: quickSkips,
        );
  }

  static const List<CardKind> _baselineRhythm = <CardKind>[
    CardKind.think,
    CardKind.word,
    CardKind.think,
    CardKind.snap,
    CardKind.think,
    CardKind.word,
    CardKind.think,
    CardKind.snap,
  ];

  /// Builds the 8-beat rhythm for a player's tastes and learned signals.
  ///
  /// Every returned rhythm avoids adjacent Word or Snap beats, including the
  /// wrap from index 7 back to index 0.
  static List<CardKind> rhythmForPreferences({
    required Set<PuzzleTaste> preferredTastes,
    required bool supportsWordCards,
    required Set<String> liked,
    Set<String> disliked = const <String>{},
    Set<String> blocked = const <String>{},
    required Map<String, int> quickSkips,
    String? Function(String id)? categoryOf,
  }) {
    final Set<PuzzleTaste> eligible = availablePuzzleTastes(
      supportsWordCards: supportsWordCards,
    ).toSet();
    final Set<PuzzleTaste> chosen = preferredTastes.intersection(eligible);

    if (chosen.isNotEmpty && chosen.length < eligible.length) {
      final bool thinkPref = chosen.any(
        (PuzzleTaste taste) =>
            taste == PuzzleTaste.logic ||
            taste == PuzzleTaste.math ||
            taste == PuzzleTaste.spatial,
      );
      final bool wordPref =
          supportsWordCards && chosen.contains(PuzzleTaste.word);
      final bool snapPref = chosen.contains(PuzzleTaste.quick);

      if (wordPref && !thinkPref && !snapPref) {
        return List<CardKind>.unmodifiable(<CardKind>[
          CardKind.word,
          CardKind.think,
          CardKind.word,
          CardKind.snap,
          CardKind.word,
          CardKind.think,
          CardKind.word,
          CardKind.think,
        ]);
      }
      if (snapPref && !thinkPref && !wordPref) {
        return List<CardKind>.unmodifiable(<CardKind>[
          CardKind.snap,
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
        ]);
      }
      if (thinkPref && !wordPref && !snapPref) {
        return List<CardKind>.unmodifiable(<CardKind>[
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.think,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
          CardKind.think,
        ]);
      }
      if (thinkPref && wordPref && !snapPref) {
        return List<CardKind>.unmodifiable(<CardKind>[
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
          CardKind.word,
        ]);
      }
      if (thinkPref && snapPref && !wordPref) {
        return List<CardKind>.unmodifiable(<CardKind>[
          CardKind.think,
          CardKind.snap,
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
          CardKind.think,
        ]);
      }
      if (wordPref && snapPref && !thinkPref) {
        return List<CardKind>.unmodifiable(<CardKind>[
          CardKind.word,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
        ]);
      }
      return List<CardKind>.unmodifiable(_baselineRhythm);
    }

    double kindScore(PuzzleTaste taste) {
      double score = 0.0;
      final Set<String> others = <String>{
        ...liked,
        ...disliked,
        ...blocked,
        ...quickSkips.keys,
      };
      for (final String other in others) {
        if (puzzleTasteForGame(other, categoryOf: categoryOf) != taste) {
          continue;
        }
        if (blocked.contains(other)) score -= 0.9;
        if (disliked.contains(other)) {
          score -= 1.0;
        } else if (liked.contains(other) && !blocked.contains(other)) {
          score += 1.0;
        }
        final int skips = quickSkips[other] ?? 0;
        if (skips > 0) score -= min(0.75, 0.25 * skips);
      }
      return score;
    }

    final double wordScore = kindScore(PuzzleTaste.word);
    final double snapScore = kindScore(PuzzleTaste.quick);
    final List<CardKind> bar = List<CardKind>.of(_baselineRhythm);

    if (wordScore <= -2.0) {
      bar[5] = CardKind.think;
    } else if (supportsWordCards && wordScore >= 2.5 && snapScore < 2.0) {
      bar[7] = CardKind.word;
    }
    if (snapScore <= -2.0) {
      bar[7] = CardKind.think;
    } else if (snapScore >= 2.5 && wordScore < 2.0) {
      bar[5] = CardKind.snap;
    }
    return List<CardKind>.unmodifiable(bar);
  }

  /// Reorders the exact elements of [baseFirstTen] so the player's chosen
  /// tastes and challenge preference lead the first hand.
  static List<String> tuneFirstTen({
    required List<String> baseFirstTen,
    required Set<PuzzleTaste> preferredTastes,
    required bool supportsWordCards,
    required DifficultyPreference difficulty,
    String? Function(String id)? categoryOf,
    String Function(String id)? familyOf,
  }) {
    if (preferredTastes.isEmpty &&
        difficulty == DifficultyPreference.balanced) {
      return List<String>.of(baseFirstTen);
    }

    double scoreFor(String id, int index) {
      final PuzzleTaste taste = puzzleTasteForGame(id, categoryOf: categoryOf);
      double score = 0.0;
      if (preferredTastes.contains(taste) &&
          (taste != PuzzleTaste.word || supportsWordCards)) {
        score += 10.0;
      }
      if (preferredTastes.contains(PuzzleTaste.spatial) &&
          const <String>{'water_sort', 'lights_out', 'nonogram'}.contains(id)) {
        score += 3.0;
      }
      if (difficulty == DifficultyPreference.challenging &&
          const <String>{'lights_out', 'sudoku', 'nonogram'}.contains(id)) {
        score += 2.0;
      }
      score -= index * 0.01;
      return score;
    }

    final List<_ScoredId> scored = <_ScoredId>[
      for (int i = 0; i < baseFirstTen.length; i++)
        _ScoredId(
          id: baseFirstTen[i],
          index: i,
          score: scoreFor(baseFirstTen[i], i),
        ),
    ]..sort(_compareScoredDescending);

    final bool thinkOnlyOrEmpty =
        !preferredTastes.contains(PuzzleTaste.word) &&
        !preferredTastes.contains(PuzzleTaste.quick);

    final List<String> out;
    if (thinkOnlyOrEmpty) {
      final List<_ScoredId> thinkItems = <_ScoredId>[
        for (final _ScoredId item in scored)
          if (_cardKindFor(item.id) == CardKind.think) item,
      ];
      int thinkCursor = 0;
      out = <String>[
        for (int i = 0; i < baseFirstTen.length; i++)
          if (_cardKindFor(baseFirstTen[i]) == CardKind.think)
            thinkItems[thinkCursor++].id
          else
            baseFirstTen[i],
      ];
    } else {
      final String Function(String) family = familyOf ?? (String id) => id;
      final List<_ScoredId> remaining = List<_ScoredId>.of(scored);
      out = <String>[];
      String? lastId;
      while (remaining.isNotEmpty) {
        final String? lastFamily = lastId == null ? null : family(lastId);
        final CardKind? lastKind = lastId == null ? null : _cardKindFor(lastId);

        bool allowed(
          String id, {
          required bool kindGuard,
          required bool familyGuard,
        }) {
          final CardKind kind = _cardKindFor(id);
          if (kindGuard &&
              lastId != null &&
              (kind == CardKind.word || kind == CardKind.snap) &&
              kind == lastKind) {
            return false;
          }
          if (familyGuard && lastFamily != null && family(id) == lastFamily) {
            return false;
          }
          return true;
        }

        // Picking greedily by score can strand two word or snap cards at the
        // tail. Check that the rest of the hand can still avoid adjacent word
        // or snap cards before accepting a candidate.
        bool kindFeasibleWithout(int candidateIndex) {
          int wordCount = 0;
          int snapCount = 0;
          int thinkCount = 0;
          for (int j = 0; j < remaining.length; j++) {
            if (j == candidateIndex) continue;
            final CardKind kind = _cardKindFor(remaining[j].id);
            if (kind == CardKind.word) {
              wordCount++;
            } else if (kind == CardKind.snap) {
              snapCount++;
            } else {
              thinkCount++;
            }
          }
          final CardKind newLast = _cardKindFor(remaining[candidateIndex].id);
          final int total = wordCount + snapCount + thinkCount;
          final int maxWord = newLast == CardKind.word
              ? total - wordCount
              : total - wordCount + 1;
          final int maxSnap = newLast == CardKind.snap
              ? total - snapCount
              : total - snapCount + 1;
          return wordCount <= maxWord && snapCount <= maxSnap;
        }

        int findCandidate({
          required bool kindGuard,
          required bool familyGuard,
          required bool requireFeasible,
        }) {
          for (int i = 0; i < remaining.length; i++) {
            if (!allowed(
              remaining[i].id,
              kindGuard: kindGuard,
              familyGuard: familyGuard,
            )) {
              continue;
            }
            if (requireFeasible && !kindFeasibleWithout(i)) continue;
            return i;
          }
          return -1;
        }

        int pick = findCandidate(
          kindGuard: true,
          familyGuard: true,
          requireFeasible: true,
        );
        if (pick < 0) {
          pick = findCandidate(
            kindGuard: true,
            familyGuard: false,
            requireFeasible: true,
          );
        }
        if (pick < 0) {
          pick = findCandidate(
            kindGuard: false,
            familyGuard: true,
            requireFeasible: true,
          );
        }
        if (pick < 0) {
          pick = findCandidate(
            kindGuard: false,
            familyGuard: false,
            requireFeasible: true,
          );
        }
        if (pick < 0) {
          pick = findCandidate(
            kindGuard: true,
            familyGuard: true,
            requireFeasible: false,
          );
        }
        if (pick < 0) {
          pick = findCandidate(
            kindGuard: true,
            familyGuard: false,
            requireFeasible: false,
          );
        }
        if (pick < 0) {
          pick = findCandidate(
            kindGuard: false,
            familyGuard: true,
            requireFeasible: false,
          );
        }
        if (pick < 0) pick = 0;

        final _ScoredId chosen = remaining.removeAt(pick);
        out.add(chosen.id);
        lastId = chosen.id;
      }
    }

    assert(() {
      if (out.length != baseFirstTen.length) return false;
      final Map<String, int> counts = <String, int>{};
      for (final String id in baseFirstTen) {
        counts[id] = (counts[id] ?? 0) + 1;
      }
      for (final String id in out) {
        final int? left = counts[id];
        if (left == null || left == 0) return false;
        counts[id] = left - 1;
      }
      return true;
    }());

    return out;
  }

  /// Total fast unassisted solves across every game, used by the cross-game
  /// skill shortcut in the difficulty rules.
  static int overallFastSolvesFromStats(
    Map<String, GameStat> stats, {
    int targetMs = 120000,
  }) {
    int total = 0;
    for (final GameStat stat in stats.values) {
      final List<int> timed =
          stat.unassistedTimes ??
          (stat.assisted == 0 ? stat.times : const <int>[]);
      final int fast = timed.where((int ms) => ms > 0 && ms <= targetMs).length;
      total += min(fast, max(0, stat.solves - stat.assisted));
    }
    return total;
  }

  /// Resolves which feed ladder tier a game opens at.
  ///
  /// Daily Five (`fixedFeedSize == true`) and one-tier ladders always start at
  /// index 0. Outside those, the player's difficulty preference, solve speed,
  /// assisted flag, cross-game solve count and quick-skip guardrails decide.
  static int resolveFeedTierIndex({
    required int tierCount,
    required bool fixedFeedSize,
    required DifficultyPreference preference,
    required GameStat gameStat,
    int overallFastSolves = 0,
    int gameQuickSkips = 0,
    bool isLiked = false,
    int targetMs = 120000,
    int briskMs = 75000,
  }) {
    if (tierCount <= 1 || fixedFeedSize) return 0;

    final int unassisted = max(0, gameStat.solves - gameStat.assisted);
    final List<int> timed =
        gameStat.unassistedTimes ??
        (gameStat.assisted == 0 ? gameStat.times : const <int>[]);
    final int fastTimed = timed
        .where((int ms) => ms > 0 && ms <= targetMs)
        .length;
    final int effectiveFast = min(fastTimed, unassisted);
    final int briskTimed = min(
      timed.where((int ms) => ms > 0 && ms <= briskMs).length,
      unassisted,
    );

    int tier;
    if (preference == DifficultyPreference.gentle) {
      tier = (effectiveFast >= 4 && gameQuickSkips < 2) ? 1 : 0;
      tier = min(tier, min(1, tierCount - 1));
    } else if (preference == DifficultyPreference.balanced) {
      tier = 0;
      if (effectiveFast >= 2 || (overallFastSolves >= 10 && briskTimed >= 1)) {
        tier = 1;
      }
      if (effectiveFast >= 5 ||
          (isLiked && effectiveFast >= 4) ||
          (briskTimed >= 3 && effectiveFast >= 3)) {
        tier = 2;
      }
      if (effectiveFast > 5 && tierCount > 3) {
        tier += (effectiveFast - 5) ~/ 3;
      }
      if (gameQuickSkips >= 2 && effectiveFast < 4 && tier > 0) {
        tier -= 1;
      }
    } else {
      tier = min(1, tierCount - 1);
      if (effectiveFast >= 2 ||
          briskTimed >= 1 ||
          (isLiked && effectiveFast >= 1) ||
          (overallFastSolves >= 6 && effectiveFast >= 1)) {
        tier = 2;
      }
      if (effectiveFast > 2 && tierCount > 3) {
        tier += (effectiveFast - 2) ~/ 2;
      }
      if (gameQuickSkips >= 3 && effectiveFast == 0) {
        tier = 0;
      } else if (gameQuickSkips >= 3 && effectiveFast < 2 && tier > 0) {
        tier -= 1;
      }
    }
    return tier.clamp(0, tierCount - 1).toInt();
  }

  static CardKind _cardKindFor(String gameId) =>
      gameProfiles[gameId]?.kind ?? CardKind.think;

  static int _compareScoredDescending(_ScoredId a, _ScoredId b) {
    final int byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    return a.index.compareTo(b.index);
  }
}

class _ScoredId {
  const _ScoredId({required this.id, required this.index, required this.score});

  final String id;
  final int index;
  final double score;
}
