import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'reconnect_board.dart';
import 'reconnect_engine.dart';
import 'reconnect_provider.dart';

class ReconnectScreen extends ConsumerWidget {
  const ReconnectScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    ReconnectNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('reconnect', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.reconnectWinTitle,
        message: l10n.reconnectWinMessage,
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
    final state = ref.watch(reconnectProvider);
    final notifier = ref.read(reconnectProvider.notifier);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    const engine = ReconnectEngine();
    final connected = engine
        .connectedCells(engine.masksFor(state.puzzle, state.rotations))
        .length;

    return BoardGameScaffold(
      title: l10n.reconnectTitle,
      subtitle: l10n.reconnectSubtitle,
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
          label: l10n.reconnectConnected.toUpperCase(),
          value: '$connected/${state.puzzle.cellCount}',
          color: DesignSystem.primary,
        ),
      ],
      board: PuzzleBoardView<ReconnectState>(
        board: ReconnectBoard(state: state),
        onMove: (move) {
          notifier.tapCell(move.source.a * state.cols + move.source.b);
        },
        onSolved: () => _onSolved(context, ref, notifier),
      ),
      // The board contract has no long press, so the second rotation
      // direction is this control: tap turns the chosen way.
      footer: BoardGameChipRow(
        chips: [
          BoardGameChip(
            label: l10n.reconnectClockwise,
            selected: state.clockwise,
            onTap: () => notifier.setClockwise(true),
          ),
          BoardGameChip(
            label: l10n.reconnectCounterclockwise,
            selected: !state.clockwise,
            onTap: () => notifier.setClockwise(false),
          ),
        ],
      ),
    );
  }
}
