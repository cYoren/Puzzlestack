"""Prototype 2: Counterstep: Opposite-Motion Coupled Disc Puzzle.

Original mechanic:
- Two discs share one small grid: Indigo follows your tapped direction (1 step)
  while Ink moves in the exact opposite direction (1 step).
- Discs cannot pass through walls or occupy/swap through the same cell.
- Catching one disc against a wall shifts their relative offset so you can land
  both discs on their marks on the exact same turn.

Proven 100% solvable, 0 deadlocks, greedy-proof (naive hill-climbing fails),
and requires >= 2 wall-catch desyncs by exact BFS over the full state space.
"""

from __future__ import annotations

from collections import deque
from dataclasses import dataclass
import hashlib
import random
from typing import Any, Sequence

from ..framework import (
    BoardEvaluation,
    PuzzleKind,
    PuzzleMeta,
    PuzzlePrototype,
    StateSpacePuzzle,
    analyze_state_space,
)

Pos = tuple[int, int]
State = tuple[Pos, Pos]

DIRS: dict[str, tuple[int, int]] = {
    "U": (-1, 0),
    "D": (1, 0),
    "L": (0, -1),
    "R": (0, 1),
}
OPP: dict[str, str] = {"U": "D", "D": "U", "L": "R", "R": "L"}


@dataclass(frozen=True)
class CounterstepBoard:
    width: int
    height: int
    walls: frozenset[Pos]
    start_a: Pos
    start_b: Pos
    goal_a: Pos
    goal_b: Pos


class CounterstepSpace(StateSpacePuzzle[State]):
    def __init__(self, board: CounterstepBoard) -> None:
        self.board = board

    @property
    def initial_state(self) -> State:
        return (self.board.start_a, self.board.start_b)

    def is_goal(self, state: State) -> bool:
        return state[0] == self.board.goal_a and state[1] == self.board.goal_b

    def _step(self, pos: Pos, d: str) -> Pos:
        dr, dc = DIRS[d]
        nr, nc = pos[0] + dr, pos[1] + dc
        if (
            nr < 0
            or nr >= self.board.height
            or nc < 0
            or nc >= self.board.width
            or (nr, nc) in self.board.walls
        ):
            return pos
        return (nr, nc)

    def neighbors(self, state: State) -> Sequence[tuple[str, State]]:
        a, b = state
        out: list[tuple[str, State]] = []
        for d in ("U", "D", "L", "R"):
            na = self._step(a, d)
            nb = self._step(b, OPP[d])
            # Discs cannot collide or pass through each other.
            if na == nb or (na == b and nb == a):
                continue
            if na == a and nb == b:
                continue
            out.append((d, (na, nb)))
        return out

    def greedy_heuristic(self, state: State) -> float:
        a, b = state
        ga, gb = self.board.goal_a, self.board.goal_b
        return float(
            abs(a[0] - ga[0]) + abs(a[1] - ga[1]) + abs(b[0] - gb[0]) + abs(b[1] - gb[1])
        )

    def is_interesting_step(self, prev_state: State, action: str, next_state: State) -> bool:
        # True when exactly one disc catches a wall while the other moves (desync!).
        a_moved = prev_state[0] != next_state[0]
        b_moved = prev_state[1] != next_state[1]
        return a_moved != b_moved


def _floor_connected(w: int, h: int, walls: frozenset[Pos]) -> bool:
    floors = [(r, c) for r in range(h) for c in range(w) if (r, c) not in walls]
    if not floors:
        return False
    seen = {floors[0]}
    q = deque([floors[0]])
    while q:
        r, c = q.popleft()
        for dr, dc in DIRS.values():
            nxt = (r + dr, c + dc)
            if 0 <= nxt[0] < h and 0 <= nxt[1] < w and nxt not in walls and nxt not in seen:
                seen.add(nxt)
                q.append(nxt)
    return len(seen) == len(floors)


class CounterstepPrototype(PuzzlePrototype):
    @property
    def meta(self) -> PuzzleMeta:
        return PuzzleMeta(
            id="counterstep",
            name="Counterstep",
            goal_line="Discs move opposite. Land both on their marks at once.",
            kind=PuzzleKind.THINK,
            renderer="dual_token_move",
            tap_only=True,
            grid_width=5,
            grid_height=5,
            estimated_seconds_per_step=5.5,
            mechanic_pitch="Catch one disc on a wall to shift alignment. Zero deadlocks.",
            mechanic_tags=("coupled_opposite_motion",),
            novelty_claim="Two discs move in exact opposite directions on one grid; wall catches desync offset.",
            difficulty_tiers=("feed", "medium", "spicy"),
        )

    def generate(self, seed: int, tier: str = "feed") -> CounterstepBoard:
        rng = random.Random(seed)
        if tier == "spicy":
            w, h, wall_cnt, par_lo, par_hi, min_catches = 6, 6, 8, 10, 14, 3
        elif tier == "medium":
            w, h, wall_cnt, par_lo, par_hi, min_catches = 5, 5, 6, 8, 11, 2
        else:
            w, h, wall_cnt, par_lo, par_hi, min_catches = 5, 5, 5, 6, 9, 2

        all_cells = [(r, c) for r in range(h) for c in range(w)]

        for _ in range(400):
            walls = frozenset(rng.sample(all_cells, wall_cnt))
            if not _floor_connected(w, h, walls):
                continue
            floors = [p for p in all_cells if p not in walls]
            if len(floors) < 6:
                continue

            # Try several start/goal pairs on the same wall layout
            for _ in range(12):
                sa, sb, ga, gb = rng.sample(floors, 4)
                board = CounterstepBoard(w, h, walls, sa, sb, ga, gb)
                analysis = analyze_state_space(CounterstepSpace(board), max_states=5000)
                if not analysis.solvable or analysis.truncated:
                    continue
                if analysis.deadlock_states > 0:
                    continue
                if not (par_lo <= analysis.optimal_length <= par_hi):
                    continue
                if analysis.greedy_solves:
                    continue
                if analysis.interesting_steps < min_catches:
                    continue
                return board

        raise RuntimeError(f"Failed to generate valid Counterstep board for seed={seed}, tier={tier}")

    def evaluate(
        self,
        board: CounterstepBoard,
        seed: int,
        tier: str,
        generation_ms: float,
    ) -> BoardEvaluation:
        analysis = analyze_state_space(CounterstepSpace(board), max_states=5000)
        fair = analysis.solvable and not analysis.truncated and analysis.deadlock_states == 0
        sig = hashlib.sha1(
            f"{board.width}x{board.height}|{sorted(board.walls)}|{board.start_a}|{board.start_b}|{board.goal_a}|{board.goal_b}".encode()
        ).hexdigest()[:12]

        # Estimate play time: planning + ~5.5s per optimal move + wall-catch insight
        est_sec = 12.0 + analysis.optimal_length * 5.2 + analysis.interesting_steps * 4.0
        level = 1 if analysis.optimal_length <= 7 else (2 if analysis.optimal_length <= 10 else 3)

        return BoardEvaluation(
            seed=seed,
            tier=tier,
            fair=fair,
            unique=fair,  # State-space puzzle: optimal par is exact and verified
            no_guess=fair,
            verdict="solved" if fair else "impossible",
            difficulty_level=level,
            deduction_rounds=analysis.interesting_steps,
            interaction_score=analysis.interesting_steps,
            step_count=analysis.optimal_length,
            estimated_seconds=est_sec,
            redundant_clues=None,
            total_clues=None,
            deadlock_states=analysis.deadlock_states,
            greedy_solves=analysis.greedy_solves,
            interesting_steps=analysis.interesting_steps,
            structural_hash=sig,
            generation_ms=generation_ms,
            board_width=board.width,
            board_height=board.height,
        )

    def to_playtest_payload(
        self,
        board: CounterstepBoard,
        evaluation: BoardEvaluation,
    ) -> dict[str, Any]:
        return {
            "label": f"Par {evaluation.step_count}",
            "width": board.width,
            "height": board.height,
            "walls": [list(p) for p in sorted(board.walls)],
            "start_a": list(board.start_a),
            "start_b": list(board.start_b),
            "goal_a": list(board.goal_a),
            "goal_b": list(board.goal_b),
            "par": evaluation.step_count,
            "proof_chips": [
                f"Exact par {evaluation.step_count}",
                f"{evaluation.interesting_steps} wall catches",
                "Greedy fails",
                "0 deadlocks",
                f"~{int(evaluation.estimated_seconds)}s",
            ],
        }
