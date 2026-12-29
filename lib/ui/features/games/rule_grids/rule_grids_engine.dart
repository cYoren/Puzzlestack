/// Rule Grids: infer the hidden rule, paint the result.
///
/// Library curated shelf, not a feed card: two or three before-and-after
/// example pairs, then one test grid. The player picks a colour from the
/// palette and paints the output grid cell by cell. Check judges the
/// canvas exactly, cell for cell, and reports how many cells are wrong.
/// Hint reveals one wrong cell. Undo and restart are always available,
/// so no canvas is ever unwinnable.
///
/// All 24 tasks below were authored for Puzzlestack: each rule is stated
/// in [RuleGridsTask.rule] for tests and notes (never shown in the app)
/// and every example output and test answer was computed by applying
/// that rule to hand-picked inputs in the Python mirror
/// (mirror/rule_grids_mirror.py in the puzzle shed), never typed by
/// hand. No grid or task data was copied from any public dataset. Only
/// the before-and-after format is inspired by public tasks of this
/// kind; see the NOTICE text shipped with this game for attribution.
///
/// Colours are small integers: 0 background, 1 blue, 2 red, 3 green,
/// 4 yellow, 5 grey, 6 pink, 7 orange, 8 sky, 9 maroon. Every grid is
/// at most 6 by 6, so a painted cell stays a comfortable tap target.
typedef RuleGrid = List<List<int>>;

const int kRuleGridsTaskCount = 24;
const int kRuleGridsMaxSide = 6;

const List<String> kRuleGridsColorNames = [
  'background',
  'blue',
  'red',
  'green',
  'yellow',
  'grey',
  'pink',
  'orange',
  'sky',
  'maroon',
];

RuleGrid ruleGridsCopy(RuleGrid grid) => [
  for (final row in grid) List<int>.of(row),
];

bool ruleGridsEqual(RuleGrid a, RuleGrid b) {
  if (a.length != b.length) return false;
  for (var r = 0; r < a.length; r++) {
    if (a[r].length != b[r].length) return false;
    for (var c = 0; c < a[r].length; c++) {
      if (a[r][c] != b[r][c]) return false;
    }
  }
  return true;
}

/// One before-and-after pair the player studies.
class RuleGridsExample {
  const RuleGridsExample({required this.before, required this.after});

  final RuleGrid before;
  final RuleGrid after;
}

/// One curated task: examples, the test input, and the exact answer the
/// stated rule produces from it.
class RuleGridsTask {
  const RuleGridsTask({
    required this.id,
    required this.rule,
    required this.examples,
    required this.testInput,
    required this.testOutput,
  });

  final String id;

  /// The hidden rule in plain words. For tests and notes only: showing
  /// it in the app would give the puzzle away.
  final String rule;

  final List<RuleGridsExample> examples;
  final RuleGrid testInput;
  final RuleGrid testOutput;

  /// The canvas the player paints has the answer's shape. Example pairs
  /// already show when a rule changes the size, so the shape itself is
  /// part of what the examples teach, not a surprise.
  int get rows => testOutput.length;
  int get cols => testOutput.first.length;
  int get cellCount => rows * cols;

  /// Every colour the player may need: colours seen in the examples,
  /// the test input and the answer. The mirror proves the answer uses
  /// no colour the examples and test input have not already shown, so
  /// the palette never has to smuggle in a new colour.
  List<int> get palette {
    final seen = <int>{0};
    for (final example in examples) {
      for (final grid in [example.before, example.after]) {
        for (final row in grid) {
          seen.addAll(row);
        }
      }
    }
    for (final row in testInput) {
      seen.addAll(row);
    }
    for (final row in testOutput) {
      seen.addAll(row);
    }
    return seen.toList()..sort();
  }

  /// Where painting starts: a copy of the test input when the answer
  /// keeps its shape (most rules edit the grid in place), otherwise a
  /// blank canvas of the answer's shape. The mirror proves this is
  /// never already the answer.
  RuleGrid get initialCanvas {
    if (testInput.length == rows && testInput.first.length == cols) {
      return ruleGridsCopy(testInput);
    }
    return List.generate(rows, (_) => List<int>.filled(cols, 0));
  }
}

class RuleGridsEngine {
  const RuleGridsEngine();

  RuleGridsTask taskAt(int index) =>
      kRuleGridsTasks[index % kRuleGridsTasks.length];

  /// Exact means exact: same shape, every cell the answer's colour.
  bool isExact(RuleGridsTask task, RuleGrid canvas) =>
      ruleGridsEqual(canvas, task.testOutput);

  /// Flat indices (row * cols + col) of cells that differ from the
  /// answer, in reading order. Empty exactly when [isExact] holds.
  List<int> wrongCells(RuleGridsTask task, RuleGrid canvas) {
    final wrong = <int>[];
    for (var r = 0; r < task.rows; r++) {
      for (var c = 0; c < task.cols; c++) {
        if (canvas[r][c] != task.testOutput[r][c]) {
          wrong.add(r * task.cols + c);
        }
      }
    }
    return wrong;
  }

  int correctCount(RuleGridsTask task, RuleGrid canvas) =>
      task.cellCount - wrongCells(task, canvas).length;

  /// The first wrong cell in reading order, or null when the canvas is
  /// already exact. Hint reveals this one cell and nothing more.
  int? hintCell(RuleGridsTask task, RuleGrid canvas) {
    final wrong = wrongCells(task, canvas);
    return wrong.isEmpty ? null : wrong.first;
  }
}

/// The curated shelf, easiest first: recolour and flips, then gravity
/// and shifts, then objects, sorting and enclosed space. Generated
/// from mirror/rule_grids_mirror.py; regenerate there, do not hand-edit
/// a grid here without rerunning the mirror checks.
const List<RuleGridsTask> kRuleGridsTasks = [
  RuleGridsTask(
    id: 'task_01',
    rule: 'Every red cell turns green, everything else stays.',
    examples: [
      RuleGridsExample(
        before: [
          [2, 0, 0],
          [0, 2, 0],
          [0, 0, 2],
        ],
        after: [
          [3, 0, 0],
          [0, 3, 0],
          [0, 0, 3],
        ],
      ),
      RuleGridsExample(
        before: [
          [2, 1, 2],
          [0, 0, 0],
          [1, 2, 1],
        ],
        after: [
          [3, 1, 3],
          [0, 0, 0],
          [1, 3, 1],
        ],
      ),
    ],
    testInput: [
      [2, 2, 0, 1],
      [0, 2, 0, 0],
      [1, 0, 0, 2],
      [0, 2, 2, 0],
    ],
    testOutput: [
      [3, 3, 0, 1],
      [0, 3, 0, 0],
      [1, 0, 0, 3],
      [0, 3, 3, 0],
    ],
  ),
  RuleGridsTask(
    id: 'task_02',
    rule: 'Flip the whole grid left to right.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0, 0],
          [2, 2, 0],
          [0, 0, 3],
        ],
        after: [
          [0, 0, 1],
          [0, 2, 2],
          [3, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 2, 0, 0],
          [0, 0, 3, 0],
          [4, 0, 0, 5],
        ],
        after: [
          [0, 0, 2, 1],
          [0, 3, 0, 0],
          [5, 0, 0, 4],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 2],
      [0, 3, 3, 0],
      [2, 0, 0, 4],
      [5, 0, 0, 0],
    ],
    testOutput: [
      [2, 0, 0, 1],
      [0, 3, 3, 0],
      [4, 0, 0, 2],
      [0, 0, 0, 5],
    ],
  ),
  RuleGridsTask(
    id: 'task_03',
    rule: 'Flip the whole grid top to bottom.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0, 0],
          [2, 2, 0],
          [0, 0, 3],
        ],
        after: [
          [0, 0, 3],
          [2, 2, 0],
          [1, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 2, 0, 0],
          [0, 0, 3, 0],
          [4, 0, 0, 5],
        ],
        after: [
          [4, 0, 0, 5],
          [0, 0, 3, 0],
          [1, 2, 0, 0],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 2],
      [0, 3, 3, 0],
      [2, 0, 0, 4],
      [5, 0, 0, 0],
    ],
    testOutput: [
      [5, 0, 0, 0],
      [2, 0, 0, 4],
      [0, 3, 3, 0],
      [1, 0, 0, 2],
    ],
  ),
  RuleGridsTask(
    id: 'task_04',
    rule: 'Turn the whole grid a quarter turn clockwise.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0, 0],
          [2, 2, 0],
          [0, 0, 3],
        ],
        after: [
          [0, 2, 1],
          [0, 2, 0],
          [3, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 2, 0],
          [0, 0, 3],
        ],
        after: [
          [0, 1],
          [0, 2],
          [3, 0],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 2],
      [0, 3, 3, 0],
      [2, 0, 0, 0],
    ],
    testOutput: [
      [2, 0, 1],
      [0, 3, 0],
      [0, 3, 0],
      [0, 0, 2],
    ],
  ),
  RuleGridsTask(
    id: 'task_05',
    rule: 'Coloured cells fall to the bottom of their column.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0, 0, 2],
          [0, 0, 0, 0],
          [3, 0, 0, 0],
          [0, 2, 0, 0],
        ],
        after: [
          [0, 0, 0, 0],
          [0, 0, 0, 0],
          [1, 0, 0, 0],
          [3, 2, 0, 2],
        ],
      ),
      RuleGridsExample(
        before: [
          [0, 1, 0],
          [2, 0, 0],
          [0, 0, 3],
          [1, 0, 0],
        ],
        after: [
          [0, 0, 0],
          [0, 0, 0],
          [2, 0, 0],
          [1, 1, 3],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 2, 0],
      [0, 0, 0, 0, 3],
      [4, 0, 0, 0, 0],
      [0, 2, 0, 1, 0],
      [0, 0, 0, 0, 0],
    ],
    testOutput: [
      [0, 0, 0, 0, 0],
      [0, 0, 0, 0, 0],
      [0, 0, 0, 0, 0],
      [1, 0, 0, 2, 0],
      [4, 2, 0, 1, 3],
    ],
  ),
  RuleGridsTask(
    id: 'task_06',
    rule: 'Coloured cells slide to the right end of their row.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0, 0, 2],
          [0, 0, 0, 0],
          [3, 0, 0, 0],
          [0, 2, 0, 0],
        ],
        after: [
          [0, 0, 1, 2],
          [0, 0, 0, 0],
          [0, 0, 0, 3],
          [0, 0, 0, 2],
        ],
      ),
      RuleGridsExample(
        before: [
          [0, 1, 0],
          [2, 0, 0],
          [0, 0, 3],
        ],
        after: [
          [0, 0, 1],
          [0, 0, 2],
          [0, 0, 3],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 2, 0],
      [0, 0, 0, 0, 3],
      [4, 0, 0, 0, 0],
      [0, 2, 0, 1, 0],
    ],
    testOutput: [
      [0, 0, 0, 1, 2],
      [0, 0, 0, 0, 3],
      [0, 0, 0, 0, 4],
      [0, 0, 0, 2, 1],
    ],
  ),
  RuleGridsTask(
    id: 'task_07',
    rule: 'Move everything one cell to the right, clipping at the edge.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0, 0],
          [2, 2, 0],
          [0, 0, 3],
        ],
        after: [
          [0, 1, 0],
          [0, 2, 2],
          [0, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [0, 1, 0, 0],
          [2, 0, 0, 3],
          [0, 0, 0, 0],
        ],
        after: [
          [0, 0, 1, 0],
          [0, 2, 0, 0],
          [0, 0, 0, 0],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 2],
      [0, 3, 3, 0],
      [2, 0, 0, 0],
      [0, 0, 0, 5],
    ],
    testOutput: [
      [0, 1, 0, 0],
      [0, 0, 3, 3],
      [0, 2, 0, 0],
      [0, 0, 0, 0],
    ],
  ),
  RuleGridsTask(
    id: 'task_08',
    rule: 'Move everything one cell up, clipping at the edge.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0, 0],
          [2, 2, 0],
          [0, 0, 3],
        ],
        after: [
          [2, 2, 0],
          [0, 0, 3],
          [0, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [0, 1, 0, 0],
          [2, 0, 0, 3],
          [0, 0, 0, 0],
        ],
        after: [
          [2, 0, 0, 3],
          [0, 0, 0, 0],
          [0, 0, 0, 0],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 2],
      [0, 3, 3, 0],
      [2, 0, 0, 0],
      [5, 0, 0, 0],
    ],
    testOutput: [
      [0, 3, 3, 0],
      [2, 0, 0, 0],
      [5, 0, 0, 0],
      [0, 0, 0, 0],
    ],
  ),
  RuleGridsTask(
    id: 'task_09',
    rule: 'Paint a yellow frame around the edge.',
    examples: [
      RuleGridsExample(
        before: [
          [0, 0, 0],
          [0, 1, 0],
          [0, 0, 0],
        ],
        after: [
          [4, 4, 4],
          [4, 1, 4],
          [4, 4, 4],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 0, 0, 2],
          [0, 3, 3, 0],
          [2, 0, 0, 0],
        ],
        after: [
          [4, 4, 4, 4],
          [4, 3, 3, 4],
          [4, 4, 4, 4],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 2, 0],
      [0, 3, 3, 0, 0],
      [2, 0, 0, 0, 4],
      [0, 0, 0, 0, 0],
    ],
    testOutput: [
      [4, 4, 4, 4, 4],
      [4, 3, 3, 0, 4],
      [4, 0, 0, 0, 4],
      [4, 4, 4, 4, 4],
    ],
  ),
  RuleGridsTask(
    id: 'task_10',
    rule: 'Complete the picture so it is symmetric left to right.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0, 0, 0],
          [2, 2, 0, 0],
          [3, 0, 0, 0],
        ],
        after: [
          [1, 0, 0, 1],
          [2, 2, 2, 2],
          [3, 0, 0, 3],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 0, 0, 0, 0],
          [2, 2, 0, 0, 0],
          [0, 0, 1, 0, 0],
          [3, 0, 0, 0, 0],
        ],
        after: [
          [1, 0, 0, 0, 1],
          [2, 2, 0, 2, 2],
          [0, 0, 1, 0, 0],
          [3, 0, 0, 0, 3],
        ],
      ),
      RuleGridsExample(
        before: [
          [0, 1, 0, 0],
          [3, 0, 0, 0],
          [2, 2, 0, 0],
        ],
        after: [
          [0, 1, 1, 0],
          [3, 0, 0, 3],
          [2, 2, 2, 2],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 0, 0, 0],
      [2, 2, 0, 0, 0, 0],
      [0, 0, 3, 0, 0, 0],
      [4, 0, 0, 0, 0, 0],
      [0, 1, 0, 0, 0, 0],
    ],
    testOutput: [
      [1, 0, 0, 0, 0, 1],
      [2, 2, 0, 0, 2, 2],
      [0, 0, 3, 3, 0, 0],
      [4, 0, 0, 0, 0, 4],
      [0, 1, 0, 0, 1, 0],
    ],
  ),
  RuleGridsTask(
    id: 'task_11',
    rule: 'Grow every cell into a two by two block of its colour.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0],
          [0, 2],
        ],
        after: [
          [1, 1, 0, 0],
          [1, 1, 0, 0],
          [0, 0, 2, 2],
          [0, 0, 2, 2],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 2, 0],
          [0, 0, 3],
        ],
        after: [
          [1, 1, 2, 2, 0, 0],
          [1, 1, 2, 2, 0, 0],
          [0, 0, 0, 0, 3, 3],
          [0, 0, 0, 0, 3, 3],
        ],
      ),
    ],
    testInput: [
      [1, 0, 3],
      [0, 2, 0],
      [2, 0, 0],
    ],
    testOutput: [
      [1, 1, 0, 0, 3, 3],
      [1, 1, 0, 0, 3, 3],
      [0, 0, 2, 2, 0, 0],
      [0, 0, 2, 2, 0, 0],
      [2, 2, 0, 0, 0, 0],
      [2, 2, 0, 0, 0, 0],
    ],
  ),
  RuleGridsTask(
    id: 'task_12',
    rule: 'Crop to the smallest rectangle holding every coloured cell.',
    examples: [
      RuleGridsExample(
        before: [
          [0, 0, 0, 0],
          [0, 1, 2, 0],
          [0, 0, 3, 0],
          [0, 0, 0, 0],
        ],
        after: [
          [1, 2],
          [0, 3],
        ],
      ),
      RuleGridsExample(
        before: [
          [0, 0, 0, 0, 0],
          [0, 0, 0, 1, 0],
          [0, 2, 2, 0, 0],
          [0, 0, 0, 0, 0],
          [0, 0, 0, 0, 0],
        ],
        after: [
          [0, 0, 1],
          [2, 2, 0],
        ],
      ),
    ],
    testInput: [
      [0, 0, 0, 0, 0, 0],
      [0, 0, 1, 0, 0, 0],
      [0, 0, 3, 2, 0, 0],
      [0, 0, 0, 4, 0, 0],
      [0, 0, 0, 0, 0, 0],
    ],
    testOutput: [
      [1, 0],
      [3, 2],
      [0, 4],
    ],
  ),
  RuleGridsTask(
    id: 'task_13',
    rule: 'Join each pair of matching dots with a straight line.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0, 0, 0, 1],
          [0, 0, 0, 0, 0],
          [0, 0, 0, 0, 0],
        ],
        after: [
          [1, 1, 1, 1, 1],
          [0, 0, 0, 0, 0],
          [0, 0, 0, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [2, 0, 0, 0],
          [0, 0, 0, 0],
          [2, 0, 0, 0],
          [0, 0, 0, 3],
          [0, 0, 0, 0],
          [0, 0, 0, 3],
        ],
        after: [
          [2, 0, 0, 0],
          [2, 0, 0, 0],
          [2, 0, 0, 0],
          [0, 0, 0, 3],
          [0, 0, 0, 3],
          [0, 0, 0, 3],
        ],
      ),
      RuleGridsExample(
        before: [
          [0, 1, 0, 2, 0],
          [0, 0, 0, 0, 0],
          [0, 1, 0, 2, 0],
        ],
        after: [
          [0, 1, 0, 2, 0],
          [0, 1, 0, 2, 0],
          [0, 1, 0, 2, 0],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 0, 1],
      [0, 0, 0, 0, 0],
      [0, 0, 2, 0, 0],
      [0, 0, 0, 0, 0],
      [0, 0, 2, 0, 0],
      [3, 0, 0, 0, 3],
    ],
    testOutput: [
      [1, 1, 1, 1, 1],
      [0, 0, 0, 0, 0],
      [0, 0, 2, 0, 0],
      [0, 0, 2, 0, 0],
      [0, 0, 2, 0, 0],
      [3, 3, 3, 3, 3],
    ],
  ),
  RuleGridsTask(
    id: 'task_14',
    rule: 'A row holding a red cell becomes red all the way across.',
    examples: [
      RuleGridsExample(
        before: [
          [0, 0, 0],
          [0, 2, 0],
          [0, 0, 0],
        ],
        after: [
          [0, 0, 0],
          [2, 2, 2],
          [0, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 0, 0, 0],
          [0, 0, 0, 0],
          [0, 0, 2, 0],
          [3, 0, 0, 0],
        ],
        after: [
          [1, 0, 0, 0],
          [0, 0, 0, 0],
          [2, 2, 2, 2],
          [3, 0, 0, 0],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 0],
      [0, 0, 2, 0],
      [3, 0, 0, 0],
      [0, 0, 0, 2],
      [4, 0, 0, 0],
    ],
    testOutput: [
      [1, 0, 0, 0],
      [2, 2, 2, 2],
      [3, 0, 0, 0],
      [2, 2, 2, 2],
      [4, 0, 0, 0],
    ],
  ),
  RuleGridsTask(
    id: 'task_15',
    rule: 'A column holding a blue cell becomes blue all the way down.',
    examples: [
      RuleGridsExample(
        before: [
          [0, 0, 0],
          [0, 1, 0],
          [0, 0, 0],
        ],
        after: [
          [0, 1, 0],
          [0, 1, 0],
          [0, 1, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 0, 0, 0],
          [0, 0, 0, 0],
          [0, 0, 2, 0],
          [3, 0, 0, 0],
        ],
        after: [
          [1, 0, 0, 0],
          [1, 0, 0, 0],
          [1, 0, 2, 0],
          [1, 0, 0, 0],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 0],
      [0, 0, 2, 0],
      [0, 3, 0, 0],
      [0, 0, 0, 2],
      [4, 0, 0, 0],
    ],
    testOutput: [
      [1, 0, 0, 0],
      [1, 0, 2, 0],
      [1, 3, 0, 0],
      [1, 0, 0, 2],
      [1, 0, 0, 0],
    ],
  ),
  RuleGridsTask(
    id: 'task_16',
    rule: 'Blue and red swap places, everything else stays.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 2, 0],
          [0, 2, 1],
          [3, 0, 0],
        ],
        after: [
          [2, 1, 0],
          [0, 1, 2],
          [3, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 1, 2],
          [2, 0, 0],
          [0, 0, 3],
        ],
        after: [
          [2, 2, 1],
          [1, 0, 0],
          [0, 0, 3],
        ],
      ),
    ],
    testInput: [
      [1, 2, 1, 0],
      [2, 2, 0, 1],
      [0, 0, 3, 0],
      [3, 1, 0, 2],
    ],
    testOutput: [
      [2, 1, 2, 0],
      [1, 1, 0, 2],
      [0, 0, 3, 0],
      [3, 2, 0, 1],
    ],
  ),
  RuleGridsTask(
    id: 'task_17',
    rule: 'Background becomes grey and coloured cells become background.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0, 0],
          [2, 2, 0],
          [0, 0, 0],
        ],
        after: [
          [0, 5, 5],
          [0, 0, 5],
          [5, 5, 5],
        ],
      ),
      RuleGridsExample(
        before: [
          [0, 1, 0, 0],
          [2, 2, 2, 0],
          [0, 0, 0, 3],
        ],
        after: [
          [5, 0, 5, 5],
          [0, 0, 0, 5],
          [5, 5, 5, 0],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 2],
      [0, 3, 3, 0],
      [2, 0, 0, 0],
      [0, 0, 0, 5],
    ],
    testOutput: [
      [0, 5, 5, 0],
      [5, 0, 0, 5],
      [0, 5, 5, 5],
      [5, 5, 5, 0],
    ],
  ),
  RuleGridsTask(
    id: 'task_18',
    rule: 'Paint every empty cell touching a coloured cell yellow.',
    examples: [
      RuleGridsExample(
        before: [
          [0, 0, 0],
          [0, 1, 0],
          [0, 0, 0],
        ],
        after: [
          [0, 4, 0],
          [4, 1, 4],
          [0, 4, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [0, 0, 0, 0],
          [0, 1, 1, 0],
          [0, 0, 0, 0],
          [2, 0, 0, 0],
        ],
        after: [
          [0, 4, 4, 0],
          [4, 1, 1, 4],
          [4, 4, 4, 0],
          [2, 4, 0, 0],
        ],
      ),
    ],
    testInput: [
      [0, 0, 0, 0, 0],
      [0, 0, 1, 1, 0],
      [0, 0, 1, 0, 0],
      [0, 0, 0, 0, 0],
      [2, 0, 0, 0, 3],
    ],
    testOutput: [
      [0, 0, 4, 4, 0],
      [0, 4, 1, 1, 4],
      [0, 4, 1, 4, 0],
      [4, 0, 4, 0, 4],
      [2, 4, 0, 4, 3],
    ],
  ),
  RuleGridsTask(
    id: 'task_19',
    rule: 'Keep only the biggest object, remove the rest.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 1, 0, 0, 0],
          [1, 1, 0, 0, 2],
          [0, 0, 0, 0, 0],
          [3, 0, 0, 0, 0],
        ],
        after: [
          [1, 1, 0, 0, 0],
          [1, 1, 0, 0, 0],
          [0, 0, 0, 0, 0],
          [0, 0, 0, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 0, 0, 0, 0],
          [1, 1, 0, 0, 3],
          [0, 1, 1, 0, 0],
          [0, 0, 0, 0, 0],
          [4, 0, 0, 0, 0],
        ],
        after: [
          [1, 0, 0, 0, 0],
          [1, 1, 0, 0, 0],
          [0, 1, 1, 0, 0],
          [0, 0, 0, 0, 0],
          [0, 0, 0, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [2, 2, 2, 0],
          [2, 0, 0, 0],
          [0, 0, 0, 3],
          [4, 0, 0, 0],
        ],
        after: [
          [2, 2, 2, 0],
          [2, 0, 0, 0],
          [0, 0, 0, 0],
          [0, 0, 0, 0],
        ],
      ),
    ],
    testInput: [
      [1, 1, 0, 0, 0, 0],
      [1, 1, 0, 0, 0, 2],
      [0, 0, 0, 0, 0, 0],
      [3, 3, 3, 0, 0, 0],
      [0, 0, 0, 0, 4, 0],
      [0, 0, 0, 0, 0, 0],
    ],
    testOutput: [
      [1, 1, 0, 0, 0, 0],
      [1, 1, 0, 0, 0, 0],
      [0, 0, 0, 0, 0, 0],
      [0, 0, 0, 0, 0, 0],
      [0, 0, 0, 0, 0, 0],
      [0, 0, 0, 0, 0, 0],
    ],
  ),
  RuleGridsTask(
    id: 'task_20',
    rule: 'Small objects turn green, big objects turn blue.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 1, 0, 0, 0],
          [1, 1, 0, 0, 2],
          [0, 0, 0, 0, 0],
          [3, 0, 0, 0, 0],
        ],
        after: [
          [1, 1, 0, 0, 0],
          [1, 1, 0, 0, 3],
          [0, 0, 0, 0, 0],
          [3, 0, 0, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 0, 0, 0, 0],
          [2, 2, 0, 0, 3],
          [2, 2, 0, 0, 0],
          [0, 0, 0, 0, 0],
        ],
        after: [
          [1, 0, 0, 0, 0],
          [1, 1, 0, 0, 3],
          [1, 1, 0, 0, 0],
          [0, 0, 0, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 1, 1, 0],
          [1, 0, 0, 0],
          [0, 0, 0, 3],
          [4, 0, 0, 0],
        ],
        after: [
          [1, 1, 1, 0],
          [1, 0, 0, 0],
          [0, 0, 0, 3],
          [3, 0, 0, 0],
        ],
      ),
    ],
    testInput: [
      [1, 1, 0, 0, 0, 0],
      [1, 1, 0, 0, 0, 2],
      [0, 0, 0, 0, 0, 0],
      [3, 3, 3, 0, 0, 0],
      [0, 0, 0, 0, 4, 0],
      [0, 0, 0, 0, 0, 0],
    ],
    testOutput: [
      [1, 1, 0, 0, 0, 0],
      [1, 1, 0, 0, 0, 3],
      [0, 0, 0, 0, 0, 0],
      [1, 1, 1, 0, 0, 0],
      [0, 0, 0, 0, 3, 0],
      [0, 0, 0, 0, 0, 0],
    ],
  ),
  RuleGridsTask(
    id: 'task_21',
    rule: 'Sort the bars shortest to tallest, left to right.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0, 0, 0],
          [1, 0, 0, 1],
          [1, 1, 0, 1],
          [1, 1, 0, 1],
        ],
        after: [
          [0, 0, 0, 1],
          [0, 0, 1, 1],
          [0, 1, 1, 1],
          [0, 1, 1, 1],
        ],
      ),
      RuleGridsExample(
        before: [
          [0, 0, 1],
          [1, 0, 1],
          [1, 0, 1],
          [1, 1, 1],
        ],
        after: [
          [0, 0, 1],
          [0, 1, 1],
          [0, 1, 1],
          [1, 1, 1],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 0, 0],
      [1, 0, 0, 0, 1],
      [1, 1, 0, 0, 1],
      [1, 1, 0, 1, 1],
      [1, 1, 1, 1, 1],
    ],
    testOutput: [
      [0, 0, 0, 0, 1],
      [0, 0, 0, 1, 1],
      [0, 0, 1, 1, 1],
      [0, 1, 1, 1, 1],
      [1, 1, 1, 1, 1],
    ],
  ),
  RuleGridsTask(
    id: 'task_22',
    rule: 'Copy the grid below itself, flipped top to bottom.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 0, 0],
          [2, 2, 0],
        ],
        after: [
          [1, 0, 0],
          [2, 2, 0],
          [2, 2, 0],
          [1, 0, 0],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 2, 0],
          [0, 0, 3],
          [4, 0, 0],
        ],
        after: [
          [1, 2, 0],
          [0, 0, 3],
          [4, 0, 0],
          [4, 0, 0],
          [0, 0, 3],
          [1, 2, 0],
        ],
      ),
    ],
    testInput: [
      [1, 0, 3],
      [0, 2, 0],
      [2, 0, 0],
    ],
    testOutput: [
      [1, 0, 3],
      [0, 2, 0],
      [2, 0, 0],
      [2, 0, 0],
      [0, 2, 0],
      [1, 0, 3],
    ],
  ),
  RuleGridsTask(
    id: 'task_23',
    rule: 'Fill the empty space enclosed by a ring with sky blue.',
    examples: [
      RuleGridsExample(
        before: [
          [1, 1, 1],
          [1, 0, 1],
          [1, 1, 1],
        ],
        after: [
          [1, 1, 1],
          [1, 8, 1],
          [1, 1, 1],
        ],
      ),
      RuleGridsExample(
        before: [
          [2, 2, 2, 2],
          [2, 0, 0, 2],
          [2, 0, 0, 2],
          [2, 2, 2, 2],
        ],
        after: [
          [2, 2, 2, 2],
          [2, 8, 8, 2],
          [2, 8, 8, 2],
          [2, 2, 2, 2],
        ],
      ),
      RuleGridsExample(
        before: [
          [3, 3, 3, 3],
          [3, 0, 0, 3],
          [3, 3, 3, 3],
        ],
        after: [
          [3, 3, 3, 3],
          [3, 8, 8, 3],
          [3, 3, 3, 3],
        ],
      ),
    ],
    testInput: [
      [0, 0, 0, 0, 0],
      [0, 3, 3, 3, 0],
      [0, 3, 0, 3, 0],
      [0, 3, 3, 3, 0],
      [0, 0, 0, 0, 0],
    ],
    testOutput: [
      [0, 0, 0, 0, 0],
      [0, 3, 3, 3, 0],
      [0, 3, 8, 3, 0],
      [0, 3, 3, 3, 0],
      [0, 0, 0, 0, 0],
    ],
  ),
  RuleGridsTask(
    id: 'task_24',
    rule: 'Paint a grey checkerboard on the empty cells.',
    examples: [
      RuleGridsExample(
        before: [
          [0, 0, 0],
          [0, 1, 0],
          [0, 0, 0],
        ],
        after: [
          [5, 0, 5],
          [0, 1, 0],
          [5, 0, 5],
        ],
      ),
      RuleGridsExample(
        before: [
          [1, 0, 0, 0],
          [0, 2, 2, 0],
          [0, 0, 0, 0],
        ],
        after: [
          [1, 0, 5, 0],
          [0, 2, 2, 5],
          [5, 0, 5, 0],
        ],
      ),
    ],
    testInput: [
      [1, 0, 0, 2, 0],
      [0, 0, 0, 0, 0],
      [0, 3, 3, 0, 0],
      [0, 0, 0, 0, 0],
      [2, 0, 0, 0, 4],
    ],
    testOutput: [
      [1, 0, 5, 2, 5],
      [0, 5, 0, 5, 0],
      [5, 3, 3, 0, 5],
      [0, 5, 0, 5, 0],
      [2, 0, 5, 0, 4],
    ],
  ),
];
