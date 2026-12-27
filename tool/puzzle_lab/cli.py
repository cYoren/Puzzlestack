#!/usr/bin/env python3
"""CLI for the Puzzlestack Procedural Puzzle Lab.

Usage:
    python3 tool/puzzle_lab/cli.py list
    python3 tool/puzzle_lab/cli.py validate all --count 30
    python3 tool/puzzle_lab/cli.py validate sunfall --count 50 --json
    python3 tool/puzzle_lab/cli.py export all --out playtest.html --boards 5
"""

from __future__ import annotations

import argparse
from dataclasses import asdict
import importlib
import json
from pathlib import Path
import sys
import time
from typing import Any

# Allow running directly as `python3 tool/puzzle_lab/cli.py`
_TOOL_DIR = Path(__file__).resolve().parent.parent
if str(_TOOL_DIR) not in sys.path:
    sys.path.insert(0, str(_TOOL_DIR))

from puzzle_lab.catalog_index import (
    generate_mechanic_index_markdown,
    repo_root,
    search_catalog,
)
from puzzle_lab.exporter import export_playtest_html
from puzzle_lab.framework import PuzzlePrototype
from puzzle_lab.prototypes import REGISTRY
from puzzle_lab.validator import validate_prototype


def _resolve_prototypes(names: list[str]) -> list[PuzzlePrototype]:
    if not names or names == ["all"]:
        return list(REGISTRY.values())
    out: list[PuzzlePrototype] = []
    for name in names:
        if name in REGISTRY:
            out.append(REGISTRY[name])
        elif ":" in name:
            # Support ad-hoc module:symbol specs for new experimental prototypes
            mod_name, sym = name.split(":", 1)
            mod = importlib.import_module(mod_name)
            obj = getattr(mod, sym)
            out.append(obj() if isinstance(obj, type) else obj)
        else:
            known = ", ".join(sorted(REGISTRY.keys()))
            raise SystemExit(f"Unknown prototype '{name}'. Known: {known}")
    return out


def cmd_list(_args: argparse.Namespace) -> int:
    for pid, proto in sorted(REGISTRY.items()):
        m = proto.meta
        print(f"{pid:14s} | {m.name:14s} | {m.renderer:16s} | {m.goal_line}")
    return 0


def cmd_catalog(args: argparse.Namespace) -> int:
    matches = search_catalog(args.search)
    for e in matches[: args.limit]:
        tags = ", ".join(sorted(e.tags)) if e.tags else "-"
        print(f"{e.id:26s} | {e.tier:14s} | {e.room:9s} | {e.title:24s} | {tags}")
    print(f"\nShowing {min(len(matches), args.limit)} of {len(matches)} matching entries.")
    return 0


def cmd_build_index(args: argparse.Namespace) -> int:
    md = generate_mechanic_index_markdown()
    out = Path(args.out) if args.out else repo_root() / "docs" / "MECHANIC-INDEX.md"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(md, encoding="utf-8")
    print(f"Wrote mechanic index to {out}")
    return 0


def cmd_validate(args: argparse.Namespace) -> int:
    if args.count < 1:
        raise SystemExit("--count must be >= 1")
    protos = _resolve_prototypes(args.puzzles)
    reports = []
    any_fail = False
    for proto in protos:
        rep = validate_prototype(
            proto,
            count=args.count,
            tier=args.tier,
            seed_start=args.seed_start,
        )
        reports.append(rep)
        if not rep.passed:
            any_fail = True
        if not args.json:
            print(rep.format_text())
            print()
    if args.json:
        print(json.dumps([r.to_dict() for r in reports], indent=2))
    return 1 if any_fail else 0


def cmd_export(args: argparse.Namespace) -> int:
    if args.boards < 1:
        raise SystemExit("--boards must be >= 1")
    if args.validate_count < 1:
        raise SystemExit("--validate-count must be >= 1")
    protos = _resolve_prototypes(args.puzzles)
    pack_puzzles: list[dict[str, Any]] = []

    for proto in protos:
        rep = validate_prototype(
            proto,
            count=args.validate_count,
            tier="feed",
            seed_start=args.seed_start,
        )
        if not rep.passed and not args.allow_unvalidated:
            print(rep.format_text(), file=sys.stderr)
            raise SystemExit(
                f"Refusing to export '{proto.meta.id}': validation FAILED. "
                "Fix the generator or pass --allow-unvalidated."
            )

        # Build an Easy -> Medium -> Spicy playtest progression of validated boards.
        tiers = list(proto.meta.difficulty_tiers)
        chosen_tiers: list[str] = []
        for i in range(args.boards):
            chosen_tiers.append(tiers[min(len(tiers) - 1, (i * len(tiers)) // args.boards)])

        boards_payload: list[dict[str, Any]] = []
        for idx, tier in enumerate(chosen_tiers):
            seed = args.seed_start + 500 + idx * 17
            t0 = time.perf_counter()
            try:
                board = proto.generate(seed, tier=tier)
            except Exception as exc:  # noqa: BLE001
                raise SystemExit(
                    f"Failed to generate board for {proto.meta.id} seed={seed} tier={tier}: {exc}"
                ) from exc
            ms = (time.perf_counter() - t0) * 1000.0
            ev = proto.evaluate(board, seed=seed, tier=tier, generation_ms=ms)
            if not (ev.fair and ev.unique and ev.no_guess):
                raise SystemExit(
                    f"Exported board {proto.meta.id} seed={seed} tier={tier} failed fairness: {ev}"
                )
            if (ev.board_width or proto.meta.grid_width) > 8 or (ev.board_height or proto.meta.grid_height) > 8:
                raise SystemExit(
                    f"Exported board {proto.meta.id} seed={seed} tier={tier} exceeds 8x8 phone bound"
                )
            payload = proto.to_playtest_payload(board, ev)
            payload["tier"] = tier
            payload["seed"] = seed
            boards_payload.append(payload)

        pack_puzzles.append(
            {
                "meta": asdict(proto.meta),
                "report": rep.to_dict(),
                "boards": boards_payload,
            }
        )

    out_path = export_playtest_html(
        {"generated_at": time.strftime("%Y-%m-%d %H:%M:%S"), "puzzles": pack_puzzles},
        args.out,
    )
    print(f"Exported {len(pack_puzzles)} validated puzzle prototypes to {out_path}")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Puzzlestack Procedural Puzzle Lab")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_list = sub.add_parser("list", help="List registered puzzle prototypes")
    p_list.set_defaults(func=cmd_list)

    p_cat = sub.add_parser("catalog", help="Search existing Puzzlestack games and external canons")
    p_cat.add_argument("--search", default="", help="Keywords or mechanic tags to search")
    p_cat.add_argument("--limit", type=int, default=25, help="Max results to print")
    p_cat.set_defaults(func=cmd_catalog)

    p_idx = sub.add_parser("build-index", help="Generate docs/MECHANIC-INDEX.md from the repo catalog")
    p_idx.add_argument("--out", default="", help="Optional custom output path")
    p_idx.set_defaults(func=cmd_build_index)

    p_val = sub.add_parser("validate", help="Run the full quality gate on one or more prototypes")
    p_val.add_argument("puzzles", nargs="+", help="Prototype ids or 'all'")
    p_val.add_argument("--count", type=int, default=30, help="Seeds to validate per prototype")
    p_val.add_argument("--tier", default="feed", help="Difficulty tier to validate")
    p_val.add_argument("--seed-start", type=int, default=1000, help="Starting seed")
    p_val.add_argument("--json", action="store_true", help="Emit JSON report")
    p_val.set_defaults(func=cmd_validate)

    p_exp = sub.add_parser("export", help="Validate and export a playable HTML playtest artifact")
    p_exp.add_argument("puzzles", nargs="+", help="Prototype ids or 'all'")
    p_exp.add_argument("--out", required=True, help="Output HTML file path")
    p_exp.add_argument("--boards", type=int, default=5, help="Playable boards per puzzle")
    p_exp.add_argument("--validate-count", type=int, default=20, help="Validation sample size")
    p_exp.add_argument("--seed-start", type=int, default=1000, help="Starting seed")
    p_exp.add_argument("--allow-unvalidated", action="store_true", help="Export even if validation fails")
    p_exp.set_defaults(func=cmd_export)

    args = parser.parse_args(argv)
    return int(args.func(args))


if __name__ == "__main__":
    raise SystemExit(main())
