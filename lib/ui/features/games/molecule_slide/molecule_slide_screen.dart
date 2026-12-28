import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'molecule_slide_board.dart';
import 'molecule_slide_provider.dart';

class MoleculeSlideScreen extends ConsumerWidget {
  const MoleculeSlideScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    MoleculeSlideNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('molecule_slide', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.moleculeSlideWinTitle,
        message: l10n.moleculeSlideWinMessage,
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
    final state = ref.watch(moleculeSlideProvider);
    final notifier = ref.read(moleculeSlideProvider.notifier);

    return BoardGameScaffold(
      title: l10n.moleculeSlideTitle,
      subtitle: l10n.moleculeSlideSubtitle,
      actions: [
        BoardGameActions(
          onHint: notifier.hint,
          onReset: notifier.newGame,
        ),
      ],
      hud: [
        GameStat(
          label: l10n.moleculeSlideSlides.toUpperCase(),
          value: '${state.slides}/${state.par}',
          color: DesignSystem.primary,
        ),
        GameStat(
          label: l10n.moleculeSlideTarget.toUpperCase(),
          value: 'H-O-H',
          color: DesignSystem.primary,
        ),
      ],
      // A move is data: a drag carries its target cell and names a
      // direction, a tap does not. The board says what can happen, the
      // notifier decides.
      board: PuzzleBoardView<MoleculeSlideState>(
        board: MoleculeSlideBoard(state: state),
        onMove: (move) {
          final from = move.source.a * state.cols + move.source.b;
          final target = move.target;
          if (target == null) {
            notifier.tapCell(from);
          } else {
            notifier.dragAtom(from, target.a * state.cols + target.b);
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
