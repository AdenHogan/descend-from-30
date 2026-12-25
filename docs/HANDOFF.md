# Handoff: read this first in a new session

**One page. REWRITE it at the end of each session; never append** (the log is `docs/STATUS_LOG.md`: grep it, never read it whole). Written 2026-12-25, after round **60**.

## Where things stand

- **The owner's order: enemies, then hazards, then the NPC overhaul.** Built: per-kind numbers and cadence (55), fear of fire for every kind that walks (55a, 59), flanking (58), the first biome enemy, the **Overgrown
  Servant**, floors 12-6 (59), **enemy tuning: the things take turns** (60); fire rebuilt and the sprinkler panel (55b-55d); survivors' fights that end and pay (58).
- **Round 60 was round 59's "still to do" list** (owner: "Do all the still to do", "But not the pixel lab ones"), and it is finished:
  - **the living have bodies of their own**: twelve neighbours, Ethel, her husband and Johnny, on Joe's own saved frames (`docs/NEIGHBOURS.md`);
  - **recorded sounds** for every creature and the fire, all CC0, nothing bought (`docs/AUDIO.md`); the night's rain, blows on the player and burning flats had never been heard at all;
  - **the fights measured and tuned** (`docs/ENEMY_TUNING.md`): one blow at a time from each side, a rest after each, a knife does 2 and a sword 3;
  - **a play checklist** for the owner, 26 lines, an hour (`docs/PLAYTEST_CHECKLIST.md`).
- **Next, when the owner says:** the Rot Servant (floors 20-13), growth inside flats on the Overgrown floors, then the NPC overhaul.
- **Waits for Pixel Lab credit** (0.75 of a generation left; ask before spending): biome art, boss set pieces, the other three characters' clips (Amina, Alex and Vivianne still play as the coloured stand-in; the neighbours' way, a new
  head and clothes on Joe's frames, would dress them for nothing as a stopgap: offered, not asked for), the balcony rope.
- **None of rounds 54-60 has been played by the owner, and nobody has listened to round 60's sounds.** Everything about feel is a first guess.

## Checks

- **Last FULL gate:** 2026-12-25, 00:23 to 00:43 UTC, on `9bc209b6`: 125 of 128 suites. The three red ones each met a rare building or a rare fall, and were cured the same night: a check that did not know painted rooms (`flat_end_test`), a flat that was not as empty as its test
  thought (`pack_frame_test`), and a real fault, a chair left standing on one corner (`upheaval_test`). Their suites, those that read what changed, and all 29 art checks are green after it.
- It is a weekend check (`CLAUDE.md` Robustness rule 1); between, run the suites of what you touched, by name. Three suites at a time, each with its own `XDG_DATA_HOME`, takes about 18 minutes on the cloud box; `furniture_test` runs in five parts (`-- --only=rooms_b`).
- **Fights are measured, not guessed:** `tools/fight_lab.tscn` (about a minute a table) before and after any change to an enemy, a weapon or what a swing costs.
- `tools/monkey` (random keys) and `tools/bot_run` / `bot_sweep.py` (playthroughs: `docs/BOT_RUNS.md`) are not in the gate: run them after touching the shared core. `tools/stair_border_check.sh` (rendered) only when the stairs' clipping changes.
- A check that reads a DRAWING while counting physics steps sets `Engine.max_physics_steps_per_frame = 1`: on a busy machine many steps pass between two drawn frames.

## Waiting on the owner

1. **To play:** `docs/PLAYTEST_CHECKLIST.md`. The fights, the sounds and the people first.
2. **Breath is what ends a run now** (`docs/ENEMY_TUNING.md` 3): a bot's life is about 480 breath, 11 a kill, and 58 % of it is spent at the bottom of the bar; with the things taking turns a rested player gets a fair fight and a spent one still goes down. Their design, so nothing
   was changed. The option that was measured: the reserve coming back at 6 a second instead of 4 (`StaminaRules.REFILL_RATE`).
3. **The bag** (`docs/ENEMY_TUNING.md` 4): packing a spare weapon did not get the bots deeper. Whether bank notes should take a slot before the wallet, whether an empty gun is worth its slot, and whether a key may be for a floor already passed (45 % of them are: `docs/BOT_RUNS.md` "Round 60") is theirs.
4. The four old synthesised moans (`assets/audio/zombie/moan_1..4.wav`) lie unused until the owner has heard the new voices.
5. Placeholder lines: `failing`, `word_*`, `tip_*` in `data/survivor_dialogue.json`; the first barricaded flat's line in `door.gd`.
6. The older, longer list (Joe's clips, the logo, dark zones, the pack's frame, the stairs): `docs/OWNER_QUESTIONS.md`.

## Standing decisions

- Nothing ever opens a closed door or removes a barricade. The Bloated, the Seam and the Pod may enter an open room or a door ajar.
- Fires continue, spread a floor a run, get worse, burn out; no fuel; a blaze is a wall on foot; no fire on 27-30; no reserve fuse.
- Breath comes back only by rest, items and the reserve; keys and bank notes take a slot.
- The gloom is the owner's (50h): depth comes from shadow and shape, never from raising a light.
- Small physical truth matters most to them in art: contents IN the hole of their container, bare feet that are feet, nothing cut in half, what lies by somebody is theirs.
- Buy, don't build: say what an outside service does better before hand-making a lot of art or audio.

## Where to look

`docs/GAME_DESIGN_DOC.md` (what is built) · `docs/GOTCHAS.md` (what cost a session once: grep it before touching the engine, a pan, a capture or a test) · `docs/ENEMY_TUNING.md`, `docs/ENEMY_AI_TABLE.md`, `docs/ENEMY_MOVEMENT.md` (the creatures) ·
`docs/NEIGHBOURS.md`, `docs/NPC_AI.md` (the people) · `docs/AUDIO.md` · `docs/FURNITURE.md` "Round 59" · `docs/FIRE.md`, `docs/FIRE_SUPPRESSION.md` · `docs/LIGHT_AND_DEPTH.md` · `docs/Y_PLANES.md` · `docs/JOE_SPRITE.md` (the player's art) ·
the per-system list at the top of `CLAUDE.md`.

## How the owner wants reports

Short. British English. Plain words, pictures where a look is the point. Say which suites ran and which did not. No mention of the backup branch. Commit and push to `main` at each finished piece.
