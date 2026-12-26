# Stamina: a resource, not a timer (round 54c)

**Status:** stage A (the rules core, the four characters, the collapse), stage B (a flat door's boards, the banister jump over a stairwell barricade) and stage C (the upgrades, the Adrenaline surge, Last Gasp, the Ice Pack) and stage D (the bar's look, code-drawn for now) are BUILT; stage E (the bot's stamina brain and a balance look) is BUILT with a thin sample (see "The bot"). Every number lives in ONE table, `scripts/stamina_rules.gd`; `WorldState` folds a character's or an upgrade's modifier on top; `player.gd` applies it per frame. `tests/stamina_test.gd` pins all of it.

## Why (the owner, 2026-12-11)

> "I think the push has a bit too much punishment to it. If I use just a fraction of my stamina push won't activate and it feels punitive. I also feel like the way stamina replenishes it's still not enough of an issue to require ice packs… I'm starting to wonder if stamina, like health, should be a depletable resource that can only be replenished by rest states and items rather than just let it regen."

> "…as it is currently I can get my pushes and attacks in and then move away from the enemy aggro range so I can regen to max. It's lazy and takes the stress out of managing health and stamina."

So: stamina is spent by actions, and comes back from only three places: **rest** (a merchant floor's rest slot, and a full bar at the start of every run), **items** (the Ice Pack, and a little from a First Aid Kit or Painkillers), and a small **reserve refill** that exists so the character is never stranded.

## The rules

- **The bar is 100 points** (the old scale, so every existing "+30 max stamina" keeps its meaning). The bottom **20** is the **reserve** ("the emergency section"); the line is `WorldState.get_reserve_line()`.
- **THE FAIRNESS DIAL (owner, 2026-12-26, a TEST).** After two playtests the same night: *"stamina ran out way too fast that it went from a manageable part of the game design to overwhelmingly not great in practice. Stamina needs to be something the player has in mind but not something that needs to be actively micromanaged all the time. Let's run a test where we half the numbers on everything and see where that leaves us."* `StaminaRules.COST_SCALE` (**0.5**; 1.0 is the old game) multiplies every COST below. What comes BACK is not scaled (the bar, the reserve and its refill, Ice Packs, First Aid Kits, Painkillers, rests), so a full bar and every item go twice as far. Turn that one number when the next testers have played; the tests follow it.
- **Measured, old costs against new** (2026-12-26, `bot_sweep.py --configs human`, seeds 101-104, 12 characters each): time spent in the reserve 62 % -> **39 %**, collapses 6 -> **1**, stamina spent a kill 10.9 -> 7.5; floors descended 11.1 -> 12.0 and hits taken a kill 0.31 -> 0.38, both inside the noise of 12 lives. So it bites less often without making the bot live longer. The bot walks in the free scavenge stance whenever it can; a person who stays in the combat stance was paying far more.
- **Costs, before the dial -> now:** a shove 16 -> **8**; a swing 7 / 10 / 13 -> **3.5 / 5 / 6.5** (knife / sword / bat: all under a shove); walking at the combat pace 1 -> **0.5 a second**; running 3 -> **1.5 a second**; a rope climb 12 -> **6**; a flat's boards by hand 20 -> **10**; walking in the scavenge stance is free; the dive roll costs what a shove costs. **Elsewhere in this page a price with no dial beside it is the price BEFORE it.**
- **10 x 8 + 20 = 100**: ten shoves from a full bar, and two emergency shoves out of the reserve (five and one before).
- **The sliver.** A swing, a shove, a roll or a climb needs its cost **+ 1 point** (`StaminaRules.can_pay`) and can never be what empties the bar. So a collapse only ever comes from running out of breath, never from fighting. A shove "must never activate the exhaustion but should be very very close to it".
- **The refill.** In the reserve (stamina at or under the line) and **only in the scavenge stance**, stamina refills at **4 a second**, from the first frame (no pause), up to the line and no further. Above the line nothing refills it. Standing still in the combat stance does not refill (the owner's rule that a player must "switch to scavenge mode" to recover). A collapse refills the same way while the character lies there.
- **The collapse.** Running or combat-walking can spend the reserve all the way to zero. A step that takes the bar to **zero** is a collapse (`Player.is_exhausted`): about 3 seconds on the floor, no movement, no swing, no shove, no stance change, nothing answers an [interact] press, the things can still reach (and hurt) them. They get up in the **scavenge stance** with what refilled meanwhile (about 12, still inside the reserve). Standing at an empty bar is not a collapse: zero is reached by moving. God mode never collapses.
- **Every action the game requires must be payable from the reserve** (the climb, the shove, a swing). Optional work is not: see barricades.
- **The bar always holds the reserve and one shove** (`get_max_stamina` floors at `line + shove`), whatever drawbacks stack on it.
- **Overload** (a load with no backpack) still halves the bar, but putting the load down no longer sends stamina to FULL: the bar gets its size back and nothing else (that was a free refill).
- **A max-stamina perk hands over the points it adds** (stamina only comes back by rest and items now); a drawback that shrinks the bar cuts what stood above it.
- **The Ice Pack** is 2 uses of 25 points each (it was 35 % of the bar a use); it is not burned at a full bar.
- **A First Aid Kit gives back 16 when it heals** (owner, 2026-12-25: "some health items are versatile and offer stamina replenish too"): two shoves, two cells of the bar (one before the dial). **Painkillers give back 8 a use**, one cell (owner, the same day: "a smaller amount on painkillers"); a bandage only heals and an Ice Pack only gives stamina, and those two are the common finds: whatever does both is rarer, in the rooms and on the things (`stamina_test`). `StaminaRules.HEAL_BREATH` is the table, by item id. The kit is still not spent at full health, a half-strength one gives half, and Cold Hands is for Ice Packs only.

**What it comes to in play** (round 60, 30 bot lives; `docs/ENEMY_TUNING.md` 3): about 480 points spent in a life, 11 a kill, 58 % of the life at 20 or under. It is what ends a run now. The options, one of them measured (a refill of 6 a second), are there; nothing was changed.

## The four characters (prices before the dial: halve every shove, swing and run)

| | Shove | Swing (bat) | Run | Reserve | Emergency shoves now | Shoves in a full bar now |
|---|---|---|---|---|---|---|
| Joe (the Tenant) | **12** | 11.05 (-15 %) | 3 | 20 | 3 | 16 |
| Vivianne (the Neighbour) | 16 | 13 | **2.4** | **36** | **4** | 12 |
| Alex (the Super) | **18** | **9.1 (-30 %)** | 3 | 20 | 2 | 11 |
| Amina (the Nurse) | 16 | 13 | **2.0** | 20 | 2 | 12 |

Each character's package is meant to be worth roughly the same 8-10 % of a typical spend in their own style (an unmeasured guess until the bot sweep, stage E). Vivianne's price is built in: the refill is still 4 a second, so filling her 36 takes 9 seconds, and only 64 points sit above her line (four bare-handed barricade tears a bar). Joe's old "two shoves from a full bar" and Vivianne's "+15 % regen" are gone. The owner wrote "Aaron" for the Super and "less push": read as Alex, and as dearer pushes (see `docs/CHARACTERS.md`).

## Barricades (stage B; BUILT)

- **A flat's barricaded door (rebuilt 2026-12-26, owner: "a bit of a softlock if a player cannot remove barricades without a weapon. We should at least allow stamina to be used... at a full 20 points, meaning it can be used once with our emergency replenish stamina too").** Bare hands: **20 points for everybody, 10 with the dial** (`StaminaRules.BOARDS_COST`; Brace and a character's cheaper shove do not touch it), and a FULL RESERVE always pays for one door, two with the dial (`can_tear_boards`); it stops at the sliver, never a collapse. Short of that the prompt says "Catch your breath first". A weapon or a screwdriver in the hand: **no stamina**, wear instead: two uses of a weapon, ONE of the screwdriver's five. Clothes, a rope, a fuse and the crowbar are not tools for this: with one in the hand the work is bare-handed and it is not used up (`door.pries_boards`). The reserve does not refill while bare hands are on the boards (`WorldState.hold_refill`). Paid as the work is done, so a job picked up again is never charged twice, in stamina or in wear; a tool that breaks on the last board still clears the way. **What is behind the boards:** a locked door is still locked; a door that was only shut now stands OPEN (it used to need a weapon to force, so somebody with none paid for the boards and still could not get in). This replaces the 2026-12-11 rule that the reserve locks you out. `stamina_test._test_door_boards`.
- **A stairwell barricade must never lock progress.** There is no crowbar in the maintenance rooms (the owner's call: option 2). The hand-pry route already existed (18 s, loud, costs a rest slot and a building shift, you arrive drained: `PRY_EXHAUST_FRACTION`, no stamina gate); stage B adds the second way: on a down stairwell the pile now sits **on the steps** (one crate wide, three high, toward the wall: `barricade_prop.gd` `on_steps`), the banister beside it stays in view, and the **banister jump is allowed over a barricade** (`stairwell.vault_refusal` no longer refuses it): 1-2 states of injury and nothing else (no building shift, no rest slot, no spent bar), the barricade stays up for the climb back UP, and the first press says *"The stairs are choked, but the banister's clear. A long drop - press [W] again to jump."* A Soft Landing perk takes a state off the fall (stage C). `docs/STAIR_BARRICADES.md` 2c; `banister_test` (a live jump over a real seeded barricade), `building_floors_test` (the pile measured against the banister zone and the walls).

## Upgrades (stage C; BUILT)

Every perk below is an ordinary entry in `WorldState.UPGRADE_POOL` or `Progression.RUN_BOONS` (modifier lists folded by `_apply_stat`, never a direct write), so the merchant offers them, the bot prices them and `docs/PERKS.md` (generated) lists them.

| Perk | What it does now | Rarity / desirability |
|---|---|---|
| Second Wind / Marathoner / Iron Lungs | +10 / +20 / +35 max stamina (were +15 / +30 / +50: a point is worth far more now that only rest and items bring it back) | w 6 / 4 / 2, d 2 / 3 / 4 |
| Big Lungs (boon) | +25 max stamina (was +40) | d 3 |
| Quick Recovery / Deep Breaths / Catch Your Breath (boon) | the RESERVE refills 25 % / 50 % / 60 % faster: they no longer touch anything above the line, so they are cheap now | d 1 / 2 / 2 |
| **Steady Breath** | +8 reserve (the part that refills by itself) | w 4, d 3 |
| **Deep Reserve** | +16 reserve (a second emergency shove for Joe and Amina; Alex, whose shove costs 18, needs Steady Breath as well) | w 2, d 4 |
| **Easy Pace** | walking in the combat stance costs half | w 3, d 3 |
| **Brace** | a shove, the dive roll and tearing off boards cost 25 % less (stacks with Brawler) | w 3, d 3 |
| **Cold Hands** | an Ice Pack restores 37.5 instead of 25 | w 3, d 3 |
| **Soft Landing** | any drop (the banister, a balcony jump, a slip) hurts one state less, never under none | w 3, d 4 |
| **Last Gasp** (boon) | the first collapse after each rest does not happen | d 4 |
| **Adrenaline Junkie** (drawback) | see below; keeps its -15 % move speed as the price | w 2, d 3 |

- **The reserve is capped at half the bar** (`StaminaRules.RESERVE_MAX`, 50). Without the cap the Neighbour (36) with both reserve perks would sit at 60, and a reserve that big stops being "the emergency section". `get_max_stamina` still floors at `line + shove`, so the bar always holds both.
- **Adrenaline Junkie.** The first run frame taken **in the reserve** (stamina at or under the line, with breath left) while the perk is off cooldown starts a **surge**: for 10 seconds running costs nothing (`WorldState.run_is_free()`), then it wears off and a 60 second cooldown starts that same step. Combat walking, shoves and the roll still cost, a surge only frees a run INSIDE the reserve (an Ice Pack that lifts the bar over the line ends the free running while the clock keeps counting), and the crash is real: ten free seconds on three points, then the run dries them out and they collapse. The clock ticks in EVERY state (a collapse, a hiding place, a switch of stance: `Player._physics_process` ticks it before anything can return), a rest settles it (no surge, no cooldown), and it is never saved (a load starts it at rest). The bar's glow and its flicker for the last 2 seconds (`StaminaRules.SURGE_WARN`) are stage D.
- **Last Gasp.** With the boon, the first time running out of breath would floor the character after a rest, it does not: they stay up on ONE point (the sliver), out of the run and into the **scavenge stance** (otherwise the next frame of running would spend the point and floor them anyway), the reserve starts to refill at once, and they are told *"Last gasp - still on your feet."* A rest and a new game re-arm it; a save keeps it spent (`last_gasp_armed`).
- **Second Wind, the workbench proc `X_wind`.** A kill has a chance (30 % + 5 % a tier) to give back **one swing's cost**, never a share of the bar; a gun's kill gives back a knife's swing (`StaminaRules.wind_weapon`). It cannot refund more than the swing cost.
- **The Ice Pack.** Two uses of 25 points each, none spent at a full bar. It turns up in every kind of room now (a share of a room's finds: bathroom 12.5 %, bedroom 4.8 %, kitchen 6.5 %, dining room 5.7 %, study 2.4 %, living room 2.2 %: on a par with Bandages and Painkillers in the bathroom and rarer elsewhere); the pack ring's action reads USE, and the codex says what a dose restores.

## The bar (stage D; BUILT, code-drawn for now)

The owner: no numbers on screen, "we can certainly improve the stamina bar look", and the Pixel Lab subscription will bring a UI rework that redoes the bar again. So this is a **code-drawn interim**, built so that re-skinning it later does not touch what it MEANS. It stays the name row's 5 px underline (`hud_wheel_test` pins it thin, at most 6 px high, spanning the name and the stance chip: about 150 px with COMBAT, wider with SCAVENGE); what changed is what it shows.

**It reads in shoves.** The bottom block is the **reserve**, a deeper brass, set off from the rest by a 2 px notch. Above it the bar is cut into push-sized **cells**: one cell is one shove, so "ten shoves from a full bar" is simply ten cells. The cuts are measured off the character's own numbers every frame (`get_reserve_line()`, `push_cost()`, `get_max_stamina()`), so another character, a perk or a boon re-cuts them: the default 100 / 20 / 8 gives ten cells (five before the dial), fewer for a deeper reserve, more for a cheaper shove. A cell narrower than 3 px keeps no divider (a very deep bar stays readable).

| what is happening | what the bar does |
|---|---|
| spending, filling | the fill eases toward the true value; a lighter **tail** trails what was just spent and then closes; a highlight **sweeps** along a refill (an Ice Pack, a rest) |
| in the reserve | the lit block warms from brass through amber to red as it empties |
| running it down | in the reserve with the points still falling (a run, a combat walk, an emergency shove): the block and the frame **pulse hot** |
| catching breath | the reserve refilling (the scavenge stance, or down on the floor): a slow **breath**, the block swelling lighter and settling |
| a collapse | **one flash** across the bar, then it sits dim with a red edge until they are up |
| Adrenaline | a gold **glow** round the bar while a run is free; it **flickers** for the surge's last 2 seconds |

**Reduce flashing** (`SettingsManager.reduce_flashing`) turns the collapse's white-hot flash into a soft red wash and the flicker into a gentle fade that never goes dark. The other motions are slow (a pulse 0.55 s, a breath 3.2 s, a throb 1.1 s). The bar's own flash and flicker were NOT measured against WCAG 2.3.1 (`docs/FLASHING.md` measured only the Seam, the fuse box and the fire); they are a few pixels at 1x.

**No new words.** The stance tooltip stays one line a mode (the owner's round 54b cut), and the only breath words anywhere are the existing ones ("Out of breath!", "Too winded to swing.", "I'm not winded.", "Last gasp - still on your feet."). A one-line hint the first time the reserve is entered is the owner's call.

**Logic and look are apart** (so the Pixel Lab pass replaces the look and keeps the logic): `scripts/hud_stamina.gd` holds the pure functions (`segment_edges`, `reserve_colour`, `breath`, `flicker`, `flash_wash`, `effects`: the five flags the look reads), the bar's state (`set_values`, `set_context`, `fx`) and `paint(w, h)`, which is the ONLY place a colour or a size is chosen: it returns `[Rect2, Color]` back to front and `_draw` just draws the list. `HUD._feed_stamina_bar()` feeds it every frame, because a free Adrenaline run changes no stamina and so fires no event; it also re-syncs the points when the bar has drifted from the truth (a perk that changed the bar's size, a value set without an event). A reskin replaces `paint()` and its constants; the checks that pin the logic stay, and the ones that sample painted colours move with the new paint.

**Seeing it.** `tools/stamina_bar_gifs.sh OUT_DIR` draws the real script on the engine's own renderer (xvfb + GL) into a captioned contact sheet (every look, the four characters' cuts, the reduce-flashing versions) and a GIF of a spell of play; `tools/scene_capture.tscn` plays it in the live HUD (`ws:stamina:N`, `ws:surge_left:N`, `ws:is_scavenge_mode:1` + `hud:update_mode_indicator`, `prop:player:.:is_exhausted:1`). The round 54d captures sampled the live HUD's pixels: the brass reserve 181,133,69, the gold cells 219,204,140, the amber 237,148,56, the Adrenaline frame 191,168,99 and the down frame 158,43,38 are exactly the design colours.

**Not built** (owner calls): a surge **cooldown** indicator (the 60 s before it can fire again is not drawn); a taller or wider bar, which waits for the UI rework; the collapse's pose (see Art).

## The bot (stage E; BUILT, measured thinly)

`tools/bot_run.gd` now plays the new rules like a careful player: it walks in the SCAVENGE stance (free, 80 px/s) whenever nothing has threatened it for 1.5 s, draws for a fight, and counts "winded" as *cannot pay one swing*. Winded, it sheathes and backs off (the refill runs while it walks) or stands and breathes until the reserve holds two swings; it uses the gun when winded, shoves at the character's own price, rests when a slot is banked and the bar is under 50 % (or 85 % when the next floor is a merchant floor, so a slot is never wasted), uses an Ice Pack under 30 % with no rest banked, leaves a flat's boards alone when it has not the wind to spare, and runs only to cross fire (the `runner` style still runs). Each run records a stamina ledger (spent / refilled / restored, seconds per way of moving, rests, packs, collapses) and `tools/bot_summary.py` prints a by-character table.

First look (round 54c, seed 101-112, `none` config = the briefed kit, 15 character-runs, a sweep stopped early to save usage): mean floors descended Alex 11.8, Amina 12.0, Joe 11.5, Vivianne 12.5, all within +-5 % of the mean, inside the 10 % target, so NO dial was changed. The `need` (looting) config has 1-3 runs a character and says nothing yet. The bot reaches about floor 18 on the briefed kit, much as before. A bigger sweep (`tools/bot_sweep.py <dir> --seeds 101,...,112 --configs none,need --jobs 3`) is left for when the owner has the usage to spare.

## Art (placeholders)

The collapse's pose is a **placeholder**: Joe's doubled-over `dying_idle` clip, everyone else's template crouch. A real "exhausted" clip is a Pixel Lab job: about one generation for Joe and about five for the cast. The free trial has 0.75 of 40 generations left, so it waits for the owner's subscription (Steam's AI disclosure applies). The bar is code-drawn for now; the owner will rework it with the Pixel Lab pass. The bar's logic is already kept apart from its look (see "The bar").

## What is tested

`tests/stamina_test.gd` (the table, the four characters' numbers, what moving costs, the refill rules, the sliver on shoves / swings / rolls, the collapse, the bar's floor, perks' points, overload, the Ice Pack, the climb, and since stage C every upgrade's agreed number and live effect, the Adrenaline clock, Last Gasp, the Ice Pack's data), `banister_test` (Soft Landing on a live vault and on the injury roll), `weapon_upgrade_test` (Second Wind's refund), with the old suites' stamina checks (`roll`, `character_stats`, `balcony`, `backpack`, `stair_transition`) moved to the new rules. Since stage D, `tests/stamina_bar_test.gd` (141 checks: the cells for each character's shove, the reserve's colour, the five flags and who wins when two meet, the flicker and the flash, the bar's state and its behaviour in TIME, the painted rectangles sampled like pixels, reduce flashing, and the HUD's per-frame feed against the four real characters) and `hud_wheel_test`'s bar block. Every rule above was mutation-checked: a deliberately broken rule fails the suite (22 mutations; the one that survives is the redundant second guard on a swing from the floor). The bar was mutation-checked the same way (106 deliberately broken versions of `hud_stamina.gd` and the HUD's feed: 105 fail the suite; the one that survives is the HUD's own clamp of the points, which `set_values` repeats, so it changes nothing anyone can see).

## Open for the owner

- The numbers are my judgement from the owner's examples and the code (the owner delegated them); the first thin bot look (stage E) found the four characters within 5 % of each other, so they stand; a bigger sweep can re-check, and the owner remains the judge of the feel.
- Against a single slow walker (40 px/s) the reserve is a retreat-and-recover: a scavenge walk (80 px/s) outpaces it. It bites with crowds, fast creatures and dead ends: a watch item for the sweep.
- The dive roll is priced as a shove; the owner may want it dearer.
- Whether the dead should hear a collapse (it makes no noise today).
