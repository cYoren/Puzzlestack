import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'undead_board.dart';
import 'undead_engine.dart';
import 'undead_provider.dart';

class UndeadScreen extends ConsumerWidget {
  const UndeadScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    UndeadNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('undead', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.undeadWinTitle,
        message: l10n.undeadWinMessage,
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
    final state = ref.watch(undeadProvider);
    final notifier = ref.read(undeadProvider.notifier);
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return BoardGameScaffold(
      title: l10n.undeadTitle,
      subtitle: l10n.undeadSubtitle,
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
          for (final size in UndeadSize.values)
            BoardGameChip(
              label: switch (size) {
                UndeadSize.easy => l10n.difficultyEasy,
                UndeadSize.feed => l10n.difficultyMedium,
                UndeadSize.hard => l10n.difficultyHard,
              },
              selected: size == state.size,
              onTap: () => notifier.setSize(size),
            ),
        ],
      ),
      // The totals are part of the puzzle, so they stay on screen as
      // placed over total per monster type.
      hud: [
        GameStat(
          label: l10n.undeadGhosts.toUpperCase(),
          value: '${state.ghosts}/${state.puzzle.ghostTotal}',
          color: DesignSystem.primary,
        ),
        GameStat(
          label: l10n.undeadVampires.toUpperCase(),
          value: '${state.vampires}/${state.puzzle.vampireTotal}',
          color: DesignSystem.gameRed,
        ),
        GameStat(
          label: l10n.undeadZombies.toUpperCase(),
          value: '${state.zombies}/${state.puzzle.zombieTotal}',
          color: DesignSystem.gameGreen,
        ),
      ],
      board: PuzzleBoardView<UndeadState>(
        board: UndeadBoard(state: state),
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
