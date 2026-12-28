import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '../data/deal_preferences.dart';
import '../data/game_tiers.dart';
import '../data/key_value_store.dart';
import '../data/repositories/game_stats_repository.dart';
import '../ui/features/feed/feed_session.dart';
import 'deal_preferences_provider.dart';
import 'game_stats_provider.dart';
import 'user_providers.dart';

/// Where the remembered tier lives. Overridden in `main` with the stats box,
/// which is opened before the first frame; the memory default keeps widget
/// tests and a device whose storage will not open working.
final Provider<GameTierStore> gameTierStoreProvider = Provider<GameTierStore>(
  (ref) => GameTierStore(MemoryKeyValueStore()),
);

/// Target solve time (120 seconds) under which two solves step a game up one
/// feed tier (`docs/FEED.md`).
const int feedStepUpTargetMs = 120 * 1000;

/// Bumped for one game when a size is chosen for a board that is about to open.
class TierRevision extends Notifier<int> {
  @override
  int build() => 0;

  /// Record that a size was chosen. The board watches this provider, so the
  /// bump is what makes it rebuild at the new tier. `state` is protected in
  /// Riverpod 3, so callers go through this instead of setting it.
  void bump() => state++;
}

final NotifierProviderFamily<TierRevision, int, String> tierRevisionProvider =
    NotifierProvider.family<TierRevision, int, String>((_) => TierRevision());

/// The tier [gameId] should open at.
///
/// Inside the feed (`FeedSession.inFeed`), the player's difficulty preference
/// and solve history pick the feed tier through
/// [DealPreferenceModel.resolveFeedTierIndex]. Daily Five (`fixedFeedSize`)
/// always opens at the easiest tier. Outside the feed, the game opens at the
/// player's remembered Stack tier.
T _startTier<T>(
  GameTierStore store,
  GameStat stat,
  String gameId,
  List<T> tiers,
  T fallback,
  String Function(T tier) key, {
  required DealPreferences preferences,
  required int overallFastSolves,
  required bool isLiked,
}) {
  final FeedSession? feed = FeedSession.current;
  if (feed != null && tiers.isNotEmpty) {
    if (feed.fixedFeedSize) return tiers.first;
    final int index = DealPreferenceModel.resolveFeedTierIndex(
      tierCount: tiers.length,
      fixedFeedSize: feed.fixedFeedSize,
      preference: preferences.difficulty,
      gameStat: stat,
      overallFastSolves: overallFastSolves,
      gameQuickSkips: preferences.quickSkips[gameId] ?? 0,
      isLiked: isLiked,
      targetMs: feedStepUpTargetMs,
    );
    return tiers[index];
  }

  final String? wanted = store.startFor(gameId);
  if (wanted != null) {
    for (final T tier in tiers) {
      if (key(tier) == wanted) return tier;
    }
  }
  return fallback;
}

extension GameTierRef on Ref {
  T startTier<T>(
    String gameId,
    List<T> tiers,
    T fallback,
    String Function(T tier) key,
  ) {
    watch(tierRevisionProvider(gameId));
    final Map<String, GameStat> allStats = read(gameStatsProvider);
    final GameStat stat =
        allStats[gameId] ?? GameStatsRepository.instance.statFor(gameId);
    final FeedSession? feed = FeedSession.current;
    final bool usePreferenceRules =
        feed != null && !feed.fixedFeedSize && tiers.length > 1;
    final DealPreferences preferences = usePreferenceRules
        ? read(dealPreferencesProvider)
        : const DealPreferences();
    final int overallFastSolves = usePreferenceRules
        ? DealPreferenceModel.overallFastSolvesFromStats(
            allStats.isNotEmpty ? allStats : GameStatsRepository.instance.stats,
            targetMs: feedStepUpTargetMs,
          )
        : 0;
    final bool isLiked =
        usePreferenceRules &&
        (read(userDataProvider).favoriteGameIds ?? const <String>[]).contains(
          gameId,
        );
    return _startTier(
      read(gameTierStoreProvider),
      stat,
      gameId,
      tiers,
      fallback,
      key,
      preferences: preferences,
      overallFastSolves: overallFastSolves,
      isLiked: isLiked,
    );
  }

  Future<void> rememberTier(String gameId, String tierId) =>
      read(gameTierStoreProvider).remember(gameId, tierId);
}

extension GameTierWidgetRef on WidgetRef {
  T startTier<T>(
    String gameId,
    List<T> tiers,
    T fallback,
    String Function(T tier) key,
  ) {
    watch(tierRevisionProvider(gameId));
    final Map<String, GameStat> allStats = read(gameStatsProvider);
    final GameStat stat =
        allStats[gameId] ?? GameStatsRepository.instance.statFor(gameId);
    final FeedSession? feed = FeedSession.current;
    final bool usePreferenceRules =
        feed != null && !feed.fixedFeedSize && tiers.length > 1;
    final DealPreferences preferences = usePreferenceRules
        ? read(dealPreferencesProvider)
        : const DealPreferences();
    final int overallFastSolves = usePreferenceRules
        ? DealPreferenceModel.overallFastSolvesFromStats(
            allStats.isNotEmpty ? allStats : GameStatsRepository.instance.stats,
            targetMs: feedStepUpTargetMs,
          )
        : 0;
    final bool isLiked =
        usePreferenceRules &&
        (read(userDataProvider).favoriteGameIds ?? const <String>[]).contains(
          gameId,
        );
    return _startTier(
      read(gameTierStoreProvider),
      stat,
      gameId,
      tiers,
      fallback,
      key,
      preferences: preferences,
      overallFastSolves: overallFastSolves,
      isLiked: isLiked,
    );
  }

  Future<void> rememberTier(String gameId, String tierId) =>
      read(gameTierStoreProvider).remember(gameId, tierId);
}
