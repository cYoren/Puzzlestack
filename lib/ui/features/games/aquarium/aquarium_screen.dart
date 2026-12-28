import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'aquarium_board.dart';
import 'aquarium_provider.dart';

class AquariumScreen extends ConsumerWidget {
  const AquariumScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    AquariumNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('aquarium', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.aquariumWinTitle,
        message: l10n.aquariumWinMessage,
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
    final state = ref.watch(aquariumProvider);
    final notifier = ref.read(aquariumProvider.notifier);

    return BoardGameScaffold(
      title: l10n.aquariumTitle,
      subtitle: l10n.aquariumSubtitle,
      actions: [
        BoardGameActions(
          onHint: notifier.hint,
          onReset: notifier.newGame,
          extra: [
            IconButton(
              icon: const Icon(Icons.undo_rounded),
              tooltip: l10n.undo,
              onPressed: state.canUndo ? notifier.undo : null,
            ),
          ],
        ),
      ],
      hud: [
        GameStat(
          label: l10n.aquariumFilled.toUpperCase(),
          value: '${state.filled}/${state.puzzle.solutionFilled}',
          color: DesignSystem.primary,
        ),
      ],
      board: PuzzleBoardView<AquariumState>(
        board: AquariumBoard(state: state),
        onMove: (move) {
          notifier.tapCell(move.source.a, move.source.b);
        },
        onSolved: () => _onSolved(context, ref, notifier),
      ),
    );
  }
}
