import 'package:flutter/foundation.dart';

import '../key_value_store.dart';
import 'day_counter.dart';

export 'day_counter.dart' show pickDayKey;

/// How many picks a day the free product allows. Written once, read by the
/// gate, the sheet and settings, so the three can never disagree.
const int freePicksPerDay = 3;

/// One day's picks.
///
/// Separate from the "ever opened" list on purpose: this row rolls over at
/// midnight and the memory of which games have been opened never does. A
/// counter of 0 here means nothing has been picked today, and nothing else.
@immutable
class PickDay {
  const PickDay({required this.day, this.used = 0});

  /// The local date, `2026-11-16`. A string, because that is what is stored and
  /// comparing two strings cannot drift with a timezone.
  final String day;

  final int used;

  int get remaining => (freePicksPerDay - used).clamp(0, freePicksPerDay);

  bool get exhausted => used >= freePicksPerDay;

  PickDay spend() => PickDay(day: day, used: used + 1);

  @override
  bool operator ==(Object other) =>
      other is PickDay && other.day == day && other.used == used;

  @override
  int get hashCode => Object.hash(day, used);
}

/// What this device has picked, and which games it has ever opened.
///
/// Local only. There is no account and no server, so a pick cannot follow the
/// player to another phone — which is the honest limit of a one-time purchase
/// with no accounts, and the same limit the store receipt has.
class PickLedger {
  PickLedger(
    KeyValueStore store, {
    DateTime Function()? now,
    Iterable<String> Function()? playedBefore,
  }) : _rows = LedgerRows(store),
       _now = now ?? DateTime.now,
       _playedBefore = playedBefore ?? _nothing {
    _days = DayCounter(_rows, rowKey: dayKey, perDay: freePicksPerDay);
  }

  static const String boxName = 'picks';
  static const String dayKey = 'day';
  static const String openedKey = 'opened';

  static Iterable<String> _nothing() => const <String>[];

  final LedgerRows _rows;
  final DateTime Function() _now;

  /// The games the player's own statistics know, used only to rebuild a damaged
  /// "ever opened" list.
  final Iterable<String> Function() _playedBefore;
  late final DayCounter _days;

  /// Today as it stands. Another day's row reads as nothing used, so midnight
  /// needs no write.
  PickDay today() {
    final String key = pickDayKey(_now());
    return PickDay(day: key, used: _days.usedOn(key));
  }

  /// One more pick today, never more than the allowance. The count is raised
  /// before the first `await`, so nothing can read the old one in between.
  Future<PickDay> spend() async {
    final PickDay day = today();
    if (day.exhausted) return day;
    final PickDay spent = day.spend();
    await _days.write(spent.day, spent.used);
    return spent;
  }

  /// Today's remaining free picks, for a header that rebuilds while the player
  /// is looking at it.
  int remainingToday() => today().remaining;

  /// Has this game ever been opened from the Stack? The first play of any game
  /// is free, which is what this remembers.
  bool hasOpened(String gameId) => _opened().contains(gameId);

  Future<void> markOpened(String gameId) async {
    final Set<String> opened = _opened();
    if (!opened.add(gameId)) return;
    await _rows.write(openedKey, opened.toList());
  }

  /// After a full reset. Today's count stays, saved or not.
  void forgetOpened() => _rows.forget(openedKey);

  /// A damaged list keeps every id that can still be read, plus the games the
  /// statistics have seen. So a game that was played is not free again, and one
  /// that never was still is.
  Set<String> _opened() {
    final Object? raw = _rows.read(openedKey);
    if (raw == null) return <String>{};
    final Set<String> ids = <String>{
      if (raw is Iterable)
        for (final Object? id in raw)
          if (id is String && id.isNotEmpty) id,
    };
    final bool clean =
        raw is List && raw.every((Object? id) => id is String && id.isNotEmpty);
    if (!clean) {
      ids.addAll(_playedBefore());
      _rows.repair(openedKey, raw, ids.toList());
    }
    return ids;
  }
}
