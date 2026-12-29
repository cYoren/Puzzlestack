import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:puzzle/l10n/app_localizations.dart';

import '../../../core/posthog.dart';
import '../../../data/deal_preferences.dart';
import '../../../data/game_registry.dart';
import '../../../data/player_data.dart';
import '../../../providers/daily_five_providers.dart';
import '../../../providers/deal_preferences_provider.dart';
import '../../../providers/game_stats_provider.dart';
import '../../../providers/locale_provider.dart';
import '../../../providers/pick_providers.dart';
import '../../../providers/player_data_providers.dart';
import '../../../providers/theme_provider.dart';

import '../../../providers/user_providers.dart';
import '../../../utils/design_system.dart';
import '../../../utils/l10n_game_helpers.dart';
import '../../../widgets/deck.dart';
import '../feed/deal_tuner_card.dart';
import '../plus/plus_sheet.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  /// Native names for each supported language code, so the picker reads in the
  /// language it is offering rather than in the one you are leaving.
  static const Map<String, String> _nativeNames = {
    'ar': 'العربية',
    'bn': 'বাংলা',
    'de': 'Deutsch',
    'en': 'English',
    'es': 'Español',
    'fa': 'فارسی',
    'fr': 'Français',
    'hi': 'हिन्दी',
    'id': 'Bahasa Indonesia',
    'it': 'Italiano',
    'ja': '日本語',
    'ko': '한국어',
    'mr': 'मराठी',
    'pl': 'Polski',
    'pt': 'Português',
    'ru': 'Русский',
    'ta': 'தமிழ்',
    'te': 'తెలుగు',
    'th': 'ไทย',
    'tr': 'Türkçe',
    'ur': 'اردو',
    'vi': 'Tiếng Việt',
    'zh': '中文',
  };

  /// PopupMenuButton routes a null result through onCanceled, so "system" is
  /// encoded as a value and translated back to null in the notifier.
  static const String _kSystemLocale = '__system__';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final themeMode = ref.watch(themeProvider);
    final isTrialModeEnabled = ref.watch(
      userDataProvider.select((s) => s.isTrialModeEnabled ?? false),
    );
    final keepAwake = ref.watch(
      userDataProvider.select((s) => s.isKeepScreenAwakeEnabled ?? false),
    );
    final hiddenIds = ref.watch(
      userDataProvider.select((s) => s.hiddenGameIds ?? const []),
    );
    final releaseIds = allGamesMetadata.map((game) => game.id).toSet();
    final visibleHiddenIds = hiddenIds.where(releaseIds.contains).toList();
    final currentLocale = ref.watch(localeProvider);
    final l10n = AppLocalizations.of(context)!;
    final prefs = ref.watch(dealPreferencesProvider);
    final bool supportsWordCards =
        (Localizations.maybeLocaleOf(context)?.languageCode ?? 'en')
            .toLowerCase()
            .startsWith('en');

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverAppBar(
                  floating: false,
                  snap: false,
                  backgroundColor: theme.scaffoldBackgroundColor,
                  surfaceTintColor: Colors.transparent,
                  centerTitle: true,
                  title: Text(
                    l10n.settings.toUpperCase(),
                    style: TextStyle(
                      fontFamily: 'Bebas Neue',
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                      fontSize: DesignSystem
                          .fontSize2XL, // Beautiful large Bebas Neue title
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    DesignSystem.spaceLG,
                    DesignSystem.spaceMD,
                    DesignSystem.spaceLG,
                    DesignSystem.space3XL,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _buildSectionTitle(context, l10n.appearance),
                      const SizedBox(height: DesignSystem.spaceSM),
                      _buildThemeSelector(context, ref, themeMode, l10n),
                      const SizedBox(height: DesignSystem.spaceSM),
                      _buildLanguageSelector(context, ref, currentLocale),
                      const SizedBox(height: DesignSystem.spaceXL),
                      _buildSectionTitle(context, l10n.gameplay),
                      const SizedBox(height: DesignSystem.spaceSM),
                      _buildTrialModeToggle(
                        context,
                        ref,
                        isTrialModeEnabled,
                        l10n,
                      ),
                      const SizedBox(height: DesignSystem.spaceSM),
                      _buildToggleRow(
                        context,
                        icon: Icons.brightness_high_outlined,
                        title: l10n.keepScreenAwake,
                        subtitle: l10n.keepScreenAwakeDescription,
                        value: keepAwake,
                        onChanged: (value) => ref
                            .read(userDataProvider.notifier)
                            .setKeepScreenAwake(value),
                      ),
                      const SizedBox(height: DesignSystem.spaceSM),
                      _buildDealPreferencesRow(
                        context,
                        prefs,
                        supportsWordCards,
                      ),
                      const SizedBox(height: DesignSystem.spaceSM),
                      if (visibleHiddenIds.isNotEmpty) ...[
                        const SizedBox(height: DesignSystem.spaceSM),
                        _buildGroup(context, [
                          _buildRow(
                            context,
                            '${l10n.hiddenGames} (${visibleHiddenIds.length})',
                            Icons.visibility_off_outlined,
                            () => _showHiddenGamesDialog(context, releaseIds),
                          ),
                        ]),
                      ],
                      const SizedBox(height: DesignSystem.spaceXL),
                      _buildSectionTitle(context, 'Puzzlestack Plus'),
                      const SizedBox(height: DesignSystem.spaceSM),
                      // What this device owns, and the way back from a new
                      // phone. The sale itself lives in one place only: the
                      // sheet the fourth pick of a day opens.
                      _buildGroup(context, const [PlusSettingsRow()]),
                      const SizedBox(height: DesignSystem.spaceXL),
                      _buildSectionTitle(context, l10n.supportUs),
                      const SizedBox(height: DesignSystem.spaceSM),
                      _buildGroup(context, [
                        _buildRow(
                          context,
                          l10n.starOnGithub,
                          Icons.star_outline_rounded,
                          () => _launchUrl(
                            'https://github.com/cYoren/Puzzlestack',
                          ),
                        ),
                        _buildRow(
                          context,
                          'Ko-fi',
                          Icons.favorite_outline_rounded,
                          () => _launchUrl('https://ko-fi.com/gustvmar'),
                        ),
                        _buildRow(
                          context,
                          'GitHub Sponsors',
                          Icons.volunteer_activism_outlined,
                          () =>
                              _launchUrl('https://github.com/sponsors/cYoren'),
                        ),
                        _buildRow(
                          context,
                          l10n.leaveReview,
                          Icons.rate_review_outlined,
                          () => _launchUrl(
                            'https://play.google.com/store/apps/details?id=com.medhub.puzzlestack',
                          ),
                        ),
                        _buildRow(
                          context,
                          l10n.reportError,
                          Icons.bug_report_outlined,
                          () => _launchUrl(
                            'https://github.com/cYoren/Puzzlestack/issues',
                          ),
                        ),
                      ]),
                      const SizedBox(height: DesignSystem.spaceXL),
                      _buildSectionTitle(context, l10n.privacy),
                      const SizedBox(height: DesignSystem.spaceSM),
                      _buildUsageToggle(context, ref, l10n),
                      const SizedBox(height: DesignSystem.spaceXL),
                      _buildSectionTitle(context, l10n.yourData),
                      const SizedBox(height: DesignSystem.spaceSM),
                      _buildGroup(context, [
                        _buildRow(
                          context,
                          l10n.exportData,
                          Icons.file_download_outlined,
                          () => _exportData(context, ref, l10n),
                          key: const ValueKey<String>('settings_export_data'),
                        ),
                        _buildRow(
                          context,
                          l10n.resetAllData,
                          Icons.delete_outline_rounded,
                          () => _confirmReset(context, ref, l10n),
                          key: const ValueKey<String>('settings_reset_data'),
                        ),
                      ]),
                      const SizedBox(height: DesignSystem.spaceXL),
                      _buildSectionTitle(context, l10n.systemLegal),
                      const SizedBox(height: DesignSystem.spaceSM),
                      _buildGroup(context, [
                        _buildRow(
                          context,
                          l10n.privacyPolicy,
                          Icons.privacy_tip_outlined,
                          () => _launchUrl(
                            'https://cyoren.github.io/Puzzlestack/privacy.html',
                          ),
                        ),
                        _buildRow(
                          context,
                          l10n.termsOfService,
                          Icons.description_outlined,
                          () => _launchUrl(
                            'https://cyoren.github.io/Puzzlestack/terms.html',
                          ),
                        ),
                        _buildRow(
                          context,
                          l10n.licenses,
                          Icons.code_rounded,
                          () => showLicensePage(
                            context: context,
                            applicationName: l10n.appTitle.toUpperCase(),
                            applicationVersion: 'Latest',
                          ),
                        ),
                      ]),
                      const SizedBox(height: DesignSystem.spaceXL),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Text(
      title.toUpperCase(),
      style: TextStyle(
        fontFamily: 'Bebas Neue',
        color: Theme.of(context).colorScheme.onSurface,
        letterSpacing: 0.6,
        fontWeight: FontWeight.w700,
        fontSize: DesignSystem.fontSizeXL,
      ),
    );
  }

  /// One card per group, rows divided by a hairline. A settings page is a list,
  /// and a list belongs in one card rather than five floating ones.
  Widget _buildGroup(BuildContext context, List<Widget> rows) {
    final List<Widget> spaced = [];
    for (int i = 0; i < rows.length; i++) {
      spaced.add(rows[i]);
      if (i != rows.length - 1) {
        spaced.add(
          Divider(
            height: 1,
            thickness: 1,
            indent: 52,
            color: DesignSystem.hairline(context),
          ),
        );
      }
    }
    return DeckCard(
      padding: EdgeInsets.zero,
      child: Column(children: spaced),
    );
  }

  Widget _buildRow(
    BuildContext context,
    String title,
    IconData icon,
    VoidCallback onTap, {
    Key? key,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      child: SizedBox(
        height: 52,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(icon, size: 20, color: DesignSystem.muted(context)),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: DesignSystem.fontSizeMD,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: DesignSystem.hairline(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDealPreferencesRow(
    BuildContext context,
    DealPreferences prefs,
    bool supportsWordCards,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return DeckCard(
      key: const ValueKey<String>('settings_deal_preferences'),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      onTap: () => showDealPreferencesSheet(
        context,
        supportsWordCards: supportsWordCards,
      ),
      child: Row(
        children: [
          Icon(
            Icons.tune_rounded,
            size: 20,
            color: DesignSystem.muted(context),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Deal preferences',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: DesignSystem.fontSizeMD,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  dealPreferencesSummary(
                    prefs,
                    supportsWordCards: supportsWordCards,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: DesignSystem.fontSizeXS,
                    height: 1.3,
                    color: DesignSystem.muted(context),
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: DesignSystem.hairline(context),
          ),
        ],
      ),
    );
  }

  /// The one switch that governs `core/posthog.dart`. Off means this device
  /// sends nothing, from the moment it is flipped.
  Widget _buildUsageToggle(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    final bool enabled = ref.watch(analyticsConsentProvider);
    final bool problem = ref.watch(analyticsConsentProblemProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildToggleRow(
          context,
          icon: Icons.insights_outlined,
          title: l10n.shareUsageData,
          subtitle: l10n.shareUsageDataDescription,
          value: enabled,
          onChanged: (bool value) async {
            await setAnalyticsConsent(value);
            ref.read(analyticsConsentProvider.notifier).set(postHog.consent);
            ref
                .read(analyticsConsentProblemProvider.notifier)
                .set(postHog.consentProblem);
          },
        ),
        if (problem) ...[
          const SizedBox(height: DesignSystem.spaceXS),
          Text(
            l10n.analyticsConsentFailed,
            key: const ValueKey<String>('analytics_consent_problem'),
            style: TextStyle(
              fontSize: DesignSystem.fontSizeXS,
              height: 1.3,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTrialModeToggle(
    BuildContext context,
    WidgetRef ref,
    bool isEnabled,
    AppLocalizations l10n,
  ) {
    return _buildToggleRow(
      context,
      icon: Icons.timer_off_outlined,
      title: l10n.trialMode,
      subtitle: l10n.trialModeDescription,
      value: isEnabled,
      onChanged: (value) =>
          ref.read(userDataProvider.notifier).setTrialMode(value),
    );
  }

  /// One row with a switch. Both settings in this section are the same shape,
  /// so they are the same widget rather than two that drift apart.
  Widget _buildToggleRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color accent = DesignSystem.accent(context);
    return DeckCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: value ? accent : DesignSystem.muted(context),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: DesignSystem.fontSizeMD,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: DesignSystem.fontSizeXS,
                    height: 1.3,
                    color: DesignSystem.muted(context),
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: accent,
            activeTrackColor: accent.withValues(alpha: 0.35),
            inactiveThumbColor: DesignSystem.cardOf(context),
            inactiveTrackColor: DesignSystem.hairline(context),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageSelector(
    BuildContext context,
    WidgetRef ref,
    Locale? currentLocale,
  ) {
    final supportedCodes = AppLocalizations.supportedLocales
        .map((l) => l.languageCode)
        .toList();
    final currentLabel = currentLocale == null
        ? 'System Default'
        : (_nativeNames[currentLocale.languageCode] ??
              currentLocale.languageCode.toUpperCase());

    return PopupMenuButton<String>(
      tooltip: '',
      position: PopupMenuPosition.under,
      onSelected: (code) => ref
          .read(localeProvider.notifier)
          .setLocale(code == _kSystemLocale ? null : Locale(code)),
      itemBuilder: (context) => [
        _buildLanguageMenuItem(
          context,
          value: _kSystemLocale,
          label: 'System Default',
          selected: currentLocale == null,
        ),
        const PopupMenuDivider(),
        for (final code in supportedCodes)
          _buildLanguageMenuItem(
            context,
            value: code,
            label: _nativeNames[code] ?? code.toUpperCase(),
            selected: code == currentLocale?.languageCode,
          ),
      ],
      child: _buildRow(
        context,
        currentLabel,
        Icons.translate_rounded,
        () {}, // the popup handles the tap
      ),
    );
  }

  PopupMenuItem<String> _buildLanguageMenuItem(
    BuildContext context, {
    required String value,
    required String label,
    required bool selected,
  }) {
    final Color accent = DesignSystem.accent(context);
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(
            selected
                ? Icons.check_circle_rounded
                : Icons.radio_button_off_rounded,
            size: 18,
            color: selected ? accent : DesignSystem.hairline(context),
          ),
          const SizedBox(width: 12),
          Text(label),
        ],
      ),
    );
  }

  /// Hiding is undoable only from here: the tile that hid a game is gone from
  /// every browse surface, so this row is the one way back.
  Future<void> _showHiddenGamesDialog(
    BuildContext context,
    Set<String> releaseIds,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Consumer(
        builder: (context, ref, _) {
          final hiddenIds =
              (ref.watch(userDataProvider.select((s) => s.hiddenGameIds)) ??
                      const <String>[])
                  .where(releaseIds.contains)
                  .toList();
          return AlertDialog(
            title: const Text('Hidden games'),
            content: SizedBox(
              width: 320,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: hiddenIds.length,
                itemBuilder: (context, i) {
                  final id = hiddenIds[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      L10nGameHelpers.getGameTitle(context, id),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.restore_rounded, size: 20),
                      onPressed: () {
                        ref
                            .read(userDataProvider.notifier)
                            .setGameHidden(id, value: false);
                        if (hiddenIds.length == 1) {
                          Navigator.of(dialogContext).pop();
                        }
                      },
                    ),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildThemeSelector(
    BuildContext context,
    WidgetRef ref,
    AppThemeMode currentMode,
    AppLocalizations l10n,
  ) {
    return _buildGroup(context, [
      _buildThemeOption(
        context,
        ref,
        AppThemeMode.light,
        l10n.themeLight,
        Icons.light_mode_outlined,
        currentMode == AppThemeMode.light,
      ),
      _buildThemeOption(
        context,
        ref,
        AppThemeMode.dark,
        l10n.themeDark,
        Icons.dark_mode_outlined,
        currentMode == AppThemeMode.dark,
      ),
      _buildThemeOption(
        context,
        ref,
        AppThemeMode.system,
        l10n.themeSystem,
        Icons.brightness_auto_outlined,
        currentMode == AppThemeMode.system,
      ),
    ]);
  }

  Widget _buildThemeOption(
    BuildContext context,
    WidgetRef ref,
    AppThemeMode mode,
    String label,
    IconData icon,
    bool isSelected,
  ) {
    final Color accent = DesignSystem.accent(context);
    return InkWell(
      onTap: () => ref.read(themeProvider.notifier).setThemeMode(mode),
      child: SizedBox(
        height: 52,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected ? accent : DesignSystem.muted(context),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: DesignSystem.fontSizeMD,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              if (isSelected)
                Icon(Icons.check_rounded, size: 18, color: accent)
              else
                const SizedBox(width: 18),
            ],
          ),
        ),
      ),
    );
  }

  void _showSnack(BuildContext context, String message) {
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(message),
          duration: const Duration(seconds: 4),
        ),
      );
  }

  Future<void> _exportData(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    bool ok = false;
    try {
      final PlayerDataManager manager = ref.read(playerDataManagerProvider);
      final String json = manager.buildExportJson();
      final DateTime now = DateTime.now();
      final String stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      ok = await ref.read(exportFileSaverProvider)(
        json,
        'puzzlestack-export-$stamp.json',
      );
    } catch (_) {
      ok = false;
    }
    if (!context.mounted || ok) return;
    _showSnack(context, l10n.exportFailed);
  }

  Future<void> _confirmReset(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey<String>('reset_data_dialog'),
        title: Text(l10n.resetDataTitle),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text(l10n.resetDataBody),
        ),
        actions: [
          TextButton(
            key: const ValueKey<String>('reset_data_cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancelAction),
          ),
          FilledButton(
            key: const ValueKey<String>('reset_data_confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.resetDataConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);

    final bool ok = await ref
        .read(playerDataManagerProvider)
        .resetAll(analytics: postHog);
    await _reloadAfterReset(ref);
    final String message = ok ? l10n.resetDataDone : l10n.resetDataFailed;
    if (messenger != null && messenger.mounted) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(message),
            duration: const Duration(seconds: 4),
          ),
        );
    }
  }

  Future<void> _reloadAfterReset(WidgetRef ref) async {
    ref.read(userDataProvider.notifier).reload();
    ref.read(gameStreakProvider.notifier).reload();
    ref.read(gameStatsProvider.notifier).reload();
    ref.read(dealPreferencesProvider.notifier).reload();
    ref.read(dailyFiveProvider.notifier).refresh();
    ref.read(freeAllowanceProvider.notifier).refresh();
    await ref.read(dailySolveProvider.notifier).refresh(force: true);
    ref.read(analyticsConsentProvider.notifier).set(postHog.consent);
    ref
        .read(analyticsConsentProblemProvider.notifier)
        .set(postHog.consentProblem);
    // Theme and language last: a language change rebuilds the shell, so no
    // provider is read after these two start.
    unawaited(ref.read(themeProvider.notifier).setThemeMode(AppThemeMode.system));
    unawaited(ref.read(localeProvider.notifier).setLocale(null));
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri)) {
      throw Exception('Could not launch $url');
    }
  }
}
