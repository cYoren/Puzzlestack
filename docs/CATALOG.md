# The catalog: a verdict for every game

Status: current, classified 2026-12-24. Owner: tier verdict for every registry id. The registry code is the truth for which ids exist; this file owns the verdict per id. Counts elsewhere are snapshots and point here. Index: README.md in this folder.

All 352 registry ids, each in exactly one list. Tiers and the checks behind them:
[PUZZLE-BAR.md](PUZZLE-BAR.md).

**A pass, first made on 2026-11-14, extended on 2026-11-15 and on 2026-11-16, made from ids,
subtitles and the two audits, not from
playing each game.** Nothing here is final until its room's triage job
(`triage-<room>` in [ROADMAP.md](../ROADMAP.md)) has played the game and confirmed or moved it.
The half of that job a machine can do is written per room: [docs/TRIAGE-LOGIC.md](TRIAGE-LOGIC.md),
[TRIAGE-MATH.md](TRIAGE-MATH.md), [TRIAGE-MEMORY.md](TRIAGE-MEMORY.md),
[TRIAGE-ATTENTION.md](TRIAGE-ATTENTION.md), [TRIAGE-WORD.md](TRIAGE-WORD.md),
[TRIAGE-SPATIAL.md](TRIAGE-SPATIAL.md). They list what each generator, test, guide and title owes;
they do not move a game. A game leaves the Archive if play shows a real decision in it. A game
leaves Deck if it fails any of the ten checks.

The 2026-11-16 pass is `lab-hide`: a `lab` game stays in the Deck only if it can be played as a
game from the screen alone, can be won or lost, and is worth playing again. Six pass;
every other `lab` game is archived, whichever tier it was in. The 320dp Deal audit on
2026-11-27 moved twelve cards with remaining Deal layout failures to Library. The table
reflects the current tiers.

| | Deck | Library | Archive: twin | Archive: other | Total |
| --- | --- | --- | --- | --- | --- |
| Logic | 41 | 50 | 1 | 0 | 92 |
| Math | 16 | 28 | 10 | 9 | 63 |
| Memory | 1 | 0 | 0 | 53 | 54 |
| Attention | 4 | 1 | 2 | 47 | 54 |
| Word | 22 | 19 | 8 | 2 | 51 |
| Spatial | 19 | 12 | 6 | 1 | 38 |
| **All** | **103** | **110** | **27** | **112** | **352** |

Visible in the app after this pass: **213**. The other 139 are archived: hidden, tagged, still in
the repo. The store copy takes its number from the visible registry, never from this file.

## Format

Each room has four blocks. Ids are separated by spaces.

- `deck` is dealt in the feed once verified.
- `library` stays in its room only.
- `merge` lines read `keeper <- absorbed absorbed`. The keeper gains the absorbed game as a
  mode only if it plays differently; either way the absorbed game is then archived with reason `twin`. The keeper
  is also listed under `deck` or `library`.
- `archive` is hidden from the app and kept in the repo, reason `no-game` unless a note says
  otherwise.

**Origin tags** (see PUZZLE-BAR.md) by default: every Memory and Attention game is `lab`; Math
`library` and `archive` games are `worksheet`; Word `library` games are `quiz`; everything else
is `puzzle`. Notes list the exceptions. Triage corrects the tag along with the tier.

When triage moves an id, add one line under the room's **Notes** saying why.

**The code copy.** `lib/data/game_profiles.dart` is generated from this file by
`tool/gen_game_profiles.py` and is what the app reads (tier, kind, origin, family, archive
reason). Edit this document, run the script, commit both. `test/content/game_profiles_test.dart`
parses this file again and fails if the two disagree, so a verdict cannot live here and not in
the app.

Names: a game may be known by a Tatham, Nikoli or brand name that is not its
id or title. [PUZZLE-ALIASES.md](PUZZLE-ALIASES.md) maps every such name to
its id for all 213 visible games, and `tool/check_puzzle_alias.py` answers in
one command. Check it before adding a game, so a twin is not built under a
second name.

## Logic (92)

The strongest room and the core of the Deck. Nearly all are unique-solution puzzles from the
Tatham and Nikoli canon.

```deck
akari binary_puzzle block_escape bridges color_flood crown cube dominosa fillomino futoshiki
galaxies gokigen_naname heyawake hitori inertia kakuro kurodoko lighthouses
lights_out magnets map masyu netslide nonogram norinori nurikabe pegs pipes
same_game shikaku signpost skyscrapers slitherlink sudoku tangle_fix tapa
tents_and_trees tower_of_london twiddle water_sort yajilin
```

```library
abcd aqre aquarium ascent black_box boats bricks castle_wall cave chocona clusters country_road
creek crossing edge_match einstein_riddle hex_match kakurasu_sums line_panel linjat lits
lock_pattern logical_syllogisms mate_in_one mathrax matrix_reasoning minesweeper molecule_slide
mosaic palisade path_finder push_boxes reconnect rome rule_grids salad seismic shakashaka
spokes stick_counts stitches subsets suguru symbol_logic tenner_grid tracks triplets_logic
undead wisconsin_card_sorting yin_yang
```

```merge
sudoku <- alphabet_sudoku
```

```archive
```

Notes
- Wave 1 existing puzzles (2026-12-27): `aquarium`, `mosaic`, `tracks`, `suguru`, `linjat` enter Library, stress-tested in the puzzle shed, Deck promotion after cold plays. Existing canon, not original.
- Wave 2 existing puzzles (2026-12-27): `palisade`, `yin_yang`, `edge_match`, `castle_wall`, `stitches` enter Library, stress-tested in the puzzle shed, Deck promotion after cold plays. Existing canon, not original. Edge Match is Tetravex under a descriptive name.
- Wave 3 existing puzzles (2026-12-27): `black_box`, `undead`, `creek`, `aqre`, `lits`,
  `shakashaka`, `stick_counts` enter Library, stress-tested in the puzzle shed, Deck
  promotion after cold plays and teaching gates. Existing canon, not original.
- Wave 4 Library-first existing puzzles (2026-12-27): `reconnect`, `country_road`,
  `spokes`, `push_boxes`, `molecule_slide`, `line_panel`, `chocona` enter Library,
  stress-tested in the puzzle shed, Deck promotion after cold plays. Existing canon,
  not original. Descriptive names where the canon name is a product.
- Wave 5 Library-only existing puzzles (2026-12-28): `cave`, `subsets`, `hex_match`,
  `mate_in_one`, `rule_grids` enter Library, stress-tested in the puzzle shed, Deck
  unchanged, no Deck promotion without cold plays. Existing canon, not original,
  descriptive names where the canon name is a product. Cave is a labelled variant of
  `kurodoko`: same sightline count including the clue cell, but walls may touch and
  every wall group must reach the edge, unlike Kurodoko; no 2x2 checkerboard.
  Hex Match is Hexalate rotate-only. Rule Grids is a finite curated shelf of 24
  authored tasks, descriptive name only. Mate in One needs chess movement, so it
  stays Library. Subsets is fixed 4x4, horseshoe iff comparable.
- `kakurasu_sums`, `minesweeper`, and `tenner_grid` moved to Library after the 320dp Deal audit
  found overflows inside the card frame.
- **`crossing` (2026-11-16):** Library. Lay every number in the list into the skeleton once, across
  or down, and make the crossings agree. The skeleton is part of the puzzle and the source's walls
  are kept: on a bare grid any placement can slide into empty space, so no list would have exactly
  one filling. Modelled on the numbers rather than the cells (per number the runs it can still take,
  plus a digit domain per cell shared by every run through it), proved in Dart: exactly one filling,
  reachable with the player rules (level <= 2), about a millisecond per board. Rules in
  `lib/ui/features/games/crossing/crossing_puzzle.dart`.
- **`rome` (2026-11-16):** Library. One arrow per cell, no repeated arrow inside an outlined area,
  and every chain of arrows must arrive at a circled goal without looping. Generated and proved in
  Dart: a random in-grid arrow field, areas grown by flood fill, one goal per cycle, printed arrows
  stripped only while rules 1-3 still finish the board with exactly one answer. About half the board
  ships printed, which is the honest price of "never a board that needs a guess". Rules in
  `lib/ui/features/games/rome/rome_puzzle.dart`.
- **`bricks` (2026-11-16):** Library. Tawamurenga on a hexagonal lattice: every shaded cell stands
  on a shaded cell below it, no three in a horizontal run, a number counts shaded neighbours. The
  lattice, including the C's corner cut and its six-neighbour table, is in
  `lib/ui/features/games/bricks/bricks_puzzle.dart`; the board paints real hexagons in its own
  painter rather than slanting a square grid. Generated and proved in Dart (level <= 2).
- **`salad` (2026-11-15):** Library. A Latin square with holes: each letter once per row and
  column, and each border clue is the first letter you meet looking in, skipping holes. Generated
  and proved in Dart (level <= 2): the answer is a random Latin square, the clues are read off it,
  and a clue is dropped only while the board still proves itself. The 7x7 ships A-E with two holes
  per line because A-F has an interior no border clue reaches (0 unique boards in 200 measured).
  Rules in `lib/ui/features/games/salad/salad_puzzle.dart`.
- **`mathrax` (2026-11-15):** Library. A Latin square whose clues sit on the corners between
  four cells; generated and proved in Dart (`rate`, level 2), every clue read off the answer, so
  an untrue clue cannot ship. Rules and reference in
  `lib/ui/features/games/mathrax/mathrax_puzzle.dart`.
- See [Logic triage](TRIAGE-LOGIC.md) for layout, fairness and rule-test evidence. The play pass
  is pending.
- `matrix_reasoning` and `einstein_riddle` are promotion candidates: both are real puzzles, the
  first needs a run of rounds, the second needs a 3-house feed size that reads without a wall
  of clues.
- `wisconsin_card_sorting` is a good hidden-rule game under a bad name. Rename "Rule Finder".
- `minesweeper` deals a board that is provably finishable by deduction (`minesweeper-no-guess`):
  the first tap is mine-free, and the deal is accepted only if reading the numbers finishes it.
- `nonogram` proves its deal before it is dealt (`nonogram-uniqueness`, #47): the generator
  retries up to 500 grids and throws rather than ship one with a second answer, and it also
  refuses a grid its own line solver cannot finish. Measured at 6x6: 3 of 400 deals are unique
  but need a guess, so about 1 deal in 130 has to be redrawn, and every deal that ships falls
  to deduction at level 1.

## Math (63)

Split between number puzzles (Deck) and school drills (Library or out). A drill becomes a
puzzle when the player chooses a route to the answer rather than recalling it.

```deck
arithmetic_chain crypto_arithmetic digit_swap_eq fibonacci_merge
game_2048 kenken math_guess math_maze math_path missing_operator number_bonds
quick_math sequence_sleuth sum_pyramid sum_snake target_10
```

```library
algebraic_balance angle_finder area_perimeter_match balance_scale base_shift binary_code
calculation_sprint collatz common_denominator countdown_math divisibility_dash exponent_tower
factor_finder fraction_match fractional_pizza inequality_dash magic_squares mental_abacus
mental_calendar modulo_clock numerical_estimation percentage_peak prime_factor_trees prime_hunter
roman_arithmetic set_theory_venn unit_converter_pro venn_numbers
```

```merge
countdown_math <- target_number
balance_scale <- binary_scale_balance
fraction_match <- fraction_matcher
modulo_clock <- modular_clock_arithmetic modulo_path
base_shift <- base_conversion_run
inequality_dash <- algebraic_inequality_solver inequality_balance_ops
prime_hunter <- prime_gap_hunt
percentage_peak <- percentage_shopping
```

```archive
binary_matrix_rank binomial_match graph_coordinate_plot matrix_multiplier
matrix_multiplier_match pythagorean_triple_builder radical_roots vector_dot_product
vektor_vector
```

Notes
- `balance_scale`, `countdown_math`, and `magic_squares` moved to Library after the
  320dp Deal audit found overflows inside the card frame. Their origin remains `puzzle`.
- See [Math triage](TRIAGE-MATH.md) for layout, fairness and rule-test evidence. The play pass
  is pending. Worksheet fairness is judged by playing.
- `quick_math` is the arithmetic sprint in the Deck. The other sprints are in Library.
- The Archive list is coursework (linear algebra, binomials, radicals). Nobody opens a puzzle
  feed to multiply matrices.

## Memory (54)

Mostly working-memory span tasks from the lab, many of them the same task with a different
stimulus. The Deck keeps the ones that are a game on sight.

```deck
simon_sequence
```

```library
```

```merge
```

```archive
action_sequence_recall associative_pairs card_counting_memory chimp_test corsi_backward_span
corsi_blocks continuous_paired_associate continuous_recognition counting_span delayed_match_sample
digit_span_reverse directions_recall distractor_matrix dnms dual_coding dual_task_memory
double_n_back event_timeline_memory face_name_association face_trait_association fact_binder
feature_matrix_recall grocery_list grid_displacement mandala_recall memory_matrix memory_palace
n_back narrative_recall object_displacement object_shuffle operation_span path_recall
pattern_sequence_draw pixel_mimic probe_digit_span reading_span relational_memory room_inspector
running_memory_span sequence_stack sopt source_monitoring spatial_cabinet_memory staircase_memory
sternberg_task story_builder symbol_digit_assoc symmetry_span temporal_order
visual_statistical_learning word_association_recall word_pair_associate_memory
```

Notes
- **`lab-hide` (2026-11-16):** the whole room but `simon_sequence` is archived. A span, n-back,
  recall or recognition test is a lab task, not a game: no decision, nothing to win or lose, and
  nobody replays it for fun. Reason `no-game`. No merge survives, because every keeper that
  absorbed a twin is itself archived; the absorbed ids are now archived in their own right.
- See [Memory triage](TRIAGE-MEMORY.md) for layout and rule-test evidence. Fairness is judged in
  the play pass, which is pending.
- Every Memory card is a Snap card. Every kept game needs a plain name: "Digit Span",
  "Match After a Pause", "Span".

## Attention (54)

Reaction and attention tasks. Good as Snap cards between puzzles, in small doses, with one game
per idea rather than five.

```deck
change_blindness color_match schulte_table visual_search
```

```library
shell_game
```

```merge
visual_search <- visual_search_conjunction conjunction_search
```

```archive
ab_reversal_oddball attentional_blink attentional_blink_probe blink_detector chalk_and_talk
choice_reaction_time color_maze_nav color_word_match_up counting_sheep d2_attention divided_attention
double_trouble dual_mirror dynamic_salience flanker_test focus_tunnel frequency_tap ghost_tap
go_no_go letter_cancellation multi_track_counter multiple_object_tracking navon_hierarchical
odd_even_flash odd_one_out orbit_tap peripheral_focus posner_spatial_cueing reflex_tap
reverse_stroop rhythm_master rule_switcher sdmt shape_shifter simon_command spatial_conflict
spotlight_track stop_signal stroop_number_size stroop_test subitizing_rush switch_task
symbolic_flanker temporal_order_judgment trail_making vigilance_task visual_crowding_acuity
```

Notes
- `shell_game` moved to Library after the 320dp Deal audit found an overflow inside the card frame.
- **`lab-hide` (2026-11-16):** only `change_blindness`, `color_match`, `schulte_table`,
  `shell_game` and `visual_search` stayed in the Deck in that pass. Stroop, flanker, cueing, vigilance,
  tracking, reaction and "watch and report" tasks are archived `no-game`: a player cannot win or
  lose them and would not choose them again. The 13 Deck ids and all 9 Library ids moved, and the
  merges whose keeper was archived went with them. `visual_search` keeps its two absorbed twins.
- See [Attention triage](TRIAGE-ATTENTION.md) for layout and rule-test evidence. Fairness is judged
  in the play pass, which is pending.
- `chalk_and_talk` was reframed because the app has no audio; a listening game without sound
  is not a game. Reason `broken-concept`; it returns if sound ships.
- `vigilance_task` is boring by design. That is the task.
- Plain names: "Colour Clash" (Stroop), "Number Hunt" (Schulte), "Connect in Order" (Trail
  Making), "Track the Dots", "Spot the Change".

## Word (51)

All content is English. A Word card is dealt only when the app language has content for it.
Answer lists are curated common words; guess validators may be wide.

```deck
chain_reaction compound_connect crossword cryptogram find_word
homophone_hunt letter_bridge letter_grid_swapper missing_vowels one_letter_shift
pangram_sprint portmanteau_split rhyme_master sentence_unscramble spoonerism_solver
verbal_analogies word_ladder word_mastermind word_scramble word_search
word_snake_trail word_wheel
```

```library
affix_factory anagram_definition category_fluency cognate_catch context_clues conundrum_anagram
definition_dash etymology_origin grammar_police oxymoron_hunt palindrome_builder phonetic_guess
semantic_link silent_letter_search spelling_sprint syllable_stack typoglycemia_decoder
word_grid_connection word_surge
```

```merge
word_ladder <- word_ladder_step
missing_vowels <- vowel_reconstruct consonant_reconstruct
semantic_link <- semantic_association semantic_distance
grammar_police <- grammar_sort
etymology_origin <- etymon_oddball
definition_dash <- vocabulary_builder
```

```archive
letter_frequency_scan typing_speed
```

Notes
- `conundrum_anagram` and `word_grid_connection` moved to Library after the 320dp Deal audit found
  overflows inside the card frame. Their origin remains `puzzle`.
- See [Word triage](TRIAGE-WORD.md) for layout, fairness and rule-test evidence. The play pass is
  pending. Quiz fairness is judged by playing.
- `find_word` and `word_mastermind` look like the same guess-the-word game. Triage decides
  whether one absorbs the other.
- `crossword` is Deck only as a 5x5 mini with a clue set written for it (`crossword-supply`).
- `word_wheel` is Deck only with hand-made wheels; the shipped dictionaries accept `AAA`.
- `typing_speed` measures typing. It is not a puzzle.

## Spatial (38)

A good room. Sliding, tiling and beam puzzles are Think cards; the rotation and folding
questions are runs.

```deck
block_count_3d classic_maze compass_maze cross_section_slice gear_rotation
hue_sort klotski laser_link mirror_image mirror_maze paper_folding
path_intersect perspective_taking polyomino_tiling silhouette_match slide_puzzle
symmetry tangram topology
```

```library
block_stacking_physics cube_net_fold interlock_puzzle maze_nav_3d mental_mapping mental_rotation
mirror_tracing negative_space_detection perspective_shift_view rotating_maze shadow_pivot trace_path
```

```merge
gear_rotation <- gear_train_direction
silhouette_match <- silhouette_match_ortho
cube_net_fold <- complex_folding_nets box_completion
mental_rotation <- wireframe_3d_rotation odd_rotation
```

```archive
vector_grid_alignment
```

Notes
- `cube_net_fold`, `mental_rotation`, and `rotating_maze` moved to Library after the 320dp Deal
  audit found overflows inside the card frame.
- See [Spatial triage](TRIAGE-SPATIAL.md) for layout, fairness and rule-test evidence. The play pass
  is pending. `mirror_maze` is proved finishable, allows multiple solutions and has 160 distinct
  deals on a 5x5 grid.
- `laser_link` and `mirror_maze` may be one puzzle. Triage decides.
- `mirror_tracing` and `trace_path` are motor tasks; Library unless play says otherwise.

## Rebuilds from the Archive

Archived games are material. These are the ones with a real puzzle inside; each is a rebuild
job after 1.1.0, and each comes back through the bar like a new game.

| Archived | Could become |
| --- | --- |
| `vektor_vector`, `vector_dot_product` | **Vector Golf**: a few arrows, reach the target point by choosing and scaling them. Already close to a puzzle |
| `binary_matrix_rank` | a Lights Out variant: toggle rows to clear the grid (the same XOR arithmetic, as a board) |
| `graph_coordinate_plot` | a coordinate hunt: deduce hidden points from distance clues |
| `pythagorean_triple_builder`, `radical_roots` | number-fit puzzles: place given lengths so every triangle closes |
| `matrix_multiplier*`, `binomial_match` | nothing found yet; stay archived |
| `navon_hierarchical` | a round type inside Colour Clash (big letter made of small letters) |
| `sternberg_task`, `sopt`, `dnms` and the span twins | round types inside one Memory run, so the run varies |
| `posner_spatial_cueing`, `vigilance_task`, `visual_crowding_acuity` | nothing; these measure, they do not play |
| `chalk_and_talk` | a listening game, once sound exists |
| `typing_speed` | a Word Snap card only if the text is itself a puzzle (type the sentence with its vowels missing) |

## What the Deck still lacks

New puzzles come from [SOURCES.md](SOURCES.md), which lists the open-source collections we may
port from and the order to take them in. Add a game only after the triage is done, and only
when it brings a puzzle idea the Deck does not have.
