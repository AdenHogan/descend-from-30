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
#   - JOE'S STAIRS CLIPS (round 53o, the owner's yes to "generate Joe's stairs walks"): Pixel Lab drew him going UP a flight in his back view (`stairs_up`) and DOWN one in his front view (`stairs_down`), and the
#     pan scrubs the strip with the BODY, so a foot lands on every step however fast the pan runs: the back view's strip alternates its feet, so a pass is TWO steps; the front view's is ONE foot's step,
#     so a pass a step, and the figure is MIRRORED on every other step (the other foot leads). The pure parts (which clip a beat asks for, the steps a body has done, the fraction it is at per strip length,
#     the snap that keeps a resting body on the foot-down frame, which steps are mirrored), the clips on Joe's overlay (8 frames each, scrubbed, the mapping from a fraction to a frame), the overlay's pose life
#     counted in ENGINE time (a slow frame, a first draw or a hitch must not drop a pose mid-turn: the first capture flashed the plain walk on exactly those), a flight's own tween (every ask is the body's, after
#     the move, none after the flight - a second tween once re-armed the pose after the idle that cleared it - and the facing he came in with is back after it), and on every REAL crossing: the flights by clip (a
#     descent: two of the front view; a climb: two of the back view and, off the red line, the last step down in the front view), an exact fraction on every frame, the drawn frame the one the fraction names, the
#     whole strip reaching the screen, the body at rest on a foot-down frame after every step, the strip never backwards, the facing as the flight says, no other pose, and the pose gone on the first frame after
#     the pan. The vault and the balcony ask for none.
#   - THE LANDING TURNS (round 53o). THE CLIMB'S (the owner: "when on the turn, the sprite should move to either NW or NE rotation then E or W rotation depending on which stairwell. This needs to be a relatively quick
#     animation"): after the back-view flight the walk across the landing is his back three-quarter view (the clips' NE walk, mirrored to NW at the left end) for the first ~30 % of the walk and his side view (the
#     walk's own "e" strip, mirrored to W) for the rest, each scrubbed by the body's x along the walk. THE DESCENT'S is its inverse (the owner: "when going down stairs, I believe we should have the inverse to up, so it
#     needs to be the S rotation, not SE or SW when coming directly down"): both flights are his front view (S), and the walk across the landing comes out from behind the post in his side view (W / E) and ends in his front
#     three-quarter view (SW / SE: the plain walk's own strip) for the last ~30 %, which hands on to the second flight. Pure parts (the progress, the pose and the fraction at a progress, the dials as relations, as
#     shipped, and as the GROUND each stretch covers over its strip's loop), the ask (both ends, outside the walk, freed objects), the wiring (`_play_walk(..., "turn")` / `"turn_down"` ask for the first view at its first
#     frame, facing the walk), and on all four REAL stairs crossings: the stretches in order (never the second view first), no frame of the plain walk between the flight and the turn, each stretch from its first frame,
#     an exact fraction, never backwards, played through its span, the facing the way he walks on every frame (a climb: right at the right-end stairwell, left at the left; a descent the other way about), his x really
#     moving that way, the strips reaching the screen. The vault and the balcony ask for neither.
#   - THE BALCONY JUMP (round 54a, the owner: "That fall animation and drop down, can you implement it into the balcony drop too. We'll fit rope animations in another time"): a JUMP off a balcony by a Joe who has
#     the vault's clips is drawn by them - his back-view step to the railing, the climb over it, the drop behind it, then his landing on the balcony below (the fall onto his backside when the jump's injury is applied,
#     the squat when it is not). The rope, another character, and a Joe without the strips keep the hop and the slide. Pure parts (who is drawn, which landing, where the drop is over, the dials against the strips
#     and the room's own geometry) and seven REAL drops through the real `enter_balcony_plane` / `_do_balcony_descent` - a jump under god mode, a jump that hurts, a hurting jump without the backside strip, one
#     with neither landing strip, one without the climb's strip (the whole old pan), the same under god mode, a rope - each frame by frame: the order of the drawings, an exact fraction on every frame, the frame drawn the one the
#     fraction names, the body still for the climb on its spot, the slice off until the climb is done and armed on every frame of the drop, the drop drawn only above the swap line and the plain idle from it, the
#     landing on the lower balcony's floor line and its time, the injury and its flash on the landing's FIRST frame (none before it, none for a jump that does not hurt, the arrival not flashing him twice), no
#     pose left on him, no stairs clip asked, the end spot and size the same as the old pan's. THE THUD (the owner, asked whether the fall should be heard like the vault's: "A thud yes"): every jump makes the
#     vault's own plank impact - ONE, playing, at the body on the lower balcony's floor line, on the frame of the injury (a drawn landing's first frame, or the old touchdown's) - and a rope makes none.
# Run: godot --headless res://tests/stair_transition_test.tscn   (`-- --only=balcony` runs the balcony drop's checks alone)

var failures: int = 0
const SW := preload("res://scripts/stairwell.gd")
const BalconyGeo := preload("res://scripts/balcony_geo.gd")
const ModuleGeo := preload("res://scripts/module_geo.gd")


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
	if OS.get_cmdline_user_args().has("--only=balcony"):                     # (a dev filter, for checking a change to the balcony drop alone: `godot --headless res://tests/stair_transition_test.tscn -- --only=balcony`; the gate runs it all)
		await _test_balcony_tests()
		_finish()
		return
	await _test_overlay_mirror()
	await _test_pan_material_helpers()
	_test_ceiling_line()
	_test_post_edges()
	_test_shred_shader()
	await _test_feedback_hide()
	_test_stairs_clip_math()
	await _test_vault_math()
	await _test_stairs_clip_wiring()
	await _test_flight_driver()
	await _test_live_crossings()
	await _test_vault_plain([StairPan.VAULT_UP_POSE, StairPan.VAULT_LAND_POSE], "without his drawings: the old crouch, hop and landing")
	await _test_vault_plain([StairPan.VAULT_LAND_POSE], "without his landing's strip: his climb and drop, then the old crouch and squash")
	await _test_vault_plain([StairPan.VAULT_UP_POSE], "without his climb's strip: the old hop, then his landing")
	await _test_vault_plain([], "a fall that does not hurt (god mode): his drawn climb and drop, then the squat")
	await _test_vault_plain([StairPan.VAULT_FALL_POSE], "a fall that hurts, without his backside strip: his climb and drop, then the squat", true)
	await _test_vault_plain([StairPan.VAULT_FALL_POSE, StairPan.VAULT_LAND_POSE], "a fall that hurts, with neither landing strip: his climb and drop, then the old crouch and squash", true)
	await _test_vault_plain([StairPan.VAULT_UP_POSE], "a fall that hurts, without his climb's strip: the old hop, then the backside landing", true)
	await _test_balcony_tests()
	_finish()


func _finish() -> void:
	Engine.time_scale = 1.0
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


## The balcony jump's checks (round 54a): the pure parts, then seven real drops - a jump under god mode, a jump that hurts, a hurting jump without the backside strip, one with neither landing strip, one without the climb's strip
## (the whole old pan, his landing strips not used), the same under god mode (the old pan with nothing to hurt), and a rope.
func _test_balcony_tests() -> void:
	await _test_balcony_math()
	await _test_balcony_jump("a jump that does not hurt (god mode): his drawn step, climb and drop, then the squat", [], false)
	await _test_balcony_jump("a jump that hurts: his drawn step, climb and drop, then the backside landing", [], true)
	await _test_balcony_jump("a jump that hurts, without his backside strip: his step, climb and drop, then the squat", [BalconyPan.JUMP_FALL_POSE], true)
	await _test_balcony_jump("a jump that hurts, with neither landing strip: his step, climb and drop, then the old touchdown", [BalconyPan.JUMP_FALL_POSE, BalconyPan.JUMP_LAND_POSE], true)
	await _test_balcony_jump("a jump that hurts, without his climb's strip: the whole old pan, his landing strips not used", [BalconyPan.JUMP_UP_POSE], true)
	await _test_balcony_jump("a jump with nothing to hurt (god mode), without his climb's strip: the whole old pan, no injury", [BalconyPan.JUMP_UP_POSE], false)
	await _test_balcony_jump("a rope descent: the whole old pan, whatever strips he has", [], false, true)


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
		"post_x": NAN, "post_right": true, "post_h": 144.0, "over": 0, "over_open": 0, "at_edge": 0, "low_from": NAN, "low": 0, "low_open": 0, "band_wrong": 0, "band_early": 0, "pop": 0.0, "prev_armed": false,
		# the stairs clips (round 53o; see `_sample_stairs_pose`)
		"sp_up": 0, "sp_down": 0, "sp_other": 0, "sp_flights": {}, "sp_free": 0, "sp_first_far": 0, "sp_drawn_wrong": 0, "sp_shown": {}, "sp_rest": 0, "sp_rest_wrong": 0, "sp_rest_frame_wrong": 0,
		"sp_last_pose": "", "sp_pose": "", "sp_scrub": -1.0, "sp_y": NAN, "sp_stable": 0, "sp_serial": 0, "sp_exact": 0, "sp_exact_wrong": 0,
		"sp_flip_checked": 0, "sp_flip_wrong": 0,
		# which view each flight showed, in order, and the stairs pose held before the crossing's first flight - the descent's approach (round 53p; see `_sample_stairs_pose`)
		"sp_seq": [], "sp_serial0": int(StairPan.last_flight.get("serial", 0)), "sp_hold": 0, "sp_hold_pose": "", "sp_hold_wrong": 0,
		# the landing turns (round 53o; see `_sample_stairs_pose`). `tn_kind`: "up" the climb's, "down" the descent's, "none" a crossing with no turn (the vault, the balcony). `tn_flip_want`: -1 = not checked, 0 = the figure faces right, 1 = left
		"tn_kind": "none", "tn_first": 0, "tn_second": 0, "tn_stage": 0, "tn_order_wrong": 0, "tn_free": 0, "tn_span_wrong": 0, "tn_back": 0, "tn_flip_want": -1, "tn_flip_wrong": 0, "tn_max_first": 0.0, "tn_max_second": 0.0,
		"tn_first_far": 0, "tn_x0": NAN, "tn_x1": NAN, "tn_gap": 0, "tn_stray": 0, "tn_from": NAN, "tn_to": NAN, "tn_exact": 0, "tn_exact_wrong": 0,
		# the banister vault's drawn poses (round 53q; see `_sample_vault`). `vt_on` arms the sampler, `vt_left` is the side of the stairwell
		"vt_on": false, "vt_left": false, "vt_seq": [], "vt_pose": "", "vt_scrub": -1.0, "vt_step": 0, "vt_step_scrubbed": 0,
		"vt_up": 0, "vt_up_free": 0, "vt_up_back": 0, "vt_up_first": NAN, "vt_up_last": 0.0, "vt_up_y0": NAN, "vt_up_dy": 0.0, "vt_up_bottom": NAN,
		"vt_over": 0, "vt_over_free": 0, "vt_over_back": 0, "vt_over_first": NAN, "vt_over_last": 0.0, "vt_over_late": 0, "vt_over_ungapped": 0, "vt_over_cut": 0,
		"vt_swap_y": NAN, "vt_swap_flip": true, "vt_drawn_wrong": 0, "vt_flip_wrong": 0, "vt_shown": {}, "vt_min_y": INF,
		# ...and his drawn LANDING (round 53r): `vt_land*` its frames, asks, the body's stillness, how long it ran and whether it was mirrored; `vt_squash_any` the frames (in any pose) the old crouch's squash was laid on him (`vt_base_x`: his scale at the start)
		"vt_land": 0, "vt_land_free": 0, "vt_land_back": 0, "vt_land_first": NAN, "vt_land_last": 0.0, "vt_land_y0": NAN, "vt_land_dy": 0.0, "vt_land_time": 0.0, "vt_land_flip": 0, "vt_squash_any": 0, "vt_base_x": NAN, "pose_at_end": "?",
		# ...and (round 53s) the landing's SIDEWAYS motion, whichever of the two landings it is: `vt_x_prev` where the body was before it touched down, `vt_land_base_x` that spot as the landing began, `vt_land_slide_wrong` the frames the
		# body was not exactly where the slide of the fraction asked for puts it (the squat's slide is none), `vt_land_dx_peak` the furthest it got (signed), `vt_land_dx_last` how far from the spot it was on the last frame, `vt_x_end` where the crossing left it
		"vt_x_prev": NAN, "vt_land_base_x": NAN, "vt_land_slide_wrong": 0, "vt_land_dx_peak": 0.0, "vt_land_dx_last": 0.0, "vt_x_end": NAN,
		# the balcony jump's drawn poses (round 54a; see `_sample_balcony`). `bc_on` arms the sampler, `bc_base` is the sprite's scale before he stepped out (the plane's depth scales are fractions of it), `bc_cx` the balcony's
		# centre, `bc_hp0` his health step before the jump
		"bc_on": false, "bc_base": 1.0, "bc_cx": NAN, "bc_hp0": 0, "bc_seq": [], "bc_pose": "", "bc_scrub": -1.0, "bc_shown": {}, "bc_drawn_wrong": 0, "bc_flip_wrong": 0, "bc_min_y": INF,
		"bc_step": 0, "bc_step_scrubbed": 0, "bc_early_armed": 0,
		"bc_up": 0, "bc_up_free": 0, "bc_up_back": 0, "bc_up_first": NAN, "bc_up_last": 0.0, "bc_up_off": 0, "bc_up_scale_wrong": 0, "bc_up_bottom": NAN,
		"bc_over": 0, "bc_over_free": 0, "bc_over_back": 0, "bc_over_first": NAN, "bc_over_last": 0.0, "bc_over_late": 0, "bc_over_unarmed": 0, "bc_over_mismatch": 0, "bc_swap_y": NAN, "bc_swap_flip": true,
		"bc_land": 0, "bc_land_free": 0, "bc_land_back": 0, "bc_land_first": NAN, "bc_land_last": 0.0, "bc_land_time": 0.0, "bc_land_x0": NAN, "bc_land_y0": NAN, "bc_land_dx": 0.0, "bc_land_dy": 0.0, "bc_land_flip": 0,
		"bc_hp_early": 0, "bc_hp_first": -1, "bc_hit_first": false, "bc_hp_last": -1, "bc_arrival": 0,
		# the jump's thud (see `_sample_balcony`): every plank impact seen on the body's scene by instance, and what the first one was like on the frame it appeared
		"bc_thuds": {}, "bc_thud_land": -1, "bc_thud_y": NAN, "bc_thud_gap": NAN, "bc_thud_playing": false, "bc_thud_bus": "", "bc_thud_file": "", "bc_thud_hp": -1,
		"bc_last_pos": Vector2.ZERO, "bc_last_scale": NAN, "bc_last_pose": "?", "bc_last_anim": "", "bc_last_flip": true}


## What the LAST frame drew, read at the top of the next one (a coroutine woken by `process_frame` runs before that frame's `_process`s, and after the tail - timers, tweens - of the one
## before: so a cut armed from a tween's `finished` and not yet carried by the overlay shows up here exactly as it showed on screen).
func _sample(spr, ov, st: Dictionary) -> void:
	st["frames"] += 1
	if not is_instance_valid(spr) or not is_instance_valid(ov):
		return
	_sample_stairs_pose(spr, ov, st)
	_sample_vault(spr, ov, st)
	_sample_balcony(spr, ov, st)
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


## JOE'S STAIRS CLIPS (round 53o). While a flight runs the overlay is asked for `stairs_up` (his back view) or `stairs_down` (his front view) at an exact fraction of the strip, and the fraction is the BODY'S: the back
## view's strip is one pass per TWO steps (it alternates its feet), so it is at its first frame (a foot down) when the body rests after every second step and at its half-way frame after the others; the front view's is
## one pass per step (it is ONE foot's step), so it is at its first frame whenever the body rests - and the figure is mirrored on every other step so the other foot leads. Read at the top of each frame, the
## overlay's `_pose_scrub` is what the last tail of tweens asked for (after the body had moved), and its drawn `frame` is what the overlay's own `_process` drew from the one BEFORE (it runs between the two), so the drawn
## frame is checked against the PREVIOUS sample's fraction. The flight's steps are `StairPan.last_flight` (from, to, count): every expectation is worked out from the body's height and those, so a long frame that swallows a
## whole rest (or a body a hair off a step, which the pan snaps onto it) cannot make the check disagree with the pan.
##   `sp_flights`: name -> flights (a flight starts when the pan's `last_flight` has a new serial, or the clip changes);  `sp_free`: a stairs pose with no exact fraction (it would play on its own clock);
##   `sp_first_far`: a flight whose first fraction is not at the strip's start;  `sp_drawn_wrong`: the overlay was not showing the frame the last fraction names (the turn's poses too);  `sp_shown`: "pose#frame" -> samples
##   (the whole strip must reach the screen);  `sp_exact` / `sp_exact_wrong`: frames more than a third of a pixel from any step - the fraction must be the cycle of the body's height, so a strip played on a clock, or
##   asked for before the body moved, or run backwards, fails;  `sp_rest`: samples with the body at rest ON a step (the same height two samples running) - `sp_rest_wrong`: the fraction there was not the resting one (the
##   back view: 0.5 after an odd step, 0 after an even one; the front view: 0 after every step), `sp_rest_frame_wrong`: the frame drawn after two such samples was not the one that fraction names;
##   `sp_flip_checked` / `sp_flip_wrong`: the sprite's flip on a flight (the back view is never mirrored; the front view's every other step is, the step in hand's index odd);  `sp_other`: any other pose asked for;
##   `sp_last_pose`: the pose at the last sample, the first frame after the pan - it must be gone (a pose asked for after the walk / idle that cleared it would hold Joe in the clip for a moment on the new floor).
## THE LANDING TURNS (the climb's, owner: "N ... then NW or NE ... then E or W"; the descent's, its inverse: "E or W ... then SE or SW ... then S"): the walk across the landing asks for two drawings in turn, each scrubbed from its first
## frame - the climb's his back three-quarter view, then his side view (`tn_kind` "up"); the descent's his side view, then his front three-quarter view ("down"; see `_turn_poses`). `tn_first` / `tn_second`: frames of each;
## `tn_stage`: 0 before the turn, 1 in the first view, 2 in the second - `tn_order_wrong`: the second before the first, or the first after the second; `tn_free`: an ask with no exact fraction; `tn_span_wrong`: a fraction past the
## stretch's span; `tn_back`: a fraction that fell within a stretch; `tn_flip_wrong`: the sprite faced the wrong way (`tn_flip_want`); `tn_max_first` / `tn_max_second`: the furthest each stretch got (it must reach its span: the walk is
## carried all the way to its end); `tn_first_far`: a stretch that did not begin at its strip's first frame; `tn_gap`: the turn's first frame came after a frame that drew NO stairs pose - a frame of the plain walk between the flight and
## the turn (the first capture flashed exactly that); `tn_stray`: a drawing of the turn's family that this crossing does not expect (the descent's front three-quarter view in a climb, any of them in a vault);
## `tn_from` / `tn_to` (when set): the x the walk starts and ends at - then on EVERY turn frame the pose and the fraction must be the ones the body's x along that walk names (`tn_exact` / `tn_exact_wrong`): the strip follows the body,
## never the clock, never a frame behind it (an ask made before the move), never the other turn's drawings.
func _sample_stairs_pose(spr, ov, st: Dictionary) -> void:
	var player: Node2D = spr.get_parent()
	var y: float = player.global_position.y
	var pose: String = String(ov.pose)
	var scrub: float = ov._pose_scrub
	var is_stairs: bool = pose == StairPan.STAIRS_BACK_POSE or pose == StairPan.STAIRS_FRONT_POSE
	var tp: Array = _turn_poses(String(st["tn_kind"]))
	var is_turn: bool = pose != "" and (pose == String(tp[0]) or pose == String(tp[1]))
	var tracked: bool = is_stairs or is_turn
	var pp: String = st["sp_pose"]
	var ps: float = st["sp_scrub"]
	var n: int = 0
	# what the overlay drew in the frame that just ended: the pose the last sample saw, at the fraction it saw
	if pp != "" and ps >= 0.0 and ps < 1.0 and ov.sprite_frames != null and ov.sprite_frames.has_animation(pp):
		n = ov.sprite_frames.get_frame_count(pp)
		var want: int = clampi(int(floor(ps * float(n))), 0, n - 1)
		if String(ov.animation) != pp or int(ov.frame) != want:
			st["sp_drawn_wrong"] += 1
		else:
			var shown: Dictionary = st["sp_shown"]
			var key := "%s#%d" % [pp, want]
			shown[key] = int(shown.get(key, 0)) + 1
	var y1: float = st["sp_y"]
	if is_stairs:
		var front: bool = pose == StairPan.STAIRS_FRONT_POSE
		var fl: Dictionary = StairPan.last_flight
		var serial: int = int(fl.get("serial", 0))
		# (round 53p) a stairs pose asked before this crossing's FIRST flight (`sp_serial0` is the pan's last serial when the crossing was set up): the descent's approach, which holds his back view at its strip's first
		# frame while he walks into the stairwell. It is not a flight (no steps, no record) and is counted apart: `sp_hold` frames, the pose it showed, and `sp_hold_wrong` - frames not at the strip's first frame.
		var held: bool = serial == int(st["sp_serial0"])
		if held:
			st["sp_hold"] += 1
			st["sp_hold_pose"] = pose
			if scrub != 0.0:
				st["sp_hold_wrong"] += 1
		elif front:
			st["sp_down"] += 1
		else:
			st["sp_up"] += 1
		if scrub < 0.0 or scrub >= 1.0:
			st["sp_free"] += 1
		if held:
			pass
		elif serial != int(st["sp_serial"]) or pp != pose or is_nan(y1):              # a new flight: the pan has set its steps going (or the clip changed under us - a flicker is a second flight, and a fault)
			var flights: Dictionary = st["sp_flights"]
			flights[pose] = int(flights.get(pose, 0)) + 1
			st["sp_seq"].append(pose)                                                   # (which view each flight showed, in the order the crossing had them)
			st["sp_serial"] = serial
			st["sp_stable"] = 0
			if scrub > 0.15:
				st["sp_first_far"] += 1                                             # (a flight whose first ask came a frame or two into its first move is still at the strip's start)
		else:
			# Everything below is read off the flight's own steps (`StairPan.last_flight`) and the body's height NOW, never off a count of the rests the sampler happened to see: a long frame can swallow
			# a whole rest, and the pan snaps a body within 0.01 of a step onto it, so frames within a third of a pixel of a step are not judged (but a body AT rest, two samples running, is).
			var from_y: float = fl["from_y"]
			var to_y: float = fl["to_y"]
			var dy: float = (to_y - from_y) / float(maxi(int(fl["steps"]), 1))
			var done: float = (y - from_y) / dy if absf(dy) > 0.001 else 0.0                # the steps taken, real-valued, never snapped
			var near_px: float = absf(done - roundf(done)) * absf(dy)                      # how far, in pixels, the body is from the nearest step's level
			var cyc: float = 1.0 if front else 2.0                                          # steps per pass of the strip (written out here, not read from the pan: the pins in `_test_stairs_clip_math` hold the constants to these numbers)
			if absf(y - y1) < 0.001:
				st["sp_stable"] += 1
			else:
				st["sp_stable"] = 0
			var at_rest: bool = st["sp_stable"] >= 1 and near_px < 0.02
			if near_px > 0.3:
				st["sp_exact"] += 1
				if absf(scrub - fposmod(done / cyc, 1.0)) > 0.0005:
					st["sp_exact_wrong"] += 1                                                # the fraction is the body's height's, not a clock's: the ask came AFTER the move
			if at_rest:
				# the rest: the strip is on a foot-down frame - the back view's pass is TWO steps (0 after an even step, one half after an odd one), the front view's ONE (0 after each)
				var rest: float = fposmod(roundf(done) / cyc, 1.0)
				st["sp_rest"] += 1
				if absf(scrub - rest) > 0.001:
					st["sp_rest_wrong"] += 1
				if st["sp_stable"] >= 2 and n > 0 and int(ov.frame) != int(floor(rest * float(n))):
					st["sp_rest_frame_wrong"] += 1
			# the flip: the back view is never mirrored; the front view is on every other step - the step IN HAND (a body resting at the end of step k is still on step k - 1), counted from 0, odd
			var flip_known := true
			var want_flip := false
			if front and StairPan.STAIRS_FRONT_MIRROR:
				if at_rest:
					want_flip = maxi(int(roundf(done)) - 1, 0) % 2 == 1
				elif near_px > 0.3:
					want_flip = int(floor(done)) % 2 == 1
				else:
					flip_known = false
			if flip_known:
				st["sp_flip_checked"] += 1
				if bool(spr.flip_h) != want_flip:
					st["sp_flip_wrong"] += 1
	elif is_turn:
		var first: bool = pose == String(tp[0])
		st["tn_first" if first else "tn_second"] += 1
		if scrub < 0.0 or scrub >= 1.0:
			st["tn_free"] += 1
		var stage: int = st["tn_stage"]
		var span: float = float(tp[2]) if first else float(tp[3])
		if scrub > span + 0.0001:
			st["tn_span_wrong"] += 1
		if first:
			if stage == 2:
				st["tn_order_wrong"] += 1                            # back to the first view after the second
			else:
				st["tn_stage"] = 1
		else:
			if stage == 0:
				st["tn_order_wrong"] += 1                            # the turn began in its second view
			st["tn_stage"] = 2
		if pp != pose:                                               # a stretch begins: at its strip's first frame
			if scrub > 0.15:
				st["tn_first_far"] += 1
			if stage == 0:                                           # ...the turn's very first frame: the frame before it drew a flight's pose, never the plain walk (that is a one-frame flash of the wrong drawing)
				var before: String = st["sp_last_pose"]
				if before != StairPan.STAIRS_BACK_POSE and before != StairPan.STAIRS_FRONT_POSE:
					st["tn_gap"] += 1
		elif ps >= 0.0 and scrub < ps - 0.0001:
			st["tn_back"] += 1
		if is_nan(st["tn_x0"]) and first:
			st["tn_x0"] = player.global_position.x
		st["tn_max_first" if first else "tn_max_second"] = maxf(float(st["tn_max_first" if first else "tn_max_second"]), scrub)
		st["tn_x1"] = player.global_position.x
		var want_left: int = st["tn_flip_want"]
		if want_left >= 0 and bool(spr.flip_h) != (want_left == 1):
			st["tn_flip_wrong"] += 1
		var walk_from: float = st["tn_from"]
		var walk_to: float = st["tn_to"]
		if not is_nan(walk_from) and not is_nan(walk_to):
			var at: float = StairPan.turn_progress(player.global_position.x, walk_from, walk_to)
			var down_turn: bool = String(st["tn_kind"]) == "down"
			var want_pose: String = StairPan.down_turn_pose(at) if down_turn else StairPan.turn_pose(at)
			var want_scrub: float = StairPan.down_turn_scrub(at) if down_turn else StairPan.turn_scrub(at)
			st["tn_exact"] += 1
			if pose != want_pose or absf(scrub - want_scrub) > 0.0005:
				st["tn_exact_wrong"] += 1
	elif pose != "":
		st["sp_other"] += 1
		if pose == StairPan.UP_TURN_DIAG_POSE or pose == StairPan.UP_TURN_SIDE_POSE or pose == StairPan.DOWN_TURN_DIAG_POSE:
			st["tn_stray"] += 1
	st["sp_last_pose"] = pose
	st["sp_pose"] = pose if tracked else ""
	st["sp_scrub"] = scrub if tracked else -1.0
	st["sp_y"] = y


## The two drawings of a landing turn, in the order they are shown, and the span of each strip its stretch plays through: [first pose, second pose, first span, second span]. The climb's: his back three-quarter view, then
## his side view. The descent's: his side view, then his front three-quarter view. "none" (the vault, the balcony): no turn - empty names, which nothing matches.
func _turn_poses(kind: String) -> Array:
	if kind == "up":
		return [StairPan.UP_TURN_DIAG_POSE, StairPan.UP_TURN_SIDE_POSE, StairPan.UP_TURN_DIAG_SPAN, StairPan.UP_TURN_SIDE_SPAN]
	if kind == "down":
		return [StairPan.DOWN_TURN_SIDE_POSE, StairPan.DOWN_TURN_DIAG_POSE, StairPan.DOWN_TURN_SIDE_SPAN, StairPan.DOWN_TURN_DIAG_SPAN]
	return ["", "", 0.0, 0.0]


## The banister vault's DRAWN poses (round 53q), read at the top of each frame of a crossing (`vt_on` arms it; what the last frame drew - see `_sample`). It keeps the ORDER of the poses (`vt_seq`: every change, the plain idle as ""),
## and for the vault's three: the climb and the drop were asked for with an exact fraction on every frame (the step's walk is the one on its own clock), never backwards; the overlay drew the frame the fraction named; the BODY stayed on
## its feet line for the climb (the strip's cells carry its rise - counted twice he would end above the rail: `vt_up_dy`, `vt_min_y`); the climb ended with the whole of him above the rail's top line (`vt_up_bottom`); the drop was drawn
## only while the body was above `StairPan.vault_swap_y()` (`vt_over_late`), with the hidden band armed (`vt_over_ungapped`) and the post's x limit NOT (`vt_over_cut`: the floor he leaves has no wall to be behind), and was gone - the
## plain idle, unmirrored - on the first frame at or below that line (`vt_swap_y`, `vt_swap_flip`); and he faced the way the stairwell is on (`vt_left`) on every frame of the three (`vt_flip_wrong`). `vt_min_y`: the highest the body got.
func _sample_vault(spr, ov, st: Dictionary) -> void:
	if not st["vt_on"] or not StairPan.panning:
		return
	var player: Node2D = spr.get_parent()
	var y: float = player.global_position.y
	var x: float = player.global_position.x
	st["vt_min_y"] = minf(st["vt_min_y"], y)
	var pose: String = String(ov.pose)
	var landing: bool = pose == StairPan.VAULT_LAND_POSE or pose == StairPan.VAULT_FALL_POSE
	var scrub: float = ov._pose_scrub
	var prev: String = st["vt_pose"]
	var prev_scrub: float = st["vt_scrub"]
	var mine: bool = pose == StairPan.VAULT_STEP_POSE or pose == StairPan.VAULT_UP_POSE or pose == StairPan.VAULT_OVER_POSE
	if is_nan(st["vt_base_x"]):
		st["vt_base_x"] = absf(spr.scale.x)
	elif absf(spr.scale.x) > st["vt_base_x"] * 1.05:                         # (the fall's depth scale only ever shrinks him: wider than he started is the old landing's squash, 1.12)
		st["vt_squash_any"] += 1
	# what the overlay drew in the frame that just ended: the pose the last sample saw, at the fraction it saw
	if (prev == StairPan.VAULT_UP_POSE or prev == StairPan.VAULT_OVER_POSE or prev == StairPan.VAULT_LAND_POSE or prev == StairPan.VAULT_FALL_POSE) and prev_scrub >= 0.0 and ov.sprite_frames != null and ov.sprite_frames.has_animation(prev):
		var n: int = ov.sprite_frames.get_frame_count(prev)
		if String(ov.animation) != prev or int(ov.frame) != clampi(int(floor(prev_scrub * float(n))), 0, n - 1):
			st["vt_drawn_wrong"] += 1
		else:
			st["vt_shown"]["%s#%d" % [prev, int(ov.frame)]] = true
			if prev == StairPan.VAULT_UP_POSE and int(ov.frame) == n - 1:
				st["vt_up_bottom"] = _lowest_y(ov)
	if pose != prev:
		st["vt_seq"].append(pose)
	if mine and bool(spr.flip_h) != bool(st["vt_left"]):
		st["vt_flip_wrong"] += 1
	if pose == StairPan.VAULT_STEP_POSE:
		st["vt_step"] += 1
		if scrub >= 0.0:
			st["vt_step_scrubbed"] += 1
	elif pose == StairPan.VAULT_UP_POSE:
		st["vt_up"] += 1
		if scrub < 0.0:
			st["vt_up_free"] += 1
		else:
			if pose == prev and scrub < prev_scrub - 0.0001:
				st["vt_up_back"] += 1
			if is_nan(st["vt_up_first"]):
				st["vt_up_first"] = scrub
			st["vt_up_last"] = maxf(st["vt_up_last"], scrub)
		if is_nan(st["vt_up_y0"]):
			st["vt_up_y0"] = y
		st["vt_up_dy"] = maxf(st["vt_up_dy"], absf(y - st["vt_up_y0"]))
	elif pose == StairPan.VAULT_OVER_POSE:
		st["vt_over"] += 1
		if scrub < 0.0:
			st["vt_over_free"] += 1
		else:
			if pose == prev and scrub < prev_scrub - 0.0001:
				st["vt_over_back"] += 1
			if is_nan(st["vt_over_first"]):
				st["vt_over_first"] = scrub
			st["vt_over_last"] = maxf(st["vt_over_last"], scrub)
		if y >= StairPan.vault_swap_y():
			st["vt_over_late"] += 1
		var m := spr.material as ShaderMaterial
		var gap_top = m.get_shader_parameter("gap_top") if m != null else null
		if gap_top == null or not is_equal_approx(float(gap_top), StairPan.VAULT_RAIL_TOP):
			st["vt_over_ungapped"] += 1
		var lim_max = m.get_shader_parameter("shaft_max") if m != null else null
		var lim_min = m.get_shader_parameter("shaft_min") if m != null else null
		if (lim_max != null and float(lim_max) < 100000.0) or (lim_min != null and float(lim_min) > -100000.0):
			st["vt_over_cut"] += 1
	elif landing:
		st["vt_land"] += 1
		st["vt_land_time"] += get_process_delta_time()
		if scrub < 0.0:
			st["vt_land_free"] += 1
		else:
			if pose == prev and scrub < prev_scrub - 0.0001:
				st["vt_land_back"] += 1
			if is_nan(st["vt_land_first"]):
				st["vt_land_first"] = scrub
			st["vt_land_last"] = maxf(st["vt_land_last"], scrub)
		if is_nan(st["vt_land_y0"]):
			st["vt_land_y0"] = y
		st["vt_land_dy"] = maxf(st["vt_land_dy"], absf(y - st["vt_land_y0"]))
		if bool(spr.flip_h):
			st["vt_land_flip"] += 1
		# sideways: the backside landing carries the body away from the post by `vault_fall_slide` of the fraction asked for (the same call and the same fraction as the pose's), the squat does not move it at all
		if is_nan(st["vt_land_base_x"]):
			st["vt_land_base_x"] = st["vt_x_prev"] if not is_nan(st["vt_x_prev"]) else x
		var away: float = 1.0 if st["vt_left"] else -1.0
		var want_dx: float = away * StairPan.VAULT_FALL_SLIDE * StairPan.vault_fall_slide(scrub) if (pose == StairPan.VAULT_FALL_POSE and scrub >= 0.0) else 0.0
		var dx: float = x - st["vt_land_base_x"]
		if absf(dx - want_dx) > 0.05:
			st["vt_land_slide_wrong"] += 1
		if absf(dx) > absf(st["vt_land_dx_peak"]):
			st["vt_land_dx_peak"] = dx
		st["vt_land_dx_last"] = dx
	elif prev == StairPan.VAULT_OVER_POSE and is_nan(st["vt_swap_y"]):
		st["vt_swap_y"] = y
		st["vt_swap_flip"] = bool(spr.flip_h)
	if not landing:
		st["vt_x_prev"] = x
	st["vt_pose"] = pose
	st["vt_scrub"] = scrub


## The balcony jump's DRAWN poses (round 54a), read at the top of each frame of the pan (`bc_on` arms it; what the last frame drew - see `_sample`). It keeps the ORDER of the poses (`bc_seq`: every change, the plain idle as ""),
## and for the climb, the drop and the landing: every ask an exact fraction, never backwards, the frame the overlay drew the one the fraction named (`bc_drawn_wrong`, `bc_shown`: the strips reach the screen). The CLIMB is on the
## body's own spot (`bc_up_off`: frames not exactly at the climb's feet line and the balcony's centre; `bc_up_scale_wrong`: not at the climb's size) with the slice still OFF for the step and the climb (`bc_early_armed`) and ends with
## the whole of him above the railing's top line (`bc_up_bottom`); the DROP wears the very slice the sprite does (`bc_over_unarmed`: not armed at the pan's two lines, `bc_over_mismatch`), is drawn only while the body is above
## `jump_swap_y()` (`bc_over_late`) and gives way to the plain idle, unmirrored, on the first frame at or below it (`bc_swap_y`, `bc_swap_flip`); the LANDING is on the lower balcony's floor line and still (`bc_land_x0` / `y0`,
## `bc_land_dx` / `dy`), unmirrored (`bc_land_flip`), over `bc_land_time` of the engine's own time. Health: `bc_hp_early` frames before the landing began on which his health had already moved, `bc_hp_first` / `bc_hit_first` his health
## step and `is_hit` on the landing's FIRST frame, `bc_hp_last` on the last one; `bc_arrival` frames the pan's `balcony_arrival_hurt` was up (the flag that flashes the FRESH Joe on arrival). `bc_last_*`: the last frame's
## body, size, pose, animation and facing - what the held frame over the scene swap shows. Every ask of the five poses is a mirrored figure if `flip_h` was left on (`bc_flip_wrong`). `bc_min_y`: the highest the body got.
func _sample_balcony(spr, ov, st: Dictionary) -> void:
	if not st["bc_on"] or not BalconyPan.panning:
		return
	var player: Node2D = spr.get_parent()
	var x: float = player.global_position.x
	var y: float = player.global_position.y
	var pose: String = String(ov.pose)
	var scrub: float = ov._pose_scrub
	var prev: String = st["bc_pose"]
	var prev_scrub: float = st["bc_scrub"]
	var hp: int = int(player.health_state)
	var landing: bool = pose == BalconyPan.JUMP_LAND_POSE or pose == BalconyPan.JUMP_FALL_POSE
	var mine: bool = landing or pose == BalconyPan.JUMP_STEP_POSE or pose == BalconyPan.JUMP_UP_POSE or pose == BalconyPan.JUMP_OVER_POSE
	st["bc_min_y"] = minf(st["bc_min_y"], y)
	st["bc_hp_last"] = hp
	if WorldState.balcony_arrival_hurt:
		st["bc_arrival"] += 1
	if st["bc_land"] == 0 and not landing and hp != int(st["bc_hp0"]):
		st["bc_hp_early"] += 1
	# what the overlay drew in the frame that just ended: the pose the last sample saw, at the fraction it saw
	if (prev == BalconyPan.JUMP_UP_POSE or prev == BalconyPan.JUMP_OVER_POSE or prev == BalconyPan.JUMP_LAND_POSE or prev == BalconyPan.JUMP_FALL_POSE) and prev_scrub >= 0.0 and ov.sprite_frames != null and ov.sprite_frames.has_animation(prev):
		var n: int = ov.sprite_frames.get_frame_count(prev)
		if String(ov.animation) != prev or int(ov.frame) != clampi(int(floor(prev_scrub * float(n))), 0, n - 1):
			st["bc_drawn_wrong"] += 1
		else:
			st["bc_shown"]["%s#%d" % [prev, int(ov.frame)]] = true
			if prev == BalconyPan.JUMP_UP_POSE and int(ov.frame) == n - 1:
				st["bc_up_bottom"] = _lowest_y(ov)
	if pose != prev:
		st["bc_seq"].append(pose)
	if mine and bool(spr.flip_h):
		st["bc_flip_wrong"] += 1
	if (pose == BalconyPan.JUMP_STEP_POSE or pose == BalconyPan.JUMP_UP_POSE) and spr.material != null:
		st["bc_early_armed"] += 1
	if pose == BalconyPan.JUMP_STEP_POSE:
		st["bc_step"] += 1
		if scrub >= 0.0:
			st["bc_step_scrubbed"] += 1
	elif pose == BalconyPan.JUMP_UP_POSE:
		st["bc_up"] += 1
		if scrub < 0.0:
			st["bc_up_free"] += 1
		else:
			if pose == prev and scrub < prev_scrub - 0.0001:
				st["bc_up_back"] += 1
			if is_nan(st["bc_up_first"]):
				st["bc_up_first"] = scrub
			st["bc_up_last"] = maxf(st["bc_up_last"], scrub)
		if absf(y - (BalconyPan.JUMP_CLIMB_FEET - BalconyGeo.PLAYER_FEET_OFF)) > 0.05 or absf(x - float(st["bc_cx"])) > 0.05:
			st["bc_up_off"] += 1
		if absf(spr.scale.y / float(st["bc_base"]) - BalconyPan.JUMP_CLIMB_SCALE) > 0.005:
			st["bc_up_scale_wrong"] += 1
	elif pose == BalconyPan.JUMP_OVER_POSE:
		st["bc_over"] += 1
		if scrub < 0.0:
			st["bc_over_free"] += 1
		else:
			if pose == prev and scrub < prev_scrub - 0.0001:
				st["bc_over_back"] += 1
			if is_nan(st["bc_over_first"]):
				st["bc_over_first"] = scrub
			st["bc_over_last"] = maxf(st["bc_over_last"], scrub)
		if y >= BalconyPan.jump_swap_y():
			st["bc_over_late"] += 1
		var m := spr.material as ShaderMaterial
		var band_top = m.get_shader_parameter("band_top") if m != null else null
		var band_bottom = m.get_shader_parameter("band_bottom") if m != null else null
		if band_top == null or band_bottom == null or not is_equal_approx(float(band_top), BalconyPan.SHRED_TOP) or not is_equal_approx(float(band_bottom), BalconyPan.SHRED_BOTTOM):
			st["bc_over_unarmed"] += 1
		if ov.material != spr.material:
			st["bc_over_mismatch"] += 1
	elif landing:
		st["bc_land"] += 1
		st["bc_land_time"] += get_process_delta_time()
		if scrub < 0.0:
			st["bc_land_free"] += 1
		else:
			if pose == prev and scrub < prev_scrub - 0.0001:
				st["bc_land_back"] += 1
			if is_nan(st["bc_land_first"]):
				st["bc_land_first"] = scrub
			st["bc_land_last"] = maxf(st["bc_land_last"], scrub)
		if is_nan(st["bc_land_y0"]):
			st["bc_land_x0"] = x
			st["bc_land_y0"] = y
			st["bc_hp_first"] = hp
			st["bc_hit_first"] = bool(player.is_hit)
		st["bc_land_dx"] = maxf(st["bc_land_dx"], absf(x - st["bc_land_x0"]))
		st["bc_land_dy"] = maxf(st["bc_land_dy"], absf(y - st["bc_land_y0"]))
		if bool(spr.flip_h):
			st["bc_land_flip"] += 1
	elif prev == BalconyPan.JUMP_OVER_POSE and is_nan(st["bc_swap_y"]):
		st["bc_swap_y"] = y
		st["bc_swap_flip"] = bool(spr.flip_h)
	# THE THUD: a one-shot plank impact on the scene the body is in - the banister vault's own sound; each is counted once (by instance) and the first is read on the frame it appears (`bc_thud_land`: the landing
	# frames on screen by then - 1 when it comes with a drawn landing's first frame, 0 when there is none; `bc_thud_hp`: his health that frame, which the injury has already moved if it comes with it)
	var holder: Node = player.get_parent()
	if holder != null:
		for c in holder.get_children():
			if c is AudioStreamPlayer2D and c.stream != null and String(c.stream.resource_path).begins_with("res://assets/audio/impacts/impactPlank_medium_00") and not st["bc_thuds"].has(c.get_instance_id()):
				st["bc_thuds"][c.get_instance_id()] = true
				if st["bc_thuds"].size() == 1:
					st["bc_thud_land"] = int(st["bc_land"])
					st["bc_thud_y"] = y
					st["bc_thud_gap"] = c.global_position.distance_to(player.global_position)
					st["bc_thud_playing"] = bool(c.playing)
					st["bc_thud_bus"] = String(c.bus)
					st["bc_thud_file"] = String(c.stream.resource_path).get_file()
					st["bc_thud_hp"] = hp
	st["bc_pose"] = pose
	st["bc_scrub"] = scrub
	st["bc_last_pos"] = player.global_position
	st["bc_last_scale"] = spr.scale.y / float(st["bc_base"])
	st["bc_last_pose"] = pose
	st["bc_last_anim"] = String(spr.animation)
	st["bc_last_flip"] = bool(spr.flip_h)


## The world y of the lowest pixel of the overlay's CURRENT drawn frame (the cell is centred on the node), or NAN for an empty one.
func _lowest_y(ov) -> float:
	var bots: PackedInt32Array = _cols(ov)[1]
	var lo := -1
	for c in bots.size():
		lo = maxi(lo, bots[c])
	if lo < 0:
		return NAN
	return ov.global_position.y + (float(lo) + 1.0 - float(bots.size()) * 0.5) * absf(ov.scale.y)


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
	var scene_path0: String = _scene_path()
	var swapped := false
	while (panning_of.panning or Transition.busy) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		_sample(spr, ov, st)
		if panning_of == BalconyPan and not swapped and _scene_path() != scene_path0:      # (a balcony pan is over when the room it was run in is swapped for another scene: say when, and who else was moving)
			swapped = true
			var names: Array = []
			for pl in get_tree().get_nodes_in_group("player"):
				names.append("%s@%s" % [str(pl.get_parent().scene_file_path.get_file()) if pl.get_parent() != null else "?", str(pl.global_position.round())])
			print("    SWAPPED at frame %d: %s -> %s | stair_pan=%s busy=%s floor=%d spawn=%s players=%s" % [st["frames"], scene_path0, _scene_path(), str(StairPan.panning), str(Transition.busy), WorldState.current_floor, WorldState.spawn_source, str(names)])
	var finished: bool = not panning_of.panning and not Transition.busy
	check(finished, "the crossing finished (%d frames)" % st["frames"])
	if not finished:      # (a crossing that never ends has to say WHY in its own log: what stops a tween is the tree, the time scale, the scene it hangs from or the player it moves)
		var scene = get_tree().current_scene
		var who = get_tree().get_first_node_in_group("player")
		print("    STUCK: panning=%s busy=%s paused=%s time_scale=%.2f scene=%s player=%s health=%d dying=%s/%s timer=%.1f god=%s" % [str(panning_of.panning), str(Transition.busy), str(get_tree().paused), Engine.time_scale, str(scene.scene_file_path) if scene != null else "none", str(who.name) if who != null else "none", WorldState.player_health, str(WorldState.is_dying), str(who.is_dying) if who != null else "?", WorldState.dying_timer, str(WorldState.god_mode)])
	st["vt_x_end"] = spr.get_parent().global_position.x if is_instance_valid(spr) else NAN      # (where it left the body, for a vault's landing slide to be back from)
	st["pose_at_end"] = String(ov.pose) if is_instance_valid(ov) else "?"      # (read the frame the crossing is over: a pose nobody cleared would lapse by itself within half a second, so it is NOT read after the tail below)
	for i in 12:                                    # (the tail of the hand-over: a few plain frames, never a pending coroutine at quit)
		await get_tree().process_frame


## Every scene an earlier fixture left standing beside the test, freed (round 53s). The fixtures change scenes through a stub so that the test itself is never the scene that is freed, which also means the scene BEFORE is
## never freed: each fixture's Joe stays in the tree, and `get_first_node_in_group("player")` - which the pans use too - hands back the OLDEST. A balcony drop flies the first Joe in the group across the flat, and a Joe from
## another scene flown through the flat's front-door trigger is a "Player" entering it (`door_open.gd`): the flat is left, a fade and a scene change under the pan, which then never ends - the crossing stalled on about two
## runs in five (a stall that said `SWAPPED ... room.tscn -> none | busy=true` and Joe at the rail). Freed here, so the Joe this fixture drives is the live room's own and the check below says so.
func _free_strays() -> void:
	for pl in get_tree().get_nodes_in_group("player"):
		var holder = pl.get_parent()
		if holder != null and is_instance_valid(holder) and holder != self and holder.get_parent() == get_tree().root:
			holder.queue_free()
	for i in 3:
		await get_tree().process_frame


## The path of the scene the tree has as current ("none" mid-change).
func _scene_path() -> String:
	var s = get_tree().current_scene
	return str(s.scene_file_path) if s != null else "none"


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


## Joe's own drawings of the banister vault on a crossing (round 53q; read `_sample_vault`): the back-view walk to the rail, the climb, the drop, then the plain idle - each fault a mutation of the wiring produces
## has a check of its own, and none can pass on a pose that never showed (the frame counts).
func _verdict_vault_clips(st: Dictionary, what: String, left: bool, land_pose: String = StairPan.VAULT_FALL_POSE) -> void:
	var want_seq: Array = [StairPan.VAULT_STEP_POSE, StairPan.VAULT_UP_POSE, StairPan.VAULT_OVER_POSE, "", land_pose]
	check(st["vt_seq"] == want_seq, "%s: his drawings, in order: the back-view walk to the rail, the climb, the drop, the plain idle for the fall below, his landing, and nothing else between them (%s)" % [what, str(st["vt_seq"])])
	check(st["vt_step"] >= 3 and st["vt_step_scrubbed"] == 0, "%s: ...the step to the rail was his walk on its own clock for %d frames (%d of them an exact fraction: it would freeze)" % [what, st["vt_step"], st["vt_step_scrubbed"]])
	check(st["vt_up"] >= 20 and st["vt_up_free"] == 0 and st["vt_up_back"] == 0, "%s: ...the climb was on screen for %d frames, every ask an exact fraction (%d were free) and never backwards (%d)" % [what, st["vt_up"], st["vt_up_free"], st["vt_up_back"]])
	check(st["vt_up_first"] <= 0.1 and st["vt_up_last"] >= 0.9, "%s: ...from the first frame of its strip to the last (%.3f to %.3f)" % [what, st["vt_up_first"], st["vt_up_last"]])
	check(st["vt_up_dy"] < 0.5 and st["vt_min_y"] >= 386.0 - StairPan.VAULT_APPROACH - 0.5, "%s: ...with the BODY on its feet line all through it (moved %.2f px during the climb, never above y %.1f): the strip's cells carry the rise, so it is not counted twice" % [what, st["vt_up_dy"], st["vt_min_y"]])
	check(not is_nan(st["vt_up_bottom"]) and st["vt_up_bottom"] <= StairPan.VAULT_RAIL_TOP, "%s: ...and it ends with the whole of him above the rail's top line (his lowest pixel at y %.1f, the line at %.1f)" % [what, st["vt_up_bottom"], StairPan.VAULT_RAIL_TOP])
	check(st["vt_over"] >= 5 and st["vt_over_free"] == 0 and st["vt_over_back"] == 0, "%s: ...the drop was on screen for %d frames, every ask an exact fraction (%d were free) and never backwards (%d)" % [what, st["vt_over"], st["vt_over_free"], st["vt_over_back"]])
	check(st["vt_over_first"] <= 0.35 and st["vt_over_last"] >= 0.8, "%s: ...from the first frame of its strip to the last (%.3f to %.3f)" % [what, st["vt_over_first"], st["vt_over_last"]])
	var up_seen := 0
	var over_seen := 0
	var land_seen := 0
	for k in st["vt_shown"]:
		if String(k).begins_with(StairPan.VAULT_UP_POSE + "#"):
			up_seen += 1
		elif String(k).begins_with(StairPan.VAULT_OVER_POSE + "#"):
			over_seen += 1
		elif String(k).begins_with(land_pose + "#"):
			land_seen += 1
	check(up_seen >= 7 and over_seen >= 4 and land_seen >= 7, "%s: ...and the strips reached the screen frame by frame (%d of the climb's 9 frames, %d of the drop's 5, %d of the landing's 9 were drawn)" % [what, up_seen, over_seen, land_seen])
	check(st["vt_drawn_wrong"] == 0, "%s: ...on EVERY frame the overlay drew the frame the fraction asked for (%d frames it did not)" % [what, st["vt_drawn_wrong"]])
	check(st["vt_over_late"] == 0 and not is_nan(st["vt_swap_y"]) and st["vt_swap_y"] >= StairPan.vault_swap_y() - 0.01, "%s: ...the drop drawn only while the body was above y %.1f (where the upright figure he lands as is wholly behind the rail) and gone on the first frame at or below it (%d frames late; swapped at y %.1f)" % [what, StairPan.vault_swap_y(), st["vt_over_late"], st["vt_swap_y"]])
	check(st["vt_over_ungapped"] == 0, "%s: ...the hidden band armed on every frame of the drop (%d frames it was not): he goes down BEHIND the rail" % [what, st["vt_over_ungapped"]])
	check(st["vt_over_cut"] == 0, "%s: ...with no x limit on him while the drop is drawn (%d frames): he is in front of the open well of the floor he leaves, and the post's limit goes on once he is out of sight" % [what, st["vt_over_cut"]])
	check(st["vt_flip_wrong"] == 0 and st["vt_swap_flip"] == false, "%s: ...facing %s on every frame of the three (%d frames wrong), and unmirrored once the plain idle is back (flip %s)" % [what, "left (NW)" if left else "right (NE)", st["vt_flip_wrong"], str(st["vt_swap_flip"])])
	# his landing (round 53r; 53s: the one that fits the fall): scrubbed from the touchdown, frame by frame, over the time it is given, the body on its feet line, no squash on top, unmirrored at either stairwell (as the old landing was)
	var fall: bool = land_pose == StairPan.VAULT_FALL_POSE
	var land_time: float = StairPan.VAULT_FALL_DRAWN_TIME if fall else StairPan.VAULT_LAND_DRAWN_TIME
	check(st["vt_land"] >= 20 and st["vt_land_free"] == 0 and st["vt_land_back"] == 0, "%s: ...the landing was on screen for %d frames, every ask an exact fraction (%d were free) and never backwards (%d)" % [what, st["vt_land"], st["vt_land_free"], st["vt_land_back"]])
	check(st["vt_land_first"] <= 0.1 and st["vt_land_last"] >= 0.9, "%s: ...from the first frame of its strip to the last (%.3f to %.3f)" % [what, st["vt_land_first"], st["vt_land_last"]])
	check(absf(st["vt_land_time"] - land_time) < 0.12, "%s: ...over %.2f s of the engine's own time, the time it is given (%.2f s)" % [what, st["vt_land_time"], land_time])
	check(st["vt_land_dy"] < 0.5, "%s: ...with the body on its feet line while it played (it had landed: moved %.2f px up or down)" % [what, st["vt_land_dy"]])
	# sideways (round 53s): the squat does not move him; the fall carries him AWAY from the post (+x at a left-hand stairwell, -x at a right-hand one) and brings him back
	var away: float = 1.0 if left else -1.0
	check(st["vt_land_slide_wrong"] == 0, "%s: ...and on EVERY frame of it the body was exactly where %s puts it (%d frames it was not)" % [what, "the slide of the fraction asked for" if fall else "standing still", st["vt_land_slide_wrong"]])
	if fall:
		check(absf(st["vt_land_dx_peak"] - away * StairPan.VAULT_FALL_SLIDE) < 0.5, "%s: ...carried %.1f px AWAY from the post at most (%s %.0f px wanted)" % [what, st["vt_land_dx_peak"], "+" if left else "-", StairPan.VAULT_FALL_SLIDE])
		check(absf(st["vt_land_dx_last"]) < 0.5 and absf(st["vt_x_end"] - st["vt_land_base_x"]) < 0.5, "%s: ...and back on the arrival spot by its last frame (%.2f px off it) and where the crossing left him (%.2f px)" % [what, st["vt_land_dx_last"], st["vt_x_end"] - st["vt_land_base_x"]])
	else:
		check(absf(st["vt_land_dx_peak"]) < 0.5, "%s: ...the squat leaves him where he landed (moved %.2f px sideways)" % [what, st["vt_land_dx_peak"]])
	check(st["vt_squash_any"] == 0, "%s: ...and the old crouch's squash not laid on top of it (%d frames stretched wider than he began)" % [what, st["vt_squash_any"]])
	check(st["vt_land_flip"] == 0, "%s: ...unmirrored at either stairwell, as the old landing was (%d frames mirrored)" % [what, st["vt_land_flip"]])
	check(st["pose_at_end"] == "", "%s: ...and his plain idle is back the moment it is over, cleared by the pan and not left to lapse (the pose on him then: '%s')" % [what, st["pose_at_end"]])


## The view each flight of a crossing shows, in order (round 53p): "down" - the descent's two flights, the upper floor's (he leaves it: his back view) then the lower floor's (he arrives: his front view); "up" - the climb's three,
## the lower floor's (back) then the upper floor's two (front: he comes out of the stairwell toward the camera, then steps down off the red line).
func _views(kind: String) -> Array:
	var back: String = StairPan.STAIRS_BACK_POSE
	var front: String = StairPan.STAIRS_FRONT_POSE
	return [back, front] if kind == "down" else [back, front, front]


## Joe's stairs clips on a STAIRS crossing (round 53o; which view each flight shows, round 53p). `seq`: the view of each flight, in order - the floor he LEAVES is his back view and the floor he ARRIVES on his front view
## (owner, of the upper floor's openings: "backwards ... the lower floor looks fine"): a descent is [back, front], a climb [back, front, front]. The ORDER is held, not only the counts: a descent with its two views swapped
## has the same counts. `hold`: the view held before the first flight - the descent's approach, his back view at its strip's first frame - or "" for a crossing that has none. Every number below comes from
## `_sample_stairs_pose` (read its comment): the checks cannot pass on a clip that never showed (the flights and the sample floors), and each one is the fault a mutation of the wiring produces.
func _verdict_stairs_clips(st: Dictionary, what: String, ov, seq: Array, hold: String = "") -> void:
	var fl: Dictionary = st["sp_flights"]
	var ups: int = seq.count(StairPan.STAIRS_BACK_POSE)
	var downs: int = seq.count(StairPan.STAIRS_FRONT_POSE)
	check(st["sp_seq"] == seq, "%s: the flights' views, in order, are %s - his back view on the floor he leaves, his front view on the floor he arrives on (got %s)" % [what, str(seq), str(st["sp_seq"])])
	check(int(fl.get(StairPan.STAIRS_BACK_POSE, 0)) == ups and int(fl.get(StairPan.STAIRS_FRONT_POSE, 0)) == downs, "%s: ...%d flight(s) of his back view and %d of his front view, as the pan's beats are (%s)" % [what, ups, downs, str(fl)])
	if hold != "":
		check(st["sp_hold"] >= 3 and st["sp_hold_pose"] == hold and st["sp_hold_wrong"] == 0, "%s: ...and before the first flight his %s view was held at its strip's first frame while he walked into the stairwell (%d frames, showing '%s', %d of them not at the first frame)" % [what, hold, st["sp_hold"], st["sp_hold_pose"], st["sp_hold_wrong"]])
	else:
		check(st["sp_hold"] == 0, "%s: ...and nothing was held before the first flight (%d frames of a stairs pose without a flight)" % [what, st["sp_hold"]])
	check(st["sp_up"] >= 12 * ups and st["sp_down"] >= 4 * downs, "%s: ...each on screen for a real stretch (%d frames of the back view, %d of the front view - the checks below cannot pass on a clip that never showed)" % [what, st["sp_up"], st["sp_down"]])
	check(st["sp_free"] == 0, "%s: ...every ask named an exact fraction of the strip, none left it to play on its own clock (%d frames)" % [what, st["sp_free"]])
	check(st["sp_first_far"] == 0, "%s: ...and every flight began at the strip's first frame, not part-way through it (%d flights did not)" % [what, st["sp_first_far"]])
	check(st["sp_drawn_wrong"] == 0, "%s: ...on EVERY frame the overlay drew the frame the fraction asked for - the turn's poses too (%d frames it did not)" % [what, st["sp_drawn_wrong"]])
	for pose in [StairPan.STAIRS_BACK_POSE, StairPan.STAIRS_FRONT_POSE]:
		var used: int = ups if pose == StairPan.STAIRS_BACK_POSE else downs
		var seen := 0
		for k in st["sp_shown"]:
			if String(k).begins_with(pose + "#"):
				seen += 1
		if used > 0:
			check(seen >= 6, "%s: ...the strip of %s reached the screen frame by frame (%d of its 8 frames were drawn)" % [what, pose, seen])
	check(st["sp_rest"] >= 6, "%s: ...the body was at rest ON a step for a real stretch (%d frames - the rest checks cannot pass on a body that never stopped)" % [what, st["sp_rest"]])
	check(st["sp_rest_wrong"] == 0, "%s: ...and on EVERY one of them the fraction was the resting one - the back view 0 after an even step and one half after an odd one, the front view 0 after each - so the strip follows the body and not the clock (%d frames it did not)" % [what, st["sp_rest_wrong"]])
	check(st["sp_rest_frame_wrong"] == 0, "%s: ...with the foot-down frame drawn, never the one beside it (%d frames)" % [what, st["sp_rest_frame_wrong"]])
	check(st["sp_exact"] >= 20 and st["sp_exact_wrong"] == 0, "%s: ...and on every one of %d frames between steps the fraction was the one the body's HEIGHT names - the strip follows the body, never the clock, never backwards (%d frames it did not)" % [what, st["sp_exact"], st["sp_exact_wrong"]])
	check(st["sp_flip_checked"] >= 12 and st["sp_flip_wrong"] == 0, "%s: ...the figure faced as the flight says on every one of %d flight frames - the back view never mirrored, the front view mirrored on every other step (%d frames it did not)" % [what, st["sp_flip_checked"], st["sp_flip_wrong"]])
	check(st["sp_other"] == 0, "%s: ...and no other pose was asked for on the crossing (%d frames - the old stand-in 'walk_up' is gone)" % [what, st["sp_other"]])
	check(st["sp_last_pose"] == "" and ov.pose == &"", "%s: ...and on the first frame after the pan, and after a few more, the pose was gone ('%s' / '%s'): nothing asked for it after the idle that cleared it" % [what, st["sp_last_pose"], String(ov.pose)])


## A landing turn on a crossing (round 53o). `kind`: "up" - the climb's (owner: "when on the turn, the sprite should move to either NW or NE rotation then E or W rotation depending on which stairwell"); "down" - the descent's,
## its inverse (owner: "when going down stairs, I believe we should have the inverse to up, so it needs to be the S rotation, not SE or SW when coming directly down": his side view E / W as he comes out from behind the post, then
## SE / SW, then the S flight); "none" - a crossing that has no turn (the vault, the balcony): none of its drawings was asked for. See `_sample_stairs_pose` for what each number is.
func _verdict_turn(st: Dictionary, what: String, kind: String) -> void:
	if kind == "none":
		check(st["tn_first"] == 0 and st["tn_second"] == 0 and st["tn_stray"] == 0, "%s: no landing-turn pose was asked for (%d + %d frames, %d stray): the walk across the landing is the plain walk" % [what, st["tn_first"], st["tn_second"], st["tn_stray"]])
		return
	check(kind == "up" or kind == "down", "%s: (a turn of a kind the verdict knows: '%s')" % [what, kind])
	check(st["tn_kind"] == kind, "%s: (the crossing was sampled as a %s turn: '%s')" % [what, kind, st["tn_kind"]])
	var tp: Array = _turn_poses(kind)
	var up: bool = kind == "up"
	var first_name: String = "his back three-quarter view" if up else "his side view"
	var second_name: String = "his side view" if up else "his front three-quarter view"
	var min_first: int = 2 if up else 3
	var min_second: int = 3 if up else 2
	check(st["tn_first"] >= min_first and st["tn_second"] >= min_second, "%s: the landing turn showed - %s for %d frames, then %s for %d (the checks below cannot pass on a turn that never showed)" % [what, first_name, st["tn_first"], second_name, st["tn_second"]])
	check(st["tn_stage"] == 2 and st["tn_order_wrong"] == 0, "%s: ...in that order, and only that order: %s first, %s after it (stage %d, %d frames out of order)" % [what, first_name, second_name, st["tn_stage"], st["tn_order_wrong"]])
	check(st["tn_gap"] == 0, "%s: ...with the turn's first frame straight after the flight's last: no frame of the plain walk came between them (%d)" % [what, st["tn_gap"]])
	check(st["tn_stray"] == 0, "%s: ...and no drawing of the other turn was asked for on the way (%d frames)" % [what, st["tn_stray"]])
	check(st["tn_free"] == 0 and st["tn_first_far"] == 0, "%s: ...every ask an exact fraction, each stretch from its strip's first frame (%d free asks, %d stretches that began part-way)" % [what, st["tn_free"], st["tn_first_far"]])
	check(st["tn_exact"] >= 20 and st["tn_exact_wrong"] == 0, "%s: ...and on every one of %d frames the drawing and the fraction were the ones the body's x along the walk names - the strips follow the body, never the clock and never a frame behind it (%d frames they did not)" % [what, st["tn_exact"], st["tn_exact_wrong"]])
	check(st["tn_span_wrong"] == 0 and st["tn_back"] == 0, "%s: ...never past its stretch's span, never running backwards (%d / %d frames)" % [what, st["tn_span_wrong"], st["tn_back"]])
	check(st["tn_max_first"] >= 0.8 * float(tp[2]) and st["tn_max_second"] >= 0.9 * float(tp[3]), "%s: ...each stretch played through its span - the second view nearly to its end (the walk's last ask can be taken over by the next beat in the very frame it is made, so the last frame SEEN is a frame or two short; the ask itself is pinned in the unit checks), carried to the end of the walk (%.3f of %.3f / %.3f of %.3f)" % [what, st["tn_max_first"], float(tp[2]), st["tn_max_second"], float(tp[3])])
	var names_left: String = "left (NW, then W)" if up else "left (W, then SW)"
	var names_right: String = "right (NE, then E)" if up else "right (E, then SE)"
	check(st["tn_flip_want"] >= 0 and st["tn_flip_wrong"] == 0, "%s: ...facing the way he walks on every frame of it - %s (%d frames wrong)" % [what, names_left if st["tn_flip_want"] == 1 else names_right, st["tn_flip_wrong"]])
	var dir_x: float = -1.0 if st["tn_flip_want"] == 1 else 1.0
	var moved: float = (float(st["tn_x1"]) - float(st["tn_x0"])) * dir_x
	check(not is_nan(moved) and moved > 15.0, "%s: ...and he WALKED that way across the landing (%.1f px in the direction he faced: the drawing and the move agree)" % [what, moved])
	var first_frames := 0
	var second_frames := 0
	for k in st["sp_shown"]:
		if String(k).begins_with(String(tp[0]) + "#"):
			first_frames += 1
		elif String(k).begins_with(String(tp[1]) + "#"):
			second_frames += 1
	var want_first: int = 2 if up else 4
	var want_second: int = 4 if up else 2
	check(first_frames >= want_first and second_frames >= want_second, "%s: ...and the strips reached the screen frame by frame (%d frames of %s, %d of %s were drawn)" % [what, first_frames, first_name, second_frames, second_name])


## A crossing that is not a flight of stairs (the banister vault, the balcony drop) asks for none of the clips.
func _verdict_no_stairs_clip(st: Dictionary, what: String) -> void:
	check(st["sp_up"] == 0 and st["sp_down"] == 0, "%s: neither of the stairs clips was asked for (back view %d frames, front view %d)" % [what, st["sp_up"], st["sp_down"]])
	_verdict_turn(st, what, "none")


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


# ----- Joe's stairs clips (round 53o) -----------------------------------------------------------------------------------------------------------------------------

## Stands in for the hand-drawn overlay on a bare body: records every ask `PlayerRig.set_pose` forwards, with the body's y and x and the sprite's flip at that moment.
class StubOverlay extends Node:
	var calls: Array = []                 # [pose, ttl, scrub, body y, body x, the sprite's flip_h]
	var body: Node2D = null
	var sprite = null

	func set_pose(pose_name: StringName, ttl: float, scrub: float) -> void:
		var ok: bool = body != null and is_instance_valid(body)
		calls.append([String(pose_name), ttl, scrub, body.global_position.y if ok else NAN, body.global_position.x if ok else NAN,
			sprite != null and is_instance_valid(sprite) and sprite.get("flip_h") == true])


func _test_stairs_clip_math() -> void:
	print("[Joe's stairs clips: which clip a beat asks for, and the fraction a body is at]")
	check(StairPan.stairs_pose("up") == "" and StairPan.stairs_pose("down") == "", "the way a flight goes picks NO view (round 53p, owner: the upper floor's views were backwards): the view follows the floor, so each flight names its own - his back view on the floor he leaves, his front view on the floor he arrives on")
	check(StairPan.stairs_pose("turn") == "walk_up_diag", "the climb's landing walk starts in his back three-quarter view (NE, flipped for NW)")
	check(StairPan.stairs_pose("") == "" and StairPan.stairs_pose("walk") == "" and StairPan.stairs_pose("UP") == "", "a walk along the floor (or any other word) asks for none")
	check(StairPan.STAIRS_BACK_POSE == "stairs_up" and StairPan.STAIRS_FRONT_POSE == "stairs_down", "the pan's two names are the clips' (assets/players/joe_v2/clips.json)")
	check(StairPan.UP_TURN_DIAG_POSE == "walk_up_diag" and StairPan.UP_TURN_SIDE_POSE == "walk_side", "the landing turn's two names are the overlay's (clips.json's NE walk, walk.json's side-profile walk)")
	check(StairPan.STAIRS_BACK_CYCLE_STEPS == 2.0, "the back view's strip is one pass per TWO steps (a right foot and a left one): the pins below, and which foot lands on which step, depend on it (%s)" % StairPan.STAIRS_BACK_CYCLE_STEPS)
	check(StairPan.STAIRS_FRONT_CYCLE_STEPS == 1.0 and StairPan.STAIRS_FRONT_MIRROR, "the front view's strip is ONE step (the left knee goes up and down, the right foot only shuffles: measured off the strip), so a pass per step, and the figure is mirrored on every other one")
	check(StairPan.stairs_cycle_steps("stairs_up") == 2.0 and StairPan.stairs_cycle_steps("stairs_down") == 1.0 and StairPan.stairs_cycle_steps("") == 1.0 and StairPan.stairs_cycle_steps("nonsense") == 1.0, "each strip is asked for its own length in steps, and any other name is one (nothing divides by zero)")
	check(StairPan.STAIRS_POSE_TTL > StairPan.STEP_TIME * (1.0 - StairPan.STEP_MOVE_FRACTION) * 2.0, "the pose is held longer than twice the beat between steps, so it never lapses between two asks (%.2f s held, %.3f s beat)" % [StairPan.STAIRS_POSE_TTL, StairPan.STEP_TIME * (1.0 - StairPan.STEP_MOVE_FRACTION)])
	# the steps done: a 6-step flight DOWN the screen, 16 px a step
	var f := 400.0
	var t := 496.0
	check(StairPan.stairs_steps_done(400.0, f, t, 6) == 0.0 and StairPan.stairs_steps_done(408.0, f, t, 6) == 0.5 and StairPan.stairs_steps_done(416.0, f, t, 6) == 1.0 and StairPan.stairs_steps_done(496.0, f, t, 6) == 6.0, "the steps a body has taken: none at the top, half a step half way through one, a whole one on the next step, all of them at the end")
	check(StairPan.stairs_steps_done(300.0, f, t, 6) == 0.0 and StairPan.stairs_steps_done(900.0, f, t, 6) == 6.0, "...clamped before the flight and after it")
	check(StairPan.stairs_steps_done(416.0 - 0.0001, f, t, 6) == 1.0 and StairPan.stairs_steps_done(432.0 + 0.0001, f, t, 6) == 2.0, "a body a hair off a step (float noise) is ON it (the snap)")
	check(is_equal_approx(StairPan.stairs_steps_done(412.0, f, t, 6), 0.75), "...but a body a quarter of a step along is still between (the snap is only for noise)")
	check(StairPan.stairs_steps_done(410.0, 400.0, 400.0, 3) == 0.0 and StairPan.stairs_steps_done(410.0, 400.0, 416.0, 0) == 0.0 and StairPan.stairs_steps_done(410.0, 400.0, 416.0, -2) == 0.0, "a flight of no length, or of no steps, is 0 steps (nothing divides by zero)")
	# the back view: a pass per two steps (the default, and asked for by name)
	check(StairPan.stairs_cycle(400.0, f, t, 6) == 0.0, "the first frame at the top of a flight")
	check(is_equal_approx(StairPan.stairs_cycle(408.0, f, t, 6), 0.25), "half way through a step is a quarter of the back view's strip (%.4f)" % StairPan.stairs_cycle(408.0, f, t, 6))
	check(StairPan.stairs_cycle(416.0, f, t, 6) == 0.5, "one step down: half the strip - the other foot (%.4f)" % StairPan.stairs_cycle(416.0, f, t, 6))
	check(StairPan.stairs_cycle(432.0, f, t, 6) == 0.0, "two steps down: round to the first frame again (%.4f)" % StairPan.stairs_cycle(432.0, f, t, 6))
	check(StairPan.stairs_cycle(448.0, f, t, 6) == 0.5 and StairPan.stairs_cycle(464.0, f, t, 6) == 0.0 and StairPan.stairs_cycle(480.0, f, t, 6) == 0.5, "...and so on, a foot a step")
	check(StairPan.stairs_cycle(496.0, f, t, 6) == 0.0, "the end of an even flight is at the first frame (%.4f)" % StairPan.stairs_cycle(496.0, f, t, 6))
	check(StairPan.stairs_cycle(496.0, 400.0, 496.0, 7) == 0.5 and StairPan.stairs_cycle(560.0, 400.0, 560.0, 5) == 0.5, "...and the end of an odd one at the middle frame")
	check(StairPan.stairs_cycle(416.0, f, t, 6, 2.0) == StairPan.stairs_cycle(416.0, f, t, 6) and StairPan.stairs_cycle(412.0, f, t, 6, 2.0) == StairPan.stairs_cycle(412.0, f, t, 6), "(two steps a pass is the default, and the same when asked for)")
	var short6: float = StairPan.stairs_cycle(416.0 - 0.0001, f, t, 6)
	var short12: float = StairPan.stairs_cycle(432.0 - 0.0001, f, t, 6)
	var long12: float = StairPan.stairs_cycle(432.0 + 0.0001, f, t, 6)
	check(short6 == 0.5 and short12 == 0.0 and long12 == 0.0, "a resting body a hair off a step is ON it: the middle frame, never the one before; the first frame, never the strip's last (%.9f / %.9f / %.9f)" % [short6, short12, long12])
	check(StairPan.stairs_cycle(412.0, f, t, 6) > 0.0 and StairPan.stairs_cycle(412.0, f, t, 6) < 0.5, "...and a body a quarter of a step along is still between")
	# a flight UP the screen (y falls): the same, the other way up
	check(StairPan.stairs_cycle(384.0, 400.0, 304.0, 6) == 0.5 and StairPan.stairs_cycle(368.0, 400.0, 304.0, 6) == 0.0 and is_equal_approx(StairPan.stairs_cycle(392.0, 400.0, 304.0, 6), 0.25), "a flight UP the screen (y falling) runs the same way: a step up is half a pass")
	# a step that is not 16 px (88 px in 6 steps - a real flight)
	var dy: float = 88.0 / 6.0
	check(StairPan.stairs_cycle(300.0 + dy * 3.0, 300.0, 388.0, 6) == 0.5 and StairPan.stairs_cycle(300.0 + dy * 4.0, 300.0, 388.0, 6) == 0.0, "the steps of a flight that is not a multiple of 16 px are whole steps all the same")
	# out of range and degenerate
	check(StairPan.stairs_cycle(300.0, f, t, 6) == 0.0 and StairPan.stairs_cycle(900.0, f, t, 6) == 0.0 and StairPan.stairs_cycle(900.0, f, 496.0, 7) == 0.5, "before the flight it is at the first frame, after it at its last step's frame")
	check(StairPan.stairs_cycle(410.0, 400.0, 400.0, 3) == 0.0 and StairPan.stairs_cycle(410.0, 400.0, 416.0, 0) == 0.0 and StairPan.stairs_cycle(410.0, 400.0, 416.0, -2) == 0.0, "a flight of no length, or of no steps, is 0 (nothing divides by zero)")
	var in_range := true
	var worst := 0.0
	var y := 380.0
	while y < 520.0:
		for cs in [1.0, 2.0, 3.0, 0.0]:
			var c: float = StairPan.stairs_cycle(y, f, t, 6, cs)
			if c < 0.0 or c >= 1.0:
				in_range = false
				worst = c
		y += 0.37
	check(in_range, "the fraction is always in [0, 1) for every strip length - a strip frame is never past its last (%.4f)" % worst)
	# the front view: ONE step a pass - every whole step is the first frame, half way through one is half the strip
	check(StairPan.stairs_cycle(400.0, f, t, 6, 1.0) == 0.0 and StairPan.stairs_cycle(416.0, f, t, 6, 1.0) == 0.0 and StairPan.stairs_cycle(432.0, f, t, 6, 1.0) == 0.0 and StairPan.stairs_cycle(496.0, f, t, 6, 1.0) == 0.0, "the front view: a body at rest on ANY step is at the strip's first frame (one foot's step per pass)")
	check(is_equal_approx(StairPan.stairs_cycle(408.0, f, t, 6, 1.0), 0.5) and is_equal_approx(StairPan.stairs_cycle(412.0, f, t, 6, 1.0), 0.75) and is_equal_approx(StairPan.stairs_cycle(420.0, f, t, 6, 1.0), 0.25), "...and half way through a step is half the strip, a quarter along a quarter, and so on step after step")
	check(StairPan.stairs_cycle(416.0 - 0.0001, f, t, 6, 1.0) == 0.0 and StairPan.stairs_cycle(432.0 + 0.0001, f, t, 6, 1.0) == 0.0, "...with the same snap for float noise (a body just short of a step is on it, not at the strip's last frame)")
	# the mirror: the front view's step in hand is odd (counted from 0) on every other step
	var steps6: Array = []
	for yy in [400.0, 408.0, 416.0, 420.0, 432.0, 436.0, 448.0, 452.0, 464.0, 468.0, 480.0, 484.0, 496.0]:
		steps6.append(StairPan.stairs_mirrored("stairs_down", yy, f, t, 6))
	check(steps6 == [false, false, false, true, true, false, false, true, true, false, false, true, true], "the front view is mirrored on the 2nd, 4th and 6th steps - while one is made AND while he rests at its end (%s)" % str(steps6))
	check(not StairPan.stairs_mirrored("stairs_up", 420.0, f, t, 6) and not StairPan.stairs_mirrored("", 420.0, f, t, 6) and not StairPan.stairs_mirrored("walk_side", 420.0, f, t, 6), "...and no other pose is ever mirrored by a flight")
	check(not StairPan.stairs_mirrored("stairs_down", 300.0, f, t, 6) and StairPan.stairs_mirrored("stairs_down", 900.0, f, t, 6) and not StairPan.stairs_mirrored("stairs_down", 410.0, 400.0, 400.0, 3), "...before a flight he is not mirrored, after an even one he is (his last step is the 6th), and a flight of no length never is")
	# the restore: the facing the sprite came in with goes back when the flight is over (StairPan is the autoload: its own instance answers)
	var flipper := AnimatedSprite2D.new()
	add_child(flipper)
	flipper.flip_h = true
	StairPan._restore_flip(flipper, false)
	check(not flipper.flip_h, "_restore_flip puts the facing back (right)")
	StairPan._restore_flip(flipper, true)
	check(flipper.flip_h, "...and (left)")
	var plain_node := Node2D.new()
	add_child(plain_node)
	StairPan._restore_flip(plain_node, true)
	check(plain_node.get("flip_h") == null, "...a node with no flip is left as it was (it has none to set)")
	plain_node.free()
	flipper.free()
	StairPan._restore_flip(flipper, true)
	StairPan._restore_flip(null, true)
	check(not is_instance_valid(flipper), "...and a freed sprite and no sprite at all are refused (the guard answers before the engine's own error does: this line is only reached when nothing aborted the call)")
	# the landing turn
	check(StairPan.turn_progress(1162.0, 1162.0, 1201.0) == 0.0 and StairPan.turn_progress(1201.0, 1162.0, 1201.0) == 1.0 and is_equal_approx(StairPan.turn_progress(1181.5, 1162.0, 1201.0), 0.5), "the landing walk's progress: 0 where it starts, 1 at the wall, half way between")
	check(StairPan.turn_progress(1100.0, 1162.0, 1201.0) == 0.0 and StairPan.turn_progress(1300.0, 1162.0, 1201.0) == 1.0 and is_equal_approx(StairPan.turn_progress(168.0, 188.0, 148.0), 0.5) and StairPan.turn_progress(1162.0, 1162.0, 1162.0) == 0.0, "...clamped, the same going LEFT (the left end's walk runs from 188 down to 148), and a walk of no length is at 0")
	var share: float = StairPan.UP_TURN_DIAG_SHARE
	check(StairPan.turn_pose(0.0) == "walk_up_diag" and StairPan.turn_pose(share - 0.001) == "walk_up_diag" and StairPan.turn_pose(share) == "walk_side" and StairPan.turn_pose(1.0) == "walk_side", "the landing walk is his back three-quarter view up to the share, his side view from it to the wall (%.2f)" % share)
	check(StairPan.turn_scrub(0.0) == 0.0 and StairPan.turn_scrub(share) == 0.0 and is_equal_approx(StairPan.turn_scrub(1.0), StairPan.UP_TURN_SIDE_SPAN) and is_equal_approx(StairPan.turn_scrub(share * 0.5), StairPan.UP_TURN_DIAG_SPAN * 0.5), "each stretch plays from its strip's first frame through its span (the side view starts over at 0 where the three-quarter view hands on)")
	check(StairPan.turn_scrub(share - 0.0001) < StairPan.UP_TURN_DIAG_SPAN and StairPan.turn_scrub(share - 0.0001) > StairPan.UP_TURN_DIAG_SPAN * 0.99 and StairPan.turn_scrub(-1.0) == 0.0 and is_equal_approx(StairPan.turn_scrub(2.0), StairPan.UP_TURN_SIDE_SPAN), "...the three-quarter view ends just under its span, and the fraction is clamped either side")
	var turn_in_range := true
	var turn_up := true
	var fq := 0.0
	var last := -1.0
	var last_pose := ""
	while fq <= 1.0:
		var sc2: float = StairPan.turn_scrub(fq)
		if sc2 < 0.0 or sc2 >= 1.0:
			turn_in_range = false
		var pz: String = StairPan.turn_pose(fq)
		if pz == last_pose and sc2 < last - 0.000001:
			turn_up = false
		last = sc2
		last_pose = pz
		fq += 0.003
	check(turn_in_range and turn_up, "the turn's fraction is always in [0, 1) and never falls within a stretch")
	check(share > 0.0 and share < 0.5 and StairPan.UP_TURN_DIAG_SPAN > 0.0 and StairPan.UP_TURN_DIAG_SPAN <= 1.0 and StairPan.UP_TURN_SIDE_SPAN > 0.0 and StairPan.UP_TURN_SIDE_SPAN <= 1.0, "the dials make sense: the three-quarter view is the SHORTER stretch of the walk, each span a real part of its strip (share %.2f, spans %.2f / %.2f)" % [share, StairPan.UP_TURN_DIAG_SPAN, StairPan.UP_TURN_SIDE_SPAN])
	check(share * StairPan.TURN_TIME <= 0.2, "...and it is quick, as the owner asked: the three-quarter view is on screen for at most a fifth of a second (%.3f s)" % (share * StairPan.TURN_TIME))
	check(StairPan.UP_TURN_POSE_TTL > 0.1, "the turn's pose is held longer than a tenth of a second, so it never lapses between two asks (%.2f s)" % StairPan.UP_TURN_POSE_TTL)
	# THE DESCENT'S LANDING TURN, the inverse (owner: "the S rotation, not SE or SW when coming directly down"): his side view (W / E) as he comes out from behind the post, his front three-quarter view (SW / SE) for the last stretch
	var dshare: float = StairPan.DOWN_TURN_DIAG_SHARE
	check(StairPan.stairs_pose("turn_down") == "walk_side" and StairPan.stairs_pose("turn") == "walk_up_diag", "the descent's landing walk starts in his side view (he is coming out from behind the post), the climb's in his back three-quarter view: each its own")
	check(StairPan.DOWN_TURN_SIDE_POSE == "walk_side" and StairPan.DOWN_TURN_DIAG_POSE == "walk_down_diag", "the descent's two names are the overlay's (walk.json's side-profile walk, and the plain walk's own strip kept beside it as a pose)")
	check(StairPan.down_turn_pose(0.0) == "walk_side" and StairPan.down_turn_pose(1.0 - dshare - 0.001) == "walk_side" and StairPan.down_turn_pose(1.0 - dshare) == "walk_down_diag" and StairPan.down_turn_pose(1.0) == "walk_down_diag", "the descent's walk is his side view up to its last share, his front three-quarter view from there to the end (share %.2f)" % dshare)
	check(StairPan.down_turn_scrub(0.0) == 0.0 and StairPan.down_turn_scrub(1.0 - dshare) == 0.0 and is_equal_approx(StairPan.down_turn_scrub(1.0), StairPan.DOWN_TURN_DIAG_SPAN) and is_equal_approx(StairPan.down_turn_scrub((1.0 - dshare) * 0.5), StairPan.DOWN_TURN_SIDE_SPAN * 0.5), "each stretch plays from its strip's first frame through its span (the front three-quarter view starts over at 0 where the side view hands on, and runs to the end of the walk)")
	check(StairPan.down_turn_scrub(1.0 - dshare - 0.0001) < StairPan.DOWN_TURN_SIDE_SPAN and StairPan.down_turn_scrub(1.0 - dshare - 0.0001) > StairPan.DOWN_TURN_SIDE_SPAN * 0.99 and StairPan.down_turn_scrub(-1.0) == 0.0 and is_equal_approx(StairPan.down_turn_scrub(2.0), StairPan.DOWN_TURN_DIAG_SPAN), "...the side view ends just under its span, and the fraction is clamped either side")
	var dturn_in_range := true
	var dturn_up := true
	var dq := 0.0
	var dlast := -1.0
	var dlast_pose := ""
	while dq <= 1.0:
		var dsc: float = StairPan.down_turn_scrub(dq)
		if dsc < 0.0 or dsc >= 1.0:
			dturn_in_range = false
		var dpz: String = StairPan.down_turn_pose(dq)
		if dpz == dlast_pose and dsc < dlast - 0.000001:
			dturn_up = false
		dlast = dsc
		dlast_pose = dpz
		dq += 0.003
	check(dturn_in_range and dturn_up, "the descent's fraction is always in [0, 1) and never falls within a stretch")
	check(dshare > 0.0 and dshare < 0.5 and StairPan.DOWN_TURN_SIDE_SPAN > 0.0 and StairPan.DOWN_TURN_SIDE_SPAN <= 1.0 and StairPan.DOWN_TURN_DIAG_SPAN > 0.0 and StairPan.DOWN_TURN_DIAG_SPAN <= 1.0, "the descent's dials make sense: the front three-quarter view is the SHORTER stretch, at the END of the walk, each span a real part of its strip (share %.2f, spans %.2f / %.2f)" % [dshare, StairPan.DOWN_TURN_SIDE_SPAN, StairPan.DOWN_TURN_DIAG_SPAN])
	check(dshare * StairPan.TURN_TIME <= 0.2, "...and it is quick: the front three-quarter view is on screen for at most a fifth of a second (%.3f s)" % (dshare * StairPan.TURN_TIME))
	check(StairPan.DOWN_TURN_POSE_TTL > 0.1, "...its pose is held longer than a tenth of a second, so it never lapses between two asks (%.2f s)" % StairPan.DOWN_TURN_POSE_TTL)
	# THE GROUND A STRETCH COVERS: a strip that plays through `span` of its loop while the body walks `ground` px should cover about the ground its loop was drawn for (a loop's ground = the strip's design speed x its length in
	# seconds, walk.json) - a stretch that plays more or less of a strip than its walk is long makes the feet slide. Derived from the files, never pinned to the numbers the dials happen to hold: the span follows the walk.
	var walks = JSON.parse_string(FileAccess.get_file_as_string("res://assets/players/joe_v2/walk.json"))
	var ground_known: bool = walks is Dictionary and walks.has("walks") and walks["walks"].has("e") and walks["walks"].has("se2")
	var loop_e := 0.0
	var loop_se2 := 0.0
	if ground_known:
		var we: Dictionary = walks["walks"]["e"]
		var wse: Dictionary = walks["walks"]["se2"]
		loop_e = float(we["design_speed"]) * float(we["frames"]) / float(we["fps"])
		loop_se2 = float(wse["design_speed"]) * float(wse["frames"]) / float(wse["fps"])
	check(ground_known and loop_e > 20.0 and loop_se2 > 20.0, "the strips' loops are known (the side view's %.1f px, the plain walk's %.1f px: walk.json's design speed x its length)" % [loop_e, loop_se2])
	var landings: Array = [absf(StairPan.SPAWN_RIGHT_TOP.x - StairPan.SPAWN_RIGHT_BOTTOM.x), absf(StairPan.SPAWN_LEFT_BOTTOM.x - StairPan.SPAWN_LEFT_TOP.x)]
	var ground_msg := ""
	var ground_all := ground_known
	for ln in landings:
		var want_up_side: float = (1.0 - StairPan.UP_TURN_DIAG_SHARE) * float(ln) / maxf(loop_e, 0.001)
		var want_down_side: float = (1.0 - dshare) * float(ln) / maxf(loop_e, 0.001)
		var want_down_diag: float = dshare * float(ln) / maxf(loop_se2, 0.001)
		for pair in [["the climb's side view", StairPan.UP_TURN_SIDE_SPAN, want_up_side], ["the descent's side view", StairPan.DOWN_TURN_SIDE_SPAN, want_down_side], ["the descent's front three-quarter view", StairPan.DOWN_TURN_DIAG_SPAN, want_down_diag]]:
			if absf(float(pair[1]) - float(pair[2])) > 0.2 * float(pair[2]):
				ground_all = false
				ground_msg += " [%s: span %.3f, the ground says %.3f over a %.0f px landing]" % [pair[0], float(pair[1]), float(pair[2]), float(ln)]
	check(ground_all, "...and each stretch's span is the ground it covers over its strip's loop, within a fifth - the climb's side view, the descent's side view and its front three-quarter view, over both ends' landings (the climb's back three-quarter view has no loop of its own to measure against)%s" % ground_msg)


func _test_stairs_clip_wiring() -> void:
	print("[Joe's stairs clips on his overlay, and the pan's beats asking for them]")
	var p := _joe()
	var spr: AnimatedSprite2D = p.get_node("AnimatedSprite2D")
	var ov = p.get_node_or_null("HandDrawnOverlay")
	check(ov != null, "Joe has the overlay")
	if ov == null:
		p.free()
		return
	for nm in ["stairs_up", "stairs_down"]:
		check(ov.sprite_frames.has_animation(nm) and ov.sprite_frames.get_frame_count(nm) == 8, "the overlay has %s as an 8-frame strip (%d)" % [nm, ov.sprite_frames.get_frame_count(nm) if ov.sprite_frames.has_animation(nm) else -1])
		check(ov._drive_of(StringName(nm)) == "scrub", "...driven by an exact fraction, not a clock (%s)" % ov._drive_of(StringName(nm)))
	var walks = JSON.parse_string(FileAccess.get_file_as_string("res://assets/players/joe_v2/walk.json"))
	var side_frames: int = int(walks["walks"]["e"]["frames"]) if walks is Dictionary else -1
	check(ov.sprite_frames.has_animation("walk_up_diag") and ov.sprite_frames.get_frame_count("walk_up_diag") == 8, "the overlay has the back three-quarter walk (clips.json's walk_up_diag) as an 8-frame strip")
	check(ov.sprite_frames.has_animation("walk_side") and side_frames > 0 and ov.sprite_frames.get_frame_count("walk_side") == side_frames, "...and the side-profile walk (walk.json's \"e\") as the pose walk_side, all %d of its frames" % side_frames)
	check(ov.sprite_frames.has_animation("walk") and ov.sprite_frames.get_frame_count("walk") != side_frames or PlayerRig.joe_walk == "e", "...beside the game's own walk, which is a different strip (the 3/4 view), and was not touched")
	var plain_n: int = ov.sprite_frames.get_frame_count("walk") if ov.sprite_frames.has_animation("walk") else -1
	var dd_n: int = ov.sprite_frames.get_frame_count("walk_down_diag") if ov.sprite_frames.has_animation("walk_down_diag") else -1
	check(plain_n == 8 and dd_n == plain_n, "the overlay has the plain walk's own strip (his front three-quarter view, %d frames) beside it as the pose walk_down_diag (%d frames): the descent's turn ends in it" % [plain_n, dd_n])
	var same_frames: bool = dd_n > 0 and dd_n == plain_n
	if same_frames:
		for k in plain_n:
			var ia: Image = ov.sprite_frames.get_frame_texture("walk_down_diag", k).get_image()
			var ib: Image = ov.sprite_frames.get_frame_texture("walk", k).get_image()
			if ia.get_data() != ib.get_data():
				same_frames = false
	check(same_frames, "...frame for frame the very pixels of the walk (not another strip under its name)")
	# a fraction reaches the overlay through PlayerRig.set_pose, and the overlay draws the frame it names
	spr.play("idle")
	check(PlayerRig.set_pose(spr, "stairs_down", 3.0, 0.5) and ov.pose == &"stairs_down" and is_equal_approx(ov._pose_scrub, 0.5), "PlayerRig.set_pose hands the pose AND the fraction to the overlay")
	var table := [[0.0, 0], [0.12, 0], [0.126, 1], [0.25, 2], [0.4999, 3], [0.5, 4], [0.7, 5], [0.99, 7]]
	for pair in table:
		ov.set_pose(&"stairs_down", 3.0, float(pair[0]))
		ov._process(0.0)
		check(ov.animation == &"stairs_down" and ov.frame == int(pair[1]), "a fraction of %.4f draws frame %d of the strip (%d)" % [float(pair[0]), int(pair[1]), ov.frame])
	ov.set_pose(&"stairs_up", 3.0, 0.5)
	ov._process(0.0)
	check(ov.animation == &"stairs_up" and ov.frame == 4 and not ov.is_playing(), "the back view's strip is scrubbed the same way, and paused on that frame (frame %d)" % ov.frame)
	for pair in [[0.0, 0], [0.11, 0], [0.12, 1], [0.5, 4], [0.999, side_frames - 1]]:
		ov.set_pose(&"walk_side", 3.0, float(pair[0]))
		ov._process(0.0)
		check(ov.animation == &"walk_side" and ov.frame == int(pair[1]) and not ov.is_playing(), "the side view's strip is scrubbed too: a fraction of %.3f draws frame %d of its %d (%d)" % [float(pair[0]), int(pair[1]), side_frames, ov.frame])
	for pair in [[0.0, 0], [0.12, 0], [0.126, 1], [0.5, 4], [0.7, 5], [0.999, 7]]:
		ov.set_pose(&"walk_down_diag", 3.0, float(pair[0]))
		ov._process(0.0)
		check(ov.animation == &"walk_down_diag" and ov.frame == int(pair[1]) and not ov.is_playing(), "the front three-quarter view's strip is scrubbed too: a fraction of %.3f draws frame %d of its 8 (%d)" % [float(pair[0]), int(pair[1]), ov.frame])
	PlayerRig.set_pose(spr, "stairs_up", 3.0)
	check(ov._pose_scrub == -1.0, "(asked without a fraction, a clip plays on its own clock: the default stays -1)")
	check(PlayerRig.set_pose(spr, "") and ov.pose == &"", "an empty name clears the pose")
	# a pose lapses by itself when nobody asks again - counted in ENGINE time, a long frame costing at most POSE_STEP_MAX of it (the capture of the first turn flashed the plain walk on the frame a new strip was first drawn, when the
	# lapse was counted in wall-clock time and that frame took longer than the pose's life)
	ov.set_pose(&"stairs_up", 0.12, 0.5)
	ov._process(10.0)
	check(ov.pose == &"stairs_up", "a pose asked for with a life of 0.12 s survives ONE very long frame (a hitch, a first draw, a slow capture): a frame counts for at most %.2f s" % HandDrawnOverlay.POSE_STEP_MAX)
	ov._process(0.02)
	ov._process(0.02)
	check(ov.pose == &"stairs_up", "...and ordinary frames take it down only as the time passes (0.12 s left of 0.12 s after one long frame of at most 0.05 s and two of 0.02 s: %.3f)" % ov._pose_left)
	ov._process(0.05)
	ov._process(0.05)
	check(ov.pose == &"", "...until it lapses on its own (%.3f s left)" % ov._pose_left)
	ov.set_pose(&"stairs_up", 0.25, 0.5)
	for i in 40:
		ov._process(0.005)
		ov.set_pose(&"stairs_up", 0.25, 0.5)
	check(ov.pose == &"stairs_up", "a pose asked for on every frame never lapses, however many frames go by")
	# the pan's beats: which clip each asks for, at the strip's first frame. A flight names its VIEW (round 53p: the floor it is on decides it, not the way it goes)
	StairPan._play_walk(spr, 0.0, "up", StairPan.STAIRS_BACK_POSE)
	check(ov.pose == &"stairs_up" and ov._pose_scrub == 0.0, "_play_walk 'up' naming the back view asks for the back view's clip at its first frame (%s, %.2f)" % [String(ov.pose), ov._pose_scrub])
	StairPan._play_walk(spr, 0.0, "up", StairPan.STAIRS_FRONT_POSE)
	check(ov.pose == &"stairs_down" and ov._pose_scrub == 0.0, "...a flight UP can be the front view (the climb's upper floor: he comes out toward the camera), so the way it goes does not pick the view (%s, %.2f)" % [String(ov.pose), ov._pose_scrub])
	StairPan._play_walk(spr, 0.0, "down", StairPan.STAIRS_BACK_POSE)
	check(ov.pose == &"stairs_up" and ov._pose_scrub == 0.0, "...and a flight DOWN the back view (the descent's upper floor: he walks into the stairwell) (%s, %.2f)" % [String(ov.pose), ov._pose_scrub])
	StairPan._play_walk(spr, 0.0, "down", StairPan.STAIRS_FRONT_POSE)
	check(ov.pose == &"stairs_down" and ov._pose_scrub == 0.0, "...and a flight down the front view (%s, %.2f)" % [String(ov.pose), ov._pose_scrub])
	check(not spr.flip_h, "...and the flights are never mirrored on their way in (a flight's direction is 0)")
	StairPan._play_walk(spr, 0.0, "up")
	check(ov.pose == &"" and ov._pose_scrub == -1.0, "a flight that names no view asks for none (the plain walk): the direction alone picks nothing, so a flight added without its view shows up in the crossings' checks (%s)" % String(ov.pose))
	spr.flip_h = true
	check(StairPan._hold_stairs_pose(spr, StairPan.STAIRS_BACK_POSE) and ov.pose == &"stairs_up" and ov._pose_scrub == 0.0 and not spr.flip_h, "the descent's approach holds his back view at its first frame and unmirrored, however he was facing (%s, %.2f, flip %s)" % [String(ov.pose), ov._pose_scrub, str(spr.flip_h)])
	check(not StairPan._hold_stairs_pose(null, StairPan.STAIRS_BACK_POSE), "...and holds nothing for a missing sprite")
	var other_holder := Node2D.new()
	var other_spr := AnimatedSprite2D.new()
	other_holder.add_child(other_spr)
	add_child(other_holder)
	other_spr.flip_h = true
	check(not StairPan._hold_stairs_pose(other_spr, StairPan.STAIRS_BACK_POSE) and other_spr.flip_h, "another character (no overlay) is left exactly as it was: nothing held, its facing not touched")
	other_holder.free()
	StairPan._play_walk(spr, 120.0, "turn")
	check(ov.pose == &"walk_up_diag" and ov._pose_scrub == 0.0 and not spr.flip_h, "_play_walk 'turn' to the right asks for the three-quarter view at its first frame, facing right - NE (%s, %.2f, flip %s)" % [String(ov.pose), ov._pose_scrub, str(spr.flip_h)])
	StairPan._play_walk(spr, -120.0, "turn")
	check(ov.pose == &"walk_up_diag" and ov._pose_scrub == 0.0 and spr.flip_h, "...and to the left, mirrored - NW (%s, %.2f, flip %s)" % [String(ov.pose), ov._pose_scrub, str(spr.flip_h)])
	StairPan._play_walk(spr, -120.0, "turn_down")
	check(ov.pose == &"walk_side" and ov._pose_scrub == 0.0 and spr.flip_h, "_play_walk 'turn_down' to the left (the right-end stairwell's landing walk) asks for his side view at its first frame, facing left - W (%s, %.2f, flip %s)" % [String(ov.pose), ov._pose_scrub, str(spr.flip_h)])
	StairPan._play_walk(spr, 120.0, "turn_down")
	check(ov.pose == &"walk_side" and ov._pose_scrub == 0.0 and not spr.flip_h, "...and to the right (the left-end stairwell's), facing right - E (%s, %.2f, flip %s)" % [String(ov.pose), ov._pose_scrub, str(spr.flip_h)])
	check(PlayerRig.stairs_anim(spr, "turn_down") == "walk" and PlayerRig.stairs_anim(spr, "turn") == "walk", "(the template sprite itself plays its own walk under both turns: only the overlay's drawing is chosen)")
	StairPan._play_walk(spr, 120.0, "")
	check(ov.pose == &"" and ov._pose_scrub == -1.0 and not spr.flip_h, "the walk across the landing of a DESCENT (no mode) clears the pose and plays as it did (%s)" % String(ov.pose))
	StairPan._play_walk(spr, -120.0, "")
	check(spr.flip_h and ov.pose == &"", "...mirrored for a walk to the left")
	StairPan._play_walk(spr, 0.0, "down", StairPan.STAIRS_FRONT_POSE)
	StairPan._play_idle(spr)
	check(ov.pose == &"", "_play_idle clears a stairs pose at once")
	p.free()
	await get_tree().process_frame


func _test_flight_driver() -> void:
	print("[a flight scrubs the figure with the body, inside its own tween]")
	var body := Node2D.new()
	add_child(body)
	body.global_position = Vector2(100.0, 400.0)
	var sprite := AnimatedSprite2D.new()
	body.add_child(sprite)
	var stub := StubOverlay.new()
	stub.name = "HandDrawnOverlay"
	stub.body = body
	stub.sprite = sprite
	body.add_child(stub)
	var serial0: int = int(StairPan.last_flight.get("serial", 0))
	var tw: Tween = StairPan._stagger_y(body, 400.0, 448.0, sprite, StairPan.STAIRS_FRONT_POSE)         # three steps down, in the front view
	var lf: Dictionary = StairPan.last_flight
	check(int(lf.get("serial", -1)) == serial0 + 1 and lf.get("pose") == StairPan.STAIRS_FRONT_POSE and is_equal_approx(float(lf.get("from_y", -1.0)), 400.0) and is_equal_approx(float(lf.get("to_y", -1.0)), 448.0) and int(lf.get("steps", -1)) == 3, "a flight that drives the figure records its steps for the test to read: a new serial, its pose, from, to and the step count (%s)" % str(lf))
	await tw.finished
	var at_finish: int = stub.calls.size()
	check(is_equal_approx(body.global_position.y, 448.0), "a three-step flight ends on its last step (%.2f)" % body.global_position.y)
	check(at_finish >= 6, "the overlay was asked for the pose on the frames of every move (%d asks)" % at_finish)
	var named := true
	var held := true
	var exact := true
	var forward := true
	var flips_ok := true
	var saw_mirrored := false
	var saw_plain := false
	var last_scrub := -1.0
	var last_y := NAN
	for c in stub.calls:
		if c[0] != StairPan.STAIRS_FRONT_POSE:
			named = false
		if not is_equal_approx(float(c[1]), StairPan.STAIRS_POSE_TTL):
			held = false
		if float(c[2]) != StairPan.stairs_cycle(float(c[3]), 400.0, 448.0, 3, 1.0):
			exact = false                         # the fraction is the cycle of the body's y AT THE ASK: after the move, never the clock's
		if bool(c[5]) != StairPan.stairs_mirrored(StairPan.STAIRS_FRONT_POSE, float(c[3]), 400.0, 448.0, 3):
			flips_ok = false                      # ...and so is the facing
		if bool(c[5]):
			saw_mirrored = true
		else:
			saw_plain = true
		if not is_nan(last_y) and float(c[3]) < last_y - 0.001:
			forward = false
		last_y = float(c[3])
		last_scrub = float(c[2])
	check(named and held, "...every ask for the pose it was given, held for STAIRS_POSE_TTL")
	check(exact, "...and every fraction was the cycle of the body's y at that very ask (the move had been made), a pass per step for the front view")
	check(forward, "...the body only ever went the one way")
	check(last_scrub == 0.0 and is_equal_approx(last_y, 448.0), "...and the last ask was at the last step: three steps of a pass each end on the first frame (%.3f at y %.2f)" % [last_scrub, last_y])
	check(flips_ok and saw_mirrored and saw_plain, "...and the figure was mirrored for exactly the steps the pure function says - plain, mirrored, plain - at every ask (mirrored seen %s, plain seen %s)" % [str(saw_mirrored), str(saw_plain)])
	check(not sprite.flip_h, "...and the facing he came in with is back when the flight is over (%s)" % str(sprite.flip_h))
	await get_tree().create_timer(0.4).timeout
	for i in 6:
		await get_tree().process_frame
	check(stub.calls.size() == at_finish, "nothing asked for the pose after the flight finished (%d asks then, %d now) - it cannot re-arm what the walk or idle that follows has cleared" % [at_finish, stub.calls.size()])
	# the facing goes back WHICHEVER step the flight ends on. A FOUR-step flight ends on a mirrored step (plain, mirrored, plain, mirrored): without the restore he would walk on facing the wrong way
	stub.calls.clear()
	body.global_position = Vector2(100.0, 400.0)
	sprite.flip_h = false
	var twm: Tween = StairPan._stagger_y(body, 400.0, 464.0, sprite, StairPan.STAIRS_FRONT_POSE)
	await twm.finished
	check(not stub.calls.is_empty() and bool(stub.calls[stub.calls.size() - 1][5]), "a four-step descent's last step is drawn mirrored (the check below cannot pass on a flight that does not end that way round)")
	check(not sprite.flip_h, "...and the facing he came in with (right) is back all the same (%s)" % str(sprite.flip_h))
	# ...and a flight that comes in FLIPPED gets that facing back: a THREE-step one ends on a plain step, so the restore is the only thing that turns him round again
	stub.calls.clear()
	body.global_position = Vector2(100.0, 400.0)
	sprite.flip_h = true
	var twf: Tween = StairPan._stagger_y(body, 400.0, 448.0, sprite, StairPan.STAIRS_FRONT_POSE)
	await twf.finished
	check(not stub.calls.is_empty() and not bool(stub.calls[0][5]) and not bool(stub.calls[stub.calls.size() - 1][5]), "a three-step descent that came in facing left is drawn plain on its first step and on its last (first ask flip %s, last %s)" % [str(stub.calls[0][5]) if not stub.calls.is_empty() else "none", str(stub.calls[stub.calls.size() - 1][5]) if not stub.calls.is_empty() else "none"])
	check(sprite.flip_h, "...and has its facing back (left) when it ends (%s)" % str(sprite.flip_h))
	sprite.flip_h = false
	# the back view is never mirrored, and its fraction is the cycle of TWO steps
	stub.calls.clear()
	body.global_position = Vector2(100.0, 400.0)
	var twu: Tween = StairPan._stagger_y(body, 400.0, 464.0, sprite, StairPan.STAIRS_BACK_POSE)           # four steps
	await twu.finished
	var up_exact := true
	var up_plain := true
	for c in stub.calls:
		if float(c[2]) != StairPan.stairs_cycle(float(c[3]), 400.0, 464.0, 4, 2.0):
			up_exact = false
		if bool(c[5]):
			up_plain = false
	check(not stub.calls.is_empty() and up_exact and up_plain and float(stub.calls[stub.calls.size() - 1][2]) == 0.0, "a flight up asks for the back view at a pass per TWO steps and never mirrors it (four steps end on the first frame: %.3f)" % (float(stub.calls[stub.calls.size() - 1][2]) if not stub.calls.is_empty() else -1.0))
	# a flight without a pose asks for nothing (the walks along the floor)
	stub.calls.clear()
	body.global_position = Vector2(100.0, 400.0)
	var serial1: int = int(StairPan.last_flight.get("serial", 0))
	var tw2: Tween = StairPan._stagger_y(body, 400.0, 432.0)
	await tw2.finished
	check(stub.calls.is_empty() and is_equal_approx(body.global_position.y, 432.0), "a flight with no pose steps the body and asks the overlay for nothing (%d asks)" % stub.calls.size())
	check(int(StairPan.last_flight.get("serial", 0)) == serial1, "...and does not touch the record of the last flight that drove the figure")
	# a sprite freed mid-flight: no error, the flight still ends (both clips: the front view's end also puts the facing back)
	for pose in [StairPan.STAIRS_BACK_POSE, StairPan.STAIRS_FRONT_POSE]:
		body.global_position = Vector2(100.0, 400.0)
		stub.calls.clear()
		var doomed := AnimatedSprite2D.new()
		body.add_child(doomed)
		stub.sprite = doomed
		var tw3: Tween = StairPan._stagger_y(body, 400.0, 464.0, doomed, pose)
		await get_tree().create_timer(0.2).timeout
		var asks_before: int = stub.calls.size()
		doomed.free()
		await tw3.finished
		check(is_equal_approx(body.global_position.y, 464.0) and stub.calls.size() == asks_before, "%s: a sprite freed mid-flight stops the asks (%d -> %d) and the flight still ends on its last step (%.2f)" % [pose, asks_before, stub.calls.size(), body.global_position.y])
		# ...and the ask itself says no to a sprite or a body that is gone (called direct: a typed parameter would refuse the freed object with an engine error on every frame of the move, which the tween only logs)
		check(not StairPan._scrub_stairs_pose(0.5, doomed, body, pose, 400.0, 464.0, 4) and stub.calls.size() == asks_before, "%s: the scrub of a freed sprite is refused, and asks the overlay for nothing" % pose)
	stub.sprite = sprite
	var asks_now: int = stub.calls.size()
	check(StairPan._scrub_stairs_pose(0.5, sprite, body, StairPan.STAIRS_BACK_POSE, 400.0, 464.0, 4) and stub.calls.size() == asks_now + 1, "the scrub of a live sprite asks the overlay once")
	var gone := Node2D.new()
	add_child(gone)
	gone.free()
	check(not StairPan._scrub_stairs_pose(0.5, sprite, gone, StairPan.STAIRS_BACK_POSE, 400.0, 464.0, 4) and not StairPan._scrub_stairs_pose(0.5, null, body, StairPan.STAIRS_BACK_POSE, 400.0, 464.0, 4), "a freed body, or no sprite at all, is refused too")
	# THE LANDING TURN's ask: the pose and fraction of the body's x along the walk, the facing the walk's
	var turn_cases := [[1162.0, 1201.0, 1162.0], [1162.0, 1201.0, 1162.0 + 39.0 * 0.15], [1162.0, 1201.0, 1162.0 + 39.0 * 0.29], [1162.0, 1201.0, 1162.0 + 39.0 * 0.31], [1162.0, 1201.0, 1162.0 + 39.0 * 0.65], [1162.0, 1201.0, 1201.0], [1162.0, 1201.0, 1500.0], [1162.0, 1201.0, 1000.0],
		[188.0, 148.0, 188.0], [188.0, 148.0, 188.0 - 40.0 * 0.15], [188.0, 148.0, 188.0 - 40.0 * 0.5], [188.0, 148.0, 148.0]]
	var turn_ok := true
	var turn_msg := ""
	for tc in turn_cases:
		stub.calls.clear()
		body.global_position = Vector2(float(tc[2]), 380.0)
		var prog: float = StairPan.turn_progress(float(tc[2]), float(tc[0]), float(tc[1]))
		var asked: bool = StairPan._scrub_turn_pose(0.5, sprite, body, float(tc[0]), float(tc[1]))
		if not asked or stub.calls.size() != 1 or stub.calls[0][0] != StairPan.turn_pose(prog) or not is_equal_approx(float(stub.calls[0][2]), StairPan.turn_scrub(prog)) or not is_equal_approx(float(stub.calls[0][1]), StairPan.UP_TURN_POSE_TTL):
			turn_ok = false
			turn_msg = "%s -> %s" % [str(tc), str(stub.calls)]
	check(turn_ok, "the landing walk's ask is the pose and the fraction of the body's x along it, held for UP_TURN_POSE_TTL - both ends, and a body outside the walk (%s)" % turn_msg)
	# ...and the DESCENT's: the walk runs from the top spawn (beyond the post) to the bottom spawn in the mouth - leftward at the right-end stairwell, rightward at the left end
	var down_cases := [[1201.0, 1162.0, 1201.0], [1201.0, 1162.0, 1201.0 - 39.0 * 0.35], [1201.0, 1162.0, 1201.0 - 39.0 * 0.69], [1201.0, 1162.0, 1201.0 - 39.0 * 0.71], [1201.0, 1162.0, 1201.0 - 39.0 * 0.9], [1201.0, 1162.0, 1162.0], [1201.0, 1162.0, 1300.0], [1201.0, 1162.0, 1000.0],
		[148.0, 188.0, 148.0], [148.0, 188.0, 148.0 + 40.0 * 0.35], [148.0, 188.0, 148.0 + 40.0 * 0.8], [148.0, 188.0, 188.0]]
	var down_ok := true
	var down_msg := ""
	for dc in down_cases:
		stub.calls.clear()
		body.global_position = Vector2(float(dc[2]), 380.0)
		var dprog: float = StairPan.turn_progress(float(dc[2]), float(dc[0]), float(dc[1]))
		var dasked: bool = StairPan._scrub_turn_pose(0.5, sprite, body, float(dc[0]), float(dc[1]), true)
		if not dasked or stub.calls.size() != 1 or stub.calls[0][0] != StairPan.down_turn_pose(dprog) or not is_equal_approx(float(stub.calls[0][2]), StairPan.down_turn_scrub(dprog)) or not is_equal_approx(float(stub.calls[0][1]), StairPan.DOWN_TURN_POSE_TTL):
			down_ok = false
			down_msg = "%s -> %s" % [str(dc), str(stub.calls)]
	check(down_ok, "the descent's ask is the DESCENT's pose and fraction of the body's x along the walk, held for DOWN_TURN_POSE_TTL - both ends, and a body outside the walk (%s)" % down_msg)
	# the same two asks read off LITERALLY (not back out of the pure functions): early in the walk his side view, late his front three-quarter view - and the climb's, with the flag left at its default, the other pair
	var literal_ok := true
	var literal_msg := ""
	for lc in [[0.2, true, "walk_side"], [0.95, true, "walk_down_diag"], [0.1, false, "walk_up_diag"], [0.95, false, "walk_side"]]:
		stub.calls.clear()
		body.global_position = Vector2(1201.0 - 39.0 * float(lc[0]), 380.0)
		if bool(lc[1]):
			StairPan._scrub_turn_pose(0.5, sprite, body, 1201.0, 1162.0, true)
		else:
			StairPan._scrub_turn_pose(0.5, sprite, body, 1201.0, 1162.0)
		if stub.calls.size() != 1 or stub.calls[0][0] != String(lc[2]):
			literal_ok = false
			literal_msg += " [at %.2f of the %s walk: %s]" % [float(lc[0]), "descent's" if bool(lc[1]) else "climb's", str(stub.calls[0][0]) if not stub.calls.is_empty() else "no ask"]
	check(literal_ok, "...literally: the descent asks for his side view at 20%% and his front three-quarter view at 95%%, the climb's walk (the flag at its default) for his back three-quarter view at 10%% and his side view at 95%%%s" % literal_msg)
	var walk_asks: int = stub.calls.size()
	var doomed2 := AnimatedSprite2D.new()
	body.add_child(doomed2)
	doomed2.free()
	check(not StairPan._scrub_turn_pose(0.5, doomed2, body, 1162.0, 1201.0) and not StairPan._scrub_turn_pose(0.5, null, body, 1162.0, 1201.0) and not StairPan._scrub_turn_pose(0.5, sprite, gone, 1162.0, 1201.0) and stub.calls.size() == walk_asks, "...and it is refused for a freed sprite, no sprite and a freed body, asking the overlay for nothing")
	check(not StairPan._scrub_turn_pose(0.5, doomed2, body, 1201.0, 1162.0, true) and not StairPan._scrub_turn_pose(0.5, null, body, 1201.0, 1162.0, true) and not StairPan._scrub_turn_pose(0.5, sprite, gone, 1201.0, 1162.0, true) and stub.calls.size() == walk_asks, "...the descent's the same")
	body.free()
	# another character: a sprite with no overlay beside it
	var body2 := Node2D.new()
	add_child(body2)
	body2.global_position = Vector2(0.0, 300.0)
	var plain := Node2D.new()
	body2.add_child(plain)
	var tw4: Tween = StairPan._stagger_y(body2, 300.0, 252.0, plain, StairPan.STAIRS_BACK_POSE)
	await tw4.finished
	check(is_equal_approx(body2.global_position.y, 252.0), "a character with no overlay climbs the flight as ever (%.2f)" % body2.global_position.y)
	check(StairPan._scrub_turn_pose(0.5, plain, body2, 0.0, 40.0) and StairPan._scrub_turn_pose(0.5, plain, body2, 40.0, 0.0, true) and not PlayerRig.set_pose(plain, StairPan.turn_pose(0.5), 0.2, 0.1), "...and walks the landing as ever, up or down (the ask finds no overlay and says so)")
	body2.free()
	# ...and the same with a REAL sprite (round 53p: a character's sprite is an AnimatedSprite2D; the front view's mirroring - the overlay's strip is ONE foot's step - used to flip it too, step by step, because a flight
	# was driven by the pose it was given and not by whether the figure has a drawing that follows it). The control: that y IS a mirrored place for Joe, so a pass is not an accident of the numbers.
	var body3 := Node2D.new()
	add_child(body3)
	body3.global_position = Vector2(0.0, 464.0)
	var aspr := AnimatedSprite2D.new()
	body3.add_child(aspr)
	check(StairPan.stairs_mirrored(StairPan.STAIRS_FRONT_POSE, 432.0, 464.0, 400.0, 4), "(control) 432 on a 464 -> 400 flight is a place where Joe's front view IS mirrored")
	var tw5: Tween = StairPan._stagger_y(body3, 464.0, 400.0, aspr, StairPan.STAIRS_FRONT_POSE)
	var flipped_frames := 0
	while tw5.is_running():
		await get_tree().process_frame
		if aspr.flip_h:
			flipped_frames += 1
	check(flipped_frames == 0 and not aspr.flip_h and is_equal_approx(body3.global_position.y, 400.0), "another character (a real sprite, no overlay): a front-view flight climbs it and never flips it (%d frames flipped, y %.2f)" % [flipped_frames, body3.global_position.y])
	body3.free()
	await get_tree().process_frame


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
	st["tn_kind"] = "down"                                  # the descent's landing turn (the inverse of the climb's)...
	st["tn_flip_want"] = 1                                  # ...walks out of the wall's side, so LEFT at the right-end stairwell: W, then SW (mirrored)
	st["tn_from"] = player.global_position.x                # ...from where he stood (the walk starts from his own x - the stairwell's trigger here, 1202 - and ends at the arrival spot in the mouth)
	st["tn_to"] = StairPan.SPAWN_RIGHT_BOTTOM.x
	var probe := ArrowProbe.new()
	probe.stairwell = t
	add_child(probe)
	t._use_stairs()
	check(StairPan.panning and player.is_cutscene, "W at the steps starts the pan and takes the controls")
	await _run_crossing(spr, ov, st)
	_verdict(st, "down the stairs")
	_verdict_ceiling(st, "down the stairs")
	_verdict_post(st, "down the stairs (right end)")
	_verdict_stairs_clips(st, "down the stairs", ov, _views("down"), StairPan.STAIRS_BACK_POSE)
	_verdict_turn(st, "down the stairs", "down")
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
		st2["tn_kind"] = "up"
		st2["tn_flip_want"] = 0                               # ...so the landing walk goes RIGHT: NE, then E (not mirrored)
		st2["tn_from"] = player.global_position.x              # ...from where he stood (the mouth) to the wall
		st2["tn_to"] = StairPan.SPAWN_RIGHT_TOP.x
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
		_verdict_stairs_clips(st2, "up the stairs", ov, _views("up"))
		_verdict_turn(st2, "up the stairs", "up")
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
		st4["tn_kind"] = "up"
		st4["tn_flip_want"] = 1                               # ...the landing walk goes LEFT: NW, then W (mirrored)
		st4["tn_from"] = player.global_position.x
		st4["tn_to"] = StairPan.SPAWN_LEFT_TOP.x
		u2._on_body_entered(player)
		u2._use_stairs()
		check(StairPan.panning, "W at the left-end up stairs starts the pan")
		await _run_crossing(spr, ov, st4)
		_verdict(st4, "up the stairs (left end)")
		_verdict_ceiling(st4, "up the stairs (left end)", "his own floor's", 8, "the flight")
		_verdict_post(st4, "up the stairs (left end)")
		_verdict_stairs_clips(st4, "up the stairs (left end)", ov, _views("up"))
		_verdict_turn(st4, "up the stairs (left end)", "up")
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
			st5["tn_kind"] = "down"
			st5["tn_flip_want"] = 0                           # the left-end stairwell's landing walk comes out of the wall's side and goes RIGHT: E, then SE (not mirrored)
			st5["tn_from"] = player.global_position.x
			st5["tn_to"] = StairPan.SPAWN_LEFT_BOTTOM.x
			t2._on_body_entered(player)
			t2._use_stairs()
			check(StairPan.panning, "W at the left-end down stairs starts the pan")
			await _run_crossing(spr, ov, st5)
			_verdict(st5, "down the stairs (left end)")
			_verdict_ceiling(st5, "down the stairs (left end)")
			_verdict_post(st5, "down the stairs (left end)")
			_verdict_stairs_clips(st5, "down the stairs (left end)", ov, _views("down"), StairPan.STAIRS_BACK_POSE)
			_verdict_turn(st5, "down the stairs (left end)", "down")
			check(WorldState.current_floor == 15, "back on floor 15 (%d)" % WorldState.current_floor)
			check(spr.material == null and ov.material == null and not player.is_cutscene, "down the stairs (left end): both clean after the pan and the controls are back")

	# OVER THE BANISTER (and the "press again" bubble the jump answers)
	t = _live_stair(get_tree().current_scene, "down")
	check(t != null and t.banister != null, "floor 15 again: a down stairwell with its banister")
	if t == null or t.banister == null:
		return
	_heal(player)
	player.global_position = Vector2(t.banister_x(), 386.0)
	t._vault_confirm_time = -100.0
	check(not t.vault_banister(), "the first press only warns")
	check(HUD.feedback_pill.visible, "...with a bubble over the head (the check below cannot pass on a bubble that was never shown)")
	var st3 := _new_stats()
	st3["vt_on"] = true                                                      # (his drawn vault, round 53q: read frame by frame)
	st3["vt_left"] = false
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
	_verdict_vault_clips(st3, "over the banister (right end)", false)
	_verdict_no_stairs_clip(st3, "over the banister (right end)")
	check(WorldState.current_floor == 14, "landed on floor 14 (%d)" % WorldState.current_floor)
	check(spr.material == null and ov.material == null and not player.is_cutscene, "over the banister: both clean after the fall and the controls are back")

	# ...AND AT THE LEFT END: floor 14's down stair is at the left end, the jump lands in front of floor 13's left-end up stair (the louvre before the post)
	var t4 = _live_stair(get_tree().current_scene, "down")
	check(t4 != null and t4.banister != null and t4.global_position.x < 600.0, "floor 14: a down stairwell with its banister at the LEFT end")
	if t4 != null and t4.banister != null:
		_heal(player)
		player.global_position = Vector2(t4.banister_x(), 386.0)
		t4._vault_confirm_time = -100.0
		check(not t4.vault_banister(), "the first press at the left end only warns")
		var st6 := _new_stats()
		st6["vt_on"] = true
		st6["vt_left"] = true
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
		_verdict_vault_clips(st6, "over the banister (left end)", true)
		_verdict_no_stairs_clip(st6, "over the banister (left end)")
		check(WorldState.current_floor == 13, "landed on floor 13 (%d)" % WorldState.current_floor)
		check(spr.material == null and ov.material == null and not player.is_cutscene, "over the banister (left end): both clean after the fall and the controls are back")
	WorldState.god_mode = true


## Joe on his feet again (health back to the top, nothing dying): each live vault costs him 1-2 steps of health (`randi_range(VAULT_INJURY_MIN, VAULT_INJURY_MAX)`, the real injury), and what he met earlier in this process (a hit by anything
## on the way) is carried in `WorldState.player_health` - a few of those and the second vault leaves him DYING, hunched in `dying_idle` that his own script asks for every frame: round 53r read that as a pose left on him
## and the next fixtures could not jump. A fixture that reads his pose starts him healthy.
func _heal(p) -> void:
	p.health_state = 0
	WorldState.player_health = 0
	p.is_dying = false
	WorldState.is_dying = false


## Everyone in the tree and what WorldState carries, healthy and not dying (round 53s: the fixtures that jump with god mode OFF leave real injuries behind; the next scene's player is built from what is carried).
func _heal_all() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and "health_state" in p:
			_heal(p)
	WorldState.player_health = 0
	WorldState.is_dying = false
	WorldState.dying_timer = 0.0


## Who gets Joe's own drawing of the banister vault, which side it is drawn for, and where the drop is over (round 53q): the unit checks under the live crossings' frame-by-frame ones.
func _test_vault_math() -> void:
	print("[the banister vault's drawing: who gets it, which side, where the drop is over]")
	var p := _joe()
	var spr: AnimatedSprite2D = p.get_node("AnimatedSprite2D")
	var ov = p.get_node_or_null("HandDrawnOverlay")
	check(ov != null and StairPan.vault_drawn(spr) and StairPan.vault_drawn(p), "Joe with his clips on is drawn by his own vault clips (asked of the sprite and of the player alike)")
	if ov == null:
		p.free()
		return
	for pose in [StairPan.VAULT_STEP_POSE, StairPan.VAULT_UP_POSE, StairPan.VAULT_OVER_POSE]:
		ov.sprite_frames = HandDrawnOverlay.joe_frames("se2", "se", true)
		ov.sprite_frames.remove_animation(pose)
		check(not StairPan.vault_drawn(spr), "...without his '%s' he is not: the vault is drawn only when he has all three (the old crouch and hop otherwise)" % pose)
	ov.sprite_frames = HandDrawnOverlay.joe_frames("se2", "se", false)
	check(not StairPan.vault_drawn(spr), "...nor with his clips off")
	check(not StairPan.vault_land_drawn(spr), "...and no landing of his either")
	# his landing is drawn on its own strip: independent of the climb's and the drop's (one taken away leaves the other)
	ov.sprite_frames = HandDrawnOverlay.joe_frames("se2", "se", true)
	check(StairPan.vault_land_drawn(spr) and StairPan.vault_land_drawn(p), "Joe with his clips on lands by his own drawing (asked of the sprite and of the player alike)")
	ov.sprite_frames.remove_animation(StairPan.VAULT_LAND_POSE)
	check(not StairPan.vault_land_drawn(spr) and StairPan.vault_drawn(spr), "...without his landing's strip he is not, and the climb and the drop are still his own")
	ov.sprite_frames = HandDrawnOverlay.joe_frames("se2", "se", true)
	ov.sprite_frames.remove_animation(StairPan.VAULT_UP_POSE)
	check(StairPan.vault_land_drawn(spr) and not StairPan.vault_drawn(spr), "...and without his climb's strip his landing is still drawn (the old hop, then his landing)")
	var bare := Node2D.new()
	var bare_spr := AnimatedSprite2D.new()
	bare.add_child(bare_spr)
	add_child(bare)
	check(not StairPan.vault_drawn(bare_spr) and not StairPan.vault_drawn(bare) and not StairPan.vault_drawn(null), "...and a figure with no overlay at all (another character) is not")
	check(not StairPan.vault_land_drawn(bare_spr) and not StairPan.vault_land_drawn(bare) and not StairPan.vault_land_drawn(null), "...nor is it landed by a drawing of his (round 53r)")
	bare.free()
	# which side: his strips are drawn for a right-hand well and mirrored for a left-hand one - where the post's limit is on the left
	check(StairPan.vault_at_left_end(StairPan.SPAWN_LEFT_BOTTOM.x) and not StairPan.vault_at_left_end(StairPan.SPAWN_RIGHT_BOTTOM.x), "a jump from the left-hand arrival spot (x %.0f) is over a left-hand banister, one from the right-hand spot (x %.0f) is not" % [StairPan.SPAWN_LEFT_BOTTOM.x, StairPan.SPAWN_RIGHT_BOTTOM.x])
	var agree := true
	for x in [60.0, 188.0, 400.0, 575.0, 576.0, 700.0, 1162.0, 1300.0]:
		var band: Vector2 = StairPan._post_band(x, 1.0, 2.0)                 # a right-end body is limited on its max side (band.y is the edge), a left-end one on its min side
		if (band.y < 100000.0) == StairPan.vault_at_left_end(x):
			agree = false
	check(agree, "...and that side test is the post's (`_post_band`) at every x: the strips are mirrored exactly where the post is on the left")
	# where the drop is over: from `vault_swap_y` the upright figure he lands as - and the drop's last frame - is wholly below the rail's top line, measured on the live overlay (not from numbers copied out of the art)
	ov.sprite_frames = HandDrawnOverlay.joe_frames("se2", "se", true)
	spr.play("idle")
	ov._process(0.0)
	var s: float = absf(ov.scale.y)
	var cell_top: float = ov.global_position.y - 54.0 * s - p.global_position.y        # the cell's top edge from the body's origin (-76 at rest)
	var idle_top := 108
	for i in ov.sprite_frames.get_frame_count("idle"):
		ov.animation = "idle"
		ov.frame = i
		for c in _cols(ov)[0]:
			if c >= 0:
				idle_top = mini(idle_top, c)
	var above: float = -(cell_top + float(idle_top) * s)                                # the idle's top, above the origin
	# his landing (round 53r): its length is the strip's own (9 frames at 16 fps), and it starts and ends STANDING as tall as the idle - the hand-over from the idle (the fall) into it, and from it back to the idle (the scene), shows no jump
	var n_land: int = ov.sprite_frames.get_frame_count(StairPan.VAULT_LAND_POSE)
	var strip_time: float = float(n_land) / ov.sprite_frames.get_animation_speed(StairPan.VAULT_LAND_POSE)
	check(absf(StairPan.VAULT_LAND_DRAWN_TIME - strip_time) < 0.05, "VAULT_LAND_DRAWN_TIME (%.2f s) is the landing strip's own length (%d frames at %.0f fps = %.2f s)" % [StairPan.VAULT_LAND_DRAWN_TIME, n_land, ov.sprite_frames.get_animation_speed(StairPan.VAULT_LAND_POSE), strip_time])
	var land_tops: Array = []
	for i in [0, n_land - 1]:
		ov.animation = StairPan.VAULT_LAND_POSE
		ov.frame = i
		var lt := 108
		for c in _cols(ov)[0]:
			if c >= 0:
				lt = mini(lt, c)
		land_tops.append(lt)
	check(absi(land_tops[0] - idle_top) <= 3 and absi(land_tops[1] - idle_top) <= 3, "...and it starts and ends standing as tall as the idle (its crowns at rows %d and %d of 108, the idle's at %d)" % [land_tops[0], land_tops[1], idle_top])
	check(StairPan.VAULT_UPRIGHT_TOP >= above - 0.01 and StairPan.VAULT_UPRIGHT_TOP <= above + 2.0, "VAULT_UPRIGHT_TOP (%.1f) is the upright idle's top above the body's origin as the live overlay draws it (%.1f)" % [StairPan.VAULT_UPRIGHT_TOP, above])
	check(StairPan.vault_swap_y() - above >= StairPan.VAULT_RAIL_TOP - 0.01, "...so from vault_swap_y (%.1f) the whole of the idle is below the rail's top line (its crown at y %.1f, the line at %.1f)" % [StairPan.vault_swap_y(), StairPan.vault_swap_y() - above, StairPan.VAULT_RAIL_TOP])
	ov.animation = StairPan.VAULT_OVER_POSE
	ov.frame = ov.sprite_frames.get_frame_count(StairPan.VAULT_OVER_POSE) - 1
	var over_top := 108
	for c in _cols(ov)[0]:
		if c >= 0:
			over_top = mini(over_top, c)
	var over_crown: float = StairPan.vault_swap_y() + cell_top + float(over_top) * s
	check(over_crown >= StairPan.VAULT_RAIL_TOP - 0.01, "...and so is the drop's last frame, drawn on the body at that y (its crown at y %.1f): it is hidden before the strip ends, never cut in view" % over_crown)
	check(StairPan.vault_swap_y() > StairPan.VAULT_RAIL_TOP and StairPan.vault_swap_y() < StairPan.VAULT_OPENING_TOP + StairPan.FLOOR_BAND_H, "...and the swap is made inside the hidden band (rail %.0f < %.1f < the floor below's opening %.0f)" % [StairPan.VAULT_RAIL_TOP, StairPan.vault_swap_y(), StairPan.VAULT_OPENING_TOP + StairPan.FLOOR_BAND_H])
	_test_vault_fall_math(p, spr, ov, idle_top)
	p.free()


## The landing of a fall that HURTS (round 53s): who is dealt it, the slide that keeps the sitting figure off the wall's side of the post, and the strip's own geometry held to it - measured on the real strip's pixels (not on numbers copied out
## of the art), at BOTH stairwells: the strip is unmirrored at both (the live idle after arrival faces right at either), so at a right-hand well it is its right side that reaches toward the post and at a left-hand well its left side.
func _test_vault_fall_math(p, spr, ov, idle_top: int) -> void:
	var god_was: bool = WorldState.god_mode
	WorldState.god_mode = false
	check(StairPan.vault_hurts(1) and StairPan.vault_hurts(2) and not StairPan.vault_hurts(0), "the backside landing: a jump hurts for any injury above 0 (1 and 2 do, 0 does not) outside god mode")
	WorldState.god_mode = true
	check(not StairPan.vault_hurts(1) and not StairPan.vault_hurts(2), "...and never in god mode (`_vault_land` applies no damage there, so none is drawn)")
	# who is dealt which landing: the fall when it hurts and he has the strip, else the squat when he has that, else none (the old crouch and squash)
	ov.sprite_frames = HandDrawnOverlay.joe_frames("se2", "se", true)
	WorldState.god_mode = false
	check(StairPan.vault_land_pose_for(spr, 1) == StairPan.VAULT_FALL_POSE and StairPan.vault_land_pose_for(p, 2) == StairPan.VAULT_FALL_POSE, "Joe with his clips on, hurt by the fall, lands on his backside (asked of the sprite and of the player alike)")
	check(StairPan.vault_land_pose_for(spr, 0) == StairPan.VAULT_LAND_POSE, "...a fall that does not hurt (injury 0) is the squat")
	WorldState.god_mode = true
	check(StairPan.vault_land_pose_for(spr, 2) == StairPan.VAULT_LAND_POSE, "...and so is one in god mode, whatever was rolled (no hurt is applied, so none is drawn)")
	WorldState.god_mode = false
	ov.sprite_frames.remove_animation(StairPan.VAULT_FALL_POSE)
	check(StairPan.vault_land_pose_for(spr, 1) == StairPan.VAULT_LAND_POSE, "...without his backside strip a hurt fall is the squat")
	ov.sprite_frames.remove_animation(StairPan.VAULT_LAND_POSE)
	check(StairPan.vault_land_pose_for(spr, 1) == "" and StairPan.vault_land_pose_for(spr, 0) == "", "...and without either strip the old crouch and squash (no pose asked for)")
	ov.sprite_frames = HandDrawnOverlay.joe_frames("se2", "se", true)
	ov.sprite_frames.remove_animation(StairPan.VAULT_LAND_POSE)
	check(StairPan.vault_land_pose_for(spr, 1) == StairPan.VAULT_FALL_POSE and StairPan.vault_land_pose_for(spr, 0) == "", "...and with the backside strip alone it is drawn when it hurts and the old way when it does not (no squat to fall back on)")
	var bare := Node2D.new()
	var bare_spr := AnimatedSprite2D.new()
	bare.add_child(bare_spr)
	add_child(bare)
	check(StairPan.vault_land_pose_for(bare_spr, 1) == "" and StairPan.vault_land_pose_for(bare, 1) == "" and StairPan.vault_land_pose_for(null, 1) == "", "...and a figure with no overlay at all (another character) is dealt none of them")
	bare.free()
	WorldState.god_mode = god_was
	# the slide: nothing at the touchdown and nothing on the last frame (he is back on the arrival spot for the live scene), the whole of it on the plateau between, never outside 0..1, rising in the first part and falling in the last
	check(StairPan.vault_fall_slide(0.0) == 0.0 and StairPan.vault_fall_slide(1.0) == 0.0, "the slide is nothing at the touchdown (%.3f) and nothing on the strip's last frame (%.3f)" % [StairPan.vault_fall_slide(0.0), StairPan.vault_fall_slide(1.0)])
	check(StairPan.vault_fall_slide(StairPan.VAULT_FALL_SLIDE_OUT) == 1.0 and StairPan.vault_fall_slide(0.5) == 1.0 and StairPan.vault_fall_slide(StairPan.VAULT_FALL_SLIDE_BACK) == 1.0, "...the whole of it from %.2f of the strip to %.2f" % [StairPan.VAULT_FALL_SLIDE_OUT, StairPan.VAULT_FALL_SLIDE_BACK])
	var inside := true
	for i in 101:
		var v: float = StairPan.vault_fall_slide(float(i) / 100.0)
		if v < 0.0 or v > 1.0:
			inside = false
	check(inside, "...never below 0 or above 1 of it")
	check(StairPan.vault_fall_slide(0.05) < StairPan.vault_fall_slide(0.15) and StairPan.vault_fall_slide(0.15) < StairPan.vault_fall_slide(0.24) and StairPan.vault_fall_slide(0.75) > StairPan.vault_fall_slide(0.85) and StairPan.vault_fall_slide(0.85) > StairPan.vault_fall_slide(0.97), "...growing over the first part and shrinking over the last")
	# the geometry, measured on the strip
	ov.sprite_frames = HandDrawnOverlay.joe_frames("se2", "se", true)
	spr.play("idle")
	ov._process(0.0)
	var s: float = absf(ov.scale.x)
	var lim_r: float = StairPan.DOWN_POST_X_RIGHT - StairPan.SPAWN_RIGHT_BOTTOM.x      # how far the post's limit is from the body at a right-hand stairwell
	var lim_l: float = StairPan.SPAWN_LEFT_BOTTOM.x - StairPan.DOWN_POST_X_LEFT        # ...and at a left-hand one
	var n: int = ov.sprite_frames.get_frame_count(StairPan.VAULT_FALL_POSE)
	var worst := -1000.0
	var worst_bare := -1000.0
	var worst_at := ""
	var crowns: Array = []
	for i in n:
		ov.animation = StairPan.VAULT_FALL_POSE
		ov.frame = i
		var cols: Array = _cols(ov)
		var tops: PackedInt32Array = cols[0]
		var half: float = float(tops.size()) * 0.5
		var cmin: int = tops.size()
		var cmax := -1
		var crown := 108
		for c in tops.size():
			if tops[c] >= 0:
				cmin = mini(cmin, c)
				cmax = maxi(cmax, c)
				crown = mini(crown, tops[c])
		if i == 0 or i == n - 1:
			crowns.append(crown)
		for end in 2:                                                                  # 0: the right-hand stairwell (the post on the right), 1: the left-hand one
			var toward: float = (float(cmax) + 1.0 - half) * s if end == 0 else (half - float(cmin)) * s      # how far the figure's pixels reach toward the post, from the body
			var lim: float = lim_r if end == 0 else lim_l
			for k in [0.001, 0.5, 0.999]:
				if i == 1 and k == 0.001:
					continue                                                           # (the tip frame's first instant, 1/9 of the strip in: the slide has covered half of it; the hard border takes the rest)
				var f: float = (float(i) + k) / float(n)
				var over: float = toward - StairPan.VAULT_FALL_SLIDE * StairPan.vault_fall_slide(f) - lim
				if over > worst:
					worst = over
					worst_at = "frame %d at %.2f of the strip, %s-hand stairwell" % [i, f, "right" if end == 0 else "left"]
				worst_bare = maxf(worst_bare, toward - lim)
	check(worst <= 3.0, "...and with it every frame of the strip stays within 3 px of the post's limit at both stairwells (the worst: %.1f px over, %s)" % [worst, worst_at])
	check(worst_bare > 10.0, "...and without it the strip would reach %.1f px over the post (the check cannot pass on a figure that never was)" % worst_bare)
	check(absi(crowns[0] - idle_top) <= 3 and absi(crowns[1] - idle_top) <= 3, "the backside strip starts and ends standing as tall as the idle (its crowns at rows %d and %d of 108, the idle's at %d): the hand-over from the fall into it, and from it back to the idle, shows no jump" % [crowns[0], crowns[1], idle_top])
	var strip_time: float = float(n) / ov.sprite_frames.get_animation_speed(StairPan.VAULT_FALL_POSE)
	check(StairPan.VAULT_FALL_DRAWN_TIME > strip_time and StairPan.VAULT_FALL_DRAWN_TIME <= 3.0 * strip_time, "VAULT_FALL_DRAWN_TIME (%.2f s) is slower than the strip's own pace (%d frames at %.0f fps = %.2f s: too quick to read a fall, a sit and a getting up) but not by more than three times" % [StairPan.VAULT_FALL_DRAWN_TIME, n, ov.sprite_frames.get_animation_speed(StairPan.VAULT_FALL_POSE), strip_time])


## The OLD vault, for whoever has no drawings of it (another character; Joe with his clips off) - round 53q made the drawn one Joe's alone: the crouch on the rail and the hop, the BODY climbing to the rail itself, no vault pose asked
## for; round 53r his landing is a drawing of its own, kept apart from the climb's and the drop's, so each is run here WITHOUT the strips in `remove` (the old way for that part, the drawn way for the rest). Run as Joe with those
## strips taken off his overlay (the overlay stays, so the same sampler reads the same figure). Round 53s: `hurt` runs the jump with god mode OFF (the real injury, 1-2 steps: a fall that hurts lands on his backside when he has
## that strip, else the squat when he has that); the others run it under god mode (no injury: the squat).
func _test_vault_plain(remove: Array, label: String, hurt: bool = false) -> void:
	print("[the banister vault %s]" % label)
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
	WorldState.god_mode = true
	WorldState.joe_opens = true
	WorldState.current_run = 1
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
	var t = _live_stair(get_tree().current_scene, "down")
	check(ov != null and t != null and t.banister != null, "floor 15: Joe, and a down stairwell with its banister")
	if ov == null or t == null or t.banister == null:
		return
	var climb_drawn: bool = not remove.has(StairPan.VAULT_UP_POSE)
	var squat_drawn: bool = not remove.has(StairPan.VAULT_LAND_POSE)
	var fall_drawn: bool = hurt and not remove.has(StairPan.VAULT_FALL_POSE)
	var want_land: String = StairPan.VAULT_FALL_POSE if fall_drawn else (StairPan.VAULT_LAND_POSE if squat_drawn else "")      # the landing he is dealt: the backside when it hurts and he has it, else the squat, else the old crouch
	_heal(player)                                                            # (and one the live crossings left dying)
	ov.sprite_frames = HandDrawnOverlay.joe_frames(PlayerRig.joe_walk, PlayerRig.joe_run, PlayerRig.joe_clips)      # (the player the group hands back FIRST may be one an earlier run took strips off)
	check(StairPan.vault_drawn(spr) and StairPan.vault_land_drawn(spr), "(with his drawings he would be drawn by them)")
	for pose in remove:
		ov.sprite_frames.remove_animation(pose)
	check(StairPan.vault_drawn(spr) == climb_drawn and StairPan.vault_land_drawn(spr) == squat_drawn, "...and without %s he is drawn as the strips he has say (climb and drop %s, squat landing %s)" % [str(remove), str(climb_drawn), str(squat_drawn)])
	player.global_position = Vector2(t.banister_x(), 386.0)
	t._vault_confirm_time = -100.0
	check(not t.vault_banister(), "the first press only warns")
	var st := _new_stats()
	st["vt_on"] = true                                                       # (armed so that any of his vault drawings being asked for is seen)
	WorldState.god_mode = not hurt                                           # (a fall that hurts needs the real injury: god mode takes the roll away)
	check(t.vault_banister(), "the second press jumps")
	await _run_crossing(spr, ov, st)
	await get_tree().create_timer(StairPan.VAULT_LAND_TIME + 0.1).timeout
	WorldState.god_mode = true
	var want_seq: Array = []
	if climb_drawn:
		want_seq = [StairPan.VAULT_STEP_POSE, StairPan.VAULT_UP_POSE, StairPan.VAULT_OVER_POSE, ""]
	if want_land != "":
		want_seq.append(want_land)
	check(st["vt_seq"] == want_seq and st["vt_flip_wrong"] == 0, "the drawings asked for were exactly the ones he has (%s; wanted %s)" % [str(st["vt_seq"]), str(want_seq)])
	var hop_top: float = StairPan.VAULT_RAIL_TOP - StairPan.VAULT_FEET - StairPan.VAULT_HOP
	if climb_drawn:
		check(st["vt_min_y"] >= 386.0 - StairPan.VAULT_APPROACH - 0.5, "the body never climbed itself (its highest y %.1f): the strip's cells carry the rise" % st["vt_min_y"])
	else:
		check(st["vt_min_y"] <= hop_top + 0.5, "the body climbed onto the rail and hopped itself (its highest y %.1f; the hop's top is %.1f)" % [st["vt_min_y"], hop_top])
	if want_land != "":
		check(st["vt_squash_any"] == 0, "his landing carried the impact, no squash on top (%d frames stretched)" % st["vt_squash_any"])
		var away: float = -1.0                                                  # (the jump is from the right-hand stairwell: the post is on the right, the body is carried to the left)
		check(st["vt_land_slide_wrong"] == 0 and st["vt_land"] >= 20, "...and on every frame of it (%d) the body was exactly where %s puts it (%d frames it was not)" % [st["vt_land"], "the slide of the fraction asked for" if fall_drawn else "standing still", st["vt_land_slide_wrong"]])
		if fall_drawn:
			check(absf(st["vt_land_dx_peak"] - away * StairPan.VAULT_FALL_SLIDE) < 0.5 and absf(st["vt_x_end"] - st["vt_land_base_x"]) < 0.5, "...carried %.1f px away from the post at most and back on the arrival spot (%.2f px off it) when it was over" % [st["vt_land_dx_peak"], st["vt_x_end"] - st["vt_land_base_x"]])
		else:
			check(absf(st["vt_land_dx_peak"]) < 0.5, "...the squat leaves him where he landed (moved %.2f px sideways)" % st["vt_land_dx_peak"])
	else:
		check(st["vt_squash_any"] >= 1 and st["vt_land"] == 0, "the old landing's squash was laid on him (%d frames stretched) and no landing strip was asked for (%d frames)" % [st["vt_squash_any"], st["vt_land"]])
	check(WorldState.current_floor == 14, "...and landed on floor 14 (%d)" % WorldState.current_floor)
	check(spr.material == null and ov.material == null and not player.is_cutscene and not spr.flip_h and st["pose_at_end"] == "", "...both clean after the fall, unmirrored, no pose left on him the frame it ended, the controls back (the pose then: '%s')" % st["pose_at_end"])
	ov.sprite_frames = HandDrawnOverlay.joe_frames(PlayerRig.joe_walk, PlayerRig.joe_run, PlayerRig.joe_clips)      # (all his strips back for whoever runs next)
	_heal_all()                                                              # (and the jump's real injury goes no further: 1-2 steps of health are carried by WorldState into every scene after this one)


## The balcony jump's drawing as pure parts (round 54a): who is drawn by it, which landing he is dealt, where the drop is over, and the dials held to the strips and to the room's own geometry - the unit checks under the live
## drops' frame-by-frame ones.
func _test_balcony_math() -> void:
	print("[the balcony jump's drawing: who gets it, which landing, where the drop is over]")
	var p := _joe()
	var spr: AnimatedSprite2D = p.get_node("AnimatedSprite2D")
	var ov = p.get_node_or_null("HandDrawnOverlay")
	check(ov != null and BalconyPan.jump_drawn(spr) and BalconyPan.jump_drawn(p), "Joe with his clips on is drawn by his own clips for a jump (asked of the sprite and of the player alike)")
	if ov == null:
		p.free()
		return
	for pose in [BalconyPan.JUMP_STEP_POSE, BalconyPan.JUMP_UP_POSE, BalconyPan.JUMP_OVER_POSE]:
		ov.sprite_frames = HandDrawnOverlay.joe_frames(PlayerRig.joe_walk, PlayerRig.joe_run, PlayerRig.joe_clips)
		ov.sprite_frames.remove_animation(pose)
		check(not BalconyPan.jump_drawn(spr), "...without his '%s' he is not: a jump is drawn only when he has all three (the old hop and slide otherwise)" % pose)
	ov.sprite_frames = HandDrawnOverlay.joe_frames(PlayerRig.joe_walk, PlayerRig.joe_run, false)
	check(not BalconyPan.jump_drawn(spr), "...nor with his clips off")
	var bare := Node2D.new()
	var bare_spr := AnimatedSprite2D.new()
	bare.add_child(bare_spr)
	add_child(bare)
	check(not BalconyPan.jump_drawn(bare_spr) and not BalconyPan.jump_drawn(bare) and not BalconyPan.jump_drawn(null), "...and a figure with no overlay at all (another character) is not")
	check(BalconyPan.jump_land_pose(bare_spr, true) == "" and BalconyPan.jump_land_pose(bare, false) == "" and BalconyPan.jump_land_pose(null, true) == "", "...nor is it dealt a landing")
	bare.free()
	# which landing: the fall when it hurts and he has the strip, else the squat when he has that, else none (the touchdown the pan always had)
	ov.sprite_frames = HandDrawnOverlay.joe_frames(PlayerRig.joe_walk, PlayerRig.joe_run, PlayerRig.joe_clips)
	check(BalconyPan.jump_land_pose(spr, true) == BalconyPan.JUMP_FALL_POSE and BalconyPan.jump_land_pose(p, true) == BalconyPan.JUMP_FALL_POSE, "Joe with his clips on, hurt by the jump, lands on his backside (asked of the sprite and of the player alike)")
	check(BalconyPan.jump_land_pose(spr, false) == BalconyPan.JUMP_LAND_POSE, "...a jump that does not hurt lands in the squat")
	ov.sprite_frames.remove_animation(BalconyPan.JUMP_FALL_POSE)
	check(BalconyPan.jump_land_pose(spr, true) == BalconyPan.JUMP_LAND_POSE, "...without his backside strip a hurt jump lands in the squat")
	ov.sprite_frames.remove_animation(BalconyPan.JUMP_LAND_POSE)
	check(BalconyPan.jump_land_pose(spr, true) == "" and BalconyPan.jump_land_pose(spr, false) == "", "...and without either strip the touchdown the pan always had (no pose asked for)")
	ov.sprite_frames = HandDrawnOverlay.joe_frames(PlayerRig.joe_walk, PlayerRig.joe_run, PlayerRig.joe_clips)
	ov.sprite_frames.remove_animation(BalconyPan.JUMP_LAND_POSE)
	check(BalconyPan.jump_land_pose(spr, true) == BalconyPan.JUMP_FALL_POSE and BalconyPan.jump_land_pose(spr, false) == "", "...and with the backside strip alone it is drawn when it hurts and the old way when it does not (no squat to fall back on)")
	# whether the landing is the hurting one: a pending injury, outside god mode (the pan's own rule since the rope's slip)
	var god_was: bool = WorldState.god_mode
	var pending_was: int = WorldState.balcony_pending_injury
	WorldState.god_mode = false
	WorldState.balcony_pending_injury = 1
	var hurts_1: bool = BalconyPan.jump_hurts()
	WorldState.balcony_pending_injury = 2
	var hurts_2: bool = BalconyPan.jump_hurts()
	WorldState.balcony_pending_injury = 0
	var hurts_0: bool = BalconyPan.jump_hurts()
	WorldState.balcony_pending_injury = 2
	WorldState.god_mode = true
	var hurts_god: bool = BalconyPan.jump_hurts()
	WorldState.god_mode = god_was
	WorldState.balcony_pending_injury = pending_was
	check(hurts_1 and hurts_2 and not hurts_0 and not hurts_god, "a jump hurts for any pending injury above 0 (1 and 2 do, 0 does not) outside god mode, and never in it (got %s %s %s %s)" % [str(hurts_1), str(hurts_2), str(hurts_0), str(hurts_god)])
	# the dials against the room's own geometry
	check(BalconyGeo.EDGE_Y < BalconyPan.JUMP_CLIMB_FEET and BalconyPan.JUMP_CLIMB_FEET < BalconyGeo.FEET, "the climb's feet line (%.0f) is a step in front of the railing's foot (%.0f), behind the balcony's own floor line (%.0f)" % [BalconyPan.JUMP_CLIMB_FEET, BalconyGeo.EDGE_Y, BalconyGeo.FEET])
	check(BalconyGeo.RAIL_SCALE <= BalconyPan.JUMP_CLIMB_SCALE and BalconyPan.JUMP_CLIMB_SCALE <= BalconyGeo.SCALE, "...his size there (%.2f) is between the railing's (%.2f) and the balcony's (%.2f)" % [BalconyPan.JUMP_CLIMB_SCALE, BalconyGeo.RAIL_SCALE, BalconyGeo.SCALE])
	var persp: float = lerpf(BalconyGeo.RAIL_SCALE, BalconyGeo.SCALE, (BalconyPan.JUMP_CLIMB_FEET - BalconyGeo.EDGE_Y) / (BalconyGeo.FEET - BalconyGeo.EDGE_Y))
	check(absf(BalconyPan.JUMP_CLIMB_SCALE - persp) < 0.02, "...and it is what the room's perspective gives that feet line (%.3f; the dial is %.2f)" % [persp, BalconyPan.JUMP_CLIMB_SCALE])
	check(is_equal_approx(BalconyPan.JUMP_GRAVITY, 2.0 * BalconyPan.STACK_OFFSET / (BalconyPan.JUMP_TIME * BalconyPan.JUMP_TIME)), "the drop falls as fast as the old slide did - one floor in %.1f s from rest (%.0f px/s², the dial is %.0f)" % [BalconyPan.JUMP_TIME, 2.0 * BalconyPan.STACK_OFFSET / (BalconyPan.JUMP_TIME * BalconyPan.JUMP_TIME), BalconyPan.JUMP_GRAVITY])
	check(BalconyPan.SHRED_TOP < BalconyPan.jump_swap_y() and BalconyPan.jump_swap_y() < BalconyPan.SHRED_BOTTOM, "the swap is made inside the hidden band (railing %.0f < %.1f < the lower doorway's lintel %.0f)" % [BalconyPan.SHRED_TOP, BalconyPan.jump_swap_y(), BalconyPan.SHRED_BOTTOM])
	# where the drop is over, measured on the live overlay (not from numbers copied out of the art): from `jump_swap_y` the upright figure he lands as - and the drop's last frame - is wholly below the railing's top line at his climbing size
	ov.sprite_frames = HandDrawnOverlay.joe_frames(PlayerRig.joe_walk, PlayerRig.joe_run, PlayerRig.joe_clips)
	spr.play("idle")
	ov._process(0.0)
	var s: float = absf(ov.scale.y)
	var cell_top: float = ov.global_position.y - 54.0 * s - p.global_position.y        # the cell's top edge from the body's origin (-76 at rest)
	var idle_top := 108
	for i in ov.sprite_frames.get_frame_count("idle"):
		ov.animation = "idle"
		ov.frame = i
		for c in _cols(ov)[0]:
			if c >= 0:
				idle_top = mini(idle_top, c)
	var above: float = -(cell_top + float(idle_top) * s)                                # the idle's top, above the origin
	check(BalconyPan.JUMP_UPRIGHT_TOP >= above - 0.01 and BalconyPan.JUMP_UPRIGHT_TOP <= above + 2.0, "JUMP_UPRIGHT_TOP (%.1f) is the upright idle's top above the body's origin as the live overlay draws it (%.1f)" % [BalconyPan.JUMP_UPRIGHT_TOP, above])
	var swap: float = BalconyPan.jump_swap_y()
	check(swap - above * BalconyPan.JUMP_CLIMB_SCALE >= BalconyPan.SHRED_TOP - 0.01, "...so from jump_swap_y (%.1f) the whole of the idle at the climb's size is below the railing's top line (its crown at y %.1f, the line at %.1f)" % [swap, swap - above * BalconyPan.JUMP_CLIMB_SCALE, BalconyPan.SHRED_TOP])
	ov.animation = BalconyPan.JUMP_OVER_POSE
	ov.frame = ov.sprite_frames.get_frame_count(BalconyPan.JUMP_OVER_POSE) - 1
	var over_top := 108
	for c in _cols(ov)[0]:
		if c >= 0:
			over_top = mini(over_top, c)
	var over_crown: float = swap + (cell_top + float(over_top) * s) * BalconyPan.JUMP_CLIMB_SCALE
	check(over_crown >= BalconyPan.SHRED_TOP - 0.01, "...and so is the drop's last frame, drawn on the body at that y (its crown at y %.1f): it is hidden before the strip ends, never cut in view" % over_crown)
	# the times against the strips: the climb and the squat at the pace they were drawn at, the fall slower than its strip's own pace (too quick to read a fall, a sit and a getting up) but not by more than three times
	var fps_up: float = ov.sprite_frames.get_animation_speed(BalconyPan.JUMP_UP_POSE)
	var climb_strip: float = float(ov.sprite_frames.get_frame_count(BalconyPan.JUMP_UP_POSE)) / fps_up
	check(absf(BalconyPan.JUMP_CLIMB_TIME - climb_strip) < 0.05, "JUMP_CLIMB_TIME (%.2f s) is the climb strip's own length (%d frames at %.0f fps = %.2f s)" % [BalconyPan.JUMP_CLIMB_TIME, ov.sprite_frames.get_frame_count(BalconyPan.JUMP_UP_POSE), fps_up, climb_strip])
	var fps_land: float = ov.sprite_frames.get_animation_speed(BalconyPan.JUMP_LAND_POSE)
	var squat_strip: float = float(ov.sprite_frames.get_frame_count(BalconyPan.JUMP_LAND_POSE)) / fps_land
	check(absf(BalconyPan.JUMP_SQUAT_TIME - squat_strip) < 0.05, "JUMP_SQUAT_TIME (%.2f s) is the squat strip's own length (%d frames at %.0f fps = %.2f s)" % [BalconyPan.JUMP_SQUAT_TIME, ov.sprite_frames.get_frame_count(BalconyPan.JUMP_LAND_POSE), fps_land, squat_strip])
	var fps_fall: float = ov.sprite_frames.get_animation_speed(BalconyPan.JUMP_FALL_POSE)
	var fall_strip: float = float(ov.sprite_frames.get_frame_count(BalconyPan.JUMP_FALL_POSE)) / fps_fall
	check(BalconyPan.JUMP_FALL_TIME > fall_strip and BalconyPan.JUMP_FALL_TIME <= 3.0 * fall_strip, "JUMP_FALL_TIME (%.2f s) is slower than the backside strip's own pace (%d frames at %.0f fps = %.2f s) but not by more than three times" % [BalconyPan.JUMP_FALL_TIME, ov.sprite_frames.get_frame_count(BalconyPan.JUMP_FALL_POSE), fps_fall, fall_strip])
	# the thud's five takes: all there, all sounds, all the vault's plank impacts (a literal count: the vault's own five)
	var thud_ok: bool = BalconyPan.JUMP_THUDS.size() == 5
	for t in BalconyPan.JUMP_THUDS:
		thud_ok = thud_ok and t is AudioStream and String(t.resource_path).get_file().begins_with("impactPlank_medium_00")
	check(thud_ok, "the jump's thud has the vault's five plank impacts to choose from (%d, all sounds)" % BalconyPan.JUMP_THUDS.size())
	BalconyPan._jump_thud(null)                                              # (a thud asked for nobody, or for a body that stands in no scene, is nothing - not an error: the engine's error line fails the gate)
	var orphan := Node2D.new()
	BalconyPan._jump_thud(orphan)
	check(orphan.get_child_count() == 0 and orphan.get_parent() == null, "a thud for a body in no scene is not made (nothing was added to it)")
	orphan.free()
	p.free()


## The balcony jump's own drawings on a crossing (round 54a; read `_sample_balcony`): the step to the railing, the climb, the drop and the plain idle for the floor below - each fault a mutation of the wiring produces has a check
## of its own, and none can pass on a pose that never showed (the frame counts). `land_pose`: the landing he is dealt ("" = the touchdown the pan always had, after a drawn climb and drop).
func _verdict_balcony_drawn(st: Dictionary, what: String, land_pose: String, hurt: bool) -> void:
	var want_seq: Array = [BalconyPan.JUMP_STEP_POSE, BalconyPan.JUMP_UP_POSE, BalconyPan.JUMP_OVER_POSE, ""]
	if land_pose != "":
		want_seq.append(land_pose)
	var seq: Array = st["bc_seq"].duplicate()
	if land_pose != "" and seq.size() == want_seq.size() + 1 and seq[seq.size() - 1] == "":
		seq.pop_back()                                                       # (the plain idle he ends on: the frame the pan waits for the picture)
	check(seq == want_seq, "%s: his drawings, in order: the back-view walk to the railing, the climb, the drop, the plain idle for the floor below%s, and nothing else between them (%s)" % [what, ", his landing" if land_pose != "" else "", str(st["bc_seq"])])
	check(st["bc_step"] >= 3 and st["bc_step_scrubbed"] == 0, "%s: ...the step to the railing was his walk on its own clock for %d frames (%d of them an exact fraction: it would freeze)" % [what, st["bc_step"], st["bc_step_scrubbed"]])
	check(st["bc_up"] >= 12 and st["bc_up_free"] == 0 and st["bc_up_back"] == 0, "%s: ...the climb was on screen for %d frames, every ask an exact fraction (%d were free) and never backwards (%d)" % [what, st["bc_up"], st["bc_up_free"], st["bc_up_back"]])
	check(st["bc_up_first"] <= 0.1 and st["bc_up_last"] >= 0.9, "%s: ...from the first frame of its strip to the last (%.3f to %.3f)" % [what, st["bc_up_first"], st["bc_up_last"]])
	var climb_y: float = BalconyPan.JUMP_CLIMB_FEET - BalconyGeo.PLAYER_FEET_OFF
	check(st["bc_up_off"] == 0, "%s: ...with the BODY on the climb's spot all through it - x %.0f, y %.1f (%d frames it was not): the strip's cells carry the rise, so it is not counted twice" % [what, st["bc_cx"], climb_y, st["bc_up_off"]])
	check(st["bc_up_scale_wrong"] == 0, "%s: ...at the size the room's perspective gives that feet line (%.2f of his size on the corridor; %d frames not)" % [what, BalconyPan.JUMP_CLIMB_SCALE, st["bc_up_scale_wrong"]])
	check(st["bc_min_y"] >= climb_y - 0.5, "%s: ...and the body never went higher than that spot (its highest y %.1f)" % [what, st["bc_min_y"]])
	check(st["bc_early_armed"] == 0, "%s: ...with the slice OFF for the step and the climb (%d frames it was on): his legs are below the railing's top line for half of it, and he is still on the balcony" % [what, st["bc_early_armed"]])
	check(not is_nan(st["bc_up_bottom"]) and st["bc_up_bottom"] <= BalconyPan.SHRED_TOP, "%s: ...and it ends with the whole of him above the railing's top line (his lowest pixel at y %.1f, the line at %.1f): nothing of him is cut the moment the slice goes on" % [what, st["bc_up_bottom"], BalconyPan.SHRED_TOP])
	check(st["bc_over"] >= 5 and st["bc_over_free"] == 0 and st["bc_over_back"] == 0, "%s: ...the drop was on screen for %d frames, every ask an exact fraction (%d were free) and never backwards (%d)" % [what, st["bc_over"], st["bc_over_free"], st["bc_over_back"]])
	check(st["bc_over_first"] <= 0.35 and st["bc_over_last"] >= 0.8, "%s: ...from the first frame of its strip to the last (%.3f to %.3f)" % [what, st["bc_over_first"], st["bc_over_last"]])
	var up_seen := 0
	var over_seen := 0
	for k in st["bc_shown"]:
		if String(k).begins_with(BalconyPan.JUMP_UP_POSE + "#"):
			up_seen += 1
		elif String(k).begins_with(BalconyPan.JUMP_OVER_POSE + "#"):
			over_seen += 1
	check(up_seen >= 7 and over_seen >= 4, "%s: ...and the strips reached the screen frame by frame (%d of the climb's 9 frames, %d of the drop's 5 were drawn)" % [what, up_seen, over_seen])
	check(st["bc_drawn_wrong"] == 0, "%s: ...on EVERY frame the overlay drew the frame the fraction asked for (%d frames it did not)" % [what, st["bc_drawn_wrong"]])
	check(st["bc_over_late"] == 0 and not is_nan(st["bc_swap_y"]) and st["bc_swap_y"] >= BalconyPan.jump_swap_y() - 0.01, "%s: ...the drop drawn only while the body was above y %.1f (where the upright figure he lands as is wholly behind the railing) and gone on the first frame at or below it (%d frames late; swapped at y %.1f)" % [what, BalconyPan.jump_swap_y(), st["bc_over_late"], st["bc_swap_y"]])
	check(st["bc_over_unarmed"] == 0 and st["bc_over_mismatch"] == 0, "%s: ...the slice armed at the pan's two lines on every frame of the drop, the figure wearing the very one the sprite does (%d frames not armed, %d not the same): he goes down BEHIND the railing" % [what, st["bc_over_unarmed"], st["bc_over_mismatch"]])
	check(st["bc_flip_wrong"] == 0 and st["bc_swap_flip"] == false, "%s: ...facing right on every frame of his drawings (%d frames mirrored: a balcony has no side to be on), and unmirrored once the plain idle is back (flip %s)" % [what, st["bc_flip_wrong"], str(st["bc_swap_flip"])])
	# the last frame before the scene swap - the one the held frame is made of: his plain idle, unmirrored, nothing drawn left on him; after the pan's OLD touchdown of a jump that hurt it is that touchdown's own hurt frame (`flash_hurt`), as it always was
	var end_anim: String = "hurt" if (land_pose == "" and hurt) else "idle"
	check(st["bc_last_pose"] == "" and st["bc_last_anim"] == end_anim and st["bc_last_flip"] == false, "%s: ...and the last frame before the scene swap, the one the held frame is made of, is unmirrored with no drawing left on him, in his '%s' animation (pose '%s', animation '%s', flip %s)" % [what, end_anim, st["bc_last_pose"], st["bc_last_anim"], str(st["bc_last_flip"])])


## His landing on the lower balcony (round 54a): scrubbed from the touchdown frame by frame over the time it is given, the body still on the lower balcony's floor line at the balcony's centre, unmirrored.
func _verdict_balcony_landing(st: Dictionary, what: String, land_pose: String) -> void:
	var fall: bool = land_pose == BalconyPan.JUMP_FALL_POSE
	var land_time: float = BalconyPan.JUMP_FALL_TIME if fall else BalconyPan.JUMP_SQUAT_TIME
	check(st["bc_land"] >= 12 and st["bc_land_free"] == 0 and st["bc_land_back"] == 0, "%s: the landing (%s) was on screen for %d frames, every ask an exact fraction (%d were free) and never backwards (%d)" % [what, land_pose, st["bc_land"], st["bc_land_free"], st["bc_land_back"]])
	check(st["bc_land_first"] <= 0.1 and st["bc_land_last"] >= 0.9, "%s: ...from the first frame of its strip to the last (%.3f to %.3f)" % [what, st["bc_land_first"], st["bc_land_last"]])
	check(absf(st["bc_land_time"] - land_time) < 0.12, "%s: ...over %.2f s of the engine's own time, the time it is given (%.2f s)" % [what, st["bc_land_time"], land_time])
	var floor_y: float = BalconyPan.STACK_OFFSET + BalconyPan.PLANE_Y
	check(absf(st["bc_land_y0"] - floor_y) < 0.05 and absf(st["bc_land_x0"] - st["bc_cx"]) < 0.05, "%s: ...on the lower balcony's floor line at its centre - (%.1f, %.1f), wanted (%.1f, %.1f)" % [what, st["bc_land_x0"], st["bc_land_y0"], st["bc_cx"], floor_y])
	check(st["bc_land_dx"] < 0.05 and st["bc_land_dy"] < 0.05, "%s: ...with the body still while it played (moved %.2f px sideways, %.2f up or down): the drawing carries the fall" % [what, st["bc_land_dx"], st["bc_land_dy"]])
	check(st["bc_land_flip"] == 0, "%s: ...unmirrored (%d frames mirrored)" % [what, st["bc_land_flip"]])
	var land_seen := 0
	for k in st["bc_shown"]:
		if String(k).begins_with(land_pose + "#"):
			land_seen += 1
	check(land_seen >= 7, "%s: ...and the strip reached the screen frame by frame (%d of its 9 frames were drawn)" % [what, land_seen])


## The injury and its flash (round 54a). `hurt`: the jump's real injury was rolled and spent. `drawn_land`: it lands on a drawing of his own - then it is spent on that drawing's FIRST frame (none before it, the flash on him
## with it) and the fresh Joe the scene swap brings is NOT flashed again; otherwise the pan's old touchdown spends it and the arrival flashes the fresh Joe (`balcony_arrival_hurt` is up).
func _verdict_balcony_injury(st: Dictionary, what: String, hurt: bool, drawn_land: bool) -> void:
	var hp0: int = int(st["bc_hp0"])
	var hp_last: int = int(st["bc_hp_last"])
	if hurt:
		check(hp_last > hp0 and hp_last <= hp0 + 2, "%s: the jump's injury was spent - one or two steps of health (%d -> %d)" % [what, hp0, hp_last])
	else:
		check(hp_last == hp0, "%s: a drop that does not hurt spent none (%d -> %d)" % [what, hp0, hp_last])
	if drawn_land:
		check(st["bc_hp_early"] == 0, "%s: ...none of it before the landing began (%d frames of the step, climb or drop on which his health had already moved)" % [what, st["bc_hp_early"]])
		if hurt:
			check(st["bc_hp_first"] > hp0 and st["bc_hit_first"], "%s: ...it was spent on the landing's FIRST frame, the red flash on him with it (health %d -> %d, flash %s)" % [what, hp0, st["bc_hp_first"], str(st["bc_hit_first"])])
		else:
			check(st["bc_hp_first"] == hp0 and not st["bc_hit_first"], "%s: ...and a landing that does not hurt has no flash on him (health %d -> %d, flash %s)" % [what, hp0, st["bc_hp_first"], str(st["bc_hit_first"])])
	var flag_wanted: bool = hurt and not drawn_land
	check((st["bc_arrival"] >= 1) == flag_wanted, "%s: ...the arrival %s flash the fresh Joe (`balcony_arrival_hurt` was up on %d frames)" % [what, "does" if flag_wanted else "does NOT", st["bc_arrival"]])
	check(WorldState.balcony_pending_injury == 0, "%s: ...and no injury is left waiting (%d)" % [what, WorldState.balcony_pending_injury])


## The jump's THUD (round 54a; the owner: "A thud yes"): ONE plank impact - the banister vault's own sound, one of its five takes - on the frame the body touches down, at the body, PLAYING, on the bus the vault's thud uses and never
## the enemies' or the music's; with a drawn landing's first frame, or - with none - with the old touchdown's injury; and NONE for a rope. `jump`: a jump (not a rope). `drawn_land`: it lands on a drawing of his own. `hurt`: the
## jump's real injury was rolled and spent. (No stealth noise goes with it, and none is checked: this pan has never emitted one.)
func _verdict_balcony_thud(st: Dictionary, what: String, jump: bool, drawn_land: bool, hurt: bool) -> void:
	var n: int = st["bc_thuds"].size()
	if not jump:
		check(n == 0, "%s: a rope descent makes no thud (%d plank impacts on its scene)" % [what, n])
		return
	check(n == 1, "%s: the jump thudded ONCE as it landed (%d plank impacts on its scene)" % [what, n])
	if n == 0:
		return
	check(bool(st["bc_thud_playing"]), "%s: ...and it is PLAYING, not merely made" % what)
	var floor_y: float = BalconyPan.STACK_OFFSET + BalconyPan.PLANE_Y
	check(absf(st["bc_thud_y"] - floor_y) < 0.05, "%s: ...with the body down on the lower balcony's floor line (y %.1f, wanted %.1f), not while he falls" % [what, st["bc_thud_y"], floor_y])
	check(st["bc_thud_gap"] < 1.0, "%s: ...at the body (%.2f px from it)" % [what, st["bc_thud_gap"]])
	var bus_wanted: String = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	check(st["bc_thud_bus"] == bus_wanted and st["bc_thud_bus"] != Game.ENEMY_BUS and st["bc_thud_bus"] != Game.MUSIC_BUS, "%s: ...on the bus the vault's thud uses ('%s'), not the enemies' or the music's (it was '%s')" % [what, bus_wanted, st["bc_thud_bus"]])
	check(["impactPlank_medium_000.ogg", "impactPlank_medium_001.ogg", "impactPlank_medium_002.ogg", "impactPlank_medium_003.ogg", "impactPlank_medium_004.ogg"].has(st["bc_thud_file"]), "%s: ...one of the vault's five plank impacts (%s)" % [what, st["bc_thud_file"]])
	if drawn_land:
		check(st["bc_thud_land"] >= 1 and st["bc_thud_land"] <= 2, "%s: ...with the first frame of his landing drawing (it had been on screen for %d frames)" % [what, st["bc_thud_land"]])
	else:
		check(st["bc_thud_land"] == 0, "%s: ...with no landing drawing on screen, there being none (%d frames of one)" % [what, st["bc_thud_land"]])
		if hurt:
			check(int(st["bc_thud_hp"]) > int(st["bc_hp0"]), "%s: ...on the frame the old touchdown spends the injury (his health %d, it was %d before the jump)" % [what, st["bc_thud_hp"], st["bc_hp0"]])


## Where every drop ends, whichever way it was drawn: on the lower balcony's floor line at the balcony's size - the framing the fresh room's arrival matches.
func _verdict_balcony_end(st: Dictionary, what: String) -> void:
	var end := Vector2(st["bc_cx"], BalconyPan.STACK_OFFSET + BalconyPan.PLANE_Y)
	check(st["bc_last_pos"].distance_to(end) < 0.05 and absf(st["bc_last_scale"] - BalconyGeo.SCALE) < 0.005, "%s: the last frame he was on the lower balcony's floor line at its size - (%.1f, %.1f) at %.3f, wanted (%.1f, %.1f) at %.3f" % [what, st["bc_last_pos"].x, st["bc_last_pos"].y, st["bc_last_scale"], end.x, end.y, BalconyGeo.SCALE])


## A real drop off a real balcony (round 54a: "That fall animation and drop down, can you implement it into the balcony drop too"): Joe with his clips (minus the strips in `remove`) steps out through the real
## `enter_balcony_plane`, and jumps (or, with `rope`, climbs down) through the real `_do_balcony_descent`, sampled frame by frame (`_sample_balcony`). `hurt`: god mode OFF for the jump, so its real injury (1-2 steps) is rolled and
## spent; the others run under god mode. What each is expected to show follows from the arguments alone: a jump by a Joe who has the step, the climb and the drop is drawn by them, and lands on the fall when it hurts and he has
## that strip, else on the squat when he has that, else the touchdown the pan always had; everything else (a rope, a Joe without one of the three) is the old pan - no pose asked, the body hopping onto the railing itself.
func _test_balcony_jump(label: String, remove: Array, hurt: bool, rope: bool = false) -> void:
	print("[the balcony drop %s]" % label)
	var what: String = label.split(":")[0]                                   # (the short name each check line carries)
	_heal_all()                                                              # (whatever the fixtures before this one left on him)
	await _free_strays()
	WorldState.god_mode = true
	WorldState.joe_opens = true
	WorldState.current_run = 1
	WorldState.current_floor = 23
	WorldState.current_apartment_id = "2301"
	WorldState.spawn_source = "door"
	WorldState.balcony_pending_injury = 0
	WorldState.balcony_arrival_hurt = false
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
	check(player.get_parent() == room, "the Joe the drop flies is the live room's own (his scene: %s)" % (str(player.get_parent().scene_file_path.get_file()) if player.get_parent() != null else "none"))
	for z in get_tree().get_nodes_in_group("zombie"):                        # (nothing in the flat to hit him: the checks below read his health)
		z.queue_free()
	var spr: AnimatedSprite2D = player.get_node("AnimatedSprite2D")
	var ov = player.get_node_or_null("HandDrawnOverlay")
	check(ov != null and spr.material == null and ov.material == null, "Joe's figure is the overlay and nothing is cutting him")
	if ov == null:
		return
	ov.sprite_frames = HandDrawnOverlay.joe_frames(PlayerRig.joe_walk, PlayerRig.joe_run, PlayerRig.joe_clips)      # (the player the group hands back may be one an earlier run took strips off)
	for pose in remove:
		ov.sprite_frames.remove_animation(pose)
	# what he is expected to show, from the arguments alone (the pan's own helpers are not asked: a mutation of them must not move the expectation with it)
	var has_three: bool = not (remove.has(BalconyPan.JUMP_STEP_POSE) or remove.has(BalconyPan.JUMP_UP_POSE) or remove.has(BalconyPan.JUMP_OVER_POSE))
	var drawn: bool = has_three and not rope
	var want_land := ""
	if drawn:
		if hurt and not remove.has(BalconyPan.JUMP_FALL_POSE):
			want_land = BalconyPan.JUMP_FALL_POSE
		elif not remove.has(BalconyPan.JUMP_LAND_POSE):
			want_land = BalconyPan.JUMP_LAND_POSE
	# out onto the balcony the way the game does it: at the balcony's centre, through the real step up onto its plane (which takes the sprite's size at that moment as the one the plane's depth scales are fractions of)
	var slot := 0
	var bx: float = float(ModuleGeo.LEFT_WALL_X) + float(slot * ModuleGeo.WIDTH) + BalconyGeo.CENTER_DX
	var deadline: int = Time.get_ticks_msec() + 5000
	while player.is_cutscene and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	player.global_position.x = bx
	var base: float = spr.scale.y
	await player.enter_balcony_plane(bx, WorldState.balcony_below("2301"), slot)
	check(player.on_balcony_plane and not player.is_cutscene and absf(spr.scale.y / base - BalconyGeo.SCALE) < 0.005, "Joe is out on the balcony, at its size (%.3f of his own)" % (spr.scale.y / base))
	if not player.on_balcony_plane:
		return
	for z in get_tree().get_nodes_in_group("zombie"):
		z.queue_free()
	_heal(player)
	WorldState.stamina = WorldState.get_max_stamina()
	if rope:
		check((WorldState.get_max_stamina() - WorldState.BALCONY_STAMINA_COST) / maxf(WorldState.get_max_stamina(), 1.0) >= WorldState.BALCONY_SLIP_SAFE, "a full bar leaves a rope climb no chance of a slip (so the rope's run is the same every time)")
	spr.flip_h = true                                                        # (facing left, as he may be out there: the drawn jump is drawn facing right and sets it so)
	var st := _new_stats()
	st["bc_on"] = true
	st["bc_base"] = base
	st["bc_cx"] = bx
	st["bc_hp0"] = int(player.health_state)
	WorldState.god_mode = not hurt                                           # (a drop that hurts needs the real injury: god mode takes the roll away)
	player._do_balcony_descent("2301", slot, not rope)
	check(BalconyPan.panning, "the drop starts the balcony pan")
	await _run_crossing(spr, ov, st, BalconyPan)
	WorldState.god_mode = true
	_verdict(st, what)
	_verdict_no_stairs_clip(st, what)
	if drawn:
		_verdict_balcony_drawn(st, what, want_land, hurt and not rope)
		if want_land != "":
			_verdict_balcony_landing(st, what, want_land)
	else:
		check(st["bc_seq"] == [], "%s: no drawing of the jump was asked for - the old pan (%s)" % [what, str(st["bc_seq"])])
		check(st["bc_min_y"] <= BalconyPan.RAIL_Y + 0.5, "%s: ...the body hopped onto the railing itself (its highest y %.1f; the railing's is %.1f)" % [what, st["bc_min_y"], BalconyPan.RAIL_Y])
	_verdict_balcony_injury(st, what, hurt and not rope, drawn and want_land != "")
	_verdict_balcony_thud(st, what, not rope, drawn and want_land != "", hurt and not rope)
	_verdict_balcony_end(st, what)
	check(WorldState.current_floor == 22, "landed a floor down (%d)" % WorldState.current_floor)
	var fresh = get_tree().get_first_node_in_group("player")
	check(fresh != null and is_instance_valid(fresh) and fresh.on_balcony_plane, "the fresh Joe the scene swap brings is out on the lower balcony's plane")
	if drawn and want_land != "" and fresh != null and is_instance_valid(fresh):
		check(not fresh.is_hit, "...and not flashing red a second time: the landing's flash was the drawing's")
	_heal_all()                                                              # (the real injury goes no further: 1-2 steps of health are carried by WorldState into every scene after this one)
