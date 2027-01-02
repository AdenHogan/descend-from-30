extends Node

# Headless test for the sound & listen system (docs/SOUND_STEALTH.md):
# noise radii, emit_noise range gating, listen report categories, kill
# subtraction, nearness determinism.
# Run:  godot --headless res://tests/listen_noise_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== listen & noise test ===")
	_test_noise_radii()
	_test_emit_noise()
	_test_categories()
	_test_apartment_report()
	await _test_near_line()
	_test_floor_below_report()
	_test_overlay()
	_test_listen_cancel()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _test_noise_radii() -> void:
	print("[noise radii]")
	var r = WorldState.NOISE_RADIUS
	check(r["crouch"] < r["scavenge"] and r["scavenge"] < r["walk"]
		and r["walk"] < r["run"] and r["run"] < r["door_work"]
		and r["door_work"] < r["gunshot"], "radii strictly ordered by loudness")


func _test_emit_noise() -> void:
	print("[emit_noise]")
	WorldState.new_game()
	var near = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	near.global_position = Vector2(100, 388)
	add_child(near)
	var far = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	far.global_position = Vector2(900, 388)
	add_child(far)
	WorldState.emit_noise(Vector2(50, 388), 120.0, 2.0)
	check(near.alert_timer > 0.0, "zombie inside radius hears the noise")
	check(far.alert_timer == 0.0, "zombie outside radius hears nothing")
	near.queue_free()
	far.queue_free()


func _test_categories() -> void:
	print("[categories]")
	check(WorldState._listen_category(0, false) == "none", "0 => none")
	check(WorldState._listen_category(1, false) == "one", "1 => one")
	check(WorldState._listen_category(2, false) == "few", "2 => few")
	check(WorldState._listen_category(3, false) == "few", "3 => few")
	check(WorldState._listen_category(4, false) == "many", "4 => many")
	check(WorldState._listen_category(10, false) == "many", "horde => many")
	check(WorldState._listen_category(4, true) == "big", "big flag wins")
	for cat in ["none", "one", "few", "many", "big"]:
		check(WorldState.LISTEN_LINES_APARTMENT.has(cat) and WorldState.LISTEN_LINES_BELOW.has(cat),
			"line exists for category " + cat)


func _test_apartment_report() -> void:
	print("[apartment report]")
	WorldState.new_game()
	WorldState.master_seed = 424242
	var apt = "2503"
	WorldState.current_floor = 25
	var raw_count = WorldState.get_apartment_zombie_count(apt)
	var report = WorldState.get_listen_report_for_apartment(apt)
	check(report["count"] == raw_count, "report count matches spawn seed (%d)" % raw_count)
	# The line depends on WHO is listening: The Super (exact_hearing — this seed casts him as run
	# 1) states the true number; everyone else hears the category line.
	var want_apt: String = WorldState._exact_listen_line(report["count"], "apartment") \
		if WorldState.has_trait_flag("exact_hearing") and not report["has_big"] \
		else WorldState.LISTEN_LINES_APARTMENT[report["category"]]
	check(report["line"] == want_apt, "line matches the listener's hearing (%s)" % WorldState.current_character())

	# Record a kill inside that apartment: the report must subtract it.
	if raw_count > 0:
		WorldState.killed_zombies["test:1"] = {
			"x": 0, "y": 0, "floor": 25, "scene": "res://scenes/room.tscn",
			"apartment_id": apt, "type": "standard",
		}
		var after = WorldState.get_listen_report_for_apartment(apt)
		check(after["count"] == raw_count - 1, "kill inside apartment reduces the read")
	else:
		check(report["category"] == "none", "empty apartment reads silent")

	# Hallway kills tagged with this apartment id must NOT reduce the read.
	WorldState.killed_zombies["test:2"] = {
		"x": 0, "y": 0, "floor": 25, "scene": "res://scenes/building_floors.tscn",
		"apartment_id": apt, "type": "standard",
	}
	var count_before = WorldState.get_listen_report_for_apartment(apt)["count"]
	WorldState.killed_zombies.erase("test:2")
	check(count_before == WorldState.get_listen_report_for_apartment(apt)["count"],
		"hallway kills don't distort the apartment read")

	var near_a = WorldState.get_listen_nearness("apartment", apt)
	var near_b = WorldState.get_listen_nearness("apartment", apt)
	check(near_a == near_b and near_a >= 0.0 and near_a <= 1.0,
		"nearness is stable and in [0,1]")


## Round 66: "text that says whether an enemy sounds close also". The words are checked against the REAL flat: the things standing in it and where the player comes in.
func _test_near_line() -> void:
	print("[how close to the door]")
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.master_seed = 5151
	WorldState.current_run = 2
	var said := {}
	var built := 0
	var wrong: Array = []
	for k in 36:
		var f: int = 26 - k % 9
		var apt := "%d0%d" % [f, 1 + k % 5]
		if WorldState.get_door_state(apt) == WorldState.DoorState.BREACHED or not WorldState.flat_lays_ordinary_dead(apt):
			continue
		WorldState.door_states[apt] = WorldState.DoorState.OPEN
		var rep: Dictionary = WorldState.get_listen_report_for_apartment(apt)
		WorldState.current_apartment_id = apt
		WorldState.current_floor = f
		WorldState.spawn_source = "door"
		var room = load("res://scenes/room.tscn").instantiate()
		add_child(room)
		await get_tree().process_frame
		var px: float = room.get_node("Player").global_position.x
		var best := INF
		for z in get_tree().get_nodes_in_group("zombie"):
			if not str(z.spawn_key).contains(":riser:") and z.get("back_plane") != true and absf(z.global_position.y - room.get_node("Player").global_position.y) < 60.0:
				best = minf(best, absf(z.global_position.x - px))
		var want := ""
		if best <= WorldState.LISTEN_AT_DOOR:
			want = "door"
		elif best <= WorldState.LISTEN_CLOSE:
			want = "close"
		elif best < INF:
			want = "far"
		var got := ""
		for key in WorldState.LISTEN_NEAR_LINES:
			if str(rep["near_line"]) == WorldState.LISTEN_NEAR_LINES[key]:
				got = str(key).trim_suffix("_many")
		built += 1
		said[got] = int(said.get(got, 0)) + 1
		if got != want:
			wrong.append([apt, got, want, best])
		if best < INF:
			check(absf(WorldState.flat_nearest_gap(apt) - best) <= 45.0, "%s: heard at %.0f px, really %.0f" % [apt, WorldState.flat_nearest_gap(apt), best])
		room.queue_free()
		await get_tree().process_frame
	check(wrong.size() <= 1, "the words are true of the room behind the door in %d flats (%s)" % [built, wrong])
	check(int(said.get("door", 0)) + int(said.get("close", 0)) >= 3 and int(said.get("far", 0)) >= 3 and int(said.get("", 0)) >= 2, "all of it is heard: at the door, close, further in, nothing (%s)" % said)
	var player = load("res://scenes/player.tscn").instantiate()
	add_child(player)
	player.start_listen(Vector2(500, 388), {"count": 1, "line": "One.", "near_line": "Close."})
	check(player.listen_report_line == "One.\nClose.", "the player is told both")
	player._cancel_listen()
	WorldState.current_floor = 30                       # the warm-up floor: listening there never conjures anything (elsewhere it can)
	for z in get_tree().get_nodes_in_group("zombie"):
		z.free()
	var host = load("res://scenes/hallway.tscn").instantiate()
	add_child(host)
	var hp = host.get_node("Player")
	for z in get_tree().get_nodes_in_group("zombie"):
		z.free()
	for i in 400:
		hp._roll_listen_ambush()
	check(get_tree().get_nodes_in_group("zombie").is_empty(), "four hundred listens on floor 30 bring nobody")
	WorldState.current_floor = 20
	for i in 400:
		hp._roll_listen_ambush()
	check(not get_tree().get_nodes_in_group("zombie").is_empty(), "...on floor 20 they do")
	host.queue_free()
	player.queue_free()
	await get_tree().process_frame


func _test_floor_below_report() -> void:
	print("[floor below report]")
	WorldState.new_game()
	WorldState.master_seed = 90210
	WorldState.current_floor = 20
	var raw = WorldState.get_floor_zombie_count(19)
	var report = WorldState.get_listen_report_for_floor_below()
	check(report["count"] == raw, "stairwell read matches floor-19 seed (%d)" % raw)
	var want_below: String = WorldState._exact_listen_line(report["count"], "below") \
		if WorldState.has_trait_flag("exact_hearing") \
		else WorldState.LISTEN_LINES_BELOW[report["category"]]
	check(report["line"] == want_below, "below line matches the listener's hearing (%s)" % WorldState.current_character())

	WorldState.current_floor = 1
	var lobby = WorldState.get_listen_report_for_floor_below()
	check(lobby["category"] == "none" and lobby["line"].contains("lobby"),
		"floor 1 listens down to the lobby line")


func _test_overlay() -> void:
	print("[overlay]")
	var overlay = load("res://scripts/listen_overlay.gd").new()
	add_child(overlay)
	check(overlay.grey_rect != null and overlay.grey_rect.material != null,
		"grey shader rect builds")
	overlay.begin(Vector2(500, 388), {"count": 3, "has_big": false, "nearness": 0.9})
	check(overlay.state == "fading_in", "begin starts the fade")
	overlay._tick_pings(1.0)
	check(overlay.pings.size() > 0, "audible target spawns pings")
	overlay.abort()
	check(overlay.state == "idle" and overlay.pings.is_empty(),
		"abort clears grey and pings without a report")
	overlay.begin(Vector2(500, 388), {"count": 0, "has_big": false, "nearness": 0.9})
	overlay._tick_pings(1.0)
	check(overlay.pings.is_empty(), "silence produces no pings")
	overlay.finish("test line")
	check(overlay.state == "fading_out", "finish begins the fade-out")
	overlay.queue_free()


func _test_listen_cancel() -> void:
	print("[listen cancel]")
	WorldState.new_game()
	var player = load("res://scenes/player.tscn").instantiate()
	add_child(player)
	player.start_listen(Vector2(500, 388), {"count": 2, "has_big": false, "line": "test", "nearness": 0.5})
	check(player.is_listening, "start_listen roots the player")
	check(HUD.listen_overlay.state in ["fading_in", "active"], "overlay is up while listening")
	# Breaking the listen aborts with NO report delivered.
	player._cancel_listen()
	check(not player.is_listening, "cancel clears the listening state")
	check(HUD.listen_overlay.state == "idle", "cancel aborts the overlay immediately")
	check(HUD.listen_overlay.pending_report == "", "cancel delivers no report")
	# the journal's map keeps what a listen heard, and only one that was heard out
	player.start_listen(Vector2(500, 388), {"count": 2, "has_big": false, "line": "test", "category": "few", "nearness": 0.5, "at": "2203"})
	player._cancel_listen()
	check(not WorldState.map_heard.has("2203"), "a listen broken off is not written down")
	player.start_listen(Vector2(500, 388), {"count": 2, "has_big": false, "line": "test", "category": "few", "nearness": 0.5, "at": "2203"})
	player._finish_listen()
	check(str(WorldState.map_heard.get("2203", {}).get("what", "")) == "few", "one heard out is (%s)" % str(WorldState.map_heard))
	player.queue_free()