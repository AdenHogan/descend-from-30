# Light and depth

**BUILT v1 (round 49s, 2026-11-10).** The owner: *"take a pass at our art… shapes, depth, and most importantly, lighting. I'm not asking
for 2.5D space, but I do want deeper lived in looking space. Improvements to lighting and colour and shape could be the best improvement
we need right now"*; and before it (round 49q): *"dynamic real lighting is so important because so much of our colour palette looks so
lifeless… we need lighting, shadows"*.

The LOOK was judged from engine captures under xvfb only (`docs/art_reference/lighting/`). It has not been seen on the owner's monitor.

## What was wrong (measured from captures first)

- A room's art is authored with flat, even light so the engine's lights can work on it — and nothing in the engine said where the light
  came FROM. Every wall was the same brightness from corner to corner, nothing cast a shadow, furniture read as stickers on wallpaper.
- A flat's window light was the corridor's broad wash (a 205 px radius). At a flat's closer zoom that is the whole screen, so at dusk and
  by night every wall was the same flat grey-blue. Corridors, with their small wall-lamp pools, already looked right at dusk and night.
- Nothing told the eye that the player and the dead touch the floor.

## What there is now

| Layer | Where | What it does | Code |
|---|---|---|---|
| **Shade** | every room (planned and baked), every corridor, floor 30, the lobby | the dark a real room keeps where light does not reach: under the ceiling, in the flat's END corners (less at a partition), along the floor's near edge, and a falling-off away from the room's daylight — so the wall is brightest by the glass. A corridor is dimmer in its middle than by a stairwell window | `RoomDepth.shade_at` / `add_to` / `add_to_corridor` |
| **Seam** | planned rooms (under the furniture) | the wall darkening down to the skirting and the strip of floor against it | `RoomDepth.seam_at` |
| **Cast shadows** | planned rooms; corridor props | every piece against the wall, every picture and everything standing on a surface throws its own silhouette on the wall behind it, AWAY from the light: the window by day, a lit lamp in the room from dusk on (a corridor prop: the nearer stairwell window by day, the nearest wall lamp after). The afternoon's low sun throws them 1.5x as far | `RoomDepth._cast_shadows` / `add_corridor_cast` |
| **A painted room's shadows** *(round 59)* | baked rooms (the tutorial's flats, breach rooms, the gun-cabinet lodge) | the same three things - the seam, each piece's silhouette on the wall away from the light, the dark strip under what touches the floor - worked out when the room is painted and laid over it as ONE sheet, `assets/rooms/<name>_cast.png` (a row per run; across it the light on the left / in the middle / on the right; a room that can have a balcony has the same three again without that strip's furniture). The painted art itself is not changed by a pixel | `tools/art/room_cast.py` (called by `pixlib.finish_module`) + `RoomDepth._baked_cast` (`DepthCast`) |
| **Floor shadows** *(round 49t)* | planned rooms | every piece that stands — out in the room (`front` / `floor`: a sofa, a bed, a table, a chair, a plant) or against the wall — lays its own silhouette on the FLOOR from its foot, toward the camera and leaning away from the room's light; over the rugs, under the furniture | `RoomDepth._floor_shadows` |
| **Window light** | flats (wall windows and balcony doors) and the maintenance room (round 68e) | by day the same wide wash as before; at dusk a POOL round the glass in the sunset's own colour, by night a smaller pool of moonlight — so a room has a lit side and a dark side | `FloorLighting.make_room_window_light` |
| **Contact shadow** | the player, every enemy type | a low dark ellipse under the feet, on the body's own layer; hidden on a staircase's slice, on a wall or ceiling, lying down, hidden in a wardrobe / bath, on a rope, dead | `GroundShadow` |
| **Dark zones** *(round 52e)* | night corridors and flats only (run 3): one or two each, planned from the measured light, and away while a true light is on the screen | a few stretches of wall where the lights really are out, drawn as a soft pool of true black (a plateau from head height to the floor, smooth sides, a rounded top) on top of everything, the actors included — the only places the dark can be hidden in; a real light on one clears it | `DarkZones` (`scripts/dark_zones.gd`), `docs/TORCH_AND_DARK.md` §5 |

Rules they all keep:

- **Not gloom.** The morning stays a bright day: `WorldState`'s staged ambient ramp (0.95 / 0.42 / 0.07) is untouched, the morning window
  light is the old one, and by the window the morning wall is all but unshaded (`room_depth_test` pins it at <= 0.09).
- **Black with alpha, unshaded, in hard bands** (`RoomDepth.BAND`) — no blur, no dither; a lamp never brightens a shadow and the night's
  ambient never dims one twice.
- **Pure functions of the room** (its width, which edges are end walls, where its daylight is, the run) — a pan backdrop and the live
  room agree, nothing is saved, nothing has collision, groups or input.
- **The end walls and the floor past a flat's edge wear it too** (round 52d, `RoomDepth.edge_alpha`): an end wall's face (`module_walls._column`) and the floor that runs on past the
  module's edge to the wall's foot (the wedge, `module_walls.wedge_polys`) are drawn in the shade the module keeps at that edge, row by row. They were lit in full - a bright wall beside a
  dark corner, and a bright triangle of floor beside the shaded floor ("a strange triangle of different colour"). Locked by `flat_end_test`.
- **The title screen's hall is left exactly as approved** (no shade, no cast shadows there).

## Dials (all first guesses)

| Dial | Now | In |
|---|---|---|
| how dark under the ceiling / in an end corner / at a partition | 0.38 / 0.34 / 0.15 | `RoomDepth.CEIL_AO`, `CORNER_AO`, `PARTITION_AO` |
| how much dimmer the far side of a room is than the window side (morning / dusk / night) | 0.18 / 0.30 / 0.30 | `RoomDepth.FALLOFF_BY_RUN` |
| a wall piece's shadow: how far, how dark | 4 px + a 7 px penumbra, 0.26 / 0.12 | `RoomDepth.CAST` |
| a flat's window light reach by run (texture scale) | 1.6 / 1.05 / 0.9 | `FloorLighting.ROOM_WINDOW_REACH` |
| … its strength on top of the old numbers | x1.0 / x1.7 / x1.5 | `FloorLighting.ROOM_WINDOW_GAIN` |
| … its colour (day / sunset / moon) | cool white / orange / blue | `FloorLighting.ROOM_WINDOW_CAST` |
| corridor: middle against the window ends | 0.14 / 0.22 / 0.10 | `RoomDepth.HALL_FALLOFF_BY_RUN` |
| the contact shadow's darkness | 0.34 core | `GroundShadow.CORE` |
| a floor shadow: how long (share of the piece's height) and how dark, by plane | front 0.30 / 0.20 · floor 0.30 / 0.18 · wall 0.18 / 0.14, 3..15 rows | `RoomDepth.FLOOR_CAST`, `FLOOR_MIN_LEN`, `FLOOR_MAX_LEN` |
| … how far it leans away from the light / how much longer in the afternoon | 0.9 px a row · x1.35 | `RoomDepth.FLOOR_THROW`, `FLOOR_LEN_BY_RUN` |
| a dark zone: how black / how far its edge reaches / how far above the lane it is full black | 0.92 / 36 px / 45 px | `DarkZones.CORE_ALPHA`, `EDGE`, `PLATEAU_UP` (the rest: `TORCH_AND_DARK.md` §7) |

## A behaviour change to know about

**A flat at dusk and by night is darker away from its windows than it was** — that is the point (pools of light, dark between), and it
is how corridors already played. The player's own light is unchanged, so what is near them is still seen. If it is too dark to scavenge
by in play, `ROOM_WINDOW_REACH` is the dial.

## Round 59: the corridors' relief (owner 2026-12-23: "make sure our backgrounds have that good depth again")

Round 50h's gloom (asked for, kept: no ambient number was changed) had left a corridor one even dim sheet. What was added is shadow and shape, not brightness:

- **Ledges**: the cornice and the dado rail shade the wall under them, and the wall darkens into the skirting (`HALL_LEDGES`, `HALL_FOOT`, in `hall_row_dark`). The hall's dimming along its length is no longer banded (it read as upright stripes).
- **Doors sit IN the wall**: each frame throws a shadow, longer on the side away from its light (`door_dark`, `add_door_cast`), and shades its own leaf (`leaf_dark`, `door.gd _sync_leaf`): the leaf only while the door is shut and whole, the frame until it is breached. Both hang ON the door (`DoorCast`, `LeafShade`): painted into the corridor they lay on the lobby's bare wall, where there is no door.
- **Lamps wash the wall** by day and at dusk (`FloorLighting.sconce_wide_texture`, `WASH` 0.30): a working lamp makes a lit stretch, a dead one a dark one. The night's lamps and the title hall keep the old narrow cookie, so the dark zones and hiding are as they were.
- **Contact strips** (`RoomDepth.contact`): a dark strip along the feet of every standing corridor prop and piece of furniture; the thrown shadow alone left things on legs looking lifted off the floor.
- **Survivors, the people behind doors and the cat** have the contact shadow the player had (`GroundShadow.attach_at_origin`). The merchant stands in the lift and has none.
- **Painted rooms** throw shadows too (the table above). What the tool has to get right, each one a fault seen in a capture: a soft shadow painted under a piece is not the piece (`_dimmed`: a colour is a shadow only if it is the floor, or the RUG as it was laid there, under `Canvas.shadow`'s own near-black); a stain a cupboard was drawn over since is no stain (`Canvas.mark_cols`); a foot is judged column by column (`FEET_NEAR`, `FEET_ROWS`: a counter's plinth keeps its own row beside a bag nearer us, a table's apron is not a foot); a lamp on a cord is nowhere near the wall.
- **The maintenance room** is shaded (`add_to_maintenance`), and **the lift car is drawn** (`tools/art/lift_car.py`; its doors slide behind the wall and open on that floor's own corridor).
- **The lobby** is furnished along its wall, run by run, its pillars stand on real plinths, and the hole in the floor of its way out (there since round 29, the wall showing through it) is painted.

- **The corridors' own fixtures have bodies now**: radiators with columns, a fire-hose cabinet with its hose on a drum behind glass, call points with a face let into them, console tables that stand on legs, a flattened box with its folds and its corrugated edge. The radiator and the console are the furniture library's own drawings
  (one drawing per thing). The maintenance room's blockwork, pipes, valve, wired-glass window, cast floor, crate and roller cabinet were drawn again the same way (`tools/art/maintenance.py`).

### The views out: air between the rows (round 59)

A view out of the building is the deepest thing on the screen, and it was the flattest: box towers on a gradient, under a sky the opening had not shown since round 49. Every window, stairwell and balcony and the lobby's way out now looks out on a stretch of ONE panorama (`tools/art/cityscape.py`), painted
with the opening's sky and buildings, in three rows with the air between them:

| row | what | haze | slides with the camera |
|---|---|---|---|
| back | towers, almost lost | 0.82 of the far haze by day, 0.34 by night (so that they stand black against the glow) | with the sky (`PARALLAX` 0.06) |
| main | slab blocks, a chapel, a gasholder, cooling towers, a works chimney: where the fires, the smoke and the blasts are | 0.44 / 0.12 | the same picture |
| **near** | the roofs, chimney pots, street trees and garden walls across the way: a see-through picture of its own (`*_near_*.png`) | 0.10 / none | faster (`NEAR_PARALLAX` 0.10) |

- **The near row rises as you go down** (`city_view.lift_for`): on the thirtieth floor you look over the chimney pots, on the second you look across at the bedrooms. 17 px from top to bottom, whole pixels, never past what was drawn (`NEAR_LIFT`).
- A picture hangs with its FOOT on the foot of the glass (a staircase's glass is an odd number of rows high, and a rounded half pixel had left a dark line along the sill).
- Fires, smoke and blasts sit on roofs and chimneys, the same ones in all three runs; in the morning only a works' steam rises.
- The rooms' own light at night is still the cool one it was: no light's number or colour was changed inside. The one hue changed is the glow at the lobby's way out (from a moon's blue to the fires' amber, no brighter: 0.702 against 0.705).
- `tools/art/outside_check.py` (in the gate) redraws all of it in memory and compares; it also refuses a fire with no roof under it and a near row you can see through at its foot. `apartment_window_test`, `stair_visuals_test`, `run_bookends_test` hold the game's side: no edge of a picture in any glass at any slide on any floor.

## Round 87: days are lit (owner: "it's day and morning run but it's so dark and gloomy")

**The rule now: gloom belongs to the night.** Morning and afternoon flats and corridors must read as lit, by their windows first and by lamps and ceiling lights as well. This replaces the older rule that depth is never bought by raising a light.
- `WorldState`: `AMBIENT_BASE_BY_RUN` .80 / .46 / .07 (was .58 / .32 / .07), `AMBIENT_DEPTH_DIM`, and a flat's own `FLAT_AMBIENT_BY_RUN` .88 / .54 / .09 with `FLAT_DEPTH_DIM`.
- `apartment_lights.gd`: `POWER_CHANCE`, `ON_CHANCE`, `ENERGY_ROUND`, `ENERGY_CONE`; `day_light()` turns the ceiling light on in a powered room nothing else lights.
- `floor_lighting.gd`: `ROOM_WINDOW_GAIN`, `ROOM_WINDOW_REACH`, `LAMP_ENERGY_BY_RUN`, `DEAD_BY_RUN`. `room_depth.gd`: `FALLOFF_BY_RUN` .10 / .20 / .30.

## Not built

- ~~**Baked rooms** get the shade only~~ - **built in round 59** (above). Left as they are: a burnt room (its char is its own dark), and in the birthday room about 430 px of shadow under the gift table, which its own FRONT layer repaints.
- ~~Furniture standing OUT in the room casts no shadow~~ — **built in round 49t** (floor shadows, above). Still true: a piece does not shade the
  piece BEHIND it, and no piece is lit from one side by the room's light (the sprites carry their own fixed upper-left light).
- Shadows do not follow a lamp that flickers or cuts out (they are laid once, when the room is built).
- No light casts a real-time shadow of the player or the dead on a wall.
- ~~Darkness as a place to hide~~ — **built in round 49t** with a working torch (`docs/TORCH_AND_DARK.md`): the light on a spot is measured from
  these same lights, the dead see less far into the dark, and the dark is a hiding place (round 52e narrowed that to a few drawn DARK ZONES, one or two to a night floor or flat; it had been offered nearly everywhere on a night run). That round also made the player's own NIGHT aura a small
  pool (0.36 over 160 px, was 0.62 over 269 px) — it had been lighting the whole screen round the player.

## Tests

`tests/room_depth_test.tscn` (the 84th suite; round 49t added the floor shadows — one per standing piece, from its foot, 3..15 rows, unlit
black, over the rugs and under the furniture, leaning away from the light): the shade's numbers (ceiling, corners, falloff, the morning is not gloom, bands), the
window light by run with the stairwell's unchanged, a real planned flat on runs 1 and 2 (every room shaded and unlit, the draw order,
shadows thrown away from the light), a baked flat (shade, end corners, one shadow sheet per room straight after its picture, on the cell of its run, its light and its balcony; the sheet itself read: a picture's shadow
falls away from the window and never on the picture), a real corridor (two profiles, two shadows under every
standing prop), the title hall untouched, the contact shadow on the player and three enemy types and when it hides.
Mutation-checked: shadows thrown toward the light, the window light left as the corridor's wash, the title hall shaded and the player's
shadow removed each fail it.
**`python3 tools/art/room_cast.py --check`** (in the gate): every painted room has its sheet, made for the picture that is there now (the sheet carries the picture's digest), with a believable amount of shadow in every cell, and its
numbers equal to `room_depth.gd`'s. Changing one side only, or redrawing a room without its generator, fails it.
