import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:puzzle/core/posthog.dart';
import 'package:puzzle/data/daily/daily_five.dart';
import 'package:puzzle/data/daily/daily_solves.dart';
import 'package:puzzle/data/deal_preferences.dart';
import 'package:puzzle/data/game_tiers.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/models/game_streak.dart';
import 'package:puzzle/data/models/unfinished_completion.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/picks/hint_ledger.dart';
import 'package:puzzle/data/picks/pick_ledger.dart';
import 'package:puzzle/data/player_data.dart';
import 'package:puzzle/data/purchase/plus_entitlement.dart';
import 'package:puzzle/data/purchase/plus_store.dart';
import 'package:puzzle/data/repositories/game_stats_repository.dart';
import 'package:puzzle/data/repositories/user_repository.dart';

class _FailingClearStore extends MemoryKeyValueStore {
  _FailingClearStore();

  @override
  Future<bool> clearExcept(Set<String> keepKeys) async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late UserRepository users;
  late KeyValueStore plusRows;
  late KeyValueStore pickRows;
  late KeyValueStore statsRows;
  late GameTierStore tiers;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    dir = await Directory.systemTemp.createTemp('player-data');
    Hive.init(dir.path);
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(UserDataAdapter());
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(GameStreakAdapter());
    }
    users = UserRepository();
    await users.init();
    await GameStatsRepository.instance.init();
    plusRows = (await HiveKeyValueStore.open(PlusStore.boxName))!;
    pickRows = (await HiveKeyValueStore.open(PickLedger.boxName))!;
    statsRows = (await HiveKeyValueStore.open(GameStatsRepository.boxName))!;
    tiers = GameTierStore(statsRows);
    await Hive.openBox<dynamic>('theme_settings');
    await Hive.openBox<dynamic>('app_settings');
  });

  tearDown(() async {
    await Hive.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<PostHog> seededPostHog() async {
    final PostHog analytics = PostHog(
      apiKey: 'phc_test',
      sender: (Uri _, String _) async => true,
      newId: () => 'fresh-id',
    );
    await analytics.start(
      platform: 'android',
      storage: MemoryPostHogStorage(<String, String>{
        'posthog.consent': 'true',
        'posthog.install_id': 'old-id',
      }),
      nativeVersion: '1.1.0+17',
    );
    return analytics;
  }

  test('export has the versioned format and leaves out consent and id',
      () async {
    final DateTime now = DateTime(2026, 12, 29, 10);
    await users.saveUserData(
      UserData.initial().copyWith(
        xp: 300,
        level: 3,
        totalSolved: 9,
        favoriteGameIds: ['sudoku'],
      ),
    );
    await users.saveGameStreak(
      GameStreak(
        gameId: 'sudoku',
        currentStreak: 4,
        lastSolvedDate: DateTime(2026, 12, 28, 9),
        solvedToday: false,
      ),
    );
    await GameStatsRepository.instance.record(
      'sudoku',
      const Duration(seconds: 12),
    );
    await GameStatsRepository.instance.markSeen('sudoku');
    await tiers.remember('cube', 'hard');
    await pickRows.write(PickLedger.dayKey, {'day': '2026-12-29', 'used': 2});
    await pickRows.write(HintLedger.dayKey, {'day': '2026-12-29', 'used': 1});
    await pickRows.write(
      PickLedger.openedKey,
      <String>['sudoku', 'akari'],
    );
    await pickRows.write(
      'feed.seed_history',
      <String, dynamic>{'sudoku': []},
    );
    await pickRows.write(
      DailySolveLedger.rowKey,
      {'day': '2026-12-29', 'count': 3},
    );
    await pickRows.write(
      DailyFiveStore.storageKey,
      <String, dynamic>{
        '2026-12-29': DailyFiveProgress(
          dayKey: '2026-12-29',
          timesMs: {0: 5000},
          hand: const ['sudoku', 'find_word', 'akari', 'color_match', 'cube'],
        ).toJson(),
      },
    );
    await pickRows.write(
      DealPreferencesStore.storageKey,
      const DealPreferences(onboardingCompleted: true).toJson(),
    );
    await PlusStore(plusRows).write(
      PlusEntitlement.owned(since: DateTime(2026, 12, 1)),
    );
    await Hive.box<dynamic>('theme_settings').put('theme_mode', 'dark');
    await Hive.box<dynamic>('app_settings').put('locale_code', 'pt');
    await users.saveUnfinishedCompletions(<UnfinishedCompletion>[
      UnfinishedCompletion(
        gameId: 'cube',
        xpAmount: 20,
        assisted: false,
        elapsed: const Duration(seconds: 9),
        at: now,
      ),
    ]);
    final PostHog analytics = await seededPostHog();

    final PlayerDataManager manager = PlayerDataManager(
      users: users,
      stats: GameStatsRepository.instance,
      pickStore: pickRows,
      plusStore: plusRows,
      tierStore: tiers,
      now: () => now,
    );
    final Map<String, Object?> exported = manager.buildExport();
    final String json = manager.buildExportJson();

    expect(exported['format'], PlayerDataManager.exportFormat);
    expect(exported['version'], PlayerDataManager.exportVersion);
    expect(exported['exportedAt'], now.toUtc().toIso8601String());
    final Map<String, dynamic> data =
        exported['data'] as Map<String, dynamic>;
    final Map<String, dynamic> progress =
        data['progress'] as Map<String, dynamic>;
    expect((progress['user'] as Map)['xp'], 300);
    expect((progress['streaks'] as Map)['sudoku'], isNotNull);
    expect((progress['stats'] as Map)['sudoku'], isNotNull);
    expect(progress['seenGames'], ['sudoku']);
    expect(((progress['unfinished'] as List).single as Map)['game'], 'cube');
    expect((progress['tiers'] as Map)['cube'], 'hard');
    expect(data['dailyFive'], isNotNull);
    expect((data['picks'] as Map)['day'], isNotNull);
    expect((data['picks'] as Map)['seedHistory'], isNotNull);
    expect(data['dealPreferences'], isNotNull);
    expect((data['settings'] as Map)['theme'], 'dark');
    expect((data['settings'] as Map)['locale'], 'pt');
    expect((data['plus'] as Map)['owns'], isTrue);
    // Consent and the statistics identity never enter the export.
    expect(json.contains('old-id'), isFalse);
    expect(json.contains('posthog.consent'), isFalse);
    expect(json.contains('install_id'), isFalse);
    expect(json.contains('consent'), isFalse);
    expect(analytics.installId, 'old-id');
  });

  test('export tolerates corrupt theme and locale settings', () async {
    await Hive.box<dynamic>('theme_settings').put('theme_mode', 42);
    await Hive.box<dynamic>('app_settings').put('locale_code', <int>[1]);
    final PostHog analytics = await seededPostHog();
    final PlayerDataManager manager = PlayerDataManager(
      users: users,
      stats: GameStatsRepository.instance,
      pickStore: pickRows,
      plusStore: plusRows,
      tierStore: tiers,
    );
    final Map<String, Object?> exported = manager.buildExport();
    final Map<String, dynamic> settings =
        (exported['data'] as Map)['settings'] as Map<String, dynamic>;
    expect(settings['theme'], 'system');
    expect(settings['locale'], isNull);
    expect(analytics.consent, isTrue);
  });

  test('reset keeps an explicit analytics off and mints no new identity',
      () async {
    final PostHog analytics = PostHog(
      apiKey: 'phc_test',
      sender: (Uri _, String _) async => true,
      newId: () => 'fresh-id',
    );
    await analytics.start(
      platform: 'android',
      storage: MemoryPostHogStorage(<String, String>{
        'posthog.consent': 'false',
      }),
      nativeVersion: '1.1.0+17',
    );
    expect(analytics.consent, isFalse);
    final PlayerDataManager manager = PlayerDataManager(
      users: users,
      stats: GameStatsRepository.instance,
      pickStore: pickRows,
      plusStore: plusRows,
      tierStore: tiers,
    );
    expect(await manager.resetAll(analytics: analytics), isTrue);
    expect(analytics.consent, isFalse);
    expect(analytics.installId, isEmpty);
    expect(analytics.consentProblem, isFalse);
  });

  test('reset clears everything but Plus and today\'s pick and hint rows',
      () async {
    final DateTime now = DateTime(2026, 12, 29, 10);
    await users.saveUserData(
      UserData.initial().copyWith(
        xp: 300,
        level: 3,
        totalSolved: 9,
        favoriteGameIds: ['sudoku'],
      ),
    );
    await users.saveGameStreak(
      GameStreak(
        gameId: 'sudoku',
        currentStreak: 4,
        lastSolvedDate: DateTime(2026, 12, 28, 9),
        solvedToday: false,
      ),
    );
    await GameStatsRepository.instance.record(
      'sudoku',
      const Duration(seconds: 12),
    );
    await GameStatsRepository.instance.markSeen('sudoku');
    await tiers.remember('cube', 'hard');
    await pickRows.write(PickLedger.dayKey, {'day': '2026-12-29', 'used': 2});
    await pickRows.write(HintLedger.dayKey, {'day': '2026-12-29', 'used': 1});
    await pickRows.write(PickLedger.openedKey, <String>['sudoku']);
    await pickRows.write(
      DailySolveLedger.rowKey,
      {'day': '2026-12-29', 'count': 3},
    );
    await pickRows.write(
      DailyFiveStore.storageKey,
      <String, dynamic>{
        '2026-12-29': DailyFiveProgress(
          dayKey: '2026-12-29',
          timesMs: {0: 5000},
        ).toJson(),
      },
    );
    await pickRows.write(
      DealPreferencesStore.storageKey,
      const DealPreferences(onboardingCompleted: true).toJson(),
    );
    final PlusEntitlement owned = PlusEntitlement.owned(
      since: DateTime(2026, 12, 1),
    );
    await PlusStore(plusRows).write(owned);
    await Hive.box<dynamic>('theme_settings').put('theme_mode', 'dark');
    await Hive.box<dynamic>('app_settings').put('locale_code', 'pt');
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('reviews/prompt-state-v1', '{"weight":2}');
    final PostHog analytics = await seededPostHog();

    final PlayerDataManager manager = PlayerDataManager(
      users: users,
      stats: GameStatsRepository.instance,
      pickStore: pickRows,
      plusStore: plusRows,
      tierStore: tiers,
      now: () => now,
    );
    expect(await manager.resetAll(analytics: analytics), isTrue);
    expect(prefs.getString('reviews/prompt-state-v1'), isNull);

    // Plus is kept exactly.
    expect(PlusStore(plusRows).read(), owned);
    expect(PlusStore(plusRows).read().ownsPlus, isTrue);

    // Progress, streaks, statistics, saved games and Daily Five are gone.
    expect(users.getUserData().xp, 0);
    expect(users.getUserData().totalSolved, 0);
    expect(users.getAllGameStreaks(), isEmpty);
    expect(GameStatsRepository.instance.stats, isEmpty);
    expect(GameStatsRepository.instance.playedGameIds, isEmpty);
    expect(tiers.tierFor('cube'), isNull);
    expect(pickRows.read(DailyFiveStore.storageKey), isNull);
    expect(pickRows.read(DealPreferencesStore.storageKey), isNull);
    expect(pickRows.read(PickLedger.openedKey), isNull);
    expect(pickRows.read(DailySolveLedger.rowKey), isNull);

    // Settings are reset.
    expect(Hive.box<dynamic>('theme_settings').get('theme_mode'), isNull);
    expect(Hive.box<dynamic>('app_settings').get('locale_code'), isNull);

    // Consent and identity restart fresh.
    expect(analytics.consent, isTrue);
    expect(analytics.installId, 'fresh-id');
    expect(analytics.installId, isNot('old-id'));

    // Today's free picks and hints are not handed out again.
    final PickLedger picks = PickLedger(pickRows, now: () => now);
    final HintLedger hints = HintLedger(pickRows, now: () => now);
    expect(picks.today().used, 2);
    expect(hints.today().used, 1);
  });

  test('a failed clear reports failure instead of claiming reset', () async {
    final PostHog analytics = await seededPostHog();
    final _FailingClearStore failing = _FailingClearStore();
    final PlusEntitlement owned = PlusEntitlement.owned(
      since: DateTime(2026, 12, 1),
    );
    await PlusStore(plusRows).write(owned);
    final PlayerDataManager manager = PlayerDataManager(
      users: users,
      stats: GameStatsRepository.instance,
      pickStore: failing,
      plusStore: plusRows,
      tierStore: tiers,
    );
    expect(await manager.resetAll(analytics: analytics), isFalse);
    expect(PlusStore(plusRows).read(), owned);
  });

  test('the export format is documented and versioned', () {
    final String doc = File('docs/EXPORT_FORMAT.md').readAsStringSync();
    expect(File('docs/README.md').readAsStringSync(), contains('EXPORT_FORMAT.md'));
    expect(doc, contains(PlayerDataManager.exportFormat));
    expect(doc, contains('version'));
    expect(doc, contains('"version": ${PlayerDataManager.exportVersion}'));
    // Round-trip the documented sample envelope keys.
    final Map<String, dynamic> sample = jsonDecode(
      '{"format":"${PlayerDataManager.exportFormat}",'
      '"version":${PlayerDataManager.exportVersion}}',
    ) as Map<String, dynamic>;
    expect(sample['format'], 'puzzlestack-export');
    expect(sample['version'], 1);
  });

  test('the Android backup moves everything to a new phone', () {
    // Progress, streaks, Plus and the usage data choice all move today. Leaving
    // the preferences file out would turn usage data back on for a player who
    // turned it off, so no file may be excluded.
    final String manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, isNot(contains('allowBackup="false"')));
    expect(manifest, isNot(contains('fullBackupContent')));
    expect(manifest, isNot(contains('dataExtractionRules')));
  });

  test('reset deletes the damaged copies but never those of Plus', () async {
    for (final String box in <String>[
      'user_data', 'game_streaks', 'app_meta', 'game_stats', //
      'picks', 'theme_settings', 'app_settings', 'plus',
    ]) {
      await File('${dir.path}/$box.hive.damaged-1').writeAsString('old');
    }
    final PlayerDataManager manager = PlayerDataManager(
      users: users,
      stats: GameStatsRepository.instance,
      pickStore: pickRows,
      plusStore: plusRows,
      tierStore: tiers,
    );
    expect(await manager.resetAll(analytics: await seededPostHog()), isTrue);
    expect(
      <String>[
        for (final FileSystemEntity f in dir.listSync())
          if (f.path.contains('.damaged-')) f.uri.pathSegments.last,
      ],
      ['plus.hive.damaged-1'],
    );
  });

  test('release and privacy docs do not describe removed analytics', () {
    final String release = File('RELEASE.md').readAsStringSync();
    final String privacyMd = File('PRIVACY.md').readAsStringSync();
    final String privacyHtml = File('docs/privacy.html').readAsStringSync();
    expect(release, isNot(contains('duration_ms')));
    expect(release, isNot(contains('settings_analytics_opt_out')));
    expect(release.toLowerCase(), isNot(contains('nickname')));
    for (final String copy in <String>[privacyMd, privacyHtml]) {
      expect(copy, isNot(contains('switch being turned off')));
      expect(copy, isNot(contains('exact length in milliseconds')));
    }
    expect(
      File('lib/core/posthog.dart').readAsStringSync(),
      isNot(contains('duration_ms')),
    );
  });

  test('privacy copy matches the app: no nickname, reset is named', () {
    final String md = File('PRIVACY.md').readAsStringSync();
    final String html = File('docs/privacy.html').readAsStringSync();
    for (final String copy in <String>[md, html]) {
      expect(copy.toLowerCase(), isNot(contains('nickname')));
      expect(copy, isNot(contains('no delete button')));
      expect(copy, contains('Reset all data'));
      expect(copy, contains('Export data'));
      // The phone's backup is a copy outside the device, so neither claim holds.
      expect(copy, isNot(contains('never leaves your device')));
      expect(copy, isNot(contains('retained anywhere else')));
      expect(copy, contains('iCloud'));
    }
  });
}
