"""Catalog, Alias Registry, and Classic-Canon Novelty Index for Puzzlestack.

Reads primary sources directly from the repository:
1. `docs/CATALOG.md` (exact room + tier from fenced `deck`, `library`, `merge`, `archive` blocks)
2. `lib/data/game_guides.dart` (title, objective, controls with proper Dart string parsing)
3. `tool/puzzle_aliases.json` (canonical names, aliases, and absent canons from Tatham/Nikoli/brands)

Used by:
- `cli.py catalog --search <query>` so agents see everything Puzzlestack already covers.
- `validator.py` (the hard `novelty` gate) to reject redundant or derivative puzzles.
- `cli.py build-index` to generate `docs/MECHANIC-INDEX.md`.
"""

from __future__ import annotations

from dataclasses import dataclass
import json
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
    aliases: frozenset[str] = frozenset()


# Precise mechanic-tag detectors. Avoid overly broad single words like "latin"
# (which matches Latin etymology) or generic "edge" (which matches UI descriptions).
_TAG_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("latin_square", re.compile(r"\b(sudoku|latin square|futoshiki|skyscrapers|kenken|mathrax|each row and column contains? (?:each|the) (?:number|digit|letter))\b", re.I)),
    ("edge_loop_or_path", re.compile(r"\b(slitherlink|single (?:closed )?loop|draw (?:a|one) (?:seam|loop|fence|line panel)|line panel|witness|yajilin|masyu|numberlink|flow free|connect matching pairs)\b", re.I)),
    ("region_partition", re.compile(r"\b(galaxies|shikaku|fillomino|nurikabe|heyawake|divide.*into regions|split.*from|separate.*colors|separate.*symbols|partition.*grid|lits|suguru|ripple effect|seismic)\b", re.I)),
    ("edge_count_clue", re.compile(r"\b(slitherlink|edge count|how many sides|surrounding edges|sides around each|edges around)\b", re.I)),
    ("nonogram_line_runs", re.compile(r"\b(nonogram|picross|consecutive shaded|shaded runs|row and column run)\b", re.I)),
    ("minesweeper_neighbor_count", re.compile(r"\b(minesweeper|adjacent mines|hidden mines|clear all safe cells)\b", re.I)),
    ("sightline_visibility", re.compile(r"\b(kurodoko|akari|light up|lighthouse|skyscrapers|visible in four directions|illuminate all|shines? orthogonally)\b", re.I)),
    ("shadow_occlusion", re.compile(r"\b(sunfall|casts? (?:a )?shadow|sunlight.*straight down|shade moons.*keep suns)\b", re.I)),
    ("coupled_opposite_motion", re.compile(r"\b(counterstep|move(?:s)? in exact opposite|discs? move opposite|wall catch(?:es)? desync)\b", re.I)),
    ("sliding_ice_ball", re.compile(r"\b(inertia|slide until.*wall|stops only at a wall|ricochet robot)\b", re.I)),
    ("sliding_blocks", re.compile(r"\b(klotski|rush hour|block_escape|block escape|slide.*blocks?.*exit|15 puzzle|slide_puzzle)\b", re.I)),
    ("tube_color_sort", re.compile(r"\b(water_sort|water sort|pour.*tube|color_flood|hue_sort|each tube contains only one color)\b", re.I)),
    ("bridges_islands", re.compile(r"\b(bridges|hashiwokakero|hashi|connect.*islands.*bridges)\b", re.I)),
    ("mirror_laser", re.compile(r"\b(laser_link|mirror_maze|dual_mirror|reflect.*laser|deflect.*beam|black box)\b", re.I)),
    ("lights_toggle", re.compile(r"\b(lights_out|lights out|toggle.*orthogonal neighbors|flip adjacent lights)\b", re.I)),
    ("tents_pairing", re.compile(r"\b(tents_and_trees|tents and trees|battleships?|boats|magnets|dominosa|norinori)\b", re.I)),
    ("sokoban_push", re.compile(r"\b(sokoban|push box|push crates? onto targets?)\b", re.I)),
    ("word_grid_or_crossword", re.compile(r"\b(crossword|word_search|word search|boggle|anagram|wordle|word_wheel|word_ladder|cryptogram|spelling bee|connections)\b", re.I)),
    ("no_touch_placement", re.compile(r"\b(cannot touch|no two.*touch|never touch orthogonally|star battle|queens|crown|hitori)\b", re.I)),
    ("pipe_rotation", re.compile(r"\b(pipes|netwalk|rotate.*tiles? to connect|netslide)\b", re.I)),
    ("number_sum_grid", re.compile(r"\b(kakuro|kakurasu|tenner_grid|magic_squares|sum_pyramid|sum_snake)\b", re.I)),
    ("shading_connectivity", re.compile(r"\b(tapa|nurikabe|heyawake|hitori|kurodoko|single connected wall|no 2x2)\b", re.I)),
    ("peg_or_tile_removal", re.compile(r"\b(pegs|peg solitaire|same_game|same game|twiddle|tangle_fix|tower_of_london)\b", re.I)),
    ("path_ordering", re.compile(r"\b(signpost|ascent|hidato|path_finder|classic_maze|rotating_maze|rome)\b", re.I)),
)

# Core genre tags that represent an established puzzle family on their own.
# A proposal claiming one of these MUST bring an original mechanic tag not in
# this established-genre set (or it fails as a derivative/variant).
ESTABLISHED_GENRE_TAGS: frozenset[str] = frozenset(
    {
        "latin_square",
        "edge_loop_or_path",
        "region_partition",
        "edge_count_clue",
        "nonogram_line_runs",
        "minesweeper_neighbor_count",
        "sightline_visibility",
        "sliding_ice_ball",
        "sliding_blocks",
        "tube_color_sort",
        "bridges_islands",
        "mirror_laser",
        "lights_toggle",
        "tents_pairing",
        "sokoban_push",
        "word_grid_or_crossword",
        "no_touch_placement",
        "pipe_rotation",
        "number_sum_grid",
        "shading_connectivity",
        "peg_or_tile_removal",
        "path_ordering",
    }
)

# Supplemental classic canons (also merged with `tool/puzzle_aliases.json` when present).
EXTERNAL_CANONS: tuple[CatalogEntry, ...] = (
    CatalogEntry(
        id="canon:witness_line_panel",
        title="The Witness Line Panels",
        room="EXTERNAL",
        tier="external-canon",
        objective="Draw a single non-crossing line along grid edges from start to exit to separate colored symbols into regions and satisfy edge-touch counts.",
        controls="Draw along grid edges from start dot to exit.",
        tags=frozenset({"edge_loop_or_path", "region_partition", "edge_count_clue"}),
        aliases=frozenset({"witness", "line panel", "line panels", "seam"}),
    ),
    CatalogEntry(
        id="canon:sokoban",
        title="Sokoban",
        room="EXTERNAL",
        tier="external-canon",
        objective="Push boxes onto target squares without pulling.",
        controls="Move pusher to push adjacent boxes.",
        tags=frozenset({"sokoban_push"}),
        aliases=frozenset({"push boxes", "boxoban"}),
    ),
    CatalogEntry(
        id="canon:rush_hour",
        title="Rush Hour",
        room="EXTERNAL",
        tier="external-canon",
        objective="Slide cars along their lanes to free the target car.",
        controls="Drag cars along their axis.",
        tags=frozenset({"sliding_blocks"}),
        aliases=frozenset({"traffic jam", "unblock me"}),
    ),
    CatalogEntry(
        id="canon:star_battle",
        title="Star Battle / Queens",
        room="EXTERNAL",
        tier="external-canon",
        objective="Place stars so each row, column, and region holds the exact count and no two touch.",
        controls="Tap cells to place stars.",
        tags=frozenset({"region_partition", "no_touch_placement"}),
        aliases=frozenset({"queens", "two not touch", "star battle"}),
    ),
    CatalogEntry(
        id="canon:numberlink_flow",
        title="Numberlink / Flow",
        room="EXTERNAL",
        tier="external-canon",
        objective="Connect matching pairs with non-crossing paths filling the grid.",
        controls="Draw paths between matching endpoints.",
        tags=frozenset({"edge_loop_or_path"}),
        aliases=frozenset({"flow", "flow free", "numberlink"}),
    ),
    CatalogEntry(
        id="canon:wordle",
        title="Wordle",
        room="EXTERNAL",
        tier="external-canon",
        objective="Guess the hidden 5-letter word in six tries using green and yellow letter feedback.",
        controls="Type letters and submit guesses.",
        tags=frozenset({"word_grid_or_crossword"}),
        aliases=frozenset({"wordle", "jotto"}),
    ),
    CatalogEntry(
        id="canon:lits",
        title="LITS",
        room="EXTERNAL",
        tier="external-canon",
        objective="Place one L, I, T, or S tetromino per region so shaded cells connect with no 2x2 block.",
        controls="Tap cells to shade tetrominoes.",
        tags=frozenset({"region_partition", "shading_connectivity"}),
        aliases=frozenset({"lits", "nuruomino"}),
    ),
    CatalogEntry(
        id="canon:suguru",
        title="Suguru / Tectonic",
        room="EXTERNAL",
        tier="external-canon",
        objective="Fill each region of size N with digits 1..N so equal digits never touch.",
        controls="Tap cells to enter digits.",
        tags=frozenset({"region_partition", "no_touch_placement"}),
        aliases=frozenset({"suguru", "tectonic", "number blocks"}),
    ),
    CatalogEntry(
        id="canon:shakashaka",
        title="Shakashaka",
        room="EXTERNAL",
        tier="external-canon",
        objective="Place black right triangles in white cells so remaining white areas form rectangles.",
        controls="Tap cells to place triangles.",
        tags=frozenset({"region_partition", "shading_connectivity"}),
        aliases=frozenset({"shakashaka"}),
    ),
    CatalogEntry(
        id="canon:palisade",
        title="Palisade / Five Cells",
        room="EXTERNAL",
        tier="external-canon",
        objective="Draw edges to divide the grid into equal-sized regions matching cell edge counts.",
        controls="Tap grid edges.",
        tags=frozenset({"edge_loop_or_path", "region_partition", "edge_count_clue"}),
        aliases=frozenset({"palisade", "five cells"}),
    ),
    CatalogEntry(
        id="canon:tracks",
        title="Tracks / Train Tracks",
        room="EXTERNAL",
        tier="external-canon",
        objective="Draw a single continuous track from start to end matching row and column counts.",
        controls="Tap cells or edges to lay track.",
        tags=frozenset({"edge_loop_or_path", "path_ordering"}),
        aliases=frozenset({"tracks", "train tracks"}),
    ),
)


def infer_tags(text: str) -> frozenset[str]:
    return frozenset(tag for tag, rx in _TAG_PATTERNS if rx.search(text))


def repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _extract_dart_field_string(block: str, field: str) -> str:
    """Extract a single or multi-part Dart string literal assigned to `field:`."""
    m = re.search(rf"\b{field}\s*:\s*", block)
    if not m:
        return ""
    i = m.end()
    n = len(block)
    parts: list[str] = []

    while i < n:
        while i < n and block[i] in " \t\r\n":
            i += 1
        if i >= n or block[i] not in ("'", '"'):
            break
        quote = block[i]
        i += 1
        buf: list[str] = []
        while i < n:
            ch = block[i]
            if ch == "\\" and i + 1 < n:
                nxt = block[i + 1]
                if nxt == "n":
                    buf.append(" ")
                else:
                    buf.append(nxt)
                i += 2
                continue
            if ch == quote:
                i += 1
                break
            buf.append(ch)
            i += 1
        parts.append("".join(buf))
    return " ".join(p.strip() for p in parts if p.strip())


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
    for m in entry_rx.finditer(text):
        gid = m.group(1)
        block = m.group(2)
        title = _extract_dart_field_string(block, "title") or gid.replace("_", " ").title()
        category = _extract_dart_field_string(block, "category") or "UNKNOWN"
        objective = _extract_dart_field_string(block, "objective")
        controls = _extract_dart_field_string(block, "controls")
        out[gid] = (title, category, objective, controls)
    return out


def _parse_catalog_tiers(root: Path) -> dict[str, tuple[str, str]]:
    """Parse `docs/CATALOG.md` fenced blocks (`deck`, `library`, `merge`, `archive`).

    Returns `{id: (room, tier)}` where `tier` is `deck`, `library`, or `archive`.
    """
    path = root / "docs" / "CATALOG.md"
    if not path.exists():
        return {}
    out: dict[str, tuple[str, str]] = {}
    room = "UNKNOWN"
    block_kind: str | None = None

    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if line.startswith("## "):
            heading = line[3:].strip().upper()
            for candidate in ("LOGIC", "MATH", "MEMORY", "ATTENTION", "WORD", "SPATIAL"):
                if heading.startswith(candidate):
                    room = candidate
                    break
            continue

        if line.startswith("```"):
            fence = line[3:].strip().lower()
            if block_kind is None and fence in ("deck", "library", "merge", "archive"):
                block_kind = fence
            elif block_kind is not None:
                block_kind = None
            continue

        if block_kind is None or not line:
            continue

        if block_kind == "merge":
            # Format: `keeper <- absorbed1 absorbed2`
            if "<-" in line:
                _, rhs = line.split("<-", 1)
                for tok in rhs.split():
                    if re.match(r"^[a-z][a-z0-9_]*$", tok):
                        out[tok] = (room, "archive")
        else:
            for tok in line.split():
                if re.match(r"^[a-z][a-z0-9_]*$", tok):
                    out[tok] = (room, block_kind)
    return out


def _load_alias_registry(root: Path) -> tuple[dict[str, set[str]], list[CatalogEntry]]:
    """Load `tool/puzzle_aliases.json` if present.

    Returns:
    - `app_aliases`: `{app_id: set_of_alias_strings}`
    - `absent_canons`: list of `CatalogEntry` for known canons not yet in the app
    """
    path = root / "tool" / "puzzle_aliases.json"
    if not path.exists():
        return {}, []
    data = json.loads(path.read_text(encoding="utf-8"))
    app_aliases: dict[str, set[str]] = {}
    absent_canons: list[CatalogEntry] = []

    for row in data.get("entries", ()):
        canonical = str(row.get("canonical") or "").strip()
        aliases = {str(a).strip().lower() for a in row.get("aliases", ()) if str(a).strip()}
        if canonical:
            aliases.add(canonical.lower())
        app_id = row.get("app_id")
        status = str(row.get("status") or "")
        note = str(row.get("note") or "")
        if app_id:
            app_aliases.setdefault(str(app_id), set()).update(aliases)
        elif status == "absent" and canonical:
            slug = re.sub(r"[^a-z0-9]+", "_", canonical.lower()).strip("_")
            absent_canons.append(
                CatalogEntry(
                    id=f"alias:{slug}",
                    title=canonical,
                    room="EXTERNAL",
                    tier="external-canon",
                    objective=note,
                    controls="",
                    tags=infer_tags(f"{canonical} {' '.join(aliases)} {note}"),
                    aliases=frozenset(aliases),
                )
            )
    return app_aliases, absent_canons


def load_catalog(root: Path | None = None) -> list[CatalogEntry]:
    """Load all Puzzlestack games, alias registry entries, and classic canons."""
    base = root or repo_root()
    guides = _parse_guides(base)
    tiers = _parse_catalog_tiers(base)
    app_aliases, absent_canons = _load_alias_registry(base)
    all_ids = sorted(set(guides.keys()) | set(tiers.keys()))

    entries: list[CatalogEntry] = []
    for gid in all_ids:
        title, g_cat, obj, ctrl = guides.get(gid, (gid.replace("_", " ").title(), "UNKNOWN", "", ""))
        room, tier = tiers.get(gid, (g_cat.upper(), "library"))
        aliases = frozenset(app_aliases.get(gid, set()))
        combined = f"{gid} {title} {' '.join(sorted(aliases))} {obj} {ctrl}"
        entries.append(
            CatalogEntry(
                id=gid,
                title=title,
                room=room,
                tier=tier,
                objective=obj,
                controls=ctrl,
                tags=infer_tags(combined),
                aliases=aliases,
            )
        )

    # Append external canons + absent alias-registry canons without duplicates
    seen_canon_names = {re.sub(r"[^a-z0-9]", "", e.title.lower()) for e in entries}
    for canon in (*EXTERNAL_CANONS, *absent_canons):
        norm = re.sub(r"[^a-z0-9]", "", canon.title.lower())
        if norm in seen_canon_names:
            continue
        seen_canon_names.add(norm)
        entries.append(canon)
    return entries


def search_catalog(query: str, entries: Iterable[CatalogEntry] | None = None) -> list[CatalogEntry]:
    """Search existing games, aliases, and classic canons."""
    data = list(entries) if entries is not None else load_catalog()
    terms = [t.lower() for t in re.split(r"[\s,;/]+", query.strip()) if t]
    if not terms:
        return data
    scored: list[tuple[int, CatalogEntry]] = []
    for e in data:
        hay = (
            f"{e.id} {e.title} {e.room} {' '.join(e.aliases)} "
            f"{e.objective} {e.controls} {' '.join(e.tags)}"
        ).lower()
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


def _norm_key(text: str) -> str:
    return re.sub(r"[^a-z0-9]", "", text.lower())


def check_novelty(
    meta: PuzzleMeta,
    entries: Iterable[CatalogEntry] | None = None,
) -> list[NoveltyConflict]:
    """Check whether `meta` duplicates an existing Puzzlestack game, alias, or classic canon.

    Fails when:
    1. `meta.id` or `meta.name` matches an existing game id, title, or alias in `puzzle_aliases.json`.
    2. `meta` shares >= 2 core mechanic tags with an existing game or classic canon.
    3. `meta` shares ANY established genre tag (`ESTABLISHED_GENRE_TAGS`) without also bringing
       a genuinely original (non-established-genre) mechanic tag.
    """
    data = list(entries) if entries is not None else load_catalog()
    inferred = infer_tags(
        f"{meta.id} {meta.name} {meta.goal_line} {meta.mechanic_pitch} {' '.join(meta.mechanic_tags)}"
    )
    proto_tags = set(meta.mechanic_tags) | set(inferred)
    novel_non_canon_tags = proto_tags - ESTABLISHED_GENRE_TAGS
    norm_name = _norm_key(meta.name)
    norm_id = _norm_key(meta.id)

    conflicts: list[NoveltyConflict] = []
    for e in data:
        entry_keys = {_norm_key(e.id), _norm_key(e.title)} | {_norm_key(a) for a in e.aliases}
        if norm_id in entry_keys or norm_name in entry_keys:
            conflicts.append(
                NoveltyConflict(
                    e.id,
                    e.title,
                    e.tier,
                    tuple(sorted(proto_tags & e.tags)),
                    f"Duplicate id, title, or alias with existing {e.tier} entry '{e.title}'",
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
        elif (overlap & ESTABLISHED_GENRE_TAGS) and not novel_non_canon_tags:
            tag = sorted(overlap & ESTABLISHED_GENRE_TAGS)[0]
            conflicts.append(
                NoveltyConflict(
                    e.id,
                    e.title,
                    e.tier,
                    tuple(sorted(overlap)),
                    f"Core genre '{tag}' is already covered by '{e.title}' without an original twist mechanic",
                    "FAIL",
                )
            )

    conflicts.sort(key=lambda c: (0 if c.severity == "FAIL" else 1, -len(c.overlap_tags), c.entry_id))
    return conflicts[:5]


def generate_mechanic_index_markdown(root: Path | None = None) -> str:
    """Render `docs/MECHANIC-INDEX.md` covering all visible games, tagged families, and canons."""
    entries = load_catalog(root)
    repo_entries = [e for e in entries if e.tier != "external-canon"]
    canon_entries = [e for e in entries if e.tier == "external-canon"]
    deck_cnt = sum(1 for e in repo_entries if e.tier == "deck")
    lib_cnt = sum(1 for e in repo_entries if e.tier == "library")
    arch_cnt = sum(1 for e in repo_entries if e.tier == "archive")

    by_tag: dict[str, list[CatalogEntry]] = {}
    untagged_visible_by_room: dict[str, list[CatalogEntry]] = {}

    for e in entries:
        if not e.tags:
            if e.tier in ("deck", "library"):
                untagged_visible_by_room.setdefault(e.room, []).append(e)
            continue
        for t in sorted(e.tags):
            by_tag.setdefault(t, []).append(e)

    lines = [
        "# Puzzlestack Mechanic Index (Anti-Redundancy Map)",
        "",
        "Generated by `python3 tool/puzzle_lab/cli.py build-index`. Read this alongside",
        "[PUZZLE-ALIASES.md](PUZZLE-ALIASES.md) before proposing any new puzzle so we never build",
        "twins of existing Puzzlestack games or well-known canons.",
        "",
        f"Covers **{len(repo_entries)}** Puzzlestack entries (**{deck_cnt}** deck, **{lib_cnt}** library, "
        f"**{arch_cnt}** archive) plus **{len(canon_entries)}** external canons.",
        "",
        "## Covered Mechanic Families",
        "",
        "| Mechanic Family | Existing Games & Canons (do not clone) |",
        "| --- | --- |",
    ]
    for tag in sorted(by_tag.keys()):
        items = sorted(by_tag[tag], key=lambda e: (e.tier == "archive", e.tier == "external-canon", e.id))
        sample = ", ".join(f"`{e.id}` ({e.tier})" for e in items[:16])
        if len(items) > 16:
            sample += f", +{len(items) - 16} more"
        lines.append(f"| `{tag}` | {sample} |")

    if untagged_visible_by_room:
        lines.extend(
            [
                "",
                "## Additional Visible Games by Room (also in app; do not clone)",
                "",
                "| Room | Visible Games |",
                "| --- | --- |",
            ]
        )
        for room in sorted(untagged_visible_by_room.keys()):
            items = sorted(untagged_visible_by_room[room], key=lambda e: (e.tier != "deck", e.id))
            listing = ", ".join(f"`{e.id}` ({e.tier})" for e in items)
            lines.append(f"| {room} | {listing} |")

    lines.extend(
        [
            "",
            "## Quick CLI Check for Agents",
            "",
            "```bash",
            "python3 tool/check_puzzle_alias.py \"<name>\"",
            "python3 tool/puzzle_lab/cli.py catalog --search \"<mechanic keywords>\"",
            "python3 tool/puzzle_lab/cli.py validate <prototype_id> --count 30",
            "```",
            "",
            "The `novelty` gate in `validator.py` automatically fails any proposal that duplicates",
            "an existing title, id, or alias, or reuses an established genre without a genuinely",
            "original mechanic.",
        ]
    )
    return "\n".join(lines) + "\n"
