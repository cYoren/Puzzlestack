import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/models/game_streak.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/data/storage_health.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/pick_providers.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/main_shell/main_shell.dart';
import 'package:puzzle/utils/design_system.dart';

class _FakeUserRepository extends UserRepository {
  @override
  UserData getUserData() => UserData.initial();

  bool full = true;

  @override
  Future<void> saveUserData(UserData data) async {
    if (full) throw StateError('disk full');
  }

  @override
  Future<void> saveAllGameStreaks(List<GameStreak> streaks) async {
    if (full) throw StateError('disk full');
  }
}

void main() {
  setUp(() async {
    StorageHealth.instance.reset();
    final Directory dir = await Directory.systemTemp.createTemp('notice');
    Hive.init(dir.path);
  });

  tearDown(() async {
    StorageHealth.instance.reset();
    await Hive.close();
  });

  for (final (String name, Size size) in <(String, Size)>[
    ('phone', const Size(390, 844)),
    ('tablet', const Size(900, 1600)),
    ('desktop', const Size(1280, 720)),
  ]) {
    testWidgets('a finish that is not saved can be saved again at $name size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final _FakeUserRepository users = _FakeUserRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userRepositoryProvider.overrideWithValue(users),
            pickStoreProvider.overrideWithValue(MemoryKeyValueStore()),
          ],
          child: MaterialApp(
            theme: DesignSystem.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const MainShell(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(MainShell)),
        listen: false,
      );
      final Finder notice = find.byKey(
        const ValueKey<String>('completion_save_failed'),
      );
      await container.read(gameStreakProvider.notifier).completeGame('sudoku');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(notice, findsOneWidget);
      expect(tester.getRect(notice).right, lessThanOrEqualTo(size.width));
      expect(container.read(userDataProvider).totalSolved, 0);

      // Still full: the offer comes back instead of going away in silence.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byType(SnackBarAction));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 3),
      );
      expect(notice, findsOneWidget);

      users.full = false;
      await tester.tap(find.byType(SnackBarAction));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(notice, findsNothing);
      expect(container.read(userDataProvider).totalSolved, 1);
      expect(container.read(unsavedFinishesProvider), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('the damaged data notice shows at $name size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      StorageHealth.instance.reportDamaged();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
            pickStoreProvider.overrideWithValue(MemoryKeyValueStore()),
          ],
          child: MaterialApp(
            theme: DesignSystem.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const MainShell(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final Finder notice = find.byKey(
        const ValueKey<String>('storage_damage_notice'),
      );
      expect(notice, findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  }
}
