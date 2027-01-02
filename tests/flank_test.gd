extends Node

# FLANKING (round 58; owner 2026-12-17; scripts/flank.gd, docs/ENEMY_AI_TABLE.md "flank"). A real corridor, a real player body, real creatures:
#   swing    three on one side: the nearest shows its tell, passes the player without striking, stands on the other side, and is solid again; never two at once; never with two on each side
#   deep     a Deep does it too; a Seam, a Chimera, a Pod and a Bloated never do
#   refuse   no pass on the easy floors, into a wall, or into a fire; a shove ends one and never leaves a body lodged in the player
#   long     a held stretch of corridor: the one at the back goes into the stairwell behind it and comes out of the other one, the same creature (hp); a barricade on either stairwell stops it;
#            leaving the floor or saving while it is away loses nobody
# Numbers below are literals, not read from the game.
# Run: godot --headless res://tests/flank_test.tscn   [-- --only=swing,deep,refuse,long,stairs]

var failures: int = 0
var _only: Array = []
const PX := 640.0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _wants(n: String) -> bool:
	return _only.is_empty() or n in _only


func _ready() -> void:
	print("=== flank test ===")
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--only="):
			_only = str(a).trim_prefix("--only=").split(",")
	await get_tree().physics_frame
	if _wants("swing"):
		await _test_swing()
		await _test_balanced()
	if _wants("deep"):
		await _test_deep()
		await _test_others()
	if _wants("refuse"):
		await _test_refuse()
		await _test_shoved()
	if _wants("long"):
		await _test_long()
	if _wants("stairs"):
		await _test_barricade()
		await _test_leaving()
	Engine.time_scale = 1.0
	WorldState.god_mode = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _corridor(floor_num: int = 12, px: float = PX) -> Node:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = true
	WorldState.current_run = 1
	WorldState.current_floor = floor_num
	WorldState.dev_hazard_mode = 0
	while WorldState.fire_intensity(floor_num) >= 0:                  # a building whose own blaze is on this floor turns the creatures round (every kind minds fire since round 59)
		WorldState.master_seed += 1
		WorldState.cast_seed = -1
	for n in [floor_num, floor_num + 1]:
		WorldState.clear_stair_block(n)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	for i in range(3):
		await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie") + get_tree().get_nodes_in_group("survivor"):
		if bf.is_ancestor_of(z):
			z.free()
	for f in get_tree().get_nodes_in_group("fire_field"):
		if bf.is_ancestor_of(f):
			f.free()
	bf._fire_field = null
	var p = bf.get_node("Player")
	p.global_position = Vector2(px, 386.0)
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame
	return bf


func _spawn(bf: Node, kind: String, x: float) -> Node:
	var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
	z.position = Vector2(x, 370.0 if kind == "standard" else 374.0)
	z.spawn_key = "12:%d:370" % int(x)
	bf.add_child(z)
	z.max_hp = 50
	z.current_hp = 50
	return z


func _end(bf: Node) -> void:
	bf.free()
	await get_tree().process_frame


func _left_of(zs: Array, x: float) -> int:
	return zs.filter(func(z): return is_instance_valid(z) and z.global_position.x < x).size()


func _solid(p: Node, z: Node) -> bool:
	return not (p in z.get_collision_exceptions())          # (asked of the creature: the player's own list can still name one that has been freed, and the engine complains)


# --- swing round ---

func _test_swing() -> void:
	var bf = await _corridor()
	var p = bf.get_node("Player")
	var zs := [_spawn(bf, "standard", PX + 94.0), _spawn(bf, "standard", PX + 72.0), _spawn(bf, "standard", PX + 50.0)]
	zs.reverse()                                  # (made in the other order: "the nearest goes" is not "the first made goes")
	var tell := false
	var struck := false
	var most := 0
	var who = null
	for i in range(60 * 6):
		await get_tree().physics_frame
		var on := zs.filter(func(z): return z.flank.mode != "")
		most = maxi(most, on.size())
		for z in on:
			who = z
			if z.flank.mode == "wind" and z.ai_tell != null and z.ai_tell.kind == "alert":
				tell = true
			if z.state == "attack":
				struck = true
		if who != null and on.is_empty():
			break
	check(who == zs[0], "three on one side: the NEAREST one goes")
	check(tell and most == 1, "it shows its tell first, and only one goes at a time (%d)" % most)
	check(not struck, "it does not strike while it passes")
	check(_left_of(zs, PX) == 1 and zs[0].global_position.x < PX - 30.0, "it stands on the other side (%.0f of %.0f), the others stay" % [zs[0].global_position.x, PX])
	check(absf(p.global_position.x - PX) < 3.0, "the player was not moved by it (%.1f)" % (p.global_position.x - PX))
	for i in range(60 * 5):
		await get_tree().physics_frame
	check(_left_of(zs, PX) == 1, "and they stay split two and one: no leapfrogging")
	zs[0].global_position.x = PX - 70.0
	for i in range(3):
		await get_tree().physics_frame
	check(_solid(p, zs[0]), "clear of the player it is solid again")
	await _end(bf)


func _test_balanced() -> void:
	var bf = await _corridor()
	var zs := []
	for dx in [-70.0, -48.0, 48.0, 70.0, 92.0]:
		zs.append(_spawn(bf, "standard", PX + dx))
	var moved := false
	for i in range(60 * 4):
		await get_tree().physics_frame
		moved = moved or zs.any(func(z): return z.flank.mode != "")
	check(not moved, "three against two: nobody goes round")
	await _end(bf)


func _test_deep() -> void:
	var bf = await _corridor()
	var zs := [_spawn(bf, "big", PX + 60.0), _spawn(bf, "standard", PX + 82.0), _spawn(bf, "standard", PX + 100.0)]
	for i in range(60 * 9):
		await get_tree().physics_frame
		if zs[0].global_position.x < PX - 60.0 and zs[0].flank.mode == "":
			break
	check(zs[0].global_position.x < PX - 50.0, "a Deep at the front swings round (%.0f)" % (zs[0].global_position.x - PX))
	await _end(bf)


func _test_others() -> void:
	for kind in ["flyer", "longarm", "crawler", "spitter"]:
		var bf = await _corridor()
		var zs := [_spawn(bf, kind, PX + 60.0), _spawn(bf, kind, PX + 85.0), _spawn(bf, kind, PX + 110.0)]
		var moved := false
		for i in range(60 * 3):
			await get_tree().physics_frame
			moved = moved or zs.any(func(z): return is_instance_valid(z) and z.flank.mode != "")
		check(not moved, "three of kind %s never do" % kind)
		await _end(bf)


# --- refusals ---

const FIRE_PX := 730.0                                # the floor 88-100 px to the left of here is between two flats' doors, so its flames are drawn (beside a door nothing is, and nothing shies from it)


func _refuses(floor_num: int, px: float, fire: bool) -> bool:
	var bf = await _corridor(floor_num, px)
	if fire:
		var ff = load("res://scripts/fire_field.gd").new()
		bf.add_child(ff)
		await get_tree().physics_frame
		ff.set_process(false)
		ff.ignite_span(px - 100.0, px - 88.0)         # (far enough that the pack itself is not yet afraid of it)
		check(ff.flames_at(px - 94.0), "(the far side's fire is one that can be seen)")
	var zs := []
	for dx in [50.0, 72.0, 94.0]:
		zs.append(_spawn(bf, "standard", px + dx))
	var moved := false
	for i in range(60 * 3):
		await get_tree().physics_frame
		bf.get_node("Player").global_position.x = px
		moved = moved or zs.any(func(z): return z.flank.mode in ["wind", "swing"])
	await _end(bf)
	return not moved


func _test_refuse() -> void:
	check(not await _refuses(12, PX, false), "(the same pack in the open does pass: the refusals below can fail)")
	check(await _refuses(29, PX, false), "nobody goes round on the easy floors")
	check(await _refuses(12, 135.0, false), "nor with a wall at the player's back")
	check(await _refuses(12, FIRE_PX, true), "nor into a fire on the far side")
	check(not await _refuses(12, FIRE_PX, false), "(the same spot without the fire: they do)")


func _test_shoved() -> void:
	var bf = await _corridor()
	var p = bf.get_node("Player")
	var zs := [_spawn(bf, "standard", PX + 50.0), _spawn(bf, "standard", PX + 72.0), _spawn(bf, "standard", PX + 94.0)]
	for i in range(60 * 5):
		await get_tree().physics_frame
		if absf(zs[0].global_position.x - PX) < 6.0:
			break
	check(zs[0].flank.mode == "swing" and absf(zs[0].global_position.x - PX) < 8.0, "caught half way past")
	zs[0].receive_push(20.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(zs[0].flank.mode == "" and zs[0].state == "hit", "a shove ends it")
	check(not _solid(p, zs[0]), "and a body standing in the player stays passable")
	var x0: float = p.global_position.x
	Input.action_press("move_left")
	for i in range(50):
		await get_tree().physics_frame
	Input.action_release("move_left")
	check(p.global_position.x < x0 - 30.0, "so the player walks out of it (%.0f px)" % (x0 - p.global_position.x))
	await _end(bf)


# --- the long way ---

## A pack held on the right: a Deep-less front line kept off by hand, the last one free to go.
func _held(bf: Node) -> Array:
	var p = bf.get_node("Player")
	p.set_meta("flank_pass_at", 1 << 40)          # (no pass: this is about the stairs)
	return [_spawn(bf, "standard", PX + 50.0), _spawn(bf, "standard", PX + 72.0), _spawn(bf, "standard", PX + 94.0)]


func _run_until(cond: Callable, seconds: float) -> bool:
	for i in range(int(seconds * 60.0)):
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()


func _test_long() -> void:
	var bf = await _corridor()
	var zs := _held(bf)
	var last = zs[2]
	last.current_hp = 37
	Engine.time_scale = 3.0
	Engine.physics_ticks_per_second = 180
	check(await _run_until(func(): return last.flank.mode == "long", 40.0), "a stretch held: the one at the BACK turns away")
	check(zs[0].flank.mode == "" and zs[1].flank.mode == "", "the front keeps fighting")
	check(await _run_until(func(): return not last.visible, 90.0), "it walks into the stairwell behind it")
	check(not last.is_in_group("zombie") and last.is_inside_tree(), "and is out of the corridor, not gone")
	check(await _run_until(func(): return last.visible and last.is_in_group("zombie") and not last.stair_mode, 90.0), "it comes out again")
	check(last.global_position.x < PX and last.current_hp == 37, "from the OTHER stairwell, the same one, as hurt as it was (x %.0f, hp %d)" % [last.global_position.x, last.current_hp])
	check(await _run_until(func(): return absf(last.global_position.x - PX) < 60.0, 90.0) and last.global_position.x < PX, "and it reaches the player from behind")
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	await _end(bf)


func _test_barricade() -> void:
	for blocked in [12, 13]:
		var bf = await _corridor()
		var zs := _held(bf)
		WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_BARRICADE
		WorldState.stair_blocks_cleared.clear()
		WorldState.clear_stair_block(25 - blocked)           # (only the one stairwell is barricaded)
		var went := await _run_until(func(): return zs.any(func(z): return z.flank.mode == "long"), 9.0)
		WorldState.dev_hazard_mode = 0
		check(not went, "a barricade on floor %d's stairs: nobody goes round" % blocked)
		await _end(bf)


func _test_leaving() -> void:
	var bf = await _corridor()
	var zs := _held(bf)
	var last = zs[2]
	last.current_hp = 37
	var key: String = last.spawn_key
	bf.take_long_way(last, float(bf.flank_stairs()["right"]))
	var rec: Dictionary = WorldState.zombie_positions.get(key, {})
	check(not last.visible and float(rec.get("x", 9999.0)) < PX, "while it is away a save already knows it, at the stairwell it will come from (%s)" % str(rec))
	WorldState.zombie_positions.erase(key)
	await _end(bf)
	rec = WorldState.zombie_positions.get(key, {})
	check(float(rec.get("x", 9999.0)) < PX and int(rec.get("hp", 0)) == 37 and is_equal_approx(float(rec.get("y", 0.0)), 370.0), "leaving the floor while it is away: remembered standing there (%s)" % str(rec))
