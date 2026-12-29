import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:window_manager/window_manager.dart';
import 'package:puzzle/l10n/app_localizations.dart';

import 'hive_registrar.g.dart';
import 'data/app_stores.dart';
import 'data/storage_health.dart';
import 'providers/pick_providers.dart';
import 'providers/game_tier_provider.dart';
import 'providers/plus_providers.dart';
import 'providers/user_providers.dart';
import 'providers/theme_provider.dart';
import 'providers/locale_provider.dart';
import 'ui/features/main_shell/main_shell.dart';
import 'core/posthog.dart';
import 'data/game_registry.dart';
import 'utils/deep_link.dart';
import 'utils/design_system.dart';
import 'widgets/error_boundary.dart';

/// Puzzlestack's own license, shown alongside the dependency licenses in the
/// in-app Licenses page. GPL-3.0 requires that a modified work carry notice of
/// the modification and preserve attribution to the original.
void registerAppLicense() {
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      ['Puzzlestack'],
      'Puzzlestack\n'
      'Copyright (C) 2026 Gustavo Marcelino and the Puzzlestack authors\n'
      '\n'
      'This program is free software: you can redistribute it and/or modify '
      'it under the terms of the GNU General Public License as published by '
      'the Free Software Foundation, either version 3 of the License, or (at '
      'your option) any later version.\n'
      '\n'
      'This program is distributed in the hope that it will be useful, but '
      'WITHOUT ANY WARRANTY; without even the implied warranty of '
      'MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU '
      'General Public License for more details.\n'
      '\n'
      'Puzzlestack is a modified derivative of "Puzzle" by Sidhant Khatkar '
      '(https://github.com/sidhant947/Puzzle), also licensed under GPL-3.0. '
      'Source for this version is available at '
      'https://github.com/cYoren/Puzzlestack.',
    );
  });
}

void main() async {
  final stopwatch = Stopwatch()..start();

  WidgetsFlutterBinding.ensureInitialized();

  registerAppLicense();

  // Usage analytics, before the first frame so the Settings switch reads its
  // saved value and the launch is counted once. Anonymous events only; a build
  // with an empty key, or a player who switched it off, sends nothing.
  // Bounded on purpose: analytics may never delay the first frame, and a step
  // that times out simply reports nothing (the module fails closed).
  // Runs alongside storage startup: neither the storage open nor the launch
  // event waits for the other, and main awaits analyticsReady before runApp
  // (up to the 2s bound above; on timeout PostHog stays fail-closed).
  final Future<void> analyticsReady = postHog
      .start(
        platform: kIsWeb ? 'web' : defaultTargetPlatform.name,
        locale:
            WidgetsBinding.instance.platformDispatcher.locale.toLanguageTag(),
      )
      .timeout(const Duration(seconds: 2), onTimeout: () {});

  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS)) {
    // Desktop window: default size, centred, titled as the OS reports it.
    // window_manager 0.7 is built on nativeapi; the old `windowManager`
    // bridge is deprecated and this is the supported API.
    final Window? window = WindowManager.instance.getCurrent();
    if (window != null) {
      window.title = 'Puzzlestack';
      window.setSize(const Size(1280, 720).toNative(), false);
      window.minimumSize = const Size(800, 600).toNative();
      window.center();
      window.show();
      window.focus();
    }
  }

  // Performance monitoring
  if (kDebugMode) {
    FlutterError.onError = (details) {
      debugPrint('Flutter Error: ${details.exception}');
      debugPrint('Stack: ${details.stack}');
    };
  }

  try {
    await Hive.initFlutter();

    // Every generated adapter, from the registrar hive_ce_generator writes, so a
    // new persisted model cannot be added without being registered.
    Hive.registerAdapters();
  } catch (error) {
    debugPrint('Storage could not start: $error');
    StorageHealth.instance.reportDamaged();
  }

  // Every store the first frame reads, opened in parallel. Storage failure is
  // not fatal: a box that cannot open falls back to a session store so the app
  // still runs, it just cannot remember.
  final AppStores stores = await openAppStores();
  await analyticsReady;

  // Log app startup time
  stopwatch.stop();
  debugPrint('App startup time (sync): ${stopwatch.elapsedMilliseconds}ms');

  // A page on the website names one puzzle, so a browser launch can open on it
  // (`?game=nonogram`). On a phone `Uri.base` carries no query and this is null,
  // which is the same launch the app always had.
  final String? startGameId = gameIdFromUri(
    Uri.base,
    knownIds: allGamesMetadata.map((game) => game.id),
  );

  runApp(
    ProviderScope(
      overrides: [
        userRepositoryProvider.overrideWithValue(stores.userRepository),
        plusStoreProvider.overrideWithValue(stores.plusStore),
        pickStoreProvider.overrideWithValue(stores.pickStore),
        gameTierStoreProvider.overrideWithValue(stores.gameTierStore),
      ],
      child: ErrorBoundary(child: MyApp(startGameId: startGameId)),
    ),
  );
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key, this.startGameId});

  /// The puzzle the launch URL named, if any (`lib/utils/deep_link.dart`).
  final String? startGameId;

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> {
  @override
  void initState() {
    super.initState();
    // After the first frame on purpose: the store check is a network call, and
    // the first card must never wait for it. The local row is already read, so
    // a purchase made yesterday works before this finishes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(plusProvider.notifier).start();
    });
  }

  @override
  Widget build(BuildContext context) {
    final appThemeMode = ref.watch(themeProvider);
    final appLocale = ref.watch(localeProvider);

    ThemeMode themeMode;
    switch (appThemeMode) {
      case AppThemeMode.light:
        themeMode = ThemeMode.light;
        break;
      case AppThemeMode.dark:
        themeMode = ThemeMode.dark;
        break;
      case AppThemeMode.system:
        themeMode = ThemeMode.system;
        break;
    }

    return MaterialApp(
      title: 'Puzzlestack',
      debugShowCheckedModeBanner: false,
      theme: DesignSystem.lightTheme,
      darkTheme: DesignSystem.darkTheme,
      themeMode: themeMode,
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      locale: appLocale,
      supportedLocales: [
        const Locale('en'),
        ...AppLocalizations.supportedLocales.where(
          (l) => l.languageCode != 'en',
        ),
      ],
      localeListResolutionCallback: (locales, supportedLocales) {
        if (locales != null) {
          for (var locale in locales) {
            for (var supportedLocale in supportedLocales) {
              if (supportedLocale.languageCode == locale.languageCode) {
                return supportedLocale;
              }
            }
          }
        }
        return const Locale('en');
      },
      home: MainShell(startGameId: widget.startGameId),
    );
  }
}
