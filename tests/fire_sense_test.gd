extends Node

# FIRE INTELLIGENCE (round 55a; owner 2026-12-17; scripts/fire_sense.gd, docs/ENEMY_AI_TABLE.md "fire_sense"). Real corridor, real FireField / MolotovFire:
#   data     the trait is on the Servant's row and no other; a live creature finds its own row
#   hold     a Servant sent along the corridor at a fire stops short of it and stays out (a Deep, which has no trait, walks into the same fire: the fixture does not stop creatures, the AI does)
#   molotov  a splash bursting ahead of a Servant makes it back away, and it does not catch fire
#   panic    a Servant set alight inside a stretch of flame runs for the NEARER edge of it, quicker than it walks, and never starts a swing at a player right beside it
# Every number below is a LITERAL written here (not read from the game), so a game that loosens a rule fails.
# Run: godot --headless res://tests/fire_sense_test.tscn   [-- --only=data,hold,molotov,panic]

var failures: int = 0
var _only: Array = []

const FIRE_FROM := 600.0
const FIRE_TO := 700.0
const SERVANT_Y := 388.0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _wants(name: String) -> bool:
	return _only.is_empty() or name in _only


func _ready() -> void:
	print("=== fire sense test ===")
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--only="):
			_only = str(a).trim_prefix("--only=").split(",")
	await get_tree().physics_frame
	if _wants("data"):
		await _test_data()
	if _wants("hold"):
		await _test_hold()
	if _wants("molotov"):
		await _test_molotov()
	if _wants("panic"):
		await _test_panic()
	WorldState.god_mode = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# --- fixtures ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

## A quiet corridor: floor 12, the player far to the right (god mode: nothing here may end the run), the floor's own dead cleared. Returns the floor.
func _floor() -> Node:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.current_floor = 12
	WorldState.current_run = 2
	WorldState.god_mode = true
	while WorldState.fire_intensity(12) >= 0:                  # the building's own blaze on this floor put a creature between two fires (1 building in 7)
		WorldState.master_seed += 1
		WorldState.cast_seed = -1
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = 12
	add_child(bf)
	for i in range(6):
		await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(z) and bf.is_ancestor_of(z):
			z.queue_free()
	var pl = bf.get_node_or_null("Player")
	if pl != null:
		pl.global_position = Vector2(1000.0, 386.0)
	await get_tree().physics_frame
	return bf


func _fire(bf: Node, x0: float, x1: float):
	var ff = load("res://scripts/fire_field.gd").new()
	bf.add_child(ff)
	await get_tree().physics_frame
	ff.set_process(false)                       # no creeping: the stretch stays exactly what was lit
	ff.ignite_span(x0, x1)
	return ff


func _creature(bf: Node, kind: String, x: float):
	var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
	bf.add_child(z)
	z.global_position = Vector2(x, SERVANT_Y)
	for i in range(80):                         # settles on its line
		await get_tree().physics_frame
	return z


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _burn_edges(ff, x_near: float) -> Vector2:
	var l := x_near
	while ff.is_burning_at(l - 1.0):
		l -= 1.0
	var r := x_near
	while ff.is_burning_at(r + 1.0):
		r += 1.0
	return Vector2(l, r)


# --- the checks ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_data() -> void:
	print("[data: who has the trait]")
	var with: Array = []
	for k in EnemyTraits.kinds():
		if EnemyTraits.has_trait(k, "fire_sense"):
			with.append(k)
	check(with == ["standard"], "only the Servant's row lists fire_sense (%s)" % str(with))
	var bf = await _floor()
	var s = await _creature(bf, "standard", 300.0)
	var d = await _creature(bf, "big", 340.0)
	check(EnemyTraits.kind_of(s) == "standard" and EnemyTraits.kind_of(d) == "big", "a live creature finds its own row (%s, %s)" % [EnemyTraits.kind_of(s), EnemyTraits.kind_of(d)])
	check(FireSense.enabled(s) and not FireSense.enabled(d), "fire sense is on for the Servant, off for the Deep")
	bf.queue_free()
	await _frames(3)


func _test_hold() -> void:
	print("[hold: it stops short of a fire in its way]")
	var bf = await _floor()
	var ff = await _fire(bf, FIRE_FROM, FIRE_TO)
	var edges := _burn_edges(ff, 650.0)
	check(edges.x > 540.0 and edges.x < 640.0 and edges.y > edges.x + 60.0, "the fixture's fire is a stretch about %.0f-%.0f" % [edges.x, edges.y])
	var s = await _creature(bf, "standard", 330.0)
	var d = await _creature(bf, "big", 300.0)
	s.alert_to_noise(40.0)                      # no source: it KNOWS where the player is, far to the right, beyond the fire
	d.alert_to_noise(40.0)
	var closest_s: float = 1.0e9
	for i in range(1000):                       # about 16 s: the Servant would be through it in 7 s, the Deep in 16
		await get_tree().physics_frame
		if is_instance_valid(s):
			closest_s = minf(closest_s, edges.x - s.global_position.x)
	check(is_instance_valid(s) and s.global_position.x > 400.0, "the Servant did walk toward it (now at %.0f)" % s.global_position.x)
	check(closest_s >= 40.0, "...and never came within 40 px of the flames (closest %.1f px)" % closest_s)
	check(is_instance_valid(s) and not s.on_fire, "...and is not alight")
	check(is_instance_valid(d) and d.global_position.x > edges.x + 20.0, "the Deep, with no fire sense, walked INTO the same fire (at %.0f; the fire starts %.0f)" % [d.global_position.x, edges.x])
	bf.queue_free()
	await _frames(3)


func _test_molotov() -> void:
	print("[molotov: a splash ahead of it is backed away from]")
	var bf = await _floor()
	var s = await _creature(bf, "standard", 500.0)
	s.global_position.x = 500.0                            # (it wanders a little while it settles, and now and then stood inside the burst before it had a chance to back off)
	s.alert_to_noise(40.0)
	var start_x: float = s.global_position.x
	MolotovFire.spawn(bf, Vector2(640.0, 419.0))           # RADIUS 105: the burst reaches x 535, 35 px from the Servant's start
	await _frames(40)
	var mid_x: float = s.global_position.x
	await _frames(320)                                     # about 6 s of the splash's 12
	check(is_instance_valid(s) and s.global_position.x < start_x - 25.0, "it backed away from the burst (%.0f -> %.0f)" % [start_x, s.global_position.x])
	check(is_instance_valid(s) and not s.on_fire, "...and did not catch fire (alight: %s)" % str(s.on_fire))
	check(s.global_position.x <= mid_x + 2.0, "...and kept going the right way while it burned (%.0f at 0.7 s, %.0f at 6 s)" % [mid_x, s.global_position.x])
	bf.queue_free()
	await _frames(3)


func _test_panic() -> void:
	print("[panic: alight, it runs for the nearer edge and does not swing]")
	for side in [-1.0, 1.0]:
		var bf = await _floor()
		var ff = await _fire(bf, FIRE_FROM, FIRE_TO)
		var edges := _burn_edges(ff, 650.0)
		var start_x: float = edges.x + 24.0 if side < 0.0 else edges.y - 24.0        # 24 px in from the nearer edge
		var s = await _creature(bf, "standard", start_x)
		var pl = bf.get_node_or_null("Player")
		pl.global_position = Vector2(start_x + 22.0, 386.0)                         # a meal right beside it
		check(WeaponAffliction.ignite(s), "side %+d: a weapon sets it alight" % int(side))
		var swung := false
		var x0: float = s.global_position.x
		for i in range(90):                                                          # 1.5 s
			await get_tree().physics_frame
			if is_instance_valid(s) and str(s.state) == "attack":
				swung = true

		check(is_instance_valid(s) and signf(s.global_position.x - x0) == side, "side %+d: it ran for the nearer edge (%.0f -> %.0f)" % [int(side), x0, s.global_position.x])
		check(is_instance_valid(s) and absf(s.global_position.x - x0) > 45.0, "side %+d: quicker than a walk, 1.5 s covers over 45 px (%.0f)" % [int(side), absf(s.global_position.x - x0)])
		check(not swung, "side %+d: it never began a swing at the player beside it" % int(side))
		bf.queue_free()
		await _frames(3)
