"""Tests for the Puzzlestack Procedural Puzzle Lab framework, novelty gate, and prototypes."""

from __future__ import annotations

import json
from pathlib import Path
import sys

TOOL_DIR = Path(__file__).resolve().parents[2]
if str(TOOL_DIR) not in sys.path:
    sys.path.insert(0, str(TOOL_DIR))

from puzzle_lab.catalog_index import check_novelty, load_catalog, search_catalog
from puzzle_lab.cli import main as cli_main
from puzzle_lab.framework import PuzzleKind, PuzzleMeta, PuzzleVerdict, analyze_state_space, rate
from puzzle_lab.prototypes import REGISTRY
from puzzle_lab.prototypes.counterstep import CounterstepBoard, CounterstepSpace
from puzzle_lab.prototypes.sunfall import SUNFALL_RULES, SunfallBoard, SunfallModel
from puzzle_lab.validator import GateStatus, validate_prototype


def test_sunfall_rejects_ambiguous_and_impossible_boards() -> None:
    amb = SunfallBoard(3, 3, (), (), (None, None, None), ())
    assert rate(SunfallModel.from_board(amb), SUNFALL_RULES).verdict == PuzzleVerdict.AMBIGUOUS

    imp = SunfallBoard(3, 3, (), ((0, 0),), (None, None, None), ())
    assert rate(SunfallModel.from_board(imp), SUNFALL_RULES).verdict == PuzzleVerdict.IMPOSSIBLE


def test_counterstep_detects_unsolvable() -> None:
    walls = frozenset({(0, 1), (1, 0), (1, 1)})
    imp = CounterstepBoard(3, 3, walls, (2, 2), (2, 0), (0, 0), (0, 2))
    res = analyze_state_space(CounterstepSpace(imp))
    assert not res.solvable


def test_novelty_gate_rejects_witness_and_existing_clones() -> None:
    # A Witness/Slitherlink-style edge-partition + edge-count derivative MUST fail novelty!
    seam_like = PuzzleMeta(
        id="seam_clone",
        name="Seam",
        goal_line="Draw one seam: split dark from light and match edge counts.",
        kind=PuzzleKind.THINK,
        renderer="edge_path",
        mechanic_tags=("edge_loop_or_path", "region_partition", "edge_count_clue"),
        novelty_claim="Edge path splitting gems.",
    )
    conflicts = check_novelty(seam_like)
    assert any(c.severity == "FAIL" for c in conflicts)

    # An existing Puzzlestack game duplicate MUST fail novelty!
    sudoku_clone = PuzzleMeta(
        id="sudoku",
        name="Sudoku",
        goal_line="Fill each row and column with 1 to 9.",
        kind=PuzzleKind.THINK,
        renderer="grid_toggle",
        mechanic_tags=("latin_square",),
        novelty_claim="Classic 9x9 grid.",
    )
    assert any(c.severity == "FAIL" for c in check_novelty(sudoku_clone))


def test_catalog_index_loads_repo_games_and_search_works() -> None:
    entries = load_catalog()
    assert len(entries) >= 300
    hits = search_catalog("water sort", entries)
    assert any(e.id == "water_sort" for e in hits)


def test_all_registered_prototypes_pass_feed_validation() -> None:
    assert "sunfall" in REGISTRY and "counterstep" in REGISTRY
    for pid, proto in REGISTRY.items():
        report = validate_prototype(proto, count=12, tier="feed", seed_start=2000)
        assert report.passed, f"{pid} failed validation:\n{report.format_text()}"
        assert report.overall_status == GateStatus.PASS, (
            f"{pid} had warnings:\n{report.format_text()}"
        )


def test_cli_export_builds_valid_self_contained_html(tmp_path: Path) -> None:
    out_html = tmp_path / "playtest.html"
    rc = cli_main(["export", "all", "--out", str(out_html), "--boards", "3", "--validate-count", "8"])
    assert rc == 0
    text = out_html.read_text(encoding="utf-8")
    assert "PUZZLESTACK LAB" in text
    assert "__PUZZLE_PACK_JSON__" not in text
    assert "Sunfall" in text
    assert "Counterstep" in text
    assert "<script src=" not in text
    assert "<link " not in text
    assert "fetch(" not in text


def test_cli_validate_json_output(capsys) -> None:
    rc = cli_main(["validate", "counterstep", "--count", "6", "--json"])
    assert rc == 0
    data = json.loads(capsys.readouterr().out)
    assert len(data) == 1
    assert data[0]["puzzle_id"] == "counterstep"
    assert data[0]["passed"] is True
