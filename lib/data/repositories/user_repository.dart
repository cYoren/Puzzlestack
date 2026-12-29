import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import '../damaged_box_copy.dart';
import '../models/user_data.dart';
import '../models/game_streak.dart';
import '../storage_health.dart';

class UserRepository {
  static const String userDataBoxName = 'user_data';
  static const String gameStreakBoxName = 'game_streaks';
  static const String _metaBoxName = 'app_meta';
  static const String _versionKey = 'schema_version';
  static const int _currentSchemaVersion = 1;

  bool _hadDamage = false;
  bool _blockWrites = false;

  /// Whether a saved row was repaired or could not be read this session.
  bool get hadDamagedData => _hadDamage;

  void _markDamaged() {
    _hadDamage = true;
    StorageHealth.instance.reportDamaged();
  }

  Future<void> init() async {
    Box<UserData>? userBox;
    Box<GameStreak>? streakBox;
    Box<dynamic>? metaBox;

    try {
      userBox = await Hive.openBox<UserData>(userDataBoxName);
    } catch (error) {
      debugPrint('UserRepository could not open user data: $error');
      _markDamaged();
    }
    try {
      streakBox = await Hive.openBox<GameStreak>(gameStreakBoxName);
    } catch (error) {
      debugPrint('UserRepository could not open streaks: $error');
      _markDamaged();
    }
    try {
      metaBox = await Hive.openBox<dynamic>(_metaBoxName);
    } catch (error) {
      debugPrint('UserRepository could not open app meta: $error');
      _markDamaged();
    }

    if (userBox != null) {
      try {
        await userBox.compact();
      } catch (error) {
        debugPrint('UserRepository could not compact user data: $error');
        _markDamaged();
        await copyDamagedBoxFile(userDataBoxName, userBox.path);
      }
    }
    if (streakBox != null) {
      try {
        await streakBox.compact();
      } catch (error) {
        debugPrint('UserRepository could not compact streaks: $error');
        _markDamaged();
        await copyDamagedBoxFile(gameStreakBoxName, streakBox.path);
      }
    }

    if (metaBox == null) return;

    Object? rawVersion;
    try {
      rawVersion = metaBox.get(_versionKey, defaultValue: 0);
    } catch (error) {
      debugPrint('UserRepository could not read schema version: $error');
      _markDamaged();
      await copyDamagedBoxFile(_metaBoxName, metaBox.path);
      rawVersion = 0;
    }
    if (rawVersion is! int) {
      _markDamaged();
      await _quarantine(metaBox, _versionKey, rawVersion);
      rawVersion = 0;
    }
    final int version = rawVersion;
    if (version > _currentSchemaVersion) {
      // A newer app wrote this device. Opening it read-only keeps every newer
      // row untouched instead of downgrading it to this schema by accident.
      _markDamaged();
      _blockWrites = true;
      return;
    }
    // Validate every launch, not only a schema bump: an installed app whose
    // version row is already current can still hold a row damaged later.
    if (userBox != null) {
      await _validateUserBox(userBox, metaBox);
    }
    if (streakBox != null) {
      await _validateStreakBox(streakBox, metaBox);
    }
    if (version < _currentSchemaVersion) {
      try {
        await metaBox.put(_versionKey, _currentSchemaVersion);
        await metaBox.flush();
      } catch (error) {
        debugPrint('UserRepository could not save schema version: $error');
      }
    }
  }

  Future<void> _quarantine(Box<dynamic> metaBox, String key, Object? raw) async {
    try {
      final String stamp = DateTime.now().microsecondsSinceEpoch.toString();
      await metaBox.put('damaged_${key}_$stamp', raw);
      await metaBox.flush();
    } catch (error) {
      debugPrint('Could not keep damaged row "$key" aside: $error');
    }
  }

  Future<void> _validateUserBox(
    Box<UserData> box,
    Box<dynamic> metaBox,
  ) async {
    try {
      final UserData? data = box.get('current');
      if (data == null) return;
      if (!data.isValid) {
        _markDamaged();
        await _quarantine(metaBox, 'user_data_current', data.toJson());
        await box.put('current', data.sanitized());
        await box.flush();
      }
    } catch (error) {
      debugPrint('UserRepository could not read saved progress: $error');
      _markDamaged();
      await copyDamagedBoxFile(userDataBoxName, box.path);
      try {
        await box.delete('current');
        await box.flush();
      } catch (_) {
        // The original file was copied aside above; a row that will not even
        // delete falls back to the getter's own guard.
      }
    }
  }

  Future<void> _validateStreakBox(
    Box<GameStreak> box,
    Box<dynamic> metaBox,
  ) async {
    List<dynamic> keys;
    try {
      keys = box.keys.toList();
    } catch (error) {
      debugPrint('UserRepository could not list streaks: $error');
      _markDamaged();
      await copyDamagedBoxFile(gameStreakBoxName, box.path);
      return;
    }
    bool copied = false;
    for (final dynamic key in keys) {
      try {
        final GameStreak? streak = box.get(key);
        if (streak == null) continue;
        if (!streak.isValid) {
          _markDamaged();
          await _quarantine(
            metaBox,
            'game_streak_$key',
            streak.toJson(),
          );
          await box.put(key, streak.sanitized());
          await box.flush();
        }
      } catch (error) {
        debugPrint('UserRepository could not read streak "$key": $error');
        _markDamaged();
        if (!copied) {
          await copyDamagedBoxFile(gameStreakBoxName, box.path);
          copied = true;
        }
        try {
          await box.delete(key);
          await box.flush();
        } catch (_) {
          // Keep the readable streaks; the copied file holds the original.
        }
      }
    }
  }

  Future<void> _quarantineLater(String key, Object? raw) async {
    try {
      final metaBox = Hive.box<dynamic>(_metaBoxName);
      await _quarantine(metaBox, key, raw);
    } catch (_) {
      // Storage unavailable; nothing else to do without crashing.
    }
  }

  UserData getUserData() {
    try {
      final box = Hive.box<UserData>(userDataBoxName);
      final data = box.get('current', defaultValue: UserData.initial())!;
      if (data.isValid) return data;
      _markDamaged();
      unawaited(_quarantineLater('user_data_current', data.toJson()));
      return data.sanitized();
    } catch (e) {
      debugPrint('getUserData error: $e');
      _markDamaged();
      return UserData.initial();
    }
  }

  Future<void> saveUserData(UserData data) async {
    if (_blockWrites) {
      throw StateError('Saved data is from a newer version and stays read-only');
    }
    try {
      final box = Hive.box<UserData>(userDataBoxName);
      final UserData clean = data.isValid ? data : data.sanitized();
      await box.put('current', clean);
      await box.flush();
      if (box.get('current') != clean) {
        throw StateError('Saved progress did not read back');
      }
    } catch (e) {
      debugPrint('saveUserData error: $e');
      rethrow;
    }
  }

  /// Saves [data] and answers whether it is durable, without throwing.
  Future<bool> trySaveUserData(UserData data) async {
    try {
      await saveUserData(data);
      return true;
    } catch (_) {
      return false;
    }
  }

  List<GameStreak> getAllGameStreaks() {
    try {
      final box = Hive.box<GameStreak>(gameStreakBoxName);
      final List<GameStreak> out = <GameStreak>[];
      for (final dynamic key in box.keys.toList()) {
        try {
          final GameStreak? streak = box.get(key);
          if (streak == null) continue;
          if (streak.isValid) {
            out.add(streak);
          } else {
            _markDamaged();
            unawaited(
              _quarantineLater('game_streak_$key', streak.toJson()),
            );
            out.add(streak.sanitized());
          }
        } catch (e) {
          debugPrint('getAllGameStreaks row error: $e');
          _markDamaged();
        }
      }
      return out;
    } catch (e) {
      debugPrint('getAllGameStreaks error: $e');
      _markDamaged();
      return [];
    }
  }

  GameStreak getGameStreak(String gameId) {
    try {
      final box = Hive.box<GameStreak>(gameStreakBoxName);
      final streak = box.get(gameId, defaultValue: GameStreak.initial(gameId))!;
      if (streak.isValid) return streak;
      _markDamaged();
      unawaited(_quarantineLater('game_streak_$gameId', streak.toJson()));
      return streak.sanitized();
    } catch (e) {
      debugPrint('getGameStreak error: $e');
      _markDamaged();
      return GameStreak.initial(gameId);
    }
  }

  Future<void> saveGameStreak(GameStreak streak) async {
    if (_blockWrites) {
      throw StateError('Saved data is from a newer version and stays read-only');
    }
    try {
      final box = Hive.box<GameStreak>(gameStreakBoxName);
      final GameStreak clean = streak.isValid ? streak : streak.sanitized();
      await box.put(streak.gameId, clean);
      await box.flush();
      if (box.get(streak.gameId) != clean) {
        throw StateError('Saved streak did not read back');
      }
    } catch (e) {
      debugPrint('saveGameStreak error: $e');
      rethrow;
    }
  }

  Future<void> saveAllGameStreaks(List<GameStreak> streaks) async {
    if (_blockWrites) {
      throw StateError('Saved data is from a newer version and stays read-only');
    }
    try {
      final box = Hive.box<GameStreak>(gameStreakBoxName);
      final validStreaks = streaks.where((s) => s.isValid);
      final streakMap = {for (var s in validStreaks) s.gameId: s};
      await box.putAll(streakMap);
      await box.flush();
      for (final entry in streakMap.entries) {
        if (box.get(entry.key) != entry.value) {
          throw StateError('Saved streak did not read back');
        }
      }
    } catch (e) {
      debugPrint('saveAllGameStreaks error: $e');
      rethrow;
    }
  }

  /// Saves repaired or reset streaks and answers whether they are durable.
  Future<bool> trySaveAllGameStreaks(List<GameStreak> streaks) async {
    try {
      await saveAllGameStreaks(streaks);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> saveGameCompletion(UserData userData, GameStreak streak) async {
    if (_blockWrites) {
      throw StateError('Saved data is from a newer version and stays read-only');
    }
    final UserData cleanData = userData.isValid ? userData : userData.sanitized();
    final GameStreak cleanStreak =
        streak.isValid ? streak : streak.sanitized();
    Box<UserData>? userBox;
    Box<GameStreak>? streakBox;
    UserData? oldData;
    GameStreak? oldStreak;
    try {
      userBox = Hive.box<UserData>(userDataBoxName);
      streakBox = Hive.box<GameStreak>(gameStreakBoxName);
      try {
        oldData = userBox.get('current');
      } catch (_) {
        oldData = null;
      }
      try {
        oldStreak = streakBox.get(cleanStreak.gameId);
      } catch (_) {
        oldStreak = null;
      }
      await userBox.put('current', cleanData);
      await streakBox.put(cleanStreak.gameId, cleanStreak);
      await userBox.flush();
      await streakBox.flush();
      if (userBox.get('current') != cleanData ||
          streakBox.get(cleanStreak.gameId) != cleanStreak) {
        throw StateError('Saved completion did not read back');
      }
    } catch (e) {
      debugPrint('saveGameCompletion error: $e');
      // A half-written completion is rolled back so the next attempt can
      // finish it instead of counting it twice or losing the other half.
      try {
        if (userBox != null) {
          if (oldData != null) {
            await userBox.put('current', oldData);
            await userBox.flush();
          } else if (userBox.containsKey('current')) {
            await userBox.delete('current');
            await userBox.flush();
          }
        }
      } catch (_) {}
      try {
        if (streakBox != null) {
          if (oldStreak != null) {
            await streakBox.put(cleanStreak.gameId, oldStreak);
            await streakBox.flush();
          } else if (streakBox.containsKey(cleanStreak.gameId)) {
            await streakBox.delete(cleanStreak.gameId);
            await streakBox.flush();
          }
        }
      } catch (_) {}
      rethrow;
    }
  }

  /// Saves both halves of a completion and answers whether they are durable.
  Future<bool> trySaveGameCompletion(
    UserData userData,
    GameStreak streak,
  ) async {
    try {
      await saveGameCompletion(userData, streak);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> resetAll() async {
    try {
      final userBox = Hive.isBoxOpen(userDataBoxName)
          ? Hive.box<UserData>(userDataBoxName)
          : await Hive.openBox<UserData>(userDataBoxName);
      final streakBox = Hive.isBoxOpen(gameStreakBoxName)
          ? Hive.box<GameStreak>(gameStreakBoxName)
          : await Hive.openBox<GameStreak>(gameStreakBoxName);
      final metaBox = Hive.isBoxOpen(_metaBoxName)
          ? Hive.box<dynamic>(_metaBoxName)
          : await Hive.openBox<dynamic>(_metaBoxName);
      await userBox.clear();
      await streakBox.clear();
      await metaBox.clear();
      await userBox.flush();
      await streakBox.flush();
      await metaBox.put(_versionKey, _currentSchemaVersion);
      await metaBox.flush();
      _hadDamage = false;
      _blockWrites = false;
      return true;
    } catch (e) {
      debugPrint('resetAll error: $e');
      return false;
    }
  }

  Future<bool> clearAll() async {
    try {
      final userBox = Hive.box<UserData>(userDataBoxName);
      final streakBox = Hive.box<GameStreak>(gameStreakBoxName);
      await userBox.clear();
      await streakBox.clear();
      await userBox.flush();
      await streakBox.flush();
      return true;
    } catch (e) {
      debugPrint('clearAll error: $e');
      return false;
    }
  }
}
