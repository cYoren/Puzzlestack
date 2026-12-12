import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:puzzle/data/game_registry.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/game_stats_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/game_stats_provider.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/stats/stats_screen.dart';

class _SavedStats extends GameStatsNotifier {
  @override
  Map<String, GameStat> build() => {
    'n_back': const GameStat(solves: 9, times: [1000]),
    allGamesMetadata.first.id: const GameStat(solves: 2, times: [2000]),
  };
}

class _SavedUserData extends UserDataNotifier {
  @override
  UserData build() => UserData.initial().copyWith(totalSolved: 11);
}

void main() {
  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('puzzlestack_stats');
    Hive.init(dir.path);
  });
  tearDown(() async => Hive.close());

  testWidgets('pace card omits archived solves but retains saved records', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: [
        gameStatsProvider.overrideWith(_SavedStats.new),
        userDataProvider.overrideWith(_SavedUserData.new),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: StatsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('STREAK SOLVES'), findsOneWidget);
    expect(find.text('11'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('YOUR PACE'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('2x'), findsOneWidget);
    expect(find.text('9x'), findsNothing);
    expect(container.read(gameStatsProvider)['n_back']?.solves, 9);
    expect(tester.takeException(), isNull);
  });
}
