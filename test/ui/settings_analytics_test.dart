import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';
import 'package:puzzle/core/posthog.dart';
import 'package:puzzle/data/game_registry.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/settings/settings_screen.dart';
import 'package:puzzle/utils/design_system.dart';
import 'package:puzzle/widgets/deck.dart';

/// The usage switch is the only way a player can stop the analytics module, so
/// it must exist in Settings and be wired to it.
class _FakeRepository extends UserRepository {
  _FakeRepository([this.data]);

  UserData? data;

  @override
  UserData getUserData() => data ?? UserData.initial();

  @override
  Future<void> saveUserData(UserData data) async {
    this.data = data;
  }
}

Widget _app([UserRepository? repository]) => ProviderScope(
  overrides: [
    userRepositoryProvider.overrideWithValue(repository ?? _FakeRepository()),
  ],
  child: MaterialApp(
    theme: DesignSystem.lightTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const SettingsScreen(),
  ),
);

void main() {
  setUp(() async {
    // The theme and locale notifiers open their own Hive boxes.
    final Directory dir = await Directory.systemTemp.createTemp('puzzlestack');
    Hive.init(dir.path);
  });

  tearDown(() async {
    await Hive.close();
  });

  for (final platform in [
    TargetPlatform.iOS,
    TargetPlatform.macOS,
    TargetPlatform.android,
  ]) {
    testWidgets('Settings shows the expected store links on ${platform.name}', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(1200, 3200);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      final messenger = tester.binding.defaultBinaryMessenger;
      String? launchedUrl;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'launch');
        launchedUrl = call.arguments['url'] as String;
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      final donationRows = platform == TargetPlatform.android
          ? findsOneWidget
          : findsNothing;
      expect(find.text('Ko-fi'), donationRows);
      expect(find.text('GitHub Sponsors'), donationRows);

      final l10n = AppLocalizations.of(
        tester.element(find.byType(SettingsScreen)),
      )!;
      final review = find.text(l10n.leaveReview);
      await tester.ensureVisible(review);
      await tester.tap(review);
      await tester.pumpAndSettle();

      expect(
        launchedUrl,
        platform == TargetPlatform.iOS
            ? 'https://apps.apple.com/app/id6833566126?action=write-review'
            : 'https://play.google.com/store/apps/details?id=com.medhub.puzzlestack',
      );
    });
  }

  testWidgets('Settings starts with usage off and allows explicit opt-in and opt-out', (
    tester,
  ) async {
    final PostHog saved = PostHog.instance;
    PostHog.instance = PostHog(apiKey: '');
    await PostHog.instance.start(storage: MemoryPostHogStorage(), nativeVersion: '1.1.2+21');
    addTearDown(() => PostHog.instance = saved);

    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    final String label = AppLocalizations.of(
      tester.element(find.byType(SettingsScreen)),
    )!.shareUsageData;
    expect(find.text(label), findsOneWidget);

    final Finder row = find
        .ancestor(of: find.text(label), matching: find.byType(DeckCard))
        .first;
    final Finder switchFinder = find.descendant(
      of: row,
      matching: find.byType(Switch),
    );
    expect(switchFinder, findsOneWidget);
    expect(tester.widget<Switch>(switchFinder).value, isFalse);
    await tester.tap(switchFinder);
    await tester.pumpAndSettle();
    expect(PostHog.instance.consent, isTrue);
    expect(tester.widget<Switch>(switchFinder).value, isTrue);

    await tester.tap(switchFinder);
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(switchFinder).value, isFalse);
    expect(PostHog.instance.consent, isFalse);
    expect(tester.takeException(), isNull);
  });


  testWidgets('Settings says when the usage setting could not be read or saved',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final PostHog saved = PostHog.instance;
    PostHog.instance = PostHog(apiKey: '');
    await PostHog.instance.start(storage: MemoryPostHogStorage(), nativeVersion: '1.1.2+21');
    addTearDown(() => PostHog.instance = saved);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userRepositoryProvider.overrideWithValue(_FakeRepository()),
          analyticsConsentProvider.overrideWithBuild((ref, notifier) => false),
          analyticsConsentProblemProvider.overrideWithBuild(
            (ref, notifier) => true,
          ),
        ],
        child: MaterialApp(
          theme: DesignSystem.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final String message = AppLocalizations.of(
      tester.element(find.byType(SettingsScreen)),
    )!.analyticsConsentFailed;
    expect(find.text(message), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('analytics_consent_problem')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'hidden games dialog shows only release games without erasing archived prefs',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 3200);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final visibleId = allGamesMetadata.first.id;
      final otherId = allGamesMetadata[1].id;
      final repository = _FakeRepository(
        UserData.initial().copyWith(
          hiddenGameIds: [visibleId, otherId, 'n_back'],
        ),
      );
      await tester.pumpWidget(_app(repository));
      await tester.pumpAndSettle();

      final label = AppLocalizations.of(
        tester.element(find.byType(SettingsScreen)),
      )!.hiddenGames;
      expect(find.text('$label (2)'), findsOneWidget);
      await tester.tap(find.text('$label (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Hidden games'), findsOneWidget);
      expect(find.byType(ListTile), findsNWidgets(2));
      await tester.tap(find.byIcon(Icons.restore_rounded).first);
      await tester.pumpAndSettle();
      expect(find.byType(ListTile), findsOneWidget);
      expect(repository.data!.hiddenGameIds, [otherId, 'n_back']);
      await tester.tap(find.byIcon(Icons.restore_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Hidden games'), findsNothing);
      expect(repository.data!.hiddenGameIds, ['n_back']);
    },
  );

  testWidgets('archived-only hidden preference does not show a dialog row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final repository = _FakeRepository(
      UserData.initial().copyWith(hiddenGameIds: ['n_back']),
    );
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();

    final label = AppLocalizations.of(
      tester.element(find.byType(SettingsScreen)),
    )!.hiddenGames;
    expect(find.textContaining('$label ('), findsNothing);
    expect(repository.data!.hiddenGameIds, ['n_back']);
  });
}
