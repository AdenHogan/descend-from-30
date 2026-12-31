# DF30 — Maintenance Room, Fuses & Elevator Traversal

> **Status: AGREED design, pre-implementation.** Owner-specified alongside the
> Scrap system. The maintenance room hosts the weapon **upgrade station** (see
> `SCRAP_UPGRADES.md`) AND the **fuse box** that powers the **elevator**, a new
> traversal mode. Build this sub-system first (it's the foundation for scrap
> upgrades and a new way to move through the building).
>
> Ties into: `SCRAP_UPGRADES.md` (upgrade station), the merchant
> (`STORE_DESIGN.md` — lives in the elevator), and the stairwell/balcony
> traversal + persistence patterns (`CLAUDE.md`).

## The maintenance room (`maintenance.tscn`)

A new scene — a **much smaller version of the current apartment rooms**. One is
placed **next to the elevator every 3 floors** (a "maintenance door"). It is:

- A **safe room — NO enemies, ever.** A breather.
- A place with an **increased chance of toolboxes** (repairs), and **two
  scavenge nodes** (its only loot anchors — small, but reliable).
- A natural spot for the player to **commit to a rest cycle** (rest is safe here).
- Home to **the upgrade work station** (weapon upgrades — `SCRAP_UPGRADES.md`)
  and **the fuse box** (elevator power, below).

## Fuses → the sprinklers (round 55d)

A second panel takes ONE fuse to flood a burning floor within five: `docs/FIRE_SUPPRESSION.md`. Fuses are 31 % of a room's nodes (was 28 %).

## Fuses → powering the elevator

**Narrative:** the merchant has taken over the elevator, but that doesn't stop
the player from fitting fuses to run it themselves.

- **Fuse** = a new item that **stacks in inventory to a max of 3**.
- The elevator needs **3 fuses** to run.
- At the fuse box in the maintenance room, the player loads their fuses. When the
  box has 3: an **elevator "ding"** plays in the room + a **rising electrical
  whirr** (power coming on).
- On **leaving the maintenance room**, the elevator doors **ding and open** —
  the player can step in.
- **Single use:** once the player rides it and leaves, the elevator **stops
  working again** — they must collect **3 more fuses** for the next ride. (So the
  elevator is a rationed shortcut, not free fast-travel.)

## Riding the elevator

- Inside, the player presses **up** or **down**; the elevator travels **5 floors**
  in that direction and lets them out.
- **Merchant floors:** if the player rides to (or is on) a traditional merchant
  floor, then walks away and back, the elevator **dings, the merchant appears**,
  gives a quick **dialogue bubble complaining about the player stealing their
  elevator**, then trades as normal. (So the merchant reclaims their elevator the
  moment the player stops using it.)

### Traversal approach — RECOMMENDED: `elevator_interior.tscn`

Two ways to realise the 5-floor trip:

- **(A) Pan the building 5 floors** (like the stair pan) — show the floors and
  their enemies scroll past.
- **(B) `elevator_interior.tscn`** — the doors shut, we cut to the **inside of
  the elevator** (player alone, or with an NPC for a quick narrative beat), a
  **quick unseen load** happens, then the player steps out 5 floors up/down into
  a ready-loaded `building_floors`.

**Recommendation: (B), the interior scene.** Reasons:

- **Cheaper & simpler.** The stair pan builds *two contiguous* floors as passive
  backdrops and is already the fiddliest thing in the codebase (go_live, hazard
  re-spawn, pop-in). Panning **five** floors — each with enemies, fire,
  barricades, hordes and their persistence — multiplies that cost and risk. The
  interior scene needs **only the destination floor** loaded (which already has
  full persistence), during a black/interior beat the player can't see through.
- **Narratively truthful.** A real elevator is a closed box — you don't watch the
  floors scroll by. The interior sells the ride better than a pan would.
- **Enables story beats.** The closed car is a free place for a one-off NPC
  encounter or line, with zero extra streaming complexity.
- **Persistence stays simple.** No need to hold 5 floors of live memory mid-trip;
  the destination floor uses the same saved state everything else does.

The pan approach's only edge is spectacle (seeing the building), and for an
enclosed elevator that spectacle is arguably wrong anyway. Go interior.

> If we ever *do* want to show movement, a middle option is a brief interior with
> a tiny "floor counter" ticking 5 numbers — the feel of travel without streaming
> five real floors. Not needed for v1.

## Build order (this sub-system)

1. **`maintenance.tscn`** — the room itself: small layout, safe (no enemies), 2
   scavenge nodes, higher toolbox chance, rest-friendly. Placed next to the
   elevator every 3 floors. (Self-contained; doesn't touch fire/horde.)
   **✅ BUILT** (`is_maintenance_floor` = 3..27 step 3; left one-way doorway;
   workbench + fuse-box props; two scavenge anchors).
2. **Fuse item** (stack max 3) + **fuse box** interaction (load 3 → ding + whirr
   → doors open on exit). Elevator becomes rideable, single-use. **✅ BUILT.**
3. **`elevator_interior.tscn`** + the ride (press up/down → 5-floor jump → exit
   into the destination floor). Merchant "you stole my elevator" beat on
   merchant floors. **✅ BUILT (v1).**
4. Later: the **upgrade station** UI in the room (that's the Scrap system —
   `SCRAP_UPGRADES.md`). *(Still to build — the workbench is a placeholder.)*

> **The room was painted again in round 59** (`tools/art/maintenance.py`, `--check`): painted blockwork block by block with a worn hazard band, round pipes with collars and a stop valve, a Georgian-wired window with one pane cracked, cast slabs with oil in them and a drain, a deal packing crate, a red roller cabinet with a drawer
> left out. Nothing a player uses moved: the bench, the fuse box, the sprinkler panel, the two search spots and the door stand where they stood.

### What v1 actually does (steps 2–3, as built)

- **Fuse (item 020)** now carries an `is_fuse` flag and **stacks to 3 per slot**
  (`MAX_FUSE_PER_SLOT`, mirroring the throwable-can pattern in
  `world_state.add_to_inventory`). Maintenance-room anchors are the main faucet
  (their loot table already weights fuses at ~30%).
- **Fuse box** (`room.gd` `_maintenance_process` / `_fit_fuses`): the [E] prompt
  reflects the count — `Fuse box (n/3)  [E] Fit fuse`. Pressing E fits as many
  carried fuses as the box still needs (`WorldState.fit_fuses_from_inventory`),
  accumulating across visits. At **3** it `power_elevator()`s — an elevator
  **ding** + a "the box hums to life" line. Partial fits play a lower thunk.
- **Elevator power is a single global per-run charge** (`elevator_powered` +
  `elevator_fuses_loaded`, both saved and reset by `new_game`) — you energised
  the whole shaft, not one floor's doors.
- **Riding** (`building_floors._elevator_ride_process`): when powered, the
  corridor **Elevator** sprite shows `Elevator (powered)  [E] Ride`. On a
  **merchant floor** the merchant has the car (the static sprite is hidden), so
  no ride is offered there — ride from the next non-merchant floor instead.
  E cuts to **`elevator_interior.tscn`**: a self-contained **animated car
  instance** (Silksong bench-room feel — its own little space, room for a future
  NPC). The player stands in a drawn metal car (`elevator_car.gd` over two pictures since round 59, `tools/art/lift_car.py`: the car seen from the front with its
  doorway cut out, and a door panel that slides away behind the car's wall onto that floor's own corridor; the title says LIFT); picking `[↑]`/`[↓]` starts a
  ~2–3.6s ride where the **camera rumbles**, **light bars stream past the side
  walls** (parallax to the travel), and a **floor counter ticks** through the
  floors, ending on a **bing-bong** chime. It then **spends the charge**
  (`consume_elevator_power` — box back to 0/3), sets `current_floor` to the
  destination and `spawn_source = "elevator"`, and fades out by the destination
  floor's lift.
- **Jump = 5 floors**, clamped to **[1, 29]** (`elevator_destination`): near an
  end the offered direction shows "already near the top/bottom" and does nothing,
  so you pick the other way rather than getting stuck.
- **Merchant beat:** arriving via the lift onto a merchant floor triggers a
  one-off "you rode MY elevator?" line before normal trading.

Covered by `tests/elevator_test.tscn` (stacking, fitting, single-use, the jump +
clamp, save/load persistence, interior load).

**Round 68d: the room again** (owner: "I'm not overly fond of the strange 3d shape they both have"; the crate and chest "sort of floating mid air… kind of small"; "put the cityscape behind that mesh glass").
- **Every fuse board is flat in the wall**: the lift's board, the red sprinkler panel and the corridor one are one plate (`fuse_box.plate`), face-on: no case, wall shadow, pipe, valve or hanging door. What follows about the cabinet and its door is history; the holders, fuses, lamps and electricity stand.
- **The floor starts BEHIND the feet line** (`maintenance.py` `SEAM` = 136, feet 144). It used to start on it, so everything stood against the wall's foot with no floor under it. A bigger crate, a chest-high roller cabinet, an oil drum by the riser; each touches the slabs with a black line and lays its shade on them (`_grounded`).
- **The window's glass is a hole** (`GLASS`, written to `assets/rooms/maintenance.json`); `stair_window.gd` `attach_glass` hangs the stairwells' city behind it, so it burns, smokes and rains by run. Mesh, dust, sheen and cracks are see-through pixels over the hole.
- **It lights the room** (owner: "add the dynamic lighting through the window please"): a flat's own window light and slanting shaft (`FloorLighting.make_room_window_light`, `window_beam.gd`), so a cool morning, a sunset pool, moonlight; the night run brings the flats' storm in too (rain, lightning through the glass, thunder). Dial: `room.gd` `MAINTENANCE_WINDOW_ENERGY`. No ambient number moved.

### The fuse box's look (round 53d — owner 2026-12-07: "I'm not fond of how fuses look in the fuse box. I'd like them to look more designed and maybe add some crackles of electricity to show they are powering things up")

Before: a flat grey cabinet with a black panel, and three flat colour bars (Polygon2Ds in `room.gd`) that turned amber, then green. Now ONE designed object in two layers that read the SAME numbers
(`tools/art/fuse_box.py` writes the art and `assets/rooms/fuse_box.json`; nothing is written down twice):

- **The cabinet** is baked into `assets/rooms/maintenance.png` (`fuse_box.paint_box`, called by `tools/art/maintenance.py`): a bevelled steel case with corner screws and wear, a conduit coming in from above, a hazard plate
  (a bolt) and a stencilled LIFT plate, a recessed board with three cream porcelain fuse bases (a spring clip top and bottom, an engraved 1 2 3, a pilot-lamp socket each), copper busbars with a wire to every clip,
  and the door hanging open with the circuit card taped inside it. The holders are EMPTY in the art. (Measured: the rest of the room is byte-identical, every changed pixel lies in x 192-249, y 55-111 of the art.)
- **The live layer** is `scripts/fuse_box_fx.gd`, a child of the room over the art (`room.gd` `_add_fuse_fx`), using `assets/rooms/fuse_box_fx.png` (the cartridge fuse: the inventory icon's glass, zig-zag wire and brass
  caps, cold / ember / white-hot, a bloom for each; the pilot lamp dark / amber / green). **The electricity is drawn pixel by pixel at run time** (arcs along the glass, hops from the busbar to a clip, crackles along
  the bar, sparks that spit and fall), a different bolt every ~0.045 s, always inside the recess.

| State | What the player sees and hears |
|---|---|
| 0 fitted | an empty, dark board, three dark lamps; nothing moves |
| a fuse pushed home | a thunk and a zap, a white flash, an arc along the glass, sparks from the clips; it settles to an EMBER (a dull red wire, a faint warm glow) and its lamp goes amber |
| standing by (1-2 fitted) | embers and amber lamps. It NEVER crackles |
| the power-on (the last fuse, or several at once: they go in one after another, 0.2 s apart) | a 1.5 s SURGE: arcs along all three fuses and the busbar, sparks, the light flares, a rising whine; the lamps go green left to right; a relay clunks and the lift's BELL rings once as it ends (`powered_up`, the old ding, now when the box has settled) |
| live (the lift is powered) | white-hot fuses, three green lamps, a close mains hum, a warm light, and an arc strikes now and then (one slot at random every 0.9-3.4 s) |
| a room built already powered | live straight away: no burst, no surge, no bell |

**REDUCE FLASHING** (`SettingsManager.reduce_flashing`) calms all of it: no white flash, the cool flare a third as strong and not strobing, the warm light steady, at most 3 bolts at once, strikes half as often and
longer-lived. (Round 53f measured it against the WCAG 2.3.1 flash guideline, `docs/FLASHING.md`: in a lit room the box's DEFAULT goes one flash over - three seat flashes and the surge are four events in about half a second - and with the option on it is none.) Sounds (`tools/gen_fuse_audio.py`: `fuse_seat`, `fuse_surge`, `fuse_crackle_0..2`, `fuse_hum`, a 2 s loop that meets itself) are procedural, CC0, mono 22 050 Hz, held to `tools/audio_audit.py`. They have been measured,
NOT HEARD by the owner. `room.gd` keeps the three flat slot rects only as a fallback for a build without the generated files (`_add_fuse_slots`).

Tests: `tests/fuse_box_test.tscn` (82 checks: the JSON against the baked art pixel-for-pixel on the lamps, every state, nothing crackling on stand-by, bolts and sparks inside the recess, the power-on's order, the bell once,
reduce-flashing, the same seed = the same crackle, the room driving it) — mutation-checked (12 of 12 caught: stand-by crackle, sparks out of the recess, calm ignored, a fuse fitted with no animation, no bell, lamps all at once,
the flat slots back, a powered room replaying its burst, the room not ringing the bell, the old art, a lamp 2 px off, a cartridge 1 px off); `maintenance_test`; the gate also runs `tools/art/fuse_box.py --check` and
`tools/art/maintenance.py --check` (a stale art file or sheet fails), the audio audit and the volume / support audits. Seen in engine captures under xvfb only.

## The maintenance worker's ride (quest 004, round 68)

On his floor the lift runs without the staff room's box: ten floors, down only, once, and the box's own charge is left alone (`QuestLift.ride_ready`; `building_floors.lift_runs`; the car asks `_dest`). With both, down is his and up is the box's. If he dies, his box by the lift
fits fuses exactly like the staff rooms' (`lift_panel.gd`). `docs/QUESTS.md` 004.
Until this round the passenger in the car was drawn as the rig's colour-coded template: nobody dressed a player whose script had been taken off (`PlayerRig.apply` in `_spawn_rider`).

## Open questions

*Answered by the build (checked against the code, 2026-12-07):*

- **Which floors get a maintenance room** — every 3rd floor from 3 to 27 (`WorldState.is_maintenance_floor`: `floor % 3 == 0 and 3 <= floor <= 27`).
  Floor 15 is also a merchant floor (`MERCHANT_FLOORS` 25/20/15/10/5): both exist there, the staff door at x 929 and the merchant's lift at x 1029.5, and where
  their reaches overlap the nearer one answers the press (`floor15_test`).
- **Elevator ride bounds** — clamped, never disallowed: the jump is 5 floors and lands on the last reachable floor ([1, 29], `elevator_destination`); near
  an end the offered direction shows "already near the top/bottom" and does nothing.

*Still open:*

- **Fuse sources** — where else do fuses spawn (scavenge weight, charred rooms, the dead)? Today the maintenance-room anchors are the main faucet (about 30 % of
  their loot table); rarity is not tuned or measured so that a ride every ~5 floors is achievable but not free (the owner's balance call).
- **The interior NPC beat** — optional flavour now, or a hook for a future NPC system? (Not built: the car is empty; only the merchant's one-off "you rode MY
  elevator?" line exists.)
