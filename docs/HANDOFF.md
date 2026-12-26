# Handoff: read this first in a new session

**One page. REWRITE it at the end of each session; never append** (the log is `docs/STATUS_LOG.md`: grep it, never read it whole). Written 2026-12-26, after round **66**.

## Where things stand

- **The owner's order: enemies, then hazards, then the NPC overhaul.** Built: per-kind numbers and cadence (55), fear of fire for every kind that walks (55a, 59), flanking (58), the first biome enemy, the **Overgrown
  Servant**, floors 12-6 (59), **enemy tuning: the things take turns** (60); fire rebuilt and the sprinkler panel (55b-55d); survivors' fights that end and pay (58).
- **Round 61: Vivianne, Amina and Alex have bodies of their own** (owner: "Maybe we can get you to try Amina Vivianne and Alex"), drawn by code on Joe's frames: every strip he has, their fallen bodies too (`docs/CHARACTERS.md` "What they look like"; `tools/art/cast.py`). The owner likes them and
  sees the joints ("great first go through ... we'll have to go through pixel lab to get clear and clean animation sprites"): **they are stand-ins, do not polish them further by hand, and make no more hand-built arm poses.** The residents' fighting and calling poses have Joe's own arms now (`docs/NEIGHBOURS.md`).
- **The Pixel Lab pass is ready to send** (`tools/pixellab/cast_order.py plan`; `docs/PIXELLAB.md` "The order for all four"): the three as eight stills each, and every take for all four, weapons, shove, gun, torch, roll, rope and hiding included. About 159 generations, 240 with retakes; 0.75 are left. **Send nothing until the owner has
  subscribed and said yes.** First thing then: `store` the three, then one take each to look at together before the rest.
- **Round 60** was round 59's "still to do" list: the living have bodies of their own (`docs/NEIGHBOURS.md`), recorded sounds for every creature and the fire (`docs/AUDIO.md`), the fights measured and tuned (`docs/ENEMY_TUNING.md`), a play checklist (`docs/PLAYTEST_CHECKLIST.md`, 28 lines now).
- **Round 63: the Rot is built** (`docs/ROT.md`): floors 20-13 go off, thinning to 10 under the plants, corridors and flats; a **Rot Servant** that comes to a hurt player by smell and a **Rot Bloated** that swells and bursts. Round 62 finished the Overgrown floors (`docs/OVERGROWTH.md`).
- **Round 64: the NPC overhaul has begun** (its scope was never written down by anybody; the order is mine). Built: residents you can talk to, help and haggle with, the living's fear of fire (`docs/RESIDENTS.md` "Talking to them", `docs/NPC_AI.md`).
- **Round 65: quest 006 Into the Breach** (`docs/QUESTS.md`) and **voices for the neighbours**: gibberish strung from recorded noises (`docs/VOICES.md`). The four voices are stand-ins cut from public-domain readings until the owner records the noises on that page's sheet.
- **Round 66: a playtest by the owner's partner** (the first by somebody new): floor 30 is a warm-up in EVERY run and 29-27 ease in (flats capped, a first weapon on 30: `docs/THREE_RUN_ARC.md`), listening says how close the nearest one is, barricades come off by hand for 20 stamina and the door behind opens (`docs/STAMINA.md`), more weapons behind open and shut doors. 65b: a character who died mid-search left every door dead for the next one.
- **Next, in the order the owner approved (2026-12-26):** 004 the maintenance worker, 003 the Babysitter, then somebody who walks with you, and the barricade-keeper; 005 the Prepper is KEPT, as a joke (`docs/QUEST_LIST.md`). Biomes left: the Hotel (30-21) and the Nest (5-1), and rot or plants in the stairwells.
- **Waits for Pixel Lab credit** (0.75 of a generation left; ask before spending): biome art, boss set pieces, and everything in the order above. The merchant in the lift is the last figure in the building still drawn as the coloured
  template: a person row in `tools/art/neighbours.py` would dress them (offered, not asked for).
- **None of rounds 54-64 has been played by the owner, and nobody has listened to round 60's sounds.** Everything about feel is a first guess.

## Checks

- **The owner opens the project in Godot 4.8** (seen 2026-12-26), and their `.import` files are 4.8's now: **run 4.8 here too** (the container's own `godot` is 4.6, whose `--import` strips three lines from every `.import`: `git checkout` them, never commit that). Fetch 4.8-stable from the Godot releases and put it first on PATH. A first open prints "Could not find script for class" until the editor is relaunched: the class list is not written yet. Ten suites of round 65 were run on 4.8 as well, clean (breach_quest, babble, quest, merchant_smoke, building_floors, controls, transition, seam, profile, fire); the rest have not been. The owner is committing the `.import` files 4.8 rewrites (three added lines each): pull them, do not revert them.
- **Last FULL gate:** 2026-12-25, 00:23 to 00:43 UTC, on `9bc209b6`: 125 of 128 suites. The three red ones each met a rare building or a rare fall, and were cured the same night: a check that did not know painted rooms (`flat_end_test`), a flat that was not as empty as its test
  thought (`pack_frame_test`), and a real fault, a chair left standing on one corner (`upheaval_test`). Their suites, those that read what changed, and all 29 art checks are green after it.
- **Since then, on round 61:** all 128 suites by name in two halves, clean (one test fixture mended: two creatures in one fixture take turns now, so give each its own floor), and all 32 art checks.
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
6. **The voices:** the owner's own recordings (`docs/VOICES.md`, the sheet), and whether the playable characters should babble too (silent now). The lines of quest 006 in `data/quests.json`.
7. The older, longer list (Joe's clips, the logo, dark zones, the pack's frame, the stairs): `docs/OWNER_QUESTIONS.md`.

## Standing decisions
- Breath stays as it is (refill 4, a rest every five floors, no rest in key-opened flats). Flat keys are for floors above and below. Bandages only heal, Ice Packs only give stamina, a First Aid Kit gives 16 stamina too and Painkillers 8; healing must not be so common "that injuries feel minor".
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
