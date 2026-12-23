# The opening

**Owner round 35:** "When a new game begins, I want a nice pixel art exterior image of our building, clouds in the sky, city
scape in the background. Camera pans up the building, then the title of the game, fade to black, then the run information."
**Round 35b:** "Obviously three versions for different run times. Because a player loading a file might be on a run 2 or 3
save file. That exterior can also be used to show more damage and disaster outside."

**BUILT v2.** `scripts/opening_exterior.gd` plays the shot; three things start it:

| when | owner | title | length |
|---|---|---|---|
| a NEW GAME (run 1's cold open) | `intro_overlay` stage `"exterior"` | yes | ~19 s |
| a LATER run's cold open (after a death / an escape) | `intro_overlay` stage `"exterior"` | no | ~13 s |
| a LOAD (Continue) — the save's own run | `Game.continue_game` → `opening_sequence.gd` | yes | ~19 s |

**The title is the logo (round 48n)** — see "The opening's title" at the end: the lettering fades in first, then the bloody handprint behind it.

After it fades to black the run carries on as before: the time card (MORNING / name / subtitle over the handprint) → the character's
line (over their own cue — round 37, docs/CHARACTER_STORIES.md) → the lockout (only Joe and Amina are locked out). A load then drops into the saved scene out of black (the cold open is never replayed on Continue).
A key **hurries** it: during the climb the clock runs 5× (it never cuts); once the title is up (or the climb is over, on the title-less
cut) the next key goes straight to the fade out. If any art is missing, a new game falls back to the old black title screen and a load
simply loads.

## Three looks, one building

| run | light | what has happened to the building and the city |
|---|---|---|
| 1 MORNING | a pewter overcast with a straw-coloured break low on the left (round 49), a plain pale sun, crows on the wire that take off | the calm before it: some broken / boarded windows, lamps on, a few people at their windows, a garden with trees, a small black cat trotting across it, the front doors whole and lit (round 59) — **no HELP sheet, no smoke, no fire anywhere** (owner round 36f) |
| 2 AFTERNOON | a smoke-dimmed day (round 49): khaki haze, dull slate overhead, smoke columns leaning one way, a small off-white sun — no violet, no pink | lamps on, more glass broken, a SOS sheet too, a wrecked balcony, the doors shut and stopped up with a chair and planks from INSIDE (round 59), one body on the lawn, a person running in fear for those doors, two towers burning, a wire sagging low |
| 3 NIGHT | no moon and no stars (round 49): a charcoal deck lit from underneath by the fires, black overhead, **rain + lightning + thunder** | wires down, the glass out of the doors and the awning in rags (round 59), a breach blown through the wall at floor 8, the parapet knocked off, bodies and blood across the garden and its path, burnt bushes and fires in the grounds, five towers burning, no crows |

It is the SAME tower in all three: each window's state comes from its own seeded draw and the thresholds only shift up with the run, so a
window broken in the morning is still broken at dusk. (`opening_test` checks 99.5% of the face agrees across runs.)

**Round 36f (owner playtest):** HELP / SOS sheets and ALL fire (the burnt floors, smoke columns, street / tower fires) only from run 2 (`LOOK.helps` 0/2/3, `city_smokes` (0,0) in run 1, `_lay_burning` returns on run 1 — `burn_plan()` stays the fire sim's truth). **Cars** are real silhouettes now (`car_sprite`: sedan / hatch / van — profile polygon, glass, door seams, wheel arches, tyres, bumpers, lamps; states parked / wreck / burnt; one overturned on its roof), three on three separate wheel lines and the street lamp moved to x 270, so nothing clips into a car (the meta lists every car rect and `opening_test` checks none touches another or the lamp). **Windows** each carry their own look from their own seeded rng (glass tint, interior tone, reflection, five curtain styles, five kinds of light — warm / amber lamp pool / cool TV / white / rose — plants, shelves, lamps) — the same in every run. **Survivors**: some LIT windows hold a tiny animated person (`meta.scene.survivors`, drawn by `opening_exterior._Survivors` off the opening's clock: wave / pace / peer / sway; ~2 / 5 / 5 by run). **The city** is built from towers wide enough for their height (never slimmer than 1:4.2), each its own tone, tall ones stepped back. **Sound**: the noise-band wind is GONE (it read as loud static as the building pans) — a noise-free tonal `hum.wav` sits under it; the siren and the title swell are unchanged.

### The burnt floors are this playthrough's own

They are not baked. `OpeningExterior.burn_plan()` asks the fire sim — `WorldState.fire_intensity(floor)`, the same stages that light the
corridors (an outbreak origin in run 1, climbing a floor and a stage per run: LIGHT → BLAZE → CHARRED) — and lays `burn.png`'s charred
windows and soot streaks on those floors: **LIGHT** 1-2 windows with a thread of smoke, **BLAZE** 3-5 windows with animated flames, a pulsing
glow and smoke, **CHARRED** 6-8 black windows with a last wisp. Which bays is seeded per floor. A fire the player put out for good
(`fire_dealt_with`) leaves the building clean. So a load on run 3 shows exactly the floors you will meet burning.

## The art — `tools/art/opening.py` → `assets/opening/`

Native 288x162 shown at 4x (the 1152x648 screen), as parallax layers the game slides at different rates: `sky_<run>` 0.30,
`far_<run>` 0.50 (pale skyline, a crane, a radio mast), `mid_<run>` 0.75, `scene_<run>` 1.00 (the 30-floor building, entrance, street),
`fore_<run>` 1.30 (pole, wires), `clouds_<run>` (an atlas the game places and drifts), `burn.png` and `birds.png` (shared), and `opening_meta_<run>.json`
(layers, cloud placement, smoke points, lit windows, the window grid, beacons, street fires, the look's flags). The sky, the clouds and the skyline are in `tools/art/opening_sky.py` / `opening_city.py` (round 49 — see the end); the birds in `opening_birds.py`; the `LOOK` table holds what the building and the street need per run (grade, damage, lit windows). The building's three sections echo the corridors inside it (hotel 21+,
brick 11-20, concrete 1-10) and decay with depth; **floor 30 keeps one warm window** (where you wake).
`python3 tools/art/opening.py --preview` writes `docs/art_reference/opening.png` (one row per run, five camera heights);
`--check` is in the gate. Sounds: `tools/gen_opening_audio.py` → `assets/audio/opening/` (a low tonal hum loop — no noise — a far siren, a dark swell for the
title; CC0, generated); night also uses the storm's thunder. `tools/opening_capture.tscn -- --run=3 --times=1.5,6,12` renders frames.

## Not done / owner's call

A music cue; a "press any key" hint; far shamblers in the street; the roof's detail doesn't change between runs; the windows' lit lamps
don't react to the lightning; each run's wording on the time card is still the placeholder. The LOOK has been checked in-engine under xvfb only.

*(The garden, the path, its walls, the trees and the doors described in 36h and 36j below were all painted again in round 59: see the end. What still holds from them is WHAT is there: no road, a garden, a walled path, trees, the garden on its own plane.)*

**Round 36h (owner: "get rid of the road… an apartment community sort of garden with trees… too cold"):** the cars and the road are GONE
(`meta.cars` no longer exists). The foot of the tower is a communal GARDEN (`tools/art/opening.py draw_ground` / `draw_garden_objects`): mown
lawn with bands, a planting bed, a paved path opening toward the viewer, a hedge, flowers, oak / poplar / blossom trees (light from the upper
left, `tree()`), bushes, benches, planters, two lamp posts (x 112 / 176, clear of the doorway). A RUNNER crosses it (`meta.scene.runner`,
`opening_exterior._Runner`, a pure function of `t`): run 1 a small black CAT, run 2 a PERSON running in fear (the other way), run 3 none. Run 3
is the aftermath: 12 body spots with blood pools and dragged trails along the path, burnt bushes, fires. `opening_test` locks no road (no
asphalt grey on row 515), >=5 trees, bodies 0 / >=1 / >=8 by run, the runner kinds.

**Round 36j (owner: "the garden is front facing, the building having geometry looks strange… 2.5D… looming… a little fog in the afternoon… pixel rain, lightning, thunder at night… one tree grows in the path — build a small wall alongside both sides, plants and trees to the correct sides… more detail to the path"):**
- **The building is FLAT now** (no receding side wall, no pavement shadow of a box): a front-on facade with a crisp silhouette (`edge_light`: a dark hairline each side, a pale rim on the sunward edge). `scene_<run>.png` also carries a plain BACK LAWN under it.
- **The garden is its own PLANE** — `garden_<run>.png` (ground, path, walls, trees, bodies, litter; transparent above what stands) at parallax `GARDEN_P` 1.18 vs the building's 1.00 (wires 1.30). At camera 0 the two coincide exactly; on the climb the garden slides away faster, so the tower looms behind it. Its fires and the runner are children of the garden layer (`opening_exterior._decorate_garden`; meta `garden` = fires, runner, trees, bodies, bushes, `path`, `placed`).
- **The path**: setts along both edges, courses of slabs in running bond (each its own tone, a lit top edge, a dark joint, deepening toward the viewer), cracks, weeds in the joints, a worn middle, a drain grating, a cobbled gate threshold, fallen leaves (runs 1-2) / rain puddles (run 3). **Walls** run along both sides (ground rows 12-34): a shaded inner face on the left wall / lit on the right, a capstone ribbon, mortar courses, a shadow across the path from the left wall, piers at each end, wear by run. Rule enforced at BUILD time (`stand()` stops the build): trees, shrubs, planters, the bench and lamps stand on the LAWN, outside the walls — only dropped things and the dead lie on the path (`path_zone`; `opening_test._test_garden_plan` re-checks from the meta). The runner crosses in front of the gate piers (row +42).
- **Fog (afternoon only, `look.fog`)**: `fog_2.png` (behind the garden: a bank on the ground + thin ones up the tower) and `fogf_2.png` (a low veil in front), dithered four-level alpha, drifting sideways (`drift` px/s, two wrapped copies).
- **Night weather**: pixel rain in two depths on the 4 px grid (far dim + near bright) with ripples on the garden while it is on screen, a jagged pixel BOLT (`_Bolt`, re-rolled per strike, beside the tower) with a double flash, then the thunder as before.

## The title — a live hallway INSIDE the building (round 48g)

**Owner:** "I think it is double dipping. When we start a run we see the intro animation of the outside of the building with the pan up and title before the run begins… let's try live
scenes inside the building, hallways looking ominous, blinking lights, bloody walls, enemies shambling, darkness, etc. logo, play settings exit on the left side, cleanly, then press play have
the three profiles display on top of that live scene, so no longer a black screen behind profiles. Then when selecting it then moves to the outside building current transition."
(Round 48e put the logo on the Gemini painting; round 48f replaced the painting with this tower's own night exterior in a `title_mode` — reverted: it repeated the opening.)

So the sequence is: **title** (inside, the dark) → **PLAY** (the same hall, the three profile slots over it) → **pick a slot** (`Game.new_game` / `continue_game`) → **this document's exterior opening**, the pan up the outside.

`scenes/title_screen.tscn`: a dark `Fallback` layer (a title must always come up) → `Hall` (`scripts/title_hall.gd`) → `Profiles` (a CanvasLayer, 2) and `Menu` (the logo + Play / Settings / Exit in the LEFT column over a soft `LeftShade`).
The hall is built from the game's own pieces, never redrawn: floor 22's corridor art for the third night (the faded hotel: damask, a red runner, brass sconces), `CorridorDecals` with `HORROR_BOOST` 0.9
(blood, bullet bursts, handprints, a plain bicycle standing by the lamp…), five numbered doors, `FloorLighting`'s real sconces (seed 11: the three in view alive — one flickers, one is steady, one blinks — the two beyond dead),
a near-black `CanvasModulate`, and three standard dead (the real `enemy_zombie_standard` frames, borrowed from the scene without running its script; a stand / lurching walk / lunge state machine each, `_Dead`).
Live: a fade up from black, **blackouts** (every 9-21 s every lamp cuts out, flashes, cuts again, returns — `FloorLighting.set_power`) and a far moan now and then. **The camera is STILL** (owner round 48h: "we don't need the scene to move… it looks juddery" — a slow drift at whole-pixel steps stutters): it stands at `CAM_X` 566 for good,
and only the lamps, the dead and the fade move. It swaps in its own
seed + run while it builds and puts the player's back (so it is the same every launch whatever state is loaded).

**PLAY** does not change scene: `title_screen._open_profiles` adds `profile_select.tscn` with `embedded = true` to the `Profiles` layer — its backdrop becomes a see-through veil, the menu + logo step aside, and Back / Esc
(`back_requested`) close it with the hall still running. The profile scene on its own is unchanged (opaque; Back reloads the title). `tests/title_test.gd` locks all of it.
**The logo's drips (round 50m, owner: "maybe make the blood drip from the hand too, just to see how it looks"):** the two drips that hang in free air under the heel let a drop swell, fall about 35 px and fade, each on its own beat (`scripts/title_drips.gd`, the `Menu/Logo/Drips` child that `title_screen._ready` makes; `TitleDrips.ENABLED = false` takes them off). They hide with the menu, so they are not there behind the profile screen. Detail in docs/logo/README.md "The drips"; `title_test` locks the path (clear air, clear of the buttons) and the beats.
**Not done / owner's call:** the look and the moan are checked under xvfb frames only; the hall is one corridor (floor 22) — other sections / floors, a second camera angle, doors that open on a dark flat, dust in the lamp light and a distant door slam are easy additions; the shamblers walk the one lane (there is no depth to a side-on corridor);
the Gemini painting (`assets/Descend From 30 - Placeholder Title Screen.png`) is left in the repo, unreferenced.

## The opening's title — the logo, lettering first, then the hand (round 48n)

**Owner:** "during the opening animation transition up to the top of the building, the game title that appears needs to change to the logo too, no background just the text and hand, fade in text first, then fade in the hand behind it."

`scripts/opening_exterior.gd` no longer draws a pixel-font `Label`. Its `Title` node is a `Control` holding three `Sprite2D`s on ONE canvas (`LOGO_SCALE` 0.25 — 2400 px shown at 600 — centred on `LOGO_CENTRE` (576, 195), linear + mipmapped):
`TitleHand` (`assets/logo/logo_layer_hand_dark.png`, the print) → `TitleShadow` → `TitleText` (`logo_layer_text_dark.png`, the worn lettering with its strikes of blood). The two PNGs are `tools/art/logo.py`'s own layers (`render_layers`): put the second over the first and you have `logo_full_dark.png`
byte for byte (checked), and the gate (`logo.py --check`) holds both current. Nothing is behind the logo — no panel, no vignette on it, no box (`opening_test` checks the title holds only `Sprite2D`s).

**The timeline** (pure functions of `t`, like the rest): the title starts at `t_title_in` (74 % through the climb, as before); `text_alpha` fades the lettering in over `T_TEXT_FADE` 1.1 s (it settles `TEXT_RISE` 10 px); a held beat of `T_HAND_BEAT` 0.2 s with only the words; then
`hand_alpha` brings the print up behind them over `T_HAND_FADE` 1.6 s — all of it up (`t_title_up`) before the camera settles on the roof. The old `title_alpha` is now "how much of the title is up" (= the hand, the last part to land); `title_visible` is the group's own fade to black. A key during the title cuts to the
fade out, as it always did (the title may then be only partly up).

**Legibility:** cream lettering washed into the bright morning sky and its clouds (checked in all three runs), so the lettering casts a soft shadow made from its OWN shape (`SHADOW_SHADER_CODE`: the text texture's mipmaps, level 3 tight + level 5 wide, dark night-tint, dropped `SHADOW_DROP` 3 px). It sits over the hand and under the words. It is a shadow, not a background.
The afternoon and night skies read without it.
**The black flash while the words fade in (owner, on photos of the screen: "it seems to flash black first before the text appears properly… if it's going to fade it should more cleanly"):** the first build faded the shadow in WITH the words and left it under the letter bodies, so at 24 % the dark shadow (alpha ~0.15) sat under pale cream (alpha 0.24) and the lettering read BLACK until it brightened — I had only checked the fade on the night run, where a dark shadow cannot show. Fixed two ways: the shader takes the shadow out UNDER the solid letter bodies
(it samples the lettering's own alpha where the words really stand, `drop_texels` above the shadow sprite; worn / eroded specks keep a little shadow beneath, as before), and the shadow now comes in BEHIND the words (`shadow_alpha` = `text_alpha`², so it never leads them). **Measured, not eyeballed:** `python3 tools/opening_fade_check.py` renders the opening at three moments of the fade (24 / 63 / 95 % up) in all three runs, with and without the title (`opening_capture --hidetitle=1`, same timeline), rebuilds what a PURE cream fade-in would give at screen size and compares the real frame inside the lettering:
the old build deviated by -98 luminance on the morning run (99 % of the solid letter pixels more than 8 darker), the fixed one by -0.6 (2 %); it fails the old behaviour (shadow under the letters, leading the words) and passes the fix. It needs a display, so it is not in `run_all_tests.sh`; `opening_test` pins what a headless run can see (the shadow never leads, the cut is registered with the drop). The swell (5 s, peaks ~2.5 s in) still starts with the title, so its peak lands about when the hand does (judged from its envelope, not listened to).

**The menu** (round 48n): Play / Settings / Exit on the title screen are Aldrich too (the logo's DESCEND FROM face), so the menu matches the words rather than the 30.
**Round 54b (owner: "I am not fond of the font of the play game settings and exit text on the title screen. They look too clean and modern and don't match with the font style of the games logo"):** plain Aldrich was the
right FACE but not the right LETTERING — thin strokes, wide letters, cool grey and perfectly clean beside the logo's compact, heavy, warm-cream, worn DESCEND FROM. So the three words are no longer a font: they are the logo's own
lettering, drawn by `tools/art/title_menu.py` with the logo pipeline's outlines (`logo.set_line` / `words_params`), cream (`logo_text.WARM`) and wear (`logo_text.grunge_parts` at the logo's seed and amount) into
`assets/title/menu_{play,settings,exit}.png` (28 px capitals at 2x, no blood strikes — the logo above carries those) + `menu_words.json` (the ink edge, cap line and baseline of each). `scripts/title_word.gd` (`TitleWord`, a
Button) paints its picture at half size, the first letter's ink on the button's left edge (still DESCEND's, x 51) and the capitals centred in the 42 px row, tinted by state (idle dim, hovered or focused lit, pressed blood red —
the old font's three colours). It stays a real Button (text, focus order, hit area, `pressed`); its own font colours are made clear once the picture loads, and if the picture or sidecar cannot be read they are left alone, so the
menu can never go blank. Locked by `title_test` (`_test_words`: the sidecar tells the truth about the decoded picture, the cream is the logo's own read off its pixels, the layout, the tint rules and their wiring to focus, the
fallback; 15 mutants killed) and `python3 tools/art/title_menu.py --check` in the gate (six break-it scenarios caught). No outside service: this is the in-house logo pipeline, so no "buy, don't build" question. The LOOK is judged
from an xvfb capture of the title only — the owner's eye on a real monitor is the real test.

Locked by `opening_test` (`_test_timeline`: text first, the hand only once the words are up, neither fades back, the beat, all up before the roof; `_test_logo_title`: the three sprites in order, only pictures, the logo's own textures, one canvas, registered at rest, the fade-in in the real node, on screen + centred + the lowest drip clear of the roof's gear;
`_test_overlay_flow`: both layers come fully up in the real cold open, words first), `tutorial_test`, `title_test` (menu font). The LOOK was judged from frames rendered under xvfb in all three runs (a montage of the fade-in included) — the owner's eye on a real monitor is the real test.



## Round 49 — the opening stops looking generated (owner: "a lot of their background colours and details are remarkably similar to what you've been making")

**What the owner saw.** Three phone screenshots of other Claude-made pixel games (a pixel sunset gradient with soft clouds and dot stars; a purple sunset
platformer with a pale round sun and layered violet skylines; a navy / teal night with silhouettes) beside this opening — and they were right. Measured on the old art:
one smooth vertical gradient per run, Bayer-dithered through 24 levels; **one set of disc-union puffball clouds recoloured three times**; a violet → peach "sunset"; a navy night with
170 dot stars and a cratered round moon; a sun built from concentric glow rings; a skyline of random rectangles, each a tint of one hue, a random grid of windows and the same three roof props.

**What replaced it** (each time of day is an *observed* sky, painted as weather):
- **Skies** (`opening_sky.py`, deterministic integer-hashed value noise in plain numpy, so a regenerated file is byte-identical): MORNING a pewter overcast deck in perspective-lite (cloud rows
  packed closer toward the horizon, torn, lit from the sun's side) with a straw break low on the left and a plain pale disc — no rings; AFTERNOON a smoke-dimmed day (khaki, slate, no violet or pink); NIGHT no
  moon, no stars — a charcoal deck lit from underneath, hot where the fires stand (`NIGHT_GLOWS`), black overhead. Hard bands, no dither, no smooth gradient.
- **Clouds**: noise-built, ragged, wind-sheared sprites, with their OWN kinds per run (sheared stratocumulus / torn strata / fragments by day; smoke plumes in the afternoon; fast low scud at night) —
  the cells keep the same sizes in every run, so the game places them unchanged.
- **The city** (`opening_city.py`): building TYPES a person can name, each drawn as itself in real materials — council **slabs** with deck galleries and stair cores, **towers** with mullions and a setback, **terraces** of
  pitched-roof houses with chimney stacks, a **church** with a spire, a **gasholder** in its guide frame, a brick **stack**, a pair of **cooling towers**, and in the afternoon and night leaning **smoke columns** rooted on particular
  roofs. ONE city for all three runs (the plan depends on the layer, never the run); only the light changes (`GRADE`, then the layer's haze) and the lit windows are drawn last. The building's own grade moved off the orange / navy filters.
- Nothing about the building, the garden or the time card's wording changed except what is listed below.

**Birds.** `opening_birds.py` draws `birds.png` pixel by pixel: NEAR crows (perched, crouch, a six-pose wing cycle up / raised / level / down, glide) and FAR birds (the same crow drawn smaller). The crows on the wire are no longer baked into
the foreground (`meta.fore.perches`): `_WireBirds` sits them on the wire until `BIRDS_TAKE_OFF` (2.0 s, the held street just before the climb), then each flinches, drops off the wire and goes OUT across the sky, one a beat after another, and keeps its own
course on the screen (`fore_y_at(t)` puts the takeoff exactly on the wire); a wing-flutter (`flutter.wav`) plays. The flock over the roof is `_Birds`: back-and-forth flight, flapping in bursts and gliding between, banking round at each end — not an ellipse of anti-aliased Vs.

**The ground.** (1) The garden's standing and lying objects were painted category by category, so a tree behind a bush was painted OVER it and, at night, a body behind a poplar over the poplar: everything is now painted far to near by its base row
(`draw_garden_objects`, the `later` list); `garden_depth_violations(run)` measures the pixels a farther object put over a nearer one and `--check` fails on any (mutation-checked: the old order gives 1 / 3 / 11). (2) **The runners** (`RUNNERS`, `plan_lane`): the cat and the fleeing person no longer
run along the bottom edge — they come up out of the bottom of the screen and go DEEPER along a route planned by A* over free ground, shrinking with the path's own width law (`runner_scale`) and slowing with it; the cat slips into the dark doorway, the person reaches the barricaded door and stands hammering on it.
`runner_clearance(run)` (in `--check`) fails if anything standing NEARER would cover the runner on the way (it is drawn over the garden). The garden is dense (big trees frame it), so the free lanes are the lawn's front corners and the path — which is why the routes climb the path.

**The windows.** The HELP / SOS sheet (`hang_sheet`) is exactly a window frame wide plus a pixel each side, tied by its top corners to its own sill and falling over the window BELOW it whole (it was a 20 px rectangle over the piers and two neighbours' frames), with folds, a lit and a shaded edge, a ragged hem, a shadow, hand-painted letters (HELP on two lines).
The **breach** is a wall broken open (`breach`): a ragged hole cut by noise, its rim the facing stone / concrete / brick in layers, rebar, a hanging slab, the flat in section (ceiling and floor slabs, wallpaper, a doorway, a wardrobe and bed head, a pendant lamp), spalling and cracks; `meta.scene.breach` lets the game put two flames, their glow and a smoke column in it. **People at windows**
(`_Survivors`): real little figures (hair, head, torso, arms, legs) with nine behaviours — wave a cloth, pace, peer down, sway, hammer on the glass, shout, an adult with a child, a phone to the ear, slumped below the sill — and a shadow that walks behind the curtain of about a third of the OTHER lit windows. `tools/people_sheet.tscn` renders every behaviour at four moments.

**Checked by:** `opening_test` (runner depth / route / ends, people repertoire and passers; mutation-checked: a bottom-edge route fails five checks), `opening.py --check` (art current, garden depth order, runner clearance), xvfb frames of all three runs.
**Not checked / owner's eye:** the LOOK of the new skies and skyline on a real monitor (judged on composites and engine frames); the colours were chosen from observation, not matched to a photograph; the flutter was not listened to (numbers only, in the audio gate).
`tools/opening_capture.tscn` gained `--step=` and `--jump=1` (start each frame's clock just before its time — a frame no longer needs the whole run ticked through) and **a pitfall**: `--notitle=1` is the short cut (it ends at ~13 s), so a `--times` beyond that spins for ever — use `--hidetitle=1` for the full-length timeline.

## Round 49b — finesse: smoke that is smoke, a night with structure (owner: "So let's finesse and improve")

Looked at engine frames of all three runs at five points of the climb and wrote down what still read as made-by-a-script:
- **Smoke columns were funnels** (a straight cone widening upward). `opening_city.column` is now a bent plume — a drifting centre line, a width that billows (`1.5 + 3.6 t^0.62` of the base), a density of noise lobes rather than a smooth falloff, thinning at the top.
- **The night's cloud sprites and the day's** were lenses (thick in the middle, torn at both ends — an obvious ellipse). `cloud_cell`'s flat profile now keeps its envelope blunter and ragged and its noise two octaves coarser; the day clouds are smoother.
- **The night sky overhead was black with a faint outline** (cloud tone and gap tone differed by one ramp step, so the deck was invisible). `_night_glow` now sits the cloud body two ramp steps lighter, makes the heart of a cloud its darkest part and its thin edges scatter light even where no fire lights it (`deep`, `rim * (glow + 0.35)`): a brown deck with black holes, hot at the horizon.
- **The night facade was one dim brown slab and its glass was holes.** `opening.night_light` (run 3 only, after the grade): the street's fires light the FOOT of the tower and its left side (warm), the top takes only the dull cool sheen of the deck (darker, slate) — one tower, two colours of dark; big soft patches of lighter and darker wall posterised to four steps (rain-wet stone, soot); and every dark pane reflects the sky — warm toward the fires below, cool above, each pane its own strength, a third with a diagonal glint. Lit windows are left alone (anything above luma 84 on the wall, 40 in the glass).

Files that changed in `assets/opening/` (`git diff --stat` after regenerating): `clouds_1/2/3` (the sprites), `far_2` / `far_3` (the plumes), `sky_3` and `scene_3` (the night's deck and facade); every other file there — all of run 1's but its clouds, `sky_2`, `scene_2`, `mid_*`, the garden, fore, fog and burn layers — is byte-identical.
**Checked by:** `opening.py --check`, `opening_test`, engine frames under xvfb at 3 / 6 / 9 / 12 s of runs 2 and 3. **Not checked / owner's eye:** the LOOK on a real monitor; whether the cool glass reads as moonlight on a night that has no moon (the sheen is meant as the dead sky, a few counts blue — say if it should go warmer).

## Round 49c — crisp windows, one brick, people to scale, a sick tower, a storm (owner, on an afternoon screenshot of the climb)

The owner's list: "a lot of noise… some windows look good and normal, whereas others have these grey almost concrete looking images"; "the people seem to be clipping the window frame looking half outside"; "the man on the ground… gets weirdly smaller… strange body pixel proportions"; "potted plants… basic… some on balconies and some just on the windows"; "we need crisp and identifiable quality"; "the building goes from red brick to white structure halfway up… one colour only"; "at night add that infected look to the lower floors… we want this building to just look sick"; "those weird telephone poles or pylons"; "the items at the top of the building… way too simple". Then, on the night run: "more lightning, especially actual lightning bolts in the background striking down"; "instead of those birds… flying monsters. Just shadow silhouettes"; "way too many people in the windows". Then, on the first versions of the runner / cat and the monsters: "both look mangled… not disabled and nightmarish"; "they appear more harpy-like, rather they should be not humanish in form. Lovecraftian… shadowy"; and on the HELP sheet: "the letters should be under one another like that, it's difficult to read and bad art. HELP should be together".

- **One brick, one window grammar** (`tools/art/opening_facade.py`, new — the face of the tower; `opening.py` calls it). One material (`BRICK`), bay 15 px / floor 14 px, a window is an 11 x 10 frame round 9 x 8 of glass with a jamb shadow down its left column, a lintel's shadow across the top two rows, a mullion down the middle and a lit sill — flat tones, no dither, no sheers or checkers; the section split (brick → pale stone) is gone. Balconies are a real planter and rail with flowers or trailing vines; nothing is stuck on the glass.
- **The roof** (`opening_facade.roof`): a water tank on a frame with a ladder, a plant room with a door and a louvre, stacks and flues, aerials and a mast with a beacon, dishes, condensers, railings — all inside the rows above the parapet (0..21).
- **The sick tower** (`opening_facade.growth`, laid AFTER the grade): floors 12..6 "the Green" (ivy up the piers, mould), floors 5..1 and the lobby "the Nest" (dark flesh masses with nodules, tendrils, drips); run 1 none, run 2 the Green only at 0.42 reach, run 3 everything; lit windows on those floors are a bile-yellow green. A HELP sheet is kept clear of it (the art tool restores the sheet's pixels after the growth is laid).
- **The city** (`opening_city.skyline`): the masts and crane are gone (those were the "pylons"); a denser hazy back row of varied buildings stands behind the main row, and drops out of view as the camera climbs. **The night has no foreground pole at all** (`draw_fore`): the pole and its wire exist for the crows of runs 1-2, and a snapped wire down the face of the tower only read as a black rod.
- **People at windows are busts in ONE pane** (`_Survivors`, rewritten): the glass is 9 x 8, so a figure is 4 px wide and 5 tall standing at the sill, every rect clipped to the glass, and the window's own frame pixels — lintel rows, sill row, jamb and mullion columns, and for a window with nobody at it the curtains — are COPIED FROM THE FINISHED PICTURE into `winover_<run>.png` (one 9 x 8 tile per window, `meta.scene.survivors[i].over`) and laid back OVER the figure: a pacer walks BEHIND the mullion, the lintel's shadow falls on the head. Six behaviours (wave, pace, peer, sway, pound, slump). **Passers** (a shadow crossing behind a curtain) are chosen by the art tool now (`choose_passers`, `meta.scene.passers`), not by a hash in the game. **Night has few people**: `LOOK.survivors` 0.10, `passers` 0.10 — "a few", never a crowd (`opening_test`: 1..4).
- **The runner and the cat are drawn from a skeleton** (`tools/art/opening_figures.py` → `figures.png`; the game reads it as `_FigureArt`). The first versions were typed pixel by pixel and the owner called them mangled: a stump of an arm, a leg that did not join the hip. Now every pose is a set of JOINTS (head, neck, hip, two elbows, hands, knees, feet; for the cat the spine, head, tail and four legs), limbs are two segments joined at a knee / elbow, and it is drawn at 6x and sampled down to whole pixels. Heads are whole pixels (3 / 3 / 2 px) so there is no stalk. THREE sizes by the ground row (`TIERS`: L from row 28, M from 14, S below; person 16 / 13 / 10 px, cat 9 / 8 / 6) — never a drawing rescaled to a fractional size, never smaller than a person at the building's plane — a four-frame run (contact, passing, contact, passing) and a two-frame gallop; the figure at the door is seen from behind, a fist up on the boards, then the other. The lanes were re-planned with A* at the new sizes (`runner_clearance` clean). `self_check` fails a limb that does not join the body.
- **HELP is one line** (`hang_sheet`): a word is ALWAYS on one line; SOS fits the 13 px sheet, HELP (15 px of 3x5 letters) hangs on a 17 px one, tied at the frame's corners and bellied out three pixels over the piers (never over a neighbour's frame). `opening_test._test_help_sheets` measures the red letters: the old two-line sheet gave a 7 px span in an 11 px band, now 15 in 6.
- **The night's storm** (`_SkyBolts`, `_plan_strikes`, `_lightning`): the strikes are PLANNED (about one a second or two, some in pairs; roughly two thirds forked bolts, the rest sheet lightning) and drawn from the clock alone IN THE SKY LAYER — behind the far and mid skylines and the tower — additively, so a bolt lights the cloud deck it comes out of and the roofs are cut out against it. A bolt is a seeded connected jagged channel with 2-4 forks, struck down in a few frames (the leader), flashed (the return stroke), and restruck once 60 % of the time; its thunder is queued to arrive later and softer (`delay` 0.6-2.3 s, `db` -15..-8). The near strike (a bolt in front of everything, flash 0.5, thunder at once) is kept every 5-11 s. `tools/opening_capture` prints the plan (`night strikes (time kind x)`).
- **The night's fliers** (`opening_birds.draw_monsters` → `monsters.png`; `_Fliers`): replace the day's birds (`e.birds` is run < 3; `e.fliers` is run 3). NOT humanoid, NOT a bat: a lumpy mass with no head, face, arms or legs; two great TORN SHEETS of membrane (no finger bones, the trailing edge ragged with long tatters and holes, one wing bigger than the other); a third smaller sheet hanging crooked off one flank where no wing grows; 6-8 long tendrils that curl at the tips and thin filaments off the wing tips; a few pin-pricks of sky showing THROUGH the mass where eyes would be (negative space — it stays a shadow). Three sizes x five poses, not mirror-symmetric (`opening_test` requires >= 12 % of the pixels to differ from the mirror image; the least asymmetric is 29 %). A roof flock wheels over the roof in slow ellipses; a far flock drifts across the sky behind the whole city and wraps.

**Checked by:** `opening.py --check` (art current; `runner_clearance`; garden depth order), `opening_test` (new: the standing frames, passers, the runner's tiers, the night storm and fliers, HELP on one line; each new check is shown to fail on the old behaviour — the HELP measure on HEAD's two-line sheet, the asymmetry on a mirrored sprite by construction, the bolt shape by its connectedness test), engine frames under xvfb for the night at 1.2 / 3.4 / 5 / 5.9 / 8 / 11 s (a forked bolt behind the tower with the sky lit, the fliers, the sick lower floors).
**Not checked / owner's eye:** the LOOK of everything on a real monitor; the fliers' read at game scale (they are shadows by design: judged at 1x on engine frames only); the thunder was never listened to; the runner's gait at 9 Hz and the cat's gallop at 6 Hz were judged from contact sheets, not watched; the roof's night lift (x2.2) may still be bright against the dark tower.

## Round 49d — the growth writhes (owner: "Those vines that you added to the night exterior building, can you make them move? Make them sort of wriggle, as if they are trying to consume the building")

- **The growth is its own picture** (`assets/opening/growth_<2|3>.png`, 288 x 526 like the scene, transparent, every pixel opaque — written by `opening.py build()`, composited into the finished facade by `compose()` so the still pictures and the contact sheets look as they did). `opening_facade.growth` now draws onto a transparent canvas of its own (`cgr`, `dim` = the run's grade); the Green's **mould is split out** (`opening_facade.mould`) and stays in the baked facade: a semi-transparent stain needs the wall under it, and a moving layer would smear it. The overlays that matter (`winover_<run>.png`, the window frames) are cut from the growth-free scene, and HELP sheets are cleared out of the growth layer so no vine grows over one. Checked against the old picture: run 2's composite is identical; run 3 differs in 21 px (the mould no longer composites under the vines it used to sit beneath). `meta.scene.growth` = `{top, foot}` (floor 12's row .. the foot). Run 1 has no growth picture.
- **The writhe** (`opening_exterior.gd`, `WRITHE_SHADER_CODE`; `_lay_growth` puts a `Growth` Sprite2D directly over the facade, under the people and flames laid on the scene afterwards): a canvas_item shader that, per **texel**, samples the picture from a neighbour a few texels away — the displacement is floored to whole texels and sampled at texel centres, so the pixel art stays crisp and nothing blurs. Two travelling waves (along the stem and across it, at different speeds) plus a slow **swell** that runs up the growth like a heave; the amplitude rises from the thin tips toward the foot (the Nest at the base heaves hardest). `WRITHE_AMP` {2: 0.9, 3: 1.7} texels: **the afternoon's ivy only stirs, the night's flesh heaves**. The shader's clock is the timeline's `t` (`_apply` sets `wt`), so the picture is a pure function of `t` like everything else in the opening; a hurried (5x) climb writhes faster with it.
- **Missing art** is handled like any other layer: `art_present` is false for run >= 2 when `growth_<run>.png` is missing (the old black title screen); run 1 never loads one.
- **Locked by** `opening_test._test_growth` (run 1 clean; the picture exists at the scene's size; there is growth; every growth pixel is opaque; nothing above floor 12; none over a HELP sheet; the exterior lays it directly over the facade and under the people; the amplitude is the run's; the clock is the timeline's; the night heaves harder; the displacement snaps to whole texels) — mutation-checked: the `_lay_growth` call removed fails the two "exterior lays the growth" checks, the clock frozen to 0 fails the two "its clock is the timeline's" checks. `opening.py --check` holds the new PNGs current.
- **Not checked / owner's eye:** the LOOK of the motion on a real monitor — judged from xvfb frames only (the vines change shape between 1.0 and 1.75 s; I did not watch it play). `WRITHE_AMP`, the wave speeds (`wt * 2.3 / 1.9`) and the swell are first guesses: if it reads as shimmer rather than reaching, raise the amplitude; if it reads too frantic, slow the two `wt` multipliers.

## 2026-11-11 — the cat and the birds, redrawn and re-staged

Owner: "I hate how the cat looks and runs up towards the building and disappears. I also hate the look of the daytime birds flying above the building. They look poorly designed."
This supersedes the cat's route and the roof flock described above (the person in run 2 and the night's fliers are unchanged).

- **The cat** (`opening_figures._CAT`, `RUNNERS[1]`, `_Runner`): every pixel placed by hand on a grid (coat, a sheen along the back, the far legs a tone lighter, a yellow eye), ONE size. It comes up at the front-left, trots SIDE ON across the front of the garden (a four-frame trot, 8 Hz), stops on the path and sits, its tail's tip flicking; a quarter of a second after the crows leave the wire it looks up after them. It never runs at the building, never changes size, never fades (`end: 'sit'`, `_Runner.stays()`).
- **The crows on the wire** (`opening_birds._NEAR`, 16 x 13): hand-placed — a perched crow with a head, a beak, an eye glint, a folded wing and a tail; in flight a broad wing (lit along its leading edge) in five poses over a body that does not change between them.
- **The flock over the roof** (`_FAR` 11 x 6, `_TINY` 7 x 4; `_Birds`): seen from below and far off, where a bird is two wings and a dot of body — a symmetric drawing in five wing poses, so nothing is flipped or squashed to turn. Seven birds, each on its own slow flat loop over the roof (half one way round, half the other), beating in bursts and gliding between; the three on the far loops use the smaller drawing.
- `opening_test`: the cat stays at the front, ends side on, sits before the crows go, looks up after, and is in the same place 30 s later.

**Not checked:** the motion itself was judged from still engine frames, not watched; the flock passes behind the title's lettering at the top of the climb.

## Round 59 - the ground painted again (owner 2026-12-23: "I feel like the ground (trees, the running man, the path, etc) a lot of that could still be improved")

What made it look cheap was the same thing everywhere: a surface was one colour with a random other colour on each pixel. Now a surface is made of SHAPES the size of what it is made of (a tuft, a leaf, a flag, a brick), each one tone.

- **`tools/art/opening_garden.py`** (new): one view, one vanishing point - the flagged path, its two brick walls with stone copings and piers, the mown stripes all run to it. An oak, two cherries in blossom, birches, yews, a clipped hedge with tulips, bays in planters
  (crowns are heaps of leafy masses, lit from the upper left, dark underneath, on trunks that flare and fork), a bench, two lamps, a leaning bicycle; and what people dropped, by run. It is **spring**. Every shadow is laid before anything that stands.
- **The lamps light what is round them** (`relight`): warm pools on the lawn, the wall and whoever lies there, at dusk and by night (one lamp is left by then).
- **`tools/art/opening_front.py`** (new): dressed stone, a pair of panelled doors under a fanlight, a striped awning, a lantern each side. Morning: an ordinary front door, whole, the lobby lit behind it. Afternoon: shut and stopped up from **inside** (that is what the person outside hammers on). Night:
  the glass out of the doors, the awning in rags.
- **The person who runs** (`opening_figures.py`) has two drawings, side on across the lawn and from behind up the path, eight steps each, then hammers on the doors and looks back over a shoulder (`_Runner`: `RUN_HZ`, `HAMMER_HZ`, `LOOK_EVERY`).
- **Seen from inside it is the same garden.** The lobby's way out (`tools/art/lobby_exit.py garden_view`) had shown a road since before round 36h took the road away. It now shows the path from the other end, under the opening's own light for each run (`LOOK[run]['grade']`), rain at night
  included; the glow at that door is the fires' and the lamp's, not a moon's.
- **ONE CITY.** Every window, stairwell and balcony had a sky of its own (clear blue, violet, stars over falling rain) and flat box towers. They are now stretches of ONE panorama painted with `opening_sky.py` and `opening_city.py`: `tools/art/cityscape.py`, and `docs/LIGHT_AND_DEPTH.md` "The views out".
  **So a change to the opening's sky or buildings changes the windows:** run `cityscape.py`, `balcony.py`, `lobby_exit.py` after it. The gate says so if you forget (`tools/art/outside_check.py`).

**What `opening.py --check` also refuses now** (each was a fault on the old art, and each check fails on it): something far painted over something nearer in the garden (`garden_depth_violations`); the runner's route passing behind anything nearer (`runner_clearance`); a night creature drawn over something nearer than itself, or
standing on a wall (`things_covered`); a fire on the skyline with nothing solid under it (`opening_city.fire_seats`: two of them hung in the air).

**Not checked:** seen in engine captures of all three runs, not watched in motion by anyone.
