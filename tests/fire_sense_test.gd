extends Node

# FIRE INTELLIGENCE (round 55a; owner 2026-12-17; scripts/fire_sense.gd, docs/ENEMY_AI_TABLE.md "fire_sense"). Real corridor, real FireField / MolotovFire:
#   data     the trait is on every kind that can walk and not on the Bulb; a live creature finds its own row
#   hold     a Servant sent along the corridor at a fire stops short of it and stays out (a Deep with its trait taken off walks into the same fire: the fixture does not stop creatures, the AI does)
#   kinds    every kind that walks does the same (round 59), and each one set alight runs out of the flames
#   shove    a body shoved INTO the flames goes into them: the sense never overrides a stagger
#   tactics  the Bloated does not spring and the Seam does not lunge across a fire; the Pod with a fire behind it stands and spits instead of backing into it
#   molotov  a splash bursting ahead of a Servant makes it back away, and it does not catch fire
#   panic    a Servant set alight inside a stretch of flame runs for the NEARER edge of it, quicker than it walks, and never starts a swing at a player right beside it
# Every number below is a LITERAL written here (not read from the game), so a game that loosens a rule fails.
# Run: godot --headless res://tests/fire_sense_test.tscn   [-- --only=data,hold,kinds,shove,tactics,molotov,panic]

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
	if _wants("kinds"):
		await _test_kinds()
	if _wants("shove"):
		await _test_shove()
	if _wants("tactics"):
		await _test_tactics()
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
	while ff.flames_at(l - 1.0):
		l -= 1.0
	var r := x_near
	while ff.flames_at(r + 1.0):
		r += 1.0
	return Vector2(l, r)


# --- the checks ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_data() -> void:
	print("[data: who has the trait]")
	var with: Array = []
	for k in EnemyTraits.kinds():
		if EnemyTraits.has_trait(k, "fire_sense"):
			with.append(k)
	check(with == ["standard", "big", "crawler", "crawler_half", "flyer", "longarm", "spitter", "overgrown", "rotten", "crawler_rotten"], "every kind that walks lists fire_sense, the rooted Bulb does not (%s)" % str(with))
	var bf = await _floor()
	var s = await _creature(bf, "standard", 300.0)
	var d = await _creature(bf, "big", 340.0)
	check(EnemyTraits.kind_of(s) == "standard" and EnemyTraits.kind_of(d) == "big", "a live creature finds its own row (%s, %s)" % [EnemyTraits.kind_of(s), EnemyTraits.kind_of(d)])
	var b = await _creature(bf, "bulb", 700.0)
	check(FireSense.enabled(s) and FireSense.enabled(d) and not FireSense.enabled(b), "fire sense is on for the Servant and the Deep, off for the Bulb")
	bf.queue_free()
	await _frames(3)


func _test_hold() -> void:
	print("[hold: it stops short of a fire in its way]")
	var bf = await _floor()
	var ff = await _fire(bf, FIRE_FROM, FIRE_TO)
	var edges := _burn_edges(ff, 650.0)
	check(edges.x > 540.0 and edges.x < 640.0 and edges.y > edges.x + 50.0, "the fixture's fire is a stretch about %.0f-%.0f" % [edges.x, edges.y])
	var s = await _creature(bf, "standard", 330.0)
	var d = await _creature(bf, "big", 300.0)
	var row: Dictionary = EnemyTraits._kinds["big"]
	var kept: Array = row["traits"]
	row["traits"] = []                          # this one Deep feels nothing (the control)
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
	row["traits"] = kept
	check(is_instance_valid(d) and d.global_position.x > edges.x + 20.0, "a Deep with its fire sense taken off walked INTO the same fire (at %.0f; the fire starts %.0f)" % [d.global_position.x, edges.x])
	bf.queue_free()
	await _frames(3)


const WALKERS := ["big", "crawler", "crawler_half", "flyer", "longarm", "spitter", "overgrown", "rotten", "crawler_rotten"]


func _test_kinds() -> void:
	print("[kinds: every kind that walks keeps out, and runs when alight]")
	var bf = await _floor()
	var ff = await _fire(bf, FIRE_FROM, FIRE_TO)
	var edges := _burn_edges(ff, 650.0)
	var zs := {}
	var x := 270.0
	for k in WALKERS:
		zs[k] = await _creature(bf, k, x)
		x += 16.0
	var from := {}
	var near := {}
	for k in WALKERS:
		from[k] = zs[k].global_position.x
		near[k] = 1.0e9
		zs[k].alert_to_noise(60.0)
	for i in range(1000):
		await get_tree().physics_frame
		for k in WALKERS:
			if is_instance_valid(zs[k]):
				near[k] = minf(near[k], edges.x - zs[k].global_position.x)
	for k in WALKERS:
		var z = zs[k]
		check(is_instance_valid(z) and not z.is_dead and z.global_position.x > from[k] + 40.0, "%s walked toward the player (%.0f -> %.0f)" % [k, from[k], z.global_position.x if is_instance_valid(z) else -1.0])
		check(near[k] >= 30.0 and is_instance_valid(z) and not z.on_fire, "%s kept out of the flames (closest %.0f px, alight %s)" % [k, near[k], str(z.on_fire) if is_instance_valid(z) else "gone"])
	check(near["spitter"] > near["crawler"] + 10.0, "the Pod keeps more room than the Bloated (%.0f against %.0f)" % [near["spitter"], near["crawler"]])
	# ...and alight, standing in it: out by the nearer edge
	for k in WALKERS:
		var z = zs[k]
		z.max_hp = 40
		z.current_hp = 40
		z.global_position.x = edges.x + 24.0
		z.on_fire = true
	await _frames(150)
	for k in WALKERS:
		check(is_instance_valid(zs[k]) and zs[k].global_position.x < edges.x, "%s, set down alight in the fire, ran out by the nearer edge (at %.0f, the edge %.0f)" % [k, zs[k].global_position.x, edges.x])
	bf.queue_free()
	await _frames(3)


func _test_shove() -> void:
	print("[shove: a body pushed at the fire goes at the fire]")
	var bf = await _floor()
	var ff = await _fire(bf, FIRE_FROM, FIRE_TO)
	var edges := _burn_edges(ff, 650.0)
	var s = await _creature(bf, "standard", 440.0)
	s.global_position.x = edges.x - 55.0
	await _frames(12)
	check(s.fire_mode == "retreat", "55 px from the flames it is backing off (%s)" % s.fire_mode)
	var x0: float = s.global_position.x
	s.receive_push(400.0)                       # away from a player on its left
	check(str(s.state) in ["hit", "knockdown"], "the shove staggers it (%s)" % s.state)
	var v0: float = absf(s.velocity.x)
	s.velocity.x = v0
	await _frames(20)
	check(v0 > 50.0 and s.global_position.x > x0 + 15.0, "...and carries it toward the flames, not back (%.0f -> %.0f)" % [x0, s.global_position.x])
	bf.queue_free()
	await _frames(3)


func _test_tactics() -> void:
	print("[tactics: no spring or lunge across a fire; the Pod does not back into one]")
	for lit in [false, true]:
		for kind in ["crawler", "flyer"]:                     # (one at a time: side by side they take turns at the player, and the Seam that had to wait sometimes walked in instead of lunging - round 61)
			var bf = await _floor()
			if lit:
				await _fire(bf, 640.0, 660.0)
			var pl = bf.get_node_or_null("Player")
			var z = await _creature(bf, kind, 520.0)
			z.set("_pounce_cd" if kind == "crawler" else "_dive_cd", 0.0)
			pl.global_position = Vector2(720.0, 386.0)              # 120 off: inside its spring (130)
			z.global_position.x = 600.0
			z.alert_to_noise(30.0)
			var went := false
			for i in range(240):
				await get_tree().physics_frame
				went = went or str(z.pounce if kind == "crawler" else z.dive) != ""
			var does: String = "the Bloated " + ("does not spring" if lit else "springs") if kind == "crawler" else "the Seam " + ("does not lunge" if lit else "lunges")
			check(went != lit, "%s across %s" % [does, "a fire" if lit else "clear floor"])
			bf.queue_free()
			await _frames(3)
	var bf = await _floor()
	await _fire(bf, 500.0, 520.0)
	var pl = bf.get_node_or_null("Player")
	var p = await _creature(bf, "spitter", 640.0)
	p.global_position.x = 640.0
	pl.global_position = Vector2(700.0, 386.0)
	var lo := 1.0e9
	var spat := false
	for i in range(420):
		await get_tree().physics_frame
		lo = minf(lo, p.global_position.x)
		spat = spat or str(p.state) == "attack"
	check(lo > 560.0 and not p.on_fire, "the Pod, with the player on it, did not back into the fire behind it (furthest back %.0f)" % lo)
	check(spat, "...it stood and spat instead")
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
		var ff = await _fire(bf, 900.0, 1020.0)          # (clear of every flat's door: a stretch wide enough to have a nearer edge)
		var edges := _burn_edges(ff, 960.0)
		check(edges.y - edges.x > 80.0, "side %+d: the fire is a wide stretch (%.0f-%.0f)" % [int(side), edges.x, edges.y])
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
