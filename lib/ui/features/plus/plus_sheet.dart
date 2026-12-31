import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/posthog.dart';
import '../../../data/purchase/plus_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/daily_five_providers.dart';
import '../../../providers/plus_providers.dart';
import '../../../utils/design_system.dart';
import '../../../utils/haptic_feedback.dart';
import '../../../widgets/deck.dart';
import '../../../widgets/tangible.dart';
import '../daily/daily_five_screen.dart';

/// Why the sheet is open. It changes the headline and nothing else, so there is
/// exactly one paywall in the app and it always says the same thing about what
/// Plus is.
enum PlusReason { picks, hints, dailyArchive, pride, secondLook, settings }

/// The one paywall.
///
/// This is the only place in the app that can start a purchase, opened on the
/// fourth pick or fourth hint of a day, from the quiet post-solve line, or when
/// opening a past Daily Five or Settings. It shows the store's price, never ours, and it
/// can always restore.
///
/// [usedToday] and [freePerDay] come from the refusing gate, so the sheet can
/// say how many were used before showing the offer. [onBeforePlayFive] lets the
/// callers that put a speculative board behind the sheet remove it before the
/// free Daily Five opens.
///
/// Returns true when Plus is owned by the time it closes, so the caller can
/// carry on with what the player was doing.
Future<bool> showPlusSheet(
  BuildContext context, {
  PlusReason reason = PlusReason.picks,
  int? usedToday,
  int? freePerDay,
  bool compact = false,
  VoidCallback? onBeforePlayFive,
}) async {
  postHog.capture('paywall_viewed', <String, Object?>{'reason': reason.name});
  final bool? owned = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _PlusSheet(
      reason: reason,
      usedToday: usedToday,
      freePerDay: freePerDay,
      compact: compact,
      onBeforePlayFive: onBeforePlayFive,
    ),
  );
  if (!context.mounted) return owned ?? false;
  final ProviderContainer container = ProviderScope.containerOf(
    context,
    listen: false,
  );
  final bool hasPlus = container.read(plusProvider).ownsPlus;
  final bool bought = owned ?? hasPlus;
  final bool dismissedWall =
      !bought && (reason == PlusReason.picks || reason == PlusReason.hints);
  if (dismissedWall) {
    container.read(secondLookProvider.notifier).arm();
  }
  if (owned != null) return owned;
  return hasPlus;
}

class _PlusSheet extends ConsumerStatefulWidget {
  const _PlusSheet({
    required this.reason,
    this.usedToday,
    this.freePerDay,
    this.compact = false,
    this.onBeforePlayFive,
  });

  final PlusReason reason;
  final int? usedToday;
  final int? freePerDay;
  final bool compact;
  final VoidCallback? onBeforePlayFive;

  @override
  ConsumerState<_PlusSheet> createState() => _PlusSheetState();
}

class _PlusSheetState extends ConsumerState<_PlusSheet> {
  @override
  void initState() {
    super.initState();
    // A cancel from the last time this was open is not this time's news.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(plusProvider.notifier).clearNotice();
      ref.read(plusProvider.notifier).ensurePrice();
    });
  }

  String _headline(PlusState state) {
    if (state.ownsPlus) return 'Plus is yours.';
    switch (widget.reason) {
      case PlusReason.picks:
      case PlusReason.settings:
      case PlusReason.pride:
        return 'Choose any game, any time.';
      case PlusReason.secondLook:
        return AppLocalizations.of(context)?.plusSecondLookHeadline ??
            'Choose any game, any time.';
      case PlusReason.hints:
        return 'Unlimited hints, whenever you want one.';
      case PlusReason.dailyArchive:
        return 'Play any Daily Five in the archive.';
    }
  }

  String _body(PlusState state) {
    if (!state.saved) return _notSavedText(AppLocalizations.of(context));
    if (state.ownsPlus) {
      return 'Unlimited picks, unlimited hints, and every past Daily Five, '
          'on this store account, for good.';
    }
    switch (widget.reason) {
      case PlusReason.picks:
      case PlusReason.settings:
      case PlusReason.pride:
      case PlusReason.secondLook:
        return 'Three picks and three hints a day are free, along with '
            'today\'s Daily Five. Plus makes picks and hints unlimited and '
            'opens every past Daily Five. One purchase, no subscription.';
      case PlusReason.hints:
        return 'Three hints and three picks a day are free, along with '
            'today\'s Daily Five. Plus makes hints and picks unlimited and '
            'opens every past Daily Five. One purchase, no subscription.';
      case PlusReason.dailyArchive:
        return 'Today\'s Daily Five is free, along with three picks and three '
            'hints a day. Plus opens every past Daily Five and makes picks '
            'and hints unlimited. One purchase, no subscription.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final PlusState state = ref.watch(plusProvider);
    final DailyFiveSummaryState dailyFive = ref.watch(dailyFiveProvider);
    final AppLocalizations? l10n = AppLocalizations.of(context);
    final String? notice = plusNoticeText(state.notice, l10n);
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color muted = DesignSystem.muted(context);
    final Color accent = DesignSystem.accent(context);

    final bool showUsed =
        !widget.compact &&
        widget.reason != PlusReason.dailyArchive &&
        widget.usedToday != null &&
        widget.freePerDay != null &&
        widget.usedToday! >= widget.freePerDay!;
    final String? usedLine = showUsed
        ? (widget.reason == PlusReason.hints
              ? (l10n?.plusUsedHints(widget.freePerDay!) ??
                    "You used today's ${widget.freePerDay} hints")
              : (l10n?.plusUsedPicks(widget.freePerDay!) ??
                    "You used today's ${widget.freePerDay} picks"))
        : null;

    // Only the fourth-pick refusal frame may use the streak line. The
    // post-solve ask and hint refusals keep Plus as the primary action.
    final bool isPickRefusal = showUsed && widget.reason == PlusReason.picks;
    final bool showStreakLoss =
        isPickRefusal &&
        !state.ownsPlus &&
        dailyFive.streak > 0 &&
        !dailyFive.today.isComplete;
    final String streakFallback = dailyFive.streak == 1
        ? "Your 1-day streak needs today's Five."
        : "Your ${dailyFive.streak}-day streak needs today's Five.";
    final String? streakLine = showStreakLoss
        ? (l10n?.plusStreakNeedsFive(dailyFive.streak) ?? streakFallback)
        : null;

    // It scrolls, so that Restore stays reachable on a small phone with large
    // text.
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            DesignSystem.spaceMD,
            0,
            DesignSystem.spaceMD,
            DesignSystem.spaceMD,
          ),
          child: DeckCard(
            key: ValueKey<String>(
              widget.compact ? 'plus_sheet_compact' : 'plus_sheet',
            ),
            padding: widget.compact
                ? const EdgeInsets.all(DesignSystem.spaceMD)
                : const EdgeInsets.fromLTRB(
                    DesignSystem.spaceLG,
                    DesignSystem.spaceLG,
                    DesignSystem.spaceLG,
                    DesignSystem.spaceLG,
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
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'PUZZLESTACK PLUS',
                          style: TextStyle(
                            fontFamily: 'Bebas Neue',
                            fontSize: DesignSystem.fontSizeLG,
                            letterSpacing: 1.4,
                            height: 1,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  height: widget.compact
                      ? DesignSystem.spaceSM
                      : DesignSystem.spaceMD,
                ),
                if (widget.compact) ...[
                  Text(
                    _headline(state),
                    style: TextStyle(
                      fontFamily: 'Bebas Neue',
                      fontSize: DesignSystem.fontSize2XL,
                      height: 1,
                      letterSpacing: 0.4,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: DesignSystem.spaceXS),
                  Text(
                    !state.saved
                        ? _notSavedText(l10n)
                        : l10n?.plusSecondLookBody ??
                              'Unlimited picks and hints, and every past Daily Five. '
                                  'One purchase.',
                    key: const ValueKey<String>('plus_second_look_body'),
                    style: TextStyle(
                      fontSize: DesignSystem.fontSizeSM,
                      height: 1.4,
                      color: muted,
                    ),
                  ),
                ] else ...[
                  if (usedLine != null) ...[
                    Text(
                      usedLine,
                      key: const ValueKey<String>('plus_used_line'),
                      style: TextStyle(
                        fontSize: DesignSystem.fontSizeXS,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: DesignSystem.spaceXS),
                  ],
                  Text(
                    _headline(state),
                    style: TextStyle(
                      fontFamily: 'Bebas Neue',
                      fontSize: DesignSystem.fontSize3XL,
                      height: 1,
                      letterSpacing: 0.4,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: DesignSystem.spaceSM),
                  Text(
                    _body(state),
                    style: TextStyle(
                      fontSize: DesignSystem.fontSizeSM,
                      height: 1.45,
                      color: muted,
                    ),
                  ),
                ],
                if (streakLine != null) ...[
                  const SizedBox(height: DesignSystem.spaceSM),
                  Text(
                    streakLine,
                    key: const ValueKey<String>('plus_streak_line'),
                    style: TextStyle(
                      fontSize: DesignSystem.fontSizeSM,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                ],
                const SizedBox(height: DesignSystem.spaceLG),
                if (!state.ownsPlus && state.storeReachable) ...[
                  _price(context, state, muted),
                  const SizedBox(height: DesignSystem.spaceMD),
                  if (showStreakLoss) ...[
                    _playFiveButton(context, accent, l10n),
                    const SizedBox(height: DesignSystem.spaceSM),
                    _buyButton(context, state, accent, secondary: true),
                  ] else
                    _buyButton(context, state, accent),
                  const SizedBox(height: DesignSystem.spaceXS),
                  _restoreButton(context, state, muted),
                ] else if (!state.ownsPlus) ...[
                  if (showStreakLoss) ...[
                    _playFiveButton(context, accent, l10n),
                    const SizedBox(height: DesignSystem.spaceSM),
                  ],
                  Text(
                    'Plus is sold in the App Store and on Google Play.',
                    style: TextStyle(
                      fontSize: DesignSystem.fontSizeSM,
                      height: 1.4,
                      color: muted,
                    ),
                  ),
                ] else ...[
                  _doneButton(context, accent),
                  if (!state.saved) ...[
                    const SizedBox(height: DesignSystem.spaceXS),
                    _restoreButton(context, state, muted),
                  ],
                ],
                // The body already says it when the purchase is not saved.
                if (notice != null && state.saved) ...[
                  const SizedBox(height: DesignSystem.spaceSM),
                  Text(
                    notice,
                    style: TextStyle(
                      fontSize: DesignSystem.fontSizeXS,
                      height: 1.4,
                      color: colors.onSurface,
                    ),
                  ),
                ],
                const SizedBox(height: DesignSystem.spaceSM),
                Text(
                  'No account and no subscription.',
                  style: TextStyle(
                    fontSize: DesignSystem.fontSize2XS,
                    color: muted.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _price(BuildContext context, PlusState state, Color muted) {
    final String? price = state.price;
    final String priceAtCheckout =
        AppLocalizations.of(context)?.plusPriceAtCheckout ??
        'Price at checkout';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              price ?? priceAtCheckout,
              style: TextStyle(
                fontFamily: 'Bebas Neue',
                fontSize: price == null
                    ? DesignSystem.fontSizeLG
                    : DesignSystem.fontSize3XL,
                height: 1,
                letterSpacing: 0.4,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ),
        if (price != null) ...[
          const SizedBox(width: 8),
          Text(
            'one time',
            style: TextStyle(fontSize: DesignSystem.fontSize2XS, color: muted),
          ),
        ],
      ],
    );
  }

  Widget _buyButton(
    BuildContext context,
    PlusState state,
    Color accent, {
    bool secondary = false,
  }) {
    final Color ink = secondary
        ? Theme.of(context).colorScheme.onSurface
        : DesignSystem.onAccent(context);
    return TangibleContainer(
      width: double.infinity,
      color: secondary ? Theme.of(context).colorScheme.surface : accent,
      shadowColor: secondary ? null : DesignSystem.primaryShadow,
      onTap: state.busy
          ? null
          : () async {
              HapticFeedbackUtil.mediumImpact();
              final PlusNotice notice = await ref
                  .read(plusProvider.notifier)
                  .buy();
              if (!context.mounted) return;
              if (notice == PlusNotice.purchased ||
                  notice == PlusNotice.alreadyOwned) {
                Navigator.of(context).pop(true);
              }
            },
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: state.busy
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: ink),
              )
            : Text(
                (AppLocalizations.of(context)?.plusGetPlus ?? 'Get Plus')
                    .toUpperCase(),
                style: TextStyle(
                  fontFamily: 'Bebas Neue',
                  fontSize: DesignSystem.fontSizeLG,
                  letterSpacing: 1.2,
                  height: 1,
                  color: ink,
                ),
              ),
      ),
    );
  }

  Widget _playFiveButton(
    BuildContext context,
    Color accent,
    AppLocalizations? l10n,
  ) {
    return TangibleContainer(
      width: double.infinity,
      color: accent,
      shadowColor: DesignSystem.primaryShadow,
      onTap: () {
        HapticFeedbackUtil.mediumImpact();
        final NavigatorState navigator = Navigator.of(
          context,
          rootNavigator: true,
        );
        navigator.pop(false);
        widget.onBeforePlayFive?.call();
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const DailyFiveScreen()),
        );
      },
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Text(
          (l10n?.playTodaysFive ?? "Play today's Five").toUpperCase(),
          style: TextStyle(
            fontFamily: 'Bebas Neue',
            fontSize: DesignSystem.fontSizeLG,
            letterSpacing: 1.2,
            height: 1,
            color: DesignSystem.onAccent(context),
          ),
        ),
      ),
    );
  }

  Widget _restoreButton(BuildContext context, PlusState state, Color muted) {
    return Center(
      child: TextButton(
        onPressed: state.busy
            ? null
            : () async {
                final PlusNotice notice = await ref
                    .read(plusProvider.notifier)
                    .restore();
                if (!context.mounted) return;
                if (notice == PlusNotice.restored) {
                  Navigator.of(context).pop(true);
                }
              },
        child: Text(
          AppLocalizations.of(context)?.plusRestore ?? 'Restore purchase',
          style: TextStyle(
            fontSize: DesignSystem.fontSizeXS,
            fontWeight: FontWeight.w600,
            color: muted,
          ),
        ),
      ),
    );
  }

  Widget _doneButton(BuildContext context, Color accent) {
    return TangibleContainer(
      width: double.infinity,
      color: accent,
      shadowColor: DesignSystem.primaryShadow,
      onTap: () => Navigator.of(context).pop(true),
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Text(
          'PLAY',
          style: TextStyle(
            fontFamily: 'Bebas Neue',
            fontSize: DesignSystem.fontSizeLG,
            letterSpacing: 1.2,
            height: 1,
            color: DesignSystem.onAccent(context),
          ),
        ),
      ),
    );
  }
}

/// The one sentence a notice deserves, or null when there is nothing to say.
///
/// Kept next to the sheet rather than in the controller: the controller reports
/// what the store answered, and the words are a UI concern.
String? plusNoticeText(PlusNotice notice, AppLocalizations? l10n) {
  switch (notice) {
    case PlusNotice.none:
      return null;
    case PlusNotice.purchased:
      return 'Thank you. Plus is yours.';
    case PlusNotice.alreadyOwned:
      return 'This account already owned Plus. It is now on this device.';
    case PlusNotice.cancelled:
      return 'Cancelled. You were not charged.';
    case PlusNotice.pending:
      return 'The store is still processing this. Plus appears here as soon as '
          'it completes.';
    case PlusNotice.restored:
      return 'Restored. Plus is on this device.';
    case PlusNotice.nothingToRestore:
      return 'The store found no purchase to restore.';
    case PlusNotice.notSaved:
      return _notSavedText(l10n);
    case PlusNotice.notListed:
      return l10n?.plusNotListed ??
          'The store does not list Plus for the account that is signed in now. '
              'Plus stays on this device.';
    case PlusNotice.revoked:
      return 'The store no longer lists this purchase, so Plus is off.';
    case PlusNotice.unavailable:
      return 'This store is not available on this device.';
    case PlusNotice.failed:
      return 'Could not reach the store. Nothing was changed; try again.';
  }
}

String _notSavedText(AppLocalizations? l10n) =>
    l10n?.plusNotSaved ??
    'Plus is on for now, but this device could not save it. Free up some '
        'storage, then tap Restore purchase. You will not be charged again.';

/// Shows Plus ownership and offers purchase and restore actions.
class PlusSettingsRow extends ConsumerWidget {
  const PlusSettingsRow({super.key});

  static const int freePicksPerDay = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlusState state = ref.watch(plusProvider);
    final Color muted = DesignSystem.muted(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            Icon(Icons.workspace_premium_outlined, size: 20, color: muted),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Puzzlestack Plus',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: DesignSystem.fontSizeMD,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  Text(
                    !state.saved
                        ? _notSavedText(AppLocalizations.of(context))
                        : state.ownsPlus
                        ? 'Owned: unlimited picks, hints, and Daily Five archive'
                        : '$freePicksPerDay free picks and hints a day',
                    maxLines: state.saved ? 2 : null,
                    overflow: state.saved
                        ? TextOverflow.ellipsis
                        : TextOverflow.clip,
                    style: TextStyle(
                      fontSize: DesignSystem.fontSize2XS,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (!state.ownsPlus)
                  TextButton(
                    onPressed: state.busy
                        ? null
                        : () => showPlusSheet(
                            context,
                            reason: PlusReason.settings,
                          ),
                    child: Text(
                      AppLocalizations.of(context)?.plusGetPlus ?? 'Get Plus',
                    ),
                  ),
                TextButton(
                  onPressed: state.busy
                      ? null
                      : () async {
                          final PlusNotice notice = await ref
                              .read(plusProvider.notifier)
                              .restore();
                          if (!context.mounted) return;
                          final String message =
                              plusNoticeText(
                                notice,
                                AppLocalizations.of(context),
                              ) ??
                              'Plus is on this device.';
                          ScaffoldMessenger.of(context)
                            ..clearSnackBars()
                            ..showSnackBar(
                              SnackBar(
                                behavior: SnackBarBehavior.floating,
                                content: Text(message),
                                duration: const Duration(seconds: 4),
                              ),
                            );
                        },
                  child: Text(
                    state.ownsPlus && state.saved ? 'VERIFY' : 'RESTORE',
                    style: TextStyle(
                      fontFamily: 'Bebas Neue',
                      fontSize: DesignSystem.fontSizeMD,
                      letterSpacing: 1.1,
                      color: DesignSystem.accent(context),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
