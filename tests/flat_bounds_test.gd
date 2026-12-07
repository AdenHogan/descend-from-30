extends Node
# NOTHING STANDS OR LIES OUTSIDE A FLAT'S WALLS, WHATEVER ITS LENGTH (owner 2026-12-07, a dark enemy drawn past a kitchen's right wall: "that enemy out of bounds is still not fixed. It looks like enemies
# might be spawning in seeds still based on a three module rule, but we have some two module apartments now"). Two real causes, both measured over 1125 flats before the fix (the same probe, the same flats, after: zero):
#   1. BURNT BODIES were laid at `280 + u * 620` - px of the old 320 px, three-room flat - so a body could lie up to 300 px past a two-room flat's wall (4 of 103 bodies were outside, 2 of them in two-room flats).
#   2. `Room._contain_the_dead` only began to hold an enemy once it had stood inside the walls once (meant for the ones that walk in through the front door), so an enemy the room had itself placed with its DRAWN body past
#      a wall was never touched: 20 enemies, mostly the Chimera leader at the far end of a breached flat, its lashes up to 81 px into the wall.
# Run: godot --headless res://tests/flat_bounds_test.tscn

const KINDS := ["standard", "big", "crawler", "longarm", "spitter"]
const SLACK := 2.0                       # px of drawn body past a wall's foot that still counts as inside

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _fresh(seed_: int, run_: int) -> void:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = true            # this is about where things stand, not a fight: a placed enemy beside the arriving player must never end the run (a death changes the scene under the test)
	WorldState.master_seed = seed_
	WorldState.apartment_layouts.clear()
	WorldState.current_run = run_


## A live flat, built the way the game builds it, with its walls known.
func _build(apt: String, floor_num: int) -> Node:
	WorldState.current_apartment_id = apt
	WorldState.current_floor = floor_num
	WorldState.spawn_source = ""
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	for i in range(6):
		await get_tree().physics_frame
	return room


## The arriving player stands beside the front door, and a body placed there shoves them into the door's exit trigger - they walk out of the flat and the scene changes under the test (it does, in the game:
## room.gd `_arrival_clear_x`). This test is about where things stand, so the player waits in the middle of the flat.
func _player_to_mid(room: Node) -> void:
	var pl = room.get_node_or_null("Player")
	if pl != null:
		pl.global_position.x = (float(room.wall_foot_left) + float(room.wall_foot_right)) * 0.5
		pl.velocity = Vector2.ZERO


func _drop(room: Node) -> void:
	room.queue_free()
	await get_tree().process_frame


## How far (px) a LIVE enemy's drawn body, in the frame on screen, reaches past either wall's foot (negative = inside).
func _overhang(room: Node, z: Node) -> float:
	var spr: AnimatedSprite2D = z.get_node("AnimatedSprite2D")
	var tex = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	var img: Image = tex.get_image()
	var used: Rect2i = img.get_used_rect()
	var s: float = absf(spr.global_scale.x)
	var half_w: float = float(img.get_width()) * 0.5
	var lx: float = (half_w - float(used.position.x)) * s
	var rx: float = (float(used.end.x) - half_w) * s
	if spr.flip_h:
		var t_: float = lx
		lx = rx
		rx = t_
	return maxf(float(room.wall_foot_left) - (spr.global_position.x - lx), (spr.global_position.x + rx) - float(room.wall_foot_right))


## How far a body's drawn DEATH frames (all of them: it falls, then lies) reach past either wall's foot.
func _body_overhang(room: Node, z: Node) -> float:
	var spr: AnimatedSprite2D = z.get_node("AnimatedSprite2D")
	var l := 0.0
	var r := 0.0
	for i in range(spr.sprite_frames.get_frame_count("Death")):
		var img: Image = spr.sprite_frames.get_frame_texture("Death", i).get_image()
		var used: Rect2i = img.get_used_rect()
		var half_w: float = float(img.get_width()) * 0.5
		l = maxf(l, half_w - float(used.position.x))
		r = maxf(r, float(used.end.x) - half_w)
	var s: float = absf(spr.global_scale.x)
	if spr.flip_h:
		var t_: float = l
		l = r
		r = t_
	return maxf(float(room.wall_foot_left) - (spr.global_position.x - l * s), (spr.global_position.x + r * s) - float(room.wall_foot_right))


func _live(room: Node) -> Array:
	var out: Array = []
	for z in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(z) and room.is_ancestor_of(z) and z is CharacterBody2D and z.collision_layer & 1 != 0 and not (str(z.get("wall_mode")) in ["wall", "ceiling"]):
			out.append(z)
	return out


func _bodies(room: Node) -> Array:
	var out: Array = []
	for z in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(z) and room.is_ancestor_of(z) and z is CharacterBody2D and z.collision_layer & 1 == 0 and z.get("is_dead") == true:
			out.append(z)
	return out


func _ready() -> void:
	print("=== flat bounds test ===")
	await get_tree().process_frame

	# --- find the fixtures: flats of each length, a Chimera-led breach, a burnt (blaze) flat of each length ---
	var two: Array = []                  # [seed, run, apt, floor] of two-room flats
	var longarm: Array = []              # three-room BREACHED flats whose leader is a Chimera
	var blaze_two: Array = []            # two-room flats that burned (their dead lie burnt)
	var blaze_three: Array = []
	for seed_ in [4242, 777, 90210, 12345, 8080]:
		for run_ in [1, 2, 3]:
			_fresh(seed_, run_)
			for f in range(2, 25):
				for c in range(1, 6):
					var apt := "%d0%d" % [f, c]
					var span: int = WorldState.apartment_span(apt)
					if span == 2 and two.size() < 10:
						two.append([seed_, run_, apt, f])
					if span >= 3 and longarm.size() < 5 and WorldState.get_door_state(apt) == WorldState.DoorState.BREACHED and WorldState.breach_leader(apt) == "longarm":
						longarm.append([seed_, run_, apt, f])
					if WorldState.apartment_fire_stage(f, c) == WorldState.FIRE_BLAZE:
						if span == 2 and blaze_two.size() < 3:
							blaze_two.append([seed_, run_, apt, f])
						elif span >= 3 and blaze_three.size() < 3:
							blaze_three.append([seed_, run_, apt, f])
	check(two.size() >= 6, "the fixtures exist: two-room flats (%d)" % two.size())
	check(longarm.size() >= 2, "the fixtures exist: breached three-room flats led by a Chimera (%d)" % longarm.size())
	check(blaze_two.size() >= 1 and blaze_three.size() >= 1, "the fixtures exist: burnt flats of both lengths (two-room %d, three-room %d)" % [blaze_two.size(), blaze_three.size()])

	# --- 1. burnt bodies lie inside, on any length of flat ---
	var worst_body := -9999.0
	var worst_body_what := ""
	var bodies_laid := 0
	for fix in [two[0], longarm[0]]:
		_fresh(fix[0], fix[1])
		var room = await _build(fix[2], fix[3])
		check(float(room.wall_foot_right) > float(room.wall_foot_left) + 400.0, "flat %s (%d rooms): its walls are known (%.0f..%.0f)" % [fix[2], room._span, room.wall_foot_left, room.wall_foot_right])
		for z in get_tree().get_nodes_in_group("zombie"):
			if is_instance_valid(z) and room.is_ancestor_of(z):
				z.free()
		var apt_id: String = room.apartment_id
		for i in range(60):                      # sixty different draws of where the bodies lie
			room.apartment_id = "%s_%d" % [apt_id, i]
			room._spawn_burnt_corpses(2)
		room.apartment_id = apt_id
		await get_tree().process_frame
		for z in _bodies(room):
			bodies_laid += 1
			var ov: float = _body_overhang(room, z)
			var out_x: bool = z.global_position.x < float(room.LEFT_WALL_X) or z.global_position.x > float(room._right_x())
			if ov > worst_body or out_x:
				worst_body = maxf(worst_body, ov + (10000.0 if out_x else 0.0))
				worst_body_what = "%d-room flat, x=%.0f, walls %.0f..%.0f" % [room._span, z.global_position.x, room.wall_foot_left, room.wall_foot_right]
		await _drop(room)
	check(bodies_laid >= 200, "burnt bodies were laid across both lengths (%d)" % bodies_laid)
	check(worst_body <= SLACK, "no burnt body, in any of its Death frames, reaches past a wall (worst %.0f px: %s)" % [worst_body, worst_body_what])

	# --- 2. every enemy the room places is held inside from the first tick, whatever it is and wherever it starts ---
	var fix_a: Array = longarm[0]
	_fresh(fix_a[0], fix_a[1])
	var rm = await _build(fix_a[2], fix_a[3])
	_player_to_mid(rm)
	for z in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(z) and rm.is_ancestor_of(z):
			z.free()
	var worst := -9999.0
	var worst_what := ""
	for kind in KINDS:
		for start_x in [150.0, float(rm._x_hi())]:         # the two ends of the draw the room spawns from (WorldState.get_zombie_positions)
			var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
			z.global_position = Vector2(start_x, 321.0)
			rm.add_child(z)
			for i in range(6):
				await get_tree().physics_frame
			var ov: float = _overhang(rm, z)
			if ov > worst:
				worst = ov
				worst_what = "%s placed at x=%.0f, now x=%.0f" % [kind, start_x, z.global_position.x]
			z.free()
	check(worst <= SLACK, "no enemy placed at either end of the spawn range shows more than %.0f px past a wall (worst %.0f px: %s)" % [SLACK, worst, worst_what])

	# --- 3. an enemy coming in through the front door is still let walk in from the wall ---
	var left_door: bool = WorldState.get_entrance_side(rm.apartment_id) == "left"
	var wall_foot: float = float(rm.wall_foot_left) if left_door else float(rm.wall_foot_right)
	var outward: float = -1.0 if left_door else 1.0                            # which way is out through the front door
	var door_x: float = wall_foot + outward * 12.0                             # in the doorway, beyond the wall's foot
	var e = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	e.global_position = Vector2(door_x, 321.0)
	e.set_meta("_door_entrant", true)
	rm.add_child(e)
	for i in range(6):
		await get_tree().physics_frame
	check(absf(e.global_position.x - door_x) < 40.0 or (e.global_position.x - door_x) * outward < 0.0, "a door entrant is not snapped through the wall it is coming in at (x %.0f from %.0f)" % [e.global_position.x, door_x])
	e.global_position.x = wall_foot - outward * 120.0
	for i in range(4):
		await get_tree().physics_frame
	check(e.has_meta("_in_flat"), "...and is held inside once it has stood inside")
	e.global_position.x = wall_foot + outward * 40.0
	for i in range(4):
		await get_tree().physics_frame
	check((e.global_position.x - wall_foot) * outward <= 0.5, "...so it cannot go back out through the wall (x %.0f, wall foot %.0f)" % [e.global_position.x, wall_foot])
	e.free()
	await _drop(rm)

	# --- 4. the real thing: flats built the way the game builds them, of both lengths ---
	var swept := 0
	var live_seen := 0
	var worst_live := -9999.0
	var worst_live_what := ""
	var outside := 0
	var bodies_seen := 0
	var worst_dead := -9999.0
	var sweep: Array = []
	sweep.append_array(two.slice(0, 6))
	sweep.append_array(longarm.slice(0, 3))
	sweep.append_array(blaze_two.slice(0, 2))
	sweep.append_array(blaze_three.slice(0, 2))
	var spans_seen := {}
	for fix in sweep:
		_fresh(fix[0], fix[1])
		var room = await _build(fix[2], fix[3])
		swept += 1
		spans_seen[room._span] = true
		for z in _live(room):
			live_seen += 1
			var ov: float = _overhang(room, z)
			if ov > worst_live:
				worst_live = ov
				worst_live_what = "%s in flat %s (%d rooms), x=%.0f" % [str(z.scene_file_path.get_file()), fix[2], room._span, z.global_position.x]
			if z.global_position.x < float(room.LEFT_WALL_X) or z.global_position.x > float(room._right_x()):
				outside += 1
		for z in _bodies(room):
			bodies_seen += 1
			worst_dead = maxf(worst_dead, _body_overhang(room, z))
			if z.global_position.x < float(room.LEFT_WALL_X) or z.global_position.x > float(room._right_x()):
				outside += 1
		await _drop(room)
	check(spans_seen.has(2) and spans_seen.has(3), "the sweep covered two-room and three-room flats (%d flats, %d live enemies, %d bodies)" % [swept, live_seen, bodies_seen])
	check(live_seen >= 5, "the sweep met enough live enemies to mean something (%d)" % live_seen)
	check(worst_live <= SLACK, "no live enemy of a real flat shows more than %.0f px past a wall (worst %.0f px: %s)" % [SLACK, worst_live, worst_live_what])
	check(worst_dead <= SLACK, "no body of a real flat reaches past a wall (worst %.0f px)" % worst_dead)
	check(outside == 0, "nothing of a real flat has its origin outside the walls (%d)" % outside)

	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)
