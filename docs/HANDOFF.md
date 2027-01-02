# Handoff: read this first in a new session

**One page. REWRITE it at the end of each session; never append** (the log is `docs/STATUS_LOG.md`: grep it, never read it whole). Written 2027-01-01, after round **90**.

## Where things stand

- **Round 90: a sword is carried out in front like a fencer's; everybody's eyes one width** (`tools/art/eyes.py`); LinkedIn banners in `docs/logo/studio/`.
- **Round 93: the new look is in the shop and the workbench** (CLAUDE.md 93 has the rules and what was ruled out): big pictures on tiles, words only for the one you are on. Waiting: their eye on it in play, and on a phone.
- **NEXT, asked for (2027-01-02), once the morning's list is done: THE JOURNAL, sweeping changes** to its text, colours, type sizes and design: "way way way too hard to read anything because the writing is tiny on many pages and way too wordy on other pages. Quick clean and clear must be our visual design with options like with the codex for additional lore". Show a mock-up of a page or two first.
- **Round 94: the journal is MOCKED UP (third go), waiting for the owner's yes; the game's own journal is not changed yet.** Refused: (1) half a screen of navy wallpaper like the shop ("it should be its own thing... it should still feel like a book journal being used"); (2) a flat book with a grid of tiles ("too flat and rectangular"), and clean pages ("a little too sterile"). Wanted: over the paused game like a pause menu, the new font, big readable words, the colours of the mock, the map as if filled in by pencil or pen, no post-its, tabs at the top or bottom. Third go: leaves that BOW up from the spine (each page is drawn flat in a SubViewport and a shader lifts it, so words bend with the paper), a stack of leaves, a ribbon, coloured markers as tabs, ruled and stained paper, creases, bloody thumb marks, a pencil lying on it; taped photographs at angles, items stuck straight on the page, what is not found roughed in with pencil, a red ring round the one you are on, doodles; no tiles, no grid. Nothing grubby may lie on a word. The mock draws with the real kit: `docs/promo/journal_mock.gd.txt`. To build it: `scripts/character_panel.gd`, `scripts/building_map.gd` (keep `row_model`; only the drawing changes). Tests that read the nodes: character_panel, character_stats, character_story, click_claim, controls, death_door, lamp, progression, quest, survivor_word. The weekend gate has not been run.
- **Round 92: two trailers (`docs/promo/moving/`), speech bubbles keep off the player's face, and a mock-up of a shop with no gold and our own pixel face, waiting for the owner's yes** (`tools/art/house_font.py`, STATUS_LOG round 92).
- **Round 91: a muzzle flash in the game** (`scripts/muzzle_flash.gd`; there was none), and action loops as GIF and MP4 in `docs/promo/moving/`. Waiting for the owner's eye: the flash in play, by day and by night.
- **Round 90 (b): pictures to post in `docs/promo/`** (17 JPGs, 11 MB); Joe's jacket and shirt cleaned (`tools/art/joe_look.py`), throwing hands made whole, body flames no longer float, neighbours hold a sword low.
- **Round 89: the creatures move like animals** (`docs/ENEMY_MOVEMENT.md`, last section) **and the Rot Servant runs along the ceiling and drops behind the player** (`docs/ROT.md`). Unplayed: ask whether the drop is fair. The studio's logo, clean and pixel, is in `docs/logo/studio/`; not in the game.
- **Round 88: breach flats are an onslaught, and each bat has its own weight** (`docs/ENEMY_TUNING.md` 2c). Measured with a test fighter, unplayed: ask whether it is too hard.
- **Round 87: the owner's playtest list** (`docs/STATUS_LOG.md` "Round 87"): light, merchant, lane, crouching, weapons, rope on stairs, repairs at the bench. Seen in captures; nobody has felt the vibration or heard the forcing sounds. Ethel's husband's lines are placeholders.
- **Round 86: the bug list worked through, a visual sweep, the merchant drawn, the creatures animated at Pixel Lab** (picked and wired in round 89).
- **Round 84: Space searches and takes, E hides / opens / talks** while scavenging (`docs/CONTROLS.md`); untried on a real pad or phone.
- **Round 85: Amina and Alex are animated in their new looks and in the game** (`docs/STATUS_LOG.md` "Round 85"); waiting for the owner's eye on them in play.
- **Rounds 84b-84c:** the portraits' heads rounded, Vivianne given a chin and a neck (no scarf, an off-white T-shirt), Joe's stray tuft gone.
- **Rounds 80-83: controls and looks.** Touch buttons as signs, every menu and every word of the game in one pixel face (`MenuLook`), cash / scrap / junk redrawn, the opening's title on black, its roof tidied. The full gate has NOT been run since (only suites by name). The barricade-keeper quest is ON HOLD (owner, 2027-01-01); after it 005 the Prepper; more sound effects (ambience, heartbeat) offered.
- **The owner's order: enemies, then hazards, then the NPC overhaul.** Built: per-kind numbers and cadence (55), fear of fire for every kind that walks (55a, 59), flanking (58), the first biome enemy, the **Overgrown
  Servant**, floors 12-6 (59), **enemy tuning: the things take turns** (60); fire rebuilt and the sprinkler panel (55b-55d); survivors' fights that end and pay (58).
- **Pixel Lab: Tier 1, about 960 of 2,000 left. All four are drawn by it and in the game, weapons, gun and torch in their hands** (rounds 70 and 70b, the owner's look review: Amina's legs, two-handed bats at a real length, the tumble; `docs/PIXELLAB.md` "All four, made"): unplayed by the owner. **Round 71:** weapons are put away on the back or the hip while searching and drawn on the switch (`docs/PIXELLAB.md` "Round 71"). **Round 72:** they show in the roll, the vault and on the body of a dead character, which now stays for good; what is taken from it goes onto the next one.
- **Round 60** was round 59's "still to do" list: the living have bodies of their own (`docs/NEIGHBOURS.md`), recorded sounds for every creature and the fire (`docs/AUDIO.md`), the fights measured and tuned (`docs/ENEMY_TUNING.md`), a play checklist (`docs/PLAYTEST_CHECKLIST.md`, 28 lines now).
- **Round 63: the Rot is built** (`docs/ROT.md`): floors 20-13 go off, thinning to 10 under the plants, corridors and flats; a **Rot Servant** that comes to a hurt player by smell and a **Rot Bloated** that swells and bursts. Round 62 finished the Overgrown floors (`docs/OVERGROWTH.md`).
- **Round 64: the NPC overhaul has begun** (its scope was never written down by anybody; the order is mine). Built: residents you can talk to, help and haggle with, the living's fear of fire (`docs/RESIDENTS.md` "Talking to them", `docs/NPC_AI.md`).
- **Round 65: quest 006 Into the Breach** (`docs/QUESTS.md`) and **voices for the neighbours**: gibberish strung from recorded noises (`docs/VOICES.md`). The four voices are stand-ins cut from public-domain readings until the owner records the noises on that page's sheet.
- **Round 66: a playtest by the owner's partner** (the first by somebody new): floor 30 is a warm-up in EVERY run and 29-27 ease in (flats capped, a first weapon on 30: `docs/THREE_RUN_ARC.md`), listening says how close the nearest one is, barricades come off by hand for 20 stamina and the door behind opens (`docs/STAMINA.md`), more weapons behind open and shut doors. 65b: a character who died mid-search left every door dead for the next one.
- **Round 67: the tutorial rebuilt for a first-time player** (same playtester): a card that says what to do with the buttons drawn for keyboard, pad or touch, an arrow to the place, every line waits for a press, the switch between combat and scavenge is taught, the neighbour cannot kill a learner (`docs/TUTORIAL.md` "Round 67"). Seen in captures; nobody new has played it yet. Two added lines are placeholders (`3003_grab`, `3003_combat_ready`).
- **Round 68: quest 004, the maintenance worker** (`docs/QUESTS.md`): three fuses, a ride ten floors down, a three-floor leash. His lines are placeholders. Also cured: the lift's passenger was drawn as the coloured template.
- **Round 69: quest 003, the Babysitter** (`docs/QUESTS.md`): take the baby or leave them; a safe floor or a hostile parent in later runs. Placeholder lines, sounds nobody has heard, unplayed.
- **Round 73: quest 007, somebody who walks with you** (`docs/QUESTS.md`): the design is a proposal (the sheet had a title only), the lines placeholders, unplayed.
- **Rounds 74-75: the screen without frames** (concepts: `docs/ui_concepts/README.md`): the living avatar (`docs/CHARACTERS.md` "The face in the corner"), the stamina arc round it (`docs/STAMINA.md` "The arc"), the item in hand, the prompts. **Round 76: everything else in the same look** (`docs/LEDGER_UI.md` "Round 76"), a calmer face, and the stance as a green or red line round it. The owner dislikes: frames, boxes, wood, gauges, front-facing or generated faces, a fist icon.
- **Round 77: a playtest list from the owner** (the baby quest, played): dark zones that do not pop in, one prompt at a time, bodies on the floor, a new stamina arc, a KICK for low things (`docs/ENEMY_MOVEMENT.md`), the baby on the back, giggling, and crying on the floor if the player dies (`docs/QUESTS.md` 003).
- **Round 78: sound** (`docs/AUDIO.md` "What a fight sounds like"): swings, blows by weapon and by what is hit, falls, the player's grunts and cries, feet, hands, the building round you. Nobody has heard it: loudness is the first thing to ask about.
- **Round 79: music** (`docs/AUDIO.md` "Which music, where"): the title, each run, each stretch of floors, the safe rooms, being hunted, dying and getting out have their own. Nobody has heard it.
- **F1 → Quests** (69b): any quest, at any point of its story, in the flat you choose (`docs/QUESTS.md`). A new quest needs its row in `QuestDev.MOMENTS`.
- **The owner is writing the quests' text** in `docs/writing/quest_text.xlsx`: when it comes back, `tools/quest_text.py --apply` (`docs/QUESTS.md`). Keep their words exactly.
- **Next, in the order the owner approved (2026-12-26):** the barricade-keeper (`docs/STAIR_BARRICADES.md` has its groundwork); 005 the Prepper is KEPT, as a joke (`docs/QUEST_LIST.md`). Biomes left: the Hotel (30-21) and the Nest (5-1), and rot or plants in the stairwells.
- **Waits for the owner's yes to spend at Pixel Lab:** biome art, boss set pieces, and everything in the order above.
  template: a person row in `tools/art/neighbours.py` would dress them (offered, not asked for).
- **None of rounds 54-64, nor 68-76 (bits of 69 and 76 apart), has been played by the owner, and nobody has listened to round 60's sounds.** Everything about feel is a first guess.

## Checks

- **The owner opens the project in Godot 4.8** (seen 2026-12-26), and their `.import` files are 4.8's now: **run 4.8 here too** (the container's own `godot` is 4.6, whose `--import` strips three lines from every `.import`: `git checkout` them, never commit that). Fetch 4.8-stable from the Godot releases and put it first on PATH. A first open prints "Could not find script for class" until the editor is relaunched: the class list is not written yet. The owner is committing the `.import` files 4.8 rewrites (three added lines each): pull them, do not revert them.
- **Last FULL gate:** 2027-01-01, 139 suites, before rounds 87 to 89.
- It is a weekend check (`CLAUDE.md` Robustness rule 1); between, run the suites of what you touched, by name. Three suites at a time, each with its own `XDG_DATA_HOME`, takes about 18 minutes on the cloud box; `furniture_test` runs in five parts (`-- --only=rooms_b`).
- **Fights are measured, not guessed:** `tools/fight_lab.tscn` (about a minute a table) before and after any change to an enemy, a weapon or what a swing costs.
- `tools/monkey` (random keys) and `tools/bot_run` / `bot_sweep.py` (playthroughs: `docs/BOT_RUNS.md`) are not in the gate: run them after touching the shared core. `tools/stair_border_check.sh` (rendered) only when the stairs' clipping changes.
- A check that reads a DRAWING while counting physics steps sets `Engine.max_physics_steps_per_frame = 1`: on a busy machine many steps pass between two drawn frames.

## Waiting on the owner

1. **To play:** `docs/PLAYTEST_CHECKLIST.md`. The fights, the sounds and the people first.
2. **The Rot's numbers** (`docs/ROT.md`): how far blood carries (200 / 280 / 350 px), the burst's warning (0.75 s) and its reach (62 px) are first guesses. Its two spoken lines are placeholders.
3. **The bag** (`docs/ENEMY_TUNING.md` 4): whether bank notes should take a slot before the wallet, and whether an empty gun is worth its slot.
4. The four old synthesised moans (`assets/audio/zombie/moan_1..4.wav`) lie unused until the owner has heard the new voices.
5. Placeholder lines: everything under `settle`, `talk`, `need_*`, `friend_*`, `goods`, `price`, `any`, `quiet` in `data/npc_dialogue.json`; `failing`, `word_*`, `tip_*` in `data/survivor_dialogue.json`; the first barricaded flat's line in `door.gd`.
6. **The voices:** the owner's own recordings (`docs/VOICES.md`, the sheet), and whether the playable characters should babble too (silent now). The lines of quests 003, 004, 006 and 007 in `data/quests.json`. Quest 004's sheet says four floors for the ride after he dies; every other ride is five, so it is five. Quest 003 gives a legendary bat for killing the parent, as its sheet says; of Johnny's gun the owner said "rewarding someone's death with a free weapon isn't what we do": theirs to settle.
7. The older, longer list (Joe's clips, the logo, dark zones, the pack's frame, the stairs): `docs/OWNER_QUESTIONS.md`.

## Standing decisions
- **Stamina is on trial at half price (owner, 2026-12-26): `StaminaRules.COST_SCALE` 0.5, one number to turn when the next testers have played** ("in mind but not... micromanaged all the time"). What comes back is unscaled.
- The refill stays (4 a second, a rest every five floors, no rest in key-opened flats). Flat keys are for floors above and below. Bandages only heal, Ice Packs only give stamina, a First Aid Kit gives 16 stamina too and Painkillers 8; healing must not be so common "that injuries feel minor".
- Nothing ever opens a closed door or removes a barricade. The Bloated, the Seam and the Pod may enter an open room or a door ajar.
- Fires continue, spread a floor a run, get worse, burn out; no fuel; a blaze is a wall on foot; no fire on 27-30; no reserve fuse.
- Breath comes back only by rest, items and the reserve; keys and bank notes take a slot.
- Days are lit; gloom belongs to the night (owner, round 87). "Our darkness should be atmospheric by design."
- A Toolbox has two uses and works only at a workbench; scrap never mends. A trade is offered only once the player speaks.
- Small physical truth matters most to them in art: contents IN the hole of their container, bare feet that are feet, nothing cut in half, what lies by somebody is theirs.
- Buy, don't build: say what an outside service does better before hand-making a lot of art or audio.

## Where to look

`docs/GAME_DESIGN_DOC.md` (what is built) · `docs/GOTCHAS.md` (what cost a session once: grep it before touching the engine, a pan, a capture or a test) · `docs/ENEMY_TUNING.md`, `docs/ENEMY_AI_TABLE.md`, `docs/ENEMY_MOVEMENT.md` (the creatures) ·
`docs/NEIGHBOURS.md`, `docs/NPC_AI.md` (the people) · `docs/AUDIO.md` · `docs/FURNITURE.md` "Round 59" · `docs/FIRE.md`, `docs/FIRE_SUPPRESSION.md` · `docs/LIGHT_AND_DEPTH.md` · `docs/Y_PLANES.md` · `docs/JOE_SPRITE.md` (the player's art) ·
the per-system list at the top of `CLAUDE.md`.

## How the owner wants reports

Short. British English. Plain words, pictures where a look is the point. Say which suites ran and which did not. No mention of the backup branch. Commit and push to `main` at each finished piece.
