# Handoff: read this first in a new session

**One page. REWRITE it at the end of each session; never append** (the log is `docs/STATUS_LOG.md`: grep it, never read it whole). Written 2026-12-24, after round **59**.

## Where things stand

- **The owner's order: enemies, then hazards, then the NPC overhaul.** Built: per-kind numbers and cadence (55), fear of fire for every kind that walks (55a, 59), flanking (58), the first biome enemy, the **Overgrown
  Servant**, floors 12-6 (59); fire rebuilt and the sprinkler panel (55b-55d); survivors' fights that end and pay (58).
- **Round 59 was the fine-tune before new work, and it is finished:** every dead body drawn twice (the owner's second look: "too angular… looks like it has shoes"), the residents lying dead drawn as people, depth back in every background, all 193 pieces of furniture and 30 painted rooms gone
  through, what is searched opens from its own drawing, nothing cut off by a window, no room without what it cannot do without, one city outside every window, the ground outside in the opening painted again, contents drawn IN their containers, five sets of playthroughs and three walks from top to bottom by a bot that cannot die, about 19 game hours of random keys, eight full gates, and the faults all of
  those found (`docs/BUG_LEDGER.md`, rows 59; the round's entry at the end of `docs/STATUS_LOG.md`).
- **Next, when the owner says:** enemy tuning (item 3 below has the numbers), the Rot Servant (floors 20-13), growth inside flats on the Overgrown floors, then the NPC overhaul.
- **Waits for Pixel Lab credit** (0.75 of a generation left; ask before spending): biome art, boss set pieces, the other three characters' clips (Amina, Alex and Vivianne still play as the coloured stand-in), the balcony rope.
- **None of rounds 54-59 has been played by the owner.** Everything about feel is a first guess.

## Checks

- **Last FULL gate: 2026-12-24** (the eighth of round 59, on `cb71a02a`): 124 of 125, no script errors, no leaks, every art check clean; the one red was `fire_suppression_test`'s own fixture (it measured a creeping fire once), cured and re-run the same hour. The seventh, 45 minutes earlier, was 125 of 125.
  Three of the eight had exactly one such red, each a test that took something for granted about a RANDOM building (`stealth_test` about one run in four, `fire_suppression_test` one in 45, `banister_test` not measured): the suites as a whole have not been run enough times to say there are no more. A night of repeats would find the rest.
- It is a weekend check (`CLAUDE.md` Robustness rule 1); between, run the suites of what you touched, by name. Three suites at a time, each with its own `XDG_DATA_HOME`, takes about 18 minutes on the cloud box; `furniture_test` runs in five parts (`-- --only=rooms_b`).
- `tools/monkey` (random keys; since 59 it also looks for anything hanging, upside down or off the floor, unseen in plain view, the wrong size, a camera or screen that never comes back) and `tools/bot_run` / `bot_sweep.py` (playthroughs: `docs/BOT_RUNS.md`) are not in the gate: run them after touching the
  shared core. `tools/stair_border_check.sh` (rendered) only when the stairs' clipping changes.

## Waiting on the owner

1. **To judge in play:** how often they flank; how messy a turned-over flat is; whether 40 / 26 s before a survivor is lost, and two good things + 25 scrap for saving one, are right; the blaze wall, the burn toll and the mist;
   how the barricade's pry feels; whether the Overgrown Servant is as slow and as hard as it should be; whether the corridors' depth is enough or too much; the opening's garden (it is spring there; the morning's front door is whole; the afternoon's is stopped up from inside); **the new dead bodies**.
2. **Sound:** fire and most creatures have no sounds of their own worth keeping. Recommended: buy or record (no answer yet).
3. **For the enemy tuning, measured** (`docs/BOT_RUNS.md` "Round 59", 60 characters): 34 died with nothing left to hit with, 10 with a weapon and no breath to swing it (median stamina 10 of 100), 16 could still have fought. They are shown four to seven melee weapons each, take one, and leave the rest because the
   bag is full: it is pockets that are short, not weapons. Three Servants on you at once: healthy to dying in about 2.5 seconds. Median floor 24, best 14, nobody in the lobby. Is that the feel they want?
4. **The living residents and survivors, and how they fall when killed,** are still the bought pack's chunky figures: best redrawn with the NPC overhaul (the dead ones lying in flats and corridors are done).
5. Placeholder lines: `failing`, `word_*`, `tip_*` in `data/survivor_dialogue.json`; the first barricaded flat's line in `door.gd`.
6. The older, longer list (Joe's clips, the logo, dark zones, the pack's frame, the stairs): `docs/OWNER_QUESTIONS.md`.

## Standing decisions

- Nothing ever opens a closed door or removes a barricade. The Bloated, the Seam and the Pod may enter an open room or a door ajar.
- Fires continue, spread a floor a run, get worse, burn out; no fuel; a blaze is a wall on foot; no fire on 27-30; no reserve fuse.
- The gloom is the owner's (50h): depth comes from shadow and shape, never from raising a light.
- Small physical truth matters most to them in art: contents IN the hole of their container, bare feet that are feet, nothing cut in half, what lies by somebody is theirs.
- Buy, don't build: say what an outside service does better before hand-making a lot of art or audio.

## Where to look

`docs/GAME_DESIGN_DOC.md` (what is built) · `docs/GOTCHAS.md` (what cost a session once: grep it before touching the engine, a pan, a capture or a test) · `docs/ENEMY_AI_TABLE.md`, `docs/ENEMY_MOVEMENT.md` (the creatures) ·
`docs/FURNITURE.md` "Round 59" (how a room's things are drawn and opened) · `docs/FIRE.md`, `docs/FIRE_SUPPRESSION.md` · `docs/LIGHT_AND_DEPTH.md` · `docs/Y_PLANES.md` · `docs/JOE_SPRITE.md` (the player's art) · the per-system list at the top of `CLAUDE.md`.

## How the owner wants reports

Short. British English. Plain words, pictures where a look is the point. Say which suites ran and which did not. No mention of the backup branch. Commit and push to `main` at each finished piece.
