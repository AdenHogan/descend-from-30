extends Node
# THE HAND-DRAWN JOE (owner 2026-12-03: "let's test it"): with `PlayerRig.hand_drawn_joe` on, Joe's sprite is the new hand-drawn art (assets/players/joe_v2/) — the 8-frame idle plays and every other animation keeps the
# procedural Joe's NAME, loop flag, speed, frame count and per-frame durations (so no script timer or animation_finished wait changes) but shows the new standing frame. Nothing else may change: the sprite's place on the
# collision feet is the same, and every other character is untouched. Run: godot --headless res://tests/hand_drawn_joe_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== hand-drawn Joe test ===")
	await get_tree().process_frame
	var old: SpriteFrames = load("res://assets/players/joe_frames.tres")
	PlayerRig.hand_drawn_joe = true
	var player := _make_player()
	var spr: AnimatedSprite2D = player.get_node("AnimatedSprite2D")
	check(PlayerRig.apply(player, spr, "blond_man"), "Joe's sprite is swapped")
	var sf: SpriteFrames = spr.sprite_frames
	check(sf != old and sf != null, "it is the hand-drawn set, not the procedural one")
	check(sf.get_frame_count("idle") == 8 and sf.get_animation_loop("idle"), "the idle is the 8-frame looping strip")
	var tex := sf.get_frame_texture("idle", 0)
	check(tex is AtlasTexture and String((tex as AtlasTexture).atlas.resource_path).ends_with("joe_v2/idle.png"), "...cut from assets/players/joe_v2/idle.png")
	check(is_equal_approx(sf.get_frame_duration("idle", 3), 0.4) and is_equal_approx(sf.get_frame_duration("idle", 0), 1.0), "the blink frame is short (x0.4), the others a full beat")
	var names_ok := true
	var shape_ok := true
	var worst := ""
	for a in old.get_animation_names():
		if not sf.has_animation(a):
			names_ok = false
			worst = String(a)
			continue
		if a == "idle":
			continue
		if sf.get_frame_count(a) != old.get_frame_count(a) or sf.get_animation_loop(a) != old.get_animation_loop(a) or not is_equal_approx(sf.get_animation_speed(a), old.get_animation_speed(a)):
			shape_ok = false
			worst = String(a)
		for i in range(old.get_frame_count(a)):
			if not is_equal_approx(sf.get_frame_duration(a, i), old.get_frame_duration(a, i)):
				shape_ok = false
				worst = String(a)
	check(names_ok, "every animation name the procedural Joe has is present (%s)" % worst)
	check(shape_ok, "every other animation keeps its frame count, loop flag, speed and per-frame durations (so no timer or wait changes) (%s)" % worst)
	var still := sf.get_frame_texture("walk", 0)
	check(still != null and sf.get_frame_texture("death", 0) == still, "the other animations show the one new standing frame (no walk / swing / hurt art drawn yet)")
	check(spr.scale == Vector2.ONE and spr.centered and spr.offset == Vector2.ZERO, "the sprite is placed as before (scale 1, centred, no offset)")
	# the same feet as the procedural Joe
	var spr2 := AnimatedSprite2D.new()
	var player2 := _make_player()
	PlayerRig.hand_drawn_joe = false
	var spr_old: AnimatedSprite2D = player2.get_node("AnimatedSprite2D")
	PlayerRig.apply(player2, spr_old, "blond_man")
	check(is_equal_approx(spr.position.y, spr_old.position.y), "the sprite stands on the same line as the procedural Joe's (%.1f vs %.1f)" % [spr.position.y, spr_old.position.y])
	check(spr_old.sprite_frames == old or spr_old.sprite_frames.get_frame_count("idle") == old.get_frame_count("idle"), "switched off, Joe is the procedural rig again")
	# the other three characters are untouched either way
	PlayerRig.hand_drawn_joe = true
	for c in ["blond_woman", "bald_man", "dark_woman"]:
		var pl := _make_player()
		var s3: AnimatedSprite2D = pl.get_node("AnimatedSprite2D")
		PlayerRig.apply(pl, s3, c)
		check(String(s3.sprite_frames.resource_path).contains(PlayerRig.key_for(c)), "%s keeps the procedural art" % c)
		pl.free()
	player.free()
	player2.free()
	spr2.free()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _make_player() -> Node:
	var p = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	return p
