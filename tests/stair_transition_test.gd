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
#   - the stairwell's bouncing arrow is down for the whole pan; the jump's "press [W] again" bubble is taken down by the jump (HUD.hide_feedback);
#   - THE CEILING ON ARRIVAL (owner round 53m, a marked screenshot: "the head should be cut off and not in front, when moving down then the full correct head comes into view"):
#     on the floor below the head is over the opening's top edge for the landing turn and the first steps - on every frame a pixel of it would draw there, the figure wears a
#     clip armed at exactly that line; the last steps run on a second material with no cut_y, so the contact shadow is back under the boots (GroundShadow hides under any cut_y);
#     the line is the UP opening's own art top.
#   - THE CEILING ON THE CLIMB (round 53n, the owner's yes to mirroring it): going UP, the head is over the OWN floor's opening top for the last step of the flight and the
#     start of the turn - the same rule, the same checks, the line at the start floor's own plane (no pan offset), armed from the first step (it cuts nothing below the line, so
#     he is not taken off the flight early) and carried into the turn's slice, off before he rises through the well; and the sprite's earlier material comes back whichever
#     of the pan's materials it ends on (the saved material is kept once, never one of the pan's own).
#   - THE POST (round 53n, a second marked screenshot: "the leg is clipping the staircase in front too. Remember that player should be coming from behind that staircase and then
#     appearing as they walk left into view"): at the landing turn Joe walks out from behind the stairwell's louvred wall and its newel post; the wall and the post are the art's
#     (z 0) and his figure is drawn over them, so a trailing leg showed ON the wall. Whatever of him is on the wall's side of the post's inner edge is cut - the edge measured off the
#     art (both ends, both scenes) - for the whole turn and the steps after it, and the climb's turn hides him behind it the same way, mirrored; the check lists every frame a drawn pixel
#     (read off the real texture, flip and scale included) would show on the wall's side with no clip there.
#   - THE SHADER IS THE BORDER (round 53n, the owner's third message: "we absolutely need to make a hard border that just cannot have any element of the sprite be visible inside of"): every check
#     above proves the pan SETS the right limit; what the screen shows is what StairPan.SHRED_SHADER does with it - and a mutation that flipped its x rule passed all of them, because a headless
#     run draws nothing. So the shader's text is PINNED (its four discard rules one by one, its wide-open defaults, the world-space mapping, and the whole text by hash, comments and spacing
#     aside). Changing it is changing the border: update the pin on purpose and re-run tools/stair_border_check.sh (the same crossings on REAL rendered frames, every figure pixel measured
#     against the post's edge) in the same commit.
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
	_test_ceiling_line()
	_test_post_edges()
	_test_shred_shader()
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
	# `line` (>= 0) is the ceiling line to watch (world y in the pan's frame: the floor below's opening top going down, the own floor's going up), `base_y` the sprite's scale
	# before the pan - the descent and the ascent set both.
	# `post_x` (not NAN) is the world x of the stair art's newel post, `post_right` which end it is (a right-end stairwell's wall is BEYOND the post, a left-end one's BEFORE it), `post_h` the art's height:
	# the post's side of the pan is watched too (see the sampler).
	return {"frames": 0, "armed": 0, "mismatch": 0, "stuck": 0, "overlay_drawn": 0,
		"line": -1.0, "base_y": 1.0, "exposed": 0, "exposed_open": 0, "early": 0, "ceil_only": 0, "ceil_only_shadowless": 0, "ceiling_wrong": 0,
		"post_x": NAN, "post_right": true, "post_h": 144.0, "over": 0, "over_open": 0, "at_edge": 0, "low_from": NAN, "low": 0, "low_open": 0, "band_wrong": 0, "band_early": 0, "pop": 0.0, "prev_armed": false}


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
	var line: float = st["line"]
	if line < 0.0:
		return
	# The ceiling (round 53m). The head's top is read off the same extent the slice uses (SHRED_TOP at the sprite's scale). Past the opening (the origin under the line), a head
	# pixel over the line would be DRAWN when no cut is hiding it: that is "exposed", and the clip must then be armed at exactly the line.
	var player: Node2D = spr.get_parent()
	var m := spr.material as ShaderMaterial
	var cut = m.get_shader_parameter("cut_y") if m != null else null
	var top = m.get_shader_parameter("shaft_top") if m != null else null
	var dirv = m.get_shader_parameter("clip_dir") if m != null else null     # the slice's side: +1 discards below cut_y (the descent), -1 above it (the ascent's turn)
	var armed: bool = top != null and float(top) > -100000.0                 # (the slice's own default, -999999, is "no ceiling")
	if armed and not is_equal_approx(float(top), line):
		st["ceiling_wrong"] += 1                  # armed, but at some other line: it would cut the body below the opening, or leave the head out
	if m != null and cut == null and top != null:
		st["ceil_only"] += 1
		# (Not the FIRST such frame: the hand-over happens in the tail of a frame, after the shadow's own `_process` ran, so the shadow comes back one frame later - as it always did
		# after `_clear_shred` in this very place.)
		var shadow := player.get_node_or_null("GroundShadow")
		if shadow != null and not shadow.visible and st["ceil_only"] > 1:
			st["ceil_only_shadowless"] += 1
	if armed and player.global_position.y < line:
		st["early"] += 1                      # the ceiling up while the body is already on the far side of the line (the floor above): it would take him off that floor
	var head_top: float = player.global_position.y - StairPan.SHRED_TOP * absf(spr.scale.y) / st["base_y"]
	# Does the slice (if any) leave ANY pixel of the head above the line drawn? The head's pixels over the line run from head_top down to the line. A slice that keeps what is above its
	# cut (+1: the descent's reveal) leaves some while head_top is above the cut; one that keeps what is below it (-1: the ascent's turn, eating the head from the top) leaves some
	# while the cut is still above the line - it takes the crown off only once it has swept past it.
	var slice_draws: bool = true
	if cut != null:
		slice_draws = head_top < float(cut) if (dirv == null or float(dirv) > 0.0) else float(cut) < line
	if player.global_position.y > line and head_top < line - 0.5 and slice_draws:
		st["exposed"] += 1
		if top == null or not is_equal_approx(float(top), line):
			st["exposed_open"] += 1
	_sample_post(spr, ov, st, m, cut, dirv, top)


## The POST (round 53n). The stair art's louvred wall and newel post are drawn at z 0 and the figure over them, so whatever of him is on the wall's side of the post's inner edge would show ON the wall.
## The clip that prevents it is the slice's x limit (shaft_max for a right-end stairwell, shaft_min for a left-end one), armed at exactly that edge while he is inside the stairwell: from the first
## step of a climb to the end of its turn, from the start of a descent's landing turn to the end of the pan. A frame is "over" when - the other clips honoured (the slice's side of its cut, the
## ceiling, the art's own rows) - some pixel of the CURRENT drawn frame (read off its texture, flip and scale included) is on the wall's side; `over_open`: such a frame with no clip at the edge.
## `pop` is the most any frame showed the moment the clip came off (a pixel it had been hiding appearing at once). `band_wrong`: a limit armed at any other x, or on both sides; `band_early`:
## armed while the body is still on the floor above the art; `at_edge`: the frames the limit was armed at exactly the edge (whether or not a pixel was over it); `low_from` (the vault's only): the world y of
## the lintel - `low` counts the frames his boots were below it, `low_open` those of them the limit was NOT at the edge.
func _sample_post(spr, ov, st: Dictionary, m, cut, dirv, top) -> void:
	var edge: float = st["post_x"]
	if is_nan(edge) or not StairPan.panning:
		return                                   # (the frame the pan ended on is the real scene's: Joe at the arrival spot, a different art on the same rows - not this pan's world)
	var right: bool = st["post_right"]
	var line: float = st["line"]
	var player: Node2D = spr.get_parent()
	var lim_max = m.get_shader_parameter("shaft_max") if m != null else null
	var lim_min = m.get_shader_parameter("shaft_min") if m != null else null
	var cut_hi: bool = lim_max != null and float(lim_max) < 100000.0           # (the shader's defaults, +-999999, are "no limit")
	var cut_lo: bool = lim_min != null and float(lim_min) > -100000.0
	var armed: bool = cut_hi or cut_lo
	var at_edge: bool = (cut_hi and is_equal_approx(float(lim_max), edge) and not cut_lo) if right else (cut_lo and is_equal_approx(float(lim_min), edge) and not cut_hi)
	if armed and not at_edge:
		st["band_wrong"] += 1
	if at_edge:
		st["at_edge"] += 1
	# (the vault: from the first frame his boots are below the lintel - `low_from` - he is drawn in the stairwell's mouth, and the limit must be at the edge on every one of them)
	var low_from: float = st["low_from"]
	if not is_nan(low_from) and player.global_position.y + StairPan.VAULT_FEET * absf(spr.scale.y) / float(st["base_y"]) >= low_from:
		st["low"] += 1
		if not at_edge:
			st["low_open"] += 1
	if armed and player.global_position.y < line:
		st["band_early"] += 1
	var lo: float = line
	var hi: float = line + float(st["post_h"])
	if top != null and float(top) > -100000.0:
		lo = maxf(lo, float(top))
	if cut != null:
		if dirv == null or float(dirv) > 0.0:
			hi = minf(hi, float(cut))
		else:
			lo = maxf(lo, float(cut))
	var beyond: float = _beyond_wall(ov, edge, right, lo, hi) if hi > lo else 0.0      # (no visible rows - the slice has taken all of him - nothing shows)
	if beyond > 0.0:
		st["over"] += 1
		if not at_edge:
			st["over_open"] += 1
	if st["prev_armed"] and not armed:
		st["pop"] = maxf(st["pop"], beyond)
	st["prev_armed"] = armed


var _cols_cache: Dictionary = {}


## For the overlay's CURRENT drawn frame: per pixel column of its cell, the first and the last row that hold a pixel (-1 = an empty column), as [tops, bots] (PackedInt32Arrays; cached per frame).
func _cols(ov) -> Array:
	var key := "%d/%s#%d" % [ov.sprite_frames.get_instance_id(), ov.animation, ov.frame]
	if _cols_cache.has(key):
		return _cols_cache[key]
	var img: Image = ov.sprite_frames.get_frame_texture(ov.animation, ov.frame).get_image()
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var data: PackedByteArray = img.get_data()
	var tops := PackedInt32Array()
	var bots := PackedInt32Array()
	tops.resize(w)
	bots.resize(w)
	for x in w:
		tops[x] = -1
		bots[x] = -1
		for y in h:
			if data[(y * w + x) * 4 + 3] > 0:
				if tops[x] < 0:
					tops[x] = y
				bots[x] = y
	var out := [tops, bots]
	_cols_cache[key] = out
	return out


## The world x of a pixel column's centre in the overlay's current frame (the cell is centred on the node; `flip_h` mirrors it about that centre).
func _col_x(ov, c: int, w: int) -> float:
	var half: float = float(w) * 0.5
	var d: float = (float(c) + 0.5 - half) * absf(ov.scale.x)
	return ov.global_position.x + (-d if ov.flip_h else d)


## How far (px) the farthest pixel of the current frame is on the wall's side of `edge` (beyond it for a right-end stairwell, before it for a left-end one), among the pixels within the world rows
## [lo, hi]: 0.0 when none is. Measured at the pixel columns' centres.
func _beyond_wall(ov, edge: float, right: bool, lo: float, hi: float) -> float:
	var cols := _cols(ov)
	var tops: PackedInt32Array = cols[0]
	var bots: PackedInt32Array = cols[1]
	var w: int = tops.size()
	var half: float = float(w) * 0.5
	var sy: float = absf(ov.scale.y)
	var worst := 0.0
	for c in w:
		if tops[c] < 0:
			continue
		var x: float = _col_x(ov, c, w)
		var d: float = (x - edge) if right else (edge - x)
		if d > worst:
			var y0: float = ov.global_position.y + (float(tops[c]) - half) * sy
			var y1: float = ov.global_position.y + (float(bots[c]) + 1.0 - half) * sy
			if y1 > lo and y0 < hi:
				worst = d
	return worst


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


## The ceiling's verdict on a crossing sampled with a `line`. `opening` says whose opening top it is ("the floor below's" going down, "his own floor's" going up), `min_exposed` how long the
## head is over it (a real stretch: the check cannot pass on a head that never was), `steps` which stretch ran on the ceiling-only clip.
func _verdict_ceiling(st: Dictionary, what: String, opening: String = "the floor below's", min_exposed: int = 8, steps: String = "the last steps") -> void:
	check(st["exposed"] >= min_exposed, "%s: the head was over %s opening top for a real stretch (%d frames - the check cannot pass on a head that never was)" % [what, opening, st["exposed"]])
	check(st["exposed_open"] == 0, "%s: ...and on EVERY one of them the ceiling clip was armed at exactly that line (%d frames it was not)" % [what, st["exposed_open"]])
	check(st["ceiling_wrong"] == 0, "%s: ...and on EVERY frame the clip was armed at all it was armed at exactly that line, never another (%d frames it was not)" % [what, st["ceiling_wrong"]])
	check(st["early"] == 0, "%s: ...and it was never up once he was on the far side of the line (%d frames) - that would take him off that floor" % [what, st["early"]])
	check(st["ceil_only"] >= 10, "%s: %s ran on the ceiling-only clip (%d frames)" % [what, steps, st["ceil_only"]])
	check(st["ceil_only_shadowless"] == 0, "%s: ...with the contact shadow under the boots on every one after the first (%d frames without)" % [what, st["ceil_only_shadowless"]])


## The post's verdict on a crossing sampled with a `post_x`. `min_over`: how long a pixel of him would have shown on the wall's side without the clip (a real stretch: the check cannot pass on a
## figure that never was).
func _verdict_post(st: Dictionary, what: String, min_over: int = 6) -> void:
	check(st["over"] >= min_over, "%s: pixels of him would have shown on the wall's side of the post for a real stretch (%d frames - the check cannot pass on a figure that never was)" % [what, st["over"]])
	check(st["over_open"] == 0, "%s: ...and on EVERY one of them the clip was armed at exactly the post's inner edge (%d frames it was not)" % [what, st["over_open"]])
	check(st["band_wrong"] == 0, "%s: ...and the limit was never armed at any other x, nor on both sides (%d frames)" % [what, st["band_wrong"]])
	check(st["band_early"] == 0, "%s: ...nor while he was still on the floor above the art (%d frames)" % [what, st["band_early"]])
	check(st["pop"] <= 1.0, "%s: ...and when it came off nothing it had been hiding showed more than a pixel at once (%.1f px)" % [what, st["pop"]])


## The banister vault's post verdict (round 53n). He drops down the well and lands in front of the floor below's UP stairs, in the same mouth the stairs' landing turn walks out of, so the same limit holds
## wherever he is drawn below the lintel: the crouch on touchdown is the widest thing he does (the rendered border check saw its arm 15 px over the right-hand post), and the idle arm of the fall's last frames
## 2 px. The limit is armed from the START of the fall on purpose - `band_early` (armed while the body is still above the art) is the stairs' rule and not this one: up there only the head over the
## rail is drawn, and being a frame late at the lintel is the leak - so it is not asserted here. `needs_over`: the pose he lands in reaches toward the RIGHT whichever way he faced (measured: the same
## 15 px with him facing either way), so at a left-end stairwell no pixel of it is over the post and the limit is a guard that is never seen to cut - there the verdict asks that it was UP, at exactly the
## edge, for a real stretch instead (`at_edge`), which fails the moment the arming is taken out.
func _verdict_vault_post(st: Dictionary, what: String, needs_over: bool = true, min_over: int = 6) -> void:
	if needs_over:
		check(st["over"] >= min_over, "%s: pixels of him would have shown on the wall's side of the post for a real stretch (%d frames - the check cannot pass on a figure that never was)" % [what, st["over"]])
	check(st["at_edge"] >= 20, "%s: the limit was armed at exactly the post's inner edge for a real stretch of the jump (%d frames)" % [what, st["at_edge"]])
	check(st["low"] >= 20, "%s: his boots were below the lintel, drawn in the stairwell's mouth, for a real stretch (%d frames)" % [what, st["low"]])
	check(st["low_open"] == 0, "%s: ...and on EVERY one of those frames, from the first, the limit was at the edge: the fall and the landing alike (%d frames it was not)" % [what, st["low_open"]])
	check(st["over_open"] == 0, "%s: ...and on EVERY frame a pixel of him was on the wall's side the clip was armed at that edge (%d frames it was not)" % [what, st["over_open"]])
	check(st["band_wrong"] == 0, "%s: ...and the limit was never armed at any other x, nor on both sides (%d frames)" % [what, st["band_wrong"]])
	check(st["pop"] <= 1.0, "%s: ...and it never came off mid-jump (%.1f px showed at once)" % [what, st["pop"]])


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
	# THE CEILING-ONLY CLIP (round 53m): the same shader on a second instance that sets shaft_top and never cut_y - so the contact shadow, which hides under any cut_y, stays.
	var shadow = p.get_node_or_null("GroundShadow")
	check(shadow != null, "the player has its contact shadow")
	if shadow != null:
		shadow.refresh()
		check(shadow.visible, "standing plainly, the shadow is down")
	StairPan._set_shred(spr, 400.0)
	if shadow != null:
		shadow.refresh()
		check(not shadow.visible, "under the stairs' own slice (it carries a cut_y) the shadow is hidden - the reason the ceiling has a material of its own")
	StairPan._to_ceiling_clip(spr, 454.0)
	var cm := spr.material as ShaderMaterial
	check(cm != null and cm != StairPan._shred_mat and cm.shader.code == StairPan.SHRED_SHADER, "_to_ceiling_clip: the SAME shader on a second material instance")
	check(cm != null and is_equal_approx(float(cm.get_shader_parameter("shaft_top")), 454.0) and cm.get_shader_parameter("cut_y") == null,
		"...armed at the line, with no cut_y of its own")
	check(ov.material == cm, "...and the very same instance on the drawn figure, on this frame")
	if shadow != null:
		shadow.refresh()
		check(shadow.visible, "...and the contact shadow is back under the boots")
	StairPan._clear_shred(spr)
	check(spr.material == null and ov.material == null, "_clear_shred takes the ceiling clip off both as well")
	var prior := ShaderMaterial.new()
	spr.material = prior
	ov._process(0.0)
	StairPan._set_shred(spr, 400.0)
	StairPan._to_ceiling_clip(spr, 454.0)
	StairPan._clear_shred(spr)
	check(spr.material == prior and ov.material == prior, "the material the sprite wore before the cut comes back after the ceiling clip too")
	spr.material = null
	ov._process(0.0)
	# THE CLIMB's order of materials (round 53n): the ceiling-only clip first (the flight), then the turn's up-slice carrying the same ceiling, then the climb's own slice with none
	# (he has left the start floor's opening). What the sprite wore before ALL of it comes back at the end - not one of the pan's own materials.
	var prior2 := ShaderMaterial.new()
	spr.material = prior2
	ov._process(0.0)
	StairPan._to_ceiling_clip(spr, 262.0)
	StairPan._set_shred(spr, 246.0, -1.0, Vector2(-999999.0, 999999.0), 262.0)
	var sm := StairPan._shred_mat
	check(spr.material == sm and ov.material == sm and is_equal_approx(float(sm.get_shader_parameter("shaft_top")), 262.0) and is_equal_approx(float(sm.get_shader_parameter("clip_dir")), -1.0),
		"the turn's up-slice (clip_dir -1) carries the ceiling too (shaft_top 262), on both")
	StairPan._set_shred(spr, 198.0, 1.0)
	check(float(sm.get_shader_parameter("shaft_top")) < -100000.0 and is_equal_approx(float(sm.get_shader_parameter("clip_dir")), 1.0),
		"...and the climb's own slice carries no ceiling (it is the start floor's, and he has left it)")
	StairPan._clear_shred(spr)
	check(spr.material == prior2 and ov.material == prior2, "ceiling clip -> slice -> slice -> clear gives back what the sprite wore before ALL of it (never one of the pan's own)")
	# THE POST's x limit (round 53n): `_post_band` picks the side by the end the spawn is on, the ceiling clip carries what it is given, the slice keeps it, the next plain slice drops it - and the
	# ceiling clip, which outlives a pan, never keeps a limit nobody asked for (a stale one would cut the next pan's body).
	var right: Vector2 = StairPan._post_band(StairPan.SPAWN_RIGHT_TOP.x, StairPan.UP_POST_X_RIGHT, StairPan.UP_POST_X_LEFT)
	var left: Vector2 = StairPan._post_band(StairPan.SPAWN_LEFT_TOP.x, StairPan.UP_POST_X_RIGHT, StairPan.UP_POST_X_LEFT)
	check(right.x < -100000.0 and is_equal_approx(right.y, StairPan.UP_POST_X_RIGHT), "_post_band at a right-end spawn: open on the left, cut beyond the post's inner edge (%s)" % str(right))
	check(left.y > 100000.0 and is_equal_approx(left.x, StairPan.UP_POST_X_LEFT), "...at a left-end spawn: cut before the post's inner edge, open on the right (%s)" % str(left))
	check(StairPan._post_band(StairPan.SPAWN_RIGHT_BOTTOM.x, 1.0, 2.0) == Vector2(-999999.0, 1.0) and StairPan._post_band(StairPan.SPAWN_LEFT_BOTTOM.x, 1.0, 2.0) == Vector2(2.0, 999999.0),
		"...the same from the bottom spawns (the descent's), each side taking ITS edge")
	StairPan._to_ceiling_clip(spr, 262.0, right)
	var cm2 := StairPan._ceil_mat
	check(is_equal_approx(float(cm2.get_shader_parameter("shaft_max")), StairPan.UP_POST_X_RIGHT) and float(cm2.get_shader_parameter("shaft_min")) < -100000.0, "the ceiling clip carries the limit it is given")
	StairPan._set_shred(spr, 246.0, -1.0, right, 262.0)
	check(is_equal_approx(float(sm.get_shader_parameter("shaft_max")), StairPan.UP_POST_X_RIGHT), "...the slice too")
	StairPan._set_shred(spr, 198.0, 1.0)
	check(float(sm.get_shader_parameter("shaft_min")) < -100000.0 and float(sm.get_shader_parameter("shaft_max")) > 100000.0, "...and the next plain slice has none")
	StairPan._to_ceiling_clip(spr, 262.0)
	check(float(cm2.get_shader_parameter("shaft_min")) < -100000.0 and float(cm2.get_shader_parameter("shaft_max")) > 100000.0, "...and a ceiling clip asked for with no limit has none, whatever the last pan left on that material")
	StairPan._clear_shred(spr)
	spr.material = null
	ov._process(0.0)
	# A sprite with no overlay (another character) still gets and gives back its cut.
	var plain := AnimatedSprite2D.new()
	add_child(plain)
	StairPan._set_shred(plain, 400.0)
	check(plain.material is ShaderMaterial, "a plain sprite: the slice goes on it as it always did")
	StairPan._clear_shred(plain)
	check(plain.material == null, "...and comes off it")
	StairPan._set_shred(plain, 400.0)
	StairPan._to_ceiling_clip(plain, 454.0)
	check(plain.material is ShaderMaterial and plain.material != StairPan._shred_mat, "a plain sprite takes the ceiling clip too")
	StairPan._clear_shred(plain)
	check(plain.material == null, "...and gives it back")
	plain.free()
	p.free()
	await get_tree().process_frame


func _test_ceiling_line() -> void:
	print("[the ceiling lines are the UP opening's top edge, measured off its art: the floor below's going down (DOWN_OPENING_TOP), his own floor's going up (UP_OPENING_TOP)]")
	# Every floor a pan can start or end on draws its UP opening with the same sprite on the same plane: the corridor floors (LobbyLeft / LobbyRight) and the lobby (LobbyRight).
	for path in ["res://scenes/building_floors.tscn", "res://scenes/lobby.tscn"]:
		var bf = load(path).instantiate()
		for n in ["LobbyLeft", "LobbyRight"]:
			var s := bf.get_node_or_null(n) as Sprite2D
			if s == null:
				check(path.ends_with("lobby.tscn") and n == "LobbyLeft", "%s has no %s (only the lobby has one stairwell, on the right)" % [path.get_file(), n])
				continue
			var top: float = s.position.y - s.texture.get_height() * 0.5
			check(is_equal_approx(top, StairPan.DOWN_OPENING_TOP), "%s %s: the top edge (%.1f) is DOWN_OPENING_TOP (%.1f)" % [path.get_file(), n, top, StairPan.DOWN_OPENING_TOP])
			check(is_equal_approx(top, StairPan.UP_OPENING_TOP), "%s %s: ...and UP_OPENING_TOP (%.1f)" % [path.get_file(), n, StairPan.UP_OPENING_TOP])
		bf.free()
	# In the pan's frame the floor below sits one floor band under this one, so its opening top is 262 + 192 (the line the head is cut on going down).
	var line: float = StairPan.DOWN_OPENING_TOP + StairPan.FLOOR_BAND_H
	check(line > StairPan.FLOOR_BAND_TOP + StairPan.FLOOR_BAND_H, "the line (%.0f) is under the floor-to-floor seam (%.0f): it cuts the wall and slab over the opening, not the opening" % [line, StairPan.FLOOR_BAND_TOP + StairPan.FLOOR_BAND_H])
	# Going up the line is the pan's OWN floor's (no offset), and it sits above the feet line by far more than the bend: the flight under it is never taken off him.
	check(StairPan.UP_OPENING_TOP > StairPan.FLOOR_BAND_TOP and StairPan.UP_OPENING_TOP < 419.0 - StairPan.UP_TURN_HEIGHT,
		"the climb's line (%.0f) is inside its own floor band and above the bend's feet line (%.0f): a step of the flight is never above it" % [StairPan.UP_OPENING_TOP, 419.0 - StairPan.UP_TURN_HEIGHT])


var _edge_right: float = NAN       # the post's inner edge at a right-end stairwell, measured off the art (world x)
var _edge_left: float = NAN        # ...and at a left-end one


## The world x of the newel post's inner edge, measured off the pixels of one stair art: the yellow flight runs right up to the post, so the last yellow column of a right-end art (its mouth is to the
## LEFT of the post) - or the first of a left-end art (to the RIGHT) - is the mouth's edge. Read at three heights of the flight, which must agree; NAN when they do not (or there is no flight).
func _post_edge(s: Sprite2D, right_end: bool) -> float:
	var img: Image = s.texture.get_image()
	var x0: float = s.position.x - float(img.get_width()) * 0.5
	var found: Array = []
	for y in [75, 84, 90]:                                            # (rows of the flight above the alcove's crate, whose lit face is yellow too, further along the row)
		var first := -1
		var last := -1
		for x in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.r8 >= 160 and c.g8 >= 120 and c.b8 <= 80:               # the flight's yellow ramp (the newel's wood and the wall are darker)
				if first < 0:
					first = x
				last = x
		if first < 0:
			return NAN
		found.append(x0 + float(last + 1) if right_end else x0 + float(first))
	return found[0] if is_equal_approx(found[0], found[1]) and is_equal_approx(found[1], found[2]) else NAN


func _test_post_edges() -> void:
	print("[the post's inner edge is measured off the stair art, both ends, both scenes: the four split constants]")
	for path in ["res://scenes/building_floors.tscn", "res://scenes/lobby.tscn"]:
		var bf = load(path).instantiate()
		for n in ["LobbyLeft", "LobbyRight"]:
			var s := bf.get_node_or_null(n) as Sprite2D
			if s == null:
				continue                                                     # (the lobby has one stairwell, on the right: checked above)
			var right_end: bool = n == "LobbyRight"
			check(s.scale == Vector2.ONE and s.centered and not s.flip_h and s.rotation == 0.0, "%s %s: drawn at scale 1, centred, unflipped (the measure below assumes it)" % [path.get_file(), n])
			var e: float = _post_edge(s, right_end)
			check(not is_nan(e), "%s %s: the flight's edge at the post reads the same on three rows (%.1f)" % [path.get_file(), n, e])
			check(is_equal_approx(e, StairPan.DOWN_POST_X_RIGHT if right_end else StairPan.DOWN_POST_X_LEFT),
				"%s %s: the post's inner edge (%.1f) is DOWN_POST_X_%s (%.1f)" % [path.get_file(), n, e, "RIGHT" if right_end else "LEFT", StairPan.DOWN_POST_X_RIGHT if right_end else StairPan.DOWN_POST_X_LEFT])
			check(is_equal_approx(e, StairPan.UP_POST_X_RIGHT if right_end else StairPan.UP_POST_X_LEFT),
				"%s %s: ...and UP_POST_X_%s (%.1f)" % [path.get_file(), n, "RIGHT" if right_end else "LEFT", StairPan.UP_POST_X_RIGHT if right_end else StairPan.UP_POST_X_LEFT])
			if path.ends_with("building_floors.tscn"):
				if right_end:
					_edge_right = e
				else:
					_edge_left = e
		bf.free()
	# The dog-leg's turn runs from BEHIND the wall (the top spawn) into the mouth (the bottom spawn): each end's spawns are either side of its post.
	check(StairPan.SPAWN_RIGHT_TOP.x > StairPan.DOWN_POST_X_RIGHT and StairPan.SPAWN_RIGHT_BOTTOM.x < StairPan.DOWN_POST_X_RIGHT,
		"right end: the top spawn (%.0f) is behind the wall (past %.0f) and the bottom spawn (%.0f) is in the mouth" % [StairPan.SPAWN_RIGHT_TOP.x, StairPan.DOWN_POST_X_RIGHT, StairPan.SPAWN_RIGHT_BOTTOM.x])
	check(StairPan.SPAWN_LEFT_TOP.x < StairPan.DOWN_POST_X_LEFT and StairPan.SPAWN_LEFT_BOTTOM.x > StairPan.DOWN_POST_X_LEFT,
		"left end: the top spawn (%.0f) is behind the wall (before %.0f) and the bottom spawn (%.0f) is in the mouth" % [StairPan.SPAWN_LEFT_TOP.x, StairPan.DOWN_POST_X_LEFT, StairPan.SPAWN_LEFT_BOTTOM.x])


## The shader's text with its comments, blank lines and indentation taken out (so only a change of MEANING moves the hash).
func _shader_core(code: String) -> String:
	var lines: PackedStringArray = []
	for ln in code.split("\n"):
		var t: String = ln
		var c: int = t.find("//")
		if c >= 0:
			t = t.substr(0, c)
		t = t.strip_edges()
		if t != "":
			lines.append(t)
	return "\n".join(lines)


## The md5 of the shader's core text as of round 53n, with the rendered proof (tools/stair_border_check.sh: four crossings CLEAN) beside it. Update it ON PURPOSE with that tool's re-run.
const SHRED_SHADER_CORE_MD5 := "ac2de2a34301f700fe87deb746aa6bf1"


func _test_shred_shader() -> void:
	var code: String = StairPan.SHRED_SHADER
	for rule in [
		"if ((world_y - cut_y) * clip_dir > 0.0) {",                          # the slice: +1 discards below the line (the descent), -1 above it (the climb)
		"if (world_x < shaft_min || world_x > shaft_max) {",                  # THE POST: nothing on the far side of the band's edges
		"if (world_y < shaft_top) {",                                         # the ceiling: nothing above the opening's top
		"if (world_y > gap_top && world_y < gap_bottom) {",                   # the banister vault's hidden band
	]:
		check(code.count(rule) == 1, "the shader has the discard rule `%s`, once" % rule)
	check(code.count("discard;") == 4, "...and exactly four discards (%d)" % code.count("discard;"))
	for dflt in [
		"uniform float cut_y = 999999.0;", "uniform float clip_dir = 1.0;",
		"uniform float shaft_min = -999999.0;", "uniform float shaft_max = 999999.0;", "uniform float shaft_top = -999999.0;",
		"uniform float gap_top = 999999.0;", "uniform float gap_bottom = -999999.0;",
	]:
		check(code.count(dflt) == 1, "...every limit is wide open until a pan asks (`%s`)" % dflt)
	for world in ["vec4 w = MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0);", "world_y = w.y;", "world_x = w.x;"]:
		check(code.count(world) == 1, "...the world position is the node's own matrix times its vertex (`%s`)" % world)
	var core: String = _shader_core(code)
	check(core.md5_text() == SHRED_SHADER_CORE_MD5, "...and the whole text is the one the rendered border check measured (md5 %s, pinned %s) - if you MEANT to change the shader, update the pin and re-run tools/stair_border_check.sh" % [core.md5_text(), SHRED_SHADER_CORE_MD5])
	# the pin must be able to FAIL: the same text with the x rule turned round has another hash
	var flipped: String = core.replace("world_x < shaft_min || world_x > shaft_max", "world_x > shaft_min || world_x < shaft_max")
	check(flipped != core and flipped.md5_text() != SHRED_SHADER_CORE_MD5 and _shader_core(code.replace("// +1 discards BELOW the line", "// a different comment")).md5_text() == SHRED_SHADER_CORE_MD5,
		"...a turned-round x rule moves the hash, a reworded comment does not")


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
	st["line"] = StairPan.DOWN_OPENING_TOP + StairPan.FLOOR_BAND_H
	st["base_y"] = absf(spr.scale.y)
	st["post_x"] = _edge_right                              # floor 15's down stair is at the RIGHT end: he arrives out of floor 14's right-end up stair, whose wall is beyond its post
	st["post_right"] = true
	var probe := ArrowProbe.new()
	probe.stairwell = t
	add_child(probe)
	t._use_stairs()
	check(StairPan.panning and player.is_cutscene, "W at the steps starts the pan and takes the controls")
	await _run_crossing(spr, ov, st)
	_verdict(st, "down the stairs")
	_verdict_ceiling(st, "down the stairs")
	_verdict_post(st, "down the stairs (right end)")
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
		st2["line"] = StairPan.UP_OPENING_TOP                 # his OWN floor's opening: the pan's frame is this floor's, no offset
		st2["base_y"] = absf(spr.scale.y)
		st2["post_x"] = _edge_right                           # floor 14's up stair is at the RIGHT end too
		st2["post_right"] = true
		var probe2 := ArrowProbe.new()
		probe2.stairwell = u
		add_child(probe2)
		u._on_body_entered(player)
		check(u.arrow.visible, "at the up stairs the arrow is up")
		u._use_stairs()
		check(StairPan.panning, "W at the up stairs starts the pan")
		await _run_crossing(spr, ov, st2)
		_verdict(st2, "up the stairs")
		_verdict_ceiling(st2, "up the stairs", "his own floor's", 8, "the flight")
		_verdict_post(st2, "up the stairs (right end)")
		check(probe2.seen >= 10 and probe2.up == 0, "up the stairs: the bouncing arrow was down on every drawn frame of the pan (up on %d of the %d it was looked at)" % [probe2.up, probe2.seen])
		probe2.free()
		check(WorldState.current_floor == 15, "back on floor 15 (%d)" % WorldState.current_floor)
		check(spr.material == null and ov.material == null and not player.is_cutscene, "up the stairs: both clean after the pan and the controls are back")

	# THE LEFT END (round 53n): floor 15's UP stair is at the LEFT end, floor 16's down stair (where that climb arrives) too - the same two crossings, mirrored, the wall BEFORE the post
	var u2 = _live_stair(get_tree().current_scene, "up")
	check(u2 != null and u2.global_position.x < 600.0, "floor 15 has a live up stairwell at the LEFT end (x %s)" % [str(u2.global_position.x) if u2 != null else "none"])
	if u2 != null:
		player.global_position = Vector2(u2.global_position.x, 386.0)
		var st4 := _new_stats()
		st4["line"] = StairPan.UP_OPENING_TOP
		st4["base_y"] = absf(spr.scale.y)
		st4["post_x"] = _edge_left
		st4["post_right"] = false
		u2._on_body_entered(player)
		u2._use_stairs()
		check(StairPan.panning, "W at the left-end up stairs starts the pan")
		await _run_crossing(spr, ov, st4)
		_verdict(st4, "up the stairs (left end)")
		_verdict_ceiling(st4, "up the stairs (left end)", "his own floor's", 8, "the flight")
		_verdict_post(st4, "up the stairs (left end)")
		check(WorldState.current_floor == 16, "on floor 16 (%d)" % WorldState.current_floor)
		check(spr.material == null and ov.material == null and not player.is_cutscene, "up the stairs (left end): both clean after the pan and the controls are back")
		var t2 = _live_stair(get_tree().current_scene, "down")
		check(t2 != null and t2.global_position.x < 600.0, "floor 16 has a live down stairwell at the LEFT end (x %s)" % [str(t2.global_position.x) if t2 != null else "none"])
		if t2 != null:
			player.global_position = Vector2(t2.global_position.x, 386.0)
			var st5 := _new_stats()
			st5["line"] = StairPan.DOWN_OPENING_TOP + StairPan.FLOOR_BAND_H
			st5["base_y"] = absf(spr.scale.y)
			st5["post_x"] = _edge_left
			st5["post_right"] = false
			t2._on_body_entered(player)
			t2._use_stairs()
			check(StairPan.panning, "W at the left-end down stairs starts the pan")
			await _run_crossing(spr, ov, st5)
			_verdict(st5, "down the stairs (left end)")
			_verdict_ceiling(st5, "down the stairs (left end)")
			_verdict_post(st5, "down the stairs (left end)")
			check(WorldState.current_floor == 15, "back on floor 15 (%d)" % WorldState.current_floor)
			check(spr.material == null and ov.material == null and not player.is_cutscene, "down the stairs (left end): both clean after the pan and the controls are back")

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
	st3["line"] = StairPan.DOWN_OPENING_TOP + StairPan.FLOOR_BAND_H          # the floor below's art: he lands in front of floor 14's up stairs
	st3["base_y"] = absf(spr.scale.y)
	st3["post_x"] = _edge_right                                              # floor 15's down stair is at the RIGHT end, so is floor 14's up stair (louvre on the right)
	st3["post_right"] = true
	st3["low_from"] = st3["line"]
	check(t.vault_banister(), "the second press jumps")
	check(not HUD.feedback_pill.visible and HUD.feedback_timer == 0.0, "...and the 'press again' bubble comes down with it (it used to follow the body down the well)")
	await _run_crossing(spr, ov, st3)
	await get_tree().create_timer(StairPan.VAULT_LAND_TIME + 0.1).timeout
	_verdict(st3, "over the banister")
	_verdict_vault_post(st3, "over the banister (right end)")
	check(WorldState.current_floor == 14, "landed on floor 14 (%d)" % WorldState.current_floor)
	check(spr.material == null and ov.material == null and not player.is_cutscene, "over the banister: both clean after the fall and the controls are back")

	# ...AND AT THE LEFT END: floor 14's down stair is at the left end, the jump lands in front of floor 13's left-end up stair (the louvre before the post)
	var t4 = _live_stair(get_tree().current_scene, "down")
	check(t4 != null and t4.banister != null and t4.global_position.x < 600.0, "floor 14: a down stairwell with its banister at the LEFT end")
	if t4 != null and t4.banister != null:
		player.global_position = Vector2(t4.banister_x(), 386.0)
		t4._vault_confirm_time = -100.0
		check(not t4.vault_banister(), "the first press at the left end only warns")
		var st6 := _new_stats()
		st6["line"] = StairPan.DOWN_OPENING_TOP + StairPan.FLOOR_BAND_H
		st6["base_y"] = absf(spr.scale.y)
		st6["post_x"] = _edge_left
		st6["post_right"] = false
		st6["low_from"] = st6["line"]
		check(t4.vault_banister(), "the second press jumps")
		await _run_crossing(spr, ov, st6)
		await get_tree().create_timer(StairPan.VAULT_LAND_TIME + 0.1).timeout
		_verdict(st6, "over the banister (left end)")
		_verdict_vault_post(st6, "over the banister (left end)", false)
		check(WorldState.current_floor == 13, "landed on floor 13 (%d)" % WorldState.current_floor)
		check(spr.material == null and ov.material == null and not player.is_cutscene, "over the banister (left end): both clean after the fall and the controls are back")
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
