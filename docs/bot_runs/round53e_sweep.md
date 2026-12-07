# Round 53e sweep - the bug-fix pass, read with the bot

Question (owner, 2026-12-07): *"go through the open list of remaining items and not-checked things so we can clean up the todo list. Maybe do a bug fix pass too."*

The bot (`tools/bot_run.tscn`, see `docs/BOT_RUNS.md`) was swept over seeds 101-104, in the two scavenging configurations (`need`: loot while the kit is short; `safe`: the same, never enters a breach room).
Five sweeps were run as the bot was made to agree with the game (`sweep53` first, then `b`, `c`, `d`); this file records the **last** one (`sweep53e`: 8 playthroughs = **22 characters**), on `5f0c7a4a` plus the fixes below.
Raw tables, unedited: `round53e_summary.md`. Per-run reports are not kept. Sweep runs are **not deterministic across invocations** (same seed, same config, a different life), so a clean sweep is evidence, never proof.

## Result

| config | characters | deepest floor, median by run (1 / 2 / 3) | reached the lobby | died | stuck / timed out |
|---|---|---|---|---|---|
| `need` | 12 | 22 / 22 / 24 (max 25) | 0 | 12 | 0 |
| `safe` | 10 | 22 / 24 / 24 (max 25) | 0 | 10 | 0 |

Same shape as every earlier round (`docs/BOT_RUNS.md`, `round49n_sweep.md`): the scavenging bot dies on floors 20-25 with its kit worn down (the gun empty by floor 26 in 9 of 12 `need` characters); nobody reaches the lobby or floor 15.
220 + 158 flats and 20 + 14 maintenance rooms were scavenged; 62 % / 54 % of the nodes opened held something and the bag was full for most of what was left (333 + 209 items).
**The bot's numbers are the bot's** - it cannot read a room, hide, or choose a fight - so this sweep is a bug finder, not a balance measurement (`docs/BALANCE_AUDIT_2026-11-04.md` is the balance read).

## What the pass found (and what became of each)

| finding | what it was | status |
|---|---|---|
| **A loose drop was not in the interact arbiter's group** (`world_drop.gd`) - `DROP_NOT_TAKEN` / `TAKE_NO_EFFECT` / a hidden bot / a loop at flat 2901 / the floor-25 shop stall | every OTHER answerer (door, body, lift, fuse box, a hiding place) asks the group for a nearer member before it takes a press; a drop was not in it, so those could not see it and whichever node was processed first took the press (a door beside a nearer drop could open instead of the drop being taken, or the other way round, by tree order). | **FIXED** (`world_drop.gd` joins `InteractArbiter.GROUP`); `floor15_test` (a behaviour block + a lint: every script that calls `InteractArbiter.take(` also joins the group) and `stealth_test --only=drop`; mutation-checked (removing the line turns all three red) |
| **A player standing in the last ~10 px at either end of a flat cannot be bitten** (`safe_104`, run 2, floor 17, flat 1703: pinned 30+ s, a Servant 46 px off in `chase`) | `Room._contain_the_dead` holds an enemy's DRAWN body between the wall feet, which keeps a Servant's origin ~60 px from the foot; the player may stand 13 px from it. For the last ~10 px nothing that bites could reach: a corner that was safe from everything. | **FIXED** (`END_REACH_SLACK`: the limit gives way as far as the player at the end needs, by the enemy's own `attack_reach()`); new suite `flat_end_reach_test` (35 checks; flats 1703 and 1702, standard / Deep / Bloated / Chimera, a two-room flat); five mutations all caught. **Not re-swept** after the fix: the proof is the test, which rebuilds the measured flat. |
| `FUSE_NO_EFFECT` x61, `DOOR_WONT_OPEN`, `DROP_NOT_TAKEN` (sub-pixel ties), a livelock at a previous character's body at a door's x | the bot pressed [interact] standing at a spot where the arbiter's nearest answerer was a different thing (its own discard beside the fuse box; a body at the door's exact x) | **the bot**, not the game: `step_up_if_beaten`, a pack-close after 1.5 s, stall reports that list the arbiter's members. The arbiter's "nearest wins, then rank" is by design (`docs/STEALTH_SPACES.md`); the one owner question it leaves is below |

## What is still open from the sweep

* `DOOR_TIMEOUT` on floor 21's maintenance room (`need_101` in `sweep53d`, `safe_101` in `sweep53e`): Servants in `attack` around a **fleeing survivor** block the corridor to the maintenance door - the existing 49n OPEN row (`docs/BUG_LEDGER.md`), a game-behaviour question (do survivors flee into a crowd?), not a crash.
* "No way down in 150 s" characters (5, floors 24-29, `blocked=false`, in `sweep53` only) and one `TAKE_NO_EFFECT` (016 at `anchor_living_armchair`, floor 24): **none in the four sweeps since, 22 characters in the last** - the first sweep's bot predates its first fixes, so bot-side is likely, but the cause was never established: *not explained*, not fixed. The other stall of the early sweeps, "could not leave 2802" (seed 102's floor-28 flat: `sweep53` safe, `sweep53b` need + safe), looks like the hidden-in-a-sofa case of the drop fix - the same flat was entered 3x in each of the last three sweeps and left every time - but was not replayed.
* With a full bag, a drop nearer than a door / lift / fuse box answers "Inventory full." and takes the press (nearest wins). Owner decision, see `docs/HANDOFF.md`.

## Coverage the bot did not reach (this sweep)

An elevator powered or ridden, a weapon tuned, something sold, something mended with a toolbox, a Molotov thrown (`safe`), a key used (`safe`), a breach room entered (`safe`, by design). The suites cover these; the bot does not.
