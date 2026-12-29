import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/models/user_data.dart';
import '../data/models/game_streak.dart';
import '../data/picks/pick_ledger.dart';
import '../data/repositories/game_stats_repository.dart';
import '../data/repositories/user_repository.dart';
import '../core/posthog.dart';
import '../core/review_prompt_service.dart';
import '../utils/game_clock.dart';
import '../utils/game_assist_state.dart';
import '../utils/game_day.dart';
import 'game_stats_provider.dart';
import 'game_tier_provider.dart';
import 'pick_providers.dart';

part 'user_providers.g.dart';

/// Clock used by completions and streaks, overridable in tests.
final Provider<DateTime Function()> gameNowProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

@Riverpod(keepAlive: true)
UserRepository userRepository(Ref ref) {
  return UserRepository();
}

@Riverpod(keepAlive: true)
class UserDataNotifier extends _$UserDataNotifier {
  Future<void> _writes = Future<void>.value();

  @override
  UserData build() {
    return ref.read(userRepositoryProvider).getUserData();
  }

  Future<T> _serialize<T>(Future<T> Function() work) {
    final Future<T> turn = _writes.then((_) => work());
    _writes = turn.then<void>((_) {}, onError: (Object _) {});
    return turn;
  }

  /// Re-reads after a full reset.
  void reload() {
    state = ref.read(userRepositoryProvider).getUserData();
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
    final UserData before = state;
    final newXp = max(0, state.xp + amount);
    final newLevel = calculateLevel(newXp);
    final newState = state.copyWith(xp: newXp, level: newLevel);
    state = newState;
    await _serialize(() async {
      final bool saved =
          await ref.read(userRepositoryProvider).trySaveUserData(state);
      if (!saved && state == newState) state = before;
    });
  }

  Future<void> incrementTotalSolved() {
    final UserData before = state;
    final UserData newState = state.copyWith(
      totalSolved: (state.totalSolved ?? 0) + 1,
    );
    state = newState;
    return _serialize(() async {
      final bool saved =
          await ref.read(userRepositoryProvider).trySaveUserData(state);
      if (!saved && state == newState) state = before;
    });
  }

  UserData _withSuperStreak(
    UserData data,
    Map<String, GameStreak> streaks,
    DateTime now,
  ) {
    final DateTime today = dateOnly(now);
    final DateTime? last = data.lastSuperStreakDate;
    if (last != null) {
      final DateTime lastDay = dateOnly(last);
      if (calendarDaysBetween(lastDay, today) <= 0) return data;
    }
    final bool solvedToday = streaks.values.any(
      (GameStreak streak) =>
          streak.solvedToday && sameLocalDay(streak.lastSolvedDate, today),
    );
    if (!solvedToday) return data;
    final int newStreak;
    if (last == null) {
      newStreak = 1;
    } else {
      final int days = calendarDaysBetween(dateOnly(last), today);
      newStreak = days == 1 ? (data.superStreak ?? 0) + 1 : 1;
    }
    return data.copyWith(superStreak: newStreak, lastSuperStreakDate: now);
  }

  Future<void> updateSuperStreak(Map<String, GameStreak> streaks) {
    return _serialize(() async {
      final DateTime now = ref.read(gameNowProvider)();
      final UserData next = _withSuperStreak(state, streaks, now);
      if (next == state) return;
      final bool saved =
          await ref.read(userRepositoryProvider).trySaveUserData(next);
      if (!saved) return;
      state = state.copyWith(
        superStreak: next.superStreak,
        lastSuperStreakDate: next.lastSuperStreakDate,
      );
    });
  }

  Future<void> refreshSuperStreak() {
    return _serialize(() async {
      final DateTime now = ref.read(gameNowProvider)();
      final DateTime? last = state.lastSuperStreakDate;
      if (last == null) return;
      final int daysSince = calendarDaysBetween(dateOnly(last), dateOnly(now));
      if (daysSince > 1 && (state.superStreak ?? 0) > 0) {
        final UserData next = state.copyWith(superStreak: 0);
        final bool saved =
            await ref.read(userRepositoryProvider).trySaveUserData(next);
        if (saved) state = state.copyWith(superStreak: 0);
      }
    });
  }

  /// Saves one finish: XP, total solved, super streak and the game's streak
  /// row together, only once. Returns whether the rows are on disk.
  Future<bool> commitCompletion({
    required DateTime now,
    required int xpAmount,
    required bool assisted,
    required GameStreak streak,
    required Map<String, GameStreak> streaks,
  }) {
    return _serialize(() async {
      final UserData current = state;
      final int newTotal = (current.totalSolved ?? 0) + 1;
      final int newXp = assisted ? current.xp : current.xp + xpAmount;
      final int newLevel = calculateLevel(newXp);
      UserData next = current.copyWith(
        xp: newXp,
        level: newLevel,
        totalSolved: newTotal,
      );
      next = _withSuperStreak(next, streaks, now);
      final bool saved = await ref
          .read(userRepositoryProvider)
          .trySaveGameCompletion(next, streak);
      if (!saved) return false;
      final UserData latest = state;
      state = latest.copyWith(
        xp: next.xp,
        level: next.level,
        totalSolved: next.totalSolved,
        superStreak: next.superStreak,
        lastSuperStreakDate: next.lastSuperStreakDate,
      );
      return true;
    });
  }

  Future<void> toggleFavorite(String gameId) async {
    final UserData before = state;
    final favorites = List<String>.from(state.favoriteGameIds ?? []);
    if (favorites.contains(gameId)) {
      favorites.remove(gameId);
    } else {
      favorites.add(gameId);
    }
    final newState = state.copyWith(favoriteGameIds: favorites);
    state = newState;
    await _serialize(() async {
      final bool saved =
          await ref.read(userRepositoryProvider).trySaveUserData(state);
      if (!saved && state == newState) state = before;
    });
  }

  void setGameHidden(String gameId, {required bool value}) {
    final UserData before = state;
    final hidden = List<String>.from(state.hiddenGameIds ?? []);
    if (hidden.contains(gameId) == value) return;
    if (!value) {
      hidden.remove(gameId);
    } else {
      hidden.add(gameId);
    }
    final newState = state.copyWith(hiddenGameIds: hidden);
    state = newState;
    unawaited(
      _serialize(() async {
        final bool saved =
            await ref.read(userRepositoryProvider).trySaveUserData(state);
        if (!saved && state == newState) state = before;
      }),
    );
  }

  Future<void> setTrialMode(bool enabled) async {
    final UserData before = state;
    final newState = state.copyWith(isTrialModeEnabled: enabled);
    state = newState;
    await _serialize(() async {
      final bool saved =
          await ref.read(userRepositoryProvider).trySaveUserData(state);
      if (!saved && state == newState) state = before;
    });
  }

  Future<void> setKeepScreenAwake(bool enabled) async {
    final UserData before = state;
    final newState = state.copyWith(isKeepScreenAwakeEnabled: enabled);
    state = newState;
    await _serialize(() async {
      final bool saved =
          await ref.read(userRepositoryProvider).trySaveUserData(state);
      if (!saved && state == newState) state = before;
    });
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

/// Bumped when a finish could not be saved, so the shell can tell the player.
class CompletionSaveFailure extends Notifier<int> {
  @override
  int build() => 0;

  void report() => state++;
}

final NotifierProvider<CompletionSaveFailure, int> completionSaveFailureProvider =
    NotifierProvider<CompletionSaveFailure, int>(CompletionSaveFailure.new);

/// A finish whose rows are not yet durable, kept so the player can retry it
/// without replaying the board.
@immutable
class PendingCompletion {
  const PendingCompletion({
    required this.gameId,
    required this.xpAmount,
    required this.assisted,
    required this.elapsed,
    required this.now,
  });

  final String gameId;
  final int xpAmount;
  final bool assisted;
  final Duration? elapsed;
  final DateTime now;
}

class CompletionPendingNotifier extends Notifier<PendingCompletion?> {
  @override
  PendingCompletion? build() => null;

  void set(PendingCompletion? value) => state = value;
}

final NotifierProvider<CompletionPendingNotifier, PendingCompletion?>
completionPendingProvider =
    NotifierProvider<CompletionPendingNotifier, PendingCompletion?>(
      CompletionPendingNotifier.new,
    );

@Riverpod(keepAlive: true)
class GameStreakNotifier extends _$GameStreakNotifier {
  Future<void> _queue = Future<void>.value();
  final Map<String, Future<bool>> _inFlight = {};
  final Map<String, DateTime> _recentFinishedAt = {};
  final Map<String, DateTime> _recentFinishedTime = {};

  @override
  Map<String, GameStreak> build() {
    final streaks = ref.read(userRepositoryProvider).getAllGameStreaks();
    return {for (var s in streaks) s.gameId: s};
  }

  Future<T> _serialize<T>(Future<T> Function() work) {
    final Future<T> turn = _queue.then((_) => work());
    _queue = turn.then<void>((_) {}, onError: (Object _) {});
    return turn;
  }

  Future<void> applyDailyReset() {
    return _serialize(() async {
      final DateTime now = ref.read(gameNowProvider)();
      final DateTime today = dateOnly(now);
      final List<GameStreak> toSave = [];
      final Map<String, GameStreak> updated = Map.from(state);

      for (final entry in updated.entries) {
        final String gameId = entry.key;
        final GameStreak streak = entry.value;
        final DateTime lastNormalized = dateOnly(streak.lastSolvedDate);
        final int daysSince = calendarDaysBetween(lastNormalized, today);

        // Today or a clock set backwards or ahead: the stored row stays as it
        // is. A streak is only shortened when the stored date proves a whole
        // calendar day was missed.
        if (daysSince <= 0) continue;

        GameStreak finalStreak = streak.copyWith(solvedToday: false);
        if (daysSince > 1 && finalStreak.currentStreak > 0) {
          finalStreak = finalStreak.copyWith(currentStreak: 0);
        }
        if (finalStreak != streak) {
          updated[gameId] = finalStreak;
          toSave.add(finalStreak);
        }
      }

      if (toSave.isNotEmpty) {
        final bool saved = await ref
            .read(userRepositoryProvider)
            .trySaveAllGameStreaks(toSave);
        if (saved) state = updated;
      }
    });
  }

  /// Re-reads after a full reset.
  void reload() {
    final streaks = ref.read(userRepositoryProvider).getAllGameStreaks();
    state = {for (final s in streaks) s.gameId: s};
  }

  GameStreak getStreak(String gameId) {
    return state[gameId] ?? GameStreak.initial(gameId);
  }

  Future<bool> completeGame(
    String gameId, {
    int xpAmount = 20,
    DateTime? at,
  }) {
    final Future<bool>? existing = _inFlight[gameId];
    if (existing != null) return existing;

    final DateTime now = at ?? ref.read(gameNowProvider)();
    final DateTime? lastReal = _recentFinishedAt[gameId];
    if (lastReal != null &&
        DateTime.now().difference(lastReal) <
            const Duration(milliseconds: 750)) {
      final DateTime? lastAt = _recentFinishedTime[gameId];
      if (at == null ||
          lastAt == null ||
          at.millisecondsSinceEpoch == lastAt.millisecondsSinceEpoch) {
        return Future<bool>.value(true);
      }
    }

    // Timing and the solve-for-me flag are read at the finish, before the
    // queue: a second solve on the same day still counts as one finish, and a
    // clock set back cannot move the stored day backwards.
    final bool assisted = GameAssist.consumeAssisted(gameId);
    final Duration? elapsed = GameClock.stop(gameId);
    // A fresh board starts now, so the next solve is timed on its own.
    GameClock.start(gameId);

    late final Future<bool> future;
    future = _serialize(
      () => _completeInner(
        gameId: gameId,
        xpAmount: xpAmount,
        assisted: assisted,
        elapsed: elapsed,
        now: now,
      ),
    ).then((bool ok) {
      if (ok) {
        _recentFinishedAt[gameId] = DateTime.now();
        _recentFinishedTime[gameId] = now;
      }
      return ok;
    }).whenComplete(() {
      if (identical(_inFlight[gameId], future)) _inFlight.remove(gameId);
    });
    _inFlight[gameId] = future;
    return future;
  }

  Future<bool> _completeInner({
    required String gameId,
    required int xpAmount,
    required bool assisted,
    required Duration? elapsed,
    required DateTime now,
  }) async {
    final int solvedBefore = ref.read(userDataProvider).totalSolved ?? 0;
    final String dayKey = pickDayKey(now);
    final DateTime today = dateOnly(now);
    final GameStreak currentStreak = getStreak(gameId);
    final DateTime lastDate = currentStreak.lastSolvedDate;
    final DateTime lastDay = dateOnly(lastDate);
    final bool neverSolved = lastDate.millisecondsSinceEpoch <= 0;
    final int daysSince = neverSolved
        ? 0
        : calendarDaysBetween(lastDay, today);

    bool extended = false;
    int newStreakCount = currentStreak.currentStreak;
    late GameStreak candidate;

    if (assisted) {
      candidate = currentStreak;
    } else if (neverSolved) {
      newStreakCount = 1;
      extended = true;
      candidate = currentStreak.copyWith(
        currentStreak: newStreakCount,
        lastSolvedDate: now,
        solvedToday: true,
      );
    } else if (daysSince <= 0) {
      // Same day: the streak was already extended today. Clock set backwards:
      // keep the stored date and count, never shorten or invent a day.
      candidate = currentStreak;
      extended = false;
    } else if (daysSince == 1) {
      newStreakCount = currentStreak.currentStreak <= 0
          ? 1
          : currentStreak.currentStreak + 1;
      extended = true;
      candidate = currentStreak.copyWith(
        currentStreak: newStreakCount,
        lastSolvedDate: now,
        solvedToday: true,
      );
    } else {
      newStreakCount = 1;
      extended = true;
      candidate = currentStreak.copyWith(
        currentStreak: newStreakCount,
        lastSolvedDate: now,
        solvedToday: true,
      );
    }

    final Map<String, GameStreak> allStreaks = <String, GameStreak>{
      ...state,
      gameId: candidate,
    };
    final GameStat oldStat =
        ref.read(gameStatsProvider)[gameId] ?? const GameStat();
    if (elapsed != null) {
      final bool statsSaved = await ref
          .read(gameStatsProvider.notifier)
          .recordChecked(gameId, elapsed, assisted: assisted);
      if (!statsSaved) {
        debugPrint('Completion stats for $gameId were not saved; retry later.');
        if (assisted) GameAssist.markAssisted(gameId);
        ref
            .read(completionPendingProvider.notifier)
            .set(
              PendingCompletion(
                gameId: gameId,
                xpAmount: xpAmount,
                assisted: assisted,
                elapsed: elapsed,
                now: now,
              ),
            );
        ref.read(completionSaveFailureProvider.notifier).report();
        return false;
      }
    }
    final bool saved = await ref
        .read(userDataProvider.notifier)
        .commitCompletion(
          now: now,
          xpAmount: xpAmount,
          assisted: assisted,
          streak: candidate,
          streaks: allStreaks,
        );
    if (!saved) {
      debugPrint('Completion for $gameId was not saved; try again later.');
      if (elapsed != null) {
        await ref.read(gameStatsProvider.notifier).restore(gameId, oldStat);
      }
      // A retry of the same assisted finish stays assisted instead of earning
      // XP or a streak it was never meant to have.
      if (assisted) GameAssist.markAssisted(gameId);
      ref
          .read(completionPendingProvider.notifier)
          .set(
            PendingCompletion(
              gameId: gameId,
              xpAmount: xpAmount,
              assisted: assisted,
              elapsed: elapsed,
              now: now,
            ),
          );
      ref.read(completionSaveFailureProvider.notifier).report();
      return false;
    }

    final PendingCompletion? pending = ref.read(completionPendingProvider);
    if (pending != null && pending.gameId == gameId) {
      ref.read(completionPendingProvider.notifier).set(null);
    }
    state = <String, GameStreak>{...state, gameId: candidate};
    ref
        .read(lastStreakHitProvider.notifier)
        .record(
          StreakHit(
            gameId: gameId,
            dayKey: dayKey,
            streak: candidate.currentStreak,
            extended: extended,
          ),
        );

    // One finish counts once in statistics, usage analytics and today's solve
    // count, and only after the finish itself is durable.
    final int solvedAfter = ref.read(userDataProvider).totalSolved ?? 0;
    postHog.boardFinished(
      gameId: gameId,
      difficulty: ref.read(gameTierStoreProvider).startFor(gameId),
      elapsed: elapsed,
      assisted: assisted,
      firstValue: solvedBefore == 0 && solvedAfter > 0 && !assisted,
    );
    if (!assisted) {
      await ref.read(dailySolveProvider.notifier).record();
    }

    // Ask for a review only after XP, the streak and the super streak are all
    // persisted, so a prompt can never sit in front of a save. A headline
    // streak is the proudest moment here and is worth an ask on its own; an
    // ordinary solve has to stack up with others first.
    const streakMilestones = {7, 30, 100};
    final bool hitMilestone = streakMilestones.contains(newStreakCount);
    if (extended) {
      unawaited(
        ReviewPromptService.record(
          hitMilestone ? ReviewMoment.peak : ReviewMoment.routine,
          // Streaks are per game, so day 7 of each game counts once.
          dedupeKey: hitMilestone ? 'streak-$gameId-$newStreakCount' : null,
        ),
      );
    }

    return true;
  }

  /// Retries the last failed finish with its original timing and assisted flag.
  Future<bool> retryPendingCompletion() {
    final PendingCompletion? pending = ref.read(completionPendingProvider);
    if (pending == null) return Future<bool>.value(false);
    final Future<bool>? existing = _inFlight[pending.gameId];
    if (existing != null) return existing;
    late final Future<bool> future;
    future = _serialize(
      () => _completeInner(
        gameId: pending.gameId,
        xpAmount: pending.xpAmount,
        assisted: pending.assisted,
        elapsed: pending.elapsed,
        now: pending.now,
      ),
    ).whenComplete(() {
      if (identical(_inFlight[pending.gameId], future)) {
        _inFlight.remove(pending.gameId);
      }
    });
    _inFlight[pending.gameId] = future;
    return future;
  }

  Future<void> refreshStatus() async {
    await ref.read(userDataProvider.notifier).refreshSuperStreak();
    await applyDailyReset();
  }
}
