import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'mate_in_one_board.dart';
import 'mate_in_one_provider.dart';

class MateInOneScreen extends ConsumerWidget {
  const MateInOneScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    MateInOneNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('mate_in_one', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.mateInOneWinTitle,
        message: l10n.mateInOneWinMessage,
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

  String _feedbackLabel(AppLocalizations l10n, MateInOneFeedback feedback) =>
      switch (feedback) {
        MateInOneFeedback.none => l10n.mateInOneWhiteToMove,
        MateInOneFeedback.notCheck => l10n.mateInOneNotCheck,
        MateInOneFeedback.checkNotMate => l10n.mateInOneCheckNotMate,
        MateInOneFeedback.illegal => l10n.mateInOneIllegal,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(mateInOneProvider);
    final notifier = ref.read(mateInOneProvider.notifier);
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return BoardGameScaffold(
      title: l10n.mateInOneTitle,
      subtitle: l10n.mateInOneSubtitle,
      actions: [
        BoardGameActions(
          onHint: notifier.hint,
          onReset: notifier.newGame,
          extra: [
            IconButton(
              icon: Icon(Icons.undo_rounded, color: onSurface),
              onPressed: state.canUndo ? notifier.undo : null,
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
          label: l10n.mateInOneAttempts.toUpperCase(),
          value: '${state.attempts}',
          color: DesignSystem.primary,
        ),
        GameStat(
          label: l10n.mateInOneStatus.toUpperCase(),
          value: _feedbackLabel(l10n, state.feedback),
          color: state.feedback == MateInOneFeedback.none
              ? DesignSystem.primary
              : DesignSystem.gameRed,
        ),
      ],
      board: PuzzleBoardView<MateInOneState>(
        board: MateInOneBoard(state: state),
        onMove: (move) {
          // Tap piece, then destination: both taps arrive as cell taps
          // and the notifier owns the selection. A drag from a piece to
          // a destination is the same two taps in one gesture.
          final from = move.source.a * state.cols + move.source.b;
          final target = move.target;
          if (target == null) {
            notifier.tapCell(from);
          } else {
            notifier.tapCell(from);
            notifier.tapCell(target.a * state.cols + target.b);
          }
        },
        onSolved: () => _onSolved(context, ref, notifier),
      ),
      // Promotion needs a piece choice, and guessing queen would hide
      // underpromotion mates, so the footer becomes the picker while a
      // promotion destination is pending.
      footer: state.awaitingPromotion
          ? BoardGameChipRow(
              chips: [
                for (final piece in const ['Q', 'R', 'B', 'N'])
                  BoardGameChip(
                    label: switch (piece) {
                      'Q' => l10n.mateInOnePromoteQueen,
                      'R' => l10n.mateInOnePromoteRook,
                      'B' => l10n.mateInOnePromoteBishop,
                      _ => l10n.mateInOnePromoteKnight,
                    },
                    selected: false,
                    onTap: () => notifier.choosePromotion(piece),
                  ),
              ],
            )
          : BoardGameChipRow(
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
