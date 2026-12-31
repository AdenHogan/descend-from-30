extends Node

# NOTHING OPENS A CLOSED DOOR OR REMOVES A BARRICADE (owner 2026-12-17: "I don't want enemies to be able to open a closed door or remove a barricade. Those are player mechanics, safeties and
# hindrances. If the enemies can bypass, that changes game design... nothing should be able to open a closed door"). docs/ENEMY_AI_TABLE.md "A rule, not a trait".
#   source   no enemy / mind / follower / crowd script names a door- or barricade-changing call (the scanner is proved to be able to fail first)
#   floor    every kind (all eight scenes), alerted to each kind of closed door in turn, stands about the corridor for a long run: every door's state, every barricade's
#            progress, the consumed keys and the stair blocks are exactly as they were, and no door node is mid-removal or mid-force
# Run: godot --headless res://tests/no_door_bypass_test.tscn   [-- --only=source,floor]

var failures: int = 0
var _only: Array = []

const SCANNED := [
	"res://scripts/enemy_mind.gd", "res://scripts/enemy_crowd.gd", "res://scripts/follower_exit.gd", "res://scripts/ai_mind.gd",
	"res://scripts/enemy_plant.gd", "res://scripts/enemy_feet.gd", "res://scripts/enemy_steps.gd", "res://scripts/enemy_plane.gd", "res://scripts/enemy_hurt.gd",
	"res://scripts/enemy_zombie_standard.gd", "res://scripts/enemy_zombie_big.gd", "res://scripts/enemy_zombie_crawler.gd", "res://scripts/enemy_zombie_crawler_half.gd",
	"res://scripts/enemy_zombie_flyer.gd", "res://scripts/enemy_zombie_longarm.gd", "res://scripts/enemy_zombie_spitter.gd", "res://scripts/enemy_zombie_bulb.gd", "res://scripts/enemy_zombie_rotten.gd", "res://scripts/enemy_zombie_crawler_rotten.gd", "res://scripts/enemy_zombie_overgrown.gd",
	"res://scripts/enemy_traits.gd", "res://scripts/fire_sense.gd",          # (the files the AI work adds: skipped while they do not exist)
]
# What may not appear in them: the writes and calls that change a door, a lock or a barricade.
const FORBIDDEN := [
	"set_door_state", "door_states[", "barricade_progress[", "consume_key_for_apartment", "door_keys_consumed[", "stair_blocks_cleared[",
	"is_removing_barricade", "removal_fraction", "_resolve_force", "_begin_force", "_attempt_force", "open_door(", "_enter_apartment",
]
const KINDS := {
	"standard": "res://scenes/enemy_zombie_standard.tscn", "big": "res://scenes/enemy_zombie_big.tscn", "crawler": "res://scenes/enemy_zombie_crawler.tscn",
	"crawler_half": "res://scenes/enemy_zombie_crawler_half.tscn", "flyer": "res://scenes/enemy_zombie_flyer.tscn", "longarm": "res://scenes/enemy_zombie_longarm.tscn",
	"spitter": "res://scenes/enemy_zombie_spitter.tscn", "bulb": "res://scenes/enemy_zombie_bulb.tscn", "overgrown": "res://scenes/enemy_zombie_overgrown.tscn", "rotten": "res://scenes/enemy_zombie_rotten.tscn", "crawler_rotten": "res://scenes/enemy_zombie_crawler_rotten.tscn",
}
const RUN_FRAMES := 720          # twelve seconds of PHYSICS frames (60 a second): a noise walk to the door (the slowest kind needs about 5 s), the 4 s search there, and a while longer


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _wants(name: String) -> bool:
	return _only.is_empty() or name in _only


func _ready() -> void:
	print("=== no door bypass test ===")
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--only="):
			_only = str(a).trim_prefix("--only=").split(",")
	await get_tree().physics_frame
	if _wants("source"):
		_test_source()
	if _wants("floor"):
		await _test_floor()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


## The tokens of `text` that are forbidden (comments are skipped: a design note may say "never open_door(").
static func offences(text: String) -> Array:
	var found: Array = []
	for line in text.split("\n"):
		var code: String = line.get_slice("#", 0)
		for tok in FORBIDDEN:
			if code.contains(tok) and not found.has(tok):
				found.append(tok)
	return found


func _test_source() -> void:
	print("[source: no enemy script changes a door or a barricade]")
	# The scanner must be able to FAIL: a line that does each forbidden thing is flagged, a comment that only names it is not.
	for tok in FORBIDDEN:
		check(offences("\tWorldState.%s x" % tok).has(tok), "the scanner flags '%s'" % tok)
		check(offences("\t# never %s" % tok).is_empty(), "the scanner skips a comment naming '%s'" % tok)
	var scanned := 0
	for path in SCANNED:
		if not FileAccess.file_exists(path):
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		var bad := offences(f.get_as_text())
		scanned += 1
		check(bad.is_empty(), "%s changes no door or barricade%s" % [path.get_file(), "" if bad.is_empty() else " (found: %s)" % str(bad)])
	check(scanned >= 17, "at least the 17 existing scripts were read (%d)" % scanned)


## Everything a door or barricade is, as plain data.
func _snapshot(bf: Node) -> Dictionary:
	var nodes: Array = []
	for d in get_tree().get_nodes_in_group("door_interact"):
		if is_instance_valid(d) and bf.is_ancestor_of(d):
			nodes.append([str(d.get("apartment_id")), int(d.get("current_state")), bool(d.get("is_removing_barricade")), float(d.get("removal_fraction")), bool(d.get("is_forcing"))])
	nodes.sort()
	return {
		"states": WorldState.door_states.duplicate(true), "progress": WorldState.barricade_progress.duplicate(true),
		"keys": WorldState.door_keys_consumed.duplicate(true), "blocks": WorldState.stair_blocks_cleared.duplicate(true), "nodes": nodes,
	}


func _test_floor() -> void:
	print("[floor: every kind pulled to every kind of closed door]")
	for state in [WorldState.DoorState.SHUT_FORCEABLE, WorldState.DoorState.SHUT_LOCKED, WorldState.DoorState.BARRICADED_FORCEABLE, WorldState.DoorState.BARRICADED_LOCKED]:
		WorldState.new_game()
		WorldState.is_first_run = false
		WorldState.tutorial_completed = true
		WorldState.current_floor = 12
		WorldState.current_run = 2
		WorldState.god_mode = true
		WorldState.seed_floor_door_states(12)
		for c in range(1, 6):                                  # every flat on the floor is closed in the state under test
			WorldState.door_states["12%02d" % c] = state
		var bf = load("res://scenes/building_floors.tscn").instantiate()
		bf.setup_floor = 12
		add_child(bf)
		var pl = bf.get_node_or_null("Player")
		if pl != null:
			pl.queue_free()                                    # nobody to chase: the only thing to do is the noise
		for i in range(6):
			await get_tree().physics_frame
		for z in get_tree().get_nodes_in_group("zombie"):
			if is_instance_valid(z) and bf.is_ancestor_of(z):
				z.queue_free()                                  # the floor's own dead are not the subjects
		await get_tree().physics_frame
		var doors: Array = []
		for d in get_tree().get_nodes_in_group("door_interact"):
			if is_instance_valid(d) and bf.is_ancestor_of(d) and str(d.get("apartment_id")) != "":
				doors.append(d)
		check(doors.size() >= 3, "state %d: the floor has its doors (%d)" % [state, doors.size()])
		var before := _snapshot(bf)
		var subjects: Array = []
		var n := 0
		for id in KINDS:
			var z = load(KINDS[id]).instantiate()
			bf.add_child(z)
			var door = doors[n % doors.size()]
			z.global_position = Vector2(float(door.global_position.x) + 120.0 - 40.0 * float(n % 3), 388.0)
			subjects.append(z)
			n += 1
		for i in range(4):
			await get_tree().physics_frame
		for z in subjects:
			if is_instance_valid(z) and z.has_method("alert_to_noise"):
				z.alert_to_noise(30.0, Vector2(float(doors[0].global_position.x), 388.0))     # the noise is AT a closed door
		for i in range(RUN_FRAMES):
			await get_tree().physics_frame
		var after := _snapshot(bf)
		check(after["states"] == before["states"], "state %d: no door's state changed" % state)
		check(after["progress"] == before["progress"], "state %d: no barricade lost any progress" % state)
		check(after["keys"] == before["keys"] and after["blocks"] == before["blocks"], "state %d: no key consumed, no stair block cleared" % state)
		check(after["nodes"] == before["nodes"], "state %d: no door node is mid-removal or mid-force" % state)
		var alive := 0
		for z in subjects:
			if is_instance_valid(z) and not z.get("is_dead"):
				alive += 1
		check(alive >= KINDS.size() - 1, "state %d: the subjects were really there and running (%d of %d alive)" % [state, alive, KINDS.size()])
		bf.queue_free()
		for i in range(3):
			await get_tree().physics_frame
