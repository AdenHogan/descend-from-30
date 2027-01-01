# DF30 — Stairwell Barricades & the Crowbar

> **Status:** agreed design (owner Q&A), v1 implemented. Reintroduces
> rest/building-reset as a live tactical decision and makes noise near
> stairwells matter across floors.

## Terminology (agreed)

Three distinct stairwell hazards — do not conflate them:
- **Barricade** *(built)* — a stairwell blocked with furniture/debris. Not a
  fight: you **pry it open with a Crowbar**.
- **Horde** *(built, v1)* — a stairwell packed with **live enemies** you fight or
  lure through (no crowbar). See "The horde" below.
- **Fire** — a blaze that **spreads across the floor** and **climbs the building
  across runs** if you don't put the source out; burns you, hides the merchant,
  douse it with a wall extinguisher. v2 built.

A stairwell is at most ONE of these — the barricade seed rolls first, and the
horde only rolls on stairwells the barricade didn't take (`is_stair_horde`
excludes `_stair_barricade_seeded`). (The dead that *muster* at a barricade when
you pry it, or get pulled through by noise, are still just standard zombies — the
barricade draws them, it isn't made of them.)

Some **stairwells** are barricaded — blocked with debris someone wedged in.
Getting through is passable but costly, and it stirs the building on both sides
of the stairs, so where and when you cross is a real decision.

## The rules (as agreed)

1. **Passable, but costly — a Crowbar job.**
   - A barricaded stairwell refuses the crossing **in either direction** (you
     can't slip up past it any more than down through it) until it's levered
     open. With a **Crowbar (035)** the player runs a **channeled pry**
     (`PRY_TIME`, ~6s — long enough that the roused dead can close in). It is
     **loud from the first heave** (`door_work` noise at the stairwell), so the
     **current floor's dead converge on the steps** while you work. Walking off
     the stairwell or taking any other committed action cancels it.
   - Completing the pry **spends the crowbar** (single-use, consumed — see
     below), opens that stairwell **for the rest of the run**, and commits the
     crossing. A clear cue fires — feedback + a player-speech line — because the
     building shift is the whole cost.
   - **A CROWBAR crossing costs the crowbar and NOTHING ELSE (owner round 48i: "the building shift shouldn't happen if the player has the crowbar too, because we
     already have it for if the player does so with bare hands").** The crowbar is spent, the stairwell opens for the run, and the player takes the ordinary stair crossing
     (a pan between the two floors; a chaser may follow). No building shift, no rest slot, no exhaustion, nobody mustered on the arrival floor
     (`WorldState.cross_blocked_stair(..., by_hand = false)` clears the block and returns; `stairwell._commit_pry` passes `_perform_transition(by_hand)`, so only a hand
     crossing takes the heavy time-skip fade). The long, loud channel itself is still the price of the pry. **Everything below this bullet is the BARE-HANDS crossing's cost**
     (section 2b) - it was the crowbar's too until round 48i.
   - **Cost = a rest slot (bare hands only).** Crossing triggers the **same building shift a rest
     does** (`WorldState.shift_building` — the world reseeds and the dead
     wander), but is **not billed as rest**: **no stamina heal**, no rest-stat
     bump. It costs **exactly one rest opportunity, wherever you cross**: if a
     rest is banked it's **burned** (`rest_available = false`); if not, the
     **next** merchant-floor rest is **forfeited** (`rest_forfeit_pending`,
     consumed in `on_floor_arrived`). Never both. So you weigh: spend the shift
     here to punch through, or keep the slot to actually rest and heal.
   - **You arrive EXHAUSTED (the anti-rest; bare hands only since round 48i).** The crossing is deliberately the
     *opposite* of resting: on top of the no-heal shift, stamina is drained to a
     small exhausted floor (`PRY_EXHAUST_FRACTION` of max, via `minf()` so it can
     only ever LOWER it — an already-tired player is never topped up). The pry
     completes on a **fade to black** with a held time-skip caption ("...the
     building has shifted, and you're spent"), then lands you on the floor you
     fought toward — bar near-empty. You worked all that time to tear it open;
     you step out drained, into the roused floor below.
   - **The destination floor is waiting (bare hands only).** Arriving via a hand-pry, that floor's
     whole horde is **milling at the stairwell you tore open**, roused —
     tactical planning required (and you're spent when you get there).

2. **Cross-floor noise pull is narrow (anti-cheese).**
   - Only **significant noise** — gunfire and forcing/prying (`>= door_work`
     loudness) — carries between floors. **Running/walking never pulls.**
   - It only carries when the noise is made **near a stairwell**
     (`LEFT/RIGHT_STAIR_ZONE_X`), and it only rouses the dead **seeded near
     that stairwell** on the adjacent floor (`STAIR_PULL_NEAR`). You **cannot**
     vacuum a whole floor up the stairs.
   - When you next arrive at a pulled floor, those stairwell-side dead are
     **milling by the steps**, roused. A **building shift clears** any pending
     pulls (the world rearranged — the situation reset).

2b. **A barricade is never a dead end (owner round 45 — a softlock: two crowbars spent on gun cabinets, none left for the stairwell).**
   With no crowbar a barricaded stairwell can still be pried **by hand**: the first press says what it costs, a second press
   within 4 s (`HAND_CONFIRM_WINDOW`; not inside 0.35 s) starts an **18 s** channel (`HAND_PRY_TIME`; a crowbar's is ~6 s) that is
   just as loud, and it keeps EVERY cost the crowbar no longer pays (round 48i) — building shift, a rest slot (burnt, or the next merchant-floor rest forfeited),
   stamina to the exhausted floor, the dead milling at the far landing. Nothing is consumed. `stairwell.gd` (`pry_by_hand`),
   `WorldState.cross_blocked_stair(..., by_hand)`; `stair_block_test._hand_pry`.

2b2. **The heap's look (round 56, owner 2026-12-22: "placeholder junk right now as three squares").** Furniture out of the flats, shoved in: an upended armchair, a wardrobe / filing cabinet / china
   cabinet on its side, trunks, suitcases, a washing machine, boxes, a board or two wedged across. Three heaps (`a` / `b` / `c`), each WIDE (an up stairwell, 85-91 px) and STEPS (a down stairwell, 50 px at
   most so the banister stays clear). Every piece is the furniture library's own sprite, let go until it lies on both sides of its centre of gravity, with a dark seam where it bears down (`Heap.settle`; the owner of the first version: "there is a weightless issue there"); a piece with nothing to lie on fails the generator. `tools/art/stair_barricade.py` (`--check` in the gate) ->
   `assets/corridor/barricade/`; `barricade_prop.gd` picks one from the game's own seed (`fire_seed`, so a rest does not swap the furniture) and the choke, so both ends of a staircase show the same furniture.
2b3. **Taking it apart (round 57, owner 2026-12-22: "apply physics to each item as a distinct unit… they fall down individually and distinctly… breaking and disappearing"; "ensure our process for barricade
   removal makes sense and runs clearly").** THE HEAP IS THE PROGRESS BAR. A pill at the steps says what the key does, every time (*Pry it open* / *Tear it down by hand* / *Keep prying*). As the work goes on
   the pieces are pulled away one at a time - the plank, then from the top down, then what stood behind (`turn` in `pieces.json`) - each a RigidBody2D with its own outline and mass, thrown off the front, breaking on
   the floor into bits of its own picture that fade. They sit on two physics layers of their own and touch nobody. The last piece holds until the job is done; the player is then held (and cannot be hit) for the
   ~1 s it takes to come down, and the crossing follows.
   - **Work is kept:** `WorldState.stair_pry` ("floor:run" -> 0..1; saved; shown from both ends of the staircase). Crowbar and hands share it: half done is half done, at the pace of whatever finishes it.
   - **What stops it** (`stairwell._pry_stopped`): a blow, walking, a swing or shove, a roll, listening, the pack, a search, being winded, the crowbar leaving the pack, dying. Until round 57 a blow, death
     and the pack did not, and a crowbar dropped halfway gave a free crossing.
   - **Paid only on crossing** (`_cross_barricade`): the crowbar, or the hand-pry's shift + rest slot + spent bar, go once the last piece is down. Whoever stops or dies first has paid nothing.
   - The bill is the finisher's: work begun by crowbar and finished by hand is a hand crossing, and the other way round.
   - `barricade_fall_test` (all six heaps), `stair_block_test` `_pry_rules`; look: `tools/scene_capture` step `pry:<down|up>[:<seconds left>]`.
2d. **A rope on the banister (round 87, owner: "Rope should be able to be tied at stairwells too, not just balconies").** With a Rope, or three Clothes, `[W]` at the banister ties it (2.5 s, a hit breaks it off and spends nothing) and climbs down: no injury unless
   they are too tired to hold on (the balcony's own rule and price), past a barricade as the jump is. It stays tied for the rest of this character's run (`roped_balconies["stair:<floor>"]`), for going down only. A follower is left behind, as by the jump.
2c. **The banister jump goes over a barricade (owner 2026-12-11, round 54c — "the issue here is the potential for softlock"; no crowbar is added to the maintenance rooms).**
   A DOWN stairwell has a banister beside its steps (round 31e, `stairwell.gd`); until round 54c a barricade refused the jump ("the well's choked
   with the barricade's junk"). Now the pile sits **ON THE STEPS**: on a down stairwell it is one narrow stack, its centre 4 px off the stair trigger toward the wall
   (`barricade_prop.gd` `on_steps`, `STEPS_SHIFT`; measured: x 120..169 on the left, clear of the banister's 172..204 and inside the corridor's walls), where it was two wide and
   covered most of the banister. The jump is then simply allowed (`vault_refusal` no longer returns `"barricade"`; the first press says *"The stairs are choked, but the
   banister's clear. A long drop - press [W] again to jump."*). **What it costs:** the fall - 1-2 states of injury (`VAULT_INJURY_MIN/MAX`; the Soft Landing perk of round 54c's stage C is to take one off) - and
   nothing else: no building shift, no rest slot, no spent bar (the hand-pry's price). **The barricade stays up**: climbing back UP the same stairwell still needs a crowbar or hands,
   and the UP stairwell keeps the wide pile (it has no banister). A barricade is therefore never a dead end going DOWN, with or without a crowbar, and the hand-pry
   (2b) stays the way to clear the stairwell for good (and to take a follower or a rest-free crossing back up). `banister_test` (a live jump over a real seeded barricade: no seed
   re-roll, no rest slot, bar untouched, barricade still up), `building_floors_test` (the pile measured against the banister zone and the walls).

3. **The Crowbar is a TOOL, not a weapon.** Tagged `is_tool, is_crowbar`.
   It can't attack, force locks, or de-barricade — its one job is the stairwell
   pry. **No durability; consumed on use** (`single_use`). Findable in rooms
   (spawn pool ~ utility rooms) so one is on hand before you hit a wall.

4. **Standard zombies for now.** The horde is standard zombies in this pass; a
   new enemy type debuts here in its own later pass.

## Under the hood

**Seeding (`world_state.gd`).** `is_stair_blocked(floor)` is seeded per
`(floor, run)` via `hash(str(master_seed) + "stairblock" + floor + run)` at
`STAIR_BLOCK_CHANCE` (0.18) — deterministic and re-entry stable, shifting
between the three runs. **Floor 30 (tutorial) and floor 1 (the last step to the
lobby) are never blocked.** `stair_blocks_cleared` (per-run, string-keyed) marks
a stairwell pried open; `clear_stair_block` sets it, and it short-circuits
`is_stair_blocked`.

**Crossing (`stairwell.gd` + `world_state.gd`).** A choke sits on the staircase
*between* two floors, keyed by the upper floor's down-stair (`_choke_floor()`:
`current` going down, `current+1` going up), so it blocks both directions. The
pry lives in `stairwell.gd` (`_begin_pry`/`_tick_pry`/`_commit_pry`), reusing the
door-force channel pattern. On commit: `consume_crowbar()` then
`cross_blocked_stair(choke_floor, arrival_floor)` → `clear_stair_block` +
`shift_building` (reseed, **no heal**) + the one-slot rest cost (burn
`rest_available`, else set `rest_forfeit_pending` — consumed at the next merchant
floor in `on_floor_arrived`) + set `pending_pry_arrival_floor = arrival_floor`
(`choke-1` descending, `current+1` ascending). The transition is factored into
`_perform_transition()` so the plain and post-pry paths share it.

**The shift is shared.** `WorldState.shift_building()` is the single reseed
(master seed + cached apartment layouts + anchor rolls). `player._reseed_zombies`
(the rest path) delegates to it and adds the stamina heal; the crossing uses it
raw.

**Arrival mustering (`building_floors._spawn_zombies`).**
- **Pried arrival** (`pending_pry_arrival_floor == floor`): the floor's whole
  horde spawns clustered in a band beside the arrival stairwell (per
  `stair_spawn_side`) and every one is roused (`alert_to_noise`). One-shot —
  the flag is consumed.
- **Cross-floor pull** (`has_stair_pull(floor)`): zombies keep their **seeded**
  spots (so kill/memory keys stay stable) and **only** those within
  `STAIR_PULL_NEAR` of the **arrival** stairwell are roused. One-shot —
  `consume_stair_pull`.

**Noise recording (`world_state.emit_noise` → `note_cross_floor_pull`).** Every
loud source funnels through `emit_noise`; the pull gate records
`pending_stair_pulls` for the adjacent playable floors (1–29) only when
`radius >= STAIR_NOISE_PULL_MIN` (door_work) and the noise sits in a stairwell
zone. Cleared on `shift_building`, reset in `new_game`, saved/loaded.

**Persistence.** `stair_blocks_cleared`, `pending_stair_pulls`, and
`rest_forfeit_pending` are per-run and saved/loaded. `pending_pry_arrival_floor` is transient (consumed on arrival
within the same session, never crosses a save) and reset in `new_game`.

## The horde (Hazard 2)

Some stairwells are **packed with live enemies** instead of barricaded. No
crowbar — you **fight them off or lure them away** (a thrown can) before the
steps are yours. It blocks **both directions**, like the barricade, but the
"cost" is the fight itself — **no building shift, no rest slot**.

- **Seeding** (`world_state.gd`): `is_stair_horde(floor)` per `(floor, run)`,
  mutually exclusive with a barricade there; floor 30/1 exempt; F2 horde mode
  forces all. ~15% of the stairwells the barricade didn't take.
- **Manifestation** (`building_floors._spawn_stair_hordes`): a seeded cluster of
  `STAIR_HORDE_MIN..MAX` (4–7) standard zombies spawns in the band in front of a
  horde stairwell, in the `stair_horde` group. Spawned at **both landings** of a
  horde staircase (each floor's side), so it blocks either direction. Stable
  per-floor keys (`"<floor>:horde:<choke>:<i>"`) → **kills persist** (dead ones
  don't respawn on re-entry); memory (`apply_saved_zombie`) applies within a
  floor.
- **Blocking** (`stairwell.gd`): `_use_stairs` refuses the crossing while
  `_horde_blocking()` finds any live zombie within `HORDE_BLOCK_RANGE` (300px) of
  the steps. Kill them → cleared for good (via `killed_zombies`); lure them off
  with a can → the steps free up while they're away (a stealth option).
- **Danger cue** (`horde_echo.gd`): a colored (red, NOT the grey listen overlay)
  "sound-wave" ring pulse radiates outward from each horde stairwell as
  ground-zero, so the swarm reads from across the floor. Purely decorative.
- **Approach warning** (`building_floors._process`): the FIRST time the player
  approaches a horde stairwell from a distance (primed beyond
  `APPROACH_WARN_DIST`, then within it), a brief freeze + player-speech line
  ("I can hear them ahead…") fires once — keyed per `(floor, run, side)` in
  `hazard_approach_warned` (session-only). A **barricade shows no advance
  warning** (owner's call — you see the crates when you get close); fire will
  warn here too once built.

## Tests

- `tests/stair_block_test` — item flags; seeded blocking (determinism +
  floor-30/1 exemptions); clearing; per-run keying; crowbar has/consume;
  `shift_building`; the full crossing (clears + no-heal + rest-slot + exhausted
  arrival + arrival flag); the cross-floor pull gate (loud-near-stair pulls both neighbours;
  mid-corridor and running don't; tutorial exempt; consume + shift clear);
  save/load round-trip.
- `tests/building_floors_test` — pried arrival clusters + rouses the horde at
  the arrival stairwell (flag consumed); a cross-floor pull rouses **only**
  near-stairwell zombies; a **horde stairwell spawns a cluster** at each
  stairwell (in the `stair_horde` group, at the ends, none mid-corridor) and no
  barricade props in horde mode. `stair_block_test` also covers horde seeding
  (deterministic, exemptions, barricade/horde mutual exclusivity, dev-mode
  exclusivity).

## Dev tooling

**F2** (`dev_force_hazards`) CYCLES `WorldState.dev_hazard_mode` one hazard at a
time so they never overlap: **off → barricades → hordes → fire → off**. Each
press names the new mode **and RELOADS the current floor** so the new hazard
applies right here, on both stairwells, immediately (the player is kept in
place via `saved_player_x/y`). Without the reload only barricades would update
live — hordes (live zombies) and fire fields are built in
`building_floors._ready`, so a mid-floor toggle to them would otherwise show
nothing until you crossed to the next floor. Note the boundary exemptions still
hold even in dev: floor 29's up-stair (to the tutorial floor 30) and floor 2's
down-stair (to the lobby) never barricade — test on mid floors for both-sides
coverage.
- **Barricades** (mode 1): every eligible stairwell is barricaded
  (`is_stair_blocked` reads the mode live). Spawn a Crowbar with **F1** to test
  the pry.
- **Hordes** (mode 2): every eligible stairwell spawns a live-enemy cluster
  (applies to floors you enter while the mode is on). Barricades are suppressed.
- **Fire** (mode 3): every eligible stairwell is a fire — a `FireField` spawns
  on each floor you enter and ignites from the stair side. Grab an extinguisher
  (036) by the elevator on merchant floors, or **F1**-spawn one to test dousing.

Session-only (reset by `new_game`, not saved); exemptions (floor 30 tutorial,
floor 1 stairs) hold in every mode.

## Barricade keeper (story groundwork)

A later story beat: some barricades were put up by a **living survivor** still on
the floor who won't let you tear their wall down — a narrative encounter (talk /
threaten / maybe a fight) rather than a plain crowbar job.

**Groundwork only** (`world_state.gd`): `barricade_has_keeper(floor)` — seeded
per `(floor, run)`, true for a fraction (`BARRICADE_KEEPER_CHANCE`) of **active**
barricades (returns false once the barricade is cleared or on the exempt
floors); plus `barricade_keeper_state` (`get`/`set`, persisted per run:
`""`/`met`/`hostile`/`cleared`). **Nothing spawns an NPC or drives dialogue
yet** — this is the deterministic predicate + resolution state the full quest
will hang off.

## Fire (Hazard 3 — spreading blaze, v2 built)

> Since round 55d a BLAZE cannot be crossed on foot, no fire burns on floors 27-30, and a sprinkler panel floods a floor: `docs/FIRE_SUPPRESSION.md`.

A stairwell fire that **spreads across the floor within a run** AND **climbs the
building across runs** if the source is never put out. It hurts you if you stand
in it; the merchant hides from it; an extinguisher is mounted on every floor.
Built v2 (`scripts/fire_field.gd` + `building_floors._spawn_fire` + the
origin/spread model in `world_state.gd`); covered by `fire_test` and
`building_floors_test`.

**Cross-run spread — the fire climbs the building** (`world_state.gd`). This is
the whole point: **laziness in an early run costs big.** The model is
origin-based, not per-run-seeded:
- `_fire_origin_seeded(floor)` — a **stable, per-arc** set of floors that catch
  fire in the run-1 outbreak (~`FIRE_ORIGIN_CHANCE`). Floor 30/1 exempt.
- `fire_intensity(floor)` — the stage on a floor THIS run: the worst
  `age - distance` over every **live** origin (`age = current_run - 1`, distance
  in floors, clamped to CHARRED). So from each source the front **creeps one
  floor further out and one stage hotter every run**:

  | | origin | ±1 | ±2 |
  |---|---|---|---|
  | **Run 1** | LIGHT | — | — |
  | **Run 2** | BLAZE | LIGHT | — |
  | **Run 3** | CHARRED | BLAZE | LIGHT |

  (Worked example: a fire on floor 23 in run 1 → run 2: 23 blaze, 22 & 24 light →
  run 3: 23 charred, 22 & 24 blaze, 21 & 25 light.)
- **Dealing with it** (`mark_fire_dealt_with`) — when the player **fully
  extinguishes** a floor whose stairwell is the SOURCE, the origin is recorded in
  `fire_dealt_with` (cross-run, saved) and its **whole chain stops for good** — no
  re-ignite, no further spread. Dousing a *spread* floor without killing the
  source does **not** count — it creeps back next run. (`is_stair_fire` /
  `fire_stage` / `is_floor_charred` all read this model; **barricade + horde defer
  to fire** so hazards never double up.) *Note: true escalation is exercised now
  by setting `current_run`; the automatic run-to-run advance is the three-run-arc
  machinery, not yet built — but the persistence + logic are complete and tested.*

**Per-floor spawn** (`_spawn_fire`) — a `FireField` on any floor with
`is_stair_fire` (origin or spread), anchored at a stairwell, extent by
`fire_intensity`: LIGHT at the steps / BLAZE most of the floor / CHARRED a
burnt-out husk (`char_all`).

**Simulation** (`fire_field.gd`) — a deterministic (RNG-free, so testable)
cellular model: the corridor is a row of cells, each with `heat` and `fuel`. A
burning cell pushes heat to its neighbours (`SPREAD_RATE`); a cell over
`IGNITE_THRESHOLD` is **BURNING**, doused/charred (fuel 0) is **SPENT**,
otherwise **COOL**. Two deliberate behaviours (owner's brief — *small, but
consistent, and won't go out unless extinguished*):
- **Slow creep.** `SPREAD_RATE` only just outpaces `COOL_RATE`, so the front
  advances ~1 cell every ~12s — grows over a long visit, stays small on a quick
  one, never races across the floor.
- **Never self-extinguishes.** `BURN_RATE` is 0 — a lit cell does **not** burn
  its own fuel out, so a fire stays lit until the player **douses it**
  (`extinguish_at`) or a run-3 `char_all` makes a ruin.

It self-ticks at `SIM_DT` and draws **natural pixel flames** — tapered tongues
(white-hot base → yellow → orange → red flickering tip) with a base glow, drifting
embers and a smoke wisp; a burning cell draws a small 3-tongue cluster kept short
so a run of cells reads as one lively fire, not a slab. API: `ignite_span`,
`char_all`, `extinguish_at`, `is_burning_at`, `any_burning`, `burning_count`. In
the `fire_field` group so the player can find it.

**Render — layered for depth + pop** (`fire_field.gd` + `fire_layer.gd`). The
fire draws across **four CanvasItems** at fixed z so the player stands INSIDE it:
z0 a dark **scorch + warm underglow** on the floor plus dim flames BEHIND the
actors (seats the fire in the scene, not pasted on top), z1 the main flames level
with them, z2 an **ADDITIVE glow + foreground licks** (the "pop"), z4 smoke.
Flames are **stage-scaled** — small on a run-1 LIGHT fire, ~1.9× on a run-2 BLAZE
(`flame_scale()`) — tapered pixel tongues (white-hot base → red tip). The base is
an irregular, pulsing **ember bed** of coals (some below the base line) so the
bottom dissolves into the floor rather than ending on a flat edge. **Smoke** is
rising puffs: they lift from the flames to the ceiling, grow, drift on two-octave
turbulence and fade — overlapping soft blobs reading as a billowing column. A
run-1 fire is seeded **patchy** (a few separate flame patches with gaps, not a
solid span).

**Burn damage** (`building_floors._process`; since round 49d) — standing where
`fire_hot_at(player.x)` — INSIDE the drawn flames, `WorldState.FIRE_BURN_INSET` (14 px) in from each end of a
stretch, never beside a door or in the stairwell's keep-out — costs a **burn tick every
`WorldState.FIRE_BURN_INTERVAL` (2.2 s)**, each worth **half a health stage** (`Player.receive_burn`; two make one
stage, so a stage costs 4.4 s in the fire — it was a whole stage every 1.1 s, `FIRE_DMG_INTERVAL`, on the whole
42 px burning cell). Stepping clear resets the cadence; **running (sprint) through it takes none**, in a corridor, an
apartment and a Molotov splash alike. Fire **never blocks** — you can always walk THROUGH it.

**Smoke + crouch-under** (`fire_field.smoke_at` / `smoke_bottom_y` +
`building_floors._process`) — a **BLAZE** fills the upper air with **choking
smoke** (it billows a few cells past the flames, `SMOKE_MARGIN_CELLS`). Stand in
it and you **choke** (1 hp / `SMOKE_DMG_INTERVAL` 1.5s) with a "CROUCH to get
under it" nudge; **crouch** (`player.is_crouching`) and your head drops below the
smoke so you breathe. It's independent of the burn — you can **crouch-walk
through a blaze**, breathing but still scorched by the floor flames. A **LIGHT**
fire's smoke hugs the ceiling and is harmless (breathable standing).

**Extinguisher** (item **036**, `is_tool, is_extinguisher`, 3 uses) — using it
calls `field.extinguish_at(player.x, EXTINGUISH_RADIUS)`, which zeroes heat+fuel
in a radius **for good** (a doused cell can't re-ignite), spends a charge, and
emits a small noise; it's removed from inventory when spent. A single canister
only blows a **safe path** through a big blaze — the player can walk that gap
undamaged and head downstairs, but the fire is **not dealt with** (it's still
burning) so it comes back worse next run; killing a large fire means
**backtracking for more canisters**. Mounted like a real building:
`_place_elevator_kit` drops one **by the elevator on EVERY floor** (skips charred
ruins), once per `(floor, run)` (`elevator_kit_placed`, saved/loaded, reset by
`new_game`).

**Merchant + fire** (`_spawn_merchant` / `_process`) — a fire on a merchant floor
keeps the merchant behind the doors (`_merchant_pending_fire`): they **refuse to
come out until it's dealt with**. Put it out that run and they emerge to trade;
leave it to burn and they **stay absent on that floor across runs** (too
dangerous — a charred floor has no merchant) while the other merchant floors
trade normally.

**Placement (40/40/20)** — a fire breaks out at a seeded spot: **40% at the DOWN
stair**, **40% MID-hallway**, **20% at the ARRIVAL stair** (spawn straight into
it). `WorldState.fire_spawn_kind(floor)` picks the kind; `building_floors`
resolves it to an x and **persists** it (`fire_origin_x`, saved) so the fire
stays put across visits/runs.

**Spread into apartments** — the corridor fire creeps into apartments by
**proximity to its origin** and escalates with the floor
(`WorldState.apartment_fire_stage(floor, apt)`): a left-stair fire catches 2505
first, then 2504…; **run 2** the nearby apartments are ablaze, **run 3** the
WHOLE floor is charred (every apartment — lost scavenge + death trap). Putting the
**source** out stops it. Burning apartment doors glow and get flames at the door;
**charred apartments** render blackened and yield **no loot** (`room.gd`).

**Enemies on fire** — a zombie standing in flame **catches** (a flame overlay via
`enemy_fire.gd`) and its attacks hit for **DOUBLE** (`receive_hit(2)`); it goes
out when it steps clear. Toggled in `building_floors._process`.

**Smoke** is a **mix** of thin light wisps + heavy dark billows overlapping (the
heavy layer only on a blaze). Standing in a blaze's smoke also **fogs the screen**
(`HUD.set_smoke_fog`, cleared on floor exit) — crouch under it to see.

**Still to build:** the fire **approach-warning** beat (the horde already warns;
fire should too), the **backdraft** blowback when opening a burning door (noted,
not required yet), flames **on the walls/ceiling** beyond the corridor, and the
automatic run-advance that drives escalation live. Flame/smoke sizes, spread
rates, fog strength and burn/choke cadences all want in-editor feel-tuning.

## Open / later

- **Barricade-keeper NPC + quest** — the encounter, dialogue and fight on top of
  the groundwork above.
- **Fire hazard** — floor spread + cross-run building spread + dealt-with source
  tracking + damage + extinguisher (every floor) + merchant-shelters built (v2);
  remaining: **smoke fill + crouch-under**, a fire approach-warning beat, and the
  automatic run-advance that drives the escalation live (three-run-arc).
- **Horde polish** — a **new enemy type** for the horde (its own pass), and
  tuning: count/range, and whether the floor's ambient zombies should thin on a
  horde floor.
- **Melee** doesn't pull cross-floor (quiet by the noise model). If loud melee
  should pull, add a `door_work`-level emit on the relevant swings.
- **Balcony interplay:** a blocked down-stairwell is exactly the pressure that
  makes the balcony descent (THREE_RUN_ARC) worth the stamina/slip risk — an
  alternate way down when you've no crowbar. Wiring a hint is a follow-up.
- **StairPan:** the seamless-pan path is disabled (fade fallback in use); the
  pry commits through `_perform_transition` which handles both, but the milling
  visual has only been exercised on the fade path.

## A barricaded staircase holds no stair enemy (round 49i)
`WorldState.stair_enemy_count` is 0 for a choke that `is_stair_blocked` (owner screenshot: a zombie standing among the crates). Pried open, the stairwell gets its seeded enemies as before; the dev "force stair enemies" switch is still literal. `stair_block_test` sweeps 40 buildings.
