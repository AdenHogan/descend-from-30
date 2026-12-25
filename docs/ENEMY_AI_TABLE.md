# Per-type AI and variants — PROPOSAL (round 55a, 2026-12-16; nothing here is built; the owner approves before any code)

Owner brief (2026-12-14 to 2026-12-16): "per type AI", "implement exceptions to the rule" (each kind bends the shared behaviour in its own way),
then enemy tuning; biomes start with **Overgrown** (the Green band, floors 12-6) before **Rot** (20-13); a variant of a base kind **changes behaviour
and stats**, e.g. a Servant overgrown with plant rot "hits hard but is more fire damagable".

## 1. Where the code stands (read off the scripts this round)

- Every kind except the Deep extends `enemy_zombie_standard.gd` (Servant): Bloated, Bloated's half, Seam, Chimera via `enemy_zombie_standard`; Pod via
  `enemy_plant.gd` → standard; Bulb via `enemy_plant.gd`. The **Deep** (`enemy_zombie_big.gd`) is a separate `CharacterBody2D`.
- The shared "thinking" is `scripts/enemy_mind.gd` (static helpers: hear / lose / investigate / search / spot / prey / leave via `FollowerExit`). Called from
  the Servant (10 refs), the Deep (9) and the Chimera (1). **The Bloated, Seam, Pod and Bulb do not call it directly** (the first two inherit the Servant's tick;
  I have NOT yet checked which of its patterns each actually reaches — step 1 of the build is to measure that).
- Fire: `on_fire` doubles the creature's damage and burns it on a cadence (`BURN_INTERVAL` 1.5 s); the Pod / Bulb take double fire damage
  (`enemy_plant.gd`). **No creature reacts to fire** — none avoids it, flees it or is drawn to it. No creature opens doors; one enters a flat only by following
  the player in, by a breach flat's entrants, or through a door left ajar (`follower_exit.gd`). Flanking: **BUILT, round 58** (below).
- Stats are per-script constants and `_ready` overrides (`SPEED`, `DETECTION_RANGE`, `max_hp`, `ATTACK_*`); the only data-driven part is the spawn tables.

## 1b. Measured (round 55a step 1, 2026-12-18; read off the scripts, no code changed, no suite run)

**Which shared patterns each kind reaches.** The Servant's `_physics_process` owns hear / lose / spot / prey / idle-search / leave. Every other kind except the Deep
calls `super(delta)` after its own pre-work, so all of them reach it, and none overrides `alert_to_noise` (only the Deep has its own copy: it is a separate script that calls the same `EnemyMind` helpers).

| kind | hear (noise) | lose + search | spot "!" + herd | prey (survivors) | what stops it |
|---|---|---|---|---|---|
| Servant | yes | yes | yes | yes | — |
| Deep | yes (own copy) | yes | yes | yes | — |
| Bloated | yes | yes | yes | yes | **on a wall / ceiling (`wall_mode`) its tick returns early: no thinking at all** |
| Bloated half | as the Bloated | as the Bloated | as the Bloated | as the Bloated | — |
| Seam | yes | yes | yes | yes | its `SPEED` is rewritten every frame (lurching), so "walk to a noise" is lurching too |
| Chimera | yes | yes | yes | yes (`prey_is_ally` checked) | — |
| Pod | yes | yes | yes | **no** (`allows_survivor_prey` false) | its kiting runs in its own tick |
| Bulb | the call is made, but `SPEED = 0` — it can hear and mark "?", it cannot go anywhere | same | spots, marks | **no** | rooted |

So the table's "= as today" entries are true for every kind that can move. Two things to remember when adding traits: a trait added to the Servant tick reaches the
Bloated, Seam, Chimera, Pod and Bulb for free (the Bulb must be told it is rooted), and the **Deep needs the same edit by hand** (it is a separate script).

**Passing the player (for "swing round").** Enemies ignore each other (`_register_zombie_exceptions`: mutual collision exceptions), but they DO collide with the
player — unless `passable_to_player` is true, set by `_make_passable_to_player()` (a staggered, knocked-down or burning one; a player mid-dive roll passes
everything). `_try_resolidify()` takes the exception off again only once the player is HORIZONTALLY clear (`_resolidify_clearance()`: the body's half-width + 21 px),
a guard that exists because re-solidifying while overlapping once lodged the player (a softlock). So swing-round needs no new physics: a creature that decides to
cross grants itself the existing exception, walks through, and the existing resolidify drops it once it is behind. What it does NOT have yet is the DECISION
(the count of kin on each side; `enemy_crowd.gd` ranks the engaged but counts no sides) and a safeguard that a swinging creature is never stuck inside the player.

**Doors and barricades.** `grep` for `open_door`, `unlock`, `door_state` and `barricade` across `enemy_*.gd`, `follower_exit.gd` and `enemy_crowd.gd` finds nothing that
acts on a door: the owner's rule holds today **by absence**, not by a check. The one thing that looks like an exception is a breach flat's `breach_entrants`
(`room.gd`): they arrive through a front door that was **torn out when the flat was generated**, not by an enemy. Flat entry is otherwise `came_in_by_the_door`
(a follower, or a door entrant of a breach flat or a door left ajar). `follower_exit.gd` restricts WHO may go back out by `is_follower` / the `_door_entrant` meta, **not by kind**,
so any kind that follows or wanders through an ajar door may; the stair-block "horde" and a barricade-keeper are future work. The new test therefore has to assert the
absence positively: a closed, a locked and a barricaded door each stay as they were with every kind pressed against them for a long time.

**Fire.** Three sources light an enemy, none of which the enemy can see coming: the floor fire (`building_floors._process`: `_fire_field.fire_hot_at(x)`, x only, then
`on_fire` and `burn_tick`), a Molotov's splash (`molotov_fire.gd`, group `molotov_fire`, `ignite` through `WeaponAffliction`) and a flat's fire (`apartment_fire.gd`).
They are separate nodes with no common "is there fire at x" query for an enemy. `fire_sense` therefore needs ONE helper (`FireSense.hot_near(scene, x, margin)`) that asks
all three, and a "just landed" signal from the Molotov (a new group call) so nearby creatures back off in the first frame rather than on their next look. Once `on_fire` is
true the base already makes a creature passable to the player; panic must not fight that.

## 2. The proposal: a behaviour set per kind, as DATA

One table, `data/enemy_kinds.json` (kinds and variants together, one source of truth), read by a small `EnemyTraits` helper that the Servant, the Deep and
the plant base all call. A trait is a named behaviour with numbers; a kind lists the ones it has. Variants are a kind plus overrides (section 4).

| trait | what it does | needs (unchecked) |
|---|---|---|
| `flank` | **Two forms (owner 2026-12-17).** (a) *Swing round*: when the AI counts too many of its kind on ONE side of the player, the nearest ones pass the player and take the other side, so the player is met from both. (b) *The long way*: when a gap is held, one goes round by the far stairwell or a flat's second door | whether a thing can pass the player in the lane (depth plane? `passable_to_player`?) — to measure; a "too many on one side" count (`enemy_crowd.gd` already ranks the engaged) |
| `fire_sense` | **Intelligence about fire (owner 2026-12-17).** Never walks into a lit fire cell or stands beside one; when a Molotov lands it backs away and keeps clear until the fire dies; a creature that is itself ALIGHT **panics and runs** (away from the flames, no attacks while it runs) until it burns out or dies. It may still be burned and die — it can be caught, trapped, or forced through a fire — but it does not choose to stand in one | fire cell query used by `building_floors`; the Molotov's landing event; `enemy_fire.gd` |
| `heed_noise` | how far a noise draws it (investigate range) and how long it searches | already in `EnemyMind` (`SEARCH_TIME` 4 s) |
| `herd` | when one spots you, kin within N px turn too (`SPREAD_RANGE` 170 today) | already in `EnemyMind` |
| `light_shy` / `light_drawn` | the Seam is drawn to light; others see further to a torch (`TORCH_AND_DARK.md`) | `LightSense` |
| `prey_survivors` | goes for a nearer survivor (Pod: no, `allows_survivor_prey()`) | already there |

**A rule, not a trait (owner 2026-12-17): NOTHING opens a closed door or removes a barricade — no kind, no variant, ever.** Doors and barricades are the
player's safeties and hindrances; an enemy that bypasses them changes the game's design. Enemies reach a flat only through a door that is already open or
left ajar (`follower_exit.gd`, `door_ajar_test`), and may follow the player in through one. Bloated, Seam and Pod may enter open rooms and follow through an
ajar door; the Bulb is rooted. The proposed `open_doors` trait and the Deep "breaking" a door are **withdrawn**. This gets its own test (below) so a later
change cannot add a bypass by accident.

### Per kind ("—" = does not, "=" = as today)

| kind | flank | fire_sense | noise | herd | exception to the shared rules |
|---|---|---|---|---|---|
| **Servant** | yes, both forms | **yes** — the full rule (avoids, backs off a Molotov, panics when alight) | = | = | none: it IS the rule |
| **Deep** | swing round only (slow; it commits to a side) | yes, but slower to react (big, stubborn): keeps clear of a fire, backs off a Molotov, panics when alight | longer search (6 s) | — (a loner) | its footfalls are a noise others hear; cannot be lured by a thrown can alone |
| **Bloated** | — | yes (it bursts if it burns, as today); keeps clear, backs off | = | — | pounces; nests on walls (existing); its halves keep `herd` among themselves |
| **Seam** | — | yes — shies from flame it can feel; still DRAWN to a light that is not fire (a lamp, the torch) | draws to light, not noise | — | the only kind that ignores the floor plane; hovers |
| **Chimera** | — | yes | = | — | holds its distance at lash reach (151-180 px) rather than closing; backs off if you close |
| **Pod** | — | **the most** — already takes double fire damage, so it keeps well clear and will not kite into flame | = | — | kites; ignores survivors |
| **Bulb** | n/a (rooted) | n/a — cannot move; takes double fire and burns where it stands | n/a | n/a | rooted wall; four lobbed globs |

Why this shape: the Servant carries the shared rules in full so every other kind is described as "the Servant, except…". That keeps the table small and the
exceptions visible.

## 3. Decisions (owner, 2026-12-17) and what is still open

Decided:
1. **Flanking:** both forms (above). The "swing round" one is the owner's own addition.
2. **Doors:** nothing opens a door or removes a barricade. A hard rule with its own test.
3. **Fire:** panic and run when alight; keep away from fire and from a fresh Molotov; intelligence, not mindless standing.
4. **Bloated / Seam / Pod / Bulb:** no door-opening (now true of every kind); they may enter open rooms and follow through a door left ajar.

Still open, none blocks step 1:
- *Can a thing pass the player in the lane?* If the corridor lane is solid for the player's body, "swing round" needs a rule (a short dive past through the
  depth plane? only past a player who is mid-swing or sprinting?). I will measure how enemies and the player collide before proposing one.
- *Does a panicking creature attack?* My draft says no while it runs; a cornered one (nowhere to run) fights.
- *How long does a Molotov scare a creature?* Draft: until the fire's cells are gone plus about a second; creatures farther than ~2 corridor cells ignore it.
- *Which kinds may follow through an ajar door* — I will read `follower_exit.gd` for any kind restriction and report it, not change it.

## 3c. Taking turns, as built (round 60, `scripts/enemy_crowd.gd`, `tests/enemy_turns_test`)

A body rests after its own blow (`attack_rest` per kind in `data/enemy_kinds.json`; 0 = a plant, which takes no turns) and the blows from one side of the player fall on a beat that quickens with depth. The rule, the numbers before and
after, and the dials: `docs/ENEMY_TUNING.md`. **A new kind gives its row an `attack_rest`, sets `BLOW_REST` to match, and, if its attack is more than one blow or it leaps, answers `swing_blows()` / `blows_due()` for itself.**

## 3b. Flanking, as built (round 58, `scripts/flank.gd`, `tests/flank_test`)

Every creature with the shared brain owns a `flank` object; the traits `swing_round` (Servant, Deep) and `long_way` (Servant) in `data/enemy_kinds.json` switch it on.

- **Swing round:** 3 or more on one side of the player and at least 3 more than on the other; the nearest one that can stands for 0.4 s under a `!`, then walks past at 1.5 x its speed and stops just outside its own reach on
  the far side. It does not strike while it passes. One pass per 8 s for the whole pack. Never on floors 30-29, never without clear floor beyond the player (a wall, a person or a fire there refuses it), never on a balcony.
  A shove, a blow or a fire ends it; it uses `make_way`, so it is only solid again once clear of the player.
- **The long way:** the player has held the same 90 px against 3 or more for 6 s: the one at the BACK turns (`?`), walks to the stairwell behind it, goes dark, and comes out of the opposite stairwell 9-15 s later, the same creature
  with the same hp. A barricade on EITHER stairwell shuts it off. Going after it (within 90 px) brings it back into the fight. It waits in the stairwell while the player stands within 130 px of the mouth. Once per 40 s. While it is away it
  is remembered standing at the stairwell it will come from, so saving or leaving the floor loses nobody. (The floors above and below are not walked: the trip is a wait.)
- **Not built:** going round through a flat (no flat has a second door). All the numbers are first guesses for the owner's playtest.

## 3c. Fire sense for every kind that walks (round 59)

`fire_sense` now sits on the Servant, the Deep, the Bloated and its halves, the Seam, the Chimera and the Pod (never the rooted Bulb). Per kind in `data/enemy_kinds.json`: `fire_margin` (how much further it keeps off: the Deep 1.2, the Pod 1.35) and
`fire_react` (seconds between looks: the Deep 0.4). What differs in play: the Bloated and the Seam will not spring or dive ACROSS a fire (`FireSense.path_clear`); a Pod with a fire at its back counts as cornered and stands its ground; anything alight drops what
it was doing and runs unless it is cornered. **A shove, a stagger or a knockdown always wins over the retreat** (it did not before: a creature shoved at the flames cancelled the shove), and a retreating one finishes a blow it had begun standing still.

## 4. Variants (the Overgrown Servant first, then the Rot Servant)

**BUILT, round 59: the Overgrown Servant** (`scripts/enemy_zombie_overgrown.gd`, `scripts/enemy_variants.gd`, the `overgrown` row, art `creatures.py overgrown()`, suite `overgrown_test`): floors 12-6, 25 / 35 / 45 % of a floor's Servants by run, only where a plant
grows; stands rooted against it, silent, can be walked past if you creep; walking within 80 px, a noise, a hit, a shove or fire tears it loose (0.7 s of leaves and rustling: the warning). Awake: speed 28 (x0.7), 1.6 x the health, hits for 2, burns 2 a second. Left alone 14 s it roots
again. In the flats of those floors too since round 62 (`docs/OVERGROWTH.md` "Planned rooms"). All numbers are first guesses. The Rot Servant and a Rot Bloated are built since round 63, with different numbers from the first guesses below: `docs/ROT.md`.

A variant is a base kind + an override block in the same JSON, a `skin` (art), and a biome range. First drafts, all numbers guesses:

| | base | stats | behaviour | fire | where |
|---|---|---|---|---|---|
| **Overgrown Servant** | Servant | hp x1.6, damage 2 (not 1), speed x0.7, sight 70 | `rooted_near_growth`: idles beside plant growth, wakes only when you come within ~80 px or on a noise; once awake a slow heavy pursuer; no `flank` | **fire x2** damage, burn cadence 1.0 s, `fire_sense` (panics and runs when alight) | Green band (floors 12-6), tied to `plant_sites.gd` |
| **Rot Servant** | Servant | hp x1.3, damage 2, speed x0.8 | smells blood: `heed_noise` radius x1.5, searches 8 s; `herd` radius x2 | fire x1.5 | Rot band (20-13) |

Art for both is a separate step: a Pixel Lab pitch (cost, style-drift, Steam AI disclosure) the owner approves first; nothing is generated here.
Every pose is checked against CLAUDE.md "Consistency and logic" 10 (no creature may read as genitals) before it is shown.

## 5. Build order once approved

1. **Measure** which `EnemyMind` patterns each kind really runs today (one headless probe per kind; record in this doc). No code change.
2. `data/enemy_kinds.json` + `EnemyTraits` (read-only helper) with the CURRENT numbers, and a test proving the data equals today's per-script constants
   (a ratchet so the move changes nothing).
3. The no-door-bypass test first (a rule that must hold from day one: no kind opens a closed door or removes a barricade), then one trait at a time, each its own commit and suite: `fire_sense`, then `flank`.
4. Variants: the loader, then the Overgrown Servant end to end on a floor-12 seed.
5. Tuning (the A-F package in `BALANCE_AUDIT_2026-11-04.md`, the owner's call) after the traits exist.

Suites that guard this work: `enemy_mind_test`, `enemy_variety_test`, `survivor_ai_test`, `fire_test`, `door_ajar_test`, `crowd_push_test`, and the creature
suites (`seam_test`, `chimera_test`, `pod_test`, `bulb_test`, `bloated_split_test`). The full gate stays a weekend check.
