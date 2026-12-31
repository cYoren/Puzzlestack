import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/daily/daily_five.dart';
import 'package:puzzle/data/daily/daily_solves.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/data/game_tiers.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/picks/pick_ledger.dart';
import 'package:puzzle/data/purchase/plus_entitlement.dart';
import 'package:puzzle/data/purchase/plus_gateway.dart';
import 'package:puzzle/data/purchase/plus_store.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/daily_five_providers.dart';
import 'package:puzzle/providers/game_tier_provider.dart';
import 'package:puzzle/providers/pick_providers.dart';
import 'package:puzzle/providers/plus_providers.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/core/assist/game_launch.dart';
import 'package:puzzle/ui/features/daily/daily_five_screen.dart';
import 'package:puzzle/ui/features/feed/feed_session.dart';
import 'package:puzzle/ui/features/home/discovery_home_screen.dart';
import 'package:puzzle/ui/features/plus/plus_sheet.dart';
import 'package:puzzle/utils/design_system.dart';
import 'package:puzzle/utils/game_clock.dart';
import 'package:puzzle/widgets/game_completion_dialog.dart';

class _ScriptedPlusGateway implements PlusGateway {
  String? priceText = 'US\$4.99';

  final StreamController<PurchaseEvent> _events =
      StreamController<PurchaseEvent>.broadcast();

  @override
  Stream<PurchaseEvent> get events => _events.stream;

  @override
  Future<String?> price() async => priceText;

  @override
  Future<PurchaseAnswer> buy() async => PurchaseAnswer.cancelled;

  @override
  Future<RestoreAnswer> restore() async => RestoreAnswer.nothingListed;

  @override
  Future<void> completePurchase(PurchaseEvent event) async {}

  @override
  Future<void> dispose() async => _events.close();
}

class _FakeUserRepository extends UserRepository {
  @override
  UserData getUserData() => UserData.initial();

  @override
  Future<void> saveUserData(UserData data) async {}
}

class _SeededDailySolve extends DailySolveNotifier {
  _SeededDailySolve(this._count);

  final int _count;

  @override
  int build() => _count;
}

class _SeededStreakHit extends LastStreakHitNotifier {
  _SeededStreakHit(this._hit);

  final StreakHit? _hit;

  @override
  StreakHit? build() => _hit;
}

class _DelayedStore implements KeyValueStore {
  Object? _row;
  final Completer<void> _gate = Completer<void>();

  @override
  Object? read(String key) => _row;

  @override
  Future<bool> write(String key, Object? value) async {
    await _gate.future;
    _row = value;
    return true;
  }

  @override
  Future<bool> delete(String key) async {
    _row = null;
    return true;
  }

  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }
}

class _FlakyStore implements KeyValueStore {
  Object? _row;
  bool failNext = true;

  @override
  Object? read(String key) => _row;

  @override
  Future<bool> write(String key, Object? value) async {
    if (failNext) {
      failNext = false;
      throw StateError('disk full');
    }
    _row = value;
    return true;
  }

  @override
  Future<bool> delete(String key) async {
    _row = null;
    return true;
  }
}

Widget _app(Widget home) => MaterialApp(
  theme: DesignSystem.lightTheme,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

void main() {
  tearDown(() {
    final FeedSession? live = FeedSession.current;
    if (live != null) FeedSession.deactivate(live);
  });

  group('daily solve count', () {
    test('refresh clears a stale day and fast solves are serialized', () async {
      DateTime now = DateTime(2026, 11, 17, 10);
      final MemoryKeyValueStore rows = MemoryKeyValueStore();
      final DailySolveLedger ledger = DailySolveLedger(rows, now: () => now);
      final ProviderContainer container = ProviderContainer(
        overrides: [dailySolveLedgerProvider.overrideWithValue(ledger)],
      );
      addTearDown(container.dispose);
      final DailySolveNotifier notifier = container.read(
        dailySolveProvider.notifier,
      );
      expect(container.read(dailySolveProvider), 0);

      final Future<void> first = notifier.record();
      final Future<void> second = notifier.record();
      await Future.wait([first, second]);
      expect(container.read(dailySolveProvider), 2);
      expect(ledger.todayCount(), 2);

      now = DateTime(2026, 11, 18, 10);
      expect(container.read(dailySolveProvider), 2);
      await notifier.refresh();
      expect(container.read(dailySolveProvider), 0);
      await notifier.record();
      expect(container.read(dailySolveProvider), 1);
      expect(ledger.todayCount(), 1);
    });

    test('a solve after midnight resets and stamps the new day', () async {
      DateTime now = DateTime(2026, 11, 17, 23, 59);
      final MemoryKeyValueStore rows = MemoryKeyValueStore();
      final DailySolveLedger ledger = DailySolveLedger(rows, now: () => now);
      final ProviderContainer container = ProviderContainer(
        overrides: [dailySolveLedgerProvider.overrideWithValue(ledger)],
      );
      addTearDown(container.dispose);
      final DailySolveNotifier notifier = container.read(
        dailySolveProvider.notifier,
      );
      await notifier.record();
      await notifier.record();
      expect(container.read(dailySolveProvider), 2);

      now = DateTime(2026, 11, 18, 0, 1);
      await notifier.record();
      expect(container.read(dailySolveProvider), 1);
      expect(ledger.todayCount(), 1);
      final Map<Object?, Object?> row =
          rows.read(DailySolveLedger.rowKey) as Map<Object?, Object?>;
      expect(row['day'], '2026-11-18');
      expect(row['count'], 1);
    });

    test(
      'refresh waits for a pending write and keeps the optimistic count',
      () async {
        final _DelayedStore store = _DelayedStore();
        final DailySolveLedger ledger = DailySolveLedger(
          store,
          now: () => DateTime(2026, 11, 17, 10),
        );
        final ProviderContainer container = ProviderContainer(
          overrides: [dailySolveLedgerProvider.overrideWithValue(ledger)],
        );
        addTearDown(container.dispose);
        final DailySolveNotifier notifier = container.read(
          dailySolveProvider.notifier,
        );

        final Future<void> writing = notifier.record();
        expect(container.read(dailySolveProvider), 1);
        final Future<void> refreshing = notifier.refresh();
        store.release();
        await refreshing;
        await writing;
        expect(container.read(dailySolveProvider), 1);

        await notifier.record();
        expect(container.read(dailySolveProvider), 2);
      },
    );

    test('a failed write does not poison later solves', () async {
      final _FlakyStore store = _FlakyStore();
      final DailySolveLedger ledger = DailySolveLedger(
        store,
        now: () => DateTime(2026, 11, 17, 10),
      );
      final ProviderContainer container = ProviderContainer(
        overrides: [dailySolveLedgerProvider.overrideWithValue(ledger)],
      );
      addTearDown(container.dispose);
      final DailySolveNotifier notifier = container.read(
        dailySolveProvider.notifier,
      );

      await notifier.record();
      expect(container.read(dailySolveProvider), 1);
      await notifier.record();
      expect(container.read(dailySolveProvider), 2);
      expect(ledger.todayCount(), 2);
    });

    test('counts today, rolls over, and ignores corrupt rows', () async {
      final MemoryKeyValueStore rows = MemoryKeyValueStore();
      final DailySolveLedger ledger = DailySolveLedger(
        rows,
        now: () => DateTime(2026, 11, 17, 10),
      );
      expect(ledger.todayCount(), 0);
      await ledger.writeCount(2);
      expect(ledger.todayCount(), 2);
      expect(
        DailySolveLedger(
          rows,
          now: () => DateTime(2026, 11, 18, 10),
        ).todayCount(),
        0,
      );
      expect(
        DailySolveLedger(
          MemoryKeyValueStore({DailySolveLedger.rowKey: 'bad'}),
        ).todayCount(),
        0,
      );
    });

    test(
      'the provider records each real solve and updates synchronously',
      () async {
        final MemoryKeyValueStore rows = MemoryKeyValueStore();
        final ProviderContainer container = ProviderContainer(
          overrides: [pickStoreProvider.overrideWithValue(rows)],
        );
        addTearDown(container.dispose);
        expect(container.read(dailySolveProvider), 0);
        await container.read(dailySolveProvider.notifier).record();
        expect(container.read(dailySolveProvider), 1);
        await container.read(dailySolveProvider.notifier).record();
        expect(container.read(dailySolveProvider), 2);
        expect(DailySolveLedger(rows).todayCount(), 2);
      },
    );
  });

  group('free allowance', () {
    test(
      'reads the real remaining counts and refreshes after a spend',
      () async {
        final MemoryKeyValueStore rows = MemoryKeyValueStore();
        final ProviderContainer container = ProviderContainer(
          overrides: [pickStoreProvider.overrideWithValue(rows)],
        );
        addTearDown(container.dispose);
        expect(container.read(freeAllowanceProvider).picksRemaining, 3);
        expect(container.read(freeAllowanceProvider).hintsRemaining, 3);

        await PickLedger(rows).spend();
        container.read(freeAllowanceProvider.notifier).refresh();
        expect(container.read(freeAllowanceProvider).picksRemaining, 2);
      },
    );

    testWidgets('the Stack header shows picks and hints left while free', (
      tester,
    ) async {
      final String today = pickDayKey(DateTime.now());
      final MemoryKeyValueStore pickRows = MemoryKeyValueStore({
        PickLedger.dayKey: {'day': today, 'used': 1},
        'hints_day': {'day': today, 'used': 2},
      });
      final MemoryKeyValueStore plusRows = MemoryKeyValueStore();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
            pickStoreProvider.overrideWithValue(pickRows),
            plusStoreProvider.overrideWithValue(plusRows),
          ],
          child: _app(const DiscoveryHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('2 of 3 picks left today \u00b7 1 of 3 hints left today'),
        findsOneWidget,
      );

      // Plus hides the allowance because there is no count to show.
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
            pickStoreProvider.overrideWithValue(pickRows),
            plusStoreProvider.overrideWithValue(
              MemoryKeyValueStore({
                PlusStore.rowKey: PlusEntitlement.owned(
                  since: DateTime(2026, 11, 1),
                ).toJson(),
              }),
            ),
          ],
          child: _app(const DiscoveryHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('stack_allowance')),
        findsNothing,
      );
    });
  });

  group('post-solve Plus line', () {
    testWidgets(
      'after the third solve of the day the completion sheet shows the real '
      'price without blocking NEXT PUZZLE',
      (tester) async {
        final _ScriptedPlusGateway gateway = _ScriptedPlusGateway();
        final ProviderContainer container = ProviderContainer(
          overrides: [
            userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
            pickStoreProvider.overrideWithValue(MemoryKeyValueStore()),
            plusStoreProvider.overrideWithValue(MemoryKeyValueStore()),
            plusGatewayProvider.overrideWithValue(() => gateway),
            dailySolveProvider.overrideWith(() => _SeededDailySolve(3)),
          ],
        );
        addTearDown(container.dispose);
        await container.read(plusProvider.notifier).ensurePrice();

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
          find.text('Keep every game open all day. Plus, US\$4.99 once.'),
          findsOneWidget,
        );
        expect(find.text('NEXT PUZZLE'), findsOneWidget);
        expect(
          tester
              .getSize(find.byKey(const ValueKey<String>('feed_plus_ask')))
              .height,
          greaterThanOrEqualTo(44),
        );

        await tester.tap(find.byKey(const ValueKey<String>('feed_plus_ask')));
        await tester.pumpAndSettle();
        expect(find.text('PUZZLESTACK PLUS'), findsOneWidget);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        await tester.tap(find.text('NEXT PUZZLE'));
        await tester.pumpAndSettle();
        expect(dealt, 1);
      },
    );

    testWidgets('no ask after an ordinary first solve', (tester) async {
      final _ScriptedPlusGateway gateway = _ScriptedPlusGateway();
      final ProviderContainer container = ProviderContainer(
        overrides: [
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
          pickStoreProvider.overrideWithValue(MemoryKeyValueStore()),
          plusStoreProvider.overrideWithValue(MemoryKeyValueStore()),
          plusGatewayProvider.overrideWithValue(() => gateway),
          dailySolveProvider.overrideWith(() => _SeededDailySolve(1)),
        ],
      );
      addTearDown(container.dispose);
      await container.read(plusProvider.notifier).ensurePrice();

      FeedSession.activate(
        FeedSession(next: () {}, restart: () {}, close: () {}, isRoute: false),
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
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey<String>('feed_plus_ask')), findsNothing);
    });

    testWidgets('a streak extended by this solve asks, a replay does not', (
      tester,
    ) async {
      Future<void> pumpDialog({required bool extended}) async {
        final _ScriptedPlusGateway gateway = _ScriptedPlusGateway();
        final ProviderContainer container = ProviderContainer(
          overrides: [
            userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
            pickStoreProvider.overrideWithValue(MemoryKeyValueStore()),
            plusStoreProvider.overrideWithValue(MemoryKeyValueStore()),
            plusGatewayProvider.overrideWithValue(() => gateway),
            dailySolveProvider.overrideWith(() => _SeededDailySolve(1)),
            lastStreakHitProvider.overrideWith(
              () => _SeededStreakHit(
                StreakHit(
                  gameId: 'cube',
                  dayKey: pickDayKey(DateTime.now()),
                  streak: 1,
                  extended: extended,
                ),
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(plusProvider.notifier).ensurePrice();
        GameClock.start('cube');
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
        await tester.pump(const Duration(milliseconds: 250));
      }

      await pumpDialog(extended: true);
      expect(
        find.textContaining('Keep every game open all day.'),
        findsOneWidget,
      );

      await pumpDialog(extended: false);
      expect(
        find.textContaining('Keep every game open all day.'),
        findsNothing,
      );
    });

    testWidgets('a hard-tier Stack win asks, and Plus owners see no ask', (
      tester,
    ) async {
      final _ScriptedPlusGateway gateway = _ScriptedPlusGateway();
      final MemoryKeyValueStore tierRows = MemoryKeyValueStore({
        'tier.cube': 'hard',
      });
      final ProviderContainer container = ProviderContainer(
        overrides: [
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
          pickStoreProvider.overrideWithValue(MemoryKeyValueStore()),
          plusStoreProvider.overrideWithValue(MemoryKeyValueStore()),
          plusGatewayProvider.overrideWithValue(() => gateway),
          gameTierStoreProvider.overrideWithValue(GameTierStore(tierRows)),
          dailySolveProvider.overrideWith(() => _SeededDailySolve(1)),
        ],
      );
      addTearDown(container.dispose);
      await container.read(plusProvider.notifier).ensurePrice();
      GameClock.start('cube');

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
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        find.text('Keep every game open all day. Plus, US\$4.99 once.'),
        findsOneWidget,
      );

      final ProviderContainer ownedContainer = ProviderContainer(
        overrides: [
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
          pickStoreProvider.overrideWithValue(MemoryKeyValueStore()),
          plusStoreProvider.overrideWithValue(
            MemoryKeyValueStore({
              PlusStore.rowKey: PlusEntitlement.owned(
                since: DateTime(2026, 11, 1),
              ).toJson(),
            }),
          ),
          plusGatewayProvider.overrideWithValue(() => gateway),
          gameTierStoreProvider.overrideWithValue(GameTierStore(tierRows)),
          dailySolveProvider.overrideWith(() => _SeededDailySolve(3)),
        ],
      );
      addTearDown(ownedContainer.dispose);
      await ownedContainer.read(plusProvider.notifier).ensurePrice();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: ownedContainer,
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
        find.textContaining('Keep every game open all day.'),
        findsNothing,
      );
    });
  });

  testWidgets(
    'a fourth pick from the Stack passes the real refusal to the sheet',
    (tester) async {
      final String today = pickDayKey(DateTime.now());
      final MemoryKeyValueStore pickRows = MemoryKeyValueStore({
        PickLedger.dayKey: {'day': today, 'used': 3},
        PickLedger.openedKey: ['demo'],
      });
      final _ScriptedPlusGateway gateway = _ScriptedPlusGateway();
      final ProviderContainer container = ProviderContainer(
        overrides: [
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
          pickStoreProvider.overrideWithValue(pickRows),
          plusStoreProvider.overrideWithValue(MemoryKeyValueStore()),
          plusGatewayProvider.overrideWithValue(() => gateway),
        ],
      );
      addTearDown(container.dispose);
      await container.read(plusProvider.notifier).ensurePrice();

      final GameMetadata demo = GameMetadata(
        id: 'demo',
        category: 'logic',
        icon: Icons.extension_rounded,
        color: DesignSystem.primary,
        titleGetter: (_) => 'Demo',
        subtitleGetter: (_) => 'Demo game',
        builder: (_) => const SizedBox.shrink(),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _app(
            Scaffold(
              body: Center(
                child: Consumer(
                  builder: (BuildContext context, WidgetRef ref, _) =>
                      TextButton(
                        onPressed: () => launchGame(context, ref, demo),
                        child: const Text('launch-demo'),
                      ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('launch-demo'));
      await tester.pumpAndSettle();

      expect(find.text("You used today's 3 picks"), findsOneWidget);
      expect(find.text('GET PLUS'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    },
  );

  testWidgets(
    'Play the Five from a fourth-pick refusal drops the backdrop and opens Five',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      final DateTime now = DateTime.now();
      final String yesterday = dailyKeyDaysAgo(now, 1);
      final MemoryKeyValueStore pickRows = MemoryKeyValueStore({
        PickLedger.dayKey: {'day': pickDayKey(now), 'used': 3},
        PickLedger.openedKey: ['demo'],
        DailyFiveStore.storageKey: <String, dynamic>{
          yesterday: DailyFiveProgress(
            dayKey: yesterday,
            timesMs: const <int, int>{
              0: 1000,
              1: 1000,
              2: 1000,
              3: 1000,
              4: 1000,
            },
          ).toJson(),
        },
      });
      final _ScriptedPlusGateway gateway = _ScriptedPlusGateway();
      final ProviderContainer container = ProviderContainer(
        overrides: [
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
          pickStoreProvider.overrideWithValue(pickRows),
          plusStoreProvider.overrideWithValue(MemoryKeyValueStore()),
          plusGatewayProvider.overrideWithValue(() => gateway),
        ],
      );
      addTearDown(container.dispose);
      await container.read(plusProvider.notifier).ensurePrice();

      final GameMetadata demo = GameMetadata(
        id: 'demo',
        category: 'logic',
        icon: Icons.extension_rounded,
        color: DesignSystem.primary,
        titleGetter: (_) => 'Demo',
        subtitleGetter: (_) => 'Demo game',
        builder: (_) => const SizedBox.shrink(),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _app(
            Scaffold(
              body: Center(
                child: Consumer(
                  builder: (BuildContext context, WidgetRef ref, _) =>
                      TextButton(
                        onPressed: () => launchGame(context, ref, demo),
                        child: const Text('launch-demo'),
                      ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('launch-demo'));
      await tester.pumpAndSettle();

      expect(
        find.text("Your 1-day streak needs today's Five."),
        findsOneWidget,
      );
      await tester.tap(find.text("PLAY TODAY'S FIVE"));
      // Check navigation without waiting for the daily puzzle to load.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(DailyFiveScreen), findsOneWidget);

      Navigator.of(tester.element(find.byType(DailyFiveScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.text('launch-demo'), findsOneWidget);
      expect(find.byType(DailyFiveScreen), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    },
  );

  group('the fourth-pick sheet copy', () {
    Future<void> openSheet(
      WidgetTester tester, {
      required MemoryKeyValueStore pickRows,
      required DateTime now,
      PlusReason reason = PlusReason.picks,
      int? usedToday = 3,
      int? freePerDay = 3,
    }) async {
      final _ScriptedPlusGateway gateway = _ScriptedPlusGateway();
      final ProviderContainer container = ProviderContainer(
        overrides: [
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
          pickStoreProvider.overrideWithValue(pickRows),
          plusStoreProvider.overrideWithValue(MemoryKeyValueStore()),
          plusGatewayProvider.overrideWithValue(() => gateway),
          dailyFiveClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);
      await container.read(plusProvider.notifier).ensurePrice();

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
                      usedToday: usedToday,
                      freePerDay: freePerDay,
                    ),
                    child: const Text('OPEN SHEET'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('OPEN SHEET'));
      await tester.pumpAndSettle();
    }

    testWidgets('states the used allowance and never invents a streak', (
      tester,
    ) async {
      await openSheet(
        tester,
        pickRows: MemoryKeyValueStore(),
        now: DateTime(2026, 11, 17, 10),
      );
      expect(find.text("You used today's 3 picks"), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('plus_streak_line')),
        findsNothing,
      );
      expect(find.text("Play today's Five".toUpperCase()), findsNothing);
      expect(find.text('GET PLUS'), findsOneWidget);
    });

    testWidgets(
      'a live 12-day streak and an unsolved Five show the loss frame with '
      'playing the Five as the primary action',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);
        final DateTime now = DateTime(2026, 11, 17, 10);
        final Map<String, dynamic> days = <String, dynamic>{
          for (int d = 1; d <= 12; d++)
            dailyKeyDaysAgo(now, d): DailyFiveProgress(
              dayKey: dailyKeyDaysAgo(now, d),
              timesMs: const <int, int>{
                0: 1000,
                1: 1000,
                2: 1000,
                3: 1000,
                4: 1000,
              },
            ).toJson(),
        };
        final MemoryKeyValueStore pickRows = MemoryKeyValueStore({
          DailyFiveStore.storageKey: days,
        });
        await openSheet(tester, pickRows: pickRows, now: now);

        expect(
          find.text("Your 12-day streak needs today's Five."),
          findsOneWidget,
        );
        expect(find.text("PLAY TODAY'S FIVE"), findsOneWidget);
        expect(find.text('GET PLUS'), findsOneWidget);

        await tester.tap(find.text("PLAY TODAY'S FIVE"));
        await tester.pumpAndSettle();
        expect(find.byType(DailyFiveScreen), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );

    testWidgets('hint refusal shows used hints and never the streak frame', (
      tester,
    ) async {
      final DateTime now = DateTime(2026, 11, 17, 10);
      final MemoryKeyValueStore pickRows = MemoryKeyValueStore({
        DailyFiveStore.storageKey: <String, dynamic>{
          dailyKeyDaysAgo(now, 1): DailyFiveProgress(
            dayKey: dailyKeyDaysAgo(now, 1),
            timesMs: const <int, int>{
              0: 1000,
              1: 1000,
              2: 1000,
              3: 1000,
              4: 1000,
            },
          ).toJson(),
        },
      });
      await openSheet(
        tester,
        pickRows: pickRows,
        now: now,
        reason: PlusReason.hints,
      );
      expect(find.text("You used today's 3 hints"), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('plus_streak_line')),
        findsNothing,
      );
      expect(find.text("PLAY TODAY'S FIVE"), findsNothing);
      expect(find.text('GET PLUS'), findsOneWidget);
    });

    testWidgets('the pride ask has no streak frame and keeps Plus primary', (
      tester,
    ) async {
      final DateTime now = DateTime(2026, 11, 17, 10);
      final MemoryKeyValueStore pickRows = MemoryKeyValueStore({
        DailyFiveStore.storageKey: <String, dynamic>{
          dailyKeyDaysAgo(now, 1): DailyFiveProgress(
            dayKey: dailyKeyDaysAgo(now, 1),
            timesMs: const <int, int>{
              0: 1000,
              1: 1000,
              2: 1000,
              3: 1000,
              4: 1000,
            },
          ).toJson(),
        },
      });
      await openSheet(
        tester,
        pickRows: pickRows,
        now: now,
        reason: PlusReason.pride,
        usedToday: null,
        freePerDay: null,
      );
      expect(
        find.byKey(const ValueKey<String>('plus_streak_line')),
        findsNothing,
      );
      expect(find.text("PLAY TODAY'S FIVE"), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('plus_used_line')),
        findsNothing,
      );
      expect(find.text('GET PLUS'), findsOneWidget);
    });

    testWidgets('a finished Five today removes the streak frame', (
      tester,
    ) async {
      final DateTime now = DateTime(2026, 11, 17, 10);
      final String today = pickDayKey(now);
      final MemoryKeyValueStore pickRows = MemoryKeyValueStore({
        DailyFiveStore.storageKey: <String, dynamic>{
          today: DailyFiveProgress(
            dayKey: today,
            timesMs: const <int, int>{
              0: 1000,
              1: 1000,
              2: 1000,
              3: 1000,
              4: 1000,
            },
          ).toJson(),
        },
      });
      await openSheet(tester, pickRows: pickRows, now: now);
      expect(
        find.byKey(const ValueKey<String>('plus_streak_line')),
        findsNothing,
      );
      expect(find.text("PLAY TODAY'S FIVE"), findsNothing);
    });
  });
}
