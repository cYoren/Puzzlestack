import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/deal_preferences.dart';
import '../../../providers/deal_preferences_provider.dart';
import '../../../utils/design_system.dart';
import '../../../widgets/deck.dart';
import '../../core/preview/game_preview.dart';

String puzzleTasteLabel(PuzzleTaste taste) {
  switch (taste) {
    case PuzzleTaste.logic:
      return 'Logic';
    case PuzzleTaste.word:
      return 'Words';
    case PuzzleTaste.spatial:
      return 'Spatial';
    case PuzzleTaste.math:
      return 'Numbers';
    case PuzzleTaste.quick:
      return 'Quick';
  }
}

String difficultyPreferenceLabel(DifficultyPreference pref) {
  switch (pref) {
    case DifficultyPreference.gentle:
      return 'Gentle';
    case DifficultyPreference.balanced:
      return 'Balanced';
    case DifficultyPreference.challenging:
      return 'Challenging';
  }
}

String dealPreferencesSummary(
  DealPreferences prefs, {
  required bool supportsWordCards,
}) {
  final List<PuzzleTaste> available = availablePuzzleTastes(
    supportsWordCards: supportsWordCards,
  );
  final List<PuzzleTaste> chosen = <PuzzleTaste>[
    for (final PuzzleTaste taste in available)
      if (prefs.preferredTastes.contains(taste)) taste,
  ];
  final String style = chosen.isEmpty || chosen.length == available.length
      ? 'All styles'
      : chosen.map(puzzleTasteLabel).join(', ');
  return '${difficultyPreferenceLabel(prefs.difficulty)} \u00b7 $style';
}

String _tasteHint(PuzzleTaste taste) {
  switch (taste) {
    case PuzzleTaste.logic:
      return 'Grids, deduction';
    case PuzzleTaste.word:
      return 'Letters, clues';
    case PuzzleTaste.spatial:
      return 'Mazes, shapes';
    case PuzzleTaste.math:
      return 'Sums, patterns';
    case PuzzleTaste.quick:
      return 'Speed, recall';
  }
}

Widget _tastePreview(PuzzleTaste taste, double size) {
  switch (taste) {
    case PuzzleTaste.logic:
      return GamePreview(id: 'sudoku', category: 'LOGIC', size: size);
    case PuzzleTaste.word:
      return GamePreview(
        id: 'find_word',
        category: 'WORD',
        letter: 'W',
        size: size,
      );
    case PuzzleTaste.spatial:
      return GamePreview(id: 'classic_maze', category: 'SPATIAL', size: size);
    case PuzzleTaste.math:
      return GamePreview(id: 'quick_math', category: 'MATH', size: size);
    case PuzzleTaste.quick:
      return GamePreview(id: 'color_match', category: 'ATTENTION', size: size);
  }
}

String _difficultyHelper(DifficultyPreference pref) {
  switch (pref) {
    case DifficultyPreference.gentle:
      return 'Starts easy and steps up slowly.';
    case DifficultyPreference.balanced:
      return 'Starts approachable and grows as you solve.';
    case DifficultyPreference.challenging:
      return 'Starts sharper and steps up fast.';
  }
}

Set<PuzzleTaste> _sanitizeTastes(
  Set<PuzzleTaste> tastes,
  bool supportsWordCards,
) {
  final Set<PuzzleTaste> available = availablePuzzleTastes(
    supportsWordCards: supportsWordCards,
  ).toSet();
  return <PuzzleTaste>{
    for (final PuzzleTaste taste in tastes)
      if (available.contains(taste)) taste,
  };
}

/// 90ms 0.97 press scale shared by the tuner controls, per DESIGN.md.
class _PressScale extends StatefulWidget {
  const _PressScale({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (widget.onTap == null) return;
    if (_pressed == pressed) return;
    setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: enabled ? (_) => _setPressed(true) : null,
      onTapUp: enabled ? (_) => _setPressed(false) : null,
      onTapCancel: enabled ? () => _setPressed(false) : null,
      child: AnimatedScale(
        scale: _pressed && enabled ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: Opacity(opacity: enabled ? 1.0 : 0.45, child: widget.child),
      ),
    );
  }
}

/// The shared taste and challenge picker used by first-run onboarding and the
/// Settings sheet.
class DealTunerControls extends StatelessWidget {
  const DealTunerControls({
    super.key,
    required this.supportsWordCards,
    required this.selectedTastes,
    required this.difficulty,
    required this.onToggleTaste,
    required this.onSelectDifficulty,
    this.compact = false,
  });

  final bool supportsWordCards;
  final Set<PuzzleTaste> selectedTastes;
  final DifficultyPreference difficulty;
  final ValueChanged<PuzzleTaste> onToggleTaste;
  final ValueChanged<DifficultyPreference> onSelectDifficulty;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color muted = DesignSystem.muted(context);
    final Color accent = DesignSystem.accent(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final List<PuzzleTaste> tastes = availablePuzzleTastes(
      supportsWordCards: supportsWordCards,
    );
    final bool wide = MediaQuery.sizeOf(context).width >= 360;
    final double previewSize = wide ? 36 : 30;
    final double tilePadH = wide ? 12 : 10;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final int columns = constraints.maxWidth < 440 ? 2 : 3;
            const double spacing = 8;
            final double itemWidth =
                (constraints.maxWidth - spacing * (columns - 1)) / columns;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final PuzzleTaste taste in tastes)
                  SizedBox(
                    width: itemWidth,
                    child: _TasteTile(
                      taste: taste,
                      selected: selectedTastes.contains(taste),
                      onTap: () => onToggleTaste(taste),
                      previewSize: previewSize,
                      horizontalPadding: tilePadH,
                      colors: colors,
                      muted: muted,
                      accent: accent,
                      isDark: isDark,
                    ),
                  ),
              ],
            );
          },
        ),
        SizedBox(height: compact ? 14 : 16),
        Text(
          'CHALLENGE',
          style: TextStyle(
            fontFamily: 'Bebas Neue',
            fontSize: DesignSystem.fontSizeMD,
            letterSpacing: 1.0,
            height: 1,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (int i = 0; i < DifficultyPreference.values.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _DifficultyButton(
                  difficulty: DifficultyPreference.values[i],
                  selected: difficulty == DifficultyPreference.values[i],
                  onTap: () =>
                      onSelectDifficulty(DifficultyPreference.values[i]),
                  colors: colors,
                  accent: accent,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _difficultyHelper(difficulty),
          style: TextStyle(
            fontSize: DesignSystem.fontSizeXS,
            height: 1.3,
            color: muted,
          ),
        ),
      ],
    );
  }
}

class _TasteTile extends StatelessWidget {
  const _TasteTile({
    required this.taste,
    required this.selected,
    required this.onTap,
    required this.previewSize,
    required this.horizontalPadding,
    required this.colors,
    required this.muted,
    required this.accent,
    required this.isDark,
  });

  final PuzzleTaste taste;
  final bool selected;
  final VoidCallback onTap;
  final double previewSize;
  final double horizontalPadding;
  final ColorScheme colors;
  final Color muted;
  final Color accent;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final String title = puzzleTasteLabel(taste);
    final String hint = _tasteHint(taste);
    return Semantics(
      key: ValueKey<String>('deal_taste_${taste.id}'),
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: onTap,
      label: '$title, $hint',
      child: _PressScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: 52),
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: isDark ? 0.18 : 0.08)
                : DesignSystem.cardOf(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? accent : DesignSystem.hairline(context),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Row(
                children: [
                  _tastePreview(taste, previewSize),
                  SizedBox(width: previewSize >= 36 ? 10 : 8),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: selected ? 8 : 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: DesignSystem.fontSizeSM,
                              fontWeight: FontWeight.w600,
                              height: 1.15,
                              color: selected ? accent : colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            hint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: DesignSystem.fontSize2XS,
                              height: 1.15,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (selected)
                Positioned(
                  top: -6,
                  right: -8,
                  child: Icon(Icons.check_rounded, size: 16, color: accent),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DifficultyButton extends StatelessWidget {
  const _DifficultyButton({
    required this.difficulty,
    required this.selected,
    required this.onTap,
    required this.colors,
    required this.accent,
  });

  final DifficultyPreference difficulty;
  final bool selected;
  final VoidCallback onTap;
  final ColorScheme colors;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final String label = difficultyPreferenceLabel(difficulty);
    final Color foreground = selected
        ? DesignSystem.onAccent(context)
        : colors.onSurface;
    return Semantics(
      key: ValueKey<String>('deal_difficulty_${difficulty.id}'),
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: onTap,
      label: label,
      child: _PressScale(
        onTap: onTap,
        child: SizedBox(
          height: 48,
          width: double.infinity,
          child: Center(
            child: SizedBox(
              width: double.infinity,
              height: 42,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 90),
                curve: Curves.easeOut,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: selected ? accent : DesignSystem.cardOf(context),
                  borderRadius: BorderRadius.circular(DesignSystem.radiusFull),
                  border: Border.all(
                    color: selected ? accent : DesignSystem.hairline(context),
                    width: 1,
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Bebas Neue',
                      fontSize: DesignSystem.fontSizeMD,
                      letterSpacing: 0.8,
                      height: 1,
                      color: foreground,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The first-run card that sits on top of the Deal stack.
class DealTunerCard extends StatefulWidget {
  const DealTunerCard({
    super.key,
    required this.supportsWordCards,
    required this.onConfirm,
    required this.onSkip,
    this.onSelectionChanged,
    this.onChromeDragUpdate,
    this.onChromeDragEnd,
    this.dragWash = 0,
  });

  final bool supportsWordCards;
  final void Function(Set<PuzzleTaste> tastes, DifficultyPreference difficulty)
  onConfirm;
  final VoidCallback onSkip;
  final void Function(Set<PuzzleTaste> tastes, DifficultyPreference difficulty)?
  onSelectionChanged;
  final GestureDragUpdateCallback? onChromeDragUpdate;
  final GestureDragEndCallback? onChromeDragEnd;
  final double dragWash;

  @override
  State<DealTunerCard> createState() => _DealTunerCardState();
}

class _DealTunerCardState extends State<DealTunerCard> {
  final Set<PuzzleTaste> _selectedTastes = <PuzzleTaste>{};
  DifficultyPreference _difficulty = DifficultyPreference.balanced;

  @override
  void didUpdateWidget(covariant DealTunerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.supportsWordCards != widget.supportsWordCards) {
      final Set<PuzzleTaste> sanitized = _sanitizeTastes(
        _selectedTastes,
        widget.supportsWordCards,
      );
      _selectedTastes
        ..clear()
        ..addAll(sanitized);
      _notifySelection();
    }
  }

  void _notifySelection() {
    widget.onSelectionChanged?.call(
      Set<PuzzleTaste>.unmodifiable(_selectedTastes),
      _difficulty,
    );
  }

  void _toggleTaste(PuzzleTaste taste) {
    setState(() {
      if (!_selectedTastes.remove(taste)) _selectedTastes.add(taste);
    });
    _notifySelection();
  }

  void _selectDifficulty(DifficultyPreference difficulty) {
    setState(() => _difficulty = difficulty);
    _notifySelection();
  }

  void _confirm() {
    final Set<PuzzleTaste> sanitized = _sanitizeTastes(
      _selectedTastes,
      widget.supportsWordCards,
    );
    widget.onConfirm(Set<PuzzleTaste>.unmodifiable(sanitized), _difficulty);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color muted = DesignSystem.muted(context);
    final Color accent = DesignSystem.accent(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool compact = MediaQuery.sizeOf(context).height < 700;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        DesignSystem.spaceMD,
        MediaQuery.paddingOf(context).top + kToolbarHeight,
        DesignSystem.spaceMD,
        22,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: DeckCard(
            clip: true,
            padding: EdgeInsets.zero,
            lift: isDark ? 0 : 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Column(
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: widget.onChromeDragUpdate,
                      onVerticalDragEnd: widget.onChromeDragEnd,
                      child: _buildHeader(context, muted, accent),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'What pulls you in?',
                              style: TextStyle(
                                fontFamily: 'Bebas Neue',
                                fontSize: compact
                                    ? DesignSystem.fontSize2XL
                                    : DesignSystem.fontSize3XL,
                                height: 0.98,
                                letterSpacing: 0.4,
                                color: colors.onSurface,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Pick a few styles to tune your deal, or swipe '
                              'up to jump straight in.',
                              style: TextStyle(
                                fontSize: DesignSystem.fontSizeXS,
                                height: 1.35,
                                color: muted,
                              ),
                            ),
                            const SizedBox(height: 12),
                            DealTunerControls(
                              supportsWordCards: widget.supportsWordCards,
                              selectedTastes: _selectedTastes,
                              difficulty: _difficulty,
                              onToggleTaste: _toggleTaste,
                              onSelectDifficulty: _selectDifficulty,
                              compact: compact,
                            ),
                          ],
                        ),
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: widget.onChromeDragUpdate,
                      onVerticalDragEnd: widget.onChromeDragEnd,
                      child: _buildFooter(context, muted, accent),
                    ),
                  ],
                ),
                if (widget.dragWash > 0)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ColoredBox(
                        color: DesignSystem.paperOf(
                          context,
                        ).withValues(alpha: widget.dragWash.clamp(0.0, 1.0)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Color muted, Color accent) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: DesignSystem.hairline(context), width: 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'YOUR DEAL',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Bebas Neue',
                fontSize: DesignSystem.fontSizeSM + 2,
                letterSpacing: 1.4,
                height: 1,
                color: muted,
              ),
            ),
          ),
          Semantics(
            key: const ValueKey<String>('deal_onboarding_skip'),
            button: true,
            excludeSemantics: true,
            onTap: widget.onSkip,
            label: 'Skip',
            child: _PressScale(
              onTap: widget.onSkip,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: SizedBox(
                  height: 48,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Center(
                      child: Text(
                        'Skip',
                        style: TextStyle(
                          fontSize: DesignSystem.fontSizeXS,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context, Color muted, Color accent) {
    final Color onAccent = DesignSystem.onAccent(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: DesignSystem.hairline(context), width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Stays on this device. Retune anytime in Settings.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: DesignSystem.fontSize2XS,
                height: 1.25,
                color: muted,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            key: const ValueKey<String>('deal_onboarding_start'),
            button: true,
            excludeSemantics: true,
            onTap: _confirm,
            label: 'Deal',
            child: _PressScale(
              onTap: _confirm,
              child: SizedBox(
                height: 48,
                child: Center(
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.only(left: 14, right: 8),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(
                        DesignSystem.radiusFull,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'DEAL',
                          style: TextStyle(
                            fontFamily: 'Bebas Neue',
                            fontSize: DesignSystem.fontSizeLG,
                            letterSpacing: 1.2,
                            height: 1,
                            color: onAccent,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: onAccent,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens the Settings sheet for tuning the Deal.
Future<void> showDealPreferencesSheet(
  BuildContext context, {
  required bool supportsWordCards,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) =>
        _DealPreferencesSheet(supportsWordCards: supportsWordCards),
  );
}

class _DealPreferencesSheet extends ConsumerStatefulWidget {
  const _DealPreferencesSheet({required this.supportsWordCards});

  final bool supportsWordCards;

  @override
  ConsumerState<_DealPreferencesSheet> createState() =>
      _DealPreferencesSheetState();
}

class _DealPreferencesSheetState extends ConsumerState<_DealPreferencesSheet> {
  late Set<PuzzleTaste> _selectedTastes;
  late DifficultyPreference _difficulty;
  bool _pendingResetLearned = false;

  @override
  void initState() {
    super.initState();
    final DealPreferences prefs = ref.read(dealPreferencesProvider);
    _selectedTastes = _sanitizeTastes(<PuzzleTaste>{
      ...prefs.preferredTastes,
    }, widget.supportsWordCards);
    _difficulty = prefs.difficulty;
  }

  @override
  void didUpdateWidget(covariant _DealPreferencesSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.supportsWordCards != widget.supportsWordCards) {
      _selectedTastes = _sanitizeTastes(
        _selectedTastes,
        widget.supportsWordCards,
      );
    }
  }

  void _toggleTaste(PuzzleTaste taste) {
    setState(() {
      if (!_selectedTastes.remove(taste)) _selectedTastes.add(taste);
    });
  }

  void _selectDifficulty(DifficultyPreference difficulty) {
    setState(() => _difficulty = difficulty);
  }

  void _toggleResetLearned() {
    setState(() => _pendingResetLearned = !_pendingResetLearned);
  }

  void _save() {
    final DealPreferencesNotifier notifier = ref.read(
      dealPreferencesProvider.notifier,
    );
    final bool reset = _pendingResetLearned;
    final Set<PuzzleTaste> tastes = _sanitizeTastes(
      _selectedTastes,
      widget.supportsWordCards,
    );
    final DifficultyPreference difficulty = _difficulty;
    unawaited(() async {
      if (reset) await notifier.resetLearnedSignals();
      await notifier.updatePreferences(
        preferredTastes: Set<PuzzleTaste>.unmodifiable(tastes),
        difficulty: difficulty,
      );
    }());
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color muted = DesignSystem.muted(context);
    final DealPreferences prefs = ref.watch(dealPreferencesProvider);
    final Color hair = DesignSystem.hairline(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          DesignSystem.spaceMD,
          0,
          DesignSystem.spaceMD,
          DesignSystem.spaceMD,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: DeckCard(
              padding: const EdgeInsets.fromLTRB(
                DesignSystem.spaceLG,
                DesignSystem.spaceSM,
                DesignSystem.spaceLG,
                DesignSystem.spaceSM,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const DeckMark(size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'DEAL PREFERENCES',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Bebas Neue',
                            fontSize: DesignSystem.fontSizeLG,
                            letterSpacing: 1.4,
                            height: 1,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        iconSize: 20,
                        color: muted,
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).closeButtonTooltip,
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: DesignSystem.spaceSM),
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tune what the Deal brings up and how fast '
                            'challenge climbs.',
                            style: TextStyle(
                              fontSize: DesignSystem.fontSizeXS,
                              height: 1.4,
                              color: muted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          DealTunerControls(
                            supportsWordCards: widget.supportsWordCards,
                            selectedTastes: _selectedTastes,
                            difficulty: _difficulty,
                            onToggleTaste: _toggleTaste,
                            onSelectDifficulty: _selectDifficulty,
                          ),
                          if (prefs.hasLearnedSignals) ...[
                            const SizedBox(height: 14),
                            _resetLearnedRow(context, hair, muted, colors),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: DesignSystem.spaceSM),
                  Divider(height: 1, thickness: 1, color: hair),
                  const SizedBox(height: DesignSystem.spaceSM),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Semantics(
                        key: const ValueKey<String>('deal_preferences_cancel'),
                        button: true,
                        excludeSemantics: true,
                        onTap: () => Navigator.of(context).pop(),
                        label: 'Cancel',
                        child: _PressScale(
                          onTap: () => Navigator.of(context).pop(),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Center(
                                child: Text(
                                  'Cancel',
                                  style: TextStyle(
                                    fontSize: DesignSystem.fontSizeXS,
                                    fontWeight: FontWeight.w600,
                                    color: muted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        key: const ValueKey<String>('deal_preferences_save'),
                        button: true,
                        excludeSemantics: true,
                        onTap: _save,
                        label: 'Save',
                        child: _PressScale(
                          onTap: _save,
                          child: SizedBox(
                            height: 48,
                            child: Center(
                              child: Container(
                                height: 40,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: DesignSystem.accent(context),
                                  borderRadius: BorderRadius.circular(
                                    DesignSystem.radiusFull,
                                  ),
                                ),
                                child: Text(
                                  'SAVE',
                                  style: TextStyle(
                                    fontFamily: 'Bebas Neue',
                                    fontSize: DesignSystem.fontSizeLG,
                                    letterSpacing: 1.2,
                                    height: 1,
                                    color: DesignSystem.onAccent(context),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _resetLearnedRow(
    BuildContext context,
    Color hair,
    Color muted,
    ColorScheme colors,
  ) {
    final bool staged = _pendingResetLearned;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = DesignSystem.accent(context);
    return Semantics(
      key: const ValueKey<String>('deal_reset_learned'),
      button: true,
      excludeSemantics: true,
      onTap: _toggleResetLearned,
      label: staged
          ? 'Reset learned tuning, staged. Tap again to keep.'
          : 'Reset learned tuning. Clears quick skips and less-like-this marks.',
      child: _PressScale(
        onTap: _toggleResetLearned,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: staged
                  ? accent.withValues(alpha: isDark ? 0.18 : 0.08)
                  : null,
              borderRadius: BorderRadius.circular(DesignSystem.radiusSM),
              border: Border.all(
                color: staged ? accent : hair,
                width: staged ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  staged ? Icons.undo_rounded : Icons.restart_alt_rounded,
                  size: 18,
                  color: staged ? accent : muted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        staged
                            ? 'Reset learned tuning (staged)'
                            : 'Reset learned tuning',
                        style: TextStyle(
                          fontSize: DesignSystem.fontSizeXS,
                          fontWeight: FontWeight.w600,
                          color: staged ? accent : colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        staged
                            ? 'Will clear quick skips and less-like-this '
                                  'marks on Save. Tap again to keep.'
                            : 'Clears quick skips and less-like-this marks. '
                                  'Keeps solves and favourites.',
                        style: TextStyle(
                          fontSize: DesignSystem.fontSize2XS,
                          height: 1.3,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
