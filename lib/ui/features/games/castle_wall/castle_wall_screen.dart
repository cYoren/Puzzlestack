import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'castle_wall_board.dart';
import 'castle_wall_provider.dart';

class CastleWallScreen extends ConsumerWidget {
  const CastleWallScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    CastleWallNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('castle_wall', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.castleWallWinTitle,
        message: l10n.castleWallWinMessage,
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
    final state = ref.watch(castleWallProvider);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final notifier = ref.read(castleWallProvider.notifier);

    return BoardGameScaffold(
      title: l10n.castleWallTitle,
      subtitle: l10n.castleWallSubtitle,
      actions: [
        BoardGameActions(
          onHint: notifier.hint,
          onReset: notifier.newGame,
          extra: [
            IconButton(
              icon: Icon(Icons.undo_rounded, color: onSurface),
              tooltip: l10n.undo,
              onPressed: state.canUndo ? notifier.undo : null,
            ),
          ],
        ),
      ],
      hud: [
        GameStat(
          label: l10n.castleWallSegments.toUpperCase(),
          value: '${state.laid}',
          color: DesignSystem.primary,
        ),
      ],
      // A move is data: a drag carries its target cell, an edge tap
      // names its segment, a cell tap names its centre. The board says
      // what can happen, the notifier decides.
      board: PuzzleBoardView<CastleWallState>(
        board: CastleWallBoard(state: state),
        onMove: (move) {
          final target = move.target;
          if (target != null) {
            notifier.draw(
              move.source.a * state.cols + move.source.b,
              target.a * state.cols + target.b,
            );
          } else if (move.source.kind == CastleWallBoard.edgeKind) {
            notifier.toggleEdge(move.source.a);
          } else {
            notifier.tapCell(move.source.a * state.cols + move.source.b);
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
