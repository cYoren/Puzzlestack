import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'stitches_board.dart';
import 'stitches_engine.dart';
import 'stitches_provider.dart';

class StitchesScreen extends ConsumerWidget {
  const StitchesScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    StitchesNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('stitches', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.stitchesWinTitle,
        message: l10n.stitchesWinMessage,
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
    final state = ref.watch(stitchesProvider);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final notifier = ref.read(stitchesProvider.notifier);

    return BoardGameScaffold(
      title: l10n.stitchesTitle,
      subtitle: l10n.stitchesSubtitle,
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
          for (final size in StitchesSize.values)
            BoardGameChip(
              label: switch (size) {
                StitchesSize.small => l10n.difficultyEasy,
                StitchesSize.large => l10n.difficultyHard,
              },
              selected: size == state.size,
              onTap: () => notifier.setSize(size),
            ),
        ],
      ),
      hud: [
        GameStat(
          label: l10n.stitchesPlaced.toUpperCase(),
          value: '${state.placed}/${state.puzzle.stitchCount}',
          color: DesignSystem.primary,
        ),
      ],
      // A move is data: a drag carries its target cell, a tap does not.
      // The board says what can happen, the notifier decides.
      board: PuzzleBoardView<StitchesState>(
        board: StitchesBoard(state: state),
        onMove: (move) {
          final from = move.source.a * state.cols + move.source.b;
          final target = move.target;
          if (target == null) {
            notifier.tap(from);
          } else {
            notifier.drag(from, target.a * state.cols + target.b);
          }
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
