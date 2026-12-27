import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_guides.dart';
import 'package:puzzle/utils/design_system.dart';
import 'package:puzzle/widgets/deck.dart';
import 'package:puzzle/widgets/game_guide_screen.dart';
import 'package:puzzle/widgets/visual_guide_diagram.dart';

void _setPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 720);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _pumpGuide(
  WidgetTester tester,
  String gameId, {
  ThemeMode themeMode = ThemeMode.light,
  bool withPlayButton = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: DesignSystem.lightTheme,
      darkTheme: DesignSystem.darkTheme,
      themeMode: themeMode,
      home: GameGuideScreen(
        gameId: gameId,
        gameColor: DesignSystem.primary,
        withPlayButton: withPlayButton,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<List<FlutterErrorDetails>> _captureErrors(
  Future<void> Function() action,
) async {
  final previous = FlutterError.onError;
  final List<FlutterErrorDetails> captured = <FlutterErrorDetails>[];
  FlutterError.onError = captured.add;
  try {
    await action();
  } finally {
    FlutterError.onError = previous;
  }
  return captured;
}

void main() {
  test('visual games are classified by one shared rule', () {
    const List<String> visualGames = <String>[
      'water_sort',
      'sudoku',
      'nonogram',
      'minesweeper',
      'slitherlink',
      'bridges',
      'akari',
      'tents_and_trees',
      'skyscrapers',
      'futoshiki',
      'galaxies',
      'signpost',
      'inertia',
      'lights_out',
      'pegs',
      'klotski',
      'block_escape',
      'classic_maze',
      'crossword',
      'word_search',
      'find_word',
      'word_grid_connection',
      'word_snake_trail',
    ];
    for (final String id in visualGames) {
      final GameGuide? guide = gameGuides[id];
      expect(guide, isNotNull, reason: 'missing guide for $id');
      expect(
        isVisualGuideGame(id, guide!.category),
        isTrue,
        reason: '$id should render a visual tutorial',
      );
    }

    const List<String> textOnlyGames = <String>[
      'word_scramble',
      'quick_math',
      'vocabulary_builder',
      'cryptogram',
      'word_ladder_step',
    ];
    for (final String id in textOnlyGames) {
      final GameGuide? guide = gameGuides[id];
      expect(guide, isNotNull, reason: 'missing guide for $id');
      expect(
        isVisualGuideGame(id, guide!.category),
        isFalse,
        reason: '$id should stay text-only',
      );
    }
  });

  const List<String> visualCases = <String>[
    'water_sort',
    'sudoku',
    'minesweeper',
    'slitherlink',
    'nonogram',
    'classic_maze',
    'word_search',
  ];
  for (final String id in visualCases) {
    testWidgets('$id renders the interactive visual tutorial', (tester) async {
      _setPhone(tester);
      await _pumpGuide(tester, id);

      expect(find.byType(VisualGuideDiagram), findsOneWidget);
      expect(find.text('1. Board'), findsOneWidget);
      expect(find.text('2. Move'), findsOneWidget);
      expect(find.text('3. Goal'), findsOneWidget);

      String caption() => tester
          .widget<Text>(find.byKey(const ValueKey('visual-guide-caption')))
          .data!;

      final String first = caption();
      expect(first, isNotEmpty);

      await tester.tap(find.text('2. Move'));
      await tester.pumpAndSettle();
      final String second = caption();
      expect(second, isNot(first));

      await tester.tap(find.text('3. Goal'));
      await tester.pumpAndSettle();
      final String third = caption();
      expect(third, isNot(second));
      expect(third, isNot(first));

      await tester.tap(find.text('1. Board'));
      await tester.pumpAndSettle();
      expect(caption(), first);
      expect(tester.takeException(), isNull);
    });
  }

  const List<String> textOnlyCases = <String>[
    'word_scramble',
    'quick_math',
    'vocabulary_builder',
    'cryptogram',
  ];
  for (final String id in textOnlyCases) {
    testWidgets('$id stays a clean text guide', (tester) async {
      _setPhone(tester);
      await _pumpGuide(tester, id);

      expect(find.byType(VisualGuideDiagram), findsNothing);
      final GameGuide guide = gameGuides[id]!;
      expect(find.text(guide.objective), findsOneWidget);
      expect(find.text(guide.controls), findsOneWidget);
      expect(find.text(guide.walkthrough.first), findsOneWidget);
      expect(find.text('SOLVING GUIDE & IMPORTANT TIPS'), findsNothing);
      expect(find.byType(DeckCard), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  for (final ThemeMode mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    testWidgets('320dp ${mode.name} guide renders with zero overflow', (
      tester,
    ) async {
      _setPhone(tester);
      const List<String> cases = <String>[
        'water_sort',
        'sudoku',
        'classic_maze',
        'word_search',
        'word_scramble',
        'quick_math',
      ];
      for (final String id in cases) {
        final List<FlutterErrorDetails> errors = await _captureErrors(
          () => _pumpGuide(
            tester,
            id,
            themeMode: mode,
            withPlayButton: id == 'water_sort' || id == 'word_scramble',
          ),
        );
        expect(
          errors,
          isEmpty,
          reason: '$id ${mode.name} reported: '
              '${errors.map((FlutterErrorDetails e) => e.exceptionAsString()).join(' | ')}',
        );
      }
    });
  }
}
