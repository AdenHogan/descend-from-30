class_name BuildingMap
extends RefCounted

# THE JOURNAL'S MAP (owner round 48i: "it should show us what we've seen so far in the building"; round 95: "hovering over parts of it should bring up information that the player has learned").
# Five floors to a leaf, ten to the open book, each the corridor in miniature in pencil at the corridor's own scale: the two stairwells (the way DOWN marked, a barricade crossed through), the five
# flats' doors as they were last SEEN, the lift (a pound sign where the merchant keeps it), the staff door of a maintenance floor, fire where it was last seen, the things last seen or heard, any
# living person, the bodies of the characters who fell, and YOU. A floor nobody has set foot on is a faint outline and its number, with whatever somebody said about it.
#
# The DECIDING is pure, so a test can prove what the map says: `row_model(floor)` is what is drawn, `learned(floor, what)` is what the slip says when you point at it. The drawing only turns them
# into strokes (scripts/pencil.gd) on a leaf of scripts/journal_book.gd.

const FIRE_FIELD := preload("res://scripts/fire_field.gd")     # no class_name: the cell grid (FIRE_MIN_X, CELL_W) the fire memory is indexed by

const WORLD_X0 := 115.0                   # the corridor's walkable span in world px (docs/Y_PLANES.md)
const WORLD_X1 := 1235.0
const STAIR_LEFT := Vector2(131.0, 211.0)       # a stairwell's drawn box in world x
const STAIR_RIGHT := Vector2(1139.0, 1219.0)
const DOOR_W := 46.0                      # a flat door in world px
const MAINT_X := 929.0
const ELEVATOR_X := 1029.5
const EXIT_X := 654.0                     # the lobby's street door
const FLOORS := 31                        # 30 .. 1 and the lobby (0)

# On the page, in a leaf's own px
const PER_LEAF := 5
const TOP_Y := 14.0
const FLOOR_H := 94.0
const WIDE := 404.0
const EDGE := [30.0, 46.0]                # where a leaf's floor numbers begin, left and right

# What a door can show (row_model → doors[i].kind)
const D_SHUT := "shut"
const D_IN := "entered"
const D_BREACH := "breached"
const D_BOARDED := "boarded"
const D_BURNING := "burning"
const D_CHARRED := "charred"

# What somebody said about a floor not seen yet (SurvivorWord.facts)
const NOTE_WORDS := {"fire": "fire", "blocked": "stairs blocked", "growth": "something growing", "big": "a big one", "workshop": "workshop", "trader": "trader at the lift"}

# -------------------------------------------------------------------------------------------------------- what the map says
## Everything the map knows about one floor, as data. `visited` false → fog: nothing else is filled in.
static func row_model(floor_num: int) -> Dictionary:
	var key := str(floor_num)
	var m := {"floor": floor_num, "visited": WorldState.visited_floors.has(key), "current": floor_num == WorldState.current_floor,
		"doors": [], "stairs": [], "maintenance": false, "merchant": false, "lift": floor_num >= 1 and floor_num <= 29,
		"exit": floor_num == 0, "fire": [], "spent": [], "dead": [], "people": [], "corpses": [], "dead_seen": false, "you_x": -1.0, "you_door": -1,
		"told": [], "notes": [], "heard": WorldState.map_heard.get("below:" + key, {})}
	# what somebody has told the player, seen or not (scripts/survivor_word.gd)
	for apt in SurvivorWord.spots():
		if WorldState._apartment_floor(apt) == floor_num:
			m["told"].append({"id": apt, "x": map_x_for_apt(apt), "done": SurvivorWord.is_done(SurvivorWord.spots()[apt])})
	if not m["visited"]:
		m["notes"] = SurvivorWord.notes_for(floor_num)
	if not m["visited"]:
		return m
	# the two stairwells: which is the way DOWN is a pure function of the floor (stair_down_side)
	if floor_num == 30:
		m["stairs"].append({"side": "left", "down": true, "blocked": false})
	elif floor_num == 0:
		m["stairs"].append({"side": "right", "down": false, "blocked": false})
	else:
		var down_side: String = WorldState.stair_down_side(floor_num)
		for side in ["left", "right"]:
			var is_down: bool = side == down_side
			m["stairs"].append({"side": side, "down": is_down, "blocked": is_down and WorldState.is_stair_blocked(floor_num)})
	m["maintenance"] = WorldState.is_maintenance_floor(floor_num)
	m["merchant"] = floor_num in WorldState.MERCHANT_FLOORS
	# the flats' doors, as seen from the corridor (plus the ones the player has stood inside)
	if floor_num >= 1:
		for idx in range(1, 6):
			var id := str(floor_num * 100 + idx)
			var d := {"idx": idx, "id": id, "kind": D_SHUT, "x": float(WorldState.APARTMENT_X.get(idx, 0.0)),
				"things": things_in(id), "done": WorldState.flat_places_left(id) == 0}
			var fire_stage: int = WorldState.apartment_active_fire_stage(floor_num, idx)
			var state: int = WorldState.get_door_state(id)
			if fire_stage == WorldState.FIRE_CHARRED:
				d["kind"] = D_CHARRED
			elif fire_stage == WorldState.FIRE_BLAZE:
				d["kind"] = D_BURNING
			elif state == WorldState.DoorState.BREACHED:
				d["kind"] = D_BREACH
			elif state == WorldState.DoorState.BARRICADED_FORCEABLE or state == WorldState.DoorState.BARRICADED_LOCKED:
				d["kind"] = D_BOARDED
			elif WorldState.map_entered.has(id) or id in WorldState.run_apartments_looted:
				d["kind"] = D_IN
			m["doors"].append(d)
	# fire, where it was last seen: this run's snapshot of the cells (burning = 1, burnt out = 2)
	if WorldState.has_fire_cells(floor_num):
		var cells: Array = WorldState.get_fire_cells(floor_num)
		for i in cells.size():
			var wx: float = FIRE_FIELD.FIRE_MIN_X + (float(i) + 0.5) * FIRE_FIELD.CELL_W
			if FIRE_FIELD.code_burning(int(cells[i])):
				m["fire"].append(wx)
			elif int(cells[i]) == 2:
				m["spent"].append(wx)
	# …and, from an earlier run, the thirds of the corridor that burned (soot stays)
	if m["spent"].is_empty() and m["fire"].is_empty():
		var zone: String = WorldState.fire_scar_zone(floor_num)
		if zone != "":
			var lo := WORLD_X0
			var hi := WORLD_X1
			var thirds: float = (WORLD_X1 - WORLD_X0) / 3.0
			if zone == "l":
				hi = WORLD_X0 + thirds
			elif zone == "m":
				lo = WORLD_X0 + thirds
				hi = WORLD_X0 + 2.0 * thirds
			elif zone == "r":
				lo = WORLD_X1 - thirds
			elif zone == "lm":
				hi = WORLD_X0 + 2.0 * thirds
			elif zone == "mr":
				lo = WORLD_X0 + thirds
			var x := lo + 21.0
			while x < hi:
				m["spent"].append(x)
				x += FIRE_FIELD.CELL_W
	var sight: Dictionary = WorldState.map_sights.get(key, {})
	for x in sight.get("dead", []):
		m["dead"].append(float(x))
	for x in sight.get("people", []):
		m["people"].append(float(x))
	m["dead_seen"] = WorldState.floors_enemy_seen.has(key) or not m["dead"].is_empty()
	for rk in WorldState.player_corpses:
		var rec: Dictionary = WorldState.player_corpses[rk]
		if int(rec.get("floor", -1)) == floor_num:
			m["corpses"].append({"x": float(rec.get("x", 0.0)), "apt": str(rec.get("apartment_id", ""))})
	if m["current"]:
		var apt: String = WorldState.current_apartment_id
		var tree := Engine.get_main_loop() as SceneTree
		var p = tree.get_first_node_in_group("player") if tree != null else null
		var in_flat: bool = p != null and is_instance_valid(p) and WorldState.world_scene_of(p).ends_with("room.tscn")
		if apt != "" and in_flat:
			m["you_door"] = int(apt) % 100
		elif p != null and is_instance_valid(p):
			m["you_x"] = clampf(float(p.global_position.x), WORLD_X0, WORLD_X1)
	return m


## Something moving in there, as far as the player knows: seen when they left, or heard through the door since.
static func things_in(apt: String) -> bool:
	return int(WorldState.map_flats.get(apt, {}).get("dead", 0)) > 0 or str(WorldState.map_heard.get(apt, {}).get("what", "none")) != "none"


static func map_x_for_apt(apt: String) -> float:
	return float(WorldState.APARTMENT_X.get(int(apt) % 100, 675.0))


# -------------------------------------------------------------------------------------------------------- what the player has learned
const HEARD := {"none": "Heard nothing in there.", "one": "Heard one thing in there.", "few": "Heard two or three things in there.", "many": "Heard a lot of things in there.", "big": "Heard something big in there."}
const HEARD_BELOW := {"none": "Heard nothing down there.", "one": "Heard one thing down there.", "few": "Heard a few things down there.", "many": "Heard a lot of things down there.", "big": "Heard something big down there."}


static func _count(n: int, one: String, many: String) -> String:
	return one if n == 1 else many % n


static func _heard(h: Dictionary, table: Dictionary, where: String) -> Array:
	if h.is_empty():
		return []
	var out := []
	var what := str(h.get("what", "none"))
	var n := int(h.get("count", -1))
	if n > 0:
		out.append([_count(n, "Heard 1 thing ", "Heard %d things ") + where, Pencil.RUST])
	elif what != "none" or str(h.get("who", "")) == "":
		out.append([str(table.get(what, "")), Pencil.RUST if what != "none" else Pencil.LEAF])
	if str(h.get("who", "")) != "":
		out.append(["Heard somebody in there.", Pencil.BLUE])
	return out + _when(int(h.get("run", WorldState.current_run)))


## What was learned by somebody earlier in the day says so: it may not be true any more.
static func _when(run: int) -> Array:
	return [] if run == WorldState.current_run else [["That was in the %s." % WorldState.run_name(run).to_lower(), Pencil.SOFT]]


## The slip for one part of the map: {title, lines: [[words, colour]], items: [ids left behind]}. `what` is "floor", "up", "down", "lift", "maintenance" or a flat's number.
static func learned(floor_num: int, what: String) -> Dictionary:
	var m := row_model(floor_num)
	var out := {"title": "", "lines": [], "items": []}
	var say := func(s: String, col := Pencil.INK) -> void: out["lines"].append([s, col])
	match what:
		"floor":
			out["title"] = "Lobby" if floor_num == 0 else "Floor %d" % floor_num
			if m["current"]:
				say.call("You are here.", Pencil.BLUE)
			if not m["visited"]:
				say.call("Not been here yet.", Pencil.SOFT)
			for k in m["notes"]:
				say.call("Told: %s." % str(NOTE_WORDS.get(k, k)), Pencil.BLUE)
			for d in m["told"]:
				say.call("Told: flat %s." % d["id"], Pencil.BLUE)
			out["lines"].append_array(_heard(m["heard"], HEARD_BELOW, "down there."))
			if not m["dead"].is_empty():
				say.call(_count(m["dead"].size(), "Saw 1 thing in the corridor.", "Saw %d things in the corridor."), Pencil.RUST)
			if not m["people"].is_empty():
				say.call(_count(m["people"].size(), "Saw somebody in the corridor.", "Saw %d people in the corridor."), Pencil.BLUE)
			if not m["dead"].is_empty() or not m["people"].is_empty():
				out["lines"].append_array(_when(int(WorldState.map_sights.get(str(floor_num), {}).get("run", WorldState.current_run))))
			if not m["fire"].is_empty():
				say.call("On fire.", Pencil.RUST)
			elif not m["spent"].is_empty():
				say.call("Burnt.", Pencil.SOFT)
			if m["visited"] and out["lines"].is_empty():
				say.call("Quiet when you saw it.", Pencil.LEAF)
			for c in m["corpses"]:
				if c["apt"] == "":
					say.call("Somebody you knew died here.", Pencil.SOFT)
		"up", "down":
			out["title"] = "Stairs up" if what == "up" else "Stairs down"
			for s in m["stairs"]:
				if bool(s["down"]) == (what == "down") and s["blocked"]:
					say.call("Blocked by a barricade.", Pencil.RUST)
			if what == "down" and floor_num > 0 and not WorldState.visited_floors.has(str(floor_num - 1)):
				out["lines"].append_array(_heard(WorldState.map_heard.get("below:%d" % (floor_num - 1), {}), HEARD_BELOW, "down there."))
			if out["lines"].is_empty():
				say.call("Clear.", Pencil.LEAF)
		"lift":
			out["title"] = "Lift"
			say.call("The merchant is here.", Pencil.LEAF)
		"maintenance":
			out["title"] = "Maintenance"
			say.call("Workbench and fuse box. Nothing can get in.", Pencil.LEAF)
		_:
			out["title"] = "Flat %s" % what
			var d := {}
			for q in m["doors"]:
				if q["id"] == what:
					d = q
			for q in m["told"]:
				if q["id"] == what:
					say.call("Told: worth a look." if not q["done"] else "Told about this one. Done.", Pencil.BLUE)
			match str(d.get("kind", D_SHUT)):
				D_CHARRED: say.call("Burnt out.", Pencil.SOFT)
				D_BURNING: say.call("On fire.", Pencil.RUST)
				D_BREACH: say.call("Broken open.", Pencil.RUST)
				D_BOARDED: say.call("Boarded up.", Pencil.WOOD)
			for q in m["corpses"]:
				if q["apt"] == what:
					say.call("Somebody you knew died in here.", Pencil.SOFT)
			var flat: Dictionary = WorldState.map_flats.get(what, {})
			if int(flat.get("dead", 0)) > 0:
				say.call(_count(int(flat["dead"]), "1 thing in there.", "%d things in there."), Pencil.RUST)
			if not flat.is_empty():
				var left: int = WorldState.flat_places_left(what)
				say.call("Nothing left to search." if left == 0 else _count(left, "1 place left to search.", "%d places left to search."), Pencil.SOFT if left == 0 else Pencil.LEAF)
				out["lines"].append_array(_when(int(flat.get("run", WorldState.current_run))))
			out["lines"].append_array(_heard(WorldState.map_heard.get(what, {}), HEARD, "in there."))
			out["items"] = WorldState.flat_left_behind(what).slice(0, 7)
			if not out["items"].is_empty():
				say.call("Left behind:", Pencil.INK)
			if flat.is_empty() and not WorldState.map_heard.has(what) and str(d.get("kind", "")) == D_IN:
				say.call("Been in.", Pencil.SOFT)
			if out["lines"].is_empty():
				say.call("Not been in yet.", Pencil.SOFT)
	for k in range(out["lines"].size() - 1, 0, -1):             # said once is enough ("That was in the morning.")
		if out["lines"][k] in out["lines"].slice(0, k):
			out["lines"].remove_at(k)
	return out


# -------------------------------------------------------------------------------------------------------- on the page
## The top floor of the open book so that `floor_num` is on it, not against an edge: always a page that starts on a five (or ends on the lobby).
static func page_for(floor_num: int) -> int:
	return clampi(ceili((floor_num + 3) / 5.0) * 5, 9, 30)


static func turned(top: int, way: int) -> int:
	return clampi((top - 5 if top % 5 == 0 else 5) if way > 0 else (top + 5 if top % 5 == 0 else 10), 9, 30)


static func map_x(world_x: float, l: float) -> float:
	return l + (world_x - WORLD_X0) / (WORLD_X1 - WORLD_X0) * WIDE


## What can be pointed at on one leaf: [{id: "floor:what", rect}], the floor's own number first so a door lies over nothing.
static func spots(top: int, side: int) -> Array:
	var out := []
	var l: float = EDGE[side] + 50.0
	for k in PER_LEAF:
		var fl := top - side * PER_LEAF - k
		if fl < 0:
			continue
		var y := TOP_Y + k * FLOOR_H
		var base := y + FLOOR_H
		var m := row_model(fl)
		out.append({"id": "%d:floor" % fl, "rect": Rect2(EDGE[side] - 6, y + 4, 52, FLOOR_H - 8) if m["visited"] else Rect2(EDGE[side] - 6, y + 4, WIDE + 52, FLOOR_H - 8)})
		if not m["visited"]:
			continue
		for s in m["stairs"]:
			out.append({"id": "%d:%s" % [fl, "down" if s["down"] else "up"], "rect": Rect2(l + (3.0 if s["side"] == "left" else WIDE - 39.0), base - 76, 38, 74)})
		for d in m["doors"]:
			out.append({"id": "%d:%s" % [fl, d["id"]], "rect": Rect2(map_x(d["x"], l) - 20, base - 62, 40, 62)})
		if m["merchant"]:
			out.append({"id": "%d:lift" % fl, "rect": Rect2(map_x(ELEVATOR_X, l) - 17, base - 62, 34, 62)})
		if m["maintenance"]:
			out.append({"id": "%d:maintenance" % fl, "rect": Rect2(map_x(MAINT_X, l) - 17, base - 62, 34, 62)})
	return out


static func draw_leaf(n: Control, top: int, side: int) -> void:
	var x0: float = EDGE[side]
	var l := x0 + 50.0
	var w := WIDE
	var last := -1
	for k in PER_LEAF:
		var fl := top - side * PER_LEAF - k
		if fl < 0:
			continue
		var m := row_model(fl)
		var y := TOP_Y + k * FLOOR_H
		var base := y + FLOOR_H
		var seen: bool = m["visited"]
		var now: bool = m["current"]
		var g := Color(Pencil.INK, 0.85 if seen else 0.24)
		last = fl if seen else -1
		if now:
			Pencil.hatch(n, Rect2(l + 2, y + 4, w - 4, FLOOR_H - 8), Color(0.95, 0.66, 0.36, 0.42), 8.0, 5.0, 8)
		for x in m["spent"]:
			Pencil.hatch(n, Rect2(map_x(x, l) - 8, base - 12, 16, 11), Color(Pencil.INK, 0.5), 3.0, 1.8, int(x))
		Pencil.pen(n, [Vector2(l - 4, y), Vector2(l + w + 5, y + 1)], g, 2.4, fl)
		Pencil.pen(n, [Vector2(l - 3, y + 7), Vector2(l + w + 2, y + 8)], Color(g, g.a * 0.6), 1.5, fl + 40)
		if seen:                                       # the walls are drawn as far as you have been
			Pencil.pen(n, [Vector2(l, y - 3), Vector2(l + 1, base + 2)], g, 2.8, fl + 3)
			Pencil.pen(n, [Vector2(l + w, y - 2), Vector2(l + w - 1, base + 3)], g, 2.8, fl + 4)
		HouseLook.write(n, Vector2(x0, y + 62), str(fl) if fl > 0 else "L", Pencil.RUST if now else Pencil.INK if seen else Color(Pencil.INK, 0.42), 200, 36)
		if now:
			for q in 2:
				Pencil.pen(n, [Vector2(x0 - 2, y + 72 + q * 4), Vector2(x0 + 38, y + 70 + q * 5)], Pencil.RUST, 2.4, q)
		if not seen:
			_fog_notes(n, m, l, y)
			continue
		for s in m["stairs"]:
			_stairs(n, Rect2(l + (5.0 if s["side"] == "left" else w - 37.0), base - 74, 34, 70), s["down"], fl + int(s["down"]), s["blocked"], s["side"] == "right")
		for d in m["doors"]:
			var r := Rect2(map_x(d["x"], l) - 16, base - 54, 32, 53)
			_door(n, r, d["kind"], fl * 9 + int(d["idx"]), d["done"])
			if d["things"]:
				Pencil.blob(n, Vector2(r.get_center().x, y + 22), Pencil.RUST, int(d["idx"]) + fl)
		for d in m["told"]:
			if not d["done"]:
				Pencil.star(n, Vector2(map_x(d["x"], l) + 19, base - 58))
		if m["lift"]:
			var lift := Rect2(map_x(ELEVATOR_X, l) - 16, base - 54, 32, 53)
			Pencil.box(n, lift, Color(Pencil.INK, 0.8), 1.8, fl + 50)
			if m["merchant"]:
				HouseLook.write(n, lift.position + Vector2(8, 38), "£", Pencil.LEAF, 90, 36)
			else:
				Pencil.pen(n, [Vector2(lift.get_center().x, lift.position.y), Vector2(lift.get_center().x, lift.end.y)], Color(Pencil.INK, 0.6), 1.4, fl)
		if m["maintenance"]:
			var r := Rect2(map_x(MAINT_X, l) - 16, base - 54, 32, 53)
			Pencil.box(n, r, Color(Pencil.INK, 0.9), 2.0, fl + 60)
			_spanner(n, r.get_center())
		if m["exit"]:
			var r := Rect2(map_x(EXIT_X, l) - 30, base - 60, 60, 59)
			Pencil.box(n, r, Color(Pencil.LEAF, 0.9), 2.4, 61)
			Pencil.pen(n, [Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y)], Color(Pencil.LEAF, 0.8), 2.0, 62)
			HouseLook.write(n, Vector2(r.end.x + 12, base - 20), "Out", Pencil.LEAF, 200, 36)
		for x in m["fire"]:
			_flame(n, Vector2(map_x(x, l), base - 2), 0.5)
		for x in m["dead"]:
			Pencil.blob(n, Vector2(clampf(map_x(x, l), l + 14, l + w - 14), base - 13), Pencil.RUST, int(x))
		for x in m["people"]:
			_figure(n, Vector2(map_x(x, l), base - 3), Color(Pencil.INK, 0.75))
		for c in m["corpses"]:
			_cross(n, Vector2(map_x(map_x_for_apt(c["apt"]) if c["apt"] != "" else c["x"], l), base - 14))
		var you := -1.0
		if int(m["you_door"]) > 0:
			you = float(WorldState.APARTMENT_X.get(int(m["you_door"]), 0.0))
		elif float(m["you_x"]) >= 0.0:
			you = float(m["you_x"])
		if you >= 0.0:
			Pencil.you_mark(n, Vector2(clampf(map_x(you, l), l + 12, l + w - 12), base - 3))
	if last >= 0:
		Pencil.pen(n, [Vector2(l - 4, TOP_Y + 5 * FLOOR_H), Vector2(l + w + 5, TOP_Y + 5 * FLOOR_H + 1)], Color(Pencil.INK, 0.85), 2.4, 77)


static func _fog_notes(n: Control, m: Dictionary, l: float, y: float) -> void:
	var said: Array = m["notes"].map(func(k): return str(NOTE_WORDS.get(k, k)))
	for d in m["told"]:
		if not d["done"]:
			said.append("flat %s" % d["id"])
	var h: Dictionary = m["heard"]
	if not said.is_empty():
		Pencil.star(n, Vector2(l + 26, y + 50))
		HouseLook.write(n, Vector2(l + 46, y + 60), ", ".join(said), Pencil.BLUE, WIDE - 60)
	elif str(h.get("what", "none")) != "none":
		for k in {"one": 1, "few": 3, "many": 6, "big": 4}.get(str(h["what"]), 1):
			Pencil.blob(n, Vector2(l + 150 + k * 24, y + 54), Color(Pencil.RUST, 0.7), k)


static func _figure(n: Control, at: Vector2, col: Color) -> void:
	n.draw_circle(at + Vector2(0, -31), 6.0, col)
	for q in [[0, -24, 0, -11], [0, -11, -6, 0], [0, -11, 6, 0], [-8, -18, 8, -18]]:
		Pencil.pen(n, [at + Vector2(q[0], q[1]), at + Vector2(q[2], q[3])], col, 2.6, 5)


static func _cross(n: Control, at: Vector2) -> void:
	for q in [[0, -12, 0, 12], [-7, -4, 7, -4]]:
		Pencil.pen(n, [at + Vector2(q[0], q[1]), at + Vector2(q[2], q[3])], Pencil.BLUE, 3.0, 4)


static func _spanner(n: Control, c: Vector2) -> void:
	Pencil.pen(n, [c + Vector2(-8, 14), c + Vector2(5, -7)], Pencil.WOOD, 4.0, 2)
	Pencil.pen(n, [c + Vector2(0, -16), c + Vector2(1, -8), c + Vector2(8, -4), c + Vector2(13, -10)], Pencil.WOOD, 3.4, 3)


static func _flame(n: Control, b: Vector2, u: float) -> void:
	for q in [[Pencil.RUST, 1.0], [Color(0.95, 0.60, 0.18), 0.55]]:
		var z: float = q[1] * u
		n.draw_colored_polygon(PackedVector2Array([b + Vector2(-13, 0) * z, b + Vector2(-15, -18) * z, b + Vector2(-8, -14) * z, b + Vector2(-5, -34) * z, b + Vector2(3, -20) * z, b + Vector2(9, -28) * z,
			b + Vector2(14, -12) * z, b + Vector2(12, 0) * z]), q[0])


static func _stairs(n: Control, r: Rect2, down: bool, sd: int, blocked: bool, right: bool) -> void:
	var pts := []
	for k in 5:
		var x := r.position.x + k * 6.8
		var y := r.position.y + 14 + k * 11.0
		pts.append(Vector2(x, y))
		pts.append(Vector2(x + 6.8, y))
	if right:
		pts = pts.map(func(p): return Vector2(r.end.x - (p.x - r.position.x), p.y))
	Pencil.pen(n, pts, Color(Pencil.INK, 0.9 if down else 0.4), 2.2, sd)
	if down and not blocked:
		var x := r.position.x + (10.0 if right else 24.0)
		Pencil.pen(n, [Vector2(x, r.position.y + 2), Vector2(x, r.position.y + 22), Vector2(x - 7, r.position.y + 15), Vector2(x, r.position.y + 23), Vector2(x + 7, r.position.y + 14)], Pencil.RUST, 2.6, sd)
	if blocked:
		for q in [[0, 60, 34, 22], [0, 26, 34, 62]]:
			Pencil.pen(n, [r.position + Vector2(q[0], q[1]), r.position + Vector2(q[2], q[3])], Pencil.WOOD, 5.0, sd + q[1])


## `done`: every place in it has been searched, so it is ticked off.
static func _door(n: Control, r: Rect2, k: String, sd: int, done := false) -> void:
	var c := r.get_center()
	var u := r.size.y / 50.0
	match k:
		D_IN: Pencil.hatch(n, r, Color(Pencil.LEAF, 0.55), 4.5, 1.8, sd)
		D_CHARRED, D_BREACH: Pencil.hatch(n, r, Color(Pencil.INK, 0.95), 2.4, 2.6, sd)
		D_BURNING: Pencil.hatch(n, r, Color(Pencil.INK, 0.30), 4.0, 1.8, sd)
	Pencil.box(n, r, Color(Pencil.INK, 0.9), 2.0, sd)
	match k:
		D_BOARDED:
			for q in [[-17, -18, 17, 18], [17, -18, -17, 18]]:
				Pencil.pen(n, [c + Vector2(q[0], q[1]) * u, c + Vector2(q[2], q[3]) * u], Pencil.WOOD, 6.0 * u, sd)
		D_BURNING: _flame(n, Vector2(c.x, r.end.y - 2), u)
		D_BREACH: Pencil.pen(n, [Vector2(r.position.x - 3, r.position.y + 7 * u), Vector2(c.x - 6 * u, r.position.y - 2), Vector2(c.x, r.position.y + 9 * u), Vector2(c.x + 7 * u, r.position.y - 1), Vector2(r.end.x + 3, r.position.y + 8 * u)], Pencil.RUST, 3.0, sd)
		D_SHUT: n.draw_circle(Vector2(r.end.x - 7, c.y + 2), 2.0, Color(Pencil.INK, 0.9))
	if done and k in [D_IN, D_BREACH]:
		Pencil.tick(n, c, u)


## What the marks mean, along the foot of each leaf.
static func draw_key(n: Control, side: int) -> void:
	var x := 46.0
	var marks: Array = [["been in", D_IN, false], ["searched", D_IN, true], ["boarded", D_BOARDED, false]] if side == 0 else [["fire", "", false], ["things", "", false], ["you", "", false]]
	for e in marks:
		match str(e[0]):
			"fire": _flame(n, Vector2(x + 10, 520), 0.75)
			"things": Pencil.blob(n, Vector2(x + 10, 508), Pencil.RUST, 7)
			"you": Pencil.you_mark(n, Vector2(x + 10, 524))
			_: _door(n, Rect2(x, 494, 20, 28), e[1], 3, e[2])
		HouseLook.write(n, Vector2(x + 28, 517), e[0], Pencil.SOFT)
		x += 44.0 + HouseLook.wide(e[0])
