extends Node

# Round 64: TALKING to the people behind locked doors (scripts/resident_word.gd, resident_npc.gd) and the living's fear of FIRE (scripts/fire_fear.gd).

const NPC := preload("res://scripts/resident_npc.gd")
var _fails := 0
var _only := ""


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fails += 1


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	for part in [["needs", _test_needs], ["words", _test_words], ["scared", _test_scared], ["hostile", _test_hostile], ["trader", _test_trader], ["press", _test_press],
			["quiet", _test_quiet], ["later", _test_later], ["fire", _test_fire], ["survivor", _test_survivor]]:
		if _only == "" or part[0] in _only.split(","):
			print("[%s]" % part[0])
			await part[1].call()
	WorldState.dev_residents = 0
	WorldState.god_mode = false
	print("ALL PASSED" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _game(run: int, dev: int, seed_at: int = 64) -> String:
	WorldState.new_game()
	WorldState.master_seed = seed_at
	WorldState.current_run = run
	WorldState.dev_residents = dev
	WorldState.is_first_run = false
	WorldState.residents.clear()
	WorldState.floor_states_seeded.clear()
	WorldState.door_states.clear()
	WorldState.inventory.clear()
	WorldState.god_mode = true
	for f in range(28, 1, -1):
		for i in range(1, 6):
			var a := str(f * 100 + i)
			if WorldState.resident_eligible(a) and not WorldState.resident_for(a).is_empty():
				return a
	return ""


func _open(apt: String) -> Node:
	if WorldState.get_door_state(apt) != WorldState.DoorState.OPEN:
		WorldState.set_door_state(apt, WorldState.DoorState.OPEN)
	WorldState.current_apartment_id = apt
	WorldState.current_floor = WorldState._apartment_floor(apt)
	WorldState.spawn_source = ""
	WorldState.saved_player_x = 0.0
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	await _frames(3)
	return room


func _close(room: Node) -> void:
	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## The player `gap` px from them, on the side nearer the middle of the flat.
func _stand(npc: Node, gap: float) -> Node:
	var p = get_tree().get_first_node_in_group("player")
	var mid: float = (npc._bounds().x + npc._bounds().y) * 0.5
	p.global_position.x = npc.global_position.x + (gap if npc.global_position.x < mid else -gap)
	p.velocity = Vector2.ZERO
	return p


func _ids(npc: Node) -> Array:
	return npc._menu.map(func(c): return c["id"])


func _pick(npc: Node, id: String) -> void:
	npc._on_choice(_ids(npc).find(id))


func _aided() -> int:
	return int(WorldState.run_chronicle[WorldState.current_run - 1].get("npcs_aided", 0)) if WorldState.run_chronicle.size() >= WorldState.current_run else 0


func _test_needs() -> void:
	var bad := []
	var seen := {}
	for sd in 30:
		_game(1 + sd % 3, 1, 500 + sd)
		for a in ["2703", "2104", "1202", "805"]:
			var rec := WorldState._roll_resident(a)
			var n := ResidentWord.need_of(rec, a)
			seen[n] = true
			if n in rec["goods"].map(func(g): return g["id"]) or n == rec["weapon"] or not ResidentWord.NEEDS.has(n):
				bad.append([a, n])
			var again := WorldState._roll_resident(a)
			if ResidentWord.need_of(again, a) != n or ResidentWord.need_of(JSON.parse_string(JSON.stringify(rec)), a) != n:
				bad.append("moved " + a)
	check(bad.is_empty() and seen.size() == ResidentWord.NEEDS.size(), "everybody is short of one thing they have not got, the same one every time you ask (%d kinds, %s)" % [seen.size(), str(bad)])
	for id in ResidentWord.NEEDS:
		check(SurvivorWord.ITEM_SAID.has(id) and ItemData.get_item(id).has("name"), "%s can be said" % id)


func _test_words() -> void:
	var lines := WorldState.resident_lines()
	var missing := []
	for t in ["scared", "hostile", "trader", "quiet"]:
		for m in ["talk", "need_ask", "need_again", "need_thanks", "friend_again", "friend_search", "friend_chat"] + (["settle"] if t in ["scared", "quiet"] else []) \
				+ (["goods", "price"] if t == "trader" else []):
			if Array(lines.get(t, {}).get(m, [])).is_empty():
				missing.append(t + "." + m)
	for m in ["word_owed", "word_ask", "word_spot", "word_seen", "word_nowhere", "tip_fire", "tip_blocked", "tip_growth", "tip_big", "tip_workshop", "tip_trader", "fire"]:
		if Array(lines["quiet"].get(m, [])).is_empty() or Array(Survivor.lines()["all"].get(m, [])).is_empty():
			missing.append(m)
	check(missing.is_empty(), "there is a line for every moment of a talk (missing %s)" % str(missing))


func _test_scared() -> void:
	var apt := _game(2, 2)
	var room = await _open(apt)
	var npc = room.resident
	WorldState.is_scavenge_mode = true
	var p = _stand(npc, 180.0)
	await _frames(30)
	check(npc.can_talk() == false and not npc.settled, "straight in, they will not talk")
	await _frames(100)
	check(npc.settled and npc.last_moment == "settle", "keep still with your weapon down and they settle ('%s')" % npc.last_line)
	_stand(npc, 60.0)
	var x0: float = npc.global_position.x
	await _frames(30)
	check(npc.settled and absf(npc.global_position.x - x0) < 1.0 and npc.interact_ready(), "you can walk up to them, and talk")
	npc.talk()
	check(_ids(npc) == ["need", "bye"], "one question to ask (%s)" % str(_ids(npc)))
	_pick(npc, "need")
	var need: String = npc.rec["need"]
	check(SurvivorWord.ITEM_SAID[need] in npc.last_line.to_lower() and not npc.last_line.contains("{"), "they tell you: '%s'" % npc.last_line)
	check(ResidentWord.journal().size() == 1 and not ResidentWord.journal()[0]["done"] and apt in ResidentWord.journal()[0]["text"], "it is in the journal (%s)" % str(ResidentWord.journal()))
	check(_ids(npc) == ["give", "bye"] and not npc._menu[0]["enabled"] and not npc.give_need(), "nothing on you to give")
	_pick(npc, "bye")
	check(not npc.has_choices(), "'I'm going' ends it")
	for i in 2:
		WorldState.add_to_inventory(need)
	var before: int = WorldState.inventory.reduce(func(n, inst): return n + (inst.count if inst.item_id == need else 0), 0)
	var a0 := _aided()
	npc.talk()
	_pick(npc, "give")
	var after: int = WorldState.inventory.reduce(func(n, inst): return n + (inst.count if inst.item_id == need else 0), 0)
	check(before - after == 1 and ResidentWord.is_friend(npc.rec) and npc.last_moment == "need_thanks", "you give ONE and they are a friend (%d -> %d)" % [before, after])
	check(_aided() == a0 + 1 and ResidentWord.journal()[0]["done"], "it counts, and the journal strikes it out")
	check("spot" in _ids(npc) and "ask" in _ids(npc), "and they owe you a favour (%s)" % str(_ids(npc)))
	_pick(npc, "spot")
	check(SurvivorWord.spots().size() == 1 and SurvivorWord.spots().keys()[0] in npc.last_line and not npc.last_line.contains("{"), "which is a real promise: '%s'" % npc.last_line)
	check(not ("spot" in _ids(npc)), "one favour, spent")
	npc._hush()
	npc.on_scavenge("start", apt)
	npc.on_scavenge("take", apt)
	check(npc.last_moment == "friend_search" and not npc.violent, "go through their things: they do not mind")
	p.velocity.x = 260.0
	await _frames(10)
	check(npc.state == "wary", "nor do they run from you any more")
	npc.receive_push(200.0)
	check(not ResidentWord.is_friend(npc.rec), "until you raise a hand to them")
	await _close(room)
	# undone by rushing, by standing over them, by searching
	apt = _game(2, 2, 65)
	room = await _open(apt)
	npc = room.resident
	npc.settled = true
	p = _stand(npc, 100.0)
	npc._tick_settling(p, 100.0, true, 0.1)
	check(npc.settled, "(settled)")
	p.velocity.x = 200.0
	npc._tick_settling(p, 100.0, true, 0.1)
	check(not npc.settled, "rush at them and it is gone")
	p.velocity.x = 0.0
	for i in 60:
		npc._tick_settling(p, 40.0, true, 0.1)
	check(not npc.settled, "standing over them never earns it")
	npc.settled = true
	npc.on_scavenge("start", apt)
	check(not npc.settled, "nor does going through their things")
	await _close(room)


func _test_hostile() -> void:
	var apt := _game(1, 3)
	var room = await _open(apt)
	var npc = room.resident
	_stand(npc, 90.0)
	await _frames(40)
	check(npc.interact_ready(), "a hostile one squared up to you can be talked to")
	npc.talk()
	var x0: float = npc.global_position.x
	await _frames(60)
	check(npc.has_choices() and absf(npc.global_position.x - x0) < 0.5 and not npc.violent, "and stands and waits for your answer")
	_pick(npc, "need")
	WorldState.add_to_inventory(npc.rec["need"])
	npc.talk()
	check(npc.give_need() and ResidentWord.is_friend(npc.rec), "what they are short of wins them over")
	npc._hush()
	for i in 3:
		npc.on_scavenge("start", apt)
	npc.on_scavenge("take", apt)
	_stand(npc, 20.0)
	await _frames(150)
	check(not npc.violent and npc.offer.is_empty(), "no warning, no fight, however near you stand")
	npc.receive_damage(1, "blunt")
	check(npc.violent and not npc.can_talk(), "hit them and the talking is over")
	await _close(room)


func _test_trader() -> void:
	var apt := _game(1, 4)
	WorldState.resident_for(apt)["goods"] = [{"id": "007", "amount": 0}, {"id": "021", "amount": 0}]
	var room = await _open(apt)
	var npc = room.resident
	_stand(npc, 95.0)
	await _frames(40)
	WorldState.add_to_inventory("024")
	WorldState.add_to_inventory("018")
	WorldState.add_to_inventory("013")
	npc.talk()
	check(_ids(npc) == ["need", "trade", "bye"], "a trader has a shop as well (%s)" % str(_ids(npc)))
	_pick(npc, "trade")
	check(_ids(npc) == ["good:0", "good:1", "back"], "all of it on show")
	_pick(npc, "good:0")
	check(npc._payable.map(func(i): return i.item_id) == ["013"], "a first aid kit costs something good: not the rope, not an empty bottle (%s)" % str(npc._payable.map(func(i): return i.item_id)))
	_pick(npc, "back")
	_pick(npc, "trade")
	_pick(npc, "good:1")
	check(npc._payable.map(func(i): return i.item_id) == ["013", "018", "024"], "a battery goes for less, your best thing first (%s)" % str(npc._payable.map(func(i): return i.item_id)))
	var a0 := _aided()
	HUD.selected_slot = 2
	_pick(npc, "pay:1")
	var have: Array = WorldState.inventory.map(func(i): return i.item_id)
	check("021" in have and not ("018" in have) and "013" in have and have.size() == 3, "the rope for the battery, and nothing else moved (%s)" % str(have))
	check(WorldState.get_instance_at(HUD.selected_slot).item_id == "013", "still holding what you were holding")
	check(_aided() == a0 + 1 and npc.offer.is_empty() and npc.has_choices(), "it counts once, and the shop stays open")
	WorldState.add_to_inventory(ResidentWord.need_of(npc.rec, apt))
	npc.rec["asked"] = true
	check(npc.give_need() and _aided() == a0 + 1, "helping them after a swap is not counted twice")
	# no room for what they give: everything back where it was
	WorldState.inventory.clear()
	npc.rec["goods"] = [{"id": "016", "amount": 4}]
	WorldState.add_to_inventory("006")
	WorldState.add_to_inventory("006")
	while WorldState.add_to_inventory("013"):
		pass
	var was: Array = WorldState.inventory.map(func(i): return [i.item_id, i.count])
	npc._menu_price(0)
	npc._agree(npc._payable.map(func(i): return i.item_id).find("006"))
	check(WorldState.inventory.map(func(i): return [i.item_id, i.count]) == was and npc.offer.is_empty(), "a full pack: no swap, nothing lost")
	await _close(room)


func _test_press() -> void:
	var apt := _game(1, 3)
	var room = await _open(apt)
	var npc = room.resident
	# nothing else within reach of the press
	for n in get_tree().get_nodes_in_group(InteractArbiter.GROUP):
		if n != npc:
			n.remove_from_group(InteractArbiter.GROUP)
	_stand(npc, 85.0)
	await _frames(40)
	await get_tree().process_frame
	check(npc._prompt.contains("Talk"), "[Talk] is offered ('%s')" % npc._prompt)
	Input.action_press("interact")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("interact")
	check(npc.has_choices(), "the press opens it")
	await get_tree().process_frame
	var ev := InputEventAction.new()
	ev.action = "item_next"
	ev.pressed = true
	npc._input(ev)
	check(npc._answers.pick == 0, "the wheel lights an answer")
	OS.delay_msec(60)
	Input.action_press("interact")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("interact")
	check(bool(npc.rec.get("asked", false)), "the next press gives it")
	var vp := get_viewport().get_visible_rect().size
	await _frames(2)
	check(npc._bubble.size.x < vp.x * 0.5 and npc._bubble.position.y >= 0.0, "it fits the screen (%s)" % str(npc._bubble.size))
	await _frames(40)
	var face: Rect2 = npc.Tail.face_of(npc._bubble)
	for side in [-20.0, 20.0]:                                     # a speaker right beside the player: a bubble centred on them would cover the face
		npc._bubble.set_meta("slid", 0.0)
		for _i in 40:
			npc.Tail.seat(npc._bubble, face.get_center() + Vector2(side, 0.0))
		check(not Rect2(npc._bubble.position, npc._bubble.size).intersects(face), "right beside them (%+.0f) it slides off to the speaker's side (%s)" % [side, npc._bubble.position])
	check(npc.has_choices() and face.has_area() and not Rect2(npc._bubble.position, npc._bubble.size).intersects(face), "no answer lies across the player's face (bubble %s %s, face %s)" % [npc._bubble.position, npc._bubble.size, face])
	_stand(npc, 320.0)
	await _frames(4)
	check(not npc.has_choices(), "walk away and it closes")
	await _close(room)


func _test_quiet() -> void:
	var apt := _game(1, 2)
	var room = await _open(apt)
	var npc = room.resident
	check(not npc.script_lines.is_empty(), "(a resident with one of the owner's scripts)")
	npc._enter_t = 0.0
	npc.settled = true
	_stand(npc, 60.0)
	npc.talk()
	_pick(npc, "need")
	check(npc.last_line.begins_with("(") and SurvivorWord.ITEM_SAID[npc.rec["need"]] in npc.last_line, "answers without words: '%s'" % npc.last_line)
	check(npc.say("leave_demand") == "" and npc.say("calm") == "", "and the pools are still not theirs")
	WorldState.add_to_inventory(npc.rec["need"])
	npc.give_need()
	_pick(npc, "ask")
	_pick(npc, "item:015")
	check(npc.last_line.begins_with("(") and npc.last_line.contains("torch") and not npc.last_line.contains("{"), "the favour too: '%s'" % npc.last_line)
	await _close(room)


func _test_later() -> void:
	var apt := _game(1, 3)
	var rec: Dictionary = WorldState.resident_for(apt)
	WorldState.set_door_state(apt, WorldState.DoorState.OPEN)
	ResidentWord.need_of(rec, apt)
	check(ResidentWord.befriend(rec, apt) and not ResidentWord.befriend(rec, apt), "a friend is made once")
	check(not WorldState.haven_flat(apt), "nothing changes this run")
	WorldState.dev_residents = 0
	WorldState.current_run = 2
	var there: Dictionary = WorldState.resident_for(apt)
	check(not there.is_empty() and there["look"] == rec["look"] and ResidentWord.is_friend(there) and SurvivorWord.owed(there), "the next character finds the same person there, still owing")
	check(not WorldState.flat_lays_ordinary_dead(apt), "and nothing else in the flat with them")
	var room = await _open(apt)
	check(room.resident != null and not room.resident.is_dead, "at home")
	await _frames(40)
	check(room.resident.last_moment == "friend_again", "glad to see you ('%s')" % room.resident.last_line)
	await _close(room)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(WorldState.residents))
	WorldState.residents = saved
	check(WorldState.resident_for(apt)["look"] == rec["look"], "through a save")
	WorldState.residents["%s:2" % apt]["dead"] = true
	WorldState.current_run = 3
	check(WorldState.resident_for(apt).is_empty(), "killed in the second run, gone in the third")


func _test_fire() -> void:
	var apt := _game(1, 3)
	var room = await _open(apt)
	var npc = room.resident
	WorldState.god_mode = true
	_stand(npc, 90.0)
	await _frames(40)
	var hp: int = npc.current_hp
	var p = get_tree().get_first_node_in_group("player")
	var side := signf(p.global_position.x - npc.global_position.x)
	var fire := MolotovFire.spawn(room, Vector2(npc.global_position.x + side * 150.0, 353.0))
	p.global_position.x = npc.global_position.x + side * 280.0
	await _frames(200)
	var gap: float = absf(npc.global_position.x - fire.global_position.x)
	check(fire.is_burning() and npc.current_hp == hp and gap > fire.extent(), "a fire between you is a wall to them as well (%.0f off, the flames reach %.0f)" % [gap, fire.extent()])
	fire.free()
	npc._fire = FireFear.new()
	fire = MolotovFire.spawn(room, Vector2(npc.global_position.x, 353.0))
	await _frames(150)
	check(npc.current_hp < hp and npc.current_hp > 0, "burst at their feet it burns them (hp %d -> %d)" % [hp, npc.current_hp])
	check(not FireFear.hot_at(npc) or npc._fire._walled(npc, npc._bounds(), -1.0) or npc._fire._walled(npc, npc._bounds(), 1.0), "and they get out of it")
	fire.free()
	npc.violent = false                        # calm again, and well outside the stretch they keep to
	npc.state = "wary"
	npc._home_x = npc._bounds().x + 130.0
	npc.global_position.x = npc._bounds().y - 40.0
	var x0: float = npc.global_position.x
	check(x0 > npc._leash().y + 20.0, "(outside their own stretch: %.0f, it ends at %.0f)" % [x0, npc._leash().y])
	var jumped := 0.0
	for i in 60:
		var x: float = npc.global_position.x
		await get_tree().physics_frame
		jumped = maxf(jumped, absf(npc.global_position.x - x))
	check(jumped < 8.0, "nobody jumps back to their corner when it is out (%.1f px in a frame, from %.0f)" % [jumped, x0])
	await _close(room)


func _test_survivor() -> void:
	WorldState.new_game()
	WorldState.current_floor = 17
	WorldState.survivor_rule = false
	WorldState.is_first_run = false
	WorldState.spawn_source = "stair"
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await _frames(3)
	for z in get_tree().get_nodes_in_group("zombie"):
		z.free()
	var rec := {"key": "t", "role": "defender", "floor": 17, "apt": "", "look": 1, "weapon": "013", "ammo": 0, "gift": "", "gift_n": 0, "hp": 6, "max_hp": 6,
		"dead": false, "x": -1.0, "post": 640.0, "post_kind": "", "spot": 0.5, "met": 0, "aided": false, "calm": false, "gave": false, "quest": ""}
	var s := Survivor.spawn(bf, rec, 419.0, 640.0)
	bf.get_node("Player").global_position.x = 300.0
	await _frames(5)
	var fire := MolotovFire.spawn(bf, Vector2(660.0, 419.0))
	await _frames(90)
	check(not FireFear.hot_at(s) and s.global_position.x < 660.0 and not s.is_dead, "a survivor runs clear of it, the short way (x %.0f)" % s.global_position.x)
	var lo := INF
	var hi := -INF
	for i in 120:
		await get_tree().physics_frame
		lo = minf(lo, s.global_position.x)
		hi = maxf(hi, s.global_position.x)
	check(hi - lo < 45.0 and not FireFear.hot_at(s), "and waits there, no darting back to the post through it (%.0f..%.0f)" % [lo, hi])
	fire.free()
	await _frames(240)
	check(absf(s.global_position.x - 640.0) < 10.0, "then goes back to it (x %.0f)" % s.global_position.x)
	# pinned with bare hands
	s.kind = "fists"
	var z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	bf.add_child(z)
	z.set_physics_process(false)
	z.global_position = Vector2(s.global_position.x + 40.0, 370.0)
	await _frames(20)
	check(s.behaviour == "cower" and s._wind < 0.0, "nothing to fight with and one of them on top: they cover their head (%s)" % s.behaviour)
	z.free()
	bf.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
