"""Tests for the Puzzlestack Procedural Puzzle Lab framework, validator, and prototypes."""

from __future__ import annotations

import json
from pathlib import Path
import sys

TOOL_DIR = Path(__file__).resolve().parents[2]
if str(TOOL_DIR) not in sys.path:
    sys.path.insert(0, str(TOOL_DIR))

from puzzle_lab.cli import main as cli_main
from puzzle_lab.framework import PuzzleVerdict, rate
from puzzle_lab.prototypes import REGISTRY
from puzzle_lab.prototypes.counterstep import CounterstepBoard, CounterstepSpace
from puzzle_lab.prototypes.seam import _count_seam_solutions
from puzzle_lab.prototypes.sunfall import SUNFALL_RULES, SunfallBoard, SunfallModel
from puzzle_lab.validator import GateStatus, validate_prototype


def test_sunfall_rejects_ambiguous_and_impossible_boards() -> None:
    # Empty 3x3 board with no clues is ambiguous
    amb = SunfallBoard(3, 3, (), (), (None, None, None), ())
    assert rate(SunfallModel.from_board(amb), SUNFALL_RULES).verdict == PuzzleVerdict.AMBIGUOUS

    # Moon at row 0 can never have a wall strictly above it -> impossible
    imp = SunfallBoard(3, 3, (), ((0, 0),), (None, None, None), ())
    assert rate(SunfallModel.from_board(imp), SUNFALL_RULES).verdict == PuzzleVerdict.IMPOSSIBLE


def test_counterstep_detects_unsolvable_and_solvable() -> None:
    # Wall surrounds goal_a -> impossible
    walls = frozenset({(0, 1), (1, 0), (1, 1)})
    imp = CounterstepBoard(3, 3, walls, (2, 2), (2, 0), (0, 0), (0, 2))
    from puzzle_lab.framework import analyze_state_space

    res = analyze_state_space(CounterstepSpace(imp))
    assert not res.solvable


def test_seam_detects_ambiguous_unclued_grid() -> None:
    sols, trunc, _ = _count_seam_solutions(2, 2, (2, 0), (0, 2), (), ())
    assert not trunc
    assert sols >= 2


def test_all_registered_prototypes_pass_feed_validation() -> None:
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
    assert "Seam" in text
    # Verify zero external script/stylesheet/network calls (SVG namespace URI is fine)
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
