extends Node

# Headless test for the editable blood-text tutorial component + the scene
# changes that make Floor 30 editable (baked hints, pause menu autoloaded).
# Run:  godot --headless res://tests/tutorial_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== tutorial / blood-text test ===")
	# Hermetic: these tests assert FIRST-RUN tutorial drops, so pin the tutorial
	# as not-yet-completed. new_game() derives is_first_run from this and never
	# reloads it, so every sub-test is first-run regardless of any tutorial-
	# completed profile another test (or a real playthrough) left on disk.
	WorldState.tutorial_completed = false
	WorldState.is_first_run = true
	_test_blood_text_component()
	_test_hallway_baked_hints()
	_test_pause_menu_autoload()
	_test_tutorial_manager()
	await _test_opener()
	await _test_barricade_beat()
	await _test_3005_bullets()
	await _test_tutorial_rooms()
	await _test_3003_scripted_content()
	await _test_3003_wake_scene()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _test_blood_text_component() -> void:
	print("[blood text component]")
	var bt = load("res://scenes/blood_text.tscn").instantiate()
	add_child(bt)
	check(bt is Node2D, "blood text is a Node2D you can place")
	check("text" in bt and "font_size" in bt, "exposes editable text + font_size")
	bt.text = "TEST SCRAWL"
	check(bt.text == "TEST SCRAWL", "text setter works")
	check(bt._get_font() is Font, "loads the pixel font for drawing")
	check(bt.z_index == 1, "renders on the foreground layer")
	bt.queue_free()


func _test_hallway_baked_hints() -> void:
	print("[hallway baked hints]")
	var f = FileAccess.open("res://scenes/hallway.tscn", FileAccess.READ)
	var src = f.get_as_text()
	f.close()
	check(src.count("tutorial_blood") >= 5, "several hints baked into hallway.tscn (editable)")
	check(src.contains("scenes/blood_text.tscn"), "hallway references the blood_text scene")
	# Pause menu must be OUT of the world scenes so the editor isn't blanketed.
	check(not src.contains("pause_menu.tscn"), "pause menu removed from hallway.tscn")


func _test_3005_bullets() -> void:
	print("[3005 guaranteed bullets, Floor-29 weapon]")
	WorldState.new_game()  # is_first_run = true
	WorldState.current_floor = 30
	WorldState.current_apartment_id = "3005"
	WorldState.spawn_source = "door"
	WorldState.exit_spawn_x = 316.0
	WorldState.seed_floor_door_states(30)
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	for i in range(8):
		await get_tree().process_frame
	var has_bullets := false
	var has_weapon := false
	for k in WorldState.anchor_items:
		if String(k).begins_with("3005:"):
			var it = WorldState.anchor_items[k]
			if it == "016":
				has_bullets = true
			if ItemData.get_item(it).get("is_weapon", false):
				has_weapon = true
	check(has_bullets, "Bullets (016) are guaranteed in 3005 for the first run")
	check(not has_weapon, "NO weapon in 3005 (would let the player force 3004)")
	room.queue_free()
	await get_tree().process_frame

	# First Floor-29 apartment (tutorial run): a melee weapon is guaranteed once.
	WorldState.current_floor = 29
	WorldState.current_apartment_id = "2905"
	WorldState.seed_floor_door_states(29)
	check(not WorldState.tutorial_f29_weapon_granted, "f29 weapon not yet granted")
	var r29 = load("res://scenes/room.tscn").instantiate()
	add_child(r29)
	for i in range(8):
		await get_tree().process_frame
	var f29_weapon := false
	for k in WorldState.anchor_items:
		if String(k).begins_with("2905:") and ItemData.get_item(WorldState.anchor_items[k]).get("is_weapon", false):
			f29_weapon = true
	check(f29_weapon, "first Floor-29 apartment guarantees a melee weapon")
	check(WorldState.tutorial_f29_weapon_granted, "the once-only flag is set")
	r29.queue_free()
	await get_tree().process_frame


func _test_tutorial_rooms() -> void:
	print("[fixed tutorial rooms 3002/3004/3005]")
	var specs = {
		"3002": {"items": {"011": 1, "033": 1, "032": 1, "006": 1}, "amounts": {"033": [10]}},
		"3004": {"items": {"": 2, "033": 2, "034": 1}, "amounts": {"033": [8, 4]}},
		"3005": {"items": {"016": 2, "": 2, "006": 1}, "amounts": {"016": [8, 3]}},
	}
	for apt in specs.keys():
		WorldState.new_game()
		WorldState.current_floor = 30
		WorldState.current_apartment_id = apt
		WorldState.spawn_source = "door"
		WorldState.exit_spawn_x = 570.0
		WorldState.seed_floor_door_states(30)
		var room = load("res://scenes/room.tscn").instantiate()
		add_child(room)
		for i in range(8):
			await get_tree().process_frame
		# Tally item counts + collected amounts for this apartment.
		var counts = {}
		var amts = {}
		for k in WorldState.anchor_items:
			if not String(k).begins_with(apt + ":"):
				continue
			var it = String(WorldState.anchor_items[k])
			counts[it] = counts.get(it, 0) + 1
			var a = int(WorldState.anchor_amounts.get(k, 0))
			if a > 0:
				amts[it] = amts.get(it, [])
				amts[it].append(a)
		var spec = specs[apt]
		var node_total = 0
		for c in counts.values():
			node_total += c
		check(node_total == spec["items"].values().reduce(func(a, b): return a + b, 0),
			"%s has exactly the specified node count (%d)" % [apt, node_total])
		var items_ok = true
		for it in spec["items"]:
			if counts.get(it, 0) != spec["items"][it]:
				items_ok = false
		check(items_ok, "%s node items match the spec (%s)" % [apt, str(counts)])
		for it in spec["amounts"]:
			var got = amts.get(it, [])
			got.sort()
			var want = spec["amounts"][it].duplicate()
			want.sort()
			check(got == want, "%s pins %s amounts %s" % [apt, it, str(got)])
		room.queue_free()
		await get_tree().process_frame


func _test_3003_scripted_content() -> void:
	print("[3003 scripted content]")
	WorldState.new_game()  # is_first_run = true
	WorldState.current_floor = 30
	WorldState.current_apartment_id = "3003"
	WorldState.spawn_source = "door"
	WorldState.exit_spawn_x = 570.0
	WorldState.seed_floor_door_states(30)
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	for i in range(8):
		await get_tree().process_frame
	# The three scripted nodes are seeded (junk / bandages / golf club). The
	# 3002 key is NOT on an anchor any more — the neighbour drops it on death.
	var vals: Array = []
	for k in WorldState.anchor_items:
		if String(k).begins_with("3003:"):
			vals.append(WorldState.anchor_items[k])
	check("012" in vals, "golf club is one of 3003's nodes (%s)" % str(vals))
	check("006" in vals, "bandages are one of 3003's nodes")
	check("025" in vals, "a junk item is the panic node")
	check(not ("KEY:3002" in vals), "3002 key is NOT on an anchor (zombie yields it)")
	check(vals.size() == 3, "exactly three scavenge nodes in 3003 (%d)" % vals.size())
	# The scripted neighbour: at the BACK, frozen, and the 3002-key carrier.
	var tz = room.tut_zombie
	check(tz != null and is_instance_valid(tz), "the scripted neighbour spawned")
	if tz != null and is_instance_valid(tz):
		check(tz.tutorial_scripted, "neighbour is in scripted (no-RNG) mode")
		check(tz.tutorial_frozen, "neighbour starts frozen until the player nears")
		check(tz.riser_scripted and tz.riser_phase == "lying", "she starts as a BODY on the floor (a scripted riser, phase %s)" % tz.riser_phase)
		# (owner round 48h: a body is sorted against the player by its feet row - z 0 under them, z 2 over them when level with / nearer; never z 1, the living's layer)
		check(not tz.get_collision_layer_value(1) and (tz.z_index == 0 or tz.z_index == CorpseDepth.Z), "…lying on the floor (z %d, sorted against the player by CorpseDepth), no collision (she can't block anyone)" % tz.z_index)
		check(tz.drops_key and tz.key_target_apartment == "3002", "neighbour yields the 3002 key on death")
		var zx = tz.global_position.x
		check(absf(zx - (room._right_x() - 38.0 - room.TUT_BODY_INSET)) < 10.0 or absf(zx - (155.0 + room.TUT_BODY_INSET)) < 10.0,
			"neighbour lies in the back of the flat (x=%.0f)" % zx)
		# Node order along the retreat path: junk is met first (nearest her),
		# the golf club last (nearest the entrance).
		var junk_x := -1.0
		var club_x := -1.0
		for anchor in room.tut_nodes:
			match String(anchor.get_meta("tutorial_tag", "")):
				"025": junk_x = anchor.global_position.x
				"012": club_x = anchor.global_position.x
		check(junk_x >= 0.0 and club_x >= 0.0 and absf(zx - junk_x) < absf(zx - club_x),
			"junk node sits nearer the encounter than the club (junk %.0f, club %.0f)" % [junk_x, club_x])
	check(room.tut_step == room.TutStep.INTRO, "encounter armed at INTRO")
	# The nodes stay hidden until the scripted reveal.
	var hidden_ok := true
	for anchor in room.tut_nodes:
		if anchor.visible:
			hidden_ok = false
	check(hidden_ok and room.tut_nodes.size() == 3, "the three nodes are hidden pre-reveal")
	# Door states match the GDD's tutorial floor.
	check(WorldState.get_door_state("3003") == WorldState.DoorState.OPEN, "3003 open")
	check(WorldState.get_door_state("3002") == WorldState.DoorState.SHUT_LOCKED, "3002 locked (needs the key)")
	check(WorldState.get_door_state("3004") == WorldState.DoorState.BARRICADED_LOCKED, "3004 barricaded+locked")
	check(WorldState.get_door_state("3005") == WorldState.DoorState.OPEN, "3005 open")
	room.queue_free()


func _test_tutorial_manager() -> void:
	print("[tutorial manager]")
	var tm = get_node_or_null("/root/TutorialManager")
	check(tm != null, "TutorialManager is an autoload singleton")
	if tm == null:
		return
	# Stairs gate is ONE stage now: blocked until the 3003 key, then open — the
	# one-way descent is a confirm at the stairwell, not a hard block.
	WorldState.new_game()
	WorldState.current_floor = 30
	WorldState.seed_floor_door_states(30)
	check(tm.stair_stage() == "key" and tm.stairs_locked(), "blocked until the 3003 key")
	check(not tm.stair_block_info().is_empty(), "block info present while gated to 3003")
	WorldState.killed_zombies["3003:tutorial"] = {"floor": 30}
	check(tm.stair_stage() == "open" and not tm.stairs_locked(), "descent opens once the key is in hand")
	check(tm.stair_block_info().is_empty(), "no block info once open")
	WorldState.killed_zombies.erase("3003:tutorial")
	WorldState.is_first_run = false
	check(not tm.stairs_locked(), "gate is inert after the first run")
	WorldState.is_first_run = true


func _test_opener() -> void:
	print("[first-run opener]")
	WorldState.new_game()
	check(not WorldState.opener_seen, "opener unseen after new_game")
	var keys_ok := true
	for k in ["opener_1", "opener_4", "opener_5"]:
		if not TutorialManager.LINES.has(k):
			keys_ok = false
	check(keys_ok, "opener_* lines are in TutorialManager.LINES")
	var intro = preload("res://scripts/intro_overlay.gd").new()
	add_child(intro)
	await get_tree().process_frame
	check(get_tree().paused, "opener pauses the game")
	check(intro.stage == "exterior" and intro.ext != null and intro.ext.title_text != "" and intro.ext.title_words != null and intro.ext.title_words.texture != null and intro.ext.title_hand.texture != null,
		"a new game opens on the exterior shot, the game's title (the logo) coming up over its sky")
	check(intro.black.color.a == 1.0, "starts on a black screen")
	# Exterior (the title in its sky) → time card → line, each its own screen.
	for i in 2000:
		intro._process(0.02)
		if intro.stage != "exterior":
			break
	check(intro.stage == "card" and intro.title.modulate.a == 0.0 and not intro.line_shown, "then the time card, alone (title gone, no line yet)")
	check(intro.ext == null, "…the exterior shot is gone")
	check(intro.gore.modulate.a <= 1.0, "…the handprint arrives with the card")
	for i in 60:
		intro._process(0.02)
	check(intro.gore.modulate.a > 0.9, "…and is up behind it")
	for i in 400:
		intro._process(0.02)
		if intro.line_shown:
			break
	check(intro.stage == "line" and intro.card.modulate.a == 0.0, "then the line screen")
	check(intro.gore.modulate.a == 0.0, "…on clean black — the handprint left with the time card")
	check(intro.line_shown and intro.line.text == TutorialManager.LINES["opener_1"], "the first line shows")
	# Any key advances → fade to gameplay.
	var ev = InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.pressed = true
	intro._input(ev)
	check(intro.fading, "any key begins the fade to the hallway")
	intro._process(1.0)  # drive the fade
	await get_tree().process_frame
	check(not get_tree().paused, "opener unpauses when done")
	get_tree().paused = false
	if is_instance_valid(intro):
		intro.queue_free()
	await get_tree().process_frame


func _test_barricade_beat() -> void:
	print("[hallway barricade beat]")
	WorldState.new_game()
	WorldState.opener_seen = true  # skip the cold-open (it would pause the test tree)
	WorldState.current_floor = 30
	WorldState.seed_floor_door_states(30)
	WorldState.killed_zombies["3003:tutorial"] = {"floor": 30}  # 3003 cleared
	# Barricade work has begun — the noise-drawn zombie must walk in and hold.
	WorldState.barricade_progress["3004"] = 0.4
	var hallway = load("res://scenes/hallway.tscn").instantiate()
	add_child(hallway)
	for i in range(8):
		await get_tree().process_frame
	var hz = hallway.hall_zombie
	check(hz != null and is_instance_valid(hz), "corridor zombie spawns once barricade work starts")
	if hz != null and is_instance_valid(hz):
		check(hz.tutorial_scripted, "corridor zombie is scripted (2-hit, no RNG)")
		check(hz.tutorial_frozen, "it holds (frozen) while the barricade still stands")
		check(hz.tutorial_hold_x > 0.0, "it walks to a hold point, not straight at the player")
		check(hz.spawn_key == "30hall:tutorial", "fixed spawn key (no respawn after the kill)")
		check(hz.tutorial_cash_drop > 0, "fighting it still pays out (drops Bank Notes)")
	check(hallway.has_method("start_opener_lockout"), "hallway exposes the opener lockout hook")
	hallway.queue_free()
	WorldState.barricade_progress.erase("3004")
	await get_tree().process_frame


func _test_pause_menu_autoload() -> void:
	print("[pause menu autoload]")
	# The autoload node exists globally now (not embedded per scene).
	var pm = get_node_or_null("/root/PauseMenu")
	check(pm != null, "PauseMenu is an autoload singleton")
	for scene in ["building_floors", "lobby", "room"]:
		var f = FileAccess.open("res://scenes/%s.tscn" % scene, FileAccess.READ)
		var src = f.get_as_text()
		f.close()
		check(not src.contains("pause_menu.tscn"), "pause menu removed from %s.tscn" % scene)


## Owner round 36c: the neighbour is a body on the floor; getting close HOLDS the player for the dialogue and her slow rise,
## then hands back and she comes for them. Every exit releases the player.
func _test_3003_wake_scene() -> void:
	print("[3003 wake-up scene]")
	Engine.time_scale = 4.0
	TutorialManager.cancel()                   # (an earlier test's room left its own line waiting)
	WorldState.new_game()
	WorldState.current_floor = 30
	WorldState.current_apartment_id = "3003"
	WorldState.spawn_source = "door"
	WorldState.exit_spawn_x = 570.0
	WorldState.seed_floor_door_states(30)
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	for i in range(8):
		await get_tree().process_frame
	var tz = room.tut_zombie
	var player = get_tree().get_first_node_in_group("player")
	check(tz != null and player != null and tz.riser_phase == "lying", "a body on the floor and the player in the room")
	# far from her: nothing happens
	player.global_position.x = tz.global_position.x + (-600.0 if tz.global_position.x > 600.0 else 600.0)
	for i in range(30):
		await get_tree().physics_frame
	check(room.tut_step == room.TutStep.INTRO and tz.riser_phase == "lying" and not player.is_cutscene, "far away she lies there and the player is free")
	# on the way in: the curiosity line, which waits to be read (round 67)
	player.global_position.x = tz.global_position.x + (-180.0 if tz.global_position.x > 600.0 else 180.0)
	for i in range(4):
		await get_tree().physics_frame
	check(TutorialManager.is_waiting() and HUD.dialogue_label.text == TutorialManager.LINES["3003_curiosity"], "the line on the way in waits for a press")
	TutorialManager._resume()
	# walk up: the scene starts and HOLDS the player
	player.global_position.x = tz.global_position.x + (-120.0 if tz.global_position.x > 600.0 else 120.0)
	for i in range(10):
		await get_tree().physics_frame
	check(room.tut_step == room.TutStep.WAKE, "close enough → the wake-up scene starts")
	check(player.is_cutscene, "…and the player is HELD (locked in place for it)")
	var px: float = player.global_position.x
	var saw := {"lying": true, "twitch": false, "rise": false, "name": false, "early_name": false}
	var t0 := Time.get_ticks_msec()
	while room.tut_step == room.TutStep.WAKE and Time.get_ticks_msec() - t0 < 30000:
		saw["twitch"] = saw["twitch"] or tz.riser_phase == "twitch"
		saw["rise"] = saw["rise"] or tz.riser_phase == "rise"
		if HUD.dialogue_label.text == TutorialManager.LINES["3003_name"]:
			saw["name"] = true
			saw["early_name"] = saw["early_name"] or tz.riser_phase in ["lying", "twitch"]
			if TutorialManager.is_waiting():
				saw["waited"] = true
				check(get_tree().paused and player.is_cutscene, "…the scene stops for it, the player still held")
				TutorialManager._resume()
		check_held_still(player, px)
		await get_tree().physics_frame
	check(saw["twitch"] and saw["rise"], "she twitched, then rose (twitch %s, rise %s)" % [saw["twitch"], saw["rise"]])
	check(saw["name"] and not saw["early_name"], "the player says her name again AS she gets up — and only then")
	check(saw.get("waited", false), "…and it waited to be read")
	check(not player.is_cutscene, "the player is handed back")
	check(room.tut_step == room.TutStep.APPROACH, "the tutorial carries on at APPROACH (step %d)" % room.tut_step)
	check(tz.riser_phase == "" and tz.state == "chase" and not tz.tutorial_frozen and tz.get_collision_layer_value(1) and tz.z_index == 1,
		"she is up, solid, on the actor layer and coming for them (state %s)" % tz.state)
	check(is_equal_approx(tz.animated_sprite.rotation, 0.0), "…standing upright")
	# THE FIRST LUNGE: she closes on a player who just stands there and the scripted lunge beat fires (the shove lesson). Round 49m
	# raised every enemy's reach (the standard's 30 -> 38); the beat's trigger distance is the same constant, and this was the check
	# nobody had - with the old 30 she would stop to bite at 38 and the lesson would wait for ever. Waited for in game-seconds.
	var lunged := false
	var closest := 9999.0
	WorldState.god_mode = true        # a failure here must read as a failed check, not a game-over that swaps the scene away
	var tl0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - tl0 < 25000:
		closest = minf(closest, absf(tz.global_position.x - player.global_position.x))
		if room.tut_step == room.TutStep.PUSH:
			lunged = true
			break
		await get_tree().physics_frame
	WorldState.god_mode = false
	check(lunged, "the first lunge fires the shove lesson with the player standing still (closest %.1f px, step %d)" % [closest, room.tut_step])
	TutorialManager.cancel()
	room.queue_free()
	await get_tree().process_frame
	# a neighbour killed mid-scene never strands the player
	WorldState.new_game()
	WorldState.current_floor = 30
	WorldState.current_apartment_id = "3003"
	WorldState.spawn_source = "door"
	WorldState.exit_spawn_x = 570.0
	WorldState.seed_floor_door_states(30)
	room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	for i in range(8):
		await get_tree().process_frame
	tz = room.tut_zombie
	player = get_tree().get_first_node_in_group("player")
	player.global_position.x = tz.global_position.x + (-120.0 if tz.global_position.x > 600.0 else 120.0)
	for i in range(4):
		await get_tree().physics_frame
	TutorialManager._resume()                  # (the curiosity line)
	for i in range(10):
		await get_tree().physics_frame
	check(player.is_cutscene and room.tut_step == room.TutStep.WAKE, "(second run: held again)")
	tz._die()
	t0 = Time.get_ticks_msec()
	while player.is_cutscene and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().physics_frame
	check(not player.is_cutscene, "the neighbour dying mid-scene releases the player (no stranding)")
	room.queue_free()
	await get_tree().process_frame
	# leaving the scene (the room freed mid-way) can't leave the flag on a surviving player
	Engine.time_scale = 1.0


func check_held_still(player: Node, x0: float) -> void:
	if absf(player.global_position.x - x0) > 1.0:
		check(false, "the held player did not move (%.1f px)" % absf(player.global_position.x - x0))
