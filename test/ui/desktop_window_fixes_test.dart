import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/repositories/user_repository.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/feed/feed_screen.dart';
import 'package:puzzle/ui/features/feed/feed_session.dart';
import 'package:puzzle/ui/core/board/puzzle_board_view.dart';
import 'package:puzzle/ui/core/juice/game_scaffold.dart';
import 'package:puzzle/ui/features/games/find_word/find_word_engine.dart';
import 'package:puzzle/ui/features/games/find_word/find_word_metadata.dart';
import 'package:puzzle/ui/features/games/game_2048/game_2048_provider.dart';
import 'package:puzzle/ui/features/games/game_2048/game_2048_screen.dart';
import 'package:puzzle/ui/features/games/lights_out/lights_out_screen.dart';
import 'package:puzzle/ui/features/games/sudoku/sudoku_screen.dart';
import 'package:puzzle/ui/features/games/word_scramble/word_scramble_metadata.dart';
import 'package:puzzle/ui/features/games/word_scramble/word_scramble_screen.dart';
import 'package:puzzle/utils/design_system.dart';

/// Fixes for playing on a desktop window (the Microsoft Store build): boards that
/// fit a short window, a Find Word card that states the real number of tries,
/// and instructions that say click and arrow keys where there is no touch.
class _FakeRepository extends UserRepository {
  @override
  UserData getUserData() => UserData.initial();

  @override
  Future<void> saveUserData(UserData data) async {}
}

Widget _app(
  Widget child, {
  TargetPlatform? platform,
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

void _window(WidgetTester tester, double width, double height) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Records the moves the screen asks for, so a test can check direction.
class _SpyNotifier extends Game2048Notifier {
  final List<(int, int)> moves = [];

  @override
  void move(int dx, int dy) => moves.add((dx, dy));
}

final Finder _board = find.byWidgetPredicate((w) => w is PuzzleBoardView);

void main() {
  group('boards fit a short desktop window', () {
    tearDown(() {
      while (FeedSession.current != null) {
        FeedSession.deactivate(FeedSession.current!);
      }
    });

    final screens = <String, Widget Function()>{
      'Lights Out': () => const LightsOutScreen(),
      'Sudoku': () => const SudokuScreen(),
    };
    // In the deal a puzzle lives inside a card with its own header and footer,
    // so its body is far shorter than the window: about 560x480 in a 1280x720
    // window, where the live build overflowed.
    const cards = <String, Size>{
      'deal card in a 1280x720 window': Size(560, 480),
      'deal card in a 1024x600 window': Size(520, 380),
      'deal card on a 360x720 phone': Size(360, 520),
    };
    const windows = <String, Size>{
      'full screen 1280x720 window': Size(1280, 720),
      'full screen 360x720 phone': Size(360, 720),
    };

    Future<void> pumpUntilBoard(WidgetTester tester, Widget app) async {
      await tester.pumpWidget(app);
      // Sudoku builds its puzzle in an isolate (compute): let real time pass.
      for (var i = 0; i < 50 && _board.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }
      await _settle(tester);
    }

    void expectBoardInside(WidgetTester tester, Rect area) {
      expect(tester.takeException(), isNull);
      expect(_board, findsOneWidget);
      final rect = tester.getRect(_board);
      expect(rect.top, greaterThanOrEqualTo(area.top));
      expect(rect.left, greaterThanOrEqualTo(area.left - 0.5));
      expect(rect.bottom, lessThanOrEqualTo(area.bottom + 0.5));
      expect(rect.right, lessThanOrEqualTo(area.right + 0.5));
      // Still a usable board, not a postage stamp.
      expect(rect.width, greaterThanOrEqualTo(220));
    }

    for (final screen in screens.entries) {
      for (final card in cards.entries) {
        testWidgets('${screen.key} in a ${card.key}', (tester) async {
          _window(tester, 1280, 900);
          FeedSession.activate(
            FeedSession(
              next: () {},
              restart: () {},
              close: () {},
              isRoute: false,
              seedFor: (_) => 12345,
            ),
          );
          final key = GlobalKey();
          await pumpUntilBoard(
            tester,
            _app(
              Center(
                child: SizedBox.fromSize(
                  key: key,
                  size: card.value,
                  child: screen.value(),
                ),
              ),
            ),
          );
          expectBoardInside(tester, tester.getRect(find.byKey(key)));
        });
      }
      for (final window in windows.entries) {
        testWidgets('${screen.key} at ${window.key}', (tester) async {
          _window(tester, window.value.width, window.value.height);
          await pumpUntilBoard(tester, _app(screen.value()));
          expectBoardInside(tester, Offset.zero & window.value);
        });
      }
    }
  });

  testWidgets('Find Word card states the tries the board gives', (
    tester,
  ) async {
    late String subtitle;
    late AppLocalizations l10n;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) {
            l10n = AppLocalizations.of(context)!;
            subtitle = findWordMetadata.subtitleGetter(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(FindWordEngine.maxTries, 6);
    expect(
      subtitle,
      l10n.findWordSubtitle(FindWordEngine.maxTries, FindWordEngine.wordLength),
    );
    expect(subtitle, contains('6'));
  });

  group('instructions follow the input', () {
    Future<String> scrambleSubtitle(
      WidgetTester tester,
      TargetPlatform platform,
    ) async {
      late String subtitle;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) {
              subtitle = wordScrambleMetadata.subtitleGetter(context);
              return const SizedBox();
            },
          ),
          platform: platform,
        ),
      );
      return subtitle;
    }

    testWidgets('Word Scramble says click on Windows', (tester) async {
      expect(
        await scrambleSubtitle(tester, TargetPlatform.windows),
        startsWith('Click'),
      );
    });

    testWidgets('Word Scramble says tap on a phone', (tester) async {
      expect(
        await scrambleSubtitle(tester, TargetPlatform.android),
        startsWith('Tap'),
      );
    });

    testWidgets('2048 names the arrow keys on Windows', (tester) async {
      _window(tester, 1280, 720);
      await tester.pumpWidget(
        _app(const Game2048Screen(), platform: TargetPlatform.windows),
      );
      await _settle(tester);
      expect(find.text('USE THE ARROW KEYS OR DRAG TO MERGE'), findsOneWidget);
      expect(find.text('SWIPE IN ANY DIRECTION TO MERGE'), findsNothing);
    });

    testWidgets('2048 keeps the swipe wording on a phone', (tester) async {
      _window(tester, 360, 720);
      await tester.pumpWidget(
        _app(const Game2048Screen(), platform: TargetPlatform.android),
      );
      await _settle(tester);
      expect(find.text('SWIPE IN ANY DIRECTION TO MERGE'), findsOneWidget);
    });

    testWidgets(
      '2048 moves the right way for arrows and WASD, once per press',
      (tester) async {
        _window(tester, 1280, 720);
        final spy = _SpyNotifier();
        await tester.pumpWidget(
          _app(
            const Game2048Screen(),
            platform: TargetPlatform.windows,
            overrides: [game2048Provider.overrideWith(() => spy)],
          ),
        );
        await _settle(tester);
        final expected = <LogicalKeyboardKey, (int, int)>{
          LogicalKeyboardKey.arrowLeft: (-1, 0),
          LogicalKeyboardKey.arrowRight: (1, 0),
          LogicalKeyboardKey.arrowUp: (0, -1),
          LogicalKeyboardKey.arrowDown: (0, 1),
          LogicalKeyboardKey.keyA: (-1, 0),
          LogicalKeyboardKey.keyD: (1, 0),
          LogicalKeyboardKey.keyW: (0, -1),
          LogicalKeyboardKey.keyS: (0, 1),
        };
        for (final entry in expected.entries) {
          spy.moves.clear();
          await tester.sendKeyEvent(entry.key);
          expect(spy.moves, [entry.value], reason: '${entry.key.keyLabel}');
        }
        // Holding a key moves once, not at the keyboard's repeat rate.
        spy.moves.clear();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
        expect(spy.moves, [(-1, 0)]);
      },
    );

    testWidgets('2048 takes the keys back when the board is clicked', (
      tester,
    ) async {
      _window(tester, 1280, 720);
      final spy = _SpyNotifier();
      final elsewhere = FocusNode();
      addTearDown(elsewhere.dispose);
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              Focus(focusNode: elsewhere, child: const SizedBox(height: 10)),
              const Expanded(child: Game2048Screen()),
            ],
          ),
          platform: TargetPlatform.windows,
          overrides: [game2048Provider.overrideWith(() => spy)],
        ),
      );
      await _settle(tester);
      elsewhere.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      expect(spy.moves, isEmpty);
      await tester.tapAt(tester.getCenter(find.byType(Game2048Screen)));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      expect(spy.moves, [(0, -1)]);
    });

    testWidgets('Word Scramble screen header says click on Windows', (
      tester,
    ) async {
      _window(tester, 1280, 720);
      await tester.pumpWidget(
        _app(const WordScrambleScreen(), platform: TargetPlatform.windows),
      );
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      // The screen hands its subtitle to the scaffold's guide button.
      expect(
        tester.widget<GameScaffold>(find.byType(GameScaffold)).subtitle,
        'Click the letters to unscramble the hidden word!',
      );
    });
  });

  test('a word card in the Word room names the room once', () {
    expect(feedCardLabel('word', 'Word'), 'WORD');
    expect(feedCardLabel('think', 'Logic'), 'THINK \u00b7 LOGIC');
  });
}
