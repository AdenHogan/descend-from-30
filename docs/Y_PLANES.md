# Y-PLANE MAP — the locked floor reference

**This is the single source of truth for every Y plane on a corridor floor.**
All values are in world-space Y (down is +). They are either **read from code
constants** or **measured at runtime** (headless trace of collision bottoms /
sprite geometry) — never eyeballed. Before touching anything that positions or
slices an actor on the vertical axis, read this file. When you change a value in
code, update it here in the same commit.

Reference floor: `scenes/building_floors.tscn` (floors 1–29; the corridor is the
same geometry on every one). Lobby (0) and hallway (30) differ where noted — but their
TILEMAPS are now the same band as every corridor (Y **243 … 435**, 12 rows, X 115 … 1235):
the hallway's blue filler rows (435 … 483 and the top row) and the lobby's empty top rows
(243 … 275) are gone, so all three stack flush at a pitch of 192 in the stair pan (locked by
`transition_seam_test`). The lobby now has the corridor's end walls too (x ≈ 128 / 1224).

Corridor X span: **115 … 1235** (walls outside that).

---

## 1. The one true walking plane (FEET line)

There is exactly ONE line every actor's FEET rest on when standing on the
corridor floor. Measured (collision-bottom of the CollisionShape2D):

| Actor            | origin y (standing) | collision-bottom (FEET) |
|------------------|---------------------|-------------------------|
| Player           | ~386 (spawns 391)   | **419**                 |
| Standard zombie  | **370**             | **419**                 |
| Big zombie       | **374**             | **419**                 |
| Crawler (and its half, round 51b) / Long Arm / Spitter | **374**     | **419**                 |

- **FLOOR_FEET_Y = 419** — the floor line. Anything that should "stand on the
  floor" must have its collision-bottom here, NOT its origin.
- Origin ≠ feet. The offset differs by sprite/rig:
  - standard zombie collision-bottom = `origin + 49` → origin **370** ⇒ feet 419.
  - big zombie collision-bottom = `origin + 45` → origin **374** ⇒ feet 419
    (bigger capsule, DIFFERENT offset from the standard — measured; corridor
    scenery placement uses `building_floors.BIG_ZOMBIE_SETTLED_Y = 374`, never 370).
  - crawler / long-arm / spitter collision-bottom = `origin + 45` → origin **374** (the Bloated's half, `enemy_zombie_crawler_half.tscn`, is a 56 x 36 box at local y 27: the same bottom, +45, so a half is born at its parent's own y and `tests/bloated_split_test` checks the feet are level)
    ⇒ feet 419 (all three sit on the same line as the big; their sprites' feet were
    measured at frame-row 79, scale 3 → offset 45). `building_floors.ENEMY_SETTLED_Y`
    holds the per-type origin (standard 370, every other rig 374) for scenery placement.
    NOTE: the crawler's box was made TALLER (60px, local pos y=15) so a push connects
    into the blank space above its low body — it grew UPWARD only, collision-bottom
    stays at `origin + 45` = 419, so this plane is unchanged.
  - player collision-bottom = `origin + 33` (capsule pos y=2 + half-height 31) → origin
    **386** ⇒ feet 419. The player is SPAWNED at origin 386 on every corridor scene
    (`building_floors.PLAYER_PLANE_Y`, `hallway`, `lobby`, `stair_pan` SPAWN_*), and
    `player._move_locked` pins Y so a crowd can never shove it off. HISTORY: spawns used to
    be 391 (stair) / 388 (door/elevator), which — because the pin freezes the SPAWN Y and
    never lets the floor settle it — left the player resting 2–5px BELOW 419, standing under
    the enemies with its legs poking beneath corpses. Measured + fixed; locked by
    `plane_lock_test` (`_test_player_feet_on_enemy_plane`).
- **DRAWN feet (owner round 33 — "corpse bodies are below the player y plane").** Collision feet are 419 for every rig,
  but the DRAWN feet were not: the player's art ends 1 px ABOVE its collision bottom (drawn 418), the enemy art 2-3 px
  BELOW (drawn 421-422) — so every standing zombie sat 3-4 px under the player and a corpse, all its mass on that bottom
  row, read as lying in FRONT of the floor. `scripts/enemy_feet.gd` (`EnemyFeet.lift_sprite`, called in the standard
  family's and the big's `_ready`) raises each enemy's SPRITE so its lowest Idle pixel sits at collision-bottom − 1 = the
  player's row: **drawn feet 418 in a corridor, 352 in a flat, alive or dead** (the Death frames end on the same row as
  Idle). Collision, origins and every number above are unchanged. Locked by `enemy_variety_test._test_drawn_feet_level`.
- **THE DEAD LIE IN FRONT OF WHOEVER STANDS LEVEL WITH THEM (owner round 48h — "I am standing on top of bodies in an over clipping way, both for NPCs and
  enemies… have those elements in front of players feet… so it looks like player is walking behind them and they sprawled out in the room"; supersedes
  round 37's "sit 6 px back").** Everything is sorted by FEET ROW, like the rest of the 2.5D scene. A body that is **level with the player (its feet at most
  `CorpseDepth.SAME` 3 px ABOVE theirs) or nearer (below them, up to `REACH` 40 px)** draws **over the actors (z `Z` 2)**: the player walks behind it, their
  lower legs hidden by the body. A body clearly BEHIND the player (further up the screen) stays under them (z 0) — a player in front of it draws over it, as
  anything would. A player up on a back plane (feet 339, 14 px behind the lane's 353) is behind a body on the lane, so the body is over them there too.
  Bodies lie EXACTLY where they fell / were placed: nothing is shifted any more (`RISE` and `FRONT_GAP` are gone; `tools/art/nest.py BODY_RISE` is 0 =
  `CorpseDepth.BAKED_RISE`). `scripts/corpse_depth.gd` is one node per world scene (`CorpseDepth.ensure(root)`: flats, corridors, the hallway, the lobby —
  each sorts only the bodies under its own root, and `REACH` keeps a pan's second floor from interfering). The kinds it sorts, each by its own feet row: a
  live enemy that died there (feet = origin + collision bottom) and a RISER still lying, a dead resident or survivor (feet = origin), the static sprite a
  re-entered flat lays (`room_corpse`, meta `feet_y`), the BAKED dead of a breach / corpse story (`nest_dead`, one sprite a body, meta `feet_off`), a corridor's
  baked dead decal (`corridor_dead`: its feet are the sprite's bottom row) and the body of a previous character (`player_corpse`). Things that must stay readable
  over a body — loot stars and drops, search spots on a body (`dead_<slot>_<k>`), the flies — are z `Z + 1` (3, = `room.OVER_ART_Z`). Locked by
  `corpse_depth_test` (mutation-checked).
- **Never align two different rigs by their ORIGIN.** Matching origins puts a
  bigger rig's feet lower. Align by FEET (collision-bottom = 419). This is the
  bug that made the stair enemy sit 18px low.
- A static floor collider holds resting zombies at feet=419 (origin 370). A body
  that arrives BELOW the floor gets snapped up when its collision turns on — that
  snap reads as a "rubber-band." Emerge/spawn AT the resting origin to avoid it.

`base_walk_y` on a zombie is its home line; plane-pursuit may aim the origin at
the player, but the floor collider resolves feet back to 419.

**Player CORPSE (recoverable body, `player_corpse.gd`)** is placed by the dead character's
**FEET** — `player.feet_position()` (= origin + 33 → **419** in a corridor) — and drawn LYING
ON that line (every shape at local y ≤ 0; its detection circle is lifted to local y −20 so it
overlaps a standing player's capsule). HISTORY: v1 recorded the player's ORIGIN (386), so the
body floated ~27px above the floor. Records now carry `"feet": true`; an older record without
it is grounded on spawn by `WorldState.PLAYER_FEET_OFFSET` (33) so saved bodies are kept, not
lost. Locked by `corpse_recovery_test` (`_test_grounding`).

Apartment interiors (`room.tscn`): module ColorRect is 240×144 (320×144 before round 49h) at instance y 224, so a
module spans world Y 224..368; the interior floor is Y 352. **Apartment FEET line = 353** (measured: every actor's collision-bottom once settled). Enemies spawn at origin 321 and physics-settle UP onto it — standard → origin **304**, big/crawler → **308**; the player stands at **320**. Anything placed WITHOUT physics (burnt corpses, a recorded body, a floor drop = 353 − REST_LIFT, frozen BalconyPan backdrop scenery) goes straight onto those settled lines (`room.ROOM_FEET_Y` / `ROOM_STD_ORIGIN_Y` / `ROOM_BIG_ORIGIN_Y`) — at 321 they sat ~17px sunk into the floor. (These are ROOM-LOCAL: the room scene's root sits at
(-1,-1), so global = local − 1.) **Breach-nest WALL CRAWLERS** (owner round 21, `enemy_zombie_crawler.
start_on_wall`) hang off the settled 308 line: on the back wall at 308 − 38..52 (body upright, ×0.85
for depth), on the ceiling at 308 − 70..76 (upside down); they drop and land ON 308 and are always
RECORDED at 308, never in the air. Scavenge anchors (Marker2D)
sit at module-local y 76..131 → world **~300..355** (furniture level). WALL WINDOWS
(`apartment_window.gd`, one per non-balcony module, seeded left/right) sit ON THE WALLPAPER
band of the module art: world Y **262** (`room.MODULE_WINDOW_Y`, module-local 38; pane + frame
span local ~10..66, under the crown moulding at 0..5 and above the chair rail at 70). History:
252 (forced gap, read jammed at the ceiling on the flat placeholder) → 284 (local 60 — once the
real module art landed it ran through the chair rail into the panelling and over the furniture,
owner round 9) → 262. Still ABOVE every scavenge node. Module art keeps the window boxes bare
(`tools/art/pixlib.py` WIN_L/WIN_R, checked on every generate). The balcony window light stays
at world Y 210. Per-module blueprints (every room plane, nodes, step-up spots, the player to scale):
`tools/gen_module_blueprint.py` → `docs/blueprints/` (the LOCKED room template; its README has the plane table).

Apartment PERSPECTIVE + SHELL (`module_walls.gd`, `room_shell.gd`, owner round 9): horizon
`VY` **224 = the ceiling line** (was 190: it tipped every wall top down into a heavy slab wedge —
"ceilings too low"); back wall top `TOP` 224, wall/floor seam `SEAM` **324**; depth scale
`s = (floor_y − 224) / 100`, so wall tops stay level on the ceiling and only the floor recedes. The
FRONT cut plane is floor y **360** (s 1.36); the walking lane (feet 353) is s 1.29. Interior
doorways (round 18: a STATIC frame straight on, `module_walls._door_frame`) — the jamb stands on the
floor at y **338** (the back of the opening, the saddle runs on from there), the head casing is
`HEAD_Y` **245..248**, clear of the tallest enemy's drawn top (spitter 257, big 260); the END walls'
lintel is still back-plane rows 0..17 (`DOOR_ROWS` 18, ≈247 at the lane). The FRONT DOOR spans floor
y 338..356. The room CAMERA BAND is **215..375** (`room.ROOM_BAND_TOP` 215 == `balcony_pan`'s copy,
checked): a 9px ceiling slab (215..224, plaster edge at its foot) and 7px of this flat's own floor in
section (368..375, boards on top) — stacked 160 apart in a balcony pan they make one slab. The
camera's horizontal limits are SOLVED so a pinned view shows only `SECTION_SHOW` 5px past each end
wall's cut, and the SOLID end walls + exit trigger sit where the drawn wall meets the floor at the
lane (`room.wall_foot_left/right` ≈ 78.9 / 1107.1 at 1152 wide) — the player stops at the wall they
see (was 112 / 1074, an invisible wall ~33px short). **Round 52d:** the END walls are drawn from a FIXED eye per end - where that camera stands when pinned at the end
(`ModuleWalls.end_eye`, told by `room._set_end_eyes`; a passive backdrop works the same two numbers out from the screen the camera frames) - so an end wall, its foot and the shell's
section never move as the player nears them (they used to follow the live camera); and the end wall's face and the floor wedge past each end's module edge wear the shade the module keeps
at that edge (`RoomDepth.edge_alpha`), so the floor is one colour across the edge. The stone TileMapLayer is hidden (no collision).

Actor DRAWN FEET (measured, `tools/measure_rigs.gd` per frame): player lowest opaque pixel = 352
(collision 353). Big / crawler / long-arm / spitter draw 3px BELOW their collision foot (355). The
standard's lowest rows are near-black boots that vanish on dark floors, so it read a boot higher
than everyone else; its sprite is dropped one art pixel (`offset.y = 1` × scale 3 → soles at 355),
matching the other enemy rigs.

BACK (scavenge) PLANE (`back_plane_spot.gd`): stepping up to set-back furniture puts the player's
FEET at **339** (`room.ROOM_FEET_Y` 353 − `BACK_PLANE_RISE` 14; origin 306) — ~15px IN FRONT of the
furniture's base (324): at 328 the player read as standing ON the bookshelf's bottom (owner round 9).
Sprite scale = the room perspective between the lines, s(339)/s(353) ≈ 0.89. No x movement up there; saves record the walking line.

STEALTH PLANES (owner round 49o): the plane table that says, per plane, what the dead see, whether they can reach you, your noise, the screen and the prompt is `docs/STEALTH_SPACES.md` §2 / `scripts/stealth.gd` `PLANES` — a new plane states all of them there. HIDDEN (inside a wardrobe, or against the wall by the front door) keeps the player on the lane (feet 353): they slide to the piece's x and the camera zooms; nothing on the Y axis moves. COVER (a second line behind low furniture) is designed, not built.

THE BALCONY (owner round 14 — **`scripts/balcony_geo.gd` is the single source**; the art
`tools/art/balcony.py`, the player, `enemy_plane.gd`, `balcony_pan.gd`, enemy memory and the blueprints
all read it). A balcony is a LOGGIA behind a doorway in the back wall of a study / dining room (module
x 12..88 around the centre x +50), NOT a door drawn over the room:

| world | local | what |
|---:|---:|---|
| 244 | 20 | the doorway's LINTEL (`LINTEL_Y`) |
| 288 | 64 | the HANDRAIL (`RAIL_TOP_Y`) — actors on it are drawn × 0.67 (`RAIL_SCALE`) |
| 310 | 86 | the far edge of the balcony floor, the rail's base (`EDGE_Y`) |
| **319** | 95 | **BALCONY FEET** (`FEET`) — player + enemies out there, drawn × **0.74** (`SCALE` = 95/129) |
| 324 | 100 | the doorway's SILL = the room's wall/floor seam (`THRESHOLD_Y`) |

`RISE` = 353 − 319 = **34** (player origin 320 → 286; standard origin 304 → 270, big 308 → 274).
**A step up off the floor is measured from the FLOOR, never from the body's own y (round 59):** the player's from `player._leave_the_floor()` (climbing out of a bath the body is part way down for 0.3 s), a thing's from
`EnemyPlane.lane_line()` (laid in a flat at 321, it settles to 304 / 308 over its first frames). There is no gravity here: a wrong line is kept until the scene is left. `tools/monkey` looks for it.
Half-width **26** either side of the centre. The player's sprite shrinks about its FEET
(`player._set_plane_depth`) so the DRAWN feet stay on 319 (scaling about the origin floated them 9px).
The DESCENT SLICE (`balcony_pan.gd`): hop onto the handrail (origin 255), then the sprite is clipped
from **288** (the upper handrail — they sink behind the railing) down to **404** (160 + the lower
doorway's lintel — they reappear at the top of the lower doorway), drop to the lower handrail (origin
415), hop over it onto the lower balcony (origin 446). The rope is clipped by the same band. (Before
round 14: a placeholder door drawn over the room, feet 328, scale 0.88, slice 272..402.)

**Round 54a — Joe's own drawings of the JUMP** (the owner: "That fall animation and drop down, can you implement it
into the balcony drop too. We'll fit rope animations in another time"). `BalconyPan.jump_drawn(sprite)`: his overlay
has `walk_up`, `vault_up` and `vault_over`. A ROPE, another character and a Joe without them keep everything above
unchanged (the hop onto the handrail, the slide, the old touchdown). The drawn jump:
- **the step + climb replace the hop onto the handrail**: his back-view step (`walk_up` on its own clock, 0.25 s) from
  the balcony's origin 286 to the climb spot - feet **315** (`JUMP_CLIMB_FEET`, a step in front of the railing's foot
  310), origin **282**, drawn × **0.70** (`JUMP_CLIMB_SCALE`; the room's perspective gives 0.709) - then `vault_up`
  scrubbed over 0.56 s (`JUMP_CLIMB_TIME`) with the BODY still: the strip's cells carry the rise (counted twice he would
  end above the rail). The climb's last frame has its lowest pixel at y 271.6, ABOVE the handrail's 288, so nothing is
  cut when the slice arms - it is armed AFTER the climb, as it always was, and is OFF for the step and the climb (his
  legs are below 288 for half of it). The facing is forced right (`flip_h` false): a balcony has no side to be on.
- **the drop** replaces the slide: gravity from y 282 to the lower handrail's origin 415 at the OLD slide's own pace
  (`JUMP_GRAVITY` = 2 · 160 / 0.6² = 889 px/s², ~0.55 s), `vault_over` scrubbed over the stretch that can be seen -
  until the body reaches `jump_swap_y()` = 288 + `JUMP_UPRIGHT_TOP` (48) × 0.70 = **321.6**, where the upright idle he
  lands as is wholly behind the railing (its crown at exactly 288; the strip's last frame at 292.2) and the slice
  hides it: from there he is the plain idle, his size easing 0.70 → 0.67 on the way, hidden. `JUMP_UPRIGHT_TOP` is
  the idle's crown above the origin, measured on the live overlay by `stair_transition_test`.
- **the landing** on the lower balcony (origin 446, × 0.74; the hop onto it is the old one): the FALL onto his backside
  (`vault_fall`, `JUMP_FALL_TIME` 1.2 s) when the jump's injury is applied (every real jump: `jump_hurts()` = a pending
  injury outside god mode), the SQUAT (`vault_land`, `JUMP_SQUAT_TIME` 0.56 s) when it is not, the old touchdown when
  he has neither strip. The body is still for it (the drawing carries the fall; no slide - there is no post to keep
  off). The injury and the red flash land on its FIRST frame (HP, portrait and figure agree), `balcony_arrival_hurt`
  stays false so the fresh Joe the scene swap brings is not flashed a second time (the old touchdown and the rope's
  slip keep it true); he ends as the plain idle, unmirrored, which the held frame and the fresh Joe both are.
- The pan runs about 1.3 s longer than the old one (≈ 3.0 s against ≈ 1.7 s).
- **the thud** (the owner, asked whether the fall should be heard like the vault's: "A thud yes"): the banister
  vault's own sound - one of its five plank impacts (`impactPlank_medium_000-004`, `BalconyPan.JUMP_THUDS`), a one-shot
  at the body on the SFX bus (Master while no SFX bus exists, as for the vault), on the player's own parent - played on
  the frame the body touches down, the same frame as the injury: a drawn landing's first frame, or the old touchdown's
  injury. EVERY jump makes it, whoever jumps and however it is drawn; a ROPE does not. **No stealth noise** goes with
  it: the vault emits one the dead can hear (`emit_noise`), this pan never has, and whether a balcony fall should be
  heard by them is a gameplay call the owner has not made.
- Not matched, by design: the clip's banister is chest-high (~57-61 cell px), the balcony's railing waist-high (22 px
  above its foot), so at the grab his hands are a few px above the railing's top. Read in captures as a leap; not
  measured on a real monitor.
Checks: `stair_transition_test` (`_test_balcony_math`, `_test_balcony_jump` ×7 - god, hurt, hurt without the fall strip,
hurt without either landing strip, hurt without the climb's strip, the same in god mode, a rope - and `-- --only=balcony` runs them alone;
`_verdict_balcony_thud`: one plank impact per jump, none for the rope, playing, at the body, on the floor line, with the
landing's first frame / the old touchdown's injury).

---

## 2. Spawn / arrival planes (`building_floors.gd`, `stair_pan.gd` — must match)

| Const                 | value          | meaning                                  |
|-----------------------|----------------|------------------------------------------|
| `SPAWN_LEFT_TOP`      | (148, **386**) | left stair arrival, came from below (up) |
| `SPAWN_LEFT_BOTTOM`   | (188, **386**) | left stair arrival, came from above (dn) |
| `SPAWN_RIGHT_TOP`     | (1201, **386**)| right stair arrival (up)                 |
| `SPAWN_RIGHT_BOTTOM`  | (1162, **386**)| right stair arrival (dn)                 |
| `CORRIDOR_PLANE_Y` / `PLAYER_PLANE_Y` | **386** | player spawn/walk origin (feet 419) |
| zombie seed y         | 388 (KEY only) | the seed's y stays in spawn keys so saved kills match — never a position |
| zombie SPAWN position | **370 / 374**  | each rig's own settled origin (`ENEMY_SETTLED_Y`: standard 370, big/crawler/long-arm/spitter 374) — feet on 419 from FRAME 0 |

(This table read 391/388 until the sweep that re-measured it — those were stale.) **Enemies
spawn STANDING on their line** (corridor, lobby, corridor boss, Floor 30 tutorial zombie, the
listen-ambush spawn): spawning at 388 and waiting for physics to lift them showed them 18px sunk
on any paused/first frame (the owner saw it in the lobby). Locked by
`building_floors_test._test_enemies_stand_on_the_line_frame_zero` (physics paused; every standing
enemy's feet == 419). The player origin 386 is NOT an enemy value — each rig uses its own.

---

## 3. Stair TRIGGERS (the authoritative stair-centre X, y=391)

The player snaps to the trigger X when using stairs, so it is the true "middle
of the staircase" — use it for placement, NOT the art texture centre.

| Trigger                     | position     |
|-----------------------------|--------------|
| `stair_left_down_trigger`   | (148, 391)   |
| `stair_left_up_trigger`     | (188, 391)   |
| `stair_right_down_trigger`  | (1202, 391)  |
| `stair_right_up_trigger`    | (1162, 391)  |

`SHAFT_BLOCK_HALF_WIDTH` = 52 (stairwell.gd) — a zombie within ±52 X of the
trigger counts as "on the steps" for the crossing lock.

---

## 4. Staircase ART boxes (measured from the visible sprite)

Sprites: `HallwayStaircase{Left,Right}` (DOWN: the dark way down + a banister over the open well) and `Lobby{Left,Right}`
(UP, visible yellow steps). Pixel art from `tools/art/stairwell.py`: texture **80×144 at scale 1**, centred at
(171, **334**) / (1179, 334). It fills the WHOLE stair opening, from just under the corridor's lintel down to the
floor (owner round 31e — the corridor art's filler band used to show above a shorter 80×115 sprite):

- **Left**:  x [131, 211], y [**262**, 406], centre x 171.
- **Right**: mirror about corridor centre (675) → centre x 1179.
- Art **top edge** y = **262** (the lintel is 257..261); art **bottom** y = **406**.
- The art is DESIGNED on rows 0..114 = world 291..405 (stairwell.py `EXT` = 29 rows above that); the yellow
  up-steps' top / the stair-back line is design row 40 = world 331 (round 31f: the flight climbs halfway up the opening; the turn heights follow it); the DOWN half-wall's capping-rail top is design
  row 66 = world **357** (`stair_pan.VAULT_RAIL_TOP`; was 76 / 367 until owner round 31h raised the wall).
- **Banister vault** (`stairwell.vault_banister`, `stair_pan._vault`): the banister zone is centred 40px from the
  DOWN trigger toward the corridor (x 188 left / 1162 right) — exactly the floor below's stair-arrival x. The
  player steps up 10, climbs to feet 357 (origin 324) on the half-wall's cap, hops 6 and falls; the slice shader
  hides every pixel in the band `stair_pan.vault_gap` = [357, 262 + one floor] (the cap down to the floor below's
  opening top), so they drop behind the wall and out of the lintel below feet first, landing on origin 386 (+ one floor).
  **Round 53q - Joe's own drawings of it** (`stair_pan.vault_drawn`: his overlay has `walk_up`, `vault_up` and `vault_over`; anyone else keeps all of the above): the step up is his back-view walk (own clock); the climb is `vault_up` scrubbed over `VAULT_UP_TIME`
  0.56 s - the strip's cells carry the rise (it is placed raw: the boots leave the floor line on its frame 4 and the figure ends horizontal, its lowest pixel about 8 px above the cap), so the BODY stays at origin 376 (step 10 up from 386) and is NOT tweened to the cap, or the rise
  would count twice; the hop is gone (the strip's spring is the hop). The drop is `vault_over` scrubbed from the frame the body lets go (the fall is the same gravity, from 376 now) to `vault_swap_y()` = `VAULT_RAIL_TOP + VAULT_UPRIGHT_TOP` = 357 + 48 = **405**, the body y at
  which the upright idle he lands as (crown 48 px above the origin: its top row is 28 of the cell's 108, the cell's bottom edge 32 below the origin) lies wholly under the cap - and so does the strip's last frame (crown at 363) - so the swap to the idle is made inside the hidden band,
  never in view. While the drop is drawn it is seen ABOVE the cap in front of the open well of the floor he leaves (no louvred wall there: the post's x limit is NOT armed yet, it goes on at the swap); the hidden band is armed from the let-go. Left-hand stairwell: `flip_h` (the mirror; NW).
  **Round 53r - the landing, drawn** (`stair_pan.vault_land_drawn`: his overlay has `vault_land`; independent of the climb and the drop - one without the other is still drawn, and the rest is the old way): the touchdown, which 53q left as the old crouch and squash, is his own `vault_land` strip SCRUBBED over `VAULT_LAND_DRAWN_TIME` 0.56 s (9 frames at the 16 fps it was drawn at) from the frame the body touches down - the hurt, the noise and the thud land on that same frame as before. It starts and ends on the idle's own standing frame (so the hand-over to the live scene is seamless), with the knees taking the impact, a low squat with a hand down and the head up, between. The BODY stays still (the strip's feet are on row 107 of its cell in every frame), the sprite's scale is NOT touched (the old squash is not applied under a drawn landing: the drawing carries the impact), and it is the south-east view the idle is, NOT mirrored at either stairwell (the old crouch was not mirrored either); the pose is cleared on the pan's last frame, when `_play_idle` returns. The post's x limit stays armed through it (`_to_ceiling_clip(sprite, -999999.0, post)`), and the squat is WIDER than the stairwell's mouth - its cells reach -21 to +26 px around the body's x, the idle's +-15, with the limit 15 px from the body at the banister zone's centre (x 1162 right / 188 left, where the jump is made) - so the border cuts what is beyond it (about 11 px at a right-hand well, on the front hand and the edge of the face; about 6 px of the back at a left-hand one - from those numbers, not measured on the pixels): `tools/stair_border_check.sh 8 vault_right vault_left` CLEAN, 0 px drawn beyond the edge in either. Anyone without the strip (another character, Joe with it taken out) keeps the crouch, the squash and `VAULT_LAND_TIME` (0.42 s, NOT shared with the drawn landing's constant) exactly as they were.
  **Round 53s - the landing of a fall that HURTS, on his backside** (the owner: "Screw it, do the falling on the arse and getting up to idle. That sounds like a cute animation to have in place. Let's try it"; `stair_pan.vault_land_pose_for(sprite, injury)`: `VAULT_FALL_POSE` when `vault_hurts(injury)` - any injury outside god mode, i.e. every real jump - and his overlay has `vault_fall`; else the 53r squat when it has `vault_land`; else the old crouch and squash): after the touchdown (the hurt, the noise and the thud on that same frame as before) the `vault_fall` strip is SCRUBBED over `VAULT_FALL_DRAWN_TIME` 1.2 s - he tips back off his feet, sits down hard with a hand behind him, then pushes himself up to the idle's own standing frame (9 frames at 16 fps is 0.56 s at its own pace: too quick to read a fall, a sit and a getting up). No squash is laid on it, the scale is untouched, it is the south-east view the idle is and NOT mirrored at either stairwell (the live Joe after arrival faces right at both, so a mirrored fall would pop at the hand-over), and the pose is cleared on the pan's last frame. The sitting figure is about 66 px wide (-31 to +36 around the body's x over frames 2-7) against the idle's 30, and the post's limit is 15 px from the body at the banister zone's centre (x 1162 right / 188 left): measured on the strip, at a right-hand well his legs would reach up to 21 px beyond the limit, at a left-hand one his back and hand up to 18, and the hard border would cut them. So the BODY is carried AWAY from the post while he sits (`_vault_fall_step`: x = the arrival spot +/- `VAULT_FALL_SLIDE` 22 px x `vault_fall_slide(f)` - out over the first `VAULT_FALL_SLIDE_OUT` 0.25 of the strip, held, back to nothing from `VAULT_FALL_SLIDE_BACK` 0.68 on, so that he is exactly on the arrival spot when the last frame, the idle's, is shown; -x at a right-hand well, +x at a left-hand one; the live scene respawns the player at the canonical arrival x anyway, so the move is drawing-only and has no gameplay effect). The one place the slide has not caught up is the first instant of the tip frame (frame 1, 1/9 of the strip in: about 9 px of the 13-18 it needs), where the hard border cuts what is beyond the limit for a few milliseconds, as always. `stair_transition_test` MEASURES the real strip's pixel extents for every frame at its start, centre and end, at both stairwells, and holds (reach toward the post - the slide) to within 3 px of the limit (it reports the worst frame, and that without the slide the strip would reach over by far more: the check cannot pass on a figure that never was); the live crossings check on EVERY landing frame that the body is exactly where the slide of the fraction asked for puts it, its furthest point, and that it is back on the arrival spot when the crossing ends. Whoever has no `vault_fall` (another character, Joe with the strip taken out) is dealt the squat when he has that and the old crouch, squash and `VAULT_LAND_TIME` when he has neither, exactly as before; god mode, which applies no injury, gets the squat.
- Owner-confirmed DOWN dark-shaft inner box (fire): centre 146, half-width 26 →
  x [120, 172] (left); right mirror centre 1203. Broader stair zone kept clear
  of corridor fire: x [100, 235] (left) / [1114, 1249] (right).

---

## 5. Stair TRANSITION (player, `stair_pan.gd`) — the slice geometry

All relative to a floor's standing line. DOWN and UP are separate on purpose.

| Const                 | value | role                                             |
|-----------------------|-------|--------------------------------------------------|
| `DOWN_STAIR_APPROACH` | 10    | red line: how far above the stand line stairs start |
| `UP_STAIR_APPROACH`   | 10    | same, ascent                                     |
| `DOWN_TURN_HEIGHT`    | 88    | dog-leg bend height above the lower floor line = the top yellow step (world 331; was 72 before round 31f raised the flight) |
| `UP_TURN_HEIGHT`      | 88    | same, ascent                                     |
| `SHRED_TOP`           | 52    | player sprite extent above origin                |
| `SHRED_BOTTOM`        | 40    | player sprite extent below origin                |
| `DOWN_SHRED_FOOT`     | 20    | cut below the red line (descent feet-first slice)|
| `UP_SHRED_FOOT`       | 14    | cut below the red line (ascent)                  |
| `UP_SHAFT_TOP`        | 44    | above the stand line where the UP opening ends   |
| `DOWN_OPENING_TOP`    | 262   | the floor BELOW's UP opening top edge (its stair art's top, under the lintel): the descent cuts everything above it (262 + the pan's 192 = **454** in the pan's frame) from the landing turn until the head is under it (round 53m) |
| `VAULT_UPRIGHT_TOP`   | 48    | (round 53q) the banister vault: world px from the body's origin up to the crown of his drawn UPRIGHT idle (the idle strip's top row 28 of 108, measured on the live overlay by `stair_transition_test`); `vault_swap_y()` = `VAULT_RAIL_TOP` + this = 405: from there the upright figure is wholly under the cap |
| `VAULT_LAND_POSE`     | `"vault_land"` | (round 53r) the overlay animation the banister vault's touchdown draws (`vault_land_drawn(sprite)` asks whether the overlay has it) |
| `VAULT_LAND_DRAWN_TIME` | 0.56 | (round 53r) seconds: one pass of the landing's strip at the pace it was drawn at (9 frames at 16 fps; `stair_transition_test` holds it within 0.05 s of the strip's own length). The old crouch's `VAULT_LAND_TIME` (0.42) is a separate constant - split, not shared |
| `VAULT_FALL_POSE`     | `"vault_fall"` | (round 53s) the overlay animation the touchdown of a fall that HURTS draws (`vault_land_pose_for(sprite, injury)` picks it when `vault_hurts(injury)` and the overlay has it) |
| `VAULT_FALL_DRAWN_TIME` | 1.2 | (round 53s) seconds the backside landing's strip is scrubbed over: slower than its own 0.56 s (9 frames at 16 fps), which is too quick to read a fall, a sit and a getting up; `stair_transition_test` holds it above the strip's own length and within three times it |
| `VAULT_FALL_SLIDE`    | 22.0 | (round 53s) px the body is carried away from the post at most while he sits: the sitting figure reaches up to 36 px toward the post's side of the body (measured on the strip), the post's limit is 15 px from it, and one px is spare. The only constant to change if the owner would rather the post cut his legs than the body move |
| `VAULT_FALL_SLIDE_OUT` | 0.25 | (round 53s) the fraction of the backside landing's strip by which the slide has reached its full amount (he is tipping back; the strip's frame 2, at 0.22, is the first that sits) |
| `VAULT_FALL_SLIDE_BACK` | 0.68 | (round 53s) ...and the fraction at which it starts to come back, to nothing by the last frame (his standing frame is the live scene's idle, on the arrival spot) |
| `UP_OPENING_TOP`      | 262   | the player's OWN floor's UP opening top edge (the same art, NO pan offset: going up the pan's frame is this floor's): the ascent cuts everything above it from the first step of the flight, through the start of the turn (round 53n) |
| `DOWN_POST_X_RIGHT`   | 1177  | world **x** (not a y): the newel post's INNER edge at a RIGHT-end stairwell, the floor the descent ARRIVES on - nothing of him is drawn beyond it (the louvred wall) from the landing turn to the end of the pan; also the banister vault's landing (round 53n) |
| `DOWN_POST_X_LEFT`    | 173   | the same at a LEFT-end stairwell: nothing before it                                                                                          |
| `UP_POST_X_RIGHT`     | 1177  | the climb's OWN floor's right-end post (from the first step of the flight to the end of the turn); same plane as the descent's, its own constant |
| `UP_POST_X_LEFT`      | 173   | ...left end                                                                                                                                  |
| `DOWN_DEPTH_SCALE`    | 0.82  | sprite scale at the back of the shaft            |
| `UP_DEPTH_SCALE`      | 0.82  | same                                             |
| `STEP_HEIGHT`         | 16    | one stair step (pixels) — the stagger unit       |

These are calibrated for the **48px player sprite**. Do NOT reuse the pixel
offsets (20/14/52/40) verbatim on a differently-sized rig — reuse the SHADER and
the *idea*, but anchor the numbers to that rig's own feet line (see §6).

**WHAT the slice cuts, and where a stairs clip plugs in (round 53l).** The slice is a shader MATERIAL
(`StairPan.SHRED_SHADER`; the balcony pan's `BalconyPan.SHRED_SHADER` is the same idea) set as `material` on the
player's own `AnimatedSprite2D` by `StairPan._set_shred` / `_clear_shred`; it discards pixels in WORLD space, so it cuts
whatever that node draws. **Joe's drawn figure is not that node**: it is `HandDrawnOverlay` (a child), which hides the template
sprite (`self_modulate.a = 0`) while it draws him, so a slice on the template cut nothing and Joe went down the well whole and
IN FRONT of the stair art (found round 53l, in engine captures). The overlay now WEARS the sprite's material:
`HandDrawnOverlay.mirror_material()` every frame, and AT ONCE when a pan arms or clears a cut (`PlayerRig.sync_material(sprite)`,
called right after `sprite.material = ...` in `_set_shred`, `_clear_shred` and the balcony pan — one frame of lag was a visible
flash of the whole figure). The main sprite stays the source of truth (`GroundShadow.standing()` reads its `cut_y`). Any
NEW system that cuts or tints the body with a material sets it on the player's own sprite and calls `PlayerRig.sync_material`.
The numbers in the table above still fit Joe (108 px cell, feet on its bottom row, the head 50-54 px above the origin
against `SHRED_TOP` 52): a figure whose head leaves `SHRED_TOP` / `SHRED_BOTTOM` is a re-measure.
**A stairs clip (round 53o - BUILT; round 53p: the view of a flight follows the FLOOR - his back view on the floor he leaves, his front view on the floor he arrives on - and the climb's landing walk turns).** A clip is one more name in `assets/players/joe_v2/clips.json`, asked for through
`PlayerRig.set_pose(sprite, name, ttl, scrub)`; it is cut by the slice with no other change, because the cut is on the overlay itself. **The strip is the BODY'S, not a clock's:** the pan asks the overlay
for an EXACT FRACTION of the strip. `StairPan._stagger_y` runs a method tweener beside every move (a parallel tweener inside the flight's OWN tween, stepped after the move: a tween of its own outlived the flight
once and re-armed the pose after the idle that cleared it) that calls `_scrub_stairs_pose`, which sets the facing and then asks for `stairs_cycle(y, from, to, steps, cycle_steps)`. The two strips differ and are
MEASURED, not assumed: `stairs_up` (back view) alternates its feet, so one pass is TWO steps (`STAIRS_BACK_CYCLE_STEPS`, a foot down on every step); `stairs_down` (front view) is ONE foot's step (the left knee goes up and
down, the right foot only shuffles), so one pass is ONE step (`STAIRS_FRONT_CYCLE_STEPS`) and the figure is MIRRORED on every other step (`STAIRS_FRONT_MIRROR`, `stairs_mirrored`: the step in hand is odd) so the other
foot leads; the facing he came in with is put back when the flight ends. A body within 0.01 of a step is snapped onto it (`stairs_steps_done`: float noise would draw the frame before the one it rests on).
`StairPan.last_flight` records {serial, pose, from_y, to_y, steps} of the flight that last drove the figure, so a test reads the steps the body really took. **The flights that ask:** the descent's two (back view on the upper floor - and the approach to it, held at the strip's first frame - then front view on the lower), the climb's three (back view on the lower floor, then front view on the
upper floor, twice: coming out of the stairwell and the last step down off the red line); the banister vault and the balcony drop ask for none. **The landing turns - the climb's and, its inverse, the descent's.** **The climb's** (the owner, 2026-12-09: "the sprite should move to either NW or NE
rotation then E or W rotation depending on which stairwell ... a relatively quick animation"): beat 2's walk is his back three-quarter view (the clips' `walk_up_diag`, NE, mirrored to NW at the left end) for the first
`UP_TURN_DIAG_SHARE` (30 %, about 0.12 s) of the walk and his side view (walk.json's own "e" strip, kept on the overlay as the pose `walk_side`; W at the left end) for the rest, each scrubbed by the body's x along
the walk (`turn_progress` / `turn_pose` / `turn_scrub`, `_scrub_turn_pose`; the dials `UP_TURN_DIAG_SHARE` / `_DIAG_SPAN` / `_SIDE_SPAN`), then he goes up behind the wall as before; none of it is new art. **The descent's is its
inverse** (the owner, 2026-12-09: "when going down stairs, I believe we should have the inverse to up, so it needs to be the S rotation, not SE or SW when coming directly down"): the flight above is his back view (N: he walks into the stairwell) and the flight below his front view (S: he has arrived), and the
walk across the landing - out from behind the post, into the mouth - is his SIDE view (walk.json's "e", `walk_side`: W at a right-end stairwell, E at a left-end one) for the first 70 % of it and his front
three-quarter view (SW / SE: the plain walk's own strip, kept on the overlay as the pose `walk_down_diag`) for the last 30 % (`DOWN_TURN_DIAG_SHARE`), which hands on to the second flight. Its own dials, split from the climb's
(`DOWN_TURN_*`: a change to one never moves the other; `down_turn_pose` / `down_turn_scrub`, the same `_scrub_turn_pose` with its `down` flag): `DOWN_TURN_SIDE_SPAN` 0.50 of the side strip (about a step of its loop) and `DOWN_TURN_DIAG_SPAN`
0.18 of the three-quarter strip's 8 frames (its first two). Each span is the GROUND its stretch covers over its strip's loop (walk.json's design speed x its length: 52.5 px for the side strip, 66.5 for the plain walk), so the
feet do not slide; the test derives that relation from the files rather than pinning the numbers. None of it is new art and none of it spent a generation. The overlay counts a pose's life in ENGINE time (`HandDrawnOverlay.POSE_STEP_MAX`): counted in wall-clock time, a slow frame (a first draw, a capture's PNG save) dropped the pose and flashed
the plain front-view walk for one frame at the turn's stage boundaries. What the clips keep from the stand-in: the slice's lines (`DOWN_SHRED_FOOT`, `SHRED_TOP`, `UP_OPENING_TOP`...), the post's limit and the
feet-on-the-bottom-row rule (the cells are 108 px with the feet on row 107). Locked by `tests/stair_transition_test.gd` (pure math, the overlay's strips, a flight's own tween, and real crossings at both ends).

**THE CEILING ON ARRIVAL (round 53m; the owner marked a screenshot of the descent: "the head should be cut off and not in front, when moving down then the full correct head comes into view").**
Descending, the player comes down out of the floor above into the floor below's UP opening (`StairPan._descend` beats 3-4). At the landing turn his head is ABOVE that opening's top edge (the figure's
top is `SHRED_TOP` over the origin, 16 px over the line at full scale; the lintel and the slab above it are solid), and the slice only ever cut BELOW a line, so the head showed in front of the wall.
Beats 3-4 now also cut everything ABOVE the opening's top: `StairPan.DOWN_OPENING_TOP` (262, the UP opening sprite's top edge - `stair_transition_test` measures it off `LobbyLeft` / `LobbyRight`) plus the
pan's floor offset (192) = **454** in the pan's frame, as `shaft_top` in the same shader. It is armed at the START of beat 3, while the cut is still above the whole figure so nothing is drawn when it is set
(set any earlier it would take him off the floor above: `stair_transition_test` fails that), carried through the landing turn, and at the end of beat 3 the body is handed to a SECOND material instance of the
same shader (`StairPan._to_ceiling_clip`) that sets `shaft_top` and never `cut_y` - because `GroundShadow.standing()` hides the contact shadow under ANY material that carries a `cut_y`, and he is walking
down the steps in full view. The first steps of beat 4 carry the head under the line (one to two steps of `STEP_HEIGHT` 16) and the full head is in view; `_clear_shred` takes either material off when the
flight ends. The cut is at the opening's TOP EDGE (the stair art's top, 262), not on the lintel above it (257..261), so the lintel strip stays whole and the head goes behind all of it. **The ASCENT's mirror of this is
the next paragraph (round 53n)**; the banister vault already cuts above the
floor below's opening top (`vault_gap`, `VAULT_OPENING_TOP`, the same 262). The descent's own constant is separate from both (split, not shared), each measured against the art.

**THE CEILING ON THE CLIMB (round 53n; the owner's yes to "make the ascent cut his head the same way").** The ascent is the descent played backwards (`StairPan._ascend`): its beat 1 is the descent's beat 4 in
reverse, its beat 2 the descent's beat 3. Going up, the opening in question is the player's OWN floor's - the flight runs up under its lintel - and at the top of the flight (the bend, `UP_TURN_HEIGHT` 88, where the
feet stand on the top yellow step) and through the first of the turn, the head of a figure `SHRED_TOP` (52) over its origin stands 16 px over that opening's top edge. `StairPan.UP_OPENING_TOP` (262, the same plane
as `DOWN_OPENING_TOP`, and NO pan offset: going up the pan's frame is this floor's) now cuts everything above it. It is armed from the FIRST step of beat 1, on the ceiling-only material (`_to_ceiling_clip`): it
cuts nothing below the line, so he is whole on every step of the flight (the old clip, `UP_SHAFT_TOP`, sat 44 px over the standing line and vanished him a few steps up; this one is on the art's own top edge) and the
contact shadow stays; it is carried into beat 2's up-slice (`clip_dir` -1, which eats the figure from the head down: for the first stretch, while the cut is still above the line, the line is what hides the crown and
the slice takes over below it); and it is gone in beat 3 (`_set_shred` resets `shaft_top`: he is rising through the well on the floor ABOVE, where this line would take him off the screen). `stair_transition_test`
measures `UP_OPENING_TOP` against the art of every floor a pan can start on (`LobbyLeft` / `LobbyRight` in the corridor, the lobby's `LobbyRight`) and watches a real ascent every frame: the head over the line,
clipped at exactly it each time; the flight on the ceiling-only clip with the contact shadow showing; the clip never armed past the line. `StairPan._remember_material` keeps what the sprite wore before ANY of the
pan's materials (once, never one of the pan's own): the climb is the first pan to put the ceiling-only clip on BEFORE a slice, and a slice used to save whatever the sprite wore at that moment.

**THE POST - A HARD BORDER (round 53n; the owner, twice: "the leg is clipping the staircase in front too. Remember that player should be coming from behind that staircase and then appearing as they walk left
into view", then "we absolutely need to make a hard border that just cannot have any element of the sprite be visible inside of").** A stairwell's art is drawn at z 0 and the figure over it, so whatever of him is on
the WALL's side of the newel post's inner edge shows ON the louvred wall (the stand-in walk's wide stances, a landing's crouch). The rule is now geometry, not luck: `StairPan.DOWN_POST_X_RIGHT` / `_LEFT` and
`UP_POST_X_RIGHT` / `_LEFT` (the table above; four constants, split not shared; `stair_transition_test` measures each against the art) are the world x of that inner edge, and the slice's shader clips the body to it
(`shaft_max` at a right-end stairwell: nothing beyond; `shaft_min` at a left-end one: nothing before), the end picked from the turn's x by `StairPan._post_band`. Where it is armed:
- **the descent**: from the START of the landing turn (armed with the ceiling, while nothing of him is drawn) through the hand-over to the ceiling-only clip, to the end of the last flight;
- **the climb**: from the FIRST step of the flight (the back-view climb is drawn inside the mouth, so on the flight itself it cuts nothing) through the turn's up-slice; off in beat 3, where he is rising on the floor above;
- **the banister vault**: from the START of the fall (below the lintel he is in the same mouth, on the floor below's UP stairs) through the landing (round 53r: Joe's drawn `vault_land`, a squat wider than the mouth, which the limit cuts; round 53s: his `vault_fall`, wider still - the body is carried away from the post while he sits; the old crouch for anyone else) - at a right-end stairwell the old crouch's arm reached 15 px over the post (the idle
  arm of the fall's last frames 2 px); the pan's end takes it off. The floor he LEAVES is deliberately not clipped: he stands in front of an open rail there, with no wall to be behind.

**Proved on what is DRAWN, not on what is set.** The headless suite checks the pan SETS the right limit on every frame (`tests/stair_transition_test.gd`: the real crossings with Joe at both ends, per-frame; the shader's text is
PINNED - `SHRED_SHADER_CORE_MD5`, comments and whitespace stripped - because an x rule turned the wrong way round passed every check that reads the uniform values, found by mutation). `tools/stair_border_check.sh
[seed [crossing ...]]` checks what the RENDERER draws: it runs the real crossings (`descent_right`, `descent_left`, `climb_right`, `climb_left`, `vault_right`, `vault_left`), tints the player over-bright magenta
(`BW_KEY_TINT`), reads back every frame drawn while a pan runs (`borderwatch:` in `tools/scene_capture.gd`) and measures every key-coloured pixel against the edge in world x over the wall's rows: **LEAK** (any pixel
beyond the edge), **BLIND** (it never saw him - that proves nothing) or **CLEAN**; exit 0 = all CLEAN. It needs xvfb-run and a GL driver (about 50 s a crossing), so it is a dev tool and not part of the headless gate.
Measured: on the pre-53n build the climb's left end showed 31,229 px beyond the edge in 17 frames (up to 19 px over) and the descent's right end 30,228 px in 20 frames (15 px); on this build every crossing is 0 px. The tool
also found the vault's landing crouch (15,010 px in 17 frames, 15 px over the right-hand post) and the fall's last frames (575 px, 1.9 px) - neither was in the owner's report and neither was in any headless check.
At a LEFT-end stairwell the vault's landing pose reaches toward the RIGHT whichever way he faced (measured both ways), so nothing of it is over the left post and the limit is a guard that is never seen to cut: the headless
verdict asks that it was up, at the edge, on every frame his boots were below the lintel instead.

Camera / framing: `FLOOR_BAND_TOP` 243, `FLOOR_BAND_H` 192, `HUD_BAR_H` **0** (owner round 26c: there is no bottom bar any more — the
floor band fills the whole 648px screen, zoom 648/192 = 3.375 in a corridor; it was 120 / zoom 2.75 while an opaque strip sat at y 528+).
So the collision feet line 419 lands at screen y ≈ 594, and the drawn feet a little higher (sprite framing); below it lies ~50px of
foreground floor (drops and corpses rest ON the 594 line, so keep big HUD panels off it; the small bottom-right notes/scrap text sits there).

---

## 6. Stairwell ENEMY (a standard zombie on the steps)

`building_floors.gd` (placement) + `enemy_zombie_standard.gd` (behaviour). Derives
from §1, NOT the player's spawn plane.

| Const / value             | value                    | meaning                                             |
|---------------------------|--------------------------|-----------------------------------------------------|
| `STAIR_STAND_Y`           | **370**                  | emerge/stand origin → feet on FLOOR_FEET_Y 419      |
| `STAIR_DOWN_CUT_DROP`     | 26 (→ cut_y **396**)     | DOWN-shaft slice line = `STAIR_DOWN_CUT_Y` 396 = the top of the yellow first step (stair art lip) = the player's descent cut; was a by-eye 30 (400), which drew the enemy over the step's face |
| `STAIR_STEP_CLEARANCE`    | 16                       | over_y = STAND_Y − this = **354** (clear the step)  |
| DOWN rest_y               | cut_y + [28,58] = 424–454| lurk below the plane in the dark shaft              |
| UP rest_y                 | `stair_up_rest(i, roll)` = STAND_Y − (roll 30..45 + i×18), never above **292** | stand up the visible steps; clamped so at the top of its bob its FEET stay on the top step (331) — `stair_up_rest_min` = 419 − 88 − 49 + 10 |
| UP top clip               | **262** (`STAIR_OPENING_TOP`) | nothing of an UP-flight enemy draws above the opening's top (the flight runs on behind the wall) — `shaft_top` in the shared slice shader, re-anchored through a pan |
| `STAIR_BOB_AMP`           | 10                       | idle drift band around rest_y                       |
| `STAIR_ACTIVATE_RANGE`    | 150                      | player X-distance that rouses it                    |
| `STAIR_REACT_MAX`         | 0.7                      | random rouse delay (0..this)                        |
| `STAIR_IDLE_SPEED`        | 9                        | idle shuffle speed                                  |
| `STAIR_RISE_SPEED`        | 24                       | climbing toward over_y                              |
| `STAIR_STEPDOWN_SPEED`    | 18                       | the final step DOWN onto the plane                  |
| `STAIR_DEPTH_SPAN`        | 44                       | how far off-plane counts as "fully in the shaft"    |

Emerge path: rest → **rise to over_y 354** (above the plane, clears the step) →
**stepdown to STAND_Y 370** (feet land on 419) → normal AI. DOWN shaft slices via
the mouth cut (396 — the top of the yellow step); UP stairwell is drawn whole (no feet cut), just depth-scaled, but clipped at the opening's top (262). Measured (round 31k, `stair_heights_test`): the player at the turn draws from **270** (under 262); three stacked UP enemies would reach 257 without the clip. The STAIRS signs (262..277) draw on their own layer z 2, in FRONT of every actor.
z 0 while in the shaft (behind the player), z 1 once stepped off.

**Where a body comes to rest (round 59, `body_rest_test`):** never where it was killed, if that was off the floor. Up the flight, or within `STAIR_BODY_LANDS` 16 px of the top of a shaft, it comes down on the
landing (370). Deeper than that it goes back down the stairs, hidden by the same cut (`STAIR_BODY_GONE` 110), and is remembered at the foot of them on the floor BELOW: x of that floor's up trigger (188 / 1162),
y 370. Its loot always lands on the landing it was killed from. A corridor lays any older record on 419, and leaves out one from below the floor. The same rule off a wall or ceiling (a Bloated:
`_land` first) and between a room's floor and its balcony (`EnemyPlane.lay_down`: the nearer line). Alight on the steps it comes off them at once, `STAIR_ALIGHT_HASTE` 2.2x as fast; nobody waits on a
staircase that stood in the fire when the run began (`WorldState.stair_in_fire`).

---

## 7. FIRE planes (`fire_field.gd`, `building_floors.gd`)

| Const              | value             | meaning                                             |
|--------------------|-------------------|-----------------------------------------------------|
| `FIRE_BASE_Y`      | **426**           | floor line the corridor flames rise from (on the feet)|
| `BACK_SEAM_Y`      | 404 (= 426 − 22)  | wall/floor seam; the DEPTH fire bed sits here        |
| `STAIR_BASE_Y`     | **415**           | base of fire INSIDE the down-stairwell box (red line)|
| `CEILING_Y`        | 30                | top of corridor (smoke gathers)                     |
| `BARRICADE_FLOOR_Y`| **418**           | crate-pile prop grounds here (bottom row)           |
| wall extinguisher  | y **360**         | mounted kit prop (`add_world_drop("036",(929,360))`)|

Stair-fire boxes (`set_stair_fire(centre_x, half_w, keep_lo, keep_hi)`):
- left DOWN shaft:  (146, 26, 100, 235)
- right DOWN shaft: (1203, 26, 1114, 1249)

Corridor front fire bed target height ≈ feet-to-waist (26 LIGHT / 34 BLAZE) so it
laps the feet (~419), never buries the legs.

---

## 7b. LIGHTING planes (`floor_lighting.gd`, `fire_field.gd`, `player.gd`)

Real 2D lighting (PointLight2D). These Y's are DECORATIVE (light sources, not
collision planes) but live here so any move is measured, not eyeballed.

| Const / value        | value            | meaning                                          |
|----------------------|------------------|--------------------------------------------------|
| `LIGHT_Y` (lamps)    | **250**          | ceiling-lamp cone APEX (bulb) Y (`floor_lighting.gd`) |
| lamp X span          | 200 → 1150 (×6)  | `X_START`..`X_END`, `COUNT` evenly spaced         |
| cone cookie          | 192×384, apex-centred | downward spotlight; reaches ~`192×scale` px below the bulb |
| `STAIR_WINDOW_*_X`   | 171 / 1179       | stairwell window daylight X (left / right)        |
| `STAIR_WINDOW_Y`     | **300**          | stairwell window daylight Y                        |
| balcony window       | (LEFT_WALL_X + slot·240 + BalconyGeo.CENTER_DX 50, LINTEL_Y 244 + 16) | apartment balcony daylight (`room.gd`) |
| fire light Y         | 392 (= 426 − 34) | fire PointLight2D rides `FIRE_BASE_Y − 34`        |
| player aura offset   | (0, −10)         | aura light offset from the player origin          |
| dark zones' band (round 52e, `DarkZones.CORRIDOR_BAND` / `FLAT_BAND`) | corridor **243 → 435**, flat **224 → 368** | the top and bottom of a zone's picture (the floor-to-ceiling band; the flat's is the modules' own wall and floor, not the shell's cut slab) |
| dark zones' probe row (`CORRIDOR_PROBE_Y` / `FLAT_PROBE_Y`) | corridor **386**, flat **320** | where the light is read and the zone's black is full from 45 px above (`PLATEAU_UP`) down to the floor: the player's origin on that lane (feet 419 / 353) |

---

## 8. Other X anchors (for completeness)

| Const/value        | X       | meaning                                    |
|--------------------|---------|--------------------------------------------|
| corridor centre    | ~675    | mirror axis for left/right                 |
| `MAINT_DOOR_X`     | 929     | maintenance door / old wall-extinguisher   |
| `ELEVATOR_X`       | 1029.5  | corridor elevator sprite                   |
| apartment doors    | 316,444,570,696,829 (see `.tscn`) | door art x |

---

## 8b. SIGNS (owner round 23, `floor_signs.gd` / `door_plate.gd`)

| What | Y (world) | Notes |
|---|---|---|
| Door number plate | door origin − 20 (≈ 342 on a corridor floor) | about ¾ up the door; x = door − 28 − plate width (left of the door, `door_plate.plate_rect`); barricade boards end ≤ 25 px from the door centre (`barricade_boards.MAX_REACH` 23 + a 2 px ragged end), short of it |
| STAIRS sign | 262 .. 277 | hung from the stair opening's top (259, corridor.py RECESS y 16) |
| FLOOR number | 281 .. 308 (a hanging run-3 sign swings down to ~325) | beside each stairwell, x 246 (left) / 1100 (right); kept clear: world 227..283 / 1065..1119, y 275..325 |
| Lift indicator | 296 .. 305 | over the lift doors (they start ~307), x 1030 |
| Wall sconce | 286 .. 310 (bulb 298) | the floor's light, between the doors: x 380 / 507 / 633 / 762 / 885 (`floor_lighting.SCONCE_X`; lobby `LOBBY_SCONCE_X`) — above floor 30's tutorial wall text (314+) |

The corridor generator keeps these spots free of baked damage (`tools/art/corridor.py SIGNS`) and the
per-floor decals keep off them too (`floor_signs.taken_local`) — keep the three in step.

## 8c. The maintenance room, and the lane along a flat's wall (round 87)

- Maintenance room: the art stands at (97, 200), its furniture's feet on **344**, the fuse box at 282, the scavenge anchors at 332; the player's feet on **353**.
- A flat's step-up plane is a LANE, not a spot: `room._lay_lanes` measures the clear stretch along the wall (median ~117 px, up to 204), and the player walks it at the plane's own y.

## 9. FUTURE — placement grid overlay (AGREED, not built)

To end eyeballing for good: on request, generate a **dev grid overlay** so the
owner can read a position off-screen and hand back an exact X/Y (or a numbered
zone) to place an element — no more guessing.

Spec to build when asked:
- `scripts/grid_overlay.gd` — a `CanvasItem` (added to the live world at high z, or
  an autoload toggled per scene) that draws over the corridor in WORLD space.
- **Toggle** on a free dev key (F2 = hazards, F7 = tutorial, F8 = Godot stop — so
  use **F3** or F4; confirm free before wiring).
- **Grid**: fixed cell (default **32×32** world px) spanning the corridor extent —
  X **115 … 1235**, Y **243 … 435** (the solid floor band; extend down to 435+ for
  the feet/fire region if needed). Lines + faint fill.
- **Labels**: every cell shows a **zone number** (row-major, starting 1 at
  top-left) AND the cell's world centre (x,y). Axis rulers along the top/left print
  raw world X and Y every cell so the owner can give either a zone number or a raw
  coordinate. Mark the known planes from this doc (feet 419, stand 370, plane 391,
  art box, stair triggers) as coloured guide lines.
- **Mapping** (locked so a zone always resolves the same): with origin
  `GX0=115, GY0=243`, cell `C=32`, columns `NCOLS=ceil((1235-115)/C)=35`:
  `zone = row*NCOLS + col + 1` (0-indexed row/col, row-major);
  `col=(zone-1)%NCOLS`, `row=(zone-1)/NCOLS`;
  cell centre `x = GX0 + col*C + C/2`, `y = GY0 + row*C + C/2`.
  So "zone N" ⇄ a precise (x,y) with no interpretation. The owner can also just
  read the printed x/y off the ruler.
- Workflow: owner toggles the grid, names a zone (or an x/y, or "feet line at
  zone-column K"), I place the element at the mapped world coordinate. Measured,
  never eyeballed.

Keep this section as the contract; when the owner says "make the grid," build to it.

---

## The rule (why this file exists)

Repeated Y-plane mistakes came from (a) eyeballing instead of measuring, (b)
aligning different-sized rigs by origin instead of feet, and (c) reusing the
player's pixel offsets on the bigger zombie. **Measure (collision-bottom / a
headless trace), align by FEET = 419, and check this table first.** Update this
file whenever a Y constant changes.

## Leaving a flat (round 45b)
The exit trigger sits at the wall foot on the lane (feet 353); the drawn front door's mid-depth is 347 (`room.exit_door_floor_y`). `player.walk_out_through` goes from where the player stands to
the door's depth and on through it as ONE walk: x moves at a steady 90 px/s and the ~6 px step up is a smoothstep over the first 60% of the path (a diagonal, never a beat of its own). Locked by `apartment_window_test`.

## The dead come down onto the line (round 77)

Owner: *"the enemy body is floating"*. A thing that dies off its feet (mid-lunge, mid-shove) used to stay at the height it died at. `CorpseDepth.settle` brings every body in a corridor onto 419 and in a flat onto 353 at `SETTLE_SPEED` 90 px/s; bodies on a balcony plane and those falling in the stairs' shaft are left
alone (`NOT_OURS`). Checked in `corpse_depth_test`.

## The ceiling something can hang from (round 89)

`ceiling_span()` answers (y, left, right): corridors **251** (under the cornice; x 235-1115), flats **224 + 9**, between the walls. The Rot Servant hangs from it upside down by its own drawn height and comes back to the line it left.
