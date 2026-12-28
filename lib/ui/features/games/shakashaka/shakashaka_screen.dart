import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/user_providers.dart';
import '../../../../utils/design_system.dart';
import '../../../../widgets/game_completion_dialog.dart';
import '../../../core/board/puzzle_board_view.dart';
import '../shared/board_game_scaffold.dart';
import 'shakashaka_board.dart';
import 'shakashaka_engine.dart';
import 'shakashaka_provider.dart';

class ShakashakaScreen extends ConsumerWidget {
  const ShakashakaScreen({super.key});

  Future<void> _onSolved(
    BuildContext context,
    WidgetRef ref,
    ShakashakaNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gameStreakProvider.notifier)
        .completeGame('shakashaka', xpAmount: 30);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GameCompletionDialog(
        title: l10n.shakashakaWinTitle,
        message: l10n.shakashakaWinMessage,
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
    final state = ref.watch(shakashakaProvider);
    final notifier = ref.read(shakashakaProvider.notifier);
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return BoardGameScaffold(
      title: l10n.shakashakaTitle,
      subtitle: l10n.shakashakaSubtitle,
      actions: [
        BoardGameActions(
          onHint: notifier.hint,
          onReset: notifier.newGame,
          extra: [
            IconButton(
              icon: Icon(Icons.undo_rounded, color: onSurface),
              tooltip: l10n.undo,
              onPressed: notifier.canUndo ? notifier.undo : null,
            ),
          ],
        ),
      ],
      toolbar: BoardGameChipRow(
        chips: [
          for (final size in ShakashakaSize.values)
            BoardGameChip(
              label: '${size.rows}x${size.cols}',
              selected: size == state.size,
              onTap: () => notifier.setSize(size),
            ),
        ],
      ),
      hud: [
        GameStat(
          label: l10n.shakashakaDecided.toUpperCase(),
          value: '${state.decided}/${state.puzzle.whiteCount}',
          color: DesignSystem.primary,
        ),
      ],
      board: PuzzleBoardView<ShakashakaState>(
        board: ShakashakaBoard(state: state),
        onMove: (move) {
          notifier.tap(move.source.a * state.cols + move.source.b);
        },
        onSolved: () => _onSolved(context, ref, notifier),
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CornerPicker(
            selectedMark: state.selectedMark,
            enabled: !state.isSolved && state.selectedCell != null,
            onPick: notifier.setSelectedMark,
          ),
          const SizedBox(height: DesignSystem.spaceSM),
          BoardGameChipRow(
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
        ],
      ),
    );
  }
}

/// The corner picker: five large targets under the board, empty plus the
/// four triangle corners, each drawn as the mark it writes.
///
/// This is the primary input, built for speed. Tapping a quadrant inside
/// a board cell would be about 32dp at 5x5 and under the tap floor at
/// Library sizes, and cycling five states per cell is too slow on a
/// board that is mostly triangles. Here a cell tap selects, one picker
/// tap writes the corner, and the picker never moves, so the hand learns
/// it. Tapping the value the selected cell already holds clears it.
class _CornerPicker extends StatelessWidget {
  const _CornerPicker({
    required this.selectedMark,
    required this.enabled,
    required this.onPick,
  });

  final int? selectedMark;
  final bool enabled;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final value in kShakashakaValues)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: _PickerButton(
              value: value,
              selected: selectedMark == value,
              enabled: enabled,
              onTap: () => onPick(value),
            ),
          ),
      ],
    );
  }
}

class _PickerButton extends StatelessWidget {
  const _PickerButton({
    required this.value,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final int value;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = value == kShakashakaEmpty
        ? 'Empty cell'
        : 'Place ${shakashakaMarkName(value)}';
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      hint: selected
          ? 'tap to clear the selected cell'
          : 'tap to write this into the selected cell',
      onTap: enabled ? onTap : null,
      // The InkWell below would add its own tap node; excluding it keeps
      // one semantics action, so a screen reader tap cannot fire twice
      // and toggle the mark straight back off.
      child: ExcludeSemantics(
        child: Material(
          color: selected ? DesignSystem.primary : scheme.surface,
          borderRadius: BorderRadius.circular(DesignSystem.radiusSM),
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(DesignSystem.radiusSM),
            child: Container(
              // 56dp: five buttons plus gaps fit a 320dp card, and every
              // corner is a full-size target, not a cell quadrant.
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(DesignSystem.radiusSM),
                border: Border.all(
                  color: selected ? DesignSystem.primary : scheme.outline,
                  width: selected ? 2 : 1,
                ),
              ),
              child: CustomPaint(
                painter: _PickerMarkPainter(
                  value: value,
                  ink: selected ? Colors.white : scheme.onSurface,
                  emptyDot: selected
                      ? Colors.white
                      : scheme.onSurface.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws one picker mark: a dotted empty square, or the black half cell
/// for the corner the button writes.
class _PickerMarkPainter extends CustomPainter {
  const _PickerMarkPainter({
    required this.value,
    required this.ink,
    required this.emptyDot,
  });

  final int value;
  final Color ink;
  final Color emptyDot;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      size.width * 0.22,
      size.height * 0.22,
      size.width * 0.56,
      size.height * 0.56,
    );
    if (value == kShakashakaEmpty) {
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = ink.withValues(alpha: 0.6),
      );
      canvas.drawCircle(rect.center, 3, Paint()..color = emptyDot);
      return;
    }
    canvas.drawRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = ink.withValues(alpha: 0.35),
    );
    final corners = [
      rect.topLeft,
      rect.topRight,
      rect.bottomRight,
      rect.bottomLeft,
    ];
    final black = value - kShakashakaTopLeft;
    final points = [
      for (var i = 0; i < 4; i++)
        if (i != (black + 2) % 4) corners[i],
    ];
    final path = Path()
      ..moveTo(points[0].dx, points[0].dy)
      ..lineTo(points[1].dx, points[1].dy)
      ..lineTo(points[2].dx, points[2].dy)
      ..close();
    canvas.drawPath(path, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_PickerMarkPainter oldDelegate) =>
      value != oldDelegate.value ||
      ink != oldDelegate.ink ||
      emptyDot != oldDelegate.emptyDot;
}
