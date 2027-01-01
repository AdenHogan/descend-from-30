# Characters — stats & traits (v1, built)

A playthrough casts **3 of the 4** characters, one per run (morning / afternoon / night), in a
seeded random order (`WorldState.run_cast()`). Each character now **plays differently**: their
traits are a modifier source in the SAME stat fold as upgrades (`base × ∏mult + Σadd`), so
upgrades stack on top and nothing is ever written directly into a stat.

**Single source of truth:** `WorldState.CHARACTER_TRAITS` (world_state.gd). Each entry holds
`mods` (same shape as `UPGRADE_POOL`), `flags` (qualitative skills), and the player-facing
`tagline` / `perks` / `flaws` the journal's Story tab shows. **Keep `perks`/`flaws` in step with
`mods`** — what the journal promises must be exactly what the game applies.

## Roster

| id | Name (owner-set: Joe, Vivianne, Alex, Amina) | Identity | Strengths | Weakness |
|---|---|---|---|---|
| `blond_man` | Joe (the Tenant) | Steady all-rounder | **Shoves cost 12 points, where everyone else pays 16** (`push_cost` ×0.75: eight from a full bar, and the one emergency shove still leaves him 8 — round 54c); melee −15% stamina | none — the baseline |
| `blond_woman` | Vivianne (the Neighbour) | Endurance + quiet | Sprint drain −20% (2.4 a second); a **36-point reserve** (`reserve_line` +16: two emergency shoves); 15% quieter | Sprints 12% slower |
| `bald_man` | Alex (the Super) | Knows the building by sound | Hears the **EXACT** enemy count at doors + down the stairwell; listens 25% faster; melee −30% stamina | Unlucky: ~20% more enemies per floor; shoves cost 18 (about 12% more) |
| `dark_woman` | Amina (the Nurse) | Lucky hands, shaky aim | **Running costs a third less** (2 a second); scavenge spots hold something +8% more often; rare finds likelier, junk rarer | −15% gun hit chance |

**Since 2026-12-26 every stamina PRICE on this page is halved by the fairness dial (`StaminaRules.COST_SCALE`, `docs/STAMINA.md`): a shove is 8, Joe's 6, Alex's 9.** The stamina column (round 54c, `docs/STAMINA.md`): the bar is 100 points and only rest and items refill it; the bottom 20 is the reserve; a shove is 16, a swing 7 / 10 / 13 by weapon, a run 3 a second and a combat-pace walk 1 a second. Every number above is one multiplier or addition in the stat fold; nothing is written into the character.

## What they look like (designed by hand in round 61, animated by Pixel Lab in round 70)

**All four move in Pixel Lab's drawings since round 70** (their looks are unchanged; the idles are still the drawings below).

All four are drawn in Joe's style now, on Joe's own saved frames, so they walk, climb, search, get hurt and fall exactly as he does and stand beside him as one cast. Owner, 2026-12-25: "great first go through, refine if you can but yeah we'll have to
go through pixel lab to get clear and clean animation sprites".

| | From their portrait | Size beside Joe (80 rows standing in the 108 cell) |
|---|---|---|
| Vivianne | long loose fair hair in many fine strands to the middle of the chest, that swings with the step; a dark green belted coat to the calf over a roll-neck, brown boots | 82 (her hair) |
| Amina | black hair in two high buns on coral ribbons, small white earrings, a short open red jacket with pale buttons over an orange top, a plain black skirt, bare legs, brown ankle boots (`tools/art/amina_look.py`) | 81 with her buns, about 74 without |
| Alex | bald, a blue short-sleeved T-shirt with one cream and orange stripe round the body, dark trousers, tan boots, a few keys at the hip (`tools/art/alex_look.py`) | 84: taller |

- **Drawn by** `tools/art/cast.py` (`cast_parts.py` takes Joe's frames to pieces, `cast_heads.py` the heads view by view, `cast_hair.py` the hair that moves) into `assets/players/{vivianne,amina,alex}_v2/`: 25 strips each, 197 frames, the same names, sizes and timings as
  `joe_v2` (`walk.json` and `clips.json` there serve all four). Never hand-edit the strips. `--check` (in the gate) refuses a frame in pieces, off the floor, cut by its cell or with one of Joe's colours left on it, and any two of the four who are more than 30 % alike.
- **In the game:** `HandDrawnOverlay` and `PlayerRig.drawn(key)`; the body a later character finds is the last frame of their own death. **One switch back:** `PlayerRig.hand_drawn_cast = false` (Joe's own is `hand_drawn_joe`). Locked by `hand_drawn_joe_test`, `corpse_art_test`, `marker_place_test`.
- **What they hold is a real length beside them** (round 70b; `neighbours.py` `HELD`, checked in cm by `hand_drawn_joe_test`): sword 99 cm; the bats and the golf club about 135, LONGER THAN LIFE on purpose (round 70c: at 100 cm the owner twice read them as clubs; go by the eye, not the tape). The bats and the golf club take two hands (`held.two_handed`), the knife, the sword and the hammer one. Only the rope still shows the grey mannequin.
- **(Before round 85) Amina's legs** were 15 of her 44 rows (Joe's 12 of 46): she is the short one because of her body, never her legs.
- To look at them: `python3 tools/art/cast.py --sheet out.png`; in the real light the capture steps `cast:<name>` and `lineup[:<animation>[:<gap>]]` (`tools/scene_capture.gd`).

**Stories (owner round 37):** each character also opens their run on their own cue and carries a personal quest — Joe is
always the tutorial character; Alex hears a scream and finds Mr Hale on 29; Vivianne chases her black cat; Amina is hungry
and locked out. See docs/CHARACTER_STORIES.md.

## The owner's brief → what was built

- **White male (blond_man)** — "all-rounder, two more pushes from the stamina bar, less melee
  drain" → built as asked. His push edge was a ×0.70 push cost (3 pushes into 5); in rounds 49q-49r a shove took a FULL bar, so his edge was a second charge; **since round 54c stamina is a 100-point resource** (`docs/STAMINA.md`) and the edge is back to a cheaper shove: 12 points where the rest pay 16 (`push_cost` ×0.75), so eight from a full bar and still just one emergency shove out of the reserve (it leaves him 8).
- **White female (blond_woman)** — "slightly less stamina drain, slower run speed" → built as
  asked (sprint drain), plus **quieter movement** (Claude's addition, to give her a
  distinct stealth identity: slow-but-enduring-and-quiet). Only the SPRINT is slower, not walking. Her old +15% regen is gone with the regen itself (round 54c): the owner's brief for the new system gave her **a higher reserve line** instead (36 points, "enough for two emergency pushes").
- **Black male (bald_man)** — "improved hearing: exact enemy counts in apartments / downstairs;
  less melee drain; more enemy spawns (less luck)" → built. **Round 54c:** the owner asked for "less push but more weapon swings": his swings cost 30% less (the biggest melee cut) and his shoves cost 18 points (×1.125), the dearest. Exact hearing re-voices the (already truthful)
  listen report as a number; a BREACH room keeps its "something big" read, since its count is a
  stand-in. Extra enemies: counts are small ints, so ×1.2 uses **seeded fractional rounding**
  (2 × 1.2 = 2.4 → 3 on 40% of floors) — deterministic per (floor, run), so the spawner, a
  stair-pan backdrop and the listen report all agree. Corridors + lobby only (apartments unchanged).
- **Indian female (dark_woman)** — "more desirable items (luck), more missed gun shots" → built.
  Luck reweights each scavenge pool by item `rarity` (1 rare … 4 junk) via
  `LUCK_RARITY_WEIGHT` {1: ×1.6, 2: ×1.2, 3: ×1.0, 4: ×0.55}; pool contents only, so draws stay
  seeded/deterministic. Plus the existing `scavenge_bonus` (+8% find rate). **Round 54c:** the owner also asked for "only 1 point reduction for run": running costs a third less (2 a second against everyone's 3).

## New stats added for this (all via the fold)

`melee_cost`, `sprint_speed`, `enemy_count` (mult) and `loot_luck` (add), and since round 54c `push_cost` (mult, the shove's points: 16 × it), `reserve_line` (add, points) and the upgrades-only `walk_cost`, `ice_potency`, `collapse_time` — getters
`get_melee_cost_mult` / `get_sprint_speed_mult` / `get_enemy_count_mult`
/ `get_loot_luck` / `push_cost()` / `get_reserve_line()`. They're also usable by future UPGRADES (e.g. a "Lucky" boon = `loot_luck`). (`push_charges` and `get_push_charges` were retired in round 54c.)

## Testing note

`new_game()` rolls a random master seed, so **any test meets any character**. A test asserting
a trait-affected value or line must be trait-aware (see `listen_noise_test`), or pin a character
by searching seeds for `run_character(1) == id` (see `character_stats_test._play_as`).

## Next (owner's plan)

1. ~~Upgrade benches~~ — BUILT (docs/SCRAP_UPGRADES.md).
2. ~~In-run temporary + permanent upgrades~~ — BUILT v1 as a proposal (docs/PROGRESSION.md).

## The face in the corner (round 75)

The owner on every painted or generated portrait: no front-facing, no anime, "need something more matching our style and not too overly AI designed". So the avatar is **the character's own in-game head and shoulders**, taken off
their standing sprite at its true pixel size and shown at six screen pixels each. `tools/art/avatars.py` makes a sheet a character (`assets/ui/avatar_*.png`, 14 faces across, 6 stages down; `--check` is in the gate, `--sheet F` draws them all);
`scripts/hud_avatar.gd` chooses. To give a new character a face: their row in `WHO` there and in `SHEETS` here.

| Stage | What shows |
|---|---|
| Healthy | clean |
| Hurt | a black eye |
| Injured | the black eye, a split brow bleeding |
| Wounded | blood down half the face |
| Severe | a white bandage over the brow and one eye, blood through it and down the cheek |
| Dying | the same, blinking red once a second |
| Dead | grey, the eye shut, from the moment they fall until the fade |

**Round 76, how it behaves** (owner: "just a bit too bouncy and moves a bit too often... My inspiration here is the Doom guy"): the shoulders never move and nothing breathes or shakes. It blinks, glances to one side now and then, keeps its eyes on what is coming when a weapon is out, pants with the face alone when winded, and only a blow moves the head.
**The line round it is the stance**: green searching, red in combat, dark when dead (`HUD._update_stance_line`). This overrides anything below about breathing or heaving.

**What they are doing about it**, the first that applies: a blow (**wince**), a swing or a shove (**teeth**), scavenging with a thing within 85 px (**screaming**) or 190 px (**frightened**, and for 0.7 s after), out of breath (**heaving**, sweat), the weapon
out (**set jaw**), otherwise calm: they breathe and blink. One still lying on the floor like a body frightens nobody, so the face never gives it away. `tests/avatar_test.gd`.
