import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'mate_in_one_engine.dart';

part 'mate_in_one_provider.g.dart';

/// What the last tap told the player. A wrong legal move is never
/// applied, so feedback is the whole consequence and the position can
/// never become unwinnable.
enum MateInOneFeedback {
  none,

  /// A legal move that does not even give check.
  notCheck,

  /// Check, but Black still has a reply.
  checkNotMate,

  /// The tapped square is not a legal destination for the selected
  /// piece.
  illegal,
}

@immutable
class MateInOneState extends PuzzleState {
  const MateInOneState({
    required this.puzzle,
    required this.poolIndex,
    required this.position,
    this.selectedCell,
    this.pendingFrom,
    this.pendingTo,
    this.wrongFrom,
    this.wrongTo,
    this.hintCell,
    this.attempts = 0,
    this.feedback = MateInOneFeedback.none,
    this.isSolved = false,
  });

  final MateInOnePuzzle puzzle;
  final int poolIndex;

  /// The dealt position, or the mating position once solved. Wrong
  /// moves never change it.
  final ChessPosition position;

  /// The White piece the player last touched, drawn ringed with its
  /// legal destinations dotted.
  final int? selectedCell;

  /// A promotion destination waiting for the piece choice chips.
  final int? pendingFrom;
  final int? pendingTo;

  /// The last wrong move tried, crossed on the board until the next tap.
  final int? wrongFrom;
  final int? wrongTo;

  /// The piece that mates, ringed by the hint. The destination is not
  /// given away.
  final int? hintCell;

  /// Wrong legal moves tried on this position.
  final int attempts;

  final MateInOneFeedback feedback;
  final bool isSolved;

  int get rows => kMateInOneSize;
  int get cols => kMateInOneSize;

  bool get canUndo => isSolved;
  bool get awaitingPromotion => pendingFrom != null && pendingTo != null;

  MateInOneState copyWith({
    ChessPosition? position,
    int? selectedCell,
    bool clearSelected = false,
    int? pendingFrom,
    int? pendingTo,
    bool clearPending = false,
    int? wrongFrom,
    int? wrongTo,
    bool clearWrong = false,
    int? hintCell,
    bool clearHint = false,
    int? attempts,
    MateInOneFeedback? feedback,
    bool? isSolved,
  }) {
    return MateInOneState(
      puzzle: puzzle,
      poolIndex: poolIndex,
      position: position ?? this.position,
      selectedCell:
          clearSelected ? null : (selectedCell ?? this.selectedCell),
      pendingFrom: clearPending ? null : (pendingFrom ?? this.pendingFrom),
      pendingTo: clearPending ? null : (pendingTo ?? this.pendingTo),
      wrongFrom: clearWrong ? null : (wrongFrom ?? this.wrongFrom),
      wrongTo: clearWrong ? null : (wrongTo ?? this.wrongTo),
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
      attempts: attempts ?? this.attempts,
      feedback: feedback ?? this.feedback,
      isSolved: isSolved ?? this.isSolved,
    );
  }
}

@riverpod
class MateInOneNotifier extends _$MateInOneNotifier {
  final MateInOneEngine _engine = const MateInOneEngine();

  @override
  MateInOneState build() => _newPuzzle();

  MateInOneState _newPuzzle({int? excludeIndex}) {
    final dealt = _engine.generate(excludeIndex: excludeIndex);
    return MateInOneState(
      puzzle: dealt.puzzle,
      poolIndex: dealt.index,
      position: dealt.puzzle.position,
    );
  }

  void newGame() => state = _newPuzzle(excludeIndex: state.poolIndex);

  /// Same position again, attempts and marks cleared.
  void restart() {
    state = MateInOneState(
      puzzle: state.puzzle,
      poolIndex: state.poolIndex,
      position: state.puzzle.position,
    );
  }

  /// Tap a White piece to select it, then tap a dotted destination.
  ///
  /// Tapping another White piece switches the selection, tapping the
  /// selected piece again clears it, and tapping anywhere else with a
  /// piece selected reports an illegal destination and keeps the
  /// selection, so a stray tap costs nothing. A promotion destination
  /// waits for [choosePromotion]. The mating move is applied and
  /// solves; any other legal move is feedback only, the board does not
  /// change, and the player tries again. There is no unwinnable state.
  void tapCell(int cell) {
    if (state.isSolved || cell < 0 || cell >= 64) return;
    final piece = state.position.pieceAt(cell);
    final selected = state.selectedCell;

    if (piece != null && mateIsWhitePiece(piece)) {
      state = cell == selected
          ? state.copyWith(
              clearSelected: true,
              clearPending: true,
              clearWrong: true,
              feedback: MateInOneFeedback.none,
            )
          : state.copyWith(
              selectedCell: cell,
              clearPending: true,
              clearWrong: true,
              feedback: MateInOneFeedback.none,
            );
      return;
    }

    if (selected == null) return;
    final candidates = [
      for (final move in _engine.movesFrom(state.position, selected))
        if (move.to == cell) move,
    ];
    if (candidates.isEmpty) {
      state = state.copyWith(feedback: MateInOneFeedback.illegal);
      return;
    }
    if (candidates.length > 1) {
      // Promotion: four moves share this destination. Wait for the
      // piece choice instead of guessing queen, since an
      // underpromotion can be the mate.
      state = state.copyWith(
        pendingFrom: selected,
        pendingTo: cell,
        clearWrong: true,
        feedback: MateInOneFeedback.none,
      );
      return;
    }
    _attempt(candidates.single);
  }

  /// The promotion piece choice, 'Q', 'R', 'B' or 'N'.
  void choosePromotion(String piece) {
    if (state.isSolved || !state.awaitingPromotion) return;
    final move = ChessMove(
      state.pendingFrom!,
      state.pendingTo!,
      promotion: piece,
    );
    if (!state.position.legalMoves().contains(move)) return;
    _attempt(move);
  }

  void _attempt(ChessMove move) {
    final next = state.position.apply(move);
    if (next.isCheckmate) {
      state = state.copyWith(
        position: next,
        clearSelected: true,
        clearPending: true,
        clearWrong: true,
        feedback: MateInOneFeedback.none,
        isSolved: true,
      );
      return;
    }
    state = state.copyWith(
      clearSelected: true,
      clearPending: true,
      wrongFrom: move.from,
      wrongTo: move.to,
      attempts: state.attempts + 1,
      feedback: next.inCheck(false)
          ? MateInOneFeedback.checkNotMate
          : MateInOneFeedback.notCheck,
    );
  }

  /// Back from the mating position to the dealt one. Wrong moves need
  /// no undo, they were never applied.
  void undo() {
    if (!state.isSolved) return;
    state = state.copyWith(
      position: state.puzzle.position,
      clearSelected: true,
      clearPending: true,
      clearWrong: true,
      feedback: MateInOneFeedback.none,
      isSolved: false,
    );
  }

  /// Rings and selects the piece that mates. Finding its destination
  /// is still the puzzle, so the hint never solves by itself.
  void hint() {
    if (state.isSolved) return;
    final cell = _engine.hint(state.puzzle);
    state = state.copyWith(
      hintCell: cell,
      selectedCell: cell,
      clearPending: true,
      clearWrong: true,
      feedback: MateInOneFeedback.none,
    );
  }

  /// Plays the stored mating move. Provider only: no button ships this.
  void solve() {
    if (state.isSolved) return;
    _attempt(state.puzzle.solution);
  }
}
