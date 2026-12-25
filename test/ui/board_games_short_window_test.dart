import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/core/board/puzzle_board_view.dart';
import 'package:puzzle/ui/features/feed/feed_session.dart';
import 'package:puzzle/ui/features/feed/short_card_fit.dart';
import 'package:puzzle/utils/design_system.dart';
import 'package:puzzle/ui/features/games/abcd/abcd_screen.dart';
import 'package:puzzle/ui/features/games/ascent/ascent_screen.dart';
import 'package:puzzle/ui/features/games/boats/boats_screen.dart';
import 'package:puzzle/ui/features/games/bricks/bricks_screen.dart';
import 'package:puzzle/ui/features/games/clusters/clusters_screen.dart';
import 'package:puzzle/ui/features/games/crossing/crossing_screen.dart';
import 'package:puzzle/ui/features/games/cube/cube_screen.dart';
import 'package:puzzle/ui/features/games/dominosa/dominosa_screen.dart';
import 'package:puzzle/ui/features/games/futoshiki/futoshiki_screen.dart';
import 'package:puzzle/ui/features/games/galaxies/galaxies_screen.dart';
import 'package:puzzle/ui/features/games/inertia/inertia_screen.dart';
import 'package:puzzle/ui/features/games/kurodoko/kurodoko_screen.dart';
import 'package:puzzle/ui/features/games/lights_out/lights_out_screen.dart';
import 'package:puzzle/ui/features/games/magnets/magnets_screen.dart';
import 'package:puzzle/ui/features/games/map/map_screen.dart';
import 'package:puzzle/ui/features/games/mathrax/mathrax_screen.dart';
import 'package:puzzle/ui/features/games/netslide/netslide_screen.dart';
import 'package:puzzle/ui/features/games/pegs/pegs_screen.dart';
import 'package:puzzle/ui/features/games/rome/rome_screen.dart';
import 'package:puzzle/ui/features/games/salad/salad_screen.dart';
import 'package:puzzle/ui/features/games/same_game/same_game_screen.dart';
import 'package:puzzle/ui/features/games/seismic/seismic_screen.dart';
import 'package:puzzle/ui/features/games/signpost/signpost_screen.dart';
import 'package:puzzle/ui/features/games/skyscrapers/skyscrapers_screen.dart';
import 'package:puzzle/ui/features/games/slitherlink/slitherlink_screen.dart';
import 'package:puzzle/ui/features/games/sudoku/sudoku_screen.dart';
import 'package:puzzle/ui/features/games/tents_and_trees/tents_and_trees_screen.dart';
import 'package:puzzle/ui/features/games/twiddle/twiddle_screen.dart';
import 'package:puzzle/ui/features/games/water_sort/water_sort_screen.dart';

/// Every game drawn on a PuzzleBoardView, inside a deal card the shape a short
/// desktop window gives (1280x720: about 560x496; 1024x600: about 520x380), and
/// a phone's portrait card. Before ShortCardFit, 26 of them ran off the bottom.
class _FakeRepository extends UserRepository {
  @override
  UserData getUserData() => UserData.initial();

  @override
  Future<void> saveUserData(UserData data) async {}
}

void main() {
  final screens = <String, Widget Function()>{
    'Abcd': () => const AbcdScreen(),
    'Ascent': () => const AscentScreen(),
    'Boats': () => const BoatsScreen(),
    'Bricks': () => const BricksScreen(),
    'Clusters': () => const ClustersScreen(),
    'Crossing': () => const CrossingScreen(),
    'Cube': () => const CubeScreen(),
    'Dominosa': () => const DominosaScreen(),
    'Futoshiki': () => const FutoshikiScreen(),
    'Galaxies': () => const GalaxiesScreen(),
    'Inertia': () => const InertiaScreen(),
    'Kurodoko': () => const KurodokoScreen(),
    'LightsOut': () => const LightsOutScreen(),
    'Magnets': () => const MagnetsScreen(),
    'Map': () => const MapScreen(),
    'Mathrax': () => const MathraxScreen(),
    'Netslide': () => const NetslideScreen(),
    'Pegs': () => const PegsScreen(),
    'Rome': () => const RomeScreen(),
    'Salad': () => const SaladScreen(),
    'SameGame': () => const SameGameScreen(),
    'Seismic': () => const SeismicScreen(),
    'Signpost': () => const SignpostScreen(),
    'Skyscrapers': () => const SkyscrapersScreen(),
    'Slitherlink': () => const SlitherlinkScreen(),
    'Sudoku': () => const SudokuScreen(),
    'TentsAndTrees': () => const TentsAndTreesScreen(),
    'Twiddle': () => const TwiddleScreen(),
    'WaterSort': () => const WaterSortScreen(),
  };
  const cards = <String, Size>{
    '1280x720 window': Size(560, 496),
    '1024x600 window': Size(520, 380),
    'phone': Size(360, 520),
  };

  tearDown(() {
    while (FeedSession.current != null) {
      FeedSession.deactivate(FeedSession.current!);
    }
  });

  test('only a landscape card shorter than the design height is scaled', () {
    expect(ShortCardFit.scales(const Size(560, 496)), isTrue);
    expect(ShortCardFit.scales(const Size(520, 380)), isTrue);
    expect(ShortCardFit.scales(const Size(360, 520)), isFalse);
    expect(ShortCardFit.scales(const Size(560, 640)), isFalse);
  });

  for (final screen in screens.entries) {
    for (final card in cards.entries) {
      testWidgets('${screen.key} fits a deal card in a ${card.key}', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        FeedSession.activate(
          FeedSession(
            next: () {},
            restart: () {},
            close: () {},
            isRoute: false,
            seedFor: (_) => 12345,
          ),
        );
        final key = GlobalKey();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              userRepositoryProvider.overrideWithValue(_FakeRepository()),
            ],
            child: MaterialApp(
              theme: DesignSystem.lightTheme,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Center(
                child: SizedBox.fromSize(
                  key: key,
                  size: card.value,
                  child: ShortCardFit(child: screen.value()),
                ),
              ),
            ),
          ),
        );
        final board = find.byWidgetPredicate((w) => w is PuzzleBoardView);
        for (var i = 0; i < 40 && board.evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        final area = tester.getRect(find.byKey(key));
        final rect = tester.getRect(board.first);
        expect(rect.bottom, lessThanOrEqualTo(area.bottom + 0.5));
        expect(rect.top, greaterThanOrEqualTo(area.top - 0.5));
        await tester.pumpWidget(const SizedBox.shrink());
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
      });
    }
  }
}
