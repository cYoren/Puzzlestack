import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/daily/daily_five.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/purchase/plus_gateway.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/daily_five_providers.dart';
import 'package:puzzle/providers/pick_providers.dart';
import 'package:puzzle/providers/plus_providers.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/daily/daily_five_screen.dart';
import 'package:puzzle/ui/features/feed/deal_order.dart';
import 'package:puzzle/ui/features/feed/feed_screen.dart';
import 'package:puzzle/ui/features/feed/feed_session.dart';
import 'package:puzzle/ui/features/games/futoshiki/futoshiki_provider.dart';
import 'package:puzzle/ui/features/games/lights_out/lights_out_provider.dart';
import 'package:puzzle/utils/design_system.dart';
import 'package:puzzle/widgets/game_completion_dialog.dart';

class _ScriptedPlusGateway implements PlusGateway {
  _ScriptedPlusGateway({this.buyAnswer = PurchaseAnswer.purchased});

  PurchaseAnswer buyAnswer;
  final StreamController<PurchaseEvent> _events =
      StreamController<PurchaseEvent>.broadcast();

  @override
  Stream<PurchaseEvent> get events => _events.stream;

  @override
  Future<String?> price() async => 'US\$4.99';

  @override
  Future<PurchaseAnswer> buy() async => buyAnswer;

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

class _FlakyStore extends MemoryKeyValueStore {
  bool full = false;

  @override
  Future<bool> write(String key, Object? value) async =>
      !full && await super.write(key, value);
}

void main() {
  group('dailyFiveForDate and seeded determinism', () {
    test('deals Think, Word, Think, Snap, Think identically for the same date',
        () {
      final List<String> a = dailyFiveForDate('2026-11-17', localeCode: 'en');
      final List<String> b = dailyFiveForDate('2026-11-17', localeCode: 'en');
      final List<String> nextDay =
          dailyFiveForDate('2026-11-18', localeCode: 'en');

      expect(a, b);
      expect(a.length, 5);
      expect(a.toSet().length, 5);
      for (final String id in a) {
        expect(deckIds.contains(id), isTrue);
      }
      expect(
        [for (final String id in a) cardKindOf(id)],
        [
          CardKind.think,
          CardKind.word,
          CardKind.think,
          CardKind.snap,
          CardKind.think,
        ],
      );
      expect(a, isNot(nextDay));

      // Non-English turns slot 1 into Think.
      final List<String> pt = dailyFiveForDate('2026-11-17', localeCode: 'pt');
      expect(cardKindOf(pt[1]), CardKind.think);
    });

    test('same dailySeedFor produces identical puzzle boards across containers',
        () {
      final int seed = dailySeedFor('2026-11-17', 0, 'lights_out');
      final FeedSession s1 = FeedSession(
        next: () {},
        restart: () {},
        close: () {},
        isRoute: true,
        fixedFeedSize: true,
        seedFor: (_) => seed,
      );
      FeedSession.activate(s1);
      final ProviderContainer c1 = ProviderContainer();
      final ProviderContainer c2 = ProviderContainer();
      addTearDown(c1.dispose);
      addTearDown(c2.dispose);
      addTearDown(() => FeedSession.deactivate(s1));

      final List<bool> grid1 = c1.read(lightsOutProvider).grid;
      final List<bool> grid2 = c2.read(lightsOutProvider).grid;
      expect(grid1, grid2);
    });
  });

  group('DailyFiveStore streak and plain-text share', () {
    test('counts consecutive finished Daily Five days and nothing else',
        () async {
      final MemoryKeyValueStore rows = MemoryKeyValueStore();
      final DailyFiveStore store = DailyFiveStore(rows);

      Future<void> finishDay(String key) async {
        for (int slot = 0; slot < 5; slot++) {
          await store.recordSlot(
            dayKey: key,
            slot: slot,
            elapsedMs: (slot + 1) * 20000,
          );
        }
      }

      await finishDay('2026-11-15');
      await finishDay('2026-11-16');
      // Partially completing 17 Nov (only 3/5) keeps yesterday's 2-day streak.
      for (int slot = 0; slot < 3; slot++) {
        await store.recordSlot(
          dayKey: '2026-11-17',
          slot: slot,
          elapsedMs: 15000,
        );
      }
      expect(store.streakAt(DateTime(2026, 11, 17, 12)), 2);

      // Finishing all 5 on 17 Nov extends the streak to 3.
      await store.recordSlot(dayKey: '2026-11-17', slot: 3, elapsedMs: 15000);
      await store.recordSlot(dayKey: '2026-11-17', slot: 4, elapsedMs: 15000);
      expect(store.streakAt(DateTime(2026, 11, 17, 18)), 3);

      // Skipping 18 Nov resets streak on 19 Nov to 0.
      expect(store.streakAt(DateTime(2026, 11, 19, 9)), 0);
    });

    // Run with TZ=America/New_York to exercise the 23 and 25 hour days.
    for (final transition in [DateTime(2026, 3, 8), DateTime(2026, 11, 1)]) {
      test('counts $transition exactly once across the clock change', () {
        final String key = transition.toIso8601String().substring(0, 10);
        final days = {
          key: DailyFiveProgress(
            dayKey: key,
            timesMs: {for (int i = 0; i < 5; i++) i: 1000},
          ),
        };
        final next = DateTime(
          transition.year,
          transition.month,
          transition.day + 1,
        );
        expect(DailyFiveStore.computeStreak(days, next), 1);
      });
    }

    test('formats plain-text share without links or dashes', () {
      final String shared = formatDailyFiveShare(
        dayKey: '2026-11-14',
        results: const <DailySlotResult>[
          DailySlotResult(gameId: 'sudoku', title: 'Sudoku', elapsedMs: 41000),
          DailySlotResult(
            gameId: 'find_word',
            title: 'Find Word',
            elapsedMs: 62000,
            badge: '3/6',
          ),
          DailySlotResult(gameId: 'hitori', title: 'Hitori', elapsedMs: 72000),
          DailySlotResult(
            gameId: 'schulte_table',
            title: 'Schulte',
            elapsedMs: 19000,
          ),
          DailySlotResult(gameId: 'game_2048', title: '2048', elapsedMs: 63000),
        ],
      );
      expect(
        shared,
        'Puzzlestack 14 Nov\n'
        'Sudoku 0:41 \u00b7 Find Word 3/6 \u00b7 Hitori 1:12 \u00b7 Schulte 0:19 \u00b7 2048 1:03\n'
        'Total 4:17',
      );
      expect(shared.contains(RegExp('[\u2013\u2014]')), isFalse);
      expect(shared.contains('http'), isFalse);
    });
  });

  group('Daily Five Plus archive gate', () {
    testWidgets(
        'today is free; selecting a past day opens PlusSheet and unlocks after purchase',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final MemoryKeyValueStore pickRows = MemoryKeyValueStore();
      final MemoryKeyValueStore plusRows = MemoryKeyValueStore();
      final _ScriptedPlusGateway gateway = _ScriptedPlusGateway(
        buyAnswer: PurchaseAnswer.cancelled,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
            pickStoreProvider.overrideWithValue(pickRows),
            plusStoreProvider.overrideWithValue(plusRows),
            dailyFiveClockProvider
                .overrideWithValue(() => DateTime(2026, 3, 9, 10)),
            plusGatewayProvider.overrideWithValue(() => gateway),
          ],
          child: MaterialApp(
            theme: DesignSystem.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const DailyFiveScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Today (9 MAR) is open and free.
      expect(find.text('9 MAR'), findsOneWidget);
      expect(find.text('1 / 5'), findsOneWidget);

      // Open archive and tap yesterday (2026-03-08) as a free player.
      await tester.tap(
        find.byKey(const ValueKey<String>('daily_five_archive_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('PAST DAYS ARE PLUS'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('daily_archive_2026-03-08')),
      );
      await tester.pumpAndSettle();

      // PlusSheet opens with the Daily Five archive headline.
      expect(
        find.text('Play any Daily Five in the archive.'),
        findsOneWidget,
      );

      // Cancel purchase -> stays on 9 MAR.
      await tester.tap(find.text('GET PLUS'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('9 MAR'), findsOneWidget);

      // Now allow purchase -> tapping 2026-03-08 unlocks 8 MAR immediately!
      gateway.buyAnswer = PurchaseAnswer.purchased;
      await tester.tap(
        find.byKey(const ValueKey<String>('daily_five_archive_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('daily_archive_2026-03-08')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('GET PLUS'));
      await tester.pumpAndSettle();

      expect(find.text('8 MAR'), findsOneWidget);
      expect(find.text('1 / 5'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets(
        'isolates Daily Five game state from a live Deal card and stays free across midnight',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      DateTime now = DateTime(2026, 11, 17, 23, 59);
      // Find a date whose slot 0 is futoshiki so both Deal and Daily Five mount
      // futoshiki at the same time.
      String targetDay = '2026-11-18';
      for (int d = 18; d <= 45; d++) {
        final String candidate = DateTime(2026, 11, 1)
            .add(Duration(days: d - 1))
            .toIso8601String()
            .substring(0, 10);
        if (dailyFiveForDate(candidate).first == 'futoshiki') {
          targetDay = candidate;
          break;
        }
      }

      final ProviderContainer root = ProviderContainer(
        overrides: [
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
          dailyFiveClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(root.dispose);

      // Prime dailyFiveProvider before midnight (2026-11-17).
      expect(root.read(dailyFiveProvider).todayKey, '2026-11-17');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: root,
          child: MaterialApp(
            theme: DesignSystem.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const FeedScreen(startGameId: 'futoshiki'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final FutoshikiState dealBefore = root.read(futoshikiProvider);

      // Advance clock to targetDay without restarting the app or container,
      // verify dailyFiveProvider.todayKey updates immediately, and open Daily
      // Five from the Deal header chip.
      now = DateTime.parse('${targetDay}T08:00:00');
      expect(root.read(dailyFiveProvider).todayKey, targetDay);
      await tester
          .tap(find.byKey(const ValueKey<String>('feed_daily_five_chip')));
      await tester.pumpAndSettle();

      // Today's new date is free (not locked behind the archive gate).
      expect(find.text('UNLOCK ARCHIVE WITH PLUS'), findsNothing);
      expect(find.text('1 / 5'), findsOneWidget);

      // Trigger a hint in Daily Five and verify the background Deal's
      // futoshiki state in root was NOT mutated.
      final Finder dailyHint =
          find.byIcon(Icons.lightbulb_outline_rounded).last;
      await tester.tap(dailyHint);
      await tester.pump();
      expect(
          identical(root.read(futoshikiProvider), dealBefore), isTrue);

      // Showing a loss dialog (isVictory: false) and tapping NEXT PUZZLE
      // advances to slot 2 WITHOUT marking slot 0 solved.
      final BuildContext dailyCtx =
          tester.element(find.byType(DailyFiveScreen));
      showDialog<void>(
        context: dailyCtx,
        builder: (_) => GameCompletionDialog(
          isVictory: false,
          title: 'Game over',
          message: 'Hit a mine.',
          onHome: () {},
          onPlayAgain: () {},
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('NEXT PUZZLE'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('2 / 5'), findsOneWidget);
      expect(
        root
            .read(dailyFiveProvider)
            .progressFor(targetDay)
            .timesMs
            .containsKey(0),
        isFalse,
      );

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets(
        'keeps 5th slot mounted while completion dialog is open so replay is safe',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      const String dayKey = '2026-11-17';
      final ProviderContainer root = ProviderContainer(
        overrides: [
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
          dailyFiveClockProvider
              .overrideWithValue(() => DateTime(2026, 11, 17, 12)),
        ],
      );
      addTearDown(root.dispose);

      // Pre-solve slots 0..3 so DailyFiveScreen opens directly on slot 4.
      for (int s = 0; s < 4; s++) {
        root.read(dailyFiveProvider.notifier).recordSlot(
              dayKey: dayKey,
              slot: s,
              elapsedMs: 12000 + s * 1000,
            );
      }

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: root,
          child: MaterialApp(
            theme: DesignSystem.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const DailyFiveScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('5 / 5'), findsOneWidget);
      expect(find.text('DAILY FIVE COMPLETE'), findsNothing);

      // Grab a WidgetRef from inside the 5th slot's game subtree so replay can
      // verify its ProviderScope has not been disposed while the dialog is up.
      final Finder slotCardFinder = find.byKey(
        ValueKey<String>(
          'daily_scope_${dayKey}_4_${dailyFiveForDate(dayKey)[4]}_0',
        ),
      );
      expect(slotCardFinder, findsOneWidget);

      int replayed = 0;
      final BuildContext dailyCtx =
          tester.element(find.byType(DailyFiveScreen));
      showDialog<void>(
        context: dailyCtx,
        builder: (dialogCtx) => GameCompletionDialog(
          isVictory: true,
          title: 'Solved',
          message: 'All clear.',
          onHome: () => Navigator.of(dialogCtx).pop(),
          onPlayAgain: () {
            // Slot 4 must still be mounted when replay runs!
            expect(slotCardFinder, findsOneWidget);
            replayed += 1;
            Navigator.of(dialogCtx).pop();
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Post-frame onSolved has now recorded slot 4 -> progress.isComplete is
      // true, yet the 5th slot card remains mounted underneath the dialog.
      expect(
        root.read(dailyFiveProvider).progressFor(dayKey).isComplete,
        isTrue,
      );
      expect(slotCardFinder, findsOneWidget);
      expect(find.text('DAILY FIVE COMPLETE'), findsNothing);

      // Tapping replay invokes onPlayAgain safely and keeps the 5th slot live.
      await tester.tap(
        find.descendant(
          of: find.byType(GameCompletionDialog),
          matching: find.byIcon(Icons.refresh_rounded),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(replayed, 1);
      expect(slotCardFinder, findsOneWidget);

      // Completing again and tapping NEXT PUZZLE transitions to the summary.
      showDialog<void>(
        context: dailyCtx,
        builder: (dialogCtx) => GameCompletionDialog(
          isVictory: true,
          title: 'Solved',
          message: 'All clear.',
          onHome: () => Navigator.of(dialogCtx).pop(),
          onPlayAgain: () {},
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('NEXT PUZZLE'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('DAILY FIVE COMPLETE'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    for (final (String name, Size size) in <(String, Size)>[
      ('phone', const Size(390, 844)),
      ('tablet', const Size(900, 1600)),
      ('desktop', const Size(1280, 720)),
    ]) {
      testWidgets('unsaved results wait for storage at $name size',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const String dayKey = '2026-11-17';
        final _FlakyStore rows = _FlakyStore();
        final ProviderContainer root = ProviderContainer(
          overrides: [
            userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
            pickStoreProvider.overrideWithValue(rows),
            dailyFiveClockProvider
                .overrideWithValue(() => DateTime(2026, 11, 17, 12)),
          ],
        );
        addTearDown(root.dispose);
        Future<void> show(Widget home) async {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: root,
              child: MaterialApp(
                theme: DesignSystem.lightTheme,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: home,
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
        }

        // An old message leaves before the new one comes in.
        Future<void> settle() async {
          for (int i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 300));
          }
        }

        Set<int> onDisk() =>
            DailyFiveStore(rows).progressFor(dayKey).timesMs.keys.toSet();
        final Finder failed =
            find.byKey(const ValueKey<String>('daily_five_save_failed'));

        await show(const DailyFiveScreen());
        rows.full = true;
        FeedSession.current!.onSolved!(null);
        await settle();
        expect(failed, findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(onDisk(), isEmpty);

        // Next does not move on, and says so again.
        FeedSession.current!.next();
        await settle();
        expect(failed, findsOneWidget);
        expect(find.text('1 / 5'), findsOneWidget);

        // Closing the screen and coming back keeps the result. Try again works
        // as often as it takes, and then the day moves on.
        await show(const SizedBox());
        await show(const DailyFiveScreen());
        await settle();
        expect(failed, findsOneWidget);
        await tester.tap(find.text('Try Again'));
        await settle();
        expect(failed, findsOneWidget);
        expect(onDisk(), isEmpty);
        rows.full = false;
        await tester.tap(find.text('Try Again'));
        await settle();
        expect(onDisk(), <int>{0});

        // A result that waits is not replaced by the next one.
        expect(find.text('2 / 5'), findsOneWidget);
        rows.full = true;
        FeedSession.current!.onSolved!(null);
        await settle();
        await root
            .read(dailyFiveProvider.notifier)
            .recordSlot(dayKey: dayKey, slot: 2, elapsedMs: 5000);
        expect(onDisk(), <int>{0});
        rows.full = false;
        FeedSession.current!.next();
        await settle();
        expect(onDisk(), <int>{0, 1, 2});
        expect(find.text('4 / 5'), findsOneWidget);

        // The last result is saved on the way back in: the day is finished.
        await root
            .read(dailyFiveProvider.notifier)
            .recordSlot(dayKey: dayKey, slot: 4, elapsedMs: 5000);
        rows.full = true;
        FeedSession.current!.onSolved!(null);
        await settle();
        await show(const SizedBox());
        rows.full = false;
        await show(const DailyFiveScreen());
        await settle();
        expect(onDisk(), hasLength(5));
        expect(find.text('DAILY FIVE COMPLETE'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      });
    }
  });
}
