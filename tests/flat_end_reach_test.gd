extends Node
# A PLAYER STANDING AT A FLAT'S END CAN STILL BE REACHED (round 53e). The descent bot sat 30 s pinned against the far wall of a flat on floor 17 while a chasing Servant "chased" from 46 px
# away and never bit: `Room._contain_the_dead` holds an enemy's DRAWN body inside the walls, so the Servant's origin (its arms reach 60 px forward) could not come nearer the wall foot than
# 60 px, and a player may stand 13 px from the foot - for the last ~10 px at either end of every flat nothing that bites could get within its reach (a place to be safe from everything,
# found by walking into the corner). The fix: the limit gives way as far as the player needs (an enemy may stand where it can STRIKE them, `attack_reach()`), and no further.
# Run: godot --headless res://tests/flat_end_reach_test.tscn

const KINDS := {
	"standard": "res://scenes/enemy_zombie_standard.tscn",
	"big": "res://scenes/enemy_zombie_big.tscn",
	"crawler": "res://scenes/enemy_zombie_crawler.tscn",
	"longarm": "res://scenes/enemy_zombie_longarm.tscn",
}
const OVERHANG_MAX := 14.0               # px of a drawn body past the wall foot that is allowed while it strikes a player standing at the very end (a Servant's hands reach 9-11)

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
	WorldState.god_mode = true            # a bite must not end the run (a death changes the scene under the test); what is read is the enemy's own state
	WorldState.master_seed = seed_
	WorldState.apartment_layouts.clear()
	WorldState.current_run = run_


func _build(apt: String, floor_num: int) -> Node:
	WorldState.current_apartment_id = apt
	WorldState.current_floor = floor_num
	WorldState.spawn_source = ""
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	for i in range(8):
		await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):          # the flat's own enemies are not the subject
		if is_instance_valid(z) and room.is_ancestor_of(z):
			z.queue_free()
	await get_tree().physics_frame
	return room


func _drop(room: Node) -> void:
	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## The player walks into the corner at the end FAR from the front door (the near end is the exit); returns that end's name.
func _to_far_end(room: Node, apt: String) -> String:
	var pl = room.get_node("Player")
	var far: String = "right" if WorldState.get_entrance_side(apt) == "left" else "left"
	if far == "right":
		pl.global_position.x = float(room.wall_foot_right) - 120.0
		Input.action_press("move_right")
	else:
		pl.global_position.x = float(room.wall_foot_left) + 120.0
		Input.action_press("move_left")
	for i in range(150):
		await get_tree().physics_frame
	Input.action_release("move_right")
	Input.action_release("move_left")
	pl.velocity = Vector2.ZERO
	return far


func _make(room: Node, kind: String, x: float) -> Node:
	var z = load(KINDS[kind]).instantiate()
	z.position = Vector2(x, 321.0 if kind == "standard" else 325.0)
	room.add_child(z)
	z.max_hp = 8
	z.current_hp = 8
	if "detection_range" in z:
		z.detection_range = 400.0
	elif not z.get_script().get_script_constant_map().has("DETECTION_RANGE"):
		z.set("DETECTION_RANGE", 400.0)      # pinned: it rolls its own sight per spawn, and a dark flat shortens it (a test that places an enemy at a gap pins it)
	return z


## How far (px) an enemy's drawn body, in the frame on screen, reaches past either wall's foot (negative = inside).
func _overhang(room: Node, z: Node) -> float:
	var spr: AnimatedSprite2D = z.get_node("AnimatedSprite2D")
	var img: Image = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame).get_image()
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


## Send one enemy of `kind` after the player cornered at the far end; did it get within its own attack reach, did it attack, and how far did its drawn body poke past the wall?
func _cornered(apt: String, floor_num: int, kind: String, label: String) -> void:
	var room = await _build(apt, floor_num)
	var pl = room.get_node("Player")
	var far: String = await _to_far_end(room, apt)
	var px: float = pl.global_position.x
	var z = _make(room, kind, px - 70.0 if far == "right" else px + 70.0)
	var best_gap := 9999.0
	var worst_over := -9999.0
	var attacked := false
	var after_attack := 0
	for i in range(600):
		await get_tree().physics_frame
		if not is_instance_valid(z):
			break
		best_gap = minf(best_gap, absf(z.global_position.x - pl.global_position.x))
		worst_over = maxf(worst_over, _overhang(room, z))           # (every frame: the attack's own frames are the widest)
		if str(z.get("state")) == "attack":
			attacked = true
		if attacked:
			after_attack += 1
			if after_attack >= 150:                                 # ... so keep looking for a few swings once it has begun
				break
	var reach: float = float(z.call("attack_reach")) if is_instance_valid(z) else 0.0
	check(is_instance_valid(z), "%s: the %s is still there" % [label, kind])
	if is_instance_valid(z):
		check(attacked, "%s: a %s sent after a player standing at the %s end reaches it and ATTACKS (closest %.1f px, its reach %.1f, state %s)" % [label, kind, far, best_gap, reach, str(z.get("state"))])
		check(best_gap <= reach, "%s: the %s got within its own attack reach of the cornered player (%.1f <= %.1f)" % [label, kind, best_gap, reach])
		check(worst_over <= OVERHANG_MAX, "%s: its drawn body pokes no more than %.0f px past the wall foot while it does (%.1f)" % [label, OVERHANG_MAX, worst_over])
	await _drop(room)


## The give is only as far as the player needs: a placed enemy that is NOT where it could strike them is still held inside, wherever the player stands.
func _held_back(apt: String, floor_num: int, label: String) -> void:
	var room = await _build(apt, floor_num)
	var pl = room.get_node("Player")
	var far: String = await _to_far_end(room, apt)
	var px: float = pl.global_position.x
	var z = _make(room, "standard", px - 32.0 if far == "right" else px + 32.0)     # beside the player (not inside them: two solid bodies push each other), nearer the wall than it may stand
	z.set_physics_process(false)                                                      # (held still: this is the clamp's own placement, not the enemy's walk)
	z.get_node("AnimatedSprite2D").flip_h = (far == "left")                           # facing the player, as a chaser does: its visible reach FORWARD (60 px) is what the limit is made of
	for i in range(12):
		await get_tree().physics_frame
	px = pl.global_position.x
	var reach: float = float(z.call("attack_reach")) - float(room.END_REACH_SLACK)
	var want: float = px - reach if far == "right" else px + reach
	check(absf(z.global_position.x - want) <= 0.6, "%s: an enemy standing past where it could strike a player at the %s end is put back exactly there (%.1f, want %.1f)" % [label, far, z.global_position.x, want])
	# and with the player in the MIDDLE of the flat nothing changed: the same enemy at the same place is held at the old limit (its drawn body inside the wall)
	pl.global_position.x = (float(room.wall_foot_left) + float(room.wall_foot_right)) * 0.5
	z.global_position.x = float(room.wall_foot_right) - 12.0 if far == "right" else float(room.wall_foot_left) + 12.0
	for i in range(12):
		await get_tree().physics_frame
	check(_overhang(room, z) <= 2.0, "%s: with the player in the middle of the flat the same enemy is held inside the wall (overhang %.1f)" % [label, _overhang(room, z)])
	z.queue_free()
	await _drop(room)


func _ready() -> void:
	print("=== flat end reach test ===")
	await get_tree().process_frame
	_fresh(104, 2)
	# a three-room flat whose front door is on the LEFT (so the right end is the far one) and one whose door is on the RIGHT
	var three_l := "1703"
	var three_r := "1702"
	check(WorldState.apartment_span(three_l) == 3 and WorldState.get_entrance_side(three_l) == "left", "fixture: flat 1703 is a three-room flat with its door on the left")
	check(WorldState.apartment_span(three_r) == 3 and WorldState.get_entrance_side(three_r) == "right", "fixture: flat 1702 is a three-room flat with its door on the right")
	# a two-room flat (the 53c lesson: a flat is not always three rooms)
	var two := ""
	var two_floor := 0
	for f in range(2, 25):
		for c in range(1, 6):
			var a := "%d0%d" % [f, c]
			if two == "" and WorldState.apartment_span(a) == 2:
				two = a
				two_floor = f
	check(two != "", "fixture: a two-room flat exists in this seed")

	for kind in KINDS:
		await _cornered(three_l, 17, kind, "three-room flat, door left")
	for kind in ["standard", "longarm"]:
		await _cornered(three_r, 17, kind, "three-room flat, door right")
	if two != "":
		await _cornered(two, two_floor, "standard", "two-room flat %s" % two)
	await _held_back(three_l, 17, "three-room flat, door left")
	await _held_back(three_r, 17, "three-room flat, door right")

	print("=== done: %d failure(s) ===" % failures)
	get_tree().quit(1 if failures > 0 else 0)
