import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:puzzle/data/repositories/game_stats_repository.dart';
import 'package:puzzle/data/daily/daily_five.dart';
import 'package:puzzle/data/daily/daily_solves.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/picks/pick_ledger.dart';
import 'package:puzzle/data/models/game_streak.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/providers/daily_five_providers.dart';
import 'package:puzzle/providers/game_stats_provider.dart';
import 'package:puzzle/providers/pick_providers.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/utils/game_assist_state.dart';

class _MemoryUserRepository extends UserRepository {
  UserData data = UserData.initial();
  final Map<String, GameStreak> streaks = <String, GameStreak>{};
  bool failCompletion = false;
  bool failStreakReset = false;

  @override
  UserData getUserData() => data;

  @override
  List<GameStreak> getAllGameStreaks() => streaks.values.toList();

  @override
  Future<bool> trySaveUserData(UserData data) async {
    this.data = data;
    return true;
  }

  @override
  Future<bool> trySaveGameCompletion(UserData userData, GameStreak streak) async {
    if (failCompletion) return false;
    data = userData;
    streaks[streak.gameId] = streak;
    return true;
  }

  @override
  Future<bool> trySaveAllGameStreaks(List<GameStreak> streaks) async {
    if (failStreakReset) return false;
    for (final GameStreak streak in streaks) {
      this.streaks[streak.gameId] = streak;
    }
    return true;
  }
}

class _FlakyStore extends MemoryKeyValueStore {
  _FlakyStore([super.seed]);

  bool failWrites = false;
  Completer<void>? gate;

  @override
  Future<bool> write(String key, Object? value) async {
    final Completer<void>? waiting = gate;
    if (waiting != null) await waiting.future;
    if (failWrites) return false;
    return super.write(key, value);
  }
}

class _GateStore extends MemoryKeyValueStore {
  final Completer<void> gate = Completer<void>();

  @override
  Future<bool> write(String key, Object? value) async {
    await gate.future;
    return super.write(key, value);
  }
}

class _CountingStore extends MemoryKeyValueStore {
  int writes = 0;

  @override
  Future<bool> write(String key, Object? value) async {
    writes += 1;
    return super.write(key, value);
  }
}

ProviderContainer _container(_MemoryUserRepository repository) {
  final ProviderContainer container = ProviderContainer(
    overrides: [userRepositoryProvider.overrideWithValue(repository)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('a double tap counts one finish once', () async {
    final _MemoryUserRepository repository = _MemoryUserRepository();
    final ProviderContainer c = _container(repository);
    final at = DateTime(2026, 12, 20, 10);
    final results = await Future.wait([
      c.read(gameStreakProvider.notifier).completeGame('sudoku', at: at),
      c.read(gameStreakProvider.notifier).completeGame('sudoku', at: at),
    ]);
    expect(results, [true, true]);
    expect(c.read(userDataProvider).totalSolved, 1);
    expect(c.read(userDataProvider).xp, 20);
    expect(c.read(gameStreakProvider.notifier).getStreak('sudoku').currentStreak, 1);

    // A second identical callback after the first save is still one finish.
    await c
        .read(gameStreakProvider.notifier)
        .completeGame('sudoku', at: at);
    expect(c.read(userDataProvider).totalSolved, 1);
    expect(c.read(gameStreakProvider.notifier).getStreak('sudoku').currentStreak, 1);
  });

  test('two finishes at the same moment keep both counts', () async {
    final _MemoryUserRepository repository = _MemoryUserRepository();
    final ProviderContainer c = _container(repository);
    final at = DateTime(2026, 12, 20, 10);
    await Future.wait([
      c.read(gameStreakProvider.notifier).completeGame('sudoku', at: at),
      c.read(gameStreakProvider.notifier).completeGame('akari', at: at),
    ]);
    expect(c.read(userDataProvider).totalSolved, 2);
    expect(c.read(userDataProvider).xp, 40);
    expect(c.read(gameStreakProvider.notifier).getStreak('sudoku').currentStreak, 1);
    expect(c.read(gameStreakProvider.notifier).getStreak('akari').currentStreak, 1);
  });

  test('a failed save leaves state unchanged and retry persists', () async {
    final _MemoryUserRepository repository = _MemoryUserRepository()
      ..failCompletion = true;
    final ProviderContainer c = _container(repository);
    final at = DateTime(2026, 12, 20, 10);
    final bool first =
        await c.read(gameStreakProvider.notifier).completeGame('sudoku', at: at);
    expect(first, isFalse);
    expect(c.read(completionSaveFailureProvider), 1);
    expect(c.read(userDataProvider).totalSolved, 0);
    expect(c.read(userDataProvider).xp, 0);
    expect(c.read(gameStreakProvider.notifier).getStreak('sudoku').currentStreak, 0);

    expect(c.read(completionPendingProvider), isNotNull);
    repository.failCompletion = false;
    final bool second = await c
        .read(gameStreakProvider.notifier)
        .retryPendingCompletion();
    expect(second, isTrue);
    expect(c.read(completionPendingProvider), isNull);
    expect(c.read(userDataProvider).totalSolved, 1);
    expect(c.read(userDataProvider).xp, 20);
    expect(repository.streaks['sudoku']!.currentStreak, 1);
  });


  test('a failed assisted save retries as assisted', () async {
    final _MemoryUserRepository repository = _MemoryUserRepository()
      ..failCompletion = true;
    final ProviderContainer c = _container(repository);
    final at = DateTime(2026, 12, 20, 10);
    GameAssist.markAssisted('sudoku');
    expect(
      await c.read(gameStreakProvider.notifier).completeGame('sudoku', at: at),
      isFalse,
    );
    expect(c.read(userDataProvider).totalSolved, 0);
    repository.failCompletion = false;
    expect(
      await c.read(gameStreakProvider.notifier).completeGame('sudoku', at: at),
      isTrue,
    );
    expect(c.read(userDataProvider).totalSolved, 1);
    expect(c.read(userDataProvider).xp, 0);
    expect(c.read(gameStreakProvider.notifier).getStreak('sudoku').currentStreak, 0);
  });

  test('midnight, a new day and a clock set back', () async {
    final _MemoryUserRepository repository = _MemoryUserRepository();
    final ProviderContainer c = _container(repository);
    final day1 = DateTime(2026, 12, 20, 23, 59);
    final day2 = DateTime(2026, 12, 21, 0, 1);
    await c.read(gameStreakProvider.notifier).completeGame('sudoku', at: day1);
    await c.read(gameStreakProvider.notifier).completeGame('sudoku', at: day2);
    expect(c.read(gameStreakProvider.notifier).getStreak('sudoku').currentStreak, 2);
    expect(c.read(userDataProvider).superStreak, 2);

    // Setting the clock back to an earlier day neither extends nor shortens
    // the streak, and does not reset the super streak.
    final dayBack = DateTime(2026, 12, 20, 18);
    await c
        .read(gameStreakProvider.notifier)
        .completeGame('sudoku', at: dayBack);
    final GameStreak streak = c.read(gameStreakProvider.notifier).getStreak('sudoku');
    expect(streak.currentStreak, 2);
    expect(streak.lastSolvedDate, day2);
    expect(c.read(userDataProvider).superStreak, 2);
  });

  test('a second solve the same day counts consistently', () async {
    final _MemoryUserRepository repository = _MemoryUserRepository();
    final ProviderContainer c = _container(repository);
    await c
        .read(gameStreakProvider.notifier)
        .completeGame('sudoku', at: DateTime(2026, 12, 20, 9));
    await c
        .read(gameStreakProvider.notifier)
        .completeGame('sudoku', at: DateTime(2026, 12, 20, 11));
    expect(c.read(gameStreakProvider.notifier).getStreak('sudoku').currentStreak, 1);
    expect(c.read(userDataProvider).totalSolved, 2);
    expect(c.read(userDataProvider).xp, 40);
  });

  test('an assisted solve counts as a finished board without XP', () async {
    final _MemoryUserRepository repository = _MemoryUserRepository();
    final ProviderContainer c = _container(repository);
    await c
        .read(gameStreakProvider.notifier)
        .completeGame('sudoku', at: DateTime(2026, 12, 20, 9));
    GameAssist.markAssisted('akari');
    await c
        .read(gameStreakProvider.notifier)
        .completeGame('akari', at: DateTime(2026, 12, 20, 10));
    expect(c.read(userDataProvider).totalSolved, 2);
    expect(c.read(userDataProvider).xp, 20);
    expect(c.read(gameStreakProvider.notifier).getStreak('akari').currentStreak, 0);
  });

  test('a stale streak expires and a clock set back does not shorten it',
      () async {
    final _MemoryUserRepository repository = _MemoryUserRepository();
    final now = DateTime(2026, 12, 20, 12);
    repository.streaks['old'] = GameStreak(
      gameId: 'old',
      currentStreak: 5,
      lastSolvedDate: DateTime(2026, 12, 17, 9),
      solvedToday: false,
    );
    repository.streaks['future'] = GameStreak(
      gameId: 'future',
      currentStreak: 4,
      lastSolvedDate: DateTime(2026, 12, 22, 9),
      solvedToday: true,
    );
    final ProviderContainer c = ProviderContainer(
      overrides: [
        userRepositoryProvider.overrideWithValue(repository),
        gameNowProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);

    await c.read(gameStreakProvider.notifier).applyDailyReset();
    expect(c.read(gameStreakProvider.notifier).getStreak('old').currentStreak, 0);
    expect(c.read(gameStreakProvider.notifier).getStreak('future').currentStreak, 4);
    expect(c.read(gameStreakProvider.notifier).getStreak('future').solvedToday, isTrue);
  });


  test('a failed stats write aborts the finish and retry saves once',
      () async {
    final Directory dir =
        await Directory.systemTemp.createTemp('completion-stats');
    Hive.init(dir.path);
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(UserDataAdapter());
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(GameStreakAdapter());
    }
    addTearDown(() async {
      await Hive.close();
      if (dir.existsSync()) await dir.delete(recursive: true);
    });
    await GameStatsRepository.instance.init();
    final Box<dynamic> box =
        Hive.box<dynamic>(GameStatsRepository.boxName);
    await box.close();

    final _MemoryUserRepository repository = _MemoryUserRepository();
    final ProviderContainer c = _container(repository);
    final at = DateTime(2026, 12, 20, 10);
    expect(
      await c.read(gameStreakProvider.notifier).completeGame('sudoku', at: at),
      isFalse,
    );
    expect(c.read(userDataProvider).totalSolved, 0);
    expect(c.read(completionSaveFailureProvider), 1);
    expect(c.read(gameStreakProvider.notifier).getStreak('sudoku').currentStreak, 0);

    await Hive.openBox<dynamic>(GameStatsRepository.boxName);
    expect(
      await c.read(gameStreakProvider.notifier).completeGame('sudoku', at: at),
      isTrue,
    );
    expect(c.read(userDataProvider).totalSolved, 1);
    expect(c.read(gameStatsProvider)['sudoku']?.solves, 1);
  });


  test('reset refresh drops today\'s solve count for the session', () async {
    final String today = pickDayKey(DateTime.now());
    final MemoryKeyValueStore pickRows = MemoryKeyValueStore(<String, Object?>{
      DailySolveLedger.rowKey: {'day': today, 'count': 3},
    });
    final ProviderContainer c = ProviderContainer(
      overrides: [pickStoreProvider.overrideWithValue(pickRows)],
    );
    addTearDown(c.dispose);
    expect(c.read(dailySolveProvider), 3);
    await pickRows.delete(DailySolveLedger.rowKey);
    await c.read(dailySolveProvider.notifier).refresh(force: true);
    expect(c.read(dailySolveProvider), 0);
    await c.read(dailySolveProvider.notifier).record();
    expect(c.read(dailySolveProvider), 1);
    expect(c.read(dailySolveLedgerProvider).todayCount(), 1);
  });

  group('Daily Five integrity', () {
    test('a slot is recorded once and a replay cannot overwrite it', () async {
      final _FlakyStore rows = _FlakyStore();
      final DailyFiveStore store = DailyFiveStore(rows);
      final DailyFiveProgress first = (await store.recordSlot(
        dayKey: '2026-12-20',
        slot: 0,
        elapsedMs: 12000,
        badge: '3/6',
      ))!;
      final DailyFiveProgress replay = (await store.recordSlot(
        dayKey: '2026-12-20',
        slot: 0,
        elapsedMs: 99000,
        badge: '1/6',
      ))!;
      expect(replay.timesMs[0], 12000);
      expect(replay.badges[0], '3/6');
      expect(first.timesMs[0], 12000);
    });

    test('a failed write returns null and does not claim completion', () async {
      final _FlakyStore rows = _FlakyStore();
      final ProviderContainer c = ProviderContainer(
        overrides: [pickStoreProvider.overrideWithValue(rows)],
      );
      addTearDown(c.dispose);
      for (int slot = 0; slot < 4; slot++) {
        await c.read(dailyFiveProvider.notifier).recordSlot(
              dayKey: '2026-12-20',
              slot: slot,
              elapsedMs: 5000,
            );
      }
      rows.failWrites = true;
      final DailyFiveProgress? last =
          await c.read(dailyFiveProvider.notifier).recordSlot(
                dayKey: '2026-12-20',
                slot: 4,
                elapsedMs: 5000,
              );
      expect(last, isNull);
      expect(c.read(dailyFiveProvider).progressFor('2026-12-20').isComplete,
          isFalse);
    });

    test('a pending last slot does not claim completion until saved', () async {
      final _FlakyStore rows = _FlakyStore();
      final ProviderContainer c = ProviderContainer(
        overrides: [pickStoreProvider.overrideWithValue(rows)],
      );
      addTearDown(c.dispose);
      for (int slot = 0; slot < 4; slot++) {
        await c.read(dailyFiveProvider.notifier).recordSlot(
              dayKey: '2026-12-20',
              slot: slot,
              elapsedMs: 5000,
            );
      }
      final Completer<void> gate = Completer<void>();
      rows.gate = gate;
      final Future<DailyFiveProgress?> pending =
          c.read(dailyFiveProvider.notifier).recordSlot(
                dayKey: '2026-12-20',
                slot: 4,
                elapsedMs: 5000,
              );
      expect(c.read(dailyFiveProvider).progressFor('2026-12-20').isComplete,
          isFalse);
      gate.complete();
      final DailyFiveProgress? saved = await pending;
      expect(saved!.isComplete, isTrue);
      expect(c.read(dailyFiveProvider).progressFor('2026-12-20').isComplete,
          isTrue);
      rows.gate = null;
    });

    test('a hand is created once for a day and survives a language change',
        () async {
      final _CountingStore rows = _CountingStore();
      final DailyFiveStore store = DailyFiveStore(rows);
      final en = await store.ensureHand('2026-12-20', localeCode: 'en');
      final int writesAfterFirst = rows.writes;
      final pt = await store.ensureHand('2026-12-20', localeCode: 'pt');
      expect(pt, en);
      expect(rows.writes, writesAfterFirst);
      expect(store.handFor('2026-12-20', localeCode: 'pt'), en);
      // Released rows without a hand still read; the hand is added on save.
      final stored = store.progressFor('2026-12-20');
      expect(stored.hand, en);
      expect(stored.timesMs, isEmpty);
    });

    test('a released Daily Five row without a hand still reads', () {
      final progress = DailyFiveProgress.fromJson({
        'day': '2026-12-01',
        'times': {'0': 2000},
        'badges': {'0': '3/6'},
      });
      expect(progress, isNotNull);
      expect(progress!.timesMs, {0: 2000});
      expect(progress.hand, isNull);
    });

    test('two slots recorded at once both survive', () async {
      final _GateStore rows = _GateStore();
      final DailyFiveStore store = DailyFiveStore(rows);
      final Future<DailyFiveProgress?> first = store.recordSlot(
        dayKey: '2026-12-20',
        slot: 0,
        elapsedMs: 4000,
      );
      final Future<DailyFiveProgress?> second = store.recordSlot(
        dayKey: '2026-12-20',
        slot: 1,
        elapsedMs: 5000,
      );
      rows.gate.complete();
      await Future.wait([first, second]);
      final DailyFiveProgress saved = store.progressFor('2026-12-20');
      expect(saved.timesMs.keys.toSet(), {0, 1});
    });

    test('a damaged row and a replay keep an already saved day', () async {
      final _FlakyStore rows = _FlakyStore({
        DailyFiveStore.storageKey: <String, dynamic>{
          '2026-12-19': DailyFiveProgress(
            dayKey: '2026-12-19',
            timesMs: {0: 2000},
          ).toJson(),
        },
      });
      final DailyFiveStore store = DailyFiveStore(rows);
      await store.recordSlot(
        dayKey: '2026-12-20',
        slot: 0,
        elapsedMs: 3000,
      );
      expect(store.progressFor('2026-12-19').solvedCount, 1);
      expect(store.progressFor('2026-12-20').solvedCount, 1);
    });
  });
}
