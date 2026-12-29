import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/deal_preferences.dart';
import 'pick_providers.dart';

/// Where the player's deal preferences live. It shares the pick store row
/// space, so no new Hive box or adapter is needed.
final Provider<DealPreferencesStore> dealPreferencesStoreProvider =
    Provider<DealPreferencesStore>(
      (ref) => DealPreferencesStore(ref.watch(pickStoreProvider)),
    );

/// Reads and writes [DealPreferences] through [dealPreferencesStoreProvider].
class DealPreferencesNotifier extends Notifier<DealPreferences> {
  @override
  DealPreferences build() => ref.watch(dealPreferencesStoreProvider).read();

  /// Re-reads after a full reset.
  void reload() => state = ref.read(dealPreferencesStoreProvider).read();

  Future<void> _save(DealPreferences next) async {
    state = next;
    await ref.read(dealPreferencesStoreProvider).write(next);
  }

  Future<void> completeOnboarding({
    required Set<PuzzleTaste> preferredTastes,
    required DifficultyPreference difficulty,
  }) {
    return _save(
      state.copyWith(
        onboardingCompleted: true,
        preferredTastes: Set<PuzzleTaste>.unmodifiable(preferredTastes),
        difficulty: difficulty,
      ),
    );
  }

  /// Skips the onboarding questions while keeping any existing choices.
  Future<void> skipOnboarding() =>
      _save(state.copyWith(onboardingCompleted: true));

  /// Marks onboarding done silently for players who already have play history.
  Future<void> markOnboardingCompleted() => skipOnboarding();

  Future<void> updatePreferences({
    Set<PuzzleTaste>? preferredTastes,
    DifficultyPreference? difficulty,
  }) {
    return _save(
      state.copyWith(
        preferredTastes: preferredTastes == null
            ? null
            : Set<PuzzleTaste>.unmodifiable(preferredTastes),
        difficulty: difficulty,
      ),
    );
  }

  Future<void> toggleDislike(String gameId) {
    if (gameId.isEmpty) return Future<void>.value();
    final Set<String> next = <String>{...state.dislikedGameIds};
    if (!next.remove(gameId)) next.add(gameId);
    return _save(
      state.copyWith(dislikedGameIds: Set<String>.unmodifiable(next)),
    );
  }

  Future<void> clearDislike(String gameId) {
    if (!state.dislikedGameIds.contains(gameId)) {
      return Future<void>.value();
    }
    final Set<String> next = <String>{...state.dislikedGameIds}..remove(gameId);
    return _save(
      state.copyWith(dislikedGameIds: Set<String>.unmodifiable(next)),
    );
  }

  Future<void> recordQuickSkip(String gameId) {
    if (gameId.isEmpty) return Future<void>.value();
    final int current = state.quickSkips[gameId] ?? 0;
    if (current >= DealPreferences.maxQuickSkipsPerGame) {
      return Future<void>.value();
    }
    return _save(
      state.copyWith(
        quickSkips: Map<String, int>.unmodifiable(<String, int>{
          ...state.quickSkips,
          gameId: current + 1,
        }),
      ),
    );
  }

  Future<void> recordCardSeen() =>
      _save(state.copyWith(cardsSeen: state.cardsSeen + 1));

  /// Clears learned signals while keeping onboarding answers, difficulty and
  /// the card counter.
  Future<void> resetLearnedSignals() {
    return _save(
      state.copyWith(
        dislikedGameIds: const <String>{},
        quickSkips: const <String, int>{},
      ),
    );
  }
}

final NotifierProvider<DealPreferencesNotifier, DealPreferences>
dealPreferencesProvider =
    NotifierProvider<DealPreferencesNotifier, DealPreferences>(
      DealPreferencesNotifier.new,
    );
