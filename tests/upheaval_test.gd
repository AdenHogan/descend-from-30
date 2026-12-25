extends Node

# ROOMS TURNED OVER (round 58; scripts/upheaval.gd, tools/art/upheaval.py). Real flats, both kinds of room (planned and baked):
#   where    only behind a door that stood open or was broken in; never on floor 30, in the tutorial's flats, or in a burnt one; the same again on every visit and in every run
#   clear    over a sweep of flats: no mess over a search spot, a step-up spot, a hiding place, a body or the balcony, all of it inside the room, and the same from the balcony above
#   home     over the same sweep: every mess is of the room's own style, a chair has its table, nothing the room has one of lies there twice, and what fell left nothing hanging where it had stood
#   still    walking past, and time, never touch a pile; running through it brings the loose piece down, onto the floor, heard as far as running, and it lies there on the next visit and in a save
# Run: godot --headless res://tests/upheaval_test.tscn   [-- --only=where,clear,home,still,fall]

const RoomScript = preload("res://scripts/room.gd")

var failures: int = 0
var _only: Array = []


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _wants(n: String) -> bool:
	return _only.is_empty() or n in _only


func _ready() -> void:
	print("=== upheaval test ===")
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--only="):
			_only = str(a).trim_prefix("--only=").split(",")
	await get_tree().physics_frame
	if _wants("where"):
		await _test_where()
	if _wants("clear"):
		await _test_clear()
	if _wants("home"):
		await _test_home()
	if _wants("still"):
		await _test_still()
	if _wants("fall"):
		await _test_fall()
	WorldState.god_mode = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _game(seed_: int) -> void:
	WorldState.new_game()
	WorldState.master_seed = seed_
	WorldState.cast_seed = seed_
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = true
	WorldState.current_run = 1


func _apt(floor_num: int, k: int, door: int) -> String:
	var apt := "%d%02d" % [floor_num, k]
	WorldState.current_floor = floor_num
	WorldState.current_apartment_id = apt
	WorldState.door_was.erase(apt)
	WorldState.door_states[apt] = door
	return apt


func _room() -> Node:
	var r = load("res://scenes/room.tscn").instantiate()
	add_child(r)
	for i in range(3):
		await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if r.is_ancestor_of(z):
			z.free()
	return r


func _messes(r: Node) -> Array:
	return get_tree().get_nodes_in_group("upheaval").filter(func(u): return r.is_ancestor_of(u))


func _test_where() -> void:
	_game(77)
	var by := {"open": 0, "breached": 0, "shut": 0, "locked": 0, "barricaded": 0}
	for f in range(2, 27):
		for k in range(1, 5):
			for d in [WorldState.DoorState.OPEN, WorldState.DoorState.BREACHED, WorldState.DoorState.SHUT_FORCEABLE, WorldState.DoorState.SHUT_LOCKED, WorldState.DoorState.BARRICADED_FORCEABLE]:
				var apt := _apt(f, k, d)
				if Upheaval.turned_over(apt):
					by[WorldState.door_loot_tier(apt)] += 1
	check(by["open"] > 40 and by["open"] < 80 and by["breached"] >= 100, "about six in ten flats behind an open door, every broken-in one (%s of 100 each)" % str(by))
	check(by["shut"] + by["locked"] + by["barricaded"] == 0, "nobody has been through a flat that was shut")
	var a30 := _apt(30, 1, WorldState.DoorState.BREACHED)
	check(not Upheaval.turned_over(a30), "nor one on floor 30")
	var apt := _apt(14, 2, WorldState.DoorState.SHUT_FORCEABLE)
	WorldState.set_door_state(apt, WorldState.DoorState.OPEN)
	check(not Upheaval.turned_over(apt), "a flat the PLAYER opened is not turned over")
	# the same again
	var seen: Array = []
	for k in range(1, 5):                          # (the first of the floor's flats that has a pile)
		apt = _apt(14, k, WorldState.DoorState.BREACHED)
		var r0 = await _room()
		var n := _messes(r0).size()
		r0.free()
		await get_tree().process_frame
		if n > 0:
			break
	for run in [1, 1, 3]:
		WorldState.current_run = run
		var r = await _room()
		seen.append(_messes(r).map(func(u): return u.key))
		r.free()
		await get_tree().process_frame
	check(not seen[0].is_empty() and seen[0] == seen[1] and seen[0] == seen[2], "the same piles on every visit and in every run (%s)" % str(seen[0]))


## The flats of the sweep, one after another: [flat, the room's node] each time `each` is called. Behind doors that stood open and doors that were broken in, on every floor, in every run.
func _sweep(count: int, each: Callable) -> void:
	for n in range(count):
		_game(1000 + n * 37)
		WorldState.current_run = 1 + n % 3
		var apt := _apt(3 + n % 26, 1 + n % 4, WorldState.DoorState.OPEN if n % 3 else WorldState.DoorState.BREACHED)
		if not Upheaval.turned_over(apt):
			continue
		var r = await _room()
		await each.call(apt, r)
		r.free()
		await get_tree().process_frame


func _test_clear() -> void:
	var n := {"rooms": 0, "messes": 0, "planned": 0, "lost": 0}
	var bad: Array = []
	var kinds := {}
	await _sweep(39, func(apt: String, r: Node):
		var layout: Array = WorldState.get_apartment_layout(apt)
		n["rooms"] += layout.size()
		for u in _messes(r):
			n["messes"] += 1
			kinds[u.mess] = true
			var m: Node2D = u.get_parent()
			var slot := int(u.key.split(":")[1])
			var t: Dictionary = Upheaval.table()[u.mess]
			var half: float = float(t["w"]) / 2.0
			var box := Rect2(u.position.x - half, u.position.y - float(t["h"]), half * 2.0, float(t["h"]))
			var who := "%s %s in a %s at %d" % [apt, u.mess, layout[slot], int(u.position.x)]
			if _laid_out(m):
				n["planned"] += 1
			if box.position.x < 30.0 or box.end.x > 210.0 or u.position.y > 122.0 or u.position.y < 120.0:
				bad.append(who + ": out of its place")
			for c in m.get_children():
				if c is Marker2D and c.has_meta("back_plane") and absf(c.position.x - u.position.x) < half + 13.0:
					bad.append(who + ": stands at the foot of " + c.name)
				elif c is Marker2D and not c.has_meta("back_plane") and box.has_point(c.position):
					bad.append(who + ": covers " + c.name)
				elif c is StealthSpot and absf(c.position.x - u.position.x) < half:
					bad.append(who + ": blocks " + c.name)
				elif c is Sprite2D and c.is_in_group("nest_dead") and Rect2(c.position, c.texture.get_size() * c.scale).intersects(box):
					bad.append(who + ": lies on a body")
				elif c is Sprite2D and c.is_in_group("breach_nest"):
					var lost: Array = RoomScript.nest_meta()[c.texture.resource_path.get_file().get_basename()].get("things", [])
					n["lost"] += lost.size()
					for q in lost:
						if Rect2(q[0], q[1], q[2] - q[0] + 1.0, q[3] - q[1] + 1.0).intersects(box):
							bad.append(who + ": lies on what somebody dropped at %d" % int(q[0]))
			if WorldState.is_balcony_slot(apt, slot) and box.position.x < 96.0:
				bad.append(who + ": in front of the balcony doors")
		# the same flat as a backdrop, the way a climb down from the balcony above shows it: its piles lie where the player will find them
		var below = load("res://scenes/room.tscn").instantiate()
		below.setup_apartment = apt
		below.passive = true
		add_child(below)
		await get_tree().process_frame
		await get_tree().process_frame
		var here: Array = _messes(r).map(func(u): return u.key)
		var there: Array = _messes(below).map(func(u): return u.key)
		if here != there:
			bad.append("%s: %s from the balcony above, %s inside" % [apt, str(there), str(here)])
		below.free())
	for b in bad.slice(0, 6):
		print("        ", b)
	check(bad.is_empty(), "nothing in anything's way over %d messes in %d rooms, and the same from the balcony above (%d faults)" % [n["messes"], n["rooms"], bad.size()])
	check(n["messes"] >= 12 and n["planned"] >= 3 and n["messes"] - n["planned"] >= 3, "and the sweep met enough of them, planned rooms and baked (%d planned, %d baked)" % [n["planned"], n["messes"] - n["planned"]])
	check(kinds.size() >= 7 and n["lost"] >= 10, "of %d different kinds, beside %d things people had dropped" % [kinds.size(), n["lost"]])


func _laid_out(m: Node) -> bool:
	return m.get_children().any(func(c): return c.has_meta("furniture"))


## A room's style, worked out here from what stands in the scene file's name: a painted module is the recipe of its own number ("" / _b / _c...), a laid-out one what the planner says of that flat.
func _style(apt: String, slot: int, room: String, m: Node2D) -> String:
	if _laid_out(m):
		return FurniturePlanner.pick_style(room, hash(str(WorldState.master_seed) + "furn" + apt + ":" + str(slot)))
	var tail := m.scene_file_path.get_file().get_basename().trim_prefix(room).trim_prefix("_")
	for s in FurniturePlanner.styles_of(room):
		if int(FurniturePlanner.recipe(room, s["style"]).get("legacy", -1)) == (0 if tail == "" else tail.unicode_at(0) - "a".unicode_at(0)):
			return s["style"]
	return "?"


## A bare room with these pieces standing in it: [[library id, x, y], ...].
func _bare(pieces: Array) -> Node2D:
	var m := Node2D.new()
	add_child(m)
	for q in pieces:
		var s := Sprite2D.new()
		var rec: Dictionary = FurniturePlanner.piece(q[0])
		s.texture = RoomFurniture.texture(String(rec["variants"].values()[0]["sprites"][0]["file"]))
		s.centered = false
		s.position = Vector2(q[1], q[2])
		s.set_meta("furniture", q[0])
		s.set_meta("plane", String(rec["plane"]))
		m.add_child(s)
	return m


## What goes over and what cannot, in rooms made for the question: "[]" = nothing of the kind stood there, "null" = no such mess here, else what fell.
func _falls(mess: String, pieces: Array, node_at := Vector2.INF) -> String:
	var m := _bare(pieces)
	if node_at != Vector2.INF:
		var a := Marker2D.new()
		a.position = node_at
		m.add_child(a)
	var own = Upheaval._own_pieces(m, Upheaval.table()[mess])
	var said := "null" if own == null else str(own.map(func(s): return str(s.get_meta("furniture"))))
	m.free()
	return said


func _test_own() -> void:
	var stand := ["coat_stand", 90.0, 40.0]
	check(_falls("coat_navy", []) == "[]" and _falls("coat_navy", [stand]) == "[\"coat_stand\"]", "a room without a coat stand may have one on its floor; where one stands, that is the one")
	check(_falls("coat_navy", [stand, ["coat_stand", 160.0, 40.0]]) == "null", "not one of a pair")
	check(_falls("coat_navy", [stand], Vector2(100.0, 70.0)) == "null" and _falls("coat_navy", [stand], Vector2(150.0, 70.0)) == "[\"coat_stand\"]", "not one that is searched")
	check(_falls("armchair_red", [["armchair", 90.0, 70.0]]) == "null", "not one somebody hides behind")
	check(_falls("table_round", [["side_table", 90.0, 80.0]]) == "[]" and _falls("nightstand_down", [["nightstand_wood", 90.0, 80.0]]) == "[\"nightstand_wood\"]" \
		and _falls("nightstand_down", [["nightstand_wood", 90.0, 80.0], ["lamp_table", 95.0, 62.0]]) == "null", "not one with something standing on it")
	check(_falls("family_chair", []) == "null" and _falls("family_chair", [["table_dining", 60.0, 70.0]]) == "[]", "a dining chair has its table in the room")
	# and it is gone from where it stood, wherever the pile ends up
	var fell := 0
	for k in range(30):
		var m := _bare([stand])
		var u := Upheaval.add_to(m, "1201", k, "study", "den", [], false)
		var standing: bool = m.get_children().any(func(c): return c.has_meta("furniture"))
		if u != null and u.mess.begins_with("coat_"):
			fell += 1
			if standing or absf(u.position.x - 103.0) > 26.0:
				fell = -100
		elif u != null or not standing:
			fell = -100                              # (a room whose own piece can go turns that one over and no other)
		m.free()
	check(fell >= 15, "it lies about where it stood, and does not stand there too (%d falls)" % fell)
	var bath = load("res://scenes/Room_Modules/bathroom.tscn").instantiate()
	check("kind:laundry_basket" in Upheaval.shown_in(bath) and Upheaval._own_pieces(bath, Upheaval.table()["basket_plastic"]) == null, "a painted room with a washing basket is dealt no other")
	bath.free()


func _test_home() -> void:
	_test_own()
	var bad: Array = []
	var n := {"messes": 0, "fell": 0, "laid": 0}
	var look := func(apt: String, r: Node):
		var layout: Array = WorldState.get_apartment_layout(apt)
		for u in _messes(r):
			n["messes"] += 1
			var m: Node2D = u.get_parent()
			var slot := int(u.key.split(":")[1])
			var t: Dictionary = Upheaval.table()[u.mess]
			var style := _style(apt, slot, layout[slot], m)
			var who := "%s %s in a %s %s" % [apt, u.mess, style, layout[slot]]
			if not (style in t["rooms"].get(layout[slot], [])):
				bad.append(who + ": not at home")
			var stands: Array = []
			for c in m.get_children():
				if c is Sprite2D and c.has_meta("furniture"):
					stands.append(c)
			var ids: Array = stands.map(func(c): return str(c.get_meta("furniture")))
			ids += stands.map(func(c): return "kind:" + str(FurniturePlanner.piece(c.get_meta("furniture")).get("kind", "")))
			if stands.is_empty():
				ids = Upheaval.shown_in(m)
			for o in t["one"]:
				if o in ids:
					bad.append("%s: another %s stands there" % [who, o])
			for w in t["with"]:
				if not (w in ids):
					bad.append("%s: no %s" % [who, w])
			if stands.is_empty():
				continue
			# what of the plan is not standing: it fell, or it lay under the pile. Nothing may be left of it: no search spot, no lamp, nothing that had stood on it
			n["laid"] += 1
			var plan: Dictionary = r.furniture_plan_for(apt, slot, layout[slot], false, false)
			var left := stands.map(func(c): return [str(c.get_meta("furniture")), c.position])
			for it in plan["items"]:
				var at := Vector2(int(it["x"]) - int(it["rx"]), int(it["y"]) - int(it["ry"]))
				if [str(it["id"]), at] in left:
					continue
				if str(it["id"]) in t["one"] or ("kind:" + str(FurniturePlanner.piece(it["id"]).get("kind", ""))) in t["one"]:
					n["fell"] += 1
				var tex: Texture2D = RoomFurniture.texture(it["file"])
				var gone := Rect2(at, tex.get_size())
				for c in m.get_children():
					if c is Marker2D and gone.has_point(c.position):
						bad.append("%s: %s went and left %s" % [who, it["id"], c.name])
					elif c in stands and str(c.get_meta("plane")) == "top" and gone.has_point(c.position + Vector2(c.texture.get_width() / 2.0, c.texture.get_height() - 1.0)):
						bad.append("%s: %s went from under %s" % [who, it["id"], c.get_meta("furniture")])
	await _sweep(78, look)
	var built := 0
	for k in range(600):                            # few rooms have a piece that can go over: find some by their plans, which cost nothing to read
		if n["fell"] >= 4 or built >= 30:
			break
		_game(90000 + k)
		var apt := _apt(3 + k % 26, 1 + k % 4, WorldState.DoorState.OPEN)
		var layout: Array = WorldState.get_apartment_layout(apt)
		if not Upheaval.turned_over(apt) or not range(layout.size()).any(func(i):
			return RoomScript.furniture_plan_for(apt, i, layout[i], false, false).get("items", []).any(func(it): return it["id"] in ["chair_wood", "coat_stand"])):
			continue
		built += 1
		var r = await _room()
		look.call(apt, r)
		r.free()
		await get_tree().process_frame
	for b in bad.slice(0, 8):
		print("        ", b)
	check(bad.is_empty(), "every one of %d messes is the room's own: its style, its table, nothing doubled, nothing left in the air (%d faults)" % [n["messes"], bad.size()])
	check(n["messes"] >= 50 and n["laid"] >= 20 and n["fell"] >= 3, "and the sweep met enough of them (%d in laid-out rooms, %d where the room's own piece is what fell)" % [n["laid"], n["fell"]])


func _pile(r: Node) -> Upheaval:
	for m in get_tree().get_nodes_in_group("room_module"):
		if r.is_ancestor_of(m):
			var u := Upheaval.new()
			u.mess = "crate_chair"
			u.key = "test:0:crate_chair:120"
			u.live = true
			u.position = Vector2(120.0, 121.0)
			m.add_child(u)
			return u
	return null


func _cross(p: Node, u: Node2D, run: bool) -> void:
	p.global_position.x = u.global_position.x - 70.0
	p.velocity = Vector2.ZERO
	if run:
		Input.action_press("sprint")
	Input.action_press("move_right")
	for i in range(240):
		await get_tree().physics_frame
		if p.global_position.x > u.global_position.x + 50.0:
			break
	Input.action_release("move_right")
	Input.action_release("sprint")


func _test_still() -> void:
	_game(5)
	_apt(14, 1, WorldState.DoorState.SHUT_FORCEABLE)
	var r = await _room()
	var p = r.get_node("Player")
	var u := _pile(r)
	WorldState.stamina = 100.0
	for i in range(60):
		await get_tree().physics_frame
	check(u.can_fall() and u.get_child_count() == 0, "left alone it is a picture: no bodies, nothing creeping")
	await _cross(p, u, false)
	check(p.global_position.x > u.global_position.x + 40.0 and u.can_fall(), "the player walks past it, unhindered, and it stands")
	var z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	z.position = Vector2(u.global_position.x + 220.0, 304.0)
	r.add_child(z)
	z.set_physics_process(false)
	z.alert_timer = 0.0
	await _cross(p, u, true)
	check(not u.can_fall(), "running through it brings it down")
	for i in range(200):
		await get_tree().physics_frame
		if not u._fallen.is_empty():
			break
	check(u._fallen.size() == 1, "the loose piece, and only that one")
	if u._fallen.size() == 1:
		var f: Array = u._fallen[0]
		var rec: Array = u.loose()[0]["rect"]
		var was: Array = u.loose()[0]["at"]
		var lowest := -INF
		for q in u.loose()[0]["hull"]:
			lowest = maxf(lowest, float(f[1]) + (Vector2(q[0], q[1]) - Vector2(rec[2], rec[3]) / 2.0).rotated(f[2]).y)
		check(float(f[1]) > float(was[1]) + float(rec[3]) / 2.0 + 8.0 and lowest > -3.0 and lowest < 2.0, "it came down off the crate and lies on the floor (its lowest corner %.1f from it)" % lowest)
	check(u.get_child_count() == 0 or u.get_children().all(func(c): return not (c is PhysicsBody2D) or c.is_queued_for_deletion()), "and it is a picture again")
	WorldState.save_game("res://scenes/room.tscn")
	var keep: Array = u._fallen.duplicate(true)
	WorldState.fallen_messes = {}
	WorldState.load_game()
	check(str(WorldState.fallen_messes.get("test:0:crate_chair:120")) == str(keep), "a save keeps how it lies")
	var again := _pile(r)
	check(not again.can_fall() and again._fallen.size() == 1, "and it lies so on the next visit")
	r.free()
	await get_tree().process_frame
	# heard: something standing within a run's noise turns to it
	r = await _room()
	WorldState.fallen_messes.clear()
	u = _pile(r)
	z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	r.add_child(z)
	z.global_position = Vector2(u.global_position.x + 200.0, 304.0)
	r.get_node("Player").global_position.x = u.global_position.x - 40.0
	u.fall(1.0)
	check(z.alert_timer > 0.0, "it is heard 200 px away")
	z.global_position.x = u.global_position.x + 280.0
	r.free()
	await get_tree().process_frame
	WorldState.new_game()
	check(WorldState.fallen_messes.is_empty(), "a new game starts with nothing fallen")


## One pile in a world of its own.
func _alone(n: String, i: int) -> Upheaval:
	var vp := SubViewport.new()
	vp.size = Vector2i(16, 16)
	add_child(vp)
	var u := Upheaval.new()
	u.mess = n
	u.key = "fall:%d" % i
	u.live = true
	u.position = Vector2(120.0, 121.0)
	vp.add_child(u)
	return u


func _until_they_lie(all: Array) -> void:
	for i in range(300):
		await get_tree().physics_frame
		if all.all(func(u): return not u._fallen.is_empty()):
			print("        settled after ", i)
			break


## How the loose pieces of these piles came to lie: [those still up on something, those standing on a corner, those out of the room].
func _how_they_lie(all: Array) -> Array:
	var high: Array = []
	var tipsy: Array = []
	var out: Array = []
	for u in all:
		for i in range(u._fallen.size()):
			var f: Array = u._fallen[i]
			var rec: Dictionary = u.loose()[i]
			var size := Vector2(rec["rect"][2], rec["rect"][3])
			var pts: Array = rec["hull"].map(func(q): return Vector2(f[0], f[1]) + (Vector2(q[0], q[1]) - size / 2.0).rotated(f[2]))
			var low: float = pts.map(func(q): return q.y).max()
			if low < -3.5:
				high.append("%s %.0f" % [u.mess, low])
			var foot: Array = pts.filter(func(q): return q.y > low - 3.5).map(func(q): return q.x)
			var propped: bool = absf(float(f[0])) < float(Upheaval.table()[u.mess]["w"]) / 2.0 + maxf(size.x, size.y) / 2.0 + 2.0 and pts.any(func(q): return absf(q.x) < float(Upheaval.table()[u.mess]["w"]) / 2.0 + 3.0)      # (against what it fell off)
			if low >= -3.5 and not propped and (foot.min() > float(f[0]) - 1.0 or foot.max() < float(f[0]) + 1.0):
				tipsy.append("%s %.2f %s" % [u.mess, f[2], str(foot.map(func(q): return roundi(q - f[0]))) + " beside %.0f" % f[0]])
			if absf(float(f[0])) > 110.0:
				out.append(u.mess)
	return [high, tipsy, out]


## Every pile that falls, both ways, in worlds of their own: what was on top ends on the floor, at rest on both sides of its middle (never balanced on a corner), inside the room.
func _test_fall() -> void:
	_game(9)
	var all: Array = []
	for n in Upheaval.table():
		if not Upheaval.table()[n]["falls"]:
			continue
		for d in [-1.0, 1.0, -1.0, 1.0]:
			var u := _alone(n, all.size())
			u.fall(d)
			all.append(u)
	await _until_they_lie(all)
	var how := _how_they_lie(all)
	check(all.size() >= 30, "every pile that falls, both ways (%d falls)" % all.size())
	check(how[0].size() <= all.size() / 8, "what was on top ends on the floor (%s did not)" % str(how[0]))
	check(how[1].is_empty(), "and lies on a side or against what it fell off, never balanced on a corner (%s)" % str(how[1]))
	check(how[2].is_empty(), "inside the room")
	for u in all:
		u.get_parent().free()
	# at the top of its tip a piece stands still on one corner for a moment, and half a second of that was taken for rest: one fall in 230 of the two dining chairs (a full gate found it, round 60)
	var tips: Array = []
	for k in 21:
		var u := _alone("classic_pile", 100 + k)
		u.fall(-1.0)
		u._bodies[0].angular_velocity = -(2.16 + 0.002 * k)
		tips.append(u)
	await _until_they_lie(tips)
	how = _how_they_lie(tips)
	check(how[1].is_empty() and tips.all(func(u): return not u._fallen.is_empty()), "the spins that left a chair standing on the point of its back: not any more (%d of %d do)" % [how[1].size(), tips.size()])
	for u in tips:
		u.get_parent().free()
	# but one that leans on the other chair is at rest, whatever it stands on
	var lean := _alone("classic_pile", 150)
	lean.fall(-1.0)
	lean._bodies[0].angular_velocity = -2.15
	await _until_they_lie([lean])
	var way: float = lean._fallen[0][2] if not lean._fallen.is_empty() else 0.0
	check(absf(way + 0.71) < 0.1 and lean._t < 2.5, "one that leans against the other chair is left to it (%.2f, at rest in %.1f s)" % [way, lean._t])
	lean.get_parent().free()
	# and every loose piece there is, stood by hand on each of its corners with its weight straight above it
	var stood: Array = []
	for n in Upheaval.table():
		if not Upheaval.table()[n]["falls"]:
			continue
		for i in Upheaval.table()[n]["pieces"].filter(func(q): return q["loose"])[0]["hull"].size():
			var u := _alone(n, 200 + stood.size())
			u.position.x = 60.0                             # (room for it to go over either way: the pile on its left, the end of the room on its right, both further off than it is long)
			u.fall(1.0)
			var b: RigidBody2D = u._bodies[0]
			var corner: Vector2 = b.get_child(1).shape.points[i]
			b.transform = Transform2D(-PI / 2.0 - (-corner).angle(), Vector2(95.0, -corner.length() - 0.05))
			b.linear_velocity = Vector2.ZERO
			b.angular_velocity = 0.0
			stood.append(u)
	await _until_they_lie(stood)
	how = _how_they_lie(stood)
	check(stood.size() >= 50 and how[1].is_empty() and stood.all(func(u): return not u._fallen.is_empty()), "a piece stood on any corner of it comes down on a side (%d corners; %s did not)" % [stood.size(), str(how[1])])
	for u in stood:
		u.get_parent().free()
