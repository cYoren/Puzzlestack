"""Prototype 1: Sunfall: Sunlight and Shadow Deduction Puzzle.

Original mechanic:
- Sunlight shines straight down every column.
- Place Walls (cannot touch orthogonally). Any empty cell below a Wall in the
  same column falls into Shadow.
- Sun cells must stay lit (no Wall on or above them).
- Moon cells must sit in shadow (empty, with at least one Wall strictly above).
- Row numbers show how many Walls belong in that row.

Proven 100% unique, no-guess, and minimal using DeductionModel + ordered rules.
"""

from __future__ import annotations

from dataclasses import dataclass
import hashlib
import random
from typing import Any

from ..framework import (
    BoardEvaluation,
    Choice,
    DeductionModel,
    DeductionRule,
    PuzzleKind,
    PuzzleMeta,
    PuzzlePrototype,
    PuzzleVerdict,
    count_solutions,
    deduce,
    rate,
)

UNKNOWN = -1
CLEAR = 0
WALL = 1


@dataclass(frozen=True)
class SunfallBoard:
    width: int
    height: int
    suns: tuple[tuple[int, int], ...]
    moons: tuple[tuple[int, int], ...]
    row_counts: tuple[int | None, ...]
    solution_walls: tuple[tuple[int, int], ...]


class SunfallModel(DeductionModel):
    """Mutable deduction state for Sunfall."""

    def __init__(
        self,
        width: int,
        height: int,
        suns: frozenset[tuple[int, int]],
        moons: frozenset[tuple[int, int]],
        row_counts: tuple[int | None, ...],
        grid: list[list[int]] | None = None,
    ) -> None:
        self.width = width
        self.height = height
        self.suns = suns
        self.moons = moons
        self.row_counts = row_counts
        if grid is None:
            self.grid = [[UNKNOWN] * width for _ in range(height)]
        else:
            self.grid = [row[:] for row in grid]

    @classmethod
    def from_board(cls, board: SunfallBoard) -> "SunfallModel":
        return cls(
            width=board.width,
            height=board.height,
            suns=frozenset(board.suns),
            moons=frozenset(board.moons),
            row_counts=board.row_counts,
        )

    def copy(self) -> "SunfallModel":
        return SunfallModel(
            self.width, self.height, self.suns, self.moons, self.row_counts, self.grid
        )

    @property
    def is_complete(self) -> bool:
        for r in range(self.height):
            for c in range(self.width):
                if self.grid[r][c] == UNKNOWN:
                    return False
        return True

    @property
    def choice(self) -> Choice | None:
        # Pick the most constrained undecided cell (prefer rows with row counts
        # or columns with unsatisfied moons).
        best_score = -1
        best_slot: tuple[int, int] | None = None
        for r in range(self.height):
            rc = self.row_counts[r]
            row_open = sum(1 for c in range(self.width) if self.grid[r][c] == UNKNOWN)
            for c in range(self.width):
                if self.grid[r][c] != UNKNOWN:
                    continue
                score = 0
                if rc is not None and row_open > 0:
                    score += 10 - min(9, row_open)
                if any(mr > r and mc == c for mr, mc in self.moons):
                    score += 5
                if score > best_score:
                    best_score = score
                    best_slot = (r, c)
        if best_slot is None:
            return None
        return Choice(best_slot, (WALL, CLEAR))

    def assume(self, slot: Any, value: Any) -> "SunfallModel":
        r, c = slot
        nxt = self.copy()
        nxt.grid[r][c] = value
        return nxt

    def set_cell(self, r: int, c: int, val: int) -> int:
        cur = self.grid[r][c]
        if cur == val:
            return 0
        if cur != UNKNOWN:
            return -1
        self.grid[r][c] = val
        return 1


# ---------------------------------------------------------------------------
# Ordered human deduction rules (Level 1 -> Level 2 -> Level 3)
# ---------------------------------------------------------------------------


class SunClearRule(DeductionRule[SunfallModel]):
    level = 1
    name = "Sun sightline"

    def apply(self, model: SunfallModel) -> int:
        settled = 0
        for sr, sc in model.suns:
            for r in range(sr + 1):
                res = model.set_cell(r, sc, CLEAR)
                if res < 0:
                    return -1
                settled += res
        return settled


class MoonShadeRule(DeductionRule[SunfallModel]):
    level = 1
    name = "Moon shadow"

    def apply(self, model: SunfallModel) -> int:
        settled = 0
        for mr, mc in model.moons:
            res = model.set_cell(mr, mc, CLEAR)
            if res < 0:
                return -1
            settled += res

            has_wall = False
            open_above: list[int] = []
            for r in range(mr):
                v = model.grid[r][mc]
                if v == WALL:
                    has_wall = True
                    break
                if v == UNKNOWN:
                    open_above.append(r)
            if not has_wall:
                if not open_above:
                    return -1
                if len(open_above) == 1:
                    res = model.set_cell(open_above[0], mc, WALL)
                    if res < 0:
                        return -1
                    settled += res
        return settled


class NoTouchRule(DeductionRule[SunfallModel]):
    level = 1
    name = "Walls cannot touch"

    def apply(self, model: SunfallModel) -> int:
        settled = 0
        for r in range(model.height):
            for c in range(model.width):
                if model.grid[r][c] != WALL:
                    continue
                for dr, dc in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nr, nc = r + dr, c + dc
                    if 0 <= nr < model.height and 0 <= nc < model.width:
                        res = model.set_cell(nr, nc, CLEAR)
                        if res < 0:
                            return -1
                        settled += res
        return settled


class RowCountRule(DeductionRule[SunfallModel]):
    level = 1
    name = "Row wall count"

    def apply(self, model: SunfallModel) -> int:
        settled = 0
        for r, target in enumerate(model.row_counts):
            if target is None:
                continue
            walls = 0
            opens: list[int] = []
            for c in range(model.width):
                v = model.grid[r][c]
                if v == WALL:
                    walls += 1
                elif v == UNKNOWN:
                    opens.append(c)
            if walls > target or walls + len(opens) < target:
                return -1
            if walls == target and opens:
                for c in opens:
                    res = model.set_cell(r, c, CLEAR)
                    if res < 0:
                        return -1
                    settled += res
            elif walls + len(opens) == target and opens:
                for c in opens:
                    res = model.set_cell(r, c, WALL)
                    if res < 0:
                        return -1
                    settled += res
        return settled


def _max_non_adjacent(cols: list[int]) -> int:
    """Maximum independent set size in sorted column indices (1D path)."""
    if not cols:
        return 0
    prev_col = -10
    take = 0
    skip = 0
    for c in cols:
        if c == prev_col + 1:
            new_take = skip + 1
            new_skip = max(take, skip)
        else:
            best = max(take, skip)
            new_take = best + 1
            new_skip = best
        take, skip = new_take, new_skip
        prev_col = c
    return max(take, skip)


class RowPackingRule(DeductionRule[SunfallModel]):
    level = 2
    name = "Row spacing pack"

    def apply(self, model: SunfallModel) -> int:
        settled = 0
        for r, target in enumerate(model.row_counts):
            if target is None:
                continue
            walls = sum(1 for c in range(model.width) if model.grid[r][c] == WALL)
            need = target - walls
            if need <= 0:
                continue
            opens = [c for c in range(model.width) if model.grid[r][c] == UNKNOWN]
            if _max_non_adjacent(opens) < need:
                return -1
            for c in opens:
                without_c = [x for x in opens if x != c]
                if _max_non_adjacent(without_c) < need:
                    res = model.set_cell(r, c, WALL)
                    if res < 0:
                        return -1
                    settled += res
                    continue
                with_c_rest = [x for x in opens if abs(x - c) > 1]
                if 1 + _max_non_adjacent(with_c_rest) < need:
                    res = model.set_cell(r, c, CLEAR)
                    if res < 0:
                        return -1
                    settled += res
        return settled


class MoonRowClaimRule(DeductionRule[SunfallModel]):
    level = 2
    name = "Moon claims row"

    def apply(self, model: SunfallModel) -> int:
        settled = 0
        # For every unsatisfied moon whose remaining candidate walls all sit in one row r,
        # that column claims 1 wall in row r.
        claims_by_row: dict[int, set[int]] = {}
        for mr, mc in model.moons:
            if any(model.grid[r][mc] == WALL for r in range(mr)):
                continue
            cand_rows = [r for r in range(mr) if model.grid[r][mc] == UNKNOWN]
            if not cand_rows:
                return -1
            if len(cand_rows) == 1:
                claims_by_row.setdefault(cand_rows[0], set()).add(mc)
        for r, claimed_cols in claims_by_row.items():
            target = model.row_counts[r]
            if target is None:
                continue
            walls = sum(1 for c in range(model.width) if model.grid[r][c] == WALL)
            need = target - walls
            if len(claimed_cols) > need:
                return -1
            if len(claimed_cols) == need:
                for c in range(model.width):
                    if c not in claimed_cols and model.grid[r][c] == UNKNOWN:
                        res = model.set_cell(r, c, CLEAR)
                        if res < 0:
                            return -1
                        settled += res
        return settled


class LookaheadRule(DeductionRule[SunfallModel]):
    level = 3
    name = "Cross-row lookahead"

    def apply(self, model: SunfallModel) -> int:
        base_rules: tuple[DeductionRule[SunfallModel], ...] = (
            SunClearRule(),
            MoonShadeRule(),
            NoTouchRule(),
            RowCountRule(),
            RowPackingRule(),
            MoonRowClaimRule(),
        )
        for r in range(model.height):
            for c in range(model.width):
                if model.grid[r][c] != UNKNOWN:
                    continue
                for trial, forced in ((WALL, CLEAR), (CLEAR, WALL)):
                    probe = model.assume((r, c), trial)
                    out = deduce(probe, base_rules)
                    if not out.consistent:
                        res = model.set_cell(r, c, forced)
                        if res < 0:
                            return -1
                        return res
        return 0


SUNFALL_FAST_RULES: tuple[DeductionRule[SunfallModel], ...] = (
    SunClearRule(),
    MoonShadeRule(),
    NoTouchRule(),
    RowCountRule(),
    RowPackingRule(),
    MoonRowClaimRule(),
)

SUNFALL_RULES: tuple[DeductionRule[SunfallModel], ...] = (
    *SUNFALL_FAST_RULES,
    LookaheadRule(),
)


def _trace_hints(board: SunfallBoard) -> list[dict[str, Any]]:
    """Record the step-by-step logical order in which walls are deduced."""
    model = SunfallModel.from_board(board)
    hints: list[dict[str, Any]] = []
    seen: set[tuple[int, int]] = set()
    for _ in range(board.width * board.height + 5):
        changed = False
        for rule in SUNFALL_RULES:
            before = [row[:] for row in model.grid]
            n = rule.apply(model)
            if n > 0:
                changed = True
                for r in range(model.height):
                    for c in range(model.width):
                        if before[r][c] == UNKNOWN and model.grid[r][c] == WALL:
                            if (r, c) not in seen:
                                seen.add((r, c))
                                hints.append({"cell": [r, c], "value": 1, "rule": rule.name})
                break
        if not changed or model.is_complete:
            break
    return hints


def _is_deducibly_unique(board: SunfallBoard, *, allow_lookahead: bool = True) -> bool:
    """Fast sound uniqueness check: if deduction rules finish the board cleanly,
    every deduced cell is forced in all solutions, so the solution is unique."""
    model = SunfallModel.from_board(board)
    out = deduce(model, SUNFALL_FAST_RULES)
    if not out.consistent:
        return False
    if out.complete:
        return True
    if not allow_lookahead:
        return False
    out2 = deduce(model, SUNFALL_RULES)
    return out2.consistent and out2.complete


def _count_redundant_clues(board: SunfallBoard) -> tuple[int, int]:
    """Check how many clues can be removed while keeping a unique no-guess board."""
    redundant = 0
    total = len(board.suns) + len(board.moons) + sum(1 for x in board.row_counts if x is not None)

    for s in board.suns:
        reduced = SunfallBoard(
            board.width,
            board.height,
            tuple(x for x in board.suns if x != s),
            board.moons,
            board.row_counts,
            board.solution_walls,
        )
        if _is_deducibly_unique(reduced):
            redundant += 1

    for m in board.moons:
        reduced = SunfallBoard(
            board.width,
            board.height,
            board.suns,
            tuple(x for x in board.moons if x != m),
            board.row_counts,
            board.solution_walls,
        )
        if _is_deducibly_unique(reduced):
            redundant += 1

    for r, val in enumerate(board.row_counts):
        if val is None:
            continue
        rc = list(board.row_counts)
        rc[r] = None
        reduced = SunfallBoard(
            board.width,
            board.height,
            board.suns,
            board.moons,
            tuple(rc),
            board.solution_walls,
        )
        if _is_deducibly_unique(reduced):
            redundant += 1

    return redundant, total


class SunfallPrototype(PuzzlePrototype):
    @property
    def meta(self) -> PuzzleMeta:
        return PuzzleMeta(
            id="sunfall",
            name="Sunfall",
            goal_line="Place walls to shade moons and keep suns in light.",
            kind=PuzzleKind.THINK,
            renderer="grid_toggle",
            tap_only=True,
            grid_width=5,
            grid_height=5,
            estimated_seconds_per_step=4.5,
            mechanic_pitch="Sunlight drops straight down. Walls cast shadows and cannot touch orthogonally.",
            mechanic_tags=("shadow_occlusion", "no_touch_placement"),
            novelty_claim="Directional downward shadow casting couples suns, moons, and non-touching walls.",
            difficulty_tiers=("feed", "medium", "spicy"),
        )

    def _sample_walls(self, rng: random.Random, w: int, h: int, target_walls: int) -> list[tuple[int, int]]:
        cells = [(r, c) for r in range(h) for c in range(w)]
        rng.shuffle(cells)
        walls: set[tuple[int, int]] = set()
        for r, c in cells:
            if len(walls) >= target_walls:
                break
            if any((r + dr, c + dc) in walls for dr, dc in ((-1, 0), (1, 0), (0, -1), (0, 1))):
                continue
            walls.add((r, c))
        return sorted(walls)

    def generate(self, seed: int, tier: str = "feed") -> SunfallBoard:
        rng = random.Random(seed)
        if tier == "spicy":
            w, h, wall_lo, wall_hi, min_level, min_rounds = 6, 6, 7, 9, 2, 3
        elif tier == "medium":
            w, h, wall_lo, wall_hi, min_level, min_rounds = 5, 5, 5, 7, 2, 3
        else:
            w, h, wall_lo, wall_hi, min_level, min_rounds = 5, 5, 5, 7, 1, 2

        best_fallback: SunfallBoard | None = None

        for _ in range(250):
            target_walls = rng.randint(wall_lo, wall_hi)
            walls = self._sample_walls(rng, w, h, target_walls)
            if len(walls) < wall_lo:
                continue
            wall_set = set(walls)

            # Determine lit and shaded cells
            lit_cells: list[tuple[int, int]] = []
            shaded_cells: list[tuple[int, int]] = []
            for c in range(w):
                blocked = False
                for r in range(h):
                    if (r, c) in wall_set:
                        blocked = True
                    elif blocked:
                        shaded_cells.append((r, c))
                    else:
                        lit_cells.append((r, c))

            if len(lit_cells) < 3 or len(shaded_cells) < 3:
                continue

            row_counts: list[int | None] = [
                sum(1 for r, _ in walls if r == row) for row in range(h)
            ]
            suns = list(lit_cells)
            moons = list(shaded_cells)
            rng.shuffle(suns)
            rng.shuffle(moons)

            # Quick check: full clue set must be solvable
            full = SunfallBoard(w, h, tuple(sorted(suns)), tuple(sorted(moons)), tuple(row_counts), tuple(walls))
            if not _is_deducibly_unique(full):
                continue

            # Minimal pruning: try dropping suns, moons, and optional row counts
            # so every single remaining clue is load-bearing.
            # Prefer pruning lower/duplicate-column moons first so surviving moons stay spread out.
            seen_moon_cols: set[int] = set()
            dup_moons: list[tuple[int, int]] = []
            primary_moons: list[tuple[int, int]] = []
            for m in sorted(moons):
                if m[1] in seen_moon_cols:
                    dup_moons.append(m)
                else:
                    seen_moon_cols.add(m[1])
                    primary_moons.append(m)
            rest_items: list[tuple[str, Any]] = (
                [("sun", s) for s in suns]
                + [("moon", m) for m in primary_moons]
                + [("row", r) for r in range(h)]
            )
            rng.shuffle(rest_items)
            items: list[tuple[str, Any]] = [("moon", m) for m in dup_moons] + rest_items
            use_la = tier == "spicy"

            cur_suns = set(suns)
            cur_moons = set(moons)
            cur_rows = list(row_counts)

            for kind, val in items:
                if kind == "sun":
                    if len(cur_suns) <= 2:
                        continue
                    test_suns = cur_suns - {val}
                    cand = SunfallBoard(w, h, tuple(sorted(test_suns)), tuple(sorted(cur_moons)), tuple(cur_rows), tuple(walls))
                    if _is_deducibly_unique(cand, allow_lookahead=use_la):
                        cur_suns = test_suns
                elif kind == "moon":
                    if len(cur_moons) <= 2:
                        continue
                    test_moons = cur_moons - {val}
                    cand = SunfallBoard(w, h, tuple(sorted(cur_suns)), tuple(sorted(test_moons)), tuple(cur_rows), tuple(walls))
                    if _is_deducibly_unique(cand, allow_lookahead=use_la):
                        cur_moons = test_moons
                else:
                    if sum(1 for x in cur_rows if x is not None) <= h - 2:
                        continue
                    test_rows = cur_rows[:]
                    test_rows[val] = None
                    cand = SunfallBoard(w, h, tuple(sorted(cur_suns)), tuple(sorted(cur_moons)), tuple(test_rows), tuple(walls))
                    if _is_deducibly_unique(cand, allow_lookahead=use_la):
                        cur_rows = test_rows

            # Fixed-point minimality pass: drop any sun, moon, or row count whose
            # removal still leaves a unique no-guess board.
            while True:
                dropped = False
                for s in list(cur_suns):
                    if len(cur_suns) <= 1:
                        break
                    test_suns = cur_suns - {s}
                    cand = SunfallBoard(w, h, tuple(sorted(test_suns)), tuple(sorted(cur_moons)), tuple(cur_rows), tuple(walls))
                    if _is_deducibly_unique(cand, allow_lookahead=use_la):
                        cur_suns = test_suns
                        dropped = True
                for m in list(cur_moons):
                    if len(cur_moons) <= 1:
                        break
                    test_moons = cur_moons - {m}
                    cand = SunfallBoard(w, h, tuple(sorted(cur_suns)), tuple(sorted(test_moons)), tuple(cur_rows), tuple(walls))
                    if _is_deducibly_unique(cand, allow_lookahead=use_la):
                        cur_moons = test_moons
                        dropped = True
                for r in range(h):
                    if cur_rows[r] is None:
                        continue
                    test_rows = cur_rows[:]
                    test_rows[r] = None
                    cand = SunfallBoard(w, h, tuple(sorted(cur_suns)), tuple(sorted(cur_moons)), tuple(test_rows), tuple(walls))
                    if _is_deducibly_unique(cand, allow_lookahead=use_la):
                        cur_rows = test_rows
                        dropped = True
                if not dropped:
                    break

            final = SunfallBoard(
                w,
                h,
                tuple(sorted(cur_suns)),
                tuple(sorted(cur_moons)),
                tuple(cur_rows),
                tuple(walls),
            )
            rating = rate(SunfallModel.from_board(final), SUNFALL_RULES)
            if rating.verdict != PuzzleVerdict.SOLVED:
                continue
            if not cur_suns or not cur_moons:
                continue
            red, _ = _count_redundant_clues(final)
            if red > 0:
                continue
            if rating.rounds >= 2 and rating.rule_transitions >= 2:
                best_fallback = final
            if rating.level >= min_level and rating.rounds >= min_rounds and rating.rule_transitions >= 3:
                return final

        if best_fallback is not None:
            return best_fallback
        raise RuntimeError(f"Failed to generate valid Sunfall board for seed={seed}, tier={tier}")

    def evaluate(
        self,
        board: SunfallBoard,
        seed: int,
        tier: str,
        generation_ms: float,
    ) -> BoardEvaluation:
        model = SunfallModel.from_board(board)
        rating = rate(model, SUNFALL_RULES)
        redundant, total_clues = _count_redundant_clues(board)
        sig = hashlib.sha1(
            f"{board.width}x{board.height}|{board.suns}|{board.moons}|{board.row_counts}".encode()
        ).hexdigest()[:12]

        # Estimate human solve time from deduction rounds, wall count, and rule level
        steps = len(board.solution_walls) + rating.rounds
        est_sec = 18.0 + len(board.solution_walls) * 4.5 + rating.rounds * 4.0 + (rating.level - 1) * 14.0

        return BoardEvaluation(
            seed=seed,
            tier=tier,
            fair=rating.verdict == PuzzleVerdict.SOLVED,
            unique=rating.solutions == 1,
            no_guess=rating.verdict == PuzzleVerdict.SOLVED,
            verdict=rating.verdict.value,
            difficulty_level=rating.level,
            deduction_rounds=rating.rounds,
            interaction_score=rating.rule_transitions,
            step_count=steps,
            estimated_seconds=est_sec,
            redundant_clues=redundant,
            total_clues=total_clues,
            structural_hash=sig,
            generation_ms=generation_ms,
            board_width=board.width,
            board_height=board.height,
        )

    def to_playtest_payload(
        self,
        board: SunfallBoard,
        evaluation: BoardEvaluation,
    ) -> dict[str, Any]:
        return {
            "label": f"L{evaluation.difficulty_level}",
            "width": board.width,
            "height": board.height,
            "light_dir": "down",
            "suns": [list(s) for s in board.suns],
            "moons": [list(m) for m in board.moons],
            "row_counts": list(board.row_counts),
            "solution_walls": [list(w) for w in board.solution_walls],
            "ordered_hints": _trace_hints(board),
            "proof_chips": [
                "1 unique solution",
                f"No-guess L{evaluation.difficulty_level}",
                f"{evaluation.deduction_rounds} deduction rounds",
                f"{evaluation.redundant_clues} redundant clues",
                f"~{int(evaluation.estimated_seconds)}s",
            ],
        }
