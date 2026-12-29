import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/l10n_game_helpers.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/daily/daily_five.dart';
import '../data/game_metadata.dart';
import '../data/game_registry.dart';
import '../data/game_tiers.dart';
import '../data/picks/pick_ledger.dart';
import '../data/purchase/plus_controller.dart';
import '../core/posthog.dart';
import '../providers/daily_five_providers.dart';
import '../providers/game_tier_provider.dart';
import '../providers/pick_providers.dart';
import '../providers/plus_providers.dart';
import '../ui/features/feed/feed_session.dart';
import '../ui/features/plus/plus_sheet.dart';
import '../utils/design_system.dart';
import '../utils/game_clock.dart';
import '../providers/game_stats_provider.dart';
import '../utils/haptic_feedback.dart';
import '../utils/navigation_utils.dart';
import '../utils/solved_share.dart';
import '../providers/game_providers.dart';
import '../providers/game_session_provider.dart';
import '../providers/user_providers.dart';
import 'deck.dart';
import 'tangible.dart';

class GameCompletionDialog extends ConsumerStatefulWidget {
  final VoidCallback onHome;
  final VoidCallback onPlayAgain;
  final String title;
  final String message;
  final bool isVictory;

  const GameCompletionDialog({
    super.key,
    required this.onHome,
    required this.onPlayAgain,
    this.title = '',
    required this.message,
    this.isVictory = true,
  });

  @override
  ConsumerState<GameCompletionDialog> createState() =>
      _GameCompletionDialogState();
}

class _GameCompletionDialogState extends ConsumerState<GameCompletionDialog> {
  bool _askImpressionCaptured = false;
  bool _secondLookDecided = false;
  bool _secondLookVisible = false;
  bool _secondLookSuppressedPride = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.isVictory) {
        HapticFeedbackUtil.victory();
        FeedSession.current?.onSolved?.call(null);
      } else {
        HapticFeedbackUtil.vibrate();
      }
    });
  }

  String _feedResultLine() {
    if (!widget.isVictory) {
      return widget.title.isNotEmpty ? widget.title.toUpperCase() : 'TRY AGAIN';
    }
    final String? gameId = GameClock.lastGameId;
    if (gameId != null) {
      final stat = ref.read(gameStatsProvider)[gameId];
      if (stat != null && stat.times.isNotEmpty) {
        final int latestMs = stat.times.last;
        final bool isBest = stat.bestMs != null && latestMs <= stat.bestMs!;
        final String formatted = formatDailyDuration(latestMs);
        return isBest ? '$formatted \u00b7 BEST' : formatted;
      }
      final Duration? live = GameClock.completedElapsed(gameId);
      if (live != null && live.inMilliseconds > 0) {
        return formatDailyDuration(live.inMilliseconds);
      }
    }
    return widget.title.isNotEmpty
        ? widget.title.toUpperCase()
        : (widget.isVictory ? 'SOLVED' : 'DONE');
  }

  /// A real pride moment worth one quiet Plus line: the third or later solve
  /// today, a hard-tier win outside the feed, a streak extended, or today's
  /// Daily Five finished. Every condition is data the app already holds.
  bool _hasPrideSignal({
    required int solvesToday,
    required StreakHit? streakHit,
    required DailyFiveSummaryState dailyFive,
  }) {
    if (solvesToday >= 3) return true;
    final String? gameId = GameClock.lastGameId;
    if (gameId == null) return false;
    if (FeedSession.current == null) {
      final GameLadder? ladder = gameLadders[gameId];
      if (ladder != null &&
          ladder.tiers.isNotEmpty &&
          ladder.tiers.last.id == 'hard' &&
          ref.read(gameTierStoreProvider).startFor(gameId) == 'hard') {
        return true;
      }
    }
    if (streakHit != null &&
        streakHit.extended &&
        streakHit.gameId == gameId &&
        streakHit.dayKey == pickDayKey(DateTime.now())) {
      return true;
    }
    if (FeedSession.current?.fixedFeedSize == true &&
        dailyFive.today.isComplete &&
        dailyFive.streak >= 1) {
      return true;
    }
    return false;
  }

  Widget _plusAskLine(BuildContext context, String text, {Key? key}) {
    return TextButton(
      key: key,
      onPressed: () {
        HapticFeedbackUtil.selectionClick();
        showPlusSheet(
          context,
          reason: PlusReason.pride,
          onBeforePlayFive: () {
            Navigator.of(context, rootNavigator: true).maybePop();
          },
        );
      },
      style: TextButton.styleFrom(
        foregroundColor: DesignSystem.muted(context),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        minimumSize: const Size(0, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(
          fontFamily: 'Geist',
          fontSize: DesignSystem.fontSizeXS,
          fontWeight: FontWeight.w500,
        ),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  /// The feed's win state: one compact result bar along the bottom edge so the
  /// solved board remains visible above it (`docs/FEED.md` `card-result`).
  Widget _feedSheet(
    BuildContext context,
    AppLocalizations l10n,
    FeedSession feed,
    String? askLine, {
    required bool showSecondLook,
  }) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color accent = DesignSystem.accent(context);
    final Color muted = DesignSystem.muted(context);

    void deal() {
      Navigator.of(context, rootNavigator: true).maybePop();
      feed.next();
    }

    void replay() {
      if (!feed.fixedFeedSize) {
        feed.onReplay?.call();
      }
      widget.onPlayAgain();
    }

    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            DesignSystem.spaceMD,
            0,
            DesignSystem.spaceMD,
            DesignSystem.spaceMD,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: DeckCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints limits) {
                        final Widget resultLine = Row(
                          children: [
                            Icon(
                              widget.isVictory
                                  ? Icons.check_rounded
                                  : Icons.remove_rounded,
                              size: 18,
                              color: widget.isVictory
                                  ? (Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? DesignSystem.solvedDark
                                        : DesignSystem.solved)
                                  : muted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _feedResultLine(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Bebas Neue',
                                  fontSize: DesignSystem.fontSizeXL,
                                  letterSpacing: 1.0,
                                  height: 1,
                                  color: colors.onSurface,
                                ),
                              ),
                            ),
                          ],
                        );
                        final Widget shareAction = widget.isVictory
                            ? Builder(
                                builder: (BuildContext buttonContext) =>
                                    _roundAction(
                                      context,
                                      key: const ValueKey<String>('feed_share'),
                                      icon: Icons.ios_share_rounded,
                                      tooltip: l10n.shareSolved,
                                      onTap: () => _shareSolved(
                                        buttonContext,
                                        placement: 'feed_completion',
                                      ),
                                    ),
                              )
                            : const SizedBox.shrink();
                        final Widget refreshAction = _roundAction(
                          context,
                          icon: Icons.refresh_rounded,
                          tooltip: l10n.playAgain,
                          onTap: replay,
                        );
                        final Widget nextButton = Semantics(
                          button: true,
                          label: l10n.nextPuzzle,
                          child: GestureDetector(
                            onTap: deal,
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(
                                  DesignSystem.radiusFull,
                                ),
                              ),
                              child: Center(
                                widthFactor: 1,
                                heightFactor: 1,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        l10n.nextPuzzle.toUpperCase(),
                                        style: TextStyle(
                                          fontFamily: 'Bebas Neue',
                                          fontSize: DesignSystem.fontSizeMD,
                                          letterSpacing: 1.1,
                                          height: 1,
                                          color: DesignSystem.onAccent(context),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.arrow_downward_rounded,
                                        size: 16,
                                        color: DesignSystem.onAccent(context),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );

                        if (limits.maxWidth < 400) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: resultLine),
                                  if (widget.isVictory) ...[
                                    shareAction,
                                    const SizedBox(width: 4),
                                  ],
                                  refreshAction,
                                ],
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                width: double.infinity,
                                child: nextButton,
                              ),
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: resultLine),
                            const SizedBox(width: 4),
                            if (widget.isVictory) ...[
                              shareAction,
                              const SizedBox(width: 4),
                            ],
                            refreshAction,
                            const SizedBox(width: 4),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 220),
                              child: nextButton,
                            ),
                          ],
                        );
                      },
                    ),
                    if (showSecondLook) _secondLookInline(context, l10n),
                    if (askLine != null)
                      _plusAskLine(
                        context,
                        askLine,
                        key: const ValueKey<String>('feed_plus_ask'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _secondLookInline(BuildContext context, AppLocalizations l10n) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color accent = DesignSystem.accent(context);
    final Color muted = DesignSystem.muted(context);
    final plus = ref.watch(plusProvider);
    final String? notice = plusNoticeText(
      plus.saved ? plus.notice : PlusNotice.notSaved,
      l10n,
    );
    final String? price = plus.price;

    return Container(
      key: const ValueKey<String>('feed_second_look'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: DesignSystem.hairline(context))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.plusSecondLookHeadline,
                      style: TextStyle(
                        fontFamily: 'Bebas Neue',
                        fontSize: DesignSystem.fontSizeLG,
                        letterSpacing: 0.6,
                        height: 1.1,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.plusSecondLookBody,
                      key: const ValueKey<String>('plus_second_look_body'),
                      style: TextStyle(
                        fontSize: DesignSystem.fontSizeXS,
                        height: 1.35,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey<String>('feed_second_look_dismiss'),
                tooltip: l10n.plusSecondLookDismiss,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                padding: EdgeInsets.zero,
                icon: Icon(Icons.close_rounded, size: 18, color: muted),
                onPressed: () {
                  HapticFeedbackUtil.selectionClick();
                  setState(() => _secondLookVisible = false);
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (!plus.ownsPlus)
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      price ?? l10n.plusPriceAtCheckout,
                      style: TextStyle(
                        fontFamily: 'Bebas Neue',
                        fontSize: DesignSystem.fontSizeXL,
                        letterSpacing: 0.6,
                        height: 1,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: TangibleContainer(
                    key: const ValueKey<String>('feed_second_look_buy'),
                    color: accent,
                    shadowColor: DesignSystem.primaryShadow,
                    onTap: plus.busy
                        ? null
                        : () async {
                            HapticFeedbackUtil.mediumImpact();
                            await ref.read(plusProvider.notifier).buy();
                          },
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Center(
                      child: plus.busy
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: DesignSystem.onAccent(context),
                              ),
                            )
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                l10n.plusGetPlus.toUpperCase(),
                                style: TextStyle(
                                  fontFamily: 'Bebas Neue',
                                  fontSize: DesignSystem.fontSizeMD,
                                  letterSpacing: 1.1,
                                  height: 1,
                                  color: DesignSystem.onAccent(context),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const ValueKey<String>('feed_second_look_restore'),
              onPressed: plus.busy
                  ? null
                  : () async {
                      HapticFeedbackUtil.selectionClick();
                      await ref.read(plusProvider.notifier).restore();
                    },
              style: TextButton.styleFrom(
                foregroundColor: muted,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontFamily: 'Geist',
                  fontSize: DesignSystem.fontSizeXS,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text(l10n.plusRestore),
            ),
          ),
          if (notice != null) ...[
            const SizedBox(height: 4),
            Text(
              notice,
              style: TextStyle(
                fontSize: DesignSystem.fontSize2XS,
                height: 1.3,
                color: colors.onSurface,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _roundAction(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Key? key,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        key: key,
        onTap: onTap,
        radius: 24,
        child: SizedBox(
          width: 44,
          height: 44,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: DesignSystem.hairline(context)),
            ),
            child: Icon(icon, size: 20, color: DesignSystem.muted(context)),
          ),
        ),
      ),
    );
  }

  /// The solve duration a share should state, read from the same record the
  /// result line shows. Null only when no timed solve was recorded.
  Duration? _solvedDuration() {
    final String? gameId = GameClock.lastGameId;
    if (gameId == null) return null;
    final stat = ref.read(gameStatsProvider)[gameId];
    if (stat != null && stat.times.isNotEmpty) {
      return Duration(milliseconds: stat.times.last);
    }
    final Duration? live = GameClock.completedElapsed(gameId);
    if (live != null && live.inMilliseconds > 0) return live;
    return null;
  }

  String _localizedDuration(AppLocalizations l10n, Duration duration) {
    final int totalSeconds = duration.inSeconds < 1 ? 1 : duration.inSeconds;
    if (totalSeconds < 60) {
      return l10n.shareSolvedDurationSeconds(totalSeconds);
    }
    return l10n.shareSolvedDurationMinutes(
      totalSeconds ~/ 60,
      totalSeconds % 60,
    );
  }

  String _solvedShareText(AppLocalizations l10n) {
    final Duration? duration = _solvedDuration();
    final String body = duration == null
        ? l10n.shareSolvedNoTime
        : l10n.shareSolvedMessage(_localizedDuration(l10n, duration));
    return '$body\n${solvedShareLink(gameId: GameClock.lastGameId)}';
  }

  Rect? _shareOrigin(BuildContext context) {
    final RenderObject? object = context.findRenderObject();
    if (object is RenderBox && object.hasSize) {
      return object.localToGlobal(Offset.zero) & object.size;
    }
    return null;
  }

  Future<void> _shareSolved(
    BuildContext buttonContext, {
    required String placement,
  }) async {
    final AppLocalizations? l10n = AppLocalizations.of(buttonContext);
    if (l10n == null) return;
    HapticFeedbackUtil.selectionClick();
    final String text = _solvedShareText(l10n);
    try {
      final ShareResult result = await SharePlus.instance.share(
        ShareParams(
          text: text,
          sharePositionOrigin: _shareOrigin(buttonContext),
          mailToFallbackEnabled: false,
        ),
      );
      postHog.capture('solved_shared', <String, Object?>{
        'placement': placement,
        'status': result.status.name,
      });
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      postHog.capture('solved_shared', <String, Object?>{
        'placement': placement,
        'status': 'clipboard',
      });
      if (!buttonContext.mounted) return;
      ScaffoldMessenger.of(buttonContext)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(l10n.shareSolvedCopied),
            duration: const Duration(seconds: 3),
          ),
        );
    }
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw Exception('Could not launch $url');
    }
  }

  /// "Faster than 62% of your solves", when there is enough history to say it.
  ///
  /// It is deliberately this player's own record. A percentile invented from a
  /// population we cannot see would be a nice number and a lie.
  String? _paceLine() {
    final gameId = GameClock.lastGameId;
    if (gameId == null) return null;
    final stat = ref.read(gameStatsProvider)[gameId];
    if (stat == null) return null;
    final percentile = stat.fasterThan;
    if (percentile == null) return null;
    return 'FASTER THAN $percentile% OF YOUR SOLVES (${stat.solves} TIMED)';
  }

  @override
  Widget build(BuildContext context) {
    if (!mounted) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return const SizedBox.shrink();

    final plus = ref.watch(plusProvider);
    final int solvesToday = ref.watch(dailySolveProvider);
    final StreakHit? streakHit = ref.watch(lastStreakHitProvider);
    final PendingCompletion? pendingCompletion = ref.watch(
      completionPendingProvider,
    );
    final bool completionPending =
        pendingCompletion != null &&
        pendingCompletion.gameId == GameClock.lastGameId;
    final DailyFiveSummaryState dailyFive = ref.watch(dailyFiveProvider);
    final SecondLookState secondLook = ref.watch(secondLookProvider);
    final String? price = plus.price;

    // Inside the feed the puzzle is a card, not a page: solving it should deal
    // the next card, not offer a tour of the app.
    final FeedSession? feed = FeedSession.current;
    final String todayKey = pickDayKey(ref.read(secondLookClockProvider)());
    final bool canSecondLook =
        widget.isVictory &&
        feed != null &&
        !feed.fixedFeedSize &&
        !plus.ownsPlus &&
        secondLook.availableOn(todayKey);
    if (canSecondLook && !_secondLookDecided) {
      _secondLookDecided = true;
      _secondLookVisible = true;
      _secondLookSuppressedPride = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final bool consumed = ref.read(secondLookProvider.notifier).consume();
        if (!consumed) {
          if (mounted) setState(() => _secondLookVisible = false);
          return;
        }
        postHog.capture('paywall_viewed', <String, Object?>{
          'reason': PlusReason.secondLook.name,
        });
        unawaited(ref.read(plusProvider.notifier).ensurePrice());
      });
    }
    // A purchase the device could not save keeps this open, with its Restore.
    final bool showSecondLook =
        _secondLookVisible && (!plus.ownsPlus || !plus.saved);

    final String? askLine =
        widget.isVictory &&
            !plus.ownsPlus &&
            price != null &&
            !_secondLookSuppressedPride &&
            _hasPrideSignal(
              solvesToday: solvesToday,
              streakHit: streakHit,
              dailyFive: dailyFive,
            )
        ? l10n.plusAskPride(price)
        : null;
    if (askLine != null && !_askImpressionCaptured) {
      _askImpressionCaptured = true;
      postHog.capture('plus_ask_viewed', {'placement': 'completion'});
    }

    if (feed != null) {
      return _feedSheet(
        context,
        l10n,
        feed,
        askLine,
        showSecondLook: showSecondLook,
      );
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final session = ref.read(gameSessionProvider);
    final localizedTitles = {
      for (final game in allGamesMetadata)
        game.id: L10nGameHelpers.getGameTitle(context, game.id),
    };
    final gameList = ref.read(
      filteredGamesProvider(
        searchQuery: session.searchQuery,
        selectedCategory: session.selectedCategory,
        localizedTitles: localizedTitles,
      ),
    );
    final streaks = ref.read(gameStreakProvider);

    GameMetadata? nextGame;
    bool isSameGame = true;

    if (gameList.isNotEmpty) {
      final currentIndex = session.lastGameId != null
          ? gameList.indexWhere((g) => g.id == session.lastGameId)
          : -1;

      // 1. Search forward from currentIndex + 1 for an unsolved game (not solved today)
      int searchStart = currentIndex != -1
          ? (currentIndex + 1) % gameList.length
          : 0;
      for (int i = 0; i < gameList.length; i++) {
        final idx = (searchStart + i) % gameList.length;
        if (idx == currentIndex) continue;
        final candidate = gameList[idx];
        final isSolvedToday = streaks[candidate.id]?.solvedToday ?? false;
        if (!isSolvedToday) {
          nextGame = candidate;
          break;
        }
      }

      // 2. If all games are solved today, simply pick the next game in order
      if (nextGame == null) {
        if (currentIndex != -1) {
          final nextIndex = (currentIndex + 1) % gameList.length;
          nextGame = gameList[nextIndex];
        } else {
          nextGame = gameList.first;
        }
      }

      isSameGame = nextGame.id == session.lastGameId;
    }

    final next = nextGame;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: DesignSystem.spaceLG,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: TangibleContainer(
          radius: DesignSystem.radiusLG,
          padding: const EdgeInsets.all(DesignSystem.spaceLG),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => _launchUrl(
                        'https://play.google.com/store/apps/details?id=com.medhub.puzzlestack',
                      ),
                      borderRadius: BorderRadius.circular(
                        DesignSystem.radiusXS,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: DesignSystem.accentAmber,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              l10n.leaveReview.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.6,
                                ),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 12,
                      color: colorScheme.outline.withValues(alpha: 0.5),
                    ),
                    InkWell(
                      onTap: () => _launchUrl(
                        'https://github.com/cYoren/Puzzlestack/issues',
                      ),
                      borderRadius: BorderRadius.circular(
                        DesignSystem.radiusXS,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.bug_report_rounded,
                              size: 14,
                              color: DesignSystem.error,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              l10n.reportError.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.6,
                                ),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.isVictory) ...[
                      Container(
                        width: 1,
                        height: 12,
                        color: colorScheme.outline.withValues(alpha: 0.5),
                      ),
                      Builder(
                        builder: (BuildContext shareContext) => InkWell(
                          key: const ValueKey<String>('completion_share'),
                          onTap: () => _shareSolved(
                            shareContext,
                            placement: 'completion',
                          ),
                          borderRadius: BorderRadius.circular(
                            DesignSystem.radiusXS,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.ios_share_rounded,
                                  size: 14,
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  l10n.shareSolved.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: colorScheme.onSurface.withValues(
                                      alpha: 0.6,
                                    ),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: DesignSystem.spaceMD),
              Text(
                widget.title.toUpperCase(),
                textAlign: TextAlign.center,
                style: theme.textTheme.displaySmall?.copyWith(
                  fontSize: 32,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: DesignSystem.spaceSM),
              Text(
                widget.message.toUpperCase(),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              if (completionPending) ...[
                const SizedBox(height: DesignSystem.spaceSM),
                Container(
                  key: const ValueKey<String>('completion_pending_banner'),
                  padding: const EdgeInsets.all(DesignSystem.spaceSM),
                  decoration: BoxDecoration(
                    color: colorScheme.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(DesignSystem.radiusSM),
                    border: Border.all(color: colorScheme.error),
                  ),
                  child: Column(
                    children: [
                      Text(
                        l10n.dailyFiveSaveFailed,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colorScheme.error,
                          fontSize: DesignSystem.fontSizeXS,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextButton(
                        key: const ValueKey<String>('completion_retry_save'),
                        onPressed: () {
                          ref
                              .read(gameStreakProvider.notifier)
                              .retryPendingCompletion();
                        },
                        child: Text(l10n.errorTryAgain),
                      ),
                    ],
                  ),
                ),
              ],
              if (_paceLine() case final pace?) ...[
                const SizedBox(height: DesignSystem.spaceSM),
                Text(
                  pace,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: DesignSystem.accent(context),
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
              if (askLine != null) ...[
                const SizedBox(height: DesignSystem.spaceSM),
                _plusAskLine(context, askLine),
              ],
              const SizedBox(height: DesignSystem.spaceLG),
              if (next != null && !isSameGame)
                Row(
                  children: [
                    Expanded(
                      flex: 1,
                      child: TangibleButton(
                        onTap: widget.onPlayAgain,
                        color: colorScheme.surface,
                        padding: const EdgeInsets.all(11),
                        child: Icon(
                          Icons.refresh_rounded,
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                          size: 22,
                        ),
                      ),
                    ),
                    const SizedBox(width: DesignSystem.spaceSM),
                    Expanded(
                      flex: 3,
                      child: TangibleButton(
                        onTap: () {
                          ref
                              .read(gameSessionProvider.notifier)
                              .setSession(
                                gameId: next.id,
                                category: session.selectedCategory,
                                query: session.searchQuery,
                              );
                          final nav = Navigator.of(context);
                          nav.pop();
                          nav.pushReplacement(
                            CustomPageRoute(page: next.builder(nav.context)),
                          );
                        },
                        color: DesignSystem.accent(context),
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 16,
                        ),
                        child: Center(
                          child: Text(
                            l10n.playNext.toUpperCase(),
                            style: TextStyle(
                              fontFamily: 'Geist',
                              color: DesignSystem.onAccent(context),
                              fontWeight: FontWeight.w700,
                              fontSize: DesignSystem.fontSizeMD,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              else
                TangibleButton(
                  onTap: widget.onPlayAgain,
                  color: DesignSystem.accent(context),
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 16,
                  ),
                  child: Center(
                    child: Text(
                      l10n.playAgain.toUpperCase(),
                      style: TextStyle(
                        fontFamily: 'Geist',
                        color: DesignSystem.onAccent(context),
                        fontWeight: FontWeight.w700,
                        fontSize: DesignSystem.fontSizeMD,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: DesignSystem.spaceMD),
              Row(
                children: [
                  Expanded(
                    child: TangibleButton(
                      onTap: widget.onHome,
                      color: colorScheme.surface,
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 12,
                      ),
                      child: Center(
                        child: Text(
                          l10n.home.toUpperCase(),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.onSurface.withValues(alpha: 0.6),
                            fontWeight: FontWeight.w700,
                            fontSize: DesignSystem.fontSizeSM,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: DesignSystem.spaceSM),
                  Expanded(
                    child: TangibleButton(
                      onTap: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.push(
                          PageRouteBuilder(
                            opaque: false,
                            barrierColor: Colors.black.withValues(alpha: 0.05),
                            transitionDuration: const Duration(
                              milliseconds: 200,
                            ),
                            pageBuilder: (reviewCtx, _, __) {
                              return Consumer(
                                builder: (reviewCtx, ref, _) {
                                  final reviewTheme = Theme.of(reviewCtx);
                                  final reviewColorScheme =
                                      reviewTheme.colorScheme;
                                  final reviewL10n =
                                      AppLocalizations.of(reviewCtx) ?? l10n;

                                  return Material(
                                    color: Colors.transparent,
                                    child: Stack(
                                      children: [
                                        Positioned(
                                          left: 0,
                                          right: 0,
                                          bottom: 0,
                                          child: SafeArea(
                                            child: Padding(
                                              padding: const EdgeInsets.only(
                                                left: DesignSystem.spaceLG,
                                                right: DesignSystem.spaceLG,
                                                bottom: DesignSystem.spaceXL,
                                              ),
                                              child: Center(
                                                child: Container(
                                                  width: double.infinity,
                                                  constraints:
                                                      const BoxConstraints(
                                                        maxWidth: 380,
                                                      ),
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        child: TangibleButton(
                                                          onTap: () {
                                                            final nav =
                                                                Navigator.of(
                                                                  reviewCtx,
                                                                );
                                                            nav.popUntil(
                                                              (route) =>
                                                                  route.isFirst,
                                                            );
                                                          },
                                                          color:
                                                              reviewColorScheme
                                                                  .surface,
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                vertical: 14,
                                                                horizontal: 16,
                                                              ),
                                                          child: Center(
                                                            child: Text(
                                                              reviewL10n.home
                                                                  .toUpperCase(),
                                                              style: reviewTheme
                                                                  .textTheme
                                                                  .labelMedium
                                                                  ?.copyWith(
                                                                    color: reviewColorScheme
                                                                        .onSurface
                                                                        .withValues(
                                                                          alpha:
                                                                              0.7,
                                                                        ),
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    fontSize:
                                                                        DesignSystem
                                                                            .fontSizeMD,
                                                                    letterSpacing:
                                                                        0.5,
                                                                  ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(
                                                        width: DesignSystem
                                                            .spaceMD,
                                                      ),
                                                      Expanded(
                                                        child: TangibleButton(
                                                          onTap: () {
                                                            final nav =
                                                                Navigator.of(
                                                                  reviewCtx,
                                                                );
                                                            if (next != null) {
                                                              ref
                                                                  .read(
                                                                    gameSessionProvider
                                                                        .notifier,
                                                                  )
                                                                  .setSession(
                                                                    gameId:
                                                                        next.id,
                                                                    category:
                                                                        session
                                                                            .selectedCategory,
                                                                    query: session
                                                                        .searchQuery,
                                                                  );
                                                              nav.pushAndRemoveUntil(
                                                                CustomPageRoute(
                                                                  page: next
                                                                      .builder(
                                                                        nav.context,
                                                                      ),
                                                                ),
                                                                (route) => route
                                                                    .isFirst,
                                                              );
                                                            } else {
                                                              nav.popUntil(
                                                                (route) => route
                                                                    .isFirst,
                                                              );
                                                            }
                                                          },
                                                          color: DesignSystem
                                                              .primary,
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                vertical: 14,
                                                                horizontal: 16,
                                                              ),
                                                          child: Center(
                                                            child: Text(
                                                              (next != null &&
                                                                          !isSameGame
                                                                      ? reviewL10n
                                                                            .playNext
                                                                      : reviewL10n
                                                                            .playAgain)
                                                                  .toUpperCase(),
                                                              style: const TextStyle(
                                                                fontFamily:
                                                                    'Geist',
                                                                color: Colors
                                                                    .white,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                fontSize:
                                                                    DesignSystem
                                                                        .fontSizeMD,
                                                                letterSpacing:
                                                                    0.5,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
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
                                },
                              );
                            },
                          ),
                        );
                      },
                      color: colorScheme.surface,
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 12,
                      ),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            l10n.seeCompleted.toUpperCase(),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                              fontWeight: FontWeight.w700,
                              fontSize: DesignSystem.fontSizeSM,
                              letterSpacing: 0.5,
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
    );
  }
}
