import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:puzzle/core/posthog.dart';
import 'package:puzzle/data/game_tiers.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/models/game_streak.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/picks/hint_ledger.dart';
import 'package:puzzle/data/picks/pick_ledger.dart';
import 'package:puzzle/data/purchase/plus_entitlement.dart';
import 'package:puzzle/data/purchase/plus_store.dart';
import 'package:puzzle/data/player_data.dart';
import 'package:puzzle/data/repositories/game_stats_repository.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/pick_providers.dart';
import 'package:puzzle/providers/player_data_providers.dart';
import 'package:puzzle/providers/plus_providers.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/settings/settings_screen.dart';
import 'package:puzzle/utils/design_system.dart';

class _FakeManager extends PlayerDataManager {
  _FakeManager({
    required super.users,
    required super.stats,
    required super.pickStore,
    required super.plusStore,
    required super.tierStore,
    required super.clearSettingsBox,
    required super.readSetting,
  });

  @override
  Future<bool> resetAll({required PostHog analytics}) async {
    final bool usersCleared = await users.resetAll();
    final bool identityReset = await analytics.resetIdentity();
    return usersCleared && identityReset;
  }
}

class _FakeUserRepository extends UserRepository {
  UserData data = UserData.initial().copyWith(
    xp: 300,
    level: 3,
    totalSolved: 9,
  );
  List<GameStreak> streaks = <GameStreak>[
    GameStreak(
      gameId: 'sudoku',
      currentStreak: 4,
      lastSolvedDate: DateTime(2026, 12, 28, 9),
      solvedToday: false,
    ),
  ];

  @override
  UserData getUserData() => data;

  @override
  Future<void> saveUserData(UserData data) async {
    this.data = data;
  }

  @override
  List<GameStreak> getAllGameStreaks() => streaks;

  @override
  Future<bool> resetAll() async {
    data = UserData.initial();
    streaks = <GameStreak>[];
    return true;
  }
}

void main() {
  test('export passes the iPad popover anchor to SharePlus', () {
    const origin = Rect.fromLTWH(512, 384, 1, 1);
    expect(exportShareParams('{}', 'data.json', origin).sharePositionOrigin, origin);
  });

  late Directory dir;
  late _FakeUserRepository users;
  late MemoryKeyValueStore pickRows;
  late MemoryKeyValueStore plusRows;
  late PostHog analytics;
  late List<({String json, String fileName})> exports;
  bool exportResult = true;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('settings-data');
    Hive.init(dir.path);
    users = _FakeUserRepository();
    pickRows = MemoryKeyValueStore(<String, Object?>{
      PickLedger.dayKey: {'day': '2026-12-29', 'used': 2},
      HintLedger.dayKey: {'day': '2026-12-29', 'used': 1},
    });
    plusRows = MemoryKeyValueStore(<String, Object?>{
      PlusStore.rowKey: PlusEntitlement.owned(
        since: DateTime(2026, 12, 1),
      ).toJson(),
    });
    exports = <({String json, String fileName})>[];
    exportResult = true;
    final PostHog saved = PostHog.instance;
    analytics = PostHog(
      apiKey: '',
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
    PostHog.instance = analytics;
    addTearDown(() => PostHog.instance = saved);
  });

  tearDown(() async {
    await Hive.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Widget app() => ProviderScope(
    overrides: [
      userRepositoryProvider.overrideWithValue(users),
      pickStoreProvider.overrideWithValue(pickRows),
      plusStoreProvider.overrideWithValue(plusRows),
      exportFileSaverProvider.overrideWithValue((String json, String name, Rect origin) async {
        expect(origin.isEmpty, isFalse);
        exports.add((json: json, fileName: name));
        return exportResult;
      }),
      playerDataManagerProvider.overrideWithValue(
        _FakeManager(
          users: users,
          stats: GameStatsRepository.instance,
          pickStore: pickRows,
          plusStore: plusRows,
          tierStore: GameTierStore(MemoryKeyValueStore()),
          clearSettingsBox: (_) async => true,
          readSetting: (_, __) => null,
        ),
      ),
    ],
    child: MaterialApp(
      theme: DesignSystem.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const SettingsScreen(),
    ),
  );

  for (final (String name, Size size) in <(String, Size)>[
    ('phone', const Size(390, 844)),
    ('tablet', const Size(900, 1600)),
    ('desktop', const Size(1280, 720)),
  ]) {
    testWidgets('the data rows render at $name size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      final Finder scrollable = find.byType(Scrollable).first;
      final Finder exportRow =
          find.byKey(const ValueKey<String>('settings_export_data'));
      final Finder resetRow =
          find.byKey(const ValueKey<String>('settings_reset_data'));
      await tester.scrollUntilVisible(exportRow, 300, scrollable: scrollable);
      expect(exportRow, findsOneWidget);
      await tester.scrollUntilVisible(resetRow, 300, scrollable: scrollable);
      expect(resetRow, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('export writes a versioned file without consent or identity',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('settings_export_data')));
    await tester.pumpAndSettle();

    expect(exports, hasLength(1));
    expect(exports.single.fileName, startsWith('puzzlestack-export-'));
    expect(exports.single.fileName, endsWith('.json'));
    final Map<String, dynamic> decoded =
        jsonDecode(exports.single.json) as Map<String, dynamic>;
    expect(decoded['format'], 'puzzlestack-export');
    expect(decoded['version'], 1);
    final Map<String, dynamic> data = decoded['data'] as Map<String, dynamic>;
    expect((data['progress'] as Map)['user']['xp'], 300);
    expect((data['plus'] as Map)['owns'], isTrue);
    expect(exports.single.json.contains('old-id'), isFalse);
    expect(exports.single.json.contains('consent'), isFalse);

    exportResult = false;
    await tester.tap(find.byKey(const ValueKey<String>('settings_export_data')));
    await tester.pumpAndSettle();
    final AppLocalizations l10n = AppLocalizations.of(
      tester.element(find.byType(SettingsScreen)),
    )!;
    expect(find.text(l10n.exportFailed), findsOneWidget);
  });

  testWidgets('reset asks first, names what goes and keeps Plus and today\'s allowances',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    final AppLocalizations l10n = AppLocalizations.of(
      tester.element(find.byType(SettingsScreen)),
    )!;

    await tester.tap(find.byKey(const ValueKey<String>('settings_reset_data')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.resetDataTitle), findsOneWidget);
    expect(find.text(l10n.resetDataBody), findsOneWidget);
    expect(l10n.resetDataBody, contains('Puzzlestack Plus and your choice about usage data stay'));

    // Cancel changes nothing.
    await tester.tap(find.byKey(const ValueKey<String>('reset_data_cancel')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.resetDataTitle), findsNothing);
    expect(users.data.xp, 300);

    await tester.tap(find.byKey(const ValueKey<String>('settings_reset_data')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('reset_data_confirm')));
    await tester.pumpAndSettle();

    expect(users.data.xp, 0, reason: 'xp after reset');
    expect(find.byKey(const ValueKey<String>('reset_data_dialog')), findsNothing);
    expect(find.text(l10n.resetDataFailed), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget, reason: 'snackbar present');
    expect(find.text(l10n.resetDataDone), findsOneWidget);
    expect(users.data.xp, 0);
    expect(users.streaks, isEmpty);
    // Plus stays.
    expect(PlusStore(plusRows).read().ownsPlus, isTrue);
    // Today's pick and hint rows are unchanged.
    final DateTime now = DateTime(2026, 12, 29);
    expect(PickLedger(pickRows, now: () => now).today().used, 2);
    expect(HintLedger(pickRows, now: () => now).today().used, 1);
    // The identity is new.
    expect(analytics.installId, 'fresh-id');
    expect(analytics.installId, isNot('old-id'));
  });
}
