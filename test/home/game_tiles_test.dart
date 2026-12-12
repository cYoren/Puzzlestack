import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/ui/features/home/discovery_home_screen.dart';
import 'package:puzzle/utils/l10n_game_helpers.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/core/preview/game_preview.dart';
import 'package:puzzle/ui/features/home/category_room_screen.dart';
import 'package:puzzle/utils/design_system.dart';

/// A room is a grid of game cards, and each card carries a mini board.
class _FakeRepository extends UserRepository {
  _FakeRepository({this.favorites = const []});

  final List<String> favorites;

  @override
  UserData getUserData() =>
      UserData.initial().copyWith(favoriteGameIds: favorites);

  @override
  Future<void> saveUserData(UserData data) async {}
}

Widget _app(String categoryId, {List<String> favorites = const []}) =>
    ProviderScope(
      overrides: [
        userRepositoryProvider.overrideWithValue(
          _FakeRepository(favorites: favorites),
        ),
      ],
      child: MaterialApp(
        theme: DesignSystem.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CategoryRoomScreen(categoryId: categoryId),
      ),
    );

Widget _homeApp({List<String> favorites = const []}) => ProviderScope(
  overrides: [
    userRepositoryProvider.overrideWithValue(
      _FakeRepository(favorites: favorites),
    ),
  ],
  child: MaterialApp(
    theme: DesignSystem.lightTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const DiscoveryHomeScreen(),
  ),
);

void _sizeTo(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width * 2, 1400);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
}

void main() {
  for (final double width in [320, 360, 800]) {
    testWidgets('the Logic room lays out at ${width.toInt()}dp', (
      tester,
    ) async {
      _sizeTo(tester, width);
      await tester.pumpWidget(_app('LOGIC'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(GameCardPreview), findsWidgets);

      // The grid is lazy: a tile that is one pixel too tall only throws once it
      // is built, so walk the whole room.
      for (int i = 0; i < 12; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -220));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'layout broke at scroll step $i, ${width.toInt()}dp',
        );
      }
    });
  }

  testWidgets('a favourite from the old archive is absent from the shelf', (
    tester,
  ) async {
    _sizeTo(tester, 400);
    await tester.pumpWidget(_homeApp(favorites: const ['distractor_matrix']));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(DiscoveryHomeScreen));
    final title = L10nGameHelpers.getGameTitle(context, 'distractor_matrix');
    expect(find.text(title), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
