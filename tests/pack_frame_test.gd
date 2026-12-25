extends Node

# THE PACK'S FRAME (owner 2026-12-09: "wheel to the left and the player rummaging to the side… a smooth camera transition, maybe a tidy camera pan when opening and closing the pack").
# While the pack is open the camera steps aside: the player is slid right of centre, the ring sits on their LEFT, nothing of them is covered, and everything eases back when
# the pack closes. scripts/pack_frame.gd is the arithmetic (a critically damped spring + the layout), player.gd drives it, pack_wheel.gd places the ring by it. Checked here:
#  * the spring: eases in, never overshoots, is exact at any frame rate, turns round smoothly when interrupted;
#  * the camera's limits mirrored against a REAL Camera2D (and the premise of the whole design: `position` is clamped to the limits, `offset` is not);
#  * the layout over every player position of a corridor, a three-room flat, a two-room flat and a room narrower than the view, both facings, near and far planes — against a BRUTE-FORCE
#    oracle (the ring on the left whenever ANY pan makes it fit, the picture as centred as the room's slack allows, the camera never past a limit);
#  * on the REAL player in a REAL corridor and a REAL flat: the camera lands where the plan says, the ring is where the plan says, it is beside the player and never over them, the pan
#    never shows past a limit on ANY frame, the camera is handed back EXACTLY as it was (a slam, an interruption, a second open), `offset` is never touched (the tutorial's look-at and
#    the hide screen's push-in share it), a body search's PAIR of rings and a found item sharing the screen keep the old layout, no camera = no frame.
# Run:  godot --headless res://tests/pack_frame_test.tscn          (add `-- --pure` for the arithmetic alone, a few seconds, no scene)

const DT := 1.0 / 60.0
const W := 1152.0
const H := 648.0

var failures: int = 0
var ring_r: float = 0.0            # the ring's dark disc (PackWheel.BACKDROP_R) and what it must keep on screen (ring_half): read from the wheel, so a change of the ring's size moves this file with it
var ring_half: float = 0.0
var bf: Node = null
var p: Node = null
var cam: Camera2D = null


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== pack frame test ===")
	await get_tree().process_frame
	_test_constants()
	_test_spring()
	await _test_engine_mirror()
	_test_plan()
	if "--pure" in OS.get_cmdline_user_args():
		print("=== %s (%d failures; the pure parts only) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
		get_tree().quit(1 if failures > 0 else 0)
		return
	if "--flat" in OS.get_cmdline_user_args():          # (`-- --flat --seed=N`: the flat of building N alone, to replay a failure)
		await _setup_flat()
		await _test_cycles("flat")
		await _free_scene()
		print("=== %s (%d failures; the flat only) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
		get_tree().quit(1 if failures > 0 else 0)
		return
	await _setup_corridor()
	await _test_rest_untouched()
	await _test_frame_rate()
	await _test_cycles("corridor")
	await _test_wired()
	await _test_slam_and_interrupt()
	await _test_offset_shared()
	await _test_refit()
	await _test_old_layouts()
	await _test_no_camera()
	await _free_scene()
	await _setup_flat()
	await _test_cycles("flat")
	await _free_scene()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


## n physics frames with the pan stepped by hand once each (the player's own `_process` is off): the numbers depend on game time, never on how fast this machine renders.
func _run(n: int, samples: Array = []) -> void:
	for i in range(n):
		await get_tree().physics_frame
		p._pack_cam_tick(DT)
		if cam != null and is_instance_valid(cam) and cam.is_inside_tree():
			samples.append(cam.get_screen_center_position().x)


func _settled() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


# ---------------------------------------------------------------- the numbers the ring and the frame share

func _test_constants() -> void:
	print("[the ring's size, read from the ring itself]")
	ring_r = _ring_backdrop()
	ring_half = _ring_half()
	var w = HUD.pack_wheel
	check(ring_r > w.RING_R + w.DISC * 0.5 and ring_half >= w.RING_R + w.DISC_SEL * 0.5, "the ring: a dark disc %.1f px in radius behind its discs (they reach %.1f), %.1f px kept on screen" % [ring_r, w.RING_R + w.DISC * 0.5, ring_half])
	check(is_equal_approx(HUD.SCREEN_W, W) and is_equal_approx(HUD.SCREEN_H, H), "the screen is %.0f x %.0f" % [HUD.SCREEN_W, HUD.SCREEN_H])
	# the bag: held_pack.gd draws it 18 px wide, player.gd lays it 24 px from the player's origin (and 1 px of shadow)
	check(PackFrame.BAG_REACH >= 24.0 + 9.0 + 1.0, "the frame leaves room for the whole bag beside the player (%.0f >= 34)" % PackFrame.BAG_REACH)
	check(PackFrame.LEG_REACH > 0.0 and PackFrame.GAP > 0.0, "…and a gap between the ring and the player")


func _ring_backdrop() -> float:
	return float(HUD.pack_wheel.BACKDROP_R)


func _ring_half() -> float:
	return float(HUD.pack_wheel.RING_HALF)


# ---------------------------------------------------------------- the spring

func _test_spring() -> void:
	print("[the spring]")
	var T := -80.0
	var x := 0.0
	var v := 0.0
	var past := false
	var mono := true
	var prev := 0.0
	var at_kneel := 0.0
	for i in range(240):
		var s: Vector2 = PackFrame.damp(x, v, T, PackFrame.OMEGA, DT)
		x = s.x
		v = s.y
		if x < T - 1e-9:
			past = true
		if x > prev + 1e-9:
			mono = false
		prev = x
		if i == 26:
			at_kneel = x                                         # 27 steps = 0.45 s, the length of the kneel
	check(not past and mono, "from rest it eases straight in: never past the target, never turns back")
	check(absf(x - T) < 1e-3 and absf(v) < 1e-2, "…and lands on it (x %.5f, v %.5f)" % [x, v])
	check(at_kneel / T > 0.955 and at_kneel / T < 0.985, "…97 %% of the way by the time the kneel is over, 0.45 s (%.1f %%)" % (at_kneel / T * 100.0))
	# exact at ANY frame rate: the same half second of game time lands in the same place at 30, 60, 144 and 240 fps
	var ends: Array = []
	for fps in [30.0, 60.0, 144.0, 240.0]:
		var xx := 0.0
		var vv := 0.0
		for i in range(int(fps * 0.5)):
			var s2: Vector2 = PackFrame.damp(xx, vv, T, PackFrame.OMEGA, 1.0 / fps)
			xx = s2.x
			vv = s2.y
		ends.append(xx)
	var spread: float = float(ends.max()) - float(ends.min())
	check(spread < 1e-3, "the same half second is the same pan at 30, 60, 144 and 240 fps (spread %s px: a Vector2 is single precision)" % str(spread))
	var whole: Vector2 = PackFrame.damp(-10.0, 30.0, T, PackFrame.OMEGA, 0.3)
	var halves: Vector2 = PackFrame.damp(-10.0, 30.0, T, PackFrame.OMEGA, 0.1)
	halves = PackFrame.damp(halves.x, halves.y, T, PackFrame.OMEGA, 0.2)
	check(absf(whole.x - halves.x) < 1e-4 and absf(whole.y - halves.y) < 1e-3, "one step of 0.3 s is two steps of 0.1 s and 0.2 s (it is the exact solution, not an integration)")
	var stall: Vector2 = PackFrame.damp(0.0, 0.0, T, PackFrame.OMEGA, 5.0)
	check(absf(stall.x - T) < 1e-6 and is_finite(stall.y), "a five-second stall of a frame lands on the target, it does not blow up")
	var same: Vector2 = PackFrame.damp(-12.0, 7.0, T, PackFrame.OMEGA, 0.0)
	check(same == Vector2(-12.0, 7.0), "no time passing changes nothing")
	# interrupted at 0.15 s (stood up early): the speed it had is the speed it keeps (a restarted tween would start from standing still)
	x = 0.0
	v = 0.0
	for i in range(9):
		var s3: Vector2 = PackFrame.damp(x, v, T, PackFrame.OMEGA, DT)
		x = s3.x
		v = s3.y
	var x0: float = x
	var v0: float = v
	var after: Vector2 = PackFrame.damp(x0, v0, 0.0, PackFrame.OMEGA, 1e-6)
	check(v0 < -100.0 and absf(after.y - v0) < 0.05, "turning back mid-pan keeps its speed (%.1f px/s going out, %.2f just after the turn)" % [v0, after.y])
	var low := x0
	for i in range(240):
		var s4: Vector2 = PackFrame.damp(x, v, 0.0, PackFrame.OMEGA, DT)
		x = s4.x
		v = s4.y
		low = minf(low, x)
	check(low > x0 * 1.15 - 1.0, "…it runs on only a little (%.1f px past where it had got to, %.1f) and comes home (%.5f)" % [x0 - low, x0, x])
	check(PackFrame.at_rest(0.01, 0.1, 0.0) and not PackFrame.at_rest(0.01, 5.0, 0.0) and not PackFrame.at_rest(2.0, 0.0, 0.0) and PackFrame.at_rest(-80.02, 0.0, -80.0), "at rest = on the target AND still")


# ---------------------------------------------------------------- the engine's clamp, mirrored

func _test_engine_mirror() -> void:
	print("[the camera's limits, mirrored against a real Camera2D]")
	var holder := Node2D.new()
	add_child(holder)
	var c := Camera2D.new()
	c.position = Vector2(6, -19)
	holder.add_child(c)
	c.make_current()
	var vw: float = get_viewport().get_visible_rect().size.x
	check(is_equal_approx(vw, W), "the test window is %.0f wide (%.0f)" % [W, vw])
	var cases := [
		[0, 1000, 2.75, "a long room"], [115, 1235, 3.0, "the corridor"], [113, 833, 2.75, "a three-room flat"], [113, 593, 2.75, "a two-room flat"],
		[0, 416, 2.75, "a room narrower than the view (the maintenance room)"], [0, 300, 3.0, "a very narrow one"],
	]
	for cs in cases:
		c.limit_left = int(cs[0])
		c.limit_right = int(cs[1])
		c.zoom = Vector2(float(cs[2]), float(cs[2]))
		var half_view: float = vw / float(cs[2]) * 0.5
		var lo: float = float(cs[0]) + half_view
		var hi: float = float(cs[1]) - half_view
		var bad: Array = []
		for px in [-200.0, 0.0, 60.0, 150.0, 300.0, 450.0, 700.0, 900.0, 1100.0, 1300.0]:
			holder.global_position = Vector2(px, 0.0)
			await _settled()
			var engine: float = c.get_screen_center_position().x
			var mine: float = PackFrame.centre_for(px + 6.0, lo, hi)
			if absf(engine - mine) > 0.01:
				bad.append("x=%.0f engine %.2f mine %.2f" % [px, engine, mine])
		check(bad.is_empty(), "%s (limits %d..%d, zoom %.2f): where the camera stands is where centre_for says%s" % [cs[3], cs[0], cs[1], cs[2], "" if bad.is_empty() else "  " + str(bad)])
	# the premise of the design: `position` is clamped to the limits, `offset` is applied AFTER the clamp and passes them
	c.limit_left = 0
	c.limit_right = 1000
	c.zoom = Vector2(2.75, 2.75)
	holder.global_position = Vector2(0.0, 0.0)
	await _settled()
	var pinned: float = c.get_screen_center_position().x
	c.position.x = 6.0 - 100.0
	await _settled()
	var by_position: float = c.get_screen_center_position().x
	c.position.x = 6.0
	c.offset.x = -100.0
	await _settled()
	var by_offset: float = c.get_screen_center_position().x
	check(absf(by_position - pinned) < 0.01, "pinned at the left limit, `position` pulled 100 px further left shows nothing more (%.2f -> %.2f)" % [pinned, by_position])
	check(absf(by_offset - (pinned - 100.0)) < 0.01, "…while `offset` pulled 100 px shows 100 px of void past the limit (%.2f -> %.2f): that is why the pan uses `position`" % [pinned, by_offset])
	holder.queue_free()
	await _settled()


# ---------------------------------------------------------------- the layout

## Everything the plan is asked about one player in one room.
func _inputs(px: float, left: float, right: float, z: float, facing: float, depth: float, off: float = 0.0) -> Dictionary:
	var half_view: float = W / z * 0.5
	return {"px": px, "target_x": px + 6.0, "lo": left + half_view, "hi": right - half_view, "zoom": z, "offset_x": off, "screen_w": W, "facing": facing, "depth": depth,
			"ring_r": ring_r, "ring_half": ring_half}


## The oracle: try EVERY camera centre the room's slack allows (1 px apart, and both ends exactly) and report, per side, how off-centre the picture is for the best one that fits.
func _oracle(a: Dictionary) -> Dictionary:
	var lo: float = float(a["lo"])
	var hi: float = float(a["hi"])
	var z: float = float(a["zoom"])
	var span: Vector2 = PackFrame.centre_range(lo, hi)
	var f: float = float(a["facing"])
	var d: float = float(a["depth"])
	var reach_l: float = (PackFrame.BAG_REACH if f < 0.0 else PackFrame.LEG_REACH) * d * z          # (the bag is on the side they face)
	var reach_r: float = (PackFrame.BAG_REACH if f > 0.0 else PackFrame.LEG_REACH) * d * z
	var best := {-1: INF, 1: INF}                                                                  # per side: the smallest off-centre of any centre that fits
	var cands: Array = [span.x, span.y]
	var cx: float = span.x + 1.0
	while cx < span.y:
		cands.append(cx)
		cx += 1.0
	for c in cands:
		var sx: float = W * 0.5 + (float(a["px"]) - (float(c) + float(a["offset_x"]))) * z
		for side in [-1, 1]:
			var ring_x: float = sx + float(side) * ((reach_l if side < 0 else reach_r) + PackFrame.GAP + ring_r)
			if ring_x - ring_half >= 0.0 and ring_x + ring_half <= W:
				var left_edge: float = minf(ring_x - ring_r, sx - reach_l)
				var right_edge: float = maxf(ring_x + ring_r, sx + reach_r)
				best[side] = minf(best[side], absf((left_edge + right_edge) * 0.5 - W * 0.5))
	return best


func _test_plan() -> void:
	print("[the layout, over every player position of every kind of room]")
	var rooms := [
		{"name": "the corridor", "left": 115.0, "right": 1235.0, "zoom": 3.0},
		{"name": "a three-room flat", "left": 113.0, "right": 833.0, "zoom": 2.75},
		{"name": "a two-room flat", "left": 113.0, "right": 593.0, "zoom": 2.75},
		{"name": "a room narrower than the view", "left": 0.0, "right": 416.0, "zoom": 2.75},
	]
	var total := 0
	var all_ok := true
	for room in rooms:
		var bad_fit: Array = []
		var bad_range: Array = []
		var bad_side: Array = []
		var bad_centre: Array = []
		var bad_gap: Array = []
		var n := 0
		var left_count := 0
		var right_count := 0
		var left: float = room["left"]
		var right: float = room["right"]
		var z: float = room["zoom"]
		var px: float = left + 20.0
		while px <= right - 20.0:
			for facing in [-1.0, 1.0]:
				for depth in [1.0, 0.7]:
					var a: Dictionary = _inputs(px, left, right, z, facing, depth)
					var plan: Dictionary = PackFrame.plan(a)
					var tag := "x=%.0f facing %+.0f depth %.1f" % [px, facing, depth]
					n += 1
					if not bool(plan.get("ok", false)):
						bad_fit.append(tag + " no frame")
						continue
					var side: int = int(plan["side"])
					left_count += 1 if side < 0 else 0
					right_count += 1 if side > 0 else 0
					var ring_x: float = float(plan["ring_x"])
					if ring_x - ring_half < -1e-6 or ring_x + ring_half > W + 1e-6:
						bad_fit.append(tag + " ring off screen %.1f" % ring_x)
					var span: Vector2 = PackFrame.centre_range(float(a["lo"]), float(a["hi"]))
					var cx: float = float(plan["cx"])
					var cx0: float = PackFrame.centre_for(float(a["target_x"]), float(a["lo"]), float(a["hi"]))
					if cx < span.x - 1e-6 or cx > span.y + 1e-6 or absf(float(plan["shift"]) - (cx - cx0)) > 1e-6:
						bad_range.append("%s cx %.2f outside [%.2f, %.2f] / shift %.2f" % [tag, cx, span.x, span.y, float(plan["shift"])])
					# the oracle: the left whenever ANY shift the room allows makes it fit; the right only otherwise; and then the picture as centred as that slack allows
					var o: Dictionary = _oracle(a)
					var want_side := -1 if o[-1] < INF else (1 if o[1] < INF else 0)
					var reach_l: float = (PackFrame.BAG_REACH if facing < 0.0 else PackFrame.LEG_REACH) * depth * z
					var reach_r: float = (PackFrame.BAG_REACH if facing > 0.0 else PackFrame.LEG_REACH) * depth * z
					var sx: float = float(plan["sx"])
					if side != want_side:
						bad_side.append("%s plan %d oracle %d" % [tag, side, want_side])
					elif want_side != 0:
						var l_edge: float = minf(ring_x - ring_r, sx - reach_l)
						var r_edge: float = maxf(ring_x + ring_r, sx + reach_r)
						var plan_off: float = absf((l_edge + r_edge) * 0.5 - W * 0.5)
						if plan_off > float(o[want_side]) + 1.5:
							bad_centre.append("%s plan off-centre %.1f, best possible %.1f" % [tag, plan_off, float(o[want_side])])
					# the gap between the ring's disc and what is nearest of the player's: exactly the gap asked for
					var gap: float = ((sx - reach_l) - (ring_x + ring_r)) if side < 0 else ((ring_x - ring_r) - (sx + reach_r))
					if absf(gap - PackFrame.GAP) > 1e-6:
						bad_gap.append("%s gap %.3f" % [tag, gap])
			px += 20.0
		total += n
		all_ok = all_ok and bad_fit.is_empty() and bad_range.is_empty() and bad_side.is_empty() and bad_centre.is_empty() and bad_gap.is_empty()
		check(bad_fit.is_empty(), "%s: a frame fits at all %d positions/facings/planes, the ring whole on the screen%s" % [room["name"], n, "" if bad_fit.is_empty() else "  " + str(bad_fit.slice(0, 3))])
		check(bad_range.is_empty(), "…the camera never ends past a limit (the pan is only ever inside the room's slack)%s" % ["" if bad_range.is_empty() else "  " + str(bad_range.slice(0, 3))])
		check(bad_side.is_empty(), "…the ring is on the LEFT whenever any pan makes it fit, on the right only when none does (%d left, %d right)%s" % [left_count, right_count, "" if bad_side.is_empty() else "  " + str(bad_side.slice(0, 3))])
		check(bad_centre.is_empty(), "…and the picture (ring, gap, player, bag) is as centred as the room's slack allows%s" % ["" if bad_centre.is_empty() else "  " + str(bad_centre.slice(0, 3))])
		check(bad_gap.is_empty(), "…with exactly the gap asked for between the ring's disc and the player%s" % ["" if bad_gap.is_empty() else "  " + str(bad_gap.slice(0, 3))])
	check(all_ok and total > 400, "(%d plans checked)" % total)
	# the owner's picture, in plain numbers: mid-corridor the player is right of centre, the ring on the left, the room is not shown past its end
	var mid: Dictionary = PackFrame.plan(_inputs(675.0, 115.0, 1235.0, 3.0, 1.0, 1.0))
	check(int(mid["side"]) == -1 and float(mid["sx"]) > W * 0.5 + 100.0 and float(mid["ring_x"]) < W * 0.5, "mid-corridor: the ring is left of centre (%.0f), the player right of it (%.0f)" % [float(mid["ring_x"]), float(mid["sx"])])
	var wall: Dictionary = PackFrame.plan(_inputs(135.0, 115.0, 1235.0, 3.0, 1.0, 1.0))
	check(int(wall["side"]) == 1 and absf(float(wall["shift"])) < 1e-6, "pinned at the corridor's left wall there is no slack to step aside into: the ring goes on the RIGHT and the camera stays (side %d, shift %.2f)" % [int(wall["side"]), float(wall["shift"])])
	var end: Dictionary = PackFrame.plan(_inputs(1215.0, 115.0, 1235.0, 3.0, 1.0, 1.0))
	check(int(end["side"]) == -1 and absf(float(end["shift"])) < 1e-6, "pinned at the right wall the player already stands right of centre and the camera cannot go further that way: the ring is on the LEFT and the camera stays (side %d, shift %.2f)" % [int(end["side"]), float(end["shift"])])
	var near_end: Dictionary = PackFrame.plan(_inputs(1100.0, 115.0, 1235.0, 3.0, 1.0, 1.0))
	check(int(near_end["side"]) == -1 and float(near_end["shift"]) < -5.0 and float(near_end["shift"]) > -60.0, "a little way in from the right wall it steps aside only as far as it has room for (shift %.1f)" % float(near_end["shift"]))
	var narrow: Dictionary = PackFrame.plan(_inputs(200.0, 0.0, 416.0, 2.75, 1.0, 1.0))
	check(bool(narrow["ok"]) and absf(float(narrow["shift"])) < 1e-6, "in a room narrower than the view the camera cannot move at all: no pan, and the ring still goes beside the player (side %s)" % str(narrow.get("side")))
	var zero: Dictionary = PackFrame.plan({"px": 100.0, "zoom": 0.0})
	check(not bool(zero["ok"]) and float(zero["shift"]) == 0.0, "a camera with no zoom gets no frame (and no divide by zero)")
	var offp: Dictionary = PackFrame.plan(_inputs(675.0, 115.0, 1235.0, 3.0, 1.0, 1.0, 40.0))
	check(absf(float(offp["sx"]) - float(mid["sx"])) < 1e-6 and absf(float(offp["shift"]) - (float(mid["shift"]) - 40.0)) < 1e-6, "a camera `offset` another system holds is allowed for: the player still lands where the frame wants them (shift %.1f against %.1f)" % [float(offp["shift"]), float(mid["shift"])])
	# the ring's height: the MIDDLE of the screen (owner 2026-12-09: "in the centre of the screen and to the left. So not too high not too low"), and never cut by the top or the bottom
	var y_c: float = PackFrame.frame_y(ring_r, H)
	check(absf(y_c - H * 0.5) < 1e-6, "the frame's ring is at the middle of the screen's height (%.1f of %.0f)" % [y_c, H])
	check(y_c - ring_r >= 0.0 and y_c + ring_r <= H, "…and its whole dark disc is on the screen (%.1f .. %.1f of %.0f)" % [y_c - ring_r, y_c + ring_r, H])
	var y_hi: float = PackFrame.ring_y(-500.0, ring_r, H)
	var y_lo: float = PackFrame.ring_y(5000.0, ring_r, H)
	var y_ok: float = PackFrame.ring_y(300.0, ring_r, H)
	check(y_hi - ring_r >= 0.0 and y_lo + ring_r <= H and y_hi < y_lo, "a ring wanted off the top or the bottom of the screen (any layout) is moved until its whole disc is on it (%.1f / %.1f)" % [y_hi, y_lo])
	check(absf(y_ok - 300.0) < 1e-6, "…and one that already fits is left exactly where it was wanted (%.1f)" % y_ok)
	check(absf(PackFrame.ring_y(100.0, 245.7, 400.0) - 200.0) < 1e-6, "a screen too short for the whole disc cuts it evenly top and bottom, not just the bottom")


# ---------------------------------------------------------------- the real player

func _setup_corridor() -> void:
	WorldState.new_game()
	WorldState.has_backpack = true
	WorldState.current_floor = 15
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await _frames(40)
	_take_the_player()


func _setup_flat() -> void:
	WorldState.dev_seed = randi() % 2000000000 + 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			WorldState.dev_seed = int(a.trim_prefix("--seed="))
	print("(the flat of building %d)" % WorldState.dev_seed)
	WorldState.new_game()
	WorldState.dev_seed = 0
	WorldState.has_backpack = true
	WorldState.is_first_run = false
	WorldState.current_run = 1
	WorldState.current_apartment_id = "1501"
	WorldState.current_floor = 15
	WorldState.spawn_source = ""
	bf = load("res://scenes/room.tscn").instantiate()
	add_child(bf)
	await _frames(8)
	await get_tree().process_frame
	_take_the_player()


## The player and their camera, and nobody else: a blow slams the pack shut, so nothing that can land one may be there or on its way. (One building in thirty has somebody hostile living in this flat, another one in thirty
## a broken-in door with more of the things to come through it: a full gate met the first in round 60.)
func _take_the_player() -> void:
	p = get_tree().get_first_node_in_group("player")
	cam = p.get_node("Camera2D")
	for z in get_tree().get_nodes_in_group("zombie") + get_tree().get_nodes_in_group("resident_npc"):
		if is_instance_valid(z):
			z.queue_free()
	if bf.get("_entrant_todo") is Array:
		bf._entrant_todo.clear()
	p.set_process(false)                       # the test steps the pan by hand, once per physics frame


func _free_scene() -> void:
	if p != null and is_instance_valid(p) and p.pack_phase != "":
		p.end_pack(true)
	bf.queue_free()
	bf = null
	p = null
	cam = null
	await get_tree().process_frame
	await get_tree().process_frame


## Back to a closed pack with the pan finished and the camera exactly where it started.
func _rest(base_x: float) -> void:
	if p.pack_phase != "":
		p.end_pack(true)
	for i in range(240):
		p._pack_cam_tick(DT)
		if not p._pack_cam_live:
			break
	await _frames(2)
	cam.position.x = base_x


func _limits(c: Camera2D) -> Vector2:
	var half_view: float = get_viewport().get_visible_rect().size.x / c.zoom.x * 0.5
	var lo: float = float(c.limit_left) + half_view
	var hi: float = float(c.limit_right) - half_view
	return PackFrame.centre_range(lo, hi)


func _screen_x() -> float:
	return (get_viewport().get_canvas_transform() * p.global_position).x


## At rest (the pack never opened) the pan writes nothing at all to the camera.
func _test_rest_untouched() -> void:
	print("[at rest the camera is not touched]")
	var base: float = cam.position.x
	cam.position.x = base + 3.25                   # a place no pan would ever put it
	await _run(30)
	check(cam.position.x == base + 3.25 and not p._pack_cam_live, "30 frames with no pack: the camera's own x is exactly as it was (%.3f) and the pan has not taken it" % cam.position.x)
	cam.position.x = base


## The same second of game time is the same pan at 30 and at 144 frames a second.
func _test_frame_rate() -> void:
	print("[the pan is the same at any frame rate]")
	p.global_position.x = 600.0
	await _frames(4)
	await _settled()
	var base: float = cam.position.x
	var ends: Array = []
	for fps in [30.0, 60.0, 144.0]:
		await _rest(base)
		check(p.begin_pack(), "the pack opens (%.0f fps run)" % fps)
		for i in range(int(fps * 0.5)):
			p._pack_cam_tick(1.0 / fps)
		ends.append(cam.position.x)
		await _rest(base)
	var spread: float = float(ends.max()) - float(ends.min())
	check(absf(float(ends[0]) - base) > 40.0 and spread < 0.01, "half a second into the pan the camera is %.2f / %.2f / %.2f px from where it started at 30 / 60 / 144 fps (spread %.4f px)" % [float(ends[0]) - base, float(ends[1]) - base, float(ends[2]) - base, spread])
	await _rest(base)


## open and close the pack at the ends and the middle of a room, facing both ways — every number the frame promises, on every frame.
func _test_cycles(kind: String) -> void:
	print("[the pack opened and closed on the real player: %s]" % kind)
	var span: Vector2 = _limits(cam)
	var left_x: float = float(cam.limit_left) + 36.0
	var right_x: float = float(cam.limit_right) - 36.0
	var xs: Array = [left_x, (left_x + right_x) * 0.5, right_x]
	var base: float = cam.position.x
	for x in xs:
		for dir in [1.0, -1.0]:
			var tag := "%s x=%.0f facing %s" % [kind, x, "right" if dir > 0.0 else "left"]
			await _rest(base)
			p.global_position.x = x
			p.animated_sprite.flip_h = dir < 0.0
			await _frames(4)
			await _settled()
			var rest_c: float = cam.get_screen_center_position().x
			var rest_sx: float = _screen_x()
			check(p.begin_pack(), "%s: the pack opens" % tag)
			var plan: Dictionary = p.pack_frame_plan()
			check(bool(plan["ok"]), "%s: there is a frame (side %s, shift %.1f)" % [tag, str(plan.get("side")), float(plan["shift"])])
			var samples: Array = []
			await _run(54, samples)
			await _settled()
			check(p.pack_phase == "open" and HUD.pack_wheel.is_open, "%s: kneeling is over, the ring is up (the pack is '%s', the player's health stage %d: a blow would have shut it)" % [tag, p.pack_phase, int(p.health_state)])
			var c: float = cam.get_screen_center_position().x
			check(absf(c - float(plan["cx"])) < 0.6, "%s: the camera has landed where the plan says (%.1f against %.1f)" % [tag, c, float(plan["cx"])])
			check(absf(_screen_x() - float(plan["sx"])) < 1.0, "%s: so has the player on the screen (x %.1f against %.1f; at rest %.1f)" % [tag, _screen_x(), float(plan["sx"]), rest_sx])
			var want_y: float = H * 0.5                                           # the middle of the screen, whatever the height of the player in it (owner 2026-12-09)
			var player_sy: float = (get_viewport().get_canvas_transform() * p.global_position).y
			var ctr: Vector2 = HUD.pack_wheel.centre
			check(absf(ctr.x - float(plan["ring_x"])) < 0.6 and absf(ctr.y - want_y) < 0.6, "%s: the ring is where the plan says, at the middle of the screen's height (%.1f, %.1f against %.1f, %.1f; the player's origin is at y %.0f)" % [tag, ctr.x, ctr.y, float(plan["ring_x"]), want_y, player_sy])
			var side: float = float(plan["side"])
			# beside the player, never over them: from the ring's disc to what is nearest of the player's (their leg, or the bag when they face the ring) is exactly the gap
			var near: float = (PackFrame.BAG_REACH if dir == side else PackFrame.LEG_REACH) * cam.zoom.x
			var between: float = ((_screen_x() - near) - (ctr.x + ring_r)) if side < 0.0 else ((ctr.x - ring_r) - (_screen_x() + near))
			check(absf(between - PackFrame.GAP) < 1.0, "%s: the ring's disc ends %.1f px short of the player (the gap is %.0f)" % [tag, between, PackFrame.GAP])
			check(ctr.x - ring_half >= -0.5 and ctr.x + ring_half <= W + 0.5 and ctr.y - ring_r >= 0.0 and ctr.y + ring_r <= H, "%s: the whole ring is on the screen" % tag)
			# every frame of the opening stayed inside the room
			var inside := true
			var worst := 0.0
			for s in samples:
				worst = maxf(worst, maxf(span.x - float(s), float(s) - span.y))
				if float(s) < span.x - 0.01 or float(s) > span.y + 0.01:
					inside = false
			check(inside, "%s: on none of the %d frames of the pan did the camera pass a limit (worst %.2f px past)" % [tag, samples.size(), maxf(worst, 0.0)])
			# …and it only ever moved one way, no wobble
			var dirn: float = signf(c - rest_c)
			var wobble := 0.0
			for i in range(1, samples.size()):
				wobble = maxf(wobble, -(float(samples[i]) - float(samples[i - 1])) * dirn)
			check(wobble < 0.02, "%s: it moved one way only, no wobble (worst step back %.3f px)" % [tag, wobble])
			check(absf(cam.offset.x) < 1e-9, "%s: the pan never touched the camera's `offset` (%.1f)" % [tag, cam.offset.x])
			check(absf(float(plan["shift"])) < 1e-6 or absf(cam.position.x - base) > 1.0, "%s: it moved the camera through its `position` (%.2f from where it began)" % [tag, cam.position.x - base])
			# close
			var rest_samples: Array = []
			p.end_pack(false)
			await _run(100, rest_samples)
			await _settled()
			check(p.pack_phase == "" and not HUD.pack_wheel.is_open, "%s: the pack is shut, the ring is gone" % tag)
			check(cam.position.x == base and not p._pack_cam_live, "%s: the camera's own x is EXACTLY what it was (%.4f vs %.4f) and the pan has let go" % [tag, cam.position.x, base])
			check(absf(cam.get_screen_center_position().x - rest_c) < 0.01 and absf(_screen_x() - rest_sx) < 0.05, "%s: the view is back exactly where it was (%.3f vs %.3f)" % [tag, cam.get_screen_center_position().x, rest_c])
			var inside2 := true
			for s in rest_samples:
				if float(s) < span.x - 0.01 or float(s) > span.y + 0.01:
					inside2 = false
			check(inside2, "%s: nor did it on the way back" % tag)
	await _rest(base)


## The player's OWN frame loop does the pan (everything above steps it by hand, so a missing or mis-named `_process` would slip past it).
func _test_wired() -> void:
	print("[the player's own frame loop does the pan]")
	var base: float = cam.position.x
	await _rest(base)
	p.global_position.x = (float(cam.limit_left) + float(cam.limit_right)) * 0.5
	p.animated_sprite.flip_h = false
	await _frames(4)
	await _settled()
	var rest_c: float = cam.get_screen_center_position().x
	p.set_process(true)
	check(p.begin_pack(), "the pack opens (nothing is stepping the pan but the game itself)")
	await get_tree().create_timer(1.3).timeout
	var plan: Dictionary = p.pack_frame_plan()
	await _settled()
	check(p.pack_phase == "open" and p._pack_cam_live and cam.position.x < base - 40.0, "1.3 s on, the camera has stepped aside by itself (%.1f px)" % (cam.position.x - base))
	check(absf(cam.get_screen_center_position().x - float(plan["cx"])) < 0.6 and HUD.pack_wheel.is_open, "…it has landed where the plan says (%.1f against %.1f) and the ring is up" % [cam.get_screen_center_position().x, float(plan["cx"])])
	p.end_pack(false)
	await get_tree().create_timer(1.6).timeout
	await _settled()
	check(p.pack_phase == "" and cam.position.x == base and not p._pack_cam_live and absf(cam.get_screen_center_position().x - rest_c) < 0.01, "…and 1.6 s after it closed the camera is back exactly where it was (%.4f)" % cam.position.x)
	p.set_process(false)
	await _rest(base)


## A hit slams the pack shut; stand up half way through the kneel; open it again at once: nothing is left stuck.
func _test_slam_and_interrupt() -> void:
	print("[a slam, an early stand, a second open]")
	var base: float = cam.position.x
	await _rest(base)
	p.global_position.x = (float(cam.limit_left) + float(cam.limit_right)) * 0.5
	p.animated_sprite.flip_h = false
	await _frames(4)
	await _settled()
	var rest_c: float = cam.get_screen_center_position().x
	check(p.begin_pack(), "the pack opens")
	await _run(50)
	var moved: float = rest_c - cam.get_screen_center_position().x
	check(moved > 30.0, "the camera has stepped aside (%.0f px)" % moved)
	p.end_pack(true)
	check(p.pack_phase == "", "a slam shuts it at once")
	var s: Array = []
	await _run(100, s)
	await _settled()
	check(cam.position.x == base and not p._pack_cam_live and absf(cam.get_screen_center_position().x - rest_c) < 0.01, "…and the camera comes home all the same (%.4f)" % cam.get_screen_center_position().x)
	# stand early: 0.1 s into the kneel the player lets go; it must turn round without a jump
	check(p.begin_pack(), "the pack opens again")
	var out: Array = []
	await _run(6, out)
	p.end_pack(false)
	await _run(110, out)
	await _settled()
	var jump := 0.0
	for i in range(1, out.size()):
		jump = maxf(jump, absf(float(out[i]) - float(out[i - 1])))
	check(jump < 9.0, "stood up 0.1 s into the kneel the camera turns round with no jump (biggest frame step %.2f px, the spring's own peak is ~6)" % jump)
	check(cam.position.x == base and not p._pack_cam_live, "…and is handed back exactly")
	# open, close, open, close: the base is taken afresh each time, never drifting
	for round in range(3):
		check(p.begin_pack(), "open #%d" % (round + 1))
		await _run(54)
		p.end_pack(false)
		await _run(100)
	check(cam.position.x == base and absf(cam.get_screen_center_position().x - rest_c) < 0.01, "three opens and closes in a row: the camera is still exactly where it began")
	await _rest(base)


## The tutorial's look-at and the hide screen's push-in own `offset`: the pan must neither fight them nor undo them.
func _test_offset_shared() -> void:
	print("[the camera's offset belongs to others]")
	var base: float = cam.position.x
	await _rest(base)
	p.global_position.x = (float(cam.limit_left) + float(cam.limit_right)) * 0.5
	await _frames(4)
	await _settled()
	cam.offset.x = 40.0
	await _settled()
	var rest_sx: float = _screen_x()
	check(p.begin_pack(), "the pack opens with another system holding the camera's offset at 40")
	var plan: Dictionary = p.pack_frame_plan()
	await _run(54)
	await _settled()
	check(absf(cam.offset.x - 40.0) < 1e-9, "the offset is still 40 with the pan live (%.3f)" % cam.offset.x)
	check(absf(_screen_x() - float(plan["sx"])) < 1.0, "the player still lands where the frame wants them (%.1f against %.1f; at rest %.1f)" % [_screen_x(), float(plan["sx"]), rest_sx])
	cam.offset.x = -25.0                                                    # and it changes under the pan (a push-in): the pan goes on from where it is
	await _run(10)
	check(absf(cam.offset.x + 25.0) < 1e-9, "…the other system can move it and the pan does not put it back")
	p.end_pack(false)
	await _run(100)
	check(cam.position.x == base and absf(cam.offset.x + 25.0) < 1e-9, "closed: the camera's x is handed back, the offset is left to the system that owns it (%.1f)" % cam.offset.x)
	cam.offset.x = 0.0
	await _rest(base)


## The room's limits can move under an open pack (a re-fit, a zoom) and move back. The spring's own variable is held inside what the room still allows AT ONCE: left outside it, the engine
## would pin the camera at the limit while the spring unwound out of sight, and the camera would JUMP the moment the room came back.
func _test_refit() -> void:
	print("[the room's limits come in under an open pack, and go back]")
	var base: float = cam.position.x
	await _rest(base)
	var left0: int = cam.limit_left
	p.global_position.x = (float(cam.limit_left) + float(cam.limit_right)) * 0.5
	p.animated_sprite.flip_h = false
	await _frames(4)
	await _settled()
	check(p.begin_pack(), "the pack opens mid-room")
	await _run(54)
	var settled_s: float = p._pack_cam_s
	check(settled_s < -40.0, "the pan has taken the camera aside (%.1f px)" % settled_s)
	# the left limit comes in until only 38 px of pan is left to the camera (it had taken about 76), for three frames, then goes back
	var a: Dictionary = p._pack_frame_inputs(cam)
	var half_view: float = float(a["lo"]) - float(cam.limit_left)
	var cx0: float = PackFrame.centre_for(float(a["target_x"]), float(a["lo"]), float(a["hi"]))
	cam.limit_left = int(ceil(cx0 - 38.0 - half_view))
	var squeezed: Array = []
	await _run(3, squeezed)
	var a2: Dictionary = p._pack_frame_inputs(cam)
	var cx0b: float = PackFrame.centre_for(float(a2["target_x"]), float(a2["lo"]), float(a2["hi"]))
	var span2: Vector2 = PackFrame.centre_range(float(a2["lo"]), float(a2["hi"]))
	var allowed: float = span2.x - cx0b                                         # the most the spring's shift may still be, to the left
	check(allowed > -45.0 and allowed < -30.0, "the squeeze left the camera %.1f px of pan to the left (the test's own set-up, about 38)" % allowed)
	check(p._pack_cam_s >= allowed - 0.01 and p._pack_cam_s <= span2.y - cx0b + 0.01, "the spring's shift (%.2f) was brought inside what the room allows (%.2f) at once, not left outside it" % [p._pack_cam_s, allowed])
	cam.limit_left = left0
	var back: Array = [squeezed.back()]
	await _run(60, back)
	var jump := 0.0
	for i in range(1, back.size()):
		jump = maxf(jump, absf(float(back[i]) - float(back[i - 1])))
	check(jump < 9.0, "the room comes back and the camera glides on to the frame with no jump (biggest frame step %.2f px, the spring's own peak is ~6)" % jump)
	check(absf(p._pack_cam_s - settled_s) < 1.0, "…and is back at the full pan it had before the squeeze (shift %.2f against %.2f)" % [p._pack_cam_s, settled_s])
	p.end_pack(false)
	await _run(100)
	check(cam.position.x == base and not p._pack_cam_live, "closed: handed back exactly")
	cam.limit_left = left0
	await _rest(base)


## A body search's PAIR of rings and a found item sharing the screen keep the old layout (above the head), and the camera does not move for them.
func _test_old_layouts() -> void:
	print("[the layouts that stay as they were]")
	var base: float = cam.position.x
	await _rest(base)
	p.global_position.x = (float(cam.limit_left) + float(cam.limit_right)) * 0.5
	await _frames(4)
	await _settled()
	var rest_c: float = cam.get_screen_center_position().x
	# a body search
	WorldState.player_corpses["pf_body"] = {"floor": 15, "scene": "res://scenes/building_floors.tscn", "apartment_id": "", "x": p.global_position.x, "y": 419.0, "feet": true, "notes": 0, "scrap": 0, "items": []}
	check(HUD.body_ring.begin("pf_body"), "a body search starts (the player kneels)")
	check(HUD.body_ring.wants_pair(), "…two rings are wanted")
	var plan: Dictionary = p.pack_frame_plan()
	check(not bool(plan["ok"]) and p.pack_frame_ring_centre() == Vector2.INF, "…so there is no frame for it: the pair of rings keeps its old place above the player")
	await _run(60)
	await _settled()
	check(cam.position.x == base and not p._pack_cam_live and absf(cam.get_screen_center_position().x - rest_c) < 0.01, "…and the camera never moved (%.4f)" % cam.get_screen_center_position().x)
	var pw = HUD.pack_wheel
	check(pw.is_open and HUD.body_ring.is_open, "both rings are up")
	check(pw.centre.y - ring_r >= 0.0 and pw.centre.y + ring_r <= H and HUD.body_ring.centre.y - ring_r >= 0.0 and HUD.body_ring.centre.y + ring_r <= H, "…and the dark disc of each is whole on the screen, top and bottom (it was cut off by both: the pack's ring %.0f .. %.0f of %.0f)" % [pw.centre.y - ring_r, pw.centre.y + ring_r, H])
	check(HUD.body_ring.centre.x < pw.centre.x and pw.centre.x + ring_half <= W + 1.0 and HUD.body_ring.centre.x - ring_half >= -1.0, "…side by side, on screen (%.0f, %.0f)" % [HUD.body_ring.centre.x, pw.centre.x])
	var feet_y: float = (get_viewport().get_canvas_transform() * p.global_position).y
	check(pw.centre.y < feet_y, "…above the player, as before (ring %.0f, player %.0f)" % [pw.centre.y, feet_y])
	HUD.body_ring.close()
	await _run(5)
	p.end_pack(false)
	await _run(60)
	WorldState.player_corpses.erase("pf_body")
	check(p.pack_phase == "" and not HUD.pack_wheel.is_open, "the body search is over")
	await _rest(base)
	# a found item waiting in its tag with the bag full
	WorldState.is_scavenge_mode = true
	WorldState.current_apartment_id = "test"
	WorldState.inventory.clear()
	for id in ["002", "012", "007", "004", "035"]:
		if WorldState.inventory.size() < WorldState.get_inventory_slots():
			var inst := ItemInstance.new()
			inst.setup(id)
			WorldState.inventory.append(inst)
	HUD.refresh_inventory()
	WorldState.set_anchor_item("test", "a1", "011")
	var loot = load("res://scenes/loot_ui.tscn").instantiate()
	add_child(loot)
	await get_tree().process_frame
	loot.open("011", "a1", "test")
	loot._process(loot.REVEAL_TIME + 0.1)
	loot._take()
	check(loot.visible and loot.can_share_screen(), "a found item waits in its tag (the bag is full)")
	check(p.begin_pack(), "the pack opens beside it")
	var plan2: Dictionary = p.pack_frame_plan()
	check(not bool(plan2["ok"]) and p.pack_frame_ring_centre() == Vector2.INF, "…and there is no frame for that either (its tag stands in the world; a pan would slide it)")
	await _run(54)
	await _settled()
	check(cam.position.x == base and not p._pack_cam_live and absf(cam.get_screen_center_position().x - rest_c) < 0.01, "…the camera never moved")
	check(HUD.pack_wheel.is_open, "…the ring is up in the old place (%.0f, %.0f)" % [HUD.pack_wheel.centre.x, HUD.pack_wheel.centre.y])
	check(HUD.pack_wheel.centre.y - ring_r >= 0.0 and HUD.pack_wheel.centre.y + ring_r <= H, "…with its dark disc whole on the screen, top and bottom (%.0f .. %.0f of %.0f)" % [HUD.pack_wheel.centre.y - ring_r, HUD.pack_wheel.centre.y + ring_r, H])
	# the tag low on the screen and too wide to go round: the ring moves ABOVE it (loot_ui.ring_centre's last resort), and its dark disc must still be whole on the screen (that move alone used to cut it off at the top)
	var tag: Control = loot.panel
	tag.size = Vector2(700.0, 110.0)
	tag.position = Vector2(226.0, 470.0)
	HUD.pack_wheel._show(p)                                 # (the panel puts its tag back on its node every frame, so the wheel is asked in the same frame)
	var cy: float = HUD.pack_wheel.centre.y
	check(cy - ring_r >= 0.0 and cy + ring_r <= H, "a found item's tag low on the screen and too wide to go round: the ring goes above it with its dark disc whole on the screen (%.0f .. %.0f of %.0f)" % [cy - ring_r, cy + ring_r, H])
	check(cy + ring_half <= tag.position.y + 0.5, "…and the ring still stops short of the tag itself (it reaches y %.0f, the tag starts at %.0f)" % [cy + ring_half, tag.position.y])
	p.end_pack(true)
	loot._close(false)                                      # the way the panel lets go of the world (it clears WorldState.loot_open, which would block every later pack)
	loot.queue_free()
	await get_tree().process_frame
	check(not WorldState.loot_open, "(the found item's panel is closed and the world is free again)")
	WorldState.is_scavenge_mode = false
	WorldState.inventory.clear()
	HUD.refresh_inventory()
	await _rest(base)


## No camera (a bare rig, a scene that gave the player none): no frame, no crash, the ring goes where it always went.
func _test_no_camera() -> void:
	print("[no camera]")
	var base: float = cam.position.x
	await _rest(base)
	var parent: Node = cam.get_parent()
	parent.remove_child(cam)
	check(p.begin_pack(), "the pack opens with no camera (%s)" % str(p.pack_blocked_reason()))
	check(p.pack_frame_ring_centre() == Vector2.INF and not bool(p.pack_frame_plan()["ok"]), "no frame is offered")
	await _run(54)
	await _settled()
	check(not p._pack_cam_live and HUD.pack_wheel.is_open, "nothing was driven, nothing crashed, the ring is up")
	p.end_pack(true)
	parent.add_child(cam)
	cam.make_current()
	await _settled()
	check(cam.position.x == base, "the camera came back untouched")
	await _rest(base)
