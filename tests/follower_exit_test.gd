extends Node

# THE WAY OUT (owner 2026-12-07, a playtest of the hiding places: "The enemy does successfully pass the player who is hidden but as it is close to the door to the apartment, the enemy just stops
# after slightly clearing the sofa. In situations like these, really, the enemy should leave the apartment through the door and go out into the hallway. When the player leaves the apartment, the
# enemy will be near but not right outside, it's not fair otherwise. A little clearance is required.").
#   • WHO: only what came in through the front door (a follower, a breach's entrant, a thing through a door left ajar) - never a flat's own resident;
#   • WHEN: nothing left to chase or look for (no mind), within NEAR of the door, after PAUSE seconds - and only under the real game's follow rule;
#   • HOW: it walks to the door, fades into the doorway, is gone from the flat (no memory of it left there);
#   • THEN: its corridor slot is open again and the corridor stands it FLAT_EXIT_CLEAR_MIN.. px along from that door (not in a Bulb, not on another body, inside the stairwell margins);
#     a breach's entrant (no slot) just goes back where it came from;
#   • a foreign-floor origin, a chase or a noise while it fades, no room in the corridor: it stays.
# Every check here can fail: scripts/follower_exit.gd's mutations are run against it (docs/STATUS_LOG.md).
# Run: godot --headless res://tests/follower_exit_test.tscn

var failures: int = 0
var _only: Array = []


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _wants(name: String) -> bool:
	return _only.is_empty() or name in _only


func _ready() -> void:
	print("=== follower exit test ===")
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--only="):
			_only = str(a).trim_prefix("--only=").split(",")
	await get_tree().process_frame
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	if _wants("pure"):
		_test_pure()
	if _wants("clearance"):
		_test_clearance()
	if _wants("walk"):
		await _test_the_walk_out()
	if _wants("breach"):
		await _test_a_breach_entrant_goes_back()
	if _wants("corridor"):
		await _test_the_corridor_keeps_it_near()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# --- fixtures ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

## A seed with an ordinary flat on floor 12 (one that lays the ordinary dead - no quest, resident, rescue, haven or fire), the real game's follow rule on. Returns the flat's id.
func _setup(seed_from: int = 7000) -> String:
	var seed_n := seed_from
	while seed_n < seed_from + 300:
		WorldState.new_game()
		WorldState.master_seed = seed_n
		WorldState.is_first_run = false
		WorldState.tutorial_completed = true
		WorldState.follow_rule = true
		WorldState.current_floor = 12
		if WorldState.fire_intensity(12) == 0:
			for c in range(1, 6):
				var apt := "%d0%d" % [12, c]
				if WorldState.flat_follow_allowed(apt):
					WorldState.god_mode = true
					WorldState.seed_floor_door_states(12)
					return apt
		seed_n += 1
	return ""


func _room(apt: String) -> Node:
	WorldState.current_apartment_id = apt
	WorldState.current_floor = WorldState._apartment_floor(apt)
	WorldState.spawn_source = "door"
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	for i in range(8):
		await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):          # the flat's own dead are not this test's dead
		if room.is_ancestor_of(z):
			z.free()
	return room


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


## A door entrant standing in the flat at `x` (idle, nothing on its mind, not locked on): through the room's own follower door, so it is what the game makes.
func _entrant(room: Node, origin: String, x: float, kind: String = "standard", hp: int = 3) -> Node:
	var door = room.get_node("Area2D")
	WorldState.zombie_positions[origin] = {"x": 380.0, "y": 370.0}              # what the corridor remembers of it as it is torn down
	var ok: bool = room._follower_enters({"origin": origin, "kind": kind, "hp": hp, "delay": 0.0}, door)
	if not ok:
		return null
	var key := WorldState.flat_follow_key(room.apartment_id, origin, kind)
	for z in get_tree().get_nodes_in_group("zombie"):
		if room.is_ancestor_of(z) and str(z.spawn_key) == key:
			_settle(z, x)
			return z
	return null


func _settle(z: Node, x: float) -> void:
	z.global_position.x = x
	z.set_meta("_in_flat", true)
	z.alert_timer = 0.0
	z._alert_positional = false
	z.mind = ""
	z.state = "idle"
	z.velocity = Vector2.ZERO
	var spr = z.get_node("AnimatedSprite2D")
	spr.modulate.a = 1.0


## The player at the far end of the flat (out of every sight), invulnerable.
func _far_player(room: Node) -> Node:
	var pl = room.get_node("Player")
	var left: bool = WorldState.get_entrance_side(room.apartment_id) == "left"
	pl.global_position.x = (room.wall_foot_right - 40.0) if left else (room.wall_foot_left + 40.0)
	return pl


func _inward(room: Node) -> float:
	return 1.0 if WorldState.get_entrance_side(room.apartment_id) == "left" else -1.0


func _dummy(origin: String, key: String = "") -> Node:
	var z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	z.follow_origin = origin
	z.spawn_key = key
	return z


# --- the pure rules --------------------------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_pure() -> void:
	print("[the rules, one at a time]")
	var apt := _setup()
	check(apt != "", "(setup) an ordinary flat to test against (%s)" % apt)
	check(FollowerExit.native("12:380:370", apt), "a slot of this flat's own floor is native (12:380:370 for %s)" % apt)
	check(not FollowerExit.native("11:380:370", apt), "a slot of another floor is not (11:380:370)")
	check(not FollowerExit.native("followerR:12", apt), "a stair follower's key is not a slot (followerR:12)")
	check(not FollowerExit.native("boss:12:1", apt), "a floor boss's key is not a slot (boss:12:1)")
	check(not FollowerExit.native("", apt), "no origin is not a slot")
	var a := _dummy("12:380:370")
	check(FollowerExit.origin_of(a) == "12:380:370", "a follower knows its origin")
	var key := WorldState.flat_follow_key(apt, "12:412:388", "standard")
	var b := _dummy("", key)
	check(FollowerExit.origin_of(b) == "12:412:388", "one left standing on an earlier visit has it read back from its flat_in key (%s -> %s)" % [key, FollowerExit.origin_of(b)])
	var c := _dummy("", "12:breach_in:%s:0" % apt)
	check(FollowerExit.origin_of(c) == "", "a breach's entrant comes from no slot")
	a.free()
	b.free()
	c.free()


func _test_clearance() -> void:
	print("[the corridor stand: near, not right outside]")
	var apt := _setup()
	var probe = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	var det: float = float(probe.DETECTION_RANGE)
	probe.free()
	check(WorldState.FLAT_EXIT_CLEAR_MIN >= det * 2.0 + 30.0, "the least clearance (%.0f px) is past a standard's sight even with a torch doubling it (%.0f)" % [WorldState.FLAT_EXIT_CLEAR_MIN, det * 2.0])
	check(WorldState.FLAT_EXIT_CLEAR_MAX <= 400.0, "…and still near: no more than 400 px (%.0f)" % WorldState.FLAT_EXIT_CLEAR_MAX)
	var door_x := 560.0
	var lo := 9999.0
	var hi := 0.0
	var left_side := 0
	var right_side := 0
	var stable := true
	var nan_seen := false
	for i in range(300):
		var origin := "12:%d:388" % (270 + i)
		var x: float = WorldState.flat_exit_x(origin, door_x, 12)
		if is_nan(x):
			nan_seen = true
			continue
		if x != WorldState.flat_exit_x(origin, door_x, 12):
			stable = false
		var gap := absf(x - door_x)
		lo = minf(lo, gap)
		hi = maxf(hi, gap)
		if x < door_x:
			left_side += 1
		else:
			right_side += 1
		if x < WorldState.CORRIDOR_STAND_MIN or x > WorldState.CORRIDOR_STAND_MAX:
			check(false, "a stand inside the stairwell margins (%.0f)" % x)
			return
	check(not nan_seen, "a door mid-corridor always has room for it")
	check(stable, "the same answer every time for the same slot (a pure function of the seed)")
	check(lo >= WorldState.FLAT_EXIT_CLEAR_MIN and hi <= WorldState.FLAT_EXIT_CLEAR_MAX, "300 stands: %.0f..%.0f px from the door (the band is %.0f..%.0f)" % [lo, hi, WorldState.FLAT_EXIT_CLEAR_MIN, WorldState.FLAT_EXIT_CLEAR_MAX])
	check(left_side > 60 and right_side > 60, "…on both sides of the door (%d left, %d right)" % [left_side, right_side])
	# a door at the corridor's end has only one side with room
	var edge := WorldState.CORRIDOR_STAND_MIN + 10.0
	var all_right := true
	for i in range(100):
		var xe: float = WorldState.flat_exit_x("12:%d:388" % (300 + i), edge, 12)
		if is_nan(xe) or xe < edge:
			all_right = false
	check(all_right, "a door by the stairwell sends it to the side that has room (every stand is past the door)")
	# a body already out there is not stood on
	var origin2 := "12:777:388"
	var free_x: float = WorldState.flat_exit_x(origin2, door_x, 12)
	WorldState.zombie_positions["12:900:388"] = {"x": free_x + 10.0, "y": 370.0}
	var moved: float = WorldState.flat_exit_x(origin2, door_x, 12)
	check(is_nan(moved) or absf(moved - (free_x + 10.0)) >= WorldState.FLAT_EXIT_APART, "it is not set down on a body already out there (%.0f vs a body at %.0f)" % [moved, free_x + 10.0])
	WorldState.zombie_positions.erase("12:900:388")
	# never inside a Bulb: find a floor that keeps one (the plant rule is forced on for this check, as the dev menu does, and put back)
	var was_dev_bulb: int = WorldState.dev_bulb
	WorldState.dev_bulb = 1
	var bulb_floor := -1
	var bulb_x := -1.0
	var tries := 0
	while bulb_floor < 0 and tries < 60:
		for f in range(2, 13):
			var bx: float = PlantSites.bulb_x(f)
			if bx >= 0.0 and bx > 500.0 and bx < 900.0:
				bulb_floor = f
				bulb_x = bx
				break
		if bulb_floor < 0:
			WorldState.new_game()
			WorldState.master_seed = 9000 + tries
			WorldState.follow_rule = true
			tries += 1
	check(bulb_floor > 0, "(setup) a floor that keeps a Bulb (floor %d, x %.0f)" % [bulb_floor, bulb_x])
	if bulb_floor > 0:
		var near_bulb := bulb_x + 280.0           # a door whose LEFT stand (230..330 off) would land in the Bulb's keep-out
		var bad := 0
		for i in range(200):
			var xb: float = WorldState.flat_exit_x("%d:%d:388" % [bulb_floor, 300 + i], near_bulb, bulb_floor)
			if not is_nan(xb) and not PlantSites.keeps_clear(bulb_floor, xb):
				bad += 1
		check(bad == 0, "no stand is inside the Bulb's keep-out (%d of 200 were)" % bad)
	WorldState.dev_bulb = was_dev_bulb
	WorldState.new_game()


# --- the walk out ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_the_walk_out() -> void:
	print("[the walk out: who goes, who stays, and what is left behind]")
	var apt := _setup()
	check(apt != "", "(setup) an ordinary flat (%s)" % apt)
	WorldState.exit_spawn_x = 560.0                     # the door's x in the corridor (door.gd sets it)
	var room = await _room(apt)
	var door = room.get_node("Area2D")
	var inward := _inward(room)
	var pl = _far_player(room)
	var o_go := "12:380:370"
	var go = _entrant(room, o_go, door.global_position.x + inward * 110.0)
	var resident = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	resident.spawn_key = "12:resident:1"
	room.add_child(resident)
	resident.global_position = Vector2(door.global_position.x + inward * 150.0, go.global_position.y if go != null else 321.0)
	_settle(resident, door.global_position.x + inward * 150.0)
	var far = _entrant(room, "12:420:370", door.global_position.x + inward * (FollowerExit.NEAR + 30.0))
	var foreign = _entrant(room, "11:500:370", door.global_position.x + inward * 190.0)        # a follower from another floor's slot: nowhere here to be set down
	check(go != null and far != null and foreign != null, "(setup) a follower near the door, one beyond its reach, one from another floor, and a resident (%s)" % [go != null and far != null and foreign != null])
	if go == null or far == null or foreign == null:
		room.queue_free()
		return
	for e in [go, far, foreign]:
		e.set_physics_process(true)
	# the predicate, one condition at a time
	check(FollowerExit.may_leave(go), "a follower standing idle 110 px from the door may leave")
	check(not FollowerExit.may_leave(resident), "a resident of the flat never does (it came in by no door)")
	check(not FollowerExit.may_leave(far), "one beyond NEAR (%.0f px) does not" % FollowerExit.NEAR)
	check(not FollowerExit.may_leave(foreign), "one from another floor's slot does not (no corridor of this floor to stand it in)")
	go.mind = "search"
	check(not FollowerExit.may_leave(go), "one still looking about (mind) does not")
	go.mind = ""
	WorldState.follow_rule = false
	check(not FollowerExit.may_leave(go), "with the follow rule OFF (every older suite) nothing leaves")
	WorldState.follow_rule = true
	var saved_x: float = WorldState.exit_spawn_x
	WorldState.exit_spawn_x = 0.0
	check(not FollowerExit.may_leave(go), "…and nothing leaves a flat that was not entered through a corridor door (no door x)")
	WorldState.exit_spawn_x = saved_x
	check(FollowerExit.may_leave(go), "(the follower may leave again once everything is as it was)")
	var hp_before: int = go.current_hp
	var key_go: String = go.spawn_key
	# let it run: it must stand PAUSE seconds first, then go, then be gone
	var f := 0
	var turned := -1
	var gone := -1
	while f < 480 and gone < 0:
		await get_tree().physics_frame
		f += 1
		if turned < 0 and is_instance_valid(go) and str(go.mind) == "leave":
			turned = f
		if not is_instance_valid(go) or go.is_queued_for_deletion():
			gone = f
	check(turned > 0, "after a pause it turns for the door (mind leave) after %d frames" % turned)
	check(turned >= int(FollowerExit.PAUSE * 60.0) - 4, "…not before its %.1f s pause (frame %d)" % [FollowerExit.PAUSE, turned])
	check(turned >= 60, "…and never sooner than a full second after it had nothing left to do (the owner's complaint was that it just STOPS: it needs a beat of standing first; frame %d)" % turned)
	check(gone > 0, "…and goes: it is gone from the flat after %.1f s (frame %d)" % [float(gone) / 60.0, gone])
	await _frames(3)
	check(is_instance_valid(resident) and not resident.is_queued_for_deletion(), "the resident stood where it was")
	check(is_instance_valid(far) and str(far.mind) != "leave", "the one beyond its reach did not turn for the door")
	check(is_instance_valid(foreign) and str(foreign.mind) != "leave", "the one from another floor did not either")
	check(not WorldState.followed_away.has(o_go), "its corridor slot is open again (no longer 'followed away')")
	check(WorldState.zombie_positions.has(o_go), "…and the corridor remembers it (the ordinary living-enemy memory)")
	if WorldState.zombie_positions.has(o_go):
		var rec: Dictionary = WorldState.zombie_positions[o_go]
		var x: float = float(rec["x"])
		check(absf(x - WorldState.exit_spawn_x) >= WorldState.FLAT_EXIT_CLEAR_MIN, "…standing %.0f px from the door (at least %.0f): near, not right outside" % [absf(x - WorldState.exit_spawn_x), WorldState.FLAT_EXIT_CLEAR_MIN])
		check(x >= WorldState.CORRIDOR_STAND_MIN and x <= WorldState.CORRIDOR_STAND_MAX, "…inside the stairwell margins (%.0f)" % x)
		check(int(rec["hp"]) == hp_before, "…as hurt as it was (hp %d)" % int(rec["hp"]))
		check(float(rec["alert"]) == 0.0, "…not on anyone")
		check(float(rec["y"]) == float(load("res://scripts/building_floors.gd").ENEMY_SETTLED_Y["zombie_standard"]), "…on the corridor's own standing line (y %.0f)" % float(rec["y"]))
		check(bool(rec["facing"]) == (x < WorldState.exit_spawn_x), "…facing away from the door")
	check(not WorldState.zombie_positions.has(key_go), "the flat keeps no memory of it (it left)")
	check(not WorldState.killed_zombies.has(key_go) and not WorldState.killed_zombies.has(o_go), "…and it is not on the kill record: it left, it did not die")
	# an interrupted exit stays: something turned it round while it faded
	var stay = _entrant(room, "12:455:370", door.global_position.x + inward * 120.0)
	if stay != null:
		var spr = stay.get_node("AnimatedSprite2D")
		stay.mind = "leave"
		FollowerExit._fade_out(stay, door, spr)
		spr.modulate.a = 0.4                              # part-way through the fade (no frame has run in here to take it there)
		stay.mind = "investigate"                         # a noise sent it elsewhere before the fade ended
		FollowerExit.finish(stay)
		check(is_instance_valid(stay) and not stay.is_queued_for_deletion(), "an exit that was turned round (a noise, a chase) does not complete")
		check(is_instance_valid(stay) and is_equal_approx(spr.modulate.a, 1.0), "…and it is solid again")
		check(WorldState.followed_away.has("12:455:370"), "…its slot is still out of the corridor (it is still in here)")
	# a chase while it walks out ends the exit
	var chase = _entrant(room, "12:466:370", door.global_position.x + inward * 120.0)
	if chase != null:
		pl.global_position.x = chase.global_position.x - inward * 30.0
		await _frames(30)
		check(is_instance_valid(chase) and str(chase.mind) != "leave", "with the player right there it does not walk out: it is on them (mind '%s')" % [str(chase.mind) if is_instance_valid(chase) else "?"])
	room.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	WorldState.god_mode = false


func _test_a_breach_entrant_goes_back() -> void:
	print("[a breach's entrant has no corridor slot: it goes back where it came from]")
	var apt := _setup(7400)
	WorldState.exit_spawn_x = 560.0
	var room = await _room(apt)
	var door = room.get_node("Area2D")
	var inward := _inward(room)
	_far_player(room)
	var key := "12:breach_in:%s:0" % apt
	room._enter_through_the_door(key, room.get_node("Player"), door)
	var z = null
	for e in get_tree().get_nodes_in_group("zombie"):
		if room.is_ancestor_of(e) and str(e.spawn_key) == key:
			z = e
	check(z != null, "(setup) a breach entrant in the doorway")
	if z != null:
		_settle(z, door.global_position.x + inward * 100.0)
		var before_pos: int = WorldState.zombie_positions.size()
		var before_away: int = WorldState.followed_away.size()
		check(FollowerExit.may_leave(z), "it may leave (it came in by the door; the rule is on)")
		var f := 0
		while f < 480 and is_instance_valid(z) and not z.is_queued_for_deletion():
			await get_tree().physics_frame
			f += 1
		check(not is_instance_valid(z) or z.is_queued_for_deletion(), "it walked out and is gone (%d frames)" % f)
		check(WorldState.zombie_positions.size() == before_pos and WorldState.followed_away.size() == before_away, "…leaving nothing in the corridor's memory (no slot of its own)")
		check(not WorldState.zombie_positions.has(key) and not WorldState.killed_zombies.has(key), "…and nothing in the flat's: its flat sends it in again on the next visit")
	room.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	WorldState.god_mode = false


# --- the corridor, afterwards ------------------------------------------------------------------------------------------------------------------------------------------------------------

func _corridor(apt: String) -> Node:
	WorldState.current_floor = 12
	WorldState.spawn_source = "door"
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return bf


func _test_the_corridor_keeps_it_near() -> void:
	print("[the corridor afterwards: one body, near the door but not at it]")
	var apt := _setup(7800)
	check(apt != "", "(setup) an ordinary flat (%s)" % apt)
	var bf = await _corridor(apt)
	var slot = null
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z) and WorldState.flat_follow_kind(z) == "standard" and WorldState.flat_follow_origin(z) != "" and FollowerExit.native(WorldState.flat_follow_origin(z), apt):
			slot = z
			break
	check(slot != null, "(setup) a standard of the corridor's own slots to send in")
	if slot == null:
		bf.queue_free()
		return
	var origin: String = WorldState.flat_follow_origin(slot)
	var door_x: float = bf.get_node("apartment0%s" % apt.substr(apt.length() - 1)).global_position.x
	var seeded_x: float = slot.global_position.x
	bf.free()                                           # the corridor is torn down: it remembers each body as it stood
	await get_tree().process_frame
	WorldState.exit_spawn_x = door_x
	var room = await _room(apt)
	var door = room.get_node("Area2D")
	var inward := _inward(room)
	_far_player(room)
	var rec_in := {"origin": origin, "kind": "standard", "hp": 2, "delay": 0.0}
	check(room._follower_enters(rec_in, door), "it follows the player in (its slot is open in the corridor: %s)" % [str(WorldState.followed_away.has(origin))])
	var key := WorldState.flat_follow_key(apt, origin, "standard")
	var z2 = null
	for e in get_tree().get_nodes_in_group("zombie"):
		if room.is_ancestor_of(e) and str(e.spawn_key) == key:
			z2 = e
	if z2 != null:
		_settle(z2, door.global_position.x + inward * 100.0)
		var f := 0
		while f < 480 and is_instance_valid(z2) and not z2.is_queued_for_deletion():
			await get_tree().physics_frame
			f += 1
		check(not is_instance_valid(z2) or z2.is_queued_for_deletion(), "it has nothing to do by the door and goes back out")
	room.free()
	await get_tree().process_frame
	# the player comes out: the corridor builds again
	WorldState.spawn_source = "door"
	var bf2 = await _corridor(apt)
	var copies: Array = []
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf2.is_ancestor_of(z) and str(z.spawn_key) == origin:
			copies.append(z)
	check(copies.size() == 1, "exactly ONE body of that slot stands in the corridor (%d)" % copies.size())
	if copies.size() == 1:
		var c = copies[0]
		var gap := absf(c.global_position.x - door_x)
		check(gap >= WorldState.FLAT_EXIT_CLEAR_MIN - 2.0, "…%.0f px from the door it came out of (at least %.0f): the player steps out to clearance" % [gap, WorldState.FLAT_EXIT_CLEAR_MIN])
		check(gap <= WorldState.FLAT_EXIT_CLEAR_MAX + 130.0, "…and still near it, not back at its old place (%.0f px; it stood %.0f px away before)" % [gap, absf(seeded_x - door_x)])
		check(c.current_hp == 2, "…as hurt as it was when it went in (hp %d)" % c.current_hp)
		check(c.alert_timer <= 0.0 and str(c.state) == "idle", "…standing, not on anyone (alert %.1f, state %s)" % [c.alert_timer, str(c.state)])
	bf2.free()
	await get_tree().process_frame
	WorldState.god_mode = false
