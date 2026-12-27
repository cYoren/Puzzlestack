import 'package:flutter/material.dart';
import 'package:puzzle/data/game_guides.dart';
import 'package:puzzle/utils/design_system.dart';
import 'package:puzzle/utils/pointer_platform.dart';
import 'package:puzzle/widgets/deck.dart';
import 'package:puzzle/widgets/visual_guide_diagram.dart';

class GameGuideScreen extends StatelessWidget {
  final String gameId;

  /// Retained for source compatibility with existing call sites. The guide
  /// uses the single signal colour from `DESIGN.md` instead.
  final Color gameColor;

  /// Show a single PLAY button once the rules have been read. Used when the
  /// guide is thrown up in front of a game the player has never opened.
  final bool withPlayButton;

  const GameGuideScreen({
    super.key,
    required this.gameId,
    required this.gameColor,
    this.withPlayButton = false,
  });

  @override
  Widget build(BuildContext context) {
    final GameGuide? guide = gameGuides[gameId];
    // The guides are written for touch; on a desktop they say click and drag.
    String say(String text) => pointerText(context, text);

    if (guide == null) {
      return Scaffold(
        backgroundColor: DesignSystem.paperOf(context),
        appBar: AppBar(title: const Text('Guide')),
        body: Center(
          child: Text(
            'Guide not found.',
            style: TextStyle(color: DesignSystem.muted(context)),
          ),
        ),
      );
    }

    final bool visual = isVisualGuideGame(gameId, guide.category);
    final List<String> controls = <String>[
      usesPointer(context)
          ? guide.desktopControls ?? say(guide.controls)
          : guide.controls,
    ];

    return Scaffold(
      backgroundColor: DesignSystem.paperOf(context),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              children: [
                AppBar(
                  title: Text('${guide.title} Guide'),
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (visual) ...[
                          SizedBox(
                            width: double.infinity,
                            child: VisualGuideDiagram(
                              gameId: gameId,
                              category: guide.category,
                            ),
                          ),
                          const SizedBox(height: DesignSystem.spaceLG),
                        ],
                        _buildHeader(context, guide),
                        const SizedBox(height: DesignSystem.spaceLG),
                        _buildSection(
                          context,
                          title: 'Objective',
                          child: _buildBodyText(context, say(guide.objective)),
                        ),
                        const SizedBox(height: DesignSystem.spaceMD),
                        _buildSection(
                          context,
                          title: 'Controls',
                          child: _buildBulletList(context, controls),
                        ),
                        const SizedBox(height: DesignSystem.spaceMD),
                        _buildSection(
                          context,
                          title: 'How to play',
                          child: _buildNumberedList(
                            context,
                            guide.walkthrough.map(say).toList(),
                          ),
                        ),
                        const SizedBox(height: DesignSystem.spaceMD),
                        _buildSection(
                          context,
                          title: 'Tips',
                          child: _buildBulletList(
                            context,
                            guide.strategies.map(say).toList(),
                          ),
                        ),
                        if (withPlayButton) ...[
                          const SizedBox(height: DesignSystem.spaceLG),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              style: FilledButton.styleFrom(
                                backgroundColor: DesignSystem.accent(context),
                                foregroundColor: DesignSystem.onAccent(context),
                                minimumSize: const Size.fromHeight(52),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                textStyle: const TextStyle(
                                  fontFamily: 'Geist',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              child: const Text('Play'),
                            ),
                          ),
                        ],
                      ],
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

  Widget _buildHeader(BuildContext context, GameGuide guide) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DeckChip(label: _categoryLabel(guide.category), dense: true),
        const SizedBox(height: DesignSystem.spaceSM),
        Text(guide.title, style: theme.textTheme.headlineLarge),
      ],
    );
  }

  String _categoryLabel(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed
        .split(' ')
        .map((String word) {
          if (word.isEmpty) return word;
          if (word.toUpperCase() == word) {
            return word[0] + word.substring(1).toLowerCase();
          }
          return word;
        })
        .join(' ');
  }

  Widget _buildSection(
    BuildContext context, {
    required String title,
    required Widget child,
  }) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: DesignSystem.spaceSM),
          child: Text(title, style: theme.textTheme.headlineSmall),
        ),
        SizedBox(
          width: double.infinity,
          child: DeckCard(
            padding: const EdgeInsets.all(DesignSystem.spaceMD),
            child: child,
          ),
        ),
      ],
    );
  }

  Widget _buildBodyText(BuildContext context, String text) {
    final ThemeData theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurface,
        height: 1.5,
      ),
    );
  }

  Widget _buildBulletList(BuildContext context, List<String> items) {
    final ThemeData theme = Theme.of(context);
    final Color muted = DesignSystem.muted(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < items.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i == items.length - 1 ? 0 : DesignSystem.spaceSM,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 7, right: 10),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: muted,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    items[i],
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildNumberedList(BuildContext context, List<String> items) {
    final ThemeData theme = Theme.of(context);
    final Color muted = DesignSystem.muted(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < items.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i == items.length - 1 ? 0 : DesignSystem.spaceSM,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: DeckNumber('${i + 1}', size: 17, color: muted),
                  ),
                ),
                Expanded(
                  child: Text(
                    items[i],
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
