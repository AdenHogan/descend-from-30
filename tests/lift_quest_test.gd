extends Node

# Headless test for QUEST 004 "POWER THE LIFT" (scripts/quest_lift.gd, scripts/lift_panel.gd, docs/QUESTS.md): where he is, fuses in instalments, the ten-floor ride, the leash, what is left of him and of
# his panel, what the next character finds, and that three fuses can be found near him. Run: godot --headless res://tests/lift_quest_test.tscn

var failures: int = 0
const Q := "lift"


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== lift quest test ===")
	_test_sites()
	await _test_he_works()
	await _test_paid_in_parts()
	await _test_the_ride()
	await _test_ordinary_ride_untouched()
	await _test_leash()
	await _test_lost()
	await _test_next_character()
	_test_save()
	_test_odds()
	await _test_hidden_fuses()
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
		if bf.is_ancestor_of(z) and not (keep_things and str(z.get("spawn_key")).begins_with("lift:")):
			z.free()
	return bf


func _close(root: Node) -> void:
	root.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _him(root: Node) -> Survivor:
	for s in get_tree().get_nodes_in_group("survivor"):
		if root.is_ancestor_of(s) and str(s.rec.get("quest", "")) == Q:
			return s
	return null


func _stand(bf: Node, x: float) -> void:
	bf.get_node("Player").global_position = Vector2(x, 386.0)
	await _frames(12)


func _fuses(n: int) -> void:
	WorldState.inventory.clear()
	for i in n:
		WorldState.add_to_inventory("020")


func _pay(bf: Node, n: int) -> void:
	_fuses(n)
	var h := _him(bf)
	h.talk()
	Quests.choose(h, 0)


func _test_sites() -> void:
	print("[WHERE HE IS]")
	var bad: Array = []
	var floors := {}
	var by_fire := 0
	var shared := 0
	for s in range(1, 201):
		_fresh(s)
		var f := QuestLift.floor_of()
		floors[f] = true
		if f < 17 or f > 26 or f in WorldState.MERCHANT_FLOORS or QuestLift.destination(f) in WorldState.MERCHANT_FLOORS:
			bad.append([s, f])
		for q in Quests.ids():
			if q != Q and int(Quests.site(q)["floor"]) == f:
				shared += 1
		if Quests._fire_near(f - 10, 1):
			by_fire += 1
	check(bad.is_empty(), "200 buildings: always on 17-26, never the shopkeeper's floor, the ride never ends on one (%s)" % str(bad.slice(0, 5)))
	check(shared <= 12, "he shares a floor with another quest only when there is nowhere else (%d in 200)" % shared)
	check(floors.size() >= 7, "different buildings, different floors (%d)" % floors.size())
	check(by_fire <= 24, "the ride rarely ends beside where a fire starts (%d in 200)" % by_fire)
	_fresh()
	WorldState.survivor_rule = false
	check(QuestLift.floor_of() == -1 and not QuestLift.ride_ready(20) and QuestLift.fuse_boost(20) == 1.0, "with nobody alive in the building he is nowhere and changes nothing")
	var waiting := 0
	for s in range(1, 40):
		_fresh(s)
		WorldState.dev_survivors = 1
		for r in SurvivorPlan.corridor_records(QuestLift.floor_of()):
			if str(r["role"]) == "waiter" or (str(r["role"]) == "defender" and str(r["quest"]) != Q):
				waiting += 1
	check(waiting == 0, "nobody else waits at his lift or holds his floor (%d)" % waiting)
	WorldState.dev_survivors = 0


func _test_he_works() -> void:
	print("[AT WORK]")
	_fresh()
	var f := QuestLift.floor_of()
	var bf = await _corridor(f)
	await _stand(bf, 700.0)
	var h := _him(bf)
	check(h != null and h.look == 24 and absf(h.global_position.x - QuestLift.POST_X) < 4.0, "he stands at his panel by the lift")
	check(h != null and str(h.animated_sprite.animation) in ["Wait", "Knock"], "...his back to us, working (%s)" % (h.animated_sprite.animation if h else "-"))
	var panel = bf.get_node_or_null("LiftPanel")
	check(panel != null and panel.fx.fitted == 0 and not panel.fx.powered, "...the panel open and empty")
	check(panel != null and not panel.interact_ready(), "...and it is his, not ours")
	await _stand(bf, 960.0)
	check(h.last_line == str(Quests.def(Q)["hail"]), "he calls out as you come near ('%s')" % h.last_line)
	await _stand(bf, 1030.0)
	check(str(h.animated_sprite.animation) == "Idle" and h._face < 0.0, "...and turns round to you (%s, %d)" % [h.animated_sprite.animation, int(h._face)])
	check(h.can_talk() and not bf.lift_runs(), "he can be talked to; the lift is dead")
	await _close(bf)
	var other: int = f - 1 if not (f - 1 in WorldState.MERCHANT_FLOORS) else f + 1
	bf = await _corridor(other)
	check(_him(bf) == null and bf.get_node_or_null("LiftPanel") == null, "no other floor has him or his panel")
	await _close(bf)


func _test_paid_in_parts() -> void:
	print("[THREE FUSES, A FEW AT A TIME]")
	_fresh()
	var bf = await _corridor(QuestLift.floor_of())
	await _stand(bf, 1035.0)
	var h := _him(bf)
	_fuses(0)
	h.talk()
	var c: Dictionary = Quests.choices(Q)[0]
	var box = HUD.quest_banner
	for i in 60:
		box._process(0.25)
	check(box.active and not box.visible and h.has_choices(), "the quest box waits while he is asking")
	h._update_prompt()
	check(not h._talk_pill, "no [Talk] over a talk that is going on")
	h.hide_choices()
	h._bubble.visible = false
	for i in 4:
		box._process(0.25)
	var mid: float = box.position.y + box.size.y * 0.5
	check(box.visible and mid > 200.0 and mid < 324.0 and box.size.y < 100.0, "...then comes up just above the middle of the screen, small (middle %.0f, %.0f high)" % [mid, box.size.y])
	check(Quests.started(Q) and not c["enabled"] and c["hint"] == "" and str(c["label"]).contains("0 of 3"), "empty-handed the button is off (%s / %s)" % [c["label"], c["hint"]])
	WorldState.inventory.clear()
	WorldState.add_to_inventory("016", 5)
	check(not Quests.choices(Q)[0]["enabled"], "...and bullets are no use to him")
	_pay(bf, 2)
	check(WorldState.fuse_count() == 0 and Quests.ledger_paid(Q, "fuses") == 2 and h.last_line.contains("1 more"), "two are taken and one is owed ('%s')" % h.last_line)
	check(str(Quests.journal_entries()[0]["objective"]).contains("2 of 3 fuses"), "the journal counts fuses (%s)" % Quests.journal_entries()[0]["objective"])
	await _frames(30)
	check(bf.get_node("LiftPanel").fx.fitted == 2, "...and there they are in the panel (%d)" % bf.get_node("LiftPanel").fx.fitted)
	check(not Quests.completed(Q) and not bf.lift_runs(), "the lift is still dead")
	_pay(bf, 3)
	check(WorldState.fuse_count() == 2, "of three more he takes the one he needs (%d left)" % WorldState.fuse_count())
	check(Quests.completed(Q) and Quests.outcome(Q) == "powered" and bf.lift_runs(), "the quest is done and the lift runs")
	check(HUD.quest_banner.objective_label.text.contains("ten floors down"), "...and the banner says what was won, not what was asked (%s)" % HUD.quest_banner.objective_label.text)
	check(not WorldState.elevator_powered and WorldState.elevator_fuses_loaded == 0, "...without touching the staff rooms' fuse box")
	await _close(bf)


func _car() -> Node:
	var car = load("res://scenes/elevator_interior.tscn").instantiate()
	add_child(car)
	return car


func _arrive_now(car: Node) -> void:
	car.set_process(false)
	car._arrive()
	car.queue_free()                        # (before its doors have opened: what it does after that is change the scene)
	await get_tree().process_frame


func _test_the_ride() -> void:
	print("[TEN FLOORS DOWN, ONCE]")
	_fresh()
	var f := QuestLift.floor_of()
	var bf = await _corridor(f)
	await _stand(bf, 1035.0)
	_pay(bf, 3)
	_him(bf).hide_choices()
	await _stand(bf, 1020.0)
	check(bf.interact_ready() and InteractArbiter.answers(bf), "at the doors the lift answers the press, not him")
	await _close(bf)
	var car = _car()
	await get_tree().process_frame
	await get_tree().process_frame
	check(car._dest(-1) == f - 10, "down is floor %d" % car._dest(-1))
	car._start_ride(1)
	check(car._phase == "idle", "it does not go up")
	car._start_ride(-1)
	check(car._phase == "moving" and car._his_ride and car._dest_floor == f - 10, "it goes")
	check(car._speaker != null and car._choices.is_visible_in_tree() and str(car._choices.get_child(0).text).contains(QuestLift.speaker_line("going")), "...with his voice over the speaker, and his words under the car")
	var rider = PlayerRig.overlay_of(car.get_node("Player"))
	check(rider != null and rider.visible and rider.who == PlayerRig.key_for(WorldState.current_character()), "the one in the car is drawn as the character, not the bare template")
	await _arrive_now(car)
	check(WorldState.current_floor == f - 10 and not QuestLift.is_lost(), "ten floors down, and nobody died of it")
	check(not QuestLift.ride_ready(f) and Quests.stage(Q) == "rode", "that was the one trip")
	bf = await _corridor(f)
	check(not bf.lift_runs() and bf.get_node("LiftPanel").fx.fitted == 2, "back upstairs the lift is dead again, one fuse short")
	await _stand(bf, 1035.0)
	check(_him(bf).talk() != "" and Quests.choices(Q).is_empty(), "he has nothing more to sell this character")
	await _close(bf)


func _test_ordinary_ride_untouched() -> void:
	print("[THE FUSE BOX'S OWN RIDE]")
	_fresh()
	var f := QuestLift.floor_of()
	WorldState.current_floor = f
	WorldState.power_elevator()
	var car = _car()
	check(car._dest(-1) == f - 5 and car._dest(1) == mini(f + 5, 29), "unpaid, a powered lift is the ordinary five floors either way")
	car._start_ride(1)
	check(car._phase == "moving" and not car._his_ride, "...up as well")
	await _arrive_now(car)
	check(not WorldState.elevator_powered, "...and it spends the charge")
	WorldState.current_floor = f
	WorldState.power_elevator()
	Quests.state_of(Q)["stage"] = "done"
	Quests.set_flag(Q, "ride")
	car = _car()
	check(car._dest(-1) == f - 10 and car._dest(1) == mini(f + 5, 29), "with both, down is his and up is the box's")
	car._start_ride(-1)
	await _arrive_now(car)
	check(WorldState.elevator_powered and not Quests.flag(Q, "ride"), "his trip leaves the box's charge alone")


func _test_leash() -> void:
	print("[STAY CLOSE]")
	_fresh()
	var f := QuestLift.floor_of()
	WorldState.on_floor_arrived(f - 6)
	check(not QuestLift.is_lost(), "before you have met him you can go where you like")
	var bf = await _corridor(f)
	await _stand(bf, 1035.0)
	_him(bf).talk()
	await _close(bf)
	HUD.feedback_label.text = ""
	WorldState.on_floor_arrived(f - 2)
	check(HUD.feedback_label.text == "" and not QuestLift.is_lost(), "two floors: nothing said")
	WorldState.on_floor_arrived(f - 3)
	check(HUD.feedback_label.text == str(Quests.def(Q)["leash_warning"]) and not QuestLift.is_lost(), "three: a warning ('%s')" % HUD.feedback_label.text)
	HUD.feedback_label.text = ""
	WorldState.on_floor_arrived(f + 3)
	check(HUD.feedback_label.text != "" and not QuestLift.is_lost(), "...the same upward")
	# the next character has not met him yet
	WorldState.advance_run()
	WorldState.on_floor_arrived(f + 5)
	WorldState.on_floor_arrived(f - 5)
	check(not QuestLift.is_lost(), "a new character who has not spoken to him owes him nothing")
	WorldState.current_run = 1
	WorldState.on_floor_arrived(f - 4)
	check(QuestLift.is_lost() and Quests.journal_entries()[0]["failed"], "four floors: he is lost, and the journal says so")
	check(str(Quests.journal_entries()[0]["objective"]).contains(str(f)), "...naming his floor")
	# paid, he can be left
	_fresh()
	Quests.state_of(Q)["started"] = true
	QuestLift.on_talk(Q)
	Quests.state_of(Q)["stage"] = "done"
	WorldState.on_floor_arrived(f - 9)
	check(not QuestLift.is_lost(), "once he is paid you can go as far as you like")


func _test_lost() -> void:
	print("[COMING BACK TOO LATE]")
	_fresh()
	var f := QuestLift.floor_of()
	var bf = await _corridor(f)
	await _stand(bf, 1035.0)
	_pay(bf, 2)
	await _close(bf)
	WorldState.on_floor_arrived(f - 4)
	bf = await _corridor(f, true)
	var h := _him(bf)
	check(h != null and h.is_dead and not h.can_talk(), "he is dead at his post")
	var things := get_tree().get_nodes_in_group("zombie").filter(func(z): return bf.is_ancestor_of(z))
	check(things.size() == 3 and things.all(func(z): return absf(z.global_position.x - QuestLift.POST_X) < 170.0), "...with three of the things round him (%d)" % things.size())
	var drops := get_tree().get_nodes_in_group("world_drop").filter(func(d): return bf.is_ancestor_of(d) and d.item_id == "020")
	check(drops.size() == 2, "the two fuses he had are on the floor (%d)" % drops.size())
	check(get_tree().get_nodes_in_group("world_drop").filter(func(d): return bf.is_ancestor_of(d) and d.item_id == "002").is_empty(), "...and no weapon to be had out of it")
	things[0].receive_damage(999, "bludgeon")
	await _frames(20)
	await _close(bf)
	bf = await _corridor(f, true)
	check(get_tree().get_nodes_in_group("zombie").filter(func(z): return bf.is_ancestor_of(z)).size() == 2, "one put down stays down")
	var panel = bf.get_node("LiftPanel")
	await _stand(bf, 1092.0)
	_fuses(0)
	check(panel.interact_ready() and panel.interact_aside(), "his panel answers now, though with no fuse it lets anything else go first")
	_fuses(2)
	check(not panel.interact_aside(), "...with one it does not")
	panel.fit()
	check(WorldState.elevator_fuses_loaded == 2 and not bf.lift_runs(), "two fuses in: not enough")
	_fuses(1)
	panel.fit()
	check(WorldState.elevator_powered and bf.lift_runs() and not panel.interact_ready(), "three: the lift runs")
	await _close(bf)
	WorldState.current_floor = f
	var car = _car()
	check(car._dest(-1) == f - 5 and not car._offered(), "...the ordinary five floors, not his ten")
	car.queue_free()
	await get_tree().process_frame
	WorldState.advance_run()
	bf = await _corridor(f, true)
	check(_him(bf) != null and _him(bf).is_dead, "a run later he is still lying there")
	check(get_tree().get_nodes_in_group("zombie").filter(func(z): return bf.is_ancestor_of(z)).is_empty(), "...and the things have wandered off")
	await _close(bf)


func _test_next_character() -> void:
	print("[THE NEXT CHARACTER]")
	_fresh()
	var f := QuestLift.floor_of()
	var bf = await _corridor(f)
	await _stand(bf, 1035.0)
	_pay(bf, 2)
	await _close(bf)
	WorldState.advance_run()
	check(Quests.ledger_paid(Q, "fuses") == 2, "two fuses given in the first run are still his in the second")
	bf = await _corridor(f)
	await _stand(bf, 1035.0)
	_pay(bf, 1)
	check(QuestLift.ride_ready(f), "...so one more does it")
	await _close(bf)
	WorldState.advance_run()
	check(QuestLift.ride_ready(f), "a ride nobody took waits for the last character")
	QuestLift.spend_ride()
	WorldState.current_run = 2
	WorldState.advance_run()
	check(Quests.stage(Q) == "again", "one that was taken has to be earned again")
	bf = await _corridor(f)
	check(_him(bf) != null and not _him(bf).is_dead, "he is still at his post")
	await _stand(bf, 1035.0)
	var done_before: bool = Quests.completed(Q)
	_pay(bf, 3)
	check(WorldState.fuse_count() == 2 and QuestLift.ride_ready(f) and done_before, "...for a single fuse")
	await _close(bf)


func _test_save() -> void:
	print("[SAVED]")
	_fresh()
	var f := QuestLift.floor_of()
	Quests.state_of(Q)["started"] = true
	QuestLift.on_talk(Q)
	Quests.state_of(Q)["ledger"]["fuses"] = 2
	var copy = JSON.parse_string(JSON.stringify(WorldState.quests))
	WorldState.quests = copy
	check(QuestLift.floor_of() == f and QuestLift.on_leash() and Quests.ledger_paid(Q, "fuses") == 2, "his floor, the leash and the fuses come back from a save")
	WorldState.on_floor_arrived(f - 4)
	WorldState.quests = JSON.parse_string(JSON.stringify(WorldState.quests))
	check(QuestLift.is_lost() and Quests.flag(Q, "lost:r1"), "...and so does having lost him")


func _test_hidden_fuses() -> void:
	print("[FIVE THAT ARE CERTAINLY THERE]")
	var short := 0
	var wrong: Array = []
	for s in range(1, 101):
		_fresh(s)
		QuestLift.on_talk(Q)
		var f := QuestLift.floor_of()
		var on := {}
		if QuestLift.hidden().size() < QuestLift.HIDDEN:
			short += 1
		for apt in QuestLift.hidden():
			var g := WorldState._apartment_floor(apt)
			on[g] = true
			if absi(g - f) > 3 or not (WorldState.get_door_state(apt) in [WorldState.DoorState.OPEN, WorldState.DoorState.SHUT_FORCEABLE]) or Quests.is_quest_flat(apt):
				wrong.append([s, apt])
		if on.size() < 2:
			wrong.append([s, "floors", on.keys()])
	check(short <= 2, "five are hidden in nearly every building (%d of 100 short)" % short)
	check(wrong.is_empty(), "...within three floors, behind doors you can get through, never all on one floor (%s)" % str(wrong.slice(0, 4)))
	_fresh()
	QuestLift.on_talk(Q)
	var flats: Array = QuestLift.hidden().keys()
	QuestLift.on_talk(Q)
	check(QuestLift.hidden().size() == QuestLift.HIDDEN, "talking again hides no more")
	var apt0: String = flats[0]
	WorldState.current_apartment_id = apt0
	WorldState.current_floor = WorldState._apartment_floor(apt0)
	var spot := ""
	for i in 2:
		var room = load("res://scenes/room.tscn").instantiate()
		add_child(room)
		await _frames(4)
		await get_tree().process_frame
		var at: String = QuestLift.hidden()[apt0]
		check(at != "" and str(WorldState.get_anchor_item(apt0, at)) == "020" and (i == 0 or at == spot), "visit %d: the fuse is in %s, in the same place" % [i + 1, at])
		spot = at
		await _close(room)
	WorldState.searched_anchors[apt0 + ":" + spot] = true
	WorldState.clear_anchor_item(apt0, spot)
	var again = load("res://scenes/room.tscn").instantiate()
	add_child(again)
	await _frames(4)
	await get_tree().process_frame
	check(str(WorldState.get_anchor_item(apt0, spot)) == "", "once taken it does not come back")
	await _close(again)
	WorldState.current_run = 2
	QuestLift.on_talk(Q)
	check(QuestLift.hidden().size() == QuestLift.HIDDEN + 1, "the next character's search is topped back up to five (%d places in all)" % QuestLift.hidden().size())


## How many fuses lie within the leash (every flat you can get into and both spots of every staff room), with him waiting and without.
func _count_near(f: int) -> int:
	var n := 0
	for g in range(f - 3, f + 4):
		if g > 29 or g < 1:
			continue
		WorldState.current_floor = g
		if WorldState.is_maintenance_floor(g):
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(str(WorldState.master_seed) + "t" + str(g))
			for i in 2:
				if rng.randf() <= 0.85 and _room_script._maintenance_loot(rng, g) == "020":
					n += 1
	return n


var _room_script = null


func _test_odds() -> void:
	print("[THE ODDS]")
	_room_script = load("res://scripts/room.gd").new()
	var plain := 0
	var wanted := 0
	var pool_plain := 0
	var pool_wanted := 0
	for s in range(1, 301):
		_fresh(s)
		var f := QuestLift.floor_of()
		var apt := "%d03" % (f - 1)
		plain += _count_near(f)
		pool_plain += WorldState.get_items_for_anchor("anchor_x", apt, "study").count("020")
		Quests.state_of(Q)["started"] = true
		wanted += _count_near(f)
		pool_wanted += WorldState.get_items_for_anchor("anchor_x", apt, "study").count("020")
	check(wanted > plain * 1.15 and wanted < plain * 1.7, "staff rooms near him hold a few more fuses while he waits (%d against %d over 300 buildings)" % [wanted, plain])
	check(pool_wanted > pool_plain * 1.7, "...and so do the flats' studies (%d against %d)" % [pool_wanted, pool_plain])
	_fresh()
	Quests.state_of(Q)["started"] = true
	var here := QuestLift.floor_of()
	check(QuestLift.fuse_boost(here - 3) > 1.0 and QuestLift.fuse_boost(here - 4) == 1.0 and QuestLift.maintenance_extra(here + 4) == 0.0, "only within three floors")
	Quests.state_of(Q)["stage"] = "done"
	check(QuestLift.fuse_boost(here) == 1.0, "...and only until he has them")
	_room_script.free()
