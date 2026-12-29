import 'dart:async';

import 'package:flutter/foundation.dart';

import '../key_value_store.dart';
import '../storage_health.dart';

/// The local date as a key, `2026-11-16`.
String pickDayKey(DateTime at) {
  final String month = at.month.toString().padLeft(2, '0');
  final String day = at.day.toString().padLeft(2, '0');
  return '${at.year}-$month-$day';
}

/// Rows that a counter or a list is read from and written to.
///
/// What the store could not save is kept here for the session, so a full disk
/// does not make every pick look like the first one of the day. A row that
/// cannot be read is copied aside before it is replaced.
class LedgerRows {
  LedgerRows(this._store);

  final KeyValueStore _store;
  final Map<String, Object?> _unsaved = <String, Object?>{};

  /// Damaged originals that still have to be copied aside.
  final Map<String, Object> _damaged = <String, Object>{};

  Object? read(String key) =>
      _unsaved.containsKey(key) ? _unsaved[key] : _store.read(key);

  /// The new value counts from this moment, before the disk has answered. That
  /// is what lets a gate decide and charge with nothing able to come between.
  Future<void> write(String key, Object value) {
    _unsaved[key] = value;
    return _save(key, value);
  }

  /// Drops what the disk could not save of [key].
  void forget(String key) {
    _unsaved.remove(key);
    _damaged.remove(key);
  }

  /// Replaces a damaged row with [repaired] and keeps the original.
  void repair(String key, Object damaged, Object repaired) {
    StorageHealth.instance.reportDamaged();
    _damaged[key] = damaged;
    unawaited(write(key, repaired));
  }

  /// A damaged row stays on disk until its copy is there. The new value then
  /// counts for the session only.
  Future<void> _save(String key, Object value) async {
    final Object? damaged = _damaged[key];
    if (damaged != null) {
      if (!await keepDamagedRow(_store, key, damaged)) return;
      _damaged.remove(key);
    }
    final bool saved = await _try(() => _store.write(key, value));
    if (saved && identical(_unsaved[key], value)) _unsaved.remove(key);
  }

  Future<bool> _try(Future<bool> Function() write) async {
    try {
      return await write();
    } catch (error) {
      debugPrint('Allowance row not saved: $error');
      return false;
    }
  }
}

/// How many of today's free uses are gone. Picks and hints each have one.
class DayCounter {
  DayCounter(this._rows, {required this.rowKey, required this.perDay});

  final LedgerRows _rows;
  final String rowKey;
  final int perDay;

  static final RegExp _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// Released versions could overrun the allowance by a tap or two, never by
  /// this much. A larger count is damage.
  int get _mostPlausible => perDay * 2;

  /// Uses spent on [today]. Only reads, except that a damaged row is repaired.
  ///
  /// A damaged row cannot say how much was spent. Zero would hand out the whole
  /// allowance again and the full count would lock the player out for a mistake
  /// that is ours, so it leaves exactly one use for today. Tomorrow is a normal
  /// day.
  int usedOn(String today) {
    final Object? raw = _rows.read(rowKey);
    if (raw == null) return 0;
    if (raw is Map) {
      final Object? day = raw['day'];
      // Whatever a finished day holds, it is over.
      if (day is String && _date.hasMatch(day) && day != today) return 0;
      final Object? used = raw['used'];
      if (day == today &&
          used is num &&
          used >= 0 &&
          used <= _mostPlausible &&
          used == used.toInt()) {
        return used.toInt();
      }
    }
    final int used = perDay - 1;
    _rows.repair(rowKey, raw, _row(today, used));
    return used;
  }

  Future<void> write(String today, int used) =>
      _rows.write(rowKey, _row(today, used));

  /// The shape every released version reads and writes.
  static Map<String, dynamic> _row(String day, int used) => {
    'day': day,
    'used': used,
  };
}
