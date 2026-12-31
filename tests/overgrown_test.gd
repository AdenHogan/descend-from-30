extends Node

# THE OVERGROWN SERVANT (round 59; scripts/enemy_zombie_overgrown.gd, scripts/enemy_variants.gd, docs/ENEMY_AI_TABLE.md section 4).
#   where    which slots it takes: floors 12-6 only, never where nothing grows, its share by run, only a Servant's slot; the same twice; it stands by something growing; a real floor builds them
#   flats    behind the doors of those floors too (round 62): only beside something growing on the flat's floor, never out on the balcony, and the flat seen from the balcony above holds the same ones
#   root     it stands still and silent, is no wall, ignores somebody creeping past, and wakes to a walker, a noise, a hit, a shove
#   tear     it takes 0.7 s to tear loose and never strikes in that time; its blow is 2; left alone long enough it roots again
#   burn     a fire costs it 2 a second (a Servant 1 per 1.5 s); its body is laid again as its own kind
# Numbers are literals on purpose. Run: godot --headless res://tests/overgrown_test.tscn  [-- --only=where,flats,root,tear,burn]

var failures: int = 0
var _only: Array = []


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _wants(n: String) -> bool:
	return _only.is_empty() or n in _only


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _ready() -> void:
	print("=== overgrown servant test ===")
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--only="):
			_only = str(a).trim_prefix("--only=").split(",")
	await get_tree().physics_frame
	if _wants("where"):
		await _test_where()
	if _wants("flats"):
		await _test_flats()
	if _wants("root"):
		await _test_root()
	if _wants("tear"):
		await _test_tear()
	if _wants("burn"):
		await _test_burn()
	WorldState.god_mode = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _new(floor_num: int, run: int) -> void:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.current_floor = floor_num
	WorldState.current_run = run
	WorldState.god_mode = true
	while WorldState.fire_intensity(floor_num) >= 0:
		WorldState.master_seed += 1
		WorldState.cast_seed = -1


func _floor(floor_num: int = 9, run: int = 1, keep: bool = false) -> Node:
	_new(floor_num, run)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = floor_num
	add_child(bf)
	await _frames(6)
	if not keep:
		for z in get_tree().get_nodes_in_group("zombie"):
			if is_instance_valid(z) and bf.is_ancestor_of(z):
				z.queue_free()
	var pl = bf.get_node_or_null("Player")
	pl.global_position = Vector2(1100.0, 386.0)
	await get_tree().physics_frame
	return bf


func _one(bf: Node, x: float, kind: String = "overgrown"):
	var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
	z.position = Vector2(x, 370.0)
	bf.add_child(z)
	await _frames(20)
	return z


func _test_where() -> void:
	print("[where: the slots it takes]")
	var got := {}
	for run in [1, 2, 3]:
		_new(9, run)
		var n := 0
		for i in range(3000):
			if EnemyVariants.dress(9, "9:%d:388" % i, "zombie_standard") == "zombie_overgrown":
				n += 1
		got[run] = n / 3000.0
	check(absf(got[1] - 0.25) < 0.04 and absf(got[2] - 0.35) < 0.04 and absf(got[3] - 0.45) < 0.04, "it takes about 25 / 35 / 45 %% of the Servants' slots by run (%.2f %.2f %.2f)" % [got[1], got[2], got[3]])
	_new(9, 2)
	WorldState.dev_overgrowth = 0.5                      # growth everywhere: what is left is the floor rule itself
	var floors: Array = []
	for f in range(1, 31):
		for i in range(60):
			if EnemyVariants.dress(f, "%d:%d:388" % [f, i], "zombie_standard") == "zombie_overgrown":
				floors.append(f)
				break
	check(floors == [6, 7, 8, 9, 10, 11, 12], "only on floors 12 to 6 (%s)" % str(floors))
	var other := false
	for k in ["zombie_big", "zombie_crawler", "zombie_flyer", "zombie_longarm", "zombie_spitter", "zombie_bulb"]:
		for i in range(80):
			other = other or EnemyVariants.dress(9, "9:%d:388" % i, k) != k
	check(not other, "only a Servant's slot is ever taken")
	WorldState.dev_overgrowth = 0.0
	var bare := false
	for i in range(80):
		bare = bare or EnemyVariants.dress(9, "9:%d:388" % i, "zombie_standard") != "zombie_standard"
	check(not bare, "none where nothing grows")
	WorldState.dev_overgrowth = -1.0
	# a real floor: find one that has some; each stands by a plant, and the second build is the same as the first
	var bf: Node = null
	var xs: Array = []
	for tries in range(12):
		bf = await _floor(8, 3, true)
		xs = _xs(bf)
		if xs.size() >= 1:
			break
		bf.queue_free()
		await _frames(3)
	check(xs.size() >= 1, "a real floor 8 on the third run holds some (%s)" % str(xs))
	var plants: Array = EnemyVariants.plants(8, bf.corridor_base_name(8), 115.0)
	var by := 0
	for x in xs:
		if plants.any(func(p): return absf(p - x) < 3.0):
			by += 1
	check(plants.size() > 0 and by >= int(ceil(xs.size() * 0.5)), "they stand by something growing out of the floor (%d of %d)" % [by, xs.size()])
	var again: Array = []
	for x in xs:
		again.append(x)
	var seed_was: int = WorldState.master_seed
	bf.queue_free()
	await _frames(3)
	WorldState.zombie_positions.clear()
	WorldState.master_seed = seed_was
	var bf2 = load("res://scenes/building_floors.tscn").instantiate()
	bf2.setup_floor = 8
	add_child(bf2)
	await _frames(2)
	check(_xs(bf2) == again, "the same building puts them in the same places (%s)" % str(_xs(bf2)))
	bf2.queue_free()
	await _frames(3)


func _flat(apt: String, passive: bool) -> Node:
	WorldState.current_apartment_id = apt
	WorldState.zombie_positions.clear()
	WorldState.spawn_source = "door"
	var room = load("res://scenes/room.tscn").instantiate()
	room.apartment_id = apt
	room.passive = passive
	add_child(room)
	await _frames(4)
	return room


func _test_flats() -> void:
	print("[flats: behind the doors of the green floors]")
	var servants := 0
	var taken := 0
	var bad: Array = []
	var differ: Array = []
	var compared := 0
	for k in range(26):
		if k % 5 == 0:
			_new(8, 3)
		var apt := "80%d" % (1 + k % 5)
		if WorldState.get_door_state(apt) == WorldState.DoorState.BREACHED or WorldState.get_apartment_zombie_count(apt) <= 0 or not WorldState.flat_lays_ordinary_dead(apt):
			continue
		var room = await _flat(apt, false)
		var xs := _xs(room)
		var plants: Array = load("res://scripts/room_growth.gd").floor_plants(room)
		for z in get_tree().get_nodes_in_group("zombie"):
			if is_instance_valid(z) and room.is_ancestor_of(z):
				servants += 1
		taken += xs.size()
		for z in get_tree().get_nodes_in_group("overgrown"):
			if not is_instance_valid(z) or not room.is_ancestor_of(z):
				continue
			if not z.is_rooted():
				bad.append("%s: awake on arrival" % apt)
			if not plants.any(func(p): return absf(p - z.global_position.x) < 40.0):
				bad.append("%s: nothing growing by x %.0f" % [apt, z.global_position.x])
		room.queue_free()
		await _frames(3)
		if xs.size() > 0 and compared < 3:
			compared += 1
			var seen = await _flat(apt, true)
			seen.set("position", Vector2.ZERO)
			var got := _xs(seen)
			if got.size() != xs.size():
				differ.append("%s: %s live, %s from the balcony" % [apt, xs, got])
			seen.queue_free()
			await _frames(3)
	check(servants >= 15 and taken >= 3, "some of the Servants in the flats of floor 8 are the plants' (%d of %d on the third run)" % [taken, servants])
	check(bad.is_empty(), "each is rooted beside something growing out of the flat's floor %s" % str(bad.slice(0, 4)))
	check(compared >= 1 and differ.is_empty(), "the flat seen from the balcony above holds the same ones (%d flats) %s" % [compared, str(differ)])
	WorldState.dev_overgrowth = 0.0
	var room0 = null
	var none := 0
	for i in range(1, 6):
		var apt := "80%d" % i
		if WorldState.get_door_state(apt) == WorldState.DoorState.BREACHED:
			continue
		room0 = await _flat(apt, false)
		none += _xs(room0).size()
		room0.queue_free()
		await _frames(3)
	WorldState.dev_overgrowth = -1.0
	check(none == 0, "none in flats where nothing grows (%d)" % none)


func _xs(bf: Node) -> Array:
	var out: Array = []
	for z in get_tree().get_nodes_in_group("overgrown"):
		if is_instance_valid(z) and not z.is_queued_for_deletion() and bf.is_ancestor_of(z):
			out.append(roundf(z.global_position.x))
	out.sort()
	return out


func _test_root() -> void:
	print("[root: still, silent, no wall; what wakes it]")
	var bf = await _floor()
	var pl = bf.get_node_or_null("Player")
	var z = await _one(bf, 600.0)
	z.moan_timer = 0.05
	var x0: float = z.global_position.x
	await _frames(120)
	check(z.is_rooted() and absf(z.global_position.x - x0) < 0.5 and not z.moan_player.playing, "with nobody near it stands where it is, silent")
	check(z.passable_to_player, "...and is not a wall")
	pl.global_position = Vector2(600.0 + 95.0, 386.0)
	await _frames(20)
	check(z.is_rooted(), "somebody 95 px off does not wake it")
	pl.set_physics_process(false)
	pl.is_crouching = true
	for x in [670.0, 630.0, 600.0, 570.0, 520.0]:
		pl.global_position = Vector2(x, 386.0)
		await _frames(12)
	check(z.is_rooted(), "somebody creeping right past it does not wake it")
	pl.is_crouching = false
	await _frames(12)
	check(not z.is_rooted() and z._tear_t > 0.0, "stood up 80 px away: it wakes")
	for way in ["noise", "hit", "shove"]:
		pl.global_position = Vector2(1100.0, 386.0)
		var w = await _one(bf, 420.0)
		check(w.is_rooted(), "(another, rooted)")
		w.max_hp = 30
		w.current_hp = 30
		match way:
			"noise":
				w.alert_to_noise(6.0, Vector2(700.0, 386.0))
			"hit":
				w.receive_damage(1, "bludgeon")
			"shove":
				w.receive_push(200.0)
		check(not w.is_rooted(), "a %s wakes it" % way)
		w.queue_free()
		await _frames(2)
	bf.queue_free()
	await _frames(3)


func _test_tear() -> void:
	print("[tear: a warning, then a hard slow thing]")
	var bf = await _floor()
	var pl = bf.get_node_or_null("Player")
	pl.set_physics_process(false)
	var z = await _one(bf, 600.0)
	pl.global_position = Vector2(640.0, 386.0)
	var woke := -1
	var struck := -1
	for i in range(200):
		await get_tree().physics_frame
		if woke < 0 and not z.rooted:
			woke = i
		if struck < 0 and str(z.state) == "attack":
			struck = i
			break
	check(woke >= 0 and struck - woke >= 38, "from waking to the start of its swing is at least the 0.7 s it takes to tear loose (%d frames)" % (struck - woke))
	check(z.ATTACK_DAMAGE == 2 and is_equal_approx(z.ATTACK_WIND, 1.0) and is_equal_approx(z.SPEED, 28.0), "2 a blow, a second's wind-up, 28 px a second")
	var s = await _one(bf, 600.0, "standard")
	var o = await _one(bf, 600.0)
	check(o.max_hp == int(ceil(s.max_hp * 1.6)), "1.6 times the health of a Servant in the same place (%d against %d)" % [o.max_hp, s.max_hp])
	s.queue_free()
	o.queue_free()
	# it roots again when it has lost you
	pl.global_position = Vector2(1180.0, 386.0)
	z.alert_timer = 0.0
	z.mind = ""
	z._seen_valid = false
	z.state = "idle"
	z._still_t = 13.0
	await _frames(30)
	check(not z.is_rooted(), "13.5 s of nothing: not yet")
	await _frames(60)
	check(z.is_rooted(), "over 14 s of nothing: it takes root where it stands")
	bf.queue_free()
	await _frames(3)


func _test_burn() -> void:
	print("[burn: dry tinder; its body]")
	var bf = await _floor()
	var z = await _one(bf, 600.0)
	var s = await _one(bf, 500.0, "standard")
	for e in [z, s]:
		e.set_physics_process(false)
		e.max_hp = 40
		e.current_hp = 40
		for i in range(49):
			e.burn_tick(0.125)
	check(40 - z.current_hp == 12 and 40 - s.current_hp == 4, "6.1 s of fire: 12 off it, 4 off a Servant (%d, %d)" % [40 - z.current_hp, 40 - s.current_hp])
	check(CorpseSprite.kind_of("overgrown") == "overgrown", "its body has art of its own")
	z.set_physics_process(true)
	z.spawn_key = "9:600:388"
	z.current_hp = 1
	z.receive_damage(9, "bludgeon")
	await _frames(4)
	check(z.is_dead, "it dies like anything else")
	var rec = WorldState.killed_zombies.get("9:600:388")
	check(rec is Dictionary and str(rec.get("type", "")) == "overgrown", "...and is recorded as itself (%s)" % str(rec))
	bf.queue_free()
	await _frames(3)
