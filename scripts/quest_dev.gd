class_name QuestDev
extends RefCounted

# DEV (F1 → Quests, scripts/dev_menu.gd): put any quest on any floor and flat, at any point of its story, and go there (owner 2026-12-28: "enable specific quests in target rooms so I can test").
# A quest put somewhere is begun again from nothing: what was handed over, who died and what it taught the player are all forgotten. A place that could not hold it says why (`why_not`).
# `floors` in data/quests.json is where the building puts a quest by itself; here it may go outside that band.
#
# MOMENTS: `run` 0 = the run you are in; `next` = the state is set in the run before and the hours pass over it, exactly as they do in the game (the quest's own `settle`), so a later run is the real one.
# A new quest needs a row here (dev_menu_test fails without one).

const MOMENTS := {
	"johnny": [
		{"label": "From the start", "stage": "offer"},
		{"label": "Gun handed over, 20 more bullets owed", "stage": "paid", "ledger": {"gun": 10}},
		{"label": "Paid in full, ready to teach", "stage": "pick", "ledger": {"gun": 10, "upgrade": 20}},
	],
	"ethel": [
		{"label": "From the start (run 1)", "stage": "offer", "run": 1},
		{"label": "Run 2: you gave her supplies", "stage": "supplied", "outcome": "supplied", "run": 2, "next": true},
		{"label": "Run 2: you ended it", "stage": "mercy", "outcome": "mercy", "run": 2, "next": true},
		{"label": "Run 3: you ended it", "stage": "mercy", "outcome": "mercy", "run": 3, "next": true},
		{"label": "Run 2: nobody ever came", "stage": "offer", "run": 2, "next": true, "started": false},
	],
	"breach": [
		{"label": "From the start", "stage": "screams"},
		{"label": "Run 2: you saved them", "stage": "saved", "outcome": "saved", "run": 2, "next": true},
		{"label": "Run 2: you were too late", "stage": "screams", "run": 2, "next": true},
	],
	"lift": [
		{"label": "From the start", "stage": "offer"},
		{"label": "Paid, the ride is waiting", "stage": "done", "outcome": "powered", "ledger": {"fuses": 3}, "flags": ["ride"], "done": true},
		{"label": "Run 2: he wants one more fuse", "stage": "rode", "outcome": "powered", "ledger": {"fuses": 3}, "done": true, "run": 2, "next": true},
		{"label": "You went too far, he is dead", "stage": "lost", "lost": true},
	],
	"baby": [
		{"label": "From the start", "stage": "offer"},
		{"label": "Carrying the baby", "stage": "carry"},
		{"label": "You left the baby", "stage": "left"},
		{"label": "Run 2: you took them (safe floor)", "stage": "home", "outcome": "returned", "done": true, "run": 2, "next": true},
		{"label": "Run 2: you left them (hostile parent)", "stage": "told", "outcome": "left", "run": 2, "next": true},
	],
	"walk": [
		{"label": "From the start", "stage": "offer"},
		{"label": "Walking with you", "stage": "walking"},
		{"label": "Run 2: still waiting where you left them", "stage": "waiting", "run": 2, "next": true},
		{"label": "Run 2: you got them home (their flat)", "stage": "settled", "outcome": "home", "done": true, "run": 2, "next": true},
	],
}
const STAIRS := 0                               # a corridor quest's "flat" when it is posted by the stairs
const BABY_LOWEST := 5                          # the parent needs a floor below it to be on


static func kind(qid: String) -> String:
	return str(Quests.def(qid).get("kind", ""))


static func in_a_flat(qid: String) -> bool:
	return kind(qid) in ["flat", "breach", "baby"]


static func run_of(m: Dictionary) -> int:
	return int(m.get("run", 0)) if int(m.get("run", 0)) > 0 else WorldState.current_run


## "floor 23, flat 2304" for a quest that has a place already ("" = the building has not been asked yet).
static func where(qid: String) -> String:
	var s: Dictionary = WorldState.quests.get(qid, {}).get("site", {})
	if s.is_empty():
		return ""
	return ("flat %s" % s["apt"]) if s.has("apt") and in_a_flat(qid) else ("floor %d" % int(s["floor"]))


## The places on a floor this quest may be asked for: [[col, label]].
static func places(qid: String, floor_num: int) -> Array:
	if kind(qid) == "lift":
		return [[STAIRS, "At the lift"]]
	var out: Array = [] if in_a_flat(qid) else [[STAIRS, "By the stairs down"]]
	for col in range(1, 6):
		out.append([col, ("Flat %d%02d" if in_a_flat(qid) else "Outside flat %d%02d") % [floor_num, col]])
	return out


## Why this place cannot hold this quest at this moment ("" = it can).
static func why_not(qid: String, floor_num: int, col: int, m: Dictionary) -> String:
	if floor_num < SurvivorPlan.FIRST_FLOOR or floor_num > SurvivorPlan.LAST_FLOOR:
		return "nobody lives on this floor"
	if floor_num in WorldState.MERCHANT_FLOORS:
		return "the shopkeeper's floor"
	WorldState.seed_floor_door_states(floor_num)            # (dealt in the run we are really in, before it is looked at in another)
	var was := WorldState.current_run
	WorldState.current_run = run_of(m)
	var burning := WorldState.fire_intensity(floor_num) >= (WorldState.FIRE_BLAZE if in_a_flat(qid) else WorldState.FIRE_LIGHT) or (in_a_flat(qid) and WorldState.apartment_fire_stage(floor_num, col) >= 0)
	WorldState.current_run = was
	if burning:
		return "on fire in run %d" % run_of(m)
	if kind(qid) == "lift" and QuestLift.destination(floor_num) > floor_num - QuestLift.RIDE_FLOORS:
		return "no ten floors below it"
	if kind(qid) == "baby" and floor_num < BABY_LOWEST:
		return "no floor below for the parent"
	if kind(qid) == "walk" and _site(qid, floor_num, col).get("apt", "") == "":
		return "no flat for them 4 to 6 floors below"
	if not in_a_flat(qid):
		return ""
	var apt := "%d%02d" % [floor_num, col]
	for other in Quests.ids():
		if other != qid and str(Quests.site(other).get("apt", "")) == apt:
			return "%s is in it" % Quests.def(other).get("title", other)
	if WorldState.has_gun_cabinet(apt):
		return "it has a gun cabinet"
	if kind(qid) == "breach":
		if floor_num > WorldState.BREACH_TOP_FLOOR:
			return "nothing is broken into above %d" % WorldState.BREACH_TOP_FLOOR
		if WorldState.apartment_span(apt) < 3:
			return "only two rooms"
	return ""


## Put it there, begun again, at this moment. False (and nothing changed) if the place cannot hold it.
static func place(qid: String, floor_num: int, col: int, m: Dictionary) -> bool:
	if why_not(qid, floor_num, col, m) != "":
		return false
	WorldState.survivor_rule = true                         # (the quests' people live under it: only a real New Game turns it on)
	_forget(qid)
	var run := run_of(m)
	WorldState.current_run = maxi(run - 1, 1) if bool(m.get("next", false)) else run
	var st := Quests.state_of(qid)
	st["site"] = _site(qid, floor_num, col)
	if in_a_flat(qid):
		_ready_flat(st["site"]["apt"], WorldState.DoorState.BREACHED if kind(qid) == "breach" else WorldState.DoorState.OPEN)
	st["stage"] = str(m["stage"])
	st["outcome"] = str(m.get("outcome", ""))
	st["done"] = bool(m.get("done", false))
	st["started"] = bool(m.get("started", str(m["stage"]) != str(Quests.def(qid).get("start", ""))))
	st["ledger"] = m.get("ledger", {}).duplicate()
	for f in m.get("flags", []):
		Quests.set_flag(qid, f)
	if bool(m.get("lost", false)):
		Quests.set_flag(qid, "lost:r%d" % WorldState.current_run)
	if bool(m.get("next", false)):
		_hours_pass(qid)
	WorldState.current_run = run
	WorldState.fire_cells.clear()
	WorldState.stamina = minf(WorldState.stamina, WorldState.get_max_stamina())
	return true


static func _site(qid: String, floor_num: int, col: int) -> Dictionary:
	if kind(qid) == "lift":
		return {"floor": floor_num, "post": QuestLift.POST_X, "post_kind": "lift"}
	if in_a_flat(qid):
		return {"floor": floor_num, "apt": "%d%02d" % [floor_num, col]}
	if kind(qid) == "walk":
		var post: float = float(Quests.POSTS[WorldState.stair_down_side(floor_num)]) if col == STAIRS else float(WorldState.APARTMENT_X[col]) + SurvivorPlan.DOOR_POST_OFFSET
		return QuestWalk.home_for(floor_num, 1, post, "stairs" if col == STAIRS else "door")
	if col == STAIRS:
		return {"floor": floor_num, "post": float(Quests.POSTS[WorldState.stair_down_side(floor_num)]), "post_kind": "stairs"}
	return {"floor": floor_num, "post": float(WorldState.APARTMENT_X[col]) + SurvivorPlan.DOOR_POST_OFFSET, "post_kind": "door"}


## The run ends with the quest like this: its own settling, and nobody else's.
static func _hours_pass(qid: String) -> void:
	match kind(qid):
		"breach":
			var rec := QuestBreach.begin(qid)
			if Quests.stage(qid) == "saved":
				rec.merge({"rescue": "saved", "aided": true, "saved_run": WorldState.current_run}, true)
				SurvivorPlan.register_haven(rec, "rescue")
			QuestBreach.settle(qid)
		"lift":
			QuestLift.settle(qid)
		"walk":
			QuestWalk.st()["home_run"] = WorldState.current_run
			QuestWalk.settle()
		"baby":
			QuestBaby.settle()


## Everything the playthrough remembers of this quest.
static func _forget(qid: String) -> void:
	WorldState.quests.erase(qid)
	for id in Quests.UPGRADES:
		if ("upgrade:%s\"" % id) in JSON.stringify(Quests.def(qid)):
			WorldState.quest_upgrades.erase(id)
	var marks := ["q:%s:" % qid, "rescue:q:%s:" % qid, "lift:%s:" % qid]
	for d in [WorldState.survivors, WorldState.killed_zombies, WorldState.zombie_positions, WorldState.followed_away]:
		for k in d.keys():
			if marks.any(func(mark): return str(k).begins_with(mark)):
				d.erase(k)
	for k in WorldState.residents.keys():
		if str(WorldState.residents[k].get("quest", "")) == qid:
			WorldState.residents.erase(k)


## Whoever the building had put in this flat is not in it, and its door is as the quest needs it. (What lies in it, searched or not, stays.)
static func _ready_flat(apt: String, door: int) -> void:
	WorldState.havens.erase(apt)
	WorldState.revenants.erase(apt)
	WorldState.barricade_progress.erase(apt)
	for k in WorldState.residents.keys():
		if str(k).begins_with(apt + ":"):
			WorldState.residents.erase(k)
	for k in WorldState.survivors.keys():
		if str(WorldState.survivors[k].get("apt", "")) == apt or str(k).begins_with(apt + ":"):
			WorldState.survivors.erase(k)
	WorldState._note_door_was(apt, door)
	WorldState.door_states[apt] = door


## Where to stand in the corridor: at the flat's door, or a few steps short of whoever is posted there.
static func stand_x(qid: String) -> float:
	var s: Dictionary = Quests.site(qid)
	if in_a_flat(qid) or (kind(qid) == "walk" and QuestWalk.is_home()):
		return float(WorldState.APARTMENT_X[int(str(s["apt"]).right(2))])
	var post := float(s["post"])
	return post + (-130.0 if post > 640.0 else 130.0)


## Said on arriving.
static func note(qid: String) -> String:
	var t := "DEV: %s, %s, run %d" % [Quests.def(qid).get("title", qid), where(qid), WorldState.current_run]
	if kind(qid) == "baby" and Quests.stage(qid) in ["offer", "carry", "left"]:
		t += ". The parent is on floor %d" % QuestBaby.meet_floor()
	return t


## Go to it, by the warp's own way of arriving.
static func go(qid: String, tree: SceneTree) -> void:
	var f := int(Quests.site(qid).get("floor", 0)) if not (kind(qid) == "walk" and QuestWalk.is_home()) else QuestWalk.home_floor()
	if f <= 0:
		return
	WorldState.current_floor = f
	WorldState.spawn_source = "stair"
	WorldState.stair_spawn_side = WorldState.canonical_stair_arrival_side(f)
	WorldState.stair_direction = "down"
	WorldState.on_floor_arrived(f)
	WorldState.saved_player_x = stand_x(qid)
	WorldState.saved_player_y = load("res://scripts/building_floors.gd").PLAYER_PLANE_Y      # (load, not preload: the HUD holds this menu, and that ring stops the creatures compiling)
	WorldState.pending_dev_feedback = note(qid)
	HUD.update_floor_label()
	HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
	tree.change_scene_to_file("res://scenes/building_floors.tscn")
