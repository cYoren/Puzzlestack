# Working on Puzzlestack

Puzzlestack is a feed of real puzzles: one good puzzle, then another. Your job is to make the
next card dealt better, not to make the catalog bigger.

## Read in this order

1. [docs/PRODUCT.md](docs/PRODUCT.md): what the app is, who it is for, the business model.
2. [docs/PUZZLE-BAR.md](docs/PUZZLE-BAR.md): the ten checks a game passes to be dealt.
3. [ROADMAP.md](ROADMAP.md): the release gate and the ordered jobs. Take the first job whose
   dependencies are merged.
4. Then only what the job touches:
   - a game's tier and tags: [docs/CATALOG.md](docs/CATALOG.md)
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
- The Dart package is `puzzle`; the product is Puzzlestack.
- PR body: the job id, what a player sees differently, before and after (screenshots for
  anything visible, timings for a feed size), and what you did not do.
