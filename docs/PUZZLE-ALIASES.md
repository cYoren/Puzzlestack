# Puzzle aliases: one decision, many names

Status: current, checked 2026-12-27. Owner: name ambiguity. Machine copy:
`tool/puzzle_aliases.json`. Checker: `python3 tool/check_puzzle_alias.py "Light Up"`.
Tiers: CATALOG.md. Sources and licences: SOURCES.md. Bar: PUZZLE-BAR.md.

Coverage: all 213 visible games (103 Deck, 110 Library)
appear in this registry, plus known canon that is absent. Archived games are
in CATALOG.md with their twin keeper where one exists.

## The rule for agents

Check this file, or run the checker, before pitching, building, or calling any
puzzle new or original.

- `in_app`: the decision already exists under that id. Do not build it again
  under another name.
- `variant`: the family exists. State the exact rule delta and why it is a
  different decision, or do not build it.
- `absent`: known canon, not in the app. It may be ported, it is not original.
- Unknown: not proof of originality. Check CATALOG.md, then the twin gate in
  PUZZLE-BAR.md. A puzzle is original only if its decision is not here and is
  not a twin of a Deck game. Renaming a puzzle does not make it original.

Why this file exists: on 2026-12-26 Numberlink was pitched as a new puzzle.
It is already in the app as `pipes`. Pipes is Numberlink, and Tatham's Net
(rotate tiles to reconnect a network) is the one that is absent. SOURCES.md
listed five unported Tatham puzzles and missed Net for the same reason.

## Simon Tatham's Portable Puzzle Collection: all 40

36 in app as the same decision, 4 as a variant, none absent.
Mosaic and Tracks entered Library in Wave 1, Palisade in Wave 2, Black Box and Undead in Wave 3, 2026-12-27; Net in Wave 4 as Reconnect.

| Canonical | Status | In app as | Also called | Note |
| --- | --- | --- | --- | --- |
| Black Box | in_app | `black_box` (Black Box) | blackbox | Hidden balls, beams hit/reflect/exit. Library first, teaching gated. |
| Bridges | in_app | `bridges` (Bridges) | hashiwokakero, hashi, islands |  |
| Cube | in_app | `cube` (Cube) | rolling cube | Roll cube, swap bottom face colour, collect blue. |
| Dominosa | in_app | `dominosa` (Dominosa) | domino placement |  |
| Fifteen | in_app | `slide_puzzle` (Slide Puzzle) | 15 puzzle, fifteen puzzle, sliding tiles |  |
| Filling | variant | `fillomino` (Fillomino) | fillomino | Same region-size idea. Fillomino adds same-size regions never touch. Do not build Filling as new. |
| Flip | variant | `lights_out` (Lights Out) | lights out | Tatham Flip flips a chosen group shape, Lights Out flips cross. Same family, do not pitch as new. |
| Flood | in_app | `color_flood` (Color Flood) | flood it, flood-it, color flood |  |
| Galaxies | in_app | `galaxies` (Galaxies) | tentai show, spiral galaxies |  |
| Guess | variant | `word_mastermind` (Word Mastermind) | mastermind, code breaker, guess the code | Colour-code Guess is not in app, word version is. A colour version is a mode, not a new puzzle. |
| Inertia | in_app | `inertia` (Inertia) | sliding ball, ice slide |  |
| Keen | in_app | `kenken` (KenKen) | kenken, mathdoku, calcudoku | KenKen is a brand name in some markets, check naming. |
| Light Up | in_app | `akari` (Akari) | akari, lightup |  |
| Loopy | in_app | `slitherlink` (Slitherlink) | slitherlink, fences, loop the loop |  |
| Magnets | in_app | `magnets` (Magnets) | magneti, magnetic |  |
| Map | in_app | `map` (Four Colours) | map colouring, map coloring, four colours, four colors |  |
| Mines | in_app | `minesweeper` (Minesweeper) | minesweeper |  |
| Mosaic | in_app | `mosaic` | mosaic | Clue counts black cells in 3x3 block. |
| Net | in_app | `reconnect` (Reconnect) | netwalk, rotate pipes, plumber, pipe rotation | Rotate tiles to reconnect network. Ships as Reconnect. Pipes in app is NOT this, see Numberlink. |
| Netslide | in_app | `netslide` (Netslide) | net slide | Slide rows/columns to reconnect network. |
| Palisade | in_app | `palisade` (Palisade) | palisade | Divide into equal areas, clue counts border edges. |
| Pattern | in_app | `nonogram` (Nonogram) | nonogram, picross, griddlers, paint by numbers, hanjie |  |
| Pearl | in_app | `masyu` (Masyu Loop) | masyu, pearl |  |
| Pegs | in_app | `pegs` (Pegs) | peg solitaire |  |
| Range | in_app | `kurodoko` (Kurodoko) | kurodoko, kuromasu | Engine header already says this. Range = Kurodoko = Kuromasu. Cave (`cave`) is a Library variant: walls may touch and must reach the edge. |
| Rectangles | in_app | `shikaku` (Shikaku) | shikaku, divide by boxes |  |
| Same Game | in_app | `same_game` (Same Game) | clickomania, samegame |  |
| Signpost | in_app | `signpost` (Signpost) | sign post |  |
| Singles | in_app | `hitori` (Hitori) | hitori |  |
| Sixteen | variant | `netslide` (Netslide) | sixteen puzzle, row slide ordering | Slide whole rows to order tiles. Family in app via Netslide/Slide Puzzle, exact form absent. |
| Slant | in_app | `gokigen_naname` (Gokigen Naname) | gokigen naname, slant |  |
| Solo | in_app | `sudoku` (Sudoku) | sudoku, number place |  |
| Tents | in_app | `tents_and_trees` (Tents & Trees) | tents and trees, tents |  |
| Towers | in_app | `skyscrapers` (Skyscrapers) | skyscrapers, towers |  |
| Tracks | in_app | `tracks` | tracks, railway track, train tracks | One track A to B, row/column counts. |
| Twiddle | in_app | `twiddle` (Twiddle) | twiddle | Rotate 2x2 blocks to order. |
| Undead | in_app | `undead` (Undead) | undead, haunted mirror maze, ghosts vampires zombies | Mirrors, ghosts/vampires/zombies visibility counts. Library first, teaching gated. |
| Unequal | in_app | `futoshiki` (Futoshiki) | futoshiki, hutosiki, unequal |  |
| Unruly | in_app | `binary_puzzle` (Binary Puzzle) | binairo, takuzu, binary puzzle, unruly |  |
| Untangle | in_app | `tangle_fix` (Tangle Fix) | untangle, planarity |  |

## Unreleased Tatham-framework puzzles (x-sheep/puzzles-unreleased)

| Canonical | Status | In app as | Also called | Note |
| --- | --- | --- | --- | --- |
| ABCD | in_app | `abcd` (Four Letters) | abcd, abc kombi, four letters |  |
| Ascent | in_app | `ascent` (Number Path) | hidato, number path, ascent |  |
| Boats | in_app | `boats` (Boats) | battleships solitaire, solitaire battleships, bimaru |  |
| Bricks | in_app | `bricks` (Bricks) | tawamurenga | Hex lattice shading. |
| Clusters | in_app | `clusters` (Clusters) | clusters |  |
| Crossing | in_app | `crossing` (Number Crossing) | number crossing, cross sums placement |  |
| Mathrax | in_app | `mathrax` (Mathrax) | mathrax |  |
| Rome | in_app | `rome` (Rome) | rome, arrow paths |  |
| Salad | in_app | `salad` (Salad) | salad, abc end view variant | Border first-letter clues with holes. |
| Seismic | in_app | `seismic` (Ripple Effect) | ripple effect, seismic |  |
| Spokes | in_app | `spokes` (Spokes) | spokes | Hubs, sockets as givens, degree numbers, one network. |
| Sticks | in_app | `stick_counts` (Stick Counts) | sticks, tatebo-yokobo | White number is stick length, black number counts stick ends pointing in. Library first, teaching gated. |
| Subsets | in_app | `subsets` (Subsets) | subsets, subset link | All 16 subsets once, horseshoe iff comparable, no sign means incomparable. |

## Nikoli, classic and brand names

Brand names stay out of app titles: use the app name in the third column.

| Canonical | Status | In app as | Also called | Note |
| --- | --- | --- | --- | --- |
| Numberlink | in_app | `pipes` (Pipes) | flow, flow free, connect the pairs, numberlink, pipes | Pipes in app IS Numberlink. This was pitched as new on 2026-12-26 in error. |
| Queens | in_app | `crown` (Crowns) | star battle, queens, linkedin queens, crowns | One per row/column/region, none touching. |
| Heyawake | in_app | `heyawake` (Heyawake) | heyawake |  |
| Kakuro | in_app | `kakuro` (Kakuro) | cross sums, kakuro |  |
| Norinori | in_app | `norinori` (Norinori) | norinori |  |
| Nurikabe | in_app | `nurikabe` (Nurikabe) | nurikabe, islands in the stream |  |
| Tapa | in_app | `tapa` (Tapa) | tapa |  |
| Yajilin | in_app | `yajilin` (Yajilin) | yajilin |  |
| Kakurasu | in_app | `kakurasu_sums` (Kakurasu Sums) | kakurasu | Library, 320dp overflow. |
| Tenner Grid | in_app | `tenner_grid` (Tenner Grid) | tenner, from 1 to 10 | Library. |
| Rush Hour | in_app | `block_escape` (Block Escape) | unblock me, sliding car, block escape, rush hour | Brand name, app name is Block Escape. |
| Klotski | in_app | `klotski` (Klotski Escape) | klotski | Twin family of Block Escape, different piece shapes. |
| Water Sort | in_app | `water_sort` (Water Sort) | ball sort, tube sort |  |
| 2048 | in_app | `game_2048` (2048) | 2048, threes family | Fibonacci Merge is the Threes-family variant in app. |
| Wordle | in_app | `find_word` (Find Word) | wordle, find word, guess the word | Brand name, app name is Find Word. |
| Spelling Bee | in_app | `word_wheel` (Word Wheel) | spelling bee, text twist, word wheel, hive | Brand name, app name is Word Wheel. |
| Cryptoquote | in_app | `cryptogram` (Cryptogram) | cryptogram, cryptoquote, substitution cipher |  |
| Simon | in_app | `simon_sequence` (Sequence) | simon says, sequence memory |  |
| Einstein Riddle | in_app | `einstein_riddle` (House Logic) | zebra puzzle, einstein riddle, house logic |  |
| Aquarium | in_app | `aquarium` | aquarium, water tanks | Tanks, water level, row/column counts. |
| Suguru | in_app | `suguru` | suguru, tectonic | Regions 1..size, equal digits never touch incl diagonal. |
| Yin-Yang | in_app | `yin_yang` (Yin-Yang) | yin yang, yin-yang | Both colours connected, no 2x2 monochrome. |
| LITS | in_app | `lits` (LITS) | lits | Shade one L, I, T or S tetromino per region, connected, no 2x2, same shapes never touch side by side. Library. |
| Shakashaka | in_app | `shakashaka` (Shakashaka) | shakashaka | Place triangles, white regions rectangular. Library. |
| Aqre | in_app | `aqre` (Aqre) | aqre | One connected shaded group, region counts, no four in a row of either colour. Eric Fox, 2020. Library. |
| Country Road | in_app | `country_road` (Country Road) | country road | Loop through regions, counts per region. |
| Castle Wall | in_app | `castle_wall` (Castle Wall) | castle wall | Loop, clues inside/outside. |
| Cave | variant | `cave` (Cave) | cave, bag, corral | Variant of Kurodoko (`kurodoko`), Library only. Same sightline count including the clue cell, but walls may touch and every wall group must reach the edge, unlike Kurodoko; no 2x2 checkerboard. |
| Chocona | in_app | `chocona` (Chocona) | chocona | Shade rectangles, region counts shaded cells. |
| Creek | in_app | `creek` (Creek) | creek | Corner clues count touching black cells. White connects, black is free, 2x2 black allowed. Not Nurikabe. Library. |
| Stitches | in_app | `stitches` (Stitches) | stitches | Join touching regions with one stitch each. |
| Tetravex | in_app | `edge_match` (Edge Match) | tetravex, edge matching tiles, edge match | Shipped as Edge Match. |
| Atomix | in_app | `molecule_slide` (Molecule Slide) | atomix, katomic | Slide atoms to form molecule. Ships as Molecule Slide. |
| Hexalate | in_app | `hex_match` (Hex Match) | hexalate, hex match, hex_match | Rotate-only hex tiles, touching sides match. Ships as Hex Match. |
| Sokoban | in_app | `push_boxes` (Push Boxes) | sokoban, push boxes, boxoban | Push boxes onto targets. Ships as Push Boxes. |
| Witness Line Panels | in_app | `line_panel` (Line Panel) | line panels, witness panels | One line separates black and white squares. Ships as Line Panel, own look. |
| ARC Rule Grids | in_app | `rule_grids` (Rule Grids) | arc, rule grids, arc-agi, rule_grids | Curated before-and-after grid tasks. Descriptive name in app, Library only. |
| Linjat | in_app | `linjat` | linjat | Cover dots with lines of given length. |
| Chess Mate in One | in_app | `mate_in_one` (Mate in One) | mate in one, chess puzzle, lichess puzzle, chess mate, mate in 1 | White to move, one mating move. Library only. |

## Every other visible game

Generic, lab, worksheet and quiz names, plus app games with no Tatham, Nikoli
or brand alias found in the 2026-12-26 audit. "No alias found" is not proof
of originality. It means the name is not the ambiguity, the decision still
has to pass the twin gate.

| Canonical | Status | In app as | Also called | Note |
| --- | --- | --- | --- | --- |
| Affix Factory | in_app | `affix_factory` (Affix Factory) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Algebraic Balance | in_app | `algebraic_balance` (Algebraic Balance) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Anagram Definition | in_app | `anagram_definition` (Anagram Definition) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Angle Finder | in_app | `angle_finder` (Angle Finder) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Area & Perimeter | in_app | `area_perimeter_match` (Area & Perimeter) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Chain Calc | in_app | `arithmetic_chain` (Chain Calc) | chain calc, running total | Also known as: chain calc, running total. |
| Balance Scale | in_app | `balance_scale` (Balance Scale) | balance scale equation | Also known as: balance scale equation. |
| Base Shift | in_app | `base_shift` (Base Shift) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Binary Speed | in_app | `binary_code` (Binary Speed) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Block Count 3D | in_app | `block_count_3d` (Block Count 3D) | count the cubes, hidden blocks | Also known as: count the cubes, hidden blocks. |
| Block Stacking | in_app | `block_stacking_physics` (Block Stacking) | physics stacking | Also known as: physics stacking. |
| Calculation Sprint | in_app | `calculation_sprint` (Calculation Sprint) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Category Fluency | in_app | `category_fluency` (Category Fluency) | verbal fluency, category fluency task | Also known as: verbal fluency, category fluency task. |
| Chain Reaction | in_app | `chain_reaction` (Chain Reaction) | word chain, word association chain | Also known as: word chain, word association chain. |
| Change Blindness | in_app | `change_blindness` (Change Blindness) | change blindness task, spot the change | Also known as: change blindness task, spot the change. |
| Classic Maze | in_app | `classic_maze` (Classic Maze) | maze | Also known as: maze. |
| Cognate Catch | in_app | `cognate_catch` (Cognate Catch) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Collatz Path | in_app | `collatz` (Collatz Path) | collatz, 3n plus 1, hailstone numbers | Also known as: collatz, 3n plus 1, hailstone numbers. |
| Colour Match | in_app | `color_match` (Colour Match) | colour matching sliders | Also known as: colour matching sliders. |
| Common Denominator | in_app | `common_denominator` (Common Denominator) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Compass Maze | in_app | `compass_maze` (Compass Maze) | rotating compass maze | Also known as: rotating compass maze. |
| Compound Connect | in_app | `compound_connect` (Compound Connect) | compound words | Also known as: compound words. |
| Context Clues | in_app | `context_clues` (Context Clues) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Conundrum | in_app | `conundrum_anagram` (Conundrum) | countdown conundrum, nine letter anagram | Also known as: countdown conundrum, nine letter anagram. |
| Countdown Math | in_app | `countdown_math` (Countdown Math) | countdown numbers game, numbers game, target number | Also known as: countdown numbers game, numbers game, target number. |
| Cross-Section Slice | in_app | `cross_section_slice` (Cross-Section Slice) | cross section | Also known as: cross section. |
| Crossword | in_app | `crossword` (Crossword) |  | No Tatham/Nikoli/brand alias found in 2026-12-26 audit. Not proof of originality, twin gate still applies. |
| Crypto-Arithmetic | in_app | `crypto_arithmetic` (Crypto-Arithmetic) | alphametic, cryptarithm | Also known as: alphametic, cryptarithm. |
| Cube Net Fold | in_app | `cube_net_fold` (Cube Net Fold) | cube net, net folding | Also known as: cube net, net folding. |
| Definition Dash | in_app | `definition_dash` (Definition Dash) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Digit Swap Equations | in_app | `digit_swap_eq` (Digit Swap Equations) | digit swap | Also known as: digit swap. |
| Divisibility Dash | in_app | `divisibility_dash` (Divisibility Dash) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Etymology Origin | in_app | `etymology_origin` (Etymology Origin) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Exponent Tower | in_app | `exponent_tower` (Exponent Tower) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Factor Finder | in_app | `factor_finder` (Factor Finder) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Fibonacci Merge | in_app | `fibonacci_merge` (Fibonacci Merge) | threes variant, fibonacci 2048 | Also known as: threes variant, fibonacci 2048. |
| Fraction Match | in_app | `fraction_match` (Fraction Match) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Fractional Pizza | in_app | `fractional_pizza` (Fractional Pizza) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Gear Rotation | in_app | `gear_rotation` (Gear Rotation) | gear train | Also known as: gear train. |
| Grammar Police | in_app | `grammar_police` (Grammar Police) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Homophone Hunt | in_app | `homophone_hunt` (Homophone Hunt) | homophones | Also known as: homophones. |
| Hue Sort | in_app | `hue_sort` (Hue Sort) | i love hue, gradient sort, colour gradient | Also known as: i love hue, gradient sort, colour gradient. |
| Inequality Dash | in_app | `inequality_dash` (Inequality Dash) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Interlock Puzzle | in_app | `interlock_puzzle` (Interlock Puzzle) | interlocking blocks, burr puzzle family | Also known as: interlocking blocks, burr puzzle family. |
| Laser Link | in_app | `laser_link` (Laser Link) | laser mirrors, mirror laser | Also known as: laser mirrors, mirror laser. |
| Letter Bridge | in_app | `letter_bridge` (Letter Bridge) | missing letter bridge | Also known as: missing letter bridge. |
| Letter Swapper | in_app | `letter_grid_swapper` (Letter Swapper) | letter swap grid | Also known as: letter swap grid. |
| Lighthouses | in_app | `lighthouses` (Lighthouses) | lighthouse boats | Also known as: lighthouse boats. |
| Lock Pattern | in_app | `lock_pattern` (Lock Pattern) | android pattern lock, pattern lock deduction | Also known as: android pattern lock, pattern lock deduction. |
| Logical Syllogisms | in_app | `logical_syllogisms` (Logical Syllogisms) | syllogisms, knights and knaves family | Also known as: syllogisms, knights and knaves family. |
| Magic Square | in_app | `magic_squares` (Magic Square) | magic square | Also known as: magic square. |
| Math Guess | in_app | `math_guess` (Math Guess) | higher lower, guess the number | Also known as: higher lower, guess the number. |
| Math Maze | in_app | `math_maze` (Math Maze) | arithmetic maze | Also known as: arithmetic maze. |
| Math Path | in_app | `math_path` (Math Path) | target sum path | Also known as: target sum path. |
| Raven Matrices | in_app | `matrix_reasoning` (Matrix Reasoning) | raven, matrix reasoning, iq matrix | Also known as: raven, matrix reasoning, iq matrix. |
| 3D Maze Nav | in_app | `maze_nav_3d` (3D Maze Nav) | 3d maze | Also known as: 3d maze. |
| Mental Abacus | in_app | `mental_abacus` (Mental Abacus) | soroban, abacus mental math | Also known as: soroban, abacus mental math. |
| Mental Calendar | in_app | `mental_calendar` (Mental Calendar) | day of week calculation, doomsday algorithm | Also known as: day of week calculation, doomsday algorithm. |
| Mental Mapping | in_app | `mental_mapping` (Mental Mapping) | route following | Also known as: route following. |
| Mental Rotation | in_app | `mental_rotation` (Mental Rotation) | shepard metzler, mental rotation task | Also known as: shepard metzler, mental rotation task. |
| Mirror Image | in_app | `mirror_image` (Mirror Image) | mirror reflection | Also known as: mirror reflection. |
| Mirror Maze | in_app | `mirror_maze` (Mirror Maze) | laser mirror maze | Also known as: laser mirror maze. |
| Mirror Tracing | in_app | `mirror_tracing` (Mirror Tracing) | mirror drawing task | Also known as: mirror drawing task. |
| Operator Mix | in_app | `missing_operator` (Operator Mix) | missing operators, operator mix | Also known as: missing operators, operator mix. |
| Missing Vowels | in_app | `missing_vowels` (Missing Vowels) | vowel reconstruction, disemvoweled words | Also known as: vowel reconstruction, disemvoweled words. |
| Modulo Clock | in_app | `modulo_clock` (Modulo Clock) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Negative Space | in_app | `negative_space_detection` (Negative Space) | negative space | Also known as: negative space. |
| Number Bonds | in_app | `number_bonds` (Number Bonds) | number bonds | Also known as: number bonds. |
| Numerical Estimation | in_app | `numerical_estimation` (Numerical Estimation) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| One-Letter Shift | in_app | `one_letter_shift` (One-Letter Shift) | one letter change, word ladder step | Also known as: one letter change, word ladder step. |
| Oxymoron Hunt | in_app | `oxymoron_hunt` (Oxymoron Hunt) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Palindrome Builder | in_app | `palindrome_builder` (Palindrome Builder) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Pangram Sprint | in_app | `pangram_sprint` (Pangram Sprint) | pangram | Also known as: pangram. |
| Paper Folding | in_app | `paper_folding` (Paper Folding) | paper punch folding, hole punch folding | Also known as: paper punch folding, hole punch folding. |
| Path Finder | in_app | `path_finder` (Path Finder) | hidden path | Also known as: hidden path. |
| Path Intersect | in_app | `path_intersect` (Path Intersect) | non crossing paths, route without crossing | Also known as: non crossing paths, route without crossing. |
| Percentage Peak | in_app | `percentage_peak` (Percentage Peak) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Perspective Shift | in_app | `perspective_shift_view` (Perspective Shift) | perspective shift | Also known as: perspective shift. |
| Perspective Taking | in_app | `perspective_taking` (Perspective Taking) | perspective taking task | Also known as: perspective taking task. |
| Phonetic Guess | in_app | `phonetic_guess` (Phonetic Guess) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Polyomino | in_app | `polyomino_tiling` (Polyomino) | pentomino, polyomino packing | Also known as: pentomino, polyomino packing. |
| Portmanteau Split | in_app | `portmanteau_split` (Portmanteau Split) | portmanteau | Also known as: portmanteau. |
| Prime Factor Trees | in_app | `prime_factor_trees` (Prime Factor Trees) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Prime Hunter | in_app | `prime_hunter` (Prime Hunter) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Quick Math | in_app | `quick_math` (Quick Math) | arithmetic sprint | Also known as: arithmetic sprint. |
| Rhyme Master | in_app | `rhyme_master` (Rhyme Master) | rhyming words | Also known as: rhyming words. |
| Roman Arithmetic | in_app | `roman_arithmetic` (Roman Arithmetic) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Rotating Maze | in_app | `rotating_maze` (Rotating Maze) | tilt maze, gravity maze | Also known as: tilt maze, gravity maze. |
| Schulte Table | in_app | `schulte_table` (Schulte Table) | schulte table, number hunt | Also known as: schulte table, number hunt. |
| Semantic Link | in_app | `semantic_link` (Semantic Link) | connecting word, only connect link | Also known as: connecting word, only connect link. |
| Sentence Unscramble | in_app | `sentence_unscramble` (Sentence Unscramble) | sentence scramble | Also known as: sentence scramble. |
| Sequence Sleuth | in_app | `sequence_sleuth` (Sequence Sleuth) | number sequence, missing number sequence | Also known as: number sequence, missing number sequence. |
| Venn Sets | in_app | `set_theory_venn` (Venn Sets) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Shadow Pivot | in_app | `shadow_pivot` (Shadow Pivot) | shadow matching 3d | Also known as: shadow matching 3d. |
| Shell Game | in_app | `shell_game` (Shell Game) | cups and ball, thimble rig | Also known as: cups and ball, thimble rig. |
| Silent Letter Search | in_app | `silent_letter_search` (Silent Letter Search) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Silhouette Match | in_app | `silhouette_match` (Silhouette Match) | silhouette matching | Also known as: silhouette matching. |
| Spelling Sprint | in_app | `spelling_sprint` (Spelling Sprint) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Spoonerism Solver | in_app | `spoonerism_solver` (Spoonerism Solver) | spoonerisms | Also known as: spoonerisms. |
| Sum Pyramid | in_app | `sum_pyramid` (Sum Pyramid) | number pyramid, addition pyramid | Also known as: number pyramid, addition pyramid. |
| Sum Snake | in_app | `sum_snake` (Sum Snake) | target sum snake | Also known as: target sum snake. |
| Syllable Stack | in_app | `syllable_stack` (Syllable Stack) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Symbol Logic | in_app | `symbol_logic` (Symbol Logic) | symbol algebra, picture equations | Also known as: symbol algebra, picture equations. |
| Symmetry | in_app | `symmetry` (Symmetry) | mirror symmetry completion | Also known as: mirror symmetry completion. |
| Tangram Puzzle | in_app | `tangram` (Tangram Puzzle) | tangram | Also known as: tangram. |
| Target 10 | in_app | `target_10` (Target 10) | make ten, make 10 | Also known as: make ten, make 10. |
| Topology | in_app | `topology` (Topology) | homeomorphism, topology equivalence | Also known as: homeomorphism, topology equivalence. |
| Tower of London | in_app | `tower_of_london` (Tower of London) | tower of london task, tower of hanoi family | Also known as: tower of london task, tower of hanoi family. |
| Trace Path | in_app | `trace_path` (Trace Path) | path tracing | Also known as: path tracing. |
| Triplets Trio | in_app | `triplets_logic` (Triplets Trio) | triplets trio | Also known as: triplets trio. |
| Typoglycemia Decoder | in_app | `typoglycemia_decoder` (Typoglycemia Decoder) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |
| Unit Converter | in_app | `unit_converter_pro` (Unit Converter) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Venn Numbers | in_app | `venn_numbers` (Venn Numbers) |  | Generic school drill name, no canon puzzle alias found in 2026-12-26 audit. Worksheet origin. |
| Verbal Analogies | in_app | `verbal_analogies` (Verbal Analogies) | word analogies, miller analogies | Also known as: word analogies, miller analogies. |
| Visual Search | in_app | `visual_search` (Visual Search) | visual search task | Also known as: visual search task. |
| Wisconsin Card Sorting | in_app | `wisconsin_card_sorting` (Rule Finder) | rule finder, wisconsin card sorting, wcst | Also known as: rule finder, wisconsin card sorting, wcst. |
| Word Connections | in_app | `word_grid_connection` (Word Connections) | connections, nyt connections, word connections, grouping words | Also known as: connections, nyt connections, word connections, grouping words. |
| Word Ladder | in_app | `word_ladder` (Word Ladder) | word ladder, doublets | Also known as: word ladder, doublets. |
| Word Scramble | in_app | `word_scramble` (Word Scramble) | anagram scramble, unscramble | Also known as: anagram scramble, unscramble. |
| Word Search | in_app | `word_search` (Word Search) | word search, word find | Also known as: word search, word find. |
| Word Snake | in_app | `word_snake_trail` (Word Snake) | word snake, boggle snake | Also known as: word snake, boggle snake. |
| Word Surge | in_app | `word_surge` (Word Surge) |  | Generic word/knowledge quiz name, no canon puzzle alias found in 2026-12-26 audit. Quiz origin. |

## Keeping this current

A PR that adds a game adds its row here and in `tool/puzzle_aliases.json` in
the same PR, with every name the puzzle is known by. A PR that renames a game
updates the app title here. If a name is not here, that is a bug in this file,
fix it in the PR that found it. `test/content/puzzle_aliases_test.dart`
fails if a visible game is missing from the registry.
