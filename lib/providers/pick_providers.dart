import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/daily/daily_solves.dart';
import '../data/key_value_store.dart';
import '../data/picks/hint_gate.dart';
import '../data/picks/hint_ledger.dart';
import '../data/picks/pick_gate.dart';
import '../data/picks/pick_ledger.dart';
import '../data/repositories/game_stats_repository.dart';
import 'plus_providers.dart';

/// Where today's picks, today's hints and the "ever opened" list live.
/// Overridden in `main` with the opened Hive box; the memory default keeps
/// tests and a broken disk working.
final Provider<KeyValueStore> pickStoreProvider = Provider<KeyValueStore>(
  (ref) => MemoryKeyValueStore(),
);

/// The one ledger of today's picks, shared by the gate and the header, so what
/// the disk could not save is still the same number in both.
final Provider<PickLedger> pickLedgerProvider = Provider<PickLedger>(
  (ref) => PickLedger(
    ref.watch(pickStoreProvider),
    playedBefore: () => GameStatsRepository.instance.playedGameIds,
  ),
);

/// The one ledger of today's hints.
final Provider<HintLedger> hintLedgerProvider = Provider<HintLedger>(
  (ref) => HintLedger(ref.watch(pickStoreProvider)),
);

/// The one gate every "open a game" passes through.
///
/// Plus is read at the moment of the question, not cached: a purchase made two
/// seconds ago must lift the limit on the next pick.
final Provider<PickGate> pickGateProvider = Provider<PickGate>(
  (ref) => PickGate(
    ledger: ref.watch(pickLedgerProvider),
    hasPlus: () => ref.read(plusProvider).ownsPlus,
  ),
);

/// The one gate every hint button passes through.
final Provider<HintGate> hintGateProvider = Provider<HintGate>(
  (ref) => HintGate(
    ledger: ref.watch(hintLedgerProvider),
    hasPlus: () => ref.read(plusProvider).ownsPlus,
  ),
);

/// Today's free picks and hints left, for the Stack header.
///
/// Called `.refresh()` after a pick or hint is spent, on a day rollover and
/// when the app resumes. It reads the same ledgers the gates do, so the number
/// on screen is always the number the gate will use.
class FreeAllowanceState {
  const FreeAllowanceState({
    required this.picksRemaining,
    required this.hintsRemaining,
  });

  final int picksRemaining;
  final int hintsRemaining;

  @override
  bool operator ==(Object other) =>
      other is FreeAllowanceState &&
      other.picksRemaining == picksRemaining &&
      other.hintsRemaining == hintsRemaining;

  @override
  int get hashCode => Object.hash(picksRemaining, hintsRemaining);
}

class FreeAllowanceNotifier extends Notifier<FreeAllowanceState> {
  @override
  FreeAllowanceState build() {
    ref.watch(pickLedgerProvider);
    ref.watch(hintLedgerProvider);
    return _read();
  }

  FreeAllowanceState _read() => FreeAllowanceState(
    picksRemaining: ref.read(pickLedgerProvider).remainingToday(),
    hintsRemaining: ref.read(hintLedgerProvider).remainingToday(),
  );

  void refresh() => state = _read();
}

final NotifierProvider<FreeAllowanceNotifier, FreeAllowanceState>
freeAllowanceProvider =
    NotifierProvider<FreeAllowanceNotifier, FreeAllowanceState>(
      FreeAllowanceNotifier.new,
    );

/// Where today's real solves are counted.
final Provider<DailySolveLedger> dailySolveLedgerProvider =
    Provider<DailySolveLedger>(
      (ref) => DailySolveLedger(ref.watch(pickStoreProvider)),
    );

/// The number of puzzles finished today, updated by the one completion path.
class DailySolveNotifier extends Notifier<int> {
  Future<void> _writes = Future<void>.value();
  String? _dayKey;

  @override
  int build() {
    final DailySolveLedger ledger = ref.watch(dailySolveLedgerProvider);
    final DailySolveCount today = ledger.readToday();
    _dayKey = today.day;
    return today.count;
  }

  /// Re-reads today's row after a day change or resume, so a stale yesterday
  /// count can never trigger today's Plus ask.
  ///
  /// Waits for in-flight writes first, and never moves the same day's count
  /// backwards, so a resume right after a solve cannot drop that solve.
  Future<void> refresh({bool force = false}) async {
    await _writes;
    final DailySolveLedger ledger = ref.read(dailySolveLedgerProvider);
    final DailySolveCount today = ledger.readToday();
    if (!force && _dayKey == today.day && state > today.count) return;
    _dayKey = today.day;
    state = today.count;
  }

  /// Done when every count that has started is written.
  Future<void> get settled => _writes;

  /// Records one real solve today and returns the new count.
  ///
  /// Re-reads today's row first, so a solve just after midnight resets the
  /// count instead of carrying yesterday's total. The write is stamped with
  /// that same day, and writes are chained so two fast solves cannot overwrite
  /// each other. A failed write is swallowed so later solves still record.
  Future<void> record() {
    final DailySolveLedger ledger = ref.read(dailySolveLedgerProvider);
    final DailySolveCount today = ledger.readToday();
    final int sameDay = _dayKey == today.day
        ? (state > today.count ? state : today.count)
        : today.count;
    final int next = sameDay + 1;
    _dayKey = today.day;
    state = next;
    _writes = _writes
        .then((_) => ledger.writeCount(next, dayKey: today.day))
        .catchError((Object _) {});
    return _writes;
  }
}

final NotifierProvider<DailySolveNotifier, int> dailySolveProvider =
    NotifierProvider<DailySolveNotifier, int>(DailySolveNotifier.new);
