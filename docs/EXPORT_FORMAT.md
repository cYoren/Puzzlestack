# Puzzlestack export format

Status: current, classified 2026-12-29. Owner: Settings export and backup. Index: docs/README.md.

Settings > Your data > Export data writes one UTF-8 JSON file named
`puzzlestack-export-YYYYMMDD.json` and opens the system share sheet. The file
is the player's own data, meant to be kept or moved by hand. The app does not
import it yet.

## Envelope

```json
{
  "format": "puzzlestack-export",
  "version": 1,
  "exportedAt": "2026-12-29T12:00:00.000Z",
  "app": "puzzlestack",
  "data": {}
}
```

- `format` is always `puzzlestack-export`.
- `version` is the integer schema version. This document describes version `1`.
- `exportedAt` is the UTC time the file was made in ISO 8601 form.
- `app` is always `puzzlestack`.

## `data`

All fields are optional. Readers should tolerate missing or null values.

- `progress.user`: the saved profile row: `xp`, `level`, `superStreak`,
  `lastSuperStreakDate`, `totalSolved`, `favoriteGameIds`,
  `isTrialModeEnabled`, `hiddenGameIds`, `isKeepScreenAwakeEnabled`.
- `progress.streaks`: map of game id to `gameId`, `currentStreak`,
  `lastSolvedDate`, `solvedToday`.
- `progress.stats`: map of game id to `solves`, `assisted`, `times` and
  `unassistedTimes` (when recorded).
- `progress.seenGames`: list of game ids opened from the Stack.
- `progress.tiers`: map of game id to the last chosen size tier id.
- `progress.unfinished`: finished puzzles whose progress is not completely saved
  yet, usually empty. Each has `game`, `at` (local time), `xp`, `assisted` and
  `ms`. `total` and `solves` are the counts it leads to: when `totalSolved` or
  the game's `solves` is already that high, that half is in. A Daily Five result
  that is still waiting for storage is not in the file.
- `dailyFive`: the stored Daily Five map keyed by local day (`YYYY-MM-DD`), with
  `day`, `times`, `badges` and `hand` (the five game ids when recorded).
- `picks.day`: today's free pick row (`day`, `used`).
- `picks.hintsDay`: today's free hint row (`day`, `used`).
- `picks.dailySolves`: today's finished-puzzle row (`day`, `count`).
- `picks.opened`: list of game ids opened before.
- `picks.seedHistory`: stored recent deal seeds per game, when present.
- `dealPreferences`: onboarding answers, difficulty preference, disliked game
  ids, quick skips and cards seen.
- `settings.theme`: `light`, `dark` or `system`.
- `settings.locale`: language code or `null` for the system language.
- `plus`: the local Plus entitlement row (`owns`, `product`, `since`,
  `verified`), or `null` when free.

## What the file leaves out

The file never contains the usage analytics consent, the statistics install id,
the review prompt counters, or any damaged-data quarantine copies. Those stay
on the device.

## Reset

Settings > Your data > Reset all data deletes progress, streaks, statistics,
Daily Five results, settings and every damaged copy the app kept of them, and
gives the install a new statistics id if usage data is on. The usage data choice, the Plus row and
today's free pick and hint rows stay, so a reset never turns usage data back on,
removes a paid purchase or hands out new free uses for the same day.
