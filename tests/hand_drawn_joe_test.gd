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


func _make_player() -> Node:
	var p = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	return p
