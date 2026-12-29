import 'dart:convert';

import 'package:hive_ce/hive.dart';

import '../core/posthog.dart';
import '../core/review_prompt_service.dart';
import 'daily/daily_five.dart';
import 'daily/daily_solves.dart';
import 'damaged_box_copy.dart';
import 'deal_preferences.dart';
import 'game_tiers.dart';
import 'models/game_streak.dart';
import 'models/unfinished_completion.dart';
import 'key_value_store.dart';
import 'picks/hint_ledger.dart';
import 'picks/pick_ledger.dart';
import 'purchase/plus_store.dart';
import 'repositories/game_stats_repository.dart';
import 'repositories/user_repository.dart';
import 'safe_hive_open.dart';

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
    List<UnfinishedCompletion> Function()? unfinished,
  }) : _unfinished = unfinished ?? users.getUnfinishedCompletions,
       _now = now ?? DateTime.now,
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

  /// The finishes that still wait, also when even their list is not on disk.
  final List<UnfinishedCompletion> Function() _unfinished;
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
          'unfinished': <Object?>[
            for (final UnfinishedCompletion finish in _unfinished())
              finish.toJson(),
          ],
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
      final Box<dynamic>? box = await openHiveBoxSafely<dynamic>(boxName);
      if (box == null) return false;
      await box.clear();
      await box.flush();
      return await deleteDamagedBoxFiles(boxName);
    } catch (_) {
      return false;
    }
  }

  /// Deletes progress, streaks, statistics, Daily Five and settings, with every
  /// damaged copy kept aside, and gives usage data a new identity. Plus, today's
  /// pick and hint rows and the choice about usage data stay. The app calls it
  /// through `fullResetProvider`, which keeps running saves out of the way.
  Future<bool> resetAll({required PostHog analytics}) async {
    final beforePlus = PlusStore(plusStore).read();
    final Future<bool> Function(String) clearBox =
        _clearSettingsBox ?? _clearBox;
    final List<bool> done = <bool>[
      await users.resetAll(),
      await stats.resetAll(),
      await clearKeyValueStoreExcept(pickStore, <String>{
        PickLedger.dayKey,
        HintLedger.dayKey,
      }),
      await deleteDamagedBoxFiles(PickLedger.boxName),
      await clearBox(_themeBox),
      await clearBox(_localeBox),
      await ReviewPromptService.reset(),
      await analytics.resetIdentity(),
    ];
    final bool ok = !done.contains(false);

    // The Plus row is never touched; verify it survived this reset.
    return ok && PlusStore(plusStore).read() == beforePlus;
  }
}
