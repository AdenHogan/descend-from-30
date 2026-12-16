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
| `flank` | when 2+ of its kind are aware of the player in a corridor, one holds and one goes the long way (the far stair, or a flat's second door) so you are met from both ends | corridor routes between ends; the pan keeps a kind that leaves the floor |
| `open_doors` | a closed, unlocked flat door is opened after a beat (a noise, a "!"); locked doors and the player's barricades hold it a long time | door state API in `world_state.gd`; `door_ajar_test` |
| `fear_fire` | will not step into or beside a lit fire cell; stops short and mills; a burning one runs at the player (panic) | fire cell query used by `building_floors` |
| `heed_noise` | how far a noise draws it (investigate range) and how long it searches | already in `EnemyMind` (`SEARCH_TIME` 4 s) |
| `herd` | when one spots you, kin within N px turn too (`SPREAD_RANGE` 170 today) | already in `EnemyMind` |
| `light_shy` / `light_drawn` | the Seam is drawn to light; others see further to a torch (`TORCH_AND_DARK.md`) | `LightSense` |
| `prey_survivors` | goes for a nearer survivor (Pod: no, `allows_survivor_prey()`) | already there |

### Per kind (proposed; "—" = does not, "=" = as today)

| kind | flank | open_doors | fear_fire | noise | herd | exception to the shared rules |
|---|---|---|---|---|---|---|
| **Servant** | yes, pairs only | yes, after a beat (the common door-opener) | **yes** — the baseline that others bend | = | = | none: it IS the rule |
| **Deep** | — (too slow; it comes straight) | **breaks** a door (slow, loud, a noise others hear) | — (too big to care; it walks through a small fire and burns) | longer search (6 s) | — (a loner) | its noise pulls the floor; cannot be lured by a thrown can alone |
| **Bloated** | — | — (it flows under / through gaps? OWNER) | — (does not fear fire; it **bursts** if it burns, as it does today) | = | — | pounces; nests on walls (existing); its halves keep the herd trait among themselves |
| **Seam** | — (it hovers, drifts at random) | — (flies over / ignores doors OWNER) | drawn to light (existing); a lit fire is a lure, not a fear | draws to light, not noise | — | the only kind that ignores the floor plane; stays |
| **Chimera** | — | — | = | = | — | holds its distance at lash reach (151-180 px) rather than closing; backs off if you close, like the Pod but slower |
| **Pod** | — | — | **fears fire the most** (already double damage); will not kite into a fire | = | — | kites; ignores survivors |
| **Bulb** | n/a (rooted) | n/a | n/a (takes double fire; cannot flee) | n/a | n/a | rooted wall; four lobbed globs |

Why this shape: the Servant carries the shared rules in full so every other kind is described as "the Servant, except…". That keeps the table small and the
exceptions visible. Everything marked **OWNER** is a design call, not an engineering one.

## 3. Open questions for the owner (answer before code)

1. **Flanking in a one-lane corridor.** The world is a side-on corridor with a back plane in flats, so "flank" can only mean *arrive from the other end* (via the
   far stairwell or a flat's second door). Is that what you want, or should it be simply "they spread out to take the near/far side of a gap"?
2. **Doors.** Should the Servant open ANY closed unlocked door, or only after it has "!"-spotted you through it / heard you behind it? A door left closed today is
   a safe place; this changes that. How hard should a locked or barricaded door hold?
3. **Fear of fire — the flipside.** A thing that fears fire but burns anyway is a panic runner. Do you want panic (a burning one charges, doubling damage as now),
   or flight (it runs from you)?
4. **The Bloated and the Seam and doors** (see the table): both are odd shapes; my default is "neither opens a door".

## 4. Variants (the Overgrown Servant first, then the Rot Servant)

A variant is a base kind + an override block in the same JSON, a `skin` (art), and a biome range. First drafts, all numbers guesses:

| | base | stats | behaviour | fire | where |
|---|---|---|---|---|---|
| **Overgrown Servant** | Servant | hp x1.6, damage 2 (not 1), speed x0.7, sight 70 | `rooted_near_growth`: idles beside plant growth, wakes only when you come within ~80 px or on a noise; once awake a slow heavy pursuer; `open_doors` off (vines hold it); no `flank` | **fire x2** damage, burn cadence 1.0 s, `fear_fire` panic-charges | Green band (floors 12-6), tied to `plant_sites.gd` |
| **Rot Servant** | Servant | hp x1.3, damage 2, speed x0.8 | smells blood: `heed_noise` radius x1.5, searches 8 s; `herd` radius x2 | fire x1.5 | Rot band (20-13) |

Art for both is a separate step: a Pixel Lab pitch (cost, style-drift, Steam AI disclosure) the owner approves first; nothing is generated here.
Every pose is checked against CLAUDE.md "Consistency and logic" 10 (no creature may read as genitals) before it is shown.

## 5. Build order once approved

1. **Measure** which `EnemyMind` patterns each kind really runs today (one headless probe per kind; record in this doc). No code change.
2. `data/enemy_kinds.json` + `EnemyTraits` (read-only helper) with the CURRENT numbers, and a test proving the data equals today's per-script constants
   (a ratchet so the move changes nothing).
3. One trait at a time, each its own commit and suite: `fear_fire`, `open_doors`, `flank`.
4. Variants: the loader, then the Overgrown Servant end to end on a floor-12 seed.
5. Tuning (the A-F package in `BALANCE_AUDIT_2026-11-04.md`, the owner's call) after the traits exist.

Suites that guard this work: `enemy_mind_test`, `enemy_variety_test`, `survivor_ai_test`, `fire_test`, `door_ajar_test`, `crowd_push_test`, and the creature
suites (`seam_test`, `chimera_test`, `pod_test`, `bulb_test`, `bloated_split_test`). The full gate stays a weekend check.
