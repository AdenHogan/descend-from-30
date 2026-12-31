extends Node

# THE FIRST-TIME EXPERIENCE (round 67, docs/TUTORIAL.md): every line in the tutorial waits to be read, the instruction card says what to do and what to press on the
# device in use, the stance switch is the player's own press, and the search for a weapon points at what to search and cannot kill a slow reader.
# Plays 3003 from the shove to the key with real input events.

var failures := 0


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


func _ready() -> void:
	await get_tree().process_frame
	WorldState.story_rule = false
	_test_card_words()
	await _test_lines_wait()
	await _test_hall_cards()
	await _test_3003()
	await _test_caught_while_searching()
	TutorialManager.cancel()
	SettingsManager.note_device("kbm")
	print("ALL PASSED" if failures == 0 else "%d FAILED" % failures)
	get_tree().quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _press_key(code: int) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(2)


func _click(button: int = MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = down
		ev.position = Vector2(576, 60)
		Input.parse_input_event(ev)
		await _frames(2)


func _card() -> String:
	return str(TutorialManager.current_task().get("id", ""))


func _labels(id: String) -> Array:
	var out: Array = []
	for g in TutorialCard.glyphs_of(id):
		out.append("%s:%s" % [g["kind"], g["label"]])
	return out


func _fresh(apt: String) -> void:
	TutorialManager.cancel()
	WorldState.new_game()
	WorldState.is_first_run = true
	WorldState.packless_rule = true
	WorldState.has_backpack = false
	WorldState.opener_seen = true
	WorldState.current_floor = 30
	WorldState.current_apartment_id = apt
	WorldState.spawn_source = "door"
	WorldState.exit_spawn_x = 570.0
	WorldState.seed_floor_door_states(30)
	WorldState.is_scavenge_mode = false
	WorldState.player_health = 0
	TutorialManager.begin()
	TutorialManager.min_read_ms = 0


func _test_card_words() -> void:
	print("[the card: every task has its words and its buttons on every device, and it fits the screen]")
	for dev in ["kbm", "pad", "touch"]:
		SettingsManager.note_device(dev)
		var bad: Array = []
		for id in TutorialCard.TASKS:
			var words: String = TutorialCard.title_of(id) + " " + TutorialCard.sub_of(id)
			if words.contains("{") or TutorialCard.title_of(id) == "" or TutorialCard.title_of(id).length() > 26 or TutorialCard.sub_of(id).length() > 70:
				bad.append("%s: %s" % [id, words])
			if (TutorialCard.TASKS[id]["keys"] as Array).size() > 0 and TutorialCard.glyphs_of(id).is_empty():
				bad.append(id + " shows no button")
			for g in TutorialCard.glyphs_of(id):
				if str(g["label"]) in ["", "(unbound)"] or (g["kind"] in ["mouse", "key"] and dev != "kbm"):
					bad.append("%s on %s shows %s" % [id, dev, str(g)])
			HUD.tutorial_card.shown_id = id
			var r: Rect2 = HUD.tutorial_card.card_rect()
			if r.position.x < 170.0 or r.end.x > 1000.0:
				bad.append("%s is too wide on %s (%s)" % [id, dev, r])
		check(bad.is_empty(), "%s: %d tasks read well %s" % [dev, TutorialCard.TASKS.size(), str(bad)])
	HUD.tutorial_card.shown_id = ""
	SettingsManager.note_device("kbm")
	check(_labels("move") == ["key:A", "key:D", "or:or", "mouse:Left-click"], "walking on a keyboard: A, D or a click %s" % str(_labels("move")))
	check(_labels("shove") == ["mouse:Right-click"] and _labels("to_scavenge") == ["key:F"], "shove is the right mouse button, the stance is F")
	SettingsManager.note_device("pad")
	check(_labels("move") == ["stick:Left stick"] and _labels("shove") == ["face:B"] and _labels("to_scavenge") == ["face:Y"] and _labels("heal")[0].begins_with("dpad"),
		"a pad: the stick, B, Y, the D-pad %s" % str(_labels("heal")))
	SettingsManager.note_device("touch")
	check(_labels("move") == ["stick:Stick"] and _labels("shove") == ["pill:PUSH"] and _labels("to_scavenge") == ["pill:COMBAT"], "a phone: the buttons on its own glass %s" % str(_labels("to_scavenge")))
	SettingsManager.note_device("kbm")
	SettingsManager.rebind_slot("mode_toggle", 0, "k:G")
	check(_labels("to_scavenge") == ["key:G"], "a rebound key shows as rebound")
	SettingsManager.reset_defaults()


func _test_lines_wait() -> void:
	print("[every line the character says in the tutorial waits for a press; a hammered key cannot skip it; two never overwrite each other]")
	_fresh("")
	TutorialManager.min_read_ms = 350
	var after := [0]
	TutorialManager.say("first", func(): after[0] += 1)
	TutorialManager.say("second")
	TutorialManager.say("second")
	check(TutorialManager._queue.size() == 1, "the same words are never queued twice")
	check(get_tree().paused and HUD.dialogue_panel.visible and HUD.dialogue_label.text == "first", "a line stops the game and stays up")
	check(HUD.dialogue_hint.visible and HUD.dialogue_hint.text == "Click to continue", "…and says how to go on (%s)" % HUD.dialogue_hint.text)
	check(HUD.dialogue_label.get_theme_font_size("font_size") >= 20 and HUD.dialogue_label.get_theme_font("font") != HUD.DIALOGUE_FONT, "…in the large reading face")
	await _press_key(KEY_K)
	check(TutorialManager.is_waiting() and HUD.dialogue_label.text == "first", "a press in the first instant does not throw it away")
	for i in 200:
		await get_tree().process_frame
		if Time.get_ticks_msec() - TutorialManager._shown_msec > 400:
			break
	await get_tree().create_timer(0.4).timeout
	check(TutorialManager.is_waiting() and HUD.dialogue_label.text == "first", "…and it does not hide itself")
	SettingsManager.note_device("pad")
	check(HUD.dialogue_hint.text == "Press [A] to continue", "picking up a pad changes the words under it at once (%s)" % HUD.dialogue_hint.text)
	SettingsManager.note_device("touch")
	check(HUD.dialogue_hint.text == "Tap to continue", "…and touching the screen (%s)" % HUD.dialogue_hint.text)
	SettingsManager.note_device("kbm")
	await _click()
	check(after[0] == 1 and HUD.dialogue_label.text == "second" and get_tree().paused, "a click goes on to the next one, which was waiting its turn")
	TutorialManager._resume()
	check(not get_tree().paused and not HUD.dialogue_panel.visible, "…and then the game runs")
	TutorialManager.min_read_ms = 0
	TutorialManager.say("third")
	await _press_key(KEY_ESCAPE)
	check(not PauseMenu.visible and not get_tree().paused and not TutorialManager.is_waiting(), "Esc puts a line away, and does not open the menu on top of it")
	get_tree().paused = true
	TutorialManager.say("fourth")
	check(not TutorialManager.is_waiting(), "a line never comes up over the menu or the journal")
	get_tree().paused = false
	await _frames(2)
	check(TutorialManager.is_waiting(), "…it comes when they are put away")
	TutorialManager._resume()
	WorldState.current_floor = 29
	TutorialManager.say("passing")
	check(not get_tree().paused and HUD.dialogue_label.text == "passing" and HUD.dialogue_timer > 0.0, "below the tutorial's floor a line passes by as before")
	HUD.hide_dialogue()
	WorldState.current_floor = 30
	TutorialManager.min_read_ms = 0


func _test_hall_cards() -> void:
	print("[the corridor: walk, 3003, the key, 3002]")
	_fresh("")
	WorldState.spawn_source = ""
	var h = load("res://scenes/hallway.tscn").instantiate()
	add_child(h)
	await _phys(6)
	var pl = h.get_node("Player")
	check(_card() == "move", "it starts with how to walk (%s)" % _card())
	pl.global_position.x -= 60.0
	await _phys(3)
	check(_card() == "goto_3003", "a few steps later: where to go (%s)" % _card())
	var at: Vector2 = TutorialManager.current_task()["at"]
	check(absf(at.x - h.get_node("3003").global_position.x) < 1.0, "…and the arrow is on 3003")
	pl.global_position.x = h.get_node("3003").global_position.x
	await _phys(6)
	check(_card() == "enter_3003", "at the door: go in (%s)" % _card())
	WorldState.killed_zombies[TutorialManager.TUTORIAL_ZOMBIE_KEY] = {}
	check(_card() == "get_key", "she is dead and the key was left behind: go back for it (%s)" % _card())
	WorldState.add_key_to_inventory("3002")
	check(_card() == "goto_3002", "with the key: 3002 (%s)" % _card())
	pl.global_position.x = h.get_node("3002").global_position.x
	await _phys(6)
	check(_card() == "door_scavenge", "at a locked door in combat stance: switch, because nothing else shows there (%s)" % _card())
	WorldState.is_scavenge_mode = true
	check(_card() == "use_key", "…then use the key (%s)" % _card())
	WorldState.is_scavenge_mode = false
	# the walls name the button of what is in the hands
	var bt = h.get_node("Hint_Strike")
	SettingsManager.note_device("kbm")
	var kb: String = bt.resolved_text()
	SettingsManager.note_device("pad")
	check(kb == "HIT\n[CLICK]" and bt.resolved_text() == "HIT\n[X]", "the wall text follows the device (%s -> %s)" % [kb.c_escape(), bt.resolved_text().c_escape()])
	SettingsManager.note_device("touch")
	check(h.get_node("Hint_Listen").resolved_text() == "LISTEN", "…and never says LISTEN [LISTEN] on a phone")
	# no two blocks touch, on any device (owner: "some of those blood texts overlap")
	for dev in ["kbm", "pad", "touch"]:
		SettingsManager.note_device(dev)
		var rects: Array = []
		var hits: Array = []
		for n in h.get_children():
			if n.is_in_group("tutorial_blood"):
				var sz: Vector2 = n.block_size() + Vector2(8, 0)
				var r := Rect2(n.position.x - sz.x * 0.5, n.position.y, sz.x, sz.y)
				for o in rects:
					if r.intersects(o[1]):
						hits.append("%s on %s" % [n.name, o[0]])
				rects.append([n.name, r])
				if n.position.y < 280.0:
					hits.append("%s is too high" % n.name)
		check(hits.is_empty() and rects.size() >= 5, "%s: the writing on the walls never overlaps and sits low enough to read %s" % [dev, str(hits)])
	SettingsManager.note_device("kbm")
	h.queue_free()
	await _phys(2)
	TutorialManager.cancel()


func _open_3003():
	_fresh("3003")
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	await _frames(8)
	return room


## Shove beat onwards, by hand: put her on her feet in reach and let the lunge fire.
func _to_shove(room) -> void:
	var tz = room.tut_zombie
	var pl = room.get_node("Player")
	tz._riser_up()
	tz.tutorial_frozen = false
	room.tut_step = room.TutStep.APPROACH
	pl.global_position.x = tz.global_position.x - 30.0
	for i in 60:
		if room.tut_step == room.TutStep.PUSH:
			break
		await get_tree().physics_frame


func _test_3003() -> void:
	print("[3003: shove, switch, find, switch, hit, pack, patch up, key - each with its card]")
	var room = await _open_3003()
	var pl = room.get_node("Player")
	check(_card() == "look", "in the flat: find her (%s)" % _card())
	await _to_shove(room)
	check(TutorialManager.strict_action() == "push" and _card() == "shove", "the lunge: the shove card (%s)" % _card())
	await _press_key(KEY_K)
	check(TutorialManager.strict_action() == "push", "…which only the shove answers")
	await _click(MOUSE_BUTTON_RIGHT)
	check(HUD.dialogue_label.text == TutorialManager.LINES["3003_weapon"] and _card() == "", "then the line about a weapon, with no card over it")
	await _press_key(KEY_K)
	check(TutorialManager.strict_action() == "mode_toggle" and _card() == "to_scavenge" and not WorldState.is_scavenge_mode, "then the switch - still in combat until THEY press it (%s)" % _card())
	await _press_key(KEY_F)
	await _phys(80)
	check(WorldState.is_scavenge_mode and not get_tree().paused, "F puts them in scavenge")
	var spot = room._tut_next_spot(pl)
	check(spot != null and spot._activity() > 0.5, "the spots glow from across the flat (%.2f at %.0f px)" % [spot._activity(), absf(spot.global_position.x - pl.global_position.x)])
	check(_card() in ["goto_spot", "search"], "the card sends them to the nearest (%s)" % _card())
	WorldState.is_scavenge_mode = false
	check(_card() == "to_scavenge", "back in combat by mistake: the card says how to search again (%s)" % _card())
	WorldState.is_scavenge_mode = true
	pl.global_position.x = spot.global_position.x
	await _phys(4)
	check(_card() == "search", "standing at one: search here (%s)" % _card())
	room.tut_zombie.tutorial_frozen = true
	WorldState.add_to_inventory("006")
	WorldState.add_to_inventory("012")
	await _phys(3)
	check(HUD.dialogue_label.text == TutorialManager.LINES["3003_combat"] and WorldState.is_scavenge_mode, "the club is found: the line")
	await _press_key(KEY_K)
	check(TutorialManager.strict_action() == "mode_toggle" and _card() == "to_combat", "…and the switch back, taught the same way (%s)" % _card())
	await _press_key(KEY_F)
	await _phys(80)
	check(not WorldState.is_scavenge_mode and _card() == "swing", "in combat again: hit her (%s)" % _card())
	WorldState.player_health = 1
	pl.health_state = 1
	room.tut_zombie._die()
	await _phys(3)
	check(HUD.dialogue_label.text == TutorialManager.LINES["3003_combat_go"], "she is down: what they have just done, first")
	await _press_key(KEY_K)
	check(HUD.dialogue_label.text in [TutorialManager.LINES["3003_overloaded"], TutorialManager.LINES["3003_backpack"]], "…then the backpack line")
	await _press_key(KEY_K)
	check(_card() == "backpack", "…and its card (%s)" % _card())
	room.tut_pack.take()
	await _press_key(KEY_K)          # the pack's own line
	await _press_key(KEY_K)          # "I should patch up"
	check(room.tut_step == room.TutStep.HEAL and _card() == "heal", "patch up (%s)" % _card())
	var held = WorldState.get_instance_at(HUD.selected_slot)
	check(held != null and held.item_id == "006", "…with the bandages already in their hand")
	await _press_key(KEY_Q)
	await _phys(4)
	check(WorldState.player_health == 0 and room.tut_step != room.TutStep.HEAL, "one press heals, and the lesson goes on (health %d, step %d)" % [WorldState.player_health, room.tut_step])
	if room.tut_step == room.TutStep.KEY:
		check(_card() == "take_key", "the key is on the floor: take it (%s)" % _card())
		WorldState.add_key_to_inventory("3002")
		await _phys(3)
	check(HUD.dialogue_label.text == TutorialManager.LINES["3003_key"] and TutorialManager.is_waiting(), "the key in hand: whose it is")
	await _press_key(KEY_K)
	check(room.tut_step == room.TutStep.DONE and _card() == "leave", "…and out (%s)" % _card())
	TutorialManager.cancel()
	room.queue_free()
	await _phys(2)


func _test_caught_while_searching() -> void:
	print("[a slow reader who is caught while searching is taught the shove again, not killed]")
	var room = await _open_3003()
	var pl = room.get_node("Player")
	await _to_shove(room)
	TutorialManager._resume()
	TutorialManager._resume()
	TutorialManager._resume()
	await _phys(80)
	check(room.tut_step == room.TutStep.SCAVENGE and WorldState.is_scavenge_mode, "searching (step %d)" % room.tut_step)
	check(room.tut_zombie.tutorial_frozen, "she hangs back after the shove")
	var grabs := 0
	for round_i in 6:
		room._tut_hold_left = 0.0
		var caught := false
		for i in 600:
			pl.global_position.x = room.tut_zombie.global_position.x - 30.0
			await get_tree().physics_frame
			if TutorialManager.strict_action() == "push":
				caught = true
				break
		if not caught:
			break
		grabs += 1
		TutorialManager._resume()
		await _phys(5)
	check(grabs == 6, "every time she gets there, it is the shove card again (%d of 6)" % grabs)
	check(WorldState.player_health <= 2 and not pl.is_dead, "six catches leave them Injured at worst (health %d)" % WorldState.player_health)
	check(WorldState.is_scavenge_mode and room.tut_zombie.tutorial_frozen, "…and still searching, with room to do it")
	# her own blows are capped too
	WorldState.player_health = 3
	pl.health_state = 3
	pl.global_position.x = room.tut_zombie.global_position.x - 20.0
	room.tut_zombie.player = pl
	room.tut_zombie._deliver_attack(20.0)
	check(WorldState.player_health == 3, "…and in the fight her blows stop costing health once they are Wounded (%d)" % WorldState.player_health)
	TutorialManager.cancel()
	room.queue_free()
	await _phys(2)
