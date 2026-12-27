"""Tests for the Puzzlestack Procedural Puzzle Lab framework, novelty gate, and prototypes."""

from __future__ import annotations

import json
from pathlib import Path
import sys

import pytest

TOOL_DIR = Path(__file__).resolve().parents[2]
if str(TOOL_DIR) not in sys.path:
    sys.path.insert(0, str(TOOL_DIR))

from puzzle_lab.catalog_index import (
    _parse_catalog_tiers,
    _parse_guides,
    check_novelty,
    generate_mechanic_index_markdown,
    load_catalog,
    repo_root,
    search_catalog,
)
from puzzle_lab.cli import main as cli_main
from puzzle_lab.framework import (
    PuzzleKind,
    PuzzleMeta,
    PuzzleVerdict,
    StateSpacePuzzle,
    analyze_state_space,
    rate,
)
from puzzle_lab.prototypes import REGISTRY
from puzzle_lab.prototypes.counterstep import CounterstepBoard, CounterstepSpace
from puzzle_lab.prototypes.sunfall import SUNFALL_RULES, SunfallBoard, SunfallModel
from puzzle_lab.validator import GateStatus, validate_prototype


def test_sunfall_rejects_ambiguous_and_impossible_boards() -> None:
    amb = SunfallBoard(3, 3, (), (), (None, None, None), ())
    assert rate(SunfallModel.from_board(amb), SUNFALL_RULES).verdict == PuzzleVerdict.AMBIGUOUS

    imp = SunfallBoard(3, 3, (), ((0, 0),), (None, None, None), ())
    assert rate(SunfallModel.from_board(imp), SUNFALL_RULES).verdict == PuzzleVerdict.IMPOSSIBLE


def test_counterstep_detects_unsolvable_and_blocks_swap_collision() -> None:
    walls = frozenset({(0, 1), (1, 0), (1, 1)})
    imp = CounterstepBoard(3, 3, walls, (2, 2), (2, 0), (0, 0), (0, 2))
    assert not analyze_state_space(CounterstepSpace(imp)).solvable

    # Discs at (0, 0) and (0, 1): moving Right makes A->(0,1) and B->(0,0), which must be blocked
    swap_board = CounterstepBoard(3, 1, frozenset(), (0, 0), (0, 1), (0, 2), (0, 0))
    nbrs = dict(CounterstepSpace(swap_board).neighbors(((0, 0), (0, 1))))
    assert "R" not in nbrs


def test_analyze_state_space_stops_expanding_past_terminal_goal() -> None:
    class _LineWithTrapAfterGoal(StateSpacePuzzle[int]):
        @property
        def initial_state(self) -> int:
            return 0

        def is_goal(self, state: int) -> bool:
            return state == 1

        def neighbors(self, state: int):
            if state == 0:
                return [("win", 1)]
            if state == 1:
                return [("trap", 2)]  # Must NOT be expanded because state 1 is terminal
            return []

    res = analyze_state_space(_LineWithTrapAfterGoal())
    assert res.solvable
    assert res.optimal_length == 1
    assert res.reachable_states == 2
    assert res.deadlock_states == 0


def test_catalog_tiers_and_guides_parse_real_repo_accurately() -> None:
    root = repo_root()
    tiers = _parse_catalog_tiers(root)
    assert tiers["sudoku"] == ("LOGIC", "deck")
    assert tiers["water_sort"] == ("LOGIC", "deck")
    assert tiers["minesweeper"] == ("LOGIC", "library")
    assert tiers["alphabet_sudoku"] == ("LOGIC", "archive")
    deck_count = sum(1 for _, t in tiers.values() if t == "deck")
    lib_count = sum(1 for _, t in tiers.values() if t == "library")
    arch_count = sum(1 for _, t in tiers.values() if t == "archive")
    assert deck_count >= 90
    assert lib_count >= 70
    assert arch_count >= 100

    # Guides with apostrophes must not truncate mid-sentence
    guides = _parse_guides(root)
    assert "hitori" in guides
    assert len(guides["hitori"][2]) > 25


def test_novelty_gate_rejects_clones_and_allows_genuinely_novel_concepts() -> None:
    entries = load_catalog()

    # Witness/Slitherlink derivative fails
    seam_like = PuzzleMeta(
        id="seam_clone",
        name="Seam",
        goal_line="Draw one seam: split dark from light and match edge counts.",
        kind=PuzzleKind.THINK,
        renderer="edge_path",
        mechanic_tags=("edge_loop_or_path", "region_partition", "edge_count_clue"),
        novelty_claim="Edge path splitting gems.",
    )
    assert any(c.severity == "FAIL" for c in check_novelty(seam_like, entries))

    # Single-tag established clones (Numberlink, Wordle, Star Battle) fail
    numberlink_clone = PuzzleMeta(
        id="pipe_pairs",
        name="Color Connect",
        goal_line="Connect matching pairs across the grid.",
        kind=PuzzleKind.THINK,
        renderer="edge_path",
        mechanic_tags=("edge_loop_or_path",),
        novelty_claim="Connect pairs.",
    )
    assert any(c.severity == "FAIL" for c in check_novelty(numberlink_clone, entries))

    wordle_clone = PuzzleMeta(
        id="five_guess",
        name="Five Guess",
        goal_line="Guess the hidden 5-letter word.",
        kind=PuzzleKind.WORD,
        renderer="grid_toggle",
        mechanic_tags=("word_grid_or_crossword",),
        novelty_claim="5-letter word guess.",
    )
    assert any(c.severity == "FAIL" for c in check_novelty(wordle_clone, entries))

    # Single-tag Star Battle / no-touch placement clone must fail without an original twist
    star_battle_clone = PuzzleMeta(
        id="brand_new_id",
        name="Brand New Name",
        goal_line="Place one mark per row and column with no two touching.",
        kind=PuzzleKind.THINK,
        renderer="grid_toggle",
        mechanic_tags=("no_touch_placement",),
        novelty_claim="Non-touching placements.",
    )
    assert any(c.severity == "FAIL" for c in check_novelty(star_battle_clone, entries))

    # Alias match from tool/puzzle_aliases.json fails even under a classic alias name
    hashi_clone = PuzzleMeta(
        id="hashi_new",
        name="Hashiwokakero",
        goal_line="Link islands cleanly.",
        kind=PuzzleKind.THINK,
        renderer="edge_path",
        mechanic_tags=("custom_tag",),
        novelty_claim="Islands.",
    )
    assert any(c.severity == "FAIL" for c in check_novelty(hashi_clone, entries))

    # False-positive guard: etymology_origin must NOT be tagged latin_square
    etym = next(e for e in entries if e.id == "etymology_origin")
    assert "latin_square" not in etym.tags

    # Genuinely novel mechanic passes cleanly
    novel = PuzzleMeta(
        id="tidal_weave",
        name="Tidal Weave",
        goal_line="Flip sluice gates so pressure equalizes in each chamber.",
        kind=PuzzleKind.THINK,
        renderer="grid_toggle",
        mechanic_tags=("hydraulic_pressure_balance",),
        novelty_claim="Directional chamber pressure equalization through coupled sluice gates.",
    )
    assert check_novelty(novel, entries) == []


def test_mechanic_index_covers_visible_games() -> None:
    md = generate_mechanic_index_markdown()
    assert "deck," in md and "library," in md and "archive)" in md
    assert "Additional Visible Games by Room" in md
    assert "`water_sort` (deck)" in md


def test_all_registered_prototypes_pass_feed_validation() -> None:
    assert "sunfall" in REGISTRY and "counterstep" in REGISTRY
    for pid, proto in REGISTRY.items():
        report = validate_prototype(proto, count=12, tier="feed", seed_start=2000)
        assert report.passed, f"{pid} failed validation:\n{report.format_text()}"
        assert report.overall_status == GateStatus.PASS, (
            f"{pid} had warnings:\n{report.format_text()}"
        )


def test_cli_export_builds_safe_self_contained_html_with_cleanup(tmp_path: Path) -> None:
    out_html = tmp_path / "playtest.html"
    rc = cli_main(["export", "all", "--out", str(out_html), "--boards", "3", "--validate-count", "8"])
    assert rc == 0
    text = out_html.read_text(encoding="utf-8")
    assert "PUZZLESTACK LAB" in text
    assert "__PUZZLE_PACK_JSON__" not in text
    assert "Sunfall" in text and "Counterstep" in text
    assert "state.controller.destroy()" in text
    assert "maximum-scale=1" not in text
    assert "<script src=" not in text and "<link " not in text and "fetch(" not in text


def test_cli_validates_bad_arguments_and_json_output(capsys) -> None:
    with pytest.raises(SystemExit):
        cli_main(["validate", "counterstep", "--count", "0"])
    with pytest.raises(SystemExit):
        cli_main(["export", "counterstep", "--out", "/tmp/unused.html", "--boards", "0"])

    rc = cli_main(["validate", "counterstep", "--count", "6", "--json"])
    assert rc == 0
    data = json.loads(capsys.readouterr().out)
    assert len(data) == 1
    assert data[0]["puzzle_id"] == "counterstep"
    assert data[0]["passed"] is True
