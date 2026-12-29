class_name QuestWalk
extends RefCounted

# QUEST 007 "ESCORT TO SAFETY" (docs/QUESTS.md; kind "walk" in data/quests.json, whose words are placeholders the owner rewrites): a neighbour caught on the wrong floor, who walks with you to their own
# flat, four to six floors down.
#
#   WITH YOU    they keep a step or two off you on the side they are on, put you between them and whatever is near, crouch when you crouch, and come through doors, the stairs and the lift behind you
#               (`on_floor`, `arrive`, `enter_flat`). They never open a shut door, clear a barricade or go through a blaze: they come where you have been.
#   STAY / COME you can tell them to wait somewhere, kept low and out of sight, and fetch them later. A run that ends leaves them waiting there for the next character.
#   DANGER      they have nothing to fight with. BREATH seconds of a thing being ON them and they are gone; it comes back when things are quiet. Leave a floor while one is on them and they are left behind.
#   HOME        on their own floor they make for their door by themselves. They see to your wounds and teach you one thing. In later runs the flat is theirs: safe, and with a little put by for you.
#
# State beside the framework's own (WorldState.quests[qid], saved): `at` {floor, apt, x} where they are, `breath`, `held` (one of the things is on them), `way` ("travel" = between floors), `body`.
# Stages: offer -> walking <-> waiting -> home -> settled, or lost.

const DOWN := Vector2i(4, 6)                 # how many floors under them their flat is
const BREATH := 16.0
const BREATH_BACK := 0.5                     # ... a second of it back for each quiet second
const GAP := 44.0                            # how close they keep
const SLACK := 22.0                          # ... and how far you get before they come after you
const NEAR := 250.0                          # one of the things this close: you go between
const ON_THEM := 66.0
const PACE := Vector2(48.0, 245.0)           # slowest and quickest (you run at 300)
const TALK := 32.0                           # walking with you they are always near: [Talk] only when you turn to them
const DARE := 3.0                            # stood at flames for this long with you beyond them, they run through
const FADE := 0.45
const ARRIVE_STAIRS := 0.9                   # how long after you they come out: of a stairwell ...
const ARRIVE_DOOR := 0.6                     # ... a door ...
const ARRIVE_ROUND := 4.0                    # ... and by the stairs, when you went over a balcony
const AT_DOOR := 9.0                         # they stand at their door this long for your answer, then go in
const PUT_BY := [["010", 0], ["016", 3]]     # on the floor of their flat, each later run


static func qid() -> String:
	for q in Quests.ids():
		if str(Quests.def(q).get("kind", "")) == "walk":
			return q
	return ""


static func stage() -> String:
	var q := qid()
	return Quests.stage(q) if q != "" and WorldState.survivor_rule else ""


static func st() -> Dictionary:
	return Quests.state_of(qid())


static func _go(s: String) -> void:
	st()["stage"] = s


## Where they are: {floor, apt ("" = the corridor), x}.
static func at() -> Dictionary:
	if not st().has("at"):
		st()["at"] = {"floor": int(Quests.site(qid()).get("floor", -1)), "apt": "", "x": float(Quests.site(qid()).get("post", 600.0))}
	return st()["at"]


static func _put(floor_num: int, apt: String, x: float) -> void:
	st()["at"] = {"floor": floor_num, "apt": apt, "x": x}


static func home_apt() -> String:
	return str(_pinned().get("apt", ""))


static func home_floor() -> int:
	return int(_pinned().get("to", -1))


static func with_you() -> bool:
	return stage() == "walking"


static func is_home() -> bool:
	return stage() in ["home", "settled"]


## The site as it was picked; never picks one (the door seeding asks while a site is being picked).
static func _pinned() -> Dictionary:
	if not WorldState.survivor_rule:
		return {}
	var s = WorldState.quests.get(qid(), {})
	return s.get("site", {}) if s is Dictionary else {}


# --- where ---------------------------------------------------------------------------------------

## Their floor and their flat: an OPEN door, both clear of the fires; no other quest's floor. (Picked last: it steps round all of them, and none of them asks after it.)
static func pick_site(cands: Array) -> Dictionary:
	var used: Array = []
	var flats: Array = []
	for q in Quests.ids():
		if q != qid():
			used.append(int(Quests.site(q).get("floor", -1)))
			flats.append(str(Quests.site(q).get("apt", "")))
	for rule in [[3, 3, true], [2, 2, true], [1, 1, true], [1, 0, true], [1, 0, false]]:   # [floors clear of a fire: where they stand, where they live; no other quest on their floor]
		var clearance: int = rule[0]
		for f in cands:
			if f in WorldState.MERCHANT_FLOORS or (rule[1] and f in used) or Quests._fire_near(f, clearance):
				continue
			var kind := "stairs" if hash(str(WorldState.master_seed) + "walkpost") % 2 == 0 else "door"
			var post: float = float(Quests.POSTS[WorldState.stair_down_side(f)]) if kind == "stairs" else float(WorldState.APARTMENT_X[3]) + SurvivorPlan.DOOR_POST_OFFSET
			var s := home_for(f, rule[1], post, kind, flats, used if rule[2] else [])
			if not s.is_empty():
				return s
	return {}


## A site for somebody standing at `post` on floor `f`: {} when nobody could live four to six floors under it.
static func home_for(f: int, clearance: int, post: float, kind: String, taken: Array = [], busy: Array = []) -> Dictionary:
	for i in DOWN.y - DOWN.x + 1:
		var down: int = DOWN.x + posmod(hash(str(WorldState.master_seed) + "walkdown") + i, DOWN.y - DOWN.x + 1)
		var apt := _home_on(f - down, clearance, taken) if not ((f - down) in busy) else ""
		if apt != "":
			return {"floor": f, "post": post, "post_kind": kind, "apt": apt, "to": f - down}
	return {}


static func _home_on(f: int, clearance: int, taken: Array) -> String:
	if f < 3 or f in WorldState.MERCHANT_FLOORS or Quests._fire_near(f, clearance):
		return ""
	WorldState.seed_floor_door_states(f)
	for c in range(1, 6):
		var apt := "%d%02d" % [f, c]
		if WorldState.get_door_state(apt) == WorldState.DoorState.OPEN and not (apt in taken) and not WorldState.has_gun_cabinet(apt):
			return apt
	return ""


## Nothing breaks a door in on the floor their flat is on (WorldState._may_breach).
static func keeps_whole(floor_num: int) -> bool:
	return home_floor() == floor_num


## Their flat, once they are in it (WorldState.haven_flat): nothing walks it.
static func safe_flat(apt: String) -> bool:
	return apt != "" and apt == home_apt() and is_home()


static func look() -> int:
	var pool: Array = NeighbourRig.pool()
	var i: int = posmod(hash(str(WorldState.master_seed) + "walker"), pool.size())
	if int(pool[i]) == QuestBaby.look():
		i = (i + 1) % pool.size()
	return int(pool[i])


static func _record() -> Dictionary:
	var a := at()
	var rec := Quests.npc_record(qid(), "giver", -1.0, float(a["x"]), {"look": look()})
	rec["floor"] = int(a["floor"])
	rec["apt"] = str(a["apt"])
	rec["x"] = float(a["x"])
	rec["post"] = float(a["x"])
	return rec


# --- on a floor ----------------------------------------------------------------------------------

## Who stands in this corridor before they have met you (Quests.corridor_records).
static func record_for(floor_num: int) -> Dictionary:
	return _record() if stage() == "offer" and int(Quests.site(qid()).get("floor", -1)) == floor_num else {}


## A corridor is built (a pan's backdrop too): somebody waiting in it, or what is left of them.
static func lay(bf: Node, floor_num: int, as_scenery: bool) -> void:
	var s := stage()
	if s == "waiting" and int(st().get("fire_run", 0)) != WorldState.current_run:
		st()["fire_run"] = WorldState.current_run
		_clear_of_fire()
	if s == "waiting" and int(at()["floor"]) == floor_num and str(at()["apt"]) == "":
		Survivor.spawn(bf, _record(), Survivor.FEET_CORRIDOR, float(at()["x"]), as_scenery)
	elif s == "lost" and int(st().get("body", {}).get("floor", -1)) == floor_num and str(st()["body"]["apt"]) == "":
		Survivor.spawn(bf, _body(), Survivor.FEET_CORRIDOR, float(st()["body"]["x"]), as_scenery)


static func _body() -> Dictionary:
	st()["at"] = st()["body"].duplicate()
	var rec := _record()
	rec["dead"] = true
	rec["hp"] = 0
	return rec


## The player has reached a floor, by any way (WorldState.on_floor_arrived), and whoever was with them is still on the last one.
static func on_floor(floor_num: int) -> void:
	if not with_you() or int(at()["floor"]) == floor_num:
		return
	var from := int(at()["floor"])
	if bool(st().get("held", false)):
		_left_behind("One of the things was on them. You've left them behind.")
	elif from == home_floor() or (floor_num < home_floor() and home_floor() < from):
		HUD.show_feedback("They got home. Flat %s." % home_apt())        # (you ran on, or the lift went past it)
		_home(null)
	elif floor_num < SurvivorPlan.FIRST_FLOOR or floor_num > SurvivorPlan.LAST_FLOOR:
		_left_behind("They won't go any further that way.")
	elif absi(from - floor_num) == 1 and WorldState.is_stair_blocked(maxi(from, floor_num)):
		_left_behind("They can't get past the barricade. You've left them behind.")       # (you jumped it, or went over the balcony)
	else:
		_put(floor_num, "", float(at()["x"]))
		st()["way"] = "travel"


static func _left_behind(words: String) -> void:
	_go("waiting")
	st()["held"] = false
	st()["way"] = ""
	HUD.show_feedback(words, true)


## The player is on a live floor (building_floors): whoever is with them comes out behind them.
static func arrive(bf: Node, floor_num: int, player: Node2D) -> void:
	if not with_you() or int(at()["floor"]) != floor_num or player == null:
		return
	var x: float = player.global_position.x
	var wait := 0.0
	if str(at()["apt"]) != "":                                     # out of a flat, after you
		if bool(st().get("held", false)):
			_left_behind("One of the things was on them. You've left them behind.")
			return
		wait = ARRIVE_DOOR
	elif str(st().get("way", "")) == "travel":
		if WorldState.spawn_source == "elevator":
			x += 34.0
		else:
			wait = ARRIVE_STAIRS
	else:
		x = float(at()["x"])                                       # (they never left it: a loaded game, or the staff room's door)
	st()["way"] = ""
	_put(floor_num, "", x)
	Survivor.spawn(bf, _record(), Survivor.FEET_CORRIDOR, x).come_in(wait)


## A flat is built, live (room.gd): they come in after you, or they are in it already.
static func enter_flat(room: Node, apt: String, player: Node2D) -> void:
	if qid() == "" or not WorldState.survivor_rule:
		return
	var floor_num := WorldState._apartment_floor(apt)
	if is_home() and apt == home_apt():
		_at_home(room, apt)
		return
	var a := at() if stage() in ["walking", "waiting"] else {}
	if stage() == "lost" and str(st().get("body", {}).get("apt", "")) == apt:
		Survivor.spawn(room, _body(), room.ROOM_FEET_Y, float(st()["body"]["x"]))
		return
	if a.is_empty() or int(a["floor"]) != floor_num:
		return
	if str(a["apt"]) == apt:
		Survivor.spawn(room, _record(), room.ROOM_FEET_Y, float(a["x"]))
		return
	if stage() != "walking":
		return
	if bool(st().get("held", false)):
		_left_behind("One of the things was on them. They're still out there.")
		return
	var wait := ARRIVE_ROUND if str(st().get("way", "")) == "travel" else ARRIVE_DOOR
	var x: float = float(room.get("_exit_door_x"))
	if x <= 0.0 and player != null:
		x = player.global_position.x
	st()["way"] = ""
	_put(floor_num, apt, x)
	var who := Survivor.spawn(room, _record(), room.ROOM_FEET_Y, x)
	who.come_in(wait)


static func _at_home(room: Node, apt: String) -> void:
	if WorldState.apartment_fire_stage(WorldState._apartment_floor(apt), int(apt.right(2))) >= WorldState.FIRE_BLAZE:
		return
	var mid: float = (float(room.wall_foot_left) + float(room.wall_foot_right)) * 0.5
	_put(home_floor(), apt, mid)
	Survivor.spawn(room, _record(), room.ROOM_FEET_Y, mid)
	var flag := "laid:r%d" % WorldState.current_run
	if WorldState.current_run > int(st().get("home_run", 9)) and not Quests.flag(qid(), flag):
		Quests.set_flag(qid(), flag)
		for i in PUT_BY.size():
			var extra := {"scene": room._own_scene_path(), "apartment_id": apt}
			if int(PUT_BY[i][1]) > 0:
				extra["amount"] = int(PUT_BY[i][1])
			WorldState.add_world_drop(str(PUT_BY[i][0]), Vector2(mid + 40.0 + 24.0 * i, room.ROOM_FEET_Y - 8.0), WorldState.current_floor, extra)


## You take the stairs: they are seen going after you (stairwell.gd). Which floor they end on is `on_floor`'s business.
static func see_off(from: Node, stair_x: float) -> void:
	if not with_you() or bool(st().get("held", false)):
		return
	for s in from.get_tree().get_nodes_in_group("survivor"):
		if is_instance_valid(s) and s.role == "walker" and not s.scenery and not s.is_dead:
			s.leave_by(stair_x)


# --- what they do --------------------------------------------------------------------------------

## One frame of them (Survivor._physics_process, role "walker").
static func tick(s: Survivor, delta: float) -> void:
	var near := s._threats(NEAR)
	var close: Array = near.filter(func(t): return float(t["gap"]) <= ON_THEM and not _shielded(s, t["z"]))
	var on_them: bool = not close.is_empty()
	match stage():
		"offer":
			_keep_low(s, near) if not near.is_empty() else s._idle_and_greet("hold")
			return
		"home", "settled":
			_by_the_door(s, delta)
			return
		"walking", "waiting":
			pass
		_:
			s._play("Idle")
			return
	if s.rec["floor"] == at()["floor"]:
		at()["x"] = s.global_position.x
		st()["held"] = on_them
	_breathe(s, on_them, near.is_empty(), delta)
	if s.is_dead:
		return
	var p := s._player()
	var hush: bool = not on_them and (stage() == "waiting" or (p != null and p.get("hide_spot") != null))
	s.set_prey(not hush)                                      # (kept low and still, they are not seen until one is all but standing on them)
	if on_them:
		_cornered(s, close[0]["z"], p, delta)
	elif stage() == "waiting":
		_keep_low(s, near) if not near.is_empty() else s._idle_and_greet("stay")
	elif p == null:
		s._play("Idle")
	elif hush:
		s._set_behaviour("hush")
		s._crouch()
	elif int(at()["floor"]) == home_floor() and str(at()["apt"]) in ["", home_apt()] and near.is_empty():
		_last_steps(s, delta)
	else:
		_follow(s, p, near, delta)


## You are standing between them and it: it has you to get past first.
static func _shielded(s: Survivor, z: Node2D) -> bool:
	var p := s._player()
	return p != null and p.get("hide_spot") == null and (p.global_position.x - s.global_position.x) * (z.global_position.x - p.global_position.x) > 0.0


static func _breathe(s: Survivor, on_them: bool, quiet: bool, delta: float) -> void:
	var left := float(st().get("breath", BREATH))
	if on_them:
		left -= delta
		s.call_out_failing(delta, left <= BREATH * 0.6)
	elif quiet:
		left = minf(left + BREATH_BACK * delta, BREATH)
	st()["breath"] = left
	if left <= 0.0:
		HUD.show_feedback("They didn't make it.")
		s._die()


static func _keep_low(s: Survivor, near: Array) -> void:
	s._set_behaviour("freeze")
	s.hide_choices()
	s._face = AiMind.facing(s.global_position.x, near[0]["z"].global_position.x, s._face)
	s._crouch()


## One is on them: behind you if you are the way out, else away from it, else an arm up and shouting.
static func _cornered(s: Survivor, z: Node2D, p: Node2D, delta: float) -> void:
	s.hide_choices()
	s._set_behaviour("panic")
	var x := s.global_position.x
	var away := -1.0 if z.global_position.x > x else 1.0
	var to: float = x + away * 90.0
	if p != null and stage() == "walking" and signf(p.global_position.x - x) == away:
		to = p.global_position.x + away * GAP
	var b := s._bounds()
	if absf(clampf(to, b.x, b.y) - x) > 6.0:
		s._walk_to(to, Survivor.RUN, delta)
	else:
		s._face = -away
		s._flail(delta)


static func _follow(s: Survivor, p: Node2D, near: Array, delta: float) -> void:
	var x := s.global_position.x
	var px := p.global_position.x
	var side := 1.0 if x >= px else -1.0
	if not near.is_empty():
		var zx: float = near[0]["z"].global_position.x
		if (zx - px) * (x - zx) <= 0.0 or signf(zx - px) != side:            # (never THROUGH it to get behind you)
			side = -1.0 if zx > px else 1.0
	var to := px + side * GAP
	var b := s._bounds()
	if near.is_empty() and absf(clampf(to, b.x, b.y) - px) < GAP - 8.0:
		to = px - side * GAP                                                  # (no room on that side of you: the wall)
	to = clampf(to, b.x, b.y)
	var d := absf(to - x)
	var moving: bool = s.behaviour == "follow"
	if d <= (3.0 if moving else SLACK) or (near.is_empty() and s.behaviour == "beside" and absf(x - px) <= GAP):          # (come right up to them and they stay put: you have something to say)
		s._set_behaviour("beside")
		s._face = AiMind.facing(x, near[0]["z"].global_position.x if not near.is_empty() else px, s._face)
		if p.get("is_crouching") == true:
			s._crouch()
		else:
			s._play("Idle")
		return
	s._set_behaviour("follow")
	s.hide_choices()
	s._walk_to(to, clampf(d * 2.4, PACE.x, PACE.y), delta)


## Their own floor: they make for the door themselves, or, inside already, they are home.
static func _last_steps(s: Survivor, delta: float) -> void:
	if str(at()["apt"]) != "":
		_home(s)
		return
	var door := float(WorldState.APARTMENT_X[int(home_apt().right(2))])
	s._set_behaviour("follow")
	if absf(s.global_position.x - door) > 8.0 and s._b_t > 0.6:
		s.say_once("nearly")
	if s._walk_to(door, 95.0, delta):
		_home(s)


## Safe. `who` = null when you are not there to see it: their thanks keep until you come by.
static func _home(who: Survivor) -> void:
	var a := at().duplicate()
	_go("home")
	st()["outcome"] = "home"
	st()["home_run"] = WorldState.current_run
	st()["held"] = false
	st()["way"] = ""
	st()["at"] = {"floor": home_floor(), "apt": home_apt(), "x": float(a["x"])}
	WorldState.add_run_trace("Walked a neighbour home.")
	Quests._apply(qid(), "complete", who)
	if who != null:
		who.set_prey(false)
		who._set_behaviour("hold")
		Quests.talk(who)


## At their door they wait for your answer, then go in. In the flat they are simply at home.
static func _by_the_door(s: Survivor, delta: float) -> void:
	s.set_prey(false)
	if s.get_parent().has_method("exit_walk_points"):
		s._idle_and_greet("hold")
		return
	s._idle_and_greet("hold", false)
	s.at_door += delta
	if s.at_door > AT_DOOR or (stage() == "settled" and s.at_door > 3.0 and not s.has_choices()):
		s.hide_choices()
		s.leave_by(s.global_position.x)


## They are being spoken to (Quests.talk): at home, once a run, they see to you first.
static func on_talk(who: Node) -> void:
	if is_home() and str(who.get("quest_id")) == qid():
		QuestBaby._thank(who)


static func bid(verb: String) -> void:
	_go("waiting" if verb == "stay" else "walking")
	st()["way"] = ""


static func on_died(rec: Dictionary) -> void:
	st()["body"] = {"floor": int(rec["floor"]), "apt": str(rec["apt"]), "x": float(rec["x"])}


## The hours passed (Quests.settle_time_skip): still where you left them, out in the corridor of it; on a floor that has not burnt.
static func settle() -> void:
	if not (stage() in ["walking", "waiting"]):
		return
	var a := at()
	var x := float(a["x"])
	if str(a["apt"]) != "":
		x = float(WorldState.APARTMENT_X[int(str(a["apt"]).right(2))]) + SurvivorPlan.DOOR_POST_OFFSET
	_go("waiting")
	st()["held"] = false
	st()["way"] = ""
	st()["breath"] = BREATH
	_put(int(a["floor"]), "", x)


## Off a floor that is ablaze in this run, to the nearest that is not (never past their own).
static func _clear_of_fire() -> void:
	if stage() != "waiting" or str(at()["apt"]) != "":
		return
	var f := int(at()["floor"])
	for k in [0, -1, 1, -2, 2, -3, 3]:
		var g: int = f + k
		if g >= home_floor() and SurvivorPlan.floor_ok(g):
			at()["floor"] = g
			return


## What the door of their flat gives away.
static func listen() -> Dictionary:
	return {"people": 1 if is_home() else 0, "dead": 0, "line": str(Quests.def(qid()).get("listen", "")) if is_home() else ""}
