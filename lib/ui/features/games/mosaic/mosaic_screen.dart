import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'mosaic_board.dart';
import 'mosaic_engine.dart';
import 'mosaic_provider.dart';

class MosaicScreen extends ConsumerWidget {
  const MosaicScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    MosaicNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('mosaic', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.mosaicWinTitle,
        message: l10n.mosaicWinMessage,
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
    final state = ref.watch(mosaicProvider);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final notifier = ref.read(mosaicProvider.notifier);

    return BoardGameScaffold(
      title: l10n.mosaicTitle,
      subtitle: l10n.mosaicSubtitle,
      actions: [
        BoardGameActions(
          onHint: notifier.hint,
          onReset: notifier.newGame,
          extra: [
            IconButton(
              icon: Icon(Icons.undo_rounded, color: onSurface),
              tooltip: l10n.undo,
              onPressed: notifier.canUndo ? notifier.undo : null,
            ),
          ],
        ),
      ],
      toolbar: BoardGameChipRow(
        chips: [
          for (final size in MosaicSize.values)
            BoardGameChip(
              label: switch (size) {
                MosaicSize.small => l10n.difficultyEasy,
                MosaicSize.medium => l10n.difficultyMedium,
                MosaicSize.large => l10n.difficultyHard,
              },
              selected: size == state.size,
              onTap: () => notifier.setSize(size),
            ),
        ],
      ),
      hud: [
        GameStat(
          label: l10n.mosaicDecided.toUpperCase(),
          value: '${state.decided}/${state.puzzle.cellCount}',
          color: DesignSystem.primary,
        ),
      ],
      board: PuzzleBoardView<MosaicState>(
        board: MosaicBoard(state: state),
        onMove: (move) {
          notifier.cycle(move.source.a * state.cols + move.source.b);
        },
        onSolved: () => _onSolved(context, ref, notifier),
      ),
      footer: BoardGameChipRow(
        chips: [
          BoardGameChip(
            label: l10n.undo,
            selected: false,
            onTap: notifier.undo,
          ),
          BoardGameChip(
            label: l10n.restartPuzzle,
            selected: false,
            onTap: notifier.restart,
          ),
        ],
      ),
    );
  }
}
