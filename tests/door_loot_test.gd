extends Node

# WHAT A DOOR IS WORTH (owner 2026-12-22; WorldState.DOOR_LOOT / door_was): a flat's loot follows the door it had before the player broke in.
#   the record    tearing down, forcing, unlocking, dropping in by the balcony all leave the first state on record; it survives a save; a new game clears it
#   the odds      real pools: weapons and building items thinner behind open doors, thicker behind barricades; crowbars never thinner; floors 28-29 not thinned
#   the flat      real rooms: a torn-down barricade always leaves at least one piece of gear, the same one on a second visit, never a second once taken

var failures := 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== door loot test ===")
	await get_tree().process_frame
	_test_record()
	_test_odds()
	await _test_flat()
	await _test_first_weapon()
	WorldState.new_game()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _fresh(seed_: int = 77) -> void:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.master_seed = seed_
	WorldState.current_run = 1


func _door(apt: String, state: int) -> void:
	WorldState.get_door_state(apt)
	WorldState.door_was.erase(apt)
	WorldState.door_states[apt] = state


func _test_record() -> void:
	print("[the record]")
	_fresh()
	var D = WorldState.DoorState
	_door("1201", D.BARRICADED_LOCKED)
	WorldState.set_door_state("1201", D.SHUT_LOCKED)           # the barricade comes down...
	WorldState.set_door_state("1201", D.OPEN)                  # ...and the lock is forced
	check(WorldState.get_door_state("1201") == D.OPEN and WorldState.door_loot_tier("1201") == "barricaded", "a barricade torn down and a lock forced: still a barricaded flat's loot")
	_door("1202", D.SHUT_LOCKED)
	WorldState.set_door_state("1202", D.OPEN)
	_door("1203", D.SHUT_FORCEABLE)
	WorldState.set_door_state("1203", D.OPEN)
	_door("1204", D.OPEN)
	WorldState.set_door_state("1204", D.OPEN)
	_door("1205", D.BARRICADED_FORCEABLE)
	check([WorldState.door_loot_tier("1202"), WorldState.door_loot_tier("1203"), WorldState.door_loot_tier("1204"), WorldState.door_loot_tier("1205")] == ["locked", "shut", "open", "barricaded"],
		"a forced lock, a forced door, an open door and a standing barricade each read as themselves")
	_door("1105", D.BARRICADED_FORCEABLE)
	WorldState.door_states["1205"] = D.OPEN
	WorldState.current_floor = 12
	var hit := ""
	for apt in ["1201", "1202", "1203", "1204", "1205"]:
		var below := WorldState.balcony_below(apt)
		if below != "":
			_door(below, D.BARRICADED_FORCEABLE)
			WorldState.descend_from_balcony(apt)
			hit = below
			break
	check(hit == "" or WorldState.door_loot_tier(hit) == "barricaded", "dropping in by the balcony keeps it on record (%s)" % hit)
	var js = JSON.parse_string(JSON.stringify(WorldState.door_was))
	WorldState.save_game("res://scenes/building_floors.tscn", false)
	WorldState.door_was = {}
	WorldState.load_game()
	check(js is Dictionary and WorldState.door_loot_tier("1201") == "barricaded" and WorldState.door_loot_tier("1202") == "locked", "a save and a load keep it")
	WorldState.door_states["1201"] = D.BREACHED
	check(WorldState.door_loot_tier("1201") == "breached", "a door that is breached now is a breach, whatever it was")
	WorldState.new_game()
	check(WorldState.door_was.is_empty(), "a new game clears it")


## Copies of weapons / building items / junk / crowbars a door's pools hold over every room type.
func _pools(apt: String, state: int) -> Dictionary:
	_door(apt, state)
	var n := {"weapon": 0, "build": 0, "junk": 0, "crow": 0, "fuse": 0}
	for rt in ["bedroom", "bathroom", "kitchen", "dining_room", "living_room", "study"]:
		for k in 120:
			for id in WorldState.get_items_for_anchor("n%d" % k, apt, rt):
				var d: Dictionary = ItemData.get_item(id)
				n["weapon"] += 1 if d.get("is_weapon", false) else 0
				n["build"] += 1 if WorldState.is_building_item(id) and not id in ["035", "020"] else 0
				n["junk"] += 1 if d.get("is_junk", false) else 0
				n["fuse"] += 1 if id == "020" else 0
				n["crow"] += 1 if id == "035" else 0
	return n


func _test_odds() -> void:
	print("[the odds]")
	_fresh()
	var D = WorldState.DoorState
	for id in ["020", "035", "019", "034", "036", "018"]:
		check(WorldState.is_building_item(id), "%s is a building item" % ItemData.get_item(id).get("name", id))
	check(not WorldState.is_building_item("002") and not WorldState.is_building_item("006") and not WorldState.is_building_item("025"), "a hammer, bandages and a magazine are not")
	var plain := _pools("1001", D.BREACHED)
	var open := _pools("1001", D.OPEN)
	var bar := _pools("1001", D.BARRICADED_LOCKED)
	check(open["weapon"] >= plain["weapon"] * 0.95 and open["weapon"] <= plain["weapon"] * 1.05, "an open door's weapons are the plain odds (%d of %d copies; halved until 2026-12-26)" % [open["weapon"], plain["weapon"]])
	check(bar["weapon"] > plain["weapon"] * 1.8 and bar["build"] > plain["build"] * 2.7, "a barricade doubles them, and holds three times the building items (%d / %d, %d / %d)" % [bar["weapon"], plain["weapon"], bar["build"], plain["build"]])
	check(bar["junk"] < plain["junk"] * 0.5 and bar["junk"] > 0, "...and under half the junk (%d of %d)" % [bar["junk"], plain["junk"]])
	check(open["crow"] >= plain["crow"] * 0.95 and bar["crow"] > plain["crow"] * 2.5, "a crowbar is never rarer behind an open door (%d of %d; %d behind a barricade)" % [open["crow"], plain["crow"], bar["crow"]])
	check(open["fuse"] < plain["fuse"] * 0.4 and bar["fuse"] > plain["fuse"] * 1.5 and bar["fuse"] < plain["fuse"] * 2.0, "fuses move behind barricades (%d open, %d plain, %d barricaded)" % [open["fuse"], plain["fuse"], bar["fuse"]])
	var top_open := _pools("2901", D.OPEN)
	var top_plain := _pools("2901", D.BREACHED)
	check(absf(float(top_open["weapon"] - top_plain["weapon"])) <= 0.02 * top_plain["weapon"], "floor 29's open doors are not thinned (%d of %d)" % [top_open["weapon"], top_plain["weapon"]])


func _gear_nodes(apt: String) -> Array:
	var out: Array = []
	for key in WorldState.anchor_items:
		if str(key).begins_with(apt + ":") and not str(key).contains(":dead_") and WorldState.is_gear_item(str(WorldState.anchor_items[key])):
			out.append(str(key) + "=" + str(WorldState.anchor_items[key]))
	out.sort()
	return out


func _visit(apt: String) -> void:
	WorldState.current_apartment_id = apt
	WorldState.current_floor = int(apt.left(apt.length() - 2))
	WorldState.spawn_source = ""
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	await get_tree().process_frame
	await get_tree().process_frame
	room.queue_free()
	await get_tree().process_frame


func _test_flat() -> void:
	print("[the flat]")
	var D = WorldState.DoorState
	var empty := 0
	var stocked := 0
	var changed := 0
	var again := 0
	var rolled := 0
	for k in 40:
		_fresh(900 + k)
		var apt := "%d0%d" % [4 + (k * 5) % 25, 1 + k % 5]
		_door(apt, D.BARRICADED_FORCEABLE)
		WorldState.set_door_state(apt, D.SHUT_FORCEABLE)
		WorldState.set_door_state(apt, D.OPEN)
		await _visit(apt)
		var first := _gear_nodes(apt)
		empty += 1 if first.is_empty() else 0
		if first.size() != 1:
			continue
		stocked += 1
		await _visit(apt)
		changed += 1 if _gear_nodes(apt) != first else 0
		var node: String = first[0].split("=")[0].split(":")[1]
		WorldState.set_anchor_item(apt, node, "")
		WorldState.mark_anchor_searched(apt, node)
		await _visit(apt)
		again += 1 if not _gear_nodes(apt).is_empty() else 0
		var before: Array = WorldState.flat_stock.get(apt, []).duplicate()
		WorldState.master_seed += 7919                              # what a rest does to the seed
		await _visit(apt)
		rolled += 1 if WorldState.flat_stock.get(apt, []) != before else 0
	check(empty == 0, "40 barricaded flats: every one holds a piece of gear (%d do not)" % empty)
	check(stocked >= 4 and changed == 0, "a second visit finds the same one (%d flats with exactly one, %d changed)" % [stocked, changed])
	check(rolled == 0, "a rest (a new seed) never deals a second guaranteed piece (%d)" % rolled)
	check(again == 0, "...and once it is taken no other appears (%d)" % again)


## Every character after the tutorial finds one plain weapon in an open flat on floor 30, whatever the one before them took; once taken it is gone.
func _test_first_weapon() -> void:
	print("[the first weapon, floor 30]")
	var none: Array = []
	var twice: Array = []
	for k in 8:
		_fresh(900 + k)
		for run in [1, 2, 3]:
			WorldState.current_run = run
			var apt: String = WorldState.opening_arm_flat()
			if apt == "":
				none.append([k, run, "no flat"])
				continue
			await _visit(apt)
			var had: Array = WorldState.flat_stock.get("arm:%d" % run, [])
			if had.is_empty() or WorldState.get_anchor_item(apt, had[0]) != had[1] or not ItemData.get_item(str(had[1])).get("is_weapon", false) or WorldState.is_anchor_searched(apt, had[0]):
				none.append([k, run, had])
				continue
			WorldState.clear_anchor_item(apt, had[0])                  # taken...
			WorldState.mark_anchor_searched(apt, had[0])
			for key in WorldState.anchor_items.keys():                 # ...and the whole flat stripped after it
				if str(key).begins_with(apt + ":"):
					WorldState.mark_anchor_searched(apt, str(key).get_slice(":", 1))
					WorldState.anchor_items.erase(key)
			await _visit(apt)
			if WorldState.get_anchor_item(apt, had[0]) != "":
				twice.append([k, run])
	check(none.is_empty(), "three characters in eight buildings each find one, the stripped flat included (%s)" % [none])
	check(twice.is_empty(), "...and never a second once it is taken (%s)" % [twice])
	WorldState.is_first_run = true
	check(WorldState.opening_arm_flat() == "", "the tutorial hands out its own")
	WorldState.is_first_run = false
