extends Node

# Headless test for QUEST 003 "THE BABYSITTER" (scripts/quest_baby.gd, scripts/baby_pram.gd, scripts/baby_bundle.gd, docs/QUESTS.md): where the baby is, taking them and leaving them, half a bar, the
# parent who cannot be missed, the floor they keep, the flat you should not have walked away from. Run: godot --headless res://tests/baby_quest_test.tscn

const PRAM := preload("res://scripts/baby_pram.gd")
const Q := "baby"
var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== baby quest test ===")
	_test_sites()
	_test_words()
	await _test_the_pram()
	await _test_carried()
	await _test_dropped()
	await _test_reunion()
	await _test_left_and_fetched()
	_test_never_missed()
	_test_time_skip()
	await _test_safe_floor()
	await _test_nobody_came()
	_test_save()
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
	WorldState.current_floor = 30
	for d in [WorldState.quests, WorldState.survivors, WorldState.residents, WorldState.door_states, WorldState.floor_states_seeded, WorldState.killed_zombies, WorldState.zombie_positions, WorldState.world_drops]:
		d.clear()
	WorldState.inventory.clear()


func _site() -> Dictionary:
	return Quests.site(Q)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _corridor(floor_num: int) -> Node:
	WorldState.current_floor = floor_num
	WorldState.spawn_source = ""
	WorldState.current_apartment_id = ""
	WorldState.seed_floor_door_states(floor_num)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z):
			z.free()
	return bf


func _flat(apt: String) -> Node:
	WorldState.current_floor = WorldState._apartment_floor(apt)
	WorldState.current_apartment_id = apt
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	await _frames(6)
	return room


func _close(root: Node) -> void:
	await get_tree().process_frame
	root.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _parent(root: Node) -> Survivor:
	for s in get_tree().get_nodes_in_group("survivor"):
		if root.is_ancestor_of(s) and str(s.rec.get("quest", "")) == Q:
			return s
	return null


func _test_sites() -> void:
	print("[WHERE THE BABY IS]")
	var bad: Array = []
	var floors := {}
	var gaps := {}
	var none := 0
	var shared := 0
	var broken := 0
	for s in range(1, 151):
		_fresh(s)
		var site := _site()
		if site.is_empty():
			none += 1
			continue
		var f := int(site["floor"])
		floors[f] = true
		if f < 13 or f > 26 or f in WorldState.MERCHANT_FLOORS or WorldState.get_door_state(site["apt"]) != WorldState.DoorState.OPEN:
			bad.append([s, site])
		for c in range(1, 6):
			if WorldState.get_door_state("%d%02d" % [f, c]) == WorldState.DoorState.BREACHED:
				broken += 1
		for q in Quests.ids():
			if q != Q and int(Quests.site(q).get("floor", -1)) == f:
				shared += 1
		var m := QuestBaby.meet_floor()
		gaps[f - m] = true
		if f - m < 3 or f - m > 10 or m < 2 or m in WorldState.MERCHANT_FLOORS:
			bad.append([s, "meet", f, m])
	check(none == 0, "every one of 150 buildings has a flat for them (%d without)" % none)
	check(bad.is_empty(), "an open flat; the parent 3 to 10 floors down: %s" % str(bad.slice(0, 4)))
	check(shared <= 14 and broken <= 4, "nearly always a floor of their own with nothing broken into (of 150: %d shared, %d broken doors)" % [shared, broken])
	check(floors.size() >= 6 and gaps.size() >= 6, "it is not the same floor (%d of them) or the same distance (%d) every time" % [floors.size(), gaps.size()])


func _test_words() -> void:
	print("[THE WORDS]")
	_fresh()
	var long: Array = []
	for st in Quests.def(Q)["states"]:
		var b := Quests._filled(Q, str(Quests.state_def(Q, st)["brief"]))
		if b.length() > 38 or b == "" or "{" in b or Quests._journal_line(Q, st) == "":
			long.append([st, b])
	check(long.is_empty(), "every state has a journal line and a short banner line: %s" % str(long))
	check(QuestBaby.pram_choices().size() == 2 and QuestBaby.pram_line() != "", "the pram asks one thing and takes two answers")


func _test_the_pram() -> void:
	print("[THE PRAM]")
	_fresh()
	var apt: String = _site()["apt"]
	check("crying" in str(WorldState.get_listen_report_for_apartment(apt)["line"]), "listening at the door, you hear them: %s" % WorldState.get_listen_report_for_apartment(apt)["line"])
	var bf = await _corridor(int(_site()["floor"]))
	var c = bf.get_node_or_null("BabyCrying")
	check(c != null, "they can be heard in the corridor")
	if c != null:
		c._t = 0.0
		c._process(0.1)
		check(c.count == 1 and c._t > 1.5, "one cry, then a breath (%.1f s)" % c._t)
	await _close(bf)
	check(not Quests.started(Q), "nothing has begun until somebody goes in")
	var room = await _flat(apt)
	var pram = room.get_node_or_null("BabyPram")
	check(pram != null and pram._sprite.texture == PRAM.WITH_BABY and Quests.started(Q), "inside there is a pram with a baby in it, and the quest has begun")
	check(room.resident == null and room.quest_people.is_empty() and get_tree().get_nodes_in_group("zombie").filter(func(z): return room.is_ancestor_of(z)).is_empty(), "and nobody else")
	pram._cry_t = 0.0
	await _frames(3)
	check(pram.cries >= 1, "they are crying")
	var p = room.get_node("Player")
	p.global_position.x = pram.global_position.x + 20.0
	check(pram.interact_ready(), "within reach the pram can be looked in")
	HUD.show_quest_banner("NEW QUEST", "x", "y")
	HUD.quest_banner._process(0.1)
	HUD.quest_banner._process(1.0)
	var up: bool = HUD.quest_banner.visible and HUD.quest_banner.modulate.a > 0.9
	pram.ask()
	check(pram.has_choices(), "it asks")
	HUD.quest_banner._process(0.3)
	check(up and HUD.quest_banner.modulate.a < 0.5, "and the quest box makes way for the question")
	p.global_position.x = pram.global_position.x - 200.0 if pram.global_position.x > 500.0 else pram.global_position.x + 200.0
	await get_tree().process_frame
	await get_tree().process_frame
	check(not pram.has_choices() and Quests.stage(Q) == "offer", "walk away and nothing has been decided")
	pram.ask()
	pram.answer(1)
	check(Quests.stage(Q) == "left" and pram._sprite.texture == PRAM.WITH_BABY and pram.interact_ready() == (pram._gap() < PRAM.REACH), "left: they are still there")
	pram.ask()
	check(pram.has_choices(), "and you can think again")
	pram.answer(0)
	check(QuestBaby.carrying() and pram._sprite.texture == PRAM.EMPTY, "taken: the pram is empty")
	var had: int = pram.cries
	pram._cry_t = 0.0
	await _frames(4)
	check(pram.cries == had and not pram.interact_ready(), "and quiet")
	await _close(room)


func _test_carried() -> void:
	print("[THE BABY ON YOU]")
	_fresh()
	_site()
	var full := WorldState.get_max_stamina()
	WorldState.stamina = full
	QuestBaby.take()
	var half := WorldState.get_max_stamina()
	check(is_equal_approx(half, maxf(full * 0.5, WorldState.get_reserve_line() + WorldState.push_cost())) and half < full * 0.75, "the bar is half its size (%.0f of %.0f)" % [half, full])
	check(WorldState.stamina <= half, "and holds no more than that (%.0f)" % WorldState.stamina)
	var bf = await _corridor(28)
	var p = bf.get_node("Player")
	var b = p.get_node_or_null("Baby")
	await _frames(4)
	check(b != null and b.visible, "the baby is on the player's back")
	var up: float = p.feet_position().y - b.global_position.y
	var side: float = (b.global_position.x - p.global_position.x) * (-1.0 if p.animated_sprite.flip_h else 1.0)
	check(up > 48.0 and up < 72.0 and side < -8.0 and side > -26.0 and b.show_behind_parent, "over the shoulder, behind them: %.0f px over the feet, %.0f to the side, under the body" % [up, side])
	# they enjoy it: a blow is a giggle, a kill or a leap a shout of joy, a hit a fright - and it passes
	for c in [["is_attacking", "giggle"], ["is_rolling", "whee"], ["is_hit", "fright"]]:
		b._giggle_t = 99.0
		b._mood(0.01)
		p.set(c[0], true)
		b._quiet = 0.0
		b._mood(0.01)
		check(b.face == c[1], "%s: %s (%s)" % [c[0], c[1], b.face])
		p.set(c[0], false)
		b._mood(3.0)
		b._blink = 2.0
		b._mood(0.01)
		check(b.face == "content", "...and then it is over (%s)" % b.face)
	WorldState.killed_zombies["t:k"] = {}
	b._mood(0.01)
	check(b.face == "whee", "a thing goes down: %s" % b.face)
	WorldState.killed_zombies.erase("t:k")
	b._giggle_t = 0.0
	b._quiet = 0.0
	b._mood(0.01)
	check(b.face == "giggle" and b._giggle_t >= 3.0, "and they giggle for no reason at all")
	var ov = p.get_node_or_null("HandDrawnOverlay")
	var m := ShaderMaterial.new()
	p.animated_sprite.material = m
	b._process(0.01)
	check(b.material == m, "a cut on the player's sprite is a cut on the baby (the stairs)")
	p.animated_sprite.material = null
	if ov != null:
		p._set_pose("walk_up", 1.0)
		ov._process(0.01)
		b._process(0.01)
		check(b.visible and b.frame == BabyBundle.FACES["behind"] and not b.show_behind_parent, "seen from behind they are square on the back, in front of the body")
		p._set_pose("")
		ov._process(0.01)
	b._process(0.01)
	check(b.visible, "(and there they are again)")
	Quests.state_of(Q)["stage"] = "home"
	b._process(0.01)
	check(not b.visible and is_equal_approx(WorldState.get_max_stamina(), full), "given back: nobody on the back, and the whole bar")
	await _close(bf)


## Whoever carries them dies: they come off, land a little way away, and sit and cry (owner round 77).
func _test_dropped() -> void:
	print("[THE BABY, WHEN THEY DIE]")
	for x in [600.0, 150.0]:
		_fresh()
		_site()
		QuestBaby.take()
		var bf = await _corridor(28)
		var p = bf.get_node("Player")
		p.global_position = Vector2(x, 386.0)
		p.animated_sprite.flip_h = false
		await _frames(4)
		p._die()
		var d = bf.get_node_or_null("BabyDropped")
		check(d != null and d.frame == BabyBundle.FACES["ball"], "x %.0f: they come off the shoulder" % x)
		if d == null:
			await _close(bf)
			continue
		p.get_node("Baby")._process(0.01)
		check(not p.get_node("Baby").visible, "...and are not on the body as well")
		var low := -INF
		for i in 200:
			d._process(0.02)
			low = maxf(low, d.global_position.y + BabyDropped.CELL_FOOT * d.scale.y)
			if d.cries > 0:
				break
		var gap: float = absf(d.global_position.x - p.global_position.x)
		check(d.landed() and absf(low - 419.0) < 1.0 and is_equal_approx(low, d.global_position.y + BabyDropped.CELL_FOOT * d.scale.y), "they bounce, and end sat on the floor (%.1f)" % low)
		check(gap >= 40.0 and gap <= 90.0 and d.global_position.x > 115.0, "a little way from the body, this side of the wall (%.0f px, at %.0f)" % [gap, d.global_position.x])
		check(d.cries == 1 and d.frame in [BabyBundle.FACES["sat_0"], BabyBundle.FACES["sat_1"]], "crying")
		check(d.get_groups().is_empty(), "nothing in the game can touch them")
		QuestBaby.settle()
		check(Quests.stage(Q) == "safe", "and by the next run the parent has them")
		await _close(bf)
	_fresh()
	var bare = await _corridor(28)
	bare.get_node("Player")._die()
	check(bare.get_node_or_null("BabyDropped") == null, "with no baby to carry, there is none to drop")
	await _close(bare)


func _test_reunion() -> void:
	print("[THE PARENT]")
	_fresh()
	var meet := QuestBaby.meet_floor()
	QuestBaby.take()
	check(QuestBaby.record_for(meet + 1).is_empty(), "nobody on the floor above the one they are on")
	var bf = await _corridor(meet)
	var who := _parent(bf)
	check(who != null, "somebody is on floor %d" % meet)
	if who == null:
		await _close(bf)
		return
	check(who.animated_sprite.get_node_or_null("Baby") == null, "with no baby")
	WorldState.stamina = 5.0
	var p = bf.get_node("Player")
	WorldState.player_health = 2
	p.global_position = Vector2(who.global_position.x - 80.0, 386.0)
	await _frames(20)
	check(Quests.stage(Q) == "home" and Quests.completed(Q), "come near and they come to you: it is done (%s)" % Quests.stage(Q))
	check(who.animated_sprite.get_node_or_null("Baby") != null and not QuestBaby.carrying(), "the baby is with them")
	var on: BabyBundle = who.animated_sprite.get_node("Baby")
	var off: Array = []
	who.animated_sprite.flip_h = false                    # (the strips are drawn facing right)
	for anim in ["Idle", "Walk", "Step", "Give", "Hurt", "Limp"]:
		for i in who.animated_sprite.sprite_frames.get_frame_count(anim):
			who.animated_sprite.animation = anim
			who.animated_sprite.frame = i
			on._follow_rig()
			var img: Image = who.animated_sprite.sprite_frames.get_frame_texture(anim, i).get_image()
			var c := on.position - who.animated_sprite.offset + Vector2(img.get_size()) * 0.5
			# held by them: some of the carrier is behind the body; and seen: most of the face is not
			var held := 0
			var seen := 0
			for dy in range(0, 9):
				for dx in range(-5, 6):
					held += int(_solid(img, Vector2i((c + Vector2(dx, dy)).round())))
			for dy in range(-6, 0):
				for dx in range(-4, 5):
					seen += int(not _solid(img, Vector2i((c + Vector2(dx, dy)).round())))
			if held < 6 or seen < 27:
				off.append([anim, i, held, seen])
	check(off.is_empty(), "in every pose they have, the baby is held by them and their face can be seen: %s" % str(off))
	check(is_equal_approx(WorldState.stamina, WorldState.get_max_stamina()), "you have your breath back (%.0f of %.0f)" % [WorldState.stamina, WorldState.get_max_stamina()])
	check(who.last_line != "" and not ("{" in who.last_line), "and they say so: %s" % who.last_line)
	who.receive_damage(99)
	check(not who.is_dead, "nothing finishes them")
	await _close(bf)
	bf = await _corridor(meet)
	who = _parent(bf)
	check(who != null and who.animated_sprite.get_node_or_null("Baby") != null, "come back: they are there, and so is the baby")
	await _close(bf)


func _test_left_and_fetched() -> void:
	print("[LEFT, AND FETCHED AFTER ALL]")
	_fresh()
	var meet := QuestBaby.meet_floor()
	QuestBaby.leave()
	var full := WorldState.get_max_stamina()
	var bf = await _corridor(meet)
	var who := _parent(bf)
	bf.get_node("Player").global_position = Vector2(who.global_position.x - 80.0, 386.0)
	await _frames(20)
	check(Quests.stage(Q) == "told" and who.last_moment == "quest" and not ("{" in who.last_line), "they ask you: %s" % who.last_line)
	check(is_equal_approx(full, WorldState.get_max_stamina()), "your stamina is your own")
	await _close(bf)
	check(QuestBaby.in_pram(), "the baby is still up there")
	QuestBaby.take()
	check(QuestBaby.carrying() and not QuestBaby.record_for(meet).is_empty(), "fetch them, and the parent is still where they were")


func _test_never_missed() -> void:
	print("[THE PARENT CANNOT BE MISSED]")
	_fresh()
	var meet := QuestBaby.meet_floor()
	QuestBaby.take()
	WorldState.current_floor = meet
	check(QuestBaby.record_for(meet - 1).is_empty() and QuestBaby.meet_floor() == meet, "standing on their floor, they are not on the next one as well")
	var lost: Array = []
	for s in range(1, 41):
		for jump in [5, 10]:
			_fresh(s)
			meet = QuestBaby.meet_floor()
			QuestBaby.take()
			# ride past them, then walk: is the parent met before the lobby?
			var f := maxi(meet + 1 - jump, 1)
			WorldState.current_floor = f
			var met := not QuestBaby.record_for(f).is_empty()
			while not met and f > 1:
				met = not QuestBaby.record_for(f - 1).is_empty()
				f -= 1
				WorldState.current_floor = f
			if not met:
				lost.append([s, jump, meet])
	check(lost.is_empty(), "ride past their floor and they are on one further down, before the lobby: %s" % str(lost.slice(0, 5)))
	_fresh()
	QuestBaby.take()
	WorldState.current_floor = 30
	check(QuestBaby.record_for(2).is_empty() or QuestBaby.meet_floor() == 2, "asking about a floor far below does not move them there")


func _test_time_skip() -> void:
	print("[THE HOURS PASS]")
	for c in [["offer", false, "offer", ""], ["offer", true, "gone", "left"], ["left", true, "gone", "left"], ["told", true, "gone", "left"], ["carry", true, "safe", "returned"], ["home", true, "safe", "returned"]]:
		_fresh()
		_site()
		Quests.state_of(Q)["stage"] = c[0]
		Quests.state_of(Q)["started"] = c[1]
		WorldState.advance_run()
		check(Quests.stage(Q) == c[2] and Quests.outcome(Q) == c[3], "%s%s -> %s (%s)" % [c[0], "" if c[1] else ", never found", Quests.stage(Q), Quests.outcome(Q)])


func _test_safe_floor() -> void:
	print("[A SAFE FLOOR]")
	_fresh()
	var f := int(_site()["floor"])
	check(not WorldState.haven_floor(f), "(it is an ordinary floor first)")
	QuestBaby.take()
	WorldState.advance_run()
	WorldState.is_first_run = false
	check(WorldState.haven_floor(f) and WorldState.get_floor_zombie_count(f) == 0 and not WorldState.floor_has_boss(f), "nothing walks floor %d" % f)
	var shut: Array = []
	var held: Array = []
	for c in range(1, 6):
		var a := "%d%02d" % [f, c]
		if WorldState.get_door_state(a) != WorldState.DoorState.OPEN:
			shut.append(a)
		if WorldState.flat_lays_ordinary_dead(a) or not WorldState.resident_for(a).is_empty():
			held.append(a)
	check(shut.is_empty() and held.is_empty(), "no door on it is locked and nothing is behind one: %s %s" % [shut, held])
	var bf = await _corridor(f)
	var who := _parent(bf)
	check(who != null and who.weapon == "004" and who.animated_sprite.get_node_or_null("Baby") != null, "the parent is there, with a gun and the baby")
	bf.get_node("Player").global_position = Vector2(130.0, 386.0)
	var lo := INF
	var hi := -INF
	who.global_position.x = 900.0
	who._beat = 1.0
	for i in 60:
		who._scan_t = 0.0
		who._patrol(0.2)
		who._physics_process(0.0)
		lo = minf(lo, who.global_position.x)
		hi = maxf(hi, who.global_position.x)
	check(hi > 990.0 and lo < 900.0 and who.animated_sprite.holding(), "they walk it, end to end, gun in hand (%.0f to %.0f)" % [lo, hi])
	bf.get_node("Player").global_position.x = who.global_position.x + 40.0
	who._physics_process(0.01)
	check(who.can_talk() and who.talk() != "", "and stop for you: %s" % who.last_line)
	check(Quests.completed(Q), "(the character who carried the baby never saw them safe; this one does)")
	await _close(bf)
	var room = await _flat(_site()["apt"])
	var mine: Array = []
	for k in WorldState.world_drops:
		if str(WorldState.world_drops[k].get("apartment_id", "")) == _site()["apt"]:
			mine.append(str(WorldState.world_drops[k]["item_id"]))
	mine.sort()
	check(mine == ["006", "010", "016", "037"], "what they have found is set out in the flat: %s" % str(mine))
	check(room.get_node("BabyPram")._sprite.texture == PRAM.EMPTY, "beside an empty pram")
	await _close(room)
	var n := WorldState.world_drops.size()
	room = await _flat(_site()["apt"])
	check(WorldState.world_drops.size() == n, "once a run")
	await _close(room)


func _test_nobody_came() -> void:
	print("[NOBODY CAME]")
	_fresh()
	var apt: String = _site()["apt"]
	QuestBaby.leave()
	WorldState.advance_run()
	WorldState.is_first_run = false
	check(not WorldState.haven_floor(int(_site()["floor"])) and QuestBaby.record_for(int(_site()["floor"])).is_empty(), "nobody keeps the floor")
	var said: String = WorldState.get_listen_report_for_apartment(apt)["line"]
	check("No crying" in said, "at the door: %s" % said)
	var room = await _flat(apt)
	var r = room.resident
	check(r != null and r.violent and r.weapon == "014" and r.look == QuestBaby.look(), "the parent is in there")
	if r == null:
		await _close(room)
		return
	check(room.get_node("BabyPram")._sprite.texture == PRAM.EMPTY and r.animated_sprite.get_node_or_null("Baby") == null, "and no child")
	var p = room.get_node("Player")
	var before := absf(r.global_position.x - p.global_position.x)
	await _frames(50)
	check(absf(r.global_position.x - p.global_position.x) < before - 30.0 and r.last_line == "", "they come at you without a word (%.0f px, then %.0f)" % [before, absf(r.global_position.x - p.global_position.x)])
	check(not r.can_talk(), "there is no talking to them")
	r.receive_damage(99)
	check(r.is_dead and Quests.stage(Q) == "over" and not WorldState.revenants.has(apt), "killed, they stay dead")
	var bat: Dictionary = {}
	for k in WorldState.world_drops:
		if str(WorldState.world_drops[k]["item_id"]) == "014":
			bat = WorldState.world_drops[k]
	var inst: ItemInstance = QuestBaby.their_weapon()
	var plain := ItemInstance.new()
	plain.setup("014")
	check(int(bat.get("instance", {}).get("current_durability", 0)) == inst.get_max_durability() and inst.get_max_durability() >= plain.get_max_durability() * 3, "their bat is on the floor, and lasts %d swings (an ordinary one: %d)" % [inst.get_max_durability(), plain.get_max_durability()])
	await _close(room)
	room = await _flat(apt)
	check(room.resident != null and room.resident.is_dead, "go out and back: their body is there")
	await _close(room)
	WorldState.advance_run()
	room = await _flat(apt)
	check(room.resident == null and Quests.stage(Q) == "over", "and the next character finds the flat empty")
	await _close(room)


func _test_save() -> void:
	print("[SAVED]")
	_fresh()
	var meet := QuestBaby.meet_floor()
	QuestBaby.take()
	WorldState.quests = JSON.parse_string(JSON.stringify(WorldState.quests))
	check(QuestBaby.carrying() and QuestBaby.meet_floor() == meet and not QuestBaby.record_for(meet).is_empty(), "a save keeps the baby on you and the parent where they are")
	WorldState.advance_run()
	WorldState.quests = JSON.parse_string(JSON.stringify(WorldState.quests))
	check(WorldState.haven_floor(int(_site()["floor"])) and QuestBaby.keeps_whole(int(_site()["floor"])), "and the floor safe")
	WorldState.survivor_rule = false
	check(not QuestBaby.carrying() and not WorldState.haven_floor(int(WorldState.quests[Q]["site"]["floor"])), "a building with nobody in it has no quest")


func _solid(img: Image, at: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, img.get_size()).has_point(at) and img.get_pixelv(at).a > 0.5
