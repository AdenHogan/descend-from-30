extends Node
# A DEAD CHARACTER'S BODY IS THEIR DEATH CLIP'S LAST FRAME (round 53i for Joe; the owner's list of 2026-12-07 had "dead on floor", and the death clip ends on exactly that picture; all four since round 61). The recoverable
# body of a previous character (scripts/player_corpse.gd) used to be a rectangle and a circle for everyone. Now each is the last cell of assets/players/<name>_v2/clip_death.png, lying ON the floor line (the cell's lowest
# row is its last, so the body lies on y = 0), mirrored when they fell facing left (the corpse record keeps which way: `left`); `PlayerRig.joe_clips = false`, or their drawings switched off, brings the placeholder back.
# Run: godot --headless res://tests/corpse_art_test.tscn

const CAST := {"blond_man": "joe", "blond_woman": "vivianne", "bald_man": "alex", "dark_woman": "amina"}

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== corpse art test ===")
	await get_tree().process_frame
	_test_picture()
	await _test_record_and_spawn()
	await _test_drawn()
	await _test_still_wearing()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _test_picture() -> void:
	print("[the picture: whose it is, where it stands, which way it lies]")
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/players/joe_v2/clips.json"))
	var n: int = int(meta["clips"]["death"]["frames"])
	var c := PlayerCorpse.new()
	var seen: Array = []
	for who in CAST:
		c.character = who
		var tex := c.body_texture()
		check(tex is AtlasTexture and String((tex as AtlasTexture).atlas.resource_path).ends_with("%s_v2/clip_death.png" % CAST[who]), "%s's body is cut from their own death strip" % CAST[who])
		check(tex is AtlasTexture and (tex as AtlasTexture).region == Rect2((n - 1) * 108, 0, 108, 108), "...the LAST of its %d cells (the body lying flat on its face), 108 px square" % n)
		if not (tex is AtlasTexture):
			continue                                                 # (no picture to measure: the checks above have already failed)
		# where it lies: the cell's lowest opaque row is its last, and the rect puts that row's bottom edge ON the floor line (y = 0)
		var img: Image = (tex as AtlasTexture).atlas.get_image().get_region(Rect2i((n - 1) * 108, 0, 108, 108))
		var box := img.get_used_rect()
		check(box.end.y == 108 and box.position.y > 40 and box.size.x > box.size.y, "...its lowest row is the cell's last (%d) and it lies low - its top is row %d of 108, not standing" % [box.end.y - 1, box.position.y])
		check(not seen.has(img.get_data()), "...and it is nobody else's")
		seen.append(img.get_data())
	c.character = ""
	check(c.body_texture() == null, "somebody the game does not know keeps the placeholder")
	PlayerRig.joe_clips = false
	c.character = "blond_man"
	var none := c.body_texture() == null
	c.character = "bald_man"
	check(none and c.body_texture() == null, "with the clips switched off (PlayerRig.joe_clips) every body is the placeholder again")
	PlayerRig.joe_clips = true
	PlayerRig.hand_drawn_cast = false
	none = c.body_texture() == null
	c.character = "blond_man"
	check(none and c.body_texture() != null, "with the other three's drawings switched off (PlayerRig.hand_drawn_cast) Alex's is the placeholder and Joe's is still his")
	PlayerRig.hand_drawn_cast = true
	var r := c.body_rect()
	check(is_equal_approx(r.position.x, -54.0) and is_equal_approx(r.size.x, 108.0) and is_equal_approx(r.end.y, 0.0) and is_equal_approx(r.size.y, 108.0), "facing right: the cell's bottom edge on the floor line, the hips on x 0 (%s)" % str(r))
	c.face_left = true
	r = c.body_rect()
	check(is_equal_approx(r.position.x, -54.0) and is_equal_approx(r.size.x, 108.0) and is_equal_approx(r.end.y, 0.0) and is_equal_approx(r.size.y, 108.0), "fallen facing left: the SAME rect (mirrored about the hips when it is drawn, never a negative width - the engine keeps such a rect's left edge, which put the body a whole cell to the right) (%s)" % str(r))
	c.free()


func _test_record_and_spawn() -> void:
	print("[the corpse record keeps which way they fell; the spawn hands the body its character]")
	WorldState.new_game()
	WorldState.current_run = 1
	var scene := "res://scenes/building_floors.tscn"
	WorldState.player_corpses.clear()
	WorldState.record_player_corpse(15, scene, "", Vector2(400.0, 419.0), true)
	check(bool(WorldState.player_corpses["1"].get("left", false)) == true, "a body that fell facing left is recorded as left")
	WorldState.record_player_corpse(15, scene, "", Vector2(400.0, 419.0))
	check(WorldState.player_corpses["1"].has("left") and bool(WorldState.player_corpses["1"]["left"]) == false, "...and by default as right (the record always says)")
	WorldState.player_corpses["1"]["left"] = true
	var holder := Node2D.new()
	add_child(holder)
	WorldState.spawn_player_corpse_into(holder, 15, scene)
	var body = get_tree().get_first_node_in_group("player_corpse")
	check(body != null and body.face_left == true, "the body that is placed lies the way the record says (left)")
	check(body != null and String(body.character) == WorldState.run_character(1), "...and knows whose it is: %s, the run's character" % WorldState.run_character(1))
	check(body != null and body._body_tex is AtlasTexture and String((body._body_tex as AtlasTexture).atlas.resource_path).contains("/%s_v2/" % PlayerRig.key_for(body.character)), "...so it carries their own picture")
	body.free()
	WorldState.player_corpses["1"].erase("left")
	WorldState.spawn_player_corpse_into(holder, 15, scene)
	body = get_tree().get_first_node_in_group("player_corpse")
	check(body != null and body.face_left == false, "a record from before this round (no 'left') lies facing right")
	if body != null:
		body.free()
	holder.free()
	WorldState.player_corpses.clear()


func _test_drawn() -> void:
	print("[the body draws without a fault, a picture and the placeholder]")
	WorldState.player_corpses["1"] = {"floor": 15, "scene": "", "apartment_id": "", "x": 400.0, "y": 419.0, "feet": true, "notes": 0, "scrap": 0, "items": [], "left": false}
	var holder := Node2D.new()
	add_child(holder)
	var cell := float(HandDrawnOverlay.CELL)
	for ch in ["blond_man", "dark_woman", ""]:
		for fell_left in [false, true]:
			var way := "facing left" if fell_left else "facing right"
			var c := PlayerCorpse.new()
			c.corpse_key = "1"
			c.character = ch
			c.face_left = fell_left
			holder.add_child(c)
			await get_tree().process_frame
			await get_tree().process_frame
			check(is_instance_valid(c) and c.is_inside_tree(), "%s's body (%s) stays in the tree through two frames of drawing" % [CAST.get(ch, "a stranger"), way])
			check(is_instance_valid(c) and (c._body_tex != null) == (ch != ""), "...with %s" % ("their picture" if ch != "" else "the placeholder"))
			if is_instance_valid(c) and ch != "":
				# the SAME box for a fall either way (a whole cell, the hips on x 0, its bottom edge on the floor line), mirrored about x = 0 exactly when he fell facing left
				check(c.drawn_rect == Rect2(-cell * 0.5, -cell, cell, cell) and c.drawn_rect == c.body_rect(),
					"...and that picture really is what was drawn: a whole cell, the hips on x 0, its bottom edge on the floor line, the same box %s (drawn %s)" % [way, str(c.drawn_rect)])
				check(c.drawn_mirrored == fell_left, "...mirrored about the hips exactly when he fell facing left (%s: mirrored %s)" % [way, str(c.drawn_mirrored)])
			elif is_instance_valid(c):
				check(c.drawn_rect.size == Vector2.ZERO and not c.drawn_mirrored, "...and no picture was drawn for them, mirrored or not (drawn %s, mirrored %s)" % [str(c.drawn_rect), str(c.drawn_mirrored)])
			if is_instance_valid(c):
				c.free()
	holder.free()
	WorldState.player_corpses.clear()


## THE WEAPON IS STILL ON THE BODY (round 72, the owner: "they can find the body and even the weapon still on the body, then once they take it it is now on the next character").
func _test_still_wearing() -> void:
	print("[the body wears what they had; what is taken is gone from it, and is worn by whoever took it]")
	WorldState.new_game()
	WorldState.current_run = 1
	WorldState.wallet_balance = 0
	WorldState.scrap = 0
	WorldState.inventory.clear()
	for id in ["003", "014", "004", "001"]:
		WorldState.add_to_inventory(id)
	HUD.selected_slot = 1                                                  # the bat was in their hands
	var scene := "res://scenes/building_floors.tscn"
	WorldState.record_player_corpse(15, scene, "", Vector2(400.0, 419.0))
	check(WorldState.body_worn("1") == {"back": "014", "hip": "004"}, "the one they had out is on their back (not the sword they picked up first), the gun at the hip: %s" % str(WorldState.body_worn("1")))
	var kept: Dictionary = JSON.parse_string(JSON.stringify(WorldState.player_corpses))
	WorldState.player_corpses = kept
	check(WorldState.body_worn("1") == {"back": "014", "hip": "004"}, "...and after a save and a load")
	WorldState.current_run = 2
	WorldState.inventory.clear()
	HUD.selected_slot = 0
	var holder := Node2D.new()
	add_child(holder)
	WorldState.spawn_player_corpse_into(holder, 15, scene)
	var body = get_tree().get_first_node_in_group("player_corpse")
	await get_tree().process_frame
	await get_tree().process_frame
	check(body.drawn_worn == [["014", "back"], ["004", "hip"]], "the next character finds them with both on: %s" % str(body.drawn_worn))
	var pl: Node = load("res://scenes/player.tscn").instantiate()
	pl.set_physics_process(false)
	add_child(pl)
	pl.global_position = Vector2(4000, 386)
	var o: HandDrawnOverlay = pl.get_node_or_null("HandDrawnOverlay")
	WorldState.is_scavenge_mode = true
	pl._carry_tick()
	check(o.worn["back"] == "", "...and has nothing on their own back")
	check(WorldState.take_body_item("1", 1)["ok"], "they take the bat")
	pl._carry_tick()
	await get_tree().process_frame
	await get_tree().process_frame
	check(o.worn["back"] == "014", "...it is on THEIR back now")
	check(body.drawn_worn == [["003", "back"], ["004", "hip"]], "...and off the body's, where the sword they also had is seen: %s" % str(body.drawn_worn))
	WorldState.recover_player_corpse("1")
	await get_tree().process_frame
	await get_tree().process_frame
	check(is_instance_valid(body) and body.spent and body.drawn_worn.is_empty() and body.drawn_rect.size.x > 0.0, "everything taken: they still lie there, with nothing on them")
	holder.free()
	holder = Node2D.new()
	add_child(holder)
	WorldState.current_run = 2
	WorldState.record_player_corpse(15, scene, "", Vector2(700.0, 419.0))
	WorldState.spawn_player_corpse_into(holder, 15, scene)
	WorldState.spawn_player_corpse_into(holder, 15, scene)
	var lying: Array = get_tree().get_nodes_in_group("player_corpse")
	check(lying.size() == 2 and lying.filter(func(b): return b.spent).size() == 1, "back on the floor later: the emptied body is still there, and so is a second character who fell on the same floor")
	holder.free()
	# the owner, 2026-12-28: "They should remain even for a third run character too for that progression"
	WorldState.advance_run()
	WorldState.save_game(scene, false)
	WorldState.player_corpses.clear()
	WorldState.player_remains.clear()
	WorldState.load_game()
	holder = Node2D.new()
	add_child(holder)
	WorldState.spawn_player_corpse_into(holder, 15, scene)
	lying = get_tree().get_nodes_in_group("player_corpse")
	check(WorldState.current_run == 3 and lying.size() == 2 and lying.any(func(b): return b.corpse_key == "1" and b.spent and b.character == WorldState.run_character(1)), "the third character finds them both, the first one emptied by the second and lying there still (run %d, %d bodies), after a save and a load" % [WorldState.current_run, lying.size()])
	holder.free()
	pl.free()
	WorldState.delete_save()
	WorldState.new_game()
	check(WorldState.player_remains.is_empty(), "a new building has nobody in it")
