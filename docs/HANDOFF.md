# Handoff: read this first in a new session

**One page. REWRITE it at the end of each session; never append** (the log is `docs/STATUS_LOG.md`: grep it, never read it whole). Written 2026-12-23, after round **59**.

## Where things stand

- **The owner's order: enemies, then hazards, then the NPC overhaul.** Built: per-kind numbers and cadence (55), fear of fire for every kind that walks (55a, 59), flanking (58), the first biome enemy, the **Overgrown
  Servant**, floors 12-6 (59); fire rebuilt and the sprinkler panel (55b-55d); survivors' fights that end and pay (58).
- **Round 59 was the fine-tune before new work:** whole dead bodies everywhere, depth back in every background (corridors, laid rooms, painted rooms, the lift car, the lobby, and the views out of every window, stairwell and balcony: one city, the opening's own), the ground outside in the opening painted
  again, contents drawn IN their containers, four sets of playthroughs (`docs/BOT_RUNS.md`), 17 game hours of random keys, four full gates, and the faults all of those found (`docs/BUG_LEDGER.md`, rows 59).
- **Next, when the owner says:** the Rot Servant (floors 20-13), growth inside flats on the Overgrown floors, enemy tuning, then the NPC overhaul.
- **Waits for Pixel Lab credit** (0.75 of a generation left; ask before spending): biome art, boss set pieces, the other three characters' clips (Amina, Alex and Vivianne still play as the coloured stand-in), the balcony rope.
- **None of rounds 54-59 has been played by the owner.** Everything about feel is a first guess.

## Checks

- **Last FULL gate: 2026-12-23, 20:19-20:36 UTC, on round 59's finished state (`a7ba8e59`): 125 suites and every art check, all clean.** It was the fourth that day; the first had one failure, a real one (bodies hanging on the stairs), the third one of the test's own (`docs/BUG_LEDGER.md` 59).
- It is a weekend check (`CLAUDE.md` Robustness rule 1); between, run the suites of what you touched, by name. Three suites at a time, each with its own `XDG_DATA_HOME`, takes about 16 minutes on the cloud box.
- `tools/monkey` (random keys; since 59 it also looks for anything hanging, upside down or off the floor, unseen in plain view, the wrong size, a camera or screen that never comes back) and `tools/bot_run` / `bot_sweep.py` (playthroughs: `docs/BOT_RUNS.md`) are not in the gate: run them after touching the
  shared core.

## Waiting on the owner

1. **To judge in play:** how often they flank; how messy a turned-over flat is; whether 40 / 26 s before a survivor is lost, and two good things + 25 scrap for saving one, are right; the blaze wall, the burn toll and the mist;
   how the barricade's pry feels; whether the Overgrown Servant is as slow and as hard as it should be; whether the corridors' depth is enough or too much; the opening's garden (it is spring there; the morning's front door is whole; the afternoon's is stopped up from inside).
2. **Sound:** fire and most creatures have no sounds of their own worth keeping. Recommended: buy or record (no answer yet).
3. **For the enemy tuning, measured** (`docs/BOT_RUNS.md` "Round 59"): half the bot's characters die with nothing left to hit with, and a fifth more with a weapon and no breath to swing it (median 10 of 100); but they are shown four or
   five weapons each and leave seven in ten because the bag is full, so it is pockets that are short, not weapons. Three Servants on you at once: healthy to dying in about 2.5 seconds. Are those the feel they want?
4. **The people lying dead in flats and corridors** (the residents, not the things) are still the bought pack's chunky figures and look poor beside the Servant: best redrawn with the NPC overhaul.
5. Placeholder lines: `failing`, `word_*`, `tip_*` in `data/survivor_dialogue.json`; the first barricaded flat's line in `door.gd`.
6. The older, longer list (Joe's clips, the logo, dark zones, the pack's frame, the stairs): `docs/OWNER_QUESTIONS.md`.

## Standing decisions

- Nothing ever opens a closed door or removes a barricade. The Bloated, the Seam and the Pod may enter an open room or a door ajar.
- Fires continue, spread a floor a run, get worse, burn out; no fuel; a blaze is a wall on foot; no fire on 27-30; no reserve fuse.
- The gloom is the owner's (50h): depth comes from shadow and shape, never from raising a light.
- Buy, don't build: say what an outside service does better before hand-making a lot of art or audio.

## Where to look

`docs/GAME_DESIGN_DOC.md` (what is built) · `docs/GOTCHAS.md` (what cost a session once: grep it before touching the engine, a pan, a capture or a test) · `docs/ENEMY_AI_TABLE.md`, `docs/ENEMY_MOVEMENT.md` (the creatures) ·
`docs/FIRE.md`, `docs/FIRE_SUPPRESSION.md` · `docs/LIGHT_AND_DEPTH.md` · `docs/Y_PLANES.md` · `docs/JOE_SPRITE.md` (the player's art) · the per-system list at the top of `CLAUDE.md`.

## How the owner wants reports

Short. British English. Plain words, pictures where a look is the point. Say which suites ran and which did not. No mention of the backup branch. Commit and push to `main` at each finished piece.
