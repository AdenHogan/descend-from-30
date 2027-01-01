extends Node

# THE FIGHT LAB (round 60, the enemy tuning) - what a fight COSTS, measured with the real bodies, the real player and the real rules, so a number is changed because of a table and not a feeling.
#   godot --headless res://tools/fight_lab.tscn -- --only=stand,groups,kill,bar --floor=24 --trials=6 [--kinds=standard,big] [--json=/tmp/x.json]
# Sections:
#   stand    a player who does NOTHING, 1-5 Servants (one side / both sides) and one, two, three of every other kind (or a mixed crowd: --kinds=standard+flyer): how long from the first blow to Dying, how many blows land at once
#   groups   the same groups against a player who FIGHTS (`person`: swings at what is in reach, shoves when two are on them, steps back when they are out of breath): who wins, how hurt, what it cost
#            (`--weapon=001|003|002|none`: a Knife, a Sword, a Hammer, nothing; `--perks=X_cleave`: what the workbench put on it; `--breath=20`: every fight begins with that much breath instead of a full bar, and the person then goes into the quiet stance and
#            gives ground until there is a swing in them again)
#   kill     one body, one weapon: swings, uses and breath a kill, by weapon and by floor (the arithmetic of the bag: no physics, thousands of kills)
#   bar      how many bodies a FULL bar of breath kills with each weapon, before the player has to stop
# Game time, not wall time: the tick rate and the time scale go up together, so every step is still 1/60 s of game. Runs in the test sandbox (res://tools/ -> WorldState.data_dir()).

const FEET_ORIGIN := {"standard": 370.0, "overgrown": 370.0, "rotten": 370.0}          # (docs/Y_PLANES.md: a Servant's origin; every other kind's is 374)
const ARENA_X := 620.0
const LIMIT := 30.0                     # a fight is over after this many seconds of game
const WEAPONS := {"001": "Knife", "003": "Sword", "002": "Hammer"}

var _only: Array = ["stand", "groups", "kill", "bar"]
var _trials := 6
var _speed := 8
var _floor := 24
var _kinds: Array = []
var _json := ""
var _perks: Array = []                   # workbench perks / mods on it (--perks=X_cleave)
var _weapon := "002"                    # what the person in `groups` holds ("none" = bare hands)
var _breath: float = -1.0                  # what each fight begins with (-1 = a full bar). A bot spends more than half its life at the bottom of the bar: 20 is the fight it mostly has
var _out := {}
var _bf: Node = null
var _rng := RandomNumberGenerator.new()
var _downs: Array = []
var _next_down := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
		elif a.begins_with("--trials="):
			_trials = maxi(1, int(a.trim_prefix("--trials=")))
		elif a.begins_with("--speed="):
			_speed = clampi(int(a.trim_prefix("--speed=")), 1, 16)
		elif a.begins_with("--floor="):
			_floor = clampi(int(a.trim_prefix("--floor=")), 1, 29)
		elif a.begins_with("--kinds="):
			_kinds = Array(a.trim_prefix("--kinds=").split(","))
		elif a.begins_with("--weapon="):
			_weapon = a.trim_prefix("--weapon=")
		elif a.begins_with("--perks="):
			_perks = Array(a.trim_prefix("--perks=").split(","))
		elif a.begins_with("--breath="):
			_breath = float(a.trim_prefix("--breath="))
		elif a.begins_with("--json="):
			_json = a.trim_prefix("--json=")
	await get_tree().process_frame
	_rng.seed = 60
	_fresh()
	if "kill" in _only:
		_kill_table()
	if "bar" in _only:
		_bar_table()
	if "stand" in _only or "groups" in _only:
		await _open_arena()
		Engine.physics_ticks_per_second = 60 * _speed
		Engine.max_physics_steps_per_frame = 64
		Engine.time_scale = float(_speed)
		if "stand" in _only:
			await _stand_table()
		if "groups" in _only:
			await _groups_table()
		_empty_arena()
		await get_tree().process_frame
		_bf.free()
	if _json != "":
		var f := FileAccess.open(_json, FileAccess.WRITE)
		f.store_string(JSON.stringify(_out, "  "))
		f.close()
	print("=== done ===")
	await get_tree().process_frame
	get_tree().quit(0)


func _fresh() -> void:
	for s in range(60, 120):                         # a building whose first character is the Nurse: no trait on a swing or a shove, so these are the plain numbers
		WorldState.dev_seed = s
		WorldState.new_game()
		WorldState.dev_seed = 0
		if WorldState.run_character(1) == "dark_woman":
			break
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.current_run = 1
	WorldState.current_floor = _floor


# ------------------------------------------------------------------------------------------------------------------------------------------- the arena

func _open_arena() -> void:
	for step in [0, 2, -2, 4, -4, 6, -6]:            # a floor with no fire of its own, the same side for its stairs
		var f: int = _floor + step
		if f >= 1 and f <= 29 and WorldState.fire_intensity(f) < 0 and not (f in WorldState.MERCHANT_FLOORS):
			_floor = f
			break
	WorldState.current_floor = _floor
	WorldState.seed_floor_door_states(_floor)
	_bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(_bf)
	await get_tree().physics_frame
	_empty_arena()
	print("(the arena: floor %d, Servants of %d-%d health; every time is GAME seconds)" % [_floor, _hp_range(_floor)[0], _hp_range(_floor)[1]])


func _empty_arena() -> void:
	for group in ["zombie", "survivor", "world_drop", "bulb_glob", "spit"]:
		for z in get_tree().get_nodes_in_group(group):
			if _bf.is_ancestor_of(z):
				z.free()


## The health a Servant can have on this floor (the game's own dice: enemy_zombie_standard._set_hp_from_floor).
func _hp_range(floor_num: int) -> Array:
	var base := int(lerpf(7.0, 1.0, float(floor_num - 1) / 29.0))
	return [clampi(base - 1, 1, 8), clampi(base + 1, 1, 8)]


func _put(kind: String, x: float) -> Node:
	var z: Node = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
	z.position = Vector2(x + _rng.randf_range(-4.0, 4.0), float(FEET_ORIGIN.get(kind, 374.0)))
	_bf.add_child(z)
	z.set("alert_timer", 60.0)                       # it knows where the player is: the lab measures the fight, not the finding
	return z


func _reset_player(p: Node, weapon: String) -> void:
	WorldState.player_health = 0
	WorldState.is_dying = false
	p.is_dying = false
	p.is_dead = false
	p.health_state = 0
	p.is_hit = false
	p.is_attacking = false
	p.is_pushing = false
	p.is_exhausted = false
	p.velocity = Vector2.ZERO
	p.global_position = Vector2(ARENA_X, 386.0)
	WorldState.stamina = WorldState.get_max_stamina() if _breath < 0.0 else _breath
	WorldState.is_scavenge_mode = false
	WorldState.inventory.clear()
	HUD.selected_slot = -1
	if weapon != "":
		WorldState.add_to_inventory(weapon)
		WorldState.inventory[0].perks.append_array(_perks)
		HUD.select_slot(0)


## One fight. `style`: "stand" (does nothing) or "person". `sides`: 1 = all on the right, 2 = every other one on the left.
func _fight(kind: String, n: int, sides: int, style: String, weapon: String) -> Dictionary:
	_empty_arena()
	WorldState.master_seed = _rng.randi()
	var p = _bf.get_node("Player")
	_reset_player(p, weapon)
	await get_tree().physics_frame
	var zs: Array = []
	for i in n:
		var side := 1.0 if (sides == 1 or i % 2 == 0) else -1.0
		var place := i if sides == 1 else int(i / 2.0)
		zs.append(_put(kind.get_slice("+", i % kind.get_slice_count("+")), ARENA_X + side * (78.0 + 26.0 * place)))
	var dt := 1.0 / 60.0
	var t := 0.0
	var first := -1.0
	var blows: Array = []                            # [time, stages]
	var begun := 0
	var was := {}
	var last_h := 0
	var kills := 0
	var spent := 0.0
	var stam: float = WorldState.stamina
	var me := _new_person()
	var uses0: int = WorldState.inventory[0].current_durability if weapon != "" else 0
	while t < LIMIT:
		await get_tree().physics_frame
		t += dt
		if WorldState.stamina < stam:
			spent += stam - WorldState.stamina
		stam = WorldState.stamina
		if int(p.health_state) > last_h:
			if first < 0.0:
				first = t
			blows.append([t, int(p.health_state) - last_h])
			last_h = int(p.health_state)
		var alive := 0
		for z in zs:
			if not is_instance_valid(z) or z.is_dead:
				continue
			alive += 1
			var s := str(z.state)
			if s == "attack" and was.get(z.get_instance_id(), "") != "attack":
				begun += 1
			was[z.get_instance_id()] = s
		kills = n - alive
		if p.is_dying or alive == 0:
			break
		if style == "stand":
			continue
		_person(me, p, zs, weapon, dt)
	_walk(0.0)
	var stacked := 0
	for i in range(1, blows.size()):
		if float(blows[i][0]) - float(blows[i - 1][0]) < 0.25:
			stacked += 1
	var res := {"dying": p.is_dying, "t": t, "first": first, "to_dying": (t - first) if (p.is_dying and first >= 0.0) else -1.0, "blows": blows.size(), "begun": begun, "stacked": stacked,
		"winded_t": me["winded_t"], "stage": int(p.health_state), "kills": kills, "spent": spent, "pushes": me["pushes"], "swings": me["swings"],
		"uses": (uses0 - WorldState.inventory[0].current_durability) if (weapon != "" and not WorldState.inventory.is_empty()) else 0}
	_empty_arena()
	_reset_player(p, "")
	return res



func _new_person() -> Dictionary:
	return {"gate": 0.0, "push_gate": 0.0, "back": 0.0, "winded": false, "winded_t": 0.0, "pushes": 0, "swings": 0}


## One physics frame of somebody who fights what is in reach of them and lets the rest come.
func _person(me: Dictionary, p: Node, zs: Array, weapon: String, dt: float) -> void:
	for k in ["gate", "push_gate", "back"]:
		me[k] -= dt
	# --- somebody who fights: no foresight, a fifth of a second to react
	var near: Node = null
	var on_us := 0
	for z in zs:
		if not is_instance_valid(z) or z.is_dead:
			continue
		var d: float = absf(z.global_position.x - p.global_position.x)
		if d < 60.0:
			on_us += 1
		if near == null or d < absf(near.global_position.x - p.global_position.x):
			near = z
	var dx: float = near.global_position.x - p.global_position.x
	var dir := signf(dx) if absf(dx) > 14.0 else (-1.0 if p.animated_sprite.flip_h else 1.0)
	var can_swing: bool = weapon != "" and not WorldState.inventory.is_empty() and not WorldState.inventory[0].is_depleted \
		and StaminaRules.can_pay(WorldState.stamina, WorldState.swing_cost(p._get_weapon_type(WorldState.inventory[0].get_data())))
	if _breath >= 0.0 and weapon != "" and not WorldState.inventory.is_empty() and not WorldState.inventory[0].is_depleted:
		# (--breath) a swing they cannot pay for: into the quiet stance, where the bottom of the bar comes back, giving ground until there is one swing in them again
		var need: float = WorldState.swing_cost(p._get_weapon_type(WorldState.inventory[0].get_data()))
		if not StaminaRules.can_pay(WorldState.stamina, need):
			me["winded"] = true
		elif WorldState.stamina >= minf(WorldState.get_reserve_line(), need + 3.0):
			me["winded"] = false
		if WorldState.is_scavenge_mode != me["winded"]:
			_walk(0.0)
			if not p.is_switching_mode and not p.is_attacking and not p.is_pushing:
				p.request_mode_toggle()
			return
		if me["winded"]:
			me["winded_t"] += dt
			_walk(-dir)
			return
	if me["back"] > 0.0:
		_walk(-dir)
		return
	if on_us >= 2 and me["push_gate"] <= 0.0 and StaminaRules.can_pay(WorldState.stamina, WorldState.push_cost()) and not p.is_pushing and not p.is_attacking:
		_walk(0.0)
		me["push_gate"] = 1.4
		me["pushes"] += 1
		p._do_push()
		me["back"] = 0.9                               # shove, then make room
		return
	if not can_swing:
		_walk(-dir)                              # nothing left to hit with, or no breath: they walk away from it
		return
	var facing: float = -1.0 if p.animated_sprite.flip_h else 1.0
	if facing != dir:
		_walk(dir)
		return
	var reach: float = float(p.WEAPON_RANGES.get(p._get_weapon_type(WorldState.inventory[0].get_data()), 40.0))
	if absf(dx) - float(p._zombie_body_radius(near)) <= reach * 0.9:
		_walk(0.0)
		if me["gate"] <= 0.0 and not p.is_attacking and not p.is_hit:
			me["gate"] = 0.2
			me["swings"] += 1
			p._do_melee_attack(WorldState.inventory[0], 0)
	else:
		_walk(0.0)                               # let it come


func _walk(d: float) -> void:
	for a in [["move_right", d > 0.0], ["move_left", d < 0.0]]:
		if a[1] and not Input.is_action_pressed(a[0]):
			Input.action_press(a[0])
		elif not a[1] and Input.is_action_pressed(a[0]):
			Input.action_release(a[0])


# ------------------------------------------------------------------------------------------------------------------------------------------- the tables

func _cell(kind: String, n: int, sides: int, style: String, weapon: String) -> Dictionary:
	var rs: Array = []
	for i in _trials:
		rs.append(await _fight(kind, n, sides, style, weapon))
	var down := rs.filter(func(r): return r["dying"])
	return {"n": rs.size(), "down": down.size(), "to_dying": _median(down.map(func(r): return r["to_dying"])), "t": _median(rs.map(func(r): return r["t"])), "first": _median(rs.map(func(r): return r["first"])),
		"blows": _mean(rs.map(func(r): return r["blows"])), "begun": _mean(rs.map(func(r): return r["begun"])), "stacked": _mean(rs.map(func(r): return r["stacked"])), "stage": _mean(rs.map(func(r): return r["stage"])),
		"kills": _mean(rs.map(func(r): return r["kills"])), "spent": _mean(rs.map(func(r): return r["spent"])), "pushes": _mean(rs.map(func(r): return r["pushes"])), "swings": _mean(rs.map(func(r): return r["swings"])),
		"uses": _mean(rs.map(func(r): return r["uses"]))}


func _groups() -> Array:
	var out: Array = []
	for g in [["standard", 1, 1], ["standard", 2, 1], ["standard", 3, 1], ["standard", 4, 1], ["standard", 5, 1], ["standard", 2, 2], ["standard", 3, 2], ["standard", 4, 2], ["rotten", 1, 1], ["rotten", 2, 1], ["rotten", 3, 1], ["crawler_rotten", 1, 1], ["overgrown", 1, 1], ["overgrown", 2, 1], ["overgrown", 3, 1],
			["big", 1, 1], ["big", 2, 1], ["crawler", 1, 1], ["crawler", 2, 1], ["crawler_half", 2, 1], ["crawler_half", 4, 1], ["flyer", 1, 1], ["flyer", 2, 1], ["longarm", 1, 1], ["longarm", 2, 1], ["spitter", 1, 1], ["spitter", 2, 1]]:
		if _kinds.is_empty() or g[0] in _kinds:
			out.append(g)
	for k in _kinds:
		if "+" in k:                                   # a mixed crowd, nearest first: --kinds=standard+flyer,standard+standard+flyer
			out.append([k, k.get_slice_count("+"), 1])
			out.append([k, k.get_slice_count("+"), 2])
	return out


func _stand_table() -> void:
	print("\n[STAND - a player who does nothing. 'to Dying' = seconds from the first blow that lands to the last stage of health (5 stages)]")
	print("  %-22s %8s %9s %9s %9s %9s" % ["", "downed", "first at", "to Dying", "blows", "stacked"])
	_out["stand"] = {}
	for g in _groups():
		var c: Dictionary = await _cell(g[0], g[1], g[2], "stand", "")
		var tag := "%d %s%s" % [g[1], g[0], " (both sides)" if g[2] == 2 else ""]
		print("  %-22s %6d/%d %8.1fs %8s %9.1f %9.1f" % [tag, c["down"], c["n"], c["first"], ("%.1fs" % c["to_dying"]) if c["to_dying"] >= 0.0 else "-", c["blows"], c["stacked"]])
		_out["stand"][tag] = c


func _groups_table() -> void:
	print("\n[GROUPS - a person with %s who swings at what is in reach, shoves when two are on them, backs off when they cannot swing]" % ("nothing to hit with" if _weapon == "none" else "a " + str(ItemData.get_item(_weapon).get("name", _weapon))))
	print("  %-22s %8s %8s %8s %8s %8s %8s %8s %8s" % ["", "downed", "time", "stages", "kills", "breath", "uses", "shoves", "stacked"])
	_out["groups"] = {}
	for g in _groups():
		var c: Dictionary = await _cell(g[0], g[1], g[2], "person", "" if _weapon == "none" else _weapon)
		var tag := "%d %s%s" % [g[1], g[0], " (both sides)" if g[2] == 2 else ""]
		print("  %-22s %6d/%d %7.1fs %8.1f %8.1f %8.0f %8.1f %8.1f %8.1f" % [tag, c["down"], c["n"], c["t"], c["stage"], c["kills"], c["spent"], c["uses"], c["pushes"], c["stacked"]])
		_out["groups"][tag] = c


## The arithmetic of a weapon against a Servant: the damage table, a blade's chance not to finish, the health the floor deals. No physics.
func _kill_table() -> void:
	print("\n[KILL - one weapon against Servants, by floor: swings a kill / breath a kill / kills in the weapon's whole life]")
	print("  %-18s %-24s %-24s %-24s" % ["", "floor 25", "floor 15", "floor 5"])
	_out["kill"] = {}
	for id in _melee_ids():
		var line := "  %-18s" % ItemData.get_item(id).get("name", id)
		for f in [25, 15, 5]:
			var r := _kill_numbers(id, f, 0)
			line += " %-24s" % ("%.1f / %.0f / %.1f" % [r["swings"], r["breath"], r["life"]])
			_out["kill"]["%s@%d" % [id, f]] = r
		print(line)


func _bar_table() -> void:
	print("\n[BAR - Servants a FULL bar of breath kills (100 points, none of it spent on a shove or a run), by floor]")
	print("  %-18s %8s %8s %8s" % ["", "25", "15", "5"])
	for id in _melee_ids():
		var line := "  %-18s" % ItemData.get_item(id).get("name", id)
		for f in [25, 15, 5]:
			line += " %8.1f" % (99.0 / _kill_numbers(id, f, 0)["breath"])
		print(line)


func _melee_ids() -> Array:
	var out: Array = []
	for id in ItemData.items:
		var d: Dictionary = ItemData.get_item(id)
		if d.get("is_weapon", false) and _type_of_weapon(d) in ["knife", "sword", "bat"]:
			out.append(id)
	return out


var _probe: Node = null
func _type_of_weapon(d: Dictionary) -> String:
	if _probe == null:
		_probe = load("res://scripts/player.gd").new()
	return _probe._get_weapon_type(d)


func _kill_numbers(id: String, floor_num: int, bonus: int) -> Dictionary:
	var d: Dictionary = ItemData.get_item(id)
	var ty := _type_of_weapon(d)
	var inst := ItemInstance.new()
	inst.setup(id)
	var z: Node = load("res://scripts/enemy_zombie_standard.gd").new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6060
	var swings := 0
	var kills := 4000
	var hp := _hp_range(floor_num)
	for k in kills:
		var h: int = [hp[0], int((hp[0] + hp[1]) / 2.0), hp[1]][k % 3]
		while true:
			swings += 1
			h -= maxi(1, int(_probe.blow_damage(ty, d)) + bonus)
			if h <= 0:
				if z.get("BLADE_FINISH") != null:
					if ty == "bat" or rng.randf() < float(z.get("BLADE_FINISH")):
						break
				elif ty == "bat" or rng.randf() < 0.6:
					break
				h = 1
	z.free()
	var per := float(swings) / float(kills)
	return {"swings": per, "breath": per * StaminaRules.swing_base(ty), "life": float(inst.get_max_durability()) / per}


func _median(a: Array) -> float:
	if a.is_empty():
		return -1.0
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() >> 1])


func _mean(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for v in a:
		s += float(v)
	return s / a.size()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_probe):          # (a suite reads `_kill_numbers` off a lab that was never in the tree)
		_probe.free()
