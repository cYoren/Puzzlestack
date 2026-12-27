import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'edge_match_board.dart';
import 'edge_match_provider.dart';

class EdgeMatchScreen extends ConsumerWidget {
  const EdgeMatchScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    EdgeMatchNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('edge_match', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.edgeMatchWinTitle,
        message: l10n.edgeMatchWinMessage,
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
    final state = ref.watch(edgeMatchProvider);
    final notifier = ref.read(edgeMatchProvider.notifier);
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return BoardGameScaffold(
      title: l10n.edgeMatchTitle,
      subtitle: l10n.edgeMatchSubtitle,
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
          label: l10n.edgeMatchPlaced.toUpperCase(),
          value: '${state.placedTiles}/${state.totalTiles}',
          color: DesignSystem.primary,
        ),
      ],
      board: PuzzleBoardView<EdgeMatchState>(
        board: EdgeMatchBoard(state: state),
        onMove: (move) {
          // Rows above the divider are the board, rows below it are
          // the tray. A move with no target is a tap; a drag carries
          // its target, and the board only ever offers legal ones.
          // The notifier re-checks every placement, so a mismatched
          // tile cannot land however the move arrived.
          final size = state.size;
          final sourceRow = move.source.a;
          final sourceCol = move.source.b;
          final target = move.target;
          if (target == null) {
            if (sourceRow < size) {
              notifier.tapBoardCell(sourceRow * size + sourceCol);
            } else {
              notifier.tapTrayTile((sourceRow - size) * size + sourceCol);
            }
            return;
          }
          if (sourceRow < size) {
            // Dragged back to the tray.
            notifier.returnTile(sourceRow * size + sourceCol);
          } else {
            notifier.placeTile(
              (sourceRow - size) * size + sourceCol,
              target.a * size + target.b,
            );
          }
        },
        onSolved: () => _onSolved(context, ref, notifier),
      ),
    );
  }
}
