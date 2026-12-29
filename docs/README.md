# Puzzlestack docs

Status: current index, classified 2026-12-24. Read this before any other doc.
It lists every Markdown file in the repo, who owns what, and what is
historical or generated. Note: this folder is also the public site tree, the
HTML here is generated, see the generated table below.

Precedence: code and live systems (stores, pubspec.yaml, the game registry)
over current guidance below over historical records. Within guidance,
PRODUCT.md wins, then PUZZLE-BAR.md, then ROADMAP.md. A doc with no status
line and no row here is unverified: check it against code before citing it.

## Current guidance

| Doc | Owns |
| --- | --- |
| `../README.md` | Product overview, build recipe, attribution |
| `../AGENTS.md` | Agent contract, read order, docs write rules |
| `../CONTRIBUTING.md` | Contribution terms and process |
| `../ROADMAP.md` | Release gate and ordered jobs (priority section dated 2026-11-27, verify job state) |
| `../RELEASE.md` | Release mechanics, store answers, listing assets (review hold dated 2026-12-12, verify live state) |
| `../DESIGN.md` | Look and motion of surfaces |
| `../PUZZLE_STYLE.md` | House style for boards |
| `../REFERENCE.md` | Reference sources, licences, pinned commits |
| `../SCREENSHOTS.md` | Store screenshot capture and framing |
| `../SECURITY.md` | Security policy (supported-version table stale against 1.1.1, verify) |
| `../PRIVACY.md` | Privacy policy text, paired with `privacy.html` in this folder |
| `EXPORT_FORMAT.md` | Settings export file envelope, version and reset rules |
| `../papercuts.md` | Codebase and machine traps |
| `PRODUCT.md` | Direction, audience, business model |
| `PUZZLE-BAR.md` | The ten checks a game passes to be dealt |
| `CATALOG.md` | Tier verdict for every registry id, the only doc that owns counts |
| `PUZZLE-ALIASES.md` | Every name each puzzle is known by (Tatham, Nikoli, brand), mapped to its id; check before adding a game |
| `FEED.md` | Feed behaviour and deal order |
| `GAME_DEV_GUIDE.md` | How a game is wired in |
| `SOURCES.md` | Where puzzle ideas, generators and word lists come from |
| `PORTING-NOTES.md` | Per-game porting blockers and next steps |
| `STATIC-GUARDRAILS.md` | Static checks (CI claim unverified, conflicts with AGENTS.md) |
| `../fdroid/README.md` | F-Droid build variant differences |
| `../screenshots/README.md` | Screenshot provenance, what is canonical |
| `../assets/icon/README.md` | App icon provenance |

## Historical, kept in place

| Doc | What it is |
| --- | --- |
| `ARCHITECTURE.md` | Earlier app shape (PUZZLE name, 205 games). Current wiring: `GAME_DEV_GUIDE.md` and code |
| `CONTENT-AUDIT.md` | Work list measured 2026-11-13, counts are that day's snapshot, verify jobs before starting. Archive when the list closes |
| `PLAYABILITY-AUDIT.md` | Play pass of 2026-11-11 in the player's words, checked items done |

## Generated, never hand-edit

| Output | Generator |
| --- | --- |
| `TRIAGE-ATTENTION.md`, `TRIAGE-LOGIC.md`, `TRIAGE-MATH.md`, `TRIAGE-MEMORY.md`, `TRIAGE-SPATIAL.md`, `TRIAGE-WORD.md` | `tool/triage_room.py`, one room per run |
| Site HTML in this folder (`index.html`, `games/`, `rooms/`, `deck/`, `sitemap.xml`, `robots.txt`) | `tool/gen_site.py` from `tool/site/games.json` |
| `content-audit-tasks.jsonl` | Machine-readable job list paired with `CONTENT-AUDIT.md`, update both together |

## Not docs, exempt from status headers

| File | Why |
| --- | --- |
| `../.github/ISSUE_TEMPLATE/bug_report.md`, `../.github/ISSUE_TEMPLATE/feature_request.md` | GitHub issue templates |
| `../AI-DECLARATION.md` | Machine-readable frontmatter |
| `../CODE_OF_CONDUCT.md` | Standard covenant text |
| `../ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md` | Flutter template file |
| Store metadata text under `../fastlane/metadata/` | Store listing input, not Markdown docs |

Writing rules live in `../AGENTS.md` under Docs write rules: index row plus
status header in the same PR, snapshots born historical, one canonical owner
per fact, generated files regenerated never hand-edited.
