import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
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

class _DecodedStats {
  const _DecodedStats(this.stats, {this.damaged = false});

  final Map<String, GameStat> stats;
  final bool damaged;
}

class _DecodedGameStat {
  const _DecodedGameStat(this.stat, {this.damaged = false});

  final GameStat stat;
  final bool damaged;
}

class _DecodedSeen {
  const _DecodedSeen(this.seen, {this.damaged = false});

  final Set<String> seen;
  final bool damaged;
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
  bool _loaded = false;
  bool _hadDamage = false;
  bool _writesBlocked = false;
  Future<void>? _writes;

  bool get isReady => _loaded;

  /// Whether a saved row was repaired or could not be read this session.
  bool get hadDamagedData => _hadDamage;

  void _markDamaged() {
    _hadDamage = true;
    StorageHealth.instance.reportDamaged();
  }

  Future<void> init() async {
    try {
      final SafeHiveOpen<dynamic> opened =
          await openHiveBoxSafely<dynamic>(boxName);
      final box = opened.box;
      if (opened.damaged) _markDamaged();
      final Object? rawStats = box.get(_statsKey);
      final Object? rawSeen = box.get(_seenKey);
      final _DecodedStats decodedStats = _decodeStats(rawStats);
      final _DecodedSeen decodedSeen = _decodeSeen(rawSeen);
      _stats = decodedStats.stats;
      _seen = decodedSeen.seen;
      if (decodedStats.damaged) {
        _markDamaged();
        final bool kept = await _quarantine(box, _statsKey, rawStats);
        if (!kept) _writesBlocked = true;
      }
      if (decodedSeen.damaged) {
        _markDamaged();
        final bool kept = await _quarantine(box, _seenKey, rawSeen);
        if (!kept) _writesBlocked = true;
      }
      _loaded = true;
    } catch (error) {
      // No Hive (a widget test, a first run that failed to open storage): the
      // app still works, it just cannot remember.
      debugPrint('GameStatsRepository init error: $error');
      _stats = const {};
      _seen = <String>{};
      _loaded = false;
      _markDamaged();
    }
  }

  Future<bool> _quarantine(Box<dynamic> box, String key, Object? raw) async {
    if (raw == null) return true;
    try {
      String target = '${key}_damaged';
      if (box.get(target) != null) {
        target = '${target}_${DateTime.now().microsecondsSinceEpoch}';
      }
      await box.put(target, raw);
      await box.flush();
      return box.get(target) == raw;
    } catch (error) {
      debugPrint('GameStatsRepository could not keep damaged row aside: $error');
      return false;
    }
  }

  Map<String, GameStat> get stats => Map.unmodifiable(_stats);

  GameStat statFor(String gameId) => _stats[gameId] ?? const GameStat();

  bool hasSeen(String gameId) => _seen.contains(gameId);

  /// Every game this device has opened from the Stack.
  Set<String> get playedGameIds => Set.unmodifiable(_seen);

  bool get hasAnySeen => _seen.isNotEmpty;

  Future<T> _serialize<T>(Future<T> Function() work) {
    final Future<void> tail = _writes ?? Future<void>.value();
    final Future<T> turn = tail.then((_) => work());
    late final Future<void> queued;
    queued = turn.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_writes, queued)) _writes = null;
    });
    _writes = queued;
    return turn;
  }

  Future<void> markSeen(String gameId) async {
    if (_seen.contains(gameId)) return;
    await _serialize(() async {
      if (_seen.contains(gameId)) return;
      final Set<String> candidate = <String>{..._seen, gameId};
      final bool saved = await _writeNow(_seenKey, candidate.toList());
      if (saved) _seen = candidate;
    });
  }

  Future<GameStat?> recordChecked(
    String gameId,
    Duration elapsed, {
    bool assisted = false,
  }) {
    final int milliseconds = elapsed.inMilliseconds;
    if (milliseconds <= 0) return Future<GameStat?>.value(statFor(gameId));
    return _serialize(() async {
      if (milliseconds <= 0) return statFor(gameId);
      // Storage that never opened cannot remember stats; the rest of the app
      // still runs, so this is not a failed completion.
      if (!_loaded) return statFor(gameId);
      final GameStat next = statFor(gameId).record(
        milliseconds,
        assisted: assisted,
      );
      final Map<String, GameStat> candidate = {..._stats, gameId: next};
      final bool saved = await _writeNow(_statsKey, {
        for (final entry in candidate.entries) entry.key: entry.value.toJson(),
      });
      if (!saved) return null;
      _stats = candidate;
      return next;
    });
  }

  Future<GameStat> record(
    String gameId,
    Duration elapsed, {
    bool assisted = false,
  }) async {
    final GameStat? next = await recordChecked(
      gameId,
      elapsed,
      assisted: assisted,
    );
    return next ?? statFor(gameId);
  }

  Future<bool> _writeNow(String key, Object value) async {
    if (!_loaded || _writesBlocked) return false;
    try {
      final box = Hive.box<dynamic>(boxName);
      final String encoded = jsonEncode(value);
      await box.put(key, encoded);
      await box.flush();
      return box.get(key) == encoded;
    } catch (error) {
      debugPrint('GameStatsRepository write error: $error');
      return false;
    }
  }

  /// Puts one game's previous stat row back after a failed completion.
  Future<bool> restoreStat(String gameId, GameStat oldStat) {
    return _serialize(() async {
      if (!_loaded) return true;
      final Map<String, GameStat> candidate = Map<String, GameStat>.of(_stats);
      if (oldStat.solves == 0 && oldStat.assisted == 0 && oldStat.times.isEmpty) {
        candidate.remove(gameId);
      } else {
        candidate[gameId] = oldStat;
      }
      final bool saved = await _writeNow(_statsKey, {
        for (final entry in candidate.entries) entry.key: entry.value.toJson(),
      });
      if (!saved) return false;
      _stats = candidate;
      return true;
    });
  }

  /// Exports the readable rows for the player's backup file.
  Map<String, dynamic> exportRows() => <String, dynamic>{
    'stats': <String, dynamic>{
      for (final entry in _stats.entries) entry.key: entry.value.toJson(),
    },
    'seenGames': _seen.toList()..sort(),
  };

  /// Clears every statistics row, seen game and tier in this box.
  Future<bool> resetAll() {
    return _serialize(() async {
      try {
        final Box<dynamic> box = Hive.isBoxOpen(boxName)
            ? Hive.box<dynamic>(boxName)
            : (await openHiveBoxSafely<dynamic>(boxName)).box;
        await box.clear();
        await box.flush();
        _stats = const {};
        _seen = <String>{};
        _writesBlocked = false;
        _loaded = true;
        return true;
      } catch (error) {
        debugPrint('GameStatsRepository reset error: $error');
        return false;
      }
    });
  }

  _DecodedStats _decodeStats(Object? raw) {
    if (raw == null || (raw is String && raw.isEmpty)) {
      return const _DecodedStats(<String, GameStat>{});
    }
    if (raw is! String) {
      return const _DecodedStats(<String, GameStat>{}, damaged: true);
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return const _DecodedStats(<String, GameStat>{}, damaged: true);
      }
      bool damaged = false;
      final Map<String, GameStat> out = <String, GameStat>{};
      for (final entry in decoded.entries) {
        if (entry.key is! String || entry.value is! Map) {
          damaged = true;
          continue;
        }
        final _DecodedGameStat parsed =
            _decodeGameStat(entry.value as Map);
        if (parsed.damaged) damaged = true;
        out[entry.key as String] = parsed.stat;
      }
      return _DecodedStats(out, damaged: damaged);
    } catch (_) {
      return const _DecodedStats(<String, GameStat>{}, damaged: true);
    }
  }

  _DecodedGameStat _decodeGameStat(Map raw) {
    bool damaged = false;
    final Object? solvesRaw = raw['solves'];
    if (solvesRaw is! int || solvesRaw < 0 || solvesRaw > (1 << 30)) {
      damaged = true;
    }
    final Object? assistedRaw = raw['assisted'];
    if (assistedRaw is! int ||
        assistedRaw < 0 ||
        (solvesRaw is int && solvesRaw >= 0 && assistedRaw > solvesRaw)) {
      damaged = true;
    }
    void checkTimes(Object? value, {required bool allowNull}) {
      if (value == null && allowNull) return;
      if (value is! List) {
        damaged = true;
        return;
      }
      for (final Object? item in value) {
        if (item is! int || item <= 0 || item >= 24 * 60 * 60 * 1000) {
          damaged = true;
        }
      }
    }

    checkTimes(raw['times'], allowNull: false);
    checkTimes(raw['unassistedTimes'], allowNull: true);
    return _DecodedGameStat(GameStat.fromJson(raw), damaged: damaged);
  }

  _DecodedSeen _decodeSeen(Object? raw) {
    if (raw == null || (raw is String && raw.isEmpty)) {
      return const _DecodedSeen(<String>{});
    }
    if (raw is! String) {
      return const _DecodedSeen(<String>{}, damaged: true);
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const _DecodedSeen(<String>{}, damaged: true);
      }
      bool damaged = false;
      final Set<String> out = <String>{};
      for (final Object? item in decoded) {
        if (item is String && item.isNotEmpty) {
          out.add(item);
        } else {
          damaged = true;
        }
      }
      return _DecodedSeen(out, damaged: damaged);
    } catch (_) {
      return const _DecodedSeen(<String>{}, damaged: true);
    }
  }
}
