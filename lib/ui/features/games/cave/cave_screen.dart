import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'cave_board.dart';
import 'cave_provider.dart';

class CaveScreen extends ConsumerWidget {
  const CaveScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    CaveNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('cave', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.caveWinTitle,
        message: l10n.caveWinMessage,
        onHome: () {
          Navigator.of(dialogContext).pop();
          Navigator.of(dialogContext).pop();
        },
        onPlayAgain: () {
          notifier.newGame();
          Navigator.of(dialogContext).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(caveProvider);
    final notifier = ref.read(caveProvider.notifier);
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return BoardGameScaffold(
      title: l10n.caveTitle,
      subtitle: l10n.caveSubtitle,
      actions: [
        BoardGameActions(
          onHint: notifier.hint,
          onReset: notifier.newGame,
          extra: [
            IconButton(
              icon: Icon(Icons.undo_rounded, color: onSurface),
              onPressed: state.history.isEmpty ? null : notifier.undo,
            ),
            IconButton(
              icon: Icon(Icons.restart_alt_rounded, color: onSurface),
              onPressed: notifier.restart,
            ),
          ],
        ),
      ],
      hud: [
        GameStat(
          label: l10n.caveDecided.toUpperCase(),
          value: '${state.decided}/${state.puzzle.cellCount}',
          color: DesignSystem.primary,
        ),
      ],
      board: PuzzleBoardView<CaveState>(
        board: CaveBoard(state: state),
        onMove: (move) {
          notifier.tapCell(move.source.a * state.cols + move.source.b);
        },
        onSolved: () => _onSolved(context, ref, notifier),
      ),
    );
  }
}
