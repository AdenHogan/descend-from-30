extends Node

# Headless test for ONE HIDING PLACE TO A STRETCH OF FLOOR (round 53h, docs/STEALTH_SPACES.md "One place to a stretch"). The owner, on a screenshot of an armchair's and a sofa's prompts
# stacked in one spot: "Having two hide options is a bit too much in such a close setting. We need a rule where a hide spot supersedes other potential spots, meaning we don't have
# multiple places overlapping so closely. One module realistically can have a hide spot, but obviously not necessarily always."
#   1. the rule as a pure function (Stealth.crowds / pick_spots): rank, order, the room, the gap, the boundary on both sides, shuffles, idempotence
#   2. the table: every place has a rank, the ladder holds, and the check that says so FAILS on a table that breaks it
#   3. the rule on real spots (StealthSpot.supersede on a stub flat built with the real add_for / add_doorway)
#   4. the rule on REAL flats (the room build): never two places in a room, never two closer than SPOT_GAP, never two prompts at one spot of floor — and the rule fires, so the sweep is not vacuous
#   godot --headless res://tests/hide_spot_test.tscn -- --n=24

var failures: int = 0
const REACH := 10.0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _arg(name: String, default: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return default


func _ready() -> void:
	print("=== hide spot test ===")
	AllyCombat.performative = false
	_test_the_rule()
	_test_the_table()
	await _test_real_spots()
	await _test_real_flats(int(_arg("n", "24")))
	print("=== ", "ALL PASSED" if failures == 0 else "%d FAILED" % failures, " (%d failures) ===" % failures)
	get_tree().quit(0 if failures == 0 else 1)


## A candidate place: `x` = its middle, `half` = half its width; the stretch it is offered over is the width plus the walk-up reach either side.
func _c(rank: int, x: float, half: float, module: int, order: int = 0) -> Dictionary:
	return {"rank": rank, "x0": x - half - REACH, "x1": x + half + REACH, "module": module, "order": order}


# --- 1. the rule ---------------------------------------------------------------------------------------------------------------------------

func _test_the_rule() -> void:
	print("[The rule as a pure function]")
	check(Stealth.SPOT_GAP >= 40.0, "the gap is at least a body and a half of floor (%.0f px)" % Stealth.SPOT_GAP)
	# the owner's screenshot: a sofa and an armchair in one room
	var pair := [_c(2, 100.0, 50.0, 0, 0), _c(1, 200.0, 30.0, 0, 1)]
	check(Stealth.pick_spots(pair) == [0], "a sofa and an armchair in one room: the sofa stays, the armchair is only furniture")
	check(Stealth.pick_spots([pair[1], pair[0]]) == [1], "…whichever order they are listed in")
	check(Stealth.pick_spots([_c(1, 100.0, 30.0, 0, 0), _c(1, 400.0, 30.0, 0, 1)]) == [0], "two places in one room stay one even a long way apart (one room, one place)")
	# ranks: a wardrobe beats a bath beats a sofa beats an armchair beats a doorway
	var chain := [_c(0, 120.0, 20.0, -1, 0), _c(1, 130.0, 30.0, 1, 1), _c(2, 140.0, 50.0, 2, 2), _c(3, 150.0, 40.0, 3, 3), _c(4, 160.0, 20.0, 4, 4)]
	check(Stealth.pick_spots(chain) == [4], "the wardrobe (4) beats a bath (3), a sofa (2), an armchair (1) and a doorway (0) all within a few px of it")
	var rev := chain.duplicate()
	rev.reverse()
	check(Stealth.pick_spots(rev) == [0], "…and the same when they are listed the other way round")
	# ties keep the first by order — the planner's, which is seeded
	check(Stealth.pick_spots([_c(1, 100.0, 30.0, 0, 5), _c(1, 160.0, 30.0, 0, 3)]) == [1], "a tie keeps the one with the lower order, not the one listed first")
	check(Stealth.pick_spots([_c(1, 100.0, 30.0, 0, 3), _c(1, 160.0, 30.0, 0, 5)]) == [0], "…and the other way round")
	# the gap, in different rooms: the stretches are measured, and the boundary is exact on both sides
	var gap: float = Stealth.SPOT_GAP
	var a := _c(2, 100.0, 50.0, 0, 0)                            # offered over 40..160
	var just_apart := _c(2, 160.0 + gap + 40.0, 30.0, 1, 1)       # offered from 160 + gap exactly
	var just_close := _c(2, 160.0 + gap - 0.5 + 40.0, 30.0, 1, 1)
	check(float(just_apart["x0"]) - float(a["x1"]) == gap, "(setup) the two stretches are exactly SPOT_GAP apart")
	check(Stealth.pick_spots([a, just_apart]) == [0, 1], "two places in different rooms exactly SPOT_GAP apart both stay")
	check(Stealth.pick_spots([a, just_close]) == [0], "…and half a pixel closer, one goes")
	var overlap := _c(1, 150.0, 30.0, 1, 1)
	check(Stealth.pick_spots([a, overlap]) == [0], "two stretches that overlap in different rooms: the better one stays")
	# a doorway (between two rooms) against pieces
	var door := _c(0, 353.0, 20.0, -1, 9)                          # offered over 323..383
	check(Stealth.pick_spots([door, _c(4, 440.0, 20.0, 1, 0)]) == [1], "a wardrobe whose stretch starts 27 px past a doorway's: the wardrobe, not the doorway")
	check(Stealth.pick_spots([door, _c(1, 383.0 + gap + 40.0, 30.0, 1, 0)]) == [0, 1], "…an armchair SPOT_GAP past it: both stay")
	check(Stealth.pick_spots([door, _c(0, 353.0 + 240.0, 20.0, -1, 10)]) == [0, 1], "two doorways a room apart both stay")
	check(Stealth.pick_spots([]).is_empty(), "nothing offered, nothing kept")
	check(Stealth.pick_spots([_c(2, 100.0, 50.0, 0, 0)]) == [0], "a lone place is always kept")
	# a place that crowds only a LOSER stays (the loser was dropped first, so it takes nothing with it)
	var left := _c(4, 100.0, 20.0, 0, 0)
	var middle := _c(3, 190.0, 20.0, 1, 1)                          # crowds both (gap 60 - REACH...)
	var right := _c(2, 280.0, 20.0, 2, 2)
	middle["x0"] = float(left["x1"]) + 10.0
	middle["x1"] = float(right["x0"]) - 10.0
	check(Stealth.pick_spots([left, middle, right]) == [0, 2], "a place beside two others, crowding both: the best of them stays, and the far one stays too once the middle one is gone")
	# pure: the same answer every time, whatever order, and no kept place crowds another
	var pool: Array = []
	for i in range(14):
		pool.append(_c(i % 5, 60.0 + float(i) * 37.0, 15.0 + float(i % 4) * 10.0, floori(float(i) / 3.0), i))
	var first: Array = Stealth.pick_spots(pool)
	check(first == Stealth.pick_spots(pool), "the same candidates give the same places every time")
	var orders := []
	for k in first:
		orders.append(int(pool[k]["order"]))
	var shuffled := pool.duplicate()
	for rot in range(1, 5):
		shuffled.push_back(shuffled.pop_front())
		var kept2: Array = Stealth.pick_spots(shuffled)
		var orders2 := []
		for k in kept2:
			orders2.append(int(shuffled[k]["order"]))
		orders2.sort()
		var o1 := orders.duplicate()
		o1.sort()
		check(orders2 == o1, "listing them in another order keeps the same places (rotation %d: %s)" % [rot, str(o1)])
	var clean := true
	for i in first:
		for j in first:
			if i != j and Stealth.crowds(pool[i], pool[j]):
				clean = false
	check(clean and first.size() >= 2, "no two kept places crowd each other (%d kept of %d)" % [first.size(), pool.size()])
	var again: Array = []
	for k in first:
		again.append(pool[k])
	check(Stealth.pick_spots(again).size() == again.size(), "…so picking again from what is kept loses nothing")
	# the pool must have made the rule do something, or the checks above prove nothing
	check(first.size() < pool.size(), "(setup) the pool of %d places really did crowd (%d kept)" % [pool.size(), first.size()])


# --- 2. the table --------------------------------------------------------------------------------------------------------------------------

func _test_the_table() -> void:
	print("[Every place has a rank, and the ladder holds]")
	var lib: Dictionary = FurniturePlanner.data().get("items", {})
	check(Stealth.hide_rule_problems().is_empty(), "the table, as it is, has no problems (%s)" % str(Stealth.hide_rule_problems()))
	var rk := func(id: String) -> int: return int(Stealth.HIDE_PIECES[id]["rank"])
	check(rk.call("wardrobe_wood") > rk.call("bath") and rk.call("bath") > rk.call("sofa") and rk.call("sofa") > rk.call("armchair") and rk.call("armchair") > int(Stealth.WALL_HIDE["rank"]),
		"a wardrobe (%d) outranks a bath (%d), a sofa (%d), an armchair (%d) and the wall beside a doorway (%d)" % [rk.call("wardrobe_wood"), rk.call("bath"), rk.call("sofa"), rk.call("armchair"), int(Stealth.WALL_HIDE["rank"])])
	check(rk.call("sofa") == rk.call("loveseat") and rk.call("wardrobe_wood") == rk.call("wardrobe_mirror") and rk.call("wardrobe_wood") == rk.call("wardrobe_small"), "…and pieces of one kind rank alike")
	# the check can fail: a good piece with a bad rank, each for what is wrong with it
	var good: Dictionary = Stealth.HIDE_PIECES["sofa"].duplicate()
	for bad in [["no rank", null], ["rank 0", 0], ["a negative rank", -1], ["a fractional rank", 2.5], ["a text rank", "high"]]:
		var d := good.duplicate()
		if bad[1] == null:
			d.erase("rank")
		else:
			d["rank"] = bad[1]
		var one: Array = Stealth.hide_rule_problems({"sofa": d}, lib)
		check(str(one).contains("rank"), "a sofa with %s is refused for it (%s)" % [bad[0], str(one.slice(0, 1))])
	# the ladder: an enclosed place must beat one that only covers you
	var table := {"wardrobe_wood": Stealth.HIDE_PIECES["wardrobe_wood"].duplicate(), "sofa": Stealth.HIDE_PIECES["sofa"].duplicate()}
	table["sofa"]["rank"] = 4
	check(str(Stealth.hide_rule_problems(table, lib)).contains("outrank"), "a sofa as good as a wardrobe breaks the ladder (a place that encloses you must win)")
	table["sofa"]["rank"] = 5
	check(str(Stealth.hide_rule_problems(table, lib)).contains("outrank"), "…and a sofa better than one does too")
	table["sofa"]["rank"] = 2
	check(Stealth.hide_rule_problems(table, lib).is_empty(), "…and the ladder as it should be is accepted")
	var bath_table := {"bath": Stealth.HIDE_PIECES["bath"].duplicate(), "armchair": Stealth.HIDE_PIECES["armchair"].duplicate()}
	bath_table["armchair"]["rank"] = 3
	check(str(Stealth.hide_rule_problems(bath_table, lib)).contains("outrank"), "an armchair as good as a bath breaks the ladder too (the middle rung)")


# --- 3. real spots on a stub flat -----------------------------------------------------------------------------------------------------------

## A plan with just what StealthSpot.add_for reads (the module-local slot of each piece): `items` = [[id, x, w], ...].
func _plan(items: Array) -> Dictionary:
	var out: Array = []
	for it in items:
		out.append({"id": it[0], "x": it[1], "w": it[2], "y": 130, "file": String(it[0]) + "_a.png", "rect": Rect2(it[1], 80, it[2], 50)})
	return {"items": out}


func _stub_flat(layouts: Array) -> Dictionary:
	var room := Node2D.new()
	room.name = "StubFlat"
	add_child(room)
	var mods: Array = []
	for i in range(layouts.size()):
		var m := Node2D.new()
		m.name = "Module%d" % i
		m.position = Vector2(113.0 + 240.0 * float(i), 224.0)
		room.add_child(m)
		mods.append(m)
		StealthSpot.add_for(m, _plan(layouts[i]))
	return {"room": room, "mods": mods}


func _ids(room: Node) -> Array:
	var out: Array = []
	for c in room.get_children():
		for g in (c.get_children() if c is Node2D and not (c is StealthSpot) else []):
			if g is StealthSpot:
				out.append(g.piece_id)
		if c is StealthSpot:
			out.append(c.piece_id)
	return out


func _test_real_spots() -> void:
	print("[StealthSpot.supersede on real spots]")
	# the owner's screenshot: one room, a sofa and an armchair, 100 px apart
	var f := _stub_flat([[["sofa", 20, 100], ["armchair", 150, 60]]])
	var before: Array = _ids(f["room"])
	check(before.size() == 2, "(setup) add_for lays a place on both (%s)" % str(before))
	var dropped: Array = StealthSpot.supersede(f["room"], f["mods"])
	check(dropped == ["armchair"] and _ids(f["room"]) == ["sofa"], "the sofa stays and the armchair is dropped (kept %s, dropped %s)" % [str(_ids(f["room"])), str(dropped)])
	check(get_tree().get_nodes_in_group("stealth_spot").size() == 1, "…and the dropped place is gone from the tree, not just hidden (%d in the group)" % get_tree().get_nodes_in_group("stealth_spot").size())
	check(StealthSpot.supersede(f["room"], f["mods"]).is_empty(), "…and doing it again drops nothing")
	f["room"].free()
	await get_tree().process_frame
	# the armchair first in the plan: still the sofa
	f = _stub_flat([[["armchair", 20, 60], ["sofa", 100, 100]]])
	var d2: Array = StealthSpot.supersede(f["room"], f["mods"])
	check(d2 == ["armchair"] and _ids(f["room"]) == ["sofa"], "…whichever the planner laid first (kept %s)" % str(_ids(f["room"])))
	f["room"].free()
	await get_tree().process_frame
	# a wardrobe and an armchair in a bedroom: the wardrobe
	f = _stub_flat([[["armchair", 150, 60], ["wardrobe_wood", 20, 50]]])
	StealthSpot.supersede(f["room"], f["mods"])
	check(_ids(f["room"]) == ["wardrobe_wood"], "a wardrobe and an armchair in one room: the wardrobe (%s)" % str(_ids(f["room"])))
	f["room"].free()
	await get_tree().process_frame
	# next-door rooms: a sofa at the right end of one and an armchair at the left end of the next (the join is at x 353)
	f = _stub_flat([[["sofa", 120, 100]], [["armchair", 20, 60]]])
	var d3: Array = StealthSpot.supersede(f["room"], f["mods"])
	check(d3 == ["armchair"], "a sofa at the end of one room and an armchair at the start of the next crowd each other: the sofa stays (dropped %s)" % str(d3))
	f["room"].free()
	await get_tree().process_frame
	# far apart in two rooms: both stay
	f = _stub_flat([[["sofa", 10, 100]], [["armchair", 150, 60]]])
	var d4: Array = StealthSpot.supersede(f["room"], f["mods"])
	check(d4.is_empty() and _ids(f["room"]).size() == 2, "a sofa at the far end of one room and an armchair at the far end of the next are far enough apart: both stay (%s)" % str(_ids(f["room"])))
	f["room"].free()
	await get_tree().process_frame
	# a doorway beside a wardrobe: the wardrobe; beside nothing: the doorway
	f = _stub_flat([[["sofa", 10, 100]], [["wardrobe_wood", 20, 50]]])
	var xb: float = 113.0 + 240.0
	var door := StealthSpot.add_doorway(f["room"], xb, true, {"l": true, "r": true})
	var d5: Array = StealthSpot.supersede(f["room"], f["mods"])
	check(d5 == ["doorway"] and "wardrobe_wood" in _ids(f["room"]) and "sofa" in _ids(f["room"]), "a wardrobe just inside a doorway's room takes the doorway's place (dropped %s, kept %s)" % [str(d5), str(_ids(f["room"]))])
	check(not is_instance_valid(door), "…and the doorway's node is freed")
	f["room"].free()
	await get_tree().process_frame
	f = _stub_flat([[["sofa", 10, 100]], [["sofa", 140, 100]]])
	StealthSpot.add_doorway(f["room"], 113.0 + 240.0, true, {"l": true, "r": true})
	var d6: Array = StealthSpot.supersede(f["room"], f["mods"])
	check(d6.is_empty() and _ids(f["room"]).size() == 3, "a doorway with a sofa 130 px either side keeps its place (%s)" % str(_ids(f["room"])))
	f["room"].free()
	await get_tree().process_frame
	# a spot is its rank and its stretch
	f = _stub_flat([[["sofa", 20, 100]]])
	var sp: StealthSpot = null
	for c in f["mods"][0].get_children():
		if c is StealthSpot:
			sp = c
	var span: Vector2 = sp.reach_span()
	var stub := Node2D.new()
	f["room"].add_child(stub)
	stub.global_position = Vector2(span.x + 0.5, sp.global_position.y)
	var inside: bool = sp.in_reach(stub)
	stub.global_position.x = span.x - 0.5
	var outside: bool = sp.in_reach(stub)
	check(inside and not outside and sp.rank() == int(Stealth.HIDE_PIECES["sofa"]["rank"]), "a spot's offered stretch is exactly what in_reach accepts, and its rank is the table's")
	f["room"].free()
	await get_tree().process_frame


# --- 4. real flats -------------------------------------------------------------------------------------------------------------------------

## What is wrong with the hiding places a flat ended up with, written from the nodes in the tree (so it checks the room build and not supersede's own reading of them).
func _flat_problems(room: Node, flat_x: Vector2) -> Array:
	var out: Array = []
	var spots: Array = []
	for s in get_tree().get_nodes_in_group("stealth_spot"):
		if room.is_ancestor_of(s) and s is StealthSpot:
			spots.append(s)
	var per_room: Dictionary = {}
	for s in spots:
		if s.piece_id != "doorway":
			var key: String = str(s.get_parent().get_instance_id())
			per_room[key] = int(per_room.get(key, 0)) + 1
	for key in per_room:
		if int(per_room[key]) > 1:
			out.append("a room has %d hiding places" % int(per_room[key]))
	for i in range(spots.size()):
		for j in range(i + 1, spots.size()):
			var a: Vector2 = spots[i].reach_span()
			var b: Vector2 = spots[j].reach_span()
			var gap: float = maxf(a.x, b.x) - minf(a.y, b.y)
			if gap < Stealth.SPOT_GAP:
				out.append("%s and %s are %.0f px apart (SPOT_GAP %.0f)" % [spots[i].piece_id, spots[j].piece_id, gap, Stealth.SPOT_GAP])
	# no spot of floor offers two places at once: the real in_reach, walked along the flat
	var stub := Node2D.new()
	room.add_child(stub)
	var x: float = flat_x.x
	var worst := 0
	var at := 0.0
	while x <= flat_x.y:
		stub.global_position.x = x
		var n := 0
		for s in spots:
			if s.in_reach(stub):
				n += 1
		if n > worst:
			worst = n
			at = x
		x += 3.0
	stub.free()
	if worst > 1:
		out.append("%d prompts at once at x %.0f" % [worst, at])
	return out


func _test_real_flats(n: int) -> void:
	print("[Real flats: %d built]" % n)
	# the checker itself can fail: a stub flat with a sofa and an armchair 100 px apart and nobody to pick one is reported three ways
	var stub := _stub_flat([[["sofa", 20, 100], ["armchair", 100, 60]]])
	var bad: Array = _flat_problems(stub["room"], Vector2(113.0, 353.0))
	check(bad.size() == 3 and str(bad).contains("2 hiding places") and str(bad).contains("apart") and str(bad).contains("prompts at once"), "the sweep's own check can fail: a sofa and an armchair left crowding are reported as 2 places, too close, and 2 prompts at once (%s)" % str(bad))
	StealthSpot.supersede(stub["room"], stub["mods"])
	check(_flat_problems(stub["room"], Vector2(113.0, 353.0)).is_empty(), "…and pass once one is dropped")
	stub["room"].free()
	await get_tree().process_frame
	var flats := 0
	var with_spots := 0
	var kept_total := 0
	var dropped_total := 0
	var flats_dropping := 0
	var doorways_kept := 0
	var doorways_dropped := 0
	var piece_kinds: Dictionary = {}
	var faults := 0
	var floors := [25, 20, 14, 9, 22, 17, 11, 27, 19, 6, 24, 18, 13, 8, 5]
	var k := 0
	while flats < n and k < n * 4:
		var f: int = floors[k % floors.size()]
		var col: int = 1 + (k / floors.size()) % 5
		var apt := "%d0%d" % [f, col]
		WorldState.dev_seed = 20261020 + k * 31
		WorldState.new_game()
		WorldState.dev_seed = 0
		WorldState.is_first_run = false
		WorldState.is_scavenge_mode = false
		WorldState.current_apartment_id = apt
		WorldState.current_floor = f
		WorldState.spawn_source = ""
		k += 1
		var room = load("res://scenes/room.tscn").instantiate()
		add_child(room)
		for i in range(4):
			await get_tree().physics_frame
		flats += 1
		var lo: float = room.LEFT_WALL_X
		var hi: float = room.LEFT_WALL_X + room.MODULE_WIDTH * room._span
		var spots := 0
		for s in get_tree().get_nodes_in_group("stealth_spot"):
			if room.is_ancestor_of(s) and s is StealthSpot:
				spots += 1
				if s.piece_id == "doorway":
					doorways_kept += 1
				else:
					piece_kinds[s.piece_id] = int(piece_kinds.get(s.piece_id, 0)) + 1
		if spots > 0:
			with_spots += 1
		kept_total += spots
		dropped_total += room.hide_dropped.size()
		if not room.hide_dropped.is_empty():
			flats_dropping += 1
		for id in room.hide_dropped:
			if String(id) == "doorway":
				doorways_dropped += 1
		var why: Array = _flat_problems(room, Vector2(lo, hi))
		if not why.is_empty():
			faults += 1
			print("    flat %s (seed %d): %s" % [apt, 20261020 + (k - 1) * 31, "; ".join(PackedStringArray(why))])
		room.free()
		await get_tree().process_frame
	check(flats >= n, "(setup) %d flats built" % flats)
	check(faults == 0, "no flat has two places in one room, two closer than SPOT_GAP, or two prompts at one spot of floor (%d of %d flats at fault)" % [faults, flats])
	check(float(with_spots) >= float(flats) * 0.5, "…and most flats still have somewhere to hide (%d of %d)" % [with_spots, flats])
	check(dropped_total >= 1, "…and the rule really fires on real flats - or the sweep above proves nothing (%d places dropped in %d flats)" % [dropped_total, flats_dropping])
	print("    (%d places kept in %d flats, %d dropped in %d of them; %d doorway places kept, %d dropped; the pieces kept: %s)" % [kept_total, flats, dropped_total, flats_dropping, doorways_kept, doorways_dropped, str(piece_kinds)])
	# the same flat, built twice, keeps the same places
	var sig: Array = []
	for rep in range(2):
		WorldState.dev_seed = 20261020 + 3 * 31
		WorldState.new_game()
		WorldState.dev_seed = 0
		WorldState.is_first_run = false
		WorldState.is_scavenge_mode = false
		WorldState.current_apartment_id = "%d0%d" % [floors[3], 1]
		WorldState.current_floor = floors[3]
		WorldState.spawn_source = ""
		var room2 = load("res://scenes/room.tscn").instantiate()
		add_child(room2)
		for i in range(4):
			await get_tree().physics_frame
		var one: Array = []
		for s in get_tree().get_nodes_in_group("stealth_spot"):
			if room2.is_ancestor_of(s) and s is StealthSpot:
				one.append("%s@%d" % [s.piece_id, int(round(s.global_position.x))])
		one.sort()
		sig.append(one)
		room2.free()
		await get_tree().process_frame
	check(sig[0] == sig[1], "a flat built twice keeps the same places (%s)" % str(sig[0]))
