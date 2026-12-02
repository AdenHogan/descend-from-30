extends Node
# DEV PROBE (owner 2026-12-02: "there are enemies trapped behind the walls"): builds many flats and measures every enemy against the room's walls, two ways —
#   BODY   does its collision shape overlap anything solid (a wall / a piece of furniture) where it was placed?
#   SPRITE how far does its DRAWN sprite reach past the room's left / right wall?
# Run: godot --headless res://tools/enemy_wall_probe.tscn [-- --seeds=2 --runs=1,3]
var rows: Array = []


func _ready() -> void:
	await get_tree().process_frame
	var seeds := [12345, 777, 90210]
	var runs := [1, 2, 3]
	var built := 0
	var bad_body := 0
	var bad_sprite := 0
	var worst: Array = []
	for seed_ in seeds:
		for run_ in runs:
			WorldState.new_game()
			WorldState.is_first_run = false
			WorldState.master_seed = seed_
			WorldState.apartment_layouts.clear()
			WorldState.current_run = run_
			for f in range(3, 29, 3):
				for c in range(1, 6):
					var apt := "%d0%d" % [f, c]
					if WorldState.get_door_state(apt) == WorldState.DoorState.BREACHED and false:
						continue
					WorldState.current_apartment_id = apt
					WorldState.current_floor = f
					WorldState.spawn_source = ""
					var room = load("res://scenes/room.tscn").instantiate()
					add_child(room)
					if OS.get_environment("PROBE_NOCONTAIN") == "1":
						room.set_physics_process(false)                  # the baseline: the room's wall containment off
					for i in range(4):
						await get_tree().physics_frame
					built += 1
					var wl: float = float(room.LEFT_WALL_X)
					var wr: float = float(room._right_x())
					var space = room.get_world_2d().direct_space_state
					for z in get_tree().get_nodes_in_group("zombie"):
						if not is_instance_valid(z) or not room.is_ancestor_of(z) or not (z is CharacterBody2D):
							continue
						var kind: String = z.scene_file_path.get_file().replace("enemy_zombie_", "").replace(".tscn", "")
						var x: float = z.global_position.x
						# BODY: overlap with anything solid, ignoring the enemy itself and other bodies
						var cs = z.get_node_or_null("CollisionShape2D")
						var body_hits := 0
						if cs != null and cs.shape != null and z.collision_layer & 1 != 0:
							var q := PhysicsShapeQueryParameters2D.new()
							q.shape = cs.shape
							q.transform = cs.global_transform
							q.collision_mask = 1
							q.exclude = [z.get_rid()]
							for hit in space.intersect_shape(q, 8):
								var col = hit.get("collider")
								if col is StaticBody2D or col is TileMapLayer or col is AnimatableBody2D:
									body_hits += 1
						# SPRITE: how far the drawn sprite reaches past the walls
						var spr = z.get_node_or_null("AnimatedSprite2D")
						var reach_l := 0.0
						var reach_r := 0.0
						if spr != null and spr.sprite_frames != null and spr.sprite_frames.has_animation(spr.animation):
							var tex = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
							var img: Image = tex.get_image() if tex != null else null
							if img != null and not img.is_empty():
								var used: Rect2i = img.get_used_rect()          # the VISIBLE pixels of this frame, not the empty cell round them
								var sc: float = absf(spr.global_scale.x)
								var half_w: float = float(img.get_width()) * 0.5
								var lx: float = (half_w - float(used.position.x)) * sc
								var rx: float = (float(used.end.x) - half_w) * sc
								if spr.flip_h:
									var t_: float = lx
									lx = rx
									rx = t_
								var ctr: float = spr.global_position.x
								reach_l = wl - (ctr - lx)
								reach_r = (ctr + rx) - wr
						var wall_overlap: float = maxf(reach_l, reach_r)
						if body_hits > 0:
							bad_body += 1
						if x < wl + 4.0 or x > wr - 4.0:
							bad_sprite += 1
						if body_hits > 0 or x < wl + 4.0 or x > wr - 4.0 or wall_overlap > 24.0:
							worst.append("%s %s seed %d run %d x=%.0f walls %.0f..%.0f body_hits=%d sprite_past_wall=%.0f" % [apt, kind, seed_, run_, x, wl, wr, body_hits, wall_overlap])
					room.queue_free()
					await get_tree().process_frame
	await _pressed_against_walls()
	print("probe (%s): %d flats built; enemies whose BODY overlaps solid: %d; enemies placed outside the walls: %d" % ["containment OFF" if OS.get_environment("PROBE_NOCONTAIN") == "1" else "containment ON", built, bad_body, bad_sprite])
	var over := 0
	var max_over := 0.0
	for w in worst:
		var k: int = w.find("sprite_past_wall=")
		var v: float = float(w.substr(k + 17))
		if v > 6.0:
			over += 1
		max_over = maxf(max_over, v)
	print("  enemies with more than 6 px of VISIBLE body past a wall: %d (worst %.0f px)" % [over, max_over])
	for w in worst.slice(0, 12):
		print("  ", w)
	get_tree().quit(0)


# Every kind pressed against each end wall, facing each way (what a chase does): how much of its VISIBLE body is past the wall after a few physics ticks?
func _pressed_against_walls() -> void:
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
	if OS.get_environment("PROBE_NOCONTAIN") == "1":
		room.set_physics_process(false)
	for i in range(4):
		await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if room.is_ancestor_of(z):
			z.queue_free()
	await get_tree().process_frame
	var wl: float = float(room.wall_foot_left)
	var wr: float = float(room.wall_foot_right)
	var worst_all := 0.0
	for kind in ["standard", "big", "crawler", "longarm", "spitter", "flyer"]:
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
				for i in range(30):                                     # (a fresh enemy has no collision for its first few ticks: give it time to settle)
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
				worst_all = maxf(worst_all, past)
				if past > 6.0 and OS.get_environment("PROBE_DEBUG") == "1":
					print("      cur frame: lx=%.1f rx=%.1f  idle/walk ext=%s  x=%.1f ctr=%.1f wl=%.1f" % [lx, rx, str(room._visible_extents(z)), z.global_position.x, ctr, wl])
					print("      debug: %s x=%.1f spr.x=%.1f scale=%.2f ext=%s anim=%s frame=%d wl=%.0f flip=%s" % [kind, z.global_position.x, spr.global_position.x, sc, str(room._visible_extents(z)), spr.animation, spr.frame, wl, str(spr.flip_h)])
				if past > 6.0:
					print("   pressed: %-8s at the %s wall, %s: %.0f px of visible body past the wall" % [kind, side, "flipped" if flip else "unflipped", past])
				z.queue_free()
	print("  pressed against the walls: worst visible overhang %.0f px" % worst_all)
	room.queue_free()
