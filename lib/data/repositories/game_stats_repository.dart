import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import '../damaged_box_copy.dart';
import '../key_value_store.dart';
import '../safe_hive_open.dart';
import '../storage_health.dart';

/// One game's local record: how often it has been solved and how long the
/// solves took.
///
/// Deliberately local and small. "Faster than 62% of your solves" is a true
/// statement about this player's own history; inventing a global population
/// would be a lie the app cannot back up.
@immutable
class GameStat {
  const GameStat({
    this.solves = 0,
    this.assisted = 0,
    this.times = const <int>[],
    this.unassistedTimes,
  });

  final int solves;

  /// Solves that came from the solve button. Counted, never hidden.
  final int assisted;

  /// Milliseconds per solve, most recent last, capped at [maxTimes].
  final List<int> times;

  /// Milliseconds per unassisted solve, most recent last, capped at
  /// [maxTimes]. Null for legacy rows stored before this field existed.
  final List<int>? unassistedTimes;

  /// Alias kept for callers that read the recorded unassisted times.
  List<int>? get recordedUnassistedTimes => unassistedTimes;

  static const int maxTimes = 30;

  int? get bestMs =>
      times.isEmpty ? null : times.reduce((a, b) => a < b ? a : b);

  /// The share of this player's solves this game's best time beats, 0..100.
  int? get fasterThan {
    final best = bestMs;
    if (best == null || times.length < 3) return null;
    final beaten = times.where((time) => time > best).length;
    return (beaten * 100 / times.length).round();
  }

  GameStat record(int milliseconds, {bool assisted = false}) {
    // Clamp into the range fromJson accepts, so a solve that took over a
    // day (app left open) is not silently dropped on the next reload.
    final clamped = milliseconds.clamp(1, 24 * 60 * 60 * 1000 - 1);
    final List<int> baseUnassisted =
        unassistedTimes ?? (this.assisted == 0 ? times : const <int>[]);
    final List<int> nextUnassisted;
    if (assisted) {
      nextUnassisted = baseUnassisted.length > maxTimes
          ? baseUnassisted.sublist(baseUnassisted.length - maxTimes)
          : List<int>.of(baseUnassisted);
    } else {
      final List<int> appended = <int>[...baseUnassisted, clamped];
      nextUnassisted = appended.length > maxTimes
          ? appended.sublist(appended.length - maxTimes)
          : appended;
    }
    final next = [...times, clamped];
    return GameStat(
      solves: solves + 1,
      assisted: this.assisted + (assisted ? 1 : 0),
      times: next.length > maxTimes
          ? next.sublist(next.length - maxTimes)
          : next,
      unassistedTimes: nextUnassisted,
    );
  }

  Map<String, dynamic> toJson() => {
    'solves': solves,
    'assisted': assisted,
    'times': times,
    if (unassistedTimes != null) 'unassistedTimes': unassistedTimes,
  };

  /// Reads a stored record, dropping anything that does not make sense. A
  /// corrupt row must never stop the app from counting the next solve.
  static GameStat fromJson(Object? value) {
    if (value is! Map) return const GameStat();
    final times = <int>[];
    final raw = value['times'];
    if (raw is List) {
      for (final item in raw) {
        if (item is int && item > 0 && item < 24 * 60 * 60 * 1000) {
          times.add(item);
        }
      }
    }
    final solves = value['solves'] is int
        ? (value['solves'] as int).clamp(0, 1 << 30)
        : 0;
    List<int>? unassistedTimes;
    final Object? rawUnassisted = value['unassistedTimes'];
    if (rawUnassisted is List) {
      final List<int> parsed = <int>[];
      for (final Object? item in rawUnassisted) {
        if (item is int && item > 0 && item < 24 * 60 * 60 * 1000) {
          parsed.add(item);
        }
      }
      unassistedTimes = parsed.length > maxTimes
          ? parsed.sublist(parsed.length - maxTimes)
          : parsed;
    }
    return GameStat(
      solves: solves,
      // Assisted solves are a subset of solves; a corrupt row must not
      // claim more assisted solves than solves.
      assisted: value['assisted'] is int
          ? (value['assisted'] as int).clamp(0, solves)
          : 0,
      times: times.length > maxTimes
          ? times.sublist(times.length - maxTimes)
          : times,
      unassistedTimes: unassistedTimes,
    );
  }
}

/// The stats and first-play store.
///
/// A plain Hive box of JSON strings rather than a typed adapter: adding a field
/// here must not require a build_runner pass over the whole app, and a bad row
/// must not break startup.
class GameStatsRepository {
  GameStatsRepository._();

  static final GameStatsRepository instance = GameStatsRepository._();

  /// Public because the remembered tier is one row per game id in this same
  /// box, beside `hasSeen` (`lib/data/game_tiers.dart`).
  static const String boxName = 'game_stats';
  static const String _seenKey = '_seen_games';
  static const String _statsKey = '_stats';

  Map<String, GameStat> _stats = const {};
  Set<String> _seen = <String>{};
  KeyValueStore? _rows;
  Future<void> _writes = Future<void>.value();

  /// Whether the stored rows are known. Until then a count from here is not the
  /// player's count, so nothing may be recorded on top of it.
  bool get isReady => _rows != null;

  /// Reads the rows. A box that will not open leaves this store empty and not
  /// ready: the app still works, it just cannot remember. Reading afresh also
  /// starts a new write queue, so nothing waits behind an earlier session.
  Future<void> init() async {
    _writes = Future<void>.value();
    final Box<dynamic>? box = await openHiveBoxSafely<dynamic>(boxName);
    _rows = box == null ? null : HiveKeyValueStore(box);
    final Object? rawStats = _rows?.read(_statsKey);
    final Object? rawSeen = _rows?.read(_seenKey);
    _stats = _decodeStats(rawStats);
    _seen = _decodeSeen(rawSeen);
    if (_isDamaged(_statsKey, rawStats) || _isDamaged(_seenKey, rawSeen)) {
      StorageHealth.instance.reportDamaged();
    }
  }

  Map<String, GameStat> get stats => Map.unmodifiable(_stats);

  GameStat statFor(String gameId) => _stats[gameId] ?? const GameStat();

  bool hasSeen(String gameId) => _seen.contains(gameId);

  /// Every game this device has opened from the Stack.
  Set<String> get playedGameIds => Set.unmodifiable(_seen);

  bool get hasAnySeen => _seen.isNotEmpty;

  Future<T> _serialize<T>(Future<T> Function() work) {
    final Future<T> turn = _writes.then((_) => work());
    _writes = turn.then<void>((_) {}, onError: (Object _) {});
    return turn;
  }

  /// A game that was opened counts as seen for the session, saved or not.
  Future<void> markSeen(String gameId) async {
    if (!_seen.add(gameId)) return;
    await _serialize(() => _write(_seenKey, _seen.toList()));
  }

  /// Records one solve and answers whether it is on disk. Only a saved solve
  /// changes what this store shows.
  ///
  /// [solvesAfter] is the game's solve count once this solve is in. A row that
  /// is already there holds it, so trying the same finish again is safe.
  Future<bool> record(
    String gameId,
    Duration elapsed, {
    bool assisted = false,
    int? solvesAfter,
  }) {
    return _serialize(() async {
      if (!isReady) return false;
      final GameStat old = statFor(gameId);
      if (solvesAfter != null && old.solves >= solvesAfter) return true;
      final Map<String, GameStat> next = <String, GameStat>{
        ..._stats,
        gameId: old.record(elapsed.inMilliseconds, assisted: assisted),
      };
      if (!await _write(_statsKey, _encodeStats(next))) return false;
      _stats = next;
      return true;
    });
  }

  /// The only write. A damaged row is kept aside first, or it stays.
  Future<bool> _write(String key, Object value) async {
    final KeyValueStore? rows = _rows;
    if (rows == null) return false;
    final Object? old = rows.read(key);
    if (_isDamaged(key, old) && !await keepDamagedRow(rows, key, old!)) {
      return false;
    }
    return rows.write(key, jsonEncode(value));
  }

  /// Exports the readable rows for the player's own file.
  Map<String, dynamic> exportRows() => <String, dynamic>{
    'stats': _encodeStats(_stats),
    'seenGames': _seen.toList()..sort(),
  };

  /// Clears every statistics row, seen game and tier in this box, with every
  /// copy kept aside, and answers whether all of it is gone.
  Future<bool> resetAll() {
    return _serialize(() async {
      try {
        final Box<dynamic>? box = await openHiveBoxSafely<dynamic>(boxName);
        if (box == null) return false;
        await box.clear();
        await box.flush();
        _rows = HiveKeyValueStore(box);
        _stats = const {};
        _seen = <String>{};
        return await deleteDamagedBoxFiles(boxName);
      } catch (error) {
        debugPrint('GameStatsRepository reset error: $error');
        return false;
      }
    });
  }

  static Map<String, dynamic> _encodeStats(Map<String, GameStat> stats) =>
      <String, dynamic>{
        for (final entry in stats.entries) entry.key: entry.value.toJson(),
      };

  /// A row is damaged when reading it lost something.
  static bool _isDamaged(String key, Object? raw) {
    if (raw == null || raw == '') return false;
    try {
      return !sameRow(
        jsonDecode(raw as String),
        key == _statsKey
            ? _encodeStats(_decodeStats(raw))
            : _decodeSeen(raw).toList(),
      );
    } catch (_) {
      return true;
    }
  }

  static Map<String, GameStat> _decodeStats(Object? raw) {
    if (raw is! String || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return {
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is Map)
            entry.key as String: GameStat.fromJson(entry.value),
      };
    } catch (_) {
      return const {};
    }
  }

  static Set<String> _decodeSeen(Object? raw) {
    if (raw is! String || raw.isEmpty) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <String>{};
      return {
        for (final item in decoded)
          if (item is String) item,
      };
    } catch (_) {
      return <String>{};
    }
  }
}
