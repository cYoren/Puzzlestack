import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/picks/pick_ledger.dart';
import 'package:puzzle/data/purchase/plus_gateway.dart';
import 'package:puzzle/data/purchase/plus_store.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/data/game_tiers.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/game_tier_provider.dart';
import 'package:puzzle/providers/pick_providers.dart';
import 'package:puzzle/providers/plus_providers.dart';
import 'package:puzzle/ui/core/assist/game_launch.dart';
import 'package:puzzle/ui/features/home/stack_chooser_sheet.dart';
import 'package:puzzle/ui/features/plus/plus_sheet.dart';
import 'package:puzzle/utils/design_system.dart';

class _Store extends UnavailablePlusGateway {
  RestoreAnswer listed = RestoreAnswer.nothingListed;

  @override
  Future<String?> price() async => r'US$4.99';

  @override
  Future<PurchaseAnswer> buy() async => PurchaseAnswer.purchased;

  @override
  Future<RestoreAnswer> restore() async => listed;
}

class _Disk extends MemoryKeyValueStore {
  bool full = true;

  @override
  Future<bool> write(String key, Object? value) async =>
      !full && await super.write(key, value);
}

void main() {
  late _Store store;
  late _Disk disk;
  bool? closedWith;

  setUp(() {
    store = _Store();
    disk = _Disk();
    closedWith = null;
  });

  Future<void> pump(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
    bool openSheet = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          plusStoreProvider.overrideWithValue(disk),
          plusGatewayProvider.overrideWithValue(() => store),
        ],
        child: MaterialApp(
          theme: DesignSystem.lightTheme,
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: Column(
              children: [
                const PlusSettingsRow(),
                Builder(
                  builder: (context) => TextButton(
                    onPressed: () async =>
                        closedWith = await showPlusSheet(context),
                    child: const Text('open'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (openSheet) await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder buyButton() => find.descendant(
    of: find.byKey(const ValueKey<String>('plus_sheet')),
    matching: find.byWidgetPredicate(
      (Widget w) =>
          w is Text &&
          w.style?.fontSize == DesignSystem.fontSizeLG &&
          w.data != 'PUZZLESTACK PLUS',
    ),
  );

  testWidgets('Settings opens the Plus purchase sheet and keeps Restore', (
    tester,
  ) async {
    await pump(tester, size: const Size(320, 640), openSheet: false);
    final restore = find.widgetWithText(TextButton, 'RESTORE');
    expect(tester.widget<TextButton>(restore).onPressed, isNotNull);

    await tester.tap(find.widgetWithText(TextButton, 'Get Plus'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('plus_sheet')), findsOneWidget);
    expect(find.text('GET PLUS'), findsOneWidget);
    expect(find.text(r'US$4.99'), findsWidgets);
  });

  testWidgets('a purchase that was not saved says so and offers Restore', (
    tester,
  ) async {
    await pump(tester);
    final AppLocalizations l10n = AppLocalizations.of(
      tester.element(find.text('open')),
    )!;
    await tester.tap(find.text('GET PLUS'));
    await tester.pumpAndSettle();

    // The sheet stays open: nothing here may look like a finished purchase.
    final Finder sheet = find.byKey(const ValueKey<String>('plus_sheet'));
    Finder inSheet(String text) =>
        find.descendant(of: sheet, matching: find.text(text));
    expect(inSheet(l10n.plusNotSaved), findsOneWidget);
    expect(inSheet(l10n.plusRestore), findsOneWidget);
    expect(inSheet('PLAY'), findsOneWidget);
    expect(inSheet('GET PLUS'), findsNothing);
    final Iterable<RenderParagraph> shown = tester
        .renderObjectList<RenderParagraph>(find.text(l10n.plusNotSaved));
    expect(shown, hasLength(2), reason: 'the sheet and the settings row');
    expect(shown.any((RenderParagraph p) => p.didExceedMaxLines), isFalse);

    // Still full: the same message, no false success.
    await tester.tap(inSheet(l10n.plusRestore));
    await tester.pumpAndSettle();
    expect(inSheet(l10n.plusNotSaved), findsOneWidget);

    disk.full = false;
    await tester.tap(inSheet(l10n.plusRestore));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(closedWith, isTrue);
    expect(PlusStore(disk).read().ownsPlus, isTrue);
    expect(find.text(l10n.plusNotSaved), findsNothing);
  });

  testWidgets('settings: an account without Plus keeps it and is told', (
    tester,
  ) async {
    disk.full = false;
    await pump(tester);
    await tester.tap(find.text('GET PLUS'));
    await tester.pumpAndSettle();
    final AppLocalizations l10n = AppLocalizations.of(
      tester.element(find.text('open')),
    )!;

    await tester.tap(find.text('VERIFY'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(l10n.plusNotListed), findsOneWidget);
    expect(find.text('VERIFY'), findsOneWidget);
  });

  testWidgets('the message fits in every language on a small phone', (
    tester,
  ) async {
    for (final Locale locale in AppLocalizations.supportedLocales) {
      await pump(tester, locale: locale, size: const Size(320, 640));
      await tester.tap(buyButton().first);
      await tester.pumpAndSettle();
      final AppLocalizations l10n = lookupAppLocalizations(locale);
      expect(find.text(l10n.plusNotSaved), findsWidgets, reason: '$locale');
      expect(tester.takeException(), isNull, reason: '$locale');
      for (final String text in <String>[
        l10n.plusNotSaved,
        l10n.plusNotListed,
      ]) {
        expect(text, isNot(matches('[\u2013\u2014]')), reason: '$locale');
        if (locale.languageCode != 'en') {
          expect(
            text,
            isNot(lookupAppLocalizations(const Locale('en')).plusNotSaved),
          );
        }
      }
    }
  });

  testWidgets('a pick that ran out behind an open question shows the wall', (
    tester,
  ) async {
    final MemoryKeyValueStore rows = MemoryKeyValueStore({
      PickLedger.dayKey: {'day': pickDayKey(DateTime.now()), 'used': 2},
      PickLedger.openedKey: ['cube'],
    });
    final GameMetadata cube = GameMetadata(
      id: 'cube',
      category: 'logic',
      icon: Icons.check_box_outline_blank,
      color: Colors.blue,
      titleGetter: (_) => 'Cube',
      subtitleGetter: (_) => 'Roll the cube',
      builder: (_) => const Scaffold(body: Text('board')),
    );
    final ProviderContainer container = ProviderContainer(
      overrides: [
        gameTierStoreProvider.overrideWithValue(GameTierStore(rows)),
        pickStoreProvider.overrideWithValue(rows),
        plusStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        plusGatewayProvider.overrideWithValue(() => store),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: DesignSystem.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => launchGame(context, ref, cube),
              child: const Text('launch'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('launch'));
    await tester.pumpAndSettle();
    expect(offersTierChoice('cube'), isTrue);

    // The size question is open. Another opening takes the last pick.
    await container.read(pickGateProvider).request('cube');
    await tester.tap(find.text('Hard'));
    await tester.pumpAndSettle();

    expect(find.text('board'), findsNothing);
    expect(find.text('PUZZLESTACK PLUS'), findsOneWidget);
    expect(container.read(pickLedgerProvider).today().used, 3);

    await tester.tap(find.text('GET PLUS'));
    await tester.pumpAndSettle();
    expect(find.text('board'), findsOneWidget);
  });
}
