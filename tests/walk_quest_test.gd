extends Node

# Headless test for QUEST 007 "ESCORT TO SAFETY" (scripts/quest_walk.gd, docs/QUESTS.md): where they are and live, how they keep with you, stay behind you, wait, come through doors and stairs, are left
# behind or lost, get home, and what the next characters find. Run: godot --headless res://tests/walk_quest_test.tscn

var failures: int = 0
const Q := "walk"


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== walk quest test ===")
	Engine.time_scale = 3.0
	if "home" in OS.get_cmdline_user_args():
		await _test_home()
		get_tree().quit()
		return
	_test_sites()
	await _test_asked()
	await _test_keeps_with_you()
	await _test_behind_you()
	await _test_wait_here()
	await _test_floor_to_floor()
	await _test_left_behind()
	await _test_flats()
	await _test_lost()
	await _test_home()
	await _test_past_home()
	await _test_next_character()
	await _test_flames()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _fresh(seed_value: int = 424242) -> void:
	WorldState.new_game()
	WorldState.survivor_rule = true
	WorldState.master_seed = seed_value
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = true
	WorldState.dev_survivors = 0
	WorldState.current_run = 1
	for d in [WorldState.quests, WorldState.survivors, WorldState.door_states, WorldState.floor_states_seeded, WorldState.killed_zombies, WorldState.zombie_positions, WorldState.world_drops]:
		d.clear()
	WorldState.inventory.clear()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _corridor(floor_num: int, keep_things: bool = false) -> Node:
	WorldState.current_floor = floor_num
	WorldState.spawn_source = ""
	WorldState.seed_floor_door_states(floor_num)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z) and not (keep_things and str(z.get("spawn_key")).begins_with("q:")):
			z.free()
	return bf


func _close(root: Node) -> void:
	root.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _them(root: Node) -> Survivor:
	for s in get_tree().get_nodes_in_group("survivor"):
		if root.is_ancestor_of(s) and s.role == "walker" and not s.is_queued_for_deletion():
			return s
	return null


func _stand(root: Node, x: float) -> void:
	root.get_node("Player").global_position.x = x


## A corridor with them walking with you in it.
func _walking(floor_num: int = -1, x: float = 700.0) -> Node:
	_fresh()
	Quests.site(Q)
	Quests.state_of(Q)["started"] = true
	QuestWalk._go("walking")
	var f: int = floor_num if floor_num > 0 else int(Quests.site(Q)["floor"]) - 1
	QuestWalk._put(f, "", x)
	var bf = await _corridor(f)
	_stand(bf, x)
	await _frames(4)
	return bf


func _thing(root: Node, x: float, still: bool = true) -> Node:
	var z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	z.position = Vector2(x, 370.0)
	root.add_child(z)
	if still:
		z.set_physics_process(false)
	return z


func _room(apt: String, x: float = 0.0) -> Node:
	WorldState.current_apartment_id = apt
	WorldState.current_floor = WorldState._apartment_floor(apt)
	WorldState.exit_spawn_x = float(WorldState.APARTMENT_X[int(apt.right(2))])
	WorldState.saved_player_x = x
	WorldState.saved_player_y = 319.0 if x > 0.0 else 0.0
	var r = load("res://scenes/room.tscn").instantiate()
	add_child(r)
	await _frames(6)
	return r


## A flat you can walk into, on this floor, that is nobody's.
func _open_flat(f: int) -> String:
	WorldState.seed_floor_door_states(f)
	var apt := "%d03" % f
	WorldState.door_states[apt] = WorldState.DoorState.OPEN
	return apt


func _test_sites() -> void:
	print("[WHERE THEY ARE, AND WHERE THEY LIVE]")
	var bad: Array = []
	var shared := 0
	var floors := {}
	for s in range(1, 121):
		_fresh(s)
		var at := Quests.site(Q)
		if at.is_empty():
			bad.append([s, "nowhere"])
			continue
		var f := int(at["floor"])
		var to := int(at["to"])
		floors[f] = true
		if f < 10 or f > 26 or f in WorldState.MERCHANT_FLOORS or to in WorldState.MERCHANT_FLOORS or f - to < 4 or f - to > 6:
			bad.append([s, f, to])
		if WorldState.get_door_state(str(at["apt"])) != WorldState.DoorState.OPEN or int(str(at["apt"])) / 100 != to or WorldState.has_gun_cabinet(str(at["apt"])):
			bad.append([s, at["apt"]])
		for q in Quests.ids():
			if q != Q and int(Quests.site(q)["floor"]) == f:
				shared += 1
			if q != Q and str(Quests.site(q).get("apt", "")) == str(at["apt"]):
				bad.append([s, q, "in their flat"])
		if QuestWalk.look() == QuestBaby.look():
			bad.append([s, "the parent's face"])
	check(bad.is_empty(), "120 buildings: they stand on 10-26 and live 4-6 floors down, behind an open door (%s)" % str(bad.slice(0, 4)))
	check(shared <= 14, "another quest's floor only when there is nowhere else (%d in 120)" % shared)
	check(floors.size() >= 8, "different buildings, different floors (%d)" % floors.size())
	_fresh()
	WorldState.survivor_rule = false
	check(QuestWalk.stage() == "" and not QuestWalk.with_you() and not QuestWalk.safe_flat("2001"), "with nobody alive in the building there is no quest")


func _test_asked() -> void:
	print("[ASKED]")
	_fresh()
	var s := Quests.site(Q)
	var bf = await _corridor(int(s["floor"]))
	var them := _them(bf)
	check(them != null and absf(them.global_position.x - float(s["post"])) < 4.0, "they stand at their post")
	_stand(bf, float(s["post"]) + 60.0)
	await _frames(20)
	check(them.last_line == str(Quests.def(Q)["hail"]), "they call to you first (%s)" % them.last_line)
	them.receive_damage(9)
	check(not them.is_dead and QuestWalk.stage() == "offer", "nothing finishes them before you have met")
	var line := them.talk()
	check(line != "" and not "{" in them.last_line and Quests.started(Q), "talking begins it, and the flat's number is filled in (%s)" % them.last_line)
	check(them.has_choices() and Quests.choices(Q).size() == 2, "two answers")
	Quests.choose(them, 1)
	check(QuestWalk.stage() == "offer", "not now leaves them there")
	them.talk()
	Quests.choose(them, 0)
	check(QuestWalk.with_you(), "come with me, and they do")
	check(not "{" in str(Quests.journal_entries().map(func(e): return e["objective"])), "the journal is filled in too")
	await _close(bf)


func _test_keeps_with_you() -> void:
	print("[KEEPING WITH YOU]")
	var bf = await _walking()
	var them := _them(bf)
	check(them != null, "they are beside you")
	_stand(bf, 1000.0)
	await _frames(170)
	var gap := absf(them.global_position.x - 1000.0)
	check(gap < 70.0 and gap > 24.0, "you walk on, they come and stop a step off (%.0f px)" % gap)
	var x := them.global_position.x
	_stand(bf, 1012.0)
	await _frames(20)
	check(absf(them.global_position.x - x) < 1.0, "a small step of yours does not set them off")
	check(them.can_talk() and not them.interact_ready() and them.interact_aside(), "always near you, they do not offer to talk over a door or a drawer")
	_stand(bf, 830.0)
	await _frames(150)
	_stand(bf, them.global_position.x + 20.0)
	await _frames(2)
	check(them.interact_ready(), "turn to them and they do")
	bf.get_node("Player").is_crouching = true
	await _frames(12)
	check(them.animated_sprite.animation in [&"Crouch", &"Down"], "you crouch, they crouch (%s)" % them.animated_sprite.animation)
	await _close(bf)


func _test_behind_you() -> void:
	print("[BEHIND YOU]")
	for zx in [900.0, 500.0]:
		var bf = await _walking()
		var them := _them(bf)
		var side := signf(zx - 700.0)
		them.global_position.x = 700.0 + side * 40.0            # on the wrong side of you
		var z := _thing(bf, zx)
		await _frames(110)
		check(signf(them.global_position.x - 700.0) == -side, "one of the things at %.0f: they get behind you (%.0f)" % [zx, them.global_position.x])
		z.free()
		await _close(bf)
	var bf2 = await _walking()
	var t2 := _them(bf2)
	t2.global_position.x = 400.0
	_thing(bf2, 520.0)
	var most := 0.0
	for i in 100:
		await get_tree().physics_frame
		most = maxf(most, t2.global_position.x)
	check(most < 520.0, "one BETWEEN you: they never walk through it (%.0f)" % most)
	await _close(bf2)


func _test_wait_here() -> void:
	print("[WAIT HERE]")
	var bf = await _walking()
	var them := _them(bf)
	them.talk()
	Quests.choose(them, 0)
	check(QuestWalk.stage() == "waiting", "told to wait")
	var x := them.global_position.x
	_stand(bf, 300.0)
	await _frames(60)
	check(absf(them.global_position.x - x) < 1.0, "they do")
	check(not them.is_in_group("survivor_prey"), "kept still, nothing goes for them")
	var z := _thing(bf, x + 150.0)
	await _frames(10)
	check(them.animated_sprite.animation in [&"Crouch", &"Down"] and not them.is_in_group("survivor_prey") and not them.can_talk(), "one comes by: down, and quiet")
	z.global_position.x = x + 40.0
	await _frames(2)
	check(them.is_in_group("survivor_prey"), "...until it is on them")
	z.free()
	WorldState.on_floor_arrived(WorldState.current_floor - 1)
	check(int(QuestWalk.at()["floor"]) == WorldState.current_floor, "you go down without them")
	var f := WorldState.current_floor
	await _close(bf)
	bf = await _corridor(f)
	them = _them(bf)
	check(them != null and absf(them.global_position.x - x) < 60.0, "you come back and they are where you left them")
	_stand(bf, them.global_position.x + 20.0)
	await _frames(4)
	them.talk()
	Quests.choose(them, 0)
	check(QuestWalk.with_you(), "come on")
	await _close(bf)
	var back = load("res://scenes/building_floors.tscn").instantiate()
	QuestWalk.bid("stay")
	back.passive = true
	back.setup_floor = f
	add_child(back)
	check(_them(back) != null and _them(back).scenery, "the stairs' view of that floor has them in it")
	await _close(back)


func _test_floor_to_floor() -> void:
	print("[FLOOR TO FLOOR]")
	var f0 := -1
	for way in ["stair", "elevator"]:
		var bf = await _walking()
		var f: int = WorldState.current_floor
		f0 = f
		QuestWalk.see_off(bf, 1162.0)
		await _frames(260)
		if way == "stair":
			check(_them(bf) == null, "you take the stairs and they are seen going in after you")
		WorldState.on_floor_arrived(f - 1)
		check(int(QuestWalk.at()["floor"]) == f - 1 and QuestWalk.with_you(), "by the %s: they come too" % way)
		await _close(bf)
		WorldState.current_floor = f - 1
		WorldState.spawn_source = way
		WorldState.stair_direction = "down"
		bf = load("res://scenes/building_floors.tscn").instantiate()
		add_child(bf)
		var them := _them(bf)
		check(them != null and (them.modulate.a == 0.0) == (way == "stair"), "...%s" % ("out of the stairwell after you" if way == "stair" else "standing beside you"))
		await _frames(100)
		check(them.modulate.a > 0.95 and them.is_in_group("survivor_prey"), "...and there they are")
		var n := 0
		for s in get_tree().get_nodes_in_group("survivor"):
			n += 1 if bf.is_ancestor_of(s) and s.role == "walker" else 0
		check(n == 1, "one of them (%d)" % n)
		await _close(bf)
	# a pan's floor woken
	var bf3 = await _walking()
	await _close(bf3)
	var view = load("res://scenes/building_floors.tscn").instantiate()
	view.passive = true
	view.setup_floor = f0 - 1
	add_child(view)
	check(_them(view) == null, "not on the next floor before you are")
	WorldState.current_floor = f0 - 1
	WorldState.spawn_source = "stair"
	WorldState.on_floor_arrived(f0 - 1)
	var body := CharacterBody2D.new()
	body.name = "Player"
	if view.get_node_or_null("Player") != null:
		view.get_node("Player").free()
	view.add_child(body)
	body.global_position = Vector2(188, 386)
	QuestWalk.arrive(view, f0 - 1, body)
	check(_them(view) != null, "...and after you once you are")
	await _close(view)


func _test_left_behind() -> void:
	print("[LEFT BEHIND]")
	var bf = await _walking()
	var f: int = WorldState.current_floor
	var them := _them(bf)
	them.global_position.x = 700.0
	_stand(bf, 1000.0)
	_thing(bf, 730.0)
	await _frames(4)
	WorldState.on_floor_arrived(f - 1)
	check(QuestWalk.stage() == "waiting" and int(QuestWalk.at()["floor"]) == f, "you leave while one is on them: they are still up there")
	await _close(bf)
	bf = await _walking()
	await _close(bf)
	var blocked := 0
	for s in range(1, 60):
		_fresh(s)
		for g in range(8, 25):
			if WorldState.is_stair_blocked(g):
				blocked = g
				break
		if blocked > 0:
			break
	check(blocked > 0, "(a barricaded stairwell)")
	Quests.site(Q)["to"] = 3
	QuestWalk._go("walking")
	QuestWalk._put(blocked, "", 600.0)
	WorldState.on_floor_arrived(blocked - 1)
	check(QuestWalk.stage() == "waiting" and int(QuestWalk.at()["floor"]) == blocked, "you jump a barricaded stairwell: they cannot")
	QuestWalk._go("walking")
	QuestWalk._put(28, "", 600.0)
	WorldState.on_floor_arrived(29)
	check(QuestWalk.stage() == "waiting", "they will not go up to the top")


func _test_flats() -> void:
	print("[IN AND OUT OF FLATS]")
	var bf = await _walking()
	var f: int = WorldState.current_floor
	await _close(bf)
	var apt := _open_flat(f)
	var r = await _room(apt)
	var them := _them(r)
	check(them != null and them.modulate.a == 0.0 and not them.can_talk(), "you go in: they come in after you")
	await _frames(110)
	var p: Node2D = r.get_node("Player")
	check(them.modulate.a > 0.9 and absf(them.global_position.x - p.global_position.x) < 90.0 and absf(them.global_position.y - r.ROOM_FEET_Y) < 2.0 and absf(them.global_position.x - p.global_position.x) > 14.0, "...and stand by you (%.0f, you %.0f, alpha %.2f, y %.0f)" % [them.global_position.x, p.global_position.x, them.modulate.a, them.global_position.y])
	var saved = JSON.parse_string(JSON.stringify(WorldState.quests))
	await _close(r)
	WorldState.quests = saved
	r = await _room(apt, 400.0)
	them = _them(r)
	check(them != null and them.modulate.a == 1.0, "a game saved in the flat and loaded: they are in there with you")
	await _close(r)
	WorldState.current_floor = f
	WorldState.spawn_source = "door"
	bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	them = _them(bf)
	check(them != null and str(QuestWalk.at()["apt"]) == "" and absf(them.global_position.x - WorldState.exit_spawn_x) < 4.0, "you come out: they come out of the same door")
	await _close(bf)
	QuestWalk.bid("stay")
	r = await _room(apt)
	check(_them(r) == null, "told to wait in the corridor, they do not come in")
	await _close(r)


func _test_lost() -> void:
	print("[LOST]")
	var bf = await _walking()
	var f: int = WorldState.current_floor
	var them := _them(bf)
	them.global_position.x = 1186.0
	_stand(bf, 700.0)
	var z := _thing(bf, 1150.0)
	await _frames(120)
	var left: float = QuestWalk.st()["breath"]
	_stand(bf, 1170.0)
	await _frames(30)
	check(float(QuestWalk.st()["breath"]) >= left - 0.2 and not bool(QuestWalk.st()["held"]), "step between them and it, and it is not on them any more")
	_stand(bf, 700.0)
	await _frames(10)
	check(not them.is_dead and float(QuestWalk.st()["breath"]) < QuestWalk.BREATH - 1.0, "one on them and nowhere to go: they are losing (%.1f s left)" % QuestWalk.st()["breath"])
	z.global_position.x = 200.0
	var had: float = QuestWalk.st()["breath"]
	await _frames(60)
	check(float(QuestWalk.st()["breath"]) > had, "it goes away and they get their breath back")
	QuestWalk.st()["breath"] = 0.3
	var had_drops := WorldState.world_drops.size()
	z.global_position.x = them.global_position.x - 30.0
	await _frames(60)
	check(them.is_dead and QuestWalk.stage() == "lost", "too long, and they are gone")
	check(Quests.journal_entries().any(func(e): return e["id"] == Q and e["failed"]), "the journal has it as failed")
	check(WorldState.world_drops.size() == had_drops, "nothing is paid for it")
	await _close(bf)
	WorldState.advance_run()
	bf = await _corridor(f)
	them = _them(bf)
	check(them != null and them.is_dead, "the next character finds them where they fell")
	await _close(bf)


func _test_home() -> void:
	print("[HOME]")
	_fresh()
	Quests.site(Q)
	var to := QuestWalk.home_floor()
	var apt := QuestWalk.home_apt()
	var door := float(WorldState.APARTMENT_X[int(apt.right(2))])
	var bf = await _walking(to, 600.0 if door < 500.0 else 300.0)
	WorldState.god_mode = false
	WorldState.stamina = 10.0
	_stand(bf, door + 50.0)
	var them := _them(bf)
	for i in 400:
		if QuestWalk.stage() == "home":
			break
		await get_tree().physics_frame
	check(QuestWalk.stage() == "home" and Quests.completed(Q), "on their own floor they make for their door, and that is it done")
	check(them.has_choices() and absf(them.global_position.x - door) < 10.0, "they stop at it with something to show you")
	check(WorldState.stamina > 50.0, "and see to you")
	Quests.choose(them, 0)
	check("Q_soft" in WorldState.quest_upgrades and not ("Q_pace" in WorldState.quest_upgrades) and QuestWalk.stage() == "settled", "one of the two is yours")
	await _frames(330)
	check(not is_instance_valid(them) or them.is_queued_for_deletion(), "then they go in")
	await _close(bf)
	var r = await _room(apt)
	them = _them(r)
	check(them != null and them.can_talk() and them.quest_id == Q, "and are in there")
	await _close(r)
	check(WorldState.haven_flat(apt), "the flat is safe")
	WorldState.world_drops.clear()
	WorldState.advance_run()
	check(WorldState.get_door_state(apt) == WorldState.DoorState.OPEN, "the next character finds the door open")
	r = await _room(apt)
	them = _them(r)
	check(them != null and not them.is_dead, "...and them at home")
	check(get_tree().get_nodes_in_group("zombie").filter(func(z): return r.is_ancestor_of(z)).is_empty(), "...nothing else")
	check(WorldState.world_drops.size() == QuestWalk.PUT_BY.size(), "...and a little put by (%d)" % WorldState.world_drops.size())
	await _close(r)
	r = await _room(apt)
	check(WorldState.world_drops.size() == QuestWalk.PUT_BY.size(), "once a run")
	check(int(Quests.listen_state(apt)["people"]) == 1, "heard through the door")
	await _close(r)


func _test_past_home() -> void:
	print("[PAST IT]")
	_fresh()
	Quests.site(Q)
	var to := QuestWalk.home_floor()
	QuestWalk._go("walking")
	QuestWalk._put(to + 1, "", 600.0)
	WorldState.on_floor_arrived(maxi(to - 2, 1))
	check(QuestWalk.stage() == "home" and Quests.completed(Q) and not Quests.choices(Q).is_empty(), "the lift goes past their floor: they get out at it, and their thanks keep")
	var r = await _room(QuestWalk.home_apt())
	var them := _them(r)
	them.talk()
	check(them.has_choices(), "...until you call")
	await _close(r)


func _test_next_character() -> void:
	print("[THE NEXT CHARACTER]")
	var bf = await _walking()
	var f: int = WorldState.current_floor
	await _close(bf)
	var apt := _open_flat(f)
	QuestWalk.at()["apt"] = apt
	WorldState.advance_run()
	check(QuestWalk.stage() == "waiting" and str(QuestWalk.at()["apt"]) == "", "you die with them: they are waiting, outside that flat")
	WorldState.quests = JSON.parse_string(JSON.stringify(WorldState.quests))
	bf = await _corridor(int(QuestWalk.at()["floor"]))
	var g := int(QuestWalk.at()["floor"])
	bf.queue_free()
	await get_tree().process_frame
	bf = await _corridor(int(QuestWalk.at()["floor"]))
	var them := _them(bf)
	check(them != null and absi(g - f) <= 3 and WorldState.fire_intensity(int(QuestWalk.at()["floor"])) < WorldState.FIRE_BLAZE, "the next character finds them (floor %d, left on %d)" % [g, f])
	if them != null:
		_stand(bf, them.global_position.x + 20.0)
		await _frames(4)
		them.talk()
		Quests.choose(them, 0)
		check(QuestWalk.with_you(), "...and takes them on")
	await _close(bf)


func _test_flames() -> void:
	print("[FLAMES]")
	var bf = await _walking()
	var them := _them(bf)
	them.global_position.x = 500.0
	_stand(bf, 900.0)
	them._fire.fire_x = 540.0
	them._fire._look = 99.0
	them._fire._dir = 0.0
	await _frames(20)
	var held := them.global_position.x
	check(held < 540.0, "flames between you: they stop at them")
	await _frames(240)
	check(them.global_position.x > 700.0, "...then run through after you (%.0f)" % them.global_position.x)
	await _close(bf)
