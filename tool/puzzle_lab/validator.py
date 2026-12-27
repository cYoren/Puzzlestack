"""Automated quality gate for procedural puzzle proposals.

Checks Puzzlestack's bar (docs/PUZZLE-BAR.md) plus anti-homework heuristics:
- Fairness: 100% unique / solvable, 0% impossible, 0% ambiguous, 0% requires guess
- Minimality: checks whether clues actually pull weight (low redundancy)
- Anti-homework: rejects trivial 1-sweep boards and greedy-solvable move puzzles
- Variety: structural hashes must stay distinct across seeds
- Speed & feed fit: checks generation latency and estimated 30 to 120s play time
- Contract: goal line <= 60 chars, honest plain name, tap-only, phone-friendly grid
"""

from __future__ import annotations

from dataclasses import dataclass, field
from enum import Enum
import re
import statistics
import time
from typing import Any

from .catalog_index import check_novelty
from .framework import BoardEvaluation, PuzzlePrototype


class GateStatus(str, Enum):
    PASS = "PASS"
    WARN = "WARN"
    FAIL = "FAIL"


@dataclass(frozen=True)
class GateResult:
    name: str
    status: GateStatus
    summary: str
    detail: str = ""


@dataclass
class ValidationReport:
    puzzle_id: str
    puzzle_name: str
    tier: str
    sample_count: int
    gates: list[GateResult] = field(default_factory=list)
    evaluations: list[BoardEvaluation] = field(default_factory=list)
    stats: dict[str, Any] = field(default_factory=dict)

    @property
    def passed(self) -> bool:
        return all(g.status != GateStatus.FAIL for g in self.gates)

    @property
    def overall_status(self) -> GateStatus:
        if any(g.status == GateStatus.FAIL for g in self.gates):
            return GateStatus.FAIL
        if any(g.status == GateStatus.WARN for g in self.gates):
            return GateStatus.WARN
        return GateStatus.PASS

    def format_text(self) -> str:
        lines = [
            f"=== {self.puzzle_name} ({self.puzzle_id}) [{self.tier}, n={self.sample_count}] -> {self.overall_status.value} ==="
        ]
        for g in self.gates:
            tag = f"[{g.status.value:4s}]"
            lines.append(f"  {tag} {g.name:20s} {g.summary}")
            if g.detail:
                lines.append(f"         {g.detail}")
        return "\n".join(lines)

    def to_dict(self) -> dict[str, Any]:
        return {
            "puzzle_id": self.puzzle_id,
            "puzzle_name": self.puzzle_name,
            "tier": self.tier,
            "sample_count": self.sample_count,
            "overall_status": self.overall_status.value,
            "passed": self.passed,
            "gates": [
                {
                    "name": g.name,
                    "status": g.status.value,
                    "summary": g.summary,
                    "detail": g.detail,
                }
                for g in self.gates
            ],
            "stats": self.stats,
        }


_LAB_JARGON = re.compile(
    r"\b(stroop|sternberg|corsi|flanker|n-back|wisconsin|posner|vigilance|"
    r"binomial|polynomial|matrix|paradigm|task|test|drill|quiz)\b",
    re.IGNORECASE,
)


def validate_prototype(
    prototype: PuzzlePrototype,
    *,
    count: int = 30,
    tier: str = "feed",
    seed_start: int = 1000,
    check_minimality: bool = True,
) -> ValidationReport:
    """Run all hard gates and anti-homework checks across `count` seeds."""
    meta = prototype.meta
    report = ValidationReport(
        puzzle_id=meta.id,
        puzzle_name=meta.name,
        tier=tier,
        sample_count=count,
    )

    # 1. Contract & 5-second-read metadata check
    contract_issues: list[str] = []
    if len(meta.goal_line) > 60:
        contract_issues.append(f"goal_line is {len(meta.goal_line)} chars (max 60)")
    if not meta.goal_line.strip():
        contract_issues.append("goal_line is empty")
    if meta.name.isupper() or meta.goal_line.isupper():
        contract_issues.append("ALL CAPS title or goal line")
    if _LAB_JARGON.search(meta.name) or _LAB_JARGON.search(meta.goal_line):
        contract_issues.append("lab/worksheet jargon detected in name or goal")
    if not meta.tap_only:
        contract_issues.append("must be playable by tap alone")
    if meta.grid_width > 8 or meta.grid_height > 8:
        contract_issues.append(
            f"feed board {meta.grid_width}x{meta.grid_height} may drop below 44dp on 320dp phones"
        )
    if contract_issues:
        report.gates.append(
            GateResult(
                "contract",
                GateStatus.FAIL,
                "; ".join(contract_issues),
            )
        )
    else:
        report.gates.append(
            GateResult(
                "contract",
                GateStatus.PASS,
                f'goal {len(meta.goal_line)}/60 chars, tap-only, {meta.grid_width}x{meta.grid_height} phone-safe',
            )
        )

    # 1b. Novelty & Anti-Redundancy gate against Puzzlestack catalog + external canons
    conflicts = check_novelty(meta)
    hard_conflicts = [c for c in conflicts if c.severity == "FAIL"]
    if not meta.novelty_claim.strip():
        report.gates.append(
            GateResult(
                "novelty",
                GateStatus.FAIL,
                "missing novelty_claim explaining what is genuinely new vs existing games",
            )
        )
    elif hard_conflicts:
        top = hard_conflicts[0]
        report.gates.append(
            GateResult(
                "novelty",
                GateStatus.FAIL,
                f"redundant with {top.entry_title} ({top.entry_id})",
                detail="; ".join(c.reason for c in hard_conflicts[:2]),
            )
        )
    else:
        report.gates.append(
            GateResult(
                "novelty",
                GateStatus.PASS,
                f"distinct mechanic ({', '.join(meta.mechanic_tags) or 'custom'}): {meta.novelty_claim}",
            )
        )

    # 2. Generate and evaluate N seeds
    evals: list[BoardEvaluation] = []
    gen_failures: list[str] = []
    for i in range(count):
        seed = seed_start + i
        t0 = time.perf_counter()
        try:
            board = prototype.generate(seed, tier=tier)
            elapsed_ms = (time.perf_counter() - t0) * 1000.0
            ev = prototype.evaluate(board, seed=seed, tier=tier, generation_ms=elapsed_ms)
            evals.append(ev)
        except Exception as exc:  # noqa: BLE001
            gen_failures.append(f"seed {seed}: {exc}")

    report.evaluations = evals

    if gen_failures:
        report.gates.append(
            GateResult(
                "generation",
                GateStatus.FAIL,
                f"{len(gen_failures)}/{count} seeds failed to generate",
                detail="; ".join(gen_failures[:3]),
            )
        )
        return report

    # Verify actual generated board dimensions (catches spicy/medium grids exceeding phone bounds)
    max_w = max((e.board_width or meta.grid_width) for e in evals)
    max_h = max((e.board_height or meta.grid_height) for e in evals)
    if max_w > 8 or max_h > 8:
        report.gates.append(
            GateResult(
                "board_bounds",
                GateStatus.FAIL,
                f"generated {max_w}x{max_h} exceeds 8x8 phone-safe target bound",
            )
        )

    # 3. Fairness gate (hard: 100% fair, unique, no-guess)
    unfair = [e for e in evals if not e.fair]
    non_unique = [e for e in evals if not e.unique]
    needs_guess = [e for e in evals if not e.no_guess]
    if unfair or non_unique or needs_guess:
        report.gates.append(
            GateResult(
                "fairness",
                GateStatus.FAIL,
                f"unfair={len(unfair)}, non_unique={len(non_unique)}, needs_guess={len(needs_guess)}",
                detail=f"sample verdicts: {[e.verdict for e in evals[:5]]}",
            )
        )
    else:
        report.gates.append(
            GateResult(
                "fairness",
                GateStatus.PASS,
                f"{count}/{count} fair, unique, and solvable without guessing",
            )
        )

    # 4. Minimality / clue economy gate (when applicable)
    clue_evals = [e for e in evals if e.redundant_clues is not None and e.total_clues]
    if check_minimality and clue_evals:
        total_red = sum(e.redundant_clues or 0 for e in clue_evals)
        total_clues = sum(e.total_clues or 0 for e in clue_evals)
        ratio = total_red / max(1, total_clues)
        if ratio == 0:
            report.gates.append(
                GateResult(
                    "minimality",
                    GateStatus.PASS,
                    f"0 redundant clues across {total_clues} clues (100% minimal)",
                )
            )
        elif ratio <= 0.08:
            report.gates.append(
                GateResult(
                    "minimality",
                    GateStatus.WARN,
                    f"{total_red}/{total_clues} ({ratio:.1%}) redundant clues",
                )
            )
        else:
            report.gates.append(
                GateResult(
                    "minimality",
                    GateStatus.FAIL,
                    f"{total_red}/{total_clues} ({ratio:.1%}) redundant clues (board is over-clued)",
                )
            )

    # 5. Anti-homework / "Aha" depth gate
    is_state_space = any(e.greedy_solves is not None for e in evals)
    if is_state_space:
        greedy_wins = sum(1 for e in evals if e.greedy_solves)
        deadlock_boards = sum(1 for e in evals if e.deadlock_states > 0)
        med_interesting = statistics.median(e.interesting_steps for e in evals)
        med_steps = statistics.median(e.step_count for e in evals)
        greedy_rate = greedy_wins / count
        if greedy_rate > 0.15 or med_interesting < 1:
            report.gates.append(
                GateResult(
                    "anti_homework",
                    GateStatus.FAIL,
                    f"greedy solves {greedy_rate:.0%}, median twist moves={med_interesting:.1f}, par={med_steps:.1f}",
                    detail="Boards feel trivial if naive hill-climbing solves them.",
                )
            )
        elif deadlock_boards > 0:
            report.gates.append(
                GateResult(
                    "anti_homework",
                    GateStatus.WARN,
                    f"greedy solves {greedy_rate:.0%}, twist moves={med_interesting:.1f}, {deadlock_boards}/{count} have deadlocks",
                )
            )
        else:
            report.gates.append(
                GateResult(
                    "anti_homework",
                    GateStatus.PASS,
                    f"greedy fails {1 - greedy_rate:.0%}, median twist moves={med_interesting:.1f}, 0 deadlocks, par={med_steps:.1f}",
                )
            )
    else:
        med_rounds = statistics.median(e.deduction_rounds for e in evals)
        med_interactions = statistics.median(e.interaction_score for e in evals)
        med_level = statistics.median(e.difficulty_level for e in evals)
        trivial = sum(1 for e in evals if e.deduction_rounds < 2 or e.interaction_score < 2)
        trivial_rate = trivial / count
        if trivial_rate > 0.20:
            report.gates.append(
                GateResult(
                    "anti_homework",
                    GateStatus.FAIL,
                    f"{trivial}/{count} boards are 1-sweep chores (median rounds={med_rounds:.1f}, interactions={med_interactions:.1f})",
                )
            )
        elif med_level < 2 and tier != "feed":
            report.gates.append(
                GateResult(
                    "anti_homework",
                    GateStatus.WARN,
                    f"median rule level={med_level:.1f}, rounds={med_rounds:.1f}, cross-rule chains={med_interactions:.1f}",
                )
            )
        else:
            report.gates.append(
                GateResult(
                    "anti_homework",
                    GateStatus.PASS,
                    f"median level={med_level:.1f}, rounds={med_rounds:.1f}, cross-rule chains={med_interactions:.1f}, trivial={trivial_rate:.0%}",
                )
            )

    # 6. Feed-time proxy (30 to 120s target in PUZZLE-BAR.md)
    med_sec = statistics.median(e.estimated_seconds for e in evals)
    if 25.0 <= med_sec <= 125.0:
        report.gates.append(
            GateResult(
                "feed_time",
                GateStatus.PASS,
                f"estimated median {med_sec:.0f}s (target 30 to 120s)",
            )
        )
    elif 15.0 <= med_sec <= 160.0:
        report.gates.append(
            GateResult(
                "feed_time",
                GateStatus.WARN,
                f"estimated median {med_sec:.0f}s (slightly outside 30 to 120s)",
            )
        )
    else:
        report.gates.append(
            GateResult(
                "feed_time",
                GateStatus.FAIL,
                f"estimated median {med_sec:.0f}s (far outside 30 to 120s feed window)",
            )
        )

    # 7. Structural variety across seeds
    hashes = {e.structural_hash for e in evals if e.structural_hash}
    variety = len(hashes) / count
    if variety >= 0.90:
        report.gates.append(
            GateResult(
                "variety",
                GateStatus.PASS,
                f"{len(hashes)}/{count} distinct board structures ({variety:.0%})",
            )
        )
    elif variety >= 0.70:
        report.gates.append(
            GateResult(
                "variety",
                GateStatus.WARN,
                f"{len(hashes)}/{count} distinct board structures ({variety:.0%})",
            )
        )
    else:
        report.gates.append(
            GateResult(
                "variety",
                GateStatus.FAIL,
                f"only {len(hashes)}/{count} distinct boards ({variety:.0%}); generator repeats",
            )
        )

    # 8. Generation latency (live phone deal budget < 150ms p95)
    latencies = sorted(e.generation_ms for e in evals)
    p50 = statistics.median(latencies)
    p95 = latencies[min(len(latencies) - 1, int(len(latencies) * 0.95))]
    if p95 <= 150.0:
        report.gates.append(
            GateResult(
                "latency",
                GateStatus.PASS,
                f"p50={p50:.1f}ms, p95={p95:.1f}ms (live on-device ready)",
            )
        )
    elif p95 <= 600.0:
        report.gates.append(
            GateResult(
                "latency",
                GateStatus.WARN,
                f"p50={p50:.1f}ms, p95={p95:.1f}ms (optimize before live Dart deal, or pre-bake pool)",
            )
        )
    else:
        report.gates.append(
            GateResult(
                "latency",
                GateStatus.WARN,
                f"p50={p50:.1f}ms, p95={p95:.1f}ms (offline-proved pool recommended)",
            )
        )

    report.stats = {
        "median_seconds": round(med_sec, 1),
        "p50_ms": round(p50, 2),
        "p95_ms": round(p95, 2),
        "unique_hashes": len(hashes),
        "variety_ratio": round(variety, 3),
        "median_level": round(statistics.median(e.difficulty_level for e in evals), 2),
        "median_rounds": round(statistics.median(e.deduction_rounds for e in evals), 2),
        "median_interactions": round(statistics.median(e.interaction_score for e in evals), 2),
        "median_steps": round(statistics.median(e.step_count for e in evals), 2),
    }
    return report
