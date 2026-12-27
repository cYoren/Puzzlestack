# Working on Puzzlestack

Puzzlestack is a feed of real puzzles: one good puzzle, then another. Your job is to make the
next card dealt better, not to make the catalog bigger.

## Read in this order

Docs index: [docs/README.md](docs/README.md) lists every Markdown file, its owner,
and what is historical or generated. Start there when a doc is not named below.

1. [docs/PRODUCT.md](docs/PRODUCT.md): what the app is, who it is for, the business model.
2. [docs/PUZZLE-BAR.md](docs/PUZZLE-BAR.md): the ten checks a game passes to be dealt.
3. [ROADMAP.md](ROADMAP.md): the release gate and the ordered jobs. Take the first job whose
   dependencies are merged.
4. Then only what the job touches:
   - a game's tier and tags: [docs/CATALOG.md](docs/CATALOG.md)
   - every name a puzzle is known by, before pitching or building one:
     [docs/PUZZLE-ALIASES.md](docs/PUZZLE-ALIASES.md), or
     `python3 tool/check_puzzle_alias.py "<name>"`. Most canon puzzles are
     already in the app under another name: Light Up is `akari`, Loopy is
     `slitherlink`, Range is `kurodoko`, Numberlink is `pipes`. `in_app`
     means do not build it, `variant` means state the rule delta, `absent`
     means known canon and not original. Renaming does not make a puzzle
     original.
   - where to take puzzle ideas, generators and word lists from: [docs/SOURCES.md](docs/SOURCES.md)
   - feed behaviour: [docs/FEED.md](docs/FEED.md)
   - look and motion of surfaces: `DESIGN.md`
   - look and feel of boards: [PUZZLE_STYLE.md](PUZZLE_STYLE.md)
   - known content defects: [docs/CONTENT-AUDIT.md](docs/CONTENT-AUDIT.md) and its JSONL
   - what each game owes, room by room: [docs/TRIAGE-LOGIC.md](docs/TRIAGE-LOGIC.md) and its five
     siblings (`python3 tool/triage_room.py <room>` regenerates one); the tier per game is
     [docs/CATALOG.md](docs/CATALOG.md)
   - how a game is wired: [docs/GAME_DEV_GUIDE.md](docs/GAME_DEV_GUIDE.md), [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
   - traps on this codebase and this machine: [papercuts.md](papercuts.md)
   - release mechanics: [RELEASE.md](RELEASE.md)

If two docs disagree, PRODUCT.md wins, then PUZZLE-BAR.md, then ROADMAP.md. Fix the loser in
your PR.

## Hard rules

- **Never add a game to the Deck without showing the ten checks in the PR.**
- **Never grow, pad or keep a game to hold a count.** Merge twins, archive filler.
- **Never delete a game's code.** A game that leaves the app is archived: hidden, tagged, still
  in the repo and still compiling, so it can be rebuilt into a real puzzle later.
- **Never ship a board that can be unwinnable or have two answers.** Prove it in a test.
- **Every fix carries the test that would have caught it.**
- **One mechanism, not N edits.** If you are about to make the same change in many game
  screens, stop and put it in the shared layer.
- **No ads, no accounts, and nothing personal leaves the device.** The network calls are the
  anonymous usage module in `lib/core/posthog.dart`, which has a switch in Settings and never
  sends a board, a seed, a nickname, an answer, a solve time in exact form or anything typed,
  and the Shorebird update check, which only exists in a build made by `shorebird release` (see
  `RELEASE.md`). Between them they carry a random per-install id and nothing else that is yours.
- **You judge by playing.** Run the game at phone size and play it before you rule on it.
  A verdict from reading code is a guess; label it as one.

## Mechanics

- Release work runs in waves: [ROADMAP.md](ROADMAP.md), "Running the release (head model)". One
  worktree per agent under `~/Projects/`, one branch and one PR per wave against `cYoren/Puzzlestack`
  (`gh ... -R cYoren/Puzzlestack`; plain `gh` resolves to upstream). Docs may go straight to `main`.
- `flock ~/.cache/flutter-test.lock env TMPDIR=$HOME/.cache/tmp flutter test -j 4`, because two test
  runs at once stall each other on this machine.
- There is no CI. Before a PR also run `flutter analyze --no-fatal-infos`,
  `dart run tool/check_boundaries.dart` and `dart run tool/check_dead_code.dart`.
- `dart format <file>`, never a directory.
- Review and merge are part of the flow: have a sub-agent review the diff as a picky expert, fix real findings, re-run checks, and merge when checks pass and the review is clean. Do not hand PRs to Gus for review or merge.
- Substantial work can be orchestrated by Gemini 4 Neon high; Neon may delegate to DeepSeek V4.1 Flash sub-agents and must push back on weak plans, lazy work and vague prompts.
- The Dart package is `puzzle`; the product is Puzzlestack.
- PR body: the job id, what a player sees differently, before and after (screenshots for
  anything visible, timings for a feed size), and what you did not do.

## Docs write rules

`docs/README.md` is the only docs entry point: it lists every Markdown file,
its owner, and what is historical or generated. Entry points point at that
index, never at a dated audit, plan snapshot, or handoff.

Precedence: code and live systems (stores, `pubspec.yaml`, the registry) over
current guidance over historical records. Within guidance, PRODUCT.md wins,
then PUZZLE-BAR.md, then ROADMAP.md. A doc with no status line and no index
row is unverified: check it against code before citing it, and fix or flag a
wrong doc in the PR that found it.

Canonical owner per fact, other copies are pointers:
- Direction: `docs/PRODUCT.md`. The gate: `docs/PUZZLE-BAR.md`. Tier verdict
  per game: `docs/CATALOG.md`; which ids exist: the registry code. Never copy
  a game count into another doc, point at CATALOG.md instead.
- Jobs and release gate: `ROADMAP.md`, rewritten or archived at each release
  review, not appended to forever. Release mechanics and store answers:
  `RELEASE.md`. Version: `pubspec.yaml`.
- Look of surfaces: `DESIGN.md`. Look of boards: `PUZZLE_STYLE.md`. Feed
  behaviour: `docs/FEED.md`. Wiring: `docs/GAME_DEV_GUIDE.md`
  (`docs/ARCHITECTURE.md` is historical).
- Privacy policy: `PRIVACY.md`, changed together with `docs/privacy.html` in
  the same PR. Screenshot procedure: `SCREENSHOTS.md`, provenance:
  `screenshots/README.md`.

Writing a doc:
- New doc needs an index row in `docs/README.md` and a status header
  (current or historical, date, owner, supersedes or expiry line) in the
  same PR. No new top-level doc when a canonical doc already owns the topic.
- Audits, plans, handoffs and status reports are born historical with a date
  in the header. When superseded or closed, move them to `docs/archive/`
  with a banner and a pointer stub at the old path. Work lists that agents
  still take jobs from (CONTENT-AUDIT) stay in place, bannered historical,
  until the list closes.
- Generated files are never hand-edited: `docs/TRIAGE-*.md` come from
  `tool/triage_room.py`, the site HTML in `docs/` (games, rooms, deck,
  index, sitemap) comes from `tool/gen_site.py`, and
  `docs/content-audit-tasks.jsonl` is the machine-readable job list paired
  with CONTENT-AUDIT.md. Fix the generator or its inputs, then regenerate.
- Not docs, never add status headers: issue templates in `.github/`,
  `AI-DECLARATION.md` (machine-readable frontmatter), `CODE_OF_CONDUCT.md`,
  the Flutter template `ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md`,
  and store metadata text under `fastlane/metadata/`. `PRIVACY.md` is
  user-facing: HTML-comment header only.
