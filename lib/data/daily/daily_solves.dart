import 'package:flutter/foundation.dart';

import '../key_value_store.dart';
import '../picks/pick_ledger.dart';

/// How many real puzzles this device finished today.
///
/// Local only, and rolls over at local midnight like the pick ledger. It
/// exists so the completion sheet can ask for Plus after the third solve of a
/// day, when the player has shown they are staying for more than one card.
@immutable
class DailySolveCount {
  const DailySolveCount({required this.day, this.count = 0});

  final String day;
  final int count;

  Map<String, dynamic> toJson() => {'day': day, 'count': count};

  static DailySolveCount? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? day = raw['day'];
    final Object? count = raw['count'];
    if (day is! String || day.isEmpty) return null;
    if (count is! int || count < 0) return null;
    return DailySolveCount(day: day, count: count.clamp(0, 1 << 30));
  }

  @override
  bool operator ==(Object other) =>
      other is DailySolveCount && other.day == day && other.count == count;

  @override
  int get hashCode => Object.hash(day, count);
}

/// Reads and writes today's solve count in the picks box.
class DailySolveLedger {
  DailySolveLedger(this._store, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const String rowKey = 'daily_solves';

  final KeyValueStore _store;
  final DateTime Function() _now;

  /// Today's count, without writing the rollover. Zero on a new day or a
  /// missing or corrupt row.
  int todayCount() {
    final String key = pickDayKey(_now());
    final DailySolveCount? stored = DailySolveCount.fromJson(
      _store.read(rowKey),
    );
    if (stored == null || stored.day != key) return 0;
    return stored.count;
  }

  Future<void> writeCount(int count) {
    final String key = pickDayKey(_now());
    return _store.write(
      rowKey,
      DailySolveCount(day: key, count: count).toJson(),
    );
  }
}
