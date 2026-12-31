extends Node

# Headless test for WHAT A FIGHT SOUNDS LIKE (round 78: scripts/foley.gd, building_sounds.gd; docs/AUDIO.md). A suite cannot hear: it checks that the right set is played at the right moment. Run:
#   godot --headless res://tests/fight_sound_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== fight sounds test ===")
	_test_sets()
	await _test_fight()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


## The sets heard under `at` right now (one name for each player that holds one of their recordings).
func _heard(at: Node) -> Array:
	var out: Array = []
	for p in at.find_children("*", "AudioStreamPlayer2D", true, false):
		for s in Foley.SETS:
			if p.stream in Foley.SETS[s] and (p.playing or p.name == "Throat"):
				out.append(s)
	return out


func _hush(at: Node) -> void:
	for p in at.find_children("*", "AudioStreamPlayer2D", true, false):
		if p.name == "Throat":
			p.stop()
			p.stream = null
			for m in Foley.MOMENTS:
				p.remove_meta("at_" + m)
		elif p.get_parent() == at:
			p.free()


func _test_sets() -> void:
	print("[every recording belongs to a set, and every set is used]")
	var code := ""
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			var text := FileAccess.get_file_as_string("res://scripts/" + f)
			code += text.get_slice("const SETS := {", 0) + text.get_slice("\n}\n", 1) + text.get_slice("\n}\n", 2) if f == "foley.gd" else text
	var held := {}
	for s in Foley.SETS:
		for st in Foley.SETS[s]:
			held[st.resource_path] = s
		var spoken: bool = s.get_slice("_", 0) in ["m", "f"] and Foley.MOMENTS.has(s.substr(2))
		check(spoken or ('"%s"' % s) in code, "%s is played by something" % s)
	var stray: Array = []
	for d in ["body", "fight", "foley"]:
		for f in DirAccess.get_files_at("res://assets/audio/" + d):
			if f.ends_with(".wav") and not held.has("res://assets/audio/%s/%s" % [d, f]):
				stray.append(f)
	check(stray.is_empty(), "no recording lies unused %s" % str(stray))
	for c in WorldState.CHARACTER_TRAITS:
		check(Foley.THROAT.has(c), "%s has a throat of their own" % c)
		for m in Foley.MOMENTS:
			check(Foley.SETS.has("%s_%s" % [Foley.throat_of(c)[0], m]), "...and can %s" % m)
	var a = Foley.one("blunt")
	var twice := false
	for i in 40:
		var b = Foley.one("blunt")
		twice = twice or a == b
		a = b
	check(not twice, "the same recording never comes twice running")


func _spawn(bf: Node, kind: String, x: float) -> Node:
	var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
	z.global_position = Vector2(x, 370.0 if kind == "standard" else 374.0)
	bf.add_child(z)
	z.set_physics_process(false)
	return z


func _weapon(type: String) -> int:
	WorldState.inventory.clear()
	var p = get_tree().get_first_node_in_group("player")
	for id in ItemData.items:
		if ItemData.items[id].get("is_weapon", false) and p._get_weapon_type(ItemData.items[id]) == type:
			WorldState.add_to_inventory(id, 1)
			return 0
	return -1


func _swing(p: Node, slot: int) -> void:
	p.is_attacking = false
	p.attack_cooldown_timer = 0.0
	WorldState.stamina = WorldState.get_max_stamina()
	HUD.selected_slot = slot
	p._do_melee_attack(WorldState.get_instance_at(slot), slot)


func _test_fight() -> void:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = false
	WorldState.current_floor = 12
	WorldState.is_scavenge_mode = false
	WorldState.seed_floor_door_states(12)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z):
			z.free()
	var p = get_tree().get_first_node_in_group("player")
	p.set_physics_process(false)
	p.global_position.x = 600.0
	p.animated_sprite.flip_h = false
	var said: Array = []
	for c in WorldState.CHARACTER_TRAITS:
		if c == WorldState.current_character():
			said = Foley.throat_of(c)
	print("[a swing: the air always, a blow only when it lands]")
	for row in [["knife", "swing_knife", "stab"], ["sword", "swing_sword", "blade"], ["bat", "swing_bat", "blunt"]]:
		var slot := _weapon(row[0])
		check(slot == 0, "a %s to swing" % row[0])
		if slot != 0:
			continue
		_hush(bf)
		_swing(p, slot)
		var h := _heard(bf)
		check(row[1] in h and not (row[2] in h) and not ("crack" in h), "a %s at nothing: the air only %s" % [row[0], str(h)])
		var z = _spawn(bf, "standard", 630.0)
		z.current_hp = 50
		_hush(bf)
		_swing(p, slot)
		h = _heard(bf)
		check(row[1] in h and row[2] in h and not ("crack" in h), "a %s that lands: the blow too %s" % [row[0], str(h)])
		z.current_hp = 1
		_hush(bf)
		Foley.hit(z, row[0])
		z._die()
		Foley.hit(z, row[0])
		check("crack" in _heard(bf), "the last blow cracks")
		await get_tree().create_timer(Foley.FALL_AFTER + 0.12).timeout
		check("fall" in _heard(bf), "...and the body hits the floor")
		z.free()
	print("[what it is made of]")
	for row in [["crawler", "wet"], ["spitter", "plant"], ["overgrown", "plant"], ["big", "blunt"], ["rotten", "wet"]]:
		var z = _spawn(bf, row[0], 700.0)
		_hush(bf)
		Foley.hit(z, "bat")
		check(row[1] in _heard(bf), "%s sounds %s %s" % [row[0], row[1], str(_heard(bf))])
		z.free()
	print("[people]")
	_hush(bf)
	WorldState.player_health = 0
	p.health_state = 0
	check(p.receive_hit(1), "a bite lands")
	check("%s_hurt" % said[0] in _heard(bf), "...and they cry out %s" % str(_heard(bf)))
	check(Foley.say(p, "effort") == null, "a grunt does not cut a cry short")
	_hush(bf)
	p.is_hit = false
	p._do_push()
	check("%s_heave" % said[0] in _heard(bf), "a shove is an effort")
	_hush(bf)
	p._begin_collapse()
	check(not p.is_exhausted or "%s_pant" % said[0] in _heard(bf), "out of breath, they pant")
	_hush(bf)
	p.is_exhausted = false
	p.health_state = 4
	p._ache_t = 0.0
	p._ache(0.1)
	check("%s_weak" % said[0] in _heard(bf), "badly hurt, they are heard to be")
	_hush(bf)
	p.health_state = 0
	p._ache_t = 0.0
	p._ache(0.1)
	check(not ("%s_weak" % said[0] in _heard(bf)), "...and not when they are well")
	print("[the building]")
	var b = p.get_node("BuildingSounds")
	check(b.speak() != null, "the building makes a noise")
	p.is_listening = true
	check(b.speak() == null, "...and holds its tongue at a door")
	p.is_listening = false
	for f in ["foley", "building_sounds"]:
		check(not ("emit_noise(" in FileAccess.get_file_as_string("res://scripts/%s.gd" % f)), "%s makes no noise the things could hear" % f)
	check(Foley.step_set("walk", true) == "step_wood" and Foley.step_set("run", false) == "step_hard" and Foley.step_set("crouch", true) == "step_soft", "a step sounds like the floor and the gait")
	_hush(bf)
	bf.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
