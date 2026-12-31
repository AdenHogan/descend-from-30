class_name QuestLift
extends RefCounted

# QUEST 004, "POWER THE LIFT" (docs/QUESTS.md; kind "lift" in data/quests.json, whose words are placeholders the owner rewrites).
#
# A maintenance worker stands by the lift with its wiring open (scripts/lift_panel.gd). The shopkeeper took the fuses. Bring him three and the lift
# runs for you once: TEN floors down, without touching the staff-room fuse box's own charge. What he is given goes on a ledger that outlives the character.
#
#   THE LEASH    from the first word you have with him in a run until he is paid. LEASH floors off he is on his own: a warning at exactly that many, and one more loses him for good.
#   LOST         coming back finds him dead with the things standing round him (that run). The fuses he had been given lie by him, and his panel still takes fuses: the ordinary five-floor ride.
#   LATER RUNS   he stays at his post. A ride nobody took waits for whoever comes next; one that was taken costs the next character a single fuse.
#   THE ODDS     while he waits for them, fuses are a little likelier within LEASH floors of him (`fuse_boost`, `maintenance_extra`). That alone left three findable in one building out of six,
#                every flat searched (measured, round 68), so HIDDEN more lie in walk-in flats nobody has been in, dealt as you first speak to him in a run (`_hide_fuses`, `lay`).

const RIDE_FLOORS := 10
const LEASH := 3
const FUSE_BOOST := 2.0                 # the Fuse's weight in a room's pool, inside the leash
const MAINT_EXTRA := 0.10               # ...and on top of a staff room's own share
const HIDDEN := 5
const POST_X := 1071.0                  # at the open panel, between the lift's frame (1061) and the stairwell's post (1125)
const CROWD := [-58.0, -96.0, -142.0]   # the things round his body: on the lift's side, never on the stairs
const FUSE := "020"
const RIDE := "ride"                    # flag: a ride is owed
const PANEL_KEEP := Rect2(1058, 312, 72, 107)     # the wall and floor nothing is dressed over (world)


static func qid() -> String:
	for q in Quests.ids():
		if str(Quests.def(q).get("kind", "")) == "lift":
			return q
	return ""


## The floor he is on (-1 = nowhere: the building holds nobody, or no floor suits).
static func floor_of() -> int:
	var q := qid()
	if q == "" or not WorldState.survivor_rule:
		return -1
	return int(Quests.site(q).get("floor", -1))


static func is_lost() -> bool:
	var q := qid()
	return q != "" and Quests.stage(q) == str(Quests.def(q).get("on_giver_died", ""))


## His floor: in the band, off the merchant's floors and the fires; and, while any such floor is left, one with no other quest on it and whose ride does not end beside a fire.
static func pick_site(cands: Array) -> Dictionary:
	var used: Array = []
	for q in Quests.ids():
		if not (str(Quests.def(q).get("kind", "")) in ["lift", "walk"]):
			used.append(int(Quests.site(q).get("floor", -1)))
	for rule in [[true, true], [true, false], [false, false]]:            # [no other quest on it, the ride's end clear of a fire]: about one building in a hundred has no floor to itself
		for clearance in Quests.FIRE_CLEARANCE_STEPS:
			for f in cands:
				if f in WorldState.MERCHANT_FLOORS or (rule[0] and f in used) or Quests._fire_near(f, int(clearance)):
					continue
				if rule[1] and Quests._fire_near(f - RIDE_FLOORS, 1):
					continue
				return {"floor": f, "post": POST_X, "post_kind": "lift"}
	return {}


# --- the leash -----------------------------------------------------------------------------------

static func _met_flag() -> String:
	return "met:r%d" % WorldState.current_run


static func on_talk(q: String) -> void:
	if q != qid() or Quests.flag(q, _met_flag()):
		return
	Quests.set_flag(q, _met_flag())
	if Quests.stage(q) == str(Quests.def(q).get("start", "")):
		_hide_fuses(q)


static func on_leash() -> bool:
	var q := qid()
	return q != "" and WorldState.survivor_rule and Quests.stage(q) == str(Quests.def(q).get("start", "")) and Quests.flag(q, _met_flag())


## The player has reached a floor, by any way (WorldState.on_floor_arrived).
static func on_floor(floor_num: int) -> void:
	if not on_leash():
		return
	var far := absi(floor_num - floor_of())
	if far > LEASH:
		_lose()
	elif far == LEASH:
		HUD.show_feedback(str(Quests.def(qid()).get("leash_warning", "")), true)


static func _lose() -> void:
	var q := qid()
	Quests.set_flag(q, "lost:r%d" % WorldState.current_run)
	Quests.state_of(q)["stage"] = str(Quests.def(q)["on_giver_died"])
	for i in mini(Quests.ledger_paid(q, "fuses"), 2):                 # (three would have paid him)
		WorldState.add_world_drop(FUSE, Vector2(POST_X - 30.0 - 16.0 * i, 412.0), floor_of(), {"scene": "res://scenes/building_floors.tscn", "apartment_id": ""})
	Quests._banner("QUEST FAILED", q)


## His body, once he is lost: in every run from then on.
static func settle_record(rec: Dictionary) -> Dictionary:
	if is_lost():
		rec["dead"] = true
		rec["hp"] = 0
		rec["x"] = POST_X
	return rec


static func crowd_key(i: int) -> String:
	return "lift:%s:%d" % [qid(), i]


## The things that got him, still standing there (the run he was lost in).
static func spawn_crowd(parent: Node, floor_num: int, origin_y: float, as_scenery: bool) -> Array:
	var out: Array = []
	if floor_of() != floor_num or not is_lost() or not Quests.flag(qid(), "lost:r%d" % WorldState.current_run):
		return out
	for i in CROWD.size():
		var k := crowd_key(i)
		if WorldState.killed_zombies.has(k) or WorldState.followed_away.has(k):
			continue
		var z = preload("res://scenes/enemy_zombie_standard.tscn").instantiate()
		z.position = Vector2(POST_X + float(CROWD[i]), origin_y)
		z.spawn_key = k
		z.hp_floor = floor_num
		if as_scenery:
			z.add_to_group("pan_scenery")
		parent.add_child(z)
		WorldState.apply_saved_zombie(z)
		if as_scenery:
			z.set_physics_process(false)
		out.append(z)
	return out


# --- the fuses that are certainly there ----------------------------------------------------------

## {flat: the search spot its fuse went into ("" until the flat is built)}.
static func hidden() -> Dictionary:
	var st := Quests.state_of(qid())
	if not st.has("hidden"):
		st["hidden"] = {}
	return st["hidden"]


static func _found(apt: String) -> bool:
	var at: String = str(hidden().get(apt, ""))
	return at != "" and WorldState.is_anchor_searched(apt, at)


## Tops the hidden fuses back up to HIDDEN, in flats the player can walk into and has not: a floor each before any floor has two.
static func _hide_fuses(q: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + "liftfuses" + str(WorldState.current_run))
	var by_floor: Array = []
	for f in range(maxi(floor_of() - LEASH, 1), floor_of() + LEASH + 1):
		var able: Array = []
		if not (f in WorldState.MERCHANT_FLOORS) and f <= SurvivorPlan.LAST_FLOOR:
			WorldState.seed_floor_door_states(f)
			for col in range(1, 6):
				var apt := "%d%02d" % [f, col]
				if not hidden().has(apt) and SurvivorWord.flat_ok(apt) and SurvivorPlan.rescue_for_flat(apt).is_empty():
					able.insert(rng.randi_range(0, able.size()), apt)
		if not able.is_empty():
			by_floor.insert(rng.randi_range(0, by_floor.size()), able)
	var want: int = HIDDEN - hidden().keys().filter(func(a): return not _found(a)).size()
	while want > 0 and not by_floor.is_empty():
		for able in by_floor.duplicate():
			if want <= 0:
				break
			hidden()[able.pop_back()] = ""
			want -= 1
			if able.is_empty():
				by_floor.erase(able)


## A flat has been built (`room._after_modules_ready`): the fuse hidden in it goes into one of its search spots, and stays in that one. `nodes` as SurvivorWord.lay has them.
static func lay(apt: String, nodes: Array) -> bool:
	if qid() == "" or not WorldState.survivor_rule or not hidden().has(apt) or Quests.completed(qid()) or _found(apt):
		return false
	var at: String = str(hidden()[apt])
	if at == "" or not nodes.any(func(n): return str(n["anchor"]) == at):
		var free: Array = nodes.filter(func(n): return not n["searched"])
		var empty: Array = free.filter(func(n): return str(WorldState.get_anchor_item(apt, str(n["anchor"]))) == "")
		if not empty.is_empty():
			free = empty                                   # (nothing the flat had is lost for it)
		if free.is_empty():
			return false
		at = str(free[posmod(hash("liftfuse" + apt), free.size())]["anchor"])
		hidden()[apt] = at
	WorldState.clear_anchor_item(apt, at)
	WorldState.set_anchor_item(apt, at, FUSE)
	return true


# --- the ride ------------------------------------------------------------------------------------

## He has the lift running for the player, here, once.
static func ride_ready(floor_num: int) -> bool:
	return floor_of() == floor_num and not is_lost() and Quests.flag(qid(), RIDE)


static func destination(floor_num: int) -> int:
	return maxi(floor_num - RIDE_FLOORS, WorldState.ELEVATOR_MIN_FLOOR)


static func spend_ride() -> void:
	var q := qid()
	Quests.set_flag(q, RIDE, false)
	Quests.state_of(q)["stage"] = "rode"


## Said over the car's speaker: "going" / "there".
static func speaker_line(moment: String) -> String:
	return str(Quests.def(qid()).get("speaker", {}).get(moment, ""))


## A time skip: a ride that was taken has to be earned again, and that is one fuse.
static func settle(q: String) -> void:
	if Quests.stage(q) == "rode":
		Quests.state_of(q)["stage"] = "again"
		Quests.state_of(q)["ledger"]["again"] = 0


## What his panel shows: how many fuses are in it, and whether it is live.
static func panel_state() -> Dictionary:
	if is_lost():
		return {"fuses": WorldState.elevator_fuses_loaded, "live": WorldState.elevator_powered}
	var q := qid()
	if Quests.flag(q, RIDE):
		return {"fuses": 3, "live": true}
	if Quests.stage(q) in ["rode", "again"]:
		return {"fuses": 2, "live": false}                    # (one went in the ride)
	return {"fuses": mini(Quests.ledger_paid(q, "fuses"), 3), "live": false}


# --- the odds ------------------------------------------------------------------------------------

static func _wanted_near(floor_num: int) -> bool:
	var q := qid()
	return q != "" and WorldState.survivor_rule and Quests.started(q) and Quests.stage(q) == str(Quests.def(q).get("start", "")) and absi(floor_num - floor_of()) <= LEASH


static func fuse_boost(floor_num: int) -> float:
	return FUSE_BOOST if _wanted_near(floor_num) else 1.0


static func maintenance_extra(floor_num: int) -> float:
	return MAINT_EXTRA if _wanted_near(floor_num) else 0.0
