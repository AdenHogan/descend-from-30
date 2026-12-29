class_name QuestBaby
extends RefCounted

# QUEST 003 "THE BABYSITTER" (docs/QUEST_LIST.md, docs/QUESTS.md): a baby crying in a flat, and nobody else in it. Take them, or leave them.
#
#   TAKEN    the baby is on your front (scripts/baby_bundle.gd) and your stamina bar is half its size, until, some floors down (nobody says how many: up to ten), the parent comes to you. They take
#            the baby, see to your wounds and you have your breath back. From the next run on, the baby's floor is theirs: nothing walks it, no door on it is locked, and they patrol it, gun in hand
#            and the baby on them, with what they have found set out in the flat.
#   LEFT     the parent stops you some floors down: they must get back up to their child. (The baby can still be fetched, all that run.) From the next run on somebody is in that flat, out of their
#            mind, alone, and comes at whoever walks in. They never leave it. What they fight with is the best-made thing in the building.
#
# The baby is never hurt: they are not a thing the game can hit, and if whoever carries them dies or gets out, the parent found them (settle). The parent cannot be MISSED: walk or ride past their
# floor and they are on a lower one (`record_for`).
#
# Stages (data/quests.json): offer -> carry -> home -> safe, or offer -> left -> told -> gone -> over. `home` and `told` are the run it happens in; `safe`, `gone` and `over` are the later ones.

const MOD := {"max_stamina": {"mult": 0.5}}                 # WorldState._stat_mods_sources
const MEET := Vector2i(3, 10)                               # how many floors under the flat the parent is
const PATROL := Vector2(330.0, 1010.0)
const CRAZED_HP := 8
const WEAPON := "014"                                       # the parent's bat, before and after
const GUN := "004"
const FOUND := [["006", 0], ["010", 0], ["016", 4], ["037", 12]]      # what they set out on their safe floor, each run: [item, how many]
const FOUND_FROM := 44.0
const FOUND_STEP := 24.0
const CRIES := [preload("res://assets/audio/baby/cry_0.wav"), preload("res://assets/audio/baby/cry_1.wav"), preload("res://assets/audio/baby/cry_2.wav")]
const CRIES_DOOR := [preload("res://assets/audio/baby/cry_door_0.wav"), preload("res://assets/audio/baby/cry_door_1.wav"), preload("res://assets/audio/baby/cry_door_2.wav")]


static func qid() -> String:
	for q in Quests.ids():
		if str(Quests.def(q).get("kind", "")) == "baby":
			return q
	return ""


static func stage() -> String:
	var q := qid()
	return Quests.stage(q) if q != "" and WorldState.survivor_rule else ""


static func _go(st: String) -> void:
	Quests.state_of(qid())["stage"] = st


## The site as it was picked ({} = not picked yet). Never picks one: the door seeding asks this while a site is being picked.
static func _pinned() -> Dictionary:
	if not WorldState.survivor_rule:
		return {}
	var st = WorldState.quests.get(qid(), {})
	return st.get("site", {}) if st is Dictionary else {}


## An OPEN flat in the band, clear of the fires; on a floor with no other quest and no door broken in, while there is such a floor (about one building in twenty shares, one in 150 has a broken door).
static func pick_site(cands: Array) -> Dictionary:
	var used := _other_floors(true)
	for rule in [[true, true], [false, true], [false, false]]:            # [no other quest on it, nothing broken into]
		for clearance in Quests.FIRE_CLEARANCE_STEPS:
			for f in cands:
				if f in WorldState.MERCHANT_FLOORS or (rule[0] and f in used) or Quests._fire_near(f, int(clearance)):
					continue
				WorldState.seed_floor_door_states(f)
				var flats: Array = range(1, 6).map(func(c): return "%d%02d" % [f, c])
				if rule[1] and flats.any(func(a): return WorldState.get_door_state(a) == WorldState.DoorState.BREACHED):
					continue
				for a in flats:
					if WorldState.get_door_state(a) == WorldState.DoorState.OPEN:
						return {"floor": f, "apt": a}
	return {}


## (The lift's own pick steps round every other quest's floor, this one's included, so it is not asked while THIS one is being picked.)
static func _other_floors(picking: bool) -> Array:
	var out: Array = []
	for q in Quests.ids():
		if q != qid() and not (picking and str(Quests.def(q).get("kind", "")) in ["lift", "walk"]):
			out.append(int(Quests.site(q).get("floor", -1)))
	return out


# --- the pram ------------------------------------------------------------------------------------

## Is the baby still lying there?
static func in_pram() -> bool:
	return stage() in ["offer", "left", "told"]


static func carrying() -> bool:
	return stage() == "carry"


static func pram_line() -> String:
	return str(Quests.def(qid()).get("pram", {}).get("line", ""))


static func pram_prompt() -> String:
	return str(Quests.def(qid()).get("pram", {}).get("prompt", "Look"))


static func pram_choices() -> Array:
	return Quests.def(qid()).get("pram", {}).get("choices", []).map(func(l): return {"label": str(l), "enabled": true, "hint": ""})


static func take() -> void:
	if not in_pram():
		return
	Quests.state_of(qid())["started"] = true
	_go("carry")
	WorldState.stamina = minf(WorldState.stamina, WorldState.get_max_stamina())
	HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
	Quests._banner("OBJECTIVE UPDATED", qid())


static func leave() -> void:
	if stage() == "offer":
		Quests.state_of(qid())["started"] = true
		_go("left")


## One cry at `at`; `muffled` = through the door. Returns how long it is.
static func cry(parent: Node, at: Vector2, muffled: bool) -> float:
	var i := randi() % CRIES.size()
	var s: AudioStream = CRIES_DOOR[i] if muffled else CRIES[i]
	Sfx.at(parent, s, at, -3.0 if muffled else -5.0, randf_range(0.98, 1.03), 1300.0)
	return s.get_length()


# --- the parent ----------------------------------------------------------------------------------

## They saw the baby and walked off without an answer: that is an answer, once they are as far down as the parent.
static func _walked_off(floor_num: int) -> void:
	if stage() == "offer" and Quests.started(qid()) and floor_num <= meet_floor():
		_go("left")


static func meet_floor() -> int:
	var st := Quests.state_of(qid())
	if int(st.get("meet", 0)) > 0:
		return int(st["meet"])
	var home := int(Quests.site(qid()).get("floor", 0))
	if home <= 0:
		return -1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + "babymeet" + str(WorldState.current_run))
	rng.randi()
	var cands: Array = []
	for f in range(maxi(home - MEET.y, 2), home - MEET.x + 1):
		cands.insert(rng.randi_range(0, cands.size()), f)
	for f in cands:
		if _meets_well(f):
			st["meet"] = f
			return f
	st["meet"] = maxi(home - MEET.x, 1)
	return int(st["meet"])


static func _meets_well(f: int) -> bool:
	return SurvivorPlan.floor_ok(f) and WorldState.fire_intensity(f) <= 0 and not (f in WorldState.MERCHANT_FLOORS) and not (f in _other_floors(false)) and not WorldState.haven_floor(f)


## Who of this quest stands in this corridor ({} = nobody). Asked when a floor is built: if the player has got below the parent without meeting them (the lift, a rope, a run for it), they are here instead.
static func record_for(floor_num: int) -> Dictionary:
	var q := qid()
	if safe_floor(floor_num):
		return Quests.npc_record(q, "giver", -1.0, (PATROL.x + PATROL.y) * 0.5, {"look": look(), "weapon": GUN, "ammo": 6, "patrol": true, "baby": true})
	_walked_off(floor_num)
	if not (stage() in ["carry", "left", "told", "home"]):
		return {}
	var meet := meet_floor()
	var here := WorldState.current_floor
	if stage() in ["carry", "left"] and floor_num < meet and here < meet and here <= floor_num + 1 and (_meets_well(floor_num) or floor_num <= 3):
		Quests.state_of(q)["meet"] = floor_num
		meet = floor_num
	if floor_num != meet:
		return {}
	var post := 560.0 + float(posmod(hash(str(WorldState.master_seed) + "babypost"), 250))
	return Quests.npc_record(q, "giver", -1.0, post, {"look": look(), "weapon": WEAPON})


## The same person every time they are seen.
static func look() -> int:
	var pool: Array = NeighbourRig.pool()
	return int(pool[posmod(hash(str(WorldState.master_seed) + "babyparent"), pool.size())])


## They do not wait to be spoken to: you have their baby, or they have to ask.
static func steps_up(quest: String) -> bool:
	return quest != "" and quest == qid() and stage() in ["carry", "left"]


## The player and the parent are speaking (Quests.talk, before the line is chosen).
static func on_talk(who: Node) -> void:
	if str(who.get("quest_id")) != qid():
		return
	match stage():
		"carry":
			_go("home")
			Quests.state_of(qid())["outcome"] = "returned"
			who.rec["baby"] = true
			WorldState.update_survivor(who.key, {"baby": true})
			who.take_baby()
			_thank(who)
			Quests._apply(qid(), "complete", who)
		"left":
			_go("told")
			Quests._banner("OBJECTIVE UPDATED", qid())
		"home", "safe":
			_thank(who)
			Quests._apply(qid(), "complete", who)            # (they were handed over by a character who never saw it: nothing happens the second time)


## Your wounds seen to, and your breath back: once a run.
static func _thank(who: Node) -> void:
	if int(who.rec.get("tended_run", 0)) == WorldState.current_run:
		return
	who.rec["tended_run"] = WorldState.current_run
	WorldState.update_survivor(who.key, {"tended_run": WorldState.current_run})
	WorldState.stamina = WorldState.get_max_stamina()
	HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
	var p = who._player()
	if p != null and p.has_method("heal") and WorldState.player_health > 0 and p.heal(5):
		HUD.show_feedback("They patch you up.")


# --- the later runs ------------------------------------------------------------------------------

## The hours passed (Quests.settle_time_skip).
static func settle() -> void:
	var st := Quests.state_of(qid())
	match stage():
		"carry", "home":                                     # (carried to a death, or out of the building: the parent found them)
			st["outcome"] = "returned"
			_go("safe")
		"left", "told":
			st["outcome"] = "left"
			_go("gone")
		"offer":
			if bool(st["started"]):
				st["outcome"] = "left"
				_go("gone")
	if stage() == "safe":
		var f := int(_pinned().get("floor", 0))
		WorldState.seed_floor_door_states(f)
		for c in range(1, 6):
			var apt := "%d%02d" % [f, c]
			if WorldState.get_door_state(apt) != WorldState.DoorState.OPEN:
				WorldState._note_door_was(apt, WorldState.DoorState.OPEN)      # (what is behind it is still worth what its door was)
				WorldState.door_states[apt] = WorldState.DoorState.OPEN


## The floor the parent keeps (WorldState.haven_floor / haven_flat: nothing walks it, on the stairs or behind a door).
static func safe_floor(floor_num: int) -> bool:
	return floor_num > 0 and int(_pinned().get("floor", -1)) == floor_num and stage() == "safe"


## Nothing breaks a door in on the baby's floor (WorldState._may_breach).
static func keeps_whole(floor_num: int) -> bool:
	return int(_pinned().get("floor", -1)) == floor_num


# --- the flat ------------------------------------------------------------------------------------

static func populate(room: Node, apt: String, entrance_side: String, base_x: float) -> void:
	var q := qid()
	if stage() == "offer" and not Quests.started(q):
		Quests.state_of(q)["started"] = true
		Quests._banner("NEW QUEST", q)
	preload("res://scripts/baby_pram.gd").add_to(room, base_x, room.ROOM_FEET_Y - 3.0)
	if safe_floor(int(_pinned().get("floor", 0))):
		var flag := "laid:r%d" % WorldState.current_run
		if not Quests.flag(q, flag):
			Quests.set_flag(q, flag)
			var toward := -1.0 if entrance_side == "left" else 1.0
			for i in FOUND.size():
				var extra := {"scene": room._own_scene_path(), "apartment_id": apt}
				if int(FOUND[i][1]) > 0:
					extra["amount"] = int(FOUND[i][1])
				WorldState.add_world_drop(str(FOUND[i][0]), Vector2(base_x + toward * (FOUND_FROM + FOUND_STEP * i), room.ROOM_FEET_Y - 8.0), WorldState.current_floor, extra)
		return
	var key := WorldState._resident_key(apt)
	if stage() == "gone" and WorldState.residents.get(key, {}).get("quest", "") != q:
		WorldState.residents[key] = {"temper": "hostile", "weapon": WEAPON, "look": look(), "hp": CRAZED_HP, "dead": false, "x": -1.0, "spot": 0.5, "goods": [], "violent": true, "quest": q}
	if WorldState.residents.get(key, {}).get("quest", "") == q:
		room.resident = room.RESIDENT_NPC.spawn(room, apt, WorldState.residents[key], entrance_side)


## The parent is dead (resident_npc._die): what they had is made to last.
static func on_parent_killed(who: Node2D) -> void:
	_go("over")
	WorldState.add_run_trace("Killed somebody who was looking for their child.")
	WorldState.drop_item_from(who, WEAPON, {"instance": WorldState.instance_to_dict(their_weapon())})


static func their_weapon() -> ItemInstance:
	var inst := ItemInstance.new()
	inst.setup(WEAPON)
	inst.level = WeaponUpgrades.LEGENDARY_LEVEL - 1
	inst.perks = ["R_melee", "H_reinforced"]
	inst.current_durability = inst.get_max_durability()
	return inst


## What the door gives away.
static func listen() -> Dictionary:
	var d := Quests.def(qid())
	if in_pram():
		return {"people": 1, "dead": 0, "line": str(d.get("listen", ""))}
	if stage() == "gone":
		return {"people": 1, "dead": 0, "line": str(d.get("listen_gone", ""))}
	return {"people": 0, "dead": 0, "line": ""}


## building_floors, once the floor is live: the crying, through the door.
static func call_out(floor_node: Node, floor_num: int) -> void:
	if not WorldState.survivor_rule or qid() == "" or int(Quests.site(qid()).get("floor", -1)) != floor_num or not in_pram():
		return
	var c := Crying.new()
	c.name = "BabyCrying"
	c.door_x = float(WorldState.APARTMENT_X[int(str(Quests.site(qid())["apt"]).right(2))])
	floor_node.add_child(c)


class Crying extends Node:
	var door_x := 0.0
	var count := 0
	var _t := 1.2

	func _process(delta: float) -> void:
		_t -= delta
		if _t > 0.0:
			return
		if not QuestBaby.in_pram():
			queue_free()
			return
		count += 1
		_t = QuestBaby.cry(get_parent(), Vector2(door_x, 380.0), true) + randf_range(2.5, 6.0)
