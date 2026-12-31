import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../core/posthog.dart';
import '../data/export_file_saver.dart';
import '../data/player_data.dart';
import '../data/repositories/game_stats_repository.dart';
import 'daily_five_providers.dart';
import 'deal_preferences_provider.dart';
import 'game_stats_provider.dart';
import 'game_tier_provider.dart';
import 'locale_provider.dart';
import 'pick_providers.dart';
import 'plus_providers.dart';
import 'theme_provider.dart';
import 'user_providers.dart';

/// Writes the export JSON as a file and opens the share sheet. Tests override
/// this to capture the file without a platform channel.
typedef ExportFileSaver =
    Future<bool> Function(String json, String fileName, Rect origin);

ShareParams exportShareParams(String json, String fileName, Rect origin) =>
    ShareParams(
      sharePositionOrigin: origin,
      files: <XFile>[
        XFile.fromData(
          Uint8List.fromList(utf8.encode(json)),
          name: fileName,
          mimeType: 'application/json',
        ),
      ],
      subject: 'Puzzlestack data',
      mailToFallbackEnabled: false,
    );

Future<bool> _shareExportFile(String json, String fileName, Rect origin) async {
  try {
    final ShareResult result = await SharePlus.instance.share(
      exportShareParams(json, fileName, origin),
    );
    if (result.status != ShareResultStatus.unavailable) return true;
    return await saveExportFile(json, fileName);
  } catch (_) {
    return await saveExportFile(json, fileName);
  }
}

final Provider<ExportFileSaver> exportFileSaverProvider =
    Provider<ExportFileSaver>((ref) => _shareExportFile);

final Provider<PlayerDataManager> playerDataManagerProvider =
    Provider<PlayerDataManager>(
      (ref) => PlayerDataManager(
        users: ref.watch(userRepositoryProvider),
        stats: GameStatsRepository.instance,
        pickStore: ref.watch(pickStoreProvider),
        plusStore: ref.watch(plusStoreProvider),
        tierStore: ref.watch(gameTierStoreProvider),
        unfinished: () => ref.read(gameStreakProvider.notifier).unfinished,
      ),
    );

/// Resets everything and shows the result everywhere. Answers whether all of it
/// is gone.
///
/// It takes its turn in the queues that save progress and Daily Five. It does
/// not belong to a screen, so leaving Settings does not stop it halfway.
final Provider<Future<bool> Function()> fullResetProvider =
    Provider<Future<bool> Function()>(
      (ref) => () async {
        final bool done = await ref
            .read(gameStreakProvider.notifier)
            .resetWith(
              () => ref
                  .read(dailyFiveProvider.notifier)
                  .resetWith(
                    () => ref
                        .read(playerDataManagerProvider)
                        .resetAll(analytics: postHog),
                  ),
            );
        ref.read(pickLedgerProvider).forgetOpened();
        ref.read(gameStatsProvider.notifier).reload();
        ref.read(dealPreferencesProvider.notifier).reload();
        ref.read(freeAllowanceProvider.notifier).refresh();
        await ref.read(dailySolveProvider.notifier).refresh(force: true);
        ref.read(analyticsConsentProvider.notifier).set(postHog.consent);
        ref
            .read(analyticsConsentProblemProvider.notifier)
            .set(postHog.consentProblem);
        // Language last: it rebuilds the shell.
        unawaited(
          ref.read(themeProvider.notifier).setThemeMode(AppThemeMode.system),
        );
        unawaited(ref.read(localeProvider.notifier).setLocale(null));
        return done;
      },
    );
