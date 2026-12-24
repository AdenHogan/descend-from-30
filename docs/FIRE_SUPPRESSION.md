# Fire suppression: the blaze wall, the canister and the sprinklers — BUILT v1 (round 55d, 2026-12-22)

The owner's decisions of 2026-12-22, over the 55c proposal (which is in git history, `74becc2f`): no fire on 27-30; the extinguisher **works** on a blaze but about three are needed; **any** lick left shuts the way;
**no reserve fuse**; fuses +3 %; a light fire is crossed for a burn toll; the sprinklers deal with **their own floor only**; no noise pull, a sound in the maintenance room; a mist on the flooded floor with its creatures as shadows.

## The rules, and where each lives

| Rule | Code |
|---|---|
| No fire ever on floors 27-30 (or 1), in any run; fires never climb or sink past 26 / 2. The dev menu can still light any floor | `WorldState.FIRE_FLOOR_TOP` / `FIRE_FLOOR_BOTTOM`, `fire_intensity` |
| Fires belong to the GAME, not to the building's shuffle: a rest or a pried barricade no longer moves, relights or removes one (it did, a bug: `shift_building` re-rolled `master_seed` and cleared the doused cells) | `WorldState.fire_seed()` |
| **A BLAZE is a wall.** Walking, sprinting, rolling and click-to-move all stop at the first drawn flame, and the character says so. One burning cell is still a wall. Never across a doorway (nothing is drawn there), and an ember left in one goes out with the last flame beside it | `FireField.walls()`, `hold()`, `_snuff_unseen()`; `Player._hold_at_blaze` |
| The stairs you arrive by are always clear (90 px). A burning stairwell shuts the banister beside it too | `building_floors.BLAZE_LANDING`, `FireField.set_ways` |
| Shut in with no stairs on your side (off a balcony, out of a lift, a fire that crept in behind)? You may run back toward the stairs **up**, burning as you go; never on down | `FireField.cut_off()` |
| **The canister:** a blaze takes 3 jets a cell, the flames dropping with each; a light fire 1, as before. Beaten-back flames are saved, so you can come back with another | `FireField.BLAZE_SPRAYS`, `spray_span`, `BEATEN` codes |
| **The toll:** the first touch burns at once (half a health stage), then every 2.2 s for as long as you are in it. The wait runs on in and out of the flames, so a dash over two patches is one toll. Sprinting and rolling no longer dodge it. Corridor, flats and Molotov alike | `scripts/burn_clock.gd` |
| **The sprinklers:** the red panel between the bench and the lift's box. [interact] opens a map of the floors within five; pick one, one fuse, that floor is out (corridor and flats). A refusal costs nothing and says why; the map opens without a fuse | `WorldState.flood_floor` / `flood_refusal` / `flood_floors`, `scripts/sprinkler_ui.gd`, `room.open_sprinklers` |
| Other floors burn on. Flood the floor a fire **started** on: it never burns there again and lights nothing new, but floors it had already lit carry on and get worse. Flood one it **crept onto**: the source can light it again next run | `floor_flooded`, `fire_origin_flooded` (both saved) |
| **The mist:** for the rest of that run. Creatures and survivors alike are dark shapes until about arm's length. Looks only: nothing sees or hears less in it. In the stair pan's backdrop too | `scripts/flood_mist.gd` |
| Fuse share of a maintenance room's node: 28 % -> 31 % (three points, out of "empty") | `room.MAINT_FUSE_SHARE` |

## Measured (`tools/blaze_census.tscn`, `fire_suppression_test`)

- Blazes a building: run 1 **0**, run 2 **3.0**, run 3 **4.8** (2000 seeds). 5 % of buildings have none in run 2 or 3.
- Putting a whole blaze out: **12.8 perfect jets on average (9-18) = 2.6 canisters** (24 floors).
- From the arrival stairs on 60 blazes: no canister, at least one flat door in reach on **53 %**; one canister, **100 %** (2.6 of 5 doors); right through with two **28 %**, with three **100 %**.
- Every floor that can burn (2-26) has a maintenance room above it within the pipes' reach.

## Accepted, not solved

A player with no fuse, no canister and no flat in reach must go back up and look for one. The owner chose this over a guaranteed fuse ("Fuses must be found in the wild"). Not measured: how often that search comes up empty.

## Placeholders and not built

- `sprinkler_flood.wav`, `mist_loop.wav` are cut from recordings since round 60, like the rest of the fire's audio (`docs/AUDIO.md` "The recorded sounds"); heard by nobody yet. The corridor fire crackles as well (it was silent until this round), a burning flat since round 60.
- A flat's own fire is not a wall (it has no route to shut). The descent bot does not know the wall, so `docs/BOT_RUNS.md` numbers predate it.
- Art: `tools/art/sprinkler_panel.py` (in the gate).
