import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'palisade_board.dart';
import 'palisade_engine.dart';
import 'palisade_provider.dart';

class PalisadeScreen extends ConsumerWidget {
  const PalisadeScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    PalisadeNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('palisade', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.palisadeWinTitle,
        message: l10n.palisadeWinMessage,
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
    final state = ref.watch(palisadeProvider);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final notifier = ref.read(palisadeProvider.notifier);
    final board = PalisadeBoard(state: state);

    return BoardGameScaffold(
      title: l10n.palisadeTitle,
      subtitle: l10n.palisadeSubtitle,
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
          for (final size in PalisadeSize.values)
            BoardGameChip(
              label: switch (size) {
                PalisadeSize.small => l10n.difficultyEasy,
                PalisadeSize.medium => l10n.difficultyMedium,
                PalisadeSize.large => l10n.difficultyHard,
              },
              selected: size == state.size,
              onTap: () => notifier.setSize(size),
            ),
        ],
      ),
      hud: [
        GameStat(
          label: l10n.palisadeRegions.toUpperCase(),
          value: '${state.closedRegions}/${state.puzzle.regionCount}',
          color: DesignSystem.primary,
        ),
      ],
      board: PuzzleBoardView<PalisadeState>(
        board: board,
        onMove: (move) {
          final edge = board.edgeIndexOf(move.source);
          if (edge != null) notifier.toggle(edge);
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
