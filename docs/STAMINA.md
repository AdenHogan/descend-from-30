# Stamina: a resource, not a timer (round 54c)

**Status:** stage A (the rules core, the four characters, the collapse) and stage B (a flat door's boards, the banister jump over a stairwell barricade) are BUILT; stages C (upgrades, items, the Adrenaline surge), D (the bar's look) and E (the bot's balance sweep) are still to do. Every number lives in ONE table, `scripts/stamina_rules.gd`; `WorldState` folds a character's or an upgrade's modifier on top; `player.gd` applies it per frame. `tests/stamina_test.gd` pins all of it.

## Why (the owner, 2026-12-11)

> "I think the push has a bit too much punishment to it. If I use just a fraction of my stamina push won't activate and it feels punitive. I also feel like the way stamina replenishes it's still not enough of an issue to require ice packs… I'm starting to wonder if stamina, like health, should be a depletable resource that can only be replenished by rest states and items rather than just let it regen."

> "…as it is currently I can get my pushes and attacks in and then move away from the enemy aggro range so I can regen to max. It's lazy and takes the stress out of managing health and stamina."

So: stamina is spent by actions, and comes back from only three places: **rest** (a merchant floor's rest slot, and a full bar at the start of every run), **items** (the Ice Pack), and a small **reserve refill** that exists so the character is never stranded.

## The rules

- **The bar is 100 points** (the old scale, so every existing "+30 max stamina" keeps its meaning). The bottom **20** is the **reserve** ("the emergency section"); the line is `WorldState.get_reserve_line()`.
- **Costs** (`StaminaRules`): a shove **16**; a swing **7 / 10 / 13** (knife / sword / bat: all under a shove, "so the player can keep the movement and action going"); walking at the combat pace **1 a second**; running **3 a second** (per distance that is 1.5x a combat walk, because a run is twice as fast); walking in the scavenge stance is free; a rope climb **12**; the dive roll costs what a shove costs.
- **5 x 16 + 20 = 100**: five shoves from a full bar, and one emergency shove out of the reserve.
- **The sliver.** A swing, a shove, a roll or a climb needs its cost **+ 1 point** (`StaminaRules.can_pay`) and can never be what empties the bar. An emergency shove from a full reserve leaves 4 (the Tenant 8, the Super 2). So a collapse only ever comes from running out of breath, never from fighting. A shove "must never activate the exhaustion but should be very very close to it".
- **The refill.** In the reserve (stamina at or under the line) and **only in the scavenge stance**, stamina refills at **4 a second**, from the first frame (no pause), up to the line and no further. Above the line nothing refills it. Standing still in the combat stance does not refill (the owner's rule that a player must "switch to scavenge mode" to recover). A collapse refills the same way while the character lies there.
- **The collapse.** Running or combat-walking can spend the reserve all the way to zero. A step that takes the bar to **zero** is a collapse (`Player.is_exhausted`): about 3 seconds on the floor, no movement, no swing, no shove, no stance change, nothing answers an [interact] press, the things can still reach (and hurt) them. They get up in the **scavenge stance** with what refilled meanwhile (about 12, still inside the reserve). Standing at an empty bar is not a collapse: zero is reached by moving. God mode never collapses.
- **Every action the game requires must be payable from the reserve** (the climb, the shove, a swing). Optional work is not: see barricades.
- **The bar always holds the reserve and one shove** (`get_max_stamina` floors at `line + shove`), whatever drawbacks stack on it.
- **Overload** (a load with no backpack) still halves the bar, but putting the load down no longer sends stamina to FULL: the bar gets its size back and nothing else (that was a free refill).
- **A max-stamina perk hands over the points it adds** (stamina only comes back by rest and items now); a drawback that shrinks the bar cuts what stood above it.
- **The Ice Pack** is 2 uses of 25 points each (it was 35 % of the bar a use); it is not burned at a full bar.

## The four characters

| | Shove | Swing (bat) | Run | Reserve | Emergency shoves | Leaves after them | Shoves in a full bar |
|---|---|---|---|---|---|---|---|
| Joe (the Tenant) | **12** | 11.05 (-15 %) | 3 | 20 | 1 | 8 | 8 |
| Vivianne (the Neighbour) | 16 | 13 | **2.4** | **36** | **2** | 4 | 6 |
| Alex (the Super) | **18** | **9.1 (-30 %)** | 3 | 20 | 1 | 2 | 5 |
| Amina (the Nurse) | 16 | 13 | **2.0** | 20 | 1 | 4 | 6 |

Each character's package is meant to be worth roughly the same 8-10 % of a typical spend in their own style (an unmeasured guess until the bot sweep, stage E). Vivianne's price is built in: the refill is still 4 a second, so filling her 36 takes 9 seconds, and only 64 points sit above her line (four bare-handed barricade tears a bar). Joe's old "two shoves from a full bar" and Vivianne's "+15 % regen" are gone. The owner wrote "Aaron" for the Super and "less push": read as Alex, and as dearer pushes (see `docs/CHARACTERS.md`).

## Barricades (stage B; BUILT)

- **A flat's barricaded door is OPTIONAL work** (`door.gd`). Tearing the boards off costs what a shove costs bare-handed (`WorldState.push_cost()`: 16, Joe 12, Alex 18) and half of that with a tool, paid only from stamina **above the reserve** (`StaminaRules.can_pay_above_reserve`: `stamina - what is left to pay >= the line`): in the reserve the character is locked out, tool or no tool (the prompt reads *"Barricaded  Too winded to tear it down"* and the press says *"I haven't got the strength to spare for this."*). From a full bar that is five bare-handed removals (100 -> 20) or ten with a tool. It is **paid as the work is done** (the share of the job done this frame), so a job picked up again is never charged for what is already torn off (the old code re-charged the whole banked fraction on its first tick: a resumed removal paid twice); if the bar can no longer pay it from above the line mid-job (something took the stamina), the work stops there and what is done is banked. God mode is exempt. `BARRICADE_STAMINA_FRACTION_*` and the old "3 bars to start" gate are gone. `stamina_test._test_door_boards` pins all of it (10 mutations, all killed).
- **A stairwell barricade must never lock progress.** There is no crowbar in the maintenance rooms (the owner's call: option 2). The hand-pry route already existed (18 s, loud, costs a rest slot and a building shift, you arrive drained: `PRY_EXHAUST_FRACTION`, no stamina gate); stage B adds the second way: on a down stairwell the pile now sits **on the steps** (one crate wide, three high, toward the wall: `barricade_prop.gd` `on_steps`), the banister beside it stays in view, and the **banister jump is allowed over a barricade** (`stairwell.vault_refusal` no longer refuses it): 1-2 states of injury and nothing else (no building shift, no rest slot, no spent bar), the barricade stays up for the climb back UP, and the first press says *"The stairs are choked, but the banister's clear. A long drop - press [W] again to jump."* A Soft Landing perk (stage C) will take a state off the fall. `docs/STAIR_BARRICADES.md` 2c; `banister_test` (a live jump over a real seeded barricade), `building_floors_test` (the pile measured against the banister zone and the walls).

## Upgrades (stage C)

New: Steady Breath (reserve +8), Deep Reserve (+16, a second emergency shove; rare), Easy Pace (combat walking costs half), Brace (shoves and board-tearing cost 25 % less), Cold Hands (Ice Packs restore 50 % more), Soft Landing (one state less on any drop). New boon: Last Gasp (the first collapse after each rest does not happen: you stay up on 1 point). The workbench proc `X_wind` (Second Wind) gives back a swing's cost on a kill, never more. **Adrenaline Junkie** (`U_db_regenslow`) becomes: starting a run while in the reserve makes running free for 10 seconds (the bar glows, then flickers for the last 2), then it wears off and needs a 60 second cooldown; pushes, combat walking and the roll still cost; it keeps its -15 % move speed as its price. The old max-stamina perks get smaller steps (they are much stronger now) and the old regen perks only speed the reserve refill, so they get cheaper.

## Art (placeholders)

The collapse's pose is a **placeholder**: Joe's doubled-over `dying_idle` clip, everyone else's template crouch. A real "exhausted" clip is a Pixel Lab job: about one generation for Joe and about five for the cast. The free trial has 0.75 of 40 generations left, so it waits for the owner's subscription (Steam's AI disclosure applies). The bar is code-drawn for now; the owner will rework it with the Pixel Lab pass. Keep the bar's logic (`hud_stamina.gd`'s `set_values`) apart from its look.

## What is tested

`tests/stamina_test.gd` (the table, the four characters' numbers, what moving costs, the refill rules, the sliver on shoves / swings / rolls, the collapse, the bar's floor, perks' points, overload, the Ice Pack, the climb), with the old suites' stamina checks (`roll`, `character_stats`, `balcony`, `backpack`, `stair_transition`) moved to the new rules. Every rule above was mutation-checked: a deliberately broken rule fails the suite (22 mutations; the one that survives is the redundant second guard on a swing from the floor).

## Open for the owner

- The numbers are my judgement from the owner's examples and the code (the owner delegated them); the bot sweep (stage E) will retune them until the four characters finish within about 10 % of each other, and the owner remains the judge of the feel.
- Against a single slow walker (40 px/s) the reserve is a retreat-and-recover: a scavenge walk (80 px/s) outpaces it. It bites with crowds, fast creatures and dead ends: a watch item for the sweep.
- The dive roll is priced as a shove; the owner may want it dearer.
- Whether the dead should hear a collapse (it makes no noise today).
