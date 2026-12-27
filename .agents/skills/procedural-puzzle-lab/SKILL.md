---
name: procedural-puzzle-lab
description: Design, mathematically validate, and export playable HTML playtest artifacts for original procedural puzzles in Puzzlestack. Use when inventing a new puzzle mechanic, building a procedural generator and solver, validating uniqueness/minimality/anti-homework quality, or preparing a zero-Flutter-cost playtest artifact for Gus before committing to an app screen.
---

# Procedural Puzzle Lab

Create original procedural puzzles that feel clever, tactile, and "one more" instead of school
homework, prove them mathematically with the lab validator, and hand Gus a lightweight playable
HTML artifact before writing a single line of Flutter UI.

## When to use

- Proposing or prototyping a new original puzzle mechanic for Puzzlestack.
- Building or tightening a procedural generator so every board is 100% unique, no-guess, minimal,
  and non-trivial.
- Exporting a self-contained Puzzlestack-styled HTML playtest pack for fast human testing.

## The Anti-Homework Filter (check BEFORE writing code)

Most AI-invented puzzles feel like spreadsheets, cognitive lab tasks, or math drills. Kill any
idea that fails even one of these six tests:

1. **Five-second read.** The goal fits in one plain sentence of **60 characters or fewer**. No
   rules page, no lab jargon, no ALL CAPS subtitle.
2. **Physical or visual cause-and-effect.** Every tap produces an immediate visual consequence
   (a shadow drops down a column, two discs shift against a wall, a seam splits paper into
   regions). Avoid arithmetic tables whose only difficulty is doing sums faster.
3. **Interlocking constraints ("Aha!" coupling).** At least two simple rules must feed into each
   other across rounds so solving one constraint unlocks another. A board finished in one linear
   sweep of a single rule is a chore, not a puzzle.
4. **Greedy-trap requirement (move / state-space puzzles).** If a naive player walking straight
   toward the target wins, reject the board. Require a real twist move (wall catch, detour,
   staging) and **zero deadlocks** so players never get silently trapped.
5. **Clue economy (0% redundant clues).** Strip every clue whose removal preserves uniqueness.
   Sparse minimal boards feel magical; over-clued boards feel like filling out a form.
6. **One-minute phone card.** Feed boards finish in **30 to 120 seconds**, play cleanly by
   **tap alone**, and stay at **<= 8x8** so touch targets hold >= 44dp on a 320dp phone.

## The 6-Step Workflow

### Step 1: Check existing games, aliases & canons FIRST (Mandatory Anti-Redundancy)

Before inventing anything, inspect what Puzzlestack and classic canons already cover:

```bash
python3 tool/check_puzzle_alias.py "<proposed name or mechanic>"
python3 tool/puzzle_lab/cli.py catalog --search "<mechanic keywords>"
```

Also read `docs/PUZZLE-ALIASES.md` and `docs/MECHANIC-INDEX.md` (regenerate anytime with
`python3 tool/puzzle_lab/cli.py build-index`). Never reinvent an existing Puzzlestack game OR
repackage a famous canon (such as The Witness line panels, Slitherlink, Sudoku, Nonogram,
Minesweeper, Sokoban, Rush Hour, Star Battle, LITS, Suguru, Shakashaka, Palisade, Tracks,
Numberlink, or Wordle) under a new name. Declare explicit `mechanic_tags` and a truthful
`novelty_claim` in `PuzzleMeta`; the validator's hard `novelty` gate checks `docs/CATALOG.md`,
`tool/puzzle_aliases.json`, and classic canons automatically.

### Step 2: Pitch 3 tight ideas, kill 2

Compare three candidate mechanics against the six Anti-Homework tests. Pick the one with the
cleanest visual feedback and sharpest rule coupling.

### Step 3: Implement a `PuzzlePrototype` in `tool/puzzle_lab/prototypes/<id>.py`

Choose the solver architecture that matches the mechanic (all in `tool/puzzle_lab/framework.py`):

- **Deduction / constraint grid puzzles** (e.g. `sunfall.py`):
  - Subclass `DeductionModel` and write ordered `DeductionRule`s (Level 1 = immediate,
    Level 2 = cross-constraint, Level 3 = short lookahead).
  - This mirrors `lib/core/deduction.dart` 1-to-1, making the eventual Dart port mechanical.
  - Use `rate(model, rules)` to prove `PuzzleVerdict.SOLVED` (1 unique solution, no guessing).
  - Run a minimality sweep that drops redundant clues while keeping `SOLVED` and multi-round
    deduction chains (`rounds >= 2`, `rule_transitions >= 2`).
- **State-space / move puzzles** (e.g. `counterstep.py`):
  - Subclass `StateSpacePuzzle` and call `analyze_state_space(puzzle)`.
  - Enforce `solvable == True`, `deadlock_states == 0`, `greedy_solves == False`,
    `interesting_steps >= 2`, and tight feed par (typically 6 to 10 moves).
- **Path / partition puzzles:**
  - Implement an exact branch-and-bound solution counter (`limit=2`) with early pruning.
  - Prune clues until redundant clues hit 0 while keeping every rule type load-bearing.

Register the prototype in `tool/puzzle_lab/prototypes/__init__.py` (or pass `module:Class` to
the CLI for ad-hoc experiments).

### Step 4: Run the validator and test suite (hard gate)

```bash
python3 tool/puzzle_lab/cli.py validate <id> --count 30 --tier feed
pytest -v tool/puzzle_lab/tests/test_puzzle_lab.py
```

Every hard gate must **PASS** before showing anything to Gus:

- `contract`: goal <= 60 chars, plain name, tap-only, phone-safe grid size.
- `fairness`: 100% unique / solvable, 0% impossible, 0% ambiguous, 0% guessing.
- `minimality`: 0% redundant clues (or <= 8% warn max for complex mixed clues).
- `anti_homework`: multi-round cross-rule chains (deduction) or greedy-fails + twist moves +
  zero deadlocks (state-space).
- `feed_time`: estimated median 30 to 120 seconds.
- `variety`: >= 90% distinct board structures across seeds.
- `latency`: p95 <= 150ms for live on-device generation (if slower, plan an offline-proved pool
  and optimize before shipping).

If a mechanic keeps failing `anti_homework`, `minimality`, or `latency` after two generator
iterations, **stop and change or kill the mechanic**. Do not lower the bar.

### Step 5: Export a self-contained HTML playtest artifact

```bash
python3 tool/puzzle_lab/cli.py export <id> --out /path/to/playtest.html --boards 5
```

- Reuse the built-in Puzzlestack-styled renderers (`grid_toggle`, `dual_token_move`,
  `edge_path`) in `tool/puzzle_lab/exporter.py` whenever possible so zero tokens are spent on
  one-off UI code.
- The exported HTML works 100% offline, matches `DESIGN.md` (paper/ink/indigo + AMOLED dark),
  provides Undo, Reset, and real rule-based Hints, and includes Gus's Playtest Verdict bar.
- Present the artifact to Gus (via `html_preview` when running in T3 Code, plus its file link)
  so he can play 5 boards in 2 minutes and rule: **Ship it**, **Tweak**, **Homework**, or
  **Confusing**.

### Step 6: Port approved puzzles cleanly to Flutter (No Frankenstein)

Only build Flutter code **after** Gus approves the playtest:

1. **Engine (`lib/ui/features/games/<id>/<id>_engine.dart`):** Pure Dart, no Flutter imports.
   Use `lib/core/deduction.dart` for deduction puzzles so uniqueness and hints share one engine.
2. **Board & Screen:** Strictly implement `GridBoard` + `PuzzleMarks` (`lib/ui/core/board/`)
   inside `BoardGameScaffold` (`lib/ui/features/games/shared/board_game_scaffold.dart`).
   Never write raw `Color(0x...)`, custom `GestureDetector`s, or custom chrome.
3. **Tests & Catalog:** Add `test/content/<id>_test.dart` proving the game's rule over many
   seeds. Register as **Library** first in `docs/CATALOG.md` (`python3 tool/gen_game_profiles.py`),
   then promote to **Deck** only after passing all ten checks in `docs/PUZZLE-BAR.md`.

## Early Kill Signals

Kill or redesign a prototype immediately if:

- Your solver needs > 50,000 search nodes on a 5x5 feed board (too opaque for a 60-second card).
- Minimality pruning still leaves > 60% of cells clued (constraints do not interlock).
- You need a second sentence to explain an edge case (simplify the rule instead of adding text).
- A hint can only say "try cell (r, c)" with no plain-English reason (strengthen human rules).
