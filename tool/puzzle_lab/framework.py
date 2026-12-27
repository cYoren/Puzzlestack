"""Core deduction and state-space solvers for procedural puzzle validation.

The deduction API mirrors `lib/core/deduction.dart` 1-to-1 so any validated
prototype translates cleanly into a Dart engine on Puzzlestack's board contract.
"""

from __future__ import annotations

from abc import ABC, abstractmethod
from collections import deque
from dataclasses import dataclass, field
from enum import Enum
from typing import Any, Callable, Generic, Hashable, Sequence, TypeVar

M = TypeVar("M", bound="DeductionModel")
S = TypeVar("S", bound=Hashable)


class PuzzleKind(str, Enum):
    """Matches Puzzlestack's Card kinds in docs/PUZZLE-BAR.md."""

    THINK = "think"
    WORD = "word"
    SNAP = "snap"


class PuzzleVerdict(str, Enum):
    """Matches PuzzleVerdict in lib/core/deduction.dart."""

    IMPOSSIBLE = "impossible"
    AMBIGUOUS = "ambiguous"
    UNFINISHED = "unfinished"
    SOLVED = "solved"


@dataclass(frozen=True)
class Choice:
    """A branching point when deterministic deduction rules run out."""

    slot: Any
    values: tuple[Any, ...]


class DeductionModel(ABC):
    """Mutable board state for rule-based deduction and solution counting."""

    @abstractmethod
    def copy(self) -> "DeductionModel":
        """Return an independent deep copy."""

    @property
    @abstractmethod
    def is_complete(self) -> bool:
        """True when every decision is made (a finished answer)."""

    @property
    @abstractmethod
    def choice(self) -> Choice | None:
        """Cheapest undecided slot with >= 2 values, or None when complete."""

    @abstractmethod
    def assume(self, slot: Any, value: Any) -> "DeductionModel":
        """Return a new copy with `slot` set to `value`."""


class DeductionRule(ABC, Generic[M]):
    """One human-understandable deduction rule, ranked by difficulty level."""

    @property
    @abstractmethod
    def level(self) -> int:
        """1 = immediate/obvious, 2 = cross-constraint, 3 = clever lookahead."""

    @property
    @abstractmethod
    def name(self) -> str:
        """Human-readable rule name for diagnostics and player hints."""

    @abstractmethod
    def apply(self, model: M) -> int:
        """Mutate `model` in place.

        Returns:
            > 0: number of decisions settled
              0: learned nothing
             -1: contradiction detected
        """


@dataclass(frozen=True)
class DeductionOutcome:
    consistent: bool
    complete: bool
    settled: int
    highest_level: int
    rounds: int
    rule_hits: dict[str, int] = field(default_factory=dict)
    rule_transitions: int = 0


@dataclass(frozen=True)
class SolutionCount:
    count: int
    truncated: bool = False

    @property
    def is_unique(self) -> bool:
        return self.count == 1 and not self.truncated


@dataclass(frozen=True)
class PuzzleRating:
    verdict: PuzzleVerdict
    level: int = 0
    solutions: int = 0
    rounds: int = 0
    settled: int = 0
    rule_hits: dict[str, int] = field(default_factory=dict)
    rule_transitions: int = 0

    @property
    def is_playable(self) -> bool:
        return self.verdict in (PuzzleVerdict.SOLVED, PuzzleVerdict.UNFINISHED)


def deduce(model: M, rules: Sequence[DeductionRule[M]]) -> DeductionOutcome:
    """Apply `rules` to fixed point, easy rules first, stopping on contradiction."""
    settled = 0
    highest_level = 0
    rounds = 0
    rule_hits: dict[str, int] = {}
    rule_transitions = 0
    last_rule_name: str | None = None

    while True:
        changed = False
        for rule in rules:
            n = rule.apply(model)
            if n < 0:
                return DeductionOutcome(
                    consistent=False,
                    complete=False,
                    settled=settled,
                    highest_level=highest_level,
                    rounds=rounds,
                    rule_hits=rule_hits,
                    rule_transitions=rule_transitions,
                )
            if n > 0:
                changed = True
                settled += n
                highest_level = max(highest_level, rule.level)
                rule_hits[rule.name] = rule_hits.get(rule.name, 0) + n
                if last_rule_name is not None and last_rule_name != rule.name:
                    rule_transitions += 1
                last_rule_name = rule.name
        if not changed:
            break
        rounds += 1

    return DeductionOutcome(
        consistent=True,
        complete=model.is_complete,
        settled=settled,
        highest_level=highest_level,
        rounds=rounds,
        rule_hits=rule_hits,
        rule_transitions=rule_transitions,
    )


def count_solutions(
    model: M,
    rules: Sequence[DeductionRule[M]],
    *,
    limit: int = 2,
    max_nodes: int = 50_000,
) -> SolutionCount:
    """Count solutions up to `limit`, reasoning first and branching only when stuck."""
    nodes = 0
    truncated = False

    def search(board: M) -> int:
        nonlocal nodes, truncated
        if truncated:
            return 0
        nodes += 1
        if nodes > max_nodes:
            truncated = True
            return 0

        outcome = deduce(board, rules)
        if not outcome.consistent:
            return 0
        if board.is_complete:
            return 1

        ch = board.choice
        if ch is None:
            return 0

        found = 0
        for val in ch.values:
            found += search(board.assume(ch.slot, val))  # type: ignore[arg-type]
            if found >= limit:
                break
        return found

    count = search(model.copy())  # type: ignore[arg-type]
    return SolutionCount(min(count, limit), truncated=truncated)


def solving_level(
    model: M,
    rules: Sequence[DeductionRule[M]],
) -> tuple[int | None, DeductionOutcome | None]:
    """Return `(lowest_level, outcome)` whose rules alone finish `model`."""
    if model.is_complete:
        return 0, DeductionOutcome(True, True, 0, 0, 0)

    levels = sorted({r.level for r in rules})
    for lvl in levels:
        subset = [r for r in rules if r.level <= lvl]
        board = model.copy()
        outcome = deduce(board, subset)  # type: ignore[arg-type]
        if not outcome.consistent:
            return None, outcome
        if outcome.complete:
            return lvl, outcome
    return None, None


def rate(
    model: M,
    rules: Sequence[DeductionRule[M]],
    *,
    limit: int = 2,
    max_nodes: int = 50_000,
) -> PuzzleRating:
    """Grade a deduction board for uniqueness, no-guess solvability, and depth."""
    sols = count_solutions(model, rules, limit=limit, max_nodes=max_nodes)
    if sols.truncated:
        raise RuntimeError(
            f"count_solutions hit max_nodes={max_nodes} before finding {limit} solutions"
        )
    if sols.count == 0:
        return PuzzleRating(PuzzleVerdict.IMPOSSIBLE, solutions=0)
    if sols.count > 1:
        return PuzzleRating(PuzzleVerdict.AMBIGUOUS, solutions=sols.count)

    lvl, outcome = solving_level(model, rules)
    if lvl is None or outcome is None:
        return PuzzleRating(PuzzleVerdict.UNFINISHED, solutions=1)
    return PuzzleRating(
        PuzzleVerdict.SOLVED,
        level=lvl,
        solutions=1,
        rounds=outcome.rounds,
        settled=outcome.settled,
        rule_hits=outcome.rule_hits,
        rule_transitions=outcome.rule_transitions,
    )


# ---------------------------------------------------------------------------
# State-space / move puzzle analysis (for sliding, pushing, routing puzzles)
# ---------------------------------------------------------------------------


class StateSpacePuzzle(ABC, Generic[S]):
    """Interface for finite move-based puzzles analyzed by exact BFS."""

    @property
    @abstractmethod
    def initial_state(self) -> S:
        """Starting state."""

    @abstractmethod
    def is_goal(self, state: S) -> bool:
        """True if `state` wins the puzzle."""

    @abstractmethod
    def neighbors(self, state: S) -> Sequence[tuple[str, S]]:
        """Return `(action_name, next_state)` pairs reachable in one move."""

    def greedy_heuristic(self, state: S) -> float:
        """Lower = looks closer to goal to a naive player. Optional."""
        return 0.0

    def is_interesting_step(self, prev_state: S, action: str, next_state: S) -> bool:
        """Optional domain hook: e.g. wall-catch, piece interaction, detour."""
        return False


@dataclass(frozen=True)
class StateSpaceAnalysis:
    solvable: bool
    optimal_length: int
    optimal_path: tuple[str, ...]
    optimal_solutions_count: int
    reachable_states: int
    deadlock_states: int
    greedy_solves: bool
    interesting_steps: int
    truncated: bool = False


def analyze_state_space(
    puzzle: StateSpacePuzzle[S],
    *,
    max_states: int = 25_000,
    greedy_step_cap: int = 40,
) -> StateSpaceAnalysis:
    """Exact BFS shortest-path, deadlock audit, and greedy-trap test."""
    start = puzzle.initial_state
    dist: dict[S, int] = {start: 0}
    parents: dict[S, tuple[S | None, str | None]] = {start: (None, None)}
    reverse_edges: dict[S, list[S]] = {start: []}
    ways_to: dict[S, int] = {start: 1}
    queue: deque[S] = deque([start])

    goal_states: list[S] = []
    truncated = False

    while queue:
        cur = queue.popleft()
        cur_d = dist[cur]
        if puzzle.is_goal(cur):
            goal_states.append(cur)
            # Goal states are terminal: do not expand moves past a solved state.
            continue
        for action, nxt in puzzle.neighbors(cur):
            if nxt == cur:
                continue
            reverse_edges.setdefault(nxt, []).append(cur)
            if nxt not in dist:
                if len(dist) >= max_states:
                    truncated = True
                    continue
                dist[nxt] = cur_d + 1
                parents[nxt] = (cur, action)
                ways_to[nxt] = ways_to[cur]
                queue.append(nxt)
            elif dist[nxt] == cur_d + 1:
                ways_to[nxt] = min(999, ways_to[nxt] + ways_to[cur])

    if not goal_states:
        return StateSpaceAnalysis(
            solvable=False,
            optimal_length=-1,
            optimal_path=(),
            optimal_solutions_count=0,
            reachable_states=len(dist),
            deadlock_states=len(dist),
            greedy_solves=False,
            interesting_steps=0,
            truncated=truncated,
        )

    best_len = min(dist[g] for g in goal_states)
    best_goals = [g for g in goal_states if dist[g] == best_len]
    optimal_solutions_count = sum(ways_to[g] for g in best_goals)

    # Reconstruct one optimal path.
    chosen_goal = best_goals[0]
    actions_rev: list[str] = []
    states_rev: list[S] = [chosen_goal]
    cur = chosen_goal
    while cur != start:
        prev_s, act = parents[cur]
        assert prev_s is not None and act is not None
        actions_rev.append(act)
        states_rev.append(prev_s)
        cur = prev_s
    actions = tuple(reversed(actions_rev))
    states = list(reversed(states_rev))

    interesting = sum(
        1
        for i, act in enumerate(actions)
        if puzzle.is_interesting_step(states[i], act, states[i + 1])
    )

    # Backwards reachability from all goal states to count true deadlocks.
    can_win: set[S] = set(goal_states)
    rqueue: deque[S] = deque(goal_states)
    while rqueue:
        node = rqueue.popleft()
        for prev in reverse_edges.get(node, ()):
            if prev not in can_win:
                can_win.add(prev)
                rqueue.append(prev)
    deadlock_states = len(dist) - len(can_win)

    # Naive greedy player simulation (hill-climbing without lookahead).
    greedy_solves = False
    g_cur = start
    g_visited: set[S] = {start}
    for _ in range(greedy_step_cap):
        if puzzle.is_goal(g_cur):
            greedy_solves = True
            break
        candidates = [
            (puzzle.greedy_heuristic(nxt), act, nxt)
            for act, nxt in puzzle.neighbors(g_cur)
            if nxt != g_cur and nxt not in g_visited
        ]
        if not candidates:
            break
        candidates.sort(key=lambda t: t[0])
        _, _, best_nxt = candidates[0]
        g_cur = best_nxt
        g_visited.add(g_cur)
    if puzzle.is_goal(g_cur):
        greedy_solves = True

    return StateSpaceAnalysis(
        solvable=True,
        optimal_length=best_len,
        optimal_path=actions,
        optimal_solutions_count=optimal_solutions_count,
        reachable_states=len(dist),
        deadlock_states=deadlock_states,
        greedy_solves=greedy_solves,
        interesting_steps=interesting,
        truncated=truncated,
    )


# ---------------------------------------------------------------------------
# Prototype contract (shared between validator, CLI, and HTML exporter)
# ---------------------------------------------------------------------------


@dataclass(frozen=True)
class PuzzleMeta:
    """Contract metadata checked against docs/PUZZLE-BAR.md."""

    id: str
    name: str
    goal_line: str
    kind: PuzzleKind
    renderer: str  # "grid_toggle" | "dual_token_move" | "edge_path"
    tap_only: bool = True
    grid_width: int = 5
    grid_height: int = 5
    estimated_seconds_per_step: float = 4.0
    mechanic_pitch: str = ""
    mechanic_tags: tuple[str, ...] = ()
    novelty_claim: str = ""
    difficulty_tiers: tuple[str, ...] = ("feed", "medium", "spicy")


@dataclass(frozen=True)
class BoardEvaluation:
    """Result of validating one generated board instance."""

    seed: int
    tier: str
    fair: bool
    unique: bool
    no_guess: bool
    verdict: str
    difficulty_level: int
    deduction_rounds: int
    interaction_score: int
    step_count: int
    estimated_seconds: float
    redundant_clues: int | None
    total_clues: int | None
    deadlock_states: int = 0
    greedy_solves: bool | None = None
    interesting_steps: int = 0
    structural_hash: str = ""
    generation_ms: float = 0.0
    board_width: int | None = None
    board_height: int | None = None
    notes: tuple[str, ...] = ()


class PuzzlePrototype(ABC):
    """Base class every proposed procedural puzzle implements."""

    @property
    @abstractmethod
    def meta(self) -> PuzzleMeta:
        """Metadata and Puzzlestack bar properties."""

    @abstractmethod
    def generate(self, seed: int, tier: str = "feed") -> Any:
        """Deterministically generate one board for `(seed, tier)`."""

    @abstractmethod
    def evaluate(self, board: Any, seed: int, tier: str, generation_ms: float) -> BoardEvaluation:
        """Validate one board and compute fairness + anti-homework metrics."""

    @abstractmethod
    def to_playtest_payload(self, board: Any, evaluation: BoardEvaluation) -> dict[str, Any]:
        """Serialize a validated board for the self-contained HTML playtest artifact."""
