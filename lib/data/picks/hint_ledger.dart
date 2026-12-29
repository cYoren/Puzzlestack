import 'package:flutter/foundation.dart';

import '../key_value_store.dart';
import 'day_counter.dart';

/// How many hints a day the free product allows across the whole app.
const int freeHintsPerDay = 3;

/// One day's hints, rolled over at local midnight.
@immutable
class HintDay {
  const HintDay({required this.day, this.used = 0});

  final String day;
  final int used;

  int get remaining => (freeHintsPerDay - used).clamp(0, freeHintsPerDay);

  bool get exhausted => used >= freeHintsPerDay;

  HintDay spend() => HintDay(day: day, used: used + 1);

  @override
  bool operator ==(Object other) =>
      other is HintDay && other.day == day && other.used == used;

  @override
  int get hashCode => Object.hash(day, used);
}

/// Tracks hints used today on this device.
///
/// Shares the `picks` box with [PickLedger] under a distinct key so startup
/// opens no extra Hive box before the first frame.
class HintLedger {
  HintLedger(KeyValueStore store, {DateTime Function()? now})
    : _days = DayCounter(
        LedgerRows(store),
        rowKey: dayKey,
        perDay: freeHintsPerDay,
      ),
      _now = now ?? DateTime.now;

  static const String dayKey = 'hints_day';

  final DayCounter _days;
  final DateTime Function() _now;

  /// Today as it stands. Another day's row reads as nothing used, so midnight
  /// needs no write.
  HintDay today() {
    final String key = pickDayKey(_now());
    return HintDay(day: key, used: _days.usedOn(key));
  }

  /// One more hint today, never more than the allowance. The count is raised
  /// before the first `await`, so nothing can read the old one in between.
  Future<HintDay> spend() async {
    final HintDay day = today();
    if (day.exhausted) return day;
    final HintDay spent = day.spend();
    await _days.write(spent.day, spent.used);
    return spent;
  }

  /// Today's remaining free hints.
  int remainingToday() => today().remaining;
}
