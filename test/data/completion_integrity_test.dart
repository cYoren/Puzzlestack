import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:puzzle/data/daily/daily_five.dart';
import 'package:puzzle/data/daily/daily_solves.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/models/game_streak.dart';
import 'package:puzzle/data/models/unfinished_completion.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/picks/pick_ledger.dart';
import 'package:puzzle/data/repositories/game_stats_repository.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/data/storage_health.dart';
import 'package:puzzle/providers/daily_five_providers.dart';
import 'package:puzzle/providers/game_stats_provider.dart';
import 'package:puzzle/providers/pick_providers.dart';
import 'package:puzzle/providers/player_data_providers.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/utils/game_assist_state.dart';
import 'package:puzzle/utils/game_clock.dart';

/// The real repository on a disk that can fill up.
class _Disk extends UserRepository {
  /// How many more saves work. Null is a healthy disk.
  int? savesLeft;

  /// Runs once, right after the last save that worked.
  Future<void> Function()? onFull;

  /// Holds every save back until it completes.
  Completer<void>? gate;

  Future<void> _use(Future<void> Function() save) async {
    await gate?.future;
    final int? left = savesLeft;
    if (left == null) return save();
    if (left <= 0) throw const FileSystemException('disk full');
    await save();
    savesLeft = left - 1;
    if (left == 1) await onFull?.call();
  }

  @override
  Future<void> saveUserData(UserData data) =>
      _use(() => super.saveUserData(data));

  @override
  Future<void> saveAllGameStreaks(List<GameStreak> streaks) =>
      _use(() => super.saveAllGameStreaks(streaks));

  @override
  Future<void> saveUnfinishedCompletions(List<UnfinishedCompletion> list) =>
      _use(() => super.saveUnfinishedCompletions(list));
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

class _CountingStore extends MemoryKeyValueStore {
  int writes = 0;

  @override
  Future<bool> write(String key, Object? value) async {
    writes += 1;
    return super.write(key, value);
  }
}

/// One launch of the app on the files in [dir].
class _Launch {
  _Launch(this.container, this.disk);

  final ProviderContainer container;
  final _Disk disk;

  GameStreakNotifier get games => container.read(gameStreakProvider.notifier);
  UserData get user => container.read(userDataProvider);
  GameStat stat(String game) =>
      container.read(gameStatsProvider)[game] ?? const GameStat();

  /// A finish after [seconds] of play, so that it has a time to record.
  Future<bool> finish(String game, DateTime at, {bool assisted = false}) {
    GameClock.start(game);
    sleep(const Duration(milliseconds: 2));
    if (assisted) GameAssist.markAssisted(game);
    return games.completeGame(game, at: at);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  ProviderContainer? open;

  final DateTime day19 = DateTime(2026, 12, 19, 21, 40);
  final DateTime day20 = DateTime(2026, 12, 20, 10);
  final DateTime day21 = DateTime(2026, 12, 21, 8);

  /// Closes everything and starts again from the files, on the date [now].
  Future<_Launch> launch(DateTime now) async {
    open?.dispose();
    await Hive.close();
    Hive.init(dir.path);
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(UserDataAdapter());
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(GameStreakAdapter());
    final _Disk disk = _Disk();
    await disk.init();
    await GameStatsRepository.instance.init();
    final ProviderContainer c = open = ProviderContainer(
      overrides: [
        userRepositoryProvider.overrideWithValue(disk),
        gameNowProvider.overrideWithValue(() => now),
      ],
    );
    return _Launch(c, disk);
  }

  /// The rows version 1.1.1 leaves behind for a player with a five day streak.
  Future<void> released() async {
    Hive.init(dir.path);
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(UserDataAdapter());
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(GameStreakAdapter());
    final Box<UserData> users = await Hive.openBox<UserData>('user_data');
    await users.put(
      'current',
      UserData(
        xp: 4820,
        level: 7,
        superStreak: 5,
        lastSuperStreakDate: day19,
        totalSolved: 241,
        favoriteGameIds: const <String>['sudoku', 'akari'],
        isTrialModeEnabled: false,
        hiddenGameIds: const <String>['cube'],
        isKeepScreenAwakeEnabled: true,
      ),
    );
    final Box<GameStreak> streaks = await Hive.openBox<GameStreak>(
      'game_streaks',
    );
    await streaks.put(
      'sudoku',
      GameStreak(
        gameId: 'sudoku',
        currentStreak: 5,
        lastSolvedDate: day19,
        solvedToday: true,
      ),
    );
    final Box<dynamic> meta = await Hive.openBox<dynamic>('app_meta');
    await meta.put('schema_version', 1);
    final Box<dynamic> stats = await Hive.openBox<dynamic>('game_stats');
    // 1.1.0 wrote rows without unassistedTimes, 1.1.1 writes both shapes.
    await stats.put(
      '_stats',
      '{"sudoku":{"solves":12,"assisted":2,"times":[61000,58000]},'
          '"akari":{"solves":1,"assisted":0,"times":[90000],'
          '"unassistedTimes":[90000]}}',
    );
    await stats.put('_seen_games', '["sudoku","akari","cube"]');
    await stats.put('tier.sudoku', 'hard');
  }

  setUp(() async {
    StorageHealth.instance.reset();
    dir = await Directory.systemTemp.createTemp('completion');
  });

  tearDown(() async {
    open?.dispose();
    open = null;
    await Hive.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  void expectReleasedPlusOne(_Launch app) {
    expect(app.user.totalSolved, 242);
    expect(app.user.xp, 4840);
    expect(app.user.superStreak, 6);
    expect(app.games.getStreak('sudoku').currentStreak, 6);
    expect(app.stat('sudoku').solves, 13);
    expect(app.stat('sudoku').assisted, 2);
    expect(app.container.read(unsavedFinishesProvider), isEmpty);
    expect(app.disk.getUnfinishedCompletions(), isEmpty);
  }

  test('everything a released version stored survives the update', () async {
    await released();
    final _Launch app = await launch(day20);
    await app.games.refreshStatus();
    expect(StorageHealth.instance.damaged, isFalse);
    expect(app.user.xp, 4820);
    expect(app.user.totalSolved, 241);
    expect(app.user.superStreak, 5);
    expect(app.user.favoriteGameIds, ['sudoku', 'akari']);
    expect(app.user.hiddenGameIds, ['cube']);
    expect(app.user.isKeepScreenAwakeEnabled, isTrue);
    expect(app.games.getStreak('sudoku').currentStreak, 5);
    expect(app.stat('sudoku').times, [61000, 58000]);
    expect(app.stat('akari').unassistedTimes, [90000]);
    expect(GameStatsRepository.instance.playedGameIds, hasLength(3));
    expect(Hive.box<dynamic>('game_stats').get('tier.sudoku'), 'hard');

    expect(await app.finish('sudoku', day20), isTrue);
    expectReleasedPlusOne(app);
    expectReleasedPlusOne(await launch(day20));
  });

  group('the app stops halfway and counts the finish once', () {
    // The order on disk: list, statistics, streak, player, list.
    for (final (String stop, int saves, bool statsToo) in <(String, int, bool)>[
      ('after the list', 1, true),
      ('after the statistics', 1, false),
      ('after the streak', 2, false),
      ('after the player row', 3, false),
    ]) {
      for (final (String moment, DateTime next) in <(String, DateTime)>[
        ('the same day', day20),
        ('the next day', day21),
      ]) {
        test('$stop, opened again $moment', () async {
          await released();
          _Launch app = await launch(day20);
          app.disk.savesLeft = saves;
          if (statsToo) {
            app.disk.onFull = () => Hive.box<dynamic>('game_stats').close();
          }
          await app.finish('sudoku', day20);

          app = await launch(next);
          await app.games.refreshStatus();
          expectReleasedPlusOne(app);
          expect(
            app.games.getStreak('sudoku').solvedToday,
            next == day20,
          );
          // Nothing is left that a later launch could count again.
          app = await launch(next);
          await app.games.refreshStatus();
          expectReleasedPlusOne(app);
        });
      }
    }
  });

  test('a full disk shows nothing as counted, and a retry saves it', () async {
    await released();
    final _Launch app = await launch(day20);
    app.disk.savesLeft = 0;
    expect(await app.finish('sudoku', day20), isFalse);
    expect(app.user.totalSolved, 241);
    expect(app.games.getStreak('sudoku').currentStreak, 5);
    expect(app.container.read(unsavedFinishesProvider), hasLength(1));
    expect(await app.games.retryUnsaved(), isFalse);

    app.disk.savesLeft = null;
    expect(await app.games.retryUnsaved(), isTrue);
    expectReleasedPlusOne(app);
  });

  test('every finish on a full disk is kept, not only the last', () async {
    await released();
    final _Launch app = await launch(day20);
    app.disk.savesLeft = 0;
    await app.finish('sudoku', day20);
    await app.finish('akari', day20);
    await app.finish('cube', day20, assisted: true);
    expect(app.container.read(unsavedFinishesProvider), hasLength(3));

    // The next finish brings the waiting ones along, without a tap on Retry.
    app.disk.savesLeft = null;
    expect(
      await app.finish('sudoku', day20.add(const Duration(hours: 1))),
      isTrue,
    );
    expect(app.user.totalSolved, 245);
    expect(app.user.xp, 4820 + 3 * 20);
    expect(app.games.getStreak('sudoku').currentStreak, 6);
    expect(app.games.getStreak('akari').currentStreak, 1);
    expect(app.games.getStreak('cube').currentStreak, 0);
    expect(app.container.read(unsavedFinishesProvider), isEmpty);
  });

  test('a retried assisted finish leaves the next solve honest', () async {
    await released();
    final _Launch app = await launch(day20);
    app.disk.savesLeft = 0;
    await app.finish('akari', day20, assisted: true);
    app.disk.savesLeft = null;
    expect(await app.games.retryUnsaved(), isTrue);
    expect(app.user.xp, 4820);
    expect(app.stat('akari').assisted, 1);

    await app.finish('akari', day21);
    expect(app.user.xp, 4840);
    expect(app.games.getStreak('akari').currentStreak, 1);
    expect(app.stat('akari').assisted, 1);
  });

  test('a finish saved after midnight keeps its day and the streak', () async {
    await released();
    DateTime now = day20;
    final _Launch app = await launch(day20);
    final ProviderContainer c = open = ProviderContainer(
      overrides: [
        userRepositoryProvider.overrideWithValue(app.disk),
        gameNowProvider.overrideWithValue(() => now),
      ],
    );
    app.container.dispose();
    final _Launch late = _Launch(c, app.disk);
    app.disk.savesLeft = 0;
    await late.finish('sudoku', day20);

    // The new day may not end a streak while the solve of the 20th waits.
    now = day21;
    await late.games.refreshStatus();
    expect(late.games.getStreak('sudoku').currentStreak, 5);

    app.disk.savesLeft = null;
    await late.games.refreshStatus();
    expect(late.games.getStreak('sudoku').currentStreak, 6);
    expect(late.games.getStreak('sudoku').solvedToday, isFalse);
    await late.finish('sudoku', day21);
    expect(late.games.getStreak('sudoku').currentStreak, 7);
    expect(late.user.superStreak, 7);
  });

  group('statistics that cannot be saved', () {
    test('never hold back progress, and follow on the next launch', () async {
      await released();
      _Launch app = await launch(day20);
      await Hive.box<dynamic>('game_stats').close();
      expect(await app.finish('sudoku', day20), isTrue);
      expect(
        await app.finish('sudoku', day20.add(const Duration(hours: 1))),
        isTrue,
      );
      expect(app.user.totalSolved, 243);
      expect(app.stat('sudoku').solves, 12);
      expect(app.disk.getUnfinishedCompletions(), hasLength(2));

      app = await launch(day20);
      await app.games.refreshStatus();
      expect(app.stat('sudoku').solves, 14);
      expect(app.user.totalSolved, 243);
      expect(app.user.xp, 4860);
      expect(app.disk.getUnfinishedCompletions(), isEmpty);
    });

    test('are never counted on top of rows that were not read', () async {
      await released();
      _Launch app = await launch(day20);
      await Hive.close();
      // The statistics box does not open, everything else does.
      final File file = File('${dir.path}/game_stats.hive');
      final File hidden = await file.rename('${dir.path}/moved');
      await Directory(file.path).create();
      app = await launch(day20);
      expect(GameStatsRepository.instance.isReady, isFalse);
      expect(StorageHealth.instance.damaged, isTrue);
      expect(await app.finish('sudoku', day20), isTrue);
      expect(app.stat('sudoku').solves, 0);

      await Hive.close();
      await Directory(file.path).delete(recursive: true);
      await hidden.rename(file.path);
      app = await launch(day20);
      await app.games.refreshStatus();
      expectReleasedPlusOne(app);
    });
  });

  test('progress that could not be opened is not counted from zero', () async {
    await released();
    _Launch app = await launch(day20);
    await Hive.close();
    final File file = File('${dir.path}/user_data.hive');
    final File hidden = await file.rename('${dir.path}/moved');
    await Directory(file.path).create();
    app = await launch(day20);
    expect(await app.finish('sudoku', day20), isFalse);

    await Hive.close();
    await Directory(file.path).delete(recursive: true);
    await hidden.rename(file.path);
    app = await launch(day20);
    await app.games.refreshStatus();
    expectReleasedPlusOne(app);
  });

  test('one board reported twice counts once', () async {
    final _Launch app = await launch(day20);
    expect(
      await Future.wait(<Future<bool>>[
        app.finish('sudoku', day20),
        app.finish('sudoku', day20),
      ]),
      [true, true],
    );
    await app.finish('sudoku', day20.add(const Duration(milliseconds: 500)));
    expect(app.user.totalSolved, 1);
    expect(app.user.xp, 20);
    expect(app.stat('sudoku').solves, 1);
  });

  test('two games finished at the same moment both count', () async {
    final _Launch app = await launch(day20);
    final Future<bool> first = app.finish('sudoku', day20);
    final Future<bool> second = app.finish('akari', day20);
    // A setting changed in the middle neither loses a finish nor gets lost.
    final Future<void> setting = app.container
        .read(userDataProvider.notifier)
        .toggleFavorite('cube');
    await Future.wait(<Future<void>>[first, second, setting]);
    void check(_Launch app) {
      expect(app.user.totalSolved, 2);
      expect(app.user.xp, 40);
      expect(app.user.superStreak, 1);
      expect(app.user.favoriteGameIds, ['cube']);
      expect(app.games.getStreak('sudoku').currentStreak, 1);
      expect(app.games.getStreak('akari').currentStreak, 1);
    }

    check(app);
    check(await launch(day20));
  });

  test('a second solve on the same day counts, the streak does not', () async {
    final _Launch app = await launch(day20);
    await app.finish('sudoku', day20);
    await app.finish('sudoku', day20.add(const Duration(hours: 2)));
    expect(app.user.totalSolved, 2);
    expect(app.user.xp, 40);
    expect(app.stat('sudoku').solves, 2);
    expect(app.games.getStreak('sudoku').currentStreak, 1);
  });

  test('midnight adds a day, a clock set back changes nothing', () async {
    final _Launch app = await launch(day20);
    await app.finish('sudoku', DateTime(2026, 12, 20, 23, 59));
    await app.finish('sudoku', DateTime(2026, 12, 21, 0, 1));
    expect(app.games.getStreak('sudoku').currentStreak, 2);
    expect(app.user.superStreak, 2);

    await app.finish('sudoku', DateTime(2026, 12, 18, 18));
    final GameStreak streak = app.games.getStreak('sudoku');
    expect(streak.currentStreak, 2);
    expect(streak.lastSolvedDate.day, 21);
    expect(app.user.superStreak, 2);
    // The launch with the wrong clock does not end the streak either.
    final _Launch back = await launch(DateTime(2026, 12, 1));
    await back.games.refreshStatus();
    expect(back.games.getStreak('sudoku').currentStreak, 2);
    // With the clock right again the streak goes on.
    final _Launch right = await launch(DateTime(2026, 12, 22, 9));
    await right.games.refreshStatus();
    await right.finish('sudoku', DateTime(2026, 12, 22, 9));
    expect(right.games.getStreak('sudoku').currentStreak, 3);
  });

  test('a flight of up to half a day keeps the day of a solve', () async {
    for (final DateTime at in <DateTime>[
      DateTime(2026, 12, 20, 0, 5),
      DateTime(2026, 12, 20, 23, 55),
    ]) {
      final _Launch app = await launch(at);
      await app.finish('sudoku', at);
      final DateTime stored = app.games.getStreak('sudoku').lastSolvedDate;
      // The same moment, read on a clock eleven hours away in either direction.
      expect(stored.add(const Duration(hours: 11)).day, 20);
      expect(stored.subtract(const Duration(hours: 11)).day, 20);
      await app.disk.resetAll();
    }
    // A finish that still waits is written down without a time zone.
    final Map<String, Object?> row = UnfinishedCompletion(
      gameId: 'sudoku',
      xpAmount: 20,
      assisted: false,
      elapsed: null,
      at: DateTime.utc(2026, 12, 20, 0, 5),
    ).toJson();
    expect(row['at'], isNot(contains('Z')));
    expect(UnfinishedCompletion.fromJson(row)!.at, DateTime(2026, 12, 20, 0, 5));
  });

  test('a streak ends only when the stored day proves a missed day', () async {
    await released();
    _Launch app = await launch(DateTime(2026, 12, 20, 23));
    await app.games.refreshStatus();
    expect(app.games.getStreak('sudoku').currentStreak, 5);
    expect(app.games.getStreak('sudoku').solvedToday, isFalse);
    // The row now says "not solved today", and still ends on the 21st.
    app = await launch(day21);
    await app.games.refreshStatus();
    expect(app.games.getStreak('sudoku').currentStreak, 0);
    expect(app.user.superStreak, 0);
    expect(app.user.totalSolved, 241);
  });

  test('a damaged waiting list keeps its readable finishes', () async {
    await released();
    final Box<dynamic> meta = Hive.box<dynamic>('app_meta');
    final String row = jsonEncode(<Object?>[
      {'game': 7},
      UnfinishedCompletion(
        gameId: 'sudoku',
        xpAmount: 20,
        assisted: false,
        elapsed: const Duration(seconds: 50),
        at: day20,
      ).toJson(),
    ]);
    await meta.put('unfinished_completions', row);
    final _Launch app = await launch(day20);
    await app.games.refreshStatus();
    expectReleasedPlusOne(app);
    expect(StorageHealth.instance.damaged, isTrue);
    expect(
      Hive.box<dynamic>('app_meta').get('app_meta.unfinished_completions_damaged'),
      row,
    );
  });

  test('impossible numbers in the waiting list are damage, not progress',
      () async {
    for (final Map<String, Object?> bad in <Map<String, Object?>>[
      {'xp': -1000},
      {'ms': -5},
      {'total': -1},
      {'solves': 0},
    ]) {
      final Map<String, Object?> row = <String, Object?>{
        ...UnfinishedCompletion(
          gameId: 'sudoku',
          xpAmount: 20,
          assisted: false,
          elapsed: const Duration(seconds: 50),
          at: day20,
        ).toJson(),
        ...bad,
      };
      expect(UnfinishedCompletion.fromJson(row), isNull, reason: '$bad');
    }
    await released();
    final String stored = jsonEncode(<Object?>[
      {
        'game': 'sudoku',
        'xp': -1000,
        'assisted': false,
        'ms': null,
        'at': '2026-12-20T10:00:00.000',
        'total': null,
        'solves': null,
      },
    ]);
    await Hive.box<dynamic>('app_meta').put('unfinished_completions', stored);
    final _Launch app = await launch(day20);
    await app.games.refreshStatus();
    expect(app.user.xp, 4820);
    expect(app.disk.getUserData().xp, 4820);
    expect(StorageHealth.instance.damaged, isTrue);
    await app.finish('sudoku', day20);
    expect(
      Hive.box<dynamic>('app_meta').get('app_meta.unfinished_completions_damaged'),
      stored,
    );
  });

  test('a reset waits for a running save, so nothing comes back', () async {
    await released();
    final _Launch app = await launch(day20);
    final Completer<void> gate = app.disk.gate = Completer<void>();
    final Future<bool> finish = app.finish('sudoku', day20);
    final Future<void> setting =
        app.container.read(userDataProvider.notifier).setTrialMode(true);
    await pumpEventQueue();
    final Future<bool> reset = app.container.read(fullResetProvider)();
    await pumpEventQueue();
    gate.complete();
    expect(await finish, isTrue);
    await setting;
    await reset;
    await pumpEventQueue();

    expect(app.user.totalSolved, 0);
    expect(app.user.xp, 0);
    expect(app.container.read(gameStreakProvider), isEmpty);
    expect(app.stat('sudoku').solves, 0);
    expect(app.container.read(dailySolveProvider), 0);
    final _Launch next = await launch(day20);
    expect(next.user.totalSolved, 0);
    expect(next.user.xp, 0);
    expect(next.disk.getAllGameStreaks(), isEmpty);
    expect(next.disk.getUnfinishedCompletions(), isEmpty);
    expect(next.stat('sudoku').solves, 0);

    // The next finish starts from zero.
    expect(await next.finish('sudoku', day20), isTrue);
    expect(next.user.totalSolved, 1);
  });

  test('a reset drops the opened games the disk could not save', () async {
    final _FlakyStore rows = _FlakyStore()..failWrites = true;
    final PickLedger ledger = PickLedger(rows, now: () => day20);
    await ledger.markOpened('akari');
    await ledger.spend();
    ledger.forgetOpened();
    expect(ledger.hasOpened('akari'), isFalse);
    expect(ledger.remainingToday(), 2, reason: 'the used pick stays used');
  });

  test('the export holds a finish that is nowhere on disk', () async {
    await released();
    final _Launch app = await launch(day20);
    app.disk.savesLeft = 0;
    expect(await app.finish('sudoku', day20), isFalse);
    expect(app.disk.getUnfinishedCompletions(), isEmpty);
    final Map<String, Object?> data = app.container
        .read(playerDataManagerProvider)
        .buildExport()['data']! as Map<String, Object?>;
    final List<Object?> waiting =
        (data['progress']! as Map<String, Object?>)['unfinished']!
            as List<Object?>;
    expect((waiting.single! as Map<String, Object?>)['game'], 'sudoku');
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
      expect(await store.ensureHand('2026-12-20', localeCode: 'en'), isTrue);
      final List<String> en = store.handFor('2026-12-20', localeCode: 'en');
      final int writesAfterFirst = rows.writes;
      expect(await store.ensureHand('2026-12-20', localeCode: 'pt'), isTrue);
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
      final _FlakyStore rows = _FlakyStore();
      final Completer<void> gate = rows.gate = Completer<void>();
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
      gate.complete();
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

    test('a hand that is not saved says so, and the first slot saves it',
        () async {
      final _FlakyStore rows = _FlakyStore()..failWrites = true;
      final DailyFiveStore store = DailyFiveStore(rows);
      expect(await store.ensureHand('2026-12-20', localeCode: 'en'), isFalse);
      final List<String> hand = store.handFor('2026-12-20', localeCode: 'en');
      rows.failWrites = false;
      await store.recordSlot(
        dayKey: '2026-12-20',
        slot: 0,
        elapsedMs: 4000,
        localeCode: 'pt',
      );
      expect(
        DailyFiveStore(rows).handFor('2026-12-20', localeCode: 'pt'),
        hand,
      );
    });

    test('a day can be played to the end without storage', () async {
      final DailyFiveStore store = DailyFiveStore(SessionKeyValueStore());
      for (int slot = 0; slot < 5; slot++) {
        expect(
          await store.recordSlot(
            dayKey: '2026-12-20',
            slot: slot,
            elapsedMs: 4000,
          ),
          isNotNull,
        );
      }
      expect(store.progressFor('2026-12-20').isComplete, isTrue);
    });
  });
}
