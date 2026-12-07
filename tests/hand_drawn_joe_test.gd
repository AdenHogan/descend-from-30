extends Node
# THE HAND-DRAWN JOE OVER THE TEMPLATE (owner 2026-12-03): every character is on the original template sprite; Joe's hand-drawn SHEET (assets/players/joe_v2/idle.png, 8 frames) plays as an overlay while
# the player is idling, and the template sprite hides for exactly that. Run: godot --headless res://tests/hand_drawn_joe_test.tscn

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
		check(sf.get_animation_names().size() == 1, "only the idle is hand-drawn so far")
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
		# walking: the template draws, the overlay is off
		spr.play("walk")
		ov._process(0.0)
		check(not ov.visible and is_equal_approx(spr.self_modulate.a, 1.0), "walking: the template draws, the overlay is off")
		await _test_pixellab_walks(player, spr, ov)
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


## JOE'S TWO PIXEL LAB WALKS (owner 2026-12-07: "better to have and not need than need and not have"): assets/players/joe_v2/walk_se.png / walk_e.png, built by tools/pixellab/walk_assemble.py, are available behind PlayerRig.joe_walk /
## HandDrawnOverlay.set_walk and OFF by default (the template's walk stays what plays). What is checked: the default; each strip's geometry frame by frame (boots on the cell's bottom row, nothing cut by an edge, the body's middle on the hip
## column so the flip turns him about himself); that the overlay draws the walk and hides the template for it; that it plays at |velocity| / the speed its feet are right for (the same 0.3-1.8 limits as every gait); that a held weapon still shows
## the template's pose; and that PlayerRig.joe_walk reaches a freshly built player.
func _test_pixellab_walks(player: Node, spr: AnimatedSprite2D, ov: HandDrawnOverlay) -> void:
	print("[Joe's two Pixel Lab walks]")
	check(PlayerRig.joe_walk == "" and not ov.sprite_frames.has_animation("walk"), "by default no Pixel Lab walk is drawn: the template walks")
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/players/joe_v2/walk.json"))
	check(meta is Dictionary and meta.get("walks") is Dictionary and int(meta.get("frames", 0)) == 9, "walk.json describes nine frames for each walk")
	var bare := Node.new()
	check(not HandDrawnOverlay.set_walk(null, "se") and not HandDrawnOverlay.set_walk(bare, "se"), "set_walk on something without an overlay says so (false)")
	bare.free()
	for w in ["se", "e"]:
		check(HandDrawnOverlay.set_walk(player, w), "(%s) set_walk switches the live overlay" % w)
		var wf := ov.sprite_frames
		check(wf.has_animation("idle") and wf.has_animation("walk") and wf.get_frame_count("walk") == 9 and wf.get_animation_loop("walk"), "(%s) the idle is kept and a looping nine-frame walk is added" % w)
		var tex := wf.get_frame_texture("walk", 0)
		check(tex is AtlasTexture and String((tex as AtlasTexture).atlas.resource_path).ends_with("joe_v2/walk_%s.png" % w), "(%s) ...cut from walk_%s.png" % [w, w])
		var img: Image = (tex as AtlasTexture).atlas.get_image()
		check(img.get_width() == 9 * 108 and img.get_height() == 108, "(%s) the strip is nine 108 px cells (%d x %d)" % [w, img.get_width(), img.get_height()])
		var worst := 0.0
		var feet_ok := true
		var edge_ok := true
		for i in range(9):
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
		check(feet_ok, "(%s) every frame's boots are on the cell's bottom row" % w)
		check(edge_ok, "(%s) no frame is cut by an edge of its cell" % w)
		check(worst <= 3.0, "(%s) the body's middle stays within 3 px of the hip column in every frame (worst %.1f px), so the flip turns him about himself" % [w, worst])
		# playing it
		var speed: float = float(meta["walks"][w]["design_speed"])
		check(speed > 5.0, "(%s) its feet are right for %.1f px/s" % [w, speed])
		spr.flip_h = false
		spr.play("walk")
		player.velocity = Vector2(150.0, 0.0)
		ov._process(0.0)
		check(ov.visible and ov.animation == "walk" and is_equal_approx(spr.self_modulate.a, 0.0), "(%s) walking: the overlay draws the walk and the template hides" % w)
		check(is_equal_approx(ov.speed_scale, clampf(150.0 / speed, HandDrawnOverlay.GAIT_MIN, HandDrawnOverlay.GAIT_MAX)), "(%s) at the game's 150 px/s it plays at %.2fx (the cap is %.1f)" % [w, ov.speed_scale, HandDrawnOverlay.GAIT_MAX])
		player.velocity = Vector2(speed * 0.5, 0.0)
		ov._process(0.0)
		check(is_equal_approx(ov.speed_scale, 0.5), "(%s) at half the speed its feet are right for it plays at half rate (%.2f)" % [w, ov.speed_scale])
		player.velocity = Vector2(1.0, 0.0)
		ov._process(0.0)
		check(is_equal_approx(ov.speed_scale, HandDrawnOverlay.GAIT_MIN), "(%s) nearly stopped it never plays slower than %.1fx (%.2f)" % [w, HandDrawnOverlay.GAIT_MIN, ov.speed_scale])
		spr.play("idle")
		ov._process(0.0)
		check(ov.animation == "idle" and is_equal_approx(ov.speed_scale, 1.0), "(%s) back to the idle: its own rate again" % w)
		spr.play("gun_walk")
		ov._process(0.0)
		check(not ov.visible and is_equal_approx(spr.self_modulate.a, 1.0), "(%s) a walk with a gun in hand is still the template's pose" % w)
		player.velocity = Vector2.ZERO
	check(HandDrawnOverlay.set_walk(player, "nonsense") and not ov.sprite_frames.has_animation("walk"), "a walk the art does not have adds nothing: the template walks")
	check(HandDrawnOverlay.set_walk(player, "") and not ov.sprite_frames.has_animation("walk"), "set_walk('') goes back to the template's walk")
	PlayerRig.joe_walk = "e"
	var fresh := _make_player()
	PlayerRig.apply(fresh, fresh.get_node("AnimatedSprite2D"), "blond_man")
	var fo: HandDrawnOverlay = fresh.get_node_or_null("HandDrawnOverlay")
	check(fo != null and fo.sprite_frames.has_animation("walk"), "PlayerRig.joe_walk = 'e' reaches a freshly built Joe")
	PlayerRig.joe_walk = ""
	fresh.free()
	await get_tree().process_frame


func _make_player() -> Node:
	var p = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	return p
