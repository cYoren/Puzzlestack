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

const List<String> _bespokeVisualGames = <String>[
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
];

const List<String> _motifVisualGames = <String>[
  // Grid logic.
  'nurikabe',
  'hitori',
  'heyawake',
  'fillomino',
  'shikaku',
  'tapa',
  'kurodoko',
  'norinori',
  'gokigen_naname',
  'magnets',
  'dominosa',
  'binary_puzzle',
  'crown',
  'kakuro',
  'kenken',
  'kakurasu_sums',
  'abcd',
  'boats',
  'bricks',
  'clusters',
  'crossing',
  'mathrax',
  'rome',
  'salad',
  'seismic',
  'map',
  // Maze.
  'classic_maze',
  'rotating_maze',
  'color_maze_nav',
  'path_finder',
  // Stack, sort and slide.
  'tower_of_london',
  // Shapes.
  'tangram',
  'polyomino_tiling',
  // Spatial letter-search grids.
  'word_search',
  'find_word',
  'word_snake_trail',
];

const List<String> _visualGames = <String>[
  ..._bespokeVisualGames,
  ..._motifVisualGames,
];

const List<String> _nonVisualGames = <String>[
  // Formerly misclassified by the broad preview motif gate.
  'chain_reaction',
  'silent_letter_search',
  'digit_swap_eq',
  'stroop_number_size',
  'fact_binder',
  'narrative_recall',
  'rhythm_master',
  'word_pair_associate_memory',
  'crossword',
  'word_grid_connection',
  // Pure text games.
  'word_scramble',
  'quick_math',
  'vocabulary_builder',
  'cryptogram',
  'word_ladder_step',
];

const List<String> _prunedMismatchedGames = <String>[
  // Motif diagrams that contradicted the game's actual mechanic.
  'game_2048',
  'cube',
  'color_flood',
  'same_game',
  'twiddle',
  'slide_puzzle',
  'hue_sort',
  'yajilin',
  'masyu',
  'laser_link',
  'mirror_maze',
  'tangle_fix',
  'pipes',
  'netslide',
  'ascent',
];

void main() {
  test('visual games are classified by one curated allowlist', () {
    for (final String id in _visualGames) {
      final GameGuide? guide = gameGuides[id];
      expect(guide, isNotNull, reason: 'missing guide for $id');
      expect(
        isVisualGuideGame(id, guide!.category),
        isTrue,
        reason: '$id should render a visual tutorial',
      );
    }

    for (final String id in _nonVisualGames) {
      final GameGuide? guide = gameGuides[id];
      expect(guide, isNotNull, reason: 'missing guide for $id');
      expect(
        isVisualGuideGame(id, guide!.category),
        isFalse,
        reason: '$id should stay text-only',
      );
    }

    for (final String id in _prunedMismatchedGames) {
      final GameGuide? guide = gameGuides[id];
      expect(guide, isNotNull, reason: 'missing guide for $id');
      expect(
        isVisualGuideGame(id, guide!.category),
        isFalse,
        reason: '$id should stay text-only; its motif diagram mismatched play',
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

  testWidgets('every visual allowlist game renders cleanly on all steps', (
    tester,
  ) async {
    _setPhone(tester);
    for (final String id in _visualGames) {
      final GameGuide guide = gameGuides[id]!;
      final List<FlutterErrorDetails> errors = await _captureErrors(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: DesignSystem.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: VisualGuideDiagram(gameId: id, category: guide.category),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byType(VisualGuideDiagram),
          findsOneWidget,
          reason: '$id diagram missing',
        );
        expect(find.text('1. Board'), findsOneWidget, reason: id);
        expect(find.text('2. Move'), findsOneWidget, reason: id);
        expect(find.text('3. Goal'), findsOneWidget, reason: id);

        final List<String> captions = <String>[];
        for (final String label in <String>['1. Board', '2. Move', '3. Goal']) {
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
          final String caption = tester
              .widget<Text>(find.byKey(const ValueKey('visual-guide-caption')))
              .data!;
          expect(caption, isNotEmpty, reason: '$id $label caption');
          captions.add(caption);
        }
        expect(
          captions.toSet().length,
          3,
          reason: '$id should have one distinct caption per step',
        );
      });
      expect(
        errors,
        isEmpty,
        reason:
            '$id reported: '
            '${errors.map((FlutterErrorDetails e) => e.exceptionAsString()).join(' | ')}',
      );
    }
  });

  testWidgets('step pills meet the minimum touch target height', (
    tester,
  ) async {
    _setPhone(tester);
    await _pumpGuide(tester, 'water_sort');

    for (final String label in <String>['1. Board', '2. Move', '3. Goal']) {
      final Size size = tester.getSize(
        find.ancestor(of: find.text(label), matching: find.byType(InkWell)),
      );
      expect(
        size.height,
        greaterThanOrEqualTo(DesignSystem.minTouchTarget),
        reason: '$label pill is ${size.height} high',
      );
    }
  });

  for (final String id in _nonVisualGames) {
    testWidgets('$id stays a clean text guide without a diagram', (
      tester,
    ) async {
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
          reason:
              '$id ${mode.name} reported: '
              '${errors.map((FlutterErrorDetails e) => e.exceptionAsString()).join(' | ')}',
        );
      }
    });
  }
}
