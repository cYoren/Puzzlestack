import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/feed/feed_screen.dart';
import 'package:puzzle/utils/design_system.dart';
import 'package:puzzle/widgets/deck.dart';

/// The stack behind the live card is a stack of rounded cards on the warm paper
/// bed, not a pale full-screen square. These tests pin the geometry: every card
/// and every card wash stays inside its padded, rounded frame at rest and
/// through a drag and settle.
class _FakeRepository extends UserRepository {
  @override
  UserData getUserData() => UserData.initial();

  @override
  Future<void> saveUserData(UserData data) async {}
}

Widget _app({required ThemeData theme}) => ProviderScope(
      overrides: [userRepositoryProvider.overrideWithValue(_FakeRepository())],
      child: MaterialApp(
        theme: theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const FeedScreen(startGameId: 'pegs'),
      ),
    );

Future<void> _teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 100));
}

/// The test font is not the app's font, so the wide Ahem glyphs overflow
/// content inside the 320dp card. Ignore that layout noise only; fail fast on
/// anything else.
void _drainAhemOverflows(WidgetTester tester) {
  while (true) {
    final Object? error = tester.takeException();
    if (error == null) return;
    if (!error.toString().contains('overflowed')) {
      fail('Unexpected rendering error: $error');
    }
  }
}

void _expectCleanStack(WidgetTester tester, String when) {
  final Finder feed = find.byType(FeedScreen);
  final Size screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  final BuildContext context = tester.element(feed);
  final Color paper = DesignSystem.paperOf(context);

  final List<Rect> cardRects = <Rect>[];
  final Finder cards = find.descendant(
    of: feed,
    matching: find.byType(DeckCard),
  );
  expect(cards, findsWidgets, reason: '$when: expected cards in the stack');

  for (final Element element in cards.evaluate()) {
    final RenderBox box = element.renderObject! as RenderBox;
    final Rect rect = box.localToGlobal(Offset.zero) & box.size;
    cardRects.add(rect);
    // The live card rotates by up to 0.014 radians while dragging, which moves
    // its reported top-left corner a few pixels inward or outward.
    expect(
      rect.left,
      greaterThanOrEqualTo(DesignSystem.spaceMD - 8),
      reason: '$when: a DeckCard leaks to the left of the card frame ($rect)',
    );
    expect(
      rect.right,
      lessThanOrEqualTo(screen.width - DesignSystem.spaceMD + 8),
      reason: '$when: a DeckCard leaks to the right of the card frame ($rect)',
    );
    expect(
      rect.width,
      lessThanOrEqualTo(screen.width - 2 * DesignSystem.spaceMD + 0.5),
      reason: '$when: a DeckCard is wider than the live card frame ($rect)',
    );
  }

  final Finder colored = find.descendant(
    of: feed,
    matching: find.byType(ColoredBox),
  );
  for (final Element element in colored.evaluate()) {
    final ColoredBox box = element.widget as ColoredBox;
    final Color color = box.color;
    final bool samePaper = (color.r - paper.r).abs() < 0.001 &&
        (color.g - paper.g).abs() < 0.001 &&
        (color.b - paper.b).abs() < 0.001;
    if (!samePaper || color.a >= 0.999) continue;

    final RenderBox render = element.renderObject! as RenderBox;
    final Rect rect = render.localToGlobal(Offset.zero) & render.size;

    bool insideCard = false;
    bool clippedByRoundedCard = false;
    element.visitAncestorElements((Element ancestor) {
      final Widget widget = ancestor.widget;
      if (widget is DeckCard) {
        insideCard = true;
        return false;
      }
      if (widget is ClipRRect && widget.clipBehavior != Clip.none) {
        clippedByRoundedCard = true;
      }
      return true;
    });

    expect(
      insideCard && clippedByRoundedCard,
      isTrue,
      reason: '$when: a card wash is painted outside its rounded card '
          '($rect, insideCard: $insideCard, clipped: $clippedByRoundedCard)',
    );

    final bool contained = cardRects.any(
      (Rect card) =>
          rect.left >= card.left - 3 &&
          rect.top >= card.top - 3 &&
          rect.right <= card.right + 3 &&
          rect.bottom <= card.bottom + 3,
    );
    expect(
      contained,
      isTrue,
      reason: '$when: a card wash escapes its card bounds ($rect)',
    );
  }
}

void main() {
  const List<Size> sizes = <Size>[Size(390, 844), Size(320, 640)];

  for (final Size size in sizes) {
    for (final bool dark in <bool>[false, true]) {
      final String label =
          '${size.width.toInt()}x${size.height.toInt()} ${dark ? 'dark' : 'light'}';

      testWidgets('the card stack stays inset and clipped at $label', (
        tester,
      ) async {
        tester.view.physicalSize = size * 2;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _app(theme: dark ? DesignSystem.darkTheme : DesignSystem.lightTheme),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        _drainAhemOverflows(tester);

        _expectCleanStack(tester, '$label at rest');

        // Drag past the faceUp flip (a > 0.35) and check every frame: the raw
        // placeholder used to flash a full-bleed square behind the stack.
        final double slot = size.height - kToolbarHeight - 22;
        final TestGesture gesture = await tester.startGesture(
          tester.getCenter(find.byType(FeedScreen)),
        );
        const int steps = 12;
        final double distance = slot * 0.42;
        for (int i = 0; i < steps; i++) {
          await gesture.moveBy(Offset(0, -distance / steps));
          await tester.pump(const Duration(milliseconds: 16));
          _drainAhemOverflows(tester);
          _expectCleanStack(tester, '$label dragging step $i');
        }
        await gesture.up();

        // Pump through the settle and the reveal, checking each frame.
        for (int i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          _drainAhemOverflows(tester);
          _expectCleanStack(tester, '$label settling frame $i');
        }

        expect(find.text('002'), findsOneWidget);
        _expectCleanStack(tester, '$label after settling');
        await _teardown(tester);
        _drainAhemOverflows(tester);
      });
    }
  }
}
