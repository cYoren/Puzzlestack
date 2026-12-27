import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../data/game_categories.dart';
import '../../../data/game_metadata.dart';
import '../../../data/game_profiles.dart';
import 'deal_order.dart';

/// The order the feed deals puzzles in.
///
/// Every pass deals each eligible puzzle once before reshuffling, ordered in
/// the `Think Word Think Snap` rhythm from [deal_order.dart] so adjacent cards
/// vary kind and family while keeping the "n / total" counter exact.
class FeedDeck {
  FeedDeck({
    this.categoryId,
    Set<String> hidden = const {},
    Random? random,
    DealHistory? history,
    this.includeFirstTen = false,
    this.pinnedFirstId,
    SeedHistoryStore? seedStore,
    DateTime Function()? now,
  }) : _random = random ?? Random(),
       _hidden = hidden,
       _history = history ?? const DealHistory(),
       _seedStore = seedStore,
       _now = now ?? DateTime.now {
    _pool = _buildPool();
    _refill(firstPass: true);
  }

  /// When set, the deck deals only from this category.
  final String? categoryId;

  /// When true and `history.cardsSeen == 0` with `categoryId == null`, the
  /// first pass leads with [firstTenIds].
  final bool includeFirstTen;

  /// Optional game pinned to slot 0 (`FeedScreen.startGameId`) so slots 1..N
  /// never collide with slot 0.
  final String? pinnedFirstId;

  // Remember how this deal started. Card counts advance while a new player
  // is still in the opening hand, and returning players never enter it.
  late bool _hasOpeningHand;
  final Random _random;
  final Set<String> _hidden;
  DealHistory _history;
  final SeedHistoryStore? _seedStore;
  final DateTime Function() _now;

  late List<GameMetadata> _pool;

  /// Cards left in the current pass, popped from the end.
  final List<GameMetadata> _bag = [];

  /// Dealt cards, by feed index.
  final Map<int, GameMetadata> _dealt = {};

  /// Per-card deterministic seeds keyed by `index:gameId` so revisiting a card
  /// or previewing upcoming cards deals the exact same board per slot, and new
  /// deals avoid 30-day repeats.
  final Map<String, int> _seeds = {};

  List<GameMetadata> _buildPool() {
    final Set<String> combinedHidden = <String>{
      ..._hidden,
      ..._history.blocked,
    };
    List<GameMetadata> source = GameFeed.feedPool(exclude: combinedHidden);
    if (!_history.supportsWordCards && categoryId != 'WORD') {
      final List<GameMetadata> nonWord = source
          .where((g) => cardKindOf(g.id) != CardKind.word)
          .toList(growable: false);
      if (nonWord.isNotEmpty) source = nonWord;
    }
    final List<GameMetadata> filtered = categoryId == null
        ? source
        : source.where((g) => g.category == categoryId).toList(growable: false);
    if (filtered.isNotEmpty) return filtered;

    // Hiding is a preference, not a way to empty the app.
    final List<GameMetadata> fallback = categoryId == null
        ? GameFeed.feedPool()
        : GameFeed.feedPool()
              .where((g) => g.category == categoryId)
              .toList(growable: false);
    return fallback.isEmpty ? GameFeed.feedPool() : fallback;
  }

  /// Updates history weights, locale eligibility, blocked games, and learned
  /// or chosen deal preferences.
  ///
  /// When the eligible language, blocked set or prefs change, or
  /// [reweightFuture] is set, future cards are re-ordered. With
  /// [keepThroughIndex] below zero the whole deal restarts from card 0 (used
  /// when onboarding completes). Otherwise cards at or below [keepThroughIndex]
  /// stay untouched and only the remaining pass is re-ordered. No card ever
  /// repeats inside a pass.
  void updateHistory(
    DealHistory next, {
    int keepThroughIndex = -1,
    bool reweightFuture = false,
  }) {
    final bool poolChanged =
        next.supportsWordCards != _history.supportsWordCards ||
        !setEquals(next.blocked, _history.blocked);
    final bool preferencesChanged =
        !setEquals(next.preferredTastes, _history.preferredTastes) ||
        next.difficulty != _history.difficulty ||
        !setEquals(next.liked, _history.liked) ||
        !setEquals(next.disliked, _history.disliked) ||
        !mapEquals(next.quickSkips, _history.quickSkips);
    _history = next;
    if (!poolChanged && !reweightFuture && !preferencesChanged) return;

    if (keepThroughIndex < 0) {
      _pool = _buildPool();
      _dealt.clear();
      _seeds.clear();
      _refill(firstPass: true);
      return;
    }

    if (poolChanged) {
      _pool = _buildPool();
    }
    _dealt.removeWhere((int idx, _) => idx > keepThroughIndex);
    _seeds.removeWhere((String key, _) {
      final int sep = key.indexOf(':');
      if (sep <= 0) return true;
      final int? idx = int.tryParse(key.substring(0, sep));
      return idx == null || idx > keepThroughIndex;
    });

    final int keptCount = _dealt.length;
    if (keptCount == 0) {
      _refill(firstPass: true);
      return;
    }

    final int passSize = _pool.length;
    final int slotsLeftInPass = keptCount % passSize == 0
        ? 0
        : passSize - (keptCount % passSize);
    if (slotsLeftInPass == 0) {
      _bag.clear();
      return;
    }
    final int passStart = (keptCount ~/ passSize) * passSize;
    final Set<String> seenInCurrentPass = <String>{
      for (int i = passStart; i < keptCount; i++)
        if (_dealt[i] != null) _dealt[i]!.id,
    };
    final List<GameMetadata> remaining = _pool
        .where((GameMetadata g) => !seenInCurrentPass.contains(g.id))
        .toList(growable: false);
    if (remaining.isEmpty) {
      _bag.clear();
      return;
    }
    final List<String> remainingLeading =
        (_hasOpeningHand && passStart == 0 && keptCount < firstTenIds.length)
        ? <String>[
            for (final String id in firstTenFor(_history))
              if (!seenInCurrentPass.contains(id)) id,
          ]
        : const <String>[];
    final List<GameMetadata> ordered = orderPassByRhythm<GameMetadata>(
      pool: remaining,
      idOf: (GameMetadata g) => g.id,
      history: _history,
      random: _random,
      recent: _recentIds,
      leadingIds: remainingLeading,
      startingBeat: keptCount,
    );
    final List<GameMetadata> tail = ordered.length > slotsLeftInPass
        ? ordered.sublist(0, slotsLeftInPass)
        : ordered;
    _bag
      ..clear()
      ..addAll(tail.reversed);
  }

  /// The size of one full pass, for the "n / total" counter.
  int get deckSize => _pool.length;

  /// The card at [index], dealing further cards lazily.
  GameMetadata gameAt(int index) {
    if (index < 0) return _pool.first;
    while (_dealt.length <= index) {
      _deal();
    }
    return _dealt[index]!;
  }

  /// Deterministic seed for the card at [index], avoiding 30-day repeats when a
  /// [SeedHistoryStore] is attached.
  int seedAt(int index, String gameId) {
    final int safeIndex = index < 0 ? 0 : index;
    final String key = '$safeIndex:$gameId';
    return _seeds.putIfAbsent(key, () {
      final SeedHistoryStore? store = _seedStore;
      if (store != null) {
        return store.nextSeed(gameId: gameId, today: _now(), random: _random);
      }
      return _random.nextInt(0x7fffffff - 1) + 1;
    });
  }

  /// Drops the cached seed for [index] so an explicit replay in the Deal draws
  /// a fresh puzzle instance.
  void rerollSeed(int index, String gameId) {
    final int safeIndex = index < 0 ? 0 : index;
    _seeds.remove('$safeIndex:$gameId');
  }

  /// Where this card sits in its pass (1-based), for the "042 / 115" counter.
  int positionInDeck(int index) => index.abs() % deckSize + 1;

  // Use the full eligible deck to cap spacing, even when reordering only
  // a few cards. updateHistory has already discarded face-down previews.
  List<String> get _recentIds {
    final count = min(minRepeatSpacing, deckSize - 1);
    return [
      for (var i = max(0, _dealt.length - count); i < _dealt.length; i++)
        _dealt[i]!.id,
    ];
  }

  void _refill({bool firstPass = false}) {
    if (firstPass) {
      _hasOpeningHand =
          includeFirstTen &&
          pinnedFirstId == null &&
          categoryId == null &&
          _history.cardsSeen == 0;
    }
    final List<String> leadingIds = firstPass && _hasOpeningHand
        ? firstTenFor(_history)
        : (firstPass && pinnedFirstId != null
              ? <String>[pinnedFirstId!]
              : const <String>[]);
    final List<GameMetadata> ordered = orderPassByRhythm<GameMetadata>(
      pool: _pool,
      idOf: (g) => g.id,
      history: _history,
      random: _random,
      recent: _recentIds,
      leadingIds: leadingIds,
      startingBeat: _dealt.length,
    );
    // `_bag.removeLast()` deals from the end, so store reversed.
    _bag
      ..clear()
      ..addAll(ordered.reversed);
  }

  void _deal() {
    if (_bag.isEmpty) _refill();
    _dealt[_dealt.length] = _bag.removeLast();
  }
}
