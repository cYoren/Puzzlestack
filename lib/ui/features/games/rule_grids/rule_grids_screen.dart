import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'rule_grids_board.dart';
import 'rule_grids_engine.dart';
import 'rule_grids_provider.dart';

/// Library curated screen: example pairs to study, the test input, the
/// paintable canvas, and the palette. Generous time, no feed card: the
/// layout spends its height on reading material first, painting second.
class RuleGridsScreen extends ConsumerWidget {
  const RuleGridsScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    RuleGridsNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('rule_grids', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.ruleGridsWinTitle,
        message: l10n.ruleGridsWinMessage,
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

  /// Cell size for the reading grids, so the tallest example on this
  /// task fits the strip whatever the task's shapes are.
  double _miniCell(RuleGridsTask task) {
    var tallest = task.testInput.length;
    for (final example in task.examples) {
      if (example.before.length > tallest) tallest = example.before.length;
      if (example.after.length > tallest) tallest = example.after.length;
    }
    return 54 / tallest;
  }

  Widget _examples(BuildContext context, RuleGridsTask task) {
    final l10n = AppLocalizations.of(context)!;
    final cell = _miniCell(task);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (var i = 0; i < task.examples.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                RuleGridsMiniGrid(
                  grid: task.examples[i].before,
                  cellSize: cell,
                  semanticsLabel: 'Example ${i + 1} before',
                ),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: onSurface.withValues(alpha: 0.55),
                ),
                RuleGridsMiniGrid(
                  grid: task.examples[i].after,
                  cellSize: cell,
                  semanticsLabel: 'Example ${i + 1} after',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        // Scales down rather than overflow when a wide test grid and
        // the two labels together outgrow a 320dp screen.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.ruleGridsYourTurn.toUpperCase(),
                style: TextStyle(
                  fontSize: DesignSystem.fontSizeXS,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: onSurface.withValues(alpha: 0.55),
                ),
              ),
              const SizedBox(width: 8),
              RuleGridsMiniGrid(
                grid: task.testInput,
                cellSize: cell,
                semanticsLabel: 'Test grid to transform',
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.arrow_forward_rounded,
                size: 16,
                color: onSurface.withValues(alpha: 0.55),
              ),
              const SizedBox(width: 8),
              Text(
                l10n.ruleGridsPaint.toUpperCase(),
                style: TextStyle(
                  fontSize: DesignSystem.fontSizeXS,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: onSurface.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _palette(RuleGridsState state, RuleGridsNotifier notifier) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final color in state.task.palette)
          Semantics(
            button: true,
            selected: state.selectedColor == color,
            label: 'Paint ${kRuleGridsColorNames[color]}',
            child: GestureDetector(
              onTap: () => notifier.selectColor(color),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: kRuleGridsColors[color],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: state.selectedColor == color
                        ? DesignSystem.primary
                        : Colors.transparent,
                    width: 3,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(ruleGridsProvider);
    final notifier = ref.read(ruleGridsProvider.notifier);
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return BoardGameScaffold(
      title: l10n.ruleGridsTitle,
      subtitle: l10n.ruleGridsSubtitle,
      actions: [
        BoardGameActions(
          onHint: notifier.hint,
          onReset: notifier.newGame,
          extra: [
            IconButton(
              icon: Icon(Icons.undo_rounded, color: onSurface),
              tooltip: l10n.undo,
              onPressed: state.history.isEmpty ? null : notifier.undo,
            ),
          ],
        ),
      ],
      toolbar: _examples(context, state.task),
      hud: [
        GameStat(
          label: l10n.ruleGridsTask.toUpperCase(),
          value: '${state.taskIndex + 1}/$kRuleGridsTaskCount',
          color: DesignSystem.primary,
        ),
        GameStat(
          label: l10n.ruleGridsWrong.toUpperCase(),
          value: state.checks == 0 ? '-' : '${state.wrongCells.length}',
          color: DesignSystem.primary,
        ),
      ],
      board: PuzzleBoardView<RuleGridsState>(
        board: RuleGridsBoard(state: state),
        onMove: (move) {
          notifier.paintCell(move.source.a * state.cols + move.source.b);
        },
        onSolved: () => _onSolved(context, ref, notifier),
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _palette(state, notifier),
          const SizedBox(height: 8),
          BoardGameChipRow(
            chips: [
              BoardGameChip(
                label: l10n.ruleGridsCheck,
                selected: false,
                onTap: notifier.check,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
