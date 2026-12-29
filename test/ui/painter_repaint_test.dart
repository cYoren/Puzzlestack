import 'dart:math' as math;

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/ui/features/games/binary_scale_balance/binary_scale_balance_screen.dart';
import 'package:puzzle/ui/features/games/cross_section_slice/cross_section_slice_engine.dart';
import 'package:puzzle/ui/features/games/cross_section_slice/cross_section_slice_screen.dart';
import 'package:puzzle/ui/features/games/focus_tunnel/focus_tunnel_screen.dart';
import 'package:puzzle/ui/features/games/fraction_match/fraction_match_screen.dart';
import 'package:puzzle/ui/features/games/fraction_matcher/fraction_matcher_screen.dart';
import 'package:puzzle/ui/features/games/fractional_pizza/fractional_pizza_screen.dart';
import 'package:puzzle/ui/features/games/graph_coordinate_plot/graph_coordinate_plot_screen.dart';
import 'package:puzzle/ui/features/games/laser_link/laser_link_screen.dart'
    as laser;
import 'package:puzzle/ui/features/games/mirror_tracing/mirror_tracing_screen.dart';
import 'package:puzzle/ui/features/games/modulo_path/modulo_path_screen.dart'
    as modulo;
import 'package:puzzle/ui/features/games/multiple_object_tracking/multiple_object_tracking_engine.dart';
import 'package:puzzle/ui/features/games/multiple_object_tracking/multiple_object_tracking_provider.dart';
import 'package:puzzle/ui/features/games/multiple_object_tracking/multiple_object_tracking_screen.dart';
import 'package:puzzle/ui/features/games/negative_space_detection/negative_space_detection_engine.dart';
import 'package:puzzle/ui/features/games/negative_space_detection/negative_space_detection_screen.dart';
import 'package:puzzle/ui/features/games/paper_folding/paper_folding_engine.dart';
import 'package:puzzle/ui/features/games/paper_folding/paper_folding_screen.dart';
import 'package:puzzle/ui/features/games/pipes/pipes_provider.dart';
import 'package:puzzle/ui/features/games/pipes/pipes_screen.dart';
import 'package:puzzle/ui/features/games/pipes/pipes_engine.dart' as pipes;
import 'package:puzzle/ui/features/games/prime_factor_trees/prime_factor_trees_engine.dart';
import 'package:puzzle/ui/features/games/prime_factor_trees/prime_factor_trees_screen.dart';
import 'package:puzzle/ui/features/games/silhouette_match/silhouette_match_engine.dart';
import 'package:puzzle/ui/features/games/silhouette_match/silhouette_match_screen.dart';
import 'package:puzzle/ui/features/games/tangle_fix/tangle_fix_engine.dart';
import 'package:puzzle/ui/features/games/tangle_fix/tangle_fix_screen.dart';
import 'package:puzzle/ui/features/games/vektor_vector/vektor_vector_screen.dart';

Future<BuildContext> _themedContext(
  WidgetTester tester,
  ThemeData theme,
) async {
  late BuildContext captured;
  await tester.pumpWidget(
    Theme(
      data: theme,
      child: Builder(
        builder: (context) {
          captured = context;
          return const SizedBox();
        },
      ),
    ),
  );
  return captured;
}

void main() {
  test('ScalePainter repaints only when weight or theme changes', () {
    final ScalePainter base = ScalePainter(
      targetWeight: 5,
      currentWeight: 3,
      isDark: false,
    );
    expect(
      base.shouldRepaint(
        ScalePainter(targetWeight: 5, currentWeight: 3, isDark: false),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        ScalePainter(targetWeight: 5, currentWeight: 4, isDark: false),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        ScalePainter(targetWeight: 6, currentWeight: 3, isDark: false),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        ScalePainter(targetWeight: 5, currentWeight: 3, isDark: true),
      ),
      isTrue,
    );
  });

  test('SolidPainter compares solid, cut and theme', () {
    final ThemeData light = ThemeData.light();
    final SolidPainter base = SolidPainter(
      solid: SolidType.sphere,
      orientation: CutOrientation.horizontal,
      theme: light,
    );
    expect(
      base.shouldRepaint(
        SolidPainter(
          solid: SolidType.sphere,
          orientation: CutOrientation.horizontal,
          theme: light,
        ),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        SolidPainter(
          solid: SolidType.cube,
          orientation: CutOrientation.horizontal,
          theme: light,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        SolidPainter(
          solid: SolidType.sphere,
          orientation: CutOrientation.vertical,
          theme: light,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        SolidPainter(
          solid: SolidType.sphere,
          orientation: CutOrientation.horizontal,
          theme: ThemeData.dark(),
        ),
      ),
      isTrue,
    );
  });

  test('TunnelBackgroundPainter compares progress and theme', () {
    final TunnelBackgroundPainter base = TunnelBackgroundPainter(
      value: 1,
      isDark: false,
    );
    expect(
      base.shouldRepaint(TunnelBackgroundPainter(value: 1, isDark: false)),
      isFalse,
    );
    expect(
      base.shouldRepaint(TunnelBackgroundPainter(value: 2, isDark: false)),
      isTrue,
    );
    expect(
      base.shouldRepaint(TunnelBackgroundPainter(value: 1, isDark: true)),
      isTrue,
    );
  });

  test('PieChartPainter compares slices, fill and colors', () {
    final PieChartPainter base = PieChartPainter(
      slices: 4,
      filled: 2,
      filledColor: Colors.green,
      strokeColor: Colors.black,
    );
    expect(
      base.shouldRepaint(
        PieChartPainter(
          slices: 4,
          filled: 2,
          filledColor: Colors.green,
          strokeColor: Colors.black,
        ),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        PieChartPainter(
          slices: 4,
          filled: 3,
          filledColor: Colors.green,
          strokeColor: Colors.black,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        PieChartPainter(
          slices: 6,
          filled: 2,
          filledColor: Colors.green,
          strokeColor: Colors.black,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        PieChartPainter(
          slices: 4,
          filled: 2,
          filledColor: Colors.red,
          strokeColor: Colors.black,
        ),
      ),
      isTrue,
    );
  });

  test('PizzaPainter snapshots the mutable slice set', () {
    final Set<int> selected = <int>{0};
    final PizzaPainter base = PizzaPainter(
      totalSlices: 8,
      selectedSlices: selected,
      isDark: false,
    );
    selected.add(1);
    final PizzaPainter changed = PizzaPainter(
      totalSlices: 8,
      selectedSlices: selected,
      isDark: false,
    );
    expect(base.shouldRepaint(changed), isTrue);
    expect(
      changed.shouldRepaint(
        PizzaPainter(
          totalSlices: 8,
          selectedSlices: <int>{0, 1},
          isDark: false,
        ),
      ),
      isFalse,
    );
    expect(
      changed.shouldRepaint(
        PizzaPainter(
          totalSlices: 6,
          selectedSlices: <int>{0, 1},
          isDark: false,
        ),
      ),
      isTrue,
    );
  });

  test('GraphPainter compares selected point and theme', () {
    final GraphPainter base = GraphPainter(
      selectedPoint: const math.Point<int>(1, 2),
      isDark: false,
    );
    expect(
      base.shouldRepaint(
        GraphPainter(selectedPoint: const math.Point<int>(1, 2), isDark: false),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        GraphPainter(selectedPoint: const math.Point<int>(1, 3), isDark: false),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        GraphPainter(selectedPoint: const math.Point<int>(1, 2), isDark: true),
      ),
      isTrue,
    );
  });

  test('modulo PathPainter snapshots the mutable path list', () {
    final List<math.Point<int>> path = <math.Point<int>>[
      const math.Point<int>(0, 0),
    ];
    final modulo.PathPainter base = modulo.PathPainter(
      path: path,
      cellSize: 32,
      color: Colors.blue,
    );
    path.add(const math.Point<int>(1, 0));
    final modulo.PathPainter changed = modulo.PathPainter(
      path: path,
      cellSize: 32,
      color: Colors.blue,
    );
    expect(base.shouldRepaint(changed), isTrue);
    expect(
      changed.shouldRepaint(
        modulo.PathPainter(path: path, cellSize: 32, color: Colors.blue),
      ),
      isFalse,
    );
    expect(
      changed.shouldRepaint(
        modulo.PathPainter(path: path, cellSize: 40, color: Colors.blue),
      ),
      isTrue,
    );
  });

  test('PipesPainter compares state, colors and paths', () {
    final pipes.PipesLevel level = pipes.PipesLevel(
      size: 4,
      pairs: <List<pipes.Point>>[
        <pipes.Point>[const pipes.Point(0, 0), const pipes.Point(3, 0)],
        <pipes.Point>[const pipes.Point(0, 1), const pipes.Point(3, 1)],
      ],
    );
    final PipesState state = PipesState(
      level: level,
      paths: <List<pipes.Point>>[
        <pipes.Point>[const pipes.Point(0, 0)],
        <pipes.Point>[],
      ],
    );
    final PipesPainter base = PipesPainter(
      state: state,
      cellSize: 40,
      pipeColors: <Color>[Colors.red, Colors.blue],
      gridColor: Colors.grey,
    );
    expect(
      base.shouldRepaint(
        PipesPainter(
          state: state,
          cellSize: 40,
          pipeColors: <Color>[Colors.red, Colors.blue],
          gridColor: Colors.grey,
        ),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        PipesPainter(
          state: state.copyWith(activeColorIndex: 1),
          cellSize: 40,
          pipeColors: <Color>[Colors.red, Colors.blue],
          gridColor: Colors.grey,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        PipesPainter(
          state: PipesState(
            level: level,
            paths: <List<pipes.Point>>[
              <pipes.Point>[const pipes.Point(0, 0), const pipes.Point(1, 0)],
              <pipes.Point>[],
            ],
          ),
          cellSize: 40,
          pipeColors: <Color>[Colors.red, Colors.blue],
          gridColor: Colors.grey,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        PipesPainter(
          state: state,
          cellSize: 40,
          pipeColors: <Color>[Colors.red, Colors.green],
          gridColor: Colors.grey,
        ),
      ),
      isTrue,
    );
  });

  test('TreeConnectorPainter notices mutable node visibility', () {
    final Map<int, FactorNode> nodes = <int, FactorNode>{
      1: FactorNode(
        index: 1,
        value: 12,
        isPrime: false,
        isSolved: true,
        isVisible: true,
      ),
      2: FactorNode(index: 2, value: 0, isPrime: false, isVisible: true),
    };
    final TreeConnectorPainter base = TreeConnectorPainter(nodes);
    expect(base.shouldRepaint(TreeConnectorPainter(nodes)), isFalse);
    nodes[2]!.isVisible = false;
    expect(base.shouldRepaint(TreeConnectorPainter(nodes)), isTrue);
  });

  test('TanglePainter compares nodes, edges, sets and colors', () {
    final List<TangleNode> nodes = <TangleNode>[
      TangleNode(id: 'a', position: const Offset(10, 10)),
      TangleNode(id: 'b', position: const Offset(40, 40)),
    ];
    final List<TangleEdge> edges = <TangleEdge>[TangleEdge('a', 'b')];
    final TanglePainter base = TanglePainter(
      nodes: nodes,
      edges: edges,
      intersectingEdgeIndices: const <int>{},
      isSolved: false,
      onSurfaceColor: Colors.black,
      primaryColor: Colors.blue,
    );
    expect(
      base.shouldRepaint(
        TanglePainter(
          nodes: nodes,
          edges: edges,
          intersectingEdgeIndices: const <int>{},
          isSolved: false,
          onSurfaceColor: Colors.black,
          primaryColor: Colors.blue,
        ),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        TanglePainter(
          nodes: <TangleNode>[
            TangleNode(id: 'a', position: const Offset(10, 10)),
            TangleNode(id: 'b', position: const Offset(50, 40)),
          ],
          edges: edges,
          intersectingEdgeIndices: const <int>{},
          isSolved: false,
          onSurfaceColor: Colors.black,
          primaryColor: Colors.blue,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        TanglePainter(
          nodes: nodes,
          edges: edges,
          intersectingEdgeIndices: const <int>{0},
          isSolved: false,
          onSurfaceColor: Colors.black,
          primaryColor: Colors.blue,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        TanglePainter(
          nodes: nodes,
          edges: edges,
          intersectingEdgeIndices: const <int>{},
          draggingNodeId: 'a',
          isSolved: false,
          onSurfaceColor: Colors.black,
          primaryColor: Colors.blue,
        ),
      ),
      isTrue,
    );
  });

  test('SilhouettePainter compares cubes and drawing flags', () {
    final List<ProjectedCube> cubes = <ProjectedCube>[
      ProjectedCube(
        vertices: const <Offset>[Offset.zero],
        edges: const <List<int>>[],
        faces: const <List<int>>[],
      ),
    ];
    final SilhouettePainter base = SilhouettePainter(
      cubes,
      onSurfaceColor: Colors.black,
      primaryColor: Colors.blue,
      isWireframe: true,
    );
    expect(
      base.shouldRepaint(
        SilhouettePainter(
          cubes,
          onSurfaceColor: Colors.black,
          primaryColor: Colors.blue,
          isWireframe: true,
        ),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        SilhouettePainter(
          cubes,
          onSurfaceColor: Colors.black,
          primaryColor: Colors.blue,
          isWireframe: false,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        SilhouettePainter(
          <ProjectedCube>[...cubes],
          onSurfaceColor: Colors.black,
          primaryColor: Colors.blue,
          isWireframe: true,
        ),
      ),
      isTrue,
    );
  });

  test('VectorGridPainter compares vector, scales, target and theme', () {
    final VectorGridPainter base = VectorGridPainter(
      u: const math.Point<int>(1, 0),
      v: const math.Point<int>(0, 1),
      scaleA: 2,
      scaleB: 3,
      target: const math.Point<int>(5, 5),
      isDark: false,
    );
    expect(
      base.shouldRepaint(
        VectorGridPainter(
          u: const math.Point<int>(1, 0),
          v: const math.Point<int>(0, 1),
          scaleA: 2,
          scaleB: 3,
          target: const math.Point<int>(5, 5),
          isDark: false,
        ),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        VectorGridPainter(
          u: const math.Point<int>(1, 0),
          v: const math.Point<int>(0, 1),
          scaleA: 2,
          scaleB: 4,
          target: const math.Point<int>(5, 5),
          isDark: false,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        VectorGridPainter(
          u: const math.Point<int>(1, 0),
          v: const math.Point<int>(0, 1),
          scaleA: 2,
          scaleB: 3,
          target: const math.Point<int>(6, 5),
          isDark: false,
        ),
      ),
      isTrue,
    );
  });

  test('FoldStepPainter and PunchStepPainter compare fold steps', () {
    final List<FoldType> folds = <FoldType>[
      FoldType.vertical,
      FoldType.horizontal,
    ];
    final ThemeData theme = ThemeData.light();
    final FoldStepPainter step = FoldStepPainter(folds, 1, theme.colorScheme);
    expect(
      step.shouldRepaint(FoldStepPainter(folds, 1, theme.colorScheme)),
      isFalse,
    );
    expect(
      step.shouldRepaint(FoldStepPainter(folds, 2, theme.colorScheme)),
      isTrue,
    );
    expect(
      step.shouldRepaint(
        FoldStepPainter(
          <FoldType>[FoldType.diagonal, FoldType.horizontal],
          1,
          theme.colorScheme,
        ),
      ),
      isTrue,
    );

    final PunchStepPainter punch = PunchStepPainter(
      folds,
      const math.Point<int>(1, 1),
      theme.colorScheme,
    );
    expect(
      punch.shouldRepaint(
        PunchStepPainter(folds, const math.Point<int>(1, 1), theme.colorScheme),
      ),
      isFalse,
    );
    expect(
      punch.shouldRepaint(
        PunchStepPainter(folds, const math.Point<int>(2, 1), theme.colorScheme),
      ),
      isTrue,
    );
  });

  test('negative space painters compare shape, color and fill', () {
    final ShapePainter shape = ShapePainter(
      NegativeSpaceShape.star,
      color: Colors.blue,
    );
    expect(
      shape.shouldRepaint(
        ShapePainter(NegativeSpaceShape.star, color: Colors.blue),
      ),
      isFalse,
    );
    expect(
      shape.shouldRepaint(
        ShapePainter(NegativeSpaceShape.heart, color: Colors.blue),
      ),
      isTrue,
    );
    expect(
      shape.shouldRepaint(
        ShapePainter(NegativeSpaceShape.star, color: Colors.blue, fill: false),
      ),
      isTrue,
    );
    final NegativeSpacePainter cutout = NegativeSpacePainter(
      NegativeSpaceShape.star,
      color: Colors.blue,
    );
    expect(
      cutout.shouldRepaint(
        NegativeSpacePainter(NegativeSpaceShape.star, color: Colors.blue),
      ),
      isFalse,
    );
    expect(
      cutout.shouldRepaint(
        NegativeSpacePainter(NegativeSpaceShape.moon, color: Colors.blue),
      ),
      isTrue,
    );
  });

  test('laser PathPainter compares path and grid size', () {
    final IList<math.Point<int>> path = IList<math.Point<int>>([
      const math.Point<int>(0, 0),
      const math.Point<int>(1, 0),
    ]);
    final laser.PathPainter base = laser.PathPainter(path, 6);
    expect(base.shouldRepaint(laser.PathPainter(IList(path), 6)), isFalse);
    expect(base.shouldRepaint(laser.PathPainter(IList(path), 7)), isTrue);
    expect(
      base.shouldRepaint(
        laser.PathPainter(
          IList<math.Point<int>>([
            const math.Point<int>(0, 0),
            const math.Point<int>(2, 0),
          ]),
          6,
        ),
      ),
      isTrue,
    );
  });

  testWidgets('FractionPainter compares fraction and theme', (tester) async {
    final BuildContext light = await _themedContext(tester, ThemeData.light());
    final FractionPainter base = FractionPainter(light, 1, 2);
    expect(base.shouldRepaint(FractionPainter(light, 1, 2)), isFalse);
    expect(base.shouldRepaint(FractionPainter(light, 2, 2)), isTrue);
    expect(base.shouldRepaint(FractionPainter(light, 1, 4)), isTrue);

    final BuildContext dark = await _themedContext(tester, ThemeData.dark());
    expect(base.shouldRepaint(FractionPainter(dark, 1, 2)), isTrue);
  });

  testWidgets('MirrorTracingPainter compares trace inputs and theme', (
    tester,
  ) async {
    final BuildContext light = await _themedContext(tester, ThemeData.light());
    final List<Offset> target = <Offset>[
      const Offset(0, 0),
      const Offset(10, 0),
    ];
    final List<Offset> trace = <Offset>[const Offset(1, 1)];
    final List<bool> visited = <bool>[false, false];
    final MirrorTracingPainter base = MirrorTracingPainter(
      targetPath: target,
      userTrace: trace,
      currentTouch: null,
      canvasSize: const Size(100, 100),
      segmentsVisited: visited,
      activeSegmentIndex: 0,
      context: light,
    );
    expect(
      base.shouldRepaint(
        MirrorTracingPainter(
          targetPath: target,
          userTrace: trace,
          currentTouch: null,
          canvasSize: const Size(100, 100),
          segmentsVisited: visited,
          activeSegmentIndex: 0,
          context: light,
        ),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        MirrorTracingPainter(
          targetPath: target,
          userTrace: trace,
          currentTouch: const Offset(5, 5),
          canvasSize: const Size(100, 100),
          segmentsVisited: visited,
          activeSegmentIndex: 0,
          context: light,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        MirrorTracingPainter(
          targetPath: target,
          userTrace: <Offset>[const Offset(1, 1), const Offset(2, 2)],
          currentTouch: null,
          canvasSize: const Size(100, 100),
          segmentsVisited: visited,
          activeSegmentIndex: 0,
          context: light,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        MirrorTracingPainter(
          targetPath: target,
          userTrace: trace,
          currentTouch: null,
          canvasSize: const Size(100, 100),
          segmentsVisited: <bool>[true, false],
          activeSegmentIndex: 0,
          context: light,
        ),
      ),
      isTrue,
    );

    final BuildContext dark = await _themedContext(tester, ThemeData.dark());
    expect(
      base.shouldRepaint(
        MirrorTracingPainter(
          targetPath: target,
          userTrace: trace,
          currentTouch: null,
          canvasSize: const Size(100, 100),
          segmentsVisited: visited,
          activeSegmentIndex: 0,
          context: dark,
        ),
      ),
      isTrue,
    );
  });

  testWidgets('MOTPainter compares ball state and theme', (tester) async {
    final BuildContext light = await _themedContext(tester, ThemeData.light());
    final Ball ball = Ball(
      id: 0,
      position: const Offset(1, 1),
      velocity: Offset.zero,
      isTarget: true,
    );
    final MOTState state = MOTState(
      balls: <Ball>[ball],
      phase: MOTPhase.highlight,
      isLoading: false,
    );
    final MOTPainter base = MOTPainter(state, light);
    expect(
      base.shouldRepaint(
        MOTPainter(
          MOTState(
            balls: <Ball>[ball],
            phase: MOTPhase.highlight,
            isLoading: false,
          ),
          light,
        ),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        MOTPainter(
          MOTState(
            balls: <Ball>[ball.copyWith(position: const Offset(2, 2))],
            phase: MOTPhase.highlight,
            isLoading: false,
          ),
          light,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        MOTPainter(
          MOTState(
            balls: <Ball>[ball],
            phase: MOTPhase.moving,
            isLoading: false,
          ),
          light,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        MOTPainter(
          MOTState(
            balls: <Ball>[ball.copyWith(isSelected: true)],
            phase: MOTPhase.selection,
            isLoading: false,
          ),
          light,
        ),
      ),
      isTrue,
    );

    final BuildContext dark = await _themedContext(tester, ThemeData.dark());
    expect(
      base.shouldRepaint(
        MOTPainter(
          MOTState(
            balls: <Ball>[ball],
            phase: MOTPhase.highlight,
            isLoading: false,
          ),
          dark,
        ),
      ),
      isTrue,
    );
  });
}
