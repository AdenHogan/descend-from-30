extends Node

# THE AVATAR'S FACE (round 75; docs/CHARACTERS.md "The face in the corner"). Pins which face shows for what is going on, how each one moves, that every picture a mood can ask for is really on
# every character's sheet, and - on a real player with a real thing beside them - that the HUD shows it.
# Run: godot --headless res://tests/avatar_test.tscn

const Avatar := preload("res://scripts/hud_avatar.gd")
const Standard := preload("res://scenes/enemy_zombie_standard.tscn")

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== avatar test ===")
	_test_mood()
	_test_frames()
	_test_sheets()
	await _test_live()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _test_mood() -> void:
	print("[which face]")
	check(Avatar.mood({}) == "calm" and Avatar.mood({"weapon_away": false}) == "grit", "nothing going on: calm with the weapon away, set jaw with it out")
	check(Avatar.mood({"breathless": true}) == "tired" and Avatar.mood({"breathless": true, "weapon_away": false}) == "tired", "out of breath shows in either stance")
	check(Avatar.mood({"near": 150.0}) == "scared" and Avatar.mood({"near": 60.0}) == "scream" and Avatar.mood({"near": 300.0}) == "calm", "scavenging with a thing near: frightened; on top of them: screaming; far off: calm")
	check(Avatar.mood({"near": 60.0, "weapon_away": false}) == "grit", "…with the weapon out they face it")
	check(Avatar.mood({"near": 60.0, "breathless": true}) == "scream", "fear beats being out of breath")
	check(Avatar.mood({"attacking": true, "weapon_away": false, "breathless": true}) == "attack", "a swing or a shove shows over all of it")
	check(Avatar.mood({"hurt": true, "attacking": true, "near": 10.0}) == "wince", "a blow shows over that")
	check(Avatar.mood({"dead": true, "hurt": true}) == "dead", "and dead is dead")


func _test_frames() -> void:
	print("[how it moves]")
	for m in ["calm", "grit", "scared", "scream", "tired", "wince", "attack", "dead"]:
		var seen := {}
		var known := true
		for i in 600:
			var f: String = Avatar.frame_of(m, i / 100.0, i % 200 < 10, i / 200 - 1)
			seen[f] = true
			known = known and f in Avatar.FRAMES
		var want: int = {"calm": 4, "grit": 4, "tired": 2}.get(m, 1)
		check(known and seen.size() == want, "%s: %s" % [m, ", ".join(seen.keys())])
	check(Avatar.frame_of("scared", 0.0, true) == "scared", "nobody blinks at something that close")
	for m in ["calm", "grit", "scared", "scream"]:
		var still := {}
		for i in 1000:
			still[Avatar.frame_of(m, i / 100.0, false)] = true
		check(still.size() == 1, "%s: left alone it does not move by itself (the owner: \"a bit too bouncy and moves a bit too often\")" % m)
	# ...and whatever the face does, the shoulders stay where they are: only a blow moves the figure
	for cid in Avatar.SHEETS:
		var img: Image = Avatar.SHEETS[cid].get_image()
		var moved: Array = []
		for f in Avatar.FRAMES:
			for y in range(Avatar.CELL.y):
				for x in range(Avatar.CELL.x):
					var solid: bool = img.get_pixel(Avatar.FRAMES.find(f) * Avatar.CELL.x + x, y).a > 0.5
					if solid != (img.get_pixel(x, y).a > 0.5) and not f in moved:
						moved.append(f)
		check(moved == ["wince"], "%s: the outline is the same in every face but the wince (moved: %s)" % [cid, str(moved)])
	# the dying blink: really red, really gone between, and slower than anything that could harm
	var rises := 0
	var top := 0.0
	var off := false
	var was := 0.0
	for i in 1000:
		var r: float = Avatar.dying_red(i / 100.0)
		top = maxf(top, r)
		off = off or r == 0.0
		rises += int(was < 0.3 and r >= 0.3)
		was = r
	check(top > 0.5 and off and rises >= 8 and rises <= 15, "dying: it blinks red about once a second (%d in ten), wholly red and wholly clear between" % rises)


func _test_sheets() -> void:
	print("[the sheets]")
	var src: String = FileAccess.get_file_as_string("res://tools/art/avatars.py")
	var listed: bool = src != ""
	var at := src.find("FRAMES")
	for f in Avatar.FRAMES:
		at = src.find("'%s'" % f, at) if src.find("'%s'" % f, at) >= 0 else src.find('"%s"' % f, at)
		listed = listed and at >= 0
	check(listed, "the faces are named in the order the art script draws them")
	for cid in WorldState.CHARACTER_TRAITS:
		if not Avatar.SHEETS.has(cid):
			check(false, "%s has a sheet" % cid)
			continue
		var img: Image = Avatar.SHEETS[cid].get_image()
		var size_ok: bool = img.get_size() == Vector2i(Avatar.FRAMES.size() * Avatar.CELL.x, 6 * Avatar.CELL.y)
		var hashes := {}
		var empty := 0
		for row in 6:
			for i in Avatar.FRAMES.size():
				var c: Image = img.get_region(Rect2i(Vector2i(i, row) * Avatar.CELL, Avatar.CELL))
				empty += int(c.is_invisible())
				if row < 5:
					hashes[hash(c.get_data())] = true
		check(size_ok and empty == 0 and hashes.size() == 5 * Avatar.FRAMES.size(), "%s: every face at every stage is there and none is the same as another (%d)" % [cid, hashes.size()])


func _test_live() -> void:
	print("[on a real player]")
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.god_mode = false
	WorldState.is_scavenge_mode = true
	WorldState.stamina = WorldState.get_max_stamina()
	var world := Node2D.new()
	add_child(world)
	var p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	p.global_position = Vector2(400, 386)
	p.set_physics_process(false)
	await get_tree().process_frame
	var av = HUD.avatar
	HUD.update_portrait(0)
	av._process(0.2)
	check(av.shown_mood == "calm" and av.character == WorldState.current_character(), "alone, scavenging, with their breath: calm")
	var z = Standard.instantiate()
	world.add_child(z)
	z.set_physics_process(false)
	z.global_position = Vector2(400 + Avatar.SCARED_AT - 40.0, 370)
	av._process(0.2)
	check(av.shown_mood == "scared", "a thing comes close: frightened (%s)" % av.shown_mood)
	z.global_position.x = 440.0
	av._process(0.2)
	check(av.shown_mood == "scream", "right on them: screaming (%s)" % av.shown_mood)
	z.is_dead = true
	av._process(0.2)
	check(av.shown_mood == "scared", "it goes down: the fear takes a moment to leave")
	for i in 8:
		av._process(0.2)
	check(av.shown_mood == "calm", "…and a dead one frightens nobody (%s)" % av.shown_mood)
	z.is_dead = false
	z.riser_phase = "lying"
	av._process(0.2)
	check(av.shown_mood == "calm", "one still lying there like a body is not given away by their face")
	z.riser_phase = ""
	WorldState.is_scavenge_mode = false
	for i in 8:
		av._process(0.2)
	check(av.shown_mood == "grit", "the weapon out: they face it (%s)" % av.shown_mood)
	av._blink_in = 3.0
	av._process(0.2)
	check(av.shown_frame == ("grit_right" if z.global_position.x > p.global_position.x else "grit_left"), "…and keep their eyes on it (%s)" % av.shown_frame)
	HUD._process(0.01)
	var red: Color = HUD.portrait.material.get_shader_parameter("stance")
	WorldState.is_scavenge_mode = true
	HUD._process(0.01)
	var green: Color = HUD.portrait.material.get_shader_parameter("stance")
	check(red == HUD.STANCE_COL_COMBAT and green == HUD.STANCE_COL_SCAV and red.r > red.g * 2.0 and green.g > green.r * 1.6, "the line round the figure is red in combat and green when scavenging, and follows a switch")
	WorldState.is_scavenge_mode = false
	av._process(0.01)
	p.is_attacking = true
	av._process(0.01)
	check(av.shown_frame == "attack", "a swing shows on the face")
	p.is_attacking = false
	z.queue_free()
	WorldState.stamina = 5.0
	av._process(0.2)
	check(av.shown_mood == "tired", "down in the reserve: out of breath")
	WorldState.stamina = WorldState.get_max_stamina()
	# getting hurt, and on down to the end
	HUD.update_portrait(1)
	av._process(0.01)
	check(av.shown_mood == "wince" and HUD.portrait.texture.region.position.y == Avatar.CELL.y, "a lost stage: they wince, and the mark is on them already")
	av._process(Avatar.WINCE + 0.1)
	check(av.shown_mood == "grit", "…for a moment")
	HUD.update_portrait(0)
	av._process(0.01)
	check(av.shown_mood == "grit", "getting BETTER does not hurt")
	# a blow: the avatar flashes red once and the figure in the world does not (the owner: "I don't mean the player character should turn red")
	p.is_dead = false
	WorldState.god_mode = false
	av._process(1.0)
	var calm_red: float = av.danger
	p.flash_hurt()
	av._process(0.02)
	var hit_red: float = av.danger
	check(p.is_hit and p.animated_sprite.modulate == Color.WHITE and p.modulate == Color.WHITE, "a blow does not tint the character (%s)" % str(p.animated_sprite.modulate))
	p.is_hit = false
	av._process(1.0)
	check(calm_red == 0.0 and hit_red > 0.4 and av.danger == 0.0, "…the avatar flashes red, once (%.2f, %.2f, %.2f)" % [calm_red, hit_red, av.danger])
	p.is_dying = true
	HUD.update_portrait(5)
	var reds := {}
	for i in 60:
		av._process(1.0 / 30.0)
		reds[av.danger > 0.3] = true
	check(HUD.portrait.texture.region.position.y == Avatar.ROW_SEVERE * Avatar.CELL.y and reds.size() == 2, "dying: the same face as severe, blinking red")
	p.is_dying = false
	p.is_dead = true
	av._process(0.01)
	check(HUD.portrait.texture.region.position.y == Avatar.ROW_DEAD * Avatar.CELL.y and av.danger == 0.0, "dead: the dead face, and the blinking stops")
	check(HUD.portrait.material.get_shader_parameter("cell") == Vector2(Avatar.CELL), "the line round the head is told how big one face is (or it draws the feet of the face above it)")
	# slow motion does not slow them
	p.is_dead = false
	var t0: float = av._t
	Engine.time_scale = 0.2
	av._process(0.02)
	Engine.time_scale = 1.0
	check(absf(av._t - t0 - 0.1) < 0.001, "it keeps real time while the game is slowed")
	# a stand-in in the player group has no face to read, and must not break it
	world.queue_free()
	await get_tree().process_frame
	var stub := Node.new()
	stub.add_to_group("player")
	add_child(stub)
	av._process(0.2)
	check(av.shown_mood in ["calm", "wince"], "a stand-in player is read as nobody")
	stub.queue_free()
	await get_tree().process_frame
	WorldState.is_scavenge_mode = false
	HUD.update_portrait(0)
