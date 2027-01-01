# The Rot (floors 20-13): BUILT v1 (round 63; seen in engine captures, unplayed, unheard)

Owner: "work on the rot floors and rot variants". The stretch between the hotel's floors and the green ones goes off. The plants come after it and feed on it, so it thins out under them on 12, 11 and 10.

## The place

- **How much:** `scripts/rot.gd` (`level`, `room_level`), a pure function of (seed, floor, run). About 0.14 on floor 20 on the first morning, 0.54 on 13; 12 / 11 / 10 keep 55 / 32 / 15 % of floor 13's; more each run (nothing that was there goes away).
  A light fire leaves 40 % of it, a blaze none.
- **What:** `tools/art/rot.py` -> `assets/rot/`, 33 sprites: slime from the ceiling, mould over the wallpaper, damp climbing out of the skirting with the paper come away, wet crusts, shelves of fungus, puffballs, grey fur, slicks on the boards. (No toadstools: CLAUDE.md, the creature rule.)
- **Where:** the plants' own rules (`corridor_growth.gd`, `room_growth.gd`, `theme` = "rot"): never over a doorway, a window, a sign or a lamp; in a planned flat behind the furniture. Mould (`bloom`) is the rot's own kind: anywhere on a wall.
- **Order:** in a corridor straight above the painted wall (`CorridorRot`), so whatever hangs, stands or was left there is in front of it, and the plants lie over it. In a flat, `Rot` and `RotFront` beside `Growth` and `GrowthFront`.
- The plants' own plans did not move by a pixel (7,326 pieces compared with the commit before).

## The Rot Servant (`rotten`)

`scripts/enemy_zombie_rotten.gd`. Takes 25 / 35 / 45 % of the Servants' places on floors 20-13 by run, corridors and flats. Speed 32 (a Servant 40), health x 1.3, its blow is 2, burns half as fast again.

- **It smells blood.** Hurt twice or worse, and it comes to where you are without seeing you, through the dark and past any hiding place: from 200 px when Injured, 280 Wounded, 350 worse. It takes the scent again every 2.5 s. It is walking, not chasing: it still has to see you or
  find you before it strikes. **Treating the wound stops it.** That is the point of it: an injury is no longer something to carry about until later (the owner: not "so that injuries feel minor").
- **It calls.** Its cry when it finds you rouses the others from 340 px, twice a Servant's reach (`herd` in its row).
- The player says what it is doing once a run (two placeholder lines, `SMELL_LINES`).

### The ceiling (round 89; owner: "walk upside down on the ceiling too and drop down to attack players... drop behind the player"; BUILT, seen in captures, unplayed)

When it is hunting somebody 62-460 px off (chasing, smelling blood, or within 210 px by the light on them) it leaps up, runs along the ceiling at **190 px/s** (32 on the floor), passes over them, hangs **half a second** with a shake, a cry and a "!", and drops **58 px behind them**. It then needs 0.45 s to gather itself.

- **The answer:** hear it, turn round or step away. A drop on to the player counts as its blow. Hit up there (a shot), it falls and lies stunned 1.2 s.
- Two at most are up at once; each waits 11 s before going again; five seconds up there is the longest. Never over fire it could land in, never while somebody is hidden from it. Nothing solid hangs in the air; a floor left with one up there remembers it on the floor.
- Code: `enemy_zombie_rotten.gd` (`CEIL_*`); the ceilings are `ceiling_span()` in `building_floors.gd` (Y 251) and `room.gd` (Y 224 and a cornice). `rot_test -- --only=ceiling`.
- The two thoughts ("It's on the ceiling!", "Above me...") are placeholders.

## The Rot Bloated (`crawler_rotten`)

`scripts/enemy_zombie_crawler_rotten.gd`, `scripts/rot_burst.gd`. Takes 45 / 55 / 65 % of the Bloateds' places in the corridors (never a breach's nest). Speed 21 (a Bloated 26), health x 1.3, the same bite.

- **It swells, then bursts.** No halves come out. Killed, it fills where it lies for 0.75 s and goes: one stage of health off anybody within 62 px. Step back, or roll.
- **It leaves a slick** 92 px wide that halves your walking speed for 12 s (the Bulb's gloop with another picture). A roll is not slowed.
- **Killed alight, it only dies:** the gas has burnt off.
- It is dead, recorded and passable the moment it falls: leaving, saving or a fire in that 0.75 s loses nothing.

Both follow through an open door and on the stairs like the kind they came from. Neither can open one. Both have recordings of their own (`tools/cut_recordings.py`, CC0).

## Measured (`tools/fight_lab`, floor 16, a player who stands still, seconds from the first blow to Dying)

Servant 6.0, **Rot Servant 3.4**, Overgrown Servant 3.6, Bloated 3.2, **Rot Bloated 3.2**. Two Rot Servants 1.8, as two Overgrown.

## Not built

Rot in the stairwells and the maintenance rooms; anything the slicks and slime on the floor DO (they are only dressing; only the Bloated's slick slows); rot over the painted story rooms' own furniture.

Tests: `tests/rot_test.tscn` (`--only=level,walls,who,flats,smell,call,burst`).
