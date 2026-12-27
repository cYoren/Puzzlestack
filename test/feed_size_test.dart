import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/deal_preferences.dart';
import 'package:puzzle/data/game_tiers.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/models/game_streak.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/game_stats_repository.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/providers/deal_preferences_provider.dart';
import 'package:puzzle/providers/game_stats_provider.dart';
import 'package:puzzle/providers/game_tier_provider.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/feed/feed_session.dart';
import 'package:puzzle/ui/features/games/futoshiki/futoshiki_engine.dart';
import 'package:puzzle/ui/features/games/futoshiki/futoshiki_provider.dart';
import 'package:puzzle/ui/features/games/lights_out/lights_out_engine.dart';
import 'package:puzzle/ui/features/games/lights_out/lights_out_provider.dart';
import 'package:puzzle/ui/features/games/minesweeper/minesweeper_provider.dart';
import 'package:puzzle/ui/features/games/nonogram/nonogram_provider.dart';
import 'package:puzzle/ui/features/games/sudoku/sudoku_provider.dart';
import 'package:puzzle/ui/features/games/word_search/word_search_provider.dart';

class _SeededStatsNotifier extends GameStatsNotifier {
  _SeededStatsNotifier(this._initial);
  final Map<String, GameStat> _initial;

  @override
  Map<String, GameStat> build() => _initial;
}

class _FakeUserRepository extends UserRepository {
  _FakeUserRepository({List<String> favorites = const <String>[]})
    : _data = UserData.initial().copyWith(favoriteGameIds: favorites);

  final UserData _data;

  @override
  UserData getUserData() => _data;

  @override
  Future<void> saveUserData(UserData data) async {}

  @override
  List<GameStreak> getAllGameStreaks() => const [];

  @override
  Future<void> saveGameCompletion(UserData userData, GameStreak streak) async {}
}

void main() {
  tearDown(() {
    while (FeedSession.current != null) {
      FeedSession.deactivate(FeedSession.current!);
    }
  });

  test('ladder games open at easy in the feed without overwriting Stack tier, '
      'and step up after two solves under 120s', () async {
    final MemoryKeyValueStore tierRows = MemoryKeyValueStore();
    await GameTierStore(tierRows).remember('futoshiki', 'hard');

    // Outside the feed: uses remembered Stack tier ('hard').
    final ProviderContainer stackContainer = ProviderContainer(
      overrides: [
        gameTierStoreProvider.overrideWithValue(GameTierStore(tierRows)),
      ],
    );
    addTearDown(stackContainer.dispose);
    expect(
      stackContainer.read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.hard,
    );

    // Inside the feed with 0 solves: opens at feed tier ('easy', 4x4) and keeps
    // 'hard' untouched in storage.
    final FeedSession feed = FeedSession(
      next: () {},
      restart: () {},
      close: () {},
      isRoute: false,
    );
    FeedSession.activate(feed);

    final ProviderContainer feedContainer = ProviderContainer(
      overrides: [
        gameTierStoreProvider.overrideWithValue(GameTierStore(tierRows)),
      ],
    );
    addTearDown(feedContainer.dispose);
    expect(
      feedContainer.read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.easy,
    );
    expect(
      feedContainer.read(lightsOutProvider).difficulty,
      LightsOutDifficulty.easy,
    );
    expect(GameTierStore(tierRows).tierFor('futoshiki'), 'hard');

    // Suspending the feed (when launching from Stack) restores 'hard'.
    final release = FeedSession.suspend();
    feedContainer.read(tierRevisionProvider('futoshiki').notifier).state++;
    expect(
      feedContainer.read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.hard,
    );
    release();

    // After two timed solves <= 120s, feed steps up one rung to 'medium'.
    final ProviderContainer steppedContainer = ProviderContainer(
      overrides: [
        gameTierStoreProvider.overrideWithValue(GameTierStore(tierRows)),
        gameStatsProvider.overrideWith(
          () => _SeededStatsNotifier({
            'futoshiki': const GameStat(solves: 2, times: [45000, 62000]),
          }),
        ),
      ],
    );
    addTearDown(steppedContainer.dispose);
    expect(
      steppedContainer.read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.medium,
    );
  });

  test(
    'classic generators use feed sizes inside FeedSession and full sizes outside',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();

      final FeedSession feed = FeedSession(
        next: () {},
        restart: () {},
        close: () {},
        isRoute: false,
        seedFor: (_) => 12345,
      );
      FeedSession.activate(feed);

      final ProviderContainer inFeed = ProviderContainer(
        overrides: [
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
        ],
      );
      addTearDown(inFeed.dispose);

      inFeed.listen(sudokuProvider, (_, _) {}, fireImmediately: true);
      inFeed.listen(nonogramProvider, (_, _) {}, fireImmediately: true);
      inFeed.listen(minesweeperProvider, (_, _) {}, fireImmediately: true);
      inFeed.listen(wordSearchProvider, (_, _) {}, fireImmediately: true);

      final SudokuState sudokuFeed = await inFeed.read(sudokuProvider.future);
      expect(sudokuFeed.currentBoard.length, 4);

      // Sudoku hint fills one cell cleanly.
      final int beforeZeros = sudokuFeed.currentBoard
          .expand((r) => r)
          .where((v) => v == 0)
          .length;
      inFeed.read(sudokuProvider.notifier).hint();
      final int afterZeros = inFeed
          .read(sudokuProvider)
          .value!
          .currentBoard
          .expand((r) => r)
          .where((v) => v == 0)
          .length;
      expect(afterZeros, beforeZeros - 1);

      final NonogramState nonogramFeed = await inFeed.read(
        nonogramProvider.future,
      );
      expect(nonogramFeed.size, 5);

      final MinesweeperState minesFeed = inFeed.read(minesweeperProvider);
      expect(minesFeed.rows, 6);
      expect(minesFeed.cols, 6);
      expect(minesFeed.minesRemaining, 5);

      await inFeed.read(wordSearchProvider.notifier).initGame();
      final WordSearchState wsFeed = inFeed.read(wordSearchProvider);
      expect(wsFeed.board!.size, 6);
      expect(wsFeed.board!.words.length, lessThanOrEqualTo(4));

      // Deactivating feed restores Stack sizes.
      FeedSession.deactivate(feed);
      final ProviderContainer inStack = ProviderContainer(
        overrides: [
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
        ],
      );
      addTearDown(inStack.dispose);
      final MinesweeperState minesStack = inStack.read(minesweeperProvider);
      expect(minesStack.rows, 10);
      expect(minesStack.cols, 8);
      expect(minesStack.minesRemaining, 12);
    },
  );

  test('feed tier follows preference, speed, skips and favorites', () async {
    final FeedSession feed = FeedSession(
      next: () {},
      restart: () {},
      close: () {},
      isRoute: false,
    );
    FeedSession.activate(feed);

    ProviderContainer build({
      required DifficultyPreference difficulty,
      Map<String, int> quickSkips = const <String, int>{},
      Map<String, GameStat> stats = const <String, GameStat>{},
      List<String> favorites = const <String>[],
    }) {
      final MemoryKeyValueStore prefRows =
          MemoryKeyValueStore(<String, Object?>{
            DealPreferencesStore.storageKey: DealPreferences(
              onboardingCompleted: true,
              difficulty: difficulty,
              quickSkips: quickSkips,
            ).toJson(),
          });
      final ProviderContainer container = ProviderContainer(
        overrides: [
          gameTierStoreProvider.overrideWithValue(
            GameTierStore(MemoryKeyValueStore()),
          ),
          dealPreferencesStoreProvider.overrideWithValue(
            DealPreferencesStore(prefRows),
          ),
          gameStatsProvider.overrideWith(() => _SeededStatsNotifier(stats)),
          userRepositoryProvider.overrideWithValue(
            _FakeUserRepository(favorites: favorites),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    GameStat fastSolves(int count) =>
        GameStat(solves: count, times: List<int>.filled(count, 50000));
    GameStat steadySolves(int count) =>
        GameStat(solves: count, times: List<int>.filled(count, 100000));

    // Balanced steps easy -> medium -> hard.
    expect(
      build(
        difficulty: DifficultyPreference.balanced,
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.easy,
    );
    expect(
      build(
        difficulty: DifficultyPreference.balanced,
        stats: <String, GameStat>{'futoshiki': fastSolves(2)},
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.medium,
    );
    expect(
      build(
        difficulty: DifficultyPreference.balanced,
        stats: <String, GameStat>{'futoshiki': steadySolves(5)},
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.hard,
    );
    // Three brisk solves (<= 75s) also promote balanced straight to hard.
    expect(
      build(
        difficulty: DifficultyPreference.balanced,
        stats: <String, GameStat>{'futoshiki': fastSolves(3)},
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.hard,
    );

    // Liked bonus at four steady solves (<= 120s, > 75s) pushes balanced to hard.
    expect(
      build(
        difficulty: DifficultyPreference.balanced,
        stats: <String, GameStat>{'futoshiki': steadySolves(4)},
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.medium,
    );
    expect(
      build(
        difficulty: DifficultyPreference.balanced,
        stats: <String, GameStat>{'futoshiki': steadySolves(4)},
        favorites: const <String>['futoshiki'],
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.hard,
    );

    // Gentle needs four fast solves and backs off when skipped twice.
    expect(
      build(
        difficulty: DifficultyPreference.gentle,
        stats: <String, GameStat>{'futoshiki': fastSolves(3)},
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.easy,
    );
    expect(
      build(
        difficulty: DifficultyPreference.gentle,
        stats: <String, GameStat>{'futoshiki': fastSolves(4)},
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.medium,
    );
    expect(
      build(
        difficulty: DifficultyPreference.gentle,
        stats: <String, GameStat>{'futoshiki': fastSolves(4)},
        quickSkips: const <String, int>{'futoshiki': 2},
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.easy,
    );

    // Challenging starts medium, steps to hard, and ignores assisted solves.
    expect(
      build(
        difficulty: DifficultyPreference.challenging,
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.medium,
    );
    expect(
      build(
        difficulty: DifficultyPreference.challenging,
        stats: <String, GameStat>{'futoshiki': fastSolves(1)},
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.hard,
    );
    expect(
      build(
        difficulty: DifficultyPreference.challenging,
        stats: <String, GameStat>{
          'futoshiki': const GameStat(
            solves: 2,
            assisted: 2,
            times: <int>[50000, 50000],
          ),
        },
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.medium,
    );
    expect(
      build(
        difficulty: DifficultyPreference.balanced,
        stats: <String, GameStat>{
          'futoshiki': const GameStat(
            solves: 5,
            assisted: 5,
            times: <int>[40000, 40000, 40000, 40000, 40000],
          ),
        },
      ).read(futoshikiProvider).difficulty,
      FutoshikiDifficulty.easy,
    );
  });

  test(
    'mixed fast assisted and slow unassisted solves stay easy in Balanced feed',
    () async {
      final FeedSession feed = FeedSession(
        next: () {},
        restart: () {},
        close: () {},
        isRoute: false,
      );
      FeedSession.activate(feed);

      GameStat mixed = const GameStat();
      for (int i = 0; i < 3; i++) {
        mixed = mixed.record(40000, assisted: true);
      }
      mixed = mixed.record(200000).record(200000);

      final MemoryKeyValueStore prefRows =
          MemoryKeyValueStore(<String, Object?>{
            DealPreferencesStore.storageKey: const DealPreferences(
              onboardingCompleted: true,
              difficulty: DifficultyPreference.balanced,
            ).toJson(),
          });
      final ProviderContainer container = ProviderContainer(
        overrides: [
          gameTierStoreProvider.overrideWithValue(
            GameTierStore(MemoryKeyValueStore()),
          ),
          dealPreferencesStoreProvider.overrideWithValue(
            DealPreferencesStore(prefRows),
          ),
          gameStatsProvider.overrideWith(
            () => _SeededStatsNotifier(<String, GameStat>{'futoshiki': mixed}),
          ),
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(futoshikiProvider).difficulty,
        FutoshikiDifficulty.easy,
      );
    },
  );

  test(
    'Daily Five fixedFeedSize stays easy on Challenging and many solves',
    () async {
      final FeedSession daily = FeedSession(
        next: () {},
        restart: () {},
        close: () {},
        isRoute: true,
        fixedFeedSize: true,
      );
      FeedSession.activate(daily);

      final MemoryKeyValueStore prefRows = MemoryKeyValueStore(
        <String, Object?>{
          DealPreferencesStore.storageKey: const DealPreferences(
            onboardingCompleted: true,
            difficulty: DifficultyPreference.challenging,
            quickSkips: <String, int>{'futoshiki': 5},
          ).toJson(),
        },
      );
      final ProviderContainer container = ProviderContainer(
        overrides: [
          gameTierStoreProvider.overrideWithValue(
            GameTierStore(MemoryKeyValueStore()),
          ),
          dealPreferencesStoreProvider.overrideWithValue(
            DealPreferencesStore(prefRows),
          ),
          gameStatsProvider.overrideWith(
            () => _SeededStatsNotifier(<String, GameStat>{
              'futoshiki': GameStat(
                solves: 10,
                times: List<int>.filled(10, 30000),
              ),
              'lights_out': GameStat(
                solves: 10,
                times: List<int>.filled(10, 30000),
              ),
            }),
          ),
          userRepositoryProvider.overrideWithValue(
            _FakeUserRepository(favorites: const <String>['futoshiki']),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(futoshikiProvider).difficulty,
        FutoshikiDifficulty.easy,
      );
      expect(
        container.read(lightsOutProvider).difficulty,
        LightsOutDifficulty.easy,
      );
    },
  );
}
