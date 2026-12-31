# Fire — the one reference (round 55b audit, 2026-12-19)

> **Superseded in part by round 55d (2026-12-22, `docs/FIRE_SUPPRESSION.md`):** no fire on 27-30; a BLAZE is a wall; it takes 3 jets a cell (about three canisters); running through a light fire costs a burn; fires no longer
> move on a rest; the corridor fire has a sound. Where a line below says otherwise (sections 1, 4, 5, 6 rows 1-2, 8), that page is right. The measurements of the creep still stand; the counts per run are re-measured there.

Until now fire had no document of its own: it lived in `STAIR_BARRICADES.md` ("Hazard 3"), `THREE_RUN_ARC.md` ("Fires"), the round entries of `STATUS_LOG.md` and the comments of
`fire_field.gd`. This page reads the code as it is and says where it matches the plan, where it does not, and what the numbers are. **Nothing was changed by the audit** (the only code change of
this round is the enemies' fire intelligence, `scripts/fire_sense.gd`, below). Every number here was read off the scripts or measured headless on 2026-12-19; none of it was played.

**The model (owner, 2026-12-19, confirmed — do not change it, and do not add fuel):** a fire goes on, spreads to the floors above and below in the next runs, gets progressively worse, and burns
itself out. Within a run a fire only creeps and never dies on its own; it is put out by the player or it becomes a ruin in run 3. No fuel modelling: "that is a level of detail we don't need".

## 1. The model across runs (`world_state.gd`, Hazard 3)

- **Origins.** `_fire_origin_seeded(floor)`: 12 % of floors 2-29 (`FIRE_ORIGIN_CHANCE`), a pure function of the master seed, the same all game. Floors 30 and 1 never. Measured over 300 seeds:
  **3.37 origins per building**, and **96 % of buildings have at least one fire in every run**.
- **The front.** `fire_intensity(floor)` = the worst `age - distance` over every live origin (`age = run - 1`): the origin floor goes LIGHT, BLAZE, CHARRED over runs 1-3, its neighbours one run
  behind, and so on (`STAIR_BARRICADES.md` has the table). This is the owner's model exactly.
- **Putting it out.** `mark_fire_dealt_with(floor)` records an origin as dealt with only when that floor IS an origin and its field is fully out; its whole chain then stops for good
  (`fire_dealt_with`, saved). Dousing a floor the fire merely spread to does not stop the chain.
- **Census (300 seeds, floors 2-29, mean per building):**

| | LIGHT | BLAZE | CHARRED | floors on fire | longest unbroken run of fire floors seen |
|---|---|---|---|---|---|
| run 1 | 3.37 | 0 | 0 | 3.4 | 4 |
| run 2 | 5.37 | 3.37 | 0 | 8.7 | 13 |
| run 3 | 4.02 | 5.37 | 3.37 | 12.8 (46 % of the floors) | 25 |

  So by run 3 nearly half the building is burning or burnt, and a BLAZE floor (the only stage that could ever be "too heavy" to cross) turns up 3.4 times a building in run 2 and 5.4 in run 3.
  The "longest run" column is the worst single seed of 300, not a typical one.
- **Apartments** burn by proximity to the corridor fire (`apartment_fire_stage`: floor stage minus the flat's rank from the origin; a CHARRED floor is every flat charred, no loot). A flat's fire
  (`apartment_fire.gd`) is a NO-SIM, seeded scatter of spots placed once; it does not creep inside a run. A flat's fire the player has doused is "out" for that run only.

## 2. The corridor fire within a run (`fire_field.gd`, `building_floors._spawn_fire`)

A row of 26 cells of 42 px (x 150-1200), each with heat; a burning cell pushes `SPREAD_RATE` 0.05/s to each neighbour (scaled by that neighbour's fixed "terrain" 0.9-1.5), a cool cell loses
`COOL_RATE` 0.0425/s, ignition at 0.5. `BURN_RATE` is 0, so **a lit cell never burns out by itself**. Spawn: LIGHT = a seeded 2-5 cell patch at the origin (down stairwell 40 %, mid 40 %, arrival 20 %);
BLAZE = a floor-wide scatter of 1-2 cell clumps (measured 12-15 of 26 cells, 46-58 %); CHARRED = `char_all`, no fire at all. The creep is capped: **LIGHT 16 cells, BLAZE 26** (`spread_cap`).

**Measured creep, one lit cell, no one putting it out (seconds to N burning cells):**

| floor | 2 | 3 | 5 | 8 | 12 | 16 | 26 |
|---|---|---|---|---|---|---|---|
| 5 | 51 | 63 | 92 | 162 | 205 | 349 | 635 |
| 12 | 44 | 65 | 99 | 230 | 319 | 445 | 706 |
| 20 | 19 | 29 | 53 | 157 | 228 | 300 | 562 |

So a lone cell takes 20-50 s to catch its first neighbour and 5-7 minutes to reach the LIGHT cap of 16; a whole floor takes 9-12 minutes. **The text elsewhere is stale:** `STAIR_BARRICADES.md`
says "~1 cell every ~12 s" and the comment in `_spawn_fire` says "~15 s/cell"; the constants give 20-50 s to the first neighbour and roughly 20-30 s a cell after. (The numbers are fine; the words should be fixed.)

## 3. Every fire source, and how an enemy can ask about one

| source | node / group | the question it answers |
|---|---|---|
| the corridor's field | `FireField`, group `fire_field` | `is_burning_at(x)` (the cell), `fire_hot_at(x)` (the damage box, the drawn carpet pulled in `FIRE_BURN_INSET` 14 px) |
| a flat's fire | `ApartmentFire`, group `fire_field` | the same two names |
| a Molotov splash | `MolotovFire`, group `molotov_fire` | `in_fire(x, feet_y, burn)`; radius 105 px, bursts out in 0.55 s, burns 12 s with a 3.5 s fade |
| door-frame flames | `door_fire` decals | drawn only; cleared when the cell beside them is doused |
| the down stairwell's own flames | inside `FireField` (`_stair_fire_x`) | its own keep-out box in `fire_hot_at` |

`scripts/fire_sense.gd` is the one place that asks the first three together (`FireSense.burning_at`). **Since round 59 every kind that walks has it, each its own way** (the rows are in `data/enemy_kinds.json`,
the table in `docs/ENEMY_AI_TABLE.md`, `fire_sense_test`): it keeps clear of any of them, backs away from a splash, and runs when alight. **On the stairs (round 59):** nobody waits on a staircase that stood in the
fire when the run began (`WorldState.stair_in_fire`), and one that catches alight on the steps comes off them at once (`docs/Y_PLANES.md` §6).

## 4. What fire does

- **The player.** A burn tick lands every `FIRE_BURN_INTERVAL` 2.2 s inside the flames; two ticks are one health stage (4.4 s per stage). It lands only inside the drawn flames, and **running (sprint)
  through takes none** (owner round 49d). Smoke is atmosphere only (a haze that thickens with the fire; no choke damage, no forced crouch — the constants' comments in `fire_field.gd` that still say
  "crouch under it" are stale). A fire is a true light source (the dark zones read it).
- **Enemies.** Standing in the box lights them; a lit enemy hits for double, burns 1 health per `BURN_INTERVAL` 1.5 s (the plants lose 2, "fire doubles"), and a corpse that died alight smoulders.
  A weapon's fire (`WeaponAffliction`, 6 s) is the same fire. A Bloated that burns to death still bursts into its two halves (any death does). **They also react to it** (section 3)
  — the Servant since round 55, every kind that walks since round 59.
- **Things and places.** I found no code that burns anything a player carries or finds; a CHARRED floor has no loot (by the comments; the loot code was not read) and no wall extinguisher; a burning floor makes the merchant
  hide until it is out ("put it out and we'll trade"). Doors show flame decals and a tint; their state is untouched.

## 5. Putting it out

- **The Fire Extinguisher** (item 036, 5 uses, kitchen weight 2, rarity 2). One use is a jet in three waves over 1 s: 85 px behind the player to 175 px ahead = **260 px, about 6 cells**; it also
  douses a Molotov splash in reach, door flames and burning enemies in the span, and makes a normal noise. **Measured need** (greedy window of 260 px over the cells burning on a seeded floor):
  a LIGHT fire (4-5 cells) takes 1-2 uses; a BLAZE (12-15 cells) takes **3-5 uses, i.e. most or all of one full extinguisher**. A half-used one cannot clear a BLAZE.
- **The wall extinguisher.** One mounted by the lift on a seeded share of floors (`floor_has_extinguisher`, `EXTINGUISHER_FLOOR_CHANCE`), once per floor per run (a world drop; taking it is
  permanent), **never on a maintenance floor** (the maintenance door takes that wall) and never on a CHARRED one.
- **Dealing with an origin** (section 1) is the only way the next runs get easier; a floor put out by the player in run 1 never reaches run 2.

## 6. The plan against the code — departures to decide

| # | plan / expectation | code today | owner's call |
|---|---|---|---|
| 1 | `THREE_RUN_ARC.md`: "Together with strong barricades, fires create floors that CANNOT be descended by stairs — forcing the balcony route" | `is_stair_blocked` returns false on any fire floor ("a fire overrides a barricade (no doubling up)"): **a barricade and a fire never share a floor**, and a fire alone never blocks (item 2) | **open**: the BLAZE wall of `docs/FIRE_SUPPRESSION.md` makes a heavy fire a real block on its own; whether it may also stack with a barricade is not asked yet |
| 2 | Fire is "powerful and dangerous" | **No fire ever stops the descent**: sprinting through takes no damage, and the only walls are the merchant's shelter and the lost loot | **decided 2026-12-21**: a full-blown fire is a wall the player cannot cross, and the extinguisher stops only small outbreaks; proposed in `docs/FIRE_SUPPRESSION.md`, awaiting approval before code |
| 3 | Text: ~12-15 s a cell | measured 20-50 s to the first neighbour, ~20-30 s a cell after (section 2) | fix the wording; the numbers are the owner's call |
| 4 | Fire is a physical thing | the corridor fire is a **one-dimensional strip: damage and ignition read x only**, so a Seam hovering over the carpet catches fire like a walker and a body on the balcony plane burns by the corridor's x. (By reading the loop in `building_floors._process`, not seen in play.) Molotov splashes do check the floor line (`PLANE_TOL` 46 px) | a height check on the corridor fire for fliers / the balcony plane? |
| 5 | The automatic run-to-run advance | `STAIR_BARRICADES.md` still says "not yet built"; the three-run arc is built since, so that note is stale | doc fix |
| 6 | Enemies "understand fire" | every kind that walks does since round 59 (`docs/ENEMY_AI_TABLE.md` 3c) | the owner's playtest |

## 7. What this audit did not check

The look of any fire (engine captures exist from rounds 29-49, none new), fire sound (recorded and in the flats too since round 60, `docs/AUDIO.md`; nobody has listened to it), a flat's fire in play, the stairwell's
own flames, the HUD's smoke veil, how a whole run feels with 46 % of the building alight (run 3), and the existing `fire_test` / `molotov_test` / `building_floors_test` beyond running the first two green
this round. Run-to-run persistence of the creep (a snapshot restored only at the same stage) was read, not exercised.

## 8. Inputs for the suppression proposal (owner 2026-12-19: one fuse, one floor, within five floors of where you stand, chosen on a map; a heavy blaze forces the player back)

- The fuse stack is the maintenance room's (3 fuses, `MAINTENANCE_ELEVATOR.md`); maintenance floors are every third, and **never have a wall extinguisher**, so suppression and the wall canister sit on different floors.
- A suppressed floor must also decide the origin question: suppressing a spread floor stops nothing upstream (section 1); suppressing an origin should count as dealing with it. Proposed: the same
  rule as an extinguisher (`mark_fire_dealt_with` only for an origin).
- "Heavy" can be defined by measurement: a BLAZE needs 3-5 extinguisher uses (section 5), so a floor is a block when its stage is BLAZE and the player carries fewer uses than the burning cells need.
- The soft-lock proof needs, for every blocked floor: a way back up to a maintenance room, a fuse in hand or lying on a floor above, an extinguisher in reach, or a balcony flat the fire has not cut
  off. The bot and `softlock_test` can check it.
