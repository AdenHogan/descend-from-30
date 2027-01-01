extends Node

# LOW THINGS ARE SEARCHED FROM A CROUCH (round 87, owner: "if a node is low, then the player must crouch to scavenge it... it needs to have the animation at least"). The real search key at the real
# maintenance room's crate: down, hands in, up again. Something at a shelf's height is searched standing, and a thing lifted off the floor is a dip.

var failures := 0


func check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func _ready() -> void:
	await get_tree().process_frame
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.has_backpack = true
	WorldState.current_floor = 27
	WorldState.is_scavenge_mode = true
	SettingsManager.last_device = "kbm"
	var m = load("res://scenes/maintenance.tscn").instantiate()
	add_child(m)
	for i in range(20):
		await get_tree().physics_frame
	var p = m.get_node("Player")
	var crate = m.get_node("anchor_maint_a")
	WorldState.set_anchor_item(m.apartment_id, "anchor_maint_a", "037")
	p.global_position.x = crate.global_position.x
	for i in range(6):
		await get_tree().physics_frame
	var ov = p.get_node_or_null("HandDrawnOverlay")
	check(ov != null and not p.is_crouching, "(setup) they stand at the crate")
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_SPACE
		ev.pressed = down
		Input.parse_input_event(ev)
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(WorldState.loot_open and p.is_crouching, "the search key at a crate: they go down to it (open %s)" % WorldState.loot_open)
	check(ov.pose == &"crouch_down", "...and are seen to (%s)" % ov.pose)
	await get_tree().create_timer(ov.clip_seconds(&"crouch_down") + 0.15).timeout
	await get_tree().physics_frame
	check(ov.pose in [&"crouch_grab_up", &"crouch_grab"], "then the hands go in (%s)" % ov.pose)
	m.get_node("LootUI")._close(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(not p.is_crouching and ov.pose == &"crouch_down" and p._dip_depth() > 0.5, "shut, nothing taken: they get up again, and are seen to (%s, %.2f)" % [ov.pose, p._dip_depth()])
	await get_tree().create_timer(0.8).timeout
	check(ov.pose == &"", "...and are left standing")
	# at a shelf's height: on their feet
	var shelf := Node2D.new()
	m.add_child(shelf)
	shelf.global_position = p.global_position + Vector2(8.0, -14.0)
	p.face_search_node(shelf)
	check(not p.is_crouching, "a shelf is searched standing")
	p.is_crouching = true
	shelf.global_position.y = p.global_position.y - 30.0
	p.face_search_node(shelf)
	check(not p.is_crouching, "...and from a crouch they stand up to it")
	# one press off the floor: a dip, and walking off cuts it short
	await get_tree().create_timer(0.6).timeout
	p.dip_for(p.global_position.y - 20.0)
	check(p._dip_t == 0.0, "nothing high is dipped for")
	p.dip_for(p.global_position.y + 25.0)
	await get_tree().create_timer(0.2).timeout
	check(not p.is_crouching and ov.pose == &"crouch_down" and p._dip_depth() > 0.7, "off the floor: down for it (%.2f)" % p._dip_depth())
	Input.action_press("move_left")
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(ov.pose == &"", "...and moving off ends it")
	Input.action_release("move_left")
	m.free()
	await get_tree().process_frame
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)
