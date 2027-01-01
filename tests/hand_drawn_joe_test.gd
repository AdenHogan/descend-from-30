extends Node
# THE HAND-DRAWN JOE OVER THE TEMPLATE (owner 2026-12-03): every character is on the original template sprite; Joe's hand-drawn SHEET (assets/players/joe_v2/idle.png, 8 frames) plays as an overlay while
# the player is idling, and the template sprite hides for exactly that. Since round 53g the overlay also plays Joe's Pixel Lab WALK (the stored-character SE walk, "se2") and RUN ("se") by default
# (owner 2026-12-07: "If I can walk around and test this, it would be huge"). Since round 61 the OTHER THREE have theirs, drawn on his frames (tools/art/cast.py): `_test_cast`.
# Run: godot --headless res://tests/hand_drawn_joe_test.tscn

var failures: int = 0
# What the game asks for by name with something in the hand, and the other moves with an arm in them (tools/pixellab/cast_grips.py ARMS).
const HELD_KEYS := ["hold_idle", "hold_walk", "hold_run", "hold2_idle", "hold2_walk", "hold2_run", "swing_bat", "swing_sword", "swing_knife", "gun_idle", "gun_walk", "gun_run", "gun_shoot", "torch_idle", "torch_walk", "torch_run"]
const REACH_KEYS := ["draw_back", "draw_hip", "draw_gun", "draw_blade"]            # the hand is empty until it comes back with the thing
const ARM_KEYS := HELD_KEYS + REACH_KEYS + ["throw", "shove", "kick", "air_spin", "roll", "listen", "knock", "hide_curled", "hide_upright", "hide_flat"]
var _clips_n: int = 0                      # how many clips assets/players/joe_v2/clips.json has (the overlay carries them all beside the idle, the walk and the run)

# Joe's clips (owner 2026-12-07), by the name the overlay plays them under: a template animation's own name, or a POSE the player script asks for. The list is the contract: clips.json must have exactly these.
const CLIP_KEYS := ["walk_up", "walk_up_diag", "stairs_up", "stairs_down", "grab", "grab_up", "dying_idle", "dying_walk", "crouch_down", "crouch_idle", "crouch_grab", "crouch_grab_up", "pack_kneel", "pack_open", "crouch_walk", "hurt", "death", "vault_up", "vault_over", "vault_land", "vault_fall"]
# the ones drawn upright (or walking), whose upper body is centred on the hip column so the flip turns him about himself; the kneeling, crouched and falling ones lean away from it by design
const UPRIGHT_CLIPS := ["walk_up", "walk_up_diag", "stairs_up", "stairs_down", "grab", "dying_idle", "dying_walk", "crouch_walk"]
# Round 53q: the banister vault's two strips leave the floor line BY DESIGN (the climb onto and over the rail, the drop behind it): the clip -> the first frame whose boots need not be on the cell's bottom row. `vault_up` starts
# standing (frames 0-3 are on the floor row, the strip's own spring is frame 4 on); `vault_over` is the body already in the air (no frame stands). Every other rule (a frame is not empty, not cut by its cell) holds for all of them.
const AIRBORNE_FROM := {"vault_up": 4, "vault_over": 0}
# Round 53s: the backside landing has ONE frame in the air - frame 1, tipping back off his feet - and rests on the floor row in every other (the sitting frames sit on it, the rising ones stand on it): the clip -> the frames
# whose figure need not reach the cell's bottom row. A frame in the list may float; every other frame of the strip must still be on the floor row.
const AIRBORNE_FRAMES := {"vault_fall": [1]}
# Round 53o: the stair pan's two LANDING TURNS show strips that are not clips - walk.json's side-profile walk under the name `walk_side` (the climb's second stretch, the descent's first) and the plain walk's own strip under
# `walk_down_diag` (the descent's last) - kept on the overlay beside the clips, asked for by name and scrubbed by the body (docs/Y_PLANES.md "A stairs clip"). `walk_side` rides on every overlay that has the clips;
# `walk_down_diag` only when a walk strip exists (it IS that walk). They are the ONLY animations an overlay may carry beyond the idle, the gaits and the clips.
const TURN_POSES := ["walk_side", "walk_down_diag"]


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== hand-drawn Joe overlay test ===")
	await get_tree().process_frame
	var cm = JSON.parse_string(FileAccess.get_file_as_string("res://assets/players/joe_v2/clips.json"))
	_clips_n = (cm["clips"] as Dictionary).size() if cm is Dictionary and cm.get("clips") is Dictionary else 0
	_clips_n += ARM_KEYS.size()                # ... and the ones with an arm in them (arms.json, round 70), the same names for all four
	PlayerRig.use_character_art = false
	PlayerRig.hand_drawn_joe = true
	var player := _make_player()
	var spr: AnimatedSprite2D = player.get_node("AnimatedSprite2D")
	var tmpl_frames := spr.sprite_frames
	var tmpl_scale := spr.scale
	check(not PlayerRig.apply(player, spr, "blond_man"), "apply() leaves the template sprite alone (returns false)")
	check(spr.sprite_frames == tmpl_frames and spr.scale == tmpl_scale, "...frames and scale are the template's")
	var ov: HandDrawnOverlay = player.get_node_or_null("HandDrawnOverlay")
	check(ov != null, "Joe has the overlay")
	if ov != null:
		var sf := ov.sprite_frames
		check(sf.has_animation("idle") and sf.get_frame_count("idle") == 8 and sf.get_animation_loop("idle"), "the idle is the 8-frame looping strip")
		var tex := sf.get_frame_texture("idle", 0)
		check(tex is AtlasTexture and String((tex as AtlasTexture).atlas.resource_path).ends_with("joe_v2/idle.png"), "...cut from assets/players/joe_v2/idle.png")
		check(is_equal_approx(sf.get_frame_duration("idle", 3), 0.4) and is_equal_approx(sf.get_frame_duration("idle", 0), 1.0), "the blink frame is short")
		check(PlayerRig.joe_walk == "se2" and PlayerRig.joe_run == "se", "the defaults are the stored-character SE walk (se2) and SE run (se): Joe walks and runs in them as the game starts")
		check(sf.has_animation("idle") and sf.has_animation("walk") and sf.has_animation("run") and sf.get_animation_names().size() == 3 + _clips_n + TURN_POSES.size(), "the idle, the walk, the run, Joe's %d clips and the stair pan's %d turn poses are hand-drawn (nothing else)" % [_clips_n, TURN_POSES.size()])
		# idle: overlay shows, template hidden
		spr.play("idle")
		ov._process(0.0)
		check(ov.visible and ov.animation == "idle" and ov.is_playing(), "idling: the overlay shows and plays")
		check(is_equal_approx(spr.self_modulate.a, 0.0), "...and the template sprite is hidden")
		check(is_equal_approx(ov.scale.x, 1.0) and is_equal_approx(ov.scale.y, 1.0), "...at 1:1 (template scale 2 / 2)")
		spr.flip_h = true
		spr.modulate = Color(1, 0, 0, 1)
		ov._process(0.0)
		check(ov.flip_h and ov.modulate == Color(1, 0, 0, 1), "flip and the red hit flash are mirrored")
		spr.scale = tmpl_scale * 0.8
		ov._process(0.0)
		check(is_equal_approx(ov.scale.x, 0.8), "depth scaling is mirrored")
		spr.scale = tmpl_scale
		spr.flip_h = false
		spr.modulate = Color(1, 1, 1, 1)
		await _test_pixellab_gaits(player, spr, ov)
		await _test_clips(player, spr, ov)
	await _test_cast(ov.sprite_frames if ov != null else null, tmpl_frames)
	_test_arms()
	_test_two_hands()
	_test_put_away()
	# off switch
	PlayerRig.hand_drawn_joe = false
	var p4 := _make_player()
	PlayerRig.apply(p4, p4.get_node("AnimatedSprite2D"), "blond_man")
	check(p4.get_node_or_null("HandDrawnOverlay") == null, "hand_drawn_joe off: no overlay")
	PlayerRig.apply(p4, p4.get_node("AnimatedSprite2D"), "bald_man")
	check(p4.get_node_or_null("HandDrawnOverlay") != null, "...and only his: Alex still has his own")
	PlayerRig.hand_drawn_joe = true
	p4.free()
	player.free()
	await _test_pose_wiring()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


## JOE'S PIXEL LAB WALKS AND RUN (owner 2026-12-07: "better to have and not need than need and not have"; then "a complete walking animation using SE rotation, and a run animation, again with SE ... Then we wire those
## into the game"): assets/players/joe_v2/{walk_se,walk_e,walk_se2,run_se}.png, built by tools/pixellab/walk_assemble.py, are what HandDrawnOverlay.set_gait / PlayerRig.joe_walk / joe_run play, and the stored-character
## walk (se2) and run (se) are the DEFAULTS. What is checked: walk.json describes every strip; each strip's geometry frame by frame (boots on the cell's bottom row, nothing cut by an edge, the body's middle on the hip
## column so the flip turns him about himself); that the overlay draws it and hides the template for it; that it plays at |velocity| / the speed its feet are right for (the same 0.3-1.8 limits as every gait) and, when a
## script owns the body, at its own steady pace; that a held weapon, a gun, a torch or a crouch still show the template's pose; and the ways back (`""`).
func _test_pixellab_gaits(player: Node, spr: AnimatedSprite2D, ov: HandDrawnOverlay) -> void:
	print("[Joe's Pixel Lab walks and run]")
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/players/joe_v2/walk.json"))
	check(meta is Dictionary and meta.get("walks") is Dictionary and meta.get("runs") is Dictionary, "walk.json describes the walks and the runs")
	if not (meta is Dictionary):
		return
	var strips: Array = []                                   # [anim, group, key]
	for k in meta["walks"]:
		strips.append(["walk", "walks", String(k)])
	for k in meta["runs"]:
		strips.append(["run", "runs", String(k)])
	check(strips.size() == 4, "four strips: the quick-look walks se / e, the stored-character walk se2 and the run se (%d)" % strips.size())
	var bare := Node.new()
	check(not HandDrawnOverlay.set_gait(null, "se2", "se") and not HandDrawnOverlay.set_gait(bare, "se2", "se") and not HandDrawnOverlay.set_walk(bare, "se2"), "set_gait / set_walk on something without an overlay say so (false)")
	bare.free()
	for st in strips:
		var anim: String = st[0]
		var entry: Dictionary = meta[st[1]][st[2]]
		var tag := "(%s %s)" % [anim, st[2]]
		var n := int(entry.get("frames", 0))
		check(n >= 8 and float(entry.get("fps", 0.0)) > 0.0 and float(entry.get("design_speed", 0.0)) > 5.0, "%s walk.json: %d frames at %.1f fps, its feet are right for %.1f px/s" % [tag, n, float(entry.get("fps", 0.0)), float(entry.get("design_speed", 0.0))])
		var ok: bool
		if anim == "walk":
			ok = HandDrawnOverlay.set_gait(player, st[2], "")
		else:
			ok = HandDrawnOverlay.set_gait(player, "", st[2])
		check(ok, "%s set_gait switches the live overlay" % tag)
		var wf := ov.sprite_frames
		check(wf.has_animation("idle") and wf.has_animation(anim) and wf.get_frame_count(anim) == n and wf.get_animation_loop(anim) and is_equal_approx(wf.get_animation_speed(anim), float(entry["fps"])),
				"%s the idle is kept and a looping %d-frame %s is added at its own pace" % [tag, n, anim])
		var turn_n: int = TURN_POSES.size() if anim == "walk" else 1               # (`walk_down_diag` IS the walk's strip: a run on its own has no walk to make it from)
		check(wf.get_animation_names().size() == 2 + _clips_n + turn_n, "%s ...and nothing else but Joe's clips and the stair pan's turn poses (%d; the other of walk / run is the template's)" % [tag, turn_n])
		var tex := wf.get_frame_texture(anim, 0)
		check(tex is AtlasTexture and String((tex as AtlasTexture).atlas.resource_path).ends_with("joe_v2/" + String(entry["file"])), "%s ...cut from %s" % [tag, entry["file"]])
		var img: Image = (tex as AtlasTexture).atlas.get_image()
		check(img.get_width() == n * 108 and img.get_height() == 108, "%s the strip is %d 108 px cells (%d x %d)" % [tag, n, img.get_width(), img.get_height()])
		var worst := 0.0
		var feet_ok := true
		var edge_ok := true
		for i in range(n):
			var lo := 0
			var minx := 108
			var maxx := -1
			var top := 108
			var top_minx := 108
			var top_maxx := -1
			var rows: Array = []
			for y in range(108):
				for x in range(108):
					if img.get_pixel(i * 108 + x, y).a >= 0.5:
						rows.append(y)
						lo = maxi(lo, y)
						minx = mini(minx, x)
						maxx = maxi(maxx, x)
						top = mini(top, y)
			var upper_to := top + int(float(lo - top) * 0.6)
			for y in range(top, upper_to + 1):
				for x in range(108):
					if img.get_pixel(i * 108 + x, y).a >= 0.5:
						top_minx = mini(top_minx, x)
						top_maxx = maxi(top_maxx, x)
			feet_ok = feet_ok and lo == 107
			edge_ok = edge_ok and minx > 0 and maxx < 107 and top > 0 and not rows.is_empty()
			worst = maxf(worst, absf((float(top_minx + top_maxx + 1) * 0.5) - 54.0))
		check(feet_ok, "%s every frame's boots are on the cell's bottom row" % tag)
		check(edge_ok, "%s no frame is cut by an edge of its cell" % tag)
		check(worst <= 3.0, "%s the body's middle stays within 3 px of the hip column in every frame (worst %.1f px), so the flip turns him about himself" % [tag, worst])
		# playing it: the walk at the game's walking speed (150 px/s), the run at its sprint (300 px/s)
		var speed: float = float(entry["design_speed"])
		var game_speed: float = 150.0 if anim == "walk" else 300.0
		spr.flip_h = false
		spr.play(anim)
		player.velocity = Vector2(game_speed, 0.0)
		ov._process(0.0)
		check(ov.visible and ov.animation == anim and is_equal_approx(spr.self_modulate.a, 0.0), "%s the overlay draws it and the template hides" % tag)
		check(is_equal_approx(ov.speed_scale, clampf(game_speed / speed, HandDrawnOverlay.GAIT_MIN, HandDrawnOverlay.GAIT_MAX)), "%s at the game's %.0f px/s it plays at %.2fx (the cap is %.1f)" % [tag, game_speed, ov.speed_scale, HandDrawnOverlay.GAIT_MAX])
		player.velocity = Vector2(speed * 0.5, 0.0)
		ov._process(0.0)
		check(is_equal_approx(ov.speed_scale, 0.5), "%s at half the speed its feet are right for it plays at half rate (%.2f)" % [tag, ov.speed_scale])
		player.velocity = Vector2(1.0, 0.0)
		ov._process(0.0)
		check(is_equal_approx(ov.speed_scale, HandDrawnOverlay.GAIT_MIN), "%s nearly stopped it never plays slower than %.1fx (%.2f)" % [tag, HandDrawnOverlay.GAIT_MIN, ov.speed_scale])
		player.velocity = Vector2.ZERO
		player.is_cutscene = true
		ov._process(0.0)
		check(is_equal_approx(ov.speed_scale, 1.0), "%s a script that owns the body (a door approach, the stair pan) has no velocity to match: it plays at its own pace (%.2f)" % [tag, ov.speed_scale])
		player.is_cutscene = false
		player.escaping = true
		ov._process(0.0)
		check(is_equal_approx(ov.speed_scale, 1.0), "%s ...and so does the walk out of a flat (%.2f)" % [tag, ov.speed_scale])
		player.escaping = false
		ov._process(0.0)
		check(is_equal_approx(ov.speed_scale, HandDrawnOverlay.GAIT_MIN), "%s ...and when the script lets go it is velocity-matched again (%.2f)" % [tag, ov.speed_scale])
		spr.play("idle")
		ov._process(0.0)
		check(ov.animation == "idle" and is_equal_approx(ov.speed_scale, 1.0), "%s back to the idle: its own rate again" % tag)
		for tmpl in ["gun_walk", "gun_run", "torch_walk", "torch_run", "katana_walk", "katana_run"]:          # (the crouch-walk is Joe's own now: _test_clips)
			if spr.sprite_frames.has_animation(tmpl):
				spr.play(tmpl)
				ov._process(0.0)
				var drawn: bool = ARM_KEYS.has(tmpl)                       # (played bare, a name of their own arms.json is theirs; the old katana ones are only ever covered through PlayerRig.play_as: _test_arms)
				check(ov.visible == drawn and is_equal_approx(spr.self_modulate.a, 0.0 if drawn else 1.0), "%s %s is %s" % [tag, tmpl, "their own" if drawn else "the template's pose"])
		player.velocity = Vector2.ZERO
	# BOTH at once (the defaults), and the ways back
	check(HandDrawnOverlay.set_gait(player, "se2", "se") and ov.sprite_frames.has_animation("walk") and ov.sprite_frames.has_animation("run") and ov.sprite_frames.get_animation_names().size() == 3 + _clips_n + TURN_POSES.size(), "set_gait(se2, se): idle, walk and run (and the clips and the stair pan's turn poses)")
	check(HandDrawnOverlay.set_walk(player, "se") and ov.sprite_frames.has_animation("run"), "set_walk changes the walk and keeps the run PlayerRig.joe_run names")
	check(HandDrawnOverlay.set_gait(player, "nonsense", "nonsense") and ov.sprite_frames.get_animation_names().size() == 1 + _clips_n + 1, "a strip the art does not have adds nothing: the template walks and runs (the idle, the clips and the side-profile turn pose `walk_side`, which is not a gait, are all that is left)")
	check(HandDrawnOverlay.set_gait(player, "", "") and not ov.sprite_frames.has_animation("walk") and not ov.sprite_frames.has_animation("run"), "set_gait('', '') goes back to the template's walk and run")
	spr.play("walk")
	ov._process(0.0)
	check(not ov.visible and is_equal_approx(spr.self_modulate.a, 1.0), "...and the template draws the walk again")
	spr.play("run")
	ov._process(0.0)
	check(not ov.visible and is_equal_approx(spr.self_modulate.a, 1.0), "...and the run")
	PlayerRig.joe_walk = "e"
	PlayerRig.joe_run = ""
	var fresh := _make_player()
	PlayerRig.apply(fresh, fresh.get_node("AnimatedSprite2D"), "blond_man")
	var fo: HandDrawnOverlay = fresh.get_node_or_null("HandDrawnOverlay")
	check(fo != null and fo.sprite_frames.has_animation("walk") and not fo.sprite_frames.has_animation("run"), "PlayerRig.joe_walk = 'e' with joe_run = '' reaches a freshly built Joe: the side-profile walk and the template's run")
	fresh.free()
	PlayerRig.joe_walk = ""
	PlayerRig.joe_run = ""
	var back := _make_player()
	PlayerRig.apply(back, back.get_node("AnimatedSprite2D"), "blond_man")
	var bo: HandDrawnOverlay = back.get_node_or_null("HandDrawnOverlay")
	check(bo != null and bo.sprite_frames.get_animation_names().size() == 1 + _clips_n + 1 and bo.sprite_frames.has_animation("walk_side") and not bo.sprite_frames.has_animation("walk_down_diag"), "the one-line way back for the gaits (joe_walk = '', joe_run = ''): a fresh Joe has only the hand-drawn idle, his clips and the side-profile turn pose (the front three-quarter one IS the walk, and there is none)")
	back.free()
	PlayerRig.joe_walk = "se2"
	PlayerRig.joe_run = "se"
	var dflt := _make_player()
	PlayerRig.apply(dflt, dflt.get_node("AnimatedSprite2D"), "blond_man")
	var dof: HandDrawnOverlay = dflt.get_node_or_null("HandDrawnOverlay")
	check(dof != null and dof.sprite_frames.has_animation("walk") and dof.sprite_frames.has_animation("run"), "the defaults reach a freshly built Joe: he walks and runs in the Pixel Lab strips")
	dflt.free()
	HandDrawnOverlay.set_gait(player, PlayerRig.joe_walk, PlayerRig.joe_run)
	await get_tree().process_frame


## The problems of one Joe strip of `n` 108 px cells (an empty list = none): a frame with nothing in it, a figure that touches the edge of its cell (the engine would show it cut), or a frame whose lowest pixel is not on
## the cell's bottom row (a figure standing, kneeling or lying ON the floor line; one that hovers or sinks is wrong). `airborne_from` >= 0 (the vault's strips, `AIRBORNE_FROM`): from that frame on the figure may be off the
## floor line - the jump leaves it - and the frames before it must still stand on it. `airborne_frames` (round 53s, `AIRBORNE_FRAMES`): the frames NAMED may float and no other may.
func _strip_problems(img: Image, n: int, airborne_from: int = -1, airborne_frames: Array = []) -> Array:
	var out: Array = []
	if img.get_width() != n * 108 or img.get_height() != 108:
		return ["the strip is %d x %d, not %d cells of 108" % [img.get_width(), img.get_height(), n]]
	for i in range(n):
		var r: Rect2i = img.get_region(Rect2i(i * 108, 0, 108, 108)).get_used_rect()
		if r.size.x == 0 or r.size.y == 0:
			out.append("frame %d is empty" % i)
			continue
		if r.position.x <= 0 or r.position.x + r.size.x >= 108 or r.position.y <= 0:
			out.append("frame %d touches the edge of its cell (x %d..%d, top %d)" % [i, r.position.x, r.position.x + r.size.x - 1, r.position.y])
		var lowest: int = r.position.y + r.size.y - 1
		if lowest != 107 and (airborne_from < 0 or i < airborne_from) and not airborne_frames.has(i):
			out.append("frame %d's lowest row is %d, not the floor row 107" % [i, lowest])
	return out


## How far apart (px) the figures of two frames are: the centres of their used rects (frame `ia` of the strip `a`, frame `ib` of the strip `b`, 108 px cells).
func _join_gap(a: Image, ia: int, b: Image, ib: int) -> float:
	var ra: Rect2i = a.get_region(Rect2i(ia * 108, 0, 108, 108)).get_used_rect()
	var rb: Rect2i = b.get_region(Rect2i(ib * 108, 0, 108, 108)).get_used_rect()
	return (Vector2(ra.position) + Vector2(ra.size) * 0.5).distance_to(Vector2(rb.position) + Vector2(rb.size) * 0.5)


## How far (px) the middle of the UPPER body (the top 60 % of the figure) is from the hip column (54), worst over the frames: the flip turns the figure about that column.
func _worst_centre(img: Image, n: int) -> float:
	var worst := 0.0
	for i in range(n):
		var cell: Image = img.get_region(Rect2i(i * 108, 0, 108, 108))
		var r: Rect2i = cell.get_used_rect()
		var upper_to: int = r.position.y + int(float(r.size.y - 1) * 0.6)
		var up: Rect2i = cell.get_region(Rect2i(0, r.position.y, 108, upper_to - r.position.y + 1)).get_used_rect()
		worst = maxf(worst, absf(float(up.position.x) + float(up.size.x) * 0.5 - 54.0))
	return worst


## JOE'S OTHER MOVES (owner 2026-12-07: moving up toward a door / a balcony / the stairs, searching, hurt, dying, the death, crouching down, crouch-searching, kneeling to the pack): assets/players/joe_v2/clip_*.png, built by
## tools/pixellab/anim_assemble.py from saved Pixel Lab responses and described by clips.json. What is checked: the table is exactly the clips the game asks for and the overlay carries each (frames, pace, loop); each
## strip's geometry (no figure cut by its cell, every frame on the floor row, the upright ones centred on the hip column); how the overlay plays a POSE the player script asks for (over the template's animation, lapsing by
## itself, an unknown name ignored, an exact scrub, a one-shot that restarts only after something else, a gait at the speed its feet are right for, a clip slaved to the template's own animation); and which drawing a
## scripted move up the screen asks for (`PlayerRig.up_pose`). That the REAL player asks for them is `_test_pose_wiring`.
func _test_clips(player: Node, spr: AnimatedSprite2D, ov: HandDrawnOverlay) -> void:
	print("[Joe's own clips: moving up, searching, the crouch, the dying walk, the pack, hurt, death]")
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/players/joe_v2/clips.json"))
	check(meta is Dictionary and meta.get("clips") is Dictionary, "clips.json describes the clips")
	if not (meta is Dictionary and meta.get("clips") is Dictionary):
		return
	var clips: Dictionary = meta["clips"]
	check(int(meta["cell"][0]) == 108 and int(meta["hip_column"]) == 54 and String(meta["facing"]) == "right", "...in 108 px cells, hips on column 54, every frame facing right")
	var have: Array = clips.keys()
	have.sort()
	var asked: Array = CLIP_KEYS.duplicate()
	asked.sort()
	check(have == asked, "clips.json has exactly the %d clips the game asks for (%s)" % [asked.size(), ", ".join(PackedStringArray(have))])
	check(PlayerRig.joe_clips, "PlayerRig.joe_clips is on: the clips are in the game")
	var sf := ov.sprite_frames
	var stray: Array = []
	for a in sf.get_animation_names():
		if not (String(a) in ["idle", "walk", "run"]) and not clips.has(String(a)) and not (String(a) in TURN_POSES) and not (String(a) in ARM_KEYS):
			stray.append(String(a))
	check(stray.is_empty(), "the overlay carries the idle, the walk, the run, the clips and the stair pan's turn poses - nothing else (%s)" % ", ".join(PackedStringArray(stray)))
	# (read off a freshly built set of frames, not the live overlay: the checks before this one left it on whatever gait they last switched to)
	var df: SpriteFrames = HandDrawnOverlay.joe_frames("se2", "se", true)
	check(df.has_animation("walk_side") and df.get_frame_count("walk_side") == 9 and df.has_animation("walk_down_diag") and df.has_animation("walk") and df.get_frame_count("walk_down_diag") == df.get_frame_count("walk"),
			"...and the two turn poses ARE there (the landing turns ask for them by name): `walk_side` the 9-frame side-profile walk, `walk_down_diag` the walk's own %d frames" % df.get_frame_count("walk"))
	var nf: SpriteFrames = HandDrawnOverlay.joe_frames("", "", false)
	check(not nf.has_animation("walk_side") and not nf.has_animation("walk_down_diag") and nf.get_animation_names().size() == 1, "...and with the clips off (the one-line way back) there are none: the idle alone")
	for k in CLIP_KEYS:
		if not clips.has(k):
			continue
		var e: Dictionary = clips[k]
		var n := int(e["frames"])
		var tag := "(%s)" % k
		check(["own", "main", "scrub"].has(String(e["drive"])), "%s is driven by 'own', 'main' or 'scrub' (%s)" % [tag, e["drive"]])
		var intro := int(e.get("loop_from", 0))                    # a clip with an INTRO is stored as "once" and restarted at `loop_from` by the overlay (`_test_the_intro`)
		check(sf.has_animation(k) and sf.get_frame_count(k) == n and sf.get_animation_loop(k) == (bool(e["loop"]) and intro <= 0) and is_equal_approx(sf.get_animation_speed(k), float(e["fps"])),
				"%s the overlay has it: %d frames at %.1f fps, %s" % [tag, n, float(e["fps"]), ("looping" if e["loop"] else "once") if intro <= 0 else "an intro of %d frames, then looping from there" % intro])
		if not sf.has_animation(k):
			continue
		var tex := sf.get_frame_texture(k, 0)
		check(tex is AtlasTexture and String((tex as AtlasTexture).atlas.resource_path).ends_with("joe_v2/" + String(e["file"])), "%s ...cut from %s" % [tag, e["file"]])
		var img: Image = (tex as AtlasTexture).atlas.get_image()
		var problems := _strip_problems(img, n, int(AIRBORNE_FROM.get(k, -1)), AIRBORNE_FRAMES.get(k, []))
		check(problems.is_empty(), "%s %d cells of 108: every frame on the floor row, none cut by its cell%s" % [tag, n, "" if problems.is_empty() else " - " + "; ".join(PackedStringArray(problems))])
		if UPRIGHT_CLIPS.has(k):
			var worst := _worst_centre(img, n)
			check(worst <= 3.0, "%s the upper body's middle stays within 3 px of the hip column (worst %.1f px), so the flip turns him about himself" % [tag, worst])
	# the strip check itself can fail
	var bad := Image.create(216, 108, false, Image.FORMAT_RGBA8)
	bad.fill_rect(Rect2i(40, 30, 20, 77), Color.WHITE)                    # frame 0: a figure whose feet are on row 106, one above the floor row
	bad.fill_rect(Rect2i(108, 30, 10, 78), Color.WHITE)                   # frame 1: on the floor row, but touching the left edge of its cell
	var bp := _strip_problems(bad, 2)
	check(bp.size() == 2, "the strip check can fail: a figure hovering one row above the floor and one touching its cell's edge are both reported (%s)" % "; ".join(PackedStringArray(bp)))
	# ...and the airborne exemption (round 53q) is no hole in it: a jump's strip may leave the floor FROM its airborne frame on, never before it, and an edge-touching or empty frame is reported all the same
	var jump := Image.create(324, 108, false, Image.FORMAT_RGBA8)
	jump.fill_rect(Rect2i(40, 30, 20, 78), Color.WHITE)                   # frame 0: standing on the floor row
	jump.fill_rect(Rect2i(148, 20, 20, 70), Color.WHITE)                  # frame 1: in the air, bottom row 89
	jump.fill_rect(Rect2i(256, 10, 40, 30), Color.WHITE)                  # frame 2: higher still
	check(_strip_problems(jump, 3, 1).is_empty() and _strip_problems(jump, 3).size() == 2, "the strip check: a jump that leaves the floor from frame 1 is clean when frame 1 is its airborne frame, and its two airborne frames are reported when it is not")
	check(_strip_problems(jump, 3, 2).size() == 1 and _strip_problems(jump, 3, 0).is_empty(), "...frame 1 in the air before the airborne frame (2) is reported, and a strip that is airborne from its first frame (the drop) needs no floor frame")
	# ...and so is the single-frame exemption (round 53s): the frames NAMED may float and no other may
	check(_strip_problems(jump, 3, -1, [1]).size() == 1 and _strip_problems(jump, 3, -1, [1, 2]).is_empty(), "the strip check: a strip may float on the frames it names only (frame 2 is still reported when only frame 1 is named, nothing when both are)")
	check(_strip_problems(jump, 3, -1, [0, 2]).size() == 1, "...and naming the wrong frames (0 and 2) leaves the floating one (1) reported (%s)" % "; ".join(PackedStringArray(_strip_problems(jump, 3, -1, [0, 2]))))
	var held := Image.create(216, 108, false, Image.FORMAT_RGBA8)
	held.fill_rect(Rect2i(40, 20, 20, 70), Color.WHITE)                   # frame 0: in the air...
	held.fill_rect(Rect2i(108, 30, 10, 60), Color.WHITE)                  # frame 1: ...and touching its cell's left edge
	check(_strip_problems(held, 2, 0).size() == 1, "...an airborne strip still reports a frame cut by its cell (%s)" % "; ".join(PackedStringArray(_strip_problems(held, 2, 0))))
	# the drop starts where the climb ends (round 53q): the first frame of `vault_over` and the last of `vault_up` are drawn on the same cell grid, so the figure may not jump across it between them
	if clips.has("vault_up") and clips.has("vault_over"):
		var up_img: Image = (sf.get_frame_texture("vault_up", 0) as AtlasTexture).atlas.get_image()
		var over_img: Image = (sf.get_frame_texture("vault_over", 0) as AtlasTexture).atlas.get_image()
		var gap_px := _join_gap(up_img, int(clips["vault_up"]["frames"]) - 1, over_img, 0)
		check(gap_px <= 20.0, "the drop's first frame starts where the climb's last frame ends: their figures' centres are %.1f px apart (the bound is 20 px - the strips came from two takes, so the join is a quick change of pose, not a jump across the cell)" % gap_px)
	var far_a := Image.create(108, 108, false, Image.FORMAT_RGBA8)
	far_a.fill_rect(Rect2i(10, 10, 20, 20), Color.WHITE)
	var far_b := Image.create(108, 108, false, Image.FORMAT_RGBA8)
	far_b.fill_rect(Rect2i(70, 70, 20, 20), Color.WHITE)
	check(_join_gap(far_a, 0, far_b, 0) > 70.0 and _join_gap(far_a, 0, far_a, 0) == 0.0, "the join check can fail: two figures a cell apart are %.0f px apart, one frame against itself 0" % _join_gap(far_a, 0, far_b, 0))
	# ---- which drawing a move up the screen asks for
	var steep := Vector2(cos(deg_to_rad(PlayerRig.UP_STRAIGHT_DEG + 1.0)), -sin(deg_to_rad(PlayerRig.UP_STRAIGHT_DEG + 1.0))) * 20.0
	var slant := Vector2(cos(deg_to_rad(PlayerRig.UP_STRAIGHT_DEG - 1.0)), -sin(deg_to_rad(PlayerRig.UP_STRAIGHT_DEG - 1.0))) * 20.0
	var low_slant := Vector2(cos(deg_to_rad(PlayerRig.UP_DIAG_DEG + 1.0)), -sin(deg_to_rad(PlayerRig.UP_DIAG_DEG + 1.0))) * 20.0
	var flat := Vector2(cos(deg_to_rad(PlayerRig.UP_DIAG_DEG - 1.0)), -sin(deg_to_rad(PlayerRig.UP_DIAG_DEG - 1.0))) * 20.0
	check(PlayerRig.up_pose(Vector2(0, -12)) == "walk_up" and PlayerRig.up_pose(steep) == "walk_up", "straight up (60 degrees and more off the lane) is Joe's back view")
	check(PlayerRig.up_pose(slant) == "walk_up_diag" and PlayerRig.up_pose(low_slant) == "walk_up_diag" and PlayerRig.up_pose(Vector2(-14, -12)) == "walk_up_diag", "between 20 and 60 degrees it is his back three-quarter (the flip turns it for the left)")
	check(PlayerRig.up_pose(flat) == "" and PlayerRig.up_pose(Vector2(120, -12)) == "" and PlayerRig.up_pose(Vector2(30, 0)) == "", "flatter than that, or level, it is the ordinary walk")
	check(PlayerRig.up_pose(Vector2(0, 12)) == "" and PlayerRig.up_pose(Vector2(3, -0.4)) == "" and PlayerRig.up_pose(Vector2.ZERO) == "", "a move DOWN the screen, or one that barely rises, or none, is the ordinary walk")
	check(PlayerRig.up_pose(Vector2(-3, -12)) == PlayerRig.up_pose(Vector2(3, -12)), "left and right ask for the same drawing (the sprite's flip does the turning)")
	# ---- a POSE is drawn in place of whatever the template plays
	spr.flip_h = false
	spr.play("idle")
	player.velocity = Vector2.ZERO
	ov.set_pose(&"walk_up", 5.0)
	ov._process(0.0)
	check(ov.visible and ov.animation == "walk_up" and ov.is_playing() and is_equal_approx(spr.self_modulate.a, 0.0), "a pose is drawn and plays in place of the template's idle, the template sprite hidden")
	ov.set_pose(&"walk_up", -1.0)
	ov._process(0.0)
	check(ov.pose == &"" and ov.animation == "idle", "a pose nobody asks for any more lapses by itself: the template's animation is drawn again")
	ov.set_pose(&"nonsense", 5.0)
	ov._process(0.0)
	check(ov.animation == "idle", "a pose the overlay has no clip of is ignored")
	ov.set_pose(&"walk_up", 5.0)
	ov._process(0.0)
	ov.set_pose(&"", 5.0)
	ov._process(0.0)
	check(ov.pose == &"" and ov.animation == "idle", "an empty name clears the pose at once")
	spr.flip_h = true
	ov.set_pose(&"walk_up_diag", 5.0)
	ov._process(0.0)
	check(ov.animation == "walk_up_diag" and ov.flip_h, "a pose is flipped with the template (the diagonal turns for the left)")
	spr.flip_h = false
	# an exact scrub (the pack's kneel runs forward as the bag opens and backward as he stands)
	var nk := sf.get_frame_count("pack_kneel")
	for u in [0.0, 0.5, 1.0]:
		ov.set_pose(&"pack_kneel", 5.0, u)
		ov._process(0.0)
		var wf := clampi(int(floor(u * float(nk))), 0, nk - 1)
		check(ov.animation == "pack_kneel" and ov.frame == wf and not ov.is_playing(), "pack_kneel scrubbed to %.1f of its length shows frame %d of %d, paused" % [u, wf, nk])
	# a one-shot starts on its first frame, is not restarted by being asked for again every frame, and starts over once something else was drawn
	ov.set_pose(&"", 5.0)
	ov._process(0.0)
	ov.set_pose(&"crouch_down", 5.0)
	ov._process(0.0)
	check(ov.animation == "crouch_down" and ov.frame == 0 and ov.is_playing() and not sf.get_animation_loop("crouch_down"), "crouch_down is a one-shot and starts on its first frame")
	ov.set_frame_and_progress(5, 0.0)
	ov.set_pose(&"crouch_down", 5.0)
	ov._process(0.0)
	check(ov.frame == 5, "...asking for it again (the player does, every frame) does not restart it")
	ov.set_pose(&"", 5.0)
	ov._process(0.0)
	ov.set_pose(&"crouch_down", 5.0)
	ov._process(0.0)
	check(ov.frame == 0, "...but it starts over once something else was drawn in between")
	check(is_equal_approx(ov.clip_seconds(&"crouch_down"), float(sf.get_frame_count("crouch_down")) / sf.get_animation_speed("crouch_down")) and is_zero_approx(ov.clip_seconds(&"nonsense")), "clip_seconds is the frames over the pace, and 0 for a clip the overlay does not have")
	# a gait pose is played at |velocity| / the speed its feet are right for; one that is no gait at its own pace
	var dw := float(clips["dying_walk"]["design_speed"])
	ov.set_pose(&"dying_walk", 5.0)
	player.velocity = Vector2(dw * 0.5, 0.0)
	ov._process(0.0)
	check(is_equal_approx(ov.speed_scale, 0.5), "dying_walk is a gait: at half the speed its feet are right for it plays at half rate (%.2f)" % ov.speed_scale)
	ov.set_pose(&"dying_idle", 5.0)
	ov._process(0.0)
	check(is_equal_approx(ov.speed_scale, 1.0), "dying_idle is no gait: it plays at its own pace even while the body moves (%.2f)" % ov.speed_scale)
	player.velocity = Vector2.ZERO
	ov.set_pose(&"", 5.0)
	# the template's own names: Joe's drawing takes over from the template's, a gait by the ground speed
	for pair in [["grab", "grab"], ["crouch_idle", "crouch_idle"]]:
		spr.play(String(pair[0]))
		ov._process(0.0)
		check(ov.visible and ov.animation == String(pair[1]) and is_equal_approx(spr.self_modulate.a, 0.0), "the template's %s is Joe's drawing" % pair[0])
	var cw := float(clips["crouch_walk"]["design_speed"])
	spr.play("crouch_walk")
	player.velocity = Vector2(cw * 0.5, 0.0)
	ov._process(0.0)
	check(ov.visible and ov.animation == "crouch_walk" and is_equal_approx(ov.speed_scale, 0.5), "the template's crouch-walk is Joe's, a gait at half rate when the body moves at half the speed its feet are right for (%.2f)" % ov.speed_scale)
	player.velocity = Vector2.ZERO
	# a clip slaved to the template's own animation of that name (the hurt, the death): its progress is the template's
	for nm in ["hurt", "death"]:
		spr.play(nm)
		var nt := spr.sprite_frames.get_frame_count(nm)
		var nc := sf.get_frame_count(nm)
		spr.set_frame_and_progress(0, 0.0)
		ov._process(0.0)
		check(ov.visible and ov.animation == nm and ov.frame == 0 and not ov.is_playing() and is_equal_approx(spr.self_modulate.a, 0.0), "the %s starts on Joe's first frame when the template's does (and is slaved to it, not playing on its own)" % nm)
		var last := -1
		var monotone := true
		for f in range(nt):
			spr.set_frame_and_progress(f, 0.0)
			ov._process(0.0)
			monotone = monotone and ov.frame >= last
			last = ov.frame
		check(monotone, "...its frame never goes back while the template's moves on")
		spr.set_frame_and_progress(nt - 1, 1.0)
		ov._process(0.0)
		check(ov.frame == nc - 1, "...and it ends on Joe's last frame (%d of %d) when the template's has finished" % [ov.frame + 1, nc])
	spr.play("idle")
	ov._process(0.0)


## THE REAL PLAYER ASKS FOR THE DRAWINGS: the crouch-down once when the stance begins, the crouched search, the standing search and the crouch-walk, the dying stagger (turned the way it goes, and never left stuck), the pack's
## kneel and its open bag, a door approach / the balcony step / the back plane / the walk up the lobby steps / the walk out of a flat when they go UP the screen (and not when they go along the lane); and the one-line way back.
func _test_pose_wiring() -> void:
	print("[the player script asks for the drawings]")
	WorldState.new_game()
	var p := _make_player()
	var ps: AnimatedSprite2D = p.get_node("AnimatedSprite2D")
	PlayerRig.apply(p, ps, "blond_man")
	var po: HandDrawnOverlay = p.get_node_or_null("HandDrawnOverlay")
	check(po != null and po.sprite_frames.has_animation("crouch_down"), "a Joe with the overlay and his clips")
	if po == null:
		p.free()
		return
	p.global_position = Vector2(500.0, 388.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(po.pose == &"", "standing about asks for no pose (the idle plays)")
	# ---- crouching down: once
	var cd := po.clip_seconds(&"crouch_down")
	check(cd > 0.3 and cd < 1.0, "the crouch-down takes %.2f s: a beat, not a pause" % cd)
	p.is_crouching = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	check(po.pose == &"crouch_down" and po.animation == "crouch_down" and po.visible and p._crouch_down_t > 0.0, "going down into a crouch asks for the crouch-down, and it is what is drawn")
	await get_tree().create_timer(cd + 0.3).timeout
	po._process(0.0)
	check(is_zero_approx(p._crouch_down_t) and po.pose == &"" and po.animation == "crouch_idle" and po.visible, "...once only: then he stays down in the drawn crouch")
	# ---- a crouched search reaches low; a standing one reaches in
	WorldState.loot_open = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	check(po.pose == &"crouch_grab" and po.animation == "crouch_grab" and po.visible, "searching while crouched draws Joe reaching low (crouch_grab)")
	WorldState.loot_open = false
	Input.action_press("move_right")
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	check(ps.animation == "crouch_walk" and po.animation == "crouch_walk" and po.pose == &"" and po.visible and not po.flip_h, "creeping along crouched is Joe's own crouch-walk (no pose: the template's name is enough)")
	Input.action_release("move_right")
	p.is_crouching = false
	WorldState.loot_open = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	check(ps.animation == "grab" and po.animation == "grab" and po.visible, "searching standing is Joe's own reach (grab)")
	WorldState.loot_open = false
	await _test_turned_search(p, ps, po)
	# ---- dying: hunched, holding the body, facing the way he staggers; never left stuck
	p.is_dying = true
	p.dying_timer = 60.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	check(po.pose == &"dying_idle" and po.animation == "dying_idle" and po.visible, "dying, standing still: Joe's hunched drawing, a hand pressed to the stomach")
	Input.action_press("move_left")
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	check(po.pose == &"dying_walk" and po.animation == "dying_walk" and ps.flip_h and po.flip_h, "dying, staggering left: the dying walk, turned to face the way he goes")
	Input.action_release("move_left")
	Input.action_press("move_right")
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	check(po.pose == &"dying_walk" and not ps.flip_h and not po.flip_h, "...and turned back to the right")
	Input.action_release("move_right")
	p.is_dying = false
	WorldState.is_dying = false
	await get_tree().create_timer(0.35).timeout
	po._process(0.0)
	check(po.pose == &"" and po.animation == "idle", "when the dying ends the pose lapses by itself: Joe is never left stuck hunched")
	# dying for good clears the dying pose before the death plays (a lint: _die ends in a game over, which a test cannot take)
	var src_text := FileAccess.get_file_as_string("res://scripts/player.gd")
	var at := src_text.find('animated_sprite.play("death")')
	check(at > 0 and src_text.substr(maxi(0, at - 240), 240).contains('_set_pose("")'), "player._die clears the dying pose before the death plays (a lint of the source)")
	# ---- the pack: the kneel shown at how far down he is, then the open bag
	p.pack_phase = "kneel"
	p._pack_k = 0.5
	p._pack_pose()
	po._process(0.0)
	var nkn := po.sprite_frames.get_frame_count("pack_kneel")
	check(po.pose == &"pack_kneel" and po.animation == "pack_kneel" and po.frame == int(floor(0.5 * float(nkn))) and not po.is_playing(), "kneeling to the pack: Joe's kneel, shown at how far down he is (half way = frame %d of %d)" % [po.frame, nkn])
	p._pack_k = 0.0
	p._pack_pose()
	po._process(0.0)
	check(po.frame == 0, "...and upright again at the start (it runs backward as he stands)")
	p.pack_phase = "open"
	p._pack_pose()
	po._process(0.0)
	check(po.pose == &"pack_open" and po.animation == "pack_open" and po.visible, "at the open pack: Joe's own rummage")
	p.pack_phase = ""
	p._set_pose("")
	# ---- moving UP the screen: toward a door, onto the balcony, up to a set-back piece, up the lobby steps, out of a flat
	var seen := {}
	for c in [["a door straight ahead", 3.0, "walk_up"], ["a door a little to one side", 14.0, "walk_up_diag"], ["a door along the lane", 120.0, ""]]:
		p.global_position = Vector2(500.0, 388.0)
		_probe(po, 0.12, seen, String(c[0]))
		await p.approach_door(Vector2(500.0 + float(c[1]), 388.0), Callable())
		var got: Array = seen.get(String(c[0]), [])
		var want_anim := String(c[2]) if String(c[2]) != "" else "walk"
		check(got.size() == 3 and got[0] == String(c[2]) and got[1] == want_anim and got[2] == true, "approaching %s: %s" % [c[0], "Joe's %s" % c[2] if String(c[2]) != "" else "the ordinary walk (it goes along the lane)"])
		check(po.pose == &"" and not p.is_cutscene, "...and the pose is let go when the step ends")
	p.global_position = Vector2(500.0, 388.0)
	_probe(po, 0.15, seen, "balcony")
	await p.enter_balcony_plane(500.0)
	var gb: Array = seen.get("balcony", [])
	check(gb.size() == 3 and gb[0] == "walk_up" and gb[1] == "walk_up", "stepping up onto the balcony: Joe's back view")
	check(po.pose == &"" and p.on_balcony_plane, "...let go once he is out there")
	await p.exit_balcony_plane()
	var stub := GDScript.new()
	stub.source_code = "extends Node2D\nvar rise: float = 25.0\nvar plane_scale: float = 0.88\nvar half_span: float = 0.0\nvar lane := Vector2(0, 2000)\nfunc nearest_to(_x):\n\treturn self\n"
	stub.reload()
	var spot := Node2D.new()
	spot.set_script(stub)
	add_child(spot)
	spot.global_position = Vector2(520.0, 388.0)
	p.global_position = Vector2(500.0, 388.0)
	_probe(po, 0.1, seen, "back")
	await p.enter_back_plane(spot)
	var gk: Array = seen.get("back", [])
	check(gk.size() == 3 and gk[0] == "walk_up" and gk[1] == "walk_up", "stepping up to a set-back piece: Joe's back view")
	check(po.pose == &"" and p.back_spot == spot, "...let go once he is up there")
	await p.exit_back_plane()
	spot.free()
	p.free()
	var q := _make_player()
	PlayerRig.apply(q, q.get_node("AnimatedSprite2D"), "blond_man")
	var qo: HandDrawnOverlay = q.get_node_or_null("HandDrawnOverlay")
	q.global_position = Vector2(654.0, 386.0)
	_probe(qo, 0.4, seen, "lobby")
	await q.walk_up_and_out(654.0, 27.0, 0.76, Callable())
	var gl: Array = seen.get("lobby", [])
	check(gl.size() == 3 and gl[0] == "walk_up" and gl[1] == "walk_up", "walking up the steps out of the lobby: Joe's back view")
	q.free()
	for c in [["out of a flat to a door dead ahead", 3.0, -12.0, "walk_up"], ["out of a flat, a long way along", 80.0, -4.0, ""]]:
		var w := _make_player()
		PlayerRig.apply(w, w.get_node("AnimatedSprite2D"), "blond_man")
		var wo: HandDrawnOverlay = w.get_node_or_null("HandDrawnOverlay")
		w.global_position = Vector2(500.0, 388.0)
		_probe(wo, 0.15, seen, String(c[0]))
		await w.walk_out_through(Vector2(500.0, 388.0 + float(c[2])), Vector2(500.0 + float(c[1]), 0.0), Callable())
		var gw: Array = seen.get(String(c[0]), [])
		var want_w := String(c[3]) if String(c[3]) != "" else "walk"
		check(gw.size() == 3 and gw[0] == String(c[3]) and gw[1] == want_w, "walking %s: %s" % [c[0], "Joe's back view" if String(c[3]) != "" else "the ordinary walk"])
		w.free()
	# a Joe that asks for a pose through the helper the stair pan uses
	var s := _make_player()
	PlayerRig.apply(s, s.get_node("AnimatedSprite2D"), "blond_man")
	var so: HandDrawnOverlay = s.get_node_or_null("HandDrawnOverlay")
	check(PlayerRig.set_pose(s.get_node("AnimatedSprite2D"), "stairs_up", 3.0) and so.pose == &"stairs_up" and PlayerRig.set_pose(s, "") and so.pose == &"", "PlayerRig.set_pose (what the stair pan uses for a flight) reaches the overlay from the sprite or from the player, and clears it")
	check(not PlayerRig.set_pose(null, "stairs_up"), "...and says so when there is nothing to ask")
	var sspr: AnimatedSprite2D = s.get_node("AnimatedSprite2D")
	StairPan._play_walk(sspr, 0.0, "up", StairPan.STAIRS_BACK_POSE)
	check(so.pose == &"stairs_up", "the stair pan's flight on the floor he LEAVES is drawn in Joe's back view (his stairs clip, round 53o; it was `walk_up`; round 53p: the view follows the floor, not the way the flight goes)")
	StairPan._play_walk(sspr, 5.0, "")
	check(so.pose == &"", "...the walk across the landing is the ordinary walk (flat to the floor line)")
	StairPan._play_walk(sspr, 0.0, "up", StairPan.STAIRS_BACK_POSE)
	StairPan._play_walk(sspr, 0.0, "down", StairPan.STAIRS_FRONT_POSE)
	check(so.pose == &"stairs_down", "...and a flight on the floor he ARRIVES on in his front view (his stairs clip; the descent's flights used the ordinary walk until round 53o)")
	StairPan._play_walk(sspr, 0.0, "up", StairPan.STAIRS_FRONT_POSE)
	StairPan._play_idle(sspr)
	check(so.pose == &"" and sspr.animation == "idle", "...and the pose is let go when the pan stands him still")
	s.free()
	# ---- the one-line way back: no clips at all
	PlayerRig.joe_clips = false
	var nc := _make_player()
	PlayerRig.apply(nc, nc.get_node("AnimatedSprite2D"), "blond_man")
	var nco: HandDrawnOverlay = nc.get_node_or_null("HandDrawnOverlay")
	var ncs: AnimatedSprite2D = nc.get_node("AnimatedSprite2D")
	check(nco != null and nco.sprite_frames.get_animation_names().size() == 3 and not nco.sprite_frames.has_animation("crouch_down"), "PlayerRig.joe_clips = false (the way back): Joe has only the idle, the walk and the run - the template's own crouch, hurt and death play")
	ncs.play("crouch_idle")
	nco.set_pose(&"crouch_down", 5.0)
	nco._process(0.0)
	check(not nco.visible and is_equal_approx(ncs.self_modulate.a, 1.0) and is_zero_approx(nc._overlay_seconds("crouch_down")), "...and a pose asked for is ignored: the template's crouch is drawn")
	PlayerRig.joe_clips = true
	nc.free()


## Sample the overlay `at` seconds from now - a move in flight - into out[key] = [pose, animation, visible] (left unset if the move was over before then, which the checks report).
func _probe(po: HandDrawnOverlay, at: float, out: Dictionary, key: String) -> void:
	get_tree().create_timer(at).timeout.connect(func() -> void:
		if is_instance_valid(po):
			po._process(0.0)
			out[key] = [String(po.pose), String(po.animation), po.visible])


## THE OTHER THREE (round 61; owner 2026-12-25: "Maybe we can get you to try Amina Vivianne and Alex. See if you can make their assets"): Vivianne, Amina and Alex have every strip Joe has, cut from their own folders, with
## his frame counts, paces and drives; each frame is drawn (never empty, never cut by its cell, on the floor row where his is) and is nobody else's; they stand to one another as they should (Alex the tallest, Amina the
## shortest); the poses the player script asks for work on them; one switch puts them back on the temporary sprite and takes the overlay off a live player.
const GAIT_ANIMS := ["walk", "run", "walk_side", "walk_down_diag"]


func _test_cast(his: SpriteFrames, tmpl_frames: SpriteFrames) -> void:
	print("[the other three have every strip he has, and they are their own]")
	check(PlayerRig.hand_drawn_cast, "PlayerRig.hand_drawn_cast is on: they are in the game")
	if his == null:
		check(false, "(Joe has no strips to hold theirs against)")
		return
	var names := Array(his.get_animation_names())
	names.sort()
	var tall := {"joe": _drawn_rows(his, "idle", 0)}
	var stills := {"joe": _cell(his, "idle", 0)}
	for c in {"blond_woman": "vivianne", "bald_man": "alex", "dark_woman": "amina"}:
		var key: String = PlayerRig.key_for(c)
		var pl := _make_player()
		var s3: AnimatedSprite2D = pl.get_node("AnimatedSprite2D")
		check(not PlayerRig.apply(pl, s3, c) and s3.sprite_frames == tmpl_frames, "%s: the template sprite under them is left alone" % key)
		var o: HandDrawnOverlay = pl.get_node_or_null("HandDrawnOverlay")
		check(o != null and o.who == key, "%s: has the overlay, and it knows whose it is" % key)
		if o == null:
			pl.free()
			continue
		var sf := o.sprite_frames
		var mine := Array(sf.get_animation_names())
		mine.sort()
		check(mine == names, "%s: the same %d animations as Joe" % [key, names.size()])
		var foreign := 0
		var differs := 0
		var own_gaits := FileAccess.file_exists("res://assets/players/%s_v2/walk.json" % key)
		var bad: Array = []
		var same_as_his := 0
		var frames := 0
		for a in names:
			if not sf.has_animation(a):
				continue
			if own_gaits and GAIT_ANIMS.has(String(a)):             # (their own walk.json: held to it below)
				check(sf.get_frame_count(a) >= 6 and sf.get_animation_loop(a) and float(sf.get_meta("design_speed").get(String(a), 0.0)) > 50.0, "%s: `%s` is their own: %d frames, feet right for %.0f px/s" % [key, a, sf.get_frame_count(a), float(sf.get_meta("design_speed").get(String(a), 0.0))])
			elif ARM_KEYS.has(String(a)):                          # (no two people's takes loop alike: _test_arms holds them to what they are for)
				pass
			elif sf.get_frame_count(a) != his.get_frame_count(a) or not is_equal_approx(sf.get_animation_speed(a), his.get_animation_speed(a)) or sf.get_animation_loop(a) != his.get_animation_loop(a):
				differs += 1
				continue
			for i in range(sf.get_frame_count(a)):
				frames += 1
				var tex = sf.get_frame_texture(a, i)
				if not (tex is AtlasTexture) or not String((tex as AtlasTexture).atlas.resource_path).contains("/%s_v2/" % key):
					foreign += 1
					continue
				if not is_equal_approx(sf.get_frame_duration(a, i), his.get_frame_duration(a, i)):
					differs += 1
				var mine_px := _cell(sf, a, i)
				var his_px := _cell(his, a, mini(i, his.get_frame_count(a) - 1))
				var box := mine_px.get_used_rect()
				var his_box := his_px.get_used_rect()
				if box.size.x < 12 or box.size.y < 12 or box.position.x <= 0 or box.end.x >= 108 or box.position.y <= 0 or (his_box.end.y == 108 and box.end.y != 108):
					bad.append("%s %d %s" % [a, i, str(box)])
				if mine_px.get_data() == his_px.get_data():
					same_as_his += 1
		check(foreign == 0 and frames > 190, "%s: every one of %d frames is cut from assets/players/%s_v2" % [key, frames, key])
		check(differs == 0, "%s: with his frame counts, paces, loops and frame times" % key)
		check(bad.is_empty(), "%s: no frame is empty or cut by its cell, and each stands on the floor row where his does %s" % [key, str(bad)])
		check(same_as_his == 0, "%s: no frame is simply his (%d)" % [key, same_as_his])
		for m in (["drive", "loop_from"] if own_gaits else ["design_speed", "drive", "loop_from"]):
			check(str(sf.get_meta(m)) == str(his.get_meta(m)), "%s: the same `%s` table" % [key, m])
		tall[key] = _drawn_rows(sf, "idle", 0)
		stills[key] = _cell(sf, "idle", 0)
		# they are drawn, and do what the player script asks
		s3.play("idle")
		o._process(0.0)
		check(o.visible and o.animation == "idle" and is_equal_approx(s3.self_modulate.a, 0.0), "%s: idling, their own figure is what is seen" % key)
		pl._set_pose("walk_up")
		o._process(0.0)
		check(o.animation == "walk_up" and PlayerRig.set_pose(s3, "crouch_down") and is_equal_approx(pl._overlay_seconds("crouch_down"), 9.0 / 16.0), "%s: a pose asked for is drawn, and its length is known" % key)
		check(HandDrawnOverlay.set_gait(pl, "e", "") and String((o.sprite_frames.get_frame_texture("walk", 0) as AtlasTexture).atlas.resource_path).ends_with("%s_v2/walk_e.png" % key) and not o.sprite_frames.has_animation("run"), "%s: another walk asked for is their own strip of it" % key)
		check(HandDrawnOverlay.set_gait(pl, "se", "se") and not o.sprite_frames.has_animation("walk") and o.sprite_frames.has_animation("run"), "%s: a strip only Joe has (the quick-look walk) adds nothing, and is no error" % key)
		var last := HandDrawnOverlay.clip_frame("death", -1, key)
		check(last != null and String(last.atlas.resource_path).ends_with("%s_v2/clip_death.png" % key) and last.region.position.x == 8 * 108, "%s: the last frame of their death is their body" % key)
		# the way back, on a live player
		PlayerRig.hand_drawn_cast = false
		PlayerRig.apply(pl, s3, c)
		check(pl.get_node_or_null("HandDrawnOverlay") == null and is_equal_approx(s3.self_modulate.a, 1.0), "%s: hand_drawn_cast off takes it off again: the temporary sprite is what is seen" % key)
		pl._set_pose("walk_up")
		check(not PlayerRig.set_pose(s3, "walk_up") and pl._overlay_seconds("crouch_down") == 0.0 and not PlayerRig.drawn(key) and PlayerRig.drawn("joe"), "%s: ...asking for a pose does nothing then (no overlay, no crash, no clip), and Joe keeps his" % key)
		PlayerRig.hand_drawn_cast = true
		PlayerRig.apply(pl, s3, "blond_man")
		PlayerRig.apply(pl, s3, c)
		await get_tree().process_frame
		var again = pl.get_node_or_null("HandDrawnOverlay")
		check(again != null and again.who == key and String((again.sprite_frames.get_frame_texture("idle", 0) as AtlasTexture).atlas.resource_path).contains("/%s_v2/" % key), "%s: a player who was Joe a moment ago is them now, not a mixture" % key)
		pl.free()
	print("  rows drawn standing: ", tall)
	check(tall.get("amina", 0) <= tall["joe"] + 3 and tall.get("alex", 0) > tall["joe"] and absi(tall.get("vivianne", 0) - tall["joe"]) <= 3, "Alex stands over Joe; Amina, with her two buns, and Vivianne, with her hair, are about his height (%s)" % str(tall))
	var ks := stills.keys()
	for a in range(ks.size()):
		for b in range(a + 1, ks.size()):
			var alike := _alike(stills[ks[a]], stills[ks[b]])
			check(alike < 0.35, "%s and %s are two people: %d %% of the pixels alike" % [ks[a], ks[b], int(alike * 100.0)])


## WHAT IS IN THE HAND (round 70; owner: "then we can begin input of attacks"): each of the four has every armed move, with a fist found in every frame of it - on the figure, not beside it - and the thing they hold is laid there,
## turned with them, gone with the move; a blow plays once in the time it is given.
func _test_arms() -> void:
	print("[a weapon, a gun and a torch are in their own hands]")
	var items: Array = NeighbourRig.meta()["held"]["items"]
	for c in PlayerRig.KEYS:
		var key: String = PlayerRig.key_for(c)
		var pl := _make_player()
		var spr: AnimatedSprite2D = pl.get_node("AnimatedSprite2D")
		PlayerRig.apply(pl, spr, c)
		var o: HandDrawnOverlay = pl.get_node("HandDrawnOverlay")
		var sf := o.sprite_frames
		var grips: Dictionary = sf.get_meta("grips")
		var off: Array = []
		var n := 0
		for k in HELD_KEYS:
			var list: Array = grips.get(k, [])
			if not sf.has_animation(k) or list.size() != sf.get_frame_count(k):
				off.append("%s: %d fists" % [k, list.size()])
				continue
			for i in range(list.size()):
				n += 1
				if list[i] == null or _cell(sf, k, i).get_pixel(clampi(int(list[i][0]), 0, 107), clampi(int(list[i][1]), 0, 107)).a < 0.5:
					off.append("%s %d" % [k, i])
		check(off.is_empty() and n >= 55, "%s: a fist in every one of the %d frames that hold something, on the figure itself %s" % [key, n, str(off)])
		check(grips.keys().all(func(k) -> bool: return HELD_KEYS.has(k) or REACH_KEYS.has(k)), "%s: ...and in no others" % key)
		# through the real door
		PlayerRig.play_as(spr, "hold_idle", "katana_idle")
		o.carry("014")
		o._process(0.0)
		check(o.visible and o.animation == "hold_idle" and o.held.visible and is_equal_approx(o.held.region_rect.position.y, float(items.find("014")) * float(NeighbourRig.meta()["held"]["cell"])), "%s: the bat is in the fist, standing ready" % key)
		var x: float = o.held.position.x
		spr.flip_h = true
		o._process(0.0)
		check(is_equal_approx(o.held.position.x, -x) and o.held.flip_h, "%s: ...and turns with them (%.1f, %.1f)" % [key, x, o.held.position.x])
		spr.flip_h = false
		o.carry("")
		o._process(0.0)
		check(not o.held.visible and o.visible, "%s: nothing carried, nothing in the fist" % key)
		o.carry("003")
		PlayerRig.play_as(spr, "swing_sword", "katana_attack_continuous", 0.5)
		o._process(0.0)
		var first: int = o.frame
		var seen: Array = [first]
		for t in range(10):
			o._process(0.05)
			if not seen.has(o.frame):
				seen.append(o.frame)
		check(o.animation == "swing_sword" and first == 0 and seen.size() == sf.get_frame_count("swing_sword") and o.frame == seen.size() - 1 and o.held.visible, "%s: the cut plays through once in its half second, the blade in hand (%s)" % [key, str(seen)])
		PlayerRig.play_as(spr, "swing_sword", "katana_attack_continuous", 0.5)
		o._process(0.0)
		check(o.frame == 0, "%s: ...and a second cut starts from the top" % key)
		spr.play("idle")
		o._process(0.0)
		check(o.animation == "idle" and not o.held.visible, "%s: back to standing: the drawing is gone, and nothing hangs in the air" % key)
		PlayerRig.play_as(spr, "no_such_drawing", "katana_walk")
		o._process(0.0)
		check(not o.visible and is_equal_approx(spr.self_modulate.a, 1.0), "%s: a drawing nobody made leaves the template's own" % key)
		pl.free()


## What is heavy is held in two hands and swung with two, what is light in one (owner, round 70b), through the player's own script; and each is about as long, beside them, as the thing is.
func _test_two_hands() -> void:
	print("[the heavy ones in both hands, and every weapon its own length]")
	var held: Dictionary = NeighbourRig.meta()["held"]
	var img: Image = (load(NeighbourRig.DIR + "held.png") as Texture2D).get_image()
	var pl := _make_player()
	var slot: int = HUD.selected_slot
	var pack: Array = WorldState.inventory.duplicate()
	HUD.selected_slot = 0
	# (the bats are longer than life on purpose: at 100 cm they read as clubs on these big-headed figures; the owner, twice, round 70c)
	for row in [["001", "hold", "swing_knife", 0], ["002", "hold", "swing_sword", 0], ["003", "hold2", "swing_sword", 100], ["012", "hold2", "swing_bat", 138], ["013", "hold2", "swing_bat", 141], ["014", "hold2", "swing_bat", 134], ["017", "hold2", "swing_bat", 134]]:
		WorldState.inventory.clear()
		WorldState.add_to_inventory(row[0])
		var kind: String = pl._get_equipped_weapon_type()
		check(pl._held_pose() == row[1] and pl._held_blow(kind) == row[2], "%s: %s, %s (got %s, %s)" % [row[0], row[1], row[2], pl._held_pose(), pl._held_blow(kind)])
		if int(row[3]) == 0:
			continue
		var c := int(held["cell"])
		var r: Rect2i = img.get_region(Rect2i(0, held["items"].find(row[0]) * c, c, c)).get_used_rect()       # pointing straight ahead
		var cm := r.size.x * 175.0 / 46.0                                          # (Joe is 46 of these pixels tall)
		check(absf(cm - float(row[3])) <= 8.0, "%s is %.0f cm long beside them (about %d)" % [row[0], cm, row[3]])
	WorldState.inventory.clear()
	WorldState.inventory.append_array(pack)
	HUD.selected_slot = slot
	pl.free()


## PUT AWAY AND TAKEN OUT (round 71): searching, a long weapon is on the back and a small one on the hip and both hands are free; the switch to fighting plays the reach and ends with it in the fist, and back again.
func _test_put_away() -> void:
	print("[the weapon goes on the back or the hip, and comes off it]")
	for key in ["joe", "vivianne", "amina", "alex"]:
		var sf: SpriteFrames = HandDrawnOverlay.frames_for(key, "se2", "se", true)
		var grips: Dictionary = sf.get_meta("grips")
		for k in REACH_KEYS:
			var g: Array = grips[k]
			check(g.size() == 5 and g[0] == null and g[g.size() - 1] != null, "%s: %s starts with an empty hand and ends with the thing in the fist" % [key, k])
		var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HandDrawnOverlay.folder_of(key) + "wear.json"))
		var off: Array = []
		for need in ["idle.png", "walk_se2.png", "run_se.png", "clip_crouch_idle.png", "clip_crouch_walk.png", "clip_grab.png", "clip_walk_up.png", "clip_stairs_up.png", "clip_stairs_down.png",
				"arm_roll.png", "clip_vault_up.png", "clip_vault_over.png", "clip_vault_land.png", "clip_vault_fall.png", "clip_death.png", "arm_hide_curled.png"]:
			if not t["strips"].has(need):
				off.append(need)
		for f in t["strips"]:
			var tumbling: bool = f in ["arm_roll.png", "clip_vault_up.png", "clip_vault_over.png", "clip_death.png"]      # (rolling, going over a rail, falling dead: up and down are not what they were; a handle that is out of sight behind them may be off the picture)
			for row in t["strips"][f]:
				if tumbling:
					if row == null or row.size() < 8 or absf(row[0] - 54.0) > 54.0 or absf(row[3] - 54.0) > 40.0 or row[1] < 0.0 or row[1] > (108.0 if row[6] == 0 else 130.0) or row[4] < 8.0 or row[4] > 104.0:
						off.append("%s %s" % [f, str(row)])
				elif row == null or row.size() != 8 or row[1] < 20.0 or row[1] > 92.0 or absf(row[0] - 54.0) > 40.0:
					off.append("%s %s" % [f, str(row)])
				elif row[4] < 45.0 or row[4] > 93.0 or absf(row[3] - 54.0) > 36.0:
					off.append("%s %s" % [f, str(row)])
		check(t["strips"]["clip_death.png"][-1][7] == 1 and t["strips"]["clip_death.png"][0][7] == 0, "%s: standing, their back is behind them; dead on their face it is what is seen" % key)
		var dead: Array = t["strips"]["clip_death.png"][-1]
		var bat := HandDrawnOverlay.worn_at("014", "back", dead)
		var club := HandDrawnOverlay.worn_at("012", "back", dead)
		check(club.x > bat.x and club.y < bat.y, "%s: a golf club lies further up a body than a bat does, and higher (%s, %s)" % [key, str(club), str(bat)])
		check(off.is_empty(), "%s: a place on the back and one on the hip in every strip, on the figure, the hip's never down by the knee or the floor %s" % [key, str(off.slice(0, 4))])
	var pl := _make_player()
	var slot: int = HUD.selected_slot
	var pack: Array = WorldState.inventory.duplicate()
	var stance: bool = WorldState.is_scavenge_mode
	HUD.selected_slot = 0
	pl._carry_tick()
	var o: HandDrawnOverlay = pl.get_node("HandDrawnOverlay")
	for row in [["014", "back", "draw_back"], ["003", "back", "draw_back"], ["001", "hip", "draw_blade"], ["004", "hip", "draw_gun"], ["002", "hip", "draw_blade"]]:
		WorldState.inventory.clear()
		WorldState.add_to_inventory(row[0])
		WorldState.is_scavenge_mode = true
		pl.animated_sprite.play("idle")
		pl._carry_tick()
		o._process(0.0)
		var spr: Sprite2D = o._worn_sprites.get(row[1])
		check(o.item == "" and o.worn[row[1]] == row[0] and spr != null and spr.visible and spr.show_behind_parent == (row[1] == "back"), "%s: searching, it is on the %s and not in the hand" % [row[0], row[1]])
		pl._reach_clip = ""
		check(pl.request_mode_toggle() and pl._reach_clip == row[2] and not pl._reach_away, "...the switch reaches for it (%s)" % pl._reach_clip)
		pl._reach_tick(0.01)
		pl._carry_tick()
		o._process(0.0)
		var first: bool = spr.visible and not (o.held != null and o.held.visible)
		pl._reach_tick(pl.MODE_SWITCH_TIME)
		pl._carry_tick()
		o._process(0.0)
		check(first and o.held.visible and not spr.visible and o.animation == StringName(row[2]), "...at first it is still where it is worn, at the end in the fist, never in both")
		check(row[1] == "back" or (o._worn_arm.get_index() > spr.get_index() and not o._worn_arm.visible), "...and the near arm is drawn over what is on the hip, and only while something is")
		pl._physics_process(pl.MODE_SWITCH_TIME + 0.01)
		check(not WorldState.is_scavenge_mode and pl._reach_clip == "", "...and they are fighting")
		pl.request_mode_toggle()
		check(pl._reach_clip == row[2] and pl._reach_away, "...and put it away the same way, backwards")
		pl._physics_process(pl.MODE_SWITCH_TIME + 0.01)
	# with nothing at all in the slot there is nothing to reach for
	WorldState.inventory.clear()
	pl._reach_clip = ""
	pl.request_mode_toggle()
	check(pl._reach_clip == "", "an empty slot: no reach")
	pl.is_switching_mode = false
	WorldState.is_scavenge_mode = stance
	WorldState.inventory.clear()
	WorldState.inventory.append_array(pack)
	HUD.selected_slot = slot
	pl.free()


func _cell(sf: SpriteFrames, anim: String, i: int) -> Image:
	var t: AtlasTexture = sf.get_frame_texture(anim, i)
	return t.atlas.get_image().get_region(Rect2i(t.region))


func _drawn_rows(sf: SpriteFrames, anim: String, i: int) -> int:
	return _cell(sf, anim, i).get_used_rect().size.y


## The share of two figures' pixels (either's) that are the same colour in both.
func _alike(a: Image, b: Image) -> float:
	var either := 0
	var same := 0
	for y in range(a.get_height()):
		for x in range(a.get_width()):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if p.a < 0.5 and q.a < 0.5:
				continue
			either += 1
			if p.a >= 0.5 and q.a >= 0.5 and absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) < 0.12:
				same += 1
	return float(same) / maxf(1.0, float(either))


func _make_player() -> Node:
	var p = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	return p


## SEARCHING TURNED TOWARD THE THING (round 53i; owner 2026-12-08: "rotating to NW/NE would be preferable rather than having Joe seemingly always look forward toward the player. We need dynamic movement now we
## have animation sprites"): once the loot panel has told the player which node it is on (`face_search_node`), a standing search is the back three-quarter drawing (`grab_up`) and a crouched one `crouch_grab_up`,
## the sprite flipped toward the node; without a node the old drawings stay; shutting the panel forgets the node; a node straight above leaves his facing alone. And the clip's INTRO plays once.
func _test_turned_search(p: Node, ps: AnimatedSprite2D, po: HandDrawnOverlay) -> void:
	print("[a search turns Joe toward the node; its intro plays once]")
	var node_r := Node2D.new()
	add_child(node_r)
	node_r.global_position = p.global_position + Vector2(60.0, -40.0)
	var node_l := Node2D.new()
	add_child(node_l)
	node_l.global_position = p.global_position + Vector2(-60.0, -40.0)
	p.is_crouching = false
	ps.flip_h = true                                              # (he starts facing the wrong way for the first node, so the turn is visible)
	WorldState.loot_open = true
	p.face_search_node(node_r)
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	check(po.pose == &"grab_up" and po.animation == "grab_up" and po.visible and not ps.flip_h and not po.flip_h, "searching standing with the node on his right: the back three-quarter reach, turned right (grab_up)")
	p.face_search_node(node_l)
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	check(po.pose == &"grab_up" and ps.flip_h and po.flip_h, "...with the node on his left it is the same drawing flipped: he turns to face it")
	node_l.global_position = Vector2(p.global_position.x + 2.0, p.global_position.y - 40.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(ps.flip_h, "a node straight above him (within %.0f px of his own x) leaves his facing as it was" % float(p.get_script().get_script_constant_map()["SEARCH_TURN_DEADZONE"]))
	# the turn is for a player standing still: a held key wins (he faces the way he walks), and a roll keeps the facing it began with
	node_l.global_position = p.global_position + Vector2(-60.0, -40.0)         # the node is on his LEFT
	ps.flip_h = false
	Input.action_press("move_right")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("move_right")
	check(not ps.flip_h, "walking wins: with a key held right and the node on his left he faces right, not toward the node")
	await get_tree().physics_frame
	ps.flip_h = true
	node_l.global_position = p.global_position + Vector2(60.0, -40.0)          # now the node is on his RIGHT, and he is rolling left
	p.is_rolling = true
	p._roll_t = 5.0
	p._roll_dir = -1.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	var rolled_left: bool = ps.flip_h
	p.is_rolling = false
	p._roll_t = 0.0
	check(rolled_left, "mid-roll the facing stays the roll's (left), whatever side the node is on")
	node_l.global_position = p.global_position + Vector2(-60.0, -40.0)
	p.is_crouching = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(po.pose == &"crouch_down", "a search from a crouch goes down first (round 87)")
	await get_tree().create_timer(po.clip_seconds(&"crouch_down") + 0.1).timeout
	await get_tree().physics_frame
	po._process(0.0)
	check(po.pose == &"crouch_grab_up" and po.animation == "crouch_grab_up" and po.visible and ps.flip_h, "crouched, the same: the low reach turned toward the node on his left (crouch_grab_up)")
	node_l.free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	check(po.pose == &"crouch_grab" and po.animation == "crouch_grab", "a node that has gone (freed) leaves the plain low reach, and nothing breaks")
	p.is_crouching = false
	p.face_search_node(node_r)
	WorldState.loot_open = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	check(p._search_node == null and po.pose != &"grab_up" and po.pose != &"crouch_grab_up", "shutting the panel forgets the node: the turned drawings are not asked for any more")
	WorldState.loot_open = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	check(po.pose == &"" and po.animation == "grab", "...and the next search, before the panel has named its node, is the plain reach (grab) - the node is never carried over")
	WorldState.loot_open = false
	# the loot panel hands the player its node (a lint of the source: the panel itself needs a whole room around it)
	var lui := FileAccess.get_file_as_string("res://scripts/loot_ui.gd")
	check(lui.contains("call_group(\"player\", \"face_search_node\", anchor_node)"), "loot_ui.open tells the player which node it is on (a lint of the source)")
	# ---- the intro: grab_up plays its first frames once, then repeats from `loop_from`
	var sf := po.sprite_frames
	var lf = sf.get_meta("loop_from") if sf.has_meta("loop_from") else {}
	check(lf is Dictionary and int(lf.get("grab_up", 0)) == 3 and not lf.has("grab") and not lf.has("crouch_grab_up") and not lf.has("pack_open"), "only grab_up has an intro (3 frames); the other loops repeat from their first frame")
	check(sf.get_animation_loop("pack_open") and sf.get_animation_loop("crouch_grab_up") and sf.get_animation_loop("grab") and not sf.get_animation_loop("grab_up"), "...so grab_up is stored as once (restarted by the overlay) and the other searches and the open pack loop as before")
	ps.flip_h = false
	p.face_search_node(node_r)
	WorldState.loot_open = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	po._process(0.0)
	var n := sf.get_frame_count("grab_up")
	check(po.animation == "grab_up" and po.is_playing(), "the intro starts when the search does")
	po.set_frame_and_progress(n - 2, 0.0)                         # a moment from the end of the clip
	var seen: Array = []
	var t := 0.0
	while t < 1.6:
		await get_tree().process_frame
		po._process(0.0)
		seen.append(po.frame)
		t += get_process_delta_time()
	var order: Array = []                                           # each new frame once, in the order it showed
	for f in seen:
		if order.is_empty() or order[-1] != f:
			order.append(f)
	var at_last: int = order.find(n - 1)
	var after: Array = order.slice(at_last + 1) if at_last >= 0 else []
	var back_to_three: bool = not after.is_empty() and int(after[0]) == 3                  # straight from the last frame back to frame 3 ...
	var intro_again := false
	for f in after:
		if int(f) < 3:
			intro_again = true                                                              # ... and the intro's frames 0-2 never show again
	check(back_to_three and not intro_again and po.is_playing(), "at the end of grab_up it goes back to frame 3 and keeps going: the intro's first three frames never come back (frames in order %s)" % str(order))
	WorldState.loot_open = false
	p.face_search_node(null)
	node_r.free()
