import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'chocona_board.dart';
import 'chocona_provider.dart';

class ChoconaScreen extends ConsumerWidget {
  const ChoconaScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    ChoconaNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('chocona', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.choconaWinTitle,
        message: l10n.choconaWinMessage,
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
    final state = ref.watch(choconaProvider);
    final notifier = ref.read(choconaProvider.notifier);

    return BoardGameScaffold(
      title: l10n.choconaTitle,
      subtitle: l10n.choconaSubtitle,
      actions: [
        BoardGameActions(
          onHint: notifier.hint,
          onReset: notifier.newGame,
        ),
      ],
      hud: [
        GameStat(
          label: l10n.choconaDecided.toUpperCase(),
          value: '${state.decided}/${state.puzzle.cellCount}',
          color: DesignSystem.primary,
        ),
      ],
      board: PuzzleBoardView<ChoconaState>(
        board: ChoconaBoard(state: state),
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
