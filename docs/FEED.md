# The feed

Status: current, classified 2026-12-24. Owner: feed behaviour and deal order. Direction: PRODUCT.md, gate: PUZZLE-BAR.md. Index: README.md in this folder.

How the Deal behaves. The look and the motion are in `DESIGN.md` (PR #40); this file is what
happens and in what order. Direction: [PRODUCT.md](PRODUCT.md). What may be dealt:
[PUZZLE-BAR.md](PUZZLE-BAR.md).

## The loop

```
open app -> a card, already playable
            | solve            | swipe up (any time)
            v                  v
        result line        next card
            | NEXT / swipe
            v
        next card
```

- **Cold start to a playable board: under 2 seconds.** No splash content, no account, no tour,
  no sign-in, no permission prompt, no "what's new".
- **First-run tuner.** On a brand-new install, a single skippable local tuner card sits on top
  of the deck to pick preferred puzzle styles and a starting challenge. Swipe up or tap Skip to
  play immediately. Returning launches open straight onto a playable card.
- **Swipe up deals the next card at any moment**, solved or not. No confirmation. Swipe down
  goes back one card and that card is as it was left. Only one card back is kept.
- **Solving** shows one line (time, and "best" if it is one) and a NEXT button. A swipe does
  the same. No dialog covering the board, no stars, no home button.
- **Leaving the app mid-card** and coming back within the day restores that card.

## The card

| Part | Holds |
| --- | --- |
| Header | kind and room, small; nothing tappable that a thumb hits by accident |
| Goal line | one sentence, 60 characters, from `app_en.arb` `<game>Goal` |
| Board | the game at feed size, full width |
| Footer | title, undo, restart, `?` (guide), heart (like), thumb-down (less like this), eye-off (block), NEXT |

- **The goal line is the tutorial.** The guide stays behind `?`. In the feed the rules page is
  never shown first.
- **Nudge.** If nothing valid has been played after 6 seconds on a game the player has never
  solved, the board pulses one cell or piece that has a legal move. Once per card.
- **Hint** fills or marks one deducible step. 3 a day free, unlimited with Plus.
- **Block** removes the game from this player's deal for good, with an undo snackbar.
  **Like** adds it to favourites and raises its weight.
  **Less like this** (thumb-down) lowers that game's weight and cools its family and style
  without hiding it permanently. It is mutually exclusive with Like, and it is reversible on
  the card. All learned dislikes and quick skips can be cleared via `Reset learned tuning` in
  Settings under Gameplay -> Deal preferences.
- **Gestures.** A vertical drag that starts on the header or footer deals. A drag that starts
  on the board belongs to the board. The pause-paging lock in PR #40 is a stopgap; a Deck game
  that needs it fails check 7 and gets fixed.

## The deal order

A pure function of (Deck, player history, seed). No network, no model. It is tested.

1. **Pool** = Deck, minus blocked games, minus Word cards with no content in the app language.
2. **Rhythm.** The baseline eight-card bar is `Think Word Think Snap Think Word Think Snap`.
   It is gently adapted when explicit preferences or strong learned signals favor a kind,
   never placing two Word or two Snap cards back-to-back. If a kind has no eligible card, Think
   fills the slot as the fallback.
3. **Spacing.** No game twice within 20 cards. No two games of the same family in a row
   (two loop puzzles, two anagram games).
4. **Weight** inside a kind, using the unified local preference model in
   `lib/data/deal_preferences.dart`, multiplied together:
   - direct per-game weight:
     - liked: x3
     - explicit dislike (`Less like this`): x0.2
     - solved without quick skips or dislike: x1.5, rising to x1.8 on repeat solves
     - quick skips under 5 seconds, each time: x0.5, floor x0.1 (persisted locally)
     - unseen: x2 for a player's first 100 cards, x1.2 after
   - bounded taste affinity from onboarding and Settings choices plus likes, solves,
     dislikes, blocks, and quick skips on other games in the same style: Logic, Words,
     Spatial, Numbers, Quick
   - bounded family affinity from signals on sibling games in the same family, excluding self
5. **Difficulty.** The player chooses `Gentle`, `Balanced`, or `Challenging` in onboarding or
   Settings. `Gentle` starts easy, steps up slowly to Medium, and caps at Medium in the feed
   (leaving Hard available in the Stack). `Balanced` and `Challenging` step through all
   available `GameLadder` tiers (`Easy` -> `Medium` -> `Hard`). The step is based on unassisted
   fast solves (`<= 120s`), brisk solves (`<= 75s`), cross-game solve experience, and
   quick-skip back-off guardrails. Daily Five keeps `fixedFeedSize` (the easiest feed tier) for
   everyone, and Stack picks keep their own remembered per-game tier.
6. **Never the same puzzle instance twice in 30 days** on one device (seed or pool-row memory).

Live preference changes (like, dislike, block, quick skip, or Settings retuning) re-order the
remaining un-dealt cards of the current pass without altering already-dealt cards or breaking
pass uniqueness or the 30-day seed no-repeat.

## The first session

The first ten cards are a fixed, hand-picked order: the easiest feed size of ten of the most
immediately readable Deck games, alternating kinds, starting with one that is solved in under
30 seconds. The shipped list lives in `lib/ui/features/feed/deal_order.dart`:
`water_sort`, `find_word`, `lights_out`, `color_match`, `sudoku` (4x4), `word_scramble`,
`game_2048`, `schulte_table`, `nonogram` (5x5), `word_ladder`. After card ten the normal deal
takes over. These ten cards remain the first playable cards: once tuned, they stay protected
as the first playable cards even if preferences or quick skips change during the first hand.

On a brand-new install, the first-run tuner card sits before Card 001. It is skippable by tap
or swipe and tunes the order and starting tier of these ten cards as well as the deal after
them. Returning players with existing history skip the tuner automatically. Anyone can retune
later in Settings under Gameplay -> Deal preferences.

## Daily Five

Five cards, the same for everyone on a given date, in a fixed order: Think, Word, Think, Snap,
Think. Drawn only from Deck games whose generator takes a seed; the seed is the date.

- Entry: a card at the top of the Stack and one chip in the Deal header. It is never forced.
- Finishing all five extends the streak. The streak counts days with a finished Daily Five and
  nothing else.
- Result: five times and a total. **Share** produces plain text, no link required:

  ```
  Puzzlestack 14 Nov
  Sudoku 0:41 · Find Word 3/6 · Hitori 1:12 · Schulte 0:19 · 2048 1:03
  Total 4:17
  ```

- Free players play today. Past days are Plus.
- Word cards in the Daily Five are dealt in English content only until another language has a
  curated pool; in other app languages the Word slot becomes a Think card.

## The Stack (Library)

- Six rooms, search, favourites, recents. A tile shows title and kind, nothing else.
- Opening a game from the Stack is a **pick**. It opens with a size and difficulty chooser
  that remembers the last choice per game.
- The first play of any game is free and is not counted as a pick.
- The gate decides and charges in one step, when the board opens. A damaged count leaves one pick
  for that day: it neither refills the allowance nor locks the player out.
- When picks run out the tile still opens, to the Plus sheet, with the game visible behind it.
  No lock icons on tiles.

## What the feed never does

Autoplay to the next card on a timer. Interstitials of any kind. A rating prompt mid-session
(ask once, after a finished Daily Five on day three or later). Sound on by default. A card
that needs landscape. A card that needs the keyboard before the player has chosen to type.
