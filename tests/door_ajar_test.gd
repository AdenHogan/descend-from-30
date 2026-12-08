extends Node

# DOORS LEFT AJAR (owner 2026-12-07: "we always see the door close. There should be random occasions where the player doesn't close the door. When that happens, there should be a chance for an
# enemy on that floor to be able to enter the apartment, similar with our breach rooms. Only if the door is left open, not if the door closes… a door left open doesn't automatically mean an enemy will
# waltz in, but there should be a potential of it happening so when a door is ajar, the player should always wonder and worry if something will appear behind them.").
#   rolls    the two dice (left open? something comes?) are pure functions of (seed, flat, run, visit), within their chances, quiet on the top floors, and OFF outside the real game's ordinary flats
#   visits   a walk in counts a visit, sets / clears the door's ajar flag by that visit's roll, and the flag survives a save and is forgotten by a new game, a new run and a building shift
#   door     the corridor draws an ajar door a hand's width open and does NOT latch it; a shut door closes and latches as it always did
#   capture  only the NEAREST idle thing of the floor's own slots, within AJAR_REACH, comes - never on a shut door, never a chaser, never twice, never from nothing
#   room     a record marked ajar waits on the AJAR clock (not the chasers'), which runs only once the player is clear of the door; it comes in unaware, with no words
#   end      a wanderer comes in, looks about, goes back out - and one that sees the player is a threat
# Every check here can fail: the mutations are listed in docs/STATUS_LOG.md.
# Run: godot --headless res://tests/door_ajar_test.tscn   [-- --only=rolls,visits,door,capture,room,end]

var failures: int = 0
var _only: Array = []
const DoorScript = preload("res://scripts/door.gd")
const MIN_WAIT := 5.0                      # seconds: the least an entrant may wait before it comes (a design floor, written here and not read from the game, so a game that shortens it fails)


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _wants(name: String) -> bool:
	return _only.is_empty() or name in _only


func _ready() -> void:
	print("=== door ajar test ===")
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--only="):
			_only = str(a).trim_prefix("--only=").split(",")
	await get_tree().process_frame
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	if _wants("rolls"):
		_test_rolls()
	if _wants("visits"):
		_test_visits_and_saving()
	if _wants("door"):
		await _test_the_door()
	if _wants("capture"):
		await _test_the_capture()
	if _wants("room"):
		await _test_the_room()
	if _wants("end"):
		await _test_a_wanderer_peeks_and_leaves()
	WorldState.follow_rule = false
	WorldState.god_mode = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# --- fixtures ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

## A seed with an ordinary flat on floor 12 (one that lays the ordinary dead - no quest, resident, rescue, haven or fire), the real game's follow rule on. Returns the flat's id ("" = none found).
func _setup(seed_from: int = 7000) -> String:
	var seed_n := seed_from
	while seed_n < seed_from + 300:
		WorldState.new_game()
		WorldState.master_seed = seed_n
		WorldState.is_first_run = false
		WorldState.tutorial_completed = true
		WorldState.follow_rule = true
		WorldState.current_floor = 12
		WorldState.current_run = 1
		if WorldState.fire_intensity(12) == 0:
			for c in range(1, 6):
				var apt := "%d0%d" % [12, c]
				if WorldState.flat_follow_allowed(apt):
					WorldState.god_mode = true
					WorldState.seed_floor_door_states(12)
					return apt
		seed_n += 1
	return ""


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _room(apt: String) -> Node:
	WorldState.current_apartment_id = apt
	WorldState.current_floor = WorldState._apartment_floor(apt)
	WorldState.spawn_source = "door"
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	await _frames(8)
	for z in get_tree().get_nodes_in_group("zombie"):          # the flat's own dead are not this test's dead
		if room.is_ancestor_of(z):
			z.free()
	return room


func _corridor() -> Node:
	WorldState.current_floor = 12
	WorldState.spawn_source = "door"
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await _frames(2)
	return bf


## A real corridor with at least `n` standards of its own slots, and an ordinary flat on that floor: {"bf", "apt", "cands"}, or {} when no seed gave them.
func _corridor_with(n: int, seed_from: int) -> Dictionary:
	for s in range(seed_from, seed_from + 40):
		var apt := _setup(s)
		if apt == "":
			continue
		WorldState.exit_spawn_x = 0.0
		var bf = await _corridor()
		var cands: Array = []
		for z in get_tree().get_nodes_in_group("zombie"):
			var origin: String = WorldState.flat_follow_origin(z)
			if bf.is_ancestor_of(z) and WorldState.flat_follow_kind(z) == "standard" and origin != "" and FollowerExit.native(origin, apt):
				cands.append(z)
		if cands.size() >= n:
			return {"bf": bf, "apt": apt, "cands": cands}
		bf.free()
		await get_tree().process_frame
	return {}


## The first visit of `apt` on which the door is (not) left open and, if it is, something does (not) come.
func _visit_where(apt: String, ajar: bool, one_in: bool) -> int:
	for v in range(1, 4000):
		if WorldState.door_left_ajar(apt, v) != ajar:
			continue
		if ajar and WorldState.ajar_lets_one_in(apt, v) != one_in:
			continue
		return v
	return -1


func _pattern(apt: String, n: int) -> String:
	var s := ""
	for v in range(1, n + 1):
		s += "1" if WorldState.door_left_ajar(apt, v) else "0"
	return s


func _by_key(room: Node, key: String) -> Node:
	for e in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(e) and room.is_ancestor_of(e) and str(e.spawn_key) == key:
			return e
	return null


# --- the rolls ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_rolls() -> void:
	print("[the rolls: pure, within their chances, quiet on the top floors, off outside the real game]")
	var apt := _setup()
	check(apt != "", "(setup) an ordinary flat to test against (%s)" % apt)
	var n := 2000
	var same := true
	var hits := 0
	for v in range(1, n + 1):
		var a: bool = WorldState.door_left_ajar(apt, v)
		if a != WorldState.door_left_ajar(apt, v):
			same = false
		if a:
			hits += 1
	var rate := float(hits) / float(n)
	check(same, "the same visit of the same flat always gives the same answer (a reload cannot change it)")
	check(absf(rate - WorldState.DOOR_AJAR_CHANCE) < 0.05, "a door is left open on %.3f of %d visits (the chance is %.2f)" % [rate, n, WorldState.DOOR_AJAR_CHANCE])
	check(WorldState.DOOR_AJAR_CHANCE >= 0.10 and WorldState.DOOR_AJAR_CHANCE <= 0.40 and rate >= 0.10 and rate <= 0.40, "…an OCCASIONAL thing (the owner: 'random occasions'), not the rule: between one visit in ten and two in five (chance %.2f, measured %.3f)" % [WorldState.DOOR_AJAR_CHANCE, rate])
	var here := _pattern(apt, 120)
	check(here.contains("1") and here.contains("0"), "…and it is neither always nor never (120 visits: %s…)" % here.substr(0, 40))
	var other := "12%s" % ("02" if not apt.ends_with("2") else "03")
	check(_pattern(other, 120) != here, "another flat of the floor has its own pattern")
	var seed_was: int = WorldState.master_seed
	WorldState.master_seed = seed_was + 1
	var other_seed := _pattern(apt, 120)
	WorldState.master_seed = seed_was
	check(other_seed != here, "another building (the seed shifts at every rest) has its own")
	WorldState.current_run = 2
	var other_run := _pattern(apt, 120)
	WorldState.current_run = 1
	check(other_run != here, "another run has its own")
	# the second roll: something comes
	for run in [1, 2, 3]:
		WorldState.current_run = run
		var came := 0
		for v in range(1, n + 1):
			if WorldState.ajar_lets_one_in(apt, v):
				came += 1
		var want: float = float(WorldState.AJAR_ENTRANT_CHANCE[run])
		var got := float(came) / float(n)
		check(absf(got - want) < 0.05, "run %d: something comes on %.3f of the open visits (the chance is %.2f x the descent ramp, 1.0 on floor 12)" % [run, got, want])
	WorldState.current_run = 1
	var quiet := 0
	var f28 := 0
	for v in range(1, n + 1):
		if WorldState.ajar_lets_one_in("2901", v):
			quiet += 1
		if WorldState.ajar_lets_one_in("2801", v):
			f28 += 1
	check(quiet == 0, "on floor 29 (descent ramp 0) nothing ever comes in (%d of %d)" % [quiet, n])
	check(absf(float(f28) / float(n) - 0.25 * float(WorldState.AJAR_ENTRANT_CHANCE[1])) < 0.04, "on floor 28 a quarter of the chance (%.3f against %.3f)" % [float(f28) / float(n), 0.25 * float(WorldState.AJAR_ENTRANT_CHANCE[1])])
	var lo := 999.0
	var hi := 0.0
	var steady := true
	for v in range(1, 501):
		var d: float = WorldState.ajar_entry_delay(apt, v)
		lo = minf(lo, d)
		hi = maxf(hi, d)
		if d != WorldState.ajar_entry_delay(apt, v):
			steady = false
	check(lo >= WorldState.AJAR_FIRST_DELAY and hi <= WorldState.AJAR_FIRST_DELAY + WorldState.AJAR_DELAY_SPREAD, "the wait before it comes is %.1f..%.1f s (the band is %.0f..%.0f)" % [lo, hi, WorldState.AJAR_FIRST_DELAY, WorldState.AJAR_FIRST_DELAY + WorldState.AJAR_DELAY_SPREAD])
	check(hi - lo > WorldState.AJAR_DELAY_SPREAD * 0.7 and steady, "…spread over the band, and the same every time for the same visit")
	check(lo >= MIN_WAIT, "…and never sooner than %.0f s: the player has time to get clear of the door, and to wonder, first (shortest %.1f s)" % [MIN_WAIT, lo])
	# off outside the real game's ordinary flats
	var never := func(label: String, id: String) -> void:
		var c := 0
		for v in range(1, 600):
			if WorldState.door_left_ajar(id, v):
				c += 1
		check(c == 0, "%s: no door is ever left open (%d of 599)" % [label, c])
	WorldState.follow_rule = false
	never.call("with the follow rule off (every older suite)", apt)
	WorldState.follow_rule = true
	WorldState.is_first_run = true
	never.call("on the tutorial run", apt)
	WorldState.is_first_run = false
	never.call("floor 30 (its own scripted corridor)", "3001")
	var shut_before: int = WorldState.get_door_state(apt)
	WorldState.set_door_state(apt, WorldState.DoorState.BREACHED)
	never.call("a breach flat (it has its own entrants)", apt)
	WorldState.set_door_state(apt, shut_before)
	check(WorldState.door_left_ajar(apt, _visit_where(apt, true, true)), "(and with everything as it was the same flat does leave one open)")


# --- visits, saving, forgetting ------------------------------------------------------------------------------------------------------------------------------------------------

func _test_visits_and_saving() -> void:
	print("[visits: a walk in rolls the door; the flag is saved and forgotten]")
	var apt := _setup()
	WorldState.door_visits.clear()
	WorldState.doors_ajar.clear()
	WorldState.flat_pending.clear()
	var agree := true
	var open_seen := false
	var shut_seen := false
	for v in range(1, 61):
		WorldState.note_door_entry(apt)
		var want: bool = WorldState.door_left_ajar(apt, v)
		if WorldState.door_is_ajar(apt) != want:
			agree = false
		if want:
			open_seen = true
		else:
			shut_seen = true
	check(int(WorldState.door_visits.get(apt, 0)) == 60, "every walk in is one visit (%d after 60)" % int(WorldState.door_visits.get(apt, 0)))
	check(agree, "after each walk in the door is ajar exactly when that visit's roll said so (and a shut visit puts a left-open door right again)")
	check(open_seen and shut_seen, "…and over those 60 visits it was both, so the check above is not vacuous")
	check(WorldState.flat_pending.is_empty(), "…with nothing on the floor to come, nothing is queued")
	WorldState.follow_rule = false
	var visits_before: int = int(WorldState.door_visits.get(apt, 0))
	var ajar_before: bool = WorldState.door_is_ajar(apt)
	WorldState.note_door_entry(apt)
	check(int(WorldState.door_visits.get(apt, 0)) == visits_before and WorldState.door_is_ajar(apt) == ajar_before, "with the follow rule off a walk in changes nothing")
	WorldState.follow_rule = true
	# saved with the run, and forgotten at the three places that wipe a run's building
	WorldState.doors_ajar = {"1203": true}
	WorldState.door_visits = {"1203": 4, "1204": 1}
	WorldState.save_game("res://scenes/building_floors.tscn", false)
	WorldState.doors_ajar = {}
	WorldState.door_visits = {}
	WorldState.load_game()
	check(WorldState.doors_ajar.has("1203") and not WorldState.doors_ajar.has("1204") and WorldState.doors_ajar.size() == 1, "the flag survives a save and a load (%s)" % str(WorldState.doors_ajar))
	check(int(WorldState.door_visits.get("1203", 0)) == 4 and int(WorldState.door_visits.get("1204", 0)) == 1 and WorldState.door_visits.size() == 2, "…and so do the visit counts (%s)" % str(WorldState.door_visits))
	WorldState.doors_ajar = {"1203": true}
	WorldState.door_visits = {"1203": 4}
	WorldState.shift_building()
	check(WorldState.doors_ajar.is_empty() and WorldState.door_visits.is_empty(), "a rest (the building shifts) forgets them: the hours that passed shut every door")
	WorldState.doors_ajar = {"1203": true}
	WorldState.door_visits = {"1203": 4}
	WorldState.advance_run()
	check(WorldState.doors_ajar.is_empty() and WorldState.door_visits.is_empty(), "the next character finds every door shut")
	WorldState.doors_ajar = {"1203": true}
	WorldState.door_visits = {"1203": 4}
	WorldState.new_game()
	check(WorldState.doors_ajar.is_empty() and WorldState.door_visits.is_empty(), "a new game starts with none")
	# a lint: the maintenance room's door never rolls (it is a safe room: always open, nothing wanders into it)
	var src := FileAccess.get_file_as_string("res://scripts/door.gd")
	var at := src.find("func _step_through")
	var body := src.substr(at, 700) if at >= 0 else ""
	check(body.contains("note_door_entry") and body.contains("not is_maintenance"), "door.gd rolls the door only for an ordinary flat's door, never the maintenance room's (a lint of the source)")


# --- the door the corridor draws -----------------------------------------------------------------------------------------------------------------------------------------------

func _test_the_door() -> void:
	print("[the door: ajar = a hand's width open and no latch; shut = closed and latched, as it always was]")
	var apt := _setup(7200)
	WorldState.exit_spawn_x = 0.0
	var bf = await _corridor()
	var door = bf.get_node("apartment0%s" % apt.substr(apt.length() - 1))
	check(door.apartment_id == apt, "(setup) the corridor's door of the flat (%s)" % door.apartment_id)
	check(DoorScript.AJAR_FRAME > 0 and DoorScript.AJAR_FRAME < DoorScript.DOOR_FRAMES - 1, "the ajar frame (%d) is between closed (0) and open (%d)" % [DoorScript.AJAR_FRAME, DoorScript.DOOR_FRAMES - 1])
	WorldState.doors_ajar.erase(apt)
	door._apply_door_style()
	check(door.door_sprite.frame == 0, "a door that was not left open is drawn shut")
	WorldState.doors_ajar[apt] = true
	door._apply_door_style()
	check(door.door_sprite.frame == DoorScript.AJAR_FRAME, "a door the player left open is drawn ajar (frame %d)" % door.door_sprite.frame)
	# the player comes out: the door swings from open ...
	door.sfx_player.stream = null
	door.close_behind()
	await _frames(70)
	check(door.door_sprite.frame == DoorScript.AJAR_FRAME, "…and stops ajar (frame %d), it does not swing shut" % door.door_sprite.frame)
	check(door.sfx_player.stream != DoorScript.LATCH_STREAM, "…with no latch: the quiet is the tell")
	WorldState.doors_ajar.erase(apt)
	door._apply_door_style()
	door.sfx_player.stream = null
	door.close_behind()
	await _frames(70)
	check(door.door_sprite.frame == 0, "a door that is shut swings shut (frame %d)" % door.door_sprite.frame)
	check(door.sfx_player.stream == DoorScript.LATCH_STREAM, "…and latches, as it always did")
	# a wrecked door is never drawn ajar, and the maintenance room's never is
	WorldState.doors_ajar[apt] = true
	door.is_maintenance = true
	check(not door._left_ajar(), "the maintenance room's door is never ajar")
	door.is_maintenance = false
	check(door._left_ajar(), "(and an ordinary flat's door is, once the player left it open)")
	WorldState.doors_ajar.erase(apt)
	bf.free()
	await get_tree().process_frame
	# the real call path: the player comes OUT of a flat they left open, the corridor builds, the door is ajar
	var door_x: float = 0.0
	var probe = await _corridor()
	door_x = probe.get_node("apartment0%s" % apt.substr(apt.length() - 1)).global_position.x
	probe.free()
	await get_tree().process_frame
	WorldState.doors_ajar[apt] = true
	WorldState.exit_spawn_x = door_x
	var bf2 = await _corridor()
	await _frames(70)
	var door2 = bf2.get_node("apartment0%s" % apt.substr(apt.length() - 1))
	check(door2.door_sprite.frame == DoorScript.AJAR_FRAME, "coming out of a flat left open, the corridor builds with its door ajar (frame %d)" % door2.door_sprite.frame)
	bf2.free()
	await get_tree().process_frame
	WorldState.doors_ajar.erase(apt)
	WorldState.exit_spawn_x = 0.0
	WorldState.god_mode = false


# --- who may wander in ---------------------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_the_capture() -> void:
	print("[the capture: only the nearest idle thing of the floor's own slots, within reach, and only through an open door]")
	var got: Dictionary = await _corridor_with(3, 7800)
	check(not got.is_empty(), "(setup) a corridor with three standards of its own slots")
	if got.is_empty():
		return
	var bf = got["bf"]
	var apt: String = got["apt"]
	var cands: Array = got["cands"]
	var door_x := 560.0
	WorldState.exit_spawn_x = door_x
	var origins: Array = []
	for i in range(3):
		var z = cands[i]
		z.state = "idle"
		z.prey = null
		z.global_position.x = door_x + 100.0 + 140.0 * float(i)            # the first is the nearest
		origins.append(WorldState.flat_follow_origin(z))
	var everyone: Array = []                                                   # EVERY enemy of the corridor, not only the three laid out above: the floor's other kinds (a Bloated) may wander in too
	var states_before: Array = []
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z):
			everyone.append(z)
			states_before.append(str(z.get("state")))
	var v_in := _visit_where(apt, true, true)
	var v_none := _visit_where(apt, true, false)
	var v_shut := _visit_where(apt, false, false)
	check(v_in > 0 and v_none > 0 and v_shut > 0, "(setup) a visit where it comes (%d), one where the door is open and nothing comes (%d), one where it is shut (%d)" % [v_in, v_none, v_shut])
	var pos_before: Dictionary = WorldState.zombie_positions.duplicate(true)
	var away_before: int = WorldState.followed_away.size()
	# the door is left open and something comes: the nearest
	WorldState.flat_pending.clear()
	WorldState.door_visits[apt] = v_in - 1
	WorldState.note_door_entry(apt)
	check(WorldState.door_is_ajar(apt) and WorldState.flat_pending.size() == 1, "an open door and a roll that says something comes: ONE record is queued (%d)" % WorldState.flat_pending.size())
	if WorldState.flat_pending.size() == 1:
		var rec: Dictionary = WorldState.flat_pending[0]
		check(str(rec.get("origin", "")) == str(origins[0]), "…the NEAREST one (%s, 100 px from the door; the others stand 240 and 380 away)" % str(rec.get("origin", "")))
		check(bool(rec.get("ajar", false)) and str(rec.get("kind", "")) == "standard", "…marked as a wanderer (not a chaser) and of its own kind")
		check(float(rec.get("delay", 0.0)) >= WorldState.AJAR_FIRST_DELAY and float(rec.get("delay", 0.0)) <= WorldState.AJAR_FIRST_DELAY + WorldState.AJAR_DELAY_SPREAD and float(rec.get("delay", 0.0)) >= MIN_WAIT, "…that comes after a wait (%.1f s)" % float(rec.get("delay", 0.0)))
		check(int(rec.get("hp", 0)) == int(cands[0].current_hp), "…as hurt as it is (hp %d)" % int(rec.get("hp", 0)))
	check(WorldState.zombie_positions == pos_before and WorldState.followed_away.size() == away_before, "…and the corridor is not touched by it (it is torn down the ordinary way as the player steps in)")
	check(is_instance_valid(cands[0]) and not cands[0].is_queued_for_deletion() and is_equal_approx(cands[0].global_position.x, door_x + 100.0), "…and the body in it stands where it stood")
	# a shut door lets nothing in
	WorldState.flat_pending.clear()
	WorldState.door_visits[apt] = v_shut - 1
	WorldState.note_door_entry(apt)
	check(not WorldState.door_is_ajar(apt) and WorldState.flat_pending.is_empty(), "a door that is shut lets nothing in, whoever stands near it")
	# open but nothing comes
	WorldState.flat_pending.clear()
	WorldState.door_visits[apt] = v_none - 1
	WorldState.note_door_entry(apt)
	check(WorldState.door_is_ajar(apt) and WorldState.flat_pending.is_empty(), "an open door is only a chance: the second roll said no, so nothing comes")
	# a floor that is all chasing, or hurt, or down: no one wanders
	for z in everyone:
		z.state = "chase"
	WorldState.flat_pending.clear()
	WorldState.door_visits[apt] = v_in - 1
	WorldState.note_door_entry(apt)
	check(WorldState.flat_pending.is_empty(), "nothing idle on the floor (every one of the %d is on someone): nothing comes (a chaser is a follower's business)" % everyone.size())
	for i in range(everyone.size()):
		everyone[i].state = states_before[i]
	# one already on the way in (a chaser) is not taken twice
	WorldState.flat_pending.clear()
	WorldState.flat_pending.append({"origin": str(origins[0]), "kind": "standard", "hp": 3, "delay": 0.5})
	WorldState.door_visits[apt] = v_in - 1
	WorldState.note_door_entry(apt)
	check(WorldState.flat_pending.size() == 2 and str(WorldState.flat_pending[1].get("origin", "")) == str(origins[1]), "one already coming in as a chaser is not sent twice: the next nearest comes instead")
	# out of reach
	WorldState.flat_pending.clear()
	for z in everyone:
		z.global_position.x = door_x + WorldState.AJAR_REACH + 60.0
	WorldState.door_visits[apt] = v_in - 1
	WorldState.note_door_entry(apt)
	check(WorldState.flat_pending.is_empty(), "everything beyond %.0f px of the door is too far to come (%.0f; %d of them)" % [WorldState.AJAR_REACH, WorldState.AJAR_REACH + 60.0, everyone.size()])
	cands[1].global_position.x = door_x + WorldState.AJAR_REACH - 60.0
	WorldState.door_visits[apt] = v_in - 1
	WorldState.note_door_entry(apt)
	check(WorldState.flat_pending.size() == 1 and str(WorldState.flat_pending[0].get("origin", "")) == str(origins[1]), "…and one inside it comes (%.0f px)" % (WorldState.AJAR_REACH - 60.0))
	# the candidate rules, one at a time
	WorldState.flat_pending.clear()
	var z0 = cands[0]
	z0.global_position.x = door_x + 100.0
	check(WorldState.ajar_candidate(z0, apt) == str(origins[0]), "a standing standard of this floor's own slots is a candidate")
	z0.state = "chase"
	check(WorldState.ajar_candidate(z0, apt) == "", "one on someone is not")
	z0.state = "idle"
	WorldState.followed_away[str(origins[0])] = true
	check(WorldState.ajar_candidate(z0, apt) == "", "one already out of its slot (following someone) is not")
	WorldState.followed_away.erase(str(origins[0]))
	var key0 := WorldState.flat_follow_key(apt, str(origins[0]), "standard")
	WorldState.zombie_positions[key0] = {"x": 300.0, "y": 370.0}
	check(WorldState.ajar_candidate(z0, apt) == "", "one that is already in the flat (a record under the flat's key) is not")
	WorldState.zombie_positions.erase(key0)
	WorldState.killed_zombies[key0] = true
	check(WorldState.ajar_candidate(z0, apt) == "", "one this flat has already killed is not")
	WorldState.killed_zombies.erase(key0)
	var foreign = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	foreign.spawn_key = "11:500:370"
	check(WorldState.ajar_candidate(foreign, apt) == "", "one from another floor's slot has no corridor here to be set down in again: not")
	foreign.free()
	check(WorldState.ajar_candidate(z0, apt) == str(origins[0]), "(and with everything as it was it is a candidate again)")
	bf.free()
	await get_tree().process_frame
	WorldState.flat_pending.clear()
	WorldState.exit_spawn_x = 0.0
	WorldState.god_mode = false


# --- the flat ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

## An ordinary flat whose front door is on the `want` side ("left" / "right"), with the real game's rules on: its id, "" = none within 60 seeds.
func _setup_side(want: String, seed_from: int) -> String:
	for s in range(seed_from, seed_from + 60):
		if _setup(s) == "":
			continue
		for c in range(1, 6):
			var id := "%d0%d" % [12, c]
			if WorldState.flat_follow_allowed(id) and WorldState.get_entrance_side(id) == want:
				return id
	return ""


func _test_the_room() -> void:
	print("[the flat: the latch cue, the wanderers' own clock, the way it comes in - once for a door on the left, once for a door on the right]")
	for side in ["left", "right"]:
		print("  -- the front door on the %s --" % side)
		await _the_room_for(side)


func _the_room_for(side: String) -> void:
	var apt := _setup_side(side, 7100)
	check(apt != "", "(setup) an ordinary flat with its door on the %s (%s)" % [side, apt])
	if apt == "":
		return
	WorldState.exit_spawn_x = 560.0
	var room = await _room(apt)
	var door = room.get_node("Area2D")
	var pl = room.get_node("Player")
	var inward: float = 1.0 if WorldState.get_entrance_side(apt) == "left" else -1.0
	# the latch, heard from the doorway a moment after the player comes in - and NOT on the visits the door is left open
	WorldState.doors_ajar.erase(apt)
	check(room._latch_cue_due(), "a shut door: the latch is heard from the doorway after the player walks in")
	WorldState.doors_ajar[apt] = true
	check(not room._latch_cue_due(), "…a door left open has no latch (the missing sound is the tell)")
	WorldState.doors_ajar.erase(apt)
	WorldState.follow_rule = false
	check(not room._latch_cue_due(), "…with the follow rule off (every older suite) there is no new sound")
	WorldState.follow_rule = true
	room._arrived_by_door = false
	check(not room._latch_cue_due(), "…and none for a player who did not come in by the door (the balcony)")
	room._arrived_by_door = true
	var players_before := 0
	for c in room.get_children():
		if c is AudioStreamPlayer2D:
			players_before += 1
	room._door_latch_cue()
	var latches := 0
	for c in room.get_children():
		if c is AudioStreamPlayer2D and c.stream == room.LATCH_CUE:
			latches += 1
	check(latches == 1, "the cue plays the latch once, at the door (%d)" % latches)
	WorldState.doors_ajar[apt] = true
	room._door_latch_cue()
	var latches2 := 0
	for c in room.get_children():
		if c is AudioStreamPlayer2D and c.stream == room.LATCH_CUE:
			latches2 += 1
	check(latches2 == latches, "…and not at all when the door is ajar")
	WorldState.doors_ajar.erase(apt)
	# routing: a wanderer waits on its own clock, a chaser on the chasers'
	var rec_ajar := {"origin": "12:380:370", "kind": "standard", "hp": 3, "delay": 9.0, "ajar": true}
	var rec_chase := {"origin": "12:420:370", "kind": "standard", "hp": 3, "delay": 0.4}
	var rec_big := {"origin": "12:430:370", "kind": "big", "hp": 9, "delay": 1.0, "ajar": true}
	room._plan_flat_followers([rec_ajar, rec_chase, rec_big])
	check(room._ajar_todo.size() == 1 and str(room._ajar_todo[0]["origin"]) == "12:380:370", "a record marked ajar waits on the wanderers' clock (%d)" % room._ajar_todo.size())
	check(room._follow_todo.size() == 1 and str(room._follow_todo[0]["origin"]) == "12:420:370", "…a chaser on the chasers' (%d)" % room._follow_todo.size())
	check(room._ajar_todo.size() + room._follow_todo.size() == 2, "…and a kind that never follows (the big) is in neither")
	# the clock: stopped at the door, running once the player is clear
	pl.global_position.x = door.global_position.x + inward * 40.0
	room._ajar_clock = 0.0
	room._ajar_tick(5.0)
	check(is_zero_approx(room._ajar_clock), "the wanderers' clock does not run while the player stands at the door (%.1f)" % room._ajar_clock)
	pl.global_position.x = door.global_position.x + inward * (room.ENTRANT_FAR - 10.0)
	room._ajar_tick(5.0)
	check(is_zero_approx(room._ajar_clock), "…nor just inside ENTRANT_FAR (%.0f px)" % room.ENTRANT_FAR)
	pl.global_position.x = door.global_position.x + inward * (room.ENTRANT_FAR + 30.0)
	room._ajar_tick(5.0)
	check(is_equal_approx(room._ajar_clock, 5.0), "…it runs once they are clear (%.1f s)" % room._ajar_clock)
	HUD.feedback_label.text = "(nothing said)"
	room._ajar_tick(3.0)
	check(room._ajar_todo.size() == 1 and _by_key(room, WorldState.flat_follow_key(apt, "12:380:370", "standard")) == null, "…and at 8 s of a 9 s wait nothing has come yet")
	WorldState.zombie_positions["12:380:370"] = {"x": 700.0, "y": 370.0}           # (what the corridor remembers of it as it is torn down)
	room._ajar_tick(1.5)
	var key := WorldState.flat_follow_key(apt, "12:380:370", "standard")
	var z = _by_key(room, key)
	check(z != null and room._ajar_todo.is_empty(), "at 9 s it comes in through the door")
	if z != null:
		check(z.is_follower and z.has_meta("_door_entrant"), "…a door entrant (the walls let it in)")
		check(WorldState.followed_away.has("12:380:370") and not WorldState.zombie_positions.has("12:380:370"), "…its corridor slot is empty now (no second copy out there)")
		var peek_x: float = door.global_position.x + inward * WorldState.AJAR_PEEK
		check(str(z.mind) == "investigate" and is_equal_approx(float(z.mind_x), peek_x), "…unaware: it comes to look %.0f px inside (mind %s, looking at x %.0f; the door is at %.0f)" % [WorldState.AJAR_PEEK, str(z.mind), float(z.mind_x), door.global_position.x])
		check(z._alert_positional, "…on a noise it half heard, not locked on the player")
		check(HUD.feedback_label.text == "(nothing said)", "…and nothing is said on the screen: the player is to find out for themselves")
		z.free()
	# the chasers still announce themselves
	room._follow_clock = 0.0
	pl.global_position.x = door.global_position.x + inward * (room.ENTRANT_FAR + 30.0)
	room._followers_tick(1.0)
	check(HUD.feedback_label.text == "Something followed you in.", "(a chaser's arrival still says so)")
	for e in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(e) and room.is_ancestor_of(e):
			e.free()
	room.queue_free()
	await _frames(2)
	WorldState.zombie_positions.clear()
	WorldState.followed_away.clear()
	WorldState.exit_spawn_x = 0.0
	WorldState.god_mode = false


# --- the whole of it --------------------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_a_wanderer_peeks_and_leaves() -> void:
	print("[end to end: a door left open, something wanders in, looks, goes back out - or sees the player]")
	var got: Dictionary = await _corridor_with(1, 7900)
	check(not got.is_empty(), "(setup) a corridor with a standard of its own slots")
	if got.is_empty():
		return
	var bf = got["bf"]
	var apt: String = got["apt"]
	var z0 = got["cands"][0]
	var origin: String = WorldState.flat_follow_origin(z0)
	var door_x: float = bf.get_node("apartment0%s" % apt.substr(apt.length() - 1)).global_position.x
	WorldState.exit_spawn_x = door_x
	z0.state = "idle"
	z0.prey = null
	z0.global_position.x = clampf(door_x + 150.0, 270.0, 1100.0)
	var v := _visit_where(apt, true, true)
	WorldState.door_visits[apt] = v - 1
	WorldState.flat_pending.clear()
	WorldState.note_door_entry(apt)
	check(WorldState.flat_pending.size() == 1 and str(WorldState.flat_pending[0].get("origin", "")) == origin, "the player steps in and leaves the door open: the standard 150 px away is queued")
	bf.free()                                           # the corridor is torn down as the scene changes
	await get_tree().process_frame
	var room = await _room(apt)
	var door = room.get_node("Area2D")
	var inward: float = 1.0 if WorldState.get_entrance_side(apt) == "left" else -1.0
	var pl = room.get_node("Player")
	pl.global_position.x = (room.wall_foot_right - 40.0) if inward > 0.0 else (room.wall_foot_left + 40.0)
	check(room._ajar_todo.size() == 1, "(setup) the flat has a wanderer on its clock (%d)" % room._ajar_todo.size())
	room._ajar_tick(float(room._ajar_todo[0]["delay"]) + 0.5)
	var key := WorldState.flat_follow_key(apt, origin, "standard")
	var z = _by_key(room, key)
	check(z != null, "after its wait it is in the doorway")
	if z != null:
		var turned := false
		var f := 0
		while f < 1800 and is_instance_valid(z) and not z.is_queued_for_deletion():
			await get_tree().physics_frame
			f += 1
			if is_instance_valid(z) and str(z.mind) == "leave":
				turned = true
		check(turned, "with nobody in sight it looks about and then turns for the door")
		check(not is_instance_valid(z) or z.is_queued_for_deletion(), "…and goes back out: gone from the flat after %.1f s" % (float(f) / 60.0))
		check(WorldState.zombie_positions.has(origin) and not WorldState.followed_away.has(origin), "…standing in the corridor again, its slot back")
		if WorldState.zombie_positions.has(origin):
			var gap := absf(float(WorldState.zombie_positions[origin]["x"]) - door_x)
			check(gap >= WorldState.FLAT_EXIT_CLEAR_MIN and gap <= WorldState.FLAT_EXIT_CLEAR_MAX, "…%.0f px from the door: near, not right outside" % gap)
	room.free()
	await get_tree().process_frame
	# one that sees the player is a threat
	WorldState.zombie_positions.clear()
	WorldState.followed_away.clear()
	WorldState.flat_pending.clear()
	WorldState.flat_pending.append({"origin": origin, "kind": "standard", "hp": 3, "delay": 0.2, "ajar": true})
	WorldState.exit_spawn_x = door_x
	var room2 = await _room(apt)
	var door2 = room2.get_node("Area2D")
	var inward2: float = 1.0 if WorldState.get_entrance_side(apt) == "left" else -1.0
	var pl2 = room2.get_node("Player")
	pl2.global_position.x = door2.global_position.x + inward2 * (WorldState.AJAR_PEEK + 60.0)       # standing where it comes to look
	pl2.velocity = Vector2.ZERO
	room2._ajar_clock = 0.0
	WorldState.zombie_positions[origin] = {"x": 700.0, "y": 370.0}
	room2._ajar_todo.clear()
	room2._ajar_todo.append({"origin": origin, "kind": "standard", "hp": 3, "delay": 0.0, "ajar": true})
	room2._ajar_clock = 1.0
	# (the clock only runs once the player is clear of the door: 210 px in is clear)
	room2._ajar_tick(0.1)
	var z2 = _by_key(room2, key)
	check(z2 != null, "(setup) a wanderer comes in on a player standing where it comes to look")
	if z2 != null:
		var chased := false
		var g := 0
		while g < 900 and is_instance_valid(z2) and not z2.is_queued_for_deletion():
			await get_tree().physics_frame
			g += 1
			if is_instance_valid(z2) and (str(z2.state) == "chase" or str(z2.state) == "attack"):
				chased = true
				break
		check(chased, "one that finds the player there is on them (after %.1f s; state %s, mind '%s')" % [float(g) / 60.0, str(z2.state) if is_instance_valid(z2) else "gone", str(z2.mind) if is_instance_valid(z2) else ""])
		check(is_instance_valid(z2) and str(z2.mind) != "leave", "…and it is not walking out")
	room2.free()
	await get_tree().process_frame
	WorldState.zombie_positions.clear()
	WorldState.followed_away.clear()
	WorldState.flat_pending.clear()
	WorldState.exit_spawn_x = 0.0
	WorldState.god_mode = false
