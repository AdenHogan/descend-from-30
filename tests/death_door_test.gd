extends Node
## NOBODY WALKS AWAY FROM THEIR OWN DEATH, AND NO WORK DOES ITSELF (round 57). A dead character answers no press and leaves by no door (the game over used to be lost with the freed player),
## the last seconds of a dying one do not run out behind a black fade, a save made in the death beat still ends the run, a blow / the pack / a lost tool stops work at a flat's door, and a
## leave that falls in the last fade-in is held, not dropped.

var fails: int = 0


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		fails += 1


func _ready() -> void:
	var stub := Node.new()                                  # (scene changes free the current scene, not this test)
	get_tree().root.add_child.call_deferred(stub)
	await get_tree().process_frame
	get_tree().current_scene = stub
	await _dead_at_a_door()
	await _the_next_character_opens_doors()
	await _dying_behind_black()
	await _saved_in_the_beat()
	await _no_menu_between_places()
	await _work_at_a_door()
	await _leave_in_the_fade()
	_a_save_is_whole()
	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _floor(f: int):
	WorldState.new_game()
	WorldState.set_tutorial_completed(true)
	WorldState.is_first_run = false
	WorldState.current_floor = f
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	WorldState.stair_spawn_side = WorldState.canonical_stair_arrival_side(f)
	WorldState.seed_floor_door_states(f)
	get_tree().change_scene_to_file("res://scenes/building_floors.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		z.queue_free()
	await get_tree().process_frame
	return get_tree().get_first_node_in_group("player")


## Round 57: a menu opened in the death beat (or behind a fade, or mid-pan) could save half a crossing or leave the death behind.
func _no_menu_between_places() -> void:
	print("[no menu between places]")
	var p = await _floor(20)
	HUD.show_hud()
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	for how in ["dead", "fade", "stairs", "balcony"]:
		p.is_dead = how == "dead"
		Transition.busy = how == "fade"
		StairPan.panning = how == "stairs"
		BalconyPan.panning = how == "balcony"
		Game._input(esc)
		check(not PauseMenu.visible and not get_tree().paused, "%s: Esc opens no menu" % how)
		HUD.open_character_panel()
		check(not HUD.character_panel.visible, "%s: nor does the journal open" % how)
		PauseMenu.toggle(false)
	p.is_dead = false
	Transition.busy = false
	StairPan.panning = false
	HUD.open_character_panel()                              # the journal's key and the stairs' in one frame: the crossing waits under the open book, and the book must still shut
	StairPan.panning = true
	Game._input(esc)
	check(not HUD.character_panel.visible and not get_tree().paused, "a journal already open when a crossing begins still closes")
	StairPan.panning = false
	BalconyPan.panning = false
	Game._input(esc)
	check(PauseMenu.visible, "and in play it opens as ever")
	Game._input(esc)
	check(not PauseMenu.visible and not get_tree().paused, "and closes")


func _door(state: int):
	for d in get_tree().current_scene.get_children():
		if d.has_method("_attempt_barricade_removal") and not d.is_maintenance:
			WorldState.door_states[d.apartment_id] = state
			d.current_state = state
			d._apply_door_state()
			var p = get_tree().get_first_node_in_group("player")
			p.global_position.x = d.global_position.x
			d.player_nearby = true
			return d
	return null


func _dead_at_a_door() -> void:
	print("[a dead character leaves by no door]")
	var p = await _floor(18)
	var d = _door(WorldState.DoorState.OPEN)
	check(d != null and InteractArbiter.answers(d), "(setup) alive, the open door answers the press")
	p.is_dead = true
	check(not InteractArbiter.answers(d), "dead, nothing answers a press")
	d._enter_apartment()                                    # (a click goes straight here)
	Transition.to_scene("res://scenes/room.tscn")           # (and this is any other way out)
	for i in 60:
		await get_tree().process_frame
	check(is_instance_valid(p) and get_tree().current_scene.scene_file_path.ends_with("building_floors.tscn"), "they are still where they fell: the game over has someone to come for")
	check(not WorldState.interaction_handled, "...and the doors are not left locked for the next character")
	var kit: int = WorldState.inventory.size()
	WorldState.add_to_inventory("002")
	p.health_state = p.HealthState.DYING
	p.use_item(WorldState.inventory.size() - 1)
	check(WorldState.inventory.size() >= kit, "(nothing is used up by the dead)")
	p.is_dead = false


## Round 65b, a playtest: "in run 3 she couldn't open any doors. Could listen, but E to open did not work." The character before had died in a flat with something just searched, and the
## search's own "this press is spent" flag, which doors read too, went into the next run still on: no door on floor 30 answered. The real path: search, die there, the next run, the KEY.
func _the_next_character_opens_doors() -> void:
	for run in [1, 2]:
		print("[the character after run %d can open a door]" % run)
		await _floor(18)
		WorldState.current_run = run
		var home: String = ""
		for d in get_tree().current_scene.get_children():
			if d.has_method("_attempt_barricade_removal") and not d.is_maintenance:
				home = d.apartment_id
		WorldState.current_apartment_id = home
		WorldState.spawn_source = "door"
		get_tree().change_scene_to_file("res://scenes/room.tscn")
		for i in 6:
			await get_tree().process_frame
		var node = null
		for a in get_tree().current_scene.interactables:
			if is_instance_valid(a) and a.visible and a.has_method("try_interact"):
				node = a
		check(node != null, "(setup) the flat has something to search")
		WorldState.is_scavenge_mode = true
		node.try_interact()
		check(WorldState.interaction_handled, "(setup) searching it spends the press")
		WorldState.advance_run()
		WorldState.opener_seen = true                       # (the cold open is not what is on trial)
		get_tree().change_scene_to_file("res://scenes/hallway.tscn")
		for i in 6:
			await get_tree().process_frame
		var p = get_tree().get_first_node_in_group("player")
		var door = null
		for d in get_tree().get_nodes_in_group("door_interact"):
			if not d._is_sealed() and door == null:
				door = d
		WorldState.door_states[door.apartment_id] = WorldState.DoorState.OPEN
		door._apply_door_state()
		p.global_position.x = door.global_position.x
		for i in 6:
			await get_tree().physics_frame
		check(door.player_nearby and InteractArbiter.answers(door), "(setup) run %d: at an open door, nothing nearer" % (run + 1))
		WorldState.current_apartment_id = ""
		Input.action_press("interact")
		await get_tree().physics_frame
		await get_tree().process_frame
		Input.action_release("interact")
		check(WorldState.current_apartment_id == door.apartment_id and p.is_cutscene, "run %d: [interact] opens it" % (run + 1))
		for i in 200:                                          # (through the door and the fade, so nothing is left half-way)
			await get_tree().process_frame
			if get_tree().current_scene != null and get_tree().current_scene.scene_file_path.ends_with("room.tscn") and not Transition.busy:
				break
		check(get_tree().current_scene.scene_file_path.ends_with("room.tscn"), "...and they are inside")


func _dying_behind_black() -> void:
	print("[the last seconds do not run out behind a fade]")
	var p = await _floor(18)
	p.is_dying = true
	p.dying_timer = 0.05
	Transition.busy = true
	for i in 12:
		await get_tree().physics_frame
	check(not p.is_dead, "held while the screen is changing")
	Transition.busy = false
	for i in 12:
		await get_tree().physics_frame
	check(p.is_dead, "...and they run out when it is not")


func _saved_in_the_beat() -> void:
	print("[a save made in the death beat still ends the run]")
	await _floor(18)
	var p0 = get_tree().get_first_node_in_group("player")
	WorldState.player_health = p0.HealthState.DYING
	WorldState.is_dying = false
	WorldState.dying_timer = 0.0
	get_tree().change_scene_to_file("res://scenes/building_floors.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	var p = get_tree().get_first_node_in_group("player")
	check(p.is_dying or p.is_dead, "health at its last step always means dying: no one stands there unable to live or die")
	p.is_dying = false
	WorldState.player_health = 0


func _work_at_a_door() -> void:
	print("[work at a flat's door stops when the hands leave it]")
	var p = await _floor(18)
	WorldState.is_scavenge_mode = true
	WorldState.stamina = WorldState.get_max_stamina()
	var d = _door(WorldState.DoorState.BARRICADED_FORCEABLE)
	for stop in ["is_hit", "is_dead", "is_cutscene", "is_rolling", "is_attacking"]:
		d._attempt_barricade_removal()
		var going: bool = d.is_removing_barricade
		p.set(stop, true)
		d._process(0.01)
		p.set(stop, false)
		check(going and not d.is_removing_barricade, "%s: the boards are let go" % stop)
	d._attempt_barricade_removal()
	p.pack_phase = "open"
	d._process(0.01)
	p.pack_phase = ""
	check(not d.is_removing_barricade, "the pack: the boards are let go")
	p.is_dead = true
	d._attempt_barricade_removal()
	check(not d.is_removing_barricade, "the dead do not start")
	p.is_dead = false
	d.is_forcing = false
	var bat := ItemInstance.new()
	bat.setup("001")
	d = _door(WorldState.DoorState.SHUT_FORCEABLE)
	WorldState.inventory.clear()
	WorldState.inventory.append(bat)
	d._begin_force(false, bat)
	d._process(0.01)
	check(d.is_forcing, "(setup) forcing with a tool in the pack")
	WorldState.inventory.clear()
	d._process(0.01)
	check(not d.is_forcing, "the tool leaving the pack stops the forcing")


func _a_save_is_whole() -> void:
	print("[a save is swapped in whole]")
	var path: String = WorldState.slot_save_path()
	WorldState.save_game("res://scenes/building_floors.tscn", false)
	var before: String = FileAccess.get_file_as_string(path)
	var half := FileAccess.open(path + ".part", FileAccess.WRITE)          # (the crash: a save cut off half way)
	half.store_string(before.left(200))
	half.close()
	check(WorldState.load_game() != "", "a save cut off half way leaves the last one good")
	WorldState.save_game("res://scenes/building_floors.tscn", false)
	check(not FileAccess.file_exists(path + ".part") and WorldState.load_game() != "", "...and the next one takes its place, nothing left over")
	WorldState.delete_save()


func _leave_in_the_fade() -> void:
	print("[a way out taken in the last moment of a fade-in is held, not dropped]")
	await _floor(18)
	Transition.to_scene("res://scenes/building_floors.tscn")
	while Transition.busy and not Transition.get("revealing") == true:
		await get_tree().process_frame
	check(Transition.busy and Transition.revealing, "(setup) the new scene is fading in")
	Transition.to_scene("res://scenes/maintenance.tscn")
	for i in 200:
		await get_tree().process_frame
		if not Transition.busy and get_tree().current_scene != null and get_tree().current_scene.scene_file_path.ends_with("maintenance.tscn"):
			break
	check(get_tree().current_scene.scene_file_path.ends_with("maintenance.tscn"), "the second change follows the first")
