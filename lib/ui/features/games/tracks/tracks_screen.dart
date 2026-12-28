import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'tracks_board.dart';
import 'tracks_engine.dart';
import 'tracks_provider.dart';

class TracksScreen extends ConsumerWidget {
  const TracksScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    TracksNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('tracks', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.tracksWinTitle,
        message: l10n.tracksWinMessage,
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
    final state = ref.watch(tracksProvider);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final notifier = ref.read(tracksProvider.notifier);

    return BoardGameScaffold(
      title: l10n.tracksTitle,
      subtitle: l10n.tracksSubtitle,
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
          label: l10n.tracksLaid.toUpperCase(),
          value: '${state.laid}/$kTracksLength',
          color: DesignSystem.primary,
        ),
      ],
      // A move is data: a drag carries its target cell, a tap does not.
      // The board says what can happen, the notifier decides.
      board: PuzzleBoardView<TracksState>(
        board: TracksBoard(state: state),
        onMove: (move) {
          final from = move.source.a * state.cols + move.source.b;
          final target = move.target;
          if (target == null) {
            notifier.tap(from);
          } else {
            notifier.draw(from, target.a * state.cols + target.b);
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
