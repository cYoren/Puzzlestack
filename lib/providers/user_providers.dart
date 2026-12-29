import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/models/user_data.dart';
import '../data/models/game_streak.dart';
import '../data/models/unfinished_completion.dart';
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

  /// Runs [work] with no save of this row in flight, then reads the row again.
  Future<T> resetWith<T>(Future<T> Function() work) => _serialize(() async {
    final T result = await work();
    state = ref.read(userRepositoryProvider).getUserData();
    return result;
  });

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

  /// The super streak counts days with at least one real solve, once per day.
  /// A clock set back never adds a day and never ends the streak.
  UserData _withSuperStreak(
    UserData data,
    Map<String, GameStreak> streaks,
    DateTime at,
  ) {
    final DateTime? last = data.lastSuperStreakDate;
    final int days = last == null ? 0 : calendarDaysBetween(last, at);
    if (last != null && days <= 0) return data;
    if (!streaks.values.any(
      (GameStreak streak) =>
          streak.solvedToday && sameLocalDay(streak.lastSolvedDate, at),
    )) {
      return data;
    }
    return data.copyWith(
      superStreak: days == 1 ? (data.superStreak ?? 0) + 1 : 1,
      lastSuperStreakDate: middayOf(at),
    );
  }

  /// Ends a super streak once the stored day proves that a day was missed.
  Future<void> refreshSuperStreak() async {
    final DateTime? last = state.lastSuperStreakDate;
    if (last == null || (state.superStreak ?? 0) == 0) return;
    if (calendarDaysBetween(last, ref.read(gameNowProvider)()) <= 1) return;
    await _save(state.copyWith(superStreak: 0));
  }

  /// Adds one finish to the player's row and saves it with the game's streak.
  /// Answers whether both rows are on disk; nothing changes when they are not.
  Future<bool> commitCompletion(
    UnfinishedCompletion finish, {
    required GameStreak? streak,
    required Map<String, GameStreak> streaks,
  }) {
    return _serialize(() async {
      final int xp = finish.assisted ? state.xp : state.xp + finish.xpAmount;
      final UserData next = _withSuperStreak(
        state.copyWith(
          xp: xp,
          level: calculateLevel(xp),
          totalSolved: (state.totalSolved ?? 0) + 1,
        ),
        streaks,
        finish.at,
      );
      final UserRepository users = ref.read(userRepositoryProvider);
      final bool saved = await _isSaved(
        () => streak == null
            ? users.saveUserData(next)
            : users.saveGameCompletion(next, streak),
      );
      if (!saved) return false;
      // A setting changed during the save keeps its new value here, and its own
      // save, which is next in line, writes the whole row.
      state = state.copyWith(
        xp: next.xp,
        level: next.level,
        totalSolved: next.totalSolved,
        superStreak: next.superStreak,
        lastSuperStreakDate: next.lastSuperStreakDate,
      );
      return true;
    });
  }

  /// Shows [next] at once and saves the row in turn. A save that fails takes
  /// the change back, unless a later one is already on top of it.
  Future<void> _save(UserData next) {
    final UserData before = state;
    state = next;
    return _serialize(() async {
      final bool saved = await _isSaved(
        () => ref.read(userRepositoryProvider).saveUserData(state),
      );
      if (!saved && state == next) state = before;
    });
  }

  Future<void> toggleFavorite(String gameId) {
    final favorites = List<String>.from(state.favoriteGameIds ?? []);
    if (favorites.contains(gameId)) {
      favorites.remove(gameId);
    } else {
      favorites.add(gameId);
    }
    return _save(state.copyWith(favoriteGameIds: favorites));
  }

  void setGameHidden(String gameId, {required bool value}) {
    final hidden = List<String>.from(state.hiddenGameIds ?? []);
    if (hidden.contains(gameId) == value) return;
    if (!value) {
      hidden.remove(gameId);
    } else {
      hidden.add(gameId);
    }
    unawaited(_save(state.copyWith(hiddenGameIds: hidden)));
  }

  Future<void> setTrialMode(bool enabled) =>
      _save(state.copyWith(isTrialModeEnabled: enabled));

  Future<void> setKeepScreenAwake(bool enabled) =>
      _save(state.copyWith(isKeepScreenAwakeEnabled: enabled));
}

/// Runs one save and answers whether it worked.
Future<bool> _isSaved(Future<void> Function() save) async {
  try {
    await save();
    return true;
  } catch (error) {
    debugPrint('Not saved: $error');
    return false;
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

/// Finishes whose progress could not be saved yet, oldest first.
///
/// Empty while everything works. The shell and the completion sheet read it to
/// tell the player and to offer another try.
class UnsavedFinishes extends Notifier<List<UnfinishedCompletion>> {
  @override
  List<UnfinishedCompletion> build() => const <UnfinishedCompletion>[];

  void show(List<UnfinishedCompletion> finishes) {
    if (state.isNotEmpty || finishes.isNotEmpty) state = finishes;
  }
}

final NotifierProvider<UnsavedFinishes, List<UnfinishedCompletion>>
unsavedFinishesProvider =
    NotifierProvider<UnsavedFinishes, List<UnfinishedCompletion>>(
      UnsavedFinishes.new,
    );

@Riverpod(keepAlive: true)
class GameStreakNotifier extends _$GameStreakNotifier {
  Future<void> _queue = Future<void>.value();

  late List<UnfinishedCompletion> _unfinished;

  /// The last finish per game, so that one board reported twice counts once.
  final Map<String, (DateTime at, Future<bool> saved)> _lastFinish = {};

  @override
  Map<String, GameStreak> build() {
    final UserRepository users = ref.read(userRepositoryProvider);
    _unfinished = users.getUnfinishedCompletions();
    return {for (final s in users.getAllGameStreaks()) s.gameId: s};
  }

  Future<T> _serialize<T>(Future<T> Function() work) {
    final Future<T> turn = _queue.then((_) => work());
    _queue = turn.then<void>((_) {}, onError: (Object _) {});
    return turn;
  }

  /// Every finish that is not completely on disk, oldest first.
  List<UnfinishedCompletion> get unfinished => List.unmodifiable(_unfinished);

  /// Runs [clear] once every save that has started is through, then reads the
  /// rows again. A save that is still running cannot bring deleted progress
  /// back this way.
  Future<T> resetWith<T>(Future<T> Function() clear) => _serialize(() async {
    // Counted by a finish in this queue, but written on its own.
    await ref.read(dailySolveProvider.notifier).settled;
    final T result = await ref
        .read(userDataProvider.notifier)
        .resetWith(clear);
    _lastFinish.clear();
    ref.read(unsavedFinishesProvider.notifier).show(const []);
    state = build();
    return result;
  });

  GameStreak getStreak(String gameId) {
    return state[gameId] ?? GameStreak.initial(gameId);
  }

  /// Counts one finished board and answers whether the progress is on disk. A
  /// finish that is not stays in the list and is tried again by the next
  /// finish, the next launch, a resume, or the player ([retryUnsaved]).
  Future<bool> completeGame(
    String gameId, {
    int xpAmount = 20,
    DateTime? at,
  }) {
    final DateTime now = at ?? ref.read(gameNowProvider)();
    final (DateTime, Future<bool>)? last = _lastFinish[gameId];
    if (last != null &&
        now.difference(last.$1).abs() < const Duration(milliseconds: 750)) {
      return last.$2;
    }

    // Read at the finish, before the queue, so waiting changes neither.
    final Duration? elapsed = GameClock.stop(gameId);
    final UnfinishedCompletion finish = UnfinishedCompletion(
      gameId: gameId,
      xpAmount: max(0, xpAmount),
      assisted: GameAssist.consumeAssisted(gameId),
      elapsed: elapsed == null || elapsed.inMilliseconds <= 0 ? null : elapsed,
      at: now,
    );
    // A fresh board starts now, so the next solve is timed on its own.
    GameClock.start(gameId);

    final Future<bool> saved = _serialize(() {
      _unfinished = <UnfinishedCompletion>[..._unfinished, finish];
      return _saveUnfinished();
    });
    _lastFinish[gameId] = (now, saved);
    return saved;
  }

  /// Tries every waiting finish again and answers whether all progress is on
  /// disk now.
  Future<bool> retryUnsaved() => _serialize(_saveUnfinished);

  /// The one path from a finished board to the disk.
  ///
  /// Works through the list in order. Each finish is written down with the
  /// counts it leads to, then its statistics and its progress are saved, then
  /// it leaves the list. After a failure or a restart the same finish runs
  /// again from the top, and those counts skip the half that is already in.
  /// They are only taken from rows that could be read.
  /// Statistics that cannot be saved never hold back progress.
  Future<bool> _saveUnfinished() async {
    if (_unfinished.isEmpty) return true;
    final UserRepository users = ref.read(userRepositoryProvider);
    final GameStatsRepository stats = GameStatsRepository.instance;
    final List<UnfinishedCompletion> waiting = <UnfinishedCompletion>[];
    final List<UnfinishedCompletion> unsaved = <UnfinishedCompletion>[];
    bool statsWork = stats.isReady;

    for (int i = 0; i < _unfinished.length; i++) {
      final bool progressWorks = unsaved.isEmpty;
      final Duration? elapsed = _unfinished[i].elapsed;
      final UnfinishedCompletion finish = _unfinished[i].withTargets(
        totalAfter: progressWorks && users.knowsProgress
            ? (ref.read(userDataProvider).totalSolved ?? 0) + 1
            : null,
        solvesAfter: elapsed != null && statsWork
            ? stats.statFor(_unfinished[i].gameId).solves + 1
            : null,
      );
      // When even this cannot be written the finish is still tried: it then
      // only lacks the protection against a stop halfway.
      await _isSaved(
        () => users.saveUnfinishedCompletions(<UnfinishedCompletion>[
          ...waiting,
          finish,
          ..._unfinished.skip(i + 1),
        ]),
      );
      if (elapsed != null && statsWork) {
        statsWork = await ref
            .read(gameStatsProvider.notifier)
            .record(
              finish.gameId,
              elapsed,
              assisted: finish.assisted,
              solvesAfter: finish.solvesAfter,
            );
      }
      final bool progressSaved = progressWorks && await _saveProgress(finish);
      if (!progressSaved) unsaved.add(finish);
      if (!progressSaved || (elapsed != null && !statsWork)) {
        waiting.add(finish);
      }
    }

    _unfinished = waiting;
    await _isSaved(() => users.saveUnfinishedCompletions(waiting));
    ref.read(unsavedFinishesProvider.notifier).show(unsaved);
    return unsaved.isEmpty;
  }

  /// Saves XP, total, super streak and streak of one finish, then does what a
  /// saved finish sets off, once.
  Future<bool> _saveProgress(UnfinishedCompletion finish) async {
    final UserData before = ref.read(userDataProvider);
    final int? totalAfter = finish.totalAfter;
    if (totalAfter != null && (before.totalSolved ?? 0) >= totalAfter) {
      return true;
    }

    final String gameId = finish.gameId;
    final GameStreak current = getStreak(gameId);
    final int days = calendarDaysBetween(current.lastSolvedDate, finish.at);
    // The same day is already in the streak. A clock set back keeps the stored
    // day and count: it neither shortens a streak nor invents a day.
    final bool extended = !finish.assisted && days > 0;
    final GameStreak streak = extended
        ? current.copyWith(
            currentStreak: days == 1 ? current.currentStreak + 1 : 1,
            lastSolvedDate: middayOf(finish.at),
            solvedToday: true,
          )
        : current;
    final Map<String, GameStreak> streaks = <String, GameStreak>{
      ...state,
      gameId: streak,
    };
    final bool saved = await ref
        .read(userDataProvider.notifier)
        .commitCompletion(
          finish,
          streak: extended ? streak : null,
          streaks: streaks,
        );
    if (!saved) return false;
    if (extended) state = streaks;

    ref
        .read(lastStreakHitProvider.notifier)
        .record(
          StreakHit(
            gameId: gameId,
            dayKey: pickDayKey(finish.at),
            streak: streak.currentStreak,
            extended: extended,
          ),
        );
    postHog.boardFinished(
      gameId: gameId,
      difficulty: ref.read(gameTierStoreProvider).startFor(gameId),
      elapsed: finish.elapsed,
      assisted: finish.assisted,
      // Only real solves earn XP, so no XP means no real solve before this one.
      firstValue: before.xp == 0 && !finish.assisted,
    );

    // The rest belongs to the moment of the finish. One that was saved on a
    // later day must not count for that day or ask for a review out of nowhere.
    if (finish.assisted ||
        !sameLocalDay(finish.at, ref.read(gameNowProvider)())) {
      return true;
    }
    unawaited(ref.read(dailySolveProvider.notifier).record());

    // Ask for a review only after XP, the streak and the super streak are all
    // persisted, so a prompt can never sit in front of a save. A headline
    // streak is the proudest moment here and is worth an ask on its own; an
    // ordinary solve has to stack up with others first.
    if (extended) {
      const streakMilestones = {7, 30, 100};
      final int count = streak.currentStreak;
      final bool hitMilestone = streakMilestones.contains(count);
      unawaited(
        ReviewPromptService.record(
          hitMilestone ? ReviewMoment.peak : ReviewMoment.routine,
          // Streaks are per game, so day 7 of each game counts once.
          dedupeKey: hitMilestone ? 'streak-$gameId-$count' : null,
        ),
      );
    }
    return true;
  }

  /// Brings streaks up to date at launch, on resume and on a new day.
  ///
  /// Waiting finishes go first. One of them can be yesterday's solve, and a
  /// streak must not end for a day the player did play.
  Future<void> refreshStatus() {
    return _serialize(() async {
      if (!await _saveUnfinished()) return;
      await ref.read(userDataProvider.notifier).refreshSuperStreak();
      await _endMissedStreaks();
    });
  }

  /// A streak only ends when the stored day proves that a day was missed. The
  /// same day, or a clock set back, leaves the row alone.
  Future<void> _endMissedStreaks() async {
    final DateTime now = ref.read(gameNowProvider)();
    final List<GameStreak> changed = <GameStreak>[];
    for (final GameStreak streak in state.values) {
      final int days = calendarDaysBetween(streak.lastSolvedDate, now);
      if (days <= 0) continue;
      final GameStreak next = streak.copyWith(
        solvedToday: false,
        currentStreak: days > 1 ? 0 : streak.currentStreak,
      );
      if (next != streak) changed.add(next);
    }
    if (changed.isEmpty) return;
    // Shown whether or not the save works: the dates give the same answer again
    // on the next launch.
    state = <String, GameStreak>{
      ...state,
      for (final GameStreak streak in changed) streak.gameId: streak,
    };
    await _isSaved(
      () => ref.read(userRepositoryProvider).saveAllGameStreaks(changed),
    );
  }
}
