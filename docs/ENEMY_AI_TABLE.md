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
  the player in, by a breach flat's entrants, or through a door left ajar (`follower_exit.gd`). No creature flanks (`NPC_AI.md` "Not built").
- Stats are per-script constants and `_ready` overrides (`SPEED`, `DETECTION_RANGE`, `max_hp`, `ATTACK_*`); the only data-driven part is the spawn tables.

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

## 4. Variants (the Overgrown Servant first, then the Rot Servant)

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
