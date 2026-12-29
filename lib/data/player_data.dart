import 'dart:convert';

import 'package:hive_ce/hive.dart';

import '../core/posthog.dart';
import '../core/review_prompt_service.dart';
import 'daily/daily_five.dart';
import 'daily/daily_solves.dart';
import 'deal_preferences.dart';
import 'game_tiers.dart';
import 'models/game_streak.dart';
import 'key_value_store.dart';
import 'picks/hint_ledger.dart';
import 'picks/pick_ledger.dart';
import 'purchase/plus_store.dart';
import 'repositories/game_stats_repository.dart';
import 'repositories/user_repository.dart';

/// The documented export envelope and the full reset.
///
/// Export leaves out the usage consent and the statistics install id on
/// purpose; reset keeps the Plus row and today's free pick and hint rows so a
/// reset never hands out new free uses or takes a paid purchase away.
class PlayerDataManager {
  PlayerDataManager({
    required this.users,
    required this.stats,
    required this.pickStore,
    required this.plusStore,
    required this.tierStore,
    DateTime Function()? now,
    Future<bool> Function(String boxName)? clearSettingsBox,
    Object? Function(String boxName, String key)? readSetting,
  }) : _now = now ?? DateTime.now,
       _clearSettingsBox = clearSettingsBox,
       _readSetting = readSetting;

  static const String exportFormat = 'puzzlestack-export';
  static const int exportVersion = 1;

  static const String _themeBox = 'theme_settings';
  static const String _themeKey = 'theme_mode';
  static const String _localeBox = 'app_settings';
  static const String _localeKey = 'locale_code';
  static const String _seedHistoryKey = 'feed.seed_history';

  final UserRepository users;
  final GameStatsRepository stats;
  final KeyValueStore pickStore;
  final KeyValueStore plusStore;
  final GameTierStore tierStore;
  final DateTime Function() _now;
  final Future<bool> Function(String boxName)? _clearSettingsBox;
  final Object? Function(String boxName, String key)? _readSetting;

  /// The versioned object written to the export file.
  Map<String, Object?> buildExport() {
    final List<GameStreak> streaks = users.getAllGameStreaks();
    final Map<String, dynamic> statsRows = stats.exportRows();
    final Map<String, String> tiers = <String, String>{};
    for (final String gameId in gameLadders.keys) {
      final String? tier = tierStore.tierFor(gameId);
      if (tier != null) tiers[gameId] = tier;
    }
    final Object? rawTheme =
        _readSetting?.call(_themeBox, _themeKey) ??
        _readOpenBox(_themeBox, _themeKey);
    final Object? rawLocale =
        _readSetting?.call(_localeBox, _localeKey) ??
        _readOpenBox(_localeBox, _localeKey);
    final String theme = rawTheme == 'light' || rawTheme == 'dark'
        ? rawTheme as String
        : 'system';
    final String? locale =
        rawLocale is String && rawLocale.isNotEmpty ? rawLocale : null;

    return <String, Object?>{
      'format': exportFormat,
      'version': exportVersion,
      'exportedAt': _now().toUtc().toIso8601String(),
      'app': 'puzzlestack',
      'data': <String, Object?>{
        'progress': <String, Object?>{
          'user': users.getUserData().toJson(),
          'streaks': <String, Object?>{
            for (final GameStreak streak in streaks)
              streak.gameId: streak.toJson(),
          },
          'stats': statsRows['stats'],
          'seenGames': statsRows['seenGames'],
          'tiers': tiers,
        },
        'dailyFive': pickStore.read(DailyFiveStore.storageKey),
        'picks': <String, Object?>{
          'day': pickStore.read(PickLedger.dayKey),
          'hintsDay': pickStore.read(HintLedger.dayKey),
          'dailySolves': pickStore.read(DailySolveLedger.rowKey),
          'opened': pickStore.read(PickLedger.openedKey),
          'seedHistory': pickStore.read(_seedHistoryKey),
        },
        'dealPreferences': pickStore.read(DealPreferencesStore.storageKey),
        'settings': <String, Object?>{
          'theme': theme,
          'locale': locale,
        },
        'plus': plusStore.read(PlusStore.rowKey),
      },
    };
  }

  String buildExportJson() =>
      const JsonEncoder.withIndent('  ').convert(buildExport());

  Object? _readOpenBox(String boxName, String key) {
    try {
      if (!Hive.isBoxOpen(boxName)) return null;
      return Hive.box<dynamic>(boxName).get(key);
    } catch (_) {
      return null;
    }
  }

  Future<bool> _clearBox(String boxName) async {
    try {
      final Box<dynamic> box = Hive.isBoxOpen(boxName)
          ? Hive.box<dynamic>(boxName)
          : await Hive.openBox<dynamic>(boxName);
      await box.clear();
      await box.flush();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Clears progress, streaks, statistics, saved game state, Daily Five,
  /// settings, consent and the statistics identity. Keeps Plus and today's
  /// pick and hint rows.
  Future<bool> resetAll({required PostHog analytics}) async {
    final beforePlus = PlusStore(plusStore).read();
    bool ok = true;

    ok = await users.resetAll() && ok;
    ok = await stats.resetAll() && ok;
    ok = await clearKeyValueStoreExcept(pickStore, <String>{
          PickLedger.dayKey,
          HintLedger.dayKey,
        }) &&
        ok;
    final Future<bool> Function(String) clearBox =
        _clearSettingsBox ?? _clearBox;
    ok = await clearBox(_themeBox) && ok;
    ok = await clearBox(_localeBox) && ok;
    ok = await ReviewPromptService.reset() && ok;
    ok = await analytics.resetIdentity() && ok;

    // The Plus row is never touched; verify it survived this reset.
    if (PlusStore(plusStore).read() != beforePlus) ok = false;
    return ok;
  }
}
