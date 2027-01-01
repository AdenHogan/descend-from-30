extends Node

const MG := preload("res://scripts/module_geo.gd")        # the module width (docs/MODULE_WIDTH.md)

# RESIDENTS (owner round 32): survivors holed up behind LOCKED doors who shout, square up, run, threaten,
# beg, attack or trade (scripts/resident_npc.gd, WorldState "RESIDENTS", data/npc_dialogue.json).
# Run: godot --headless res://tests/resident_npc_test.tscn

var failures := 0
const NPC := preload("res://scripts/resident_npc.gd")


func check(c: bool, m: String) -> void:
	print(("  PASS  " if c else "  FAIL  ") + m)
	if not c:
		failures += 1


func _ready() -> void:
	print("=== resident npc test ===")
	WorldState.new_game()
	WorldState.dev_residents = 0
	_test_seeding()
	_test_dialogue_file()
	await _test_hostile()
	await _test_placement_in_short_flats()
	await _test_scared()
	await _test_trader()
	await _test_scripts()
	await _test_revenant()
	WorldState.dev_residents = 0
	WorldState.god_mode = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _apts() -> Array:
	var out := []
	for f in range(1, 31):
		for i in range(1, 6):
			out.append(str(f) + "0" + str(i))
	return out


func _test_seeding() -> void:
	print("[who lives where: only behind locked doors, fewer as the arc goes on]")
	var per_run := []
	var tempers := {}
	var ok_doors := true
	var ok_arms := true
	var ok_look := true
	for run in [1, 2, 3]:
		WorldState.current_run = run
		WorldState.residents.clear()
		WorldState.floor_states_seeded.clear()
		WorldState.door_states.clear()
		var n := 0
		for a in _apts():
			var r: Dictionary = WorldState.resident_for(a)
			if r.is_empty():
				continue
			n += 1
			tempers[r["temper"]] = true
			if not WorldState.is_locked_apartment(a) or WorldState._apartment_floor(a) >= 30:
				ok_doors = false
			if r["temper"] == "hostile" and str(r["weapon"]) == "":
				ok_arms = false
			if not (int(r["look"]) in NeighbourRig.pool()):
				ok_look = false
		per_run.append(n)
	# (Counted over the FIXED buildings below, not this game's random one: a building may legitimately roll no resident at all in run 3 -
	# the stress run met [18, 12, 0] - so a check on one random building failed about one game in twenty.)
	# Fewer by night: the share of locked flats with someone in, over a few buildings (the count of
	# locked doors itself changes by run, so compare shares, not counts).
	var share := [0.0, 0.0, 0.0]
	var hits := [0, 0, 0]
	for run in [1, 2, 3]:
		var hit := 0
		var locked := 0
		for sd in [11, 222, 3333, 44444, 555555, 6666666, 7, 88, 999, 1010]:
			WorldState.master_seed = sd
			WorldState.current_run = run
			WorldState.residents.clear()
			WorldState.floor_states_seeded.clear()
			WorldState.door_states.clear()
			WorldState.gun_cabinets.clear()
			for a in _apts():
				if WorldState.resident_eligible(a):
					locked += 1
					if not WorldState.resident_for(a).is_empty():
						hit += 1
		share[run - 1] = float(hit) / maxf(1.0, float(locked))
		hits[run - 1] = hit
	check(hits[0] >= 3 and hits[2] >= 1, "residents turn up in every run (over ten fixed buildings: %s; this game's building: %s)" % [str(hits), str(per_run)])
	check(share[0] > share[1] and share[1] > share[2], "...fewer as the arc goes on (share of locked flats %.2f / %.2f / %.2f)" % share)
	check(ok_doors, "only ever behind a LOCKED door, never on Floor 30")
	check(tempers.size() == 3, "all three tempers turn up (%s)" % str(tempers.keys()))
	check(ok_arms, "a hostile resident is always armed")
	check(ok_look, "everybody looks like one of the neighbours who may be anybody (never a quest's own person)")
	# Stable once settled, and KEPT when the lock gives (the player walks in after the door opens).
	WorldState.current_run = 1
	WorldState.residents.clear()
	WorldState.floor_states_seeded.clear()
	WorldState.door_states.clear()
	var apt := ""
	for a in _apts():
		if not WorldState.resident_for(a).is_empty():
			apt = a
			break
	check(apt != "", "found a resident's flat (%s)" % apt)
	if apt == "":
		return
	var before: Dictionary = WorldState.resident_for(apt).duplicate()
	WorldState.residents.clear()                       # as if never listened at: decided at the door
	WorldState.set_door_state(apt, WorldState.DoorState.OPEN)
	check(WorldState.resident_for(apt).get("temper", "") == before.get("temper", "?"),
		"the lock gives: the same resident is still there (%s)" % str(WorldState.resident_for(apt).get("temper", "none")))
	var open_apt := ""
	for a in _apts():
		if WorldState.get_door_state(a) == WorldState.DoorState.OPEN and WorldState._apartment_floor(a) < 30 and a != apt:
			open_apt = a
			break
	check(open_apt != "" and WorldState.resident_for(open_apt).is_empty(), "an unlocked flat never has one (%s)" % open_apt)
	# Listening at their door: a voice, not a count.
	WorldState.residents.clear()
	WorldState.door_states.clear()
	WorldState.floor_states_seeded.clear()
	var rep: Dictionary = WorldState.get_listen_report_for_apartment(apt)
	var want: String = str(WorldState.resident_lines()["listen"][before["temper"]])
	check(rep.get("line", "") == want and int(rep.get("count", -1)) == 0, "listening at the door: '%s'" % rep.get("line", ""))
	# A save carries them.
	check(JSON.stringify(WorldState.residents) != "{}", "kept in the save block (residents)")


func _test_dialogue_file() -> void:
	print("[the dialogue file holds a line for every moment the residents use]")
	var lines := WorldState.resident_lines()
	var need := {
		"scared": ["enter", "enter_key", "enter_again", "leave_demand", "too_close", "cornered", "scavenge_beg", "item_taken", "lash_out", "calm", "hurt", "death"],
		"hostile": ["enter", "enter_key", "enter_again", "leave_demand", "too_close", "threaten", "scavenge_warn", "attack", "item_taken", "calm", "hurt", "death"],
		"trader": ["enter", "enter_key", "enter_again", "leave_demand", "too_close", "trade_offer", "trade_reminder", "trade_done", "trade_declined", "trade_refused", "turned_hostile", "no_trade", "calm", "hurt", "death"],
	}
	var missing := []
	for t in need:
		for m in need[t]:
			var pool = lines.get(t, {}).get(m, [])
			if not (pool is Array) or pool.is_empty():
				missing.append(t + "." + m)
	check(missing.is_empty(), "every moment has lines (missing: %s)" % str(missing))
	check(lines.get("listen", {}).size() == 3, "a listen line per temper")
	var bad := []
	var scripts = lines.get("scripts", {}).get("scared", {}).get("1", {})
	for id in scripts:
		var l = scripts[id]
		if not (l is Array) or l.size() != 3 or l.any(func(x): return str(x).strip_edges() == ""):
			bad.append(id)
	check(scripts.size() == 11 and bad.is_empty(), "run 1 scared scripts: 11, three lines each (bad: %s)" % str(bad))


# --- live flats ---------------------------------------------------------------------------------

func _resident_flat() -> String:
	WorldState.residents.clear()
	WorldState.floor_states_seeded.clear()
	WorldState.door_states.clear()
	for a in _apts():
		if WorldState.resident_eligible(a) and not WorldState.resident_for(a).is_empty():
			return a
	return ""


func _open_flat(apt: String) -> Node:
	WorldState.set_door_state(apt, WorldState.DoorState.OPEN)
	WorldState.current_apartment_id = apt
	WorldState.current_floor = WorldState._apartment_floor(apt)
	WorldState.spawn_source = ""
	WorldState.saved_player_x = 0.0
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	return room


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _close(room: Node) -> void:
	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_hostile() -> void:
	print("[a HOSTILE resident: squares up, warns once, then attacks; it can be fought and killed]")
	WorldState.new_game()
	WorldState.current_run = 1
	WorldState.dev_residents = 3
	var apt := _resident_flat()
	check(apt != "", "a hostile resident's flat (%s)" % apt)
	if apt == "":
		return
	var room := _open_flat(apt)
	await _frames(3)
	var npc = room.get("resident")
	check(npc != null and is_instance_valid(npc) and npc.temper == "hostile", "they're home")
	if npc == null:
		await _close(room)
		return
	var zs := 0
	for z in get_tree().get_nodes_in_group("zombie"):
		if room.is_ancestor_of(z):
			zs += 1
	check(zs == 0, "no dead in with them (%d)" % zs)
	check(npc.is_in_group("resident_target") and not npc.is_in_group("zombie"), "a combat target, never a 'zombie'")
	check(npc.collision_layer == 0 and npc.collision_mask == 0, "no collision: it can never block the player")
	var p = get_tree().get_first_node_in_group("player")
	check(absf(npc.position.y - NPC.FEET_Y) < 0.5 and absf(npc.position.y - (p.position.y + 33.0)) < 1.5,
		"feet on the flat's walking line, level with the player's (%.0f vs %.0f)" % [npc.position.y, p.position.y + 33.0])
	var home: float = float(npc.rec.get("home_x", npc.global_position.x))
	var far_side: float = -1.0 if npc.global_position.x > 600.0 else 1.0
	p.global_position.x = npc.global_position.x + far_side * 300.0
	await _frames(40)
	check(npc.last_moment == "enter", "it shouts as you come in ('%s')" % npc.last_line)
	await _frames(100)
	check(absf(npc.global_position.x - home) <= NPC.ZONE_HALF + 0.5, "with you across the flat it holds its own ground: it does not cross the flat to you (%.0f from home %.0f)" % [npc.global_position.x, home])
	p.global_position.x = npc.global_position.x - far_side * 170.0         # you come into its part of the flat (further in, toward its home)
	var d0: float = absf(p.global_position.x - npc.global_position.x)
	await _frames(150)
	var d1: float = absf(p.global_position.x - npc.global_position.x)
	check(d1 < d0 - 60.0 and d1 < NPC.STANDOFF + 50.0, "it comes at you and squares up (%.0f → %.0f)" % [d0, d1])
	# Searching: one warning, then it goes for you.
	get_tree().call_group("resident_npc", "on_scavenge", "start", apt)
	check(npc.last_moment == "scavenge_warn" and not npc.violent, "first search: a warning ('%s')" % npc.last_line)
	get_tree().call_group("resident_npc", "on_scavenge", "start", apt)
	check(npc.violent and npc.last_moment == "attack", "search again: it attacks ('%s')" % npc.last_line)
	check(bool(WorldState.resident_for(apt).get("violent", false)), "...and stays angry (saved)")
	WorldState.god_mode = false
	var hp_before: int = p.health_state
	await _frames(200)
	check(p.health_state > hp_before, "it lands hits (health stage %d → %d)" % [hp_before, p.health_state])
	# Fight back with what's in your hand.
	p.health_state = 0
	WorldState.player_health = 0
	p.is_dying = false
	WorldState.god_mode = true
	WorldState.inventory.clear()
	WorldState.add_to_inventory("002")
	var inst = WorldState.get_instance_at(0)
	p.global_position.x = npc.global_position.x - 20.0
	p.get_node("AnimatedSprite2D").flip_h = false
	var hp0: int = npc.current_hp
	p.is_attacking = false
	p._do_melee_attack(inst, 0)
	check(npc.current_hp < hp0, "a swing lands on them (hp %d → %d)" % [hp0, npc.current_hp])
	check(p.push_target() == npc, "a shove picks them too")
	var drops_before := WorldState.world_drops.size()
	npc.receive_damage(99, "test")
	check(npc.is_dead and not npc.is_in_group("resident_target"), "they can die")
	check(npc.last_moment == "death", "...with a last word ('%s')" % npc.last_line)
	var expect_drops: int = (1 if npc.weapon != "" else 0) + npc.rec.get("goods", []).size()
	check(WorldState.world_drops.size() - drops_before == expect_drops,
		"...dropping their weapon + pockets (%d of %d)" % [WorldState.world_drops.size() - drops_before, expect_drops])
	await _close(room)
	room = _open_flat(apt)
	await _frames(3)
	npc = room.get("resident")
	check(npc != null and npc.is_dead and not npc.is_in_group("resident_target"), "come back: they still lie there")
	await _close(room)
	WorldState.god_mode = false


func _test_placement_in_short_flats() -> void:
	# Found by the gate meeting a two-room flat (a resident stood at x 992, beyond the 762 right wall): the first placement said "module 2"
	# for every flat. Over every flat of a game, both door sides and the ends of the seeded spot, it stands inside the flat — in the far room.
	print("[a resident is first laid INSIDE its flat, in the room furthest from the door - two rooms or three]")
	# A game where all five columns are balcony columns (1 in 32) has no two-room flat at all - deal until one has both sizes.
	var spans := {}
	for attempt in 40:
		WorldState.new_game()
		spans = {}
		for a in _apts():
			spans[WorldState.apartment_span(a)] = true
		if spans.has(2) and spans.has(3):
			break
	var seen := {2: 0, 3: 0}
	var bad := 0
	var worst := ""
	for apt in _apts():
		var span: int = WorldState.apartment_span(apt)
		for side in ["left", "right"]:
			for s in [0.0, 0.5, 1.0]:
				var x: float = NPC.spawn_x(apt, {"spot": s}, side)
				var lo: float = MG.LEFT_WALL_X + (span - 1) * float(MG.WIDTH) if side == "left" else float(MG.LEFT_WALL_X)
				var hi: float = WorldState.flat_x_hi(apt) if side == "left" else float(MG.LEFT_WALL_X + MG.WIDTH)
				seen[span] = int(seen.get(span, 0)) + 1
				if x < lo or x > hi:
					bad += 1
					worst = "%s %s spot %.1f -> x %.0f (want %.0f..%.0f)" % [apt, side, s, x, lo, hi]
	check(int(seen[2]) > 0 and int(seen[3]) > 0, "(setup) this game has both two-room and three-room flats (%d / %d placements)" % [seen[2], seen[3]])
	check(bad == 0, "every placement is inside the far room of its flat (%d outside; last: %s)" % [bad, worst])
	var recorded: float = NPC.spawn_x("2502", {"x": 400.0, "spot": 0.9}, "left")
	check(recorded == 400.0, "a recorded x is kept as it was (%.0f)" % recorded)


func _test_scared() -> void:
	print("[a SCARED resident: runs from you, cowers, begs (run 2 — the line pools; run 1 is scripted)]")
	WorldState.new_game()
	WorldState.current_run = 2
	WorldState.dev_residents = 2
	var apt := _resident_flat()
	if apt == "":
		check(false, "a scared resident's flat")
		return
	var room := _open_flat(apt)
	await _frames(3)
	var npc = room.get("resident")
	check(npc != null and npc.temper == "scared", "a scared one's home")
	if npc == null:
		await _close(room)
		return
	var p = get_tree().get_first_node_in_group("player")
	var bounds: Vector2 = npc._leash()
	check(bounds.y - bounds.x <= 2.0 * NPC.ZONE_HALF + 0.5 and bounds.x <= npc.global_position.x and npc.global_position.x <= bounds.y, "it lives in a zone round its home, not the whole flat (%.0f..%.0f, home %.0f)" % [bounds.x, bounds.y, npc.global_position.x])
	# Stand between them and the middle of the room; they bolt for the far wall.
	var away := 1.0 if npc.global_position.x > (bounds.x + bounds.y) * 0.5 else -1.0
	p.global_position.x = npc.global_position.x - away * 70.0
	var d0: float = absf(p.global_position.x - npc.global_position.x)
	await _frames(90)
	var d1: float = absf(p.global_position.x - npc.global_position.x)
	check(d1 > d0 + 30.0 or npc.state == "cower", "it runs from you (%.0f → %.0f, %s)" % [d0, d1, npc.state])
	# Corner it.
	var wall: float = bounds.y if away > 0.0 else bounds.x
	npc.global_position.x = wall
	p.global_position.x = wall - away * 30.0
	await _frames(20)
	check(npc.state == "cower" and npc.last_moment == "cornered", "backed into a corner it cowers ('%s')" % npc.last_line)
	check(String(npc.animated_sprite.animation) in ["Down", "Cower"], "…down on the floor with the arms over the head - not the Hurt pose held for as long as it is cornered (%s)" % npc.animated_sprite.animation)
	# chase it up and down the flat: it never leaves its zone
	var lo := 1.0e9
	var hi := -1.0e9
	for k in 10:
		p.global_position.x = bounds.x - 30.0 + float(k % 2) * (bounds.y - bounds.x + 60.0)
		for f in 25:
			await get_tree().physics_frame
			lo = minf(lo, npc.global_position.x)
			hi = maxf(hi, npc.global_position.x)
	check(lo >= bounds.x - 0.5 and hi <= bounds.y + 0.5, "chased from end to end it stays in its zone (%.0f..%.0f of %.0f..%.0f)" % [lo, hi, bounds.x, bounds.y])
	p.global_position.x = wall - away * 30.0
	npc.global_position.x = wall
	# Through the real loot panel: opening a search, then taking what's in it.
	var lui = room.find_child("LootUI", true, false)
	lui.open("025", "test_anchor", apt)
	check(npc.last_moment == "scavenge_beg", "search: it begs ('%s')" % npc.last_line)
	WorldState.inventory.clear()
	lui.is_revealing = false
	lui.has_item = true
	lui._take()
	check(npc.last_moment == "item_taken", "take something: '%s'" % npc.last_line)
	# Cornered long enough, it snaps (lash) or makes a break for it past you (dash).
	WorldState.god_mode = true
	var broke := false
	for k in int(NPC.CORNER_TIME * 60.0) + 90:
		await get_tree().physics_frame
		if npc.violent or npc.state == "dash":
			broke = true
			break
	check(broke, "cornered too long: it snaps at you or bolts past you (%s, lash %s)" % [npc.state, str(npc.rec.get("lash"))])
	WorldState.god_mode = false
	await _close(room)


func _test_trader() -> void:
	print("[a TRADER: offers a swap when you search, takes it, or turns on you when robbed]")
	WorldState.new_game()
	WorldState.current_run = 1
	WorldState.dev_residents = 4
	var apt := _resident_flat()
	if apt == "":
		check(false, "a trader's flat")
		return
	var rec: Dictionary = WorldState.resident_for(apt)
	check(not rec.get("goods", []).is_empty(), "a trader has goods (%s)" % str(rec.get("goods", [])))
	var room := _open_flat(apt)
	await _frames(3)
	var npc = room.get("resident")
	if npc == null:
		check(false, "the trader's home")
		await _close(room)
		return
	var p = get_tree().get_first_node_in_group("player")
	p.global_position.x = npc.global_position.x - 100.0
	WorldState.inventory.clear()
	WorldState.add_to_inventory("025")              # junk: nothing they want
	get_tree().call_group("resident_npc", "on_scavenge", "start", apt)
	check(npc.offer.is_empty() and npc.last_moment == "leave_demand", "going through their things: told off ('%s')" % npc.last_line)
	WorldState.add_to_inventory("013")              # a cricket bat (never one of a resident's goods)
	get_tree().call_group("resident_npc", "on_scavenge", "start", apt)
	await _frames(3)
	check(npc.offer.is_empty() and not npc._offer_row.visible, "a search never puts a trade up by itself, whatever is in the pack")
	npc._enter_t = 0.0                              # (the line as you came in is over)
	npc.talk()
	check(not npc.offer.is_empty() and npc.last_moment == "trade_offer", "spoken to: an offer ('%s')" % npc.last_line)
	var give_id: String = str(npc.offer.get("give", {}).get("id", ""))
	check(npc.last_line.find(ItemData.get_item(give_id).get("name", "?")) >= 0 or npc.last_line.find("{") < 0,
		"...naming the goods, no raw placeholders left")
	check(npc._offer_row.visible, "[Trade] / [No] show in the bubble")
	await get_tree().process_frame
	var r: Rect2 = npc._bubble.get_global_rect()
	check(HUD.pointer_over_widget(r.get_center()), "a click on the bubble isn't a swing or a walk (HUD widget)")
	var aided0: int = int(WorldState.run_chronicle[WorldState.current_run - 1].get("npcs_aided", 0)) if WorldState.run_chronicle.size() >= WorldState.current_run else 0
	var ok: bool = npc.accept_trade()
	var have_give := false
	var have_bat := false
	for inst in WorldState.inventory:
		if inst.item_id == give_id:
			have_give = true
		if inst.item_id == "013":
			have_bat = true
	check(ok and have_give and not have_bat, "the swap: their %s for your bat" % give_id)
	check(bool(WorldState.resident_for(apt).get("traded", false)) and npc.last_moment == "trade_done", "...done, and remembered")
	var aided1: int = int(WorldState.run_chronicle[WorldState.current_run - 1].get("npcs_aided", 0))
	check(aided1 == aided0 + 1, "a trade counts as an NPC aided (%d → %d)" % [aided0, aided1])
	WorldState.add_to_inventory("014")              # something else they'd take
	var again: bool = npc.make_offer() and npc.accept_trade()
	check(again and int(WorldState.run_chronicle[WorldState.current_run - 1].get("npcs_aided", 0)) == aided1,
		"...once per resident (a second swap: %s, aided %d)" % [str(again), int(WorldState.run_chronicle[WorldState.current_run - 1].get("npcs_aided", 0))])
	# A stack of bandages gives up ONE unit in a trade (owner round 48h: medical items stack) - a medical item the trader doesn't already hold
	var med_id := ""
	var held_ids: Array = []
	for g in npc.rec.get("goods", []):
		held_ids.append(str(g.get("id", "")))
	for cand in ["006", "007", "010", "011"]:
		if not (cand in held_ids):
			med_id = cand
			break
	WorldState.inventory.clear()
	for i in range(3):
		WorldState.add_to_inventory(med_id)
	var gave_stack: bool = npc.make_offer() and npc.accept_trade()
	var left_of: int = 0
	var given_in: bool = false
	for inst in WorldState.inventory:
		if inst.item_id == med_id:
			left_of += inst.count
		else:
			given_in = true                                 # (the pack held only the stack, so anything else is the trader's goods)
	check(gave_stack and left_of == 2 and given_in, "a stack of three %s gives up ONE in a trade (two left, and the goods came in) (made %s, left %d)" % [med_id, str(gave_stack), left_of])
	await _close(room)
	# Robbed after an offer: this one turns.
	WorldState.new_game()
	WorldState.dev_residents = 4
	apt = _resident_flat()
	WorldState.resident_for(apt)["turn"] = true
	room = _open_flat(apt)
	await _frames(3)
	npc = room.get("resident")
	WorldState.inventory.clear()
	WorldState.add_to_inventory("013")
	get_tree().call_group("resident_npc", "on_scavenge", "start", apt)
	npc._enter_t = 0.0                              # (the line as you came in is over)
	npc.talk()
	check(not npc.offer.is_empty(), "(an offer is on the table)")
	get_tree().call_group("resident_npc", "on_scavenge", "take", apt)
	check(npc.violent and npc.last_moment == "turned_hostile", "rob them after an offer: they turn on you ('%s')" % npc.last_line)
	await _close(room)
	# A trader who turned you down ("nothing I want — hands off") is robbed just the same.
	WorldState.new_game()
	WorldState.dev_residents = 4
	apt = _resident_flat()
	WorldState.resident_for(apt)["turn"] = false
	room = _open_flat(apt)
	await _frames(3)
	npc = room.get("resident")
	WorldState.inventory.clear()
	get_tree().call_group("resident_npc", "on_scavenge", "start", apt)
	check(npc.last_moment == "leave_demand", "empty pack: told off ('%s')" % npc.last_line)
	get_tree().call_group("resident_npc", "on_scavenge", "take", apt)
	check(not npc.violent and npc.last_moment == "trade_refused", "...take it anyway: they protest ('%s')" % npc.last_line)
	await _close(room)


func _test_revenant() -> void:
	print("[kill a resident: next run they're back as a crawler or spitter, 20% faster and tougher]")
	WorldState.new_game()
	WorldState.current_run = 1
	WorldState.dev_residents = 3
	var apt := _resident_flat()
	if apt == "":
		check(false, "a resident's flat")
		return
	var room := _open_flat(apt)
	await _frames(3)
	var npc = room.get("resident")
	# Where they fall: well inside the flat and well away from both arrival points (a spitter kites off a player within 110 px). A two-room flat is only 480 px wide
	# (a random game deals one about one flat in eight), so x 640 — inside a three-room flat — is outside its right wall: the test must read the flat's span.
	var fell_x: float = 640.0 if WorldState.apartment_span(apt) >= 3 else 353.0
	npc.global_position.x = fell_x
	npc.receive_damage(99, "test")
	check(WorldState.revenants.has(apt), "the flat remembers who died in it")
	check(WorldState.revenant_for(apt).is_empty(), "...not back the same run")
	await _close(room)
	room = _open_flat(apt)
	await _frames(3)
	check(get_tree().get_nodes_in_group("revenant").is_empty(), "(re-entering that run: just their body)")
	await _close(room)
	# The time skip (the real one).
	WorldState.dev_residents = 0
	WorldState.advance_run()
	check(WorldState.current_run == 2 and not WorldState.revenant_for(apt).is_empty(), "next run: they're back")
	check(WorldState.resident_for(apt).is_empty(), "...and nobody new moves in")
	# Even if their door stayed LOCKED (you came in by the balcony) and every locked flat is forced full.
	var door_was: int = WorldState.get_door_state(apt)
	WorldState.door_states[apt] = WorldState.DoorState.SHUT_LOCKED
	WorldState.dev_residents = 1
	check(WorldState.resident_for(apt).is_empty(), "...not even behind a door that stayed locked")
	WorldState.dev_residents = 0
	WorldState.residents.erase(WorldState._resident_key(apt))
	WorldState.door_states[apt] = door_was
	var kind: String = str(WorldState.revenant_for(apt).get("type", ""))
	check(kind in ["crawler", "spitter"], "as a crawler or a spitter (%s)" % kind)
	var rep: Dictionary = WorldState.get_listen_report_for_apartment(apt)
	var base_count: int = WorldState.get_apartment_zombie_count(apt)
	check(int(rep.get("count", -1)) == base_count + 1, "listening counts them (%d vs %d + 1)" % [int(rep.get("count", -1)), base_count])
	room = _open_flat(apt)
	await _frames(3)
	var revs := get_tree().get_nodes_in_group("revenant")
	check(revs.size() == 1, "one waiting in the flat (%d)" % revs.size())
	if revs.size() != 1:
		await _close(room)
		return
	var z = revs[0]
	check(z.is_in_group(kind), "the right kind (%s)" % kind)
	check(absf(z.global_position.x - fell_x) < 40.0, "where they fell (%.0f, flat of %d rooms)" % [z.global_position.x, WorldState.apartment_span(apt)])
	# Against a plain one of its kind, same spot + floor (same seeded health).
	var plain = room.BREACH_SCENES[kind].instantiate()
	plain.global_position = Vector2(640.0, 321.0)
	plain.hp_floor = WorldState._apartment_floor(apt)
	room.add_child(plain)
	# (A crawler's SPEED is rewritten every tick while it WALKS - its hump, scripts/enemy_zombie_crawler.gd `_hump`, 0.25-1.75 x the speed it humps FROM - so a revenant crawler that has set off the moment its flat opened (it heard the player
	# come in: mind "investigate") read 11.5 here on some seeds, a failure that was never about the 20 %. Compare the speed it humps from: `_hump_base` once it has latched one, else SPEED. Seed 13 failed the same on the tree before
	# round 53b. The check still fails for a revenant with no boost: its base would be 26, not 31.2.)
	var z_base: float = z.SPEED
	if z.get("_hump_base") != null and float(z.get("_hump_base")) > 0.0:
		z_base = float(z.get("_hump_base"))
	check(is_equal_approx(z_base, plain.SPEED * 1.2), "20%% faster (%.1f vs %.1f)" % [z_base, plain.SPEED])
	# (HP is seeded from the body's POSITION, so the revenant and a plain one placed elsewhere roll different variance: comparing them failed on some seeds. The rule is tested on ONE body, before and after.)
	var hp0: int = plain.max_hp
	plain.make_revenant()
	check(plain.max_hp == int(ceil(hp0 * 1.2)) and plain.max_hp > hp0, "20%% more health, rounded up (%d from %d)" % [plain.max_hp, hp0])
	check(z.is_in_group("revenant") and z.max_hp >= 1, "the one in the flat is a revenant with health (%d)" % z.max_hp)
	plain.free()
	z._die()
	await _close(room)
	room = _open_flat(apt)
	await _frames(3)
	check(get_tree().get_nodes_in_group("revenant").is_empty(), "killed: gone for the rest of the run")
	await _close(room)
	WorldState.advance_run()
	check(WorldState.current_run == 3 and WorldState.revenant_for(apt).is_empty(), "...and for good (run 3)")
	# A resident killed on the last run has no run to come back in.
	WorldState.new_game()
	WorldState.current_run = 3
	WorldState.note_resident_killed("1501", 500.0)
	check(not WorldState.revenants.has("1501"), "killed on the last run: nothing to come back to")


func _test_scripts() -> void:
	print("[run 1 SCARED residents speak the owner's scripts: walk in / first search / second search]")
	WorldState.new_game()
	WorldState.current_run = 1
	WorldState.dev_residents = 2
	WorldState.residents.clear()
	WorldState.floor_states_seeded.clear()
	WorldState.door_states.clear()
	# One per resident, no repeats while unused ones remain.
	var ids := []
	for a in _apts():
		if ids.size() >= 11:
			break
		if WorldState.resident_eligible(a):
			var r: Dictionary = WorldState.resident_for(a)
			if not r.is_empty():
				ids.append(str(r.get("script", "")))
	var uniq := {}
	for i in ids:
		uniq[i] = true
	check(ids.size() == 11 and uniq.size() == 11 and not uniq.has(""), "11 scared residents, 11 different scripts (%s)" % str(ids))
	check(WorldState.resident_for(_resident_flat_any()).get("script", "") != "" , "(every run-1 scared resident has one)")
	var apt := _resident_flat()
	if apt == "":
		check(false, "a scripted resident's flat")
		return
	var rec: Dictionary = WorldState.resident_for(apt)
	var want: Array = WorldState.resident_script_lines(rec)
	check(want.size() == 3, "script %s has its three lines" % rec.get("script", "?"))
	var room := _open_flat(apt)
	await _frames(3)
	var npc = room.get("resident")
	var p = get_tree().get_first_node_in_group("player")
	p.global_position.x = npc.global_position.x + (-220.0 if npc.global_position.x > 600.0 else 220.0)
	await _frames(40)
	var name_now: String = WorldState.character_display_name(WorldState.current_character())
	check(npc.last_line == str(want[0]).replace("{player}", name_now), "walk in: line 1 ('%s')" % npc.last_line)
	check(npc.last_line.find("{") < 0, "...no raw placeholders")
	get_tree().call_group("resident_npc", "on_scavenge", "start", apt)
	check(npc.last_line == str(want[1]), "first search: line 2 ('%s')" % npc.last_line)
	get_tree().call_group("resident_npc", "on_scavenge", "take", apt)
	check(npc.last_line == str(want[1]), "taking says nothing new ('%s')" % npc.last_line)
	get_tree().call_group("resident_npc", "on_scavenge", "start", apt)
	check(npc.last_line == str(want[2]), "second search: line 3 ('%s')" % npc.last_line)
	get_tree().call_group("resident_npc", "on_scavenge", "start", apt)
	check(npc.last_line == str(want[2]), "a third search: nothing more to say")
	check(npc.say("leave_demand") == "" and npc.say("cornered") == "" and npc.say("scavenge_beg") == "",
		"no lines from the pools beyond the script")
	check(npc.say("hurt") != "", "...but it still cries out when hurt")
	# {player} fills with the current character's name.
	check(npc._fill("Oh {player}, it's you.") == "Oh %s, it's you." % name_now, "{player} = %s" % name_now)
	await _close(room)
	# Coming back: no fresh greeting, and the script carries on where it left off.
	room = _open_flat(apt)
	await _frames(40)
	npc = room.get("resident")
	check(npc.last_line == "", "back again: no second greeting ('%s')" % npc.last_line)
	check(int(WorldState.resident_for(apt).get("searches", 0)) == 3, "...and it remembers how far you went (searches %d)" % int(WorldState.resident_for(apt).get("searches", 0)))
	await _close(room)
	WorldState.dev_residents = 0


func _resident_flat_any() -> String:
	for k in WorldState.residents:
		var r = WorldState.residents[k]
		if r is Dictionary and not r.get("none", false):
			return str(k).split(":")[0]
	return ""
