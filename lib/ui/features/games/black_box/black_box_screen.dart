import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'black_box_board.dart';
import 'black_box_engine.dart';
import 'black_box_provider.dart';

class BlackBoxScreen extends ConsumerWidget {
  const BlackBoxScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    BlackBoxNotifier notifier,
  ) async {
    final state = ref.read(blackBoxProvider);
    if (state.mode.isTeaching) {
      // Teaching stages advance quietly: no streak, no dialog, the next
      // board is the reward. The hidden teaching board deals easy.
      notifier.advanceTeaching();
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final scoreLabel = switch (state.score) {
      BlackBoxScore.gold => l10n.blackBoxScoreGold,
      BlackBoxScore.silver => l10n.blackBoxScoreSilver,
      BlackBoxScore.bronze => l10n.blackBoxScoreBronze,
    };
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('black_box', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.blackBoxWinTitle,
        message: '${l10n.blackBoxWinMessage} $scoreLabel',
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

  /// The teaching prompt for the beam about to be fired, so the lesson
  /// lands before the tap, not after it. Null in real play.
  String? _teachingPrompt(AppLocalizations l10n, BlackBoxState state) {
    return switch (state.mode) {
      BlackBoxMode.teachingVisibleOne => switch (state.beamsFired) {
          0 => l10n.blackBoxTeachStraight,
          1 => l10n.blackBoxTeachHit,
          _ => l10n.blackBoxTeachBend,
        },
      BlackBoxMode.teachingVisibleTwo => state.beamsFired == 0
          ? l10n.blackBoxTeachReflect
          : l10n.blackBoxTeachDoor,
      BlackBoxMode.teachingHidden => l10n.blackBoxTeachHidden,
      BlackBoxMode.easy || BlackBoxMode.standard => null,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(blackBoxProvider);
    final notifier = ref.read(blackBoxProvider.notifier);

    return BoardGameScaffold(
      title: l10n.blackBoxTitle,
      subtitle: _teachingPrompt(l10n, state) ?? l10n.blackBoxSubtitle,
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
      toolbar: BoardGameChipRow(
        chips: [
          BoardGameChip(
            label: l10n.blackBoxTeaching,
            selected: state.mode.isTeaching,
            onTap: () =>
                notifier.setMode(BlackBoxMode.teachingVisibleOne),
          ),
          BoardGameChip(
            label: l10n.blackBoxEasy,
            selected: state.mode == BlackBoxMode.easy,
            onTap: () => notifier.setMode(BlackBoxMode.easy),
          ),
          BoardGameChip(
            label: l10n.blackBoxStandard,
            selected: state.mode == BlackBoxMode.standard,
            onTap: () => notifier.setMode(BlackBoxMode.standard),
          ),
        ],
      ),
      hud: [
        GameStat(
          label: l10n.blackBoxBeams.toUpperCase(),
          value: '${state.effectiveBeams}',
          color: DesignSystem.primary,
        ),
        GameStat(
          label: l10n.blackBoxBalls.toUpperCase(),
          value: '${state.ballMarks}/${state.puzzle.ballCount}',
          color: DesignSystem.primary,
        ),
        if (state.lastSubmitWrong)
          GameStat(
            label: l10n.blackBoxSubmit.toUpperCase(),
            value: l10n.blackBoxWrong,
            color: DesignSystem.error,
          ),
      ],
      board: PuzzleBoardView<BlackBoxState>(
        board: BlackBoxBoard(state: state),
        onMove: (move) {
          if (move.source.kind == BlackBoxBoard.entryKind) {
            notifier.fire(move.source.a);
          } else {
            notifier.cycle(move.source.a * state.cols + move.source.b);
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
          if (!state.mode.ballsVisible)
            BoardGameChip(
              label: l10n.blackBoxSubmit,
              selected: state.canSubmit,
              onTap: notifier.submit,
            ),
        ],
      ),
    );
  }
}
