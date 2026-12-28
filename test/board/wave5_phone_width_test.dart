import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/l10n/app_localizations_en.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/games/rule_grids/rule_grids_engine.dart';
import 'package:puzzle/ui/features/games/rule_grids/rule_grids_provider.dart';
import 'package:puzzle/ui/features/games/rule_grids/rule_grids_screen.dart';
import 'package:puzzle/ui/features/games/shared/board_game_scaffold.dart';
import 'package:puzzle/utils/design_system.dart';

/// Wave 5 boards at a 320dp phone. game_audit only lays out the first
/// deal, so a wide Rule Grids task or a long Mate in One status could
/// overflow unseen; these pin every task and every status message.
class _FakeRepository extends UserRepository {
  @override
  UserData getUserData() => UserData.initial();

  @override
  Future<void> saveUserData(UserData data) async {}
}

Widget _app(Widget child) => ProviderScope(
  overrides: [userRepositoryProvider.overrideWithValue(_FakeRepository())],
  child: MaterialApp(
    theme: DesignSystem.lightTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  ),
);

void main() {
  testWidgets('every Rule Grids task lays out on a 320dp phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1280);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const RuleGridsScreen()));
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(RuleGridsScreen)),
    );
    for (var i = 0; i < kRuleGridsTaskCount; i++) {
      container.read(ruleGridsProvider.notifier).loadTask(i);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'task ${i + 1}');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('every Mate in One status fits the 320dp stat strip', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1280);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final l10n = AppLocalizationsEn();
    for (final message in [
      l10n.mateInOneWhiteToMove,
      l10n.mateInOneNotCheck,
      l10n.mateInOneCheckNotMate,
      l10n.mateInOneIllegal,
    ]) {
      // The scaffold pads the strip by spaceLG on each side.
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DesignSystem.spaceLG,
              ),
              child: Align(
                alignment: Alignment.topLeft,
                child: GameStat(label: '', value: message),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: message);
    }
  });
}
