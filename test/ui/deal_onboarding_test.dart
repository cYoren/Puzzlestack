import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:puzzle/data/deal_preferences.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/game_stats_repository.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/pick_providers.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/feed/deal_order.dart';
import 'package:puzzle/ui/features/feed/deal_tuner_card.dart';
import 'package:puzzle/ui/features/feed/feed_screen.dart';
import 'package:puzzle/ui/features/settings/settings_screen.dart';
import 'package:puzzle/utils/design_system.dart';

class _FakeUserRepository extends UserRepository {
  _FakeUserRepository([this.data]);

  UserData? data;

  @override
  UserData getUserData() => data ?? UserData.initial();

  @override
  Future<void> saveUserData(UserData data) async {
    this.data = data;
  }
}

MemoryKeyValueStore _storeWith([DealPreferences? prefs]) {
  return MemoryKeyValueStore(<String, Object?>{
    if (prefs != null) DealPreferencesStore.storageKey: prefs.toJson(),
  });
}

DealPreferences _readPrefs(MemoryKeyValueStore store) =>
    DealPreferencesStore(store).read();

Widget _app({
  required Widget home,
  required MemoryKeyValueStore store,
  UserRepository? repository,
  ThemeMode themeMode = ThemeMode.light,
  Locale? locale,
}) {
  return ProviderScope(
    overrides: [
      pickStoreProvider.overrideWithValue(store),
      userRepositoryProvider.overrideWithValue(
        repository ?? _FakeUserRepository(),
      ),
    ],
    child: MaterialApp(
      locale: locale,
      theme: DesignSystem.lightTheme,
      darkTheme: DesignSystem.darkTheme,
      themeMode: themeMode,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
}

class _LocaleHost extends StatefulWidget {
  const _LocaleHost({required this.store, required this.repository});

  final MemoryKeyValueStore store;
  final UserRepository repository;

  @override
  State<_LocaleHost> createState() => _LocaleHostState();
}

class _LocaleHostState extends State<_LocaleHost> {
  Locale _locale = const Locale('en');

  void setLocale(Locale locale) => setState(() => _locale = locale);

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        pickStoreProvider.overrideWithValue(widget.store),
        userRepositoryProvider.overrideWithValue(widget.repository),
      ],
      child: MaterialApp(
        locale: _locale,
        theme: DesignSystem.lightTheme,
        darkTheme: DesignSystem.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const FeedScreen(),
      ),
    );
  }
}

void _sizeTo(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 100));
}

const ValueKey<String> _mathTasteKey = ValueKey<String>('deal_taste_math');
const ValueKey<String> _wordTasteKey = ValueKey<String>('deal_taste_word');
const ValueKey<String> _challengingKey = ValueKey<String>(
  'deal_difficulty_challenging',
);
const ValueKey<String> _startKey = ValueKey<String>('deal_onboarding_start');
const ValueKey<String> _skipKey = ValueKey<String>('deal_onboarding_skip');
const ValueKey<String> _saveKey = ValueKey<String>('deal_preferences_save');
const ValueKey<String> _resetKey = ValueKey<String>('deal_reset_learned');

void main() {
  setUp(() async {
    final Directory dir = await Directory.systemTemp.createTemp(
      'puzzlestack_deal',
    );
    Hive.init(dir.path);
  });

  tearDown(() async {
    await Hive.close();
  });

  testWidgets('narrow hint cards keep both groups of actions reachable', (
    tester,
  ) async {
    _sizeTo(tester, const Size(280, 740));
    await tester.pumpWidget(
      _app(
        home: const FeedScreen(startGameId: 'futoshiki'),
        store: _storeWith(const DealPreferences(onboardingCompleted: true)),
      ),
    );
    await tester.pump();
    final hint = tester.getRect(find.byTooltip('Hint'));
    final hide = tester.getRect(find.byTooltip('Hide from the deal'));
    expect(hide.top, greaterThanOrEqualTo(hint.bottom));
    expect(hide.right, lessThanOrEqualTo(280));
    expect(hide.size, const Size(44, 44));
    expect(tester.takeException(), isNull);
    await _teardown(tester);
  });

  testWidgets('the opening goal wraps on a narrow phone', (tester) async {
    _sizeTo(tester, const Size(360, 740));
    await tester.pumpWidget(
      _app(
        home: const FeedScreen(startGameId: 'water_sort'),
        store: _storeWith(),
      ),
    );
    await tester.pump();
    final goal = find.byKey(const ValueKey('feed_goal_water_sort'));
    expect(tester.widget<Text>(goal).maxLines, 2);
    expect(tester.getSize(goal).height, greaterThan(20));
    await _teardown(tester);
  });

  testWidgets('Hide replaces the current card and Undo restores eligibility', (
    tester,
  ) async {
    _sizeTo(tester, const Size(360, 740));
    final repository = _FakeUserRepository();
    final store = _storeWith(const DealPreferences(onboardingCompleted: true));
    await tester.pumpWidget(
      _app(
        home: const FeedScreen(startGameId: 'water_sort'),
        store: store,
        repository: repository,
      ),
    );
    await tester.pump();
    final water = find.byKey(const ValueKey('feed_goal_water_sort'));
    expect(water, findsOneWidget);
    await tester.tap(find.byTooltip('Hide from the deal'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(water, findsNothing);
    expect(repository.data!.hiddenGameIds, contains('water_sort'));
    expect(find.text(' / ${deckIds.length - 1}'), findsOneWidget);
    expect(_readPrefs(store).quickSkips, isEmpty);
    final undo = AppLocalizations.of(
      tester.element(find.byType(FeedScreen)),
    )!.undo;
    expect(
      tester.getBottomLeft(find.byType(SnackBarAction)).dy,
      lessThan(tester.getTopLeft(find.text("NEXT")).dy),
    );
    await tester.tap(find.text(undo));
    await tester.pump();
    expect(repository.data!.hiddenGameIds, isEmpty);
    expect(find.text(' / ${deckIds.length}'), findsOneWidget);
    expect(water, findsNothing);
    await _teardown(tester);
  });

  testWidgets('restoring a game hidden before launch updates the live deck', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 800));
    final repository = _FakeUserRepository(
      UserData.initial().copyWith(hiddenGameIds: ['sudoku']),
    );
    await tester.pumpWidget(
      _app(
        home: const FeedScreen(),
        store: _storeWith(),
        repository: repository,
      ),
    );
    await tester.pump();
    expect(find.text(' / ${deckIds.length - 1}'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FeedScreen)),
      listen: false,
    );
    final notifier = container.read(userDataProvider.notifier);
    notifier.setGameHidden('sudoku', value: false);
    notifier.setGameHidden('sudoku', value: false);
    await tester.pump();
    expect(find.text(' / ${deckIds.length}'), findsOneWidget);
    expect(repository.data!.hiddenGameIds, isEmpty);
    await _teardown(tester);
  });

  testWidgets('fresh install shows DealTunerCard on the Deal', (tester) async {
    _sizeTo(tester, const Size(400, 800));
    await tester.pumpWidget(
      _app(home: const FeedScreen(), store: _storeWith()),
    );
    await tester.pump();

    expect(find.byType(DealTunerCard), findsOneWidget);
    expect(find.text('What pulls you in?'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('deal_taste_logic')),
      findsOneWidget,
    );
    expect(find.byKey(_wordTasteKey), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('deal_taste_spatial')),
      findsOneWidget,
    );
    expect(find.byKey(_mathTasteKey), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('deal_taste_quick')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await _teardown(tester);
  });

  testWidgets('onboarding hides when onboardingCompleted is true', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 800));
    await tester.pumpWidget(
      _app(
        home: const FeedScreen(),
        store: _storeWith(const DealPreferences(onboardingCompleted: true)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(DealTunerCard), findsNothing);
    expect(find.text('What pulls you in?'), findsNothing);
    expect(find.byKey(const ValueKey('card_0_water_sort_0')), findsOneWidget);
    await _teardown(tester);
  });

  testWidgets('onboarding hides when startGameId is set', (tester) async {
    _sizeTo(tester, const Size(400, 800));
    final MemoryKeyValueStore store = _storeWith();
    await tester.pumpWidget(
      _app(
        home: const FeedScreen(startGameId: 'futoshiki'),
        store: store,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(DealTunerCard), findsNothing);
    expect(find.byKey(const ValueKey('card_0_futoshiki_0')), findsOneWidget);
    expect(_readPrefs(store).onboardingCompleted, isFalse);
    await _teardown(tester);
  });

  testWidgets('returning players with totalSolved auto-skip onboarding', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 800));
    final MemoryKeyValueStore store = _storeWith();
    final repository = _FakeUserRepository(
      UserData.initial().copyWith(totalSolved: 3),
    );
    await tester.pumpWidget(
      _app(home: const FeedScreen(), store: store, repository: repository),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(DealTunerCard), findsNothing);
    expect(_readPrefs(store).onboardingCompleted, isTrue);
    await _teardown(tester);
  });

  testWidgets('picking Numbers and Challenging deals 2048 first and persists', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 800));
    final MemoryKeyValueStore store = _storeWith();
    await tester.pumpWidget(_app(home: const FeedScreen(), store: store));
    await tester.pump();
    expect(find.byType(DealTunerCard), findsOneWidget);

    await tester.tap(find.byKey(_mathTasteKey));
    await tester.pump();
    await tester.tap(find.byKey(_challengingKey));
    await tester.pump();
    expect(find.text('Starts sharper and steps up fast.'), findsOneWidget);

    await tester.tap(find.byKey(_startKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(DealTunerCard), findsNothing);
    final DealPreferences prefs = _readPrefs(store);
    expect(prefs.onboardingCompleted, isTrue);
    expect(prefs.preferredTastes, <PuzzleTaste>{PuzzleTaste.math});
    expect(prefs.difficulty, DifficultyPreference.challenging);
    expect(find.byKey(const ValueKey('card_0_game_2048_0')), findsOneWidget);

    await _teardown(tester);

    await tester.pumpWidget(_app(home: const FeedScreen(), store: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(DealTunerCard), findsNothing);
    expect(find.byKey(const ValueKey('card_0_game_2048_0')), findsOneWidget);
    await _teardown(tester);
  });

  testWidgets('Skip completes onboarding and deals Water Sort first', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 800));
    final MemoryKeyValueStore store = _storeWith();
    await tester.pumpWidget(_app(home: const FeedScreen(), store: store));
    await tester.pump();

    await tester.tap(find.byKey(_skipKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(DealTunerCard), findsNothing);
    final DealPreferences prefs = _readPrefs(store);
    expect(prefs.onboardingCompleted, isTrue);
    expect(prefs.preferredTastes, isEmpty);
    expect(prefs.difficulty, DifficultyPreference.balanced);
    expect(find.byKey(const ValueKey('card_0_water_sort_0')), findsOneWidget);
    await _teardown(tester);
  });

  testWidgets('swiping up deals card 001 and keeps tapped tastes', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 900));
    final MemoryKeyValueStore store = _storeWith();
    await tester.pumpWidget(_app(home: const FeedScreen(), store: store));
    await tester.pump();

    await tester.tap(find.byKey(_mathTasteKey));
    await tester.pump();

    await tester.drag(find.byType(DealTunerCard), const Offset(0, -300));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(DealTunerCard), findsNothing);
    final DealPreferences prefs = _readPrefs(store);
    expect(prefs.onboardingCompleted, isTrue);
    expect(prefs.preferredTastes, <PuzzleTaste>{PuzzleTaste.math});
    expect(find.byKey(const ValueKey('card_0_game_2048_0')), findsOneWidget);
    await _teardown(tester);
  });

  testWidgets('non-English onboarding omits the Words taste tile', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 800));
    await tester.pumpWidget(
      _app(
        home: const FeedScreen(),
        store: _storeWith(),
        locale: const Locale('pt'),
      ),
    );
    await tester.pump();

    expect(find.byType(DealTunerCard), findsOneWidget);
    expect(find.byKey(_wordTasteKey), findsNothing);
    expect(find.text('Words'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('deal_taste_logic')),
      findsOneWidget,
    );
    expect(find.byKey(_mathTasteKey), findsOneWidget);
    await _teardown(tester);
  });

  testWidgets('Less like this toggles dislike and clears Like both ways', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 800));
    final MemoryKeyValueStore store = _storeWith();
    final repository = _FakeUserRepository(
      UserData.initial().copyWith(favoriteGameIds: <String>['futoshiki']),
    );
    await tester.pumpWidget(
      _app(
        home: const FeedScreen(startGameId: 'futoshiki'),
        store: store,
        repository: repository,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    const ValueKey<String> dislikeKey = ValueKey<String>(
      'feed_dislike_futoshiki',
    );
    expect(find.byKey(dislikeKey), findsOneWidget);

    await tester.tap(find.byKey(dislikeKey));
    await tester.pump();
    expect(_readPrefs(store).dislikedGameIds, contains('futoshiki'));
    expect(
      repository.data!.favoriteGameIds ?? const <String>[],
      isNot(contains('futoshiki')),
    );
    expect(find.byTooltip('Undo less like this'), findsOneWidget);

    await tester.tap(find.byKey(dislikeKey));
    await tester.pump();
    expect(_readPrefs(store).dislikedGameIds, isEmpty);

    await tester.tap(find.byKey(dislikeKey));
    await tester.pump();
    expect(_readPrefs(store).dislikedGameIds, contains('futoshiki'));

    final Finder likeFinder = find.byTooltip('Add to favourites');
    expect(likeFinder, findsOneWidget);
    await tester.tap(likeFinder);
    await tester.pump();
    expect(_readPrefs(store).dislikedGameIds, isEmpty);
    expect(
      repository.data!.favoriteGameIds ?? const <String>[],
      contains('futoshiki'),
    );
    await _teardown(tester);
  });

  const List<Size> sizes = <Size>[
    Size(320, 640),
    Size(360, 740),
    Size(400, 800),
    Size(800, 1024),
    Size(1280, 800),
  ];

  for (final Size size in sizes) {
    for (final ThemeMode themeMode in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      final String dims =
          '${size.width.toInt()}x${size.height.toInt()} in ${themeMode.name}';

      testWidgets('DealTunerCard renders cleanly at $dims', (tester) async {
        _sizeTo(tester, size);
        await tester.pumpWidget(
          _app(
            home: const FeedScreen(),
            store: _storeWith(),
            themeMode: themeMode,
          ),
        );
        await tester.pump();

        expect(find.byType(DealTunerCard), findsOneWidget);
        expect(tester.takeException(), isNull);
        await _teardown(tester);
      });

      testWidgets('FeedScreen futoshiki footer renders cleanly at $dims', (
        tester,
      ) async {
        _sizeTo(tester, size);
        await tester.pumpWidget(
          _app(
            home: const FeedScreen(startGameId: 'futoshiki'),
            store: _storeWith(const DealPreferences(onboardingCompleted: true)),
            themeMode: themeMode,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.byKey(const ValueKey<String>('feed_dislike_futoshiki')),
          findsOneWidget,
        );
        for (final action in [
          find.byTooltip('Add to favourites'),
          find.byTooltip('Less like this'),
          find.byTooltip('Hide from the deal'),
        ]) {
          final target = tester.getSize(action);
          expect(target.width, greaterThanOrEqualTo(44));
          expect(target.height, greaterThanOrEqualTo(44));
        }
        final next = find.byIcon(Icons.keyboard_arrow_down_rounded);
        expect(
          tester.getCenter(next).dy,
          lessThan(tester.getTopLeft(find.byTooltip('Less like this')).dy),
        );
        expect(tester.takeException(), isNull);
        await _teardown(tester);
      });

      testWidgets('Settings sheet renders cleanly at $dims', (tester) async {
        _sizeTo(tester, size);
        final MemoryKeyValueStore store = _storeWith(
          const DealPreferences(
            onboardingCompleted: true,
            dislikedGameIds: <String>{'water_sort'},
            quickSkips: <String, int>{'sudoku': 2},
          ),
        );
        await tester.pumpWidget(
          _app(
            home: const SettingsScreen(),
            store: store,
            themeMode: themeMode,
          ),
        );
        await tester.pumpAndSettle();

        final Finder row = find.byKey(
          const ValueKey<String>('settings_deal_preferences'),
        );
        await tester.scrollUntilVisible(
          row,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(row, findsOneWidget);
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pumpAndSettle();

        expect(find.text('DEAL PREFERENCES'), findsOneWidget);
        expect(find.byKey(_resetKey), findsOneWidget);

        final Finder math = find.byKey(_mathTasteKey);
        await tester.ensureVisible(math);
        await tester.pumpAndSettle();
        await tester.tap(math);
        await tester.pump();

        final Finder challenging = find.byKey(_challengingKey);
        await tester.ensureVisible(challenging);
        await tester.pumpAndSettle();
        await tester.tap(challenging);
        await tester.pump();

        expect(tester.takeException(), isNull);
        await _teardown(tester);
      });
    }
  }

  testWidgets(
    'Settings deal preferences sheet saves choices and resets learned signals',
    (tester) async {
      _sizeTo(tester, const Size(400, 800));
      final MemoryKeyValueStore store = _storeWith(
        const DealPreferences(
          onboardingCompleted: true,
          dislikedGameIds: <String>{'water_sort'},
          quickSkips: <String, int>{'sudoku': 2},
        ),
      );
      await tester.pumpWidget(_app(home: const SettingsScreen(), store: store));
      await tester.pumpAndSettle();

      final Finder row = find.byKey(
        const ValueKey<String>('settings_deal_preferences'),
      );
      await tester.scrollUntilVisible(
        row,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(find.text('DEAL PREFERENCES'), findsOneWidget);
      expect(find.byKey(_resetKey), findsOneWidget);

      await tester.tap(find.byKey(_mathTasteKey));
      await tester.pump();
      await tester.tap(find.byKey(_challengingKey));
      await tester.pump();
      expect(find.text('Starts sharper and steps up fast.'), findsOneWidget);

      final Finder reset = find.byKey(_resetKey);
      await tester.ensureVisible(reset);
      await tester.pumpAndSettle();
      await tester.tap(reset);
      await tester.pump();

      expect(find.text('Reset learned tuning (staged)'), findsOneWidget);
      final DealPreferences afterStage = _readPrefs(store);
      expect(afterStage.dislikedGameIds, contains('water_sort'));
      expect(afterStage.quickSkips, containsPair('sudoku', 2));

      final Finder save = find.byKey(_saveKey);
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(find.text('DEAL PREFERENCES'), findsNothing);
      final DealPreferences saved = _readPrefs(store);
      expect(saved.onboardingCompleted, isTrue);
      expect(saved.preferredTastes, <PuzzleTaste>{PuzzleTaste.math});
      expect(saved.difficulty, DifficultyPreference.challenging);
      expect(saved.dislikedGameIds, isEmpty);
      expect(saved.quickSkips, isEmpty);

      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      expect(find.text('Challenging \u00b7 Numbers'), findsOneWidget);
      await _teardown(tester);
    },
  );

  testWidgets('tuned first ten survive recordCardSeen after a normal swipe', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 800));
    final MemoryKeyValueStore store = _storeWith();
    await tester.pumpWidget(_app(home: const FeedScreen(), store: store));
    await tester.pump();

    await tester.tap(find.byKey(_mathTasteKey));
    await tester.pump();
    await tester.tap(find.byKey(_startKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final List<String> expected = firstTenFor(
      const DealHistory(
        preferredTastes: <PuzzleTaste>{PuzzleTaste.math},
        localeCode: 'en',
      ),
    );
    expect(expected.first, 'game_2048');
    expect(find.byKey(const ValueKey('card_0_game_2048_0')), findsOneWidget);

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 5200));
    });

    final Finder header0 = find.byKey(
      const ValueKey<String>('feed_card_header_0'),
    );
    await tester.drag(header0, const Offset(0, -140));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const ValueKey('card_1_find_word_0')), findsOneWidget);
    expect(find.byKey(ValueKey('card_1_${expected[1]}_0')), findsOneWidget);

    for (int i = 2; i < 5; i++) {
      await tester.tap(find.text('NEXT'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byKey(ValueKey('card_${i}_${expected[i]}_0')),
        findsOneWidget,
        reason: 'card $i should stay ${expected[i]} in the tuned first ten',
      );
    }
    await _teardown(tester);
  });

  testWidgets(
    'staged reset learned tuning is discarded on Cancel and applied on Save',
    (tester) async {
      _sizeTo(tester, const Size(400, 800));
      final MemoryKeyValueStore store = _storeWith(
        const DealPreferences(
          onboardingCompleted: true,
          dislikedGameIds: <String>{'water_sort'},
          quickSkips: <String, int>{'sudoku': 2},
        ),
      );
      await tester.pumpWidget(_app(home: const SettingsScreen(), store: store));
      await tester.pumpAndSettle();

      Future<void> openSheet({required bool scroll}) async {
        final Finder row = find.byKey(
          const ValueKey<String>('settings_deal_preferences'),
        );
        if (scroll) {
          await tester.scrollUntilVisible(
            row,
            160,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(find.text('DEAL PREFERENCES'), findsOneWidget);
      }

      await openSheet(scroll: true);
      final Finder reset = find.byKey(_resetKey);
      await tester.ensureVisible(reset);
      await tester.pumpAndSettle();
      await tester.tap(reset);
      await tester.pump();
      expect(find.text('Reset learned tuning (staged)'), findsOneWidget);

      final DealPreferences staged = _readPrefs(store);
      expect(staged.dislikedGameIds, contains('water_sort'));
      expect(staged.quickSkips, containsPair('sudoku', 2));

      final Finder cancel = find.byKey(
        const ValueKey<String>('deal_preferences_cancel'),
      );
      await tester.ensureVisible(cancel);
      await tester.pumpAndSettle();
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(find.text('DEAL PREFERENCES'), findsNothing);

      final DealPreferences cancelled = _readPrefs(store);
      expect(cancelled.dislikedGameIds, contains('water_sort'));
      expect(cancelled.quickSkips, containsPair('sudoku', 2));

      await openSheet(scroll: false);
      final Finder resetAgain = find.byKey(_resetKey);
      await tester.ensureVisible(resetAgain);
      await tester.pumpAndSettle();
      await tester.tap(resetAgain);
      await tester.pump();
      expect(find.text('Reset learned tuning (staged)'), findsOneWidget);

      final Finder save = find.byKey(_saveKey);
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('DEAL PREFERENCES'), findsNothing);

      final DealPreferences saved = _readPrefs(store);
      expect(saved.dislikedGameIds, isEmpty);
      expect(saved.quickSkips, isEmpty);
      await _teardown(tester);
    },
  );

  testWidgets('switching locale drops a selected Words taste before confirm', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 800));
    final MemoryKeyValueStore store = _storeWith();
    final _FakeUserRepository repository = _FakeUserRepository();
    await tester.pumpWidget(_LocaleHost(store: store, repository: repository));
    await tester.pump();
    expect(find.byType(DealTunerCard), findsOneWidget);

    await tester.tap(find.byKey(_wordTasteKey));
    await tester.pump();
    expect(find.text('Words'), findsOneWidget);

    final _LocaleHostState host = tester.state(find.byType(_LocaleHost));
    host.setLocale(const Locale('pt'));
    await tester.pumpAndSettle();

    expect(find.byType(DealTunerCard), findsOneWidget);
    expect(find.byKey(_wordTasteKey), findsNothing);

    await tester.tap(find.byKey(_startKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final DealPreferences prefs = _readPrefs(store);
    expect(prefs.preferredTastes, isNot(contains(PuzzleTaste.word)));
    expect(prefs.preferredTastes, isEmpty);
    await _teardown(tester);
  });

  testWidgets(
    'returning players with seen-only stats history auto-skip onboarding',
    (tester) async {
      _sizeTo(tester, const Size(400, 800));
      await tester.runAsync(() async {
        await GameStatsRepository.instance.init();
        await GameStatsRepository.instance.markSeen('water_sort');
      });
      final MemoryKeyValueStore store = _storeWith();
      await tester.pumpWidget(_app(home: const FeedScreen(), store: store));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(DealTunerCard), findsNothing);
      expect(_readPrefs(store).onboardingCompleted, isTrue);
      await tester.runAsync(() async {
        final Box<dynamic> box = Hive.box<dynamic>(GameStatsRepository.boxName);
        await box.clear();
        await GameStatsRepository.instance.init();
      });
      await _teardown(tester);
    },
  );

  testWidgets('primary tuner and sheet controls keep 48dp touch targets', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 800));
    final MemoryKeyValueStore store = _storeWith();
    await tester.pumpWidget(_app(home: const FeedScreen(), store: store));
    await tester.pump();

    for (final Key key in const <Key>[
      ValueKey<String>('deal_difficulty_gentle'),
      ValueKey<String>('deal_difficulty_balanced'),
      ValueKey<String>('deal_difficulty_challenging'),
      ValueKey<String>('deal_onboarding_skip'),
      ValueKey<String>('deal_onboarding_start'),
    ]) {
      final Finder finder = find.byKey(key);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(finder).height,
        greaterThanOrEqualTo(48.0),
        reason: '$key must be at least 48dp tall',
      );
    }
    await _teardown(tester);

    await tester.pumpWidget(_app(home: const SettingsScreen(), store: store));
    await tester.pumpAndSettle();
    final Finder row = find.byKey(
      const ValueKey<String>('settings_deal_preferences'),
    );
    await tester.scrollUntilVisible(
      row,
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    final Finder save = find.byKey(_saveKey);
    expect(tester.getSize(save).height, greaterThanOrEqualTo(48.0));
    final Finder cancel = find.byKey(
      const ValueKey<String>('deal_preferences_cancel'),
    );
    expect(tester.getSize(cancel).height, greaterThanOrEqualTo(48.0));
    await _teardown(tester);
  });

  testWidgets('mouse wheel over DealTunerCard does not dismiss onboarding', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 800));
    final MemoryKeyValueStore store = _storeWith();
    await tester.pumpWidget(_app(home: const FeedScreen(), store: store));
    await tester.pump();

    final Offset center = tester.getCenter(find.byType(DealTunerCard));
    final TestPointer pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(center));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 120)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(DealTunerCard), findsOneWidget);
    expect(_readPrefs(store).onboardingCompleted, isFalse);
    await _teardown(tester);
  });

  testWidgets('tuner and sheet controls expose semantic tap actions', (
    tester,
  ) async {
    _sizeTo(tester, const Size(400, 800));
    final SemanticsHandle handle = tester.ensureSemantics();
    try {
      final MemoryKeyValueStore store = _storeWith(
        const DealPreferences(
          onboardingCompleted: false,
          dislikedGameIds: <String>{'akari'},
        ),
      );
      await tester.pumpWidget(_app(home: const FeedScreen(), store: store));
      await tester.pump();

      for (final Key key in const <Key>[
        ValueKey<String>('deal_taste_logic'),
        ValueKey<String>('deal_difficulty_balanced'),
        _skipKey,
        _startKey,
      ]) {
        final SemanticsData data = tester
            .getSemantics(find.byKey(key))
            .getSemanticsData();
        expect(
          data.hasAction(SemanticsAction.tap),
          isTrue,
          reason: '$key must expose SemanticsAction.tap',
        );
      }
      await _teardown(tester);

      await tester.pumpWidget(_app(home: const SettingsScreen(), store: store));
      await tester.pumpAndSettle();
      final Finder row = find.byKey(
        const ValueKey<String>('settings_deal_preferences'),
      );
      await tester.scrollUntilVisible(
        row,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();

      for (final Key key in const <Key>[
        ValueKey<String>('deal_reset_learned'),
        ValueKey<String>('deal_preferences_cancel'),
        _saveKey,
      ]) {
        final SemanticsData data = tester
            .getSemantics(find.byKey(key))
            .getSemanticsData();
        expect(
          data.hasAction(SemanticsAction.tap),
          isTrue,
          reason: '$key must expose SemanticsAction.tap',
        );
      }
      await _teardown(tester);
    } finally {
      handle.dispose();
    }
  });
}
