import 'game_tiers.dart';
import 'key_value_store.dart';
import 'picks/pick_ledger.dart';
import 'purchase/plus_store.dart';
import 'repositories/game_stats_repository.dart';
import 'repositories/user_repository.dart';

/// The stores the first frame reads.
class AppStores {
  const AppStores({
    required this.userRepository,
    required this.plusStore,
    required this.pickStore,
    required this.gameTierStore,
  });

  final UserRepository userRepository;
  final KeyValueStore plusStore;
  final KeyValueStore pickStore;
  final GameTierStore gameTierStore;
}

/// Opens the stores needed before [runApp].
///
/// The user boxes, the stats box, the Plus row and today's picks live in
/// different Hive files, so they open together: launch waits for the slowest
/// file, not the sum of all of them. The tier store shares the stats box, so it
/// opens after the stats box finishes and reuses it. A box that cannot open
/// falls back to the session store the caller already expects.
Future<AppStores> openAppStores({
  UserRepository? userRepository,
  Future<void> Function()? initUserRepository,
  Future<void> Function()? initGameStats,
  Future<KeyValueStore?> Function(String name)? openStore,
}) async {
  final UserRepository users = userRepository ?? UserRepository();
  final Future<void> Function() initUsers = initUserRepository ?? users.init;
  final Future<void> Function() initStats =
      initGameStats ?? GameStatsRepository.instance.init;
  final Future<KeyValueStore?> Function(String name) open =
      openStore ?? HiveKeyValueStore.open;

  final Future<void> statsReady = initStats();
  // The tier store shares the stats box, so it starts as soon as that box is
  // ready instead of waiting for the unrelated user boxes too.
  final Future<KeyValueStore?> tierStoreFuture = statsReady.then(
    (_) => open(GameTierStore.boxName),
  );

  final (_, _, KeyValueStore? plusStore, KeyValueStore? pickStore) = await (
    initUsers(),
    statsReady,
    open(PlusStore.boxName),
    open(PickLedger.boxName),
  ).wait;

  final GameTierStore gameTierStore = GameTierStore(
    await tierStoreFuture ?? SessionKeyValueStore(),
  );

  return AppStores(
    userRepository: users,
    plusStore: plusStore ?? SessionKeyValueStore(),
    pickStore: pickStore ?? SessionKeyValueStore(),
    gameTierStore: gameTierStore,
  );
}
