import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'hex_match_board.dart';
import 'hex_match_engine.dart';
import 'hex_match_provider.dart';

class HexMatchScreen extends ConsumerWidget {
  const HexMatchScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    HexMatchNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('hex_match', xpAmount: 20);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.hexMatchWinTitle,
        message: l10n.hexMatchWinMessage,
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
    final state = ref.watch(hexMatchProvider);
    final notifier = ref.read(hexMatchProvider.notifier);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    const engine = HexMatchEngine();
    final matched =
        engine.matchedCount(engine.tilesFor(state.puzzle, state.rotations));

    return BoardGameScaffold(
      title: l10n.hexMatchTitle,
      subtitle: l10n.hexMatchSubtitle,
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
          label: l10n.hexMatchMatched.toUpperCase(),
          value: '$matched/${kHexMatchEdges.length}',
          color: DesignSystem.primary,
        ),
      ],
      board: PuzzleBoardView<HexMatchState>(
        board: HexMatchBoard(state: state),
        onMove: (move) {
          notifier.tapTile(move.source.a);
        },
        onSolved: () => _onSolved(context, ref, notifier),
      ),
      // The board contract has no long press, so the second rotation
      // direction is this control: tap turns the chosen way.
      footer: BoardGameChipRow(
        chips: [
          BoardGameChip(
            label: l10n.hexMatchClockwise,
            selected: state.clockwise,
            onTap: () => notifier.setClockwise(true),
          ),
          BoardGameChip(
            label: l10n.hexMatchCounterclockwise,
            selected: !state.clockwise,
            onTap: () => notifier.setClockwise(false),
          ),
        ],
      ),
    );
  }
}
