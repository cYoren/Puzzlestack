import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/core/preview/game_preview.dart';
import '../utils/design_system.dart';
import 'deck.dart';

/// Visual games get a three-step picture lesson above their written guide.
///
/// One rule decides what is visual, using the same motif mapping the deck
/// already uses for tiles. Word and number games that are pure text stay
/// text-only; board games and spatial word boards get a diagram.
const Set<String> _spatialWordGames = <String>{
  'crossword',
  'word_search',
  'find_word',
  'word_grid_connection',
  'word_snake_trail',
};

bool isVisualGuideGame(String gameId, String category) {
  final String id = gameId.toLowerCase();
  final GamePreviewKind kind = previewKindFor(id, category);
  switch (kind) {
    case GamePreviewKind.letters:
    case GamePreviewKind.numbers:
    case GamePreviewKind.clock:
      return false;
    case GamePreviewKind.word:
      return _spatialWordGames.contains(id);
    case GamePreviewKind.grid:
    case GamePreviewKind.maze:
    case GamePreviewKind.ball:
    case GamePreviewKind.path:
    case GamePreviewKind.arrows:
    case GamePreviewKind.bars:
    case GamePreviewKind.stack:
    case GamePreviewKind.shapes:
    case GamePreviewKind.dots:
    case GamePreviewKind.cards:
    case GamePreviewKind.target:
      return true;
  }
}

const List<String> _stepNames = <String>['Board', 'Move', 'Goal'];

const Map<String, List<String>> _bespokeCaptions = <String, List<String>>{
  'water_sort': <String>[
    'Tap a tube to pick up its top colour.',
    'Pour it onto a matching colour or an empty tube.',
    'Keep pouring until each tube holds one colour.',
  ],
  'sudoku': <String>[
    'Each row, column and box needs 1 to 9 once.',
    'Tap a cell and pick the digit that fits.',
    'Fill every cell with no repeats in any line.',
  ],
  'nonogram': <String>[
    'Row and column numbers give runs of filled cells.',
    'Tap to fill a cell; long-press to mark it empty.',
    'Fill the grid to reveal the hidden picture.',
  ],
  'minesweeper': <String>[
    'Numbers count mines in the eight cells around them.',
    'Tap a safe tile to reveal; long-press to flag a mine.',
    'Clear every safe tile without opening a mine.',
  ],
  'slitherlink': <String>[
    'Each number says how many of its four edges are drawn.',
    'Tap between dots to draw or erase a loop edge.',
    'Close one single loop that satisfies every number.',
  ],
  'bridges': <String>[
    'Each island needs exactly its number of bridges.',
    'Tap two islands in a row or column to link them.',
    'Connect every island into one network with no crossings.',
  ],
  'akari': <String>[
    'Numbered walls need that many bulbs beside them.',
    'A bulb lights its row and column until a wall.',
    'Light every white cell with no two bulbs in sight.',
  ],
  'tents_and_trees': <String>[
    'Each tree gets one tent beside it, and tents never touch.',
    'Tap a cell beside a tree to pitch its tent.',
    'Match every tree and every row and column count.',
  ],
  'skyscrapers': <String>[
    'Edge numbers count the towers you can see from there.',
    'Taller towers hide shorter ones behind them.',
    'Fill each row and column 1 to N without repeats.',
  ],
  'futoshiki': <String>[
    'Fill each row and column with unique numbers.',
    'The < and > signs between cells must stay true.',
    'Finish the grid with every sign and row correct.',
  ],
  'galaxies': <String>[
    'Split the board into regions, one around each dot.',
    'Tap a cell; its mirror image about the dot paints too.',
    'Every region stays symmetric and holds one dot.',
  ],
  'signpost': <String>[
    'Each cell points to the cell holding the next number.',
    "Follow a cell's arrow to link it to its successor.",
    'Run one chain from 1 to the last number.',
  ],
  'inertia': <String>[
    'Collect every gem without touching a mine.',
    'Move in a line; the ball slides until a wall stops it.',
    'Plan each stop to collect every gem safely.',
  ],
  'lights_out': <String>[
    'Clear the lit tiles by toggling them off.',
    'A tap flips a tile and its four neighbours.',
    'Turn off every light to finish.',
  ],
  'pegs': <String>[
    'Jump one peg over its neighbour into an empty hole.',
    'Tap a peg, then the hole two squares away.',
    'Keep jumping until a single peg remains.',
  ],
  'klotski': <String>[
    'Slide the 2x2 hero block to the bottom exit.',
    'Move smaller blocks into gaps to clear its path.',
    'Guide the hero block into the escape zone.',
  ],
  'block_escape': <String>[
    'Clear a lane for the target block to the right exit.',
    'Drag blocking pieces along their axis into empty cells.',
    'Slide the target block out of the exit.',
  ],
};

List<String> _motifCaptions(GamePreviewKind kind) {
  switch (kind) {
    case GamePreviewKind.grid:
      return const <String>[
        "Read the grid's clues and given marks.",
        'Tap a cell to place a mark that fits.',
        'Fill every cell without breaking a rule.',
      ];
    case GamePreviewKind.maze:
      return const <String>[
        'Start at one side and find the way out.',
        'Trace a route through open cells only.',
        'Reach the exit to solve the maze.',
      ];
    case GamePreviewKind.ball:
      return const <String>[
        'Find the ball, the walls and the target.',
        'Move in a line; the ball slides to a wall.',
        'Stop on the target to finish.',
      ];
    case GamePreviewKind.path:
      return const <String>[
        'The two ends need one connected trail.',
        'Tap or drag along adjacent cells to link them.',
        'Join the ends with one clean path.',
      ];
    case GamePreviewKind.arrows:
      return const <String>[
        'Study the shape and its starting mark.',
        'Rotate, fold or move one piece at a time.',
        'Match the target shape exactly.',
      ];
    case GamePreviewKind.bars:
      return const <String>[
        'Both sides of the beam need the same value.',
        'Move a piece or pick the value that fits.',
        'Balance the beam to solve it.',
      ];
    case GamePreviewKind.stack:
      return const <String>[
        'Look at the stacked pieces and open spaces.',
        'Move the top piece to another stack or slot.',
        'Sort every piece into its right place.',
      ];
    case GamePreviewKind.shapes:
      return const <String>[
        'Compare the outline with the pieces you have.',
        'Pick or move a piece to fit the outline.',
        'Fill the outline exactly to finish.',
      ];
    case GamePreviewKind.dots:
      return const <String>[
        'Watch or read the order of the dots.',
        'Tap the next dot in the sequence.',
        'Complete the whole sequence without a miss.',
      ];
    case GamePreviewKind.cards:
      return const <String>[
        'Remember where each card sits.',
        'Flip two cards to find a matching pair.',
        'Match every pair to clear the board.',
      ];
    case GamePreviewKind.target:
      return const <String>[
        'Keep your eyes on the open target.',
        'Tap as soon as the mark reaches it.',
        'Hit the target cleanly to score.',
      ];
    case GamePreviewKind.word:
      return const <String>[
        'Letters sit in a grid to read or trace.',
        'Tap or drag the letters that make a word.',
        'Find every word on the board.',
      ];
    case GamePreviewKind.letters:
      return const <String>[
        'Read the letters and the prompt.',
        'Tap or type the word that fits.',
        'Check your answer to finish.',
      ];
    case GamePreviewKind.numbers:
      return const <String>[
        'Read the numbers and the question.',
        'Work out the value, then choose or enter it.',
        'Submit the right answer to finish.',
      ];
    case GamePreviewKind.clock:
      return const <String>[
        'Read the clock or time cue.',
        'Pick the time or duration that matches.',
        'Submit the right answer to finish.',
      ];
  }
}

class _Lesson {
  const _Lesson({required this.captions, this.bespokeId, this.motif});

  final List<String> captions;
  final String? bespokeId;
  final GamePreviewKind? motif;
}

_Lesson _lessonFor(String gameId, String category) {
  final String id = gameId.toLowerCase();
  final List<String>? bespoke = _bespokeCaptions[id];
  if (bespoke != null) {
    return _Lesson(captions: bespoke, bespokeId: id);
  }
  final GamePreviewKind kind = previewKindFor(id, category);
  return _Lesson(captions: _motifCaptions(kind), motif: kind);
}

/// An interactive three-step picture lesson for a visual puzzle.
///
/// Sits at the top of [GameGuideScreen] for visual games only. Steps read as
/// Board, Move, Goal so a player can see the loop of play in about five
/// seconds, in the deck's paper-and-ink language.
class VisualGuideDiagram extends StatefulWidget {
  const VisualGuideDiagram({
    super.key,
    required this.gameId,
    required this.category,
  });

  final String gameId;
  final String category;

  @override
  State<VisualGuideDiagram> createState() => _VisualGuideDiagramState();
}

class _VisualGuideDiagramState extends State<VisualGuideDiagram> {
  int _step = 0;

  @override
  void didUpdateWidget(covariant VisualGuideDiagram oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gameId != widget.gameId ||
        oldWidget.category != widget.category) {
      _step = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool dark = theme.brightness == Brightness.dark;
    final Color ink = dark ? DesignSystem.cardInkDark : DesignSystem.cardInk;
    final Color muted = DesignSystem.muted(context);
    final Color hair = DesignSystem.hairline(context);
    final Color signal = DesignSystem.accent(context);
    final Color paper = DesignSystem.paperOf(context);
    final _Lesson lesson = _lessonFor(widget.gameId, widget.category);

    return DeckCard(
      padding: const EdgeInsets.all(DesignSystem.spaceMD),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            height: 172,
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: hair, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox.expand(
              child: CustomPaint(
                painter: _GuidePainter(
                  bespokeId: lesson.bespokeId,
                  motif: lesson.motif,
                  step: _step,
                  ink: ink,
                  muted: muted,
                  hair: hair,
                  signal: signal,
                  valid: DesignSystem.success,
                  conflict: DesignSystem.error,
                  bg: paper,
                ),
              ),
            ),
          ),
          const SizedBox(height: DesignSystem.spaceMD),
          Row(
            children: [
              for (int i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _StepPill(
                    label: '${i + 1}. ${_stepNames[i]}',
                    selected: _step == i,
                    onTap: () {
                      if (_step != i) setState(() => _step = i);
                    },
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: DesignSystem.spaceSM),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Text(
              lesson.captions[_step],
              key: const ValueKey('visual-guide-caption'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: muted,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepPill extends StatefulWidget {
  const _StepPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_StepPill> createState() => _StepPillState();
}

class _StepPillState extends State<_StepPill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final Color accent = DesignSystem.accent(context);
    final Color onAccent = DesignSystem.onAccent(context);
    final Color muted = DesignSystem.muted(context);
    final Color hair = DesignSystem.hairline(context);

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.selected ? accent : Colors.transparent,
              borderRadius: BorderRadius.circular(DesignSystem.radiusFull),
              border: Border.all(
                color: widget.selected ? accent : hair,
                width: 1,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 12.0,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                  color: widget.selected ? onAccent : muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuidePen {
  _GuidePen({
    required this.canvas,
    required this.size,
    required this.step,
    required this.ink,
    required this.muted,
    required this.hair,
    required this.signal,
    required this.valid,
    required this.conflict,
    required this.bg,
  }) : area = Rect.fromLTWH(14, 14, size.width - 28, size.height - 28);

  final Canvas canvas;
  final Size size;
  final int step;
  final Color ink;
  final Color muted;
  final Color hair;
  final Color signal;
  final Color valid;
  final Color conflict;
  final Color bg;
  final Rect area;

  Paint strokePaint(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;

  Paint fillPaint(Color color) => Paint()
    ..style = PaintingStyle.fill
    ..color = color;

  void line(Offset a, Offset b, {Color? color, double width = 1.5}) {
    canvas.drawLine(a, b, strokePaint(color ?? ink, width));
  }

  void dashedLine(
    Offset a,
    Offset b, {
    Color? color,
    double width = 1.5,
    double dash = 5,
    double gap = 3,
  }) {
    final Offset delta = b - a;
    final double total = delta.distance;
    if (total <= 0) return;
    final Offset dir = delta / total;
    final Paint paint = strokePaint(color ?? ink, width);
    double d = 0;
    while (d < total) {
      final double end = math.min(d + dash, total);
      canvas.drawLine(a + dir * d, a + dir * end, paint);
      d = end + gap;
    }
  }

  void arrow(
    Offset a,
    Offset b, {
    Color? color,
    double width = 2,
    double head = 6,
  }) {
    final Color c = color ?? ink;
    final Offset delta = b - a;
    final double length = delta.distance;
    if (length <= 0) return;
    line(a, b, color: c, width: width);
    final double angle = math.atan2(delta.dy, delta.dx);
    final double h = math.min(head, length * 0.6);
    final Offset tip1 =
        b - Offset(math.cos(angle - 0.55), math.sin(angle - 0.55)) * h;
    final Offset tip2 =
        b - Offset(math.cos(angle + 0.55), math.sin(angle + 0.55)) * h;
    line(b, tip1, color: c, width: width);
    line(b, tip2, color: c, width: width);
  }

  void curvedArrow(
    Offset from,
    Offset control,
    Offset to, {
    Color? color,
    double width = 2,
  }) {
    final Color c = color ?? ink;
    final Path path = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(control.dx, control.dy, to.dx, to.dy);
    canvas.drawPath(path, strokePaint(c, width));
    final Offset tangent = to - control;
    if (tangent.distance <= 0) return;
    final double angle = math.atan2(tangent.dy, tangent.dx);
    const double h = 6;
    final Offset tip1 =
        to - Offset(math.cos(angle - 0.55), math.sin(angle - 0.55)) * h;
    final Offset tip2 =
        to - Offset(math.cos(angle + 0.55), math.sin(angle + 0.55)) * h;
    line(to, tip1, color: c, width: width);
    line(to, tip2, color: c, width: width);
  }

  void rrect(
    Rect r,
    double radius, {
    Color? fill,
    Color? stroke,
    double width = 1.5,
  }) {
    final RRect rr = RRect.fromRectAndRadius(r, Radius.circular(radius));
    if (fill != null) canvas.drawRRect(rr, fillPaint(fill));
    if (stroke != null) canvas.drawRRect(rr, strokePaint(stroke, width));
  }

  void circle(
    Offset center,
    double radius, {
    Color? fill,
    Color? stroke,
    double width = 1.5,
  }) {
    if (fill != null) {
      canvas.drawCircle(center, radius, fillPaint(fill));
    }
    if (stroke != null) {
      canvas.drawCircle(center, radius, strokePaint(stroke, width));
    }
  }

  void diamond(
    Offset center,
    double radius, {
    Color? fill,
    Color? stroke,
    double width = 1.5,
  }) {
    final Path path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..lineTo(center.dx + radius, center.dy)
      ..lineTo(center.dx, center.dy + radius)
      ..lineTo(center.dx - radius, center.dy)
      ..close();
    if (fill != null) canvas.drawPath(path, fillPaint(fill));
    if (stroke != null) canvas.drawPath(path, strokePaint(stroke, width));
  }

  void check(Offset center, double size, {Color? color}) {
    final Color c = color ?? valid;
    final double s = size;
    final Path path = Path()
      ..moveTo(center.dx - s * 0.55, center.dy + s * 0.02)
      ..lineTo(center.dx - s * 0.12, center.dy + s * 0.42)
      ..lineTo(center.dx + s * 0.58, center.dy - s * 0.45);
    canvas.drawPath(path, strokePaint(c, math.max(2.0, s * 0.24)));
  }

  void cross(Offset center, double size, {Color? color}) {
    final Color c = color ?? conflict;
    final double s = size;
    line(
      center + Offset(-s, -s),
      center + Offset(s, s),
      color: c,
      width: math.max(1.8, s * 0.3),
    );
    line(
      center + Offset(s, -s),
      center + Offset(-s, s),
      color: c,
      width: math.max(1.8, s * 0.3),
    );
  }

  void text(
    String value,
    Offset center, {
    Color? color,
    double fontSize = 10,
    FontWeight weight = FontWeight.w600,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontFamily: 'Geist',
          fontSize: fontSize,
          fontWeight: weight,
          color: color ?? ink,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  void grid(Rect r, int rows, int cols, {Color? color, double width = 1}) {
    final Color c = color ?? hair;
    for (int cIdx = 0; cIdx <= cols; cIdx++) {
      final double x = r.left + r.width * cIdx / cols;
      line(Offset(x, r.top), Offset(x, r.bottom), color: c, width: width);
    }
    for (int rIdx = 0; rIdx <= rows; rIdx++) {
      final double y = r.top + r.height * rIdx / rows;
      line(Offset(r.left, y), Offset(r.right, y), color: c, width: width);
    }
  }

  Rect cell(Rect board, int rows, int cols, int row, int col) {
    final double w = board.width / cols;
    final double h = board.height / rows;
    return Rect.fromLTWH(board.left + col * w, board.top + row * h, w, h);
  }

  Offset cellCenter(Rect board, int rows, int cols, int row, int col) =>
      cell(board, rows, cols, row, col).center;
}

Rect _squareArea(_GuidePen p, {double widthFactor = 0.72}) {
  final double side = math.min(
    p.area.height * 0.92,
    p.area.width * widthFactor,
  );
  return Rect.fromCenter(center: p.area.center, width: side, height: side);
}

Rect _wideArea(_GuidePen p) {
  final double width = math.min(p.area.width, p.area.height * 1.95);
  return Rect.fromCenter(
    center: p.area.center,
    width: width,
    height: p.area.height,
  );
}

class _GuidePainter extends CustomPainter {
  const _GuidePainter({
    required this.bespokeId,
    required this.motif,
    required this.step,
    required this.ink,
    required this.muted,
    required this.hair,
    required this.signal,
    required this.valid,
    required this.conflict,
    required this.bg,
  });

  final String? bespokeId;
  final GamePreviewKind? motif;
  final int step;
  final Color ink;
  final Color muted;
  final Color hair;
  final Color signal;
  final Color valid;
  final Color conflict;
  final Color bg;

  @override
  void paint(Canvas canvas, Size size) {
    final _GuidePen p = _GuidePen(
      canvas: canvas,
      size: size,
      step: step,
      ink: ink,
      muted: muted,
      hair: hair,
      signal: signal,
      valid: valid,
      conflict: conflict,
      bg: bg,
    );

    if (motif != null) {
      _paintMotif(p, motif!);
      return;
    }

    switch (bespokeId) {
      case 'water_sort':
        _waterSort(p);
        return;
      case 'sudoku':
        _sudoku(p);
        return;
      case 'nonogram':
        _nonogram(p);
        return;
      case 'minesweeper':
        _minesweeper(p);
        return;
      case 'slitherlink':
        _slitherlink(p);
        return;
      case 'bridges':
        _bridges(p);
        return;
      case 'akari':
        _akari(p);
        return;
      case 'tents_and_trees':
        _tentsAndTrees(p);
        return;
      case 'skyscrapers':
        _skyscrapers(p);
        return;
      case 'futoshiki':
        _futoshiki(p);
        return;
      case 'galaxies':
        _galaxies(p);
        return;
      case 'signpost':
        _signpost(p);
        return;
      case 'inertia':
        _inertia(p);
        return;
      case 'lights_out':
        _lightsOut(p);
        return;
      case 'pegs':
        _pegs(p);
        return;
      case 'klotski':
        _klotski(p);
        return;
      case 'block_escape':
        _blockEscape(p);
        return;
      default:
        _paintMotif(p, GamePreviewKind.grid);
    }
  }

  // --------------------------------------------------------------- bespoke

  void _waterSort(_GuidePen p) {
    final Rect a = _wideArea(p);
    final Color inkSoft = p.ink.withValues(alpha: 0.82);
    final List<List<Color>> stacks;
    if (p.step == 2) {
      stacks = <List<Color>>[
        <Color>[p.ink, p.ink, p.ink],
        <Color>[p.muted, p.muted, p.muted],
        <Color>[p.signal, p.signal, p.signal],
        <Color>[],
      ];
    } else {
      stacks = <List<Color>>[
        <Color>[inkSoft, p.muted, p.signal],
        <Color>[p.muted, p.signal, inkSoft],
        <Color>[p.signal, inkSoft, p.muted],
        <Color>[],
      ];
    }

    const double gap = 14;
    final double tubeW = math.min(34, (a.width - gap * 3) / 4);
    final double tubeH = a.height * 0.86;
    final double totalW = tubeW * 4 + gap * 3;
    final double startX = a.center.dx - totalW / 2;
    final double top = a.bottom - tubeH;

    for (int i = 0; i < 4; i++) {
      final Rect tube = Rect.fromLTWH(
        startX + i * (tubeW + gap),
        top,
        tubeW,
        tubeH,
      );
      final RRect rrect = RRect.fromRectAndRadius(
        tube,
        const Radius.circular(12),
      );
      p.canvas.save();
      p.canvas.clipRRect(rrect);
      final double bandH = (tubeH - 6) / 3;
      for (int j = 0; j < stacks[i].length; j++) {
        final Rect band = Rect.fromLTWH(
          tube.left,
          tube.bottom - (j + 1) * bandH,
          tubeW,
          bandH,
        );
        p.canvas.drawRect(band, p.fillPaint(stacks[i][j]));
      }
      p.canvas.restore();

      final bool selected = p.step == 1 && i == 0;
      final bool destination = p.step == 1 && i == 3;
      if (selected) {
        p.rrect(tube.inflate(3), 14, stroke: p.signal.withValues(alpha: 0.35));
      }
      p.rrect(
        tube,
        12,
        stroke: selected || destination ? p.signal : p.hair,
        width: selected || destination ? 2.0 : 1.4,
      );
    }

    if (p.step == 1) {
      final double fromX = startX + tubeW * 0.5;
      final double toX = startX + 3 * (tubeW + gap) + tubeW * 0.5;
      p.curvedArrow(
        Offset(fromX, top - 6),
        Offset((fromX + toX) / 2, top - 30),
        Offset(toX, top - 6),
        color: p.signal,
        width: 2,
      );
    }
    if (p.step == 2) {
      p.check(Offset(a.right - 8, a.top + 8), 9, color: p.valid);
    }
  }

  void _sudoku(_GuidePen p) {
    final Rect board = _squareArea(p);
    final double cell = board.width / 9;
    p.grid(board, 9, 9, color: p.hair, width: 1);
    for (int i = 0; i <= 9; i += 3) {
      final double x = board.left + i * cell;
      final double y = board.top + i * cell;
      p.line(
        Offset(x, board.top),
        Offset(x, board.bottom),
        color: p.ink.withValues(alpha: 0.55),
        width: 1.6,
      );
      p.line(
        Offset(board.left, y),
        Offset(board.right, y),
        color: p.ink.withValues(alpha: 0.55),
        width: 1.6,
      );
    }

    const List<int> solution = <int>[
      5, 3, 4, 6, 7, 8, 9, 1, 2, //
      6, 7, 2, 1, 9, 5, 3, 4, 8, //
      1, 9, 8, 3, 4, 2, 5, 6, 7, //
      8, 5, 9, 7, 6, 1, 4, 2, 3, //
      4, 2, 6, 8, 5, 3, 7, 9, 1, //
      7, 1, 3, 9, 2, 4, 8, 5, 6, //
      9, 6, 1, 5, 3, 7, 2, 8, 4, //
      2, 8, 7, 4, 1, 9, 6, 3, 5, //
      3, 4, 5, 2, 8, 6, 1, 7, 9, //
    ];

    const Map<int, int> givens = <int, int>{
      0: 5,
      2: 4,
      10: 7,
      13: 9,
      21: 3,
      29: 9,
      40: 5,
      44: 1,
      51: 8,
      54: 9,
      58: 3,
      65: 7,
      70: 3,
      76: 6,
    };

    if (p.step == 1) {
      // Row 4, column 5 and the centre box are the matching set.
      for (int c = 0; c < 9; c++) {
        p.canvas.drawRect(
          p.cell(board, 9, 9, 4, c),
          p.fillPaint(p.signal.withValues(alpha: 0.08)),
        );
      }
      for (int r = 0; r < 9; r++) {
        p.canvas.drawRect(
          p.cell(board, 9, 9, r, 5),
          p.fillPaint(p.signal.withValues(alpha: 0.06)),
        );
      }
      for (int r = 3; r < 6; r++) {
        for (int c = 3; c < 6; c++) {
          p.canvas.drawRect(
            p.cell(board, 9, 9, r, c),
            p.fillPaint(p.signal.withValues(alpha: 0.07)),
          );
        }
      }
      final Rect selected = p.cell(board, 9, 9, 4, 5);
      p.canvas.drawRect(
        selected,
        p.fillPaint(p.signal.withValues(alpha: 0.22)),
      );
      p.rrect(selected, 2, stroke: p.signal, width: 1.8);
    }

    givens.forEach((int index, int value) {
      final int row = index ~/ 9;
      final int col = index % 9;
      p.text(
        '$value',
        p.cellCenter(board, 9, 9, row, col),
        color: p.ink,
        fontSize: cell * 0.66,
      );
    });

    if (p.step == 1) {
      p.text(
        '${solution[4 * 9 + 5]}',
        p.cellCenter(board, 9, 9, 4, 5),
        color: p.signal,
        fontSize: cell * 0.72,
        weight: FontWeight.w700,
      );
    } else if (p.step == 2) {
      for (int r = 0; r < 9; r++) {
        for (int c = 0; c < 9; c++) {
          final int index = r * 9 + c;
          if (givens.containsKey(index)) continue;
          p.text(
            '${solution[index]}',
            p.cellCenter(board, 9, 9, r, c),
            color: p.ink.withValues(alpha: 0.78),
            fontSize: cell * 0.62,
          );
        }
      }
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _nonogram(_GuidePen p) {
    final Rect a = _wideArea(p);
    final double side = math.min(a.height - 26, a.width * 0.5);
    final double marginLeft = 28;
    final double marginTop = 22;
    final double totalW = marginLeft + side;
    final Rect board = Rect.fromLTWH(
      a.left + (a.width - totalW) / 2 + marginLeft,
      a.top + 4 + marginTop,
      side,
      side,
    );
    final double cell = board.width / 5;

    const List<List<int>> rowClues = <List<int>>[
      <int>[1, 1],
      <int>[5],
      <int>[5],
      <int>[3],
      <int>[1],
    ];
    const List<int> colClues = <int>[2, 4, 4, 4, 2];

    const Set<int> filled = <int>{
      1, 3, // row 0 at (0,1), (0,3) -> indexes 1, 3
      5, 6, 7, 8, 9, // row 1
      10, 11, 12, 13, 14, // row 2
      16, 17, 18, // row 3
      22, // row 4
    };

    p.grid(board, 5, 5, color: p.hair, width: 1.2);

    for (int r = 0; r < 5; r++) {
      final String clue = rowClues[r].join(' ');
      final bool active = p.step < 2 && r == 1;
      p.text(
        clue,
        Offset(board.left - 13, board.top + (r + 0.5) * cell),
        color: active ? p.signal : p.muted,
        fontSize: r == 0 ? 8 : 9,
      );
    }
    for (int c = 0; c < 5; c++) {
      p.text(
        '${colClues[c]}',
        Offset(board.left + (c + 0.5) * cell, board.top - 11),
        color: p.muted,
        fontSize: 9,
      );
    }

    if (p.step == 1) {
      // One cell being filled, one known empty cell crossed out.
      final Rect candidate = p.cell(board, 5, 5, 4, 2).deflate(2);
      p.rrect(
        candidate,
        2,
        fill: p.signal.withValues(alpha: 0.2),
        stroke: p.signal,
        width: 1.6,
      );
      p.cross(p.cellCenter(board, 5, 5, 0, 0), 4.5, color: p.muted);
    }

    if (p.step >= 1) {
      final Iterable<int> show =
          p.step == 1 ? filled.where((int i) => i < 10) : filled;
      for (final int index in show) {
        final int r = index ~/ 5;
        final int c = index % 5;
        p.rrect(
          p.cell(board, 5, 5, r, c).deflate(1.6),
          2,
          fill: p.ink.withValues(alpha: 0.82),
        );
      }
    }

    if (p.step == 2) {
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _minesweeper(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.62);
    final double cell = board.width / 5;
    const Set<int> mines = <int>{3, 10, 24}; // (0,3), (2,0), (4,4)
    final Set<int> revealed = <int>{};

    if (p.step == 0) {
      revealed.addAll(<int>[0, 1, 2, 5, 6, 7]);
    } else if (p.step == 1) {
      revealed.addAll(<int>[0, 1, 2, 5, 6, 7]);
    } else {
      for (int i = 0; i < 25; i++) {
        if (!mines.contains(i)) revealed.add(i);
      }
    }

    int adjacentMines(int index) {
      final int r = index ~/ 5;
      final int c = index % 5;
      int count = 0;
      for (int dr = -1; dr <= 1; dr++) {
        for (int dc = -1; dc <= 1; dc++) {
          if (dr == 0 && dc == 0) continue;
          final int rr = r + dr;
          final int cc = c + dc;
          if (rr < 0 || rr >= 5 || cc < 0 || cc >= 5) continue;
          if (mines.contains(rr * 5 + cc)) count++;
        }
      }
      return count;
    }

    for (int i = 0; i < 25; i++) {
      final int r = i ~/ 5;
      final int c = i % 5;
      final Rect rect = p.cell(board, 5, 5, r, c).deflate(1.2);
      final bool isRevealed = revealed.contains(i);
      final bool isMine = mines.contains(i);
      final bool showFlag = (p.step == 1 && i == 3) || (p.step == 2 && isMine);

      if (isRevealed) {
        p.rrect(rect, 2, fill: p.bg, stroke: p.hair, width: 1);
      } else {
        p.rrect(
          rect,
          2,
          fill: p.ink.withValues(alpha: 0.10),
          stroke: p.hair,
          width: 1,
        );
      }

      if (p.step == 1 && i == 11) {
        p.rrect(rect, 2, stroke: p.signal, width: 2);
      }

      if (isMine && (isRevealed || showFlag)) {
        if (showFlag) {
          final Offset base = rect.center + Offset(-2, 4);
          p.line(
            base,
            base + const Offset(0, -11),
            color: p.conflict,
            width: 1.6,
          );
          final Path flag = Path()
            ..moveTo(base.dx, base.dy - 11)
            ..lineTo(base.dx + 7, base.dy - 8)
            ..lineTo(base.dx, base.dy - 5)
            ..close();
          p.canvas.drawPath(flag, p.fillPaint(p.conflict));
        } else {
          p.circle(rect.center, cell * 0.2, fill: p.conflict);
        }
      } else if (isRevealed) {
        final int count = adjacentMines(i);
        if (count > 0) {
          p.text(
            '$count',
            rect.center,
            color: p.ink,
            fontSize: cell * 0.54,
            weight: FontWeight.w700,
          );
        }
      }
    }

    if (p.step == 1) {
      final Rect clue = p.cell(board, 5, 5, 1, 1);
      p.line(
        clue.center + Offset(0, -cell * 0.2),
        p.cellCenter(board, 5, 5, 2, 1) + Offset(0, cell * 0.28),
        color: p.signal.withValues(alpha: 0.55),
        width: 1.4,
      );
    }
    if (p.step == 2) {
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _slitherlink(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.62);
    final double cell = board.width / 4;
    Offset point(int r, int c) =>
        Offset(board.left + c * cell, board.top + r * cell);

    // Faint cell lattice behind the dots.
    p.grid(board, 4, 4, color: p.hair.withValues(alpha: 0.45), width: 1);

    for (int r = 0; r <= 4; r++) {
      for (int c = 0; c <= 4; c++) {
        p.circle(
          point(r, c),
          math.max(1.7, cell * 0.065),
          fill: p.ink.withValues(alpha: 0.8),
        );
      }
    }

    const Map<int, String> clues = <int, String>{
      0: '0', // (0,0)
      5: '2', // (1,1)
      6: '3', // (1,2)
      9: '3', // (2,1)
    };
    clues.forEach((int index, String value) {
      final int r = index ~/ 4;
      final int c = index % 4;
      p.text(
        value,
        p.cellCenter(board, 4, 4, r, c),
        color: p.muted,
        fontSize: cell * 0.5,
        weight: FontWeight.w700,
      );
    });

    const List<List<int>> loopPoints = <List<int>>[
      <int>[1, 1],
      <int>[1, 3],
      <int>[2, 3],
      <int>[2, 2],
      <int>[3, 2],
      <int>[3, 1],
      <int>[2, 1],
      <int>[1, 1],
    ];

    final double loopWidth = math.max(2.2, cell * 0.16);
    if (p.step == 1) {
      for (int i = 0; i < 2; i++) {
        p.line(
          point(loopPoints[i][0], loopPoints[i][1]),
          point(loopPoints[i + 1][0], loopPoints[i + 1][1]),
          color: p.ink,
          width: loopWidth,
        );
      }
      p.line(
        point(loopPoints[2][0], loopPoints[2][1]),
        point(loopPoints[3][0], loopPoints[3][1]),
        color: p.signal,
        width: loopWidth,
      );
      p.circle(
        point(loopPoints[2][0], loopPoints[2][1]),
        cell * 0.12,
        stroke: p.signal,
        width: 1.8,
      );
      p.circle(
        point(loopPoints[3][0], loopPoints[3][1]),
        cell * 0.12,
        stroke: p.signal,
        width: 1.8,
      );
    } else if (p.step == 2) {
      final Path loop = Path()
        ..moveTo(
          point(loopPoints.first[0], loopPoints.first[1]).dx,
          point(loopPoints.first[0], loopPoints.first[1]).dy,
        );
      for (int i = 1; i < loopPoints.length; i++) {
        final Offset pt = point(loopPoints[i][0], loopPoints[i][1]);
        loop.lineTo(pt.dx, pt.dy);
      }
      p.canvas.drawPath(loop, p.strokePaint(p.ink, loopWidth));
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _bridges(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.72);
    final double stepX = board.width / 2;
    final double stepY = board.height / 2;
    Offset island(int r, int c) =>
        Offset(board.left + c * stepX, board.top + r * stepY);

    // Faint lattice points for the rest of the board.
    for (int r = 0; r < 3; r++) {
      for (int c = 0; c < 3; c++) {
        p.circle(
          island(r, c),
          math.max(1.2, board.width * 0.014),
          fill: p.hair,
        );
      }
    }

    const List<List<int>> positions = <List<int>>[
      <int>[0, 0],
      <int>[0, 2],
      <int>[2, 2],
      <int>[2, 0],
    ];

    final double islandRadius = math.max(10, board.width * 0.095);
    final double bridgeWidth = math.max(2.0, board.width * 0.026);

    void drawBridge(int a, int b) {
      p.line(
        island(positions[a][0], positions[a][1]),
        island(positions[b][0], positions[b][1]),
        color: p.ink,
        width: bridgeWidth,
      );
    }

    if (p.step == 1) {
      drawBridge(0, 1);
    } else if (p.step == 2) {
      drawBridge(0, 1);
      drawBridge(1, 2);
      drawBridge(2, 3);
      drawBridge(3, 0);
    }

    for (int i = 0; i < positions.length; i++) {
      final int r = positions[i][0];
      final int c = positions[i][1];
      final Offset center = island(r, c);
      final bool active = p.step == 1 && (i == 3 || i == 0);
      p.circle(
        center,
        islandRadius,
        fill: p.bg,
        stroke: active ? p.signal : p.ink,
        width: active ? 2.2 : 1.6,
      );
      p.text(
        '2',
        center,
        color: active ? p.signal : p.ink,
        fontSize: islandRadius * 1.05,
        weight: FontWeight.w700,
      );
    }

    if (p.step == 1) {
      p.dashedLine(
        island(2, 0),
        island(0, 0),
        color: p.signal,
        width: 1.8,
        dash: 4,
        gap: 3,
      );
    }
    if (p.step == 2) {
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _akari(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.62);
    final double cell = board.width / 5;
    const Set<int> walls = <int>{0, 4, 12, 20, 24}; // corners + (2,2)
    const Map<int, String> numberedWalls = <int, String>{12: '1'};

    p.grid(board, 5, 5, color: p.hair, width: 1);

    final List<List<int>> bulbs = <List<int>>[];
    if (p.step == 1) {
      bulbs.add(<int>[0, 1]);
    } else if (p.step == 2) {
      bulbs.addAll(<List<int>>[
        <int>[0, 1],
        <int>[1, 2],
        <int>[2, 4],
        <int>[3, 0],
        <int>[4, 2],
      ]);
    }

    void drawRays(int r, int c) {
      final Offset centre = p.cellCenter(board, 5, 5, r, c);
      final Paint rayPaint = p.strokePaint(
        p.signal.withValues(alpha: 0.45),
        1.4,
      );
      for (final List<int> dir in const <List<int>>[
        <int>[0, -1],
        <int>[0, 1],
        <int>[-1, 0],
        <int>[1, 0],
      ]) {
        int rr = r + dir[0];
        int cc = c + dir[1];
        while (rr >= 0 && rr < 5 && cc >= 0 && cc < 5) {
          final int index = rr * 5 + cc;
          if (walls.contains(index)) break;
          p.canvas.drawRect(
            p.cell(board, 5, 5, rr, cc),
            p.fillPaint(p.signal.withValues(alpha: 0.12)),
          );
          rr += dir[0];
          cc += dir[1];
        }
      }
      for (final List<int> dir in const <List<int>>[
        <int>[0, -1],
        <int>[0, 1],
        <int>[-1, 0],
        <int>[1, 0],
      ]) {
        int rr = r + dir[0];
        int cc = c + dir[1];
        while (rr >= 0 && rr < 5 && cc >= 0 && cc < 5) {
          final int index = rr * 5 + cc;
          if (walls.contains(index)) break;
          p.canvas.drawLine(
            centre,
            p.cellCenter(board, 5, 5, rr, cc),
            rayPaint,
          );
          rr += dir[0];
          cc += dir[1];
        }
      }
    }

    for (final List<int> bulb in bulbs) {
      drawRays(bulb[0], bulb[1]);
    }

    for (int i = 0; i < 25; i++) {
      final int r = i ~/ 5;
      final int c = i % 5;
      final Rect rect = p.cell(board, 5, 5, r, c).deflate(1.3);
      if (walls.contains(i)) {
        p.rrect(rect, 2, fill: p.ink.withValues(alpha: 0.78));
        final String? number = numberedWalls[i];
        if (number != null) {
          p.text(
            number,
            rect.center,
            color: p.bg,
            fontSize: cell * 0.6,
            weight: FontWeight.w700,
          );
        }
      }
    }

    for (final List<int> bulb in bulbs) {
      final Offset centre = p.cellCenter(board, 5, 5, bulb[0], bulb[1]);
      p.circle(centre, math.max(3.4, cell * 0.2), fill: p.signal);
      p.line(
        centre + Offset(-cell * 0.34, 0),
        centre + Offset(cell * 0.34, 0),
        color: p.signal,
        width: 1.2,
      );
      p.line(
        centre + Offset(0, -cell * 0.34),
        centre + Offset(0, cell * 0.34),
        color: p.signal,
        width: 1.2,
      );
    }

    if (p.step == 2) {
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _tentsAndTrees(_GuidePen p) {
    final Rect a = _wideArea(p);
    final double marginLeft = 18;
    final double marginTop = 18;
    final double side = math.min(a.height - marginTop, a.width * 0.48);
    final Rect board = Rect.fromLTWH(
      a.left + (a.width - (side + marginLeft)) / 2 + marginLeft,
      a.top + marginTop,
      side,
      side,
    );
    final double cell = board.width / 5;
    p.grid(board, 5, 5, color: p.hair, width: 1);

    const List<int> trees = <int>[1, 13, 20]; // (0,1), (2,3), (4,0)
    const List<int> tents = <int>[0, 8, 15]; // (0,0), (1,3), (3,0)
    const List<int> rowClues = <int>[1, 1, 0, 1, 0];
    const List<int> colClues = <int>[2, 0, 0, 1, 0];

    for (int r = 0; r < 5; r++) {
      p.text(
        '${rowClues[r]}',
        Offset(board.left - 10, board.top + (r + 0.5) * cell),
        color: p.muted,
        fontSize: 9,
      );
    }
    for (int c = 0; c < 5; c++) {
      p.text(
        '${colClues[c]}',
        Offset(board.left + (c + 0.5) * cell, board.top - 10),
        color: p.muted,
        fontSize: 9,
      );
    }

    void drawWedge(int index, {required bool up, required Color color}) {
      final int r = index ~/ 5;
      final int c = index % 5;
      final Rect rect = p.cell(board, 5, 5, r, c);
      final Offset centre = rect.center;
      final double half = cell * 0.28;
      final double height = cell * 0.32;
      final Path path = Path();
      if (up) {
        path
          ..moveTo(centre.dx, centre.dy - height)
          ..lineTo(centre.dx - half, centre.dy + height)
          ..lineTo(centre.dx + half, centre.dy + height);
      } else {
        path
          ..moveTo(centre.dx, centre.dy + height)
          ..lineTo(centre.dx - half, centre.dy - height)
          ..lineTo(centre.dx + half, centre.dy - height);
      }
      path.close();
      p.canvas.drawPath(path, p.fillPaint(color));
    }

    for (final int tree in trees) {
      drawWedge(tree, up: true, color: p.ink);
    }

    if (p.step == 1) {
      final Rect tentCell = p.cell(board, 5, 5, 0, 0);
      p.rrect(tentCell.deflate(1.5), 2, stroke: p.signal, width: 1.6);
      drawWedge(0, up: false, color: p.signal);
      p.cross(p.cellCenter(board, 5, 5, 1, 0), cell * 0.2, color: p.conflict);
      p.cross(p.cellCenter(board, 5, 5, 1, 1), cell * 0.2, color: p.conflict);
    } else if (p.step == 2) {
      for (final int tent in tents) {
        drawWedge(tent, up: false, color: p.signal);
      }
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _skyscrapers(_GuidePen p) {
    final Rect a = _wideArea(p);
    final double margin = 18;
    final double side = math.min(a.height - margin * 2, a.width * 0.5);
    final Rect board = Rect.fromCenter(
      center: a.center,
      width: side,
      height: side,
    );
    final double cell = board.width / 4;
    const List<int> clues = <int>[2, 2, 1, 2];

    p.grid(board, 4, 4, color: p.hair, width: 1.2);

    for (int i = 0; i < 4; i++) {
      final Color clueColor = p.step == 1 && i == 0 ? p.signal : p.muted;
      p.text(
        '${clues[i]}',
        Offset(board.left + (i + 0.5) * cell, board.top - 11),
        color: clueColor,
        fontSize: 10,
        weight: FontWeight.w700,
      );
      p.text(
        '${clues[i]}',
        Offset(board.left - 11, board.top + (i + 0.5) * cell),
        color: clueColor,
        fontSize: 10,
        weight: FontWeight.w700,
      );
    }

    const List<List<int>> solution = <List<int>>[
      <int>[2, 1, 4, 3],
      <int>[1, 4, 3, 2],
      <int>[4, 3, 2, 1],
      <int>[3, 2, 1, 4],
    ];

    if (p.step == 0) {
      p.text(
        '2',
        p.cellCenter(board, 4, 4, 0, 0),
        color: p.ink,
        fontSize: cell * 0.58,
      );
      p.text(
        '4',
        p.cellCenter(board, 4, 4, 2, 2),
        color: p.ink,
        fontSize: cell * 0.58,
      );
    } else if (p.step == 1) {
      p.canvas.drawRect(
        p.cell(board, 4, 4, 0, 0),
        p.fillPaint(p.signal.withValues(alpha: 0.12)),
      );
      p.arrow(
        Offset(board.left - 11, board.top + cell * 0.5),
        Offset(board.left + cell * 0.65, board.top + cell * 0.5),
        color: p.signal,
        width: 1.6,
        head: 4.5,
      );
      for (int c = 0; c < 4; c++) {
        p.text(
          '${solution[0][c]}',
          p.cellCenter(board, 4, 4, 0, c),
          color: p.ink,
          fontSize: cell * 0.55,
        );
      }
      p.rrect(p.cell(board, 4, 4, 0, 1), 2, stroke: p.signal, width: 1.8);
    } else if (p.step == 2) {
      for (int r = 0; r < 4; r++) {
        for (int c = 0; c < 4; c++) {
          p.text(
            '${solution[r][c]}',
            p.cellCenter(board, 4, 4, r, c),
            color: p.ink,
            fontSize: cell * 0.55,
          );
        }
      }
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _futoshiki(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.68);
    final double cell = board.width / 4;
    p.grid(board, 4, 4, color: p.hair, width: 1.2);

    const List<List<int>> solution = <List<int>>[
      <int>[1, 2, 3, 4],
      <int>[3, 4, 1, 2],
      <int>[2, 1, 4, 3],
      <int>[4, 3, 2, 1],
    ];

    void drawSign(double gx, double gy, String sign) {
      final Offset centre = Offset(
        board.left + gx * cell,
        board.top + gy * cell,
      );
      p.circle(centre, cell * 0.26, fill: p.bg);
      p.text(
        sign,
        centre,
        color: p.step == 1 ? p.signal : p.ink,
        fontSize: cell * 0.54,
        weight: FontWeight.w700,
      );
    }

    drawSign(1, 0.5, '<');
    drawSign(3, 0.5, '<');
    drawSign(1, 2.5, '>');
    drawSign(0.5, 2, '>');
    drawSign(1.5, 2, '>');
    drawSign(2.5, 2, '<');

    if (p.step == 0) {
      const Map<int, int> givens = <int, int>{
        0: 1, // (0,0)
        10: 4, // (2,2)
        13: 3, // (3,1)
      };
      givens.forEach((int index, int value) {
        p.text(
          '$value',
          p.cellCenter(board, 4, 4, index ~/ 4, index % 4),
          color: p.ink,
          fontSize: cell * 0.55,
        );
      });
    } else if (p.step == 1) {
      final Rect selected = p.cell(board, 4, 4, 0, 1);
      p.canvas.drawRect(selected, p.fillPaint(p.signal.withValues(alpha: 0.2)));
      p.rrect(selected, 2, stroke: p.signal, width: 1.8);
      p.text(
        '2',
        selected.center,
        color: p.signal,
        fontSize: cell * 0.58,
        weight: FontWeight.w700,
      );
      const Map<int, int> givens = <int, int>{0: 1, 10: 4, 13: 3};
      givens.forEach((int index, int value) {
        p.text(
          '$value',
          p.cellCenter(board, 4, 4, index ~/ 4, index % 4),
          color: p.ink,
          fontSize: cell * 0.55,
        );
      });
    } else if (p.step == 2) {
      for (int r = 0; r < 4; r++) {
        for (int c = 0; c < 4; c++) {
          p.text(
            '${solution[r][c]}',
            p.cellCenter(board, 4, 4, r, c),
            color: p.ink,
            fontSize: cell * 0.55,
          );
        }
      }
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _galaxies(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.66);
    final double cell = board.width / 4;
    p.grid(board, 4, 4, color: p.hair, width: 1.2);

    // Dots sit at the centre vertex of each 2x2 block.
    const List<List<int>> dots = <List<int>>[
      <int>[1, 1],
      <int>[1, 3],
      <int>[3, 1],
      <int>[3, 3],
    ];
    Offset dotPoint(List<int> d) =>
        Offset(board.left + d[1] * cell, board.top + d[0] * cell);

    if (p.step == 1) {
      // Paint (0,0) and its mirror (1,1) about the dot at (1,1).
      final Rect first = p.cell(board, 4, 4, 0, 0);
      final Rect mirrored = p.cell(board, 4, 4, 1, 1);
      for (final Rect rect in <Rect>[first, mirrored]) {
        p.canvas.drawRect(rect, p.fillPaint(p.signal.withValues(alpha: 0.24)));
        p.rrect(rect.deflate(1.2), 2, stroke: p.signal, width: 1.6);
      }
      final Offset dot = dotPoint(<int>[1, 1]);
      p.dashedLine(
        first.center,
        mirrored.center,
        color: p.signal,
        width: 1.4,
        dash: 4,
        gap: 3,
      );
      p.circle(dot, math.max(4.5, cell * 0.16), stroke: p.signal, width: 2);
    } else if (p.step == 2) {
      // Each region is symmetric about its own 2x2 block centre.
      for (int block = 0; block < 4; block++) {
        final int br = (block ~/ 2) * 2;
        final int bc = (block % 2) * 2;
        for (int r = br; r < br + 2; r++) {
          for (int c = bc; c < bc + 2; c++) {
            if (block.isEven) {
              p.canvas.drawRect(
                p.cell(board, 4, 4, r, c),
                p.fillPaint(p.ink.withValues(alpha: 0.05)),
              );
            }
          }
        }
      }
      p.line(
        Offset(board.left + 2 * cell, board.top),
        Offset(board.left + 2 * cell, board.bottom),
        color: p.ink.withValues(alpha: 0.55),
        width: 2,
      );
      p.line(
        Offset(board.left, board.top + 2 * cell),
        Offset(board.right, board.top + 2 * cell),
        color: p.ink.withValues(alpha: 0.55),
        width: 2,
      );
    }

    for (final List<int> d in dots) {
      if (p.step == 1 && d[0] == 1 && d[1] == 1) continue;
      p.circle(dotPoint(d), math.max(3.6, cell * 0.13), fill: p.ink);
    }

    if (p.step == 2) {
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _signpost(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.66);
    final double cell = board.width / 4;
    p.grid(board, 4, 4, color: p.hair, width: 1.2);

    // Snake path from cell 1 to 16, one step per number.
    const List<List<int>> path = <List<int>>[
      <int>[3, 0],
      <int>[2, 0],
      <int>[1, 0],
      <int>[0, 0],
      <int>[0, 1],
      <int>[1, 1],
      <int>[2, 1],
      <int>[3, 1],
      <int>[3, 2],
      <int>[2, 2],
      <int>[1, 2],
      <int>[0, 2],
      <int>[0, 3],
      <int>[1, 3],
      <int>[2, 3],
      <int>[3, 3],
    ];

    if (p.step == 0) {
      for (int i = 0; i < path.length - 1; i++) {
        final Offset from = p.cellCenter(board, 4, 4, path[i][0], path[i][1]);
        final Offset to = p.cellCenter(
          board,
          4,
          4,
          path[i + 1][0],
          path[i + 1][1],
        );
        final Offset dir = (to - from);
        final Offset unit = dir / dir.distance;
        final Offset start = from + unit * cell * 0.12;
        final Offset end = to - unit * cell * 0.16;
        p.arrow(start, end, color: p.muted, width: 1.2, head: 3.5);
      }
      p.text(
        '1',
        p.cellCenter(board, 4, 4, 3, 0),
        color: p.ink,
        fontSize: cell * 0.55,
        weight: FontWeight.w700,
      );
    } else if (p.step == 1) {
      for (int i = 0; i < path.length - 1; i++) {
        final Offset from = p.cellCenter(board, 4, 4, path[i][0], path[i][1]);
        final Offset to = p.cellCenter(
          board,
          4,
          4,
          path[i + 1][0],
          path[i + 1][1],
        );
        final Offset dir = to - from;
        final Offset unit = dir / dir.distance;
        p.arrow(
          from + unit * cell * 0.12,
          to - unit * cell * 0.16,
          color: i == 0 ? p.signal : p.muted.withValues(alpha: 0.6),
          width: i == 0 ? 2 : 1.2,
          head: i == 0 ? 5 : 3.5,
        );
      }
      p.text(
        '1',
        p.cellCenter(board, 4, 4, 3, 0),
        color: p.signal,
        fontSize: cell * 0.58,
        weight: FontWeight.w700,
      );
      final Rect next = p.cell(board, 4, 4, 2, 0);
      p.rrect(next, 2, stroke: p.signal, width: 1.8);
      p.text(
        '2',
        next.center,
        color: p.signal,
        fontSize: cell * 0.58,
        weight: FontWeight.w700,
      );
    } else if (p.step == 2) {
      final Path chain = Path();
      for (int i = 0; i < path.length; i++) {
        final Offset pt = p.cellCenter(board, 4, 4, path[i][0], path[i][1]);
        if (i == 0) {
          chain.moveTo(pt.dx, pt.dy);
        } else {
          chain.lineTo(pt.dx, pt.dy);
        }
      }
      p.canvas.drawPath(
        chain,
        p.strokePaint(p.signal.withValues(alpha: 0.4), cell * 0.12),
      );
      for (int i = 0; i < path.length; i++) {
        p.text(
          '${i + 1}',
          p.cellCenter(board, 4, 4, path[i][0], path[i][1]),
          color: p.ink,
          fontSize: cell * 0.44,
          weight: FontWeight.w700,
        );
      }
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _inertia(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.62);
    final double cell = board.width / 6;
    p.grid(board, 6, 6, color: p.hair, width: 1);

    const Set<int> walls = <int>{
      4 * 6 + 5, // (4,5) stops the right slide on the gem
      0 * 6 + 4, // (0,4) stops the upward slide on the second gem
      2 * 6 + 2, // (2,2)
    };
    const List<List<int>> mines = <List<int>>[
      <int>[1, 2],
      <int>[3, 1],
      <int>[5, 5],
    ];
    const List<List<int>> gems = <List<int>>[
      <int>[4, 4],
      <int>[1, 4],
    ];

    for (final int index in walls) {
      final Rect rect = p.cell(board, 6, 6, index ~/ 6, index % 6).deflate(1.2);
      p.rrect(rect, 2, fill: p.ink.withValues(alpha: 0.8));
    }

    for (final List<int> mine in mines) {
      final Offset centre = p.cellCenter(board, 6, 6, mine[0], mine[1]);
      p.circle(centre, cell * 0.22, fill: p.conflict);
      for (int k = 0; k < 8; k++) {
        final double angle = k * math.pi / 4;
        p.line(
          centre + Offset(math.cos(angle), math.sin(angle)) * cell * 0.26,
          centre + Offset(math.cos(angle), math.sin(angle)) * cell * 0.36,
          color: p.conflict,
          width: 1.2,
        );
      }
    }

    if (p.step == 0) {
      for (final List<int> gem in gems) {
        p.diamond(
          p.cellCenter(board, 6, 6, gem[0], gem[1]),
          cell * 0.24,
          fill: p.valid,
        );
      }
      p.circle(p.cellCenter(board, 6, 6, 4, 0), cell * 0.3, fill: p.signal);
    } else if (p.step == 1) {
      p.diamond(p.cellCenter(board, 6, 6, 4, 4), cell * 0.24, fill: p.valid);
      p.diamond(p.cellCenter(board, 6, 6, 1, 4), cell * 0.24, fill: p.valid);
      final Offset from = p.cellCenter(board, 6, 6, 4, 0);
      final Offset to = p.cellCenter(board, 6, 6, 4, 4);
      p.dashedLine(
        from + Offset(cell * 0.3, 0),
        to - Offset(cell * 0.25, 0),
        color: p.signal,
        width: 1.8,
        dash: 4,
        gap: 3,
      );
      p.arrow(
        from + Offset(cell * 0.35, 0),
        to - Offset(cell * 0.32, 0),
        color: p.signal,
        width: 2,
        head: 5,
      );
      p.circle(from, cell * 0.3, fill: p.signal);
      p.circle(
        from,
        cell * 0.4,
        stroke: p.signal.withValues(alpha: 0.4),
        width: 1.4,
      );
    } else if (p.step == 2) {
      final Offset start = p.cellCenter(board, 6, 6, 4, 0);
      final Offset first = p.cellCenter(board, 6, 6, 4, 4);
      final Offset last = p.cellCenter(board, 6, 6, 1, 4);
      final Path path = Path()
        ..moveTo(start.dx, start.dy)
        ..lineTo(first.dx, first.dy)
        ..lineTo(last.dx, last.dy);
      p.canvas.drawPath(
        path,
        p.strokePaint(p.signal.withValues(alpha: 0.45), 2),
      );
      p.circle(last, cell * 0.3, fill: p.signal);
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _lightsOut(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.66);
    final double cell = board.width / 4;
    p.grid(board, 4, 4, color: p.hair, width: 1.2);

    Set<int> lit = <int>{};
    if (p.step == 0) {
      lit = <int>{1, 5, 9, 10}; // (0,1), (1,1), (2,1), (2,2)
    } else if (p.step == 1) {
      lit = <int>{4, 6, 10}; // result of tapping (1,1)
    }

    if (p.step == 1) {
      const List<int> plus = <int>[5, 1, 9, 4, 6];
      for (final int index in plus) {
        p.canvas.drawRect(
          p.cell(board, 4, 4, index ~/ 4, index % 4),
          p.fillPaint(p.signal.withValues(alpha: 0.12)),
        );
      }
    }

    for (final int index in lit) {
      final Rect rect = p.cell(board, 4, 4, index ~/ 4, index % 4).deflate(2.2);
      p.rrect(rect, 3, fill: p.signal.withValues(alpha: 0.85));
    }

    if (p.step == 1) {
      final Rect tapped = p.cell(board, 4, 4, 1, 1);
      p.rrect(tapped, 3, stroke: p.signal, width: 2);
      p.line(
        tapped.center + Offset(0, -cell * 0.2),
        tapped.center + Offset(0, cell * 0.2),
        color: p.signal,
        width: 1.4,
      );
      p.line(
        tapped.center + Offset(-cell * 0.2, 0),
        tapped.center + Offset(cell * 0.2, 0),
        color: p.signal,
        width: 1.4,
      );
    } else if (p.step == 2) {
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _pegs(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.66);
    final double cell = board.width / 5;
    p.grid(board, 5, 5, color: p.hair.withValues(alpha: 0.35), width: 1);

    bool valid(int r, int c) {
      if (r < 0 || r >= 5 || c < 0 || c >= 5) return false;
      final bool corner = (r == 0 || r == 4) && (c == 0 || c == 4);
      return !corner;
    }

    final List<List<int>> pegs = <List<int>>[];
    if (p.step == 0 || p.step == 1) {
      for (int r = 0; r < 5; r++) {
        for (int c = 0; c < 5; c++) {
          if (!valid(r, c)) continue;
          if (r == 2 && c == 2) continue;
          pegs.add(<int>[r, c]);
        }
      }
    }

    for (int r = 0; r < 5; r++) {
      for (int c = 0; c < 5; c++) {
        if (!valid(r, c)) continue;
        final Offset centre = p.cellCenter(board, 5, 5, r, c);
        p.circle(centre, cell * 0.16, stroke: p.hair, width: 1.2);
      }
    }

    if (p.step < 2) {
      for (final List<int> peg in pegs) {
        final bool active = p.step == 1 && peg[0] == 2 && peg[1] == 0;
        p.circle(
          p.cellCenter(board, 5, 5, peg[0], peg[1]),
          cell * 0.34,
          fill: active ? p.signal : p.ink,
        );
      }
      if (p.step == 1) {
        final Offset from = p.cellCenter(board, 5, 5, 2, 0);
        final Offset to = p.cellCenter(board, 5, 5, 2, 2);
        p.arrow(
          from + Offset(cell * 0.34, 0),
          to - Offset(cell * 0.28, 0),
          color: p.signal,
          width: 2,
          head: 5,
        );
        p.circle(to, cell * 0.38, stroke: p.signal, width: 2);
        p.rrect(
          p.cell(board, 5, 5, 2, 2),
          3,
          stroke: p.signal.withValues(alpha: 0.4),
        );
      }
    } else {
      final Offset centre = p.cellCenter(board, 5, 5, 2, 2);
      p.circle(centre, cell * 0.34, fill: p.valid);
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _klotski(_GuidePen p) {
    final Rect a = _wideArea(p);
    final double boardH = a.height * 0.98;
    final double cell = boardH / 5;
    final Rect board = Rect.fromCenter(
      center: a.center,
      width: cell * 4,
      height: cell * 5,
    );

    // Exit zone at the bottom middle (row 4, columns 1-2).
    final Rect exit = Rect.fromLTWH(
      board.left + cell,
      board.top + cell * 4,
      cell * 2,
      cell,
    );
    p.dashedLine(exit.topLeft, exit.topRight, color: p.valid, width: 1.4);
    p.dashedLine(exit.bottomLeft, exit.bottomRight, color: p.valid, width: 1.4);
    p.dashedLine(exit.topLeft, exit.bottomLeft, color: p.valid, width: 1.4);
    p.dashedLine(exit.topRight, exit.bottomRight, color: p.valid, width: 1.4);
    p.grid(board, 5, 4, color: p.hair.withValues(alpha: 0.5), width: 1);

    void block(
      int row,
      int col,
      int rows,
      int cols, {
      bool hero = false,
      bool winning = false,
    }) {
      final Rect rect = Rect.fromLTWH(
        board.left + col * cell,
        board.top + row * cell,
        cols * cell,
        rows * cell,
      ).deflate(1.6);
      p.rrect(
        rect,
        4,
        fill: hero
            ? (winning
                ? p.valid.withValues(alpha: 0.25)
                : p.signal.withValues(alpha: 0.2))
            : p.ink.withValues(alpha: 0.10),
        stroke: hero
            ? (winning ? p.valid : p.signal)
            : p.ink.withValues(alpha: 0.5),
        width: hero ? 2 : 1.3,
      );
      if (hero && winning) {
        p.check(
          rect.center,
          math.min(rect.width, rect.height) * 0.28,
          color: p.valid,
        );
      }
    }

    if (p.step == 2) {
      block(0, 0, 2, 1);
      block(0, 3, 2, 1);
      block(2, 0, 1, 1);
      block(2, 1, 1, 1);
      block(2, 2, 1, 1);
      block(2, 3, 1, 1);
      block(3, 1, 2, 2, hero: true, winning: true);
    } else {
      block(0, 0, 2, 1);
      block(0, 1, 2, 2, hero: true);
      block(0, 3, 2, 1);
      block(2, 0, 1, 2);
      block(2, 2, 1, 2);
      block(3, 0, 1, 1);
      block(3, 3, 1, 1);
      if (p.step == 1) {
        p.rrect(
          Rect.fromLTWH(
            board.left + cell,
            board.top + cell * 3,
            cell * 2,
            cell,
          ).deflate(2),
          3,
          stroke: p.signal,
          width: 1.6,
        );
        p.arrow(
          Offset(board.center.dx, board.top + cell * 2 - 3),
          Offset(board.center.dx, board.top + cell * 3 + cell * 0.3),
          color: p.signal,
          width: 2,
          head: 5,
        );
      }
    }
  }

  void _blockEscape(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.66);
    final double cell = board.width / 6;
    p.grid(board, 6, 6, color: p.hair, width: 1.1);

    // Exit gate on the right edge at row 2.
    final Rect gate = Rect.fromLTWH(
      board.right - 2,
      board.top + cell * 2,
      2,
      cell,
    );
    p.rrect(gate.inflate(0.5), 1, fill: p.valid);

    void block(
      int row,
      int col,
      int rows,
      int cols, {
      bool target = false,
      bool blocker = false,
    }) {
      final Rect rect = Rect.fromLTWH(
        board.left + col * cell,
        board.top + row * cell,
        cols * cell,
        rows * cell,
      ).deflate(1.5);
      p.rrect(
        rect,
        3,
        fill: target
            ? p.signal.withValues(alpha: 0.22)
            : p.ink.withValues(alpha: 0.10),
        stroke: target
            ? p.signal
            : blocker
                ? p.conflict
                : p.ink.withValues(alpha: 0.5),
        width: target || blocker ? 2 : 1.2,
      );
    }

    if (p.step == 2) {
      block(0, 0, 2, 1);
      block(0, 2, 1, 2);
      block(1, 1, 2, 1);
      block(3, 2, 2, 1);
      block(4, 0, 1, 2);
      block(2, 4, 1, 2, target: true);
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    } else {
      block(0, 0, 2, 1);
      block(0, 2, 1, 2);
      block(1, 1, 2, 1);
      block(4, 0, 1, 2);
      block(3, 4, 2, 1);
      if (p.step == 1) {
        block(1, 4, 2, 1, blocker: true);
        block(2, 1, 1, 2, target: true);
        p.arrow(
          Offset(board.left + cell * 4, board.top + cell * 1 - 4),
          Offset(board.left + cell * 4, board.top + cell * 0.45),
          color: p.conflict,
          width: 1.8,
          head: 4.5,
        );
        p.arrow(
          Offset(board.left + cell * 3.05, board.top + cell * 2.5),
          Offset(board.right - 4, board.top + cell * 2.5),
          color: p.signal,
          width: 2,
          head: 5,
        );
      } else {
        block(2, 1, 1, 2, target: true);
      }
    }
  }

  // ---------------------------------------------------------------- motifs

  void _paintMotif(_GuidePen p, GamePreviewKind kind) {
    switch (kind) {
      case GamePreviewKind.grid:
        _motifGrid(p);
        return;
      case GamePreviewKind.maze:
        _motifMaze(p);
        return;
      case GamePreviewKind.ball:
        _motifBall(p);
        return;
      case GamePreviewKind.path:
        _motifPath(p);
        return;
      case GamePreviewKind.arrows:
        _motifArrows(p);
        return;
      case GamePreviewKind.bars:
        _motifBars(p);
        return;
      case GamePreviewKind.stack:
        _motifStack(p);
        return;
      case GamePreviewKind.shapes:
        _motifShapes(p);
        return;
      case GamePreviewKind.dots:
        _motifDots(p);
        return;
      case GamePreviewKind.cards:
        _motifCards(p);
        return;
      case GamePreviewKind.target:
        _motifTarget(p);
        return;
      case GamePreviewKind.word:
        _motifWord(p);
        return;
      case GamePreviewKind.letters:
      case GamePreviewKind.numbers:
      case GamePreviewKind.clock:
        _motifGrid(p);
        return;
    }
  }

  void _motifGrid(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.62);
    p.grid(board, 5, 5, color: p.hair, width: 1.2);
    const Set<int> filled = <int>{0, 2, 8, 11, 14, 16, 19, 22};

    if (p.step == 1) {
      final Rect target = p.cell(board, 5, 5, 1, 1);
      p.canvas.drawRect(target, p.fillPaint(p.signal.withValues(alpha: 0.22)));
      p.rrect(target, 2, stroke: p.signal, width: 1.8);
    }

    for (final int index in filled) {
      p.rrect(
        p.cell(board, 5, 5, index ~/ 5, index % 5).deflate(2),
        2,
        fill: p.ink.withValues(alpha: 0.8),
      );
    }

    if (p.step == 2) {
      for (final int index in const <int>{1, 5, 6, 7, 12, 13, 17, 18, 23}) {
        p.rrect(
          p.cell(board, 5, 5, index ~/ 5, index % 5).deflate(2),
          2,
          fill: p.ink.withValues(alpha: 0.55),
        );
      }
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _motifMaze(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.62);
    final double cell = board.width / 5;

    const List<List<int>> path = <List<int>>[
      <int>[4, 0],
      <int>[3, 0],
      <int>[3, 1],
      <int>[3, 2],
      <int>[2, 2],
      <int>[1, 2],
      <int>[1, 3],
      <int>[1, 4],
      <int>[0, 4],
    ];
    final Set<int> pathSet = <int>{
      for (final List<int> c in path) c[0] * 5 + c[1],
    };

    for (int r = 0; r < 5; r++) {
      for (int c = 0; c < 5; c++) {
        final Rect rect = p.cell(board, 5, 5, r, c).deflate(1);
        if (!pathSet.contains(r * 5 + c)) {
          p.rrect(rect, 2, fill: p.ink.withValues(alpha: 0.78));
        } else {
          p.rrect(rect, 2, fill: p.bg, stroke: p.hair, width: 1);
        }
      }
    }

    final Offset start = p.cellCenter(board, 5, 5, 4, 0);
    final Offset exit = p.cellCenter(board, 5, 5, 0, 4);

    if (p.step == 0) {
      p.circle(start, cell * 0.26, fill: p.signal);
      p.circle(exit, cell * 0.26, stroke: p.ink, width: 2);
    } else if (p.step == 1) {
      p.circle(start, cell * 0.24, fill: p.signal);
      final Path partial = Path()
        ..moveTo(start.dx, start.dy)
        ..lineTo(
          p.cellCenter(board, 5, 5, 3, 0).dx,
          p.cellCenter(board, 5, 5, 3, 0).dy,
        )
        ..lineTo(
          p.cellCenter(board, 5, 5, 3, 1).dx,
          p.cellCenter(board, 5, 5, 3, 1).dy,
        )
        ..lineTo(
          p.cellCenter(board, 5, 5, 3, 2).dx,
          p.cellCenter(board, 5, 5, 3, 2).dy,
        )
        ..lineTo(
          p.cellCenter(board, 5, 5, 2, 2).dx,
          p.cellCenter(board, 5, 5, 2, 2).dy,
        );
      p.canvas.drawPath(
        partial,
        p.strokePaint(p.signal, math.max(2, cell * 0.16)),
      );
      p.circle(
        p.cellCenter(board, 5, 5, 2, 2),
        cell * 0.2,
        stroke: p.signal,
        width: 1.8,
      );
      p.circle(exit, cell * 0.24, stroke: p.ink, width: 2);
    } else {
      final Path full = Path();
      for (int i = 0; i < path.length; i++) {
        final Offset pt = p.cellCenter(board, 5, 5, path[i][0], path[i][1]);
        if (i == 0) {
          full.moveTo(pt.dx, pt.dy);
        } else {
          full.lineTo(pt.dx, pt.dy);
        }
      }
      p.canvas.drawPath(full, p.strokePaint(p.ink, math.max(2, cell * 0.16)));
      p.circle(exit, cell * 0.28, fill: p.valid);
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _motifBall(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.62);
    final double cell = board.width / 5;
    p.grid(board, 5, 5, color: p.hair, width: 1.2);

    const Set<int> walls = <int>{4, 9, 19, 24};
    for (final int index in walls) {
      p.rrect(
        p.cell(board, 5, 5, index ~/ 5, index % 5).deflate(1.5),
        2,
        fill: p.ink.withValues(alpha: 0.78),
      );
    }

    final Offset start = p.cellCenter(board, 5, 5, 2, 0);
    final Offset target = p.cellCenter(board, 5, 5, 2, 4);
    p.circle(target, cell * 0.28, stroke: p.hair, width: 1.6);

    if (p.step == 0) {
      p.circle(start, cell * 0.3, fill: p.signal);
    } else if (p.step == 1) {
      p.dashedLine(
        start + Offset(cell * 0.3, 0),
        target - Offset(cell * 0.28, 0),
        color: p.signal,
        width: 1.6,
        dash: 4,
        gap: 3,
      );
      p.arrow(
        start + Offset(cell * 0.35, 0),
        target - Offset(cell * 0.32, 0),
        color: p.signal,
        width: 2,
        head: 5,
      );
      p.circle(start, cell * 0.3, fill: p.signal);
      p.circle(target, cell * 0.22, stroke: p.signal, width: 1.8);
    } else {
      p.circle(target, cell * 0.3, fill: p.signal);
      p.circle(target, cell * 0.42, stroke: p.valid, width: 1.8);
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _motifPath(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.66);
    final double stepX = board.width / 3;
    final double stepY = board.height / 3;
    Offset pt(int r, int c) =>
        Offset(board.left + c * stepX, board.top + r * stepY);

    for (int r = 0; r < 4; r++) {
      for (int c = 0; c < 4; c++) {
        p.circle(pt(r, c), math.max(2.2, stepX * 0.055), fill: p.muted);
      }
    }

    const List<List<int>> path = <List<int>>[
      <int>[0, 0],
      <int>[0, 1],
      <int>[1, 1],
      <int>[1, 2],
      <int>[2, 2],
      <int>[2, 3],
      <int>[3, 3],
    ];

    Offset scaled(List<int> c) => pt(c[0], c[1]);

    if (p.step == 0) {
      p.circle(scaled(path.first), stepX * 0.18, stroke: p.signal, width: 2);
      p.circle(scaled(path.last), stepX * 0.18, stroke: p.ink, width: 2);
    } else if (p.step == 1) {
      final Path partial = Path()
        ..moveTo(scaled(path[0]).dx, scaled(path[0]).dy)
        ..lineTo(scaled(path[1]).dx, scaled(path[1]).dy)
        ..lineTo(scaled(path[2]).dx, scaled(path[2]).dy)
        ..lineTo(scaled(path[3]).dx, scaled(path[3]).dy);
      p.canvas.drawPath(
        partial,
        p.strokePaint(p.signal, math.max(2, stepX * 0.12)),
      );
      p.circle(scaled(path.first), stepX * 0.18, fill: p.signal);
      p.circle(scaled(path[3]), stepX * 0.17, stroke: p.signal, width: 1.8);
      p.circle(scaled(path.last), stepX * 0.18, stroke: p.ink, width: 2);
    } else {
      final Path full = Path();
      for (int i = 0; i < path.length; i++) {
        final Offset o = scaled(path[i]);
        if (i == 0) {
          full.moveTo(o.dx, o.dy);
        } else {
          full.lineTo(o.dx, o.dy);
        }
      }
      p.canvas.drawPath(full, p.strokePaint(p.ink, math.max(2, stepX * 0.13)));
      p.circle(scaled(path.first), stepX * 0.18, fill: p.valid);
      p.circle(scaled(path.last), stepX * 0.18, fill: p.valid);
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _motifArrows(_GuidePen p) {
    final Rect a = _wideArea(p);
    final double side = math.min(a.height * 0.72, a.width * 0.36);
    final Rect left = Rect.fromCenter(
      center: Offset(a.left + a.width * 0.28, a.center.dy),
      width: side,
      height: side,
    );
    final Rect right = Rect.fromCenter(
      center: Offset(a.left + a.width * 0.72, a.center.dy),
      width: side,
      height: side,
    );
    final double cs = side / 3;
    const List<List<int>> cells = <List<int>>[
      <int>[0, 0],
      <int>[1, 0],
      <int>[2, 0],
      <int>[2, 1],
    ];

    void shape(
      Rect grid, {
      required Color stroke,
      required Color fill,
      bool rotated = false,
    }) {
      for (final List<int> c in cells) {
        final int r = rotated ? c[1] : c[0];
        final int col = rotated ? 2 - c[0] : c[1];
        final Rect rect = Rect.fromLTWH(
          grid.left + col * cs,
          grid.top + r * cs,
          cs,
          cs,
        ).deflate(2);
        p.rrect(rect, 3, fill: fill, stroke: stroke, width: 1.4);
      }
    }

    if (p.step == 0) {
      shape(left, stroke: p.ink, fill: p.ink.withValues(alpha: 0.16));
      shape(right, stroke: p.hair, fill: Colors.transparent, rotated: true);
    } else if (p.step == 1) {
      shape(left, stroke: p.ink, fill: p.ink.withValues(alpha: 0.16));
      shape(
        right,
        stroke: p.signal,
        fill: p.signal.withValues(alpha: 0.16),
        rotated: true,
      );
      p.curvedArrow(
        Offset(left.right + 6, left.center.dy),
        Offset(a.center.dx, a.top + 8),
        Offset(right.left - 6, right.center.dy),
        color: p.signal,
        width: 2,
      );
    } else {
      shape(left, stroke: p.ink, fill: p.ink.withValues(alpha: 0.16));
      shape(
        right,
        stroke: p.valid,
        fill: p.valid.withValues(alpha: 0.2),
        rotated: true,
      );
      p.check(Offset(a.right - 6, a.top + 6), 9, color: p.valid);
    }
  }

  void _motifBars(_GuidePen p) {
    final Rect a = _wideArea(p);
    final Offset fulcrum = Offset(a.center.dx, a.bottom - 22);
    final double halfBeam = math.min(a.width * 0.32, 78);
    final double angle = p.step == 2 ? 0 : -0.16;
    final Offset beamCenter = Offset(a.center.dx, a.top + a.height * 0.45);

    final Path stand = Path()
      ..moveTo(fulcrum.dx, fulcrum.dy)
      ..lineTo(fulcrum.dx - 12, fulcrum.dy + 14)
      ..lineTo(fulcrum.dx + 12, fulcrum.dy + 14)
      ..close();
    p.canvas.drawPath(stand, p.fillPaint(p.ink.withValues(alpha: 0.75)));

    final Offset leftEnd = beamCenter +
        Offset(math.cos(angle) * -halfBeam, math.sin(angle) * -halfBeam);
    final Offset rightEnd = beamCenter +
        Offset(math.cos(angle) * halfBeam, math.sin(angle) * halfBeam);
    p.line(leftEnd, rightEnd, color: p.ink, width: 3);
    p.circle(beamCenter, 4, fill: p.ink);

    void weight(Offset at, int count, {bool active = false}) {
      for (int i = 0; i < count; i++) {
        final Rect r = Rect.fromCenter(
          center: at - Offset(0, 8 + i * 11),
          width: 16,
          height: 9,
        );
        p.rrect(
          r,
          2,
          fill: active
              ? p.signal.withValues(alpha: 0.3)
              : p.ink.withValues(alpha: 0.2),
          stroke: active ? p.signal : p.ink.withValues(alpha: 0.6),
          width: 1.3,
        );
      }
    }

    final int leftCount = p.step == 2 ? 2 : 2;
    final int rightCount = p.step == 2 ? 2 : 1;
    weight(leftEnd, leftCount);
    weight(rightEnd, rightCount);

    if (p.step == 1) {
      p.arrow(
        rightEnd + const Offset(-2, -30),
        rightEnd + const Offset(14, -30),
        color: p.signal,
        width: 2,
        head: 5,
      );
    } else if (p.step == 2) {
      p.check(Offset(a.right - 6, a.top + 6), 9, color: p.valid);
    }
  }

  void _motifStack(_GuidePen p) {
    final Rect a = _wideArea(p);
    const int stacks = 4;
    const double gap = 14;
    final double slotW = math.min(32, (a.width - gap * 3) / stacks);
    final double slotH = a.height * 0.84;
    final double totalW = slotW * stacks + gap * (stacks - 1);
    final double startX = a.center.dx - totalW / 2;
    final double top = a.bottom - slotH;

    List<List<Color>> pieces;
    if (p.step == 0) {
      pieces = <List<Color>>[
        <Color>[p.ink.withValues(alpha: 0.75), p.muted, p.signal],
        <Color>[p.muted, p.signal],
        <Color>[],
        <Color>[p.signal, p.ink.withValues(alpha: 0.75)],
      ];
    } else if (p.step == 1) {
      pieces = <List<Color>>[
        <Color>[p.ink.withValues(alpha: 0.75), p.muted],
        <Color>[p.muted, p.signal],
        <Color>[],
        <Color>[p.signal, p.ink.withValues(alpha: 0.75), p.signal],
      ];
    } else {
      pieces = <List<Color>>[
        <Color>[p.ink.withValues(alpha: 0.75), p.ink.withValues(alpha: 0.75)],
        <Color>[p.muted, p.muted],
        <Color>[p.signal, p.signal],
        <Color>[],
      ];
    }

    final double pieceH = (slotH - 8) / 3;
    for (int i = 0; i < stacks; i++) {
      final Rect slot = Rect.fromLTWH(
        startX + i * (slotW + gap),
        top,
        slotW,
        slotH,
      );
      p.rrect(slot, 6, stroke: p.hair.withValues(alpha: 0.8), width: 1.2);
      for (int j = 0; j < pieces[i].length; j++) {
        final Rect piece = Rect.fromLTWH(
          slot.left + 3,
          slot.bottom - (j + 1) * pieceH,
          slotW - 6,
          pieceH - 3,
        );
        final bool active = p.step == 1 && i == 3 && j == pieces[i].length - 1;
        p.rrect(piece, 3, fill: active ? p.signal : pieces[i][j]);
      }
    }

    if (p.step == 1) {
      final double fromX = startX + 3 * (slotW + gap) + slotW * 0.5;
      final double toX = startX + 2 * (slotW + gap) + slotW * 0.5;
      p.curvedArrow(
        Offset(fromX, top - 6),
        Offset((fromX + toX) / 2, top - 28),
        Offset(toX, top - 6),
        color: p.signal,
        width: 2,
      );
    } else if (p.step == 2) {
      p.check(Offset(a.right - 6, a.top + 6), 9, color: p.valid);
    }
  }

  void _motifShapes(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.66);
    final double half = board.width / 2;
    final Rect target = Rect.fromCenter(
      center: board.center,
      width: board.width * 0.58,
      height: board.height * 0.58,
    );
    p.rrect(target, 4, stroke: p.hair, width: 1.8);

    final double pieceW = target.width / 2;
    final Rect leftPiece = Rect.fromLTWH(
      target.left,
      target.top,
      pieceW,
      target.height,
    );
    final Rect rightPiece = Rect.fromLTWH(
      target.left + pieceW,
      target.top,
      pieceW,
      target.height,
    );

    if (p.step == 0) {
      p.rrect(
        leftPiece.inflate(-2),
        3,
        fill: p.ink.withValues(alpha: 0.16),
        stroke: p.ink,
        width: 1.4,
      );
      final Rect loose = Rect.fromLTWH(
        board.right - half * 0.65,
        board.bottom - half * 0.35,
        pieceW * 0.8,
        target.height * 0.4,
      );
      p.rrect(
        loose,
        3,
        fill: p.signal.withValues(alpha: 0.18),
        stroke: p.signal,
        width: 1.5,
      );
    } else if (p.step == 1) {
      p.rrect(
        leftPiece.inflate(-2),
        3,
        fill: p.ink.withValues(alpha: 0.16),
        stroke: p.ink,
        width: 1.4,
      );
      p.rrect(
        rightPiece.inflate(-2),
        3,
        fill: p.signal.withValues(alpha: 0.2),
        stroke: p.signal,
        width: 1.8,
      );
      p.arrow(
        Offset(board.right - 2, board.bottom - 2),
        Offset(rightPiece.center.dx + 8, rightPiece.center.dy + 10),
        color: p.signal,
        width: 1.8,
        head: 5,
      );
    } else {
      p.rrect(
        leftPiece.inflate(-2),
        3,
        fill: p.ink.withValues(alpha: 0.16),
        stroke: p.ink,
        width: 1.4,
      );
      p.rrect(
        rightPiece.inflate(-2),
        3,
        fill: p.signal.withValues(alpha: 0.2),
        stroke: p.valid,
        width: 1.8,
      );
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _motifDots(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.66);
    final double stepX = board.width / 2;
    final double stepY = board.height / 2;
    Offset pt(int r, int c) =>
        Offset(board.left + c * stepX, board.top + r * stepY);

    const List<List<int>> order = <List<int>>[
      <int>[0, 0],
      <int>[0, 2],
      <int>[2, 2],
      <int>[2, 0],
      <int>[1, 1],
    ];

    for (int r = 0; r < 3; r++) {
      for (int c = 0; c < 3; c++) {
        p.circle(pt(r, c), 3.4, fill: p.hair);
      }
    }

    if (p.step == 0) {
      p.circle(pt(order.first[0], order.first[1]), 5.5, fill: p.signal);
    } else if (p.step == 1) {
      p.line(
        pt(order[0][0], order[0][1]),
        pt(order[1][0], order[1][1]),
        color: p.signal,
        width: 2.2,
      );
      p.circle(pt(order[0][0], order[0][1]), 5, fill: p.signal);
      p.circle(pt(order[1][0], order[1][1]), 5, fill: p.signal);
      p.circle(pt(order[2][0], order[2][1]), 5.5, stroke: p.signal, width: 2);
    } else {
      final Path path = Path()
        ..moveTo(
          pt(order[0][0], order[0][1]).dx,
          pt(order[0][0], order[0][1]).dy,
        );
      for (int i = 1; i < order.length; i++) {
        final Offset o = pt(order[i][0], order[i][1]);
        path.lineTo(o.dx, o.dy);
      }
      p.canvas.drawPath(path, p.strokePaint(p.signal, 2.2));
      for (final List<int> o in order) {
        p.circle(pt(o[0], o[1]), 4.5, fill: p.signal);
      }
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _motifCards(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.66);
    final double gap = 10;
    final double cardW = (board.width - gap) / 2;
    final double cardH = (board.height - gap) / 2;

    Rect cardRect(int r, int c) => Rect.fromLTWH(
          board.left + c * (cardW + gap),
          board.top + r * (cardH + gap),
          cardW,
          cardH,
        );

    final List<int> symbols = <int>[0, 1, 0, 1];

    for (int i = 0; i < 4; i++) {
      final int r = i ~/ 2;
      final int c = i % 2;
      final Rect rect = cardRect(r, c).deflate(2);
      final bool faceUp = p.step >= 1 && (p.step == 2 || i < 2);
      final bool active = p.step == 1 && i < 2;
      p.rrect(
        rect,
        5,
        fill: faceUp ? p.bg : p.ink.withValues(alpha: 0.08),
        stroke: active ? p.signal : p.hair,
        width: active ? 2 : 1.2,
      );
      if (faceUp) {
        if (symbols[i] == 0) {
          p.circle(rect.center, cardW * 0.16, stroke: p.ink, width: 2);
        } else {
          p.diamond(rect.center, cardW * 0.19, stroke: p.ink, width: 2);
        }
      }
    }

    if (p.step == 1) {
      p.line(
        cardRect(0, 0).center,
        cardRect(0, 1).center,
        color: p.signal.withValues(alpha: 0.5),
        width: 1.6,
      );
    } else if (p.step == 2) {
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }
  }

  void _motifTarget(_GuidePen p) {
    final Rect a = _wideArea(p);
    final Offset centre = a.center;
    final double radius = math.min(a.height * 0.42, a.width * 0.25);
    for (final double f in <double>[1, 0.66, 0.33]) {
      p.circle(centre, radius * f, stroke: p.hair, width: 1.6);
    }
    p.line(
      centre - Offset(radius, 0),
      centre + Offset(radius, 0),
      color: p.hair,
      width: 1,
    );
    p.line(
      centre - Offset(0, radius),
      centre + Offset(0, radius),
      color: p.hair,
      width: 1,
    );

    if (p.step == 0) {
      p.circle(
        centre + Offset(radius * 0.7, -radius * 0.7),
        math.max(4, radius * 0.13),
        fill: p.signal,
      );
    } else if (p.step == 1) {
      final Offset mark = centre + Offset(radius * 0.45, -radius * 0.45);
      p.dashedLine(mark, centre, color: p.signal, width: 1.8, dash: 4, gap: 3);
      p.arrow(
        mark,
        centre - Offset(0, radius * 0.06),
        color: p.signal,
        width: 2,
        head: 5,
      );
      p.circle(mark, math.max(4, radius * 0.13), fill: p.signal);
    } else {
      p.circle(centre, math.max(5, radius * 0.16), fill: p.signal);
      p.circle(centre, radius * 0.25, stroke: p.valid, width: 2);
      p.check(Offset(a.right - 6, a.top + 6), 9, color: p.valid);
    }
  }

  void _motifWord(_GuidePen p) {
    final Rect board = _squareArea(p, widthFactor: 0.62);
    final double cell = board.width / 5;
    p.grid(board, 5, 5, color: p.hair, width: 1.1);

    const List<String> rows = <String>[
      'PUZZL',
      'STACK',
      'MAZES',
      'WORDS',
      'QUEST',
    ];

    if (p.step == 1) {
      for (int c = 0; c < 5; c++) {
        p.canvas.drawRect(
          p.cell(board, 5, 5, 1, c),
          p.fillPaint(p.signal.withValues(alpha: 0.2)),
        );
      }
      final Path line = Path();
      for (int c = 0; c < 5; c++) {
        final Offset o = p.cellCenter(board, 5, 5, 1, c);
        if (c == 0) {
          line.moveTo(o.dx, o.dy);
        } else {
          line.lineTo(o.dx, o.dy);
        }
      }
      p.canvas.drawPath(line, p.strokePaint(p.signal, 1.6));
    } else if (p.step == 2) {
      final Rect row = p.cell(board, 5, 5, 1, 0);
      final Rect span = Rect.fromLTWH(
        row.left,
        row.top,
        board.width,
        row.height,
      );
      p.rrect(
        span.deflate(1.5),
        3,
        fill: p.valid.withValues(alpha: 0.14),
        stroke: p.valid,
        width: 1.8,
      );
      p.check(Offset(board.right + 2, board.top + 2), 9, color: p.valid);
    }

    for (int r = 0; r < 5; r++) {
      for (int c = 0; c < 5; c++) {
        p.text(
          rows[r][c],
          p.cellCenter(board, 5, 5, r, c),
          color: p.step == 1 && r == 1 ? p.signal : p.ink,
          fontSize: cell * 0.52,
          weight: FontWeight.w700,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GuidePainter old) =>
      old.bespokeId != bespokeId ||
      old.motif != motif ||
      old.step != step ||
      old.ink != ink ||
      old.muted != muted ||
      old.hair != hair ||
      old.signal != signal ||
      old.valid != valid ||
      old.conflict != conflict ||
      old.bg != bg;
}
