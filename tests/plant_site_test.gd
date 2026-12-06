extends Node

# Headless test for WHERE THE BULB STANDS and THE MOLOTOV PARTS LYING FOR IT (round 51e / 51f; owner 2026-12-06 "Wire it all yeah": "Bulb only from floor 12 down"; "make sure that Molotov parts are on the floor,
# at least two of each part in case they are spawning in apartments on the other side of the large one ... obviously don't make it too easy to find and put together"; "Pod also higher up, rare at the top, commoner lower").
# scripts/plant_sites.gd + building_floors.gd (`_spawn_bulb`, the keep-out, `lay_parts`) + world_state.gd (`plant_rule`, `dev_bulb`, `bulb_sites`, the Pod's table).
# Every check can fail, and the numbers each rule is held to come from the REAL scene (the stair spawns, the doors, the Bulb's body), not from the script under test: the decision is run over many seeds, floors and runs,
# each exclusion (haven, husk, boss, survivor) has a control floor that has a Bulb, the real floor is built (live, and as a stair pan's backdrop), the real player walks to every part and is stopped by the real Bulb.
#   godot --headless res://tests/plant_site_test.tscn

const BULB := "res://scenes/enemy_zombie_bulb.tscn"
const STANDARD := "res://scenes/enemy_zombie_standard.tscn"
const BIG := "res://scenes/enemy_zombie_big.tscn"
const FLOORS := "res://scenes/building_floors.tscn"
const FloorsScript := preload("res://scripts/building_floors.gd")      # its constants only: the stair spawns
const BulbScript := preload("res://scripts/enemy_zombie_bulb.gd")

# Written out here on purpose (the recipe is scripts/crafting.gd "molotov": an Empty Bottle + Torn Clothes): the test must not read the answer from the script it checks.
const BOTTLE := "024"
const CLOTH := "009"
const PLAYER_HALF := 13.0                     # the player's capsule radius
const LIFT_X := 1029.5                        # building_floors.tscn: the elevator
const MAINT_X := 929.0                        # the maintenance door (every third floor)

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== Plant site test ===")
	_test_off_by_default()
	_test_rules()
	_test_chance_by_run()
	_test_each_floor_and_run_rolls_for_itself()
	_test_spot_geometry()
	_test_exclusions()
	_test_decision_is_kept()
	_test_parts_plan()
	await _test_keep_out_on_a_real_floor()
	await _test_the_floor_has_its_bulb()
	await _test_parts_on_the_floor()
	await _test_reach_and_wall()
	_fresh()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# --- helpers ---------------------------------------------------------------------------------------------------------------------------------------------------------

func _fresh(run: int = 1) -> void:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = false
	WorldState.plant_rule = false
	WorldState.dev_bulb = -1
	WorldState.survivor_rule = false
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.current_run = run
	WorldState.current_floor = 7


func _seed(i: int) -> int:
	return 9173 * (i + 1) + 17


## Re-roll the building and ask afresh: this floor's Bulb x under this master seed (-1.0 = none).
func _decide(f: int, s: int) -> float:
	WorldState.master_seed = s
	WorldState.bulb_sites.clear()
	return PlantSites.bulb_x(f)


## Where a descent steps off the stair on this floor (the real spawn constants), and where a climb from below does.
func _arrival_x(f: int) -> float:
	return FloorsScript.SPAWN_LEFT_BOTTOM.x if WorldState.stair_down_side(f) == "right" else FloorsScript.SPAWN_RIGHT_BOTTOM.x


func _top_x(f: int) -> float:
	return FloorsScript.SPAWN_LEFT_TOP.x if WorldState.stair_down_side(f) == "left" else FloorsScript.SPAWN_RIGHT_TOP.x


func _body_radius(scene: String) -> float:
	var z = load(scene).instantiate()
	var cs = z.get_node("CollisionShape2D")
	var r: float = 0.0
	if cs.shape is RectangleShape2D:
		r = cs.shape.size.x * 0.5
	else:
		r = float(cs.shape.radius)
	z.free()
	return r


## Build the real corridor for floor `f` (live, or as a stair pan's passive backdrop), the player arriving down the stair.
func _build(f: int, passive: bool = false) -> Node:
	WorldState.current_floor = f
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	WorldState.seed_floor_door_states(f)
	var bf = load(FLOORS).instantiate()
	if passive:
		bf.passive = true
		bf.setup_floor = f
	add_child(bf)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return bf


func _drop(bf: Node) -> void:
	bf.free()
	await get_tree().process_frame


func _bulbs(bf: Node) -> Array:
	var out: Array = []
	for z in get_tree().get_nodes_in_group("bulb"):
		if is_instance_valid(z) and bf.is_ancestor_of(z):
			out.append(z)
	return out


## The spawn keys of this floor's ordinary dead (not the Bulb).
func _zombie_keys(bf: Node) -> Array:
	var out: Array = []
	for z in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(z) and bf.is_ancestor_of(z) and not z.is_in_group("bulb"):
			out.append(str(z.spawn_key))
	out.sort()
	return out


func _key_x(k: String) -> float:
	return k.split(":")[1].to_float()


## The parts on this floor's corridor floor: the drop nodes carrying a bottle or a rag.
func _part_nodes(bf: Node) -> Array:
	var out: Array = []
	for n in bf.get_children():
		if "item_id" in n and (str(n.item_id) == BOTTLE or str(n.item_id) == CLOTH):
			out.append(n)
	return out


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


# --- the rules -------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_off_by_default() -> void:
	print("[off by default: a plain new_game() meets no Bulb]")
	_fresh()
	check(not WorldState.plant_rule and WorldState.dev_bulb == -1, "a plain new_game() has the plant rule off and no override")
	var src: String = FileAccess.get_file_as_string("res://scripts/game.gd")
	check(src.contains("WorldState.plant_rule = true"), "the real Game.new_game() turns the plant rule on")
	check(src.find("WorldState.plant_rule = true") < src.find("WorldState.new_game()"), "...BEFORE the world is dealt (the floors read it)")
	var any := 0
	for f in range(0, 31):
		if PlantSites.bulb_x(f) >= 0.0:
			any += 1
	check(any == 0, "...so no floor from 0 to 30 has a Bulb (%d do)" % any)
	check(WorldState.bulb_sites.is_empty(), "...and nothing is remembered while the rule is off")
	check(PlantSites.lay_parts(7, FLOORS).is_empty(), "...and no parts are laid")
	WorldState.plant_rule = true
	WorldState.dev_bulb = 0
	any = 0
	for i in range(30):
		for f in range(2, 13):
			if _decide(f, _seed(i)) >= 0.0:
				any += 1
	check(any == 0, "dev_bulb 0 is NEVER, even with the rule on (%d floors had one)" % any)
	WorldState.dev_bulb = -1
	any = 0
	for i in range(60):
		for f in range(2, 13):
			if _decide(f, _seed(i)) >= 0.0:
				any += 1
	check(any > 0, "(control) with the rule on and no override, the chance does put Bulbs on floors (%d of 660 floors)" % any)


func _test_rules() -> void:
	print("[the rules: floors 12..2 and nothing else holds the floor]")
	var wrong := 0
	var missing := 0
	var held := 0
	var boss_floors := 0
	var seen_floor := {}
	for run in [1, 2, 3]:
		_fresh(run)
		WorldState.dev_bulb = 1
		for i in range(30):
			var s := _seed(i)
			for f in range(0, 31):
				var x := _decide(f, s)
				var in_band: bool = f >= 2 and f <= 12
				var free: bool = not WorldState.haven_floor(f) and not WorldState.is_floor_charred(f) and not WorldState.floor_has_boss(f)
				if in_band and WorldState.floor_has_boss(f):
					boss_floors += 1
				if x >= 0.0:
					held += 1
					seen_floor[f] = true
					if not (in_band and free):
						wrong += 1
				elif in_band and free:
					missing += 1
	check(wrong == 0, "no Bulb outside floors 12..2, none on a haven / husk / boss floor (%d wrong of %d)" % [wrong, held])
	check(missing == 0, "...and every free floor from 12 to 2 has one when the chance is forced (%d missing)" % missing)
	check(held > 400, "(the sample is real: %d Bulb floors)" % held)
	check(boss_floors > 0, "(control) the sample holds boss floors, so the no-boss rule had something to refuse (%d)" % boss_floors)
	check(seen_floor.has(12) and seen_floor.has(2), "floor 12 (the top of the band) and floor 2 (the bottom) both hold one")
	check(not seen_floor.has(13) and not seen_floor.has(1) and not seen_floor.has(30) and not seen_floor.has(0), "floors 13, 1 (the last step into the lobby), 30 and 0 never do")
	var any_high := 0
	for f in seen_floor:
		if int(f) > 12:
			any_high += 1
	check(any_high == 0, "no floor above 12 anywhere in the sample")


func _test_chance_by_run() -> void:
	print("[the chance per floor, by run]")
	check(PlantSites.CHANCE.size() == 3 and float(PlantSites.CHANCE[0]) < float(PlantSites.CHANCE[1]) and float(PlantSites.CHANCE[1]) < float(PlantSites.CHANCE[2]), "the plant spreads as the day wears on: run 1 < run 2 < run 3 (%s)" % str(PlantSites.CHANCE))
	check(float(PlantSites.CHANCE[0]) > 0.0 and float(PlantSites.CHANCE[2]) < 0.6, "no run is empty and none is a wall of them")
	for run in [1, 2, 3]:
		_fresh(run)
		WorldState.plant_rule = true
		var free_n := 0
		var has_n := 0
		for i in range(1300):
			WorldState.master_seed = 31 * i + 5
			WorldState.bulb_sites.clear()
			for f in [4, 5]:
				if PlantSites.site_free(f):
					free_n += 1
					if PlantSites.bulb_x(f) >= 0.0:
						has_n += 1
		var rate: float = float(has_n) / float(maxi(free_n, 1))
		var want: float = float(PlantSites.CHANCE[run - 1])
		check(free_n > 1500 and absf(rate - want) < 0.04, "run %d: %.3f of the free floors hold one, the table says %.2f (%d / %d)" % [run, rate, want, has_n, free_n])


func _test_each_floor_and_run_rolls_for_itself() -> void:
	print("[each floor and each run rolls for itself]")
	# Found by the mutation run (round 51e): a decision seeded without the floor, or without the run, still passed every other check - the rate by run and the geometry hold either way.
	var seeds_n := 60
	# (1) one building: its free floors are not all-or-nothing (with the floor left out of the seed they all roll the SAME number)
	_fresh(3)
	WorldState.plant_rule = true
	var mixed := 0
	for i in range(seeds_n):
		WorldState.master_seed = _seed(300 + i)
		WorldState.bulb_sites.clear()
		var free_n := 0
		var has_n := 0
		for f in range(2, 13):
			if PlantSites.site_free(f):
				free_n += 1
				if PlantSites.bulb_x(f) >= 0.0:
					has_n += 1
		if has_n > 0 and has_n < free_n:
			mixed += 1
	check(mixed >= seeds_n / 2, "one building's floors roll for themselves: %d of %d buildings hold a Bulb on some of their free floors and not on others" % [mixed, seeds_n])
	# (2) one floor, run 1 against run 2: a floor that held one in the morning and not in the afternoon happens (with the run left out of the seed the rolls are the same number and the sets only grow)
	_fresh(1)
	WorldState.plant_rule = true
	var pairs := 0
	var lost := 0
	var gained := 0
	for i in range(seeds_n):
		WorldState.master_seed = _seed(500 + i)
		for f in range(2, 13):
			var present := {}
			for run in [1, 2]:
				WorldState.current_run = run
				WorldState.bulb_sites.clear()
				if PlantSites.site_free(f):
					present[run] = PlantSites.bulb_x(f) >= 0.0
			if present.size() == 2:
				pairs += 1
				if present[1] and not present[2]:
					lost += 1
				if present[2] and not present[1]:
					gained += 1
	check(pairs > 300 and lost > 0 and gained > 0, "each run rolls afresh: of %d floors, %d held one in run 1 and not in run 2, %d the other way round" % [pairs, lost, gained])
	# (3) the spot too: forced onto a floor with four spots, the three runs do not all choose the same one
	WorldState.dev_bulb = 1
	var total := 0
	var agree := 0
	for i in range(seeds_n):
		WorldState.master_seed = _seed(700 + i)
		var xs: Array = []
		for run in [1, 2, 3]:
			WorldState.current_run = run
			WorldState.bulb_sites.clear()
			xs.append(PlantSites.bulb_x(6))
		if float(xs[0]) >= 0.0 and float(xs[1]) >= 0.0 and float(xs[2]) >= 0.0:
			total += 1
			if xs[0] == xs[1] and xs[1] == xs[2]:
				agree += 1
	check(total >= 20 and agree <= total / 3, "...and so does the spot: of %d buildings whose floor 6 held one in all three runs, %d chose the same of its four spots every time (a fair choice agrees about 1 in 16)" % [total, agree])
	WorldState.dev_bulb = -1


func _test_spot_geometry() -> void:
	print("[the spot: between two doors, a whole fan from the stair you arrive by]")
	var r_bulb := _body_radius(BULB)
	var burst: float = BulbScript.BURST_RANGE
	var bad_door := 0
	var bad_arrive := 0
	var bad_top := 0
	var bad_lift := 0
	var bad_span := 0
	var n := 0
	var spots := {}
	for run in [1, 2, 3]:
		_fresh(run)
		WorldState.dev_bulb = 1
		for i in range(30):
			for f in range(2, 13):
				var bx := _decide(f, _seed(i))
				if bx < 0.0:
					continue
				n += 1
				spots[bx] = true
				for apt in WorldState.APARTMENT_X:
					if absf(bx - float(WorldState.APARTMENT_X[apt])) < r_bulb + PLAYER_HALF:
						bad_door += 1                  # a player stepping out of that flat is put at the door's x: inside the body
				if absf(bx - LIFT_X) < r_bulb + PLAYER_HALF or absf(bx - MAINT_X) < r_bulb + PLAYER_HALF:
					bad_lift += 1
				if absf(bx - _arrival_x(f)) < burst + 30.0:
					bad_arrive += 1                    # the ring of globs would reach the arrival point
				if absf(bx - _top_x(f)) < burst + 15.0:
					bad_top += 1                       # arriving from below would walk into the burst range
				if bx < 265.0 or bx > 1105.0:
					bad_span += 1
	check(n > 400, "(the sample is real: %d Bulbs)" % n)
	check(bad_door == 0, "no Bulb within a body's width of any flat's door line (%d)" % bad_door)
	check(bad_lift == 0, "...nor the lift, nor the maintenance door (%d)" % bad_lift)
	check(bad_arrive == 0, "...every one at least %.0f px from the stair the descent arrives by (%d too close)" % [burst + 30.0, bad_arrive])
	check(bad_top == 0, "...and out of burst range of where a climb from below steps off (%d)" % bad_top)
	check(bad_span == 0, "...inside the corridor's span (%d outside)" % bad_span)
	check(spots.size() >= 4, "the spots vary (%s)" % str(spots.keys()))
	var whole := true
	for sx in spots:
		if float(sx) != snappedf(float(sx), 1.0):
			whole = false
	check(whole, "every spot is a whole pixel: the floor remembers a body to the pixel (record_zombie snaps x), so a Bulb that left and came back stands where it was decided")
	# the arrival the script assumes is the arrival the real floors give: odd floors descend into the LEFT stair, even into the RIGHT
	check(PlantSites.arrives_left(7) and not PlantSites.arrives_left(6) and absf(_arrival_x(7) - 188.0) < 0.5 and absf(_arrival_x(6) - 1162.0) < 0.5, "odd floors arrive at the left stair (188), even floors at the right (1162)")
	# its keep-out holds every body it could be asked about
	check(PlantSites.KEEP_OUT >= r_bulb + _body_radius(STANDARD), "the keep-out (%.0f) is wider than its body and a Servant's (%.0f + %.0f)" % [PlantSites.KEEP_OUT, r_bulb, _body_radius(STANDARD)])
	check(PlantSites.KEEP_OUT >= r_bulb + _body_radius(BIG), "...and a Deep's (%.0f + %.0f)" % [r_bulb, _body_radius(BIG)])
	check(absf(PlantSites.SETTLED_Y - FloorsScript.ENEMY_SETTLED_Y["zombie_bulb"]) < 0.01, "the settle line the floor uses is the one the plant sites quote (%.0f)" % PlantSites.SETTLED_Y)


func _test_exclusions() -> void:
	print("[what else holds the floor keeps a Bulb out - each with a floor that has one]")
	# HAVEN: a floor the player helped a survivor on is quiet from the next run
	_fresh(2)
	WorldState.dev_bulb = 1
	var seed_ok := -1
	for i in range(200):
		WorldState.master_seed = _seed(i)
		if not WorldState.floor_has_boss(7) and not WorldState.floor_has_boss(8):
			seed_ok = _seed(i)
			break
	check(seed_ok >= 0, "(a seed with no boss on floors 7 or 8 in run 2)")
	WorldState.havens["f7"] = {"run": 1}
	check(WorldState.haven_floor(7) and not WorldState.haven_floor(8), "(floor 7 is a haven in run 2, floor 8 is not)")
	check(_decide(7, seed_ok) < 0.0, "a haven floor holds no Bulb")
	var ctrl := -1
	for f in [8, 9, 10, 6, 5, 4]:
		WorldState.master_seed = seed_ok
		if not WorldState.floor_has_boss(f) and not WorldState.is_floor_charred(f):
			ctrl = f
			break
	check(ctrl >= 0 and _decide(ctrl, seed_ok) >= 0.0, "(control) floor %d, not a haven, does" % ctrl)
	# HUSK: a charred floor burned
	_fresh(1)
	WorldState.dev_bulb = 1
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE3
	WorldState.dev_fire_origin = 7
	check(WorldState.is_floor_charred(7) and not WorldState.is_floor_charred(6) and not WorldState.is_floor_charred(9), "(dev fire: floor 7 charred, 6 and 9 not)")
	check(_decide(7, _seed(3)) < 0.0, "a charred floor holds no Bulb")
	check(_decide(6, _seed(3)) >= 0.0 and _decide(9, _seed(3)) >= 0.0, "(control) a burning floor beside it and one two out do")
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	# BOSS: one big threat per floor
	var boss_found := 0
	var boss_clash := 0
	var control_has := 0
	for run in [2, 3]:
		_fresh(run)
		WorldState.dev_bulb = 1
		for i in range(80):
			WorldState.master_seed = _seed(i)
			for f in range(2, 13):
				if WorldState.floor_has_boss(f):
					boss_found += 1
					WorldState.bulb_sites.clear()
					if PlantSites.bulb_x(f) >= 0.0:
						boss_clash += 1
				else:
					WorldState.bulb_sites.clear()
					if PlantSites.bulb_x(f) >= 0.0:
						control_has += 1
	check(boss_found > 20 and boss_clash == 0, "a floor with a corridor boss holds no Bulb (%d boss floors, %d clashes)" % [boss_found, boss_clash])
	check(control_has > boss_found, "(control) the floors without one do (%d)" % control_has)
	# SURVIVORS: a defender, a waiter, a rescue or a quest giver in the corridor treats every "zombie" as a threat
	_fresh(1)
	WorldState.dev_bulb = 1
	WorldState.survivor_rule = true
	var with_n := 0
	var with_bulb := 0
	var without_n := 0
	var without_bulb := 0
	for i in range(60):
		for f in range(5, 12):
			WorldState.master_seed = _seed(i)
			WorldState.bulb_sites.clear()
			WorldState.survivors.clear()
			var has_people: bool = not SurvivorPlan.corridor_records(f).is_empty()
			var x := PlantSites.bulb_x(f)
			if has_people:
				with_n += 1
				if x >= 0.0:
					with_bulb += 1
			else:
				without_n += 1
				if x >= 0.0:
					without_bulb += 1
	check(with_n > 20 and with_bulb == 0, "a corridor with a survivor in it holds no Bulb (%d such floors, %d with one)" % [with_n, with_bulb])
	check(without_n > 20 and without_bulb == without_n, "(control) an empty corridor does (%d of %d)" % [without_bulb, without_n])
	WorldState.survivor_rule = false
	WorldState.survivors.clear()


func _test_decision_is_kept() -> void:
	print("[decided once and kept: re-entry, a pan's backdrop, a rest that shifts the building, a save]")
	_fresh(1)
	WorldState.dev_bulb = 1
	WorldState.master_seed = _seed(5)
	var x0 := PlantSites.bulb_x(6)
	check(x0 >= 0.0 and WorldState.bulb_sites.has("6:1"), "the first ask decides and writes the site (6:1 -> x %.1f)" % x0)
	check(PlantSites.bulb_x(6) == x0, "...and the second ask is the same")
	var moved := 0
	for i in range(10):
		WorldState.master_seed = _seed(100 + i)               # a different building under the same plant
		if PlantSites.bulb_x(6) != x0:
			moved += 1
	check(moved == 0, "a re-rolled master seed does not move a plant that was already decided (%d of 10 moved)" % moved)
	moved = 0
	for i in range(8):
		WorldState.shift_building()                          # what a rest does
		if PlantSites.bulb_x(6) != x0:
			moved += 1
	check(moved == 0, "...nor does the real shift a rest performs (%d of 8 moved)" % moved)
	check(WorldState.bulb_sites.size() == 1, "(one record: %s)" % str(WorldState.bulb_sites.keys()))
	WorldState.current_run = 2
	check(not WorldState.bulb_sites.has("6:2"), "a new run is a new key (6:2 is not decided until asked)")
	WorldState.current_run = 1
	# ---- a real save and load
	WorldState.plant_rule = true
	WorldState.bulb_sites["6:1"]["parts"] = true
	var x7 := PlantSites.bulb_x(7)
	WorldState.save_game(FLOORS, false)
	WorldState.bulb_sites = {}
	WorldState.plant_rule = false
	var back := WorldState.load_game()
	check(back != "" and WorldState.plant_rule, "load_game brings the plant rule back (scene %s)" % back)
	check(WorldState.bulb_sites.has("6:1") and float(WorldState.bulb_sites["6:1"]["x"]) == x0 and bool(WorldState.bulb_sites["6:1"]["parts"]), "...and the sites with their x and their parts flag (%s)" % str(WorldState.bulb_sites))
	check(PlantSites.bulb_x(7) == x7 and PlantSites.bulb_x(6) == x0, "...so the loaded game asks the same plants the same answers")
	# ---- an older save has neither key: it inherits the survivor rule (the real game's saves have it on)
	var path := WorldState.slot_save_path()
	for survivors_on in [true, false]:
		var f := FileAccess.open(path, FileAccess.READ)
		var data = JSON.parse_string(f.get_as_text())
		f.close()
		data.erase("plant_rule")
		data.erase("bulb_sites")
		data["survivor_rule"] = survivors_on
		var w := FileAccess.open(path, FileAccess.WRITE)
		w.store_string(JSON.stringify(data))
		w.close()
		WorldState.plant_rule = not survivors_on
		WorldState.bulb_sites = {"junk": {}}
		WorldState.load_game()
		check(WorldState.plant_rule == survivors_on, "an older save (survivor rule %s) loads with the plant rule %s" % [str(survivors_on), str(survivors_on)])
		check(WorldState.bulb_sites.is_empty(), "...and no sites")
	# ---- a new game and a time skip clear the sites
	WorldState.bulb_sites = {"6:1": {"x": 380.0, "parts": true}}
	WorldState.new_game()
	check(WorldState.bulb_sites.is_empty(), "a new game clears the sites")
	WorldState.is_first_run = false
	WorldState.dev_bulb = 1
	WorldState.bulb_sites = {"6:1": {"x": 380.0, "parts": true}}
	WorldState.advance_run()
	check(WorldState.bulb_sites.is_empty() and WorldState.current_run == 2, "the time skip clears them (and a new run is run %d)" % WorldState.current_run)
	WorldState.dev_bulb = -1


# --- the parts of a molotov ------------------------------------------------------------------------------------------------------------------------------------------

func _test_parts_plan() -> void:
	print("[the parts: two of each, on the arrival side, spread and mixed, never a pile]")
	var bad_count := 0
	var bad_side := 0
	var bad_far := 0
	var bad_door := 0
	var bad_gap := 0
	var bad_span := 0
	var bad_arrive := 0
	var bad_det := 0
	var n := 0
	var orders := {}
	var floors_seen := {}
	for run in [1, 2, 3]:
		_fresh(run)
		WorldState.dev_bulb = 1
		for i in range(30):
			for f in range(2, 13):
				var bx := _decide(f, _seed(i))
				if bx < 0.0:
					continue
				n += 1
				floors_seen[f] = true
				var plan: Array = PlantSites.parts_plan(f, bx)
				var plan2: Array = PlantSites.parts_plan(f, bx)
				if str(plan) != str(plan2):
					bad_det += 1
				var bottles := 0
				var cloths := 0
				for p in plan:
					if str(p["id"]) == BOTTLE:
						bottles += 1
					elif str(p["id"]) == CLOTH:
						cloths += 1
				if plan.size() != 4 or bottles != 2 or cloths != 2:
					bad_count += 1
				var left: bool = WorldState.stair_down_side(f) == "right"          # arriving at the left stair
				var xs: Array = []
				var seq := ""
				for p in plan:
					var px: float = float(p["x"])
					xs.append(px)
					if (left and px >= bx) or ((not left) and px <= bx):
						bad_side += 1                                                  # the far side of the Bulb: not reachable until it is dead
					if absf(px - bx) < BulbScript.BURST_RANGE + 17.0:
						bad_far += 1                                                   # inside its ring (the outermost glob's hit zone is ~197)
					for apt in WorldState.APARTMENT_X:
						if absf(px - float(WorldState.APARTMENT_X[apt])) < 15.0:
							bad_door += 1
					if absf(px - LIFT_X) < 15.0 or (WorldState.is_maintenance_floor(f) and absf(px - MAINT_X) < 15.0):
						bad_door += 1
					if px < 265.0 or px > 1105.0:
						bad_span += 1
					if absf(px - _arrival_x(f)) < 45.0:
						bad_arrive += 1                                                # on the stair's own trigger (27 px wide, 3.5 off its mark) or where the player steps off it
					seq += "b" if str(p["id"]) == BOTTLE else "c"
				xs.sort()
				for k in range(1, xs.size()):
					if float(xs[k]) - float(xs[k - 1]) < 25.0:
						bad_gap += 1
				orders[seq] = int(orders.get(seq, 0)) + 1
	check(n > 400 and floors_seen.size() == 11, "(the sample is real: %d Bulb floors over floors %s)" % [n, str(floors_seen.keys())])
	check(bad_count == 0, "every Bulb floor gets exactly 2 Empty Bottles and 2 Torn Clothes (%d floors wrong)" % bad_count)
	check(bad_side == 0, "every part is on the ARRIVAL side of the Bulb, reachable without passing it (%d on the wrong side)" % bad_side)
	check(bad_far == 0, "...and outside its ring of globs (%d inside)" % bad_far)
	check(bad_gap == 0, "...at least 25 px apart: never a pile (%d too close)" % bad_gap)
	check(bad_door == 0 and bad_span == 0 and bad_arrive == 0, "...clear of the doors, the lift, the stair and the corridor's ends (%d / %d / %d)" % [bad_door, bad_span, bad_arrive])
	check(bad_det == 0, "the plan is a pure function of the state (%d differ on a second ask)" % bad_det)
	var most := 0
	for k in orders:
		most = maxi(most, int(orders[k]))
	check(orders.size() >= 5 and float(most) / float(n) < 0.35, "mixed, not a ready-made pair of pairs: %d of the 6 orders of bottles and rags occur, the commonest %.0f%% (%s)" % [orders.size(), 100.0 * float(most) / float(n), str(orders)])
	# the parts are the molotov's inputs: dragged together in the pack they make one
	_fresh(1)
	WorldState.add_to_inventory(BOTTLE)
	WorldState.add_to_inventory(CLOTH)
	var plan_c: Dictionary = Crafting.plan(0, 1)
	check(bool(plan_c.get("ok", false)) and str(plan_c.get("result", "")) == "039", "an Empty Bottle (024) and Torn Clothes (009) craft a Molotov Cocktail (039): %s" % str(plan_c.get("recipe", "?")))


# --- the real floors -------------------------------------------------------------------------------------------------------------------------------------------------

func _test_keep_out_on_a_real_floor() -> void:
	print("[nobody is born inside it: the floor's dead keep clear]")
	var found := false
	var all_match := true
	var tried := 0
	for i in range(120):
		_fresh(1)
		WorldState.master_seed = _seed(i)
		WorldState.dev_bulb = 0
		var bf0 = await _build(6)
		var keys0: Array = _zombie_keys(bf0)
		await _drop(bf0)
		WorldState.zombie_positions.clear()
		WorldState.killed_zombies.clear()
		WorldState.dev_bulb = 1
		WorldState.bulb_sites.clear()
		var bx := PlantSites.bulb_x(6)
		var bf1 = await _build(6)
		var keys1: Array = _zombie_keys(bf1)
		var want: Array = []
		for k in keys0:
			if absf(_key_x(str(k)) - bx) >= PlantSites.KEEP_OUT:
				want.append(k)
		if str(keys1) != str(want):
			all_match = false
		var near := keys0.size() - want.size()
		var bulbs := _bulbs(bf1)
		var clear := true
		for z in get_tree().get_nodes_in_group("zombie"):
			if is_instance_valid(z) and bf1.is_ancestor_of(z) and not z.is_in_group("bulb") and absf(z.global_position.x - bx) < 60.0:
				clear = false
		await _drop(bf1)
		WorldState.zombie_positions.clear()
		tried += 1
		if not clear:
			all_match = false
		if near > 0 and bulbs.size() == 1:
			found = true
			check(all_match, "floor 6 seed %d: Bulb at %.1f; of %d ordinary dead %d were seeded inside its keep-out and are not there, the rest are (%s vs %s)" % [_seed(i), bx, keys0.size(), near, str(keys1), str(want)])
			break
	check(found, "(a floor was found whose seeded dead stood inside the keep-out: %d tried)" % tried)
	check(all_match, "on every floor tried, the dead are exactly the seeded ones minus those within %.0f px of the Bulb" % PlantSites.KEEP_OUT)


func _test_the_floor_has_its_bulb() -> void:
	print("[the real floor: one Bulb at the decided x, on its line; a backdrop agrees; none above 12, on floor 1, or with the override off]")
	_fresh(1)
	WorldState.master_seed = _seed(7)
	WorldState.dev_bulb = 1
	WorldState.god_mode = true
	for f in [6, 7]:
		WorldState.bulb_sites.clear()
		WorldState.zombie_positions.clear()
		WorldState.killed_zombies.clear()
		var bx := PlantSites.bulb_x(f)
		var live = await _build(f)
		var bulbs := _bulbs(live)
		check(bulbs.size() == 1, "floor %d (live) has exactly one Bulb (%d)" % [f, bulbs.size()])
		if bulbs.size() == 1:
			var b = bulbs[0]
			await _frames(30)
			check(absf(b.global_position.x - bx) < 0.5, "floor %d: it stands at the decided x (%.1f of %.1f)" % [f, b.global_position.x, bx])
			check(absf(b.global_position.y - FloorsScript.ENEMY_SETTLED_Y["zombie_bulb"]) <= 1.5, "...on its own line (origin %.1f, feet 419)" % b.global_position.y)
			check(str(b.spawn_key) == "bulb:%d:1" % f and b.hp_floor == f, "...under its own key (%s) with the floor's health roll" % str(b.spawn_key))
			check(not b.is_in_group("pan_scenery"), "...a live one, not scenery")
			check(b.current_hp == b.max_hp and b.max_hp >= 12, "...at full health (%d)" % b.max_hp)
		# a pan's backdrop of the same floor: the same plant, frozen, in the same place
		var keys_live := _zombie_keys(live)
		await _drop(live)
		WorldState.zombie_positions.clear()
		var back = await _build(f, true)
		var bb := _bulbs(back)
		check(bb.size() == 1 and bb[0].is_in_group("pan_scenery") and absf(bb[0].global_position.x - bx) < 0.5, "floor %d as a pan's backdrop: the same Bulb at %.1f, frozen scenery" % [f, bx])
		check(str(_zombie_keys(back)) == str(keys_live), "...with exactly the same ordinary dead as the live build")
		await _drop(back)
		WorldState.zombie_positions.clear()
	# not on the floors the rule leaves alone
	for f in [13, 20, 1]:
		var bf = await _build(f)
		check(_bulbs(bf).is_empty(), "floor %d has no Bulb" % f)
		await _drop(bf)
		WorldState.zombie_positions.clear()
	WorldState.dev_bulb = 0
	var off = await _build(6)
	check(_bulbs(off).is_empty(), "(control) with the override at 0 floor 6 has none")
	await _drop(off)
	WorldState.zombie_positions.clear()
	WorldState.dev_bulb = 1
	# its health is remembered like the boss's; its kill is too, and the husk lies where it stood
	WorldState.bulb_sites.clear()
	WorldState.killed_zombies.clear()
	var bx6 := PlantSites.bulb_x(6)
	var f1 = await _build(6)
	var b1 = _bulbs(f1)[0]
	b1.receive_damage(3, "melee")
	var hp_after: int = b1.current_hp
	check(hp_after < b1.max_hp, "(hurt it: %d of %d)" % [hp_after, b1.max_hp])
	await _drop(f1)
	var f2 = await _build(6)
	var b2 = _bulbs(f2)[0]
	check(b2.current_hp == hp_after and absf(b2.global_position.x - bx6) < 0.01, "leave the floor and come back: the same Bulb in the same place with the same wounds (%d of %d wounds, expected %d; x %.2f of %.2f)" % [b2.current_hp, b2.max_hp, hp_after, b2.global_position.x, bx6])
	b2.receive_damage(b2.max_hp, "melee")
	await _frames(5)
	check(b2.is_dead and WorldState.killed_zombies.has("bulb:6:1"), "cut down, it is recorded dead (bulb:6:1)")
	check(str(WorldState.killed_zombies.get("bulb:6:1", {}).get("type", "")) == "bulb", "...as its own kind (the husk that lies there again)")
	await _drop(f2)
	var f3 = await _build(6)
	check(_bulbs(f3).is_empty(), "a floor entered again has no Bulb: it stays dead")
	var husk_at := -1.0
	for e in WorldState.get_corpse_positions_for_floor(6, FLOORS):
		if str(e["type"]) == "bulb":
			husk_at = float(e["pos"].x)
	check(absf(husk_at - bx6) < 2.5, "...and its husk lies where it stood (%.1f of %.1f)" % [husk_at, bx6])
	await _drop(f3)
	WorldState.zombie_positions.clear()


func _test_parts_on_the_floor() -> void:
	print("[the parts lie on the real floor: once, however the floor is built]")
	_fresh(1)
	WorldState.dev_bulb = 1
	WorldState.master_seed = _seed(11)
	var rest: float = float(WorldState.LEGACY_FLOAT["floor"]["rest"])
	for f in [6, 7]:
		WorldState.bulb_sites.clear()
		WorldState.world_drops.clear()
		var bx := PlantSites.bulb_x(f)
		# the first build of the floor is a pan's backdrop: it lays them, the live floor that follows does not lay them again
		var back = await _build(f, true)
		var on_back := _part_nodes(back)
		check(on_back.size() == 4, "floor %d: the backdrop shows 4 parts (%d)" % [f, on_back.size()])
		var live = await _build(f)
		var nodes := _part_nodes(live)
		var bottles := 0
		var cloths := 0
		var misplaced := 0
		for n in nodes:
			if str(n.item_id) == BOTTLE:
				bottles += 1
			else:
				cloths += 1
			if absf(n.global_position.y - rest) > 0.5:
				misplaced += 1
		check(nodes.size() == 4 and bottles == 2 and cloths == 2, "...and the live floor after it has exactly 2 bottles and 2 rags, not a second set (%d + %d)" % [bottles, cloths])
		check(misplaced == 0, "...all of them lying on the corridor floor's rest line (y %.0f)" % rest)
		var drops := 0
		for k in WorldState.world_drops:
			var d = WorldState.world_drops[k]
			if int(d["floor"]) == f and (str(d["item_id"]) == BOTTLE or str(d["item_id"]) == CLOTH):
				drops += 1
				if str(d["scene"]) != FLOORS:
					misplaced += 1
		check(drops == 4 and misplaced == 0, "...registered as 4 world drops filed under the corridor scene (%d, %d misfiled)" % [drops, misplaced])
		check(bool(WorldState.bulb_sites["%d:1" % f]["parts"]), "...and the site says they are laid")
		var plan: Array = PlantSites.parts_plan(f, bx)
		var same := true
		for p in plan:
			var hit := false
			for n in nodes:
				if absf(n.global_position.x - float(p["x"])) < 1.5 and str(n.item_id) == str(p["id"]):
					hit = true
			if not hit:
				same = false
		check(same, "what lies on the floor is what the plan said (x and kind)")
		await _drop(back)
		await _drop(live)
		# taken, never laid again
		for k in WorldState.world_drops.keys():
			var d2 = WorldState.world_drops[k]
			if int(d2["floor"]) == f and (str(d2["item_id"]) == BOTTLE or str(d2["item_id"]) == CLOTH):
				WorldState.remove_world_drop(k)
		WorldState.zombie_positions.clear()
		var again = await _build(f)
		check(_part_nodes(again).is_empty(), "floor %d, the parts all picked up and the floor built again: none are laid again" % f)
		await _drop(again)
		# (control) clear the flag and they are: it is the record that holds them back
		WorldState.bulb_sites["%d:1" % f]["parts"] = false
		WorldState.zombie_positions.clear()
		var control = await _build(f)
		check(_part_nodes(control).size() == 4, "(control) with the site's flag cleared the same floor lays them again (%d)" % _part_nodes(control).size())
		await _drop(control)
	# a floor with no Bulb has none
	_fresh(1)
	WorldState.dev_bulb = 1
	WorldState.master_seed = _seed(12)
	for f in [13, 1, 20]:
		var bf = await _build(f)
		check(_part_nodes(bf).is_empty(), "floor %d (no Bulb possible) has no molotov parts" % f)
		await _drop(bf)
	WorldState.dev_bulb = 0
	var none = await _build(6)
	check(_part_nodes(none).is_empty(), "(control) a floor that could hold one but has none (override 0) has no parts")
	await _drop(none)
	# the parts really are what make a molotov, in the pack: pick up what lies there
	_fresh(1)
	WorldState.dev_bulb = 1
	WorldState.master_seed = _seed(13)
	var bf2 = await _build(7)
	var got := {}
	for n in _part_nodes(bf2):
		got[str(n.item_id)] = true
		WorldState.add_to_inventory(str(n.item_id))
	check(got.has(BOTTLE) and got.has(CLOTH), "the floor offers both a bottle and a rag")
	var crafted := false
	for a in range(WorldState.inventory.size()):
		for b in range(WorldState.inventory.size()):
			if a != b and bool(Crafting.plan(a, b).get("ok", false)):
				crafted = true
	check(crafted, "...and what was picked up from it crafts a Molotov Cocktail")
	await _drop(bf2)
	WorldState.zombie_positions.clear()


func _test_reach_and_wall() -> void:
	print("[the real player walks to every part, and the real Bulb stops them from going on]")
	for f in [6, 7]:
		_fresh(1)
		WorldState.dev_bulb = 1
		WorldState.god_mode = true
		WorldState.master_seed = _seed(21)
		var bx := PlantSites.bulb_x(f)
		var bf = await _build(f)
		for g in ["zombie", "survivor", "survivor_prey", "resident_npc"]:
			for e in get_tree().get_nodes_in_group(g):
				if is_instance_valid(e) and bf.is_ancestor_of(e) and not e.is_in_group("bulb"):
					e.free()
		var bulb = _bulbs(bf)[0]
		bulb.set_physics_process(false)                # this is about the floor, not about its globs: it stands and blocks
		var p = bf.get_node("Player")
		await _frames(3)
		check(absf(p.global_position.x - _arrival_x(f)) < 3.0, "floor %d: the player steps off the stair at %.0f, the arrival the plant sites assume (%.0f)" % [f, p.global_position.x, _arrival_x(f)])
		var left: bool = PlantSites.arrives_left(f)
		var parts: Array = _part_nodes(bf)
		parts.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
		if not left:
			parts.reverse()
		# "Reached" is the drop's own truth: the player stands inside its pickup area (WorldDrop.PICKUP_RANGE). The click-move stops up to 8 px short of its target
		# (player.gd `_physics_process`: `abs(dx) <= 8.0` arrives), so a distance threshold of the test's own would be a coin toss on the boundary.
		var reached := 0
		for n in parts:
			p.set_move_target(n.global_position.x)
			for i in range(700):
				await get_tree().physics_frame
				if not p.has_move_target:
					break
			await _frames(2)
			if is_instance_valid(n) and n.player_nearby:
				reached += 1
		p._clear_move_target()
		check(reached == 4, "floor %d: the player walks from the stair to all four parts without passing the Bulb (%d of 4, now at x %.0f)" % [f, reached, p.global_position.x])
		# on to the far side: the Bulb's body holds them
		var far_x: float = (bx + 140.0) if left else (bx - 140.0)            # past the plant, short of the far stair's trigger
		p.set_move_target(far_x)
		await _frames(420)
		var held: bool = (p.global_position.x < bx - 46.0) if left else (p.global_position.x > bx + 46.0)
		check(held, "...and walking on at the Bulb (x %.0f) they are held against its body, still on the arrival side (x %.0f)" % [bx, p.global_position.x])
		check(not bulb.passable_to_player, "...it was never made passable")
		p._clear_move_target()
		# (control) with the Bulb gone the same walk goes through: it is the plant that holds the floor shut
		bulb.free()
		await _frames(2)
		p.set_move_target(far_x)
		await _frames(700)
		var through: bool = (p.global_position.x > bx + 60.0) if left else (p.global_position.x < bx - 60.0)
		check(through, "(control) with it gone the same walk carries the player past where it stood (x %.0f, it stood at %.0f)" % [p.global_position.x, bx])
		p._clear_move_target()
		await _drop(bf)
		WorldState.zombie_positions.clear()
