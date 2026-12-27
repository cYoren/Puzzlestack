import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'black_box_engine.dart';

part 'black_box_provider.g.dart';

@immutable
class BlackBoxState extends PuzzleState {
  const BlackBoxState({
    required this.puzzle,
    required this.marks,
    this.beams = const [],
    this.history = const [],
    this.wrongSubmits = 0,
    this.isSolved = false,
    this.hintCell,
    this.lastSubmitWrong = false,
  });

  final BlackBoxPuzzle puzzle;

  /// Per cell: [kBlackBoxUnknown], [kBlackBoxBall] or [kBlackBoxEmpty].
  /// Unknown is its own state, not empty.
  final List<int> marks;

  /// Beams fired so far, in firing order. The order is the pairing:
  /// beam 1 is letter A at both its entry and its exit.
  final List<BlackBoxBeam> beams;

  /// Previous [marks], oldest first, one snapshot per mark change. Undo
  /// pops the last one. Beams are never undone: a beam outcome cannot be
  /// unseen, and undoing it would let the score be gamed.
  final List<List<int>> history;

  /// Wrong submits so far. Each adds one effective beam to the score.
  final int wrongSubmits;

  /// Visible teaching stage finished, or a correct submit in real play.
  final bool isSolved;

  /// The cell the hint just proved and wrote.
  final int? hintCell;

  /// The last submit was wrong. The only feedback a submit ever gives,
  /// beside solving: never how many balls were correct.
  final bool lastSubmitWrong;

  BlackBoxMode get mode => puzzle.mode;

  int get rows => puzzle.rows;

  int get cols => puzzle.cols;

  int get ballMarks => marks.where((mark) => mark == kBlackBoxBall).length;

  int get beamsFired => beams.length;

  /// Beams plus wrong submits: what the score bands read.
  int get effectiveBeams => beamsFired + wrongSubmits;

  BlackBoxScore get score => blackBoxScoreFor(effectiveBeams);

  bool get canUndo => history.isNotEmpty;

  /// Submit is offered only with exactly the ball count marked.
  bool get canSubmit =>
      !mode.ballsVisible && !isSolved && ballMarks == puzzle.ballCount;

  /// Entry points already known: every fired entry, plus the exit point
  /// of every beam that came out. Firing a known exit would only repeat
  /// its pair, so it does not count as a new beam.
  Set<int> get knownEntries => {
        for (final beam in beams) beam.entry,
        for (final beam in beams)
          if (beam.exitEntryFor(puzzle) != null) beam.exitEntryFor(puzzle)!,
      };

  BlackBoxState copyWith({
    List<int>? marks,
    List<BlackBoxBeam>? beams,
    List<List<int>>? history,
    int? wrongSubmits,
    bool? isSolved,
    int? hintCell,
    bool clearHint = false,
    bool? lastSubmitWrong,
  }) {
    return BlackBoxState(
      puzzle: puzzle,
      marks: marks ?? this.marks,
      beams: beams ?? this.beams,
      history: history ?? this.history,
      wrongSubmits: wrongSubmits ?? this.wrongSubmits,
      isSolved: isSolved ?? this.isSolved,
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
      lastSubmitWrong: lastSubmitWrong ?? this.lastSubmitWrong,
    );
  }
}

@riverpod
class BlackBoxNotifier extends _$BlackBoxNotifier {
  final BlackBoxEngine _engine = const BlackBoxEngine();

  /// First boards are the teaching sequence: visible balls, then hidden,
  /// then the easy card. The chips skip straight to easy or standard.
  @override
  BlackBoxState build() => _deal(BlackBoxMode.teachingVisibleOne);

  BlackBoxState _deal(BlackBoxMode mode) {
    final puzzle = mode.isTeaching
        ? _engine.teachingPuzzle(mode)
        : _engine.generate(mode);
    return BlackBoxState(
      puzzle: puzzle,
      marks: List<int>.filled(mode.cellCount, kBlackBoxUnknown),
    );
  }

  /// New board in the same mode. In teaching this restarts the sequence.
  void newGame() {
    state = _deal(
      state.mode.isTeaching ? BlackBoxMode.teachingVisibleOne : state.mode,
    );
  }

  void setMode(BlackBoxMode mode) {
    if (mode == state.mode) return;
    state = _deal(mode);
  }

  /// Teaching stage finished: deal the next one. After the hidden
  /// teaching board this deals the easy card.
  void advanceTeaching() {
    final next = state.mode.nextTeaching;
    if (next == null) return;
    state = _deal(next);
  }

  /// Same board, marks and beams cleared, score reset. Undo does not
  /// cross a restart: it is a fresh attempt at the same board.
  void restart() {
    state = BlackBoxState(
      puzzle: state.puzzle,
      marks: List<int>.filled(state.mode.cellCount, kBlackBoxUnknown),
    );
  }

  /// The next scripted entry point in a visible teaching stage, or null
  /// in real play and once the script is done.
  int? get nextTeachingEntry {
    final sequence = _engine.teachingSequence(state.mode);
    final fired = state.beams.length;
    if (fired >= sequence.length) return null;
    return sequence[fired];
  }

  /// Fire a beam in at [entry]. No cap: any unknown entry point may be
  /// fired, and firing them all scores bronze at best. In the visible
  /// teaching stages only the scripted next entry fires, in order, so
  /// cause and effect stay on screen together.
  void fire(int entry) {
    if (state.isSolved) return;
    if (entry < 0 || entry >= state.puzzle.entryCount) return;
    if (state.mode.ballsVisible) {
      if (entry != nextTeachingEntry) return;
    } else if (state.knownEntries.contains(entry)) {
      return;
    }
    final beams = [
      ...state.beams,
      BlackBoxBeam(entry: entry, outcome: state.puzzle.outcomeFor(entry)),
    ];
    final sequence = _engine.teachingSequence(state.mode);
    state = state.copyWith(
      beams: beams,
      isSolved: state.mode.ballsVisible && beams.length >= sequence.length,
      clearHint: true,
    );
  }

  /// Tap cycles unknown, ball, known-empty dot, unknown. Disabled in the
  /// visible stages, where the balls are already on screen.
  void cycle(int cell) {
    if (state.isSolved || state.mode.ballsVisible) return;
    if (cell < 0 || cell >= state.puzzle.cellCount) return;
    final marks = [...state.marks];
    marks[cell] = nextBlackBoxMark(marks[cell]);
    _applyMarks(marks);
  }

  /// Check the marked balls. Right solves; wrong costs one effective
  /// beam and the marks stay editable. The answer is only ever right or
  /// wrong, never how many are correct.
  void submit() {
    if (!state.canSubmit) return;
    if (state.puzzle.isCorrectMarks(state.marks)) {
      state = state.copyWith(isSolved: true, lastSubmitWrong: false);
    } else {
      state = state.copyWith(
        wrongSubmits: state.wrongSubmits + 1,
        lastSubmitWrong: true,
        clearHint: true,
      );
    }
  }

  /// Writes one ball the fired beams have proved. It applies the mark
  /// rather than outlining the cell: an outline cannot say ball, and a
  /// second hint must be about a different cell. When the beams fired so
  /// far prove no new ball, the hint does nothing: fire another beam.
  void hint() {
    if (state.isSolved || state.mode.ballsVisible) return;
    final cell = _engine.hint(state.puzzle, state.marks, state.beams);
    if (cell == null) return;
    final marks = [...state.marks];
    marks[cell] = kBlackBoxBall;
    _applyMarks(marks, hintCell: cell);
  }

  /// Back one mark change. Beams and wrong submits stand: their outcomes
  /// cannot be unseen. Works after solving too, so a finished board can
  /// be reopened instead of being a dead end.
  void undo() {
    if (state.history.isEmpty) return;
    state = state.copyWith(
      marks: state.history.last,
      history: state.history.sublist(0, state.history.length - 1),
      isSolved: false,
      clearHint: true,
      lastSubmitWrong: false,
    );
  }

  /// Drops the answer as ball marks. Still needs a submit to solve, so
  /// the score path stays the same as honest play. In a visible teaching
  /// stage it fires the rest of the script instead.
  void solve() {
    if (state.isSolved) return;
    if (state.mode.ballsVisible) {
      while (!state.isSolved) {
        final entry = nextTeachingEntry;
        if (entry == null) return;
        fire(entry);
      }
      return;
    }
    final marks = List<int>.filled(state.puzzle.cellCount, kBlackBoxEmpty);
    for (final cell in state.puzzle.balls) {
      marks[cell] = kBlackBoxBall;
    }
    _applyMarks(marks);
  }

  void _applyMarks(List<int> marks, {int? hintCell}) {
    state = state.copyWith(
      marks: marks,
      history: [...state.history, state.marks],
      hintCell: hintCell,
      clearHint: hintCell == null,
      lastSubmitWrong: false,
    );
  }
}
