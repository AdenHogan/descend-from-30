extends Node

# ROOMS TURNED OVER (round 58; scripts/upheaval.gd, tools/art/upheaval.py). Real flats, both kinds of room (planned and baked):
#   where    only behind a door that stood open or was broken in; never on floor 30, in the tutorial's flats, or in a burnt one; the same again on every visit and in every run
#   clear    over a sweep of flats: no mess over a search spot, a step-up spot, a hiding place, a body or the balcony, all of it inside the room, every piece at home there
#   still    walking past, and time, never touch a pile; running through it brings the loose piece down, onto the floor, heard as far as running, and it lies there on the next visit and in a save
# Run: godot --headless res://tests/upheaval_test.tscn   [-- --only=where,clear,still,fall]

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


func _test_clear() -> void:
	var rooms := 0
	var messes := 0
	var planned := 0
	var bad: Array = []
	var kinds := {}
	for n in range(26):
		_game(1000 + n * 37)
		WorldState.current_run = 1 + n % 3
		var apt := _apt(3 + n, 1 + n % 4, WorldState.DoorState.OPEN if n % 3 else WorldState.DoorState.BREACHED)
		if not Upheaval.turned_over(apt):
			continue
		var r = await _room()
		var layout: Array = WorldState.get_apartment_layout(apt)
		rooms += layout.size()
		for u in _messes(r):
			messes += 1
			kinds[u.mess] = true
			var m: Node2D = u.get_parent()
			var slot := int(u.key.split(":")[1])
			var t: Dictionary = Upheaval.table()[u.mess]
			var half: float = float(t["w"]) / 2.0
			var box := Rect2(u.position.x - half, u.position.y - float(t["h"]), half * 2.0, float(t["h"]))
			var who := "%s %s in a %s at %d" % [apt, u.mess, layout[slot], int(u.position.x)]
			if m.get_children().any(func(c): return c.has_meta("furniture")):
				planned += 1
			if not (layout[slot] in t["rooms"]):
				bad.append(who + ": not at home")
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
			if WorldState.is_balcony_slot(apt, slot) and box.position.x < 96.0:
				bad.append(who + ": in front of the balcony doors")
		r.free()
		await get_tree().process_frame
	for b in bad.slice(0, 6):
		print("        ", b)
	check(bad.is_empty(), "nothing in anything's way over %d messes in %d rooms (%d faults)" % [messes, rooms, bad.size()])
	check(messes >= 12 and planned >= 3 and messes - planned >= 3, "and the sweep met enough of them, planned rooms and baked (%d planned, %d baked)" % [planned, messes - planned])
	check(kinds.size() >= 7, "of %d different kinds" % kinds.size())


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


## Every pile that falls, both ways, in worlds of their own: what was on top ends on the floor, at rest on both sides of its middle (never balanced on a corner), inside the room.
func _test_fall() -> void:
	_game(9)
	var all: Array = []
	for n in Upheaval.table():
		if not Upheaval.table()[n]["falls"]:
			continue
		for d in [-1.0, 1.0, -1.0, 1.0]:
			var vp := SubViewport.new()
			vp.size = Vector2i(16, 16)
			add_child(vp)
			var u := Upheaval.new()
			u.mess = n
			u.key = "fall:%d" % all.size()
			u.live = true
			u.position = Vector2(120.0, 121.0)
			vp.add_child(u)
			u.fall(d)
			all.append(u)
	for i in range(300):
		await get_tree().physics_frame
		if all.all(func(u): return not u._fallen.is_empty()):
			print("        settled after ", i)
			break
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
	check(all.size() >= 30, "every pile that falls, both ways (%d falls)" % all.size())
	check(high.size() <= all.size() / 8, "what was on top ends on the floor (%s did not)" % str(high))
	check(tipsy.is_empty(), "and lies on a side or against what it fell off, never balanced on a corner (%s)" % str(tipsy))
	check(out.is_empty(), "inside the room")
