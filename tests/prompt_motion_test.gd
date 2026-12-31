extends Node

# THE WALKING PROMPTS DO NOT JUDDER OR FLASH (owner round 52: "in game when walking and prompts are available like hide or search... the text boxes judder and flash almost
# very quickly"). The HUD is an autoload, so at the default priority its `_process` ran BEFORE every owner's: a pill hung over the player's head was placed at where the head was
# a frame ago (8.4 px behind at one 2.5 px step a tick; with the screen drawing faster than the 60 ticks the lag came and went with them) and a pill an owner had just shown was drawn
# for a frame wherever it last stood (the top-left corner, the first time). Measured with a probe walking the real player past a hiding place at 144 fps: the pill's offset from the head
# was 0.0 on 38 frames, -8.44 on 26 and -555.75 on the first; after the fix -0.25 (the whole-pixel rounding) on all of them.
#
# Every check here is made by a node that runs AFTER the HUD (a priority above it), as the screen does: what it sees is what is drawn that frame. Run:
#   godot --headless res://tests/prompt_motion_test.tscn

const SPOT_X := 700.0
var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


## A node with a chosen processing priority that calls `cb` once a frame (`HUD.PROCESS_PRIORITY` is the HUD's own).
class _Tick extends Node:
	var cb: Callable
	func _process(_d: float) -> void:
		if cb.is_valid():
			cb.call()


## An owner of a pill whose anchor MOVES every frame (a survivor's "Talk", the player's own "Hide" hung over their head): it sets the anchor and shows the pill from `_process`, at the default priority.
class _Mover extends Node2D:
	var step: float = 3.0
	var shown: bool = true
	func _process(_d: float) -> void:
		global_position.x += step
		if shown:
			HUD.show_world_prompt(self, "Mover", global_position)
		else:
			HUD.hide_world_prompt(self)


## An owner that shows its pill from a node that runs AFTER the HUD (priority above it).
class _Late extends Node:
	var at := Vector2(600.0, 300.0)
	var on: bool = true
	func _process(_d: float) -> void:
		if on:
			HUD.show_world_prompt(self, "Late", at)


func _ready() -> void:
	print("=== prompt motion test ===")
	check(HUD.process_priority >= HUD.PROCESS_PRIORITY and HUD.PROCESS_PRIORITY > 0, "the HUD processes after every node left at the default priority (%d)" % HUD.process_priority)
	await _test_moving_anchor()
	await _test_unplaced_pill_is_unseen()
	await _test_stacked_pill_whole_pixels()
	await _test_corridor_walk()
	await _test_real_flat()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# --- where a pill should be, from where its anchor is NOW --------------------------------------------------------------------------------------------------------------------------

## The x a pill's left edge should be at for a world anchor, with the camera as it is now (the HUD's own projection, clamped on screen).
func _want_x(anchor_x: float, panel: Panel) -> float:
	var cam: Camera2D = get_viewport().get_camera_2d()
	var sx: float = (anchor_x - cam.get_screen_center_position().x) * cam.zoom.x + HUD.SCREEN_W / 2.0
	return clampf(sx - panel.size.x / 2.0, 6.0, HUD.SCREEN_W - panel.size.x - 6.0)


# --- 1. an anchor that moves every frame ------------------------------------------------------------------------------------------------------------------------------------------

func _test_moving_anchor() -> void:
	print("[A pill whose anchor moves every frame is where the anchor IS, not where it was]")
	var cam := Camera2D.new()
	cam.zoom = Vector2(3.0, 3.0)
	cam.position = Vector2(600, 300)
	add_child(cam)
	cam.make_current()
	var mover := _Mover.new()
	mover.global_position = Vector2(560.0, 300.0)
	add_child(mover)
	var errs: Array = []
	var sampler := _Tick.new()
	sampler.process_priority = HUD.PROCESS_PRIORITY + 1000
	sampler.cb = func() -> void:            # (a lambda copies a local int: the frames are counted in the array)
		var pill: Panel = HUD.world_prompt_panel(mover)
		if pill == null or not pill.visible or pill.modulate.a < 0.5:
			return
		errs.append(absf(pill.position.x - _want_x(mover.global_position.x, pill)))
	add_child(sampler)
	for i in range(12):
		await get_tree().process_frame
	var worst := 0.0
	for e in errs:
		worst = maxf(worst, float(e))
	check(errs.size() >= 8, "the pill is up and drawn on the frames the owner moves it (%d frames)" % errs.size())
	check(worst <= 0.51, "…and on every one of them it hangs on the anchor as it is that frame (worst %.2f px off; a frame's lag at 3 px a step is 9)" % worst)
	sampler.free()
	HUD.hide_world_prompt(mover)
	mover.free()
	cam.free()
	await get_tree().process_frame


# --- 2. a pill shown by a node that runs after the HUD is not drawn unplaced --------------------------------------------------------------------------------------------------

func _test_unplaced_pill_is_unseen() -> void:
	print("[A pill shown after the HUD has placed this frame's is unseen until it has been placed]")
	var cam := Camera2D.new()
	cam.zoom = Vector2(3.0, 3.0)
	cam.position = Vector2(600, 300)
	add_child(cam)
	cam.make_current()
	var late := _Late.new()
	late.process_priority = HUD.PROCESS_PRIORITY + 500
	add_child(late)
	var rows: Array = []
	var sampler := _Tick.new()
	sampler.process_priority = HUD.PROCESS_PRIORITY + 1000
	sampler.cb = func() -> void:
		var pill: Panel = HUD.world_prompt_panel(late)
		if pill != null and pill.visible:
			rows.append([pill.modulate.a, pill.position, pill.size])
	add_child(sampler)
	for i in range(6):
		await get_tree().process_frame
	check(rows.size() >= 4, "(setup) the late owner's pill was up for %d frames" % rows.size())
	if rows.size() >= 3:
		check(float(rows[0][0]) == 0.0, "the frame it is first shown (after the HUD has placed) it is not drawn (alpha %.1f at %s, size %s)" % [float(rows[0][0]), str(rows[0][1]), str(rows[0][2])])
		var placed_ok := true
		for k in range(1, rows.size()):
			if float(rows[k][0]) != 1.0 or (rows[k][1] as Vector2) == Vector2.ZERO:
				placed_ok = false
		check(placed_ok, "…and from the next frame, placed by the HUD, it is drawn (alpha 1, off the corner)")
	late.on = false
	HUD.hide_world_prompt(late)
	# shown, hidden, shown again: every show of a hidden pill starts unseen (it comes back where it last stood, not where it should be)
	late.on = true
	var again: Array = []
	sampler.cb = func() -> void:
		var pill: Panel = HUD.world_prompt_panel(late)
		if pill != null and pill.visible:
			again.append(pill.modulate.a)
	for i in range(3):
		await get_tree().process_frame
	check(again.size() >= 2 and float(again[0]) == 0.0 and float(again[again.size() - 1]) == 1.0, "…each time it is shown again it starts unseen and is drawn from the next frame (%s)" % str(again))
	late.on = false
	HUD.hide_world_prompt(late)
	sampler.free()
	late.free()
	cam.free()
	await get_tree().process_frame


# --- 2b. a pill that steps round a speech bubble sits on whole pixels too ---------------------------------------------------------------------------------------------------------

func _test_stacked_pill_whole_pixels() -> void:
	print("[A pill stepped up round a speech bubble (which stands at a fraction) is on whole pixels]")
	var cam := Camera2D.new()
	cam.zoom = Vector2(3.0, 3.0)
	cam.position = Vector2(600, 300)
	add_child(cam)
	cam.make_current()
	var late := _Late.new()
	late.process_priority = HUD.PROCESS_PRIORITY - 500          # before the HUD, as every ordinary owner
	add_child(late)
	for i in range(3):
		await get_tree().process_frame
	var pill: Panel = HUD.world_prompt_panel(late)
	check(pill != null and pill.visible and pill.modulate.a == 1.0, "(setup) the pill is up and drawn")
	var bubble := Panel.new()
	bubble.add_to_group("speech_bubble")
	bubble.size = Vector2(220.0, 40.0)
	bubble.position = pill.position + Vector2(3.3, 5.7)           # right over the pill, at a fraction
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bubble)
	for i in range(3):
		await get_tree().process_frame
	var r := Rect2(pill.position, pill.size)
	check(not r.intersects(bubble.get_global_rect()), "the pill steps clear of the bubble (pill %s, bubble %s)" % [str(r), str(bubble.get_global_rect())])
	check(pill.position == pill.position.round(), "…and stands on whole pixels (%s)" % str(pill.position))
	late.on = false
	HUD.hide_world_prompt(late)
	bubble.free()
	late.free()
	cam.free()
	await get_tree().process_frame


# --- 3. the real player walking past a hiding place in a corridor --------------------------------------------------------------------------------------------------------------

func _corridor() -> Node:
	WorldState.new_game()
	WorldState.mark_hazard_warned(0, "flat_barricade")      # they have said the barricaded-flat line already: on a seed with one beside the spot, the prompt steps up over that bubble (as it should) and is measured in the wrong place
	WorldState.is_scavenge_mode = false
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = true
	WorldState.dev_survivors = 0
	var quiet := 12
	for step in [0, 2, -2, 4, -4, 6, -6]:
		var f: int = 12 + step
		if f >= 2 and f <= 28 and WorldState.fire_intensity(f) < 0:
			quiet = f
			break
	WorldState.current_floor = quiet
	WorldState.seed_floor_door_states(quiet)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z):
			z.free()
	for s in get_tree().get_nodes_in_group("survivor"):
		if bf.is_ancestor_of(s):
			s.free()
	return bf


## Walk the real player (the held key, as in play) until `until_x` or `max_s` of real time, checking after every frame that each hiding pill is over the player's head AS IT IS THAT FRAME.
## Returns [frames a pill was drawn, frames the player had moved since the last, worst offset in px, whole-pixel failures, frames drawn off its anchor by more than a pixel].
func _walk_and_watch(player: Node, action: String, until_x: float, max_s: float) -> Array:
	var st := {"drawn": 0, "moved": 0, "worst": 0.0, "fractional": 0, "off": 0, "last_x": player.global_position.x}
	var sampler := _Tick.new()
	sampler.process_priority = HUD.PROCESS_PRIORITY + 1000
	sampler.cb = func() -> void:
		var moved: bool = absf(player.global_position.x - float(st["last_x"])) > 0.01
		st["last_x"] = player.global_position.x
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam == null:
			return
		var head: Vector2 = player.drawn_head_top_position()
		for s in get_tree().get_nodes_in_group("stealth_spot"):
			if not is_instance_valid(s) or not s.has_method("prompt_text") or s.prompt_text() == "":
				continue
			var pill: Panel = HUD.world_prompt_panel(s)
			if pill == null or not pill.visible or pill.modulate.a < 0.5:
				continue
			var err: float = absf(pill.position.x - _want_x(head.x, pill))
			st["drawn"] = int(st["drawn"]) + 1
			if moved:
				st["moved"] = int(st["moved"]) + 1
			st["worst"] = maxf(float(st["worst"]), err)
			if err > 1.0:
				st["off"] = int(st["off"]) + 1
			if pill.position != pill.position.round():
				st["fractional"] = int(st["fractional"]) + 1
	add_child(sampler)
	Input.action_press(action)
	var t0 := Time.get_ticks_msec()
	var left := action == "move_left"
	while Time.get_ticks_msec() - t0 < int(max_s * 1000.0) and ((player.global_position.x > until_x) if left else (player.global_position.x < until_x)):
		await get_tree().process_frame
	Input.action_release(action)
	sampler.free()
	return [st["drawn"], st["moved"], st["worst"], st["fractional"], st["off"]]


func _test_corridor_walk() -> void:
	print("[Walking past a wardrobe: its pill stays over the head on every frame]")
	var bf = await _corridor()
	var spot := StealthSpot.new()
	spot.piece_id = "wardrobe_wood"
	spot.noun = "wardrobe"
	spot.verb = "Hide"
	spot.how = "inside"
	spot.noise = 40.0
	spot.half_w = 23.0
	spot.prompt_lift = 70.0
	bf.add_child(spot)
	spot.global_position = Vector2(SPOT_X, 419.0)
	var p = bf.get_node("Player")
	p.global_position = Vector2(SPOT_X - 150.0, 386.0)
	for i in range(20):
		await get_tree().process_frame
	var r: Array = await _walk_and_watch(p, "move_right", SPOT_X + 150.0, 20.0)
	check(int(r[0]) >= 25 and int(r[1]) >= 15, "(setup) the player walked through the reach: the pill was drawn on %d frames, %d of them frames the player had just moved" % [int(r[0]), int(r[1])])
	check(float(r[2]) <= 0.51 and int(r[4]) == 0, "…and on every one it hung over their head as it was THAT frame (worst %.2f px off; one frame behind it would be 8 px or more)" % float(r[2]))
	check(int(r[3]) == 0, "…at whole screen pixels (%d frames at a fraction)" % int(r[3]))
	await _finish(bf)


func _finish(bf: Node) -> void:
	WorldState.god_mode = false
	bf.free()
	await get_tree().process_frame


# --- 4. the same in a real flat ----------------------------------------------------------------------------------------------------------------------------------------------------

func _test_real_flat() -> void:
	print("[…and in a real flat, past a sofa / a bath / a wardrobe]")
	var done := false
	for apt in ["2201", "2502", "1703", "1404", "2003", "1103"]:
		WorldState.dev_seed = 20261020
		WorldState.new_game()
		WorldState.dev_seed = 0
		WorldState.is_first_run = false
		WorldState.is_scavenge_mode = false
		WorldState.tutorial_completed = true
		WorldState.god_mode = true
		WorldState.current_apartment_id = apt
		WorldState.current_floor = int(apt.substr(0, apt.length() - 2))
		WorldState.spawn_source = ""
		var room = load("res://scenes/room.tscn").instantiate()
		add_child(room)
		for i in range(30):
			await get_tree().physics_frame
		for z in get_tree().get_nodes_in_group("zombie"):
			if room.is_ancestor_of(z):
				z.free()
		var player = room.get_node("Player")
		var offered := 0
		for s in get_tree().get_nodes_in_group("stealth_spot"):
			if room.is_ancestor_of(s) and not s.quiet:
				offered += 1
		if offered == 0:
			WorldState.god_mode = false
			room.free()
			await get_tree().process_frame
			continue
		for i in range(20):
			await get_tree().process_frame
		# the flat's front door is at the end the player starts; walk to the far end
		var from_left: bool = player.global_position.x < 450.0
		var r: Array = await _walk_and_watch(player, "move_right" if from_left else "move_left", 760.0 if from_left else 160.0, 30.0)
		check(int(r[0]) >= 10, "(setup) flat %s: a hiding place's pill was drawn on %d frames of the walk (%d of them frames the player had just moved)" % [apt, int(r[0]), int(r[1])])
		check(float(r[2]) <= 0.51 and int(r[4]) == 0 and int(r[3]) == 0, "…and on every one over the head, at whole pixels (worst %.2f px off, %d frames off, %d at a fraction)" % [float(r[2]), int(r[4]), int(r[3])])
		WorldState.god_mode = false
		room.free()
		await get_tree().process_frame
		done = true
		break
	check(done, "(setup) a flat with a hiding place that offers itself to a walker was found")
