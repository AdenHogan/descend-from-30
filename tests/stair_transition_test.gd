extends Node

# THE STAIR TRANSITION (owner round 53l: "the player is suddenly now moving in front of the scene again rather than behind as they move down the stairs. I think
# it's essential to get this transition working well and clearly in order to fit a sprite animation in there for traversing stairs").
# The pans cut the body with a WORLD-SPACE slice (StairPan.SHRED_SHADER, the balcony's own) set as `material` on the player's own AnimatedSprite2D - but Joe's drawn
# figure is the HAND-DRAWN OVERLAY (a child sprite), and the template sprite it hides has no pixels on screen, so the slice cut nothing and Joe went down the well
# whole, IN FRONT of the stair art. The overlay now wears whatever the sprite wears (hand_drawn_overlay.gd `mirror_material`, every frame and - the moment a pan
# arms or clears the cut - at once, through PlayerRig.sync_material). Checks, on a Joe whose figure IS the overlay:
#   - the mirror, both ways, per frame and at once; sync_material's edges (no overlay, null, freed);
#   - StairPan._set_shred / _clear_shred put the SAME material instance on both and take it off both, restoring what was there;
#   - REAL crossings (down the stairs, up the stairs, over the banister, down off a balcony): at the top of EVERY frame the cut is armed the overlay wears the
#     very material the sprite does (what the last frame drew was cut), it never keeps a cut the sprite dropped, the cut was armed for a real stretch of the
#     crossing and the overlay was what was drawn, and both are clean after;
#   - the stairwell's bouncing arrow is down for the whole pan; the jump's "press [W] again" bubble is taken down by the jump (HUD.hide_feedback).
# Run: godot --headless res://tests/stair_transition_test.tscn

var failures: int = 0
const SW := preload("res://scripts/stairwell.gd")


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== stair transition test ===")
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.opener_seen = true
	await _test_overlay_mirror()
	await _test_pan_material_helpers()
	await _test_feedback_hide()
	await _test_live_crossings()
	await _test_live_balcony()
	Engine.time_scale = 1.0
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# ----- helpers --------------------------------------------------------------------------------------------------------------------------------------------------

## A Joe whose drawn figure is the hand-drawn overlay (the template sprite it hides carries no pixels on screen).
func _joe() -> Node:
	PlayerRig.use_character_art = false
	PlayerRig.hand_drawn_joe = true
	var p = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	PlayerRig.apply(p, p.get_node("AnimatedSprite2D"), "blond_man")
	return p


func _slice() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = StairPan.SHRED_SHADER
	m.shader = sh
	return m


func _new_stats() -> Dictionary:
	return {"frames": 0, "armed": 0, "mismatch": 0, "stuck": 0, "overlay_drawn": 0}


## What the LAST frame drew, read at the top of the next one (a coroutine woken by `process_frame` runs before that frame's `_process`s, and after the tail - timers, tweens - of the one
## before: so a cut armed from a tween's `finished` and not yet carried by the overlay shows up here exactly as it showed on screen).
func _sample(spr, ov, st: Dictionary) -> void:
	st["frames"] += 1
	if not is_instance_valid(spr) or not is_instance_valid(ov):
		return
	if spr.material is ShaderMaterial:
		st["armed"] += 1
		if ov.material != spr.material:
			st["mismatch"] += 1
		if ov.visible and spr.self_modulate.a < 0.01:
			st["overlay_drawn"] += 1
	elif ov.material != null:
		st["stuck"] += 1


## Looks at a stairwell's arrow AFTER every `_process` of the frame (priority last) - what is drawn - while a stair pan runs. (The arrow's own `_process` hides it each frame; a body entering the
## trigger in the physics step before it would show at the TOP of a frame and never be drawn, so the top-of-frame sampler above is the wrong place for it.)
class ArrowProbe extends Node:
	var stairwell = null
	var seen := 0
	var up := 0

	func _ready() -> void:
		process_priority = 100000

	func _process(_delta: float) -> void:
		if stairwell != null and is_instance_valid(stairwell) and is_instance_valid(stairwell.arrow) and StairPan.panning:
			seen += 1
			if stairwell.arrow.visible:
				up += 1


## Run the game until the crossing is over (a wall-clock bound: a hang is the failure), sampling every frame.
func _run_crossing(spr, ov, st: Dictionary, panning_of = null) -> void:
	if panning_of == null:
		panning_of = StairPan
	var deadline: int = Time.get_ticks_msec() + 120000
	while (panning_of.panning or Transition.busy) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		_sample(spr, ov, st)
	check(not panning_of.panning and not Transition.busy, "the crossing finished (%d frames)" % st["frames"])
	for i in 12:                                    # (the tail of the hand-over: a few plain frames, never a pending coroutine at quit)
		await get_tree().process_frame


func _verdict(st: Dictionary, what: String) -> void:
	check(st["armed"] >= 10, "%s: the cut was armed for a real stretch of the crossing (%d of %d frames)" % [what, st["armed"], st["frames"]])
	check(st["overlay_drawn"] >= 10, "%s: ...and the hand-drawn figure was what was on screen for %d of them (the check cannot pass on a hidden overlay)" % [what, st["overlay_drawn"]])
	check(st["mismatch"] == 0, "%s: on EVERY armed frame the figure wore the very material the sprite did (%d frames it did not)" % [what, st["mismatch"]])
	check(st["stuck"] == 0, "%s: ...and it never kept a cut the sprite had dropped (%d frames)" % [what, st["stuck"]])


func _live_stair(root: Node, dir: String) -> Node:
	# The floor's real stairwell of that direction (a passive build has every trigger switched off, so not by process mode).
	for n in root.get_children():
		if n is Area2D and n.get_script() == SW and n.direction == dir and n.process_mode != Node.PROCESS_MODE_DISABLED:
			return n
	return null


# ----- the mirror -----------------------------------------------------------------------------------------------------------------------------------------------

func _test_overlay_mirror() -> void:
	print("[the overlay wears whatever the player's own sprite wears]")
	var p := _joe()
	var spr: AnimatedSprite2D = p.get_node("AnimatedSprite2D")
	var ov = p.get_node_or_null("HandDrawnOverlay")
	check(ov != null and PlayerRig.overlay_of(spr) == ov and PlayerRig.overlay_of(p) == ov, "Joe has the overlay and PlayerRig.overlay_of finds it from the sprite and from the player")
	if ov == null:
		p.free()
		return
	spr.play("idle")
	ov._process(0.0)
	check(ov.visible and is_equal_approx(spr.self_modulate.a, 0.0), "idling: the overlay is what is drawn and the template sprite is hidden (the case the slice missed)")
	check(spr.material == null and ov.material == null, "no cut: neither wears a material")
	var m := _slice()
	spr.material = m
	check(ov.material != m, "(a material set on the sprite alone does not reach the overlay by itself)")
	ov._process(0.0)
	check(ov.material == m, "one frame later the overlay wears the sprite's material (the very instance)")
	spr.material = null
	ov._process(0.0)
	check(ov.material == null, "...and takes it off again when the sprite drops it")
	# AT ONCE (what a pan calls the moment it arms / clears the cut).
	spr.material = m
	check(PlayerRig.sync_material(spr) and ov.material == m, "PlayerRig.sync_material(sprite): on the overlay with NO frame in between")
	spr.material = null
	check(PlayerRig.sync_material(p) and ov.material == null, "PlayerRig.sync_material(player): off the overlay with NO frame in between")
	# A cut armed while the overlay is hidden still holds when it shows.
	ov.visible = false
	spr.material = m
	ov._process(0.0)
	check(ov.material == m, "armed while the overlay is hidden, it already carries the cut when it shows")
	spr.material = null
	ov._process(0.0)
	# The edges.
	var plain := Node2D.new()
	add_child(plain)
	var pspr := AnimatedSprite2D.new()
	plain.add_child(pspr)
	check(not PlayerRig.sync_material(pspr) and not PlayerRig.sync_material(plain), "no overlay (another character): sync_material is false and harmless")
	check(not PlayerRig.sync_material(null) and PlayerRig.overlay_of(null) == null, "null: false / null")
	plain.free()
	p.free()
	await get_tree().process_frame


func _test_pan_material_helpers() -> void:
	print("[StairPan._set_shred / _clear_shred cut the drawn figure and give it back]")
	var p := _joe()
	var spr: AnimatedSprite2D = p.get_node("AnimatedSprite2D")
	var ov = p.get_node("HandDrawnOverlay")
	spr.play("idle")
	ov._process(0.0)
	StairPan._set_shred(spr, 400.0)
	check(spr.material is ShaderMaterial and spr.material.shader.code.contains("cut_y"), "_set_shred puts the stairs' slice on the sprite")
	check(ov.material == spr.material, "...and the very same instance on the drawn figure, on this frame")
	StairPan._clear_shred(spr)
	check(spr.material == null and ov.material == null, "_clear_shred takes it off both, on this frame")
	# It gives back what was there before (not just null).
	var before := ShaderMaterial.new()
	spr.material = before
	ov._process(0.0)
	StairPan._set_shred(spr, 400.0, -1.0)
	check(ov.material == spr.material and spr.material != before, "an up-slice (clip_dir -1) the same way")
	StairPan._clear_shred(spr)
	check(spr.material == before and ov.material == before, "the material the sprite wore before the cut comes back on both")
	spr.material = null
	ov._process(0.0)
	# A sprite with no overlay (another character) still gets and gives back its cut.
	var plain := AnimatedSprite2D.new()
	add_child(plain)
	StairPan._set_shred(plain, 400.0)
	check(plain.material is ShaderMaterial, "a plain sprite: the slice goes on it as it always did")
	StairPan._clear_shred(plain)
	check(plain.material == null, "...and comes off it")
	plain.free()
	p.free()
	await get_tree().process_frame


func _test_feedback_hide() -> void:
	print("[HUD.hide_feedback: a toast comes down at once]")
	HUD.hide_feedback()
	check(not HUD.feedback_pill.visible, "with nothing showing, hide_feedback is harmless")
	HUD.show_feedback("A long drop down the well - press [W] again to jump.")
	check(HUD.feedback_pill.visible and HUD.feedback_timer > 2.0, "a toast is up (timer %.1f s)" % HUD.feedback_timer)
	HUD.hide_feedback()
	check(not HUD.feedback_pill.visible and HUD.feedback_timer == 0.0, "hide_feedback takes it down at once")
	check(HUD.feedback_tail == null or not HUD.feedback_tail.visible, "...and its tail with it")
	await get_tree().process_frame
	check(not HUD.feedback_pill.visible, "...and it stays down the next frame")
	HUD.show_feedback("A later toast.")
	check(HUD.feedback_pill.visible, "a later toast shows as ever")
	HUD.hide_feedback()


# ----- real crossings -------------------------------------------------------------------------------------------------------------------------------------------

func _test_live_crossings() -> void:
	print("[real crossings with Joe: down the stairs, up the stairs, over the banister]")
	var found := false
	for sd in range(5150, 6150):
		WorldState.master_seed = sd
		var clean := true
		for f in [14, 15, 16]:
			if WorldState.is_stair_blocked(f) or WorldState.fire_intensity(f) > 0 or WorldState.stair_enemy_count(f) != 0:
				clean = false
		if clean:
			found = true
			break
	check(found, "a seed with floors 14-16 free of barricades, fire and stair lurkers (%d)" % WorldState.master_seed)
	WorldState.god_mode = false
	WorldState.joe_opens = true
	WorldState.current_run = 1
	check(WorldState.current_character() == "blond_man", "the run's character is Joe (%s)" % WorldState.current_character())
	WorldState.current_floor = 15
	WorldState.spawn_source = "stair"
	WorldState.stair_spawn_side = WorldState.canonical_stair_arrival_side(15)
	var stub := Node.new()
	get_tree().root.add_child.call_deferred(stub)
	await get_tree().process_frame
	get_tree().current_scene = stub
	get_tree().change_scene_to_file("res://scenes/building_floors.tscn")
	for i in 6:
		await get_tree().process_frame
	var player = get_tree().get_first_node_in_group("player")
	var spr: AnimatedSprite2D = player.get_node("AnimatedSprite2D")
	var ov = player.get_node_or_null("HandDrawnOverlay")
	check(ov != null and spr.material == null and ov.material == null, "floor 15: Joe's figure is the overlay and nothing is cutting him")
	var t = _live_stair(get_tree().current_scene, "down")
	check(t != null and t.arrow != null, "floor 15 has a live down stairwell with its arrow")
	if ov == null or t == null:
		return

	# DOWN THE STAIRS
	player.global_position = Vector2(t.global_position.x, 386.0)
	t._on_body_entered(player)
	check(t.arrow.visible, "at the steps the arrow is up (the check below cannot pass on an arrow that was never shown)")
	var st := _new_stats()
	var probe := ArrowProbe.new()
	probe.stairwell = t
	add_child(probe)
	t._use_stairs()
	check(StairPan.panning and player.is_cutscene, "W at the steps starts the pan and takes the controls")
	await _run_crossing(spr, ov, st)
	_verdict(st, "down the stairs")
	check(probe.seen >= 10 and probe.up == 0, "down the stairs: the bouncing arrow was down on every drawn frame of the pan (up on %d of the %d it was looked at)" % [probe.up, probe.seen])
	probe.free()
	check(WorldState.current_floor == 14, "landed on floor 14 (%d)" % WorldState.current_floor)
	check(get_tree().get_nodes_in_group("player").size() == 1 and get_tree().get_first_node_in_group("player") == player, "the same player, only one")
	check(spr.material == null and ov.material == null and not player.is_cutscene, "down the stairs: both clean after the pan and the controls are back")

	# UP THE STAIRS
	var u = _live_stair(get_tree().current_scene, "up")
	check(u != null, "floor 14 has a live up stairwell")
	if u != null:
		player.global_position = Vector2(u.global_position.x, 386.0)
		var st2 := _new_stats()
		var probe2 := ArrowProbe.new()
		probe2.stairwell = u
		add_child(probe2)
		u._on_body_entered(player)
		check(u.arrow.visible, "at the up stairs the arrow is up")
		u._use_stairs()
		check(StairPan.panning, "W at the up stairs starts the pan")
		await _run_crossing(spr, ov, st2)
		_verdict(st2, "up the stairs")
		check(probe2.seen >= 10 and probe2.up == 0, "up the stairs: the bouncing arrow was down on every drawn frame of the pan (up on %d of the %d it was looked at)" % [probe2.up, probe2.seen])
		probe2.free()
		check(WorldState.current_floor == 15, "back on floor 15 (%d)" % WorldState.current_floor)
		check(spr.material == null and ov.material == null and not player.is_cutscene, "up the stairs: both clean after the pan and the controls are back")

	# OVER THE BANISTER (and the "press again" bubble the jump answers)
	t = _live_stair(get_tree().current_scene, "down")
	check(t != null and t.banister != null, "floor 15 again: a down stairwell with its banister")
	if t == null or t.banister == null:
		return
	player.global_position = Vector2(t.banister_x(), 386.0)
	t._vault_confirm_time = -100.0
	check(not t.vault_banister(), "the first press only warns")
	check(HUD.feedback_pill.visible, "...with a bubble over the head (the check below cannot pass on a bubble that was never shown)")
	var st3 := _new_stats()
	check(t.vault_banister(), "the second press jumps")
	check(not HUD.feedback_pill.visible and HUD.feedback_timer == 0.0, "...and the 'press again' bubble comes down with it (it used to follow the body down the well)")
	await _run_crossing(spr, ov, st3)
	await get_tree().create_timer(StairPan.VAULT_LAND_TIME + 0.1).timeout
	_verdict(st3, "over the banister")
	check(WorldState.current_floor == 14, "landed on floor 14 (%d)" % WorldState.current_floor)
	check(spr.material == null and ov.material == null and not player.is_cutscene, "over the banister: both clean after the fall and the controls are back")
	WorldState.god_mode = true


func _test_live_balcony() -> void:
	print("[a real balcony drop with Joe]")
	WorldState.god_mode = true
	WorldState.joe_opens = true
	WorldState.current_run = 1
	WorldState.current_floor = 23
	WorldState.current_apartment_id = "2301"
	WorldState.spawn_source = "door"
	var stub := Node.new()
	get_tree().root.add_child.call_deferred(stub)
	await get_tree().process_frame
	get_tree().current_scene = stub
	get_tree().change_scene_to_file("res://scenes/room.tscn")
	for i in 8:
		await get_tree().process_frame
	var room = get_tree().current_scene
	var player = get_tree().get_first_node_in_group("player")
	check(room != null and player != null and BalconyPan.can_pan(), "a live room: the balcony pan can run")
	if player == null or not BalconyPan.can_pan():
		return
	var spr: AnimatedSprite2D = player.get_node("AnimatedSprite2D")
	var ov = player.get_node_or_null("HandDrawnOverlay")
	check(ov != null and spr.material == null and ov.material == null, "Joe's figure is the overlay and nothing is cutting him")
	if ov == null:
		return
	player.on_balcony_plane = true
	var st := _new_stats()
	player._do_balcony_descent("2301", 0, true)
	check(BalconyPan.panning, "the drop starts the balcony pan")
	await _run_crossing(spr, ov, st, BalconyPan)
	_verdict(st, "off the balcony")
	check(WorldState.current_floor == 22, "landed a floor down (%d)" % WorldState.current_floor)
