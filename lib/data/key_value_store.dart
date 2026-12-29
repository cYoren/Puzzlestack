import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';

import 'safe_hive_open.dart';

/// Where a small store keeps its rows.
///
/// Three stores need one row each: the Plus entitlement, today's picks, and the
/// size tier remembered per game. Hive is the app's storage and a test needs a
/// map, so this interface is the whole seam between them: a store is written
/// once, tested without a device, and never learns about Hive.
abstract class KeyValueStore {
  /// The row stored under [key], or null when there is none. Synchronous on
  /// purpose: these rows are read while a screen is building, so they are
  /// hydrated by [HiveKeyValueStore.open] before the first frame.
  Object? read(String key);

  /// Stores [value], and answers whether it will still be there after a
  /// restart. A caller that only wants a memory may ignore the answer; one that
  /// took money, or counts something, may not.
  Future<bool> write(String key, Object? value);

  /// Removes the row, and answers whether it will stay removed.
  Future<bool> delete(String key);
}

/// Removes every row of [store] except [keepKeys], and answers whether all of
/// them are gone. Stores that cannot list rows answer false rather than guess.
Future<bool> clearKeyValueStoreExcept(
  KeyValueStore store,
  Set<String> keepKeys,
) async {
  if (store is HiveKeyValueStore) return store.clearExcept(keepKeys);
  if (store is MemoryKeyValueStore) return store.clearExcept(keepKeys);
  return false;
}

/// Whether two JSON-like values hold the same data, whatever the key order.
///
/// A row that differs from what this version would write back has lost
/// something on the way in, which is how the stores notice damage.
bool sameRow(Object? a, Object? b) {
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every(
          (Object? key) => b.containsKey(key) && sameRow(a[key], b[key]),
        );
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (!sameRow(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// Copies the damaged row [raw] of [key] to a row of its own, and answers
/// whether it is there. A caller may only replace the damaged row after a true.
Future<bool> keepDamagedRow(KeyValueStore store, String key, Object raw) async {
  String target = '${key}_damaged';
  final Object? kept = store.read(target);
  if (kept != null) {
    if (sameRow(kept, raw)) return true;
    target = '${target}_${DateTime.now().microsecondsSinceEpoch}';
  }
  try {
    return await store.write(target, raw);
  } catch (error) {
    debugPrint('Could not keep the damaged row "$key": $error');
    return false;
  }
}

/// A store in memory only. The default in tests, and the fallback when storage
/// could not be opened: the app still works, it just cannot remember.
///
/// It answers `true` because in a test it stands in for a disk. Where a row
/// must outlive the session, the fallback is [SessionKeyValueStore].
class MemoryKeyValueStore implements KeyValueStore {
  MemoryKeyValueStore([Map<String, Object?>? seed]) : _rows = {...?seed};

  final Map<String, Object?> _rows;

  @override
  Object? read(String key) => _rows[key];

  @override
  Future<bool> write(String key, Object? value) async {
    _rows[key] = value;
    return true;
  }

  @override
  Future<bool> delete(String key) async {
    _rows.remove(key);
    return true;
  }

  Future<bool> clearExcept(Set<String> keepKeys) async {
    _rows.removeWhere((String key, Object? _) => !keepKeys.contains(key));
    return true;
  }
}

/// Memory that says it is only memory: every row is gone when the app closes.
///
/// Stands in for a box that would not open, so that a purchase is never told
/// it was saved on a device where nothing was.
class SessionKeyValueStore extends MemoryKeyValueStore {
  @override
  Future<bool> write(String key, Object? value) async {
    await super.write(key, value);
    return false;
  }

  @override
  Future<bool> delete(String key) async {
    await super.delete(key);
    return false;
  }
}

/// A Hive box as a [KeyValueStore].
///
/// A write that fails is logged and answers `false`: a full disk must never
/// take the screen down, and only the caller knows whether the row mattered.
class HiveKeyValueStore implements KeyValueStore {
  HiveKeyValueStore(this._box);

  final Box<dynamic> _box;

  /// Opens [name], or returns null when storage is unavailable. A box that
  /// cannot be opened is not an error the player should ever see: the store
  /// behind it falls back to memory.
  static Future<HiveKeyValueStore?> open(String name) async {
    final Box<dynamic>? box = await openHiveBoxSafely<dynamic>(name);
    return box == null ? null : HiveKeyValueStore(box);
  }

  @override
  Object? read(String key) {
    try {
      return _box.get(key);
    } catch (error) {
      debugPrint('Hive could not read "$key": $error');
      return null;
    }
  }

  /// The flush is what makes `true` honest: without it the row can still be in
  /// the system's write cache, and a phone that dies there loses it.
  @override
  Future<bool> write(String key, Object? value) async {
    try {
      await _box.put(key, value);
      await _box.flush();
      return true;
    } catch (error) {
      debugPrint('Hive could not write "$key": $error');
      return false;
    }
  }

  @override
  Future<bool> delete(String key) async {
    try {
      await _box.delete(key);
      await _box.flush();
      return true;
    } catch (error) {
      debugPrint('Hive could not delete "$key": $error');
      return false;
    }
  }

  Future<bool> clearExcept(Set<String> keepKeys) async {
    try {
      final List<dynamic> keys = _box.keys.toList();
      for (final dynamic key in keys) {
        if (key is String && keepKeys.contains(key)) continue;
        await _box.delete(key);
      }
      await _box.flush();
      return !_box.keys.any(
        (dynamic key) => key is! String || !keepKeys.contains(key),
      );
    } catch (error) {
      debugPrint('Hive could not clear rows: $error');
      return false;
    }
  }
}
