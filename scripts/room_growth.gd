extends RefCounted

## OVERGROWTH INSIDE THE FLATS (owner round 26): ivy on the walls, vines from the ceiling, weeds and
## wildflowers through the floorboards, ferns and shrubs that have taken a corner — and, in a flat still
## kept up, a houseplant in its pot (or, later, a dead one). How much is scripts/overgrowth.gd; WHERE is
## the module's growth map (tools/art/growth_map.py → assets/rooms/growth_meta.json): three skylines of
## clear rows over its 320 columns, so a sprite only goes where its whole width is clear of furniture
## (the module art is one baked picture — a sprite laid over furniture would sit in FRONT of it).
##
## Like the corridor (corridor_growth.gd) a fixed run of CANDIDATES is generated per module in one fixed
## order, seeded from master_seed + apartment + slot — never the run — each with a rising threshold, and
## the flat shows the prefix its level reaches: what grew in run 1 is still there in run 2, more added.
## Breached flats and flats holding one of the dead show none (their story is the point); a flat that is
## burning or burnt shows none. Growth sways (scripts/sway.gd) and is added on the balcony-descent
## backdrop too, so the flat below is already green as you climb down to it.

const CG := preload("res://scripts/corridor_growth.gd")
const Overgrowth := preload("res://scripts/overgrowth.gd")
const Sway := preload("res://scripts/sway.gd")

const META_PATH := "res://assets/rooms/growth_meta.json"
const DIR := "res://assets/growth/"
const W := preload("res://scripts/module_geo.gd").WIDTH
const SLOTS := 40
const MARGIN := 14                      # the perspective walls between modules cover the outer columns
const PLANT_REST := 6                   # a houseplant stands within this many px of a corner of the room or of a piece of furniture
const FOOTING := 3                       # rows of clear floor a standing plant needs under it
const BALCONY_X := 100                  # a balcony slot's doors occupy the left of the module
# HOME LOGIC (tools/art/home_logic.py, owner round 48k: "that plant on the floor… it would logically go on a table… a larger plant would be in a big pot on the floor and grow tall"):
# a flat's FLOOR takes only TALL pots (>= home_logic.PLANT_FLOOR_MIN_H = 48 px); the small ones (fern, flowers, the little dead ones) stand on a balcony, where pots really do stand on the floor.
const FLOOR_POTS := ["pot_tall_6", "pot_tall_7"]
const FLOOR_DEAD_POTS := ["pot_taldead_10", "pot_taldead_11"]

# room kinds: how they sit — the skyline they fit, and the row their foot / root is on
const FIT := {
	"tuft": "up_floor", "flower": "up_floor", "fern": "up_floor", "shrub": "up_floor", "roots": "up_floor",
	"creeper": "up_wall", "moss": "up_wall", "hang": "down_ceil", "fungus": "up_wall", "bloom": "up_wall",
}

# BALCONIES (owner round 26: "shrubs… shrink them a bit and add them to some balconies so balcony areas look
# varied and distinct sometimes"): the loggia (module x 12..88, floor at local y 96, rail at 64, lintel at 20)
# gets, by seed, a small shrub or a houseplant either side, a vine hanging from the lintel and one trailing
# over the rail. Which are there is seeded per (flat, slot) and only ever ADDS — from "sometimes" up top on
# the first morning to a green loggia low down by night.
const BAL_SHRUBS := ["shrub_small_1", "shrub_small_2", "shrub_small_3", "shrub_small_4"]
const BAL_VINES := ["hang_1", "hang_2", "hang_4", "hang_3"]
const BAL_LINTEL_VINES := ["hang_3"]      # the only vine short enough to hang from the lintel clear of a head (29 px: hung from row 17 its foot is on row 46)
const BAL_POTS := ["pot_flowers_3", "pot_flowers_4", "pot_flowers_5", "pot_tall_6", "pot_tall_7"]      # POTS that fit BAL_MAX_POT_W
const BAL_DEAD_POTS := ["pot_dead_8", "pot_dead_9"]
# KEEP THE PLAYER'S LANE CLEAR (owner round 47h: "the plant pots on the balcony… are all over the balcony. I'm concerned player will clip in and overlap on them"): the player
# (and any enemy) stands out there with the feet on module row 95 (`BalconyGeo.FEET - 224`) and is drawn OVER the loggia's art, so a pot whose foot was on row 96 stood IN
# the player's lane and the player walked through it. A pot / shrub now stands on row 90 — BEHIND the lane, against the rail, so whoever walks out there is nearer than it and
# draws over it the way a person passes a planter — and is no wider than 30 px, so the two sides never meet and the middle of the floor is open. A vine from the lintel is
# short enough (its foot on row <= 46) to hang above the head of whoever stands on the balcony (a head tops out at row ~48: measured on a capture), never across their face.
const BAL_FLOOR_Y := 90.0
const BAL_LANE_GAP := 3.0                # a planter's foot is at least this far behind the player's feet row (the test reads it)
const BAL_MAX_POT_W := 30                # a planter wider than this is not used out there (the 33-35 px ferns stay indoors)
const BAL_LEFT := 16.0
const BAL_RIGHT := 84.0
const BAL_LINTEL_Y := 20.0
const BAL_LINTEL_FOOT := 46.0            # the lowest a vine from the lintel may reach
const BAL_RAIL_Y := 62.0
const BAL_BASE_SHOW := 0.22             # the chance a slot is filled even on a clear floor

static var _maps: Dictionary = {}
static var _base: Dictionary = {}


static func maps() -> Dictionary:
	if _maps.is_empty() and FileAccess.file_exists(META_PATH):
		var data = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
		if data is Dictionary and data.get("modules") is Dictionary:
			_maps = data["modules"]
			_base = data.get("base", {})
	return _maps


static func base_row(which: String) -> int:
	maps()
	return int(_base.get(which, {"floor": 116, "wall": 97, "ceil": 12}.get(which, 0)))


## The growth map for an art name ("living_room_b"), or {} if it has none.
static func map_for(art: String) -> Dictionary:
	return maps().get(art, {})


static func _tex(name: String) -> Texture2D:
	return CG._tex(name)


## Clear room for a sprite `w` wide at column x0 on skyline `sky`: the smallest value over its columns.
static func clear_over(sky: Array, x0: int, w: int) -> int:
	var lo := 1 << 20
	for x in range(maxi(x0, 0), mini(x0 + w, W)):
		lo = mini(lo, int(sky[x]))
	return lo if lo < (1 << 20) else 0


## What this module grows at this run: [{name, pos (module-local), kind, thr}], stable per module.
## `art` is the module's art name; `slot` 0..2; `balcony` = a balcony's doors are in x < BALCONY_X.
## `live_map` = a PLANNED room's map (map_for_plan); empty for a painted one, whose map was measured when it was painted.
static func plan(art: String, floor_num: int, apartment_id: String, slot: int, run: int, balcony: bool, fire_stage: int = -1, live_map: Dictionary = {}, theme: String = "green") -> Array:
	var out: Array = []
	var m: Dictionary = live_map if not live_map.is_empty() else map_for(art)
	if m.is_empty():
		return out
	var rot: bool = theme == "rot"
	var kinds: Dictionary = CG.kinds_of(theme)
	var level: float = CG.Rot.room_level(floor_num, apartment_id, run, fire_stage) if rot else Overgrowth.room_level(floor_num, apartment_id, run, fire_stage)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + ("room_rot" if rot else "room_growth") + apartment_id + "/" + str(slot))
	var lo_x: int = BALCONY_X if balcony else MARGIN
	var placed: Array = []                                     # [{r, kind}]
	for i in range(SLOTS):
		var thr: float = (float(i) + rng.randf()) / float(SLOTS)
		var kind: String = CG._pick_kind(rng, thr, kinds)
		var name: String = CG._pick_sprite(rng, kind, thr, kinds)
		var tex := _tex(name)
		var pos = _place(rng, m, placed, kind, tex, lo_x)   # ALWAYS drawn: the stream never depends on the level
		if tex != null and pos != null and thr < level:
			out.append({"name": name, "pos": pos, "kind": kind, "thr": thr})
	if rot or m.has("bodies"):
		return out                                             # (a planned room's houseplants are furniture: plant_floor, plant_desk)
	# a houseplant, if the flat is still kept — independent of the wild growth
	var hp = _houseplant(rng, m, placed, floor_num, run, lo_x)
	if hp != null:
		out.append(hp)
	return out


# A PLANNED ROOM (scripts/furniture_planner.gd, most ordinary flats): its furniture is separate sprites, so what grows ON THE WALL is laid behind them (ivy climbs up behind the wardrobe) and only has to show
# enough of itself; what stands on the FLOOR is laid in front of them and, as in a painted room, needs its footing clear.
const BEHIND := ["creeper", "hang", "moss", "fungus", "bloom"]
const SHOWS := 0.6                      # the least of an ivy / a vine that may be left to see past the furniture
const MASK_STEP := 2


## The growth map of a planned room, worked out from its plan: the same three skylines a painted room's is, plus `bodies` (every piece's box) and `keep_off` (the window: it is drawn over the wall's growth, and would cut it).
static func map_for_plan(pl: Dictionary, window: Rect2) -> Dictionary:
	var bodies: Array = []
	for it in pl.get("items", []):
		if String(it["plane"]) == "rug":
			continue
		var tex := RoomFurniture.texture(String(it["file"]))
		if tex != null:
			bodies.append(Rect2(Vector2(int(it["x"]) - int(it["rx"]), int(it["y"]) - int(it["ry"])), tex.get_size()))
	if window.size.x > 0.0:
		bodies.append(window)
	var floor_y := base_row("floor")
	var wall_y := base_row("wall")
	var ceil_y := base_row("ceil")
	var uf: Array = []
	var uw: Array = []
	var dc: Array = []
	for x in range(W):
		var f := 100
		var u := 100
		var d := 92
		for b in bodies:
			var r: Rect2 = b
			if float(x) < r.position.x or float(x) >= r.end.x:
				continue
			if r.end.y > floor_y - 2 and r.position.y <= floor_y:
				f = 0
			elif r.position.y <= floor_y:
				f = mini(f, maxi(floor_y - 2 - int(r.end.y), 0))
			if r.position.y <= wall_y:
				u = mini(u, maxi(wall_y + 1 - int(r.end.y), 0))
			if r.end.y > ceil_y:
				d = mini(d, maxi(int(r.position.y) - ceil_y, 0))
		uf.append(f)
		uw.append(u)
		dc.append(d)
	return {"up_floor": uf, "up_wall": uw, "down_ceil": dc, "bodies": bodies, "keep_off": window}


## Does a thing on a planned room's wall show enough of itself past the furniture, and keep off the window?
static func _shows(r: Rect2, m: Dictionary) -> bool:
	var win: Rect2 = m.get("keep_off", Rect2())
	if win.size.x > 0.0 and win.intersects(r):
		return false
	var seen := 0
	var all := 0
	for y in range(int(r.position.y) + 1, int(r.end.y), MASK_STEP):
		for x in range(int(r.position.x) + 1, int(r.end.x), MASK_STEP):
			all += 1
			var hid := false
			for b in m["bodies"]:
				if (b as Rect2).has_point(Vector2(x, y)):
					hid = true
					break
			seen += 0 if hid else 1
	return all > 0 and float(seen) / float(all) >= SHOWS


static func _place(rng: RandomNumberGenerator, m: Dictionary, placed: Array, kind: String, tex: Texture2D, lo_x: int):
	if tex == null or not FIT.has(kind):
		return null
	var size := tex.get_size()
	var sky: Array = m.get(FIT[kind], [])
	if sky.size() < W:
		return null
	var base_key: String = "ceil" if kind == "hang" else ("floor" if String(FIT[kind]) == "up_floor" else "wall")
	var base: float = float(base_row(base_key))
	# Ivy and vines only go over bare wall. Plants standing on the FLOOR only need their footing clear: the
	# floor line is in front of the furniture that stands against the back wall, so a fern beside a sofa
	# is a fern beside a sofa (the nodes draw over it, and it never hides one).
	var need: int = int(size.y) - int(size.y * 0.25) if kind in ["creeper", "hang"] else (int(size.y) if kind in ["moss", "fungus", "bloom"] else FOOTING)
	var behind: bool = m.has("bodies") and kind in BEHIND
	for attempt in range(30):
		var x: int = rng.randi_range(lo_x, int(W - MARGIN - size.x))
		var up: int = rng.randi_range(8, maxi(9, int(base) - 18 - int(size.y))) if kind == "bloom" else 0      # (mould is anywhere on the wall: how far off the skirting this one is)
		if not behind and clear_over(sky, x, int(size.x)) < need + up:
			continue
		var y: float = base if kind == "hang" else base - size.y - float(up)
		if kind == "moss" or kind == "roots":
			y = base + 1.0 - size.y
		if kind == "fungus" and String(tex.resource_path).contains("fungus_1") or String(tex.resource_path).contains("fungus_2"):
			y = base - size.y - float(rng.randi_range(6, 26))
		var r := Rect2(Vector2(x, y), size)
		if behind and not _shows(r, m):
			continue
		if kind == "bloom" and CG._overlap_frac(placed, r, ["bloom"]) > 0.25:
			continue
		if kind in ["fern", "shrub", "creeper"] and CG._overlap_frac(placed, r, ["fern", "shrub", "creeper"]) > 0.3:
			continue
		placed.append({"r": r, "kind": kind})
		return Vector2(x, y)
	return null


## A tended houseplant: more likely in a kept-up flat and high in the building; dead ones grow likelier
## later in the day and lower down. Null if this flat has none. It only ever stands where its WHOLE height is clear of
## furniture (owner round 34 — "an out of place plant on a stool just randomly in front of other art items"): the old rule
## asked only for a clear footing, so a pot could stand in front of a dresser or a bed's end with its fronds over them.
static func _houseplant(rng: RandomNumberGenerator, m: Dictionary, placed: Array, floor_num: int, run: int, lo_x: int):
	var depth: float = WorldState.infection_depth(floor_num)
	var has: float = rng.randf()
	var style_roll: float = rng.randf()
	var pick: int = rng.randi()
	var x_roll: int = rng.randi()
	if has > 0.5 - 0.2 * depth:
		return null
	var dead: bool = style_roll < clampf(0.05 + 0.45 * depth + 0.22 * float(run - 1), 0.0, 0.9)
	var list: Array = FLOOR_DEAD_POTS if dead else FLOOR_POTS
	var name: String = String(list[pick % list.size()])
	var tex := _tex(name)
	if tex == null:
		return null
	var size := tex.get_size()
	var sky: Array = m.get("up_floor", [])
	if sky.size() < W:
		return null
	# A plant stands where someone would put it: in a corner of the room or snug against a piece of furniture - never alone in the middle of a bare wall (owner round 48i: "this plant on the
	# ground, middle of nowhere, it's just poorly placed and planned. Looks haphazard"). A flat with no such spot simply has no houseplant.
	var spots: Array = []
	var x_hi: int = int(W - MARGIN - size.x)
	for x in range(lo_x, x_hi + 1):
		if clear_over(sky, x, int(size.x)) < int(size.y):      # the whole plant, not just its footing, in the open
			continue
		if rest_gap(sky, x, int(size.x), int(size.y), lo_x, W - MARGIN) > PLANT_REST:
			continue
		spots.append(x)
	if spots.is_empty():
		return null
	for k in range(mini(spots.size(), 24)):
		var x: int = int(spots[(x_roll + k * 7) % spots.size()])
		var r := Rect2(Vector2(x, float(base_row("floor")) - size.y), size)
		if CG._overlap_frac(placed, r, ["fern", "shrub"]) > 0.15:
			continue
		return {"name": name, "pos": r.position, "kind": "potted", "thr": 0.0}
	return null


## How many open columns lie between a plant `w` wide at column x and the nearest thing that holds it in - furniture standing taller than `h` (a column whose clear height is under `h`)
## or the end of the room (`lo`..`hi`) - on either side. 0 = touching, a big number = adrift in the middle of a wall.
static func rest_gap(sky: Array, x: int, w: int, h: int, lo: int, hi: int) -> int:
	var left := 0
	var cx := x - 1
	while cx >= lo and int(sky[cx]) >= h:
		left += 1
		cx -= 1
	var right := 0
	cx = x + w
	while cx < hi and int(sky[cx]) >= h:
		right += 1
		cx += 1
	return mini(left, right)


## Lay the growth on a module instance (a Node2D at the module's origin): a "Growth" node straight above its art.
## In a planned room (`live_map`) what stands on the floor goes in a second node, "GrowthFront", over the furniture.
static func add_to(module: Node, art: String, floor_num: int, apartment_id: String, slot: int, run: int, balcony: bool, fire_stage: int = -1, live_map: Dictionary = {}, theme: String = "green") -> void:
	var node_name := "Rot" if theme == "rot" else "Growth"
	if module.get_node_or_null(node_name) != null:
		return
	var items: Array = plan(art, floor_num, apartment_id, slot, run, balcony, fire_stage, live_map, theme)
	if items.is_empty():
		return
	var holder := Node2D.new()
	holder.name = node_name
	var front := Node2D.new()
	front.name = node_name + "Front"
	items.sort_custom(func(a, b): return float(a["pos"].y) + _tex(a["name"]).get_size().y < float(b["pos"].y) + _tex(b["name"]).get_size().y)
	var meta: Dictionary = CG.rot_meta() if theme == "rot" else CG.meta()
	for d in items:
		var s := Sprite2D.new()
		s.texture = _tex(d["name"])
		s.centered = false
		s.position = d["pos"]
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.set_meta("growth", d["name"])
		s.set_meta("growth_kind", d["kind"])
		var spec: Dictionary = Sway.growth_spec(meta.get(d["name"], {}))
		if not spec.is_empty():
			Sway.apply_spec(s, spec, hash(str(WorldState.master_seed) + "rsway" + apartment_id + str(slot) + str(d["pos"])), run)
		(front if not live_map.is_empty() and not (d["kind"] in BEHIND) else holder).add_child(s)
	module.add_child(holder)
	var art_node = module.get_node_or_null("Art")
	if art_node != null:
		module.move_child(holder, art_node.get_index() + 1)
	if front.get_child_count() == 0:
		front.free()
		return
	var over := 0
	for c in module.get_children():
		if c == holder or c == art_node or c.has_meta("furniture") or c.is_in_group("open_furniture"):
			over = c.get_index() + 1
	module.add_child(front)
	module.move_child(front, over)


## The x (in the flat's own space) of everything growing out of the floor of this built flat: what an Overgrown Servant stands by.
static func floor_plants(room: Node) -> Array:
	var out: Array = []
	for module in room.get_children():
		if not module.is_in_group("room_module"):
			continue
		for nm in ["Growth", "GrowthFront"]:
			var h = module.get_node_or_null(nm)
			if h == null:
				continue
			for s in h.get_children():
				if str(s.get_meta("growth_kind", "")) in EnemyVariants.GROWS_ON_FLOOR:
					out.append(roundf(module.position.x + s.position.x + s.texture.get_size().x * 0.5))
	return out


## The balcony's plants: [{name, pos (module-local), kind, thr}]. Slots: 0 left of the doorway, 1 right,
## 2 a vine from the lintel, 3 a vine trailing over the rail. Stable per (flat, slot), only ever adds.
static func balcony_plan(floor_num: int, apartment_id: String, slot: int, run: int) -> Array:
	var out: Array = []
	var level: float = Overgrowth.level(floor_num, run)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + "balcony_growth" + apartment_id + "/" + str(slot))
	var dead_roll: float = 0.0
	for i in range(4):
		var u: float = rng.randf()                       # the slot's threshold
		var pick: int = rng.randi()
		var jit: float = rng.randf_range(-4.0, 4.0)
		var pot: bool = rng.randf() < 0.4
		dead_roll = rng.randf()
		var show: bool = u < BAL_BASE_SHOW + (1.0 - BAL_BASE_SHOW) * level
		if not show:
			continue
		var name: String
		var pos: Vector2
		var kind: String
		if i < 2:
			if pot:
				var dead: bool = dead_roll < clampf(0.1 + 0.3 * float(run - 1) + 0.3 * WorldState.infection_depth(floor_num), 0.0, 0.85)
				var list: Array = BAL_DEAD_POTS if dead else BAL_POTS
				name = String(list[pick % list.size()])
				kind = "potted"
			else:
				name = String(BAL_SHRUBS[pick % BAL_SHRUBS.size()])
				kind = "shrub"
			var tex := _tex(name)
			if tex == null:
				continue
			var sz := tex.get_size()
			var edge: float = absf(jit)                          # 0..4 px in from the casing
			var px: float = BAL_LEFT + edge if i == 0 else BAL_RIGHT - sz.x - edge
			pos = Vector2(roundf(px), BAL_FLOOR_Y - sz.y)
		else:
			var vines: Array = BAL_LINTEL_VINES if i == 2 else BAL_VINES
			name = String(vines[pick % vines.size()])
			kind = "hang"
			var tex2 := _tex(name)
			if tex2 == null:
				continue
			var x: float = 24.0 + float(pick % 40) + jit if i == 2 else 22.0 + float(pick % 44) + jit
			# a lintel vine hangs from the top; the rail vine starts at the rail but never trails past the floor
			var y0: float = minf(BAL_LINTEL_Y, BAL_LINTEL_FOOT - tex2.get_size().y) if i == 2 else minf(BAL_RAIL_Y, 98.0 - tex2.get_size().y)
			pos = Vector2(clampf(roundf(x), 12.0, 88.0 - tex2.get_size().x), y0)
		out.append({"name": name, "pos": pos, "kind": kind, "thr": u, "slot": i})
	return out


## Lay the balcony's plants over its art (a "BalconyGrowth" node straight after the module's Balcony node).
static func add_balcony_to(module: Node, floor_num: int, apartment_id: String, slot: int, run: int) -> void:
	if module.get_node_or_null("BalconyGrowth") != null:
		return
	var items: Array = balcony_plan(floor_num, apartment_id, slot, run)
	if items.is_empty():
		return
	var holder := Node2D.new()
	holder.name = "BalconyGrowth"
	var meta: Dictionary = CG.meta()
	for d in items:
		var s := Sprite2D.new()
		s.texture = _tex(d["name"])
		s.centered = false
		s.position = d["pos"]
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.set_meta("growth", d["name"])
		s.set_meta("growth_kind", d["kind"])
		var spec: Dictionary = Sway.growth_spec(meta.get(d["name"], {})).duplicate()
		if not spec.is_empty():
			spec["amp"] = float(spec["amp"]) * 1.3                 # out in the open air: it catches more wind (still capped at 1 texel)
			Sway.apply_spec(s, spec, hash(str(WorldState.master_seed) + "bsway" + apartment_id + str(slot) + str(d["pos"])), run)
		holder.add_child(s)
	module.add_child(holder)
	var bal = module.get_node_or_null("Balcony")
	if bal != null:
		module.move_child(holder, bal.get_index() + 1)
