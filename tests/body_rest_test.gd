extends Node

# A BODY COMES TO REST SOMEWHERE A BODY WOULD (round 59; found by a full gate that happened to roll a building with two Servants standing in a stairwell's fire). Killed up the flight you can see, a Servant's body
# lay across the stairwell in mid-air, live and again on every return; killed down a shaft, it was laid under the corridor's floor when the corridor was built again, and what it carried went down there
# too. Now a body comes down to the landing, or goes back down the stairs and lies at the foot of them on the floor below; what it carried lands in front of the player. One that catches fire on the
# steps comes off them at once, and nobody waits on a staircase that stood in the fire to begin with. The same for a Bloated on a wall or a ceiling, and for anything caught between a room's floor and
# its balcony. Run: godot --headless res://tests/body_rest_test.tscn

const CorpseSprite := preload("res://scripts/corpse_sprite.gd")
const LINE := 370.0            # a Servant's origin standing on the corridor's floor, and that floor's feet row (docs/Y_PLANES.md): literals, so a slip in the code cannot move the check with it
const FEET := 419.0
const FOOT_X := {"left": 188.0, "right": 1162.0}     # where the floor below has the foot of the same stairs

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== body rest test ===")
	var was_god: bool = WorldState.god_mode
	WorldState.god_mode = true
	await _test_up_the_flight()
	await _test_down_the_shaft()
	await _test_near_the_top()
	await _test_quiet_deaths()
	await _test_what_it_carried()
	await _test_alight_on_the_steps()
	await _test_old_saves()
	_test_nobody_waits_in_a_fire()
	await _test_off_the_wall()
	await _test_between_two_floors()
	WorldState.god_mode = was_god
	WorldState.dev_force_stair_enemies = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


## A building with a floor nothing is burning on or beside, whose two staircases are both clear. Returns that floor.
func _quiet_world() -> int:
	for _i in range(200):
		WorldState.new_game()
		WorldState.tutorial_completed = true
		WorldState.is_first_run = false
		for f in range(24, 6, -1):
			if WorldState.fire_intensity(f) < 0 and WorldState.fire_intensity(f - 1) < 0 and not WorldState.is_stair_blocked(f) and not WorldState.is_stair_blocked(f + 1) \
					and not WorldState.haven_floor(f) and not WorldState.haven_floor(f - 1) and not WorldState.haven_floor(f + 1):
				return f
	return -1


func _floor(f: int, force: bool = true) -> Node:
	WorldState.dev_force_stair_enemies = force
	WorldState.current_floor = f
	WorldState.spawn_source = "stairs"
	WorldState.stair_spawn_side = WorldState.canonical_stair_arrival_side(f)
	WorldState.stair_direction = "down"
	WorldState.pending_pry_arrival_floor = -1
	WorldState.seed_floor_door_states(f)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = f
	add_child(bf)
	return bf


## The one waiting up the flight (`up`) or down the shaft.
func _waiting(up: bool) -> Node:
	for z in get_tree().get_nodes_in_group("stair_enemy"):
		if is_instance_valid(z) and not z.is_queued_for_deletion() and z.stair_mode and bool(z._stair_up) == up:
			return z
	return null


func _laid(root: Node) -> Array:
	return root.get_children().filter(func(c): return c is AnimatedSprite2D and c.is_in_group("room_corpse"))


func _close(bf: Node) -> void:
	bf.free()
	await get_tree().process_frame


func _test_up_the_flight() -> void:
	print("[killed on the flight you can see: it comes down to the landing]")
	var f := _quiet_world()
	var bf = _floor(f)
	await _frames(4)
	var z = _waiting(true)
	check(z != null and z.global_position.y < LINE - 12.0, "one stands up the flight (y %.0f; the landing is %.0f)" % [z.global_position.y if z else -1.0, LINE])
	if z == null:
		await _close(bf)
		return
	var key: String = z.spawn_key
	var x: float = z.global_position.x
	z.receive_damage(99, "bludgeon")
	check(z.is_dead, "a blow kills it there")
	await _frames(45)
	check(absf(z.global_position.y - LINE) < 0.6, "0.75 s later its body is on the landing (y %.1f)" % z.global_position.y)
	check(z.visible and z.animated_sprite.material == null, "all of it to be seen")
	var rec: Dictionary = WorldState.killed_zombies.get(key, {})
	check(int(rec.get("floor", -1)) == f and absf(float(rec.get("y", 0.0)) - LINE) < 0.6 and absf(float(rec.get("x", 0.0)) - x) < 1.1, "and that is where it is remembered (%s)" % str(rec))
	await _close(bf)
	bf = _floor(f, false)
	await _frames(3)
	var laid := _laid(bf)
	check(laid.size() == 1 and absf(float(laid[0].get_meta("feet_y")) - FEET) < 0.6, "coming back, it lies on the floor line (%s)" % str(laid.map(func(b): return b.get_meta("feet_y"))))
	await _close(bf)


func _test_down_the_shaft() -> void:
	print("[killed down in the shaft: it goes back down the stairs, and lies at the foot of them]")
	var f := _quiet_world()
	var bf = _floor(f)
	await _frames(4)
	var z = _waiting(false)
	check(z != null and z.global_position.y > LINE + 40.0, "one waits down the shaft (y %.0f)" % (z.global_position.y if z else -1.0))
	if z == null:
		await _close(bf)
		return
	var key: String = z.spawn_key
	var side: String = WorldState.stair_down_side(f)
	z.receive_damage(99, "bludgeon")
	var highest: float = z.global_position.y
	for i in range(45):
		await get_tree().physics_frame
		highest = minf(highest, z.global_position.y)
	check(z.is_dead and not z.visible, "0.75 s later there is nothing of it to be seen")
	check(highest > LINE + 40.0, "it never rose out of the shaft on its way (highest %.0f)" % highest)
	var rec: Dictionary = WorldState.killed_zombies.get(key, {})
	check(int(rec.get("floor", -1)) == f - 1 and absf(float(rec.get("x", 0.0)) - float(FOOT_X[side])) < 1.1 and absf(float(rec.get("y", 0.0)) - LINE) < 0.6,
		"it is remembered at the foot of the %s-hand stairs on the floor below (%s)" % [side, str(rec)])
	await _close(bf)
	bf = _floor(f, false)
	await _frames(3)
	check(_laid(bf).is_empty(), "coming back, there is no body on this floor (%d)" % _laid(bf).size())
	check(get_tree().get_nodes_in_group("stair_enemy").all(func(o): return o.spawn_key != key), "nor is the same one waiting there again")
	await _close(bf)
	bf = _floor(f - 1, false)
	await _frames(3)
	var laid := _laid(bf)
	check(laid.size() == 1 and absf(laid[0].position.x - float(FOOT_X[side])) < 1.1 and absf(float(laid[0].get_meta("feet_y")) - FEET) < 0.6, "one floor down, there it lies (%d)" % laid.size())
	await _close(bf)


func _test_near_the_top() -> void:
	print("[killed as it comes out: near the top it falls onto the landing, any deeper it goes back down]")
	for case in [[8.0, true], [-14.0, true], [28.0, false], [60.0, false]]:
		var f := _quiet_world()
		var bf = _floor(f)
		await _frames(4)
		var z = _waiting(false)
		if z == null:
			check(false, "one waits down the shaft")
			await _close(bf)
			continue
		z.global_position.y = LINE + float(case[0])
		var key: String = z.spawn_key
		z.receive_damage(99, "bludgeon")
		await _frames(45)
		var here: bool = int(WorldState.killed_zombies[key]["floor"]) == f
		check(here == bool(case[1]) and z.visible == bool(case[1]) and (not here or absf(z.global_position.y - LINE) < 0.6),
			"%.0f px %s the landing: %s" % [absf(float(case[0])), "below" if float(case[0]) > 0.0 else "over", "it lies there" if here else "back down"])
		await _close(bf)


func _test_quiet_deaths() -> void:
	print("[a death nobody struck (burning, bleeding) is the same fall]")
	for how in ["burnt", "bled"]:
		for up in [true, false]:
			var f := _quiet_world()
			var bf = _floor(f)
			await _frames(4)
			var z = _waiting(up)
			if z == null:
				check(false, "one waits on the stairs")
				await _close(bf)
				continue
			var key: String = z.spawn_key
			z.current_hp = 1
			if how == "burnt":
				z.burn_tick(30.0)
			else:
				z._die()                                    # what WeaponAffliction does when the blood runs out
			await _frames(45)
			var rec: Dictionary = WorldState.killed_zombies.get(key, {})
			check(z.is_dead and not z.stair_mode and int(rec.get("floor", -1)) == (f if up else f - 1) and absf(float(rec.get("y", 0.0)) - LINE) < 0.6 \
				and (absf(z.global_position.y - LINE) < 0.6 if up else not z.visible), "%s %s" % [how, "up the flight: on the landing" if up else "down the shaft: at the foot of the stairs"])
			await _close(bf)


func _test_what_it_carried() -> void:
	print("[what it carried lands on the landing, wherever it was killed]")
	for up in [true, false]:
		var f := _quiet_world()
		var bf = _floor(f)
		await _frames(4)
		var z = _waiting(up)
		if z == null:
			check(false, "one waits on the stairs")
			await _close(bf)
			continue
		# stand it where the seeded roll says "something" (the roll is by building, floor and x)
		var found := false
		for dx in range(0, 40):
			var x: float = z.global_position.x + (float(dx) if z.global_position.x < 600.0 else -float(dx))
			var roll: Dictionary = WorldState.roll_zombie_loot(Vector2(x, 0.0), f)
			if not roll.is_empty():
				WorldState.world_drops.erase(str(roll["key"]))
				z.global_position.x = x
				found = true
				break
		check(found, "a spot where it carries something")
		var before: Array = bf.get_children()                 # (a plant floor has things lying on it already)
		z.receive_damage(99, "bludgeon")
		var drops: Array = bf.get_children().filter(func(c): return c not in before and c.has_method("toss"))
		check(drops.size() == 1, "it drops it (%d)" % drops.size())
		if drops.size() == 1:
			var d = drops[0]
			var top: float = INF
			for i in range(90):
				await get_tree().physics_frame
				top = minf(top, d.global_position.y)
			check(d.global_position.y > FEET - 20.0 and d.global_position.y <= FEET and top > 240.0, "%s: it comes to rest on the corridor's floor (y %.0f, never above %.0f)" % ["up the flight" if up else "down the shaft", d.global_position.y, top])
			var reg: Dictionary = WorldState.world_drops.get(str(d.drop_key), {})
			check(absf(float(reg.get("y", 0.0)) - d.global_position.y) < 3.0, "and is remembered there (%s)" % str(reg.get("y", "-")))
		await _close(bf)


func _test_alight_on_the_steps() -> void:
	print("[one that catches fire on the steps comes off them at once]")
	for lit in [true, false]:
		var f := _quiet_world()
		var bf = _floor(f)
		await _frames(4)
		var player = get_tree().get_first_node_in_group("player")
		player.global_position.x = 675.0                      # half a corridor away from both: nobody has been noticed
		var waiting := [_waiting(true), _waiting(false)]
		check(waiting[0] != null and waiting[1] != null, "one on each staircase")
		if waiting[0] == null or waiting[1] == null:
			await _close(bf)
			continue
		if lit:
			for z in waiting:
				z.on_fire = true
		await _frames(180)
		check(waiting.all(func(z): return is_instance_valid(z) and z.stair_mode != lit), "alight, both are on the corridor's floor inside 3 s" if lit else "and unlit, both are still waiting")
		if lit:
			check(waiting.all(func(z): return absf(z.global_position.y - LINE) < 1.0), "standing on it (%s)" % str(waiting.map(func(z): return snappedf(z.global_position.y, 0.1))))
		await _close(bf)


func _test_old_saves() -> void:
	print("[a save that remembers bodies half way up and half way down the stairs]")
	var f := _quiet_world()
	var scene := "res://scenes/building_floors.tscn"
	WorldState.killed_zombies["old:up"] = {"x": 188.0, "y": 331.0, "floor": f, "scene": scene, "apartment_id": "", "type": "standard"}
	WorldState.killed_zombies["old:shaft"] = {"x": 1204.0, "y": 461.0, "floor": f, "scene": scene, "apartment_id": "", "type": "standard"}
	WorldState.killed_zombies["old:floor"] = {"x": 700.0, "y": 370.0, "floor": f, "scene": scene, "apartment_id": "", "type": "standard"}
	WorldState.killed_zombies["old:big"] = {"x": 800.0, "y": 374.0, "floor": f, "scene": scene, "apartment_id": "", "type": "big"}
	var bf = _floor(f, false)
	await _frames(3)
	var at: Array = _laid(bf).map(func(b): return [roundi(b.position.x), snappedf(float(b.get_meta("feet_y")), 0.1)])
	at.sort()
	check(at == [[188, 419.0], [700, 419.0], [800, 419.0]], "the one up the flight is laid on the floor, the one in the shaft not at all, the rest as they were (%s)" % str(at))
	await _close(bf)


func _test_nobody_waits_in_a_fire() -> void:
	print("[nobody waits on a staircase that is burning, and putting it out conjures nobody up]")
	var met := {"top": 0, "blaze": 0, "foot": 0, "elsewhere": 0}
	var wrong := []
	WorldState.dev_force_stair_enemies = false
	for s in range(400):
		WorldState.new_game()
		WorldState.current_run = 1 + s % 2
		var run: int = WorldState.current_run
		var origins: Array = range(2, 27).filter(func(o): return WorldState._fire_origin_seeded(o))
		for f in range(3, 27):
			var here: int = WorldState.fire_intensity(f)
			var below: int = WorldState.fire_intensity(f - 1)
			if (here < 0 and below < 0) or WorldState._stair_barricade_seeded(f):
				continue
			var got: int = WorldState.stair_enemy_count(f)
			# how many would wait there if nothing in this building had ever burned (every fire put out in a run before this one)
			for o in origins:
				WorldState.fire_dealt_with[str(o)] = 0
			var plain: int = WorldState.stair_enemy_count(f)
			WorldState.fire_dealt_with.clear()
			if plain == 0:
				continue
			var kind := "elsewhere"
			if here == 1:
				kind = "blaze"
			elif here == 0 and WorldState.fire_spawn_kind(f) == WorldState.FIRE_SPAWN_DOWN:
				kind = "top"
			elif below == 0 and WorldState.fire_spawn_kind(f - 1) == WorldState.FIRE_SPAWN_ARRIVAL:
				kind = "foot"
			met[kind] += 1
			if got != (plain if kind == "elsewhere" else 0):
				wrong.append([s, f, kind, got, plain])
			if kind != "elsewhere":
				for o in origins:                                   # every fire put out THIS run
					WorldState.fire_dealt_with[str(o)] = run
				if WorldState.stair_enemy_count(f) != 0:
					wrong.append([s, f, kind, "put out", WorldState.stair_enemy_count(f)])
				WorldState.fire_dealt_with.clear()
				for g in [f, f - 1]:                                # or drowned by the sprinklers
					WorldState.floor_flooded["%d:%d" % [g, run]] = true
					WorldState.fire_origin_flooded[str(g)] = run
				if WorldState.stair_enemy_count(f) != 0 or WorldState.fire_intensity(f) >= 0:
					wrong.append([s, f, kind, "drowned", WorldState.stair_enemy_count(f)])
				WorldState.floor_flooded.clear()
				WorldState.fire_origin_flooded.clear()
	check(int(met["top"]) >= 20 and int(met["blaze"]) >= 20 and int(met["foot"]) >= 8 and int(met["elsewhere"]) >= 20, "staircases of every sort were met (%s)" % str(met))
	check(wrong.is_empty(), "empty where the stairs stood in the fire, before and after it is put out; as they would have been anywhere else (%d wrong: %s)" % [wrong.size(), str(wrong.slice(0, 4))])


func _creature(kind: String, at: Vector2, key: String) -> Node:
	var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
	z.spawn_key = key
	add_child(z)
	z.global_position = at
	return z


## A Bloated on the wall or the ceiling (a breached flat's nest) is brought down by a blow; the flames, or its own blood, bring it down too.
func _test_off_the_wall() -> void:
	print("[a Bloated that dies on the wall or the ceiling lies on the floor]")
	WorldState.new_game()
	const FLOOR_Y := 374.0
	for how in ["burnt", "bled"]:
		for on in ["wall", "ceiling"]:
			var key := "t:%s_%s" % [how, on]
			var c := _creature("crawler", Vector2(400.0, FLOOR_Y), key)
			await get_tree().physics_frame
			c.global_position.y = FLOOR_Y                       # (there is no floor under this test: hold it up)
			c.start_on_wall(on, FLOOR_Y, "body-rest")
			await _frames(2)
			var was: float = c.global_position.y
			if how == "burnt":
				c.current_hp = 1
				c.burn_tick(30.0)
			else:
				c._die()
			check(was < FLOOR_Y - 20.0 and c.is_dead and absf(c.global_position.y - FLOOR_Y) < 0.6 and absf(c.animated_sprite.rotation) < 0.001 and not c.animated_sprite.flip_v,
				"%s on the %s (y %.0f): on the floor, the right way up (y %.1f)" % [how, on, was, c.global_position.y])
			check(absf(float(WorldState.killed_zombies[key]["y"]) - FLOOR_Y) < 0.6, "and remembered there")
			await _clear()
	var hit := _creature("crawler", Vector2(400.0, FLOOR_Y), "t:hit")
	await get_tree().physics_frame
	hit.global_position.y = FLOOR_Y
	hit.start_on_wall("ceiling", FLOOR_Y, "body-rest")
	check(hit.animated_sprite.flip_v, "one hangs from the ceiling, upside down")
	hit.current_hp = 50
	hit.receive_damage(1, "bludgeon")
	check(not hit.is_dead and not hit.animated_sprite.flip_v and absf(hit.global_position.y - FLOOR_Y) < 0.6, "a blow that does not kill it brings it down the right way up")
	await _clear()
	var lit := _creature("crawler", Vector2(400.0, FLOOR_Y), "t:lit")
	var cold := _creature("crawler", Vector2(700.0, FLOOR_Y), "t:cold")
	await get_tree().physics_frame
	for c in [lit, cold]:
		c.global_position.y = FLOOR_Y
		c.start_on_wall("wall", FLOOR_Y, "body-rest")
	lit.on_fire = true
	var let_go := false
	for i in range(60):
		await get_tree().physics_frame
		if lit.wall_mode == "":
			let_go = absf(lit.global_position.y - FLOOR_Y) < 8.0
			break
	check(let_go, "alight up there, it lets go and comes down (y %.0f)" % lit.global_position.y)
	check(cold.wall_mode == "wall", "and one that is not stays where it is")
	await _clear()


func _test_between_two_floors() -> void:
	print("[killed stepping up to a balcony or down from it: on one floor or the other]")
	for kind in ["standard", "big"]:
		for case in [[10.0, 0.0, false], [26.0, 34.0, true]]:
			var line: float = LINE if kind == "standard" else 374.0
			var z := _creature(kind, Vector2(400.0, line), "t:climb")
			await get_tree().physics_frame
			z._plane_floor_y = line
			z.balcony_center_x = 400.0
			z._plane_climb = 1
			z.position.y = line - float(case[0])
			z._die()
			check(absf(z.position.y - (line - float(case[1]))) < 0.6 and bool(z.on_balcony_plane) == bool(case[2]) and int(z._plane_climb) == 0,
				"%s, %.0f px up: it lies on the %s" % [kind, float(case[0]), "balcony" if case[2] else "floor"])
			await _clear()


func _clear() -> void:
	for z in get_tree().get_nodes_in_group("zombie"):
		if z.get_parent() == self:
			z.free()
	await get_tree().process_frame
