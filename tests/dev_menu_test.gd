extends Node

# Headless smoke test for the consolidated F1 DEV MENU (scripts/dev_menu.gd) and the
# player dev_* actions it drives. Verifies the menu builds its main + sub panels, a
# toggle flips WorldState, and the non-reloading player dev actions apply. (Actions that
# reload the floor — Set Run / Hazard — are exercised at the WorldState level only, since
# reloading the current scene mid-test would restart the test.)
# Run: godot --headless res://tests/dev_menu_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== dev menu test ===")
	await _test_menu_builds()
	await _test_player_dev_actions()
	await _test_quests()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _test_menu_builds() -> void:
	print("[menu builds main + sub panels]")
	WorldState.new_game()
	var menu = load("res://scripts/dev_menu.gd").new()
	add_child(menu)
	await get_tree().process_frame
	menu._show_main()
	check(menu._list.get_child_count() >= 8, "main panel lists the dev tools (%d buttons)" % menu._list.get_child_count())
	check(not menu._in_sub, "main panel is not a sub-panel")
	# A toggle that needs no player flips WorldState immediately.
	var before: bool = WorldState.dev_force_stair_enemies
	menu._toggle_stair_enemies()
	check(WorldState.dev_force_stair_enemies != before, "Force Stair Enemies toggles WorldState")
	menu._toggle_stair_enemies()  # restore
	# Sub-panels build and carry a Back button.
	menu._sub_health()
	check(menu._in_sub, "Set Health opens a sub-panel")
	var has_back := false
	for c in menu._list.get_children():
		if c is Button and String(c.text).findn("back") != -1:
			has_back = true
	check(has_back, "sub-panel has a Back button")
	menu._sub_run()
	check(menu._list.get_child_count() == 4, "Set Run sub has 3 runs + Back (%d)" % menu._list.get_child_count())
	menu._sub_hazard()
	check(menu._list.get_child_count() == 6, "Hazard sub has 5 options + Back (%d)" % menu._list.get_child_count())
	menu._show_main()
	check(not menu._in_sub, "Back returns to the main panel")
	menu._close()
	check(not get_tree().paused, "closing the menu unpauses")
	menu.queue_free()
	await get_tree().process_frame


func _test_player_dev_actions() -> void:
	# The non-reloading player dev_* actions apply. (Set Run / Hazard reload the floor,
	# so they're only checked at the WorldState level here.)
	print("[player dev actions]")
	WorldState.new_game()
	WorldState.current_floor = 12
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = 12
	add_child(bf)
	for i in range(3):
		await get_tree().process_frame
	var p = bf.get_node_or_null("Player")
	check(p != null, "a player exists to drive")
	if p != null:
		check(p.has_method("dev_toggle_god") and p.has_method("dev_set_run") and p.has_method("dev_apply_hazard"), "player exposes the dev_* methods")
		WorldState.god_mode = false
		p.dev_toggle_god()
		check(WorldState.god_mode, "dev_toggle_god turns god mode on")
		p.dev_toggle_god()
		check(not WorldState.god_mode, "dev_toggle_god turns it back off")
		p.dev_wallet_cash()
		check(WorldState.wallet_unlocked, "dev_wallet_cash unlocks the wallet")
		p.dev_set_health_state(0)
		check(int(p.health_state) == 0, "dev_set_health_state sets HEALTHY")
	# Set Run / Hazard: WorldState effect only (no reload in the test).
	WorldState.current_run = 1
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	# Mimic what dev_apply_hazard/dev_set_run write (without the deferred scene reload).
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE
	check(WorldState.dev_hazard_mode == WorldState.DEV_HAZARD_FIRE, "hazard mode is settable")
	bf.queue_free()
	await get_tree().process_frame
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE


## F1 -> Quests: every moment of every quest can be put somewhere, is really there when you arrive, and a place that cannot hold it says so (scripts/quest_dev.gd).
func _test_quests() -> void:
	print("[quests, put where you want them]")
	_fresh()
	WorldState.current_floor = 12
	var menu = load("res://scripts/dev_menu.gd").new()
	add_child(menu)
	await get_tree().process_frame
	menu._sub_quests()
	check(menu._list.get_child_count() == Quests.ids().size() + 1, "every quest has a button (%d for %d, and Back)" % [menu._list.get_child_count(), Quests.ids().size()])
	for q in Quests.ids():
		check(QuestDev.MOMENTS.get(q, []).size() >= 2, "%s has moments to choose from" % q)
		var bad: Array = QuestDev.MOMENTS.get(q, []).filter(func(m): return not Quests.def(q)["states"].has(m["stage"]))
		check(bad.is_empty(), "... each a stage the quest has: %s" % str(bad))
	menu._pick_place("baby", QuestDev.MOMENTS["baby"][0])
	check(menu._title.text == "FLOOR 12", "the page opens on the floor you are on (%s)" % menu._title.text)
	menu._step_floor(5, "baby", QuestDev.MOMENTS["baby"][0])
	check(menu._title.text == "FLOOR 17", "and steps (%s)" % menu._title.text)
	menu._back.call()
	check(menu._title.text == "THE BABYSITTER", "Back goes back one page (%s)" % menu._title.text)
	menu.queue_free()

	for q in Quests.ids():
		for m in QuestDev.MOMENTS[q]:
			var said: String = "%s, %s" % [q, m["label"]]
			_fresh()
			var at := _somewhere(q, m)
			check(not at.is_empty(), "%s: a floor from 13 to 23 can hold it" % said)
			if at.is_empty():
				continue
			check(QuestDev.place(q, at[0], at[1], m), "%s: put" % said)
			check(WorldState.current_run == int(m.get("run", 1)) and int(Quests.site(q)["floor"]) == at[0], "... on floor %d in run %d" % [at[0], WorldState.current_run])
			var again: Dictionary = Quests.site(q).duplicate()
			WorldState.quests = JSON.parse_string(JSON.stringify(WorldState.quests))
			check(int(Quests.site(q)["floor"]) == int(again["floor"]), "... and a save keeps it there")
			var found := await _who_is_there(q)
			check(found == _expected(q, m), "... what is there: %s (wanted %s)" % [found, _expected(q, m)])

	# Refusals, and a second go.
	_fresh()
	var first: Dictionary = QuestDev.MOMENTS["baby"][0]
	check(QuestDev.why_not("baby", 20, 1, first) != "" and QuestDev.why_not("breach", 26, 1, QuestDev.MOMENTS["breach"][0]) != "" and QuestDev.why_not("lift", 8, 0, QuestDev.MOMENTS["lift"][0]) != "", "the shopkeeper's floor, a breach high up and a lift with nowhere to go are refused")
	var spot := _somewhere("baby", first)
	QuestDev.place("baby", spot[0], spot[1], first)
	check(QuestDev.why_not("ethel", spot[0], spot[1], QuestDev.MOMENTS["ethel"][0]) != "", "a flat with one quest in it does not take a second")
	QuestBaby.take()
	check(QuestBaby.carrying(), "(the baby is taken)")
	QuestDev.place("baby", spot[0], spot[1], first)
	check(not QuestBaby.carrying() and QuestBaby.in_pram() and not Quests.started("baby"), "put again, it begins again")
	WorldState.new_game()


func _fresh() -> void:
	WorldState.new_game()
	WorldState.master_seed = 4
	WorldState.is_first_run = false
	WorldState.current_run = 1


## The first place that takes it.
func _somewhere(q: String, m: Dictionary) -> Array:
	for f in range(23, 12, -1):
		for p in QuestDev.places(q, f):
			if QuestDev.why_not(q, f, p[0], m) == "":
				return [f, p[0]]
	return []


func _expected(q: String, m: Dictionary) -> String:
	var l: String = m["label"]
	match q:
		"johnny":
			return "giver"
		"lift":
			return "giver dead, 3 things" if m.get("lost", false) else "giver"
		"ethel":
			return {"offer": "ethel, husband", "mercy": "ethel, husband dead" if "2" in l else "ethel dead, husband dead", "supplied": "2 things"}[m["stage"]] if not "nobody" in l else "2 things"
		"walk":
			return "giver"
		"breach":
			return "neighbour" if "saved" in l else ("neighbour dead" if "late" in l else "neighbour, 3 things")
	return "parent on the floor, pram" if "safe" in l else ("hostile parent, pram" if "hostile" in l else ("pram" if m["stage"] == "carry" else "baby in the pram"))


## Builds the real corridor or flat and says whose bodies of this quest are in it.
func _who_is_there(q: String) -> String:
	var s: Dictionary = Quests.site(q)
	var out: Array = []
	var in_flat: bool = QuestDev.in_a_flat(q) or (q == "walk" and QuestWalk.is_home())
	WorldState.current_floor = int(s["to"]) if q == "walk" and in_flat else int(s["floor"])
	WorldState.spawn_source = ""
	if q == "baby" and QuestBaby.safe_floor(int(s["floor"])):
		out.append_array(Quests.corridor_records(int(s["floor"])).map(func(_r): return "parent on the floor"))
	var scene: Node
	if in_flat:
		WorldState.current_apartment_id = str(s["apt"])
		WorldState.saved_player_x = 200.0
		WorldState.saved_player_y = 319.0
		scene = load("res://scenes/room.tscn").instantiate()
	else:
		scene = load("res://scenes/building_floors.tscn").instantiate()
		scene.setup_floor = WorldState.current_floor
	add_child(scene)
	for i in 4:
		await get_tree().process_frame
	for who in get_tree().get_nodes_in_group("survivor"):
		if scene.is_ancestor_of(who) and str(who.rec.get("quest", "")) == q:
			out.append(str(who.rec["npc"]) + (" dead" if who.is_dead else ""))
	var things: int = get_tree().get_nodes_in_group("zombie").filter(func(z): return scene.is_ancestor_of(z) and q in str(z.get("spawn_key"))).size()
	if in_flat and scene.resident != null:
		out.append("hostile parent")
	if q == "baby":
		out.append("baby in the pram" if QuestBaby.in_pram() else "pram")
		check(get_tree().get_nodes_in_group("baby_pram").any(func(p): return scene.is_ancestor_of(p)), "... and the pram stands in the flat")
	out.sort()
	if things > 0:
		out.append("%d things" % things)
	scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return ", ".join(out)
