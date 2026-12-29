import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/posthog.dart';
import '../data/daily/daily_five.dart';
import '../data/picks/pick_ledger.dart';
import 'pick_providers.dart';

/// Clock used by Daily Five, overridable in tests.
final Provider<DateTime Function()> dailyFiveClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

final Provider<DailyFiveStore> dailyFiveStoreProvider =
    Provider<DailyFiveStore>(
  (ref) => DailyFiveStore(ref.watch(pickStoreProvider)),
);

/// Summary state for Daily Five.
///
/// Evaluates [todayKey], [today], and [streak] against [_clock] on every read
/// so an app left open across midnight never treats the new calendar day as a
/// Plus-only archive date or reports a stale streak.
class DailyFiveSummaryState {
  const DailyFiveSummaryState({
    required this.days,
    required DateTime Function() clock,
  }) : _clock = clock;

  final Map<String, DailyFiveProgress> days;
  final DateTime Function() _clock;

  String get todayKey => pickDayKey(_clock());

  int get streak => DailyFiveStore.computeStreak(days, _clock());

  DailyFiveProgress progressFor(String dayKey) =>
      days[dayKey] ?? DailyFiveProgress(dayKey: dayKey);

  DailyFiveProgress get today => progressFor(todayKey);
}

/// One finished Daily Five puzzle that is not on disk yet.
typedef _FinishedSlot = ({
  String dayKey,
  int slot,
  int elapsedMs,
  String? badge,
  String localeCode,
});

class DailyFiveController extends Notifier<DailyFiveSummaryState> {
  /// Finished slots that are not saved, oldest first. They wait here and not in
  /// the screen, so another slot, another day or a closed screen loses none.
  final List<_FinishedSlot> _unsaved = <_FinishedSlot>[];

  @override
  DailyFiveSummaryState build() => _load(
        ref.watch(dailyFiveStoreProvider),
        ref.watch(dailyFiveClockProvider),
      );

  static DailyFiveSummaryState _load(
    DailyFiveStore store,
    DateTime Function() clock,
  ) {
    return DailyFiveSummaryState(days: store.readAll(), clock: clock);
  }

  void refresh() {
    state = _load(
      ref.read(dailyFiveStoreProvider),
      ref.read(dailyFiveClockProvider),
    );
  }

  /// Drops what waits and runs [clear] with no save of a day in flight.
  Future<T> resetWith<T>(Future<T> Function() clear) async {
    _unsaved.clear();
    final T result = await ref.read(dailyFiveStoreProvider).resetWith(clear);
    refresh();
    return result;
  }

  /// Saves the day's hand once, so a later language change cannot deal a
  /// different hand for the same day.
  Future<void> ensureDay(String dayKey, String localeCode) async {
    await ref
        .read(dailyFiveStoreProvider)
        .ensureHand(dayKey, localeCode: localeCode);
    if (ref.mounted) refresh();
  }

  /// Records a finished slot. Returns the saved progress, or null when it could
  /// not be saved: then nothing is shown or counted as finished, and the slot
  /// waits for [saveFinished].
  Future<DailyFiveProgress?> recordSlot({
    required String dayKey,
    required int slot,
    required int elapsedMs,
    String? badge,
    String localeCode = 'en',
  }) async {
    if (!DailyFiveStore.isSlot(dayKey, slot)) return null;
    // The first finish of a slot counts, a replay does not replace it.
    if (!_unsaved.any((f) => f.dayKey == dayKey && f.slot == slot)) {
      _unsaved.add((
        dayKey: dayKey,
        slot: slot,
        elapsedMs: elapsedMs,
        badge: badge,
        localeCode: localeCode,
      ));
    }
    return await saveFinished() ? state.progressFor(dayKey) : null;
  }

  /// Saves every finished slot that is still waiting and answers whether all of
  /// them are on disk.
  Future<bool> saveFinished() async {
    while (_unsaved.isNotEmpty) {
      final _FinishedSlot next = _unsaved.first;
      final bool wasComplete = state.progressFor(next.dayKey).isComplete;
      final DailyFiveProgress? saved = await ref
          .read(dailyFiveStoreProvider)
          .recordSlot(
            dayKey: next.dayKey,
            slot: next.slot,
            elapsedMs: next.elapsedMs,
            badge: next.badge,
            localeCode: next.localeCode,
          );
      if (saved == null || !ref.mounted) return false;
      // Two calls can save the same slot, which the store records once. Only
      // the call that takes it off the list reports the finished day.
      if (!_unsaved.remove(next)) continue;
      refresh();
      if (!wasComplete && saved.isComplete) postHog.capture('daily_completed');
    }
    return true;
  }
}

final NotifierProvider<DailyFiveController, DailyFiveSummaryState>
    dailyFiveProvider = NotifierProvider<DailyFiveController,
        DailyFiveSummaryState>(DailyFiveController.new);
