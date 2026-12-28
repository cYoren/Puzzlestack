import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'subsets_board.dart';
import 'subsets_engine.dart';
import 'subsets_provider.dart';

class SubsetsScreen extends ConsumerWidget {
  const SubsetsScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    SubsetsNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('subsets', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.subsetsWinTitle,
        message: l10n.subsetsWinMessage,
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
    final state = ref.watch(subsetsProvider);
    final notifier = ref.read(subsetsProvider.notifier);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final focused = state.focusedCell;
    final focusedEntry =
        focused == null ? kSubsetsUnset : state.entries[focused];
    final focusedGiven = focused != null && state.puzzle.isGiven(focused);

    return BoardGameScaffold(
      title: l10n.subsetsTitle,
      subtitle: l10n.subsetsSubtitle,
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
          label: l10n.subsetsPlaced.toUpperCase(),
          value: '${state.decided}/${state.puzzle.cellCount}',
          color: DesignSystem.primary,
        ),
      ],
      board: PuzzleBoardView<SubsetsState>(
        board: SubsetsBoard(state: state),
        onMove: (move) {
          notifier.focusCell(move.source.a * state.cols + move.source.b);
        },
        onSolved: () => _onSolved(context, ref, notifier),
      ),
      // Cell focus plus letter row: in-cell letter targets would be
      // about 40dp at 320dp, under the tap floor, so the letters live
      // here at full chip size and edit the focused cell. A chip
      // reads selected when its letter is in the focused set. Empty
      // decides the focused cell holds no letters; Clear returns it
      // to undecided. On a given cell the row is inert, which the
      // unselected chips show.
      footer: BoardGameChipRow(
        chips: [
          for (var letter = 0; letter < 4; letter++)
            BoardGameChip(
              label: kSubsetsLetters[letter],
              selected: !focusedGiven &&
                  focusedEntry != kSubsetsUnset &&
                  focusedEntry & (1 << letter) != 0,
              onTap: () => notifier.toggleLetter(letter),
            ),
          BoardGameChip(
            label: l10n.subsetsEmpty,
            selected: !focusedGiven && focusedEntry == 0,
            onTap: notifier.setEmpty,
          ),
          BoardGameChip(
            label: l10n.subsetsClear,
            selected: false,
            onTap: notifier.clearCell,
          ),
        ],
      ),
    );
  }
}
