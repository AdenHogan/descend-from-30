extends Node

# TWO KEYS (round 84, owner: "when I have an item I want to search or take, but then it's right in front of a hiding spot... the game prioritises hide"): while scavenging, SPACE searches and takes and E hides,
# opens and talks. A drop lying at a wardrobe, and a real flat's search node with a hiding place on top of it: each key does its own thing and neither does the other's.

const SPOT_X := 600.0

var failures: int = 0


func check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func _ready() -> void:
	await get_tree().process_frame
	await _test_drop_at_a_wardrobe()
	await _test_blow()
	await _test_node_in_a_flat()
	_test_bindings()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _setup() -> void:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.has_backpack = true
	WorldState.god_mode = true
	WorldState.dev_survivors = 0
	SettingsManager.last_device = "kbm"


func _clear(world: Node) -> void:
	for g in ["zombie", "survivor"]:
		for z in get_tree().get_nodes_in_group(g):
			if world.is_ancestor_of(z):
				z.free()


func _corridor() -> Node:
	_setup()
	var quiet := 12
	for f in [12, 14, 10, 16, 8, 18, 6]:
		if WorldState.fire_intensity(f) < 0:
			quiet = f
			break
	WorldState.current_floor = quiet
	WorldState.seed_floor_door_states(quiet)
	WorldState.is_scavenge_mode = true
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	_clear(bf)
	for m in get_tree().get_nodes_in_group(InteractArbiter.GROUP):          # (a flat's open door would answer E too, and which doors are open is the seed's)
		if bf.is_ancestor_of(m) and m.get_script() == load("res://scripts/door.gd"):
			m.monitoring = false
	return bf


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
		await get_tree().physics_frame


## A real key, down and up, through the whole input path (so the key shared with Attack is both at once, as it is for a player).
func _key(code: int) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(2)


func _pill(owner_node: Node) -> String:
	var e = HUD._world_prompts.get(owner_node.get_instance_id())
	return "" if e == null or not e["panel"].visible or e["panel"].modulate.a < 0.5 else String(e["line"].text)


func _spot(world: Node, at: Vector2) -> StealthSpot:
	var s := StealthSpot.new()
	s.piece_id = "wardrobe_wood"
	s.noun = "wardrobe"
	s.verb = "Hide"
	s.how = "inside"
	s.noise = 40.0
	s.half_w = 23.0
	s.prompt_lift = 70.0
	world.add_child(s)
	s.global_position = at
	return s


func _drop_at(world: Node, x: float) -> Node:
	var d = load("res://scenes/world_drop.tscn").instantiate()
	d.item_id = "001"
	world.add_child(d)
	d.global_position = Vector2(x, 405.0)
	return d


func _test_drop_at_a_wardrobe() -> void:
	print("[A drop lying at a wardrobe]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	var spot := _spot(bf, Vector2(SPOT_X, 419.0))
	var drop = _drop_at(bf, SPOT_X + 14.0)
	p.global_position = Vector2(SPOT_X, 386.0)
	await _frames(6)
	check(_pill(spot).contains("[E] Hide"), "the wardrobe asks for E ('%s')" % _pill(spot))
	check(_pill(drop).contains("[Space] Take"), "the drop asks for Space ('%s')" % _pill(drop))
	await _key(KEY_SPACE)
	await _frames(4)
	check(not is_instance_valid(drop) or drop.is_queued_for_deletion(), "Space takes the drop")
	check(p.hide_spot == null and WorldState.is_scavenge_mode and not p.is_switching_mode, "...and neither hides nor swings")
	drop = _drop_at(bf, SPOT_X + 2.0)
	await _frames(6)
	await _key(KEY_E)
	await _frames(4)
	check(p.hide_spot == spot and is_instance_valid(drop) and not drop.is_queued_for_deletion(), "E hides, though the drop is the nearer of the two, and the drop stays")
	await _key(KEY_SPACE)
	check(p.hide_spot == spot and is_instance_valid(drop) and not drop.is_queued_for_deletion(), "Space in the wardrobe does nothing")
	if p.hide_spot != null:
		p.leave_hide()
	await _frames(40)
	spot.free()
	await _frames(4)
	await _key(KEY_E)
	await _frames(4)
	check(not is_instance_valid(drop) or drop.is_queued_for_deletion(), "with nothing else there, E still picks a thing up")
	# combat: one key for both again, and the prompt says so
	WorldState.is_scavenge_mode = false
	drop = _drop_at(bf, SPOT_X + 2.0)
	await _frames(6)
	check(_pill(drop).contains("[E] Take"), "in combat the same drop asks for E ('%s')" % _pill(drop))
	WorldState.is_scavenge_mode = true
	await _frames(3)
	check(_pill(drop).contains("[Space] Take"), "...and for Space again the moment the stance is back ('%s')" % _pill(drop))
	bf.free()
	await get_tree().process_frame


func _test_blow() -> void:
	print("[Space with nothing to search]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	WorldState.add_to_inventory("001", 1)
	for i in range(WorldState.inventory.size()):
		if WorldState.get_instance_at(i).get_data().get("is_weapon", false):
			HUD.selected_slot = i
	check(p._selected_weapon_instance() != null, "(setup) a weapon in hand")
	p.global_position = Vector2(SPOT_X, 386.0)
	await _frames(4)
	await _key(KEY_SPACE)
	check(WorldState.is_scavenge_mode and not p.is_switching_mode, "nothing near: no weapon comes out by mistake")
	var z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	bf.add_child(z)
	z.global_position = Vector2(SPOT_X + 90.0, 370.0)
	await _frames(2)
	await _key(KEY_SPACE)
	check(p.is_switching_mode or not WorldState.is_scavenge_mode, "one of them near: the same key draws and strikes")
	bf.free()
	await get_tree().process_frame


func _test_node_in_a_flat() -> void:
	print("[A search spot in a real flat, with a hiding place on top of it]")
	var tried := 0
	for n in range(1, 9):
		_setup()
		WorldState.current_floor = 24
		WorldState.seed_floor_door_states(24)
		WorldState.current_apartment_id = str(2400 + n)
		WorldState.is_scavenge_mode = true
		var room = load("res://scenes/room.tscn").instantiate()
		add_child(room)
		await _frames(6)
		_clear(room)
		var p = room.get_node("Player")
		var node = null
		for a in room.interactables:
			if is_instance_valid(a) and a.visible and a.back_spot == null and not a.has_meta("ruin_scrap") and a.name != WorldState.GUN_CABINET_ANCHOR:
				node = a
				break
		if node == null:
			room.free()
			await get_tree().process_frame
			continue
		tried += 1
		p.global_position.x = node.global_position.x
		var spot := _spot(room, Vector2(node.global_position.x, p.global_position.y + 33.0))
		await _frames(8)
		check(_pill(node).contains("[Space] Search") and _pill(spot).contains("[E]"), "both are named, each with its key ('%s', '%s')" % [_pill(node), _pill(spot)])
		await _key(KEY_SPACE)
		check(WorldState.loot_open and p.hide_spot == null, "Space opens the search")
		var t := 0
		while WorldState.loot_open and t < 400:         # ...and Space again takes what it found
			t += 1
			if t % 20 == 0:
				await _key(KEY_SPACE)
			await get_tree().process_frame
			if t == 200:
				get_tree().get_first_node_in_group("loot_ui")._close(false)
		check(not WorldState.loot_open and WorldState.is_scavenge_mode and not p.is_switching_mode, "tapping Space through it ends the search and never turns into a swing")
		await _frames(30)
		await _key(KEY_E)
		await _frames(3)
		check(p.hide_spot != null and not WorldState.loot_open, "E there hides")
		room.free()
		await get_tree().process_frame
		break
	check(tried > 0, "a flat with a search spot was found")


func _test_bindings() -> void:
	print("[The bindings]")
	SettingsManager._set_defaults()
	SettingsManager.apply()
	check(SettingsManager.bindings["search"][0] == "k:Space" and SettingsManager.bindings["attack"][1] == "k:Space", "Space is both, out of the box")
	var r: Dictionary = SettingsManager.rebind_slot("search", 0, "k:E")
	check(bool(r["ok"]) and (r["swapped"] as Array).is_empty() and SettingsManager.bindings["interact"][0] == "k:E", "search can go back on E without taking it from interact")
	WorldState.is_scavenge_mode = true
	check(not InteractArbiter.apart(), "...and then one key answers by distance, as before")
	r = SettingsManager.rebind_slot("search", 0, "k:C")
	check((r["swapped"] as Array) == ["crouch_toggle"], "any other key is swapped as usual (%s)" % str(r["swapped"]))
	SettingsManager.reset_defaults()
