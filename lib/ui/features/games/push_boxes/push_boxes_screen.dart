import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'push_boxes_board.dart';
import 'push_boxes_provider.dart';

class PushBoxesScreen extends ConsumerWidget {
  const PushBoxesScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    PushBoxesNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('push_boxes', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.pushBoxesWinTitle,
        message: l10n.pushBoxesWinMessage,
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
    final state = ref.watch(pushBoxesProvider);
    final notifier = ref.read(pushBoxesProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    return BoardGameScaffold(
      title: l10n.pushBoxesTitle,
      subtitle: l10n.pushBoxesSubtitle,
      actions: [
        BoardGameActions(
          onHint: notifier.hint,
          onReset: notifier.newGame,
        ),
      ],
      hud: [
        GameStat(
          label: l10n.pushBoxesBoxes.toUpperCase(),
          value: '${state.boxesHome}/${state.puzzle.boxCount}',
          color: DesignSystem.primary,
        ),
        GameStat(
          label: l10n.pushBoxesPushes.toUpperCase(),
          value: '${state.pushes}/${state.puzzle.par}',
          color: DesignSystem.primary,
        ),
      ],
      // A move is data: a drag carries its target cell, a tap does not.
      // Both mean step or push one cell from where the player stands.
      board: PuzzleBoardView<PushBoxesState>(
        board: PushBoxesBoard(state: state),
        onMove: (move) {
          final target = move.target;
          if (target == null) {
            notifier.tapCell(move.source.a * state.cols + move.source.b);
          } else {
            notifier.tapCell(target.a * state.cols + target.b);
          }
        },
        onSolved: () => _onSolved(context, ref, notifier),
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The deadlock warning: a box in a proven dead place means the
          // room cannot be finished from here. It stays up until undo or
          // restart takes the box back, so nobody pushes on in a dead room
          // without knowing.
          if (state.isDead)
            Container(
              margin: const EdgeInsets.symmetric(
                horizontal: DesignSystem.spaceLG,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: DesignSystem.spaceMD,
                vertical: DesignSystem.spaceSM,
              ),
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(DesignSystem.radiusMD),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: scheme.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      l10n.pushBoxesDeadlock,
                      style: TextStyle(
                        fontSize: DesignSystem.fontSizeSM,
                        fontWeight: FontWeight.w800,
                        color: scheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (state.isDead) const SizedBox(height: DesignSystem.spaceSM),
          BoardGameChipRow(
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
        ],
      ),
    );
  }
}
