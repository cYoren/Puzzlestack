import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:puzzle/data/daily/daily_five.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/models/game_streak.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/game_stats_repository.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/data/safe_hive_open.dart';
import 'package:puzzle/data/storage_health.dart';

Future<bool> _hasFileStarting(Directory dir, String prefix) async {
  return dir.listSync().any(
    (entity) => entity.path.split(Platform.pathSeparator).last.startsWith(prefix),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUp(() async {
    StorageHealth.instance.reset();
    dir = await Directory.systemTemp.createTemp('startup-recovery');
    Hive.init(dir.path);
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(UserDataAdapter());
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(GameStreakAdapter());
    }
  });

  tearDown(() async {
    await Hive.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('a corrupt typed row is copied aside and startup continues', () async {
    final Box<dynamic> raw = await Hive.openBox<dynamic>(
      UserRepository.userDataBoxName,
    );
    await raw.put('current', 'not a user data row');
    await raw.close();
    final Box<GameStreak> streaks = await Hive.openBox<GameStreak>(
      UserRepository.gameStreakBoxName,
    );
    await streaks.put(
      'sudoku',
      GameStreak(
        gameId: 'sudoku',
        currentStreak: 4,
        lastSolvedDate: DateTime(2026, 12, 20),
        solvedToday: false,
      ),
    );
    await streaks.close();

    final UserRepository repository = UserRepository();
    await repository.init();

    expect(StorageHealth.instance.damaged, isTrue);
    expect(StorageHealth.instance.damaged, isTrue);
    expect(repository.getUserData().xp, 0);
    // The readable streak is still there.
    expect(repository.getGameStreak('sudoku').currentStreak, 4);
    // The first save keeps the original file aside before it replaces the row.
    await repository.saveUserData(UserData.initial().copyWith(xp: 20));
    expect(repository.getUserData().xp, 20);
    expect(
      await _hasFileStarting(dir, 'user_data.hive.damaged'),
      isTrue,
    );
  });

  test('an invalid row keeps its readable fields and the original is set aside',
      () async {
    final Box<UserData> users = await Hive.openBox<UserData>(
      UserRepository.userDataBoxName,
    );
    await users.put(
      'current',
      const UserData(xp: 120, level: 150, totalSolved: 8),
    );
    await users.close();
    final Box<GameStreak> streaks = await Hive.openBox<GameStreak>(
      UserRepository.gameStreakBoxName,
    );
    await streaks.put(
      'akari',
      GameStreak(
        gameId: 'akari',
        currentStreak: -3,
        lastSolvedDate: DateTime(2026, 12, 20),
        solvedToday: true,
      ),
    );
    await streaks.close();

    final UserRepository repository = UserRepository();
    await repository.init();

    expect(StorageHealth.instance.damaged, isTrue);
    // Readable values survive: xp and totalSolved are kept, level clamped.
    final UserData data = repository.getUserData();
    expect(data.xp, 120);
    expect(data.level, 100);
    expect(data.totalSolved, 8);
    expect(repository.getGameStreak('akari').currentStreak, 0);
    // Reading changed nothing on disk. The first save keeps the original.
    final Box<dynamic> meta = Hive.box<dynamic>('app_meta');
    expect(Hive.box<UserData>('user_data').get('current')!.level, 150);
    expect(meta.keys, ['schema_version']);
    await repository.saveUserData(data.copyWith(xp: 140));
    await repository.saveGameStreak(repository.getGameStreak('akari'));
    expect((meta.get('user_data.current_damaged') as Map)['level'], 150);
    expect(
      (meta.get('game_streaks.akari_damaged') as Map)['currentStreak'],
      -3,
    );
    expect(repository.getUserData().xp, 140);
  });



  test('a corrupt box file is copied aside and recovers at startup',
      () async {
    final File file = File('${dir.path}/user_data.hive');
    await file.writeAsBytes(<int>[1, 2, 3, 4, 5, 6, 7, 8]);
    final List<int> original = await file.readAsBytes();

    final UserRepository repository = UserRepository();
    await repository.init();

    expect(StorageHealth.instance.damaged, isTrue);
    expect(StorageHealth.instance.damaged, isTrue);
    expect(repository.getUserData().xp, 0);
    final List<File> copies = dir
        .listSync()
        .whereType<File>()
        .where((File f) => f.path.contains('user_data.hive.damaged'))
        .toList();
    expect(copies, isNotEmpty);
    expect(await copies.first.readAsBytes(), original);
  });


  test('a corrupt picks box recovers with the original copied aside', () async {
    final File file = File('${dir.path}/picks.hive');
    await file.writeAsBytes(<int>[9, 8, 7, 6, 5, 4, 3, 2]);
    final List<int> original = await file.readAsBytes();

    final KeyValueStore? store = await HiveKeyValueStore.open('picks');

    expect(store, isNotNull);
    expect(StorageHealth.instance.damaged, isTrue);
    await store!.write('day', {'day': '2026-12-29', 'used': 1});
    expect(store.read('day'), {'day': '2026-12-29', 'used': 1});
    final List<File> copies = dir
        .listSync()
        .whereType<File>()
        .where((File f) => f.path.contains('picks.hive.damaged'))
        .toList();
    expect(copies, isNotEmpty);
    expect(await copies.first.readAsBytes(), original);
  });

  test('a malformed inner stat row is reported and quarantined', () async {
    final Box<dynamic> box = await Hive.openBox<dynamic>(
      GameStatsRepository.boxName,
    );
    await box.put(
      '_stats',
      jsonEncode({
        'sudoku': {'solves': 'oops', 'times': 'bad'},
      }),
    );
    await box.close();

    await GameStatsRepository.instance.init();

    expect(StorageHealth.instance.damaged, isTrue);
    final Box<dynamic> reopened = await Hive.openBox<dynamic>(
      GameStatsRepository.boxName,
    );
    expect(GameStatsRepository.instance.statFor('sudoku').solves, 0);
    await GameStatsRepository.instance.record(
      'sudoku',
      const Duration(seconds: 9),
    );
    expect(reopened.get('_stats_damaged'), contains('oops'));
  });

  test('an already-current schema still validates and repairs damaged rows',
      () async {
    final Box<dynamic> meta = await Hive.openBox<dynamic>('app_meta');
    await meta.put('schema_version', 1);
    await meta.close();
    final Box<GameStreak> streaks = await Hive.openBox<GameStreak>(
      UserRepository.gameStreakBoxName,
    );
    await streaks.put(
      'sudoku',
      GameStreak(
        gameId: 'sudoku',
        currentStreak: -2,
        lastSolvedDate: DateTime(2026, 12, 20),
        solvedToday: true,
      ),
    );
    await streaks.close();

    final UserRepository repository = UserRepository();
    await repository.init();

    expect(StorageHealth.instance.damaged, isTrue);
    expect(repository.getGameStreak('sudoku').currentStreak, 0);
  });

  test('a non-integer schema version does not brick startup', () async {
    final Box<dynamic> meta = await Hive.openBox<dynamic>('app_meta');
    await meta.put('schema_version', 'oops');
    await meta.close();

    final UserRepository repository = UserRepository();
    await repository.init();

    expect(Hive.box<dynamic>('app_meta').get('schema_version'), 1);
    await repository.saveUserData(UserData.initial().copyWith(xp: 20));
    expect(repository.getUserData().xp, 20);
  });

  test('corrupt stats are put aside while seen games and other rows survive',
      () async {
    final Box<dynamic> box = await Hive.openBox<dynamic>(
      GameStatsRepository.boxName,
    );
    await box.put('_stats', '{not valid json');
    await box.put('_seen_games', jsonEncode(['sudoku', 'nonogram']));
    await box.close();

    await GameStatsRepository.instance.init();

    expect(StorageHealth.instance.damaged, isTrue);
    expect(GameStatsRepository.instance.playedGameIds, {'sudoku', 'nonogram'});
    expect(GameStatsRepository.instance.stats, isEmpty);
    final Box<dynamic> reopened = await Hive.openBox<dynamic>(
      GameStatsRepository.boxName,
    );
    expect(reopened.get('_stats'), '{not valid json');

    await GameStatsRepository.instance.record(
      'akari',
      const Duration(seconds: 12),
    );
    final Box<dynamic> after = await Hive.openBox<dynamic>(
      GameStatsRepository.boxName,
    );
    // The next write does not erase the damaged original.
    expect(after.get('_stats_damaged'), '{not valid json');
    expect(GameStatsRepository.instance.statFor('akari').solves, 1);
  });

  test('readable stat rows survive when one row is damaged', () async {
    final Box<dynamic> box = await Hive.openBox<dynamic>(
      GameStatsRepository.boxName,
    );
    await box.put(
      '_stats',
      jsonEncode({
        'sudoku': {
          'solves': 7,
          'assisted': 1,
          'times': [4000, 5000],
        },
        'broken': 'not a map',
      }),
    );
    await box.close();

    await GameStatsRepository.instance.init();

    expect(GameStatsRepository.instance.statFor('sudoku').solves, 7);
    expect(StorageHealth.instance.damaged, isTrue);
    final Box<dynamic> reopened = await Hive.openBox<dynamic>(
      GameStatsRepository.boxName,
    );
    await GameStatsRepository.instance.record(
      'akari',
      const Duration(seconds: 9),
    );
    expect(reopened.get('_stats_damaged'), contains('not a map'));
    expect(GameStatsRepository.instance.statFor('sudoku').solves, 7);
  });

  test('damaged Daily Five days are set aside and readable days survive',
      () async {
    final MemoryKeyValueStore rows = MemoryKeyValueStore({
      DailyFiveStore.storageKey: <String, dynamic>{
        '2026-12-01': DailyFiveProgress(
          dayKey: '2026-12-01',
          timesMs: {0: 2000, 1: 3000},
        ).toJson(),
        '2026-12-02': 'broken row',
      },
    });
    final DailyFiveStore store = DailyFiveStore(rows);

    expect(store.progressFor('2026-12-01').solvedCount, 2);
    expect(StorageHealth.instance.damaged, isTrue);

    final DailyFiveProgress? next = await store.recordSlot(
      dayKey: '2026-12-03',
      slot: 0,
      elapsedMs: 4000,
    );
    expect(next!.solvedCount, 1);
    expect(rows.read('${DailyFiveStore.storageKey}_damaged'), isNotNull);
    // The readable day was not dropped by the later write.
    expect(store.progressFor('2026-12-01').solvedCount, 2);
  });

  test('Daily Five refuses to overwrite when the damaged copy cannot be saved',
      () async {
    final _FullDisk rows = _FullDisk({
      DailyFiveStore.storageKey: <String, dynamic>{'broken': 1},
    });
    final DailyFiveStore store = DailyFiveStore(rows);
    rows.full = true;

    final DailyFiveProgress? next = await store.recordSlot(
      dayKey: '2026-12-03',
      slot: 0,
      elapsedMs: 4000,
    );
    expect(next, isNull);
    expect(rows.read(DailyFiveStore.storageKey), {'broken': 1});
  });

  test('damaged fields inside a day are kept aside, once', () async {
    for (final Map<String, Object?> fields in <Map<String, Object?>>[
      {'times': {'0': 'bad', '1': 2000}},
      {'times': {'7': 2000}},
      {'times': {'0': 2000}, 'badges': {'0': 3}},
      {'times': {'0': 2000}, 'hand': ['sudoku', 4]},
      {'times': 'bad'},
    ]) {
      StorageHealth.instance.reset();
      final Map<String, Object?> stored = {
        '2026-12-01': {'day': '2026-12-01', ...fields},
      };
      final MemoryKeyValueStore rows = MemoryKeyValueStore({
        DailyFiveStore.storageKey: stored,
      });
      final DailyFiveStore store = DailyFiveStore(rows);
      store
        ..readAll()
        ..readAll();
      expect(StorageHealth.instance.damaged, isTrue, reason: '$fields');
      expect(rows.read(DailyFiveStore.storageKey), stored);
      expect(rows.read('daily_five_days_damaged'), isNull);
      await store.recordSlot(dayKey: '2026-12-03', slot: 0, elapsedMs: 4000);
      expect(rows.read('daily_five_days_damaged'), stored);
    }
  });

  test('a day that does not exist is damage, and is never recorded', () async {
    final MemoryKeyValueStore rows = MemoryKeyValueStore({
      DailyFiveStore.storageKey: <String, dynamic>{
        '2026-99-99': {'day': '2026-99-99', 'times': {'0': 2000}},
        '2026-02-28': {'day': '2026-02-28', 'times': {'0': 2000}},
      },
    });
    final DailyFiveStore store = DailyFiveStore(rows);
    expect(store.readAll().keys, ['2026-02-28']);
    expect(StorageHealth.instance.damaged, isTrue);
    expect(
      await store.recordSlot(dayKey: '2026-02-30', slot: 0, elapsedMs: 4000),
      isNull,
    );
  });

  test('damage in the first row starts a new file and keeps the old', () async {
    final Box<UserData> users = await Hive.openBox<UserData>('user_data');
    await users.put('current', UserData.initial().copyWith(xp: 900));
    await users.close();
    final File file = File('${dir.path}/user_data.hive');
    final List<int> bytes = await file.readAsBytes();
    bytes[bytes.length - 6] ^= 0xff;
    await file.writeAsBytes(bytes);

    final UserRepository repository = UserRepository();
    await repository.init();
    expect(StorageHealth.instance.damaged, isTrue);
    // The player can save again, now and on the next launch.
    await repository.saveUserData(UserData.initial().copyWith(xp: 20));
    await Hive.close();
    Hive.init(dir.path);
    StorageHealth.instance.reset();
    await repository.init();
    expect(StorageHealth.instance.damaged, isFalse);
    expect(repository.getUserData().xp, 20);
    final List<File> copies = <File>[
      for (final FileSystemEntity f in dir.listSync())
        if (f is File && f.path.contains('user_data.hive.damaged')) f,
    ];
    expect(copies, isNotEmpty);
    expect(await copies.first.readAsBytes(), bytes);
  });

  test('a damaged file that cannot be copied is left as it is', () async {
    // A folder stands in for a file that can be neither read nor copied.
    final Directory blocked = Directory('${dir.path}/theme_settings.hive');
    await blocked.create();
    expect(await openHiveBoxSafely<dynamic>('theme_settings'), isNull);
    expect(StorageHealth.instance.damaged, isTrue);
    expect(blocked.existsSync(), isTrue);
  });

  test('a damaged row that cannot be kept aside is not replaced', () async {
    final Box<UserData> users = await Hive.openBox<UserData>('user_data');
    await users.put('current', const UserData(xp: 120, level: 150));
    await users.close();
    final UserRepository repository = UserRepository();
    await repository.init();
    await Hive.box<dynamic>('app_meta').close();
    await File('${dir.path}/user_data.hive').rename('${dir.path}/away');
    await expectLater(
      repository.saveUserData(repository.getUserData()),
      throwsStateError,
    );
    expect(Hive.box<UserData>('user_data').get('current')!.level, 150);
  });

  test('rows of a newer version are shown and never changed', () async {
    final Box<dynamic> meta = await Hive.openBox<dynamic>('app_meta');
    await meta.put('schema_version', 2);
    final Box<UserData> users = await Hive.openBox<UserData>('user_data');
    await users.put('current', UserData.initial().copyWith(xp: 900));
    final UserRepository repository = UserRepository();
    await repository.init();
    expect(repository.getUserData().xp, 900);
    await expectLater(
      repository.saveUserData(UserData.initial()),
      throwsStateError,
    );
    expect(meta.get('schema_version'), 2);
  });
}

class _FullDisk extends MemoryKeyValueStore {
  _FullDisk(Map<String, Object?> seed) : super(seed);

  bool full = false;

  @override
  Future<bool> write(String key, Object? value) async {
    if (full) return false;
    return super.write(key, value);
  }
}
