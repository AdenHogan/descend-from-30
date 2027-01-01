extends Node
# THE DEAD STAY INSIDE THE WALLS (owner 2026-12-02: "there are enemies trapped behind the walls"). An enemy's collision shape is ~20 px wide but its drawing is 80-200 px wide, so one pressed against an end wall had up
# to 45 px of its VISIBLE body drawn inside the wall. `Room._contain_the_dead` keeps every living enemy's visible pixels between the two walls (after the enemies' own physics each tick).
# Run: godot --headless res://tests/enemy_wall_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== enemy wall test ===")
	await get_tree().process_frame
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.master_seed = 12345
	WorldState.apartment_layouts.clear()
	WorldState.current_run = 1
	WorldState.current_apartment_id = "1502"
	WorldState.current_floor = 15
	WorldState.spawn_source = ""
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	for i in range(4):
		await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if room.is_ancestor_of(z):
			z.queue_free()
	await get_tree().process_frame
	get_tree().get_first_node_in_group("player").queue_free()                # (nobody to shove out of the front door: that changes the scene, and the suite ends with it)
	await get_tree().process_frame
	var wl: float = float(room.wall_foot_left)
	var wr: float = float(room.wall_foot_right)
	check(wr > wl + 400.0, "the room's walls are known (%.0f..%.0f)" % [wl, wr])
	var worst := 0.0
	var worst_what := ""
	for kind in ["standard", "big", "crawler", "longarm", "spitter", "flyer", "overgrown", "rotten", "crawler_rotten"]:
		for side in ["left", "right"]:
			for flip in [false, true]:
				var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
				z.global_position = Vector2((wl + wr) * 0.5, 321.0)          # placed mid-flat, as a spawned enemy is...
				room.add_child(z)
				var spr: AnimatedSprite2D = z.get_node("AnimatedSprite2D")
				spr.flip_h = flip
				z.set_process(false)
				for i in range(6):
					await get_tree().physics_frame
				z.global_position.x = wl + 2.0 if side == "left" else wr - 2.0   # ...then pressed against the wall, as a chase does
				for i in range(30):                                       # (a fresh enemy has no collision for its first few ticks)
					await get_tree().physics_frame
				var tex = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
				var img: Image = tex.get_image()
				var used: Rect2i = img.get_used_rect()
				var sc: float = absf(spr.global_scale.x)
				var half_w: float = float(img.get_width()) * 0.5
				var lx: float = (half_w - float(used.position.x)) * sc
				var rx: float = (float(used.end.x) - half_w) * sc
				if spr.flip_h:
					var t_: float = lx
					lx = rx
					rx = t_
				var ctr: float = spr.global_position.x
				var past: float = maxf(wl - (ctr - lx), (ctr + rx) - wr)
				if past > worst:
					worst = past
					worst_what = "%s at the %s wall, %s" % [kind, side, "flipped" if flip else "unflipped"]
				z.queue_free()
	check(worst <= 6.0, "no enemy kind shows more than 6 px of its visible body past a wall, any side, any facing (worst %.0f px: %s)" % [worst, worst_what])
	# a spawned flat: the placed enemies already sit inside
	var inside := true
	for z in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(z) and room.is_ancestor_of(z) and (z.global_position.x < wl or z.global_position.x > wr):
			inside = false
	check(inside, "nothing stands outside the flat")
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)
