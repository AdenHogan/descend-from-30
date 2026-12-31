extends Node

# Headless test for QUEST 006 "INTO THE BREACH" (scripts/quest_breach.gd, docs/QUESTS.md): where it is, when it begins, a pack that walks away from you, the clock, the key, the lesson, what the later
# runs find. Run: godot --headless res://tests/breach_quest_test.tscn

var failures: int = 0
const Q := "breach"


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== breach quest test ===")
	_test_sites()
	await _test_heard_in_the_corridor()
	await _test_the_pack()
	await _test_saved()
	await _test_too_slow()
	await _test_walked_away()
	await _test_backdrop()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _fresh(seed_value: int = 424242) -> void:
	WorldState.new_game()
	WorldState.survivor_rule = true
	WorldState.master_seed = seed_value
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = true
	WorldState.current_run = 1
	WorldState.quests.clear()
	WorldState.survivors.clear()
	WorldState.door_states.clear()
	WorldState.floor_states_seeded.clear()
	WorldState.inventory.clear()
	WorldState.killed_zombies.clear()
	WorldState.zombie_positions.clear()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _open_flat(apt: String) -> Node:
	WorldState.current_apartment_id = apt
	WorldState.current_floor = WorldState._apartment_floor(apt)
	WorldState.spawn_source = ""
	WorldState.saved_player_x = 0.0
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	await _frames(4)
	return room


func _close(room: Node) -> void:
	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _pack(room: Node) -> Array:
	var out: Array = []
	for z in get_tree().get_nodes_in_group("zombie"):
		if room.is_ancestor_of(z) and z.get("is_dead") != true:
			out.append(z)
	return out


func _apt() -> String:
	return str(Quests.site(Q)["apt"])


func _kill(z: Node) -> void:
	z._die()


func _test_sites() -> void:
	print("[WHERE: a breached three-room flat in every building, the same one every time]")
	var missing := 0
	var wrong := 0
	var made := 0
	for s in range(1, 121):
		_fresh(s)
		var site := Quests.site(Q)
		if site.is_empty():
			missing += 1
			continue
		var f := int(site["floor"])
		var apt := str(site["apt"])
		if WorldState.get_door_state(apt) != WorldState.DoorState.BREACHED or WorldState.apartment_span(apt) < 3 or f < 7 or f > 23 or f in WorldState.MERCHANT_FLOORS \
				or not WorldState.gun_cabinets_on_floor(f).is_empty() or Quests._fire_near(f, 1) or WorldState.cabinet_for_key_room(apt) != "":
			wrong += 1
		if str(Quests.site("ethel")["apt"]) == apt:
			wrong += 1
	check(missing == 0 and wrong == 0, "120 buildings: every one has its flat, and every flat is a fit one (%d missing, %d unfit)" % [missing, wrong])
	_fresh(7)
	var a := _apt()
	_fresh(7)
	check(_apt() == a and QuestBreach.quest_of(a) == Q and not Quests.is_quest_flat(a), "the same building always has the same flat")
	WorldState.advance_run()
	check(_apt() == a and WorldState.get_door_state(a) == WorldState.DoorState.BREACHED, "…and in the next run it has not moved")


func _corridor(f: int) -> Node:
	WorldState.current_floor = f
	WorldState.spawn_source = "stair"
	var c = load("res://scenes/building_floors.tscn").instantiate()
	add_child(c)
	await _frames(3)
	return c


func _test_heard_in_the_corridor() -> void:
	print("[HEARD: the screams start when somebody comes to the floor, and that is when it begins]")
	_fresh()
	var apt := _apt()
	var f := WorldState._apartment_floor(apt)
	check(QuestBreach.status(Q) == "waiting" and QuestBreach.record(Q).is_empty(), "nobody has come: nothing has happened yet")
	WorldState.current_run = 2
	QuestBreach.settle(Q)
	check(QuestBreach.status(Q) == "waiting", "…and a run that never got here costs nobody anything")
	var other = await _corridor(f + 1 if not (f + 1) in WorldState.MERCHANT_FLOORS else f + 2)
	check(other.get_node_or_null("BreachScreams") == null and QuestBreach.status(Q) == "waiting", "another floor hears nothing")
	await _close(other)
	var c = await _corridor(f)
	var calls = c.get_node_or_null("BreachScreams")
	check(calls != null and QuestBreach.status(Q) == "open", "on its own floor it is happening")
	check(calls != null and absf(calls.door_x - float(WorldState.APARTMENT_X[int(apt.right(2))])) < 1.0, "the screams come from that flat's door")
	check(not Quests.started(Q), "(not in the diary before the first scream)")
	await _frames(100)
	check(calls.count == 1 and Quests.started(Q), "the first scream puts it in the diary")
	var entry := ""
	for e in Quests.journal_entries():
		if e["id"] == Q:
			entry = str(e["objective"])
	check(entry.contains(apt) and not entry.contains("{"), "…with the flat's number (%s)" % entry)
	var rep := WorldState.get_listen_report_for_apartment(apt)
	check(str(rep["line"]).contains(str(Quests.def(Q)["listen"])) and int(rep["count"]) == int(QuestBreach.FOES[2]) and rep["has_big"], "an ear at the door hears the neighbour, not just a crowd (%s)" % rep["line"])
	await _close(c)


func _test_the_pack() -> void:
	print("[THE PACK: between you and the neighbour, walking away from you, slowly, minds elsewhere]")
	for s in [424242, 31, 32, 33, 34, 35, 36]:
		_fresh(s)
		var apt := _apt()
		var room = await _open_flat(apt)
		var left: bool = WorldState.get_entrance_side(apt) == "left"
		var npc: Survivor = room.quest_people[0]
		var pack := _pack(room)
		var bigs := pack.filter(func(z): return z.is_in_group("zombie_big") or str(z.scene_file_path).contains("big"))
		var ok: bool = pack.size() == 3 and bigs.size() == 1 and npc.rescuing
		var px: float = room.get_node("Player").global_position.x
		for z in pack:
			ok = ok and (z.global_position.x - px) * (npc.global_position.x - z.global_position.x) > 0.0 and absf(z.global_position.x - px) > 110.0
		if bigs.size() == 1:
			ok = ok and bigs[0].drops_key and bigs[0].key_target_apartment != "" and pack.all(func(z): return z == bigs[0] or absf(z.global_position.x - px) > absf(bigs[0].global_position.x - px))
		check(ok, "%s (door on the %s): two and their leader, all between the player (%.0f) and the neighbour (%.0f), the leader nearest the door with the key" % [apt, "left" if left else "right", px, npc.global_position.x])
		if s == 424242:
			var was: Array = pack.map(func(z): return z.global_position.x)
			await _frames(60)
			var gone := 0.0
			var away := true
			for i in pack.size():
				var d: float = (pack[i].global_position.x - was[i]) * signf(npc.global_position.x - px)
				away = away and d > 4.0 and pack[i].animated_sprite.flip_h == (npc.global_position.x < pack[i].global_position.x)
				gone = maxf(gone, d)
			check(away, "a second on, every one of them has gone a little further from the player, back turned (%.0f px at most)" % gone)
			var pace: Array = pack.map(func(z): return absf(z.velocity.x) / float(z.SPEED))
			check(pack.all(func(z): return z.mind != "investigate" or absf(z.velocity.x) < float(z.SPEED) * 0.65) and pack.any(func(z): return z.mind == "investigate"), "…slowly: about half their pace (%s)" % str(pace))
			check(pack.all(func(z): return EnemyMind.sight_scale(z) == EnemyMind.INTENT_SIGHT), "their minds are on the neighbour: they notice the player less")
			pack[0].mind = ""
			pack[0].prey = null
			check(EnemyMind.sight_scale(pack[0]) == 1.0, "…until something turns one round")
		await _close(room)


func _test_saved() -> void:
	print("[IN TIME: all of them down, the neighbour lives, the key falls, and there is something to learn]")
	_fresh()
	var apt := _apt()
	var room = await _open_flat(apt)
	var npc: Survivor = room.quest_people[0]
	check(not npc.can_talk(), "there is no talking while it is on")
	var keys_before := WorldState.world_drops.size()
	var pack := _pack(room)
	for i in pack.size():
		check(QuestBreach.status(Q) == "open", "still on with %d standing" % (pack.size() - i))
		_kill(pack[i])
		await _frames(3)
	await _frames(40)
	check(QuestBreach.status(Q) == "saved" and Quests.stage(Q) == "saved" and not npc.is_dead, "the last one down: saved")
	check(WorldState.world_drops.size() > keys_before, "their leader dropped its key")
	check(not Quests.completed(Q) and not WorldState.has_trait_flag("exact_hearing") or WorldState.character_traits().get("flags", []).has("exact_hearing"), "(nothing learnt yet)")
	var speed := WorldState.get_listen_speed_mult()
	npc.talk()
	check(npc.has_choices(), "they will talk, and there is something to ask")
	npc._on_choice(1)
	check(not Quests.completed(Q), "leave it and it is still there to come back to")
	npc.talk()
	npc._on_choice(0)
	check(Quests.completed(Q) and "Q_ears" in WorldState.quest_upgrades, "ask, and they teach you to listen")
	check(is_equal_approx(WorldState.get_listen_speed_mult(), speed * 0.6) and WorldState.has_trait_flag("exact_hearing"), "faster, and the exact number")
	check(npc.quest_id == "" and not npc.has_choices(), "that is the end of the quest: from here they are somebody you saved")
	npc.talk()
	check(npc.has_choices(), "…with things of their own to tell you")
	await _close(room)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(WorldState.survivors))
	WorldState.survivors = kept
	WorldState.advance_run()
	check(QuestBreach.status(Q) == "saved" and WorldState.has_trait_flag("exact_hearing"), "the next character still has the ear, and the neighbour is still alive")
	room = await _open_flat(apt)
	check(_pack(room).is_empty() and room.quest_people.size() == 1 and not room.quest_people[0].is_dead and room.quest_people[0].can_talk(), "their flat is quiet: them, and nothing else")
	check(room.get("_entrant_todo").is_empty(), "…and nothing on its way in")
	await _close(room)


func _test_too_slow() -> void:
	print("[TOO SLOW: the clock runs only while they are on the neighbour, and it ends]")
	_fresh()
	var apt := _apt()
	var room = await _open_flat(apt)
	var npc: Survivor = room.quest_people[0]
	await _frames(20)
	check(is_equal_approx(float(npc.rec["peril"]), QuestBreach.HOLD), "nobody has reached them: the clock has not started")
	var z = _pack(room)[0]
	z.global_position.x = npc.global_position.x + signf(z.global_position.x - npc.global_position.x) * 30.0
	await _frames(30)
	check(float(npc.rec["peril"]) < QuestBreach.HOLD, "one of them on the neighbour: it runs")
	npc._peril = 0.05
	z.global_position.x = npc.global_position.x + 30.0 * signf(z.global_position.x - npc.global_position.x)
	await _frames(12)
	check(npc.is_dead and QuestBreach.status(Q) == "lost" and Quests.stage(Q) == "lost", "out of time: they are dead")
	await _close(room)
	WorldState.advance_run()
	room = await _open_flat(apt)
	check(room.quest_people.size() == 1 and room.quest_people[0].is_dead and _pack(room).size() >= 3 and not "Q_ears" in WorldState.quest_upgrades, "the next run: a body, and an ordinary breach round it")
	await _close(room)


func _test_walked_away() -> void:
	print("[WALKED AWAY: heard and left]")
	_fresh()
	QuestBreach.begin(Q)
	QuestBreach.heard(Q)
	WorldState.advance_run()
	check(QuestBreach.status(Q) == "lost" and Quests.stage(Q) == "lost", "the hours passed, and nobody came")
	var failed := false
	for e in Quests.journal_entries():
		failed = failed or (e["id"] == Q and e["failed"])
	check(failed, "the diary says so")
	var room = await _open_flat(_apt())
	check(room.quest_people.size() == 1 and room.quest_people[0].is_dead, "…and the next character finds them")
	await _close(room)


func _test_backdrop() -> void:
	print("[SEEN FROM ABOVE: the balcony's backdrop shows the same people in the same places, and nothing moves]")
	_fresh()
	var apt := _apt()
	var room = load("res://scenes/room.tscn").instantiate()
	room.passive = true
	room.setup_apartment = apt
	WorldState.current_apartment_id = apt
	WorldState.current_floor = WorldState._apartment_floor(apt)
	add_child(room)
	await _frames(4)
	var pack: Array = _pack(room)
	var xs: Array = pack.map(func(z): return z.position.x)
	check(pack.size() == 3, "the pack is there (%d)" % pack.size())
	check(QuestBreach.scream_of({"look": 1}) == QuestBreach.SCREAM_WOMAN and QuestBreach.scream_of({"look": 2}) == QuestBreach.SCREAM_MAN, "a woman screams as a woman, a man as a man")
	await _frames(30)
	check(xs == pack.map(func(z): return z.position.x), "frozen")
	await _close(room)
	var live = await _open_flat(apt)
	var lx: Array = _pack(live).map(func(z): return z.position.x)
	var near := lx.size() == xs.size()
	for i in mini(lx.size(), xs.size()):
		near = near and absf(lx[i] - xs[i]) < 6.0
	check(near, "and the live flat has them where they stood (%s / %s)" % [xs, lx])
	await _close(live)
