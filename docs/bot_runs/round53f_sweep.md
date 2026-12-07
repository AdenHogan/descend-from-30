# Round 53f sweep - the broader sweep after the end-of-flat fix, read with the bot

Owed since round 53e (*"after the end-of-flat fix no bot was re-swept"*). The bot (`tools/bot_run.tscn`, see `docs/BOT_RUNS.md`) was swept over seeds **101-108** in the two scavenging configurations (`need`: loot while the kit is short;
`safe`: the same, never enters a breach room): **16 playthroughs = 48 characters**, on `efdbe58a` (the tree with the end-of-flat fix and the arbiter-aware bot). Raw tables, unedited: `round53f_summary.md`.
Per-run reports are not kept. Sweep runs are **not deterministic across invocations** (same seed, same config, a different life), so a clean sweep is evidence, never proof.

## Result

| config | characters | deepest floor, median by run (1 / 2 / 3) | max by run | reached the lobby | died | stuck / timed out |
|---|---|---|---|---|---|---|
| `need` | 24 | 22 / 22 / 24 | 25 / 24 / 26 | 0 | 24 | 0 |
| `safe` | 24 | 20 / 22 / 24 | 25 / 23 / 26 | 0 | 24 | 0 |

All 16 playthroughs exited 0; none of the 16 logs holds a `SCRIPT ERROR`, a `Parse Error` or an exit-leak line. 426 + 473 flats and 37 + 44 maintenance rooms were scavenged.
The shape is the shape of every earlier sweep (`docs/BOT_RUNS.md`, `round53e_sweep.md`): the scavenging bot dies on floors 19-26 with its kit worn down (the gun empty by floor 25 in 19 of 24 `need` characters, by floor 24 in 23 of 24 `safe`);
nobody reaches the lobby or floor 15. **The bot's numbers are the bot's** - it cannot read a room, hide, or choose a fight - so this sweep is a bug finder, not a balance measurement (`docs/BALANCE_AUDIT_2026-11-04.md` is the balance read).
No `DOOR_TIMEOUT`, no `FUSE_NO_EFFECT`, no `DOOR_WONT_OPEN`, no stall of the 53e kinds.

## The anomalies (what each was, and what became of it)

| anomaly | what it was | status |
|---|---|---|
| `ANCHOR_UNREACHABLE` x3, `NO_PROGRESS`, `ROOM_LONG` - flat **2405**, floor 24, run 2 (seed 101, `need` and `safe`), the kitchen sink | a stall that stood for the whole 150 s. Cause (replayed with `--apt=2405 --start-run=2 --start-floor=24 --seed=101 --trace`, the worn life seeded: hurt, no hammer, no first aid, an empty gun): **a Servant in `attack` bites a hiding survivor 229 px beyond the sink** (the game's `Survivor_hider`, bitten for as long as anyone watches). The bot's threat rule counted any `attack` / `chase` body within 220 px as "busy with us"; a bot with no working melee weapon then `_brawl`s toward the door, which takes it 9 px OUT of the rim; the held move key cancels the click-move (`player.gd`); the retarget 4 s later walks it back over the rim; for ever | **the bot**, fixed: `bot_loot._across_our_lane` - a body busy with a survivor only counts when it stands between the player and where the bot is going (the node, or the way out while leaving), with a node's width of slack. Verified in the reproducing scenario (before: stalled at the rim; after: the node searched). The GAME side - a Servant biting a hiding survivor for ever - is the 49n OPEN row (`docs/BUG_LEDGER.md`), now with this concrete example |
| `TAKE_NO_EFFECT` x4 - **016 Bullets** (floor 26 flat 2604 in `need_106` and `safe_106`, floor 21 flat 2103, floor 24 flat 2401; every bag held a gun and exactly one free slot) | **the take landed** - the five rounds went into the pockets - and **the bot's own kit upkeep loaded them into its empty gun 2 ticks later**, inside the 0.25 s window of the take check, so the bag came out exactly as it went in (and the check's signature did not include a magazine). Proved by replaying 2604 under seed 106 with the bag seeded as the sweep's: the check printed `before ...004:1:8:0...` / `now ...004:1:8:5...` - the same bag, the magazine 0 -> 5 | **the bot**, fixed: `_inv_signature` carries each stack's `mag_count`. (A direct probe of `take_found_ammo` shows the pockets take a small bundle when a slot is free - the game is not at fault. The earlier `TAKE_NO_EFFECT` of sweep 53, 016 at `anchor_living_armchair`, floor 24, is very probably the same thing: *not shown*.) |
| a **Molotov** (039) taken from the sink "vanishes" two ticks later - found in the 2405 replay, not in the sweeps | the same shape: `maintain_kit` rule 3 (three of the dead coming, none on us yet: burn them) threw it at once (a `THROW` event in the report; a stack print in `WorldState.remove_from_inventory` showed `_throw_can <- use_item <- maintain_kit`, temporary, reverted) | **the bot**, fixed: the kit upkeep records what it threw and when; `_verify_take` counts a take of THAT id thrown after THAT press as landed (a take that did nothing still fails the check) |
| `DROP_NOT_TAKEN` x1 - need run 2, floor 25: a 036 (extinguisher) drop 44 px from the player, a free slot in the bag, three presses, it stayed | **not explained.** The stall report lists the drop as the only `ready` member of the arbiter at the fourth try, the nearest by distance (the arbiter compares distance first, rank only at a tie); `_try_pickup` would have taken it (`add_instance_to_inventory` has room); no `--trace` was on, and a re-run at that floor is not the same life | open, **seen once in 16 playthroughs**; if it comes back run it with `--trace` (the bot logs `drop <id> at <x> (player <x>), nearby=...` every 4 s) and read `interact_members` |
| `SAVE_LOAD_DRIFT` x1 - run 3 floor 27: stamina 111.9 -> 111.8 after save + load | a 0.1 difference in one float; nothing else drifted | not looked at (cosmetic) |

## Tool changes made on the way

* `bot_run.gd` now **prints `[WARN] unknown flag ...`** for a flag it does not know. `--apts=2405` (the plural) was ignored without a word for six probes and the bot walked every flat instead of the one: the flag is **`--apt=<id>`**, the singular (`--apt=2405,2406` for several).
* `bot_loot.gd`: `_across_our_lane`, the magazine in `_inv_signature`, the kit-throw record (all described above). **No file of the game changed** (`scripts/`, `scenes/`, `data/`, `tests/` are untouched by this round); the bot has no suite, so a bot run is the only check: the replays above and a clean 1016 s smoke run of the final tree (`--seed=101 --start-floor=29 --loot=need`: no script error, no leak line).

## Coverage the bot did not reach (this sweep)

An elevator ridden, a weapon tuned, something sold, something mended with a toolbox (`need`); a Molotov thrown and a breach room entered (`safe`, the second by design). The suites cover these; the bot does not.
