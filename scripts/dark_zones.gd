class_name DarkZones
extends Node2D

## DARK ZONES (owner 2026-12-06: "During a night run, there's a lot of dark so the hide cue is mostly always showing. This should change. Instead of how it is now, factor in dark zones.
## Areas near back walls that are true dark, that a player can move into and actually disappear from sight. Even if there isn't much light, a dark zone should still be so black that it is
## still very recognisable. That way the player will have a clear context on when dark is a hiding factor. This matches This War of Mine where the player can stand back and hide in a dark
## passage or doorway"; docs/TORCH_AND_DARK.md).
##
## A night corridor is dark from end to end, so "the dark" cannot be one place. A DARK ZONE is: a few stretches of a floor's or a flat's back wall where the lights really are out (the same
## measure the rest of the game uses, `LightSense`, with the lamps as they are meant to be), laid ONCE when the lights are built and kept. Each is drawn as a POOL of black over the wall and the
## floor in front of it — full black where the player stands, falling away smoothly to the sides, flared at its foot and fading out up the wall to a rounded top (round 52e, owner: "soften the
## edges so it doesn't feel like a straight up rectangle of shadow"; it was a full-height slab with banded sides) — on top of everything that stands there (so a body that steps in is swallowed),
## blacker than the night round it, which is the whole point: you can see where hiding is. Inside one, and only inside one, the player is offered `Darkness  [E] Hide` (dark_spot.gd). A real
## light on a zone — a lamp coming back, a fire, a torch beam, the Seam — lightens it and ends the hiding, because the picture and the rules read the same lights. ONE function,
## `shape_at`, is the pool's shape: the picture is built from it and the light a zone takes out (`darkening_at`) is read from it, so what you see and what the dead see agree.
##
## TWO RULES MORE (owner 2026-12-06, after the first build). "Obviously darkness zones should only factor into Run 3 at night": a zone is planned, drawn, measured and offered in the third run and in
## no other (`active`). "If there is a true light source within view then a darkness zone must not be available": a zone is only available while no TRUE LIGHT SOURCE (`is_true_light`: a lamp, a fire,
## the torch, the Seam - not the player's own aura, not a glint, not moonlight through a window) stands inside what the camera shows. It is enforced twice, by ONE predicate: when the zones are laid
## (a place whose view, with the player standing in it, holds a lit lamp is no place for a zone: `plan` slides it along its dark stretch to where the view is clear, or drops it) and while it is played
## (the picture, the shade the dead's sight reads and the offered cue all fade out over `FADE` seconds when one comes into view - a torch lit, a fire, the Seam - and back when it leaves).
##
## ROUND 77 (owner: "I don't like how the darkness appears out of nowhere when you get close... not make it just pop in with proximity") - A DARK PLACE IS DARK FROM WHEREVER YOU SEE IT. The second rule
## used to be read off the camera while it was played, so a lamp at the far edge of the screen kept a zone away and the black faded in as the player walked up and the lamp scrolled off. Now the view is
## only asked when the zones are LAID (they still never lie where a fitted lamp is in sight of somebody standing in them), and when the cue is OFFERED (`light_in_view`: nobody hides with a fire or a torch
## in view). The picture answers to one thing only: light that really falls on it (`dispel`), eased, so it thins as a torch or a fire comes to it and never switches. This overrides "enforced twice" above.
## And the dark GATHERS: a wide, light shade lies round every pool (`GATHER`), so it is seen coming on from the next door along instead of standing on the wall like a slab.
##
## Pure planning (`plan`) is separate from the scene (`build_*`), so tests feed it synthetic light and the scene feeds it the real one. Nothing is saved: a zone is a function of the seed, the
## floor, the run and the lamps (which are themselves seeded), so a stair pan's backdrop and the floor it becomes agree.

const NODE_NAME := "DarkZones"
const GROUP := "dark_zones"

# WHERE: a stretch is true dark where the measured light is at or under LEVEL_MAX (the lamps counted as ON; LightSense.DARK, "in the dark" for the dead's sight, is 0.16), at least CORE_MIN + two
# MARGINs long (measured on 18 night flats: stretches of 88-250 px, every flat has one; on 27 night corridors every floor has a stretch of 88 px or more, most of them 150-700); one zone per
# stretch, centred, CORE_MAX wide at most.
# WHEN follows from it: where even the scene's own ambient is above LEVEL_MAX no place can be true dark (a morning or an afternoon floor, deep ones too: the afternoon's darkest is 0.14), so nothing is planned.
# Only the night run is dark enough (0.02-0.04 by depth) - until the Night Eyes upgrade lifts it past LEVEL_MAX: the player who bought sight in the dark has no dark to hide in.
const LEVEL_MAX := 0.13
const SCAN_STEP := 8.0
const CORE_MIN := 40.0
const CORE_MAX := 132.0                     # a flat's
const CORRIDOR_CORE_MAX := 72.0             # a corridor's: a pocket on the wall between two doors (they are 126-133 px apart, each hole 92 wide: the pillar between is ~35)
const EDGE := 36.0                          # how far the shade reaches each side of the core, at the floor: a smooth ramp, no bands
const MARGIN := 24.0                        # ...and how much of that reach a dark stretch must hold for the planner: the rest is the soft tail of the pool, over light that is only dim (the shade is a quarter there, and falling)
const GAP := 260.0                          # two zones' centres are at least this far apart
const COUNT_MAX := 2                        # per corridor floor / per flat
const CORRIDOR_SPAN := Vector2(265.0, 1105.0)     # clear of both stairwells (the spawner's own span)
const CORRIDOR_BAND := Vector2(243.0, 435.0)      # the corridor's floor-to-ceiling band (docs/Y_PLANES.md)
const CORRIDOR_PROBE_Y := 386.0                   # where the light is read: the player's origin on the corridor lane
const FLAT_BAND := Vector2(224.0, 368.0)          # the modules' own wall and floor (module_walls.TOP .. room_shell.MODULE_BOTTOM), not the shell's cut slab
const FLAT_PROBE_Y := 320.0                       # the player's origin on a flat's lane (feet 353)

# WHEN: the night run only (owner: "darkness zones should only factor into Run 3 at night"). In any other run nothing is planned, drawn, measured or offered - whatever a test or a tool lays by hand.
# `possible(run, ambient_dark)` is where the two rules about WHEN meet: the run, and `ambient_ok` - the night's own ambient, which the Night Eyes upgrade can lift out of the dark.
const NIGHT_RUN := 3

# A TRUE LIGHT SOURCE (owner: "If there is a true light source within view then a darkness zone must not be available"): a light that is ON, lights a patch of room (LightSense.MIN_REACH: not a sign's
# pinprick, not an item's glint) and could lift a spot out of the dark by itself (LightSense.DARK) at the energy it was MADE with - a failing tube that is blinking off this instant is still a lamp
# (`DESIGN_META`). Not the player's own aura (how they see), and not MOONLIGHT through glass: a window's pool and its beam (`WINDOW_META`) are the night's ambient, and the dark between two windows is
# exactly where a zone sits. `WINDOWS_COUNT` flips that - and with it every flat, whose rooms each hold a window, would lose its zones.
const DESIGN_META := "design_energy"        # set on a corridor lamp (floor_lighting.gd): the energy it burns at when it is not flickering
const WINDOW_META := "window_light"         # set on a window's pool and beam (floor_lighting.make_window_light, window_beam.gd) and on the lobby's outside spill
const CUTOUT_META := "cuts_out"             # set on a flat's lamp (apartment_lights.gd): its wiring cuts it out for a moment (its light is disabled, then comes back) - it is still a lamp while it is
const WINDOWS_COUNT := false
# WITHIN VIEW: a light's SOURCE inside what the camera shows, VIEW_MARGIN either side (a fixture that is half on the screen is on it). Only x decides: both cameras frame the whole floor-to-ceiling band.
const VIEW_MARGIN := 16.0
const CAM_OFFSET_X := 6.0                   # Player/Camera2D hangs this far right of the player (building_floors.tscn and room.tscn)
const FADE := 0.9                           # seconds a zone takes to thin away under a light, and to come back

# HOW DARK: inside the core the light measured on a player is this much lower (LightSense.level_at), and the picture is this black.
const DARKEN := 0.30
const CORE_ALPHA := 0.92
const PLATEAU_UP := 45.0                    # the black is FULL from this far above the row the light is read on (the player's head and a little over) down to the floor; above that the pool fades out
const GATHER := 96.0                        # how far past the core the night thickens toward it ...
const GATHER_ALPHA := 0.42                  # ... and by how much, close to
const FLARE := 0.6                          # the ramp at the top of that plateau is this fraction of EDGE, growing to the full EDGE at the floor: the pool is wider at its foot than at head height
const TEXEL := 2.0                          # the picture is built this many world px to a texel and drawn smooth (a ramp of 36 px is 18 texels: no steps to see)
const Z := 2                                # above the actors (z 1) and the world's drops and corpses (z 0)

# LIGHT ON A ZONE lightens it: a real light (anything but the player's own aura) of DISPEL_FROM measured at its centre starts to, DISPEL_TO clears it.
const DISPEL_FROM := 0.35
const DISPEL_TO := 0.90
const SENSE_EVERY := 0.15

var zones: Array = []              # [{c0, c1}] the core spans, in this node's (the scene's) local x; the shade reaches up to EDGE past each side
var y_top: float = CORRIDOR_BAND.x
var y_bottom: float = CORRIDOR_BAND.y
var probe_y: float = CORRIDOR_PROBE_Y
var dispel: Array = []             # per zone, 0 (black) .. 1 (a light has cleared it)
var _drawn: Array = []             # the dispel the picture was last drawn at
var _img: Array = []               # per zone, the picture (black, the alpha is the shade), built by `_rebuild`
var _tex: Array = []               # ...as a texture
var _tex_x: Array = []             # ...and the local x of its left edge
var avail: float = 1.0             # 1 = the night run, 0 = any other: the zones are not there at all
var _drawn_avail: float = 1.0
var _lit: Array = []               # per zone, how much of it the light on it would clear: what `dispel` eases toward
var _primed: bool = false          # false until the first look at the light: it is taken as it is (a floor you arrive on shows its dark as it stands)
var _keep: Array = []              # per zone, how much of its picture the last `_draw` put on the screen (a draw call cannot be looked at: `drawn_strength` reads this)
var _sense_t: float = 0.0
var _plan_from: Dictionary = {}    # what to plan from ({span, exclusions, seed}); empty for a node whose zones were set by hand (a test)


# ----------------------------------------------------------------------------------------------------------------- planning (pure)

## Does this floor's own ambient make a true dark possible?
static func ambient_ok(floor_num: int) -> bool:
	return LightSense.lum(WorldState.ambient_color(floor_num)) <= LEVEL_MAX


## Is a zone possible at all: it is the NIGHT run (owner round 52e: "only factor into Run 3 at night") AND the scene's own ambient leaves a true dark (`ambient_dark`, from `ambient_ok`).
## The run is a rule of its own and not left to the ambient, which is a dial: were the afternoon ever darkened, its floors would still hold no zone.
static func possible(run: int, ambient_dark: bool) -> bool:
	return run == NIGHT_RUN and ambient_dark


static func _excluded(x: float, spans: Array) -> bool:
	for s in spans:
		if x >= float(s.x) and x <= float(s.y):
			return true
	return false


## The dark runs of [x_min, x_max]: where `probe.call(x)` is at or under LEVEL_MAX and x is outside every exclusion span, as [first, last] sample pairs SCAN_STEP apart.
static func dark_runs(x_min: float, x_max: float, probe: Callable, exclusions: Array = []) -> Array:
	var runs: Array = []
	var first := NAN
	var last := NAN
	var x: float = x_min
	while x <= x_max + 0.001:
		var dark: bool = not _excluded(x, exclusions) and float(probe.call(x)) <= LEVEL_MAX
		if dark:
			if is_nan(first):
				first = x
			last = x
		elif not is_nan(first):
			runs.append([first, last])
			first = NAN
		x += SCAN_STEP
	if not is_nan(first):
		runs.append([first, last])
	return runs


## The zones for one scene: [{c0, c1}] sorted left to right. Every run long enough for a core and a MARGIN either side is a candidate; a seeded shuffle picks up to `count_max` of them, each at least GAP
## from the last. A zone is centred on its run, or - when `anchors` are given (a corridor's wall sconces: the dark under a dead lamp, which hangs midway between two doors) - on the anchor
## nearest the run's middle that still lets the whole zone sit inside it. Deterministic in `seed_text`.
## `view` (see `view_span`) and `light_xs` (where the true light sources are) are the second rule: a centre whose view holds a light is passed over for the nearest one whose view is clear - another
## anchor, or, in a flat (no anchors: no wall pockets to prefer), any place along the run - and a run with no such place gives no zone. An empty `view` plans without it.
static func plan(x_min: float, x_max: float, probe: Callable, exclusions: Array, seed_text: String, anchors: Array = [], count_max: int = COUNT_MAX, core_max: float = CORE_MAX, view: Dictionary = {}, light_xs: Array = []) -> Array:
	var cands: Array = []
	for r in dark_runs(x_min, x_max, probe, exclusions):
		var first: float = float(r[0])
		var last: float = float(r[1])
		var span: float = last - first + SCAN_STEP
		var core: float = minf(span - 2.0 * MARGIN, core_max)
		if core < CORE_MIN:
			continue
		var mid: float = (first + last) * 0.5
		var lo: float = first + MARGIN + core * 0.5 - SCAN_STEP * 0.5
		var hi: float = last + SCAN_STEP * 0.5 - MARGIN - core * 0.5
		var options: Array = []                                    # the centres this run may put its zone on, in the order of preference
		for a in anchors:
			var ax: float = float(a)
			if ax >= lo and ax <= hi:
				options.append(ax)
		if options.is_empty():
			options.append(mid)
			if anchors.is_empty():
				var x: float = lo
				while x <= hi + 0.001:
					options.append(x)
					x += SCAN_STEP
		var centre := NAN
		var best: float = INF
		for o in options:
			var ox: float = float(o)
			if absf(ox - mid) < best and (view.is_empty() or view_clear(ox - core * 0.5, ox + core * 0.5, view, light_xs)):
				best = absf(ox - mid)
				centre = ox
		if is_nan(centre):
			continue                                                 # every place in this dark stretch is in sight of a lit lamp
		cands.append({"c0": centre - core * 0.5, "c1": centre + core * 0.5})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	for i in range(cands.size() - 1, 0, -1):          # a seeded shuffle
		var j: int = rng.randi_range(0, i)
		var t = cands[i]
		cands[i] = cands[j]
		cands[j] = t
	var out: Array = []
	for c in cands:
		if out.size() >= count_max:
			break
		var mid_c: float = (float(c["c0"]) + float(c["c1"])) * 0.5
		var far_enough := true
		for o in out:
			if absf(mid_c - (float(o["c0"]) + float(o["c1"])) * 0.5) < GAP:
				far_enough = false
				break
		if far_enough:
			out.append(c)
	out.sort_custom(func(a, b): return float(a["c0"]) < float(b["c0"]))
	return out


# ----------------------------------------------------------------------------------------------------------------- the rules (pure)

## Zones are for the night run (the third) only.
static func active() -> bool:
	return int(WorldState.current_run) == NIGHT_RUN


## The energy a light was made with: what a flickering lamp keeps in `DESIGN_META`, else what it burns at.
static func design_energy(l: PointLight2D) -> float:
	return float(l.get_meta(DESIGN_META, l.energy))


## Is this a TRUE LIGHT SOURCE (the constants above say what that is)?
static func is_true_light(l: Node) -> bool:
	var pl := l as PointLight2D
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree() or not pl.is_visible_in_tree():
		return false
	if not pl.enabled and not pl.has_meta(CUTOUT_META):               # (a switched-off light is not one; a lamp whose wiring is only cutting out this instant has its light disabled, and is still a lamp)
		return false
	if pl.name == "PlayerAura":
		return false
	if pl.has_meta(WINDOW_META) and not WINDOWS_COUNT:
		return false
	if LightSense.reach_of(pl) < LightSense.MIN_REACH:
		return false
	return design_energy(pl) * LightSense.lum(pl.color) >= LightSense.DARK


## Where (local x of `root`) every true light source under it stands.
static func true_light_xs(root: Node) -> Array:
	var xs: Array = []
	if root == null or not is_instance_valid(root):
		return xs
	var as_2d := root as Node2D
	for l in LightSense.lights(root):
		if is_instance_valid(l) and is_true_light(l):               # (the list of lights is kept 0.4 s: a light freed since is still in it, and may not be passed on)
			var g: Vector2 = (l as Node2D).global_position
			xs.append(as_2d.to_local(g).x if as_2d != null else g.x)
	return xs


## What the camera shows, as local x [left, right], while the player stands anywhere in [x0, x1]: the camera hangs `off` right of the player and is held between the floor's own limits, so at an
## end of the floor the view stops (`view` = {half, lo, hi, off}: half the screen's width in world px, the limits the camera is pinned between, its offset).
static func view_span(x0: float, x1: float, view: Dictionary) -> Vector2:
	var half: float = float(view["half"])
	var lo: float = float(view["lo"]) + half
	var hi: float = float(view["hi"]) - half
	var off: float = float(view.get("off", CAM_OFFSET_X))
	if hi < lo:                                                    # a floor narrower than the screen: the camera sits in the middle of it
		lo = 0.5 * (lo + hi)
		hi = lo
	return Vector2(clampf(x0 + off, lo, hi) - half, clampf(x1 + off, lo, hi) + half)


## Is a zone standing on [x0, x1] free of every true light in `light_xs` in the view it would be seen in?
static func view_clear(x0: float, x1: float, view: Dictionary, light_xs: Array) -> bool:
	var v: Vector2 = view_span(x0, x1, view)
	for lx in light_xs:
		if float(lx) >= v.x - VIEW_MARGIN and float(lx) <= v.y + VIEW_MARGIN:
			return false
	return true


# ----------------------------------------------------------------------------------------------------------------- building (the scene)

static func of(root: Node) -> DarkZones:
	if root == null or not is_instance_valid(root):
		return null
	return root.get_node_or_null(NODE_NAME) as DarkZones


## A corridor-shaped floor (floors 1-29, the hallway, the lobby): called once its lights are up (`FloorLighting.setup`).
static func build_corridor(root: Node, floor_num: int, anchors: Array = []) -> DarkZones:
	return _build(root, floor_num, CORRIDOR_SPAN, [], CORRIDOR_BAND, CORRIDOR_PROBE_Y, "corridor%d" % floor_num, anchors, CORRIDOR_CORE_MAX, corridor_view(root))


## A flat: `span` is its walkable x range, `exclusions` the spans a zone must not cover (the front door, the doorways between rooms), `view` what its camera shows (`view_span`; the room knows it).
static func build_flat(root: Node, floor_num: int, apartment_id: String, span: Vector2, exclusions: Array, view: Dictionary = {}) -> DarkZones:
	return _build(root, floor_num, span, exclusions, FLAT_BAND, FLAT_PROBE_Y, "flat" + apartment_id, [], CORE_MAX, view)


## What a corridor floor's camera shows (`view_span`): the same numbers `StairPan.apply_floor_camera` frames it with - the floor's own tilemap for the limits, the shared band for the zoom - worked out
## without a camera, so a stair pan's backdrop (which has none of its own) plans the very zones the floor it becomes will. {} for a scene with no floor under it (a test's bare node).
static func corridor_view(root: Node) -> Dictionary:
	if root == null or not is_instance_valid(root):
		return {}
	var tm := root.get_node_or_null("TileMapLayer") as TileMapLayer
	if tm == null or tm.tile_set == null:
		return {}
	var b: Rect2 = StairPan.floor_band(tm)
	if b.size.x <= 0.0 or b.size.y <= 0.0:
		return {}
	var vs := Vector2(1152.0, 648.0)
	var vp: Viewport = root.get_viewport() if root.is_inside_tree() else null
	if vp != null and vp.get_visible_rect().size.x > 1.0 and vp.get_visible_rect().size.y > 1.0:
		vs = vp.get_visible_rect().size
	var zoom: float = maxf(vs.y - StairPan.HUD_BAR_H, 1.0) / b.size.y
	var as_2d := root as Node2D
	var x0: float = b.position.x
	var x1: float = b.position.x + b.size.x
	if as_2d != null:
		x0 = as_2d.to_local(Vector2(x0, 0.0)).x
		x1 = as_2d.to_local(Vector2(x1, 0.0)).x
	return {"half": vs.x / zoom * 0.5, "lo": x0, "hi": x1, "off": CAM_OFFSET_X}


static func _build(root: Node, floor_num: int, span: Vector2, exclusions: Array, band: Vector2, probe_y: float, kind: String, anchors: Array, core_max: float, view: Dictionary = {}) -> DarkZones:
	if root == null or not is_instance_valid(root):
		return null
	var have := of(root)
	if have != null:
		return have
	if not possible(int(WorldState.current_run), ambient_ok(floor_num)):
		return null
	var n := DarkZones.new()
	n.name = NODE_NAME
	n.y_top = band.x
	n.y_bottom = band.y
	n.probe_y = probe_y
	n._plan_from = {"span": span, "exclusions": exclusions, "anchors": anchors, "core_max": core_max, "view": view,
		"seed": str(WorldState.master_seed) + "|darkzones|" + kind + "|" + str(WorldState.current_run)}
	root.add_child(n)                           # its _ready plans the zones (the lights are all up by then)
	return n


## Plan from the scene's real light (the lamps counted as on): called by _ready, and again by a test that has put the lights out.
func replan() -> void:
	var root: Node = get_parent()
	if root == null or _plan_from.is_empty() or not is_inside_tree():
		return
	zones = []                                  # plan from the light as it is: never from this node's own darkening (a re-plan would otherwise keep what it laid)
	LightSense.forget(root)
	var light_xs: Array = true_light_xs(root)
	var skip: Node = root.get_node_or_null("Player")
	var as_2d := root as Node2D
	var py: float = probe_y
	var probe := func(x: float) -> float:
		var p := Vector2(x, py)
		return LightSense.level_at(as_2d.to_global(p) if as_2d != null else p, root, skip)
	var span: Vector2 = _plan_from["span"]
	set_zones(plan(span.x, span.y, probe, _plan_from["exclusions"], String(_plan_from["seed"]), _plan_from["anchors"], COUNT_MAX, float(_plan_from["core_max"]), _plan_from.get("view", {}), light_xs))


## Lay these zones ([{c0, c1}], local x) — what a plan comes to, and what a test or a tool does to put one exactly where it wants it.
func set_zones(list: Array) -> void:
	zones = list
	dispel.resize(zones.size())
	dispel.fill(0.0)
	_drawn = dispel.duplicate()
	_lit = dispel.duplicate()
	avail = 1.0 if active() else 0.0
	_drawn_avail = avail
	_primed = false
	_rebuild()
	queue_redraw()


# ----------------------------------------------------------------------------------------------------------------- reading (the rules)

## The row the black is full down from: PLATEAU_UP above where the light is read (a player's origin on the lane), never above the top of the band.
func y_ref() -> float:
	return maxf(probe_y - PLATEAU_UP, y_top + 1.0)


## How far the shade reaches sideways from the core's edge at height y: the full EDGE at the floor, FLARE of it from the plateau's top up.
func ramp_at(y: float) -> float:
	var r: float = y_ref()
	return EDGE * lerpf(FLARE, 1.0, clampf((y - r) / maxf(y_bottom - r, 1.0), 0.0, 1.0))


## THE POOL'S SHAPE: how much of the shade a point wears, 1 (full black) .. 0 (none), for a zone whose core spans [c0, c1]. A plateau — across the core, from `y_ref` down to the floor — and from
## it the shade falls away smoothly (an ellipse's worth, smoothstep) both sideways (over `ramp_at` of that height) and up the wall (over the height from `y_ref` to the top of the band, so it
## is gone at the top). No band, no straight side, no corner: the rounded, flared pool the owner asked for. Nothing outside [c0 - EDGE, c1 + EDGE] wears any.
func shape_at(c0: float, c1: float, x: float, y: float) -> float:
	var dx: float = maxf(maxf(c0 - x, x - c1), 0.0) / ramp_at(y)
	var dy: float = maxf(y_ref() - y, 0.0) / maxf(y_ref() - y_top, 1.0)
	return 1.0 - smoothstep(0.0, 1.0, sqrt(dx * dx + dy * dy))


## How much of zone `i` is left: 1 untouched, 0 gone - a light on the zone has cleared some of it (`dispel`), a run that is not the night all of it (`avail`).
func left_of(i: int) -> float:
	if not active() or i < 0 or i >= zones.size():
		return 0.0
	return (1.0 - float(dispel[i])) * avail


## How much of a zone covers local point (x, y) (0 outside, 1 on the plateau, smooth between), after any light has cleared it.
func share_at(x: float, y: float) -> float:
	var best := 0.0
	for i in range(zones.size()):
		var z: Dictionary = zones[i]
		best = maxf(best, shape_at(float(z["c0"]), float(z["c1"]), x, y) * left_of(i))
	return best


## The index of the zone whose CORE holds local point `lp` (`slack` px beyond it), or -1. A zone a light has all but cleared, or that a light in view has taken away, is no zone.
func core_at(lp: Vector2, slack: float = 0.0) -> int:
	if lp.y < y_top - 30.0 or lp.y > y_bottom + 30.0:
		return -1
	for i in range(zones.size()):
		var z: Dictionary = zones[i]
		if lp.x >= float(z["c0"]) - slack and lp.x <= float(z["c1"]) + slack and left_of(i) > 0.5:
			return i
	return -1


## How much light a zone takes out of what is measured at world point `pos` (LightSense.level_at adds it up).
static func darkening_at(root: Node, pos: Vector2) -> float:
	if not active():
		return 0.0
	var n := of(root)
	if n == null or not n.is_inside_tree():
		return 0.0
	var lp: Vector2 = n.to_local(pos)
	if lp.y < n.y_top - 30.0 or lp.y > n.y_bottom + 30.0:
		return 0.0
	return n.share_at(lp.x, lp.y) * DARKEN


## The zone a player stands in (its index in `of(root).zones`), or -1.
static func zone_under(player: Node, slack: float = 0.0) -> int:
	if not active() or player == null or not is_instance_valid(player) or not (player is Node2D):
		return -1
	var n := of(WorldState.owning_scene_root(player))
	if n == null or not n.is_inside_tree():
		return -1
	return n.core_at(n.to_local((player as Node2D).global_position), slack)


# ----------------------------------------------------------------------------------------------------------------- the picture

func _ready() -> void:
	z_index = Z
	material = RoomDepth.unshaded()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR          # a smooth pool: the picture is a few texels a ramp, drawn many times its size
	add_to_group(GROUP)
	avail = 1.0 if active() else 0.0
	_drawn_avail = avail
	if _plan_from.is_empty():
		dispel.resize(zones.size())
		dispel.fill(0.0)
		_drawn = dispel.duplicate()
		_rebuild()
		queue_redraw()
	else:
		replan()


## The picture's black at a point: the pool (`shape_at`), and round it the night thickening toward it. Only the pool counts for hiding and for the dead's sight; the rest is there to be seen coming.
func shade_at(c0: float, c1: float, x: float, y: float) -> float:
	var dx: float = maxf(maxf(c0 - x, x - c1), 0.0) / GATHER
	var dy: float = maxf(y_ref() - y, 0.0) / maxf(y_ref() - y_top, 1.0)
	var near: float = 1.0 - smoothstep(0.0, 1.0, sqrt(dx * dx + dy * dy))
	return 1.0 - (1.0 - CORE_ALPHA * shape_at(c0, c1, x, y)) * (1.0 - GATHER_ALPHA * near)


## Build each zone's picture from `shade_at`: an RGBA image, black with the shade in its alpha channel, TEXEL world px to a texel.
func _rebuild() -> void:
	_img = []
	_tex = []
	_tex_x = []
	for z in zones:
		var c0: float = float(z["c0"])
		var c1: float = float(z["c1"])
		var x0: float = floorf(c0 - GATHER)
		var w: int = int(ceilf((ceilf(c1 + GATHER) - x0) / TEXEL))
		var h: int = int(ceilf((y_bottom - y_top) / TEXEL))
		var data := PackedByteArray()
		data.resize(w * h * 4)                                  # zero-filled: black, clear
		for j in range(h):
			var y: float = y_top + (float(j) + 0.5) * TEXEL
			for i in range(w):
				var a: float = shade_at(c0, c1, x0 + (float(i) + 0.5) * TEXEL, y)
				data[(j * w + i) * 4 + 3] = int(roundf(a * 255.0))
		var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
		_img.append(img)
		_tex.append(ImageTexture.create_from_image(img))
		_tex_x.append(x0)


## How much of zone `i`'s picture the last draw put on the screen: 1 full black, 0 none (a light on it or another run take it away). What the player sees, for the tests.
func drawn_strength(i: int) -> float:
	return float(_keep[i]) if i >= 0 and i < _keep.size() else 0.0


## The shade the picture of zone `i` has at local point (x, y), 0..1 (what is drawn at full strength: a light on the zone lowers it, `dispel`).
func picture_alpha(i: int, x: float, y: float) -> float:
	if i < 0 or i >= _img.size():
		return 0.0
	var img: Image = _img[i]
	var px: int = int(floorf((x - float(_tex_x[i])) / TEXEL))
	var py: int = int(floorf((y - y_top) / TEXEL))
	if px < 0 or py < 0 or px >= img.get_width() or py >= img.get_height():
		return 0.0
	return img.get_pixel(px, py).a


func _process(delta: float) -> void:
	if zones.is_empty():
		return
	_sense_t += delta
	if _sense_t >= SENSE_EVERY or not _primed:
		_sense_t = 0.0
		_sense_light()
	avail = 1.0 if active() else 0.0
	var changed: bool = avail != _drawn_avail
	for i in range(zones.size()):
		dispel[i] = float(_lit[i]) if not _primed else move_toward(float(dispel[i]), float(_lit[i]), delta / FADE)
		if absf(float(dispel[i]) - float(_drawn[i])) > 0.02 or (dispel[i] == _lit[i] and _drawn[i] != dispel[i]):
			changed = true
	_primed = true
	if changed:
		_drawn = dispel.duplicate()
		_drawn_avail = avail
		queue_redraw()


## How much of each zone the light on it would clear.
func _sense_light() -> void:
	_lit.resize(zones.size())
	for i in range(zones.size()):
		_lit[i] = smoothstep(DISPEL_FROM, DISPEL_TO, _real_light(0.5 * (float(zones[i]["c0"]) + float(zones[i]["c1"]))))


## The x range (this node's local x) the screen shows now, from the viewport's camera; (NAN, NAN) when there is none (a bare node in a test, a pan that has not framed yet).
func camera_view() -> Vector2:
	var vp: Viewport = get_viewport()
	var cam: Camera2D = vp.get_camera_2d() if vp != null else null
	if cam == null or not is_instance_valid(cam) or cam.zoom.x <= 0.0:
		return Vector2(NAN, NAN)
	var half: float = vp.get_visible_rect().size.x / cam.zoom.x * 0.5
	var cx: float = cam.get_screen_center_position().x
	return Vector2(to_local(Vector2(cx - half, 0.0)).x, to_local(Vector2(cx + half, 0.0)).x)


## Is a true light source on the screen right now (read off the real camera and the real lights)? The cue asks: nobody is offered the dark with one in view.
func light_in_view() -> bool:
	var v: Vector2 = camera_view()
	if is_nan(v.x):
		return false
	for lx in true_light_xs(get_parent()):
		if float(lx) >= v.x - VIEW_MARGIN and float(lx) <= v.y + VIEW_MARGIN:
			return true
	return false


## The light on a zone's centre from everything but the player's own aura (how THEY see): the room's lamps, fire, a torch beam, the Seam. Never the zone's own darkening.
func _real_light(x: float) -> float:
	var root: Node = get_parent()
	var as_2d := root as Node2D
	var pos := Vector2(x, probe_y)
	if as_2d != null:
		pos = as_2d.to_global(pos)
	var total: float = LightSense.ambient(root)
	for l in LightSense.lights(root):
		if is_instance_valid(l) and l.name != "PlayerAura":
			total += LightSense.contribution(l, pos)
	return total


func _draw() -> void:
	_keep = []
	for i in range(mini(_tex.size(), _drawn.size())):
		var keep: float = (1.0 - float(_drawn[i])) * _drawn_avail          # a light on the zone has taken this much of it away (and any run but the night all of it)
		_keep.append(keep)
		if keep <= 0.004:
			continue
		var tex: Texture2D = _tex[i]
		draw_texture_rect(tex, Rect2(float(_tex_x[i]), y_top, float(tex.get_width()) * TEXEL, float(tex.get_height()) * TEXEL), false, Color(1.0, 1.0, 1.0, keep))
