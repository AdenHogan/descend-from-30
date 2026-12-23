# Handoff: read this first in a new session

**One page. REWRITE it at the end of each session; never append** (the log is `docs/STATUS_LOG.md`: grep it, never read it whole). Written 2026-12-23, after round **59**.

## Where things stand

- **The owner's order: enemies, then hazards, then the NPC overhaul.** Built: per-kind numbers and cadence (55), fear of fire for every kind that walks (55a, 59), flanking (58), the first biome enemy, the **Overgrown
  Servant**, floors 12-6 (59); fire rebuilt and the sprinkler panel (55b-55d); survivors' fights that end and pay (58).
- **Round 59 was the fine-tune before new work:** whole dead bodies, depth back in every background (corridors, laid rooms, painted rooms, the lift car), a full set of playthroughs, three hours of random keys, the full gate, and
  the faults those found (`docs/BUG_LEDGER.md`, rows 59).
- **Next, when the owner says:** the Rot Servant (floors 20-13), growth inside flats on the Overgrown floors, enemy tuning, then the NPC overhaul.
- **Waits for Pixel Lab credit** (0.75 of a generation left; ask before spending): biome art, boss set pieces, the other three characters' clips, the balcony rope.
- **None of rounds 54-59 has been played by the owner.** Everything about feel is a first guess.

## Checks

- **Last FULL gate: 2026-12-23 (round 59).** The first pass found one failure in 124 suites, a real one (bodies hanging on the stairs), since fixed; the second pass, on the finished state, is still to run (rewrite this line when it has).
- It is a weekend check (`CLAUDE.md` Robustness rule 1); between, run the suites of what you touched, by name. Three suites at a time, each with its own `XDG_DATA_HOME`, takes about 40 minutes.
- `tools/monkey` (random keys; since 59 it also looks for anything hanging, upside down or off the floor) and `tools/bot_run` / `bot_sweep.py` (playthroughs: `docs/BOT_RUNS.md`) are not in the gate: run them after touching the
  shared core.

## Waiting on the owner

1. **To judge in play:** how often they flank; how messy a turned-over flat is; whether 40 / 26 s before a survivor is lost, and two good things + 25 scrap for saving one, are right; the blaze wall, the burn toll and the mist;
   how the barricade's pry feels; whether the Overgrown Servant is as slow and as hard as it should be; whether the corridors' depth is enough or too much.
2. **Sound:** fire and most creatures have no sounds of their own worth keeping. Recommended: buy or record (no answer yet).
3. **Weapon supply** (`docs/BOT_RUNS.md` "Round 59"): a run still ends when the last weapon breaks. The five "human" playthroughs are to be repeated with a bot fix (it was stepping over whole weapons); rewrite this line when they have run.
4. Placeholder lines: `failing`, `word_*`, `tip_*` in `data/survivor_dialogue.json`; the first barricaded flat's line in `door.gd`.
5. The older, longer list (Joe's clips, the logo, dark zones, the pack's frame, the stairs): `docs/OWNER_QUESTIONS.md`.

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
