extends Node

# THE ENDS OF A FLAT (owner round 52d: "the ends of apartment have a geometry issue... not a strange triangle of different colour on the floor or the end wall moving as the player gets
# closer"). Two faults, one test each:
#   * THE END WALL MOVED: module_walls / room_shell drew each end wall from the LIVE camera, so its face, its foot and the section behind it swung with every step toward the end.
#     Now each end is drawn from a FIXED eye - where the room camera stands when it is pinned at that end - so what the player sees standing at the end is what is drawn whenever it is
#     on screen, and it scrolls with the world like the rest of the flat's art.
#   * THE TRIANGLE: the floor runs on past the module's edge to the wall's foot (the "wedge", painted from <module>_floor_ext.png) and it was lit in full, where the module's own floor
#     (and its wall) wears the corner shade RoomDepth lays there (~46 % dark at the end) - a bright triangle. The wedge and the end wall's face now wear the shade the module keeps at
#     that edge, row by row (RoomDepth.edge_alpha).
# Run:  godot --headless res://tests/flat_end_test.tscn

const MW := preload("res://scripts/module_walls.gd")

const APT := "1501"
var failures: int = 0
var _seed: int = 0        # ONE master seed for both builds: a flat's rooms are dealt from it, and the live flat and its backdrop must be the SAME flat or their eyes legitimately differ (round 52e: two random seeds made this fail now and then)


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	_seed = randi() % 2000000000 + 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
	print("=== flat end test (seed %d) ===" % _seed)
	var live_eyes: Vector2 = await _test_live_flat()
	await _test_backdrop_agrees(live_eyes)
	_test_painted_edges()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


## A new game on this run's one seed (so every flat built here is dealt the same rooms; the seed is printed above, a failure can be replayed with `-- --seed=<it>`).
func _new_game() -> void:
	WorldState.dev_seed = _seed
	WorldState.new_game()
	WorldState.dev_seed = 0


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame


## The flat the apartment window test builds: morning, floor 15, no tutorial layout.
func _live_room() -> Node:
	_new_game()
	WorldState.is_first_run = false
	WorldState.current_run = 1
	WorldState.current_apartment_id = APT
	WorldState.current_floor = 15
	WorldState.spawn_source = ""
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	await _frames(8)
	return room


func _free_room(room: Node) -> void:
	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_live_flat() -> Vector2:
	print("[a live flat: each end wall is drawn from a fixed eye]")
	var room = await _live_room()
	var walls = room.get_node_or_null("ModuleWalls")
	var shell = room.get_node_or_null("RoomShell")
	var p = room.get_node_or_null("Player")
	check(walls != null and shell != null and p != null, "the flat builds its walls, its shell and a player")
	if walls == null or shell == null or p == null:
		await _free_room(room)
		return Vector2.ZERO
	var cam: Camera2D = room.get_node("Player/Camera2D")
	var bs: Array = walls.boundaries
	var b0: Dictionary = bs[0]
	var bn: Dictionary = bs[bs.size() - 1]
	var half_view: float = get_viewport().get_visible_rect().size.x / cam.zoom.x / 2.0

	# --- the eyes are where the camera stands pinned at each end, and the same two numbers reach the walls and the shell
	var want_l: float = float(cam.limit_left) + half_view
	var want_r: float = float(cam.limit_right) - half_view
	check(not is_nan(walls.eye_l) and not is_nan(walls.eye_r), "the walls were told their eyes (%.1f / %.1f)" % [walls.eye_l, walls.eye_r])
	check(absf(walls.end_eye(b0) - want_l) < 0.01 and absf(walls.end_eye(bn) - want_r) < 0.01,
		"each end is drawn from where the camera is pinned at it (eyes %.2f / %.2f, pinned camera %.2f / %.2f)" % [walls.end_eye(b0), walls.end_eye(bn), want_l, want_r])
	check(absf(shell.eye_for(float(b0["x"])) - walls.end_eye(b0)) < 0.001 and absf(shell.eye_for(float(bn["x"])) - walls.end_eye(bn)) < 0.001,
		"the shell's end sections are cut from the same two eyes (%.2f / %.2f vs %.2f / %.2f)" % [shell.eye_for(float(b0["x"])), shell.eye_for(float(bn["x"])), walls.end_eye(b0), walls.end_eye(bn)])
	check(absf(room._room_half_view() - half_view) < 0.01,
		"the half-view a passive backdrop works its eyes from is the live camera's (%.3f vs %.3f)" % [room._room_half_view(), half_view])
	check(not walls.is_processing() and not shell.is_processing(), "nothing is redrawn every frame: nothing about the ends moves")

	# --- nothing the camera does moves them
	var before: Array = [walls.end_eye(b0), walls.end_eye(bn), shell.eye_for(float(b0["x"])), shell.eye_for(float(bn["x"]))]
	var cams: Array = []
	var worst := 0.0
	var stands: Array = [room.wall_foot_left + 30.0, 300.0, 450.0, 600.0, room.wall_foot_right - 30.0]
	for x in stands:
		p.global_position.x = float(x)
		await _frames(40)
		cams.append(cam.get_screen_center_position().x)
		var now: Array = [walls.end_eye(b0), walls.end_eye(bn), shell.eye_for(float(b0["x"])), shell.eye_for(float(bn["x"]))]
		for k in range(4):
			worst = maxf(worst, absf(float(now[k]) - float(before[k])))
	var travelled: float = float(cams.max()) - float(cams.min())
	check(travelled > 100.0, "the camera really travelled (%.0f px over %d stands: %s)" % [travelled, stands.size(), str(cams)])
	check(worst < 0.001, "walking the whole flat does not move an end wall's eye (worst change %.4f px)" % worst)
	# the pinned camera IS the eye (the first and the last stands): the end looks, standing at it, exactly as it is drawn
	check(absf(float(cams[0]) - walls.end_eye(b0)) < 1.0, "standing at the left end the camera is at its eye (%.2f vs %.2f)" % [float(cams[0]), walls.end_eye(b0)])
	check(absf(float(cams[cams.size() - 1]) - walls.end_eye(bn)) < 1.0, "…and at the right end (%.2f vs %.2f)" % [float(cams[cams.size() - 1]), walls.end_eye(bn)])

	# --- the shade the module keeps at its end is worn by the face and by the floor that runs on
	var ends: Array = [["left end", b0["right"], false, b0, walls.end_eye(b0)], ["right end", bn["left"], true, bn, walls.end_eye(bn)]]
	for e in ends:
		await _check_end_wears_the_shade(String(e[0]), e[1], bool(e[2]), e[3], float(e[4]), walls)

	var eyes := Vector2(walls.end_eye(b0), walls.end_eye(bn))
	await _free_room(room)
	return eyes


## How dark the strip of floor against the back wall is at a module's edge, by floor row, read off the picture that lies there: one of its own in a room laid from pieces (DepthSeam), a part of the shadow sheet in a painted
## one (DepthCast; round 59). (This asked for the first kind only, and failed on the buildings that deal a painted room to an end of the flat.)
func _strip_column(mod: Node, right_edge: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for n in ["DepthSeam", "DepthCast"]:
		var s = mod.get_node_or_null(n)
		if s is Sprite2D and s.texture != null:
			var img: Image = s.texture.get_image()
			var cell: Rect2 = s.region_rect if s.region_enabled else Rect2(Vector2.ZERO, img.get_size())
			for k in 44:
				out.append(img.get_pixel(int(cell.position.x) + (int(cell.size.x) - 1 if right_edge else 0), int(cell.position.y) + 100 + k).a)
			break
	return out


## The wedge runs the floor on in the shade the module keeps at its edge, so a painted room's sheet may have nothing at its two edges but that strip: a shadow reaching the edge would stop dead at the wall's foot.
func _test_painted_edges() -> void:
	print("[every painted room: nothing at its edges but the strip]")
	var edges := 0
	var worst := 0.0
	var where := ""
	for f in DirAccess.get_files_at("res://assets/rooms"):
		if not f.ends_with("_cast.png"):
			continue
		var img: Image = load("res://assets/rooms/" + f).get_image()
		for run in 3:
			for cell in int(img.get_width() / 240.0):
				for x in [cell * 240, cell * 240 + 239]:
					edges += 1
					for k in 44:
						var off := absf(img.get_pixel(x, run * RoomDepth.H + 100 + k).a - RoomDepth.seam_at(100 + k))
						if off > worst:
							worst = off
							where = "%s, run %d, x %d, floor row %d" % [f, run + 1, x, k]
	check(edges >= 700 and worst < 0.004, "%d edges of the painted rooms' sheets keep the strip and nothing else (worst off by %.4f%s)" % [edges, worst, "" if worst < 0.004 else ": " + where])


func _check_end_wears_the_shade(label: String, mod: Node, right_edge: bool, b: Dictionary, eye: float, walls) -> void:
	var a: PackedFloat32Array = RoomDepth.edge_alpha(mod, right_edge)
	check(a.size() == RoomDepth.H, "%s: a dark per picture row (%d)" % [label, a.size()])
	check(a.size() == RoomDepth.H and a[120] > 0.25 and a[60] > 0.25,
		"%s: the module is really shaded at its end (floor row 120: %.2f, wall row 60: %.2f)" % [label, a[120] if a.size() > 120 else -1.0, a[60] if a.size() > 60 else -1.0])
	if a.size() != RoomDepth.H:
		return
	# the face: the module's own art at its edge column, in that shade
	var art = mod.get_node_or_null("Art")
	check(art is Sprite2D and art.texture != null, "%s: the module has art to read" % label)
	if not (art is Sprite2D and art.texture != null):
		return
	var img: Image = art.texture.get_image()
	var sx: int = img.get_width() - 4 if right_edge else 3
	var cols: Array = walls._column(mod, right_edge)
	var worst_face := 0.0
	for r in [10, 30, 50, 70, 90]:
		var px: Color = img.get_pixel(sx, r)
		var keep: float = 1.0 - a[r]
		var got: Color = cols[r]
		worst_face = maxf(worst_face, maxf(absf(got.r - px.r * keep), maxf(absf(got.g - px.g * keep), absf(got.b - px.b * keep))))
	check(worst_face < 0.004, "%s: the wall's face is the module's edge column in the shade it keeps there (worst channel off by %.4f)" % [label, worst_face])
	# the floor that runs on: one polygon a row, each in the module's shade at that edge - read straight off the shade sprite, not through edge_alpha
	var polys: Array = MW.wedge_polys(eye, float(b["x"]), mod, right_edge)
	check(polys.size() == 44, "%s: the wedge is 44 floor rows (%d)" % [label, polys.size()])
	var shade_img: Image = mod.get_node("DepthShade").texture.get_image()
	var ex: int = shade_img.get_width() - 1 if right_edge else 0
	var worst_row := 0.0
	var darkest := 1.0
	var strip: PackedFloat32Array = _strip_column(mod, right_edge)     # (the strip of floor against the back wall is darker still)
	var seam_rows := 0
	for k in range(mini(44, polys.size())):
		var m: float = (polys[k]["col"] as Color).r
		darkest = minf(darkest, m)
		var shade_a: float = shade_img.get_pixel(ex, 100 + k).a
		var seam_a: float = strip[k] if k < strip.size() else 0.0
		if seam_a > 0.0:
			seam_rows += 1
		worst_row = maxf(worst_row, absf(m - (1.0 - shade_a) * (1.0 - seam_a)))
	check(seam_rows >= 8, "%s: the floor is darker still in a strip against the back wall (%d rows of it, a %s room)" % [label, seam_rows, "painted" if mod.has_node("DepthCast") else "laid"])
	check(worst_row < 0.004, "%s: every floor row of the wedge keeps what the module's floor keeps at that edge (worst row off by %.4f; %d rows under the seam's strip)" % [label, worst_row, seam_rows])
	check(darkest < 0.7, "%s: …and that is a real shade, not full light (darkest row keeps %.2f)" % [label, darkest])
	# the wedge is the triangle between the module edge and the wall's foot: its outer edge is the foot line the tests and tools use
	if polys.size() == 44:
		var last_pts: PackedVector2Array = polys[43]["pts"]
		var foot: float = walls.floor_boundary_x(b, eye, 368.0)
		check(absf(last_pts[2].x - foot) < 0.01 and absf(last_pts[0].x - float(b["x"])) < 0.001,
			"%s: the wedge runs from the module edge %.1f to the wall's foot %.2f at the front (drawn %.2f)" % [label, float(b["x"]), foot, last_pts[2].x])
		check(polys[0]["pts"][1].x == float(b["x"]), "%s: and has no width at the seam" % label)
		var area := 0.0
		for q in polys:
			var pts: PackedVector2Array = q["pts"]
			area += absf(((pts[1].x - pts[0].x) + (pts[2].x - pts[3].x)) * 0.5)          # a row is 1 px tall: its width is the mean of its two edges
		var tri: float = 0.5 * absf(foot - float(b["x"])) * 44.0
		check(absf(area - tri) < 0.5, "%s: the rows add up to the whole triangle (%.1f of %.1f px²)" % [label, area, tri])


## A flat that is only scenery (the balcony descent's backdrop has no camera) draws its ends from the same eyes the live flat does, so nothing jumps when one replaces the other.
func _test_backdrop_agrees(live_eyes: Vector2) -> void:
	print("[a passive backdrop of the same flat: the same eyes]")
	_new_game()
	var room = load("res://scenes/room.tscn").instantiate()
	room.passive = true
	room.setup_apartment = APT
	room.position = Vector2(0, 648)
	add_child(room)
	await _frames(6)
	var walls = room.get_node_or_null("ModuleWalls")
	var shell = room.get_node_or_null("RoomShell")
	check(walls != null and shell != null and room.get_node_or_null("Player") == null, "the backdrop has walls and a shell and no player")
	if walls != null and shell != null:
		check(not is_nan(walls.eye_l) and not is_nan(walls.eye_r), "its walls were told their eyes (%.1f / %.1f)" % [walls.eye_l, walls.eye_r])
		check(absf(walls.eye_l - live_eyes.x) < 1.5 and absf(walls.eye_r - live_eyes.y) < 1.5,
			"…the live flat's (backdrop %.2f / %.2f, live %.2f / %.2f)" % [walls.eye_l, walls.eye_r, live_eyes.x, live_eyes.y])
		check(not walls.is_processing() and not shell.is_processing(), "…and it is not redrawn every frame either")
	await _free_room(room)
