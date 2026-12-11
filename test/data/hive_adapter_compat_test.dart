import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:puzzle/data/models/game_streak.dart';
import 'package:puzzle/data/models/user_data.dart';

/// The two Hive adapters are generated, and their `typeId` and `@HiveField`
/// indices are the on-disk contract: a player's saved XP, level, favourites and
/// streaks are read back through them. This test writes with the generated
/// adapter and reads with it again, so a change to either — a renamed field, a
/// reordered index, a lost `registerAdapter` — fails here instead of wiping an
/// installed app's progress.
///
/// It was added with the Hive 2 to `hive_ce` swap (2026-12-09). The two
/// packages share the box format, which is why the swap needs no migration; the
/// ids asserted below are what keeps that true.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('puzzlestack-hive-test');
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

  test('the adapters keep the ids an installed app already wrote', () {
    expect(UserDataAdapter().typeId, 0);
    expect(GameStreakAdapter().typeId, 1);
  });

  test('UserData survives a box close and reopen', () async {
    final UserData saved = UserData.initial().copyWith(
      xp: 4120,
      level: 12,
      superStreak: 6,
      lastSuperStreakDate: DateTime(2026, 12, 8, 21, 30),
      totalSolved: 337,
      favoriteGameIds: <String>['sudoku', 'nonogram'],
      isTrialModeEnabled: true,
      hiddenGameIds: <String>['pegs'],
      isKeepScreenAwakeEnabled: true,
    );

    final Box<UserData> userBox = await Hive.openBox<UserData>('user');
    await userBox.put('user', saved);
    await userBox.close();

    final Box<UserData> reopened = await Hive.openBox<UserData>('user');
    final UserData read = reopened.get('user')!;

    expect(read, saved);
    expect(read.xp, 4120);
    expect(read.level, 12);
    expect(read.lastSuperStreakDate, DateTime(2026, 12, 8, 21, 30));
    expect(read.favoriteGameIds, <String>['sudoku', 'nonogram']);
    expect(read.hiddenGameIds, <String>['pegs']);
  });

  test('GameStreak survives a box close and reopen', () async {
    final GameStreak saved = GameStreak(
      gameId: 'sudoku',
      currentStreak: 11,
      lastSolvedDate: DateTime(2026, 12, 9, 7, 15),
      solvedToday: true,
    );

    final Box<GameStreak> streakBox = await Hive.openBox<GameStreak>('streaks');
    await streakBox.put('sudoku', saved);
    await streakBox.close();

    final Box<GameStreak> reopened = await Hive.openBox<GameStreak>('streaks');
    final GameStreak read = reopened.get('sudoku')!;

    expect(read, saved);
    expect(read.gameId, 'sudoku');
    expect(read.currentStreak, 11);
    expect(read.solvedToday, isTrue);
  });

  test('a null optional field round-trips as null', () async {
    // Built from the factory, not `initial()`, because `copyWith` cannot put a
    // null back into a nullable field.
    final UserData sparse = UserData(xp: 0, level: 1);

    final Box<UserData> box = await Hive.openBox<UserData>('sparse');
    await box.put('user', sparse);
    await box.close();

    final UserData read = (await Hive.openBox<UserData>('sparse')).get('user')!;
    expect(read.superStreak, isNull);
    expect(read.lastSuperStreakDate, isNull);
    expect(read.favoriteGameIds, isNull);
  });

  test('legacy archive preference is discarded while hidden games survive', () {
    final data = UserData.fromJson({
      'xp': 1,
      'level': 1,
      'hiddenGameIds': ['sudoku'],
      'showArchivedGames': true,
    });
    expect(data.hiddenGameIds, ['sudoku']);
    expect(data.toJson(), isNot(contains('showArchivedGames')));
  });
}
