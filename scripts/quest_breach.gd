class_name QuestBreach
extends RefCounted

# QUEST 006 "INTO THE BREACH" (docs/QUEST_LIST.md, docs/QUESTS.md): you hear screams from a breached flat. Inside, the things are not watching you: they are making their slow way to the far end, where a
# neighbour is cornered. Put them down in time and the neighbour lives (and teaches you to listen: `Quests.UPGRADES.Q_ears`), and whatever led them drops the flat's key. Too slow and they die.
#
# It stands on two things that already exist: the quest framework (site, states, talk, journal: scripts/quests.gd) and the RESCUE clock (scripts/survivor.gd `_tick_rescue` / `_tick_peril`: it only runs while
# one of them is ON the neighbour). This file is what is the quest's own: which flat, when it happens, the pack that walks away from you, the screams out in the corridor.
#
# WHEN. The screams begin in the run in which somebody first comes to the floor (nobody is punished for a floor they never reached). From then it is THAT run's event: walk away, or die, and the next
# character finds a body. `survivors["q:<qid>:<npc>"]` holds the one person for all three runs.

const FOES := {1: 3, 2: 4, 3: 4}                       # by run; the last is the Deep that leads them
const STEPS := [200.0, 265.0, 330.0, 395.0]            # how far from the neighbour each starts (the leader has the last: it is the one nearest the door, and you)
const HOLD := 34.0                                     # seconds of one of them being ON the neighbour (SurvivorPlan.RESCUE_HOLD for an ordinary rescue: three of them and no leader)
const SCREAM_MAN := preload("res://assets/audio/story/scream_man.wav")
const SCREAM_WOMAN := preload("res://assets/audio/story/scream_woman.wav")
const FIRST_SCREAM := 1.4
const SCREAM_GAP := Vector2(5.0, 9.0)


static func npc_key(qid: String) -> String:
	return "q:%s:%s" % [qid, str(Quests.def(qid).get("giver", "neighbour"))]


## The breach quest whose flat this is ("" = none).
static func quest_of(apt: String) -> String:
	if not WorldState.survivor_rule or apt == "":
		return ""
	for qid in Quests.ids():
		if str(Quests.def(qid).get("kind", "")) == "breach" and str(Quests.site(qid).get("apt", "")) == apt:
			return qid
	return ""


## The flat, among this floor's: one that is breached already, else (`make`) one this quest breaks open. Never on a gun cabinet's floor (its breach rooms are dealt to the cabinets), never a two-room flat.
static func pick_flat(floor_num: int, make: bool) -> String:
	if floor_num > WorldState.BREACH_TOP_FLOOR or not WorldState.gun_cabinets_on_floor(floor_num).is_empty():
		return ""
	WorldState.seed_floor_door_states(floor_num)
	for col in range(1, 6):
		var apt := "%d%02d" % [floor_num, col]
		if WorldState.get_door_state(apt) == WorldState.DoorState.BREACHED:
			return apt
	if not make:
		return ""
	for col in range(1, 6):
		var apt := "%d%02d" % [floor_num, col]
		if WorldState.get_door_state(apt) != WorldState.DoorState.OPEN and WorldState._may_breach(apt) and bool(WorldState.residents.get("%s:%d" % [apt, WorldState.current_run], {}).get("none", true)):
			WorldState.door_states[apt] = WorldState.DoorState.BREACHED
			return apt
	return ""


## The neighbour ({} until the screams have begun).
static func record(qid: String) -> Dictionary:
	return WorldState.survivors.get(npc_key(qid), {})


## "waiting" (nobody has come to the floor yet) | "open" (it is happening NOW) | "saved" | "lost".
static func status(qid: String) -> String:
	var rec := record(qid)
	if rec.is_empty():
		return "waiting"
	return "lost" if bool(rec.get("dead", false)) else SurvivorPlan.rescue_status(rec)


## Somebody has come to the floor (or into the flat, by the balcony): it begins, this run. The banner is the first scream's.
static func begin(qid: String) -> Dictionary:
	var rec := record(qid)
	if not rec.is_empty():
		return rec
	var run := clampi(WorldState.current_run, 1, 3)
	var pool: Array = NeighbourRig.pool()
	var look: int = pool[posmod(hash(str(WorldState.master_seed) + "breachlook" + qid), pool.size())]
	rec = Quests.npc_record(qid, str(Quests.def(qid)["giver"]), -1.0, -1.0, {"key": npc_key(qid), "look": look,
		"rescue": "pending", "appears": run, "peril": HOLD, "foes": FOES[run]})
	WorldState.survivors.erase(Quests._npc_key(qid, str(Quests.def(qid)["giver"])))       # (one person for all three runs, not one a run)
	WorldState.survivors[npc_key(qid)] = rec
	return rec


## The player knows about it: the journal entry and the banner, once.
static func heard(qid: String) -> void:
	if status(qid) != "open" or Quests.started(qid):
		return
	Quests.state_of(qid)["started"] = true
	Quests._banner("NEW QUEST", qid)


## Survivor._rescued: every one of them is down and the neighbour is alive.
static func on_rescued(rec: Dictionary) -> void:
	var qid := str(rec.get("quest", ""))
	if str(Quests.def(qid).get("kind", "")) != "breach":
		return
	Quests.state_of(qid)["started"] = true
	Quests.state_of(qid)["stage"] = "saved"
	Quests.state_of(qid)["outcome"] = "saved"
	Quests._banner("OBJECTIVE UPDATED", qid)


## The hours passed. What was happening is over: the ones who were not reached are dead.
static func settle(qid: String) -> void:
	var rec := record(qid)
	if rec.is_empty() or str(rec.get("rescue", "")) == "saved" or bool(rec.get("dead", false)):
		return
	rec["dead"] = true
	rec["hp"] = 0
	rec["rescue"] = "lost"
	Quests.state_of(qid)["stage"] = str(Quests.def(qid).get("on_giver_died", "lost"))


# --- the flat ------------------------------------------------------------------------------------

## Does this quest decide who is in this breached flat today? (A lost neighbour's flat is an ordinary breach again, with a body in it.)
static func holds(apt: String) -> bool:
	var qid := quest_of(apt)
	return qid != "" and status(qid) in ["waiting", "open", "saved"]


## Lays the neighbour, and the pack while it is on. `frozen`: a pan's backdrop (nothing moves in it; seen from the balcony above, it has begun). Returns the survivors.
static func populate(room: Node, apt: String, entrance_side: String, frozen: bool) -> Array:
	var qid := quest_of(apt)
	if qid == "":
		return []
	var first := status(qid) == "waiting"
	var rec := begin(qid)
	var from_left := entrance_side == "left"
	var x: float = float(rec.get("x", -1.0))
	if x < 0.0:
		var share := 0.9 if from_left else 0.1              # the very end of the flat, as far from the door as it goes
		var k: float = float(room.MODULE_WIDTH) / 320.0
		x = float(room.LEFT_WALL_X) + (float(room._span - 1) if from_left else 0.0) * float(room.MODULE_WIDTH) + (70.0 + 180.0 * share) * k
		rec["x"] = x
		rec["post"] = x
	if status(qid) == "open":
		_lay_pack(room, apt, rec, x, -1.0 if from_left else 1.0, frozen)
		if frozen and first:                                # (from the balcony above: it comes up through the open window)
			Sfx.at(room, scream_of(rec), Vector2(x, 0.0), -8.0, 1.0, 1600.0)
		heard(qid)
	return [Survivor.spawn(room, rec, room.ROOM_FEET_Y, x, frozen)]


## Their own scream: a woman's or a man's, by the voice they speak with.
static func scream_of(rec: Dictionary) -> AudioStream:
	return SCREAM_WOMAN if str(Babble.who(int(rec.get("look", 1)))[0]).begins_with("w") else SCREAM_MAN


static func _lay_pack(room: Node, apt: String, rec: Dictionary, x: float, toward: float, frozen: bool) -> void:
	var n := int(rec.get("foes", 3))
	for i in n:
		var skey := SurvivorPlan.rescue_dead_key(rec, i)
		if WorldState.killed_zombies.has(skey) or WorldState.followed_away.has(skey):
			continue
		var leads: bool = i == n - 1
		var z = room.BREACH_SCENES["big" if leads else "standard"].instantiate()
		z.position = Vector2(clampf(x + toward * float(STEPS[i + STEPS.size() - n if leads else i]), 170.0, room._right_x() - 63.0), room.ROOM_BIG_ORIGIN_Y if leads else room.ROOM_STD_ORIGIN_Y)
		z.spawn_key = skey
		z.hp_floor = WorldState._apartment_floor(apt)
		z.add_to_group("rescue_dead")
		z.add_to_group(EnemyMind.INTENT)          # (they creep, and notice the player less: EnemyMind.CREEP / INTENT_SIGHT)
		if frozen:
			z.add_to_group("pan_scenery")
		if leads:
			z.drops_key = true
			z.key_target_apartment = WorldState.breach_key_target(apt)
		room.add_child(z)
		var at: Vector2 = z.position
		if WorldState.apply_saved_zombie(z) and frozen:       # (remembered in the flat's OWN coordinates; a backdrop's room sits a floor down)
			var mem: Dictionary = WorldState.zombie_positions[skey]
			z.position = Vector2(float(mem.get("x", at.x)), float(mem.get("y", at.y)))
		if frozen:
			z.animated_sprite.flip_h = x < z.position.x
			z.set_physics_process(false)
		else:
			EnemyMind._begin_investigate(z, x)


## What the door gives away: {dead, line} ({} = this quest has nothing to say about this flat).
static func listen(apt: String) -> Dictionary:
	var qid := quest_of(apt)
	if qid == "":
		return {}
	match status(qid):
		"waiting", "open":
			var rec := record(qid)
			var n: int = SurvivorPlan.rescue_remaining(rec) if not rec.is_empty() else int(FOES[clampi(WorldState.current_run, 1, 3)])
			return {"dead": n, "big": rec.is_empty() or not WorldState.killed_zombies.has(SurvivorPlan.rescue_dead_key(rec, int(rec["foes"]) - 1)), "line": str(Quests.def(qid).get("listen", ""))}
		"saved":
			return {"dead": 0, "big": false, "line": str(Quests.def(qid).get("listen_after", ""))}
	return {}


# --- the corridor --------------------------------------------------------------------------------

## building_floors, once the floor is live: if it is happening on this floor, the screams come through the broken door.
static func call_out(floor_node: Node, floor_num: int) -> void:
	if not WorldState.survivor_rule or not SurvivorPlan.floor_ok(floor_num):
		return
	for qid in Quests.ids():
		if str(Quests.def(qid).get("kind", "")) != "breach" or int(Quests.site(qid).get("floor", -1)) != floor_num:
			continue
		var apt := str(Quests.site(qid)["apt"])
		if WorldState.apartment_fire_stage(floor_num, int(apt.right(2))) in [WorldState.FIRE_CHARRED, WorldState.FIRE_BLAZE]:
			continue
		if status(qid) in ["waiting", "open"]:
			begin(qid)
			var c := Screams.new()
			c.name = "BreachScreams"
			c.qid = qid
			c.door_x = float(WorldState.APARTMENT_X[int(apt.right(2))])
			floor_node.add_child(c)


class Screams extends Node:
	var qid := ""
	var door_x := 0.0
	var count := 0
	var at: Node2D = null                       # the broken door: where the voice comes from
	var _t := FIRST_SCREAM

	func _process(delta: float) -> void:
		_t -= delta
		if _t > 0.0:
			return
		if QuestBreach.status(qid) != "open":
			queue_free()
			return
		_t = randf_range(SCREAM_GAP.x, SCREAM_GAP.y)
		count += 1
		if count % 2 == 1:                          # a scream, then words you cannot make out, then a scream
			Sfx.at(get_parent(), QuestBreach.scream_of(QuestBreach.record(qid)), Vector2(door_x, 380.0), -4.0, randf_range(0.95, 1.05), 1600.0)
		else:
			if at == null:
				at = Node2D.new()
				get_parent().add_child(at)
				at.global_position = Vector2(door_x, 380.0)
			var calls: Array = Survivor.lines().get("all", {}).get("rescue_call", ["Help! Please!"])
			Babble.say(at, int(QuestBreach.record(qid).get("look", 1)), str(calls[count % calls.size()]), "shout", -6.0)
		QuestBreach.heard(qid)
