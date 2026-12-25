import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_guides.dart';
import 'package:puzzle/data/game_registry.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/games/fibonacci_merge/fibonacci_merge_provider.dart';
import 'package:puzzle/ui/features/games/fibonacci_merge/fibonacci_merge_screen.dart';
import 'package:puzzle/ui/features/games/prime_hunter/prime_hunter_provider.dart';
import 'package:puzzle/ui/features/games/prime_hunter/prime_hunter_screen.dart';
import 'package:puzzle/utils/design_system.dart';
import 'package:puzzle/utils/l10n_game_helpers.dart';
import 'package:puzzle/utils/pointer_platform.dart';
import 'package:puzzle/widgets/arrow_keys.dart';
import 'package:puzzle/widgets/game_guide_screen.dart';

/// On Windows, macOS and Linux the live games and their guides say click and
/// drag where phones say tap and swipe, and the swipe games take the arrow keys.
class _FakeRepository extends UserRepository {
  @override
  UserData getUserData() => UserData.initial();

  @override
  Future<void> saveUserData(UserData data) async {}
}

class _SpyFibonacci extends FibonacciMergeNotifier {
  final List<(int, int)> moves = [];

  @override
  void move(int dx, int dy) => moves.add((dx, dy));
}

class _SpyPrimeHunter extends PrimeHunterNotifier {
  final List<bool> answers = [];

  @override
  void onSwipe(bool swipedLeft) => answers.add(swipedLeft);
}

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.windows,
  List<Override> overrides = const [],
}) => ProviderScope(
  overrides: [
    userRepositoryProvider.overrideWithValue(_FakeRepository()),
    ...overrides,
  ],
  child: MaterialApp(
    theme: DesignSystem.lightTheme.copyWith(platform: platform),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  ),
);

final RegExp _touchWord = RegExp(
  r'\b(tap|taps|tapped|tapping|swipe|swipes|swiped|swiping|long[- ]press\w*)\b',
  caseSensitive: false,
);

/// Finger advice that still holds with a mouse in hand.
final RegExp _fingerStillTrue = RegExp(
  r'use your fingers to|finger ready|clicking finger|finger light on the mouse button|raised finger|in the air|your hand',
  caseSensitive: false,
);

/// The strings that name a touch gesture and have a desktop wording, read
/// from the English file so a new `<key>Desktop` is checked without a list.
final List<String> _desktopKeys = [
  for (final key
      in (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
              as Map<String, dynamic>)
          .keys)
    if (key.endsWith('Desktop'))
      key.substring(0, key.length - 'Desktop'.length),
];

void main() {
  group('pointerWording', () {
    test('turns touch gestures into mouse ones, keeping case', () {
      expect(
        pointerWording('Tap a cell, then tap again.'),
        'Click a cell, then click again.',
      );
      expect(pointerWording('TAP RESET'), 'CLICK RESET');
      expect(
        pointerWording('Swipe left; keep swiping.'),
        'Drag left; keep dragging.',
      );
      expect(
        pointerWording('Double-tap to clear. Long press to mark.'),
        'Double-click to clear. Press and hold to mark.',
      );
      expect(
        pointerWording('Drag your finger along the path.'),
        'Drag the mouse along the path.',
      );
      expect(
        pointerWording('Release your finger to submit.'),
        'Release the mouse button to submit.',
      );
      expect(pointerWording('Swipe or drag to move.'), 'Drag to move.');
      expect(pointerWording('Tap or click a tile.'), 'Click a tile.');
      expect(pointerWording('Tapped or clicked.'), 'Clicked.');
      expect(
        pointerWording('Long-pressing a cell marks it.'),
        'Pressing and holding a cell marks it.',
      );
      expect(pointerWording('DBL-TAP: BLACK'), 'DOUBLE-CLICK: BLACK');
      expect(
        pointerWording('After every swipe, restrict your swipes.'),
        'After every move, restrict your moves.',
      );
      expect(
        pointerWording('Press and hold your finger on the start marker.'),
        'Press and hold the mouse button on the start marker.',
      );
      expect(
        pointerWording('Look slightly ahead of your finger.'),
        'Look slightly ahead of the pointer.',
      );
      expect(
        pointerWording(
          'Tap the text field to open the keyboard, then press submit on the keyboard.',
        ),
        'Click the text field, then press Enter.',
      );
      expect(
        pointerWording('Keep your fingers hovering over both buttons.'),
        'Keep the pointer near both buttons.',
      );
    });

    test('leaves words that only look alike alone', () {
      const text = 'Black cells never touch. Stapler, tapestry, swiper.';
      expect(pointerWording(text), text);
      // About the player's hands, not the screen.
      const hands = 'Assign fingers on your hand to suits and tap them.';
      expect(pointerWording(hands), hands);
    });

    test('no guide tells a desktop player to tap or swipe', () {
      final left = <String>[];
      for (final entry in gameGuides.entries) {
        final g = entry.value;
        for (final text in [
          g.objective,
          g.controls,
          ...g.walkthrough,
          ...g.strategies,
        ]) {
          final said = pointerWording(text);
          final bool touchLeft =
              _touchWord.hasMatch(said) ||
              RegExp(r'\bfingers?\b', caseSensitive: false).hasMatch(said);
          if (touchLeft && !_fingerStillTrue.hasMatch(said)) {
            left.add('${entry.key}: $said');
          }
          expect(said, isNot(contains('drag or drag')));
          expect(said, isNot(contains('click or click')));
        }
      }
      expect(left, isEmpty);
    });
  });

  group('desktop strings', () {
    final dir = Directory('lib/l10n');
    final arbs = {
      for (final f in dir.listSync().whereType<File>().where(
        (f) => f.path.endsWith('.arb'),
      ))
        f.uri.pathSegments.last:
            jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
    };

    test('every language has every desktop string', () {
      expect(arbs.length, 23);
      expect(_desktopKeys, hasLength(16));
      for (final arb in arbs.entries) {
        for (final key in _desktopKeys) {
          expect(
            arb.value['${key}Desktop'],
            isA<String>(),
            reason: '${arb.key} ${key}Desktop',
          );
        }
      }
    });

    test('a translated touch string has a translated desktop string', () {
      final en = arbs['app_en.arb']!;
      for (final arb in arbs.entries.where((a) => a.key != 'app_en.arb')) {
        for (final key in _desktopKeys) {
          if (arb.value[key] == en[key]) continue; // never translated
          expect(
            arb.value['${key}Desktop'],
            isNot(en['${key}Desktop']),
            reason: '${arb.key} ${key}Desktop is still English',
          );
        }
      }
    });

    test('every desktop string is shown somewhere', () {
      final code = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart') && !f.path.contains('/l10n/'))
          .map((f) => f.readAsStringSync())
          .join('\n');
      for (final key in _desktopKeys) {
        expect(code, contains('.${key}Desktop'), reason: key);
      }
    });

    test('the English desktop strings never say tap or swipe', () {
      final en = arbs['app_en.arb']!;
      for (final key in _desktopKeys) {
        final text = en['${key}Desktop'] as String;
        expect(_touchWord.hasMatch(text), isFalse, reason: '$key: $text');
        expect(text, isNot(en[key]), reason: key);
      }
    });

    testWidgets('subtitles by game id follow the platform', (tester) async {
      Future<String> subtitle(TargetPlatform platform, String id) async {
        late String out;
        await tester.pumpWidget(
          _app(
            Builder(
              builder: (context) {
                out = L10nGameHelpers.getGameSubtitle(context, id);
                return const SizedBox();
              },
            ),
            platform: platform,
          ),
        );
        await tester.pumpAndSettle();
        return out;
      }

      expect(
        await subtitle(TargetPlatform.windows, 'lights_out'),
        startsWith('Click tiles'),
      );
      expect(
        await subtitle(TargetPlatform.android, 'lights_out'),
        startsWith('Tap tiles'),
      );
      expect(
        await subtitle(TargetPlatform.windows, 'schulte_table'),
        startsWith('Click the numbers'),
      );
    });

    testWidgets('game cards take their subtitle from the same place', (
      tester,
    ) async {
      const ids = [
        'lights_out',
        'prime_hunter',
        'divisibility_dash',
        'factor_finder',
        'simon_sequence',
        'schulte_table',
        'word_scramble',
      ];
      for (final platform in [TargetPlatform.windows, TargetPlatform.iOS]) {
        await tester.pumpWidget(
          _app(
            Builder(
              builder: (context) {
                for (final id in ids) {
                  final meta = allGamesMetadata.firstWhere((m) => m.id == id);
                  expect(
                    meta.subtitleGetter(context),
                    L10nGameHelpers.getGameSubtitle(context, id),
                    reason: '$id on $platform',
                  );
                }
                return const SizedBox();
              },
            ),
            platform: platform,
          ),
        );
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a guide shows the keyboard controls on desktop', (
      tester,
    ) async {
      for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
        await tester.pumpWidget(
          _app(
            const GameGuideScreen(
              gameId: 'prime_hunter',
              gameColor: Colors.teal,
            ),
            platform: platform,
          ),
        );
        await tester.pumpAndSettle();
        final bool desktop = platform == TargetPlatform.macOS;
        expect(
          find.textContaining('Press ← if the number is prime'),
          desktop ? findsOneWidget : findsNothing,
        );
        expect(
          find.textContaining('Swipe the card left'),
          desktop ? findsNothing : findsOneWidget,
        );
      }
    });
  });

  group('arrow keys in the swipe games', () {
    testWidgets('Fibonacci Merge moves the right way and says so', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final spy = _SpyFibonacci();
      await tester.pumpWidget(
        _app(
          const FibonacciMergeScreen(),
          overrides: [fibonacciMergeProvider.overrideWith(() => spy)],
        ),
      );
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('USE THE ARROW KEYS OR DRAG TO MERGE'), findsOneWidget);
      final expected = {
        LogicalKeyboardKey.arrowLeft: (-1, 0),
        LogicalKeyboardKey.arrowRight: (1, 0),
        LogicalKeyboardKey.arrowUp: (0, -1),
        LogicalKeyboardKey.keyS: (0, 1),
      };
      for (final e in expected.entries) {
        spy.moves.clear();
        await tester.sendKeyEvent(e.key);
        expect(spy.moves, [e.value], reason: e.key.keyLabel);
      }
    });

    testWidgets('Prime Hunter answers with left and right, not up and down', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final spy = _SpyPrimeHunter();
      await tester.pumpWidget(
        _app(
          const PrimeHunterScreen(),
          overrides: [primeHunterProvider.overrideWith(() => spy)],
        ),
      );
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      expect(spy.answers, [true, false, true]);
    });
  });

  testWidgets('Prime Hunter keeps score and ends on a wrong key', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const PrimeHunterScreen()));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PrimeHunterScreen)),
    );
    PrimeHunterState state() => container.read(primeHunterProvider);
    LogicalKeyboardKey answer({required bool right}) => state().isPrime == right
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowRight;

    expect(state().isLoading, isFalse);
    for (var score = 1; score <= 3; score++) {
      await tester.sendKeyEvent(answer(right: true));
      await tester.pump(const Duration(milliseconds: 300));
      expect(state().score, score);
      expect(state().isGameOver, isFalse);
    }
    await tester.sendKeyEvent(answer(right: false));
    await tester.pump(const Duration(milliseconds: 300));
    expect(state().isGameOver, isTrue);
    expect(state().score, 3);
    await tester.pumpAndSettle();
  });

  group('ArrowKeys', () {
    Widget board(List<(int, int)> moves, {bool excluded = false}) => _app(
      Scaffold(
        body: Column(
          children: [
            const TextField(key: Key('field')),
            Expanded(
              child: ExcludeFocus(
                excluding: excluded,
                child: ArrowKeys(
                  onMove: (dx, dy) => moves.add((dx, dy)),
                  child: const SizedBox.expand(key: Key('board')),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    testWidgets('a held key moves once', (tester) async {
      final moves = <(int, int)>[];
      await tester.pumpWidget(board(moves));
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
      expect(moves, [(0, -1)]);
    });

    testWidgets('a click on the board takes the keys back', (tester) async {
      final moves = <(int, int)>[];
      await tester.pumpWidget(board(moves));
      await tester.pump();
      await tester.tap(find.byKey(const Key('field')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      expect(moves, isEmpty); // the text field has the keys
      await tester.tap(find.byType(ArrowKeys));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      expect(moves, [(-1, 0)]);
    });

    testWidgets('a board that waited under the live card gets the keys', (
      tester,
    ) async {
      final moves = <(int, int)>[];
      await tester.pumpWidget(board(moves, excluded: true));
      await tester.pump();
      // (No key yet: on desktop an arrow key with nothing focused moves focus
      // to the next control, as it should.)
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        isNot('arrow keys'),
      );
      await tester.pumpWidget(board(moves));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(moves, [(1, 0)]);
    });

    testWidgets('but not from a text field that holds focus', (tester) async {
      final moves = <(int, int)>[];
      await tester.pumpWidget(board(moves, excluded: true));
      await tester.pump();
      await tester.tap(find.byKey(const Key('field')));
      await tester.pump();
      await tester.pumpWidget(board(moves));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(moves, isEmpty);
    });
  });
}
