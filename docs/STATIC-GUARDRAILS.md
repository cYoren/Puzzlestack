# Static guardrails

Status: current, classified 2026-12-24, unverified: this says CI runs the checks while AGENTS.md says there is no CI, and .github/workflows exists. Verify which checks actually run before citing either. Index: README.md in this folder.

CI runs two dependency checks and a small property suite before the full Flutter
test run.

## Import boundaries

`dart run tool/check_boundaries.dart` scans every non-generated Dart file under
`lib/`.

- `lib/core/` does not import other app layers. It may use external packages.
- `lib/data/` does not import UI layers. The registry is a composition root and
  may import each game's metadata, not its screen or provider directly.
- `lib/utils/` does not import app state or UI layers.
- `lib/widgets/` does not import feature screens.
- `lib/ui/core/` does not import feature screens.
- A game folder never imports another game folder. The `games/shared/` folder
  is shared infrastructure, not a game.

The exact pre-existing exceptions are frozen in `tool/static_guardrails.dart`:
the assist dispatcher has 31 game-provider adapters; seven other edges connect
the daily deal, launch, hints and completion UI. Stale exceptions fail the
check. Move shared code to a lower layer rather than adding exceptions.

## Dead source files

`dart run tool/check_dead_code.dart` follows imports, exports and parts from
`lib/main.dart`, including conditional exports. Generated files are excluded.
Unreachable source files fail CI. Dart analyzer still catches unused imports,
locals and declarations inside reachable files.

## Property checks

`test/core/latin_property_test.dart` generates 100 seeded 4x4 Latin puzzles per
property. It checks one solution, solver agreement, difficulty monotonicity and
JSON state round-trips. The generator keeps a clue removal only after the solver
proves uniqueness; an independent row/column enumerator checks that proof. The
suite also rejects completed boards that violate Latin or line constraints.
It separately checks seeded puzzles from the production Futoshiki generator
against the independent enumerator and the generated answer.
