import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'line_panel_board.dart';
import 'line_panel_engine.dart';
import 'line_panel_provider.dart';

class LinePanelScreen extends ConsumerWidget {
  const LinePanelScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    LinePanelNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('line_panel', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.linePanelWinTitle,
        message: l10n.linePanelWinMessage,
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
    final state = ref.watch(linePanelProvider);
    final notifier = ref.read(linePanelProvider.notifier);

    return BoardGameScaffold(
      title: l10n.linePanelTitle,
      subtitle: l10n.linePanelSubtitle,
      actions: [
        BoardGameActions(
          onHint: notifier.hint,
          onReset: notifier.newGame,
        ),
      ],
      hud: [
        GameStat(
          label: l10n.linePanelDots.toUpperCase(),
          value: '${state.visitedDots}/${state.totalDots}',
          color: DesignSystem.primary,
        ),
      ],
      // A move is data: a drag carries its target vertex, a tap names
      // the edge itself. The board says what can happen, the notifier
      // decides, and broken edges never become moves at all.
      board: PuzzleBoardView<LinePanelState>(
        board: LinePanelBoard(state: state),
        onMove: (move) {
          final target = move.target;
          if (target != null) {
            notifier.toggleVertices(
              LinePanelEngine.vertex(move.source.a, move.source.b),
              LinePanelEngine.vertex(target.a, target.b),
            );
            return;
          }
          final a = LinePanelEngine.vertex(move.source.a, move.source.b);
          final b = move.source.kind == 'edgeH'
              ? LinePanelEngine.vertex(move.source.a, move.source.b + 1)
              : LinePanelEngine.vertex(move.source.a + 1, move.source.b);
          notifier.toggleEdge(LinePanelEngine.edgeId(a, b));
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
