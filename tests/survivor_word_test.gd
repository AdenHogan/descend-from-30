extends Node

# A SURVIVOR'S FIGHT ENDS, AND SAVING THEM PAYS (round 58; scripts/survivor.gd "A FIGHT ENDS", scripts/survivor_word.gd).
#   fight    an ordinary survivor with one of the dead ON them is lost after FIGHT_HOLD s of it (called out half way; kept over leaving the floor); nobody a quest needs ever is
#   saved    the last thing on them put down in time: saved, hunted by nothing, one favour owed - a defender, a hider and a waiter alike
#   favour   the menu, the spot, the thing asked for, one favour only, the flat named can be walked to, words filled in, nowhere left = scrap; answers without a mouse
#   lay      REAL flats: everything promised is in them, over many seeds; again after a rest; not twice once found; in a burnt one too
#   tips     true, about floors not seen, never repeated, off the map when no longer so
#   keep     a save keeps the promises, a new game clears them, the hours between runs do not lock the door, the map and the journal show them
# Run: godot --headless res://tests/survivor_word_test.tscn   [-- --only=fight,saved,favour,lay,tips,keep]

const STANDARD := "res://scenes/enemy_zombie_standard.tscn"
const F := 14

var failures: int = 0
var _only: Array = []
var _n: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== survivor word test ===")
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--only="):
			_only = str(a).trim_prefix("--only=").split(",")
	await get_tree().physics_frame
	if _wants("fight"):
		await _test_fight()
	if _wants("saved"):
		await _test_saved()
	if _wants("favour"):
		await _test_favour()
	if _wants("lay"):
		await _test_lay()
	if _wants("tips"):
		_test_tips()
	if _wants("keep"):
		_test_keep()
	WorldState.god_mode = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _wants(n: String) -> bool:
	return _only.is_empty() or n in _only


func _game(seed_: int) -> void:
	WorldState.new_game()
	WorldState.master_seed = seed_
	WorldState.cast_seed = seed_
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = true
	WorldState.survivor_rule = false
	WorldState.current_run = 1


## A corridor with nobody and nothing in it, on a floor with no fire.
func _corridor() -> Node:
	var s := 41
	_game(s)
	while WorldState.fire_intensity(F) >= 0:
		s += 1
		_game(s)
	WorldState.current_floor = F
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie") + get_tree().get_nodes_in_group("survivor"):
		if bf.is_ancestor_of(z):
			z.free()
	bf.get_node("Player").global_position = Vector2(1180.0, 386.0)
	return bf


func _rec(role: String, extra: Dictionary = {}) -> Dictionary:
	var key := "test:%s:%d" % [role, _n]
	_n += 1
	var rec := {"key": key, "role": role, "floor": F, "apt": "", "look": 3, "weapon": "002" if role == "defender" else "", "ammo": 0, "gift": "", "gift_n": 0,
		"hp": SurvivorPlan.HP[role], "max_hp": SurvivorPlan.HP[role], "dead": false, "x": -1.0, "post": 500.0, "post_kind": "stairs", "spot": 0.5, "met": 0,
		"aided": false, "calm": false, "gave": false, "quest": ""}
	rec.merge(extra, true)
	WorldState.survivors[key] = rec
	return rec


func _survivor(bf: Node, role: String, extra: Dictionary = {}) -> Survivor:
	return Survivor.spawn(bf, _rec(role, extra), Survivor.FEET_CORRIDOR, 500.0)


func _zombie(bf: Node, x: float) -> Node:
	var z = load(STANDARD).instantiate()
	z.global_position = Vector2(x, 370.0)
	bf.add_child(z)
	z.set_physics_process(false)
	return z


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## `s` seconds of the clock, without waiting for them.
func _wear(d: Survivor, s: float) -> void:
	for i in int(s * 10.0):
		if d.is_dead:
			return
		d._tick_fight_clock(0.1)


func _done(bf: Node) -> void:
	bf.free()
	await get_tree().process_frame


func _test_fight() -> void:
	print("[an unhelped fight is lost, in the end]")
	var bf = await _corridor()
	for role in ["defender", "hider", "waiter"]:
		var d := _survivor(bf, role)
		await _frames(2)
		_wear(d, 60.0)
		check(not d.is_dead and not d.rec.has("peril"), "%s: no clock with nothing near" % role)
		var z := _zombie(bf, d.global_position.x + 100.0)
		_wear(d, 60.0)
		check(not d.is_dead, "%s: none while it is only near (100 px)" % role)
		z.global_position.x = d.global_position.x + 40.0
		var hold: float = Survivor.FIGHT_HOLD[role]
		_wear(d, hold * 0.45)
		check(not d.is_dead and d.last_moment != "failing", "%s: ON them, but still holding" % role)
		_wear(d, hold * 0.2)
		check(not d.is_dead and d.last_moment == "failing", "%s: past half way they call out (%s)" % [role, d.last_moment])
		var left: float = d.rec["peril"]
		d.free()
		var again := Survivor.spawn(bf, WorldState.survivors[WorldState.survivors.keys()[-1]], Survivor.FEET_CORRIDOR, 500.0)
		z.global_position.x = 540.0
		_wear(again, left - 1.0)
		check(not again.is_dead, "%s: leaving the floor keeps the clock where it was" % role)
		_wear(again, 1.5)
		check(again.is_dead and bool(again.rec["dead"]), "%s: and at the end of it they are overrun" % role)
		z.free()
		again.free()
	# the ones it never happens to
	Quests.state_of("johnny")["started"] = true                  # (before the first conversation Quests.protects would do it)
	for extra in [{"quest": "johnny"}, {"haven": true}, {"helped": true}]:
		var d := _survivor(bf, "defender", extra)
		var z := _zombie(bf, d.global_position.x + 40.0)
		await _frames(1)
		_wear(d, 90.0)
		check(not d.is_dead, "never: %s" % str(extra))
		check(d.is_in_group("survivor_prey") == extra.has("quest"), "...and nothing hunts someone already safe (%s)" % str(extra))
		z.free()
		d.free()
	# live, on its own: the thing walks up and the clock runs without the test's help
	var live := _survivor(bf, "defender")
	var w = _zombie(bf, live.global_position.x - 150.0)
	w.set_physics_process(true)
	for i in 900:
		await get_tree().physics_frame
		if float(live.rec.get("peril", 40.0)) < 38.0:
			break
	check(float(live.rec.get("peril", 40.0)) < 38.0, "live: a thing that reaches them starts it (%s)" % str(live.rec.get("peril", "never")))
	await _done(bf)


func _test_saved() -> void:
	print("[help in time and they are saved]")
	var bf = await _corridor()
	for role in ["defender", "hider", "waiter"]:
		var d := _survivor(bf, role)
		var z := _zombie(bf, d.global_position.x + 45.0)
		await _frames(50)
		if role != "defender":
			z.global_position.x = d.global_position.x + 45.0           # (they run; the thing keeps up)
			await _frames(10)
		var aided0: int = int(WorldState.run_chronicle[0].get("npcs_aided", 0))
		z.receive_damage(999, "blunt")
		await _frames(2)
		check(bool(d.rec.get("helped", false)) and SurvivorWord.owed(d.rec), "%s: the only thing on them put down = saved, and they owe a favour (%s)" % [role, d.behaviour])
		check(int(WorldState.run_chronicle[0].get("npcs_aided", 0)) == aided0 + 1, "%s: counted once" % role)
		check(not d.is_in_group("survivor_prey"), "%s: nothing hunts them now" % role)
		await _frames(260)
		check(d.can_talk() and not d.is_dead, "%s: and they will talk (%s)" % [role, d.behaviour])
		d.free()
		if is_instance_valid(z):
			z.free()
	# one of two is not enough while the other is still on them
	var d2 := _survivor(bf, "defender")
	var a := _zombie(bf, d2.global_position.x + 45.0)
	var b := _zombie(bf, d2.global_position.x - 45.0)
	await _frames(50)
	a.receive_damage(999, "blunt")
	await _frames(2)
	check(not bool(d2.rec.get("helped", false)), "one of the two down: not yet")
	b.receive_damage(999, "blunt")
	await _frames(2)
	check(bool(d2.rec.get("helped", false)), "...both: saved")
	d2.free()
	# somebody only sat with
	var c := _survivor(bf, "waiter")
	c._become_calm()
	check(not SurvivorWord.owed(c.rec) and int(c.rec["tips"]) == 1, "a waiter only calmed owes no favour, but knows a thing")
	await _done(bf)


func _ids(m: Array) -> Array:
	return m.map(func(x): return str(x["id"]))


func _test_favour() -> void:
	print("[the favour]")
	var bf = await _corridor()
	WorldState.survivor_rule = true
	var p = bf.get_node("Player")
	var d := _survivor(bf, "defender", {"helped": true})
	p.global_position.x = d.global_position.x + 30.0
	await _frames(3)
	d.talk()
	check(not d.has_choices(), "someone who owes nothing asks nothing")
	SurvivorWord.owe(d.rec)
	d.talk()
	var ids := _ids(d._choices_list)
	check(d.has_choices() and "spot" in ids and "ask" in ids and ids[-1] == "bye", "they ask what you want to know (%s)" % str(ids))
	var stood := d.global_position.x
	d.post = stood + 200.0
	await _frames(40)
	check(absf(d.global_position.x - stood) < 1.0, "they stand still while you decide (%.1f)" % (d.global_position.x - stood))
	d.post = stood
	HUD.show_feedback("Marked.")
	HUD.character_panel.open()
	var over: bool = d._bubble.visible or HUD.feedback_pill.visible
	HUD.character_panel.close()
	check(not over and d._bubble.visible and HUD.feedback_pill.visible, "the journal opens over what they said, and closes back to it")
	d._on_choice(ids.find("ask"))
	check(_ids(d._choices_list).size() == SurvivorWord.ASK.size() + 1, "the list of things opens")
	await _frames(2)
	var vp := get_viewport().get_visible_rect().size
	check(d._bubble.size.x < vp.x * 0.6 and d._bubble.size.y < vp.y * 0.5, "...and fits on the screen (%s)" % str(d._bubble.size))
	d._on_choice(_ids(d._choices_list).find("back"))
	check("spot" in _ids(d._choices_list), "never mind goes back, the favour still owed")
	d._on_choice(ids.find("ask"))
	d._on_choice(_ids(d._choices_list).find("item:015"))
	var spots := SurvivorWord.spots()
	check(spots.size() == 1 and Array(spots.values()[0]["items"]) == ["015"], "a torch asked for is a torch promised (%s)" % str(spots))
	var apt: String = spots.keys()[0]
	var fl := WorldState._apartment_floor(apt)
	check(fl < F and fl >= F - SurvivorWord.FLOORS_DOWN, "below them (%s)" % apt)
	check(d.last_line.contains(apt) and not d.last_line.contains("{") and d.last_line.to_lower().contains("torch"), "and they say so: %s" % d.last_line)
	check(not SurvivorWord.owed(d.rec) and not ("spot" in _ids(d._choices_list)), "one favour, spent")
	check(SurvivorWord.give_spot(d.rec).is_empty() and spots.size() == 1, "...and no way to a second")
	check(SurvivorWord.fill("{item}? Not {item}, {where}.", {"item": "007", "floor": 12}, 14) == "A first aid kit? Not a first aid kit, two floors down.", "words filled in, with a capital where it starts the line")
	# without a mouse
	var e := _survivor(bf, "defender", {"helped": true})
	SurvivorWord.owe(e.rec)
	e.talk()
	for i in 2:
		var ev := InputEventAction.new()
		ev.action = "item_next"
		ev.pressed = true
		e._input(ev)
	check(e._pick == 1, "the wheel / shoulder buttons step the answers (%d)" % e._pick)
	d.free()
	p.global_position.x = e.global_position.x + 20.0
	await _frames(20)
	Input.action_press("interact")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("interact")
	check(_ids(e._choices_list).size() == SurvivorWord.ASK.size() + 1, "and [interact] gives the lit one")
	await _done(bf)
	# every flat named can be walked to
	var bad: Array = []
	var named := 0
	for s in 40:
		_game(900 + s)
		WorldState.survivor_rule = true
		for f in [3, 9, 17, 26]:
			var r := _rec("defender", {"floor": f, "favour": "owed", "tips": 2})
			var said := SurvivorWord.give_spot(r)
			if str(said["apt"]) == "":
				continue
			named += 1
			var a := str(said["apt"])
			if not (WorldState.get_door_state(a) in [WorldState.DoorState.OPEN, WorldState.DoorState.SHUT_FORCEABLE]) or not WorldState.resident_for(a).is_empty() \
					or WorldState.fire_intensity(WorldState._apartment_floor(a)) >= 0 or absi(WorldState._apartment_floor(a) - f) > 5:
				bad.append(a)
			var items: Array = SurvivorWord.spots()[a]["items"]
			if items.size() != 3 or items[0] == items[1] or items[2] != "037":
				bad.append(items)
	check(named >= 150 and bad.is_empty(), "%d flats named: every one open, nobody's home, no fire, within reach (%s)" % [named, str(bad)])
	# nowhere left
	_game(7)
	WorldState.survivor_rule = true
	for f in range(1, 31):
		for i in range(1, 6):
			WorldState.map_entered[str(f * 100 + i)] = true
	var scrap0: int = WorldState.scrap
	var last := SurvivorWord.give_spot(_rec("defender", {"favour": "owed"}))
	check(str(last["moment"]) == "word_nowhere" and WorldState.scrap == scrap0 + SurvivorWord.THANKS_SCRAP and SurvivorWord.spots().is_empty(), "nowhere left to name: they pay in scrap")


func _room(apt: String) -> Node:
	WorldState.current_floor = WorldState._apartment_floor(apt)
	WorldState.current_apartment_id = apt
	var r = load("res://scenes/room.tscn").instantiate()
	add_child(r)
	for i in range(4):
		await get_tree().process_frame
	return r


## What the player could find in the flat now: item id -> how many live spots hold it.
func _holds(r: Node, apt: String) -> Dictionary:
	var out := {}
	for a in r.interactables:
		if is_instance_valid(a) and a.visible and a.is_processing() and not WorldState.is_anchor_searched(apt, a.name):
			var id: String = WorldState.get_anchor_item(apt, a.name)
			out[id] = int(out.get(id, 0)) + 1
	return out


func _test_lay() -> void:
	print("[the promise is kept]")
	var short: Array = []
	var rests: Array = []
	for s in 14:
		_game(300 + s)
		WorldState.survivor_rule = true
		var said := SurvivorWord.give_spot(_rec("defender", {"floor": 6 + s, "favour": "owed"}))
		WorldState.survivor_rule = false
		var apt := str(said["apt"])
		var r = await _room(apt)
		var held := _holds(r, apt)
		for id in SurvivorWord.spots()[apt]["items"]:
			if int(held.get(id, 0)) < 1:
				short.append([apt, id, held])
		r.free()
		if s % 3 == 0:                                    # a rest deals the flat again
			WorldState.shift_building()
			r = await _room(apt)
			held = _holds(r, apt)
			for id in SurvivorWord.spots()[apt]["items"]:
				if int(held.get(id, 0)) < 1:
					rests.append([apt, id, held])
			r.free()
		await get_tree().process_frame
	check(short.is_empty(), "14 flats: every promised thing is in a spot you can search (%s)" % str(short))
	check(rests.is_empty(), "...and still after a rest has dealt them again (%s)" % str(rests))
	# a flat with a gun cabinet: it lays its own gun over whatever is in it, so nothing promised goes there
	var cab := 0
	var lost: Array = []
	for s in 60:
		_game(700 + s)
		for f in range(2, 27):
			for i in range(1, 6):
				var a := str(f * 100 + i)
				if cab < 5 and WorldState.gun_cabinet_state(a) != "none" and WorldState.fire_intensity(f) < 0:
					cab += 1
					SurvivorWord.spots()[a] = {"kind": "spot", "items": ["035", "036", "020", "019", "018", "007"], "nodes": {}, "found": [], "run": 1, "from": f}
					var rc = await _room(a)
					var has := _holds(rc, a)
					var rec_c: Dictionary = SurvivorWord.spots()[a]
					for k in rec_c["nodes"]:
						if int(has.get(rec_c["items"][int(k)], 0)) < 1:
							lost.append([a, rec_c["items"][int(k)], rec_c["nodes"][k]])
					if WorldState.GUN_CABINET_ANCHOR in rec_c["nodes"].values() or rec_c["nodes"].is_empty():
						lost.append([a, rec_c["nodes"]])
					rc.free()
					await get_tree().process_frame
	check(cab == 5 and lost.is_empty(), "five flats with a gun cabinet: nothing promised is put in it (%d, %s)" % [cab, str(lost)])
	# found is found
	_game(320)
	WorldState.survivor_rule = true
	var a2 := str(SurvivorWord.give_seen(_rec("defender", {"favour": "owed"}), "035")["apt"])
	WorldState.survivor_rule = false
	var r2 = await _room(a2)
	var rec: Dictionary = SurvivorWord.spots()[a2]
	var node: String = rec["nodes"]["0"]
	WorldState.mark_anchor_searched(a2, "somewhere_else")
	check(not SurvivorWord.is_done(rec), "another spot searched: still to be found")
	WorldState.mark_anchor_searched(a2, node)
	WorldState.clear_anchor_item(a2, node)
	check(SurvivorWord.is_done(rec) and SurvivorWord.pending(a2).is_empty(), "its spot searched: found")
	r2.free()
	r2 = await _room(a2)
	check(WorldState.get_anchor_item(a2, node) == "" and WorldState.is_anchor_searched(a2, node), "...and it is not there a second time")
	r2.free()
	# searched already, and burnt out: the promise still holds
	_game(321)
	WorldState.survivor_rule = true
	var a3 := str(SurvivorWord.give_seen(_rec("defender", {"favour": "owed"}), "020")["apt"])
	WorldState.survivor_rule = false
	var r3 = await _room(a3)
	for m in get_tree().get_nodes_in_group("room_module"):
		for n in m.get_children():
			if n is Marker2D:
				WorldState.searched_anchors[a3 + ":" + n.name] = true
	r3.free()
	r3 = await _room(a3)
	check(int(_holds(r3, a3).get("020", 0)) >= 1, "in a flat stripped by then: laid all the same")
	r3.free()
	await get_tree().process_frame


func _test_tips() -> void:
	print("[what is below]")
	var wrong: Array = []
	var kinds := {}
	for s in 30:
		_game(500 + s)
		WorldState.current_run = 1 + s % 3
		WorldState.survivor_rule = true
		WorldState.plant_rule = true
		var r := _rec("defender", {"floor": 14, "tips": 99})
		WorldState.visited_floors["13"] = true
		var said: Array = []
		while true:
			var t := SurvivorWord.give_tip(r)
			if t.is_empty():
				break
			var w := [int(t["floor"]), str(t["moment"]).trim_prefix("tip_")]
			kinds[w[1]] = true
			if w in said or w[0] == 13 or w[0] > 13 or w[0] < 9 or not SurvivorWord.is_so(w[0], w[1]):
				wrong.append(w)
			said.append(w)
			if not (w[1] in SurvivorWord.notes_for(w[0])):
				wrong.append(["not noted", w])
	check(wrong.is_empty(), "30 buildings: every one true, below, unseen, said once and noted (%s)" % str(wrong))
	check(kinds.size() == 6, "of all six kinds (%s)" % str(kinds.keys()))
	for k in kinds:
		check(Survivor.lines()["all"].has("tip_" + k) and BuildingMap.NOTE_WORDS.has(k), "...with a line and a word on the map: " + k)
	_game(501)
	var one := _rec("defender", {"tips": 1})
	SurvivorWord.give_tip(one)
	check(SurvivorWord.give_tip(one).is_empty(), "only as many as they know")
	WorldState.told = {"notes": {"9": ["blocked", "workshop"]}}
	WorldState.stair_blocks_cleared = {}
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_BARRICADE
	check("blocked" in SurvivorWord.notes_for(9), "a blocked stair is on the map")
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.clear_stair_block(9)
	check(not ("blocked" in SurvivorWord.notes_for(9)), "...and off it when the way is clear")


func _test_keep() -> void:
	print("[kept]")
	_game(610)
	WorldState.survivor_rule = true
	var apt := str(SurvivorWord.give_seen(_rec("defender", {"favour": "owed"}), "019")["apt"])
	var fl := WorldState._apartment_floor(apt)
	var m: Dictionary = BuildingMap.row_model(fl)
	check(not bool(m["visited"]) and m["told"].size() == 1 and str(m["told"][0]["id"]) == apt and not bool(m["told"][0]["done"]), "the map marks it, though the floor is unseen")
	check(BuildingMap.row_model(fl + 1)["told"].is_empty(), "...on that floor only")
	var j := SurvivorWord.journal()
	check(j.size() == 1 and str(j[0]["text"]).contains(apt) and str(j[0]["text"]).contains("toolbox") and not bool(j[0]["done"]), "the journal has it: %s" % str(j))
	check(str(HUD.character_panel.quest_entries()).contains(apt), "...on its page")
	var before := str(JSON.parse_string(JSON.stringify(WorldState.told)))
	WorldState.save_game("res://scenes/building_floors.tscn")
	WorldState.told = {}
	WorldState.load_game()
	check(str(WorldState.told) == before and not SurvivorWord.pending(apt).is_empty(), "a save keeps it")
	for st in [WorldState.DoorState.SHUT_LOCKED, WorldState.DoorState.BARRICADED_LOCKED, WorldState.DoorState.BARRICADED_FORCEABLE]:
		WorldState.door_states[apt] = st
		SurvivorWord.keep_doors()
		check(WorldState.door_states[apt] == WorldState.DoorState.SHUT_FORCEABLE, "its door is never shut for good (%d)" % st)
	WorldState.door_states[apt] = WorldState.DoorState.OPEN
	SurvivorWord.keep_doors()
	check(WorldState.door_states[apt] == WorldState.DoorState.OPEN, "...an open one stays open")
	# a favour not asked for is still owed by the same person next run
	var s := 610
	while not SurvivorPlan.can_haven_floor(F):
		s += 1
		_game(s)
		WorldState.survivor_rule = true
	var d := _rec("defender", {"favour": "owed", "tips": 2})
	check(SurvivorPlan.register_haven(d, "post"), "(setup) their floor is a haven")
	WorldState.current_run = 2
	var h := SurvivorPlan.haven_for_floor(F)
	check(SurvivorWord.owed(h) and int(h.get("tips", 0)) == 2, "a favour not asked for is owed in the next run too")
	WorldState.new_game()
	check(WorldState.told.is_empty(), "a new game starts with nothing said")
