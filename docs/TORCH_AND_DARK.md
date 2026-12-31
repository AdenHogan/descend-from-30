# The torch, and the dark

**BUILT v1 (round 49t, 2026-11-11). Seen in engine captures under xvfb only; every number is a first guess. The DARK as a hiding place was REDESIGNED in round 52e (2026-12-06) as DARK ZONES: a soft pool of black in a few places, and nowhere else — §5.**

The owner: *"hiding [in This War of Mine] is reserved for shadowy alcoves mainly, so it's somewhat underutilised. We need something more robust, like also
being able to hide in total dark spaces during the night run when lighting may be out on a floor. This is another reason why we need to get the flashlight
working now… for now using the gun animations, and then the flashlight can be a natural light source for darkness. Turning off the flashlight in those dark
zones would be real dark in a night run."*

This extends `STEALTH_SPACES.md` (hiding places and their rules) and `LIGHT_AND_DEPTH.md` (how rooms are lit). The furniture hiding places of the same
round (behind a sofa, beside a doorway) are in `STEALTH_SPACES.md` §10.

## 1. What This War of Mine does, and what we take from it

| In This War of Mine | Why it is underused there | Here |
|---|---|---|
| **Hiding places are fixed alcoves** — a few dark recesses per map with a hide icon. Inside one you are invisible to anyone who did not watch you go in. | There are two or three a map and they are rarely where you need one, so most players sneak or fight instead. | A hiding place is **any piece a person would hide in or behind, wherever the room has it** (wardrobe, bath, shower curtain, sofa, armchair), **the wall beside any doorway with a bare corner**, and — new — **dark zones**: a few stretches of a night floor's wall where the lights really are out, drawn as a pool of black (§5). |
| **They saw you go in** — hiding in front of someone does not work. | — | Kept: a dead thing within its own attack reach and one more length when you commit has you (`Stealth.too_close`). |
| **Noise is the main channel.** Running draws circles the guards react to; sneaking is slow and quiet. | — | Kept, and already the same system: gait noise 45 / 120 / 240 px, the dead walk to a noise's source and look about (`SOUND_STEALTH.md`). A hiding place is silent; the step out of it is a footstep. |
| **Sight is line of sight**: you see only rooms you have a line into; doors and walls block it; you peek through keyholes. | — | Our dead see by a **radius**, with no facing. Not changed here — but the radius now **follows the light on you** (§4). A sight cone is still the open question in `STEALTH_SPACES.md` §4. |
| **Darkness is only a look.** The art is dark; how lit you are changes nothing. | The missed opportunity the owner points at. | **Light is measured** from the real lights (§3) and it matters twice: how far the dead see you, and whether the spot you stand in is a hiding place. |
| **The player has no light of their own to manage.** | — | **The torch** (§2): it shows you the dark and shows you to the dead. Switching it off is a decision. |
| **Ambush from hiding**: a passer-by can be killed in one blow from an alcove. | — | **Not built.** It would sit naturally on the hiding rules (a strike from a hiding place at a dead thing that has just passed), but the save audit says one-swing kills are already too easy; the owner's call. |

## 2. The torch

Item **015 Torch** (`is_tool, is_torch`) and item **021 Battery** (`is_tool, is_battery`). Both were in the loot pools already and did nothing.

- **In hand + the use key** (Q / right-click Use / a double-click / the touch button, which reads **LIGHT**) switches it on and off. The first use of a
  torch that is not in hand takes it in hand and lights it. The attack key still attacks.
- **Lit, it is a real light**: a `PointLight2D` on the player with a beam cookie (`FloorLighting.torch_texture`), pointing the way they face, about
  243 px long. It lights the wall, the floor, furniture and whatever stands in it like every other light — so at night it is what shows you a dead
  thing before you walk into it. Strength by run: 0.5 / 1.0 / 1.55 (additive: barely needed by day).
- **The pose is the gun's aiming pose** (`gun_idle` / `gun_walk` / `gun_run`) while it is lit — the owner's stand-in until there is torch art. No torch
  is drawn in the hands.
- **It runs a battery down**: `ItemInstance.charge`, seconds of light. A fresh battery is `WorldState.TORCH_FULL` **180 s**; a found torch holds half
  (`TORCH_FOUND`). It only drains while lit. Under 15 % the beam stutters; at 0 it dies (*"The torch dies. It needs a battery."*).
- **A Battery refills it**: use the battery, or drag it onto the torch in the pack ring (or the other way round) — the ring says LOAD. Switching on a
  dead torch with a battery in the pack swaps it in and lights it in one press. A battery is never spent on a torch that is still over 90 % full.
- **It goes out** when it is no longer the thing in hand (put away, dropped, sold), when you hide (nobody hides with a light on), and on death. It
  cannot be lit from a hiding place.
- The in-hand vial is the battery (draining as it burns); the tooltip reads `Battery 62%`; the codex explains both items. The charge is saved with the
  item, so a dropped torch, a corpse's torch and a loaded game keep what was left (a save from before this round gets a found torch's charge).

## 3. How lit is a spot (`scripts/light_sense.gd`)

`LightSense.level_at(point, scene)` = the scene's ambient (the luminance of its `WorldGrade`: about 0.95 by morning, 0.42 by afternoon, 0.07 at night,
dimmer with depth) **plus every real light whose cookie covers the point**, each as energy x its colour x the cookie's own texel there — so a
sconce's cone, a slanting window shaft and a torch's beam are measured as they are drawn, not as circles. A light that is off, hidden, or a tiny marker
(a scavenge star's glint) adds nothing. `DARK` = 0.16, `LIT` = 0.40. Nothing is "dark" before night, bar a very deep floor.

The light **on the player** leaves out their own lights (`Stealth.light_now` / `light_on`): their aura and their beam are how *they* see.

## 4. The dead see by the light on you (`Stealth.sight_scale`)

The dead's sight radius (standard 100 px, big 130 ± 45) is multiplied by:

| Where you are | Sight |
|---|---|
| plainly lit — any morning, any afternoon, under a working lamp, by a fire, in a window's pool | **x 1.0** (exactly as before) |
| in the dark, torch off, standing | **x 0.6** |
| in the dark, torch off, crouched | **x 0.45** |
| in the dark with a **lit torch** | **x 1.5** — a light in the dark is seen from further than a person in daylight |

Smooth between dark and lit. A source-less alert (*"it knows"*, 2000 px) is not scaled, and noise is unchanged: a walking step still carries 120 px,
further than a dark sight, so the dark helps a player who is also quiet.

## 5. Darkness is a hiding place — inside a DARK ZONE (`scripts/dark_spot.gd`, `scripts/dark_zones.gd`)

**Redesigned in round 52e (2026-12-06; BUILT v1, every number a first guess, the LOOK seen in engine captures only).** The owner: *"During a night run, there's a lot of dark so the hide
cue is mostly always showing. This should change. Instead of how it is now, factor in dark zones. Areas near back walls that are true dark, that a player can move into and actually
disappear from sight. Even if there isn't much light, a dark zone should still be so black that it is still very recognisable. That way the player will have a clear context on when dark
is a hiding factor. This matches This War of Mine where the player can stand back and hide in a dark passage or doorway"* — and, on the first picture of it (a full-height black column
with banded sides): *"This is the right step but can we soften the edges so it doesn't feel like a straight up rectangle of shadow."*

**What it was** (round 49t): the prompt showed wherever the light on the player was at or under `DARK` and hiding was on their mind (crouched, or one of the dead up and near) — on a
night run, nearly everywhere. **What it is:** a night floor is dark from end to end, so "the dark" cannot be one place. A **dark zone** is one of a few stretches of a floor's or a flat's
wall where the lights really are out, drawn as a **pool of black** (below); the dark is a hiding place **only inside one**.

Every player carries a `DarkSpot`. Inside a zone's core, with the light on them at or under `DARK` and their torch off: **`Darkness   [E] Hide`** over the head, one press, and from then
on **every rule of a hiding place** (`STEALTH_SPACES.md` §4): too close when you commit and it has you; a chaser further off shambles past, *through* where you stand, and looks about on
the far side; a searcher that lingers within 70 px finds you; a hit throws you out; one more press brings you out. The rules of its own:

- **Only in a zone.** Outside one — crouched, with a dead thing up and near, in the pitch dark of a night corridor — it offers **nothing** (`tests/dark_zone_test.tscn` holds the
  owner's complaint as a regression). Inside, it is offered standing, with nobody about. `DarkSpot.SLACK` (6 px) lets someone already inside stay inside a little past the core's edge,
  so the cue does not flicker at the border. **Running through a zone offers nothing** (a run is not a stop).
- **Light ends it, and light clears a zone.** A lamp that stutters back on, a fire, a torch that is not yours: `BREAK_LEVEL` 0.30 of light on you for `BREAK_TIME` 0.35 s and you are out
  (*"The light's on me."*; a lightning flash is shorter and does not). A REAL light on the zone itself — measured at its centre, everything but the player's own aura (that is how *they*
  see) — lightens it from `DISPEL_FROM` 0.35 to `DISPEL_TO` 0.90, and a zone cleared past half is no zone to stand in; the picture lightens with it, so what you see and what the rules say
  agree. A torch counts: lit, you are not in the dark, and its beam on a zone clears it.
- **The dead see what you see.** `LightSense.level_at` takes the zone's own darkening out of what it reads (up to `DARKEN` 0.30, by the same shape the picture is built from), so a player
  in a zone is in darker dark for `Stealth.sight_scale` and the hide checks than in the night round it.

It answers `[interact]` **last**: a door, a body, a drop, a wardrobe — anything else that would answer the press — takes it (and the dark's prompt is not shown for a press that would
open the door). Beside a real hiding place the prompt is the piece's, not the dark's. While you hide in the dark your own pool of light is **not** raised (it is for the other hiding places).

**Round 77 (owner: *"I don't like how the darkness appears out of nowhere when you get close"*): what is DRAWN no longer depends on the camera.** A zone that was planned is on the floor from the first look and stays, whatever comes into view; it only clears where light really falls on it
(`_lit` / `dispel`, eased over `FADE` 0.9 s). What the view decides is whether the zone is planned at all, and whether hiding in it is OFFERED (`dark_spot.offered_to` asks `light_in_view()`). Round the core lies a wide faint penumbra (`GATHER` 96 px at `GATHER_ALPHA` 0.42), so it is walked into, not met.
Where the paragraphs below say the view takes the zones away, read "takes the offer away".

**Two rules on top (owner, round 52e: *"If there is a true light source within view then a darkness zone must not be available. Obviously darkness zones should only factor into Run 3 at night also."*).**

1. **Night run only.** `DarkZones.possible(run, ambient_dark)` is the rule that decides whether a floor or a flat gets zones at all: it is the NIGHT run (`NIGHT_RUN` 3) **and** the scene's own ambient leaves a true
   dark (`ambient_ok`). The run is a rule of its own, not left to the ambient — an afternoon the owner darkens would still hold none. Everything that *reads* a zone asks `active()` too (`left_of`, which the
   picture, the dead's sight and the cue all go through; `darkening_at`; `zone_under`; the first look at the screen), so in the morning or the afternoon nothing is planned, drawn, measured or offered, whatever a
   test or a tool lays by hand.
2. **A true light in view, and the zones go.** A *true light* (`DarkZones.is_true_light`) is a `PointLight2D` that is lit and visible, whose pool reaches at least `LightSense.MIN_REACH` 26 px, and that gives at least
   `LightSense.DARK` 0.16 (energy x luminance) **at the energy it was made with** (`DESIGN_META`: a failing tube that is blinking off this instant is still a lamp, and so is a flat's lamp whose wiring cuts it out
   for a moment — `CUTOUT_META`; a light that is simply switched off is not). So: a wall lamp, a lit lava lamp, a fire (a flat's flames and a corridor's are lit the moment they are built, so the plan can see them),
   the Seam, a lit torch. **Not:** the player's own aura (how *they* see); moonlight through glass — a window's pool, its beam, the lobby's spill (`WINDOW_META`; dial `WINDOWS_COUNT`, false: the night's ambient *is*
   the moonlight, and counted it would take the zones out of every flat — **0 of 12** sampled flats kept one with windows counted, and 12 of 29 corridor floors instead of 13); a glint or an exit sign (reach under 26 px).
   *In view* is the x range the camera shows (a corridor's half-view is 170.7 px, a flat's 142.2; the camera hangs `CAM_OFFSET_X` 6 px right of the player and stops at the floor's limits) plus `VIEW_MARGIN` 16 px,
   read by where the light's **source** stands — not its pool (a light off the screen whose pool reaches a zone still *clears* it, above).
   **Planned:** a zone is kept only where its core is seen, from every spot the camera can take, with no true light on the screen (`view_span` / `view_clear`); the planner slides one to the nearest clear place
   (a corridor's sconce anchors; any 8 px of a flat) or drops it. **Live:** a lamp that comes onto the screen (a fire takes hold, a torch is lit, the Seam flies in) takes the zones away — `avail` fades 1 → 0 over `FADE`
   0.5 s, and back when it leaves; the first look at a floor snaps, so a zone is never faded in or out on arrival. The picture, the dead's sight and the cue all read `left_of(i) = (1 − dispel) x avail`: when the
   picture is gone there is nothing to hide in.

**What the two rules cost** (seed 20261020, round 52e; a probe, since removed, counted zones with and without the screen rule): of 29 night corridor floors, 27 would hold a zone without it and **13** do with it
(40 zones → 13); of 12 sampled night flats, 12 → **8** (19 zones → 9). A morning or an afternoon floor holds **none**. **Night Eyes** (the game offers an upgrade only once: one at most) lifts the night's ambient from
0.03-0.04 to 0.085-0.105 and thins the zones a little (12 corridor floors keep one, not 13) — it does not remove them; it would take about two (0.14+, over `LEVEL_MAX`), which the game does not allow, so the test
gives a player two to reach the guard.

**Where zones are** (`DarkZones.plan`, pure: tests feed it synthetic light, the scene feeds it the real one). A stretch is *true dark* where the measured light (`LightSense`, the lamps
counted as on, the player's own lights skipped) is at or under `LEVEL_MAX` 0.13 — under `DARK`'s 0.16, so a zone is not merely "dim". A dark stretch needs `CORE_MIN` 40 px of core plus
`MARGIN` 24 px of dark either side, 88 px (measured on 18 night flats: stretches of 88-250 px, every flat has one; on 27 night corridors every floor has a stretch of 88 px or more, most of
them 150-700). One zone per stretch, centred — in a corridor on the **wall sconce** nearest the stretch's middle (a dead lamp, which hangs midway between two doors) — a core of at most
`CORRIDOR_CORE_MAX` 72 px (a pocket of wall between two doors) or, in a flat, `CORE_MAX` 132 px. At most `COUNT_MAX` 2 a floor or a flat, centres at least `GAP` 260 px apart, picked by a
seeded shuffle (`master_seed | darkzones | kind | run`), so a floor and its stair-pan backdrop agree and nothing is saved. A flat's front door and 40 px either side of it are never in a
zone; a doorway between two rooms may be (a dark passage or doorway is what the owner pointed at). Planned when the lights are built (`FloorLighting.setup` for a corridor — never
the title hall's `classic` lamps; `room._add_dark_zones` for a flat, live or a balcony backdrop), and **again for a flat once its fire has been spawned** (`room._spawn_apartment_fire` →
`DarkZones.replan`: a fire is a true light the first plan could not see). **Night run only** (rule 2, above); and where even the ambient is above `LEVEL_MAX` nothing is planned either.

**What it looks like: a soft pool, not a slab.** One function, `DarkZones.shape_at`, is the pool's shape, and the picture and the light a zone takes out are both read from it. **A plateau**
across the core from head height (`PLATEAU_UP` 45 px over the lane) down to the floor — full black, `CORE_ALPHA` 0.92 — from which the shade falls away smoothly (a smoothstep of an
ellipse's distance) **sideways** over `EDGE` 36 px at the floor (`FLARE` 0.6 of that at head height, so a side leans in as it rises) and **up the wall** to nothing at the top of the band,
with a rounded top. No band, no straight side, no corner. The picture is one RGBA image per zone, `TEXEL` 2 px to a texel, drawn smooth (linear filtering) at `z_index` 2 — **above the
actors**, so a body that steps in is swallowed — with an unshaded material, so no lamp and no aura lifts it. The test reads every texel back against the shape.

**Measured (round 52e, engine captures under xvfb).** On a clean floor the core reads x 0.11-0.13 of the same picture without the zone (2.4-3.3 of 255 against 10-33 round it).
**On a fire floor the HUD's smoke-fog veil lifts every black to about 9 of 255**, so a core reads about 10 there (with the HUD hidden it is pure black) — smoke is itself something the
player can see. Before the screen rule, 27 of 29 night corridor floors of seed 20261020 planned 1-2 zones and every one of 12 night flats did (after it: above).

## 6. A behaviour change to know about: the night is darker round the player

The player's own aura was 0.62 over a 269 px radius at night — it lit the whole screen round them, so "near-black night" was not true anywhere the
player stood and a torch would have had nothing to do. **At night it is now 0.36 over 160 px** (`WorldState.player_aura_energy` / `player_aura_scale`):
you see your own footing and what is about to touch you; the torch, the lamps that still work, fire and the windows show the rest. Morning and afternoon
are unchanged. Night Eyes still widens it. **If the night is now too dark to play without a torch, those two numbers are the dial** — and a torch is
ordinary loot, not a guaranteed find; guaranteeing the night character one (beside 3001, like the backpack) is a decision I have not made.

## 7. Dials

| Dial | Now | In |
|---|---|---|
| a fresh battery / what a found torch holds / the stutter / when a battery may be swapped in | 180 s / 50 % / under 15 % / under 90 % | `WorldState.TORCH_FULL`, `TORCH_FOUND`, `TORCH_LOW`, `TORCH_SWAP_BELOW` |
| the beam's strength by run / its reach | 0.5 / 1.0 / 1.55 · 0.95 x 256 px | `Player.TORCH_ENERGY_BY_RUN`, `TORCH_SCALE` |
| dark / lit | 0.16 / 0.40 | `LightSense.DARK`, `LIT` |
| the dead's sight in the dark: standing / crouched / at a lit torch | x 0.6 / x 0.45 / x 1.5 | `Stealth.DARK_SIGHT`, `DARK_SIGHT_CROUCHED`, `TORCH_SIGHT` |
| the light that ends a dark hide, and for how long | 0.30 for 0.35 s | `DarkSpot.BREAK_LEVEL`, `BREAK_TIME` |
| how near the dead must be for a doorway's quiet prompt to show without a crouch (the dark no longer asks) | 420 px | `Stealth.THREAT_RANGE` |
| the night aura | 0.36 over 160 px | `WorldState.player_aura_energy`, `player_aura_scale` |
| a dark zone: the light that is "true dark" / what it takes out of the measure / how black it is drawn | 0.13 / 0.30 / 0.92 | `DarkZones.LEVEL_MAX`, `DARKEN`, `CORE_ALPHA` |
| a zone's size: core (corridor / flat), smallest core, the edge's reach, the margin a stretch must hold | 72 / 132 px, 40 px, 36 px, 24 px | `CORRIDOR_CORE_MAX`, `CORE_MAX`, `CORE_MIN`, `EDGE`, `MARGIN` |
| a zone's shape: full black from this far above the lane / the head-height ramp as a share of the foot's | 45 px / 0.6 | `PLATEAU_UP`, `FLARE` |
| zones a floor or flat, and how far apart | 2, centres 260 px | `COUNT_MAX`, `GAP` |
| the run zones belong to (and nothing else) | 3, the night | `DarkZones.NIGHT_RUN` (`possible`, `active`) |
| a true light: its smallest reach / the least it must give at its design energy | 26 px / 0.16 | `LightSense.MIN_REACH`, `LightSense.DARK` (`DarkZones.is_true_light`) |
| a true light counts as "in view" this far past the screen's edge / the camera hangs this far right of the player | 16 px / 6 px | `DarkZones.VIEW_MARGIN`, `CAM_OFFSET_X` |
| how long zones take to go (or come back) when a true light enters (or leaves) the screen | 0.9 s (round 77; the picture answers only to light falling on the zone) | `DarkZones.FADE` |
| does moonlight through a window count as a true light | no (it would leave no flat a zone) | `DarkZones.WINDOWS_COUNT` |
| a real light starts to clear a zone / clears it (measured at its centre) | 0.35 / 0.90 | `DISPEL_FROM`, `DISPEL_TO` |
| how far past its core a zone still counts for someone already in it | 6 px | `DarkSpot.SLACK` |

## 8. Tests, and what is NOT known

`tests/dark_zone_test.tscn` (the 101st suite; `-- --only=plan,measure,shape,view,lights,run,gate,fires,scene,cue,flat`; round 52e) and `tests/torch_test.tscn` (the 85th suite; `-- --only=item,sense,torch,sight,dark`): the two items (flags, a found torch's charge, the save and an old
save, the pair rule, loading: spent only when it goes in, the hand keeps the torch when the indices shift, the tooltip, the hand's verb, the codex);
LightSense (ambient, a lamp's pool, off / hidden / marker lights, `skip`, a beam measured ahead and not behind and turned with its node); the torch in a
real night corridor (one use lights it, a real light at the night's strength, turning with the player, the gun pose, the battery draining in real time
and only while lit, off, putting it away, dying, a dead torch, the one-press swap, a battery used by itself, hiding puts it out); sight (the rule as a
pure function; a morning corridor untouched; in the dark a dead thing 80 px off does not come, with a lamp over the player it does; a lit torch draws one
from 130 px); the dark as a hiding place, in a zone laid by hand (none by day or under a lamp; nothing outside the zone, standing, crouched or with the dead near; offered
inside; not with the torch lit; one press in and out; a dead thing walking through; too close; light ending it; a flash not ending it; answering last; a wardrobe
winning).

`dark_zone_test` (208 checks): **the planner** (a zone only where the light is out and only on a night run — `possible` as a pure rule: no other run, whatever the ambient, and not on a night Night Eyes has lifted; a stretch too short for a core and its margins gets none, one just long enough
gets one; the count, the gap, the seed, the sconce anchor, the sort order, the spans it must not cover); **the measure** (a core takes `DARKEN` out of what is read, the edge fades in
between, nothing past it or above and below the band, a cleared zone takes nothing out and is no zone to stand in); **the shape** (a plateau, smooth and monotone sideways and up the wall,
no step like a band's, a faded rounded top, a flared foot, the picture read back texel by texel against the shape); **the scenes** (no zone on a morning or an afternoon floor, a real night
floor's zones are inside the corridor's span and really dark at their centre, the title hall has none, the picture is above the actors, unshaded, drawn smooth); **the cue** (the owner's
complaint as a regression, the prompt in a zone, the player's own light not clearing it, a run through it, the border, the torch, a door taking the press, one press in and out, a lamp
clearing it and the picture following, a lamp coming on over a hidden player, a re-plan never reading its own darkening, the player's own aura — even a very bright one — never clearing a zone, a light OFF the screen whose pool still
reaches a zone clearing it and the picture following); **the two rules** (`view` / `lights` / `run` / `gate` / `fires`: what a true light is, lamp by lamp — a failing tube and a cutting-out flat lamp yes, a switched-off one,
the aura, a window, a glint and an exit sign no; the view's maths against the real camera at mid-floor and pinned at either end; no zone planned under a true light's eye; every reader inert on another run; a lamp
that comes onto the screen takes the zones away over `FADE` and does not bring them back until it leaves; a burning flat's and a burning corridor's flames are lit, so counted; a light freed while the list of lights is
still kept is skipped, never asked about); **six real night flats** (zones, none over the front door, inside the room's wall and floor, and the second rule at work on them). It can fail: 105 single-line mutations of the round's source files (83 of `dark_zones.gd`, the rest of `room.gd`, `floor_lighting.gd`, `dark_spot.gd`, `apartment_lights.gd`, `light_sense.gd` and five more) were each run to their first failing check (round 52e): **101 are caught by a named check; 4 are equivalent mutants** — three early-outs in front of `left_of`'s own run guard (`darkening_at`, `zone_under`, `_ready`'s starting `avail`; the mutation that takes all three away is caught) and the build asking only about the ambient (the morning's and the afternoon's ambient is too bright at every depth, so only a changed dial could tell it from the run rule; `possible()`, which holds the rule, is tested directly).

**Not known / not built:**

- How any of it **looks** on a real monitor: the beam's shape and strength, the darker night, the aiming pose with no torch drawn.
- Whether the night is now **too hard without a torch** (no bot sweep on this tree; the bot does not use a torch or hide).
- **Ambush from hiding** (the This War of Mine backstab): not built.
- **Dark zones, round 52e:** the LOOK is judged from xvfb frames only (a real monitor may want `CORE_ALPHA`, `EDGE` or `PLATEAU_UP` moved); **zones are planned when the lights are built** (a flat again once its fire is spawned), so a light
  that comes later and stays off the screen (a fire that spreads in beyond it) can still light a planned zone — only a strong one (0.35 of light at its centre or more) clears it, a weaker one leaves the picture black over a
  place that is a little lighter than it was; **the Night Eyes upgrade lifts the ambient** (its one allowed point adds 0.10 to the night's base brightness, `WorldState.ambient_color`): zones are only planned where the measured light is at or under
  `LEVEL_MAX`, so it thins them a little (12 corridor floors keep one, not 13) and does not remove them (a consequence of reading the ambient as the player has it: the owner's call whether that is right);
  **the screen rule reads where a light's SOURCE stands** (with a 16 px margin), not its pool, and does not count moonlight (a dial, above) — both are judgement calls the owner may want the other way; the dead and the bodies standing in a zone are swallowed by the picture like the player (z 2 over the actors), so the player cannot see them in there either; on a fire floor
  the smoke veil lifts the black (above); the baked story flats (breach, burnt, the dead's) were not sampled by the flat test, which takes six procedurally seeded night flats.
- **Light on the dead**: a dead thing standing in darkness is as easy for the *player's swing* to hit as ever; light changes what the dead see, not what
  the player can do.
- **The dead do not react to the beam itself** (a torch shone on one does nothing special); the beam only makes the *holder* easier to see. The one
  exception is the Seam, which the beam burns (section 9, round 50u).
- Survivors, residents and the merchant ignore light altogether.
- No torch art in the hands; the click is the existing switch sound.
- The flat-follower and breach-entrant rules are unchanged, so a follower that walks into a dark flat locked on to you still knows where you are until
  you hide.

## 9. The Seam as a light source, and the torch as its weapon (BUILT v1, round 50u; every number a first guess, the LOOK seen in engine captures only)

The owner (2026-12-05), of the Seam (the new flyer; art `tools/art/creatures_seam.py`): in a dark hallway or room it "would potentially be the only light
source, and could affect a player using stealth in the dark"; "we could actually use the flashlight as a weapon against the Seam. Shining a light on it
could be a very damaging move, more than just a normal melee or gun shot"; and, of its death, "maybe explodes on death which gives the player an additional
hazard to watch for". Scope, the owner's answer: everything, the torch damage included. Code: `scripts/enemy_zombie_flyer.gd`, `scripts/seam_slash.gd`
(+ `scenes/seam_slash.tscn`), `LightSense.cookie_at`, `Player.torch_beam()` / `torch_burn()`, `SettingsManager.reduce_flashing`; suite `tests/seam_test.tscn`.

**1. Its light.** A `PointLight2D` ("SeamLight", the round cookie every lamp, fire and window fill uses) sits on the drawn body. `LightSense` / `Stealth` count it
like any lamp, with no change to `Stealth` (`LightSense` gained `cookie_at`, a light's SHAPE without its energy: `contribution` is the same product, built
from it). Closed: energy 0.35 over ~90 px. Shrieking: 1.2 over ~170 px, swelling and settling over 0.7 s each way (a step of the light is never more than 0.35
of `LightSense` level between two 0.05 s samples). Its colour goes once round ice -> lilac -> mint in 2.4 s (`SeamSlash.LIGHT_LAP`, one cycle for the Seam
and its slash), each Seam on its own phase; the biggest change in 120 steps of it is 0.03. The sprite is UNSHADED (`CanvasItemMaterial` `light_mode = 1`, set
in the scene): it is the light, so the night's grade does not dim it, and `CorpseSprite` lays its mark with the same material. A dead Seam is not a light,
except for the burst of its death (+1.3 energy fading over 0.8 s, reach x1.25 at the peak).

Measured (`seam_test`, a night corridor with its lights out, `Stealth.light_on` 0.04 = in the dark): a closed Seam 46 px from the player lifts it to 0.14;
shrieking it is at least `LightSense.LIT` (no longer in the dark) and the dead's sight is back to x1.00 (section 4). Alone in a night probe: closed 0.23 at
40 px and 0.07 at 150 px (the night's own level: it does not reach that far); shrieking 0.83 at 40 px and 0.19 at 150 px.

**2. The torch is its weapon.** While the lit beam's own cookie covers the Seam's body (`LightSense.cookie_at(beam, body) >= BEAM_MIN` 0.12: the cone's SHAPE,
not its strength, so it works by day, when the beam is hardly a light at all - 0.19 at 110 px in the morning) it takes `BEAM_DAMAGE` 2 every `BEAM_TICK`
0.45 s (a normal blow is 1) with a flinch each time (the Hit strip), its dive is broken, and none starts while the beam is on it. The battery runs
`TORCH_DRAIN_X` 3 times as fast for as long as the beam is on it (measured: 2.8 s of charge for one real second, 1.0 s with it off). The Seam has 40 % of a
standard's health, 1-3 hp across the building, so the beam kills it in one or two ticks (0.45-0.9 s). Nothing happens behind the holder, with the holder facing
away, beyond the beam's reach, with the Seam hanging far above the cone, or with the torch out or flat. The geometry has one gap worth knowing: the cone is
narrow at the lens, so a Seam at its usual height rides above the beam when it is closer than about 55 px - the beam works from arm's length outwards (an
estimate from the cone's geometry; not measured by a test).

**3. Its death.** It does not fall. It splits and goes up in light where it hung (the Death strip, in the air), the burst lights the bay, and 0.25 s later the
rift is left TORN OPEN as a SLASH of light (`seam_slash.gd`): it tears open (0.4 s), stands crackling (4.5 s), then thins and breaks up (1.2 s, the tell that it
is nearly gone) - 6.1 s in all - 39 px long and 5.7 px wide standing, its own light (0.8 over ~110 px, the same colours). Every length, width and frame count it
uses is READ from `data/seam_slash.json`, written by `tools/art/creatures.py` with the strips, so what is drawn and what hurts are the same figures
(`seam_test` measures the strips against them). It burns on the fire's own terms (`WorldState.FIRE_BURN_INTERVAL` 2.2 s of standing in it without a break, half
a health stage a tick via `Player.receive_burn`; walking across it costs nothing, a sprint takes none, a roll lands nothing, a crouched player passes under
one that hangs high), only INSIDE what is drawn (the slash's width plus half its glow plus the player's half-width), and the hurt shrinks with the Fade strip (its
last two frames hurt nothing). Left standing in it for its whole life a player pays about one health stage. What lies on the floor afterwards is a scorch and
a hairline of dim light (`Dead_Dead`), recorded as the `"flyer"` kind and laid again on re-entry at the size and the row it lay (a live body and a laid one
agree to within half a pixel, `seam_test`).

**4. Reduce flashing** (`SettingsManager.reduce_flashing`; "Reduce flashing lights" in the options; saved with them and kept by "reset to defaults", since it
is an accessibility need, not a preference): the Seam's colours go round 2.5x slower (a lap takes 6 s), its slash's standing crackle runs at half speed, and
the burst of its death is capped at 0.6x (1.13 against 1.65 at the peak: still a light). Tearing open, thinning and the slash's lifetime do not change. The
light the Seam throws on the world only ever ramps; what crackles frame to frame is the small drawing itself, at the animation's own rate (Idle 6 fps, Walk
9 fps x the surge, up to ~16). Round 53f measured what it changes on screen against the WCAG 2.3.1 flash guideline (`docs/FLASHING.md`): the Seam sits AT the limit - 3 flashes in a second - with the option off or on, and the option halves the burst's one-frame jump; the fuse box reads the option too (round 53d, `docs/MAINTENANCE_ELEVATOR.md`).

**5. No cause.** Nothing the player reads (codex line, tooltip, journal) says what the Seam is or why light hurts it (context rule 4); the enemies are "the
things".

**Seen** (engine captures under xvfb, `tools/scene_capture.tscn`, seed 7, floor 12 at night with `lightsout`; the two new capture steps are `chaser:<dx>:clear:flyer` and `torch:<on|off>`):
a Seam coming into a dark bay lights only its own neighbourhood while it is closed (the corridor stays dark enough for the "Darkness [E] Hide" prompt to stay on offer) and plainly
lights the walls, doors and posters of the whole bay while it shrieks, tinted by whichever of its colours it is at (the prompt goes); with the torch on and the Seam 140 px off, it was
burned at about half a second - its first tick; a floor-12 Seam has 1-2 hp by the formula - and went up in a white burst, its drop split into two dark wedges with bolts between them, a thin colour-fringed crack of light stood
where it had hung for about six seconds (tinting the wall green, then lilac, as its hue went round) and broke up at the end, and a flat violet scorch with a few glints lay on the floor
under it. Not seen: a real monitor, any sound, the reduce-flashing variant, a Seam at the other hover heights in play.

**Not known / not built:** how any of it LOOKS on a real monitor; (its shriek, burst and slash have recordings of their own since round 60;) no drawn "closing against the light" pose (the flinch is the Hit strip); the Seam itself is not fooled by a hide (it hunts by the
same sight and noise rules as the rest: the proposal's first guess, kept); whether the beam is too strong or too weak against a real Seam in play.
