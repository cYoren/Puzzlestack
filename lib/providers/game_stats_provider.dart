import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/game_stats_repository.dart';

/// The local record for every game, as one map.
///
/// A hand-written notifier instead of `@riverpod`: adding a stat must not cost
/// a code-generation pass over the whole app.
final gameStatsProvider =
    NotifierProvider<GameStatsNotifier, Map<String, GameStat>>(
  GameStatsNotifier.new,
);

class GameStatsNotifier extends Notifier<Map<String, GameStat>> {
  @override
  Map<String, GameStat> build() => GameStatsRepository.instance.stats;

  /// Re-reads after a full reset.
  void reload() => state = GameStatsRepository.instance.stats;

  GameStat statFor(String gameId) =>
      state[gameId] ?? GameStatsRepository.instance.statFor(gameId);

  /// The game's best time beats this share of the player's own solves, or null
  /// while there is not enough history to say anything honest.
  int? fasterThan(String gameId) => statFor(gameId).fasterThan;

  /// Records one solve and answers whether the row is on disk.
  Future<bool> recordChecked(
    String gameId,
    Duration elapsed, {
    bool assisted = false,
  }) async {
    final GameStat? next = await GameStatsRepository.instance.recordChecked(
      gameId,
      elapsed,
      assisted: assisted,
    );
    if (next == null) return false;
    state = {...state, gameId: next};
    return true;
  }

  Future<void> record(
    String gameId,
    Duration elapsed, {
    bool assisted = false,
  }) async {
    await recordChecked(gameId, elapsed, assisted: assisted);
  }

  /// Puts back a stat row rolled back after a failed completion.
  Future<void> restore(String gameId, GameStat oldStat) async {
    final bool restored =
        await GameStatsRepository.instance.restoreStat(gameId, oldStat);
    if (restored) state = GameStatsRepository.instance.stats;
  }
}
