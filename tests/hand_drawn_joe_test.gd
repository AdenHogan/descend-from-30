extends Node
# THE HAND-DRAWN JOE OVER THE TEMPLATE (owner 2026-12-03): every character is on the original template sprite; Joe's hand-drawn SHEET (assets/players/joe_v2/idle.png, 8 frames) plays as an overlay while
# the player is idling, and the template sprite hides for exactly that. Since round 53g the overlay also plays Joe's Pixel Lab WALK (the stored-character SE walk, "se2") and RUN ("se") by default
# (owner 2026-12-07: "If I can walk around and test this, it would be huge"). Run: godot --headless res://tests/hand_drawn_joe_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== hand-drawn Joe overlay test ===")
	await get_tree().process_frame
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
		check(sf.get_animation_names().size() == 3 and sf.has_animation("walk") and sf.has_animation("run"), "the idle, the walk and the run are hand-drawn (nothing else)")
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
	# the others have no overlay
	for c in ["blond_woman", "bald_man", "dark_woman"]:
		var pl := _make_player()
		var s3: AnimatedSprite2D = pl.get_node("AnimatedSprite2D")
		PlayerRig.apply(pl, s3, c)
		check(pl.get_node_or_null("HandDrawnOverlay") == null and s3.sprite_frames == tmpl_frames, "%s stays on the plain template" % c)
		pl.free()
	# off switch
	PlayerRig.hand_drawn_joe = false
	var p4 := _make_player()
	PlayerRig.apply(p4, p4.get_node("AnimatedSprite2D"), "blond_man")
	check(p4.get_node_or_null("HandDrawnOverlay") == null, "hand_drawn_joe off: no overlay")
	PlayerRig.hand_drawn_joe = true
	p4.free()
	player.free()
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
		check(wf.get_animation_names().size() == 2, "%s ...and nothing else (the other of walk / run is the template's)" % tag)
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
		for tmpl in ["gun_walk", "gun_run", "torch_walk", "torch_run", "crouch_walk", "katana_walk", "katana_run"]:
			if spr.sprite_frames.has_animation(tmpl):
				spr.play(tmpl)
				ov._process(0.0)
				check(not ov.visible and is_equal_approx(spr.self_modulate.a, 1.0), "%s %s is still the template's pose" % [tag, tmpl])
		player.velocity = Vector2.ZERO
	# BOTH at once (the defaults), and the ways back
	check(HandDrawnOverlay.set_gait(player, "se2", "se") and ov.sprite_frames.has_animation("walk") and ov.sprite_frames.has_animation("run") and ov.sprite_frames.get_animation_names().size() == 3, "set_gait(se2, se): idle, walk and run")
	check(HandDrawnOverlay.set_walk(player, "se") and ov.sprite_frames.has_animation("run"), "set_walk changes the walk and keeps the run PlayerRig.joe_run names")
	check(HandDrawnOverlay.set_gait(player, "nonsense", "nonsense") and ov.sprite_frames.get_animation_names().size() == 1, "a strip the art does not have adds nothing: the template walks and runs")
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
	check(bo != null and bo.sprite_frames.get_animation_names().size() == 1, "the one-line way back (joe_walk = '', joe_run = ''): a fresh Joe has only the hand-drawn idle")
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


func _make_player() -> Node:
	var p = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	return p
