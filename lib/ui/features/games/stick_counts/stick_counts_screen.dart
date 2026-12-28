import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'stick_counts_board.dart';
import 'stick_counts_engine.dart';
import 'stick_counts_provider.dart';

class StickCountsScreen extends ConsumerWidget {
  const StickCountsScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    StickCountsNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('stick_counts', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.stickCountsWinTitle,
        message: l10n.stickCountsWinMessage,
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
    final state = ref.watch(stickCountsProvider);
    final notifier = ref.read(stickCountsProvider.notifier);
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return BoardGameScaffold(
      title: l10n.stickCountsTitle,
      // The subtitle teaches the two number meanings on the first board,
      // before any guide is opened: a white number is a stick length, a
      // black number counts stick ends pointing into the black cell.
      subtitle: l10n.stickCountsSubtitle,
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
          for (final size in StickCountsSize.values)
            BoardGameChip(
              label: switch (size) {
                StickCountsSize.small => l10n.difficultyEasy,
                StickCountsSize.medium => l10n.difficultyMedium,
                StickCountsSize.large => l10n.difficultyHard,
              },
              selected: size == state.size,
              onTap: () => notifier.setSize(size),
            ),
        ],
      ),
      hud: [
        GameStat(
          label: l10n.stickCountsDecided.toUpperCase(),
          value: '${state.decided}/${state.puzzle.whiteCount}',
          color: DesignSystem.primary,
        ),
      ],
      board: PuzzleBoardView<StickCountsState>(
        board: StickCountsBoard(state: state),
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
