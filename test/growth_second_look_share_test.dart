import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/core/posthog.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/picks/pick_ledger.dart';
import 'package:puzzle/data/purchase/plus_entitlement.dart';
import 'package:puzzle/data/purchase/plus_gateway.dart';
import 'package:puzzle/data/purchase/plus_store.dart';
import 'package:puzzle/data/repositories/game_stats_repository.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/game_stats_provider.dart';
import 'package:puzzle/providers/pick_providers.dart';
import 'package:puzzle/providers/plus_providers.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/feed/feed_session.dart';
import 'package:puzzle/ui/features/plus/plus_sheet.dart';
import 'package:puzzle/utils/design_system.dart';
import 'package:puzzle/utils/game_clock.dart';
import 'package:puzzle/utils/solved_share.dart';
import 'package:puzzle/widgets/game_completion_dialog.dart';
import 'package:share_plus/share_plus.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

class _ScriptedPlusGateway implements PlusGateway {
  String? priceText = 'US\$4.99';
  Completer<String?>? pendingPrice;

  @override
  Stream<PurchaseEvent> get events => const Stream<PurchaseEvent>.empty();

  @override
  Future<String?> price() =>
      pendingPrice?.future ?? Future<String?>.value(priceText);

  @override
  Future<PurchaseAnswer> buy() async => PurchaseAnswer.cancelled;

  @override
  Future<RestoreAnswer> restore() async => RestoreAnswer.nothingListed;

  @override
  Future<void> completePurchase(PurchaseEvent event) async {}

  @override
  Future<void> dispose() async {}
}

class _FakeUserRepository extends UserRepository {
  @override
  UserData getUserData() => UserData.initial();

  @override
  Future<void> saveUserData(UserData data) async {}
}

class _SeededGameStatsNotifier extends GameStatsNotifier {
  _SeededGameStatsNotifier(this._seeded);
  final Map<String, GameStat> _seeded;

  @override
  Map<String, GameStat> build() => _seeded;
}

class _FakeSharePlatform extends SharePlatform {
  final List<ShareParams> calls = <ShareParams>[];
  bool throwOnShare = false;
  ShareResultStatus resultStatus = ShareResultStatus.success;

  void reset() {
    calls.clear();
    throwOnShare = false;
    resultStatus = ShareResultStatus.success;
  }

  @override
  Future<ShareResult> share(ShareParams params) async {
    calls.add(params);
    if (throwOnShare) throw StateError('no share sheet');
    return ShareResult('', resultStatus);
  }
}

class _FakeWire {
  final List<Map<String, Object?>> bodies = <Map<String, Object?>>[];

  Future<bool> send(Uri endpoint, String body) async {
    bodies.add(jsonDecode(body) as Map<String, Object?>);
    return true;
  }

  List<Map<String, Object?>> get events => bodies
      .expand(
        (Map<String, Object?> b) =>
            (b['batch'] as List<dynamic>).cast<Map<String, Object?>>(),
      )
      .toList(growable: false);
}

Widget _app(Widget home) => MaterialApp(
  theme: DesignSystem.lightTheme,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

ProviderContainer _container({
  MemoryKeyValueStore? pickRows,
  MemoryKeyValueStore? plusRows,
  _ScriptedPlusGateway? gateway,
}) {
  final ProviderContainer container = ProviderContainer(
    overrides: [
      userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
      pickStoreProvider.overrideWithValue(pickRows ?? MemoryKeyValueStore()),
      plusStoreProvider.overrideWithValue(plusRows ?? MemoryKeyValueStore()),
      plusGatewayProvider.overrideWithValue(
        gateway == null ? _ScriptedPlusGateway.new : () => gateway,
      ),
    ],
  );
  return container;
}

bool _secondLookAvailable(ProviderContainer container) {
  final DateTime now = container.read(secondLookClockProvider)();
  return container.read(secondLookProvider).availableOn(pickDayKey(now));
}

Future<void> _openSheet(
  WidgetTester tester,
  ProviderContainer container, {
  PlusReason reason = PlusReason.picks,
}) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: _app(
        Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showPlusSheet(
                  context,
                  reason: reason,
                  usedToday: reason == PlusReason.hints ? null : 3,
                  freePerDay: reason == PlusReason.hints ? null : 3,
                ),
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('OPEN'));
  await tester.pumpAndSettle();
}

Size _paintedSize(WidgetTester tester, Finder finder) {
  final RenderBox box = tester.renderObject<RenderBox>(finder);
  final Matrix4 transform = box.getTransformTo(null);
  return MatrixUtils.transformRect(transform, Offset.zero & box.size).size;
}

/// Lets the victory haptic timer finish before the test tears the tree down.
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _pumpFeedSolve(
  WidgetTester tester,
  ProviderContainer container, {
  Key? key,
  VoidCallback? onNext,
}) async {
  FeedSession.activate(
    FeedSession(
      next: onNext ?? () {},
      restart: () {},
      close: () {},
      isRoute: false,
    ),
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: _app(
        Scaffold(
          body: Center(
            child: GameCompletionDialog(
              key: key,
              onHome: () {},
              onPlayAgain: () {},
              title: 'Solved',
              message: 'Done.',
              isVictory: true,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  // SharePlus.instance captures SharePlatform.instance once, so every test
  // uses the same fake and resets its recorded calls.
  final _FakeSharePlatform share = _FakeSharePlatform();
  SharePlatform.instance = share;

  setUp(share.reset);

  tearDown(() {
    final FeedSession? live = FeedSession.current;
    if (live != null) FeedSession.deactivate(live);
  });

  group('second look state', () {
    test('arms once and is spent once per session', () {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);
      final SecondLookNotifier notifier = container.read(
        secondLookProvider.notifier,
      );
      expect(_secondLookAvailable(container), isFalse);
      notifier.arm();
      expect(_secondLookAvailable(container), isTrue);
      expect(notifier.consume(), isTrue);
      expect(_secondLookAvailable(container), isFalse);
      notifier.arm();
      expect(_secondLookAvailable(container), isFalse);
    });

    test('a dismissal from yesterday does not arm tomorrow', () {
      DateTime now = DateTime(2026, 11, 17, 23, 59);
      final ProviderContainer container = ProviderContainer(
        overrides: [secondLookClockProvider.overrideWithValue(() => now)],
      );
      addTearDown(container.dispose);
      final SecondLookNotifier notifier = container.read(
        secondLookProvider.notifier,
      );
      notifier.arm();
      expect(_secondLookAvailable(container), isTrue);

      now = DateTime(2026, 11, 18, 0, 1);
      expect(_secondLookAvailable(container), isFalse);
      expect(notifier.consume(), isFalse);
      notifier.arm();
      expect(_secondLookAvailable(container), isTrue);
      expect(notifier.consume(), isTrue);
    });

    testWidgets('closing the fourth-pick sheet without buying arms it', (
      tester,
    ) async {
      final ProviderContainer container = _container();
      addTearDown(container.dispose);
      await _openSheet(tester, container);
      expect(find.text("You used today's 3 picks"), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(_secondLookAvailable(container), isTrue);
    });

    testWidgets('closing the hint refusal arms it too', (tester) async {
      final ProviderContainer container = _container();
      addTearDown(container.dispose);
      await _openSheet(tester, container, reason: PlusReason.hints);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(_secondLookAvailable(container), isTrue);
    });

    testWidgets('closing the post-solve pride ask does not arm it', (
      tester,
    ) async {
      final ProviderContainer container = _container();
      addTearDown(container.dispose);
      await _openSheet(tester, container, reason: PlusReason.pride);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(_secondLookAvailable(container), isFalse);
    });
  });

  group('second look on the next Deal solve', () {
    testWidgets(
      'shows one inline card at full price, does not block Next, and never repeats',
      (tester) async {
        final ProviderContainer container = _container();
        addTearDown(container.dispose);
        container.read(secondLookProvider.notifier).arm();
        int dealt = 0;

        await _pumpFeedSolve(
          tester,
          container,
          key: const ValueKey('first'),
          onNext: () => dealt++,
        );

        expect(
          find.byKey(const ValueKey<String>('feed_second_look')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('plus_second_look_body')),
          findsOneWidget,
        );
        expect(find.text('US\$4.99'), findsOneWidget);
        expect(find.text('GET PLUS'), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);
        expect(find.text('NEXT PUZZLE'), findsOneWidget);

        await tester.tap(find.text('NEXT PUZZLE'));
        await tester.pumpAndSettle();
        expect(dealt, 1);

        // Dismissing the second look does not arm another one.
        await tester.tap(
          find.byKey(const ValueKey<String>('feed_second_look_dismiss')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('feed_second_look')),
          findsNothing,
        );
        expect(_secondLookAvailable(container), isFalse);

        await _pumpFeedSolve(tester, container, key: const ValueKey('second'));
        expect(
          find.byKey(const ValueKey<String>('feed_second_look')),
          findsNothing,
        );
        await _flushTimers(tester);
      },
    );

    testWidgets('never shows once Plus is owned', (tester) async {
      final MemoryKeyValueStore plusRows = MemoryKeyValueStore({
        PlusStore.rowKey: PlusEntitlement.owned(
          since: DateTime(2026, 11, 1),
        ).toJson(),
      });
      final ProviderContainer container = _container(plusRows: plusRows);
      addTearDown(container.dispose);
      container.read(secondLookProvider.notifier).arm();

      await _pumpFeedSolve(tester, container);

      expect(
        find.byKey(const ValueKey<String>('feed_second_look')),
        findsNothing,
      );
      expect(find.text('GET PLUS'), findsNothing);
      await _flushTimers(tester);
    });

    testWidgets('a Daily Five card does not spend the second look', (
      tester,
    ) async {
      final ProviderContainer container = _container();
      addTearDown(container.dispose);
      container.read(secondLookProvider.notifier).arm();
      FeedSession.activate(
        FeedSession(
          next: () {},
          restart: () {},
          close: () {},
          isRoute: false,
          fixedFeedSize: true,
        ),
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _app(
            Scaffold(
              body: Center(
                child: GameCompletionDialog(
                  onHome: () {},
                  onPlayAgain: () {},
                  title: 'Solved',
                  message: 'Done.',
                  isVictory: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('feed_second_look')),
        findsNothing,
      );
      expect(_secondLookAvailable(container), isTrue);
      await _flushTimers(tester);
    });

    testWidgets('the second look impression is labelled secondLook', (
      tester,
    ) async {
      final PostHog saved = PostHog.instance;
      final _FakeWire wire = _FakeWire();
      PostHog.instance = PostHog(
        apiKey: 'phc_test',
        sender: wire.send,
        clock: () => DateTime.utc(2026, 12, 25, 12),
        newId: () => 'install-1',
      );
      addTearDown(() => PostHog.instance = saved);
      await PostHog.instance.start(
        platform: 'android',
        locale: 'en',
        storage: MemoryPostHogStorage(<String, String>{'posthog.consent': 'true'}),
        nativeVersion: '9.9.9',
      );

      final ProviderContainer container = _container();
      addTearDown(container.dispose);
      container.read(secondLookProvider.notifier).arm();

      await _pumpFeedSolve(tester, container);

      expect(
        wire.events.any(
          (Map<String, Object?> event) =>
              event['event'] == 'paywall_viewed' &&
              (event['properties'] as Map<String, Object?>)['reason'] ==
                  'secondLook',
        ),
        isTrue,
      );
      await _flushTimers(tester);
    });
  });

  group('solved share', () {
    test('builds the puzzle link without personal data', () {
      expect(
        solvedShareLink(gameId: 'tents_and_trees'),
        'https://cyoren.github.io/Puzzlestack/app/index.html?game=tents-and-trees',
      );
      expect(solvedShareLink(), shareAppUrl);
      expect(solvedShareLink(gameId: 'game_2048'), shareAppUrl + '?game=2048');
    });

    testWidgets('the feed completion sheet shares the solved result', (
      tester,
    ) async {
      GameClock.start('nonogram');
      FeedSession.activate(
        FeedSession(next: () {}, restart: () {}, close: () {}, isRoute: false),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            gameStatsProvider.overrideWith(
              () => _SeededGameStatsNotifier(const <String, GameStat>{
                'nonogram': GameStat(solves: 1, times: <int>[41000]),
              }),
            ),
          ],
          child: MaterialApp(
            theme: DesignSystem.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Center(
                child: GameCompletionDialog(
                  onHome: () {},
                  onPlayAgain: () {},
                  title: 'Solved',
                  message: 'Done.',
                  isVictory: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('feed_share')));
      await tester.pumpAndSettle();

      expect(share.calls, hasLength(1));
      expect(
        share.calls.single.text,
        'Solved in 41s. Your turn.\n'
        'https://cyoren.github.io/Puzzlestack/app/index.html?game=nonogram',
      );
      expect(share.calls.single.text!.contains('\u2014'), isFalse);
      expect(share.calls.single.mailToFallbackEnabled, isFalse);
      expect(share.calls.single.sharePositionOrigin, isNotNull);
      await _flushTimers(tester);
    });

    testWidgets('the Stack completion dialog has the same one-tap share', (
      tester,
    ) async {
      GameClock.start('nonogram');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            gameStatsProvider.overrideWith(
              () => _SeededGameStatsNotifier(const <String, GameStat>{
                'nonogram': GameStat(solves: 2, times: <int>[20000, 41000]),
              }),
            ),
          ],
          child: MaterialApp(
            theme: DesignSystem.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Center(
                child: GameCompletionDialog(
                  onHome: () {},
                  onPlayAgain: () {},
                  title: 'Solved',
                  message: 'Done.',
                  isVictory: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('completion_share')));
      await tester.pumpAndSettle();

      expect(share.calls, hasLength(1));
      expect(
        share.calls.single.text,
        'Solved in 41s. Your turn.\n'
        'https://cyoren.github.io/Puzzlestack/app/index.html?game=nonogram',
      );
      await _flushTimers(tester);
    });

    testWidgets('when no share sheet is available it falls back to clipboard', (
      tester,
    ) async {
      share.throwOnShare = true;
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            copied =
                (call.arguments as Map<Object?, Object?>)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      GameClock.start('nonogram');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            gameStatsProvider.overrideWith(
              () => _SeededGameStatsNotifier(const <String, GameStat>{
                'nonogram': GameStat(solves: 1, times: <int>[41000]),
              }),
            ),
          ],
          child: MaterialApp(
            theme: DesignSystem.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Center(
                child: GameCompletionDialog(
                  onHome: () {},
                  onPlayAgain: () {},
                  title: 'Solved',
                  message: 'Done.',
                  isVictory: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('completion_share')));
      await tester.pumpAndSettle();

      expect(find.text('Copied to clipboard.'), findsOneWidget);
      expect(share.calls.single.mailToFallbackEnabled, isFalse);
      expect(
        copied,
        'Solved in 41s. Your turn.\n'
        'https://cyoren.github.io/Puzzlestack/app/index.html?game=nonogram',
      );
      await _flushTimers(tester);
    });

    testWidgets('a cancelled share is reported as dismissed', (tester) async {
      final PostHog saved = PostHog.instance;
      final _FakeWire wire = _FakeWire();
      PostHog.instance = PostHog(
        apiKey: 'phc_test',
        sender: wire.send,
        clock: () => DateTime.utc(2026, 12, 25, 12),
        newId: () => 'install-1',
      );
      addTearDown(() => PostHog.instance = saved);
      await PostHog.instance.start(
        platform: 'android',
        locale: 'en',
        storage: MemoryPostHogStorage(<String, String>{'posthog.consent': 'true'}),
        nativeVersion: '9.9.9',
      );
      share.resultStatus = ShareResultStatus.dismissed;
      GameClock.start('nonogram');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            gameStatsProvider.overrideWith(
              () => _SeededGameStatsNotifier(const <String, GameStat>{
                'nonogram': GameStat(solves: 1, times: <int>[41000]),
              }),
            ),
          ],
          child: MaterialApp(
            theme: DesignSystem.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Center(
                child: GameCompletionDialog(
                  onHome: () {},
                  onPlayAgain: () {},
                  title: 'Solved',
                  message: 'Done.',
                  isVictory: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('completion_share')));
      await tester.pumpAndSettle();

      expect(share.calls, hasLength(1));
      expect(find.text('Copied to clipboard.'), findsNothing);
      expect(
        wire.events.any(
          (Map<String, Object?> event) =>
              event['event'] == 'solved_shared' &&
              (event['properties'] as Map<String, Object?>)['status'] ==
                  'dismissed',
        ),
        isTrue,
      );
      await _flushTimers(tester);
    });

    testWidgets(
      '320dp layout fits the share action, next label and second look',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        GameClock.start('nonogram');
        final ProviderContainer container = ProviderContainer(
          overrides: [
            userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
            pickStoreProvider.overrideWithValue(MemoryKeyValueStore()),
            plusStoreProvider.overrideWithValue(MemoryKeyValueStore()),
            plusGatewayProvider.overrideWithValue(_ScriptedPlusGateway.new),
            gameStatsProvider.overrideWith(
              () => _SeededGameStatsNotifier(const <String, GameStat>{
                'nonogram': GameStat(solves: 1, times: <int>[83000]),
              }),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(secondLookProvider.notifier).arm();
        int dealt = 0;
        FeedSession.activate(
          FeedSession(
            next: () => dealt++,
            restart: () {},
            close: () {},
            isRoute: false,
          ),
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('de'),
              theme: DesignSystem.lightTheme,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Center(
                  child: GameCompletionDialog(
                    onHome: () {},
                    onPlayAgain: () {},
                    title: 'Solved',
                    message: 'Done.',
                    isVictory: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey<String>('feed_share')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('feed_second_look')),
          findsOneWidget,
        );
        expect(find.text('NÄCHSTES RÄTSEL'), findsOneWidget);
        expect(
          _paintedSize(tester, find.text('NÄCHSTES RÄTSEL')).height,
          greaterThanOrEqualTo(12),
        );
        expect(find.text('Wähle jedes Spiel, jederzeit.'), findsOneWidget);
        expect(find.text('PLUS HOLEN'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('feed_second_look_restore')),
          findsOneWidget,
        );
        expect(find.text('Kauf wiederherstellen'), findsOneWidget);

        await tester.tap(find.text('NÄCHSTES RÄTSEL'));
        await tester.pumpAndSettle();
        expect(dealt, 1);

        await tester.tap(find.byKey(const ValueKey<String>('feed_share')));
        await tester.pumpAndSettle();
        expect(share.calls, hasLength(1));
        expect(
          share.calls.single.text,
          'In 1 Min. 23 s gelöst. Du bist dran.\n'
          'https://cyoren.github.io/Puzzlestack/app/index.html?game=nonogram',
        );
        expect(tester.takeException(), isNull);
        await _flushTimers(tester);
      },
    );

    testWidgets('unloaded price uses the localized checkout fallback', (
      tester,
    ) async {
      GameClock.start('nonogram');
      final _ScriptedPlusGateway gateway = _ScriptedPlusGateway()
        ..priceText = null;
      final ProviderContainer container = ProviderContainer(
        overrides: [
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
          pickStoreProvider.overrideWithValue(MemoryKeyValueStore()),
          plusStoreProvider.overrideWithValue(MemoryKeyValueStore()),
          plusGatewayProvider.overrideWithValue(() => gateway),
          gameStatsProvider.overrideWith(
            () => _SeededGameStatsNotifier(const <String, GameStat>{
              'nonogram': GameStat(solves: 1, times: <int>[41000]),
            }),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(secondLookProvider.notifier).arm();
      FeedSession.activate(
        FeedSession(next: () {}, restart: () {}, close: () {}, isRoute: false),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('de'),
            theme: DesignSystem.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Center(
                child: GameCompletionDialog(
                  onHome: () {},
                  onPlayAgain: () {},
                  title: 'Solved',
                  message: 'Done.',
                  isVictory: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Preis beim Bezahlen'), findsOneWidget);
      await _flushTimers(tester);
    });

    testWidgets('the Plus sheet checkout fallback is localized in English', (
      tester,
    ) async {
      final _ScriptedPlusGateway gateway = _ScriptedPlusGateway()
        ..pendingPrice = Completer<String?>();
      final ProviderContainer container = _container(gateway: gateway);
      addTearDown(container.dispose);

      await _openSheet(tester, container);

      expect(find.text('Price at checkout'), findsOneWidget);
      expect(find.text('GET PLUS'), findsOneWidget);
    });
  });
}
