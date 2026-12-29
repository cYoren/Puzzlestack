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

  /// Records one solve and answers whether it is on disk
  /// ([GameStatsRepository.record]).
  Future<bool> record(
    String gameId,
    Duration elapsed, {
    bool assisted = false,
    int? solvesAfter,
  }) async {
    final bool saved = await GameStatsRepository.instance.record(
      gameId,
      elapsed,
      assisted: assisted,
      solvesAfter: solvesAfter,
    );
    if (saved) state = GameStatsRepository.instance.stats;
    return saved;
  }
}
