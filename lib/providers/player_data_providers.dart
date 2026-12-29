import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../data/export_file_saver.dart';
import '../data/player_data.dart';
import '../data/repositories/game_stats_repository.dart';
import 'game_tier_provider.dart';
import 'pick_providers.dart';
import 'plus_providers.dart';
import 'user_providers.dart';

/// Writes the export JSON as a file and opens the share sheet. Tests override
/// this to capture the file without a platform channel.
typedef ExportFileSaver = Future<bool> Function(String json, String fileName);

Future<bool> _shareExportFile(String json, String fileName) async {
  try {
    final ShareResult result = await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[
          XFile.fromData(
            Uint8List.fromList(utf8.encode(json)),
            name: fileName,
            mimeType: 'application/json',
          ),
        ],
        subject: 'Puzzlestack data',
        mailToFallbackEnabled: false,
      ),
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
      ),
    );
