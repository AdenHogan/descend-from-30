# Fire suppression, the fire barrier and the extinguisher's limit — PROPOSAL (round 55c, 2026-12-21; nothing here is built; the owner approves before any code)

Owner brief (2026-12-17 to 2026-12-21): a second box in the maintenance room that takes a **fuse** instead of the lift (**one fuse = one floor**); the player opens a **map**, sees where the fires are,
and picks a floor **within five floors** of where they stand; a fire too heavy to get past must **stop the player** ("force the player back"), so the choices become a balcony jump, a fuse, or turning back;
and (2026-12-21) *"I no longer like that if it's enough flames that player can run through. That makes fire trivial so we need it to be a block preventing movement but one that an extinguisher can only
do so much to prevent. Extinguishers should stop only the smaller outbreaks not a full blown one. That needs suppression."* Everything below is built on the numbers in `docs/FIRE.md`.

## 1. The three rules

1. **A full-blown fire is a wall.** A BLAZE-stage corridor fire (the owner's "full blown": 12-15 of the 26 cells alight, scattered patches across the whole floor) cannot be walked, sprinted or dived
   through. The player stops at the first patch's edge and is told so ("The flames are too fierce to cross."). This **replaces round 49d's "running through takes none"** for a BLAZE (the owner's decision of
   2026-12-21; the other half of 49d, damage only inside the drawn box, stays).
2. **The extinguisher is for small outbreaks.** It puts out a LIGHT-stage fire and a Molotov splash exactly as now. **On a BLAZE-stage floor the jet has no effect on the fire** ("It's too fierce for the canister" — the
   spray still plays, nothing goes out, and the use is still spent so that nobody "tests" it for free; see Q2). It can still beat out a burning creature.
3. **Suppression is the answer to a BLAZE.** One fuse in the new panel puts the chosen floor's whole fire out for the rest of that run.

**What about a LIGHT fire?** Today it is crossable and the sprint-through rule makes it free. Left alone it would still make fire trivial. **Recommended: a LIGHT stretch stays passable but costs
health:** the first step into it lands one burn tick at once (half a health stage, `FIRE_BURN_POINTS_PER_STAGE`), sprinting no longer cancels the ticks, and the normal ticks follow every 2.2 s inside.
It never blocks, so a LIGHT floor can never trap anyone; the extinguisher exists to save you that health. (Alternative: LIGHT blocks too — see Q1 for why I advise against.)

## 2. Where the wall applies, and why not everywhere (the soft-lock argument)

A wall that the player cannot answer is a soft-lock (`CLAUDE.md` Robustness rule 6). The answers are a fuse in a maintenance room, a balcony jump, or an extinguisher; the first needs a maintenance room
**above** the floor, because the player cannot reach one below. Maintenance floors are every third floor, 3 to 27 (`is_maintenance_floor`).

- **The wall applies on floors 2-26 only.** On 27, 28 and 29 there is no maintenance room above to go back to (27 is the top one, and its own door may stand behind the fire), so a BLAZE there keeps the
  LIGHT rule (a heavy toll, not a wall). The owner's fire model is untouched there: fires still start, spread and burn out on 27-29.
- **Never enclosing.** The wall never sits across the arrival stairwell's trigger, the lift car's landing or the player's spawn: a clear zone of 2 cells (84 px) is kept round each, so the worst case is
  "pinned against the stairs with the way back up open", never "sealed in". (A BLAZE whose origin is the ARRIVAL stair — 20 % of origins — would otherwise spawn the player inside a patch.)
- **Both ways.** The wall stops a player coming from either stair. Going UP to a maintenance room goes over floors already crossed in this run, so it is never walled — except after an elevator or balcony
  arrival, which skips floors; those floors above may be walled in the ascent. Test: a walled floor reached by the lift still has a way up (the clear zone round the lift, and the stairs).
- **Creatures** are not stopped by the wall itself (it is a collision layer the player alone is on); a Servant keeps clear by `fire_sense`, the other kinds walk in and burn as today.

**The fuse guarantee (the hard part).** Fuses are scarce: the descent bot finds 0.02-0.10 a flat, the lift needs three, and a player may have spent theirs. So a wall must not depend on what a player happens
to be carrying. Options, in my order of preference:

| | how | cost | risk |
|---|---|---|---|
| **A (recommended)** | **A sprinkler reserve:** every maintenance room's panel holds ONE sealed reserve fuse (a distinct item, `is_sprinkler_fuse`, **not accepted by the lift's box**), taken once per run, usable only to flood a floor that is walled (a BLAZE, 2-26). The player's own fuses work on any floor. | the lift's economy is untouched; the panel is always answerable | needs a census proof (below) and one more item and a saved flag per room |
| B | rooms hold two reserves | covers adjacent walled floors without proof | makes the lift's choice and the fuse economy matter less |
| C | the wall gives way after N minutes | no new item | defeats the point of a wall; a timer players will wait out |

**The proof A needs** (a test, not an argument): for every master seed 1-300 and each run, list the walled floors (BLAZE, 2-26) and for each the maintenance rooms above it within five floors (a floor at
`f` is served by the rooms in `[f+1, f+5]`; a floor that is itself a maintenance floor is also served from the room 3 above). It must be possible to give each walled floor its own room's reserve
(a bipartite matching, one reserve per room): if any seed fails, the reserve count rises to 2 (option B) for the rooms involved. I have NOT run this census yet; run 3's mean of 5.4 BLAZE floors a
building (3.4 in run 2) says it is usually easy, and the worst case — two origins two floors apart, so their BLAZE floors are adjacent — is what it must find.

## 3. The suppression panel and the map

- **Where.** In every maintenance room, a second cabinet next to the fuse box: a single fuse bay, a plate reading SPRINKLERS (the game's own word; "fire suppression" is a design name only),
  a pilot lamp. Its art is a designed object in the fuse box's style (`tools/art/fuse_box.py`'s kit); I will pitch a Pixel Lab route separately (Buy, don't build) and wait for the owner's yes.
- **Use.** [E] at the panel with a fuse (or the room's reserve) opens the **map**: a ledger-style overlay (`scripts/ledger*.gd` kit) of the floors from `max(2, here-5)` to `min(29, here+5)`, each with a
  heat-sensor reading — *clear*, *smoke*, *heavy fire*, *burnt out* — taken from the real fire model (`fire_intensity`), accurate for the current run. The player picks one floor and confirms ("Flood
  floor 21? This uses a fuse."). Burnt-out floors and clear floors are greyed (nothing to flood). A floor already flooded this run shows "flooded".
- **Effect.** `WorldState.suppress_floor(f)` records `floor_suppressed["f:run"]`; the floor, built later, has no burning cells (corridor field `char_all`-style "spent but not charred"), no interior flat fires,
  no wall, and a wet look. It lasts the run. **If `f` is an origin and not charred, it is dealt with** (`mark_fire_dealt_with`), the same rule as fully dousing an origin: the chain stops for good (a
  strong outcome for one fuse; Q3). A spread floor flooded stops that floor only; it returns next run at its model stage.
- **Cost beyond the fuse.** The pumps and alarm are loud: when the floor is next entered the creatures on it have been drawn to the middle of the corridor (they are placed with `mind = investigate`
  toward its centre), and the flood's noise is heard through the building only as the existing narrow cross-floor pull allows. Optional (Q4).
- **Never half-spent.** The fuse is taken only after the player confirms; a confirmed flood is saved; a map with no valid target never opens ("Nothing in reach to put out.").

## 4. What changes in the code (ordered; each its own commit and suite)

1. `WorldState`: `floor_suppressed` (saved, per run), `suppress_floor`, `is_floor_suppressed`; `fire_intensity` untouched; `_spawn_fire` and the flats skip a suppressed floor. `fire_suppression_test`.
2. The rules: `fire_wall.gd` (collision on the player's layer only, built from `FireField.burn_box` of each BLAZE stretch, clear zones, floors 2-26, the prompt), the LIGHT toll (`building_floors` fire loop,
   `room.gd` flats, `molotov_fire.gd`), the extinguisher's BLAZE refusal in `player.gd`. `fire_wall_test` (mutation-checked: every rule above has a check that fails without it).
3. The reserve item and the census (`tools/fire_reserve_census.gd`, in the gate as `fire_reserve_test`), the panel (`room.gd` `_maintenance_process`), the map overlay.
4. Art and sound (below), the balance pass, the docs (`FIRE.md` section 6 rows 1-2 closed, `MAINTENANCE_ELEVATOR.md`, GDD tags), the bot (`bot_loot.gd` learns the wall: it must flood or turn back).
5. Tests that must exist before this ships: the wall holds against walk, sprint and dive-roll; nothing walls the arrival, lift or spawn; the extinguisher still clears LIGHT and splashes and refuses BLAZE;
   the panel spends exactly one fuse and only on confirm; origin flood = dealt with, spread flood is not; burnt-out floors cannot be flooded; save/load keeps a flooded floor flooded; the census passes on
   300 seeds; `fire_sense` and the wall agree (a Servant never stands inside the wall's reach). Existing suites that read the rules I change: `fire_test`, `molotov_test`, `building_floors_test`,
   `stair_block_test`, `maintenance_test`, `fuse_box_test`, `softlock_test`, `balcony_test`, `elevator_test`.

## 5. Sound (recommendation only; not started)

The owner wants more fire sound. What exists (`assets/audio/fire/`): the Molotov's ignite and whooshes (3), a catch, a douse hiss and one loop (`fire_loop`); all procedural CC0
(`tools/gen_fire_audio.py`). The corridor field's own loop and its smoke were not looked at in this audit (`FIRE.md` section 7). New sounds this design needs: the wall's refusal (a heat surge and
crackle), the flooded floor (pumps, water in pipes, a spray loop, drips), the alarm bell, the panel's own thunk, a burning creature's scream, a floor-wide roar loop that scales with stage, and a big
extinguisher jet. **Per "Buy, don't build"** I recommend a recorded source, not more procedural synthesis: a licensed or CC0 library for fire, water and pipe recordings (cost: free to a few tens of
pounds; risk: licence terms and consistent loudness, which `tools/audio_audit.py` already checks), or an AI sound generator (cheap, quick, but Steam's AI-content disclosure and style drift apply).
Tell me which route and I will source and wire them; none of this blocks the rules above.

## 6. Questions for the owner

- **Q1 — LIGHT fires:** the recommended toll (one tick on entry, no free sprint) with no wall, or a wall on LIGHT too? A wall on LIGHT turns every run-1 outbreak (3.4 floors a building) into a fuse-or-
  extinguisher gate and floors a player can fail with no wall extinguisher (only 60 % of non-maintenance floors have one) — I advise against it.
- **Q2 — the extinguisher on a BLAZE:** nothing happens and the use is still spent (my default, so it is not a free test), or the use is refused before it is spent ("Too fierce"), or it beats back a
  gap for a few seconds (more forgiving, but then it is a partial answer, which you said you did not want)?
- **Q3 — flooding an origin:** it ends the chain for good (my default, same as dousing it fully); or only flood that floor for the run.
- **Q4 — the noise of the flood** drawing the floor's creatures in: keep (default) or drop?
- **Q5 — floors 27-29** keep the heavy toll instead of a wall (default), or is there another answer you prefer for the top three floors?
- **Q6 — option A** (a sealed reserve fuse per room, lift-proof) as the soft-lock guarantee: yes? It adds one item.
