import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/models/user_data.dart';
import '../data/models/game_streak.dart';
import '../data/picks/pick_ledger.dart';
import '../data/repositories/user_repository.dart';
import '../core/posthog.dart';
import '../core/review_prompt_service.dart';
import '../utils/game_clock.dart';
import '../utils/game_assist_state.dart';
import 'game_stats_provider.dart';
import 'game_tier_provider.dart';
import 'pick_providers.dart';

part 'user_providers.g.dart';

@Riverpod(keepAlive: true)
UserRepository userRepository(Ref ref) {
  return UserRepository();
}

@Riverpod(keepAlive: true)
class UserDataNotifier extends _$UserDataNotifier {
  @override
  UserData build() {
    return ref.read(userRepositoryProvider).getUserData();
  }

  int calculateLevel(int xp) {
    if (xp <= 0) return 1;
    var level = (pow(xp / 100, 1 / 2.04).floor() + 1).clamp(1, 100);
    // The float power lands just below the threshold at exact level
    // boundaries, so settle against xpForLevel itself: reaching a
    // level's threshold must grant that level.
    while (level < 100 && xp >= xpForLevel(level + 1)) {
      level++;
    }
    while (level > 1 && xp < xpForLevel(level)) {
      level--;
    }
    return level;
  }

  static final Map<int, int> _xpForLevelCache = {};

  int xpForLevel(int level) {
    if (level <= 1) return 0;
    // No cap below the formula: level 93 already needs more than the old
    // 1000000 cap, which made xpForLevel fall as level rose to 100.
    if (_xpForLevelCache.containsKey(level)) return _xpForLevelCache[level]!;
    final xp = (100 * pow(level - 1, 2.04)).floor();
    _xpForLevelCache[level] = xp;
    return xp;
  }

  Future<void> addXp(int amount) async {
    final newXp = max(0, state.xp + amount);
    final newLevel = calculateLevel(newXp);
    final newState = state.copyWith(xp: newXp, level: newLevel);
    state = newState;
    await ref.read(userRepositoryProvider).saveUserData(newState);
  }

  Future<void> incrementTotalSolved() async {
    final newState = state.copyWith(totalSolved: (state.totalSolved ?? 0) + 1);
    state = newState;
    unawaited(ref.read(userRepositoryProvider).saveUserData(newState));
  }

  Future<void> updateSuperStreak(Map<String, GameStreak> streaks) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final lastSuperStreak = state.lastSuperStreakDate;
    final lastNormalized = lastSuperStreak != null
        ? DateTime(
            lastSuperStreak.year,
            lastSuperStreak.month,
            lastSuperStreak.day,
          )
        : DateTime.fromMillisecondsSinceEpoch(0);

    if (lastNormalized == today) return;

    final solvedTodayCount = streaks.values.where((s) => s.solvedToday).length;
    if (solvedTodayCount >= 1) {
      int newStreak = 1;
      if (today.difference(lastNormalized).inDays == 1) {
        newStreak = (state.superStreak ?? 0) + 1;
      }

      final newState = state.copyWith(
        superStreak: newStreak,
        lastSuperStreakDate: now,
      );
      state = newState;
      unawaited(ref.read(userRepositoryProvider).saveUserData(newState));
    }
  }

  void refreshSuperStreak() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final lastSuperStreak = state.lastSuperStreakDate;
    if (lastSuperStreak == null) return;

    final lastNormalized = DateTime(
      lastSuperStreak.year,
      lastSuperStreak.month,
      lastSuperStreak.day,
    );
    final daysSince = today.difference(lastNormalized).inDays;

    if (daysSince > 1 && (state.superStreak ?? 0) > 0) {
      final newState = state.copyWith(superStreak: 0);
      state = newState;
      ref.read(userRepositoryProvider).saveUserData(newState);
    }
  }

  Future<void> toggleFavorite(String gameId) async {
    final favorites = List<String>.from(state.favoriteGameIds ?? []);
    if (favorites.contains(gameId)) {
      favorites.remove(gameId);
    } else {
      favorites.add(gameId);
    }
    final newState = state.copyWith(favoriteGameIds: favorites);
    state = newState;
    unawaited(ref.read(userRepositoryProvider).saveUserData(newState));
  }

  void setGameHidden(String gameId, {required bool value}) {
    final hidden = List<String>.from(state.hiddenGameIds ?? []);
    if (hidden.contains(gameId) == value) return;
    if (!value) {
      hidden.remove(gameId);
    } else {
      hidden.add(gameId);
    }
    final newState = state.copyWith(hiddenGameIds: hidden);
    state = newState;
    unawaited(ref.read(userRepositoryProvider).saveUserData(newState));
  }

  Future<void> setTrialMode(bool enabled) async {
    final newState = state.copyWith(isTrialModeEnabled: enabled);
    state = newState;
    await ref.read(userRepositoryProvider).saveUserData(newState);
  }

  Future<void> setKeepScreenAwake(bool enabled) async {
    final newState = state.copyWith(isKeepScreenAwakeEnabled: enabled);
    state = newState;
    await ref.read(userRepositoryProvider).saveUserData(newState);
  }
}

/// What the last completion did to a game's streak.
///
/// [extended] is true only when that solve moved the streak forward. A replay
/// on the same day records the same game with false, so the completion sheet
/// cannot treat every replay as a new streak hit.
class StreakHit {
  const StreakHit({
    required this.gameId,
    required this.dayKey,
    required this.streak,
    required this.extended,
  });

  final String gameId;
  final String dayKey;
  final int streak;
  final bool extended;
}

class LastStreakHitNotifier extends Notifier<StreakHit?> {
  @override
  StreakHit? build() => null;

  void record(StreakHit hit) {
    state = hit;
  }
}

final NotifierProvider<LastStreakHitNotifier, StreakHit?>
lastStreakHitProvider = NotifierProvider<LastStreakHitNotifier, StreakHit?>(
  LastStreakHitNotifier.new,
);

@Riverpod(keepAlive: true)
class GameStreakNotifier extends _$GameStreakNotifier {
  @override
  Map<String, GameStreak> build() {
    final streaks = ref.read(userRepositoryProvider).getAllGameStreaks();
    return {for (var s in streaks) s.gameId: s};
  }

  void applyDailyReset() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final List<GameStreak> toSave = [];
    final Map<String, GameStreak> updated = Map.from(state);

    for (final entry in updated.entries) {
      final gameId = entry.key;
      final streak = entry.value;

      if (!streak.solvedToday) continue;

      final lastNormalized = DateTime(
        streak.lastSolvedDate.year,
        streak.lastSolvedDate.month,
        streak.lastSolvedDate.day,
      );

      if (lastNormalized == today) continue;

      final changed = streak.copyWith(solvedToday: false);
      final daysSince = today.difference(lastNormalized).inDays;
      final finalStreak = daysSince > 1 && changed.currentStreak > 0
          ? changed.copyWith(currentStreak: 0)
          : changed;

      updated[gameId] = finalStreak;
      toSave.add(finalStreak);
    }

    if (toSave.isNotEmpty) {
      ref.read(userRepositoryProvider).saveAllGameStreaks(toSave);
      state = updated;
    }
  }

  GameStreak getStreak(String gameId) {
    return state[gameId] ?? GameStreak.initial(gameId);
  }

  Future<bool> completeGame(String gameId, {int xpAmount = 20}) async {
    // Timing and the solve-for-me flag are read before the streak's own early
    // return: a second solve on the same day still counts as a solve, even
    // though it cannot extend a streak that is already safe.
    final assisted = GameAssist.consumeAssisted(gameId);
    final elapsed = GameClock.stop(gameId);
    // Counted before the streak's early return: an assisted solve is still a
    // finished board, it just is not the player's first real one.
    final int solvedBefore = ref.read(userDataProvider).totalSolved ?? 0;
    postHog.boardFinished(
      gameId: gameId,
      difficulty: ref.read(gameTierStoreProvider).startFor(gameId),
      elapsed: elapsed,
      assisted: assisted,
      firstValue: solvedBefore == 0 && !assisted,
    );
    if (elapsed != null) {
      unawaited(
        ref
            .read(gameStatsProvider.notifier)
            .record(gameId, elapsed, assisted: assisted),
      );
    }
    // A fresh board starts now, so the next solve is timed on its own.
    GameClock.start(gameId);

    if (assisted) {
      ref
          .read(lastStreakHitProvider.notifier)
          .record(
            StreakHit(
              gameId: gameId,
              dayKey: pickDayKey(DateTime.now()),
              streak: getStreak(gameId).currentStreak,
              extended: false,
            ),
          );
      return true;
    }

    // Every real solve counts toward today's total, including a second solve
    // of the same game, which is still a finished board.
    unawaited(ref.read(dailySolveProvider.notifier).record());

    final now = DateTime.now();
    final String dayKey = pickDayKey(now);
    final today = DateTime(now.year, now.month, now.day);

    final currentStreak = getStreak(gameId);
    final lastNormalized = DateTime(
      currentStreak.lastSolvedDate.year,
      currentStreak.lastSolvedDate.month,
      currentStreak.lastSolvedDate.day,
    );

    if (currentStreak.solvedToday && lastNormalized == today) {
      ref
          .read(lastStreakHitProvider.notifier)
          .record(
            StreakHit(
              gameId: gameId,
              dayKey: dayKey,
              streak: currentStreak.currentStreak,
              extended: false,
            ),
          );
      return true;
    }

    int newStreakCount = currentStreak.currentStreak;
    if (currentStreak.lastSolvedDate.millisecondsSinceEpoch == 0) {
      newStreakCount = 1;
    } else if (today.difference(lastNormalized).inDays == 1) {
      newStreakCount++;
    } else if (today.difference(lastNormalized).inDays > 1) {
      newStreakCount = 1;
    }

    final newStreak = currentStreak.copyWith(
      currentStreak: newStreakCount,
      lastSolvedDate: now,
      solvedToday: true,
    );

    // Batch user data updates
    final newXp = ref.read(userDataProvider).xp + xpAmount;
    final newLevel = ref.read(userDataProvider.notifier).calculateLevel(newXp);
    final newUserData = ref
        .read(userDataProvider)
        .copyWith(
          xp: newXp,
          level: newLevel,
          totalSolved: (ref.read(userDataProvider).totalSolved ?? 0) + 1,
        );

    state = {...state, gameId: newStreak};
    ref
        .read(lastStreakHitProvider.notifier)
        .record(
          StreakHit(
            gameId: gameId,
            dayKey: dayKey,
            streak: newStreakCount,
            extended: true,
          ),
        );

    // Single batched save
    await ref
        .read(userRepositoryProvider)
        .saveGameCompletion(newUserData, newStreak);
    ref.read(userDataProvider.notifier).state = newUserData;

    await ref.read(userDataProvider.notifier).updateSuperStreak(state);

    // Ask for a review only after XP, the streak and the super streak are all
    // persisted, so a prompt can never sit in front of a save. A headline
    // streak is the proudest moment here and is worth an ask on its own; an
    // ordinary solve has to stack up with others first. The early return above
    // means a second solve on the same day never reaches this.
    const streakMilestones = {7, 30, 100};
    final hitMilestone = streakMilestones.contains(newStreakCount);
    unawaited(
      ReviewPromptService.record(
        hitMilestone ? ReviewMoment.peak : ReviewMoment.routine,
        // Streaks are per game, so day 7 of each game counts once.
        dedupeKey: hitMilestone ? 'streak-$gameId-$newStreakCount' : null,
      ),
    );

    return true;
  }

  void refreshStatus() {
    ref.read(userDataProvider.notifier).refreshSuperStreak();
    applyDailyReset();
  }
}
