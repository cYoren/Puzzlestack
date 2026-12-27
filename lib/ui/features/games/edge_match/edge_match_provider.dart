import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/board/puzzle_board.dart';
import 'edge_match_engine.dart';

part 'edge_match_provider.g.dart';

@immutable
class EdgeMatchState extends PuzzleState {
  const EdgeMatchState({
    required this.puzzle,
    required this.placements,
    this.history = const [],
    this.selectedTile,
    this.hintCell,
    this.isSolved = false,
  });

  final EdgeMatchPuzzle puzzle;

  /// One entry per board cell, row-major: the tile sitting there, or
  /// null for empty. A tile in no cell is in the tray, in its own slot.
  final List<int?> placements;

  /// Past [placements], oldest first, for undo.
  final List<List<int?>> history;

  /// The tray tile the player picked up, drawn highlighted.
  final int? selectedTile;

  /// The cell the hint just proved and filled.
  final int? hintCell;

  final bool isSolved;

  int get size => puzzle.size;

  int get placedTiles => puzzle.placedCount(placements);

  int get totalTiles => puzzle.tiles.length;

  EdgeMatchState copyWith({
    List<int?>? placements,
    List<List<int?>>? history,
    int? selectedTile,
    bool clearSelected = false,
    int? hintCell,
    bool clearHint = false,
    bool? isSolved,
  }) {
    return EdgeMatchState(
      puzzle: puzzle,
      placements: placements ?? this.placements,
      history: history ?? this.history,
      selectedTile:
          clearSelected ? null : (selectedTile ?? this.selectedTile),
      hintCell: clearHint ? null : (hintCell ?? this.hintCell),
      isSolved: isSolved ?? this.isSolved,
    );
  }
}

@riverpod
class EdgeMatchNotifier extends _$EdgeMatchNotifier {
  final EdgeMatchEngine _engine = const EdgeMatchEngine();

  @override
  EdgeMatchState build() => _newPuzzle();

  EdgeMatchState _newPuzzle() {
    final puzzle = _engine.generate();
    return EdgeMatchState(
      puzzle: puzzle,
      placements: List<int?>.filled(puzzle.cellCount, null),
    );
  }

  void newGame() => state = _newPuzzle();

  /// Sends every tile back to the tray on the same board. Undoable,
  /// like any other move.
  void restart() {
    if (state.placedTiles == 0 && !state.isSolved) return;
    _apply(
      List<int?>.filled(state.puzzle.cellCount, null),
      clearSelected: true,
    );
  }

  /// Tap a tray tile to pick it up, tap it again to put it down. A
  /// tile already on the board has no tray tile to tap: its slot is
  /// empty, and tapping the tile itself returns it instead.
  void tapTrayTile(int tile) {
    if (state.isSolved) return;
    if (state.puzzle.cellOf(state.placements, tile) != null) return;
    state = state.selectedTile == tile
        ? state.copyWith(clearSelected: true, clearHint: true)
        : state.copyWith(selectedTile: tile, clearHint: true);
  }

  /// Tap a board cell. With a tile picked up, the tap places it, but
  /// only where the engine allows: a mismatched or occupied cell is
  /// forbidden, so the tap does nothing and the tile stays picked up.
  /// With nothing picked up, tapping a placed tile returns it to the
  /// tray. The whole game is playable by tapping, which is what a
  /// Library card needs: no drag required, and every state reversible,
  /// so there is no unwinnable board.
  void tapBoardCell(int cell) {
    if (state.isSolved) return;
    final selected = state.selectedTile;
    if (selected != null) {
      placeTile(selected, cell);
      return;
    }
    if (state.placements[cell] != null) returnTile(cell);
  }

  /// Places [tile] on [cell] when the rules allow it. Returns whether
  /// the placement happened, so a forbidden drop is a plain no.
  bool placeTile(int tile, int cell) {
    if (state.isSolved) return false;
    if (!_engine.canPlace(state.puzzle, state.placements, tile, cell)) {
      return false;
    }
    final placements = [...state.placements];
    placements[cell] = tile;
    _apply(placements, clearSelected: true);
    return true;
  }

  /// Returns the tile on [cell] to its tray slot.
  void returnTile(int cell) {
    if (state.isSolved) return;
    if (state.placements[cell] == null) return;
    final placements = [...state.placements];
    placements[cell] = null;
    _apply(placements, clearSelected: true);
  }

  void undo() {
    if (state.history.isEmpty) return;
    final placements = state.history.last;
    final history = [...state.history]..removeLast();
    state = state.copyWith(
      placements: placements,
      history: history,
      clearSelected: true,
      clearHint: true,
      isSolved: _engine.isSolved(state.puzzle, placements),
    );
  }

  /// Writes one placement the unique answer proves.
  ///
  /// It applies the placement rather than outlining a cell, so the
  /// next hint is about a different cell and hinting always makes
  /// progress. Whatever sat on the cell goes back to the tray, and
  /// the hinted tile is freed from wherever it was.
  void hint() {
    if (state.isSolved) return;
    final found = _engine.hint(state.puzzle, state.placements);
    if (found == null) return;
    final placements = [...state.placements];
    final from = state.puzzle.cellOf(placements, found.tile);
    if (from != null) placements[from] = null;
    placements[found.cell] = found.tile;
    _apply(placements, clearSelected: true, hintCell: found.cell);
  }

  /// Drops the answer.
  void solve() {
    if (state.isSolved) return;
    _apply([...state.puzzle.solution], clearSelected: true);
  }

  void _apply(
    List<int?> placements, {
    bool clearSelected = false,
    int? hintCell,
  }) {
    state = state.copyWith(
      placements: placements,
      history: [...state.history, state.placements],
      clearSelected: clearSelected,
      hintCell: hintCell,
      clearHint: hintCell == null,
      isSolved: _engine.isSolved(state.puzzle, placements),
    );
  }
}
