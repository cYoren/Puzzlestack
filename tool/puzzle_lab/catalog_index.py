"""Catalog & Classic-Canon Novelty Index for Puzzlestack.

Reads all existing games directly from `docs/CATALOG.md` and `lib/data/game_guides.dart`
(the repo's primary sources of truth) plus a structured list of well-known external
puzzle canons (The Witness line panels, Sokoban, Rush Hour, Star Battle, Wordle, etc.).

Used by:
1. `cli.py catalog --search <query>` so agents know everything Puzzlestack already has
   before pitching a single new idea.
2. `validator.py` (the hard `novelty` gate) to reject redundant or derivative puzzles.
3. `cli.py build-index` to generate `docs/MECHANIC-INDEX.md`.
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import re
from typing import Iterable

from .framework import PuzzleMeta


@dataclass(frozen=True)
class CatalogEntry:
    id: str
    title: str
    room: str
    tier: str  # deck | library | archive | external-canon
    objective: str
    controls: str
    tags: frozenset[str]


# Canonical mechanic-tag detectors applied to id + title + objective + controls.
_TAG_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("latin_square", re.compile(r"\b(sudoku|latin|futoshiki|skyscrapers|kenken|mathrax|each row and column)\b", re.I)),
    ("edge_loop_or_path", re.compile(r"\b(slitherlink|loop|fence|seam|edge|line panel|witness|yajilin|masyu|signpost|numberlink|flow)\b", re.I)),
    ("region_partition", re.compile(r"\b(region|galaxies|shikaku|fillomino|nurikabe|heyawake|separate|partition|slice|split.*from|territor)\b", re.I)),
    ("edge_count_clue", re.compile(r"\b(slitherlink|edge count|how many sides|surrounding edges|sides around)\b", re.I)),
    ("nonogram_line_runs", re.compile(r"\b(nonogram|picross|consecutive shaded|row and column clues)\b", re.I)),
    ("minesweeper_neighbor_count", re.compile(r"\b(minesweeper|adjacent mines|sweep|bombs|mines)\b", re.I)),
    ("sightline_visibility", re.compile(r"\b(kurodoko|akari|light up|lighthouse|skyscrapers|sees in four directions|illuminat)\b", re.I)),
    ("shadow_occlusion", re.compile(r"\b(sunfall|shadow|occlud|sunlight|moon.*shadow|cast.*shadow)\b", re.I)),
    ("coupled_opposite_motion", re.compile(r"\b(counterstep|opposite direction|move opposite|desync|wall catch)\b", re.I)),
    ("sliding_ice_ball", re.compile(r"\b(inertia|slide until|stops at a wall|ricochet)\b", re.I)),
    ("sliding_blocks", re.compile(r"\b(klotski|rush hour|block escape|slide.*block|15 puzzle|slide_puzzle)\b", re.I)),
    ("tube_color_sort", re.compile(r"\b(water_sort|water sort|pour|tube|color_flood|hue_sort)\b", re.I)),
    ("bridges_islands", re.compile(r"\b(bridges|hashi|islands|connect.*bridges)\b", re.I)),
    ("mirror_laser", re.compile(r"\b(laser|mirror|beam|reflect|prism)\b", re.I)),
    ("lights_toggle", re.compile(r"\b(lights_out|lights out|toggle.*neighbors|flip adjacent)\b", re.I)),
    ("tents_pairing", re.compile(r"\b(tents|trees|battleship|boats|magnets|dominosa)\b", re.I)),
    ("sokoban_push", re.compile(r"\b(sokoban|push box|crate)\b", re.I)),
    ("word_grid_or_crossword", re.compile(r"\b(crossword|word_search|boggle|anagram|wordle|word_wheel|word_ladder|cryptogram)\b", re.I)),
    ("no_touch_placement", re.compile(r"\b(cannot touch|no two.*touch|orthogonally adjacent|star battle|queens|crown)\b", re.I)),
    ("pipe_rotation", re.compile(r"\b(pipes|netwalk|rotate.*tile|connect.*network)\b", re.I)),
)


# Well-known external puzzle canons that are NOT original if reinvented under a new name.
EXTERNAL_CANONS: tuple[CatalogEntry, ...] = (
    CatalogEntry(
        id="canon:witness_line_panel",
        title="The Witness Line Panels",
        room="EXTERNAL",
        tier="external-canon",
        objective="Draw a single non-crossing line along grid edges from start to exit to separate colored symbols into regions and satisfy edge-touch counts.",
        controls="Draw along grid edges from start dot to exit.",
        tags=frozenset({"edge_loop_or_path", "region_partition", "edge_count_clue"}),
    ),
    CatalogEntry(
        id="canon:sokoban",
        title="Sokoban",
        room="EXTERNAL",
        tier="external-canon",
        objective="Push boxes onto target squares without pulling.",
        controls="Move pusher to push adjacent boxes.",
        tags=frozenset({"sokoban_push"}),
    ),
    CatalogEntry(
        id="canon:rush_hour",
        title="Rush Hour",
        room="EXTERNAL",
        tier="external-canon",
        objective="Slide cars along their lanes to free the target car.",
        controls="Drag cars along their axis.",
        tags=frozenset({"sliding_blocks"}),
    ),
    CatalogEntry(
        id="canon:star_battle",
        title="Star Battle / Queens",
        room="EXTERNAL",
        tier="external-canon",
        objective="Place stars so each row, column, and region holds the exact count and no two touch.",
        controls="Tap cells to place stars.",
        tags=frozenset({"region_partition", "no_touch_placement"}),
    ),
    CatalogEntry(
        id="canon:numberlink_flow",
        title="Numberlink / Flow",
        room="EXTERNAL",
        tier="external-canon",
        objective="Connect matching pairs with non-crossing paths filling the grid.",
        controls="Draw paths between matching endpoints.",
        tags=frozenset({"edge_loop_or_path"}),
    ),
    CatalogEntry(
        id="canon:wordle",
        title="Wordle",
        room="EXTERNAL",
        tier="external-canon",
        objective="Guess the hidden 5-letter word in six tries using green and yellow letter feedback.",
        controls="Type letters and submit guesses.",
        tags=frozenset({"word_grid_or_crossword"}),
    ),
)


def infer_tags(text: str) -> frozenset[str]:
    tags = {tag for tag, rx in _TAG_PATTERNS if rx.search(text)}
    return frozenset(tags)


def repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _parse_guides(root: Path) -> dict[str, tuple[str, str, str, str]]:
    """Parse `lib/data/game_guides.dart` into {id: (title, category, objective, controls)}."""
    path = root / "lib" / "data" / "game_guides.dart"
    if not path.exists():
        return {}
    text = path.read_text(encoding="utf-8")
    out: dict[str, tuple[str, str, str, str]] = {}

    entry_rx = re.compile(
        r'["\']([a-z0-9_]+)["\']\s*:\s*GameGuide\((.*?)\n\s*\),',
        re.S,
    )

    def _extract_str(block: str, field: str) -> str:
        m = re.search(rf"{field}\s*:\s*((?:['\"].*?['\"]\s*)+),", block, re.S)
        if not m:
            return ""
        parts = re.findall(r'["\']([^"\']*)["\']', m.group(1))
        return " ".join(p.strip() for p in parts if p.strip())

    for m in entry_rx.finditer(text):
        gid = m.group(1)
        block = m.group(2)
        title = _extract_str(block, "title") or gid.replace("_", " ").title()
        category = _extract_str(block, "category") or "UNKNOWN"
        objective = _extract_str(block, "objective")
        controls = _extract_str(block, "controls")
        out[gid] = (title, category, objective, controls)
    return out


def _parse_catalog_tiers(root: Path) -> dict[str, tuple[str, str]]:
    """Parse `docs/CATALOG.md` into {id: (room, tier)}."""
    path = root / "docs" / "CATALOG.md"
    if not path.exists():
        return {}
    out: dict[str, tuple[str, str]] = {}
    room = "UNKNOWN"
    tier = "library"

    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if line.startswith("## "):
            heading = line[3:].strip().upper()
            for candidate in ("LOGIC", "MATH", "MEMORY", "ATTENTION", "WORD", "SPATIAL"):
                if heading.startswith(candidate):
                    room = candidate
                    break
        elif line.startswith("### "):
            sub = line[4:].strip().lower()
            if sub.startswith("deck"):
                tier = "deck"
            elif sub.startswith("library"):
                tier = "library"
            elif sub.startswith("archive") or sub.startswith("merge"):
                tier = "archive"
        elif line.startswith("- `") or re.match(r"^[a-z0-9_]+(\s+[a-z0-9_]+)*$", line):
            if line.startswith("- `"):
                continue
            for tok in line.split():
                if re.match(r"^[a-z][a-z0-9_]+$", tok) and tok not in {"deck", "library", "archive", "merge"}:
                    out.setdefault(tok, (room, tier))
    return out


def load_catalog(root: Path | None = None) -> list[CatalogEntry]:
    """Load all Puzzlestack games + external canons as searchable CatalogEntries."""
    base = root or repo_root()
    guides = _parse_guides(base)
    tiers = _parse_catalog_tiers(base)
    all_ids = sorted(set(guides.keys()) | set(tiers.keys()))

    entries: list[CatalogEntry] = []
    for gid in all_ids:
        title, g_cat, obj, ctrl = guides.get(gid, (gid.replace("_", " ").title(), "UNKNOWN", "", ""))
        room, tier = tiers.get(gid, (g_cat, "library"))
        combined = f"{gid} {title} {obj} {ctrl}"
        entries.append(
            CatalogEntry(
                id=gid,
                title=title,
                room=room,
                tier=tier,
                objective=obj,
                controls=ctrl,
                tags=infer_tags(combined),
            )
        )
    entries.extend(EXTERNAL_CANONS)
    return entries


def search_catalog(query: str, entries: Iterable[CatalogEntry] | None = None) -> list[CatalogEntry]:
    """Search existing games and classic canons by id, title, objective, or mechanic tag."""
    data = list(entries) if entries is not None else load_catalog()
    terms = [t.lower() for t in re.split(r"[\s,;/]+", query.strip()) if t]
    if not terms:
        return data
    scored: list[tuple[int, CatalogEntry]] = []
    for e in data:
        hay = f"{e.id} {e.title} {e.room} {e.objective} {e.controls} {' '.join(e.tags)}".lower()
        hits = sum(1 for t in terms if t in hay)
        if hits:
            scored.append((hits, e))
    scored.sort(key=lambda pair: (-pair[0], pair[1].tier == "archive", pair[1].id))
    return [e for _, e in scored]


@dataclass(frozen=True)
class NoveltyConflict:
    entry_id: str
    entry_title: str
    entry_tier: str
    overlap_tags: tuple[str, ...]
    reason: str
    severity: str  # "FAIL" | "WARN"


def check_novelty(
    meta: PuzzleMeta,
    entries: Iterable[CatalogEntry] | None = None,
) -> list[NoveltyConflict]:
    """Check whether `meta` duplicates an existing Puzzlestack game or external canon.

    Fails when:
    - The id or normalized name already exists in the catalog.
    - The prototype shares >= 2 core mechanic tags with an existing game or classic canon
      (e.g., edge_loop_or_path + region_partition -> The Witness / Slitherlink derivative).
    - The prototype shares a single exclusive/signature mechanic tag (e.g., minesweeper,
      sokoban, nonogram, tube_color_sort, sliding_ice_ball) without an original twist tag.
    """
    data = list(entries) if entries is not None else load_catalog()
    inferred = infer_tags(
        f"{meta.id} {meta.name} {meta.goal_line} {meta.mechanic_pitch} {' '.join(meta.mechanic_tags)}"
    )
    proto_tags = set(meta.mechanic_tags) | set(inferred)
    norm_name = re.sub(r"[^a-z0-9]", "", meta.name.lower())

    exclusive_tags = {
        "latin_square",
        "nonogram_line_runs",
        "minesweeper_neighbor_count",
        "tube_color_sort",
        "bridges_islands",
        "mirror_laser",
        "lights_toggle",
        "sokoban_push",
        "sliding_blocks",
        "sliding_ice_ball",
        "pipe_rotation",
    }

    conflicts: list[NoveltyConflict] = []
    for e in data:
        if e.id == meta.id or re.sub(r"[^a-z0-9]", "", e.title.lower()) == norm_name:
            conflicts.append(
                NoveltyConflict(
                    e.id,
                    e.title,
                    e.tier,
                    tuple(sorted(proto_tags & e.tags)),
                    f"Duplicate id or title with existing {e.tier} game '{e.title}'",
                    "FAIL",
                )
            )
            continue

        overlap = proto_tags & e.tags
        if not overlap:
            continue

        if len(overlap) >= 2:
            conflicts.append(
                NoveltyConflict(
                    e.id,
                    e.title,
                    e.tier,
                    tuple(sorted(overlap)),
                    f"Reuses {len(overlap)} core mechanics from '{e.title}' ({', '.join(sorted(overlap))})",
                    "FAIL",
                )
            )
        elif overlap & exclusive_tags and not (proto_tags - e.tags):
            conflicts.append(
                NoveltyConflict(
                    e.id,
                    e.title,
                    e.tier,
                    tuple(sorted(overlap)),
                    f"Core mechanic '{next(iter(overlap))}' is already covered by '{e.title}' with no new twist tag",
                    "FAIL",
                )
            )

    # Deduplicate by severity (FAIL first, top 5)
    conflicts.sort(key=lambda c: (0 if c.severity == "FAIL" else 1, -len(c.overlap_tags), c.entry_id))
    return conflicts[:5]


def generate_mechanic_index_markdown(root: Path | None = None) -> str:
    """Render `docs/MECHANIC-INDEX.md` so every agent sees what Puzzlestack already has."""
    entries = load_catalog(root)
    by_tag: dict[str, list[CatalogEntry]] = {}
    untagged_visible: list[CatalogEntry] = []

    for e in entries:
        if not e.tags:
            if e.tier in ("deck", "library"):
                untagged_visible.append(e)
            continue
        for t in sorted(e.tags):
            by_tag.setdefault(t, []).append(e)

    lines = [
        "# Puzzlestack Mechanic Index (Anti-Redundancy Map)",
        "",
        "Generated by `python3 tool/puzzle_lab/cli.py build-index`. Read this before proposing",
        "any new puzzle so we never build twins of existing Puzzlestack games or well-known canons.",
        "",
        f"Covers **{len(entries) - len(EXTERNAL_CANONS)}** Puzzlestack catalog entries plus "
        f"**{len(EXTERNAL_CANONS)}** classic external canons.",
        "",
        "## Covered Mechanic Families",
        "",
        "| Mechanic Family | Existing Games & Canons (do not clone) |",
        "| --- | --- |",
    ]
    for tag in sorted(by_tag.keys()):
        items = sorted(by_tag[tag], key=lambda e: (e.tier == "archive", e.id))
        sample = ", ".join(
            f"`{e.id}` ({e.tier})" for e in items[:14]
        )
        if len(items) > 14:
            sample += f", +{len(items) - 14} more"
        lines.append(f"| `{tag}` | {sample} |")

    lines.extend(
        [
            "",
            "## Quick CLI Check for Agents",
            "",
            "```bash",
            "python3 tool/puzzle_lab/cli.py catalog --search <keyword>",
            "python3 tool/puzzle_lab/cli.py validate <prototype_id> --count 30",
            "```",
            "",
            "The `novelty` gate in `validator.py` automatically fails any proposal that duplicates",
            "an existing title/id or combines 2+ mechanics already covered by an existing game or",
            "classic canon (for example, edge-path + region-splitting = The Witness / Slitherlink).",
        ]
    )
    return "\n".join(lines) + "\n"
