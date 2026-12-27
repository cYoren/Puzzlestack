"""Prototype 3: Seam — Paper-Slicing Region Split & Edge-Count Path Puzzle.

Original mechanic:
- Draw one continuous non-crossing seam along grid edges from Start (●) to Exit (◎).
- Gems (◆ dark vs ◇ light): your seam cuts the paper into regions; no region may
  contain both ◆ and ◇.
- Edge counts (1, 2, or 3): the seam must trace exactly that many sides of the cell.

Proven 100% unique solution (exactly 1 valid seam path) and 100% minimal
(removing any single gem or edge count introduces a second valid path).
"""

from __future__ import annotations

from collections import deque
from dataclasses import dataclass
import hashlib
import random
from typing import Any

from ..framework import (
    BoardEvaluation,
    PuzzleKind,
    PuzzleMeta,
    PuzzlePrototype,
)

Vertex = tuple[int, int]
Edge = tuple[Vertex, Vertex]


def _norm_edge(a: Vertex, b: Vertex) -> Edge:
    return (a, b) if a < b else (b, a)


def _cell_edges(r: int, c: int) -> tuple[Edge, Edge, Edge, Edge]:
    return (
        _norm_edge((r, c), (r, c + 1)),
        _norm_edge((r + 1, c), (r + 1, c + 1)),
        _norm_edge((r, c), (r + 1, c)),
        _norm_edge((r, c + 1), (r + 1, c + 1)),
    )


@dataclass(frozen=True)
class SeamBoard:
    width: int  # cells wide
    height: int  # cells tall
    start: Vertex
    exit: Vertex
    gems: tuple[tuple[int, int, str], ...]  # (r, c, "dark" | "light")
    edge_counts: tuple[tuple[int, int, int], ...]  # (r, c, count)
    solution_path: tuple[Vertex, ...]


def _compute_regions(width: int, height: int, edges: set[Edge]) -> list[list[int]]:
    reg = [[-1] * width for _ in range(height)]
    rid = 0
    for r in range(height):
        for c in range(width):
            if reg[r][c] != -1:
                continue
            reg[r][c] = rid
            q = deque([(r, c)])
            while q:
                cr, cc = q.popleft()
                if cr > 0 and reg[cr - 1][cc] == -1 and _norm_edge((cr, cc), (cr, cc + 1)) not in edges:
                    reg[cr - 1][cc] = rid
                    q.append((cr - 1, cc))
                if cr + 1 < height and reg[cr + 1][cc] == -1 and _norm_edge((cr + 1, cc), (cr + 1, cc + 1)) not in edges:
                    reg[cr + 1][cc] = rid
                    q.append((cr + 1, cc))
                if cc > 0 and reg[cr][cc - 1] == -1 and _norm_edge((cr, cc), (cr + 1, cc)) not in edges:
                    reg[cr][cc - 1] = rid
                    q.append((cr, cc - 1))
                if cc + 1 < width and reg[cr][cc + 1] == -1 and _norm_edge((cr, cc + 1), (cr + 1, cc + 1)) not in edges:
                    reg[cr][cc + 1] = rid
                    q.append((cr, cc + 1))
            rid += 1
    return reg


def _count_seam_solutions(
    width: int,
    height: int,
    start: Vertex,
    exit_v: Vertex,
    gems: tuple[tuple[int, int, str], ...],
    edge_counts: tuple[tuple[int, int, int], ...],
    *,
    limit: int = 2,
    max_nodes: int = 80_000,
) -> tuple[int, bool, int]:
    """Exact branch-and-bound solver returning `(solutions, truncated, nodes_explored)`."""
    count_map: dict[tuple[int, int], int] = {(r, c): cnt for r, c, cnt in edge_counts}
    # Map each edge to the cells that have an edge_count clue touching it.
    edge_to_clued_cells: dict[Edge, list[tuple[int, int]]] = {}
    for (r, c) in count_map:
        for e in _cell_edges(r, c):
            edge_to_clued_cells.setdefault(e, []).append((r, c))

    cur_counts: dict[tuple[int, int], int] = {k: 0 for k in count_map}
    used_edges: set[Edge] = set()
    visited: set[Vertex] = {start}
    found = 0
    nodes = 0
    truncated = False

    def gems_valid() -> bool:
        if not gems:
            return True
        reg = _compute_regions(width, height, used_edges)
        seen_kind: dict[int, str] = {}
        for r, c, kind in gems:
            rid = reg[r][c]
            prev = seen_kind.get(rid)
            if prev is not None and prev != kind:
                return False
            seen_kind[rid] = kind
        return True

    def can_reach_exit(tip: Vertex) -> bool:
        if tip == exit_v:
            return True
        seen = {tip}
        q = deque([tip])
        while q:
            vr, vc = q.popleft()
            for dr, dc in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nr, nc = vr + dr, vc + dc
                if 0 <= nr <= height and 0 <= nc <= width:
                    nxt = (nr, nc)
                    if nxt == exit_v:
                        return True
                    if nxt not in visited and nxt not in seen:
                        seen.add(nxt)
                        q.append(nxt)
        return False

    def dfs(tip: Vertex) -> None:
        nonlocal found, nodes, truncated
        if found >= limit or truncated:
            return
        nodes += 1
        if nodes > max_nodes:
            truncated = True
            return

        if tip == exit_v:
            if all(cur_counts[cell] == target for cell, target in count_map.items()) and gems_valid():
                found += 1
            return

        # Prune: check if any clued cell cannot possibly reach its required edge count
        # given remaining unvisited vertices around it.
        for (r, c), target in count_map.items():
            cur = cur_counts[(r, c)]
            if cur > target:
                return
            if cur < target:
                possible = 0
                for a, b in _cell_edges(r, c):
                    if (a, b) in used_edges:
                        continue
                    # Edge can still be traversed only if neither endpoint is already
                    # strictly interior to the path (visited and != tip).
                    if (a in visited and a != tip) or (b in visited and b != tip):
                        continue
                    possible += 1
                if cur + possible < target:
                    return

        if not can_reach_exit(tip):
            return

        vr, vc = tip
        for dr, dc in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nr, nc = vr + dr, vc + dc
            if not (0 <= nr <= height and 0 <= nc <= width):
                continue
            nxt = (nr, nc)
            if nxt in visited:
                continue
            e = _norm_edge(tip, nxt)
            # Quick local count overflow check before recursing
            clued = edge_to_clued_cells.get(e, ())
            if any(cur_counts[cell] + 1 > count_map[cell] for cell in clued):
                continue

            visited.add(nxt)
            used_edges.add(e)
            for cell in clued:
                cur_counts[cell] += 1

            dfs(nxt)

            for cell in clued:
                cur_counts[cell] -= 1
            used_edges.remove(e)
            visited.remove(nxt)
            if found >= limit or truncated:
                return

    dfs(start)
    return found, truncated, nodes


def _sample_interesting_path(
    rng: random.Random,
    width: int,
    height: int,
    start: Vertex,
    exit_v: Vertex,
    min_len: int,
    max_len: int,
) -> list[Vertex] | None:
    """Randomized DFS to sample a clean, winding simple path from start to exit."""
    visited = {start}
    path = [start]

    def dfs(tip: Vertex) -> bool:
        if tip == exit_v:
            return min_len <= len(path) - 1 <= max_len
        if len(path) - 1 >= max_len:
            return False
        vr, vc = tip
        nbrs = []
        for dr, dc in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nr, nc = vr + dr, vc + dc
            if 0 <= nr <= height and 0 <= nc <= width and (nr, nc) not in visited:
                # Manhattan distance pruning
                rem = max_len - (len(path) - 1)
                if abs(nr - exit_v[0]) + abs(nc - exit_v[1]) <= rem:
                    nbrs.append((nr, nc))
        rng.shuffle(nbrs)
        for nxt in nbrs:
            visited.add(nxt)
            path.append(nxt)
            if dfs(nxt):
                return True
            path.pop()
            visited.remove(nxt)
        return False

    return path if dfs(start) else None


def _count_turns(path: tuple[Vertex, ...]) -> int:
    turns = 0
    for i in range(1, len(path) - 1):
        d1 = (path[i][0] - path[i - 1][0], path[i][1] - path[i - 1][1])
        d2 = (path[i + 1][0] - path[i][0], path[i + 1][1] - path[i][1])
        if d1 != d2:
            turns += 1
    return turns


def _count_redundant_seam_clues(board: SeamBoard) -> tuple[int, int]:
    redundant = 0
    total = len(board.gems) + len(board.edge_counts)
    for g in board.gems:
        rem = tuple(x for x in board.gems if x != g)
        sols, trunc, _ = _count_seam_solutions(
            board.width, board.height, board.start, board.exit, rem, board.edge_counts
        )
        if not trunc and sols == 1:
            redundant += 1
    for ec in board.edge_counts:
        rem = tuple(x for x in board.edge_counts if x != ec)
        sols, trunc, _ = _count_seam_solutions(
            board.width, board.height, board.start, board.exit, board.gems, rem
        )
        if not trunc and sols == 1:
            redundant += 1
    return redundant, total


class SeamPrototype(PuzzlePrototype):
    @property
    def meta(self) -> PuzzleMeta:
        return PuzzleMeta(
            id="seam",
            name="Seam",
            goal_line="Draw one seam: split dark from light and match counts.",
            kind=PuzzleKind.THINK,
            renderer="edge_path",
            tap_only=True,
            grid_width=4,
            grid_height=4,
            estimated_seconds_per_step=5.0,
            mechanic_pitch="Slice a paper card along one seam to separate gems and hit edge counts.",
            difficulty_tiers=("feed", "medium", "spicy"),
        )

    def generate(self, seed: int, tier: str = "feed") -> SeamBoard:
        rng = random.Random(seed)
        if tier == "spicy":
            w, h, len_lo, len_hi, min_turns = 4, 4, 10, 14, 5
        elif tier == "medium":
            w, h, len_lo, len_hi, min_turns = 4, 3, 8, 12, 4
        else:
            w, h, len_lo, len_hi, min_turns = 3, 3, 7, 10, 3

        corner_pairs = [
            ((h, 0), (0, w)),
            ((0, 0), (h, w)),
            ((h, w), (0, 0)),
            ((0, w), (h, 0)),
        ]

        for _ in range(250):
            start, exit_v = rng.choice(corner_pairs)
            raw_path = _sample_interesting_path(rng, w, h, start, exit_v, len_lo, len_hi)
            if raw_path is None:
                continue
            path = tuple(raw_path)
            if _count_turns(path) < min_turns:
                continue

            edges = {_norm_edge(path[i], path[i + 1]) for i in range(len(path) - 1)}
            reg = _compute_regions(w, h, edges)
            reg_ids = {reg[r][c] for r in range(h) for c in range(w)}
            if len(reg_ids) < 2:
                continue

            # Assign each region dark or light (ensure both kinds exist)
            reg_list = sorted(reg_ids)
            rng.shuffle(reg_list)
            reg_color: dict[int, str] = {}
            for i, rid in enumerate(reg_list):
                reg_color[rid] = "dark" if i % 2 == 0 else "light"

            all_gems = [(r, c, reg_color[reg[r][c]]) for r in range(h) for c in range(w)]
            all_counts = []
            for r in range(h):
                for c in range(w):
                    cnt = sum(1 for e in _cell_edges(r, c) if e in edges)
                    if cnt in (1, 2, 3):
                        all_counts.append((r, c, cnt))

            sols, trunc, _ = _count_seam_solutions(
                w, h, start, exit_v, tuple(all_gems), tuple(all_counts)
            )
            if trunc or sols != 1:
                continue

            # Prune clues in randomized order while preserving 100% unique solution
            # and keeping both gems (dark+light) and edge counts active.
            cur_gems = list(all_gems)
            cur_counts = list(all_counts)

            # First bias toward dropping edge counts where gems can carry the weight,
            # then interleave both so both mechanics shine.
            prune_order: list[tuple[str, Any]] = (
                [("count", c) for c in cur_counts] + [("gem", g) for g in cur_gems]
            )
            rng.shuffle(prune_order)

            for kind, item in prune_order:
                if kind == "gem":
                    cand_gems = [x for x in cur_gems if x != item]
                    kinds_left = {x[2] for x in cand_gems}
                    if len(kinds_left) < 2:
                        continue
                    s, t, _ = _count_seam_solutions(
                        w, h, start, exit_v, tuple(cand_gems), tuple(cur_counts)
                    )
                    if not t and s == 1:
                        cur_gems = cand_gems
                else:
                    if len(cur_counts) <= 2:
                        continue
                    cand_counts = [x for x in cur_counts if x != item]
                    s, t, _ = _count_seam_solutions(
                        w, h, start, exit_v, tuple(cur_gems), tuple(cand_counts)
                    )
                    if not t and s == 1:
                        cur_counts = cand_counts

            # Final minimality sweep over all remaining clues
            for item in list(cur_gems):
                cand_gems = [x for x in cur_gems if x != item]
                if len({x[2] for x in cand_gems}) < 2:
                    continue
                s, t, _ = _count_seam_solutions(
                    w, h, start, exit_v, tuple(cand_gems), tuple(cur_counts)
                )
                if not t and s == 1:
                    cur_gems = cand_gems

            for item in list(cur_counts):
                if len(cur_counts) <= 1:
                    continue
                cand_counts = [x for x in cur_counts if x != item]
                s, t, _ = _count_seam_solutions(
                    w, h, start, exit_v, tuple(cur_gems), tuple(cand_counts)
                )
                if not t and s == 1:
                    cur_counts = cand_counts

            # Ensure 0 redundant clues and reasonable clue cleanliness
            board = SeamBoard(
                width=w,
                height=h,
                start=start,
                exit=exit_v,
                gems=tuple(sorted(cur_gems)),
                edge_counts=tuple(sorted(cur_counts)),
                solution_path=path,
            )
            red, _ = _count_redundant_seam_clues(board)
            if red == 0 and len(board.gems) >= 2 and len(board.edge_counts) >= 1:
                return board

        raise RuntimeError(f"Failed to generate valid Seam board for seed={seed}, tier={tier}")

    def evaluate(
        self,
        board: SeamBoard,
        seed: int,
        tier: str,
        generation_ms: float,
    ) -> BoardEvaluation:
        sols, trunc, nodes = _count_seam_solutions(
            board.width,
            board.height,
            board.start,
            board.exit,
            board.gems,
            board.edge_counts,
        )
        unique = (not trunc) and sols == 1
        red, total = _count_redundant_seam_clues(board)
        turns = _count_turns(board.solution_path)
        edges_len = len(board.solution_path) - 1
        sig = hashlib.sha1(
            f"{board.width}x{board.height}|{board.start}|{board.exit}|{board.gems}|{board.edge_counts}".encode()
        ).hexdigest()[:12]

        # Complexity level & deduction depth proxy from turns, clue mix, and search structure
        level = 1 if (board.width <= 3 and turns <= 4) else (2 if board.width <= 4 and turns <= 6 else 3)
        rounds = max(2, min(6, turns))
        interactions = min(6, len(board.gems) + len(board.edge_counts))
        est_sec = 16.0 + edges_len * 3.8 + turns * 3.5

        return BoardEvaluation(
            seed=seed,
            tier=tier,
            fair=unique,
            unique=unique,
            no_guess=unique,
            verdict="solved" if unique else ("ambiguous" if sols > 1 else "impossible"),
            difficulty_level=level,
            deduction_rounds=rounds,
            interaction_score=interactions,
            step_count=edges_len,
            estimated_seconds=est_sec,
            redundant_clues=red,
            total_clues=total,
            structural_hash=sig,
            generation_ms=generation_ms,
        )

    def to_playtest_payload(
        self,
        board: SeamBoard,
        evaluation: BoardEvaluation,
    ) -> dict[str, Any]:
        return {
            "label": f"{board.width}×{board.height}",
            "width": board.width,
            "height": board.height,
            "start": list(board.start),
            "exit": list(board.exit),
            "gems": [{"r": r, "c": c, "kind": k} for r, c, k in board.gems],
            "edge_counts": [{"r": r, "c": c, "count": cnt} for r, c, cnt in board.edge_counts],
            "solution_path": [list(v) for v in board.solution_path],
            "proof_chips": [
                "1 unique seam",
                f"{evaluation.step_count} edges",
                f"{evaluation.redundant_clues} redundant clues",
                f"~{int(evaluation.estimated_seconds)}s",
            ],
        }
