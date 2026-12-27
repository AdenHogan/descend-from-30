extends Node

const BF_SCRIPT := preload("res://scripts/building_floors.gd")

# Headless test for the stair-pan groundwork: building_floors can be built as a
# PASSIVE backdrop for a specific floor (no player/enemies/merchant, correct
# door IDs) — what StairPan instances beside the live floor. Also checks the
# StairPan safety guard (disabled by default → never pans).
# Run:  godot --headless res://tests/building_floors_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== building_floors passive / StairPan test ===")
	await _test_passive_backdrop()
	await _test_backdrop_offset_applies()
	_test_stairpan_guard()
	_test_pan_targets()
	await _test_floor_camera()
	await _test_scenery_zombie_plane()
	await _test_pried_arrival_milling()
	await _test_stair_pull_rouses_only_near()
	await _test_barricade_visuals()
	await _test_warning_leaves_the_pause_menu_alone()
	await _test_stair_enemy_spawns()
	await _test_stair_enemy_backdrop()
	await _test_stair_enemy_return_grounded()
	await _test_stair_enemy_one_staircase()
	await _test_follower_same_node()
	await _test_follower_runs_into_stairwell()
	await _test_follower_left_pending()
	await _test_follower_delay_roll()
	await _test_follower_resident()
	await _test_follower_unique_keys()
	_test_followed_away_saved()
	await _test_stair_gates()
	await _test_fire_spawns()
	await _test_merchant_ignores_other_floors_fire()
	await _test_elevator_arrival_stairs()
	await _test_enemies_stand_on_the_line_frame_zero()
	await _test_corridor_art()
	await _test_fire_scars()
	await _test_corridor_decals()
	await _test_corridor_body()
	await _test_floor_signs()
	await _test_door_swing()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


## Esc during the stairwell warning's 0.7 s freeze: when the beat ends the game must not run on under the open menu (round 56).
func _test_warning_leaves_the_pause_menu_alone() -> void:
	print("[the warning beat and the pause menu]")
	var bf = Node2D.new()
	add_child(bf)
	bf.set_script(load("res://scripts/building_floors.gd"))      # (the script on a node already in the tree: only the beat, no floor built)
	bf.set_process(false)
	bf.set_physics_process(false)
	process_mode = Node.PROCESS_MODE_ALWAYS
	bf._warn_hazard("...")
	check(get_tree().paused, "the warning freezes the floor for a beat")
	PauseMenu.toggle(true)
	await get_tree().create_timer(0.9, true).timeout
	check(get_tree().paused and PauseMenu.visible, "Esc during the beat: still paused when it ends")
	PauseMenu.toggle(false)
	check(not get_tree().paused, "...and resuming from the menu runs the game again")
	process_mode = Node.PROCESS_MODE_INHERIT
	HUD.hide_dialogue()
	bf.free()


func _enabled_stair_triggers(bf: Node) -> Array:
	var out: Array = []
	for n in ["stair_left_down_trigger", "stair_left_up_trigger", "stair_right_down_trigger", "stair_right_up_trigger"]:
		var t = bf.get_node_or_null(n)
		if t != null and t.process_mode != Node.PROCESS_MODE_DISABLED:
			out.append(n)
	return out


func _test_elevator_arrival_stairs() -> void:
	# Arriving by elevator must configure the stairwells like a canonical descent —
	# exactly ONE up + ONE down trigger live (zig-zag). The bug: empty stair state left
	# ALL FOUR enabled, so the player tripped the wrong one and the floor count drifted.
	print("[elevator arrival stairs]")
	WorldState.new_game()
	WorldState.tutorial_completed = true
	WorldState.is_first_run = false
	for f in [19, 20]:               # odd + even (canonical side alternates)
		WorldState.current_floor = f
		WorldState.spawn_source = "elevator"
		WorldState.stair_spawn_side = WorldState.canonical_stair_arrival_side(f)
		WorldState.stair_direction = "down"
		var bf = load("res://scenes/building_floors.tscn").instantiate()
		bf.setup_floor = f
		add_child(bf)
		for i in range(4): await get_tree().process_frame
		var en := _enabled_stair_triggers(bf)
		check(en.size() == 2, "floor %d elevator arrival: exactly 2 stair triggers live (%d)" % [f, en.size()])
		var ups := 0
		var downs := 0
		for n in en:
			if str(n).contains("_up_"): ups += 1
			else: downs += 1
		check(ups == 1 and downs == 1, "floor %d: one up + one down live (up=%d down=%d)" % [f, ups, downs])
		bf.free()
		await get_tree().process_frame


func _floor_with_zombies(fallback: int) -> int:
	# new_game() picks a RANDOM master seed and get_floor_zombie_count can legally
	# return 0, so "spawn a floor and expect enemies" is a coin flip — that was the
	# intermittent failure, not a timing problem. Pick a floor this seed actually
	# populates instead of assuming one does.
	for f in range(1, 30):
		if WorldState.get_floor_zombie_count(f) > 0:
			return f
	return fallback


func _test_passive_backdrop() -> void:
	print("[passive backdrop]")
	WorldState.new_game()
	var backdrop_floor := _floor_with_zombies(27)
	WorldState.current_floor = (backdrop_floor + 2) % 29 + 1   # live floor is elsewhere
	WorldState.seed_floor_door_states(backdrop_floor)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = backdrop_floor
	bf.passive = true
	add_child(bf)
	for i in range(6):
		await get_tree().process_frame

	check(bf.get_node_or_null("Player") == null, "passive backdrop drops its Player node")
	# A backdrop DOES show the floor's enemies (seeded identically to the live
	# floor) so they scroll into view during the pan instead of materialising on
	# arrival — but they must be pure scenery: no AI, no collision.
	var scenery := get_tree().get_nodes_in_group("pan_scenery")
	check(scenery.size() > 0, "backdrop shows the next floor's enemies (%d)" % scenery.size())
	var thinking := 0
	for z in scenery:
		if z.is_physics_processing():
			thinking += 1
	check(thinking == 0, "backdrop enemies have no AI running (%d thinking)" % thinking)
	# Doors carry the backdrop floor's apartment IDs.
	var d1 = bf.get_node_or_null("apartment01")
	var want_id := str(backdrop_floor) + "01"
	check(d1 != null and d1.apartment_id == want_id,
		"doors use the backdrop floor's IDs (%s)" % (d1.apartment_id if d1 else "nil"))
	check(bf.get_node_or_null("Merchant") == null, "no merchant on a passive backdrop")
	# The pan offset comes from the floor's tilemap height (not one screen) —
	# that's what removes the grey gap between floors.
	var sp2 = get_node_or_null("/root/StairPan")
	if sp2 != null:
		var spacing = sp2._floor_spacing(bf)
		check(spacing > 0.0, "floor spacing measured from the tilemap (%.0f)" % spacing)
		check(spacing < 1000.0, "floor spacing is a plausible one-floor height (%.0f)" % spacing)
		print("  INFO  measured floor spacing = %.1f world px" % spacing)
	bf.queue_free()
	await get_tree().process_frame


func _test_backdrop_offset_applies() -> void:
	# THE regression that broke every earlier "seamless offset" attempt:
	# building_floors' root used to be a plain Node. CanvasItem transforms only
	# propagate through CanvasItem parents, so a Node2D holder's offset was
	# SILENTLY IGNORED — the backdrop drew exactly on top of the live floor and
	# the camera panned off into grey. Assert the offset lands in WORLD space,
	# not just that the arithmetic is right.
	print("[backdrop offset actually applies]")
	WorldState.new_game()
	WorldState.current_floor = 25
	var holder := Node2D.new()
	add_child(holder)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = 26
	bf.passive = true
	holder.add_child(bf)
	for i in range(4):
		await get_tree().process_frame
	var base_tm = bf.get_node_or_null("TileMapLayer")
	var base_y: float = base_tm.global_position.y
	holder.position = Vector2(0, -192.0)
	await get_tree().process_frame
	var moved_y: float = base_tm.global_position.y
	check(bf is Node2D, "building_floors root is a Node2D (transforms propagate)")
	check(is_equal_approx(moved_y, base_y - 192.0),
		"holder offset reaches the tilemap in world space (%.0f → %.0f)" % [base_y, moved_y])
	# A stacked neighbour must not collide with / trigger on the live floor.
	var counts := _physics_counts(bf)
	check(counts["solid"] == 0, "passive backdrop has no active collision (%d)" % counts["solid"])
	check(counts["monitoring"] == 0, "passive backdrop has no live Area2D triggers (%d)" % counts["monitoring"])
	holder.queue_free()
	await get_tree().process_frame


func _test_floor_camera() -> void:
	# The camera is locked to the FLOOR, not floating with the player: walking to
	# a stairwell pushes the view against the end wall and it stops there.
	print("[scene-locked floor camera]")
	var sp = get_node_or_null("/root/StairPan")
	WorldState.new_game()
	WorldState.current_floor = 25
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = 25
	bf.passive = true
	add_child(bf)
	for i in range(4):
		await get_tree().process_frame
	var tm = bf.get_node_or_null("TileMapLayer")
	# Junk row is gone: the floor is its solid content only.
	check(sp.strip_junk_rows(tm) == 0, "junk rows already stripped on build")
	var b: Rect2 = sp.floor_band(tm)
	check(is_equal_approx(b.size.y, 192.0), "floor band is the full 12-tile corridor (%.0f)" % b.size.y)
	check(is_equal_approx(b.position.y, 243.0), "floor top is the raised ceiling (%.0f)" % b.position.y)

	# The hallway's tilemap is TALLER than a floor (blue filler above + below).
	# It must still frame to the same band, or floor 30 zooms differently from 29.
	var hall = load("res://scenes/hallway.tscn").instantiate()
	var htm: TileMapLayer = hall.get_node_or_null("TileMapLayer")
	var hb: Rect2 = sp.floor_band(htm)
	check(is_equal_approx(hb.size.y, b.size.y) and is_equal_approx(hb.position.y, b.position.y),
		"hallway frames the SAME band as a floor (%.0f..%.0f)" % [hb.position.y, hb.position.y + hb.size.y])
	hall.free()

	var cam := Camera2D.new()
	add_child(cam)
	sp.apply_floor_camera(cam, b)
	# The floor's bottom edge must land exactly where the view ends: there is NO HUD bar any more
	# (HUD_BAR_H 0, owner round 26c), so the floor fills the whole screen — no void below it, no slice hidden.
	var floor_bottom_screen: float = (b.position.y + b.size.y - float(cam.limit_top)) * cam.zoom.y
	check(absf(floor_bottom_screen - (648.0 - sp.HUD_BAR_H)) <= 1.0,
		"the floor fills the view down to the screen edge (%.0f vs %.0f)" % [floor_bottom_screen, 648.0 - sp.HUD_BAR_H])
	check(cam.limit_left == int(b.position.x), "camera stops at the left wall (%d)" % cam.limit_left)
	check(cam.limit_right == int(b.position.x + b.size.x), "camera stops at the right wall (%d)" % cam.limit_right)
	check(cam.limit_top == int(b.position.y), "camera never rises above the ceiling (%d)" % cam.limit_top)
	# Vertical limits span exactly one view height → the camera cannot drift up
	# or down at all, so no grey above the ceiling or below the floor.
	var view_h: float = 648.0 / cam.zoom.y
	check(absf(float(cam.limit_bottom - cam.limit_top) - view_h) <= 1.0,
		"vertical limits pin the view to one floor (range %d vs view %.0f)"
			% [cam.limit_bottom - cam.limit_top, view_h])
	check(cam.zoom.y > 2.5, "zoomed so the floor fills the play area (%.2f)" % cam.zoom.y)
	cam.queue_free()
	bf.queue_free()
	await get_tree().process_frame


func _test_scenery_zombie_plane() -> void:
	# A backdrop zombie must stand on the SAME plane a live one settles to,
	# otherwise it visibly warps up the instant the floor commits. This measures
	# the real settled Y, so if collision shapes ever change the constant in
	# building_floors.gd fails here instead of silently drifting.
	print("[scenery zombie stands on the live plane]")
	WorldState.new_game()
	var live_floor := _floor_with_zombies(25)
	WorldState.current_floor = live_floor
	var live = load("res://scenes/building_floors.tscn").instantiate()
	live.setup_floor = live_floor
	add_child(live)
	# Drop the floor's Player so the seeded zombies (crawlers now hit for double) can't
	# kill it mid-measure — a death would fire the time-skip and free this test scene.
	var _pl = live.get_node_or_null("Player")
	if _pl != null:
		_pl.queue_free()
	# Measure an explicitly-spawned STANDARD zombie: the seeded mix now includes crawlers
	# (which rest on their own 374 line), so grabbing "a live zombie" could read the wrong
	# rig. A known standard proves ZOMBIE_SETTLED_Y is where the standard rig actually rests.
	for i in range(4):
		await get_tree().process_frame
	var std = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	live.add_child(std)
	std.global_position = Vector2(640, 388.0)
	for i in range(80):                 # fully settles by ~frame 60 (measured)
		await get_tree().process_frame
	var settled: float = std.global_position.y
	check(settled > 0.0, "a live standard zombie settled to measure (%.1f)" % settled)
	if settled > 0.0:
		check(absf(settled - live.ZOMBIE_SETTLED_Y) <= 2.0,
			"ZOMBIE_SETTLED_Y matches where a live zombie rests (%.1f vs %.1f)"
				% [live.ZOMBIE_SETTLED_Y, settled])
	live.queue_free()
	await get_tree().process_frame


func _physics_counts(node: Node) -> Dictionary:
	var out := {"solid": 0, "monitoring": 0}
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CollisionObject2D:
			if n.collision_layer != 0 or n.collision_mask != 0:
				out["solid"] += 1
			if n is Area2D and (n.monitoring or n.monitorable):
				out["monitoring"] += 1
		for c in n.get_children():
			stack.append(c)
	return out


func _test_stairpan_guard() -> void:
	print("[StairPan guard]")
	var sp = get_node_or_null("/root/StairPan")
	check(sp != null, "StairPan is an autoload singleton")
	if sp == null:
		return
	# Enabled: pans between EVERY floor, lobby (0) and hallway (30) included — but never
	# off the ends of the building. (The per-staircase + real-scene checks live in
	# transition_seam_test, which runs them from actual floor scenes.)
	check(sp.ENABLED, "StairPan is enabled")
	check(not sp.can_pan(-1), "no pan below the lobby")
	check(not sp.can_pan(31), "no pan above the top floor")
	check(sp.scene_for_floor(30).ends_with("hallway.tscn") and sp.scene_for_floor(0).ends_with("lobby.tscn")
		and sp.scene_for_floor(15).ends_with("building_floors.tscn"), "each floor builds its real scene")


func _test_pan_targets() -> void:
	print("[seamless pan targets]")
	var sp = get_node_or_null("/root/StairPan")
	if sp == null:
		return
	# The whole seamlessness rests on one invariant: at the end of the pan the
	# camera-relative-to-player equals the live camera offset, so when the
	# destination scene loads (player at spawn, camera at spawn+offset) the first
	# frame is identical to the last pan frame — no jump, no hard cut.
	var cam_offset := Vector2(6, -19)
	var spawn := Vector2(188, 391)     # SPAWN_LEFT_BOTTOM
	var down_t = sp.pan_targets(spawn, cam_offset, 176.0)
	check(down_t["cam_target"] - down_t["player_target"] == cam_offset,
		"down: end framing matches destination (seamless commit)")
	check(down_t["player_target"] == spawn + Vector2(0, 176.0),
		"down: player ends one floor below on the backdrop")
	var up_t = sp.pan_targets(Vector2(148, 391), cam_offset, -176.0)
	check(up_t["cam_target"] - up_t["player_target"] == cam_offset,
		"up: end framing matches destination (seamless commit)")
	# Player + camera move by the SAME delta → player holds a fixed screen spot.
	var start_player := spawn
	var start_cam := spawn + cam_offset
	var player_delta = down_t["player_target"] - start_player
	var cam_delta = down_t["cam_target"] - start_cam
	check(player_delta == cam_delta, "player and camera slide by an identical delta")
	# Floors are contiguous: the offset is exactly one floor height (no gap).
	check(down_t["delta"] == Vector2(0, 176.0), "floor offset is exactly one floor height")


func _test_pried_arrival_milling() -> void:
	# Phase 3: arriving via a crowbar pry, the destination floor's dead have
	# gathered at the stairwell you tore open — clustered by the arrival stairs
	# and roused — rather than spread evenly along the corridor.
	print("[pried-arrival milling]")
	WorldState.new_game()
	var f := _floor_with_zombies(27)
	WorldState.current_floor = f
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	WorldState.stair_spawn_side = "left"   # land on the LEFT stairwell
	WorldState.pending_pry_arrival_floor = f
	WorldState.seed_floor_door_states(f)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	# _ready runs synchronously on add_child: the horde exists, positioned +
	# roused, before any physics has had a chance to move it.
	var zs: Array = []
	for z in get_tree().get_nodes_in_group("zombie"):
		if not z.is_in_group("pan_scenery"):
			zs.append(z)
	check(zs.size() > 0, "pried arrival spawned the floor's horde (%d)" % zs.size())
	var all_in_band := true
	var all_roused := true
	for z in zs:
		# A stair-horde on the FAR stairwell is a separate hazard (docked + sliced there),
		# not the arrival's milling dead — exclude it so the seed's horde placement can't
		# skew the milling asserts.
		if z.is_in_group("stair_enemy"):
			continue
		# the band starts BF_SCRIPT.PRY_ARRIVAL_CLEAR px further along than the old 245..470 (owner round 48i: "no time to process")
		if z.global_position.x < 245.0 + BF_SCRIPT.PRY_ARRIVAL_CLEAR - 10.0 or z.global_position.x > 470.0 + BF_SCRIPT.PRY_ARRIVAL_CLEAR + 30.0:
			all_in_band = false
		if z.alert_timer <= 0.0:
			all_roused = false
	check(all_in_band, "horde gathers along the LEFT arrival stairwell's side - %d px or more from it, not on top of it" % int(BF_SCRIPT.PRY_ARRIVAL_CLEAR))
	check(all_roused, "arrival horde is roused (alerted)")
	check(WorldState.pending_pry_arrival_floor == -1, "arrival flag consumed after milling")
	bf.queue_free()
	await get_tree().process_frame


func _test_stair_pull_rouses_only_near() -> void:
	# Phase 4: a cross-floor pull rouses ONLY the dead seeded near the arrival
	# stairwell — never the ones dozing deeper in the corridor. Invariant checked
	# regardless of how the seed happened to distribute them.
	print("[cross-floor pull: only near-stair roused]")
	WorldState.new_game()
	var f := _floor_with_zombies(27)
	WorldState.current_floor = f
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	WorldState.stair_spawn_side = "left"
	WorldState.pending_pry_arrival_floor = -1
	WorldState.pending_stair_pulls[str(f) + ":" + str(WorldState.current_run)] = true
	WorldState.seed_floor_door_states(f)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	var near_x: float = 265.0 + WorldState.STAIR_PULL_NEAR   # left arrival threshold
	var roused_far := 0
	var roused_total := 0
	for z in get_tree().get_nodes_in_group("zombie"):
		if z.is_in_group("pan_scenery"):
			continue
		if z.alert_timer > 0.0:
			roused_total += 1
			if z.global_position.x > near_x:
				roused_far += 1
	check(roused_far == 0, "no far-corridor zombie was roused by the pull (%d)" % roused_far)
	check(not WorldState.has_stair_pull(f), "pull flag consumed after arrival")
	print("  INFO  roused %d near-stair zombie(s) on floor %d" % [roused_total, f])
	bf.queue_free()
	await get_tree().process_frame


func _test_barricade_visuals() -> void:
	# A crate stack spawns in front of every blocked stairwell (up AND down), so a
	# barricade is visible on the floor, not just felt on a pry attempt.
	print("[barricade visuals]")
	WorldState.new_game()
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_BARRICADE   # every stairwell blocked
	WorldState.current_floor = 15
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	WorldState.stair_spawn_side = "left"
	WorldState.pending_pry_arrival_floor = -1
	WorldState.seed_floor_door_states(15)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	# _ready runs synchronously: a prop lives at BOTH active stairwells, each
	# VISIBLE because both are barricaded (F2 mode → both sides shown).
	var props: Array = get_tree().get_nodes_in_group("barricade_prop")
	check(props.size() == 2, "a prop lives at each active stairwell (%d)" % props.size())
	var visible_ends := 0
	for p in props:
		if p.visible and (p.global_position.x < 300.0 or p.global_position.x > 1000.0):
			visible_ends += 1
	check(visible_ends == 2, "both stairwells show visible crates in barricade mode (%d)" % visible_ends)
	# The two props are this floor's DOWN-stair (choke = floor, the descent block)
	# and its UP-stair back to the floor above (choke = floor+1) — so a barricade
	# you balconied past above is still visible here on the stair leading back up.
	var chokes := {}
	for p in props:
		chokes[p.choke_floor] = true
	check(chokes.has(15) and chokes.has(16),
		"props cover the descent stair (15) AND the up-stair back (16)")
	# Round 54c: the DOWN stairwell's pile sits ON THE STEPS (one crate wide, toward the wall), so the banister beside it - the jump over the
	# barricade - stays in plain view; the up stairwell (no banister) keeps the wide pile. Measured off the art the prop draws; every heap is measured, not only the one this building rolls.
	var down_checked := 0
	for p in props:
		var box: Rect2 = p.extent()
		box.position += p.global_position
		if p.choke_floor == 15:
			var down = null
			for n in bf.get_children():
				if n is Area2D and n.get("direction") == "down" and n.get("banister") != null and absf(n.global_position.x - p.global_position.x) <= p.STEPS_SHIFT + 0.01:
					down = n
			check(down != null and p.on_steps, "the descent pile is the narrow heap on the steps")
			if down != null:
				var bzone := Rect2(down.banister_x() - down.BANISTER_HALF_W, 0.0, down.BANISTER_HALF_W * 2.0, 1.0)
				# A 2 px clearance each side: Rect2.intersects ignores edges that only TOUCH, so a pile sitting exactly on the zone's edge would pass without it.
				var clear_zone := Rect2(bzone.position.x - 2.0, box.position.y, bzone.size.x + 4.0, box.size.y)
				check(not box.intersects(clear_zone),
					"the pile (x %.0f..%.0f) leaves the banister zone (x %.0f..%.0f) clear by 2 px" % [box.position.x, box.end.x, bzone.position.x, bzone.end.x])
				check(box.position.x >= 115.0 and box.end.x <= 1235.0, "...and stays inside the corridor's walls (115..1235)")
				check(box.size.x <= p.STEPS_MAX_W, "...a narrow stack (%.0f px)" % box.size.x)
				down_checked += 1
		else:
			check(not p.on_steps and box.size.x >= 80.0, "the up stairwell's pile is still the wide one (%.0f px)" % box.size.x)
	for heap in props[0].HEAPS:
		var steps_w: float = props[0].ART[heap + "_steps"].get_width()
		var wide_w: float = props[0].ART[heap + "_wide"].get_width()
		check(steps_w <= props[0].STEPS_MAX_W and wide_w >= 80.0 and wide_w <= 96.0, "heap %s: %.0f px on the steps, %.0f px across an up stairwell" % [heap, steps_w, wide_w])
	check(down_checked == 1, "exactly one descent pile was measured (%d)" % down_checked)
	bf.queue_free()
	await get_tree().process_frame
	# With no barricade (cleared), the props exist but self-hide (visual matches
	# the block, so it can never show crates where you can walk through).
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.clear_stair_block(15)
	WorldState.clear_stair_block(16)
	var bf2 = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf2)
	var any_visible := false
	for p in get_tree().get_nodes_in_group("barricade_prop"):
		if p.visible:
			any_visible = true
	check(not any_visible, "no VISIBLE barricade crates on an unblocked floor")
	bf2.queue_free()
	await get_tree().process_frame


func _test_stair_enemy_spawns() -> void:
	# A seeded stairwell spawns a SINGLE standard zombie partway down the stairs,
	# sliced into the shaft (both active stairwells in dev horde mode), in the
	# "stair_enemy" group. It emerges onto the corridor when the player nears.
	print("[stair horde spawns]")
	WorldState.new_game()
	WorldState.dev_force_stair_enemies = true   # force one stair enemy per active stairwell
	WorldState.current_floor = 15
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	WorldState.stair_spawn_side = "left"
	WorldState.pending_pry_arrival_floor = -1
	WorldState.seed_floor_door_states(15)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	var horde := get_tree().get_nodes_in_group("stair_enemy")
	# One enemy per active stairwell — two active (one up + one down) in dev mode.
	check(horde.size() == 2, "one stairwell enemy per active stairwell (%d)" % horde.size())
	# Each starts IN the shaft: stair mode, tucked to a stairwell centre (an end), sunk
	# down on the steps (below the corridor line), passable + unharmable until it emerges.
	var all_in_shaft := true
	for z in horde:
		if not z.stair_mode:
			all_in_shaft = false
		if z.get_collision_layer_value(1):
			all_in_shaft = false            # body collision must be OFF on the steps (can't shove/wall the player)
		if z.global_position.x > 260.0 and z.global_position.x < 1090.0:
			all_in_shaft = false            # not tucked into a stairwell
		if absf(z.global_position.y - 391.0) < 8.0:
			all_in_shaft = false            # should be OFF the plane, on the steps (up OR down), not standing on the corridor
	check(all_in_shaft, "the stairwell enemy waits IN the shaft (stair mode, no body collision, off the plane)")
	# It is ALWAYS killable — no softlock. A hit pulls it OUT of stair mode into normal
	# handling instead of being unharmable, so it can always be dealt with.
	var z0 = horde[0]
	z0.receive_damage(1, "blade")
	check(not z0.stair_mode, "a hit pulls a stairwell enemy off the steps (killable, never a softlock)")
	# (Stairwell enemies are decoupled from hazards now — a barricade may coexist here.)
	bf.queue_free()
	await get_tree().process_frame
	WorldState.dev_force_stair_enemies = false


func _capture_follower_to_floor_13():
	# The set-up the next tests share: floor 14's first stair enemy chases the player onto the stairs (exactly what stairwell._capture_follower does), the origin floor is
	# freed, and the player arrives on floor 13. Returns {eid, bf2, pl}: the follower's instance id, the arrival floor (its own clock stopped: a test drives it), its player.
	WorldState.new_game(); WorldState.tutorial_completed = true; WorldState.is_first_run = false
	WorldState.dev_force_stair_enemies = true
	WorldState.current_floor = 14; WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"; WorldState.stair_spawn_side = "left"
	WorldState.pending_pry_arrival_floor = -1
	WorldState.seed_floor_door_states(14)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().process_frame
	var e = null
	for z in get_tree().get_nodes_in_group("stair_enemy"):
		e = z; break
	check(e != null, "a stair enemy exists to become the follower")
	if e == null:
		bf.queue_free(); await get_tree().process_frame; WorldState.dev_force_stair_enemies = false
		return {}
	var eid: int = e.get_instance_id()
	e.current_hp = 2
	# Simulate stairwell._capture_follower toward floor 13.
	WorldState.followed_away[e.spawn_key] = true
	WorldState.zombie_positions.erase(e.spawn_key)
	WorldState.follower_streak = 1
	e.begin_follow()
	WorldState.follower_node = e
	check(e.get_parent() == get_tree().root, "the captured node is parked on the tree root")
	# The origin floor is torn down (as a real transition frees it).
	bf.queue_free()
	await get_tree().process_frame
	check(is_instance_valid(e), "the SAME node survives the origin floor being freed")
	# Arrive on floor 13.
	WorldState.current_floor = 13; WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"; WorldState.stair_spawn_side = "left"
	WorldState.dev_force_stair_enemies = false
	WorldState.seed_floor_door_states(13)
	var bf2 = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf2)
	bf2.set_process(false)             # (_ready has built the floor and parked the follower; from here the test is the clock)
	await get_tree().process_frame
	return {"eid": eid, "bf2": bf2, "pl": bf2.get_node_or_null("Player")}


func _test_follower_same_node() -> void:
	# Cross-floor follow with the EXACT SAME NODE: a chasing enemy is parked on the tree root, survives the origin floor being freed, and is re-homed on the arrival floor - same instance id, same hp.
	# No duplicate is left behind. It does NOT appear at once (owner 2026-12-03: "so you think you're safe and then it comes. Not immediately"): it waits there, hidden, for WorldState.stair_follow_delay
	# seconds of that floor's time, then comes out of the stairwell you arrived by, locked on.
	print("[cross-floor follower - exact same node, arriving after its delay]")
	var got = await _capture_follower_to_floor_13()
	if got.is_empty():
		return
	var eid: int = got["eid"]
	var bf2 = got["bf2"]
	var pl = got["pl"]
	var arrived = instance_from_id(eid)
	check(arrived != null and is_instance_valid(arrived), "THE SAME node (same instance id) reaches the next floor")
	check(WorldState.follower_node == null, "follower_node is consumed on arrival")
	if arrived == null or not is_instance_valid(arrived) or pl == null:
		check(false, "the arrival floor has a Player to drive the clock with")
		bf2.queue_free(); await get_tree().process_frame
		return
	check(arrived.get_parent() == bf2, "the same node is re-homed into the new floor scene")
	check(arrived.current_hp == 2, "it keeps its EXACT hp (2)")
	# ...but it is not THERE yet: still on its way up the stairs
	check(not arrived.visible and not arrived.is_in_group("zombie") and not arrived.is_in_group("stair_enemy") and not arrived.is_physics_processing(),
		"on arrival it is still on its way: hidden, frozen and in no group - nothing on the floor sees it")
	var roll: float = WorldState.stair_follow_delay(13, str(arrived.follow_origin))
	check(is_equal_approx(arrived.follow_due, roll) and roll >= WorldState.STAIR_FOLLOW_MIN_DELAY and roll <= WorldState.STAIR_FOLLOW_MAX_DELAY,
		"it is due in %.1f s (the seeded roll for this floor and slot, %.1f-%.1f)" % [arrived.follow_due, WorldState.STAIR_FOLLOW_MIN_DELAY, WorldState.STAIR_FOLLOW_MAX_DELAY])
	# the clock: it runs down with the floor's time...
	bf2._tick_follower(1.0, pl)
	check(is_equal_approx(arrived.follow_due, roll - 1.0) and not arrived.visible and not bf2._follower_wait.is_empty(),
		"a second on, it is still coming (%.1f s left) and nothing has appeared" % arrived.follow_due)
	# ...and stands still while you are on the stairs again, or dying (nothing arrives mid-pan on a floor that is being left)
	for state in ["is_cutscene", "is_dying", "is_dead"]:
		pl.set(state, true)
		bf2._tick_follower(100.0, pl)
		check(is_equal_approx(arrived.follow_due, roll - 1.0) and not bf2._follower_wait.is_empty(), "its clock does not run while the player is %s" % state)
		pl.set(state, false)
	WorldState.current_floor = 12                        # (a floor you are leaving: the stairs have already changed the current floor)
	bf2._tick_follower(100.0, pl)
	check(is_equal_approx(arrived.follow_due, roll - 1.0) and not bf2._follower_wait.is_empty(), "...nor on a floor that is no longer the one you are on")
	WorldState.current_floor = 13
	# then it comes out of the stairwell, locked on
	bf2._tick_follower(WorldState.STAIR_FOLLOW_MAX_DELAY, pl)
	check(bf2._follower_wait.is_empty() and arrived.visible and arrived.is_in_group("stair_enemy") and arrived.stair_mode,
		"when its time is up it comes out of the stairwell (visible, in the stair group, on the steps)")
	check(arrived.is_follower and arrived.alert_timer > 0.0 and arrived.current_hp == 2, "...as the follower, locked on, as hurt as it was")
	for i in range(600):
		if not arrived.stair_mode: break
		arrived._stair_tick(1.0 / 60.0)
	check(absf(arrived.global_position.y - 370.0) < 0.5, "ends GROUNDED on the floor line (%.1f)" % arrived.global_position.y)
	bf2.queue_free()
	await get_tree().process_frame
	WorldState.followed_away.clear()


func _test_follower_runs_into_stairwell() -> void:
	# Round 50q (the owner offered it: "the chaser still blinks out at the stairwell the moment you take the stairs"): a captured chaser is NOT hidden at once. It stays exactly where it was - frozen, in no group, not solid, so
	# nothing can see, hit or be bitten by it - and keeps walking at the stairwell (facing it) while the pan carries you down, goes dark in the shaft, and is out of sight for good the moment its stay on the tree root ends:
	# the arrival floor re-homing it, or the trip simply ending. Every other caller (no stairwell given) still hides it at once.
	print("[cross-floor follower - seen going into the stairwell]")
	var scene = load("res://scenes/enemy_zombie_standard.tscn")
	var z = scene.instantiate()
	z.spawn_key = "runtest:a"
	add_child(z)
	await get_tree().process_frame
	z.global_position = Vector2(400.0, 370.0)
	var start: Vector2 = z.global_position
	z.begin_follow(480.0)                                  # the stairwell is 80 px to its right
	check(z.get_parent() == get_tree().root, "parked on the tree root, as always")
	check(z.visible and z.is_visible_in_tree(), "...but NOT hidden: it is still seen")
	check(not z.is_in_group("zombie") and not z.is_in_group("stair_enemy") and not z.is_physics_processing() and not z.get_collision_layer_value(1),
		"...frozen, in no group and not solid (nothing can see, hit or be bitten by it)")
	check(z.global_position.is_equal_approx(start), "it stays where it was (%s)" % str(z.global_position))
	check(z.animated_sprite.animation == "Walk" and not z.animated_sprite.flip_h, "it walks, facing the stairs (right)")
	check(z._follow_run != null and z._follow_run.is_valid(), "its walk is running")
	await get_tree().create_timer(0.5).timeout
	check(z.visible and z.global_position.x > start.x + 4.0 and z.global_position.x < 480.0,
		"half a second on it has stepped towards the stairs and is still seen (x %.1f of 400 -> 480)" % z.global_position.x)
	# the arrival floor takes it off the tree root (what building_floors._spawn_follower does): the walk ends there and then, out of sight
	get_tree().root.remove_child(z)
	check(z._follow_run == null and not z.visible and is_equal_approx(z.animated_sprite.modulate.a, 1.0),
		"re-homed mid-walk: the walk is over, it is out of sight and its sprite is back to full colour")
	add_child(z)
	z.end_follow_transit()                                 # (the later emerge: it is a live zombie again)
	check(z.visible and z.is_in_group("zombie") and z.is_physics_processing(), "...and the emerge still brings it back as a live zombie")
	z.queue_free()
	# the trip ending on its own: a short walk, then dark - never left standing there
	var z2 = scene.instantiate()
	z2.spawn_key = "runtest:b"
	add_child(z2)
	await get_tree().process_frame
	z2.global_position = Vector2(400.0, 370.0)
	z2.begin_follow(386.0)                                 # 14 px to its left
	check(z2.visible and z2.animated_sprite.flip_h, "a second one, going the other way, is seen facing left")
	await get_tree().create_timer(0.9).timeout
	check(not z2.visible and z2._follow_run == null and is_equal_approx(z2.animated_sprite.modulate.a, 1.0) and z2.get_parent() == get_tree().root,
		"it went dark at the steps by itself and is parked out of sight (not left standing on the tree root)")
	z2.queue_free()
	# every other caller: no stairwell given -> hidden at once, as before; and one that was not seen is not made visible
	var z3 = scene.instantiate()
	z3.spawn_key = "runtest:c"
	add_child(z3)
	await get_tree().process_frame
	z3.begin_follow()
	check(not z3.visible and z3._follow_run == null, "no stairwell given: hidden at once, no walk")
	var z4 = scene.instantiate()
	z4.spawn_key = "runtest:d"
	add_child(z4)
	await get_tree().process_frame
	z4.visible = false
	z4.begin_follow(500.0)
	check(not z4.visible and z4._follow_run == null, "one that was not on screen is not made visible by it")
	z3.queue_free()
	z4.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_follower_left_pending() -> void:
	# You leave the floor before the follower's time is up (any way at all): it is not lost and nothing is left parked on the tree root. It stands at the stairwell it was coming out of, a resident of THAT
	# floor, remembered under its own key, and is there (grounded, an ordinary floor zombie) when you come back.
	print("[cross-floor follower - left before it came]")
	var got = await _capture_follower_to_floor_13()
	if got.is_empty():
		return
	var eid: int = got["eid"]
	var bf2 = got["bf2"]
	var pl = got["pl"]
	var arrived = instance_from_id(eid)
	if arrived == null or not is_instance_valid(arrived) or pl == null:
		check(false, "the arrival floor has the follower and a Player")
		bf2.queue_free(); await get_tree().process_frame
		return
	var res_key: String = str(arrived.spawn_key)
	var shaft_x: float = float(bf2._follower_wait["x"])
	bf2._tick_follower(1.0, pl)                          # (nowhere near enough)
	check(not bf2._follower_wait.is_empty(), "set-up: it is still on its way")
	bf2.queue_free()
	await get_tree().process_frame
	check(res_key.begins_with("followerR:13:"), "it lives under its own resident key on floor 13 (%s)" % res_key)
	check(WorldState.zombie_positions.has(res_key), "it was left behind as a resident of the floor it was coming to")
	var rec: Dictionary = WorldState.zombie_positions.get(res_key, {})
	check(absf(float(rec.get("x", -1.0)) - shaft_x) < 1.0 and absf(float(rec.get("y", -1.0)) - 370.0) < 0.5 and int(rec.get("hp", -1)) == 2,
		"...standing at the stairwell it was coming out of, on the floor line, as hurt as it was (%s)" % str(rec))
	check(WorldState.followed_away.size() == 1, "its origin slot stays empty on the floor it left (no copy)")
	check(not is_instance_valid(instance_from_id(eid)), "the parked node went with its floor: nothing is left on the tree root")
	# back on the floor (by any route): it is there, standing, an ordinary floor zombie
	WorldState.spawn_source = "stair"
	WorldState.seed_floor_door_states(13)
	var bf3 = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf3)
	bf3.set_process(false)
	await get_tree().process_frame
	var back = null
	for z in get_tree().get_nodes_in_group("stair_enemy"):
		if bf3.is_ancestor_of(z) and z.spawn_key == res_key:
			back = z; break
	check(back != null, "when you come back it is there")
	if back != null:
		check(back.current_hp == 2 and not back.stair_mode and absf(back.global_position.y - 370.0) < 0.5 and absf(back.global_position.x - shaft_x) < 10.0,      # (a busy machine runs several physics ticks in the frame above: it may have taken a step)
			"...standing at the stairwell, as hurt as it was (hp %d, y %.1f, x %.1f)" % [back.current_hp, back.global_position.y, back.global_position.x])
	bf3.queue_free()
	await get_tree().process_frame
	WorldState.zombie_positions.clear()
	WorldState.followed_away.clear()


func _test_follower_delay_roll() -> void:
	# The delay is a seeded roll: fixed for a (floor, slot, run), spread across the range, and long enough to be a pause you can feel (the old arrival was immediate:
	# no wait at all, it started rising the moment you landed - owner 2026-12-03: "far too quickly").
	print("[cross-floor follower - the delay roll]")
	WorldState.new_game()
	var lo := 1.0e9
	var hi := -1.0e9
	var distinct := {}
	var stable := true
	for f in range(1, 30):
		for o in ["14:380:370", "14:700:370", "9:300:370", "29:1000:370"]:
			var d: float = WorldState.stair_follow_delay(f, o)
			stable = stable and d == WorldState.stair_follow_delay(f, o)
			lo = minf(lo, d)
			hi = maxf(hi, d)
			distinct[snappedf(d, 0.01)] = true
	check(stable, "the same floor and slot always roll the same delay (a reload cannot re-roll it)")
	check(lo >= WorldState.STAIR_FOLLOW_MIN_DELAY and hi <= WorldState.STAIR_FOLLOW_MAX_DELAY, "every roll is inside %.0f-%.0f s (%.2f .. %.2f)" % [WorldState.STAIR_FOLLOW_MIN_DELAY, WorldState.STAIR_FOLLOW_MAX_DELAY, lo, hi])
	check(distinct.size() > 60, "they are spread across the range, not one number (%d distinct of 116)" % distinct.size())
	check(WorldState.STAIR_FOLLOW_MIN_DELAY >= 3.0, "even the shortest is a pause you can feel (%.1f s): you get to think you are safe" % WorldState.STAIR_FOLLOW_MIN_DELAY)
	var run1: float = WorldState.stair_follow_delay(14, "14:380:370")
	WorldState.current_run = 2
	var run2: float = WorldState.stair_follow_delay(14, "14:380:370")
	WorldState.current_run = 1
	check(run1 != run2, "a new run rolls it afresh (%.2f vs %.2f)" % [run1, run2])


func _test_follower_resident() -> void:
	# A follower left on a floor (non-stair exit) persists: remembered under its resident
	# key and restored GROUNDED as an ordinary floor zombie on return.
	print("[follower resident persistence]")
	WorldState.new_game(); WorldState.tutorial_completed = true; WorldState.is_first_run = false
	WorldState.follower_node = null
	WorldState.current_floor = 12; WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"; WorldState.stair_spawn_side = "left"
	WorldState.seed_floor_door_states(12)
	# Forge a remembered resident follower on floor 12 (as _exit_tree would after an
	# apartment trip).
	WorldState.zombie_positions["followerR:12"] = {"x": 620.0, "y": 370.0, "facing": false, "hp": 3, "alert": 0.0}
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().process_frame
	var r = null
	for z in get_tree().get_nodes_in_group("stair_enemy"):
		if z.spawn_key == "followerR:12":
			r = z; break
	check(r != null, "a resident follower is restored on return")
	if r != null:
		check(r.current_hp == 3, "it keeps its remembered hp (3)")
		check(not r.stair_mode, "it's an ordinary floor zombie (not re-caged in the shaft)")
		check(absf(r.global_position.y - 370.0) < 0.5, "restored GROUNDED on the floor line (%.1f)" % r.global_position.y)
	# A DEAD resident does not come back.
	bf.queue_free(); await get_tree().process_frame
	WorldState.killed_zombies["followerR:12"] = {"floor": 12}
	var bf2 = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf2)
	await get_tree().process_frame
	var still := false
	for z in get_tree().get_nodes_in_group("stair_enemy"):
		if z.spawn_key == "followerR:12":
			still = true
	check(not still, "a killed resident follower stays dead")
	bf2.queue_free(); await get_tree().process_frame
	WorldState.zombie_positions.erase("followerR:12")
	WorldState.killed_zombies.erase("followerR:12")


func _test_stair_enemy_backdrop() -> void:
	# Regression (pan-pop): a floor reached by the seamless stair PAN builds as a PASSIVE
	# backdrop first, so its stair enemies must be present as FROZEN scenery that scrolls
	# into view — not pop in at the commit. And go_live must WAKE those same nodes, never
	# spawn a second set. The backdrop must seed on exactly the 2 active chokes (like a
	# live floor), not all 4 (its triggers weren't enabled before this fix).
	print("[stair enemy pan backdrop]")
	WorldState.new_game(); WorldState.tutorial_completed = true; WorldState.is_first_run = false
	WorldState.dev_force_stair_enemies = true   # force one stair enemy per active stairwell
	WorldState.current_floor = 14
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	WorldState.stair_spawn_side = "left"
	WorldState.pending_pry_arrival_floor = -1
	WorldState.seed_floor_door_states(14)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = 14
	bf.passive = true
	add_child(bf)
	for i in range(4):
		await get_tree().process_frame
	# The backdrop shows the stair enemies as pure scenery: in the shaft, frozen (no AI),
	# tagged pan_scenery, and — crucially — one per ACTIVE choke, so 2 not 4.
	var back := get_tree().get_nodes_in_group("stair_enemy")
	check(back.size() == 2, "backdrop seeds stair enemies on the 2 active chokes, not 4 (%d)" % back.size())
	var all_frozen_scenery := true
	for z in back:
		if not z.is_in_group("pan_scenery"):
			all_frozen_scenery = false
		if z.is_physics_processing():
			all_frozen_scenery = false      # AI must be off while it's still a floor away
		if not z.stair_mode:
			all_frozen_scenery = false      # still waiting in the shaft
	check(all_frozen_scenery, "backdrop stair enemies are frozen scenery (pan_scenery, no AI, in the shaft)")
	var ids := {}
	for z in back:
		ids[z.get_instance_id()] = true
	# Wake the backdrop into a live floor (as StairPan does after reparenting the player).
	bf.go_live()
	await get_tree().process_frame
	var live := get_tree().get_nodes_in_group("stair_enemy")
	check(live.size() == 2, "go_live wakes the SAME stair enemies, no double-spawn (%d)" % live.size())
	var same_nodes := true
	var awake := 0
	for z in live:
		if not ids.has(z.get_instance_id()):
			same_nodes = false              # a fresh node → go_live re-spawned instead of waking
		if z.is_in_group("pan_scenery"):
			same_nodes = false              # scenery tag must be dropped on wake
		if z.is_physics_processing():
			awake += 1
	check(same_nodes, "the woken stair enemies are the SAME backdrop nodes (no re-spawn)")
	check(awake == live.size(), "woken stair enemies have their AI back on (%d/%d)" % [awake, live.size()])
	bf.queue_free()
	await get_tree().process_frame
	WorldState.dev_force_stair_enemies = false


func _test_stair_enemy_return_grounded() -> void:
	# Regression: a stair enemy remembered at an off-plane (mid-shaft/mid-air) y must come
	# back GROUNDED on the floor line as an ordinary zombie — not floating, solid, lodging
	# the player. This was the "enemy mid-air, dragged the player across the map" bug.
	print("[stair enemy returns grounded]")
	WorldState.new_game(); WorldState.tutorial_completed = true; WorldState.is_first_run = false
	WorldState.dev_force_stair_enemies = true   # force one stair enemy per active stairwell
	WorldState.current_floor = 15; WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"; WorldState.stair_spawn_side = "left"
	WorldState.pending_pry_arrival_floor = -1
	WorldState.seed_floor_door_states(15)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().process_frame
	var key := ""
	for z in get_tree().get_nodes_in_group("stair_enemy"):
		key = z.spawn_key; break
	check(key != "", "a stair enemy exists to remember")
	# Forge a mid-air memory (as if recorded while emerging) and rebuild the floor.
	WorldState.zombie_positions[key] = {"x": 700.0, "y": 360.0, "facing": false, "hp": 3, "alert": 0.0}
	bf.queue_free()
	await get_tree().process_frame
	var bf2 = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf2)
	await get_tree().process_frame
	var found = null
	for z in get_tree().get_nodes_in_group("stair_enemy"):
		if z.spawn_key == key:
			found = z; break
	check(found != null, "the remembered stair enemy respawns")
	if found != null:
		check(absf(found.global_position.y - 370.0) < 0.5, "it returns GROUNDED on the stand line 370, not mid-air (%.1f)" % found.global_position.y)
		check(absf(found.base_walk_y - 370.0) < 0.5, "its home line is the floor, not the stale shaft y (%.1f)" % found.base_walk_y)
		check(not found.stair_mode, "it returns as an ordinary floor zombie, not re-caged in the shaft")
		check(found.get_collision_layer_value(1), "its body collision is back on")
	bf2.queue_free()
	await get_tree().process_frame
	WorldState.dev_force_stair_enemies = false


func _build_floor(fnum: int, passive: bool) -> Node:
	WorldState.current_floor = fnum if not passive else WorldState.current_floor
	WorldState.seed_floor_door_states(fnum)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	if passive:
		bf.setup_floor = fnum
		bf.passive = true
	add_child(bf)
	for i in range(3):
		await get_tree().process_frame
	return bf


func _stair_keys_in(root: Node) -> Dictionary:
	var out := {}
	for z in get_tree().get_nodes_in_group("stair_enemy"):
		if root.is_ancestor_of(z) and not z.is_dead:
			out[z.spawn_key] = z
	return out


## Owner round 33: "This enemy was on the stairs as I came down, it despawned, then floated slowly through the scene from above
## down to the y plane… I should not have been able to come downstairs… blocked… draw it upstairs with sound or jump down… one
## clean bubble". A staircase's enemies are ONE population, seen from both floors; the crossing is shut while one's on the steps.
func _test_stair_enemy_one_staircase() -> void:
	print("[stair enemies: one population per staircase]")
	WorldState.new_game(); WorldState.tutorial_completed = true; WorldState.is_first_run = false
	WorldState.dev_force_stair_enemies = true
	WorldState.spawn_source = "stair"; WorldState.stair_direction = "down"; WorldState.pending_pry_arrival_floor = -1
	WorldState.stair_spawn_side = WorldState.canonical_stair_arrival_side(15)
	var up := await _build_floor(15, false)
	var down_choke := 15                                   # 15's DOWN stair = the staircase 15 ↔ 14
	var key: String = up.stair_enemy_key(down_choke, 0)
	var top_keys := _stair_keys_in(up)
	check(top_keys.has(key), "floor 15's down shaft holds the staircase's enemy (%s)" % key)
	var lurker = top_keys.get(key, null)
	# the floor below, built as the pan backdrop: the SAME enemy, standing on its up flight
	var below := await _build_floor(14, true)
	var low_keys := _stair_keys_in(below)
	check(low_keys.has(key) and low_keys[key].stair_mode, "the floor below shows the SAME staircase enemy, on its up flight")
	below.free()
	await get_tree().process_frame
	# the crossing is shut while it's on the steps — one line, naming both ways past
	var t = null
	for n in up.get_children():
		if n.get_script() == load("res://scripts/stairwell.gd") and n.direction == "down" and n.process_mode != Node.PROCESS_MODE_DISABLED:
			t = n
	check(t != null and t._stair_enemy_blocking(), "the down stairs are blocked while it's on them")
	if t != null:
		var line: String = t.blocked_line()
		check(line.contains("noise") and line.contains("wall") and line.length() <= 90, "...one short line: draw it up with a noise, or jump the wall (%s)" % line)
	# a noise draws it up onto THIS floor
	if lurker != null:
		WorldState.emit_noise(lurker.global_position + Vector2(60, 0), 400.0, 3.0)
		var guard := 0
		while lurker.stair_mode and guard < 600:
			await get_tree().physics_frame
			guard += 1
		check(not lurker.stair_mode and absf(lurker.global_position.y - 370.0) < 0.6, "a noise draws it up off the stairs onto this floor (y %.1f)" % lurker.global_position.y)
		check(t == null or not t._stair_enemy_blocking(), "...and then the way down is open")
		# it's on floor 15 now: the floor below no longer has it on the stairs
		var below2 := await _build_floor(14, true)
		check(not _stair_keys_in(below2).has(key), "the floor below no longer shows it on the stairs (it came up)")
		below2.free()
		await get_tree().process_frame
	# leaving remembers it on 15; the floor below, built live later, still doesn't have it
	up.free()
	await get_tree().process_frame
	check(int(WorldState.zombie_positions.get(key, {}).get("floor", -1)) == 15, "it's remembered on floor 15")
	var low_live := await _build_floor(14, false)
	check(not _stair_keys_in(low_live).has(key), "arriving on 14 later: it isn't back on the stairs")
	low_live.free()
	await get_tree().process_frame
	# a kill from either floor kills it on both
	WorldState.zombie_positions.erase(key)
	WorldState.killed_zombies[key] = {"x": 0, "y": 0}
	var again := await _build_floor(14, false)
	check(not _stair_keys_in(again).has(key), "killed: gone from the staircase for both floors")
	again.free()
	await get_tree().process_frame
	WorldState.killed_zombies.erase(key)
	# knocked off the up flight mid-way: back on the floor line briskly, never left floating
	var fl := await _build_floor(14, false)
	var ue = _stair_keys_in(fl).get(fl.stair_enemy_key(15, 0), null)
	check(ue != null and ue.stair_mode and ue.global_position.y < 360.0, "an enemy waits up the flight on 14")
	if ue != null:
		ue.receive_damage(1, "melee")
		var g := 0
		while absf(ue.global_position.y - 370.0) > 0.6 and g < 40:
			await get_tree().physics_frame
			g += 1
		check(not ue.stair_mode and absf(ue.global_position.y - 370.0) < 0.6 and g <= 30, "a hit knocks it off the stairs: on the floor line in %d frames, not floating" % g)
	fl.free()
	await get_tree().process_frame
	WorldState.dev_force_stair_enemies = false


func _test_fire_spawns() -> void:
	# Hazard 3: a fire floor spawns one spreading fire field, alight at the stairwell.
	print("[fire spawns]")
	WorldState.new_game()
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE
	WorldState.current_run = 1   # LIGHT stage: an active fire (not a charred ruin)
	WorldState.current_floor = 15
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	WorldState.stair_spawn_side = "left"
	WorldState.pending_pry_arrival_floor = -1
	WorldState.seed_floor_door_states(15)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	var fields := get_tree().get_nodes_in_group("fire_field")
	check(fields.size() == 1, "exactly one fire field per fire floor (%d)" % fields.size())
	check(fields.size() == 1 and fields[0].any_burning(), "the fire is alight")
	# Run 1 = a small, PATCHY LIGHT fire (a few separate patches, not a solid span).
	check(fields.size() == 1 and fields[0].stage == WorldState.FIRE_LIGHT, "run-1 fire is the LIGHT stage")
	if fields.size() == 1:
		var bc: int = fields[0].burning_count()
		# "Small/patchy" vs a floor-wide BLAZE (~16-26 cells). The exact ignite-patch size
		# varies a little by seed, so bound it generously to distinguish LIGHT from BLAZE
		# without false-failing on a slightly larger patch (was 2..5 — flaked at 6).
		check(bc >= 1 and bc <= 12, "run-1 LIGHT fire is small/patchy (%d cells)" % bc)
	# One hazard at a time: no visible crates, no horde cluster.
	var vis_crates := 0
	for p in get_tree().get_nodes_in_group("barricade_prop"):
		if p.visible:
			vis_crates += 1
	check(vis_crates == 0, "no barricade crates on a fire floor")
	# Floor 15 is a MAINTENANCE floor (15 % 3 == 0): the maintenance-room door takes the
	# extinguisher's wall spot between the elevator and the right stairwell, so no canister
	# is mounted here — a maintenance door is placed instead.
	check(not WorldState.elevator_kit_placed.get("15:1", false), "no extinguisher on a maintenance floor")
	check(bf.get_node_or_null("MaintenanceDoor") != null, "a maintenance-room door is placed on a maintenance floor")
	# A maintenance floor NEVER offers a wall extinguisher; a normal floor's presence is
	# seeded (deterministic) and not guaranteed — some floors have none.
	check(not WorldState.floor_has_extinguisher(15), "maintenance floor never has a wall extinguisher")
	check(WorldState.floor_has_extinguisher(14) == WorldState.floor_has_extinguisher(14), "floor extinguisher presence is deterministic")
	# Floor 15 is a merchant floor; the fire keeps the merchant sheltering.
	check(bf._merchant_pending_fire, "the merchant shelters while the floor's on fire")
	check(bf.get_node_or_null("Merchant") == null, "no merchant comes out during the fire")
	# Put the whole floor's fire out — the merchant then emerges to trade.
	fields[0].char_all()
	bf._process(0.1)
	check(not bf._merchant_pending_fire, "with the fire out, the merchant is no longer sheltering")
	check(bf.get_node_or_null("Merchant") != null, "the merchant emerges once the fire is dealt with")
	bf.queue_free()
	await get_tree().process_frame
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE


# The merchant answers to THIS floor's flames only (owner round 48k: the merchant on 25 would not open after the player put 25's
# fire out, because 24 — the origin it spread from — still burned). The floor's derived fire stage (`is_stair_fire`) stays lit for as
# long as the origin burns; the merchant must not wait for that. Dev fire lv2 on origin 14: floor 15 (a merchant floor) is the
# LIGHT neighbour, floor 14 the BLAZE that is never put out here.
func _test_merchant_ignores_other_floors_fire() -> void:
	print("[the merchant waits for its OWN floor's fire, not a neighbour's]")
	WorldState.new_game()
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE2
	WorldState.dev_fire_origin = 14
	WorldState.current_run = 1
	WorldState.current_floor = 15
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	WorldState.stair_spawn_side = "left"
	WorldState.pending_pry_arrival_floor = -1
	WorldState.seed_floor_door_states(15)
	check(15 in WorldState.MERCHANT_FLOORS, "floor 15 is a merchant floor")
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	check(bf.floor_is_burning() and bf._merchant_pending_fire and bf.get_node_or_null("Merchant") == null, "while 15 itself burns the merchant shelters")
	# put 15's fire out (an extinguisher blast over the whole corridor) — the origin below keeps burning
	bf._fire_field.extinguish_span(0.0, 3000.0)
	bf._process(0.1)
	check(not bf.floor_is_burning(), "15's own flames are out")
	check(WorldState.is_stair_fire(15) and WorldState.fire_intensity(14) >= 0, "...while the fire on 14 (the origin) is still live, so 15's DERIVED stage still reads 'on fire'")
	check(bf.get_node_or_null("Merchant") != null and not bf._merchant_pending_fire, "the merchant steps out the moment 15's fire is out")
	bf.free()
	await get_tree().process_frame
	# step into a flat and back (a fresh build of the same floor): the doused fire is remembered, and the merchant must be OUT — not
	# left sheltering for a fire that is no longer there (the 'refuses to open' report)
	var back = load("res://scenes/building_floors.tscn").instantiate()
	add_child(back)
	check(not back.floor_is_burning(), "coming back, 15's fire is still out")
	check(back.get_node_or_null("Merchant") != null and not back._merchant_pending_fire, "coming back, the merchant is out — a neighbour's fire is not this floor's problem")
	back.free()
	await get_tree().process_frame
	# a burnt-out (CHARRED) floor has nothing left to wait for either
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE3
	WorldState.dev_fire_origin = 15
	WorldState.fire_cells.clear()
	var ash = load("res://scenes/building_floors.tscn").instantiate()
	add_child(ash)
	check(WorldState.fire_intensity(15) == WorldState.FIRE_CHARRED and not ash.floor_is_burning(), "a charred floor has no flames")
	check(ash.get_node_or_null("Merchant") != null, "...and the merchant trades there")
	ash.free()
	await get_tree().process_frame
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.dev_fire_origin = -1


# Every standing enemy spawns with its FEET on the corridor floor line (419) on the very first
# frame — no physics step needed. They used to spawn at the seed's 388 and wait to be lifted, so
# any paused or first frame showed them sunk 18px (the owner saw it in the lobby). Covers the
# corridor mix (run 3 = every type + bosses), the lobby, and the Floor 30 hallway.
func _test_enemies_stand_on_the_line_frame_zero() -> void:
	print("[enemies stand on the floor line (feet 419) from frame 0 — no physics needed]")
	var bad: Array = []
	var seen := 0
	var cases := []
	for s in [11, 22, 33, 44, 55, 66]:
		cases.append(["res://scenes/building_floors.tscn", 8, 3, s])
		cases.append(["res://scenes/building_floors.tscn", 18, 2, s])
		cases.append(["res://scenes/lobby.tscn", 0, 1, s])
	for c in cases:
		WorldState.new_game()
		WorldState.tutorial_completed = true
		WorldState.is_first_run = false
		WorldState.master_seed = int(c[3]) * 7919
		WorldState.current_run = int(c[2])
		WorldState.current_floor = int(c[1])
		var inst = load(c[0]).instantiate()
		get_tree().paused = true                       # no physics step can lift anything
		add_child(inst)
		for z in inst.find_children("*", "CharacterBody2D", true, false):
			if not z.is_in_group("zombie") or z.get("stair_mode"):
				continue                               # stair enemies lurk in the shaft by design
			var cs = z.get_node_or_null("CollisionShape2D")
			if cs == null or cs.shape == null:
				continue
			seen += 1
			var feet := int(round(cs.global_position.y + cs.shape.get_rect().end.y))
			if feet != 419:
				bad.append("%s f%d r%d %s feet %d" % [String(c[0]).get_file(), c[1], c[2], z.scene_file_path.get_file(), feet])
		inst.queue_free()
		get_tree().paused = false
		await get_tree().process_frame
	check(seen > 20, "measured a real crowd (%d enemies)" % seen)
	check(bad.is_empty(), "every one's feet on 419 %s" % ("" if bad.is_empty() else str(bad)))


func _test_follower_unique_keys() -> void:
	# Residents used to share ONE key per floor: a second follower landing where the first was
	# killed inherited that kill record and vanished on your return. Keys are per-enemy now.
	print("[follower residents: one key per enemy]")
	WorldState.new_game(); WorldState.tutorial_completed = true; WorldState.is_first_run = false
	WorldState.follower_node = null
	WorldState.current_floor = 12; WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"; WorldState.stair_spawn_side = "left"
	WorldState.seed_floor_door_states(12)
	WorldState.zombie_positions["followerR:12:13:300:370"] = {"x": 500.0, "y": 370.0, "facing": false, "hp": 3, "alert": 0.0}
	WorldState.zombie_positions["followerR:12:13:700:370"] = {"x": 800.0, "y": 370.0, "facing": false, "hp": 2, "alert": 0.0}
	WorldState.killed_zombies["followerR:12:13:300:370"] = {"floor": 12}     # the first one died here
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().process_frame
	var found: Array = []
	for z in get_tree().get_nodes_in_group("stair_enemy"):
		if bf.is_ancestor_of(z) and str(z.spawn_key).begins_with("followerR:12"):
			found.append(z.spawn_key)
	check(found == ["followerR:12:13:700:370"], "the living follower is restored, the dead one isn't (%s)" % str(found))
	for z in get_tree().get_nodes_in_group("stair_enemy"):
		if bf.is_ancestor_of(z) and z.spawn_key == "followerR:12:13:700:370":
			check(z.follow_origin == "13:700:370", "a restored resident keeps its origin slot (%s)" % z.follow_origin)
	# The key a live follower gets on arrival carries its origin, so it can't collide.
	var k: String = bf._follower_res_key(12, "13:700:370")
	check(k == "followerR:12:13:700:370", "resident key is per enemy (%s)" % k)
	bf.queue_free(); await get_tree().process_frame
	WorldState.zombie_positions.clear()
	WorldState.killed_zombies.clear()


func _test_followed_away_saved() -> void:
	# followed_away wasn't saved: after a load the floor a follower LEFT re-seeded it while it
	# also lived on as a resident where it followed you — a duplicate.
	print("[followed_away survives save/load]")
	WorldState.new_game()
	WorldState.followed_away["13:300:370"] = true
	WorldState.save_game("res://scenes/building_floors.tscn", false)
	WorldState.followed_away.clear()
	WorldState.load_game()
	check(WorldState.followed_away.has("13:300:370"), "an enemy that followed you away stays gone after a load")
	WorldState.followed_away.clear()


func _test_stair_gates() -> void:
	# A dead / scripted player could press W on the stairs and change floor (a death then lost
	# its game-over). And a pan torn down mid-way left `panning` stuck for the session.
	print("[stairs: only a player in control; pans never stick]")
	WorldState.new_game(); WorldState.tutorial_completed = true; WorldState.is_first_run = false
	WorldState.current_floor = 12; WorldState.spawn_source = ""
	WorldState.seed_floor_door_states(12)
	# Observable without leaving the floor: every stairwell barricaded + a crowbar in hand, so a
	# player IN CONTROL starts a pry (is_prying) — and one who isn't must not.
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_BARRICADE
	WorldState.add_to_inventory("035")
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().process_frame
	var p = bf.get_node("Player")
	var trig = null
	for n in bf.find_children("*", "Area2D", true, false):
		if n.has_method("_use_stairs") and n.process_mode != Node.PROCESS_MODE_DISABLED and n.direction == "down":
			trig = n
			break
	check(trig != null, "found a live down-stair trigger")
	if trig != null:
		check(WorldState.is_stair_blocked(trig._choke_floor()) and WorldState.has_crowbar(), "setup: barricaded + crowbar")
		for state in ["is_dead", "is_cutscene", "escaping", "is_lashing"]:
			p.set(state, true)
			trig._use_stairs()
			check(not trig.is_prying and WorldState.current_floor == 12,
				"a player with %s can't use the stairs" % state)
			trig._cancel_pry("")
			p.set(state, false)
		trig._use_stairs()
		check(trig.is_prying, "control: a player in control does start the pry")
		trig._cancel_pry("")
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	bf.queue_free(); await get_tree().process_frame
	for pan in [StairPan, BalconyPan]:
		var owner_node := Node.new()
		add_child(owner_node)
		pan.panning = true
		pan._pan_owner = owner_node
		owner_node.free()
		if pan == StairPan:
			pan.can_pan(11, "", "")
		else:
			pan.can_pan()
		check(not pan.panning, "%s: a pan whose scene died no longer blocks later pans" % pan.name)
		pan.panning = false


func _test_corridor_art() -> void:
	# The corridor's painted overlay (tools/art/corridor.py): a LOOK by section (high 21-29 / mid
	# 11-20 / low 1-10), a WEAR level by floor (0 kept up at the top .. 4 derelict at the bottom),
	# one of three near-identical variants seeded per floor, a version per run (the time skip) —
	# sitting right ABOVE the TileMapLayer so doors, stairs and the elevator still draw over it,
	# in the live build AND the passive pan backdrop.
	print("[corridor art]")
	WorldState.new_game()
	WorldState.tutorial_completed = true
	WorldState.is_first_run = false
	var BF = load("res://scripts/building_floors.gd")
	var wear_of := {29: 0, 24: 0, 23: 1, 18: 1, 17: 2, 12: 2, 11: 3, 6: 3, 5: 4, 1: 4}
	for f in wear_of:
		check(BF.corridor_wear(f) == wear_of[f], "floor %d: wear %d (got %d)" % [f, wear_of[f], BF.corridor_wear(f)])
	for f in [29, 21, 20, 11, 10, 1]:
		var want := "high" if f >= 21 else ("mid" if f >= 11 else "low")
		check(BF.corridor_section(f) == want, "floor %d: the %s look (got %s)" % [f, want, BF.corridor_section(f)])
	var seen := {}
	var last_wear := -1
	for f in range(29, 0, -1):
		check(BF.corridor_wear(f) >= last_wear, "floor %d: never cleaner than the floor above" % f)
		last_wear = BF.corridor_wear(f)
		var v: String = BF.corridor_variant(f)
		check(v == BF.corridor_variant(f), "floor %d: variant stable" % f)
		seen[v] = true
		for r in ["", "_r2", "_r3"]:
			var p := "res://assets/corridor/corridor_%s_w%d%s%s.png" % [BF.corridor_section(f), BF.corridor_wear(f), v, r]
			check(ResourceLoader.exists(p), "floor %d: %s exists" % [f, p.get_file()])
	check(seen.size() == 3, "all three variants turn up across the building (%s)" % str(seen.keys()))
	var other_seed := false
	var keep_seed = WorldState.master_seed
	for sd in [11, 12345, 999]:
		WorldState.master_seed = sd
		for f in range(1, 30):
			WorldState.master_seed = keep_seed
			var mine: String = BF.corridor_variant(f)
			WorldState.master_seed = sd
			if BF.corridor_variant(f) != mine:
				other_seed = true
	WorldState.master_seed = keep_seed
	check(other_seed, "another game's building picks different variants")
	for case in [[25, 1, ""], [15, 2, "_r2"], [3, 3, "_r3"]]:
		var f: int = case[0]
		WorldState.current_run = case[1]
		case[2] = "corridor_%s_w%d%s%s.png" % [BF.corridor_section(f), BF.corridor_wear(f), BF.corridor_variant(f), case[2]]
		for passive in [false, true]:
			WorldState.current_floor = f
			var bf = load("res://scenes/building_floors.tscn").instantiate()
			bf.setup_floor = f
			bf.passive = passive
			add_child(bf)
			for i in range(2): await get_tree().process_frame
			var art = bf.get_node_or_null("CorridorArt")
			var tm = bf.get_node_or_null("TileMapLayer")
			var label := "floor %d run %d%s" % [f, case[1], " (backdrop)" if passive else ""]
			check(art is Sprite2D and art.texture != null and art.texture.resource_path.get_file() == case[2],
				"%s: corridor art %s" % [label, art.texture.resource_path.get_file() if art is Sprite2D and art.texture else "missing"])
			if art is Sprite2D and tm != null:
				check(art.get_index() == tm.get_index() + 1, "%s: drawn right above the tilemap" % label)
				var door = bf.get_node_or_null("apartment01")
				var elev = bf.get_node_or_null("Elevator")
				check(door != null and door.get_index() > art.get_index() and elev.get_index() > art.get_index(),
					"%s: doors + the elevator draw over it" % label)
				check(art.position == BF.CORRIDOR_ART_POS and art.texture.get_size() == Vector2(1120, 192),
					"%s: covers the band exactly (115,243 1120x192)" % label)
			bf.free()
			await get_tree().process_frame
	# the endpoint floors: the hallway (30) and the lobby (0), live + backdrop
	for case in [["res://scenes/hallway.tscn", 30, "corridor_hallway"], ["res://scenes/lobby.tscn", 0, "corridor_lobby"]]:
		for run in [1, 3]:
			WorldState.current_run = run
			for passive in [false, true]:
				WorldState.current_floor = case[1]
				var sc = load(case[0]).instantiate()
				sc.passive = passive
				add_child(sc)
				for i in range(2): await get_tree().process_frame
				var art = sc.get_node_or_null("CorridorArt")
				var tm = sc.get_node_or_null("TileMapLayer")
				var want: String = case[2] + (".png" if run == 1 else "_r3.png")
				var label := "%s run %d%s" % [case[2], run, " (backdrop)" if passive else ""]
				check(art is Sprite2D and art.texture != null and art.texture.resource_path.get_file() == want,
					"%s: %s" % [label, art.texture.resource_path.get_file() if art is Sprite2D and art.texture else "missing"])
				check(art is Sprite2D and tm != null and art.get_index() == tm.get_index() + 1, "%s: right above the tilemap" % label)
				sc.free()
				await get_tree().process_frame
	WorldState.current_run = 1


func _test_fire_scars() -> void:
	# Fire changes the building: where a floor's fire has burned (burning or put out) is recorded
	# per third of the corridor (WorldState.fire_scars) and shown as a soot/char overlay above the
	# doors (assets/corridor/fire_<zone>.png). The scars outlive the fire, the time skip and a load.
	print("[fire scars]")
	WorldState.new_game()
	WorldState.tutorial_completed = true
	WorldState.is_first_run = false
	check(WorldState.fire_scars.is_empty(), "a new game starts unburnt")
	# the thirds -> the six zones
	var zones := {[300.0]: "l", [600.0]: "m", [1000.0]: "r", [300.0, 600.0]: "lm", [600.0, 1000.0]: "mr",
		[300.0, 1000.0]: "all", [300.0, 600.0, 1000.0]: "all"}
	for xs in zones:
		WorldState.fire_scars.clear()
		for x in xs:
			WorldState.note_fire_scar(12, x)
		check(WorldState.fire_scar_zone(12) == zones[xs], "burnt at %s -> zone %s (got %s)" % [str(xs), zones[xs], WorldState.fire_scar_zone(12)])
	WorldState.fire_scars.clear()
	check(WorldState.fire_scar_zone(12) == "", "never burned -> no zone")
	for z in ["l", "m", "r", "lm", "mr", "all"]:
		check(ResourceLoader.exists("res://assets/corridor/fire_%s.png" % z), "fire_%s.png exists" % z)
	# an unburnt floor has no overlay
	# a floor the natural fire never reaches in ANY run of this game (the fire climbs the building
	# run by run — a floor clear on run 1 could catch on run 2 and grow its scars mid-test)
	var f := -1
	for sd in range(1, 60):                              # a seed + floor pair that stays clear
		WorldState.master_seed = sd * 7919
		for cand in range(2, 29):
			var clear := true
			for r in [1, 2, 3]:
				WorldState.current_run = r
				if WorldState.fire_intensity(cand) >= 0:
					clear = false
			WorldState.current_run = 1
			if clear:
				f = cand
				break
		if f > 0:
			break
	check(f > 0, "found a floor fire never reaches this game (%d)" % f)
	if f < 0:
		return
	WorldState.current_floor = f
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = f
	add_child(bf)
	for i in range(2): await get_tree().process_frame
	check(bf.get_node_or_null("CorridorFire") == null and WorldState.fire_scar_zone(f) == "",
		"no fire, no scars -> no overlay")
	bf.free()
	await get_tree().process_frame
	# a real fire on the floor (dev lv3 = charred ruin) scars it, live and as a pan backdrop
	WorldState.fire_scars.clear()
	WorldState.dev_fire_origin = f
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE3
	for passive in [true, false]:
		WorldState.current_floor = f
		bf = load("res://scenes/building_floors.tscn").instantiate()
		bf.setup_floor = f
		bf.passive = passive
		add_child(bf)
		for i in range(2): await get_tree().process_frame
		var label := " (backdrop)" if passive else ""
		check(WorldState.fire_scar_zone(f) == "all", "a charred floor is scarred end to end%s (got '%s')" % [label, WorldState.fire_scar_zone(f)])
		var fire = bf.get_node_or_null("CorridorFire")
		check(fire is Sprite2D and fire.texture.resource_path.get_file() == "fire_all.png", "the soot overlay is up%s" % label)
		if fire is Sprite2D:
			var elev = bf.get_node_or_null("Elevator")
			var door = bf.get_node_or_null("apartment03")
			var art = bf.get_node_or_null("CorridorArt")
			check(fire.get_index() > elev.get_index() and fire.get_index() > door.get_index() and fire.get_index() > art.get_index(),
				"soot draws over the corridor, the doors and the elevator%s" % label)
			var stairs = bf.get_node_or_null("HallwayStaircaseLeft")
			check(stairs == null or fire.get_index() < stairs.get_index(), "...but under the staircases%s" % label)
			check(fire.position == load("res://scripts/building_floors.gd").CORRIDOR_ART_POS and fire.texture.get_size() == Vector2(1120, 192), "covers the band%s" % label)
		bf.free()
		await get_tree().process_frame
	# a small fire (lv1) scars only its own stretch
	WorldState.fire_scars.clear()
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE
	WorldState.current_floor = f
	bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = f
	add_child(bf)
	for i in range(2): await get_tree().process_frame
	var small := WorldState.fire_scar_zone(f)
	check(small in ["l", "m", "r", "lm", "mr"], "a small fire scars part of the floor, not all of it (got '%s')" % small)
	bf.free()
	await get_tree().process_frame
	# the fire goes (dev off / next run) — the scars stay, on the floor and in the save
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.dev_fire_origin = -1
	WorldState.advance_run()
	check(WorldState.fire_scar_zone(f) == small, "the scars survive the time skip")
	WorldState.current_floor = f
	bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = f
	add_child(bf)
	for i in range(2): await get_tree().process_frame
	var fire2 = bf.get_node_or_null("CorridorFire")
	check(fire2 is Sprite2D and fire2.texture.resource_path.get_file() == "fire_%s.png" % small,
		"the burnt stretch still shows after the fire's gone")
	bf.free()
	await get_tree().process_frame
	WorldState.save_game("res://scenes/building_floors.tscn", false)
	WorldState.fire_scars.clear()
	WorldState.load_game()
	check(WorldState.fire_scar_zone(f) == small, "the scars survive save + load (got '%s')" % WorldState.fire_scar_zone(f))
	WorldState.new_game()
	check(WorldState.fire_scars.is_empty(), "a new game's building is unburnt again")
	WorldState.current_run = 1


func _test_corridor_decals() -> void:
	# Per-floor dressing + horror over the baked corridor (scripts/corridor_decals.gd): seeded per
	# floor, more horror deeper and later in the day, what run 1 showed still there later, and
	# never over a door, the elevator, the extinguisher or anything the baked image holds.
	print("[corridor decals]")
	WorldState.new_game()
	WorldState.tutorial_completed = true
	WorldState.is_first_run = false
	var BF = load("res://scripts/building_floors.gd")
	var CD = load("res://scripts/corridor_decals.gd")
	check(CD.horror_level(29, 1) < CD.horror_level(12, 1) and CD.horror_level(12, 1) < CD.horror_level(2, 1),
		"horror rises with depth")
	check(CD.horror_level(20, 1) < CD.horror_level(20, 2) and CD.horror_level(20, 2) < CD.horror_level(20, 3),
		"horror rises through the day")
	var dressing := {}
	# round 24e — a prop comes in variants (`<base>__2`…): every variant of every pooled / knocked base
	for b in CD.DRESSING_KEPT + CD.DRESSING_TIRED + CD.DRESSING_GONE + CD.KNOCKED.values():
		for n in CD.dressing_variants(b):
			dressing[n] = true
	# notices hang in the band just over the rail — never up by the ceiling, never across the rail (it starts at row 96),
	# never over a sconce (their box ends at row 67; round 38: the notices grew into full memos / signs, 52 x 29 at most) —
	# and the corridor carries what residents leave outside (owner round 24)
	var notices := 0
	var outdoor := {}
	var high_notice := ""
	for f in range(1, 30):
		for r in [1, 2, 3]:
			for d in CD.plan(f, r, BF.corridor_base_name(f)):
				var nm: String = d["name"]
				if nm in CD.WALL_DRESSING:
					notices += 1
					var sz: Vector2 = CD._tex(nm).get_size()
					if d["pos"].y < 67.0 or d["pos"].y + sz.y > 96.0 or sz.x > 52.0 or sz.y > 29.0:
						high_notice = "%s@%s floor %d" % [nm, d["pos"], f]
				elif CD.base_of(nm) in ["bicycle", "kids_bike", "bin_bags", "recycling_box", "pram",
						"newspapers", "shoe_rack", "shoe_tray", "umbrella_stand", "plant_stand", "hall_table"]:
					outdoor[CD.base_of(nm)] = true
	check(notices > 0 and high_notice == "", "notices sit in the rail band (%d placed) %s" % [notices, high_notice])
	check(outdoor.size() >= 5, "the corridors carry outdoor things — rubbish, racks, prams... (%s)" % str(outdoor.keys()))
	# round 24e — variants are actually dealt out, and a knocked plant stand spills onto the floor
	var variants_seen := {}
	for f in range(1, 30):
		for r in [1, 2, 3]:
			for d in CD.plan(f, r, BF.corridor_base_name(f)):
				if "__" in str(d["name"]):
					variants_seen[d["name"]] = true
	check(variants_seen.size() >= 6, "prop variants turn up across the building (%d)" % variants_seen.size())
	# A knocked-over plant stand is a rare roll: looked for across a FIXED set of buildings, not just this test's random one
	# (one random seed could go without — a flake). Still fails if knocking stands over never happens.
	var spilled := false
	var seed_before_spill: int = WorldState.master_seed
	for sd in range(1, 41):
		WorldState.master_seed = sd * 7919
		for f in range(1, 30):
			for r in [2, 3]:
				for d in CD.plan(f, r, BF.corridor_base_name(f)):
					if CD.base_of(d["name"]) == "plant_stand_fallen":
						spilled = true
			if spilled:
				break
		if spilled:
			break
	WorldState.master_seed = seed_before_spill
	check(spilled or not "plant_stand" in CD.DRESSING_KEPT, "a plant stand gets knocked over on some later run")
	# a bike fits between two doors (it's the widest thing that stands there) — seeded, not luck
	var bike_rng := RandomNumberGenerator.new()
	bike_rng.seed = 7
	var bike_at = CD._place_standing(bike_rng, [], "bicycle", CD._tex("bicycle").get_size())
	check(bike_at != null and not CD._blocked(Rect2(bike_at, CD._tex("bicycle").get_size()), false, true),
		"a bicycle has room to lean beside a door (%s)" % str(bike_at))
	# round 24b — "geometry and weight… AND logic": every standing prop has its depth + rule, stands ON the
	# floor at that depth (its back on the skirting, its front behind the walking line), and sits where it
	# has a reason to be: just outside a door's frame, or on an open stretch of wall / by the lift
	var standing_bad := ""
	var reason_bad := ""
	var standing_n := 0
	for f in range(1, 30):
		for r in [1, 2, 3]:
			for d in CD.plan(f, r, BF.corridor_base_name(f)):
				var nm: String = d["name"]
				if not dressing.has(nm) or nm in CD.WALL_DRESSING:
					continue
				standing_n += 1
				var m: Dictionary = CD.dressing_meta(nm)
				var sz: Vector2 = CD._tex(nm).get_size()
				if m.is_empty() or int(m["depth"]) < 2 or CD.FLOOR_Y + int(m["depth"]) > 174 \
						or absf(d["pos"].y + float(m["contact"]) - (CD.FLOOR_Y + float(m["depth"]))) > 0.01:
					standing_bad = "%s@%s floor %d" % [nm, d["pos"], f]
					continue
				var cx: float = d["pos"].x + sz.x / 2.0
				var ok := false
				if m["rule"] == "open":
					for sx in CD.OPEN_SPOTS:
						if absf(cx - float(sx)) <= 9.0:
							ok = true
				else:
					for dx in CD.DOORS:
						var gap_r: float = d["pos"].x - (float(dx) + CD.DOOR_FRAME)
						var gap_l: float = (float(dx) - CD.DOOR_FRAME) - (d["pos"].x + sz.x)
						if (gap_r >= 0.0 and gap_r <= 9.0) or (gap_l >= 0.0 and gap_l <= 9.0):
							ok = true
				if not ok:
					reason_bad = "%s (%s) @%s floor %d" % [nm, m["rule"], d["pos"], f]
	check(standing_n > 0 and standing_bad == "", "standing props stand on the floor at their depth (%d) %s" % [standing_n, standing_bad])
	check(reason_bad == "", "each sits by a door or on an open stretch of wall — never just anywhere %s" % reason_bad)
	# ...on any building, not just this game's seed (a span kept for a knocked-over sprite once pushed a
	# narrower variant off its spot on one seed in ten)
	var keep_seed: int = WorldState.master_seed
	var sweep_bad := ""
	for sd in range(1, 13):
		WorldState.master_seed = sd * 7919
		for f in range(1, 30):
			for r in [1, 2, 3]:
				for d in CD.plan(f, r, BF.corridor_base_name(f)):
					var nm: String = d["name"]
					if not dressing.has(nm) or nm in CD.WALL_DRESSING:
						continue
					var m: Dictionary = CD.dressing_meta(nm)
					var w: float = CD._tex(nm).get_size().x
					var ok := false
					if m["rule"] == "open":
						for sx in CD.OPEN_SPOTS:
							ok = ok or absf(d["pos"].x + w / 2.0 - float(sx)) <= 9.0
					else:
						for dx in CD.DOORS:
							var g_r: float = d["pos"].x - (float(dx) + CD.DOOR_FRAME)
							var g_l: float = (float(dx) - CD.DOOR_FRAME) - (d["pos"].x + w)
							ok = ok or (g_r >= 0.0 and g_r <= 9.0) or (g_l >= 0.0 and g_l <= 9.0)
					if not ok:
						sweep_bad = "%s seed %d floor %d run %d @%s" % [nm, sd * 7919, f, r, d["pos"]]
	WorldState.master_seed = keep_seed
	check(sweep_bad == "", "props keep to their spots on a dozen buildings %s" % sweep_bad)
	for nm in ["plant_small", "umbrella", "pedal_bin", "watering_can", "shoes", "boots", "bicycle_down"]:
		check(not nm in CD.DRESSING_KEPT + CD.DRESSING_TIRED + CD.DRESSING_GONE, "%s is gone from the corridors" % nm)
	var horror_of := func(plan: Array) -> Array:
		var out: Array = []
		for d in plan:
			if d["layer"] == "wall" and not dressing.has(d["name"]):
				out.append(str(d["name"]) + "@" + str(d["pos"]))
		return out
	var top: int = 0
	var bottom: int = 0
	var seen_names := {}
	for f in range(1, 30):
		var base: String = BF.corridor_base_name(f)
		var taken: Array = CD._taken_for(base)
		var runs: Array = []
		for run in [1, 2, 3]:
			var plan: Array = CD.plan(f, run, base)
			check(plan == CD.plan(f, run, base), "floor %d run %d: the same every time" % [f, run])
			runs.append(horror_of.call(plan))
			for d in plan:
				seen_names[d["name"]] = true
				var tex = load(CD.DIR + d["name"] + ".png")
				check(tex != null, "floor %d: decal %s exists" % [f, d["name"]])
				if tex == null or d["layer"] != "wall":
					continue
				var r := Rect2(d["pos"], tex.get_size())
				var bad := ""
				if r.position.y < CD.FLOOR_Y:                  # on the wall
					# standing dressing may come up to a door's frame (±27); anything on the wall keeps ±31
					var standing: bool = dressing.has(d["name"]) and not d["name"] in CD.WALL_DRESSING
					if CD._blocked(r, false, standing):
						bad = "a door / the elevator / the extinguisher"
					for t in load("res://scripts/floor_signs.gd").taken_local():
						if (t as Rect2).intersects(r):
							bad = "a floor sign / door plate %s" % str(t)
					for t in taken:
						if (t as Rect2).intersects(r):
							bad = "the baked art's %s" % str(t)
				if bad != "":
					check(false, "floor %d run %d: %s sits on %s" % [f, run, d["name"], bad])
			if f >= 26 and run == 1:
				top += runs[-1].size()
			if f <= 4 and run == 3:
				bottom += runs[-1].size()
		for h in runs[0]:
			if not (h in runs[1] and h in runs[2]):
				check(false, "floor %d: run 1's %s is still there later in the day" % [f, h])
				break
		check(runs[0].size() <= runs[1].size() and runs[1].size() <= runs[2].size(),
			"floor %d: more horror each run (%d, %d, %d)" % [f, runs[0].size(), runs[1].size(), runs[2].size()])
	check(bottom > top * 3 and bottom >= 20, "the bottom at night (%d) is far worse than the top in the morning (%d)" % [bottom, top])
	check(seen_names.size() >= 25, "a wide spread of decals turns up across the building (%d kinds)" % seen_names.size())
	# two floors sharing one baked image still differ
	var by_base := {}
	var differ := false
	for f in range(1, 30):
		var base: String = BF.corridor_base_name(f)
		if by_base.has(base) and str(CD.plan(f, 2, base)) != str(CD.plan(by_base[base], 2, base)):
			differ = true
		by_base[base] = f
	check(differ, "floors that share a baked corridor are dressed differently")
	# THE DEAD (round 21c): peppered, not everywhere; none up top on the first morning; once lying
	# there they stay for the later runs; always on the floor, between the stair openings
	var dead_by_run := [0, 0, 0]
	var top_dead := 0
	for f in range(1, 30):
		var prev: Array = []
		for run in [1, 2, 3]:
			var dp: Array = CD.dead_plan(f, run)
			dead_by_run[run - 1] += dp.size()
			if run == 1 and f >= 26:
				top_dead += dp.size()
			var keys: Array = []
			for d in dp:
				keys.append(str(d["name"]) + "@" + str(d["pos"]))
				var tex = load(CD.DIR + d["name"] + ".png")
				var line: float = d["pos"].y + tex.get_size().y - CD.DEAD_FOOT
				if line < CD.DEAD_LINE.x or line > CD.DEAD_LINE.y or d["pos"].x < CD.WALL_X.x or d["pos"].x + tex.get_size().x > CD.WALL_X.y:
					check(false, "floor %d run %d: %s lies off the floor (%s)" % [f, run, d["name"], str(d["pos"])])
			for k in prev:
				if not k in keys:
					check(false, "floor %d: the dead from run %d are still there in run %d (%s)" % [f, run - 1, run, k])
			prev = keys
	check(top_dead == 0, "no dead in the top corridors on the first morning (%d)" % top_dead)
	check(dead_by_run[0] < dead_by_run[2] and dead_by_run[2] >= 8 and dead_by_run[2] <= 45,
		"the dead in corridors: peppered, more each run (%s over 29 floors)" % str(dead_by_run))
	# in the scene: wall decals right above the art (under the doors), door marks over the doors.
	# A pinned seed: how much fits on a floor varies by seed (~1 in 400 plans only 7), so "a mess"
	# is judged on a known building, and the scene must show EXACTLY the plan on any.
	WorldState.master_seed = 424242
	var expect_wall := 0
	for d in CD.plan(3, 3, BF.corridor_base_name(3)):
		if d["layer"] != "door":
			expect_wall += 1
	check(expect_wall >= 8, "floor 3 on the third night is a mess (%d)" % expect_wall)
	for passive in [false, true]:
		WorldState.current_run = 3
		WorldState.current_floor = 3
		var bf = load("res://scenes/building_floors.tscn").instantiate()
		bf.setup_floor = 3
		bf.passive = passive
		add_child(bf)
		for i in range(2): await get_tree().process_frame
		var label := " (backdrop)" if passive else ""
		var wall = bf.get_node_or_null("CorridorDecals")
		var door = bf.get_node_or_null("CorridorDoorDecals")
		var art = bf.get_node_or_null("CorridorArt")
		var elev = bf.get_node_or_null("Elevator")
		check(wall != null and art != null and bf.get_child(wall.get_index() - 1) == (bf.get_node_or_null("CorridorRot") if bf.has_node("CorridorRot") else art) and wall.get_index() <= art.get_index() + 2, "decals right above the corridor art (only the wall's own rot between)%s" % label)
		check(wall != null and wall.get_index() < bf.get_node("apartment01").get_index(), "...under the doors%s" % label)
		check(door != null and elev != null and door.get_index() > elev.get_index(), "door marks draw over the doors%s" % label)
		var plain := 0
		var dead_n := 0
		for ch in (wall.get_children() if wall else []):
			if ch.is_in_group("corridor_dead"):
				dead_n += 1
			elif ch.has_meta("decal"):
				plain += 1
		check(wall != null and plain == expect_wall,
			"the scene shows exactly the plan's wall decals%s (%d vs %d)" % [label, plain, expect_wall])
		check(dead_n <= 2, "...and at most two of the dead%s (%d)" % [label, dead_n])
		bf.free()
		await get_tree().process_frame
	WorldState.current_run = 1


func _test_corridor_body() -> void:
	# A corridor body is SEARCHABLE (scripts/corridor_body.gd): one interact zone per dead decal, once only,
	# and an item that doesn't fit stays on the body.
	print("[corridor bodies can be searched]")
	var CD = load("res://scripts/corridor_decals.gd")
	WorldState.master_seed = 424242
	WorldState.current_run = 3
	var built := false
	for f in range(1, 30):
		if CD.dead_plan(f, 3).is_empty():
			continue
		WorldState.current_floor = f
		var bf = load("res://scenes/building_floors.tscn").instantiate()
		bf.setup_floor = f
		add_child(bf)
		for i in range(2): await get_tree().process_frame
		var sprites := 0
		for d in get_tree().get_nodes_in_group("corridor_dead"):
			if bf.is_ancestor_of(d):
				sprites += 1
		var zones: Array = []
		for z in get_tree().get_nodes_in_group("corridor_body"):
			if bf.is_ancestor_of(z):
				zones.append(z)
		if sprites > 0:
			built = true
			check(zones.size() == sprites, "floor %d: one search zone per body (%d zones, %d bodies)" % [f, zones.size(), sprites])
			if not zones.is_empty():
				var z0 = zones[0]
				check(absf(z0.global_position.y - 419.0) < 0.5, "the zone sits on the walking line (%.1f)" % z0.global_position.y)
				check(z0.floor_num == f and z0.body_name.begins_with("cdead_"), "named per floor + plan index (%s)" % z0.body_name)
		bf.free()
		await get_tree().process_frame
		if built:
			break
	check(built, "some corridor shows a body on the third night")
	# searching, on bare zones: find one body with pockets and one without
	var Body = load("res://scripts/corridor_body.gd")
	var with_item = null
	var empty = null
	for i in range(60):
		var z = Body.new()
		z.floor_num = 7
		z.body_name = "cdead_%d" % i
		var loot: Dictionary = WorldState.dead_body_loot(z.apartment_key(), z.body_name)
		if str(loot.get("item", "")) != "" and with_item == null:
			with_item = z
		elif str(loot.get("item", "")) == "" and empty == null:
			empty = z
		else:
			z.free()
	check(with_item != null and empty != null, "seeded pockets: some hold something, some nothing")
	if with_item != null and empty != null:
		WorldState.inventory.clear()
		check(empty.search() == "done" and empty.is_searched(), "an empty body is searched")
		check(empty.search() == "already", "a body is only searched once")
		var item_id: String = str(WorldState.dead_body_loot(with_item.apartment_key(), with_item.body_name)["item"])
		# a pack with no room: the item stays on the body
		var cap: int = WorldState.get_inventory_slots()
		WorldState.inventory.clear()
		for i in range(cap):
			var inst = ItemInstance.new()
			inst.setup("001" if item_id != "001" else "002")
			WorldState.inventory.append(inst)
		check(with_item.search() == "full" and not with_item.is_searched(), "full pockets: nothing is taken and the body isn't spent")
		WorldState.inventory.clear()
		check(with_item.search() == "done" and with_item.is_searched() and WorldState.inventory.size() >= 1, "with room, the item is taken and the body is spent")
		check(WorldState.item_discovered(item_id), "what you find on a body is found for the codex")
		with_item.free()
		empty.free()
	WorldState.inventory.clear()
	WorldState.current_run = 1


func _test_door_swing() -> void:
	# The doors (tools/art/doors.py): a strip per corridor look, frame 0 closed .. last open. They
	# swing open as you go in, shut behind you when you come out; a breached door hangs ajar.
	print("[door swing]")
	WorldState.new_game()
	WorldState.tutorial_completed = true
	WorldState.is_first_run = false
	var D = load("res://scripts/door.gd")
	for c in [["2703", false, "high"], ["1502", false, "mid"], ["302", false, "low"], ["2101", false, "high"],
			["1101", false, "mid"], ["1005", false, "low"], ["2703", true, "low"]]:
		check(D.door_section_for(c[0], c[1]) == c[2], "door %s%s -> %s section" % [c[0], " (maintenance)" if c[1] else "", c[2]])
	var all_styles: Array = D.DOOR_STYLES["high"] + D.DOOR_STYLES["mid"] + D.DOOR_STYLES["low"]
	check(all_styles.size() == 10, "ten doors (%d)" % all_styles.size())
	for style in all_styles:
		var tex = load("res://assets/doors/door_%s.png" % style)
		check(tex != null and tex.get_width() == int(D.DOOR_SIZE.x) * D.DOOR_STRIP and tex.get_height() == int(D.DOOR_SIZE.y),
			"door_%s.png is %d frames of 46x84" % [style, D.DOOR_STRIP])
	for sec in ["high", "mid", "low"]:
		for k in range(D.HOLE_VARIANTS):
			var hole = load("res://assets/doors/doorhole_%s_%d.png" % [sec, k])
			check(hole != null and hole.get_size() == D.HOLE_SIZE, "doorhole_%s_%d.png is a burst-hole wreck" % [sec, k])
	var seen := {}
	var own := 0
	var looks := {}
	for fl in range(1, 30):
		for apt in range(1, 6):
			var id := str(fl) + "0" + str(apt)
			var st: String = D.door_style_for(id, false)
			check(st == D.door_style_for(id, false), "door %s: the same door every time" % id)
			seen[st] = true
			if st in D.DOOR_STYLES[D.door_section_for(id, false)]:
				own += 1
			looks[D.breach_hole_path(id)] = true
	check(seen.size() == 10, "all ten doors turn up in the building (%d)" % seen.size())
	check(own >= 110, "most doors match their corridor (%d of 145)" % own)
	check(looks.size() == 9, "every breach hole (3 per section) turns up (%d)" % looks.size())
	check(D.door_style_for("2703", true) == "fire", "maintenance rooms have the steel fire door")
	var f := 25
	WorldState.current_floor = f
	WorldState.spawn_source = "stair"
	WorldState.seed_floor_door_states(f)                                   # seed FIRST, or seeding overwrites these
	WorldState.set_door_state("2505", WorldState.DoorState.BREACHED)      # always one wreck to look at
	if WorldState.get_door_state("2501") == WorldState.DoorState.BREACHED:
		WorldState.set_door_state("2501", WorldState.DoorState.SHUT_FORCEABLE)   # ...and one door to swing
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = f
	add_child(bf)
	for i in range(2): await get_tree().process_frame
	var door = null
	var wrecks := 0
	for n in ["apartment01", "apartment02", "apartment03", "apartment04", "apartment05"]:
		var d = bf.get_node(n)
		if d.current_state == WorldState.DoorState.BREACHED:
			var want: String = D.breach_hole_path(d.apartment_id)
			check(d.door_sprite.texture.resource_path == want and want.contains("doorhole_high_"),
				"%s (breached): the wall burst through (%s)" % [n, want.get_file()])
			check(d.door_sprite.modulate == Color.WHITE, "...untinted — the wreck says it")
			var fr: int = d.door_sprite.frame
			d.open_door()
			await get_tree().create_timer(D.DOOR_OPEN_TIME + 0.1).timeout
			check(d.door_sprite.frame == fr, "...and a wreck doesn't swing")
			wrecks += 1
		else:
			check(d.door_sprite.texture.resource_path.get_file() == "door_%s.png" % D.door_style_for(d.apartment_id, false)
				and d.door_sprite.hframes == D.DOOR_STRIP, "%s wears its door (%s)" % [n, D.door_style_for(d.apartment_id, false)])
			check(d.door_sprite.frame == 0, "...shut")
			if door == null:
				door = d
	check(wrecks >= 1 and door != null, "the floor had a wreck and a working door to check (%d wrecks)" % wrecks)
	# a breached door built on purpose: the hole's WALL FOOT is on the door's floor line, and its
	# debris rows lie below it on the corridor floor (owner round 21: the door in pieces out there)
	for id in ["1203", "1504", "2202"]:
		var dd = load("res://scenes/door.tscn").instantiate()
		dd.apartment_id = id
		bf.add_child(dd)
		dd.current_state = WorldState.DoorState.BREACHED
		dd._apply_door_style()
		var r: Rect2 = dd.door_sprite.get_rect()
		var wall_foot: float = dd.door_sprite.position.y + r.position.y + D.HOLE_WALL_H
		check(absf(wall_foot - D.DOOR_SIZE.y / 2.0) < 0.6, "%s: the hole's wall foot is on the door's floor line (%.1f)" % [id, wall_foot])
		check(dd.door_sprite.position.y + r.end.y > D.DOOR_SIZE.y / 2.0 + 20.0, "%s: its debris lies out on the corridor floor" % id)
		var img: Image = dd.door_sprite.texture.get_image()
		var hole_at_floor: bool = img.get_pixel(int(D.HOLE_SIZE.x / 2), int(D.HOLE_WALL_H) - 3).a > 0.9 \
			and img.get_pixel(int(D.HOLE_SIZE.x / 2), int(D.HOLE_WALL_H) - 3).v < 0.5
		check(hole_at_floor, "%s: the hole opens down to the floor (walk-through)" % id)
		dd.free()
	door.open_door()
	await get_tree().create_timer(D.DOOR_OPEN_TIME + 0.15).timeout
	check(door.door_sprite.frame == D.DOOR_FRAMES - 1, "open_door swings it all the way open (frame %d)" % door.door_sprite.frame)
	door.close_behind()
	await get_tree().process_frame
	check(door.door_sprite.frame == D.DOOR_FRAMES - 1, "close_behind starts from open")
	await get_tree().create_timer(0.3 + D.DOOR_CLOSE_TIME + 0.2).timeout
	check(door.door_sprite.frame == 0, "...and swings shut (frame %d)" % door.door_sprite.frame)
	# THE DOOR'S OWN MARKS (owner playtest: "the bullet holes on the door remain in place when the door swings open and closed"): a mark laid on the
	# door's face shows only while the door is shut; a mark on the wall between the doors never goes.
	var mark_layer = bf.get_node_or_null("CorridorDoorDecals")
	check(mark_layer != null, "(setup) the floor has its door-mark layer")
	if mark_layer != null:
		var mtex: Texture2D = load("res://assets/corridor/decals/door_bullets.png")
		var on_door := Sprite2D.new()
		on_door.texture = mtex
		on_door.centered = false
		on_door.position = Vector2(door.global_position.x - mark_layer.global_position.x - mtex.get_width() * 0.5, 60.0)
		mark_layer.add_child(on_door)
		var on_wall := Sprite2D.new()
		on_wall.texture = mtex
		on_wall.centered = false
		on_wall.position = Vector2(door.global_position.x + 63.0 - mark_layer.global_position.x - mtex.get_width() * 0.5, 60.0)
		mark_layer.add_child(on_wall)
		door._bind_marks()
		check(door._marks.has(on_door) and not door._marks.has(on_wall), "the door claims the mark on its face and not the one on the wall beside it")
		check(on_door.visible and on_wall.visible, "shut: both marks show")
		door.open_door()
		await get_tree().create_timer(D.DOOR_OPEN_TIME * 0.5).timeout
		check(door.door_sprite.frame > 0 and not on_door.visible, "mid-swing the door's marks are gone with the closed face (frame %d)" % door.door_sprite.frame)
		await get_tree().create_timer(D.DOOR_OPEN_TIME * 0.5 + 0.15).timeout
		check(not on_door.visible and on_wall.visible, "swung open: the door's marks stay hidden, the wall's mark stays")
		door.close_behind()
		await get_tree().create_timer(0.3 + D.DOOR_CLOSE_TIME + 0.25).timeout
		check(door.door_sprite.frame == 0 and on_door.visible, "shut again: the marks are back on the face")
	var door_x: float = door.global_position.x
	var door_name: String = door.name
	bf.free()
	await get_tree().process_frame
	# coming back out of that flat: its door is open as you appear, then shuts behind you
	WorldState.spawn_source = "door"
	WorldState.exit_spawn_x = door_x
	bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = f
	add_child(bf)
	await get_tree().process_frame
	var d2 = bf.get_node(door_name)
	check(d2.door_sprite.frame == D.DOOR_FRAMES - 1, "out of the flat: its door is open behind you")
	var other = bf.get_node("apartment03" if door_name != "apartment03" else "apartment02")
	check(other.door_sprite.frame != D.DOOR_FRAMES - 1, "...only that one")
	await get_tree().create_timer(0.3 + D.DOOR_CLOSE_TIME + 0.3).timeout
	check(d2.door_sprite.frame == 0, "...and it swings shut (frame %d)" % d2.door_sprite.frame)
	bf.free()
	await get_tree().process_frame
	WorldState.spawn_source = "stair"
	WorldState.exit_spawn_x = 0.0



# FLOOR SIGNS (owner round 23 — "signs for things like elevators and stairwells, signs next to apartments
# with the apartment number… to show that the floors are actually distinct"): every floor says which
# floor it is (stair signs pointing the right way, the floor number, the lift indicator), every
# apartment door has its number plate, live and in the pan backdrop alike.
func _test_floor_signs() -> void:
	print("[floor signs]")
	WorldState.new_game()
	WorldState.tutorial_completed = true
	WorldState.is_first_run = false
	var FS = load("res://scripts/floor_signs.gd")
	# the endpoint floors carry signs too (hallway 30: left stairwell + its number; lobby: right stairwell, no number)
	for ep in [["res://scenes/hallway.tscn", 30, "left", true], ["res://scenes/lobby.tscn", 0, "right", false]]:
		WorldState.current_floor = int(ep[1])
		var scene = load(ep[0]).instantiate()
		add_child(scene)
		for i in range(2): await get_tree().process_frame
		var sg = scene.get_node_or_null("FloorSigns")
		check(sg != null and sg.sides == [ep[2]] and sg.number_plate == ep[3], "floor %d has its FloorSigns (%s, number %s)" % [ep[1], ep[2], str(ep[3])])
		var art = scene.get_node_or_null("CorridorArt")
		check(sg != null and art != null and sg.get_index() > art.get_index() and sg.get_index() < scene.get_node("Player").get_index() + 50, "floor %d: the signs sit over the art (decals / the exit fx may lie between)" % ep[1])
		var tt: Dictionary = sg.stair_targets() if sg != null else {}
		check(tt.has(ep[2]) and (int(tt[ep[2]][1]) == 29 or int(tt[ep[2]][1]) == 1), "floor %d's %s stairs name where they lead (%s)" % [ep[1], ep[2], str(tt.get(ep[2]))])
		scene.free()
		await get_tree().process_frame
	for f in [24, 1, 29, 15]:
		var fs = FS.new()
		fs.floor_num = f
		var t: Dictionary = fs.stair_targets()
		var down: String = WorldState.stair_down_side(f)
		var up := "left" if down == "right" else "right"
		check(t.has(down) and t[down] == ["v", f - 1], "floor %d: the %s stairs say DOWN to %d (%s)" % [f, down, f - 1, str(t)])
		check(t.has(up) and t[up] == ["^", f + 1], "floor %d: the %s stairs say UP to %d" % [f, up, f + 1])
		fs.free()
	check(FS.floor_label(0) == "LOBBY" and FS.floor_label(7) == "7", "floor 1's down sign says LOBBY")
	for passive in [false, true]:
		var f := 24
		WorldState.current_floor = f if not passive else 12
		WorldState.seed_floor_door_states(f)
		WorldState.set_door_state("2403", WorldState.DoorState.BREACHED)
		WorldState.set_door_state("2402", WorldState.DoorState.SHUT_LOCKED)
		var bf = load("res://scenes/building_floors.tscn").instantiate()
		bf.setup_floor = f
		bf.passive = passive
		add_child(bf)
		for i in range(4):
			await get_tree().process_frame
		var tag := "backdrop" if passive else "live"
		var signs = bf.get_node_or_null("FloorSigns")
		check(signs != null and signs.floor_num == f and signs.section == "high", "%s floor %d: its signs, in the hotel style" % [tag, f])
		if signs != null:
			var zi: int = signs.z_index
			check(zi == 0 and signs.get_index() > bf.get_node("CorridorArt").get_index(), "%s: drawn over the corridor art, on the backdrop layer" % tag)
		for i in range(1, 6):
			var door = bf.get_node_or_null("apartment0" + str(i))
			if door == null:
				continue
			var plate = door.get_node_or_null("Plate")
			if door._breached():
				check(plate == null, "%s: the breached %s has no plate (it went with the frame)" % [tag, door.apartment_id])
			else:
				check(plate != null and plate.text == door.apartment_id, "%s: %s has its number plate (%s)" % [tag, door.apartment_id, plate.text if plate else "none"])
				if plate != null:
					check(plate.section == "high", "%s: %s's plate is a hotel brass one" % [tag, door.apartment_id])
		bf.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	# the decal planner keeps off every sign (checked per decal in _test_corridor_decals too)
	var FL_SCONCES: int = load("res://scripts/floor_lighting.gd").SCONCE_X.size()
	# the floor sign (round 24b): a clean steel plate with just the number, inside the spot kept for it
	for num in ["1", "14", "29"]:
		for side in [["left", 2], ["right", 3]]:
			var res_r: Rect2 = FS.taken_local()[side[1]]
			var world_res := Rect2(res_r.position + Vector2(115, 243), res_r.size)
			var plate: Rect2 = FS.sign_rect(num, float(FS.FLOOR_PLATE_X[side[0]]))
			check(world_res.encloses(plate.grow(1.0)), "floor %s's %s sign %s sits in its spot %s" % [num, side[0], plate, world_res])
	check(not FS.STROKE.has("F"), "the sign carries the number alone — no FLOOR label")
	# wear (round 24d): blood that stays once it's there and spreads through the day; hit signs hanging
	# off one screw from run 3, swung inside the spot kept for them
	var blood1 := 0
	var blood3 := 0
	var lost_blood := 0
	var hung_early := 0
	var hung3 := 0
	var hang_out := ""
	for f in range(1, 30):
		for side in [["left", 2], ["right", 3]]:
			var w1: Dictionary = FS.sign_wear(f, 1, side[0])
			var w2: Dictionary = FS.sign_wear(f, 2, side[0])
			var w3: Dictionary = FS.sign_wear(f, 3, side[0])
			blood1 += int(w1["blood"])
			blood3 += int(w3["blood"])
			if (w1["blood"] and not w2["blood"]) or (w2["blood"] and not w3["blood"]):
				lost_blood += 1
			if w1["hang"] != 0.0 or w2["hang"] != 0.0:
				hung_early += 1
			if w3["hang"] != 0.0:
				hung3 += 1
				var res2: Rect2 = FS.taken_local()[side[1]]
				var world2 := Rect2(res2.position + Vector2(115, 243), res2.size)
				for c in FS.sign_corners(FS.sign_rect(str(f), float(FS.FLOOR_PLATE_X[side[0]])), w3):
					if not world2.grow(0.01).has_point(c):
						hang_out = "floor %d %s corner %s outside %s" % [f, side[0], c, world2]
	check(blood3 > blood1 and blood1 > 0 and lost_blood == 0,
		"blood on the signs stays and spreads through the day (run 1 %d, run 3 %d of 58)" % [blood1, blood3])
	check(hung_early == 0 and hung3 > 0, "only run 3 has signs knocked off their screws (%d hanging)" % hung3)
	check(hang_out == "", "a hanging sign swings inside its kept-clear spot %s" % hang_out)
	# ...its number's ink dead centre on the sheet (a fixed glyph cell left "21" / "15" lopsided — round 24c)
	for f in range(1, 30):
		var num := str(f)
		var plate2: Rect2 = FS.sign_rect(num, 246.0)
		var ext: Vector2 = FS.ink_extent(FS.number_origin(num, plate2), num, FS.SIGN_NUM_H)
		check(absf((ext.x + ext.y) / 2.0 - plate2.get_center().x) < 0.05,
			"floor %s: the number sits centred on its sign (ink %.1f..%.1f, sheet centre %.1f)" % [num, ext.x, ext.y, plate2.get_center().x])
	var r: Rect2 = FS.taken_local()[0]
	check(r.size.x > 0 and FS.taken_local().size() == 11 + FL_SCONCES, "the signs' footprints are reserved (%d)" % FS.taken_local().size())
	# every plate (face + its 1px edge + shadow) fits the footprint reserved for it — STAFF is the widest
	var DP = load("res://scripts/door_plate.gd")
	var res: Array = FS.taken_local()
	for pair in [[201, "405", res[5]], [714, "2104", res[9]], [814, "STAFF", res[10]]]:
		var pr: Rect2 = DP.plate_rect(pair[1])
		var lo := float(pair[0]) + pr.position.x - 1.0
		var hi := float(pair[0]) + pr.end.x + 1.0
		var rr: Rect2 = pair[2]
		check(lo >= rr.position.x and hi <= rr.end.x,
			"%s's plate (x %d..%d) sits inside its reserved footprint (%d..%d)" % [pair[1], lo, hi, rr.position.x, rr.end.x])
	# a barricade's boards stop short of the door's plate (they clipped into it — owner round 23b)
	var BB = load("res://scripts/barricade_boards.gd")
	var plate_edge: float = -DP.plate_rect("2104").end.x - 1.0     # its shadow's right edge, as a distance left of centre
	var worst := 0.0
	for k in range(200):
		var bb = BB.new()
		bb.setup("reach:%d" % k)
		for b in bb.boards:
			var a: float = b["ang"]
			worst = maxf(worst, absf(b["c"].x) + absf(cos(a)) * (b["len"] * 0.5 + 2.0) + absf(sin(a)) * b["w"] * 0.5)
		bb.free()
	check(worst < plate_edge, "barricade boards reach at most %.1f px from the door's centre, short of its plate (%.1f)" % [worst, plate_edge])
	# ...and so do the fire scars: no paper burnt through to the plaster under a sign (a hole round a
	# plaque's edge read as the plaque clipping into the wall — owner round 23b)
	var hole_cols := [Color8(176, 162, 138), Color8(150, 138, 118), Color8(92, 58, 34)]
	for zone in ["l", "m", "r", "lm", "mr", "all"]:
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/corridor/fire_%s.png" % zone))
		var hits := 0
		for t in FS.taken_local():
			var tr: Rect2 = t
			for y in range(int(tr.position.y), int(tr.end.y)):
				for x in range(int(tr.position.x), int(tr.end.x)):
					var p := img.get_pixel(x, y)
					if p.a > 0.99 and hole_cols.any(func(c): return p.is_equal_approx(c)):
						hits += 1
		check(hits == 0, "fire_%s: no burnt-through hole under a sign (%d px)" % [zone, hits])
