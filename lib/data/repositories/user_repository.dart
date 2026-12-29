import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import '../damaged_box_copy.dart';
import '../key_value_store.dart';
import '../models/unfinished_completion.dart';
import '../models/user_data.dart';
import '../models/game_streak.dart';
import '../safe_hive_open.dart';
import '../storage_health.dart';

/// Progress and streaks, plus the finishes that still have to reach them.
///
/// Reading never writes. A damaged row is shown repaired and stays on disk
/// until the next save of that row, which keeps the original aside first and
/// fails when it cannot. Every save throws unless the row is on disk.
class UserRepository {
  static const String userDataBoxName = 'user_data';
  static const String gameStreakBoxName = 'game_streaks';
  static const String metaBoxName = 'app_meta';
  static const String _versionKey = 'schema_version';
  static const String _unfinishedKey = 'unfinished_completions';
  static const int _currentSchemaVersion = 1;

  /// A newer app wrote these rows. This one may show them, not change them.
  bool _readOnly = false;

  /// Opens every box. A box that cannot be opened never stops the launch: its
  /// rows read as empty, its saves fail, and the player is told.
  Future<void> init() async {
    // The three boxes are independent files: open them together so launch pays
    // for the slowest open rather than the sum of all three.
    final (Box<UserData>? users, Box<GameStreak>? streaks, Box<dynamic>? meta) =
        await (
          openHiveBoxSafely<UserData>(userDataBoxName),
          openHiveBoxSafely<GameStreak>(gameStreakBoxName),
          openHiveBoxSafely<dynamic>(metaBoxName),
        ).wait;

    // Compacting only saves space. Hive keeps the old file when it fails.
    await Future.wait(<Future<void>>[
      _compact(users),
      _compact(streaks),
    ]);

    // Reading every row once reports damage at launch, before the first save.
    getUserData();
    getAllGameStreaks();

    if (meta == null) return;
    final Object? version = meta.get(_versionKey);
    if (version is int && version > _currentSchemaVersion) {
      _readOnly = true;
      StorageHealth.instance.reportDamaged();
    } else if (version != _currentSchemaVersion) {
      try {
        await meta.put(_versionKey, _currentSchemaVersion);
      } catch (error) {
        debugPrint('UserRepository could not save schema version: $error');
      }
    }
  }

  Future<void> _compact<T>(Box<T>? box) async {
    if (box == null) return;
    try {
      await box.compact();
    } catch (error) {
      debugPrint('UserRepository could not compact "${box.name}": $error');
    }
  }

  /// Whether the stored total is known. Without the box it reads as zero.
  bool get knowsProgress => Hive.isBoxOpen(userDataBoxName);

  UserData getUserData() {
    final UserData data =
        _read<UserData>(userDataBoxName, 'current') ?? UserData.initial();
    if (data.isValid) return data;
    StorageHealth.instance.reportDamaged();
    return data.sanitized();
  }

  List<GameStreak> getAllGameStreaks() {
    if (!Hive.isBoxOpen(gameStreakBoxName)) return <GameStreak>[];
    return <GameStreak>[
      for (final dynamic key in Hive.box<GameStreak>(gameStreakBoxName).keys)
        getGameStreak('$key'),
    ];
  }

  GameStreak getGameStreak(String gameId) {
    final GameStreak streak =
        _read<GameStreak>(gameStreakBoxName, gameId) ??
        GameStreak.initial(gameId);
    if (streak.isValid) return streak;
    StorageHealth.instance.reportDamaged();
    return streak.sanitized().copyWith(gameId: gameId);
  }

  Future<void> saveUserData(UserData data) => _replace<UserData>(
    userDataBoxName,
    <String, UserData>{'current': data.isValid ? data : data.sanitized()},
    asDamage: (UserData old) => old.isValid ? null : old.toJson(),
  );

  Future<void> saveGameStreak(GameStreak streak) =>
      saveAllGameStreaks(<GameStreak>[streak]);

  Future<void> saveAllGameStreaks(List<GameStreak> streaks) =>
      _replace<GameStreak>(
        gameStreakBoxName,
        <String, GameStreak>{
          for (final GameStreak streak in streaks)
            streak.gameId: streak.isValid ? streak : streak.sanitized(),
        },
        asDamage: (GameStreak old) => old.isValid ? null : old.toJson(),
      );

  /// Saves the streak first and the player's row last: the total in that row is
  /// what says a finish is in (see [UnfinishedCompletion]). A stop in between
  /// leaves a streak whose day is already right, which the next try accepts.
  Future<void> saveGameCompletion(UserData userData, GameStreak streak) async {
    await saveGameStreak(streak);
    await saveUserData(userData);
  }

  /// Finishes that were still waiting when the app last stopped, oldest first.
  List<UnfinishedCompletion> getUnfinishedCompletions() {
    final Object? raw = _read<dynamic>(metaBoxName, _unfinishedKey);
    if (raw == null) return const <UnfinishedCompletion>[];
    final (List<UnfinishedCompletion> list, bool damaged) = _decode(raw);
    if (damaged) StorageHealth.instance.reportDamaged();
    return list;
  }

  Future<void> saveUnfinishedCompletions(
    List<UnfinishedCompletion> list,
  ) async {
    final String row = jsonEncode(<Object?>[
      for (final UnfinishedCompletion entry in list) entry.toJson(),
    ]);
    if (_read<dynamic>(metaBoxName, _unfinishedKey) == row) return;
    await _replace<dynamic>(
      metaBoxName,
      <String, dynamic>{_unfinishedKey: row},
      asDamage: (dynamic old) => _decode(old as Object).$2 ? old : null,
    );
  }

  static (List<UnfinishedCompletion>, bool damaged) _decode(Object raw) {
    try {
      final List<dynamic> rows = jsonDecode(raw as String) as List<dynamic>;
      final List<UnfinishedCompletion> list = <UnfinishedCompletion>[
        for (final Object? row in rows) ?UnfinishedCompletion.fromJson(row),
      ];
      return (list, list.length != rows.length);
    } catch (_) {
      return (const <UnfinishedCompletion>[], true);
    }
  }

  /// The stored row, or null when there is none or the box is not open.
  T? _read<T>(String boxName, String key) {
    if (!Hive.isBoxOpen(boxName)) return null;
    try {
      return Hive.box<T>(boxName).get(key);
    } catch (error) {
      debugPrint('UserRepository could not read "$boxName/$key": $error');
      StorageHealth.instance.reportDamaged();
      return null;
    }
  }

  /// The only write in this class, one batch per box.
  ///
  /// [asDamage] turns a stored row into the copy worth keeping when it is not
  /// valid, and answers null when it is. Every damaged row is kept aside before
  /// the batch, or nothing is written.
  Future<void> _replace<T>(
    String boxName,
    Map<String, T> rows, {
    required Object? Function(T old) asDamage,
  }) async {
    if (_readOnly && boxName != metaBoxName) {
      throw StateError('Saved data is from a newer version and stays as it is');
    }
    final Box<T> box = Hive.box<T>(boxName);
    for (final String key in rows.keys) {
      bool kept = true;
      try {
        final T? old = box.get(key);
        final Object? damage = old == null ? null : asDamage(old);
        if (damage != null) {
          kept = await keepDamagedRow(
            HiveKeyValueStore(Hive.box<dynamic>(metaBoxName)),
            '$boxName.$key',
            damage,
          );
        }
      } catch (error) {
        debugPrint('UserRepository cannot copy "$boxName/$key": $error');
        kept = await keepDamagedBoxFile(boxName);
      }
      if (!kept) {
        throw StateError('The damaged row "$boxName/$key" could not be kept');
      }
    }
    await box.putAll(rows);
    await box.flush();
  }

  /// Deletes all progress, streaks and waiting finishes, with every copy that
  /// was kept aside, and answers whether all of it is gone.
  Future<bool> resetAll() async {
    try {
      final Box<UserData>? users = await openHiveBoxSafely<UserData>(
        userDataBoxName,
      );
      final Box<GameStreak>? streaks = await openHiveBoxSafely<GameStreak>(
        gameStreakBoxName,
      );
      final Box<dynamic>? meta = await openHiveBoxSafely<dynamic>(metaBoxName);
      if (users == null || streaks == null || meta == null) return false;
      for (final Box<dynamic> box in <Box<dynamic>>[users, streaks, meta]) {
        await box.clear();
        await box.flush();
      }
      await meta.put(_versionKey, _currentSchemaVersion);
      await meta.flush();
      _readOnly = false;
      bool copiesGone = true;
      for (final String name in <String>[
        userDataBoxName,
        gameStreakBoxName,
        metaBoxName,
      ]) {
        copiesGone = await deleteDamagedBoxFiles(name) && copiesGone;
      }
      return copiesGone;
    } catch (error) {
      debugPrint('UserRepository could not reset: $error');
      return false;
    }
  }
}
