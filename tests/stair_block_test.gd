extends Node

# Headless test for the heavy-stairwell-horde data model + Crowbar item (035).
# Covers: item flags, seeded blocking (determinism + exemptions), clearing,
# per-run keying, crowbar has/consume, and save/load round-trip.
# Run:  godot --headless res://tests/stair_block_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== stair-block / crowbar test ===")
	_test_crowbar_item()
	_test_block_seeding()
	_test_clearing()
	_test_per_run_keying()
	_test_crowbar_inventory()
	_test_shift_building()
	_test_crossing()
	_test_cross_floor_pull()
	_test_dev_force_hazards()
	_test_stair_enemy_seeding()
	_test_extinguisher_item()
	_test_hazard_warning()
	_test_barricade_keeper()
	_test_item_icons()
	_test_save_load()
	await _test_one_crossing_at_a_time()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _test_crowbar_item() -> void:
	print("[crowbar item]")
	var d = ItemData.get_item("035")
	check(not d.is_empty(), "item 035 exists")
	check(d.get("name", "") == "Crowbar", "035 is named Crowbar")
	check(d.get("is_crowbar", false), "035 has is_crowbar flag")
	check(d.get("is_tool", false), "035 is a tool")
	check(not d.get("is_weapon", false), "035 is NOT a weapon (tool only)")
	check(d.get("single_use", false), "035 is single use (consumed)")


func _test_block_seeding() -> void:
	print("[block seeding]")
	WorldState.master_seed = 1337
	WorldState.current_run = 1
	WorldState.stair_blocks_cleared.clear()
	# Deterministic: same floor/run/seed returns the same answer every call.
	var a = WorldState.is_stair_blocked(15)
	var b = WorldState.is_stair_blocked(15)
	check(a == b, "is_stair_blocked is deterministic per floor")
	# Exemptions: tutorial floor and the last step to the lobby never block.
	check(not WorldState.is_stair_blocked(30), "floor 30 (tutorial) never blocked")
	check(not WorldState.is_stair_blocked(1), "floor 1 (to lobby) never blocked")
	check(not WorldState.is_stair_blocked(0), "floor 0 never blocked")
	# The seed must actually produce SOME blocks across the run range, but never
	# block every floor (that would be unplayable).
	var blocked := 0
	for run in range(1, 4):
		WorldState.current_run = run
		for f in range(2, 30):
			if WorldState.is_stair_blocked(f):
				blocked += 1
	check(blocked > 0, "seed produces at least one blocked stairwell across runs")
	check(blocked < 28 * 3, "not every stairwell is blocked")
	WorldState.current_run = 1


func _test_clearing() -> void:
	print("[clearing]")
	WorldState.master_seed = 1337
	WorldState.current_run = 1
	WorldState.stair_blocks_cleared.clear()
	# Find a floor this seed actually blocks, then pry it open.
	var target := -1
	for f in range(2, 30):
		if WorldState.is_stair_blocked(f):
			target = f
			break
	check(target != -1, "found a blocked floor to clear")
	if target != -1:
		WorldState.clear_stair_block(target)
		check(WorldState.is_stair_block_cleared(target), "cleared flag is set")
		check(not WorldState.is_stair_blocked(target), "a cleared stairwell is no longer blocked")


func _test_per_run_keying() -> void:
	print("[per-run keying]")
	WorldState.stair_blocks_cleared.clear()
	WorldState.current_run = 1
	WorldState.clear_stair_block(12)
	check(WorldState.is_stair_block_cleared(12), "run 1: floor 12 reads cleared")
	WorldState.current_run = 2
	check(not WorldState.is_stair_block_cleared(12), "run 2: floor 12 is NOT cleared (per-run)")
	WorldState.current_run = 1


func _test_crowbar_inventory() -> void:
	print("[crowbar inventory]")
	WorldState.inventory.clear()
	check(not WorldState.has_crowbar(), "no crowbar when inventory empty")
	WorldState.add_to_inventory("002")   # a hammer, not a crowbar
	check(not WorldState.has_crowbar(), "hammer is not a crowbar")
	WorldState.add_to_inventory("035")
	check(WorldState.has_crowbar(), "has_crowbar true after picking one up")
	check(WorldState.consume_crowbar(), "consume_crowbar succeeds")
	check(not WorldState.has_crowbar(), "crowbar is gone after consumption")
	check(not WorldState.consume_crowbar(), "consume_crowbar fails with none left")
	WorldState.inventory.clear()


func _test_shift_building() -> void:
	print("[shift_building]")
	WorldState.master_seed = 4242
	WorldState.apartment_layouts["1501"] = ["kitchen", "bedroom", "study"]
	WorldState.anchor_items["1501:anchor_x"] = "005"
	WorldState.shift_building()
	check(WorldState.master_seed != 4242, "shift re-rolls the master seed")
	check(WorldState.apartment_layouts.is_empty(), "shift clears cached apartment layouts")
	check(WorldState.anchor_items.is_empty(), "shift clears cached anchor rolls")


func _test_crossing() -> void:
	print("[crossing]")
	WorldState.master_seed = 1337
	WorldState.current_run = 1
	WorldState.stair_blocks_cleared.clear()
	WorldState.rest_available = true
	WorldState.pending_pry_arrival_floor = -1
	# Find a floor this seed blocks, stand on it, and cross.
	var target := -1
	for f in range(2, 30):
		if WorldState.is_stair_blocked(f):
			target = f
			break
	check(target != -1, "found a blocked floor to cross")
	if target == -1:
		return
	var seed_before = WorldState.master_seed
	WorldState.current_floor = target
	# Branch 1: crossing WITH a banked rest burns it (and sets no forfeit).
	WorldState.rest_available = true
	WorldState.rest_forfeit_pending = false
	WorldState.stamina = WorldState.get_max_stamina()   # arrive here fully rested...
	WorldState.cross_blocked_stair(target, target - 1, true)   # (the costs below are the BARE-HANDS route's: a crowbar crossing is tested after this block)
	check(WorldState.is_stair_block_cleared(target), "crossing clears the stairwell for the run")
	check(not WorldState.is_stair_blocked(target), "crossed stairwell is no longer blocked")
	check(not WorldState.rest_available, "crossing with a banked rest burns it")
	check(not WorldState.rest_forfeit_pending, "burning a banked rest sets no extra forfeit")
	check(WorldState.master_seed != seed_before, "crossing shifts the building (enemies move)")
	check(WorldState.pending_pry_arrival_floor == target - 1, "arrival floor is flagged for milling")
	# ...and step out EXHAUSTED — the crossing is the opposite of a rest.
	check(WorldState.stamina <= WorldState.get_max_stamina() * WorldState.PRY_EXHAUST_FRACTION + 0.01,
		"you arrive exhausted (stamina drained, not refreshed)")
	# It only ever LOWERS stamina: an already-tired player isn't topped up to the floor.
	WorldState.stamina = 5.0
	WorldState.rest_available = true
	WorldState.cross_blocked_stair(target, target - 1, true)
	check(WorldState.stamina == 5.0, "a crossing never refreshes stamina (already-low stays low)")

	# Branch 2: crossing with NO banked rest forfeits the next merchant rest.
	WorldState.rest_available = false
	WorldState.rest_forfeit_pending = false
	WorldState.cross_blocked_stair(target, target - 1, true)
	check(not WorldState.rest_available, "crossing with no rest leaves rest unavailable")
	check(WorldState.rest_forfeit_pending, "crossing with no banked rest forfeits the next rest")

	# The forfeit is spent at the next merchant floor: that floor grants no rest.
	WorldState.rest_available = false
	WorldState.rest_forfeit_pending = true
	WorldState.on_floor_arrived(15)   # a merchant floor
	check(not WorldState.rest_available, "a forfeited merchant floor grants no rest")
	check(not WorldState.rest_forfeit_pending, "the forfeit is consumed at that floor")

	# Without a forfeit, a merchant floor grants a rest as normal.
	WorldState.rest_available = false
	WorldState.rest_forfeit_pending = false
	WorldState.on_floor_arrived(15)
	check(WorldState.rest_available, "a normal merchant floor grants a rest")

	# A CROWBAR crossing (owner round 48i: "the building shift shouldn't happen if the player has the crowbar too, because we already have it for if the player
	# does so with bare hands"): the crowbar was the price. The stairwell opens and NOTHING else changes.
	WorldState.stair_blocks_cleared.clear()
	WorldState.master_seed = 1337
	WorldState.rest_available = true
	WorldState.rest_forfeit_pending = false
	WorldState.pending_pry_arrival_floor = -1
	WorldState.stamina = WorldState.get_max_stamina()
	WorldState.cross_blocked_stair(target, target - 1, false)
	check(WorldState.is_stair_block_cleared(target) and not WorldState.is_stair_blocked(target), "a crowbar crossing opens the stairwell for the run")
	check(WorldState.master_seed == 1337, "...the building does NOT shift (seed %d)" % WorldState.master_seed)
	check(WorldState.rest_available and not WorldState.rest_forfeit_pending, "...no rest slot is lost")
	check(is_equal_approx(WorldState.stamina, WorldState.get_max_stamina()), "...you are not spent (stamina %.1f of %.1f)" % [WorldState.stamina, WorldState.get_max_stamina()])
	check(WorldState.pending_pry_arrival_floor == -1, "...and nobody is mustered on the arrival floor")


func _test_cross_floor_pull() -> void:
	print("[cross-floor pull]")
	WorldState.current_run = 1
	WorldState.current_floor = 15
	var stair_pos = Vector2(200.0, 388.0)     # by the LEFT stairwell
	var mid_pos = Vector2(680.0, 388.0)        # mid-corridor
	var gunshot = WorldState.NOISE_RADIUS["gunshot"]
	var run_noise = WorldState.NOISE_RADIUS["run"]

	# Loud + near a stairwell → both adjacent floors' stair-side dead are pulled.
	WorldState.pending_stair_pulls.clear()
	WorldState.note_cross_floor_pull(stair_pos, gunshot)
	check(WorldState.has_stair_pull(14), "gunshot by the stairs pulls the floor below")
	check(WorldState.has_stair_pull(16), "gunshot by the stairs pulls the floor above")
	check(not WorldState.has_stair_pull(15), "the current floor is not self-pulled")

	# Loud but mid-corridor → no cross-floor carry (can't vacuum a floor upstairs).
	WorldState.pending_stair_pulls.clear()
	WorldState.note_cross_floor_pull(mid_pos, gunshot)
	check(not WorldState.has_stair_pull(14), "a gunshot mid-corridor does NOT pull")

	# Near a stairwell but quiet (running) → no pull.
	WorldState.pending_stair_pulls.clear()
	WorldState.note_cross_floor_pull(stair_pos, run_noise)
	check(not WorldState.has_stair_pull(14), "running near the stairs does NOT pull")

	# Consuming clears it (one-shot).
	WorldState.pending_stair_pulls.clear()
	WorldState.note_cross_floor_pull(stair_pos, gunshot)
	WorldState.consume_stair_pull(14)
	check(not WorldState.has_stair_pull(14), "consuming a pull clears it")

	# A building shift wipes stale pulls.
	WorldState.pending_stair_pulls.clear()
	WorldState.note_cross_floor_pull(stair_pos, gunshot)
	WorldState.shift_building()
	check(not WorldState.has_stair_pull(14), "a building shift clears pending pulls")

	# Tutorial floor never seeds cross-floor hordes.
	WorldState.pending_stair_pulls.clear()
	WorldState.current_floor = 30
	WorldState.note_cross_floor_pull(stair_pos, gunshot)
	check(not WorldState.has_stair_pull(29), "noise on floor 30 (tutorial) does not pull")
	WorldState.current_floor = 15


func _test_dev_force_hazards() -> void:
	print("[dev: cycle hazards every floor]")
	WorldState.master_seed = 1337
	WorldState.current_run = 1
	WorldState.stair_blocks_cleared.clear()

	# BARRICADE mode: every eligible stairwell is barricaded.
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_BARRICADE
	var all_blocked := true
	for f in range(2, 30):
		if not WorldState.is_stair_blocked(f):
			all_blocked = false
	check(all_blocked, "barricade mode blocks every eligible stairwell (2..29)")
	check(not WorldState.is_stair_blocked(30), "barricade mode still exempts floor 30")
	check(not WorldState.is_stair_blocked(1), "barricade mode still exempts floor 1")
	WorldState.clear_stair_block(7)
	check(not WorldState.is_stair_blocked(7), "a cleared stairwell stays open in barricade mode")
	# Barricade mode does NOT touch apartment doors (that dev mode was dropped) —
	# doors follow normal seeding, which always leaves at least one OPEN.
	WorldState.door_states.clear()
	WorldState.floor_states_seeded.clear()
	WorldState.seed_floor_door_states(18)
	var open_doors := 0
	for i in range(1, 6):
		if WorldState.get_door_state("180" + str(i)) == WorldState.DoorState.OPEN:
			open_doors += 1
	check(open_doors >= 1, "barricade mode leaves apartment doors to normal seeding")

	# FIRE mode owns the floor: it suppresses barricades (one hazard at a time). Stairwell
	# ENEMIES are NOT a hazard and are no longer part of this cycle.
	WorldState.stair_blocks_cleared.clear()
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE
	var fire_hazards := 0
	for f in range(2, 30):
		if WorldState.is_stair_blocked(f):
			fire_hazards += 1
	check(fire_hazards == 0, "fire mode suppresses barricades")

	# OFF mode: back to seeded behaviour (not every floor blocked).
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.stair_blocks_cleared.clear()
	var seeded_blocked := 0
	for f in range(2, 30):
		if WorldState.is_stair_blocked(f):
			seeded_blocked += 1
	check(seeded_blocked < 28, "off mode: back to seeded (not every floor)")

	# The cycle wraps off → barricade → fire lv1 → fire lv2 → fire lv3 → off (hazards are
	# barricades + fire only; stairwell enemies were removed from the cycle).
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	var seq := []
	for i in range(6):
		WorldState.dev_hazard_mode = (WorldState.dev_hazard_mode + 1) % WorldState.DEV_HAZARD_COUNT
		seq.append(WorldState.dev_hazard_mode)
	check(seq == [WorldState.DEV_HAZARD_BARRICADE,
		WorldState.DEV_HAZARD_FIRE, WorldState.DEV_HAZARD_FIRE2, WorldState.DEV_HAZARD_FIRE3,
		WorldState.DEV_HAZARD_NONE, WorldState.DEV_HAZARD_BARRICADE],
		"F2 cycles off→barricade→fire lv1→fire lv2→fire lv3→off")

	# new_game clears the dev mode (session-only, like god_mode).
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_BARRICADE
	WorldState.new_game()
	check(WorldState.dev_hazard_mode == WorldState.DEV_HAZARD_NONE, "new_game resets the dev hazard mode")
	WorldState.door_states.clear()
	WorldState.floor_states_seeded.clear()
	WorldState.master_seed = 1337
	WorldState.current_run = 1


func _test_stair_enemy_seeding() -> void:
	# Stairwell enemies are part of NORMAL enemy seeding (not a hazard): a count per
	# stairwell, deterministic per (floor, run), independent of barricades/fire.
	print("[stair enemy seeding]")
	WorldState.master_seed = 1337
	WorldState.current_run = 1
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.dev_force_stair_enemies = false
	WorldState.stair_blocks_cleared.clear()
	# Deterministic + exemptions.
	check(WorldState.stair_enemy_count(15) == WorldState.stair_enemy_count(15), "stair_enemy_count is deterministic")
	check(WorldState.stair_enemy_count(30) == 0, "floor 30 (tutorial) never has stair enemies")
	check(WorldState.stair_enemy_count(1) == 0, "floor 1 never has stair enemies")
	# Some stairwells have enemies, some don't, occasionally more than one.
	var with_enemies := 0
	var total := 0
	var multi := 0
	for f in range(2, 30):
		var n := WorldState.stair_enemy_count(f)
		if n > 0:
			with_enemies += 1
		if n >= 2:
			multi += 1
		total += n
	check(with_enemies > 0 and with_enemies < 28, "some (not all) stairwells have enemies (%d/28)" % with_enemies)
	# A BARRICADED staircase is full of debris: nothing lurks in it, rises up it or steps off it onto the landing (owner playtest: "this enemy managed to come up
	# the barricaded stairs"). Swept over many buildings so it holds on the NATURAL rolls too — the old rule left ~40% of the barricaded ones with an enemy.
	var blocked_with_enemy := 0
	var blocked_n := 0
	var open_with_enemy := 0
	for sd in range(1, 41):
		WorldState.master_seed = sd * 7919
		WorldState.stair_blocks_cleared.clear()
		for f in range(2, 30):
			if WorldState.is_stair_blocked(f):
				blocked_n += 1
				if WorldState.stair_enemy_count(f) > 0:
					blocked_with_enemy += 1
			elif WorldState.stair_enemy_count(f) > 0:
				open_with_enemy += 1
	check(blocked_n > 20 and open_with_enemy > 20, "(setup) the sweep meets barricaded stairwells (%d) and open ones with enemies (%d)" % [blocked_n, open_with_enemy])
	check(blocked_with_enemy == 0, "no barricaded staircase holds an enemy (%d of %d do)" % [blocked_with_enemy, blocked_n])
	# Dev force puts one on every eligible stairwell (the switch is literal — it is a test aid, not a roll).
	WorldState.master_seed = 1337
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.stair_blocks_cleared.clear()
	WorldState.dev_force_stair_enemies = true
	check(WorldState.stair_enemy_count(15) == 1 and WorldState.stair_enemy_count(30) == 0,
		"dev_force_stair_enemies forces one per eligible stairwell")
	WorldState.dev_force_stair_enemies = false
	print("  INFO  seed 1337 run 1: %d stairwells with enemies, %d with 2+, %d total / 28" % [with_enemies, multi, total])


func _test_extinguisher_item() -> void:
	# Groundwork for the fire hazard: a Fire Extinguisher tool (036).
	print("[extinguisher item (groundwork)]")
	var d = ItemData.get_item("036")
	check(not d.is_empty(), "item 036 exists")
	check(d.get("name", "") == "Fire Extinguisher", "036 is the Fire Extinguisher")
	check(d.get("is_extinguisher", false), "036 has is_extinguisher flag")
	check(d.get("is_tool", false), "036 is a tool")
	check(not d.get("is_weapon", false), "036 is NOT a weapon")
	check(int(d.get("max_durability", -1)) == 5, "036 has 5 uses (owner round 48i: two charges did not put out a three-patch outbreak)")


func _test_hazard_warning() -> void:
	# First-approach hazard warning flag: per (floor, run, side), session-only.
	print("[hazard approach warning]")
	WorldState.current_run = 1
	WorldState.hazard_approach_warned.clear()
	check(not WorldState.hazard_warned(12, "left"), "not warned initially")
	WorldState.mark_hazard_warned(12, "left")
	check(WorldState.hazard_warned(12, "left"), "warned flag set")
	check(not WorldState.hazard_warned(12, "right"), "the other side is independent")
	WorldState.current_run = 2
	check(not WorldState.hazard_warned(12, "left"), "warning is per-run")
	WorldState.current_run = 1
	WorldState.hazard_approach_warned.clear()


func _test_barricade_keeper() -> void:
	# Story groundwork: some ACTIVE barricades have a human keeper. Seeded per
	# (floor, run); persisted narrative state. No NPC spawns yet.
	print("[barricade keeper (groundwork)]")
	WorldState.master_seed = 1337
	WorldState.current_run = 1
	WorldState.stair_blocks_cleared.clear()
	WorldState.barricade_keeper_state.clear()
	# Force every stairwell barricaded so keeper eligibility is testable.
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_BARRICADE
	# Deterministic.
	check(WorldState.barricade_has_keeper(15) == WorldState.barricade_has_keeper(15),
		"barricade_has_keeper is deterministic")
	# A keeper needs an ACTIVE barricade: exempt floors and cleared floors have none.
	check(not WorldState.barricade_has_keeper(30), "no keeper on the exempt tutorial floor")
	check(not WorldState.barricade_has_keeper(1), "no keeper on the exempt floor 1")
	# Some floors have a keeper, but not all (it's a fraction of barricades).
	var keepers := 0
	for f in range(2, 30):
		if WorldState.barricade_has_keeper(f):
			keepers += 1
	check(keepers > 0 and keepers < 28, "some (not all) barricades have a keeper (%d/28)" % keepers)
	# Clearing the barricade removes the keeper hook (it's been dealt with).
	var kf := -1
	for f in range(2, 30):
		if WorldState.barricade_has_keeper(f):
			kf = f
			break
	if kf != -1:
		WorldState.clear_stair_block(kf)
		check(not WorldState.barricade_has_keeper(kf), "a cleared barricade has no keeper")
	# Narrative state round-trips and is per-run.
	WorldState.set_barricade_keeper_state(9, "hostile")
	check(WorldState.get_barricade_keeper_state(9) == "hostile", "keeper state stored")
	WorldState.current_run = 2
	check(WorldState.get_barricade_keeper_state(9) == "", "keeper state is per-run")
	WorldState.current_run = 1
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.stair_blocks_cleared.clear()
	WorldState.barricade_keeper_state.clear()


func _test_item_icons() -> void:
	# The icon loader accepts both bare "<id>.png" and descriptive
	# "<id> - Name.png". Verified against files actually in the repo: 001.png
	# (bare) and "034 - Screwdriver.png" (descriptive). The Crowbar's
	# "035 - Crowbar.png" will resolve the same way once the art lands.
	print("[item icons]")
	check(ItemData.get_texture("001") != null, "bare-name icon (001.png) loads")
	# Resolve the REAL descriptive files, not a stale orphan "<id>.png" import
	# cache (that shadowing bug made the Crowbar render as the old Cash art).
	var t34 = ItemData.get_texture("034")
	var t35 = ItemData.get_texture("035")
	check(t34 != null and t34.resource_path.contains("Screwdriver"),
		"034 resolves the real Screwdriver art (%s)" % (t34.resource_path if t34 else "NULL"))
	check(t35 != null and t35.resource_path.contains("Crowbar"),
		"035 resolves the real Crowbar art (%s)" % (t35.resource_path if t35 else "NULL"))


func _test_save_load() -> void:
	print("[save/load]")
	WorldState.new_game()
	WorldState.current_run = 1
	WorldState.stair_blocks_cleared.clear()
	WorldState.clear_stair_block(7)
	WorldState.saved_on_balcony_plane = true
	WorldState.set_barricade_keeper_state(9, "hostile")
	WorldState.save_game("res://scenes/building_floors.tscn")
	# Wipe the in-memory copy, then reload and confirm it came back.
	WorldState.stair_blocks_cleared.clear()
	WorldState.saved_on_balcony_plane = false
	WorldState.barricade_keeper_state.clear()
	check(not WorldState.is_stair_block_cleared(7), "in-memory clear wiped")
	WorldState.load_game()
	check(WorldState.is_stair_block_cleared(7), "stair_blocks_cleared survives save/load")
	check(WorldState.saved_on_balcony_plane, "balcony-plane flag survives save/load")
	check(WorldState.get_barricade_keeper_state(9) == "hostile", "barricade keeper state survives save/load")
	WorldState.delete_save()


const SW := preload("res://scripts/stairwell.gd")


## A crowbar pry (or any crossing) in flight must not be followed by a SECOND crossing off the same stairwell: the bot found
## `touch_auto` still armed after a pry, so its arrival tick took the (now cleared) stairs again while the fade ran —
## `Transition.to_scene` ignored the scene change but `current_floor` stepped down anyway (floor 28 → 26, floor 27 never loaded).
func _test_one_crossing_at_a_time() -> void:
	print("[one crossing at a time]")
	var st = await _open_floor15()
	if st == null:
		return
	# 1. while a fade is running the stairs do nothing at all
	_one_crossing_checks(st)
	await _hand_pry(st)
	var st2 = await _open_floor15()
	if st2 != null:
		await _crowbar_pry(st2)


## Builds floor 15 (a seed whose stairwell there is not barricaded, quiet, and fire-free) and returns its live DOWN stairwell, or null.
func _open_floor15():
	for _i in 3000:                          # a crossing in flight (the time-skip fade holds its caption) must be over before the next scene is built
		if not Transition.busy and not StairPan.panning:
			break
		await get_tree().process_frame
	for sd in range(7150, 8150):
		WorldState.master_seed = sd
		if not WorldState.is_stair_blocked(15) and WorldState.fire_intensity(15) <= 0 and WorldState.fire_intensity(14) <= 0 \
				and WorldState.stair_enemy_count(15) == 0:
			break
	WorldState.god_mode = false
	WorldState.current_floor = 15
	WorldState.spawn_source = "stair"
	WorldState.stair_spawn_side = WorldState.canonical_stair_arrival_side(15)
	var stub := Node.new()
	get_tree().root.add_child.call_deferred(stub)
	await get_tree().process_frame
	get_tree().current_scene = stub
	get_tree().change_scene_to_file("res://scenes/building_floors.tscn")
	for i in 6:
		await get_tree().process_frame
	var st = null
	for n in get_tree().current_scene.get_children():
		if n is Area2D and n.get_script() == SW and n.direction == "down" and n.process_mode != Node.PROCESS_MODE_DISABLED:
			st = n
	check(st != null, "floor 15 has a live down stairwell")
	return st


func _one_crossing_checks(st) -> void:
	# 1. while a fade is running the stairs do nothing at all
	Transition.busy = true
	st.touch_auto = true
	st._use_stairs()
	check(WorldState.current_floor == 15 and not StairPan.panning, "a press during a running transition starts nothing (floor %d, pan %s)" % [WorldState.current_floor, str(StairPan.panning)])
	Transition.busy = false
	# 2. nor during a pan
	StairPan.panning = true
	st._use_stairs()
	check(WorldState.current_floor == 15 and not Transition.busy, "…nor during a pan (floor %d, transition %s)" % [WorldState.current_floor, str(Transition.busy)])
	StairPan.panning = false
	# 3. starting a pry disarms a touch walk, so the commit can't fire the stairs a second time
	st.touch_auto = true
	st._begin_pry()
	check(st.is_prying and not st.touch_auto, "starting a pry disarms the touch walk")
	st._cancel_pry("test over")


## OWNER ROUND 48i: "the building shift shouldn't happen if the player has the crowbar too, because we already have it for if the player does so with bare hands" -
## a crowbar pry spends the crowbar and changes nothing else, and the player takes the ordinary stairs afterwards.
func _crowbar_pry(st) -> void:
	print("[a crowbar crossing costs the crowbar and nothing else]")
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_BARRICADE
	WorldState.stair_blocks_cleared.clear()
	for i in range(WorldState.inventory.size() - 1, -1, -1):
		if ItemData.get_item(WorldState.inventory[i].item_id).get("is_crowbar", false):
			WorldState.inventory.remove_at(i)
	WorldState.add_to_inventory("002")
	WorldState.add_to_inventory("035")
	WorldState.rest_available = true
	WorldState.rest_forfeit_pending = false
	WorldState.pending_pry_arrival_floor = -1
	WorldState.stamina = WorldState.get_max_stamina()
	check(WorldState.is_stair_blocked(15) and WorldState.has_crowbar(), "(setup) a barricaded stairwell and a crowbar in the pack")
	st.is_prying = false
	st.touch_auto = false
	var who = get_tree().get_first_node_in_group("player")
	st._use_stairs()
	check(st.is_prying and not st.pry_by_hand, "with a crowbar the first press starts the short pry (busy %s, panning %s, player %s, floor %d, blocked %s, crowbar %s, prying %s)" % [
		str(Transition.busy), str(StairPan.panning), "none" if who == null else "dead %s cutscene %s" % [str(who.is_dead), str(who.is_cutscene)],
		WorldState.current_floor, str(WorldState.is_stair_blocked(st._choke_floor())), str(WorldState.has_crowbar()), str(st.is_prying)])
	var seed_before: int = WorldState.master_seed
	var kit_before: int = WorldState.inventory.size()
	await _pry_rules(st, who)
	st._begin_pry(false)
	st.pry_timer = 0.01
	st._tick_pry(0.05)
	# the last piece comes down before anyone crosses, and nothing is paid until they do; the player is held, and cannot be hit while held
	var heap = st._barricade_heap()
	check(heap != null and heap.is_falling(), "the last of the barricade is seen coming down")
	check(st._fall_t > 0.5 and st._fall_t < 3.0 and WorldState.current_floor == 15, "...and the crossing waits for it (%.2f s, floor %d)" % [st._fall_t, WorldState.current_floor])
	check(who.is_cutscene and who.untouchable and not who._begin_hit(), "...with the player held, and nothing able to hit them")
	check(WorldState.has_crowbar() and WorldState.is_stair_blocked(15), "...and nothing is paid yet")
	st._tick_fall(9.0)
	check(WorldState.is_stair_block_cleared(15) and WorldState.stair_pry.is_empty(), "the pry opens the stairwell for the run")
	check(not WorldState.has_crowbar() and WorldState.inventory.size() == kit_before - 1, "...and spends the crowbar and only the crowbar (%d -> %d items)" % [kit_before, WorldState.inventory.size()])
	check(WorldState.master_seed == seed_before, "...the building does not shift")
	check(WorldState.rest_available and not WorldState.rest_forfeit_pending, "...no rest slot goes")
	check(is_equal_approx(WorldState.stamina, WorldState.get_max_stamina()), "...and you are not left spent (stamina %.1f of %.1f)" % [WorldState.stamina, WorldState.get_max_stamina()])
	check(WorldState.pending_pry_arrival_floor == -1, "...and no one is mustered on the floor below")
	var got_down: bool = false
	for i in 900:
		await get_tree().process_frame
		if WorldState.current_floor == 14:
			got_down = true
			break
	check(got_down, "...the player ends up on the floor below (floor %d)" % WorldState.current_floor)
	var now_who = get_tree().get_first_node_in_group("player")
	check(now_who != null and not now_who.untouchable and not now_who.is_cutscene, "...in control, and can be hit again")
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE


## The work itself (round 57): anything that takes your hands or your eyes off it stops it, what is done stays done (this run, both floors, a save), and a stop costs nothing.
func _pry_rules(st, who) -> void:
	print("[prying: what stops it, and what is kept]")
	var heap = st._barricade_heap()
	var n: int = heap.records(heap.heap_name()).size()
	check(heap != null and heap._gone == 0, "(setup) this stairwell has its heap, whole")
	st._pry_age = 0.0
	st._tick_pry(SW.PRY_TIME * 0.5)
	check(is_equal_approx(WorldState.stair_pry_done(15), 0.5) and heap._gone == n / 2, "half the work: half the heap is away (%d of %d)" % [heap._gone, n])
	var away: int = heap._gone
	for stop in ["is_hit", "is_attacking", "is_pushing", "is_rolling", "is_listening", "is_switching_mode", "is_exhausted", "is_dead", "is_dying", "is_cutscene"]:
		var was: bool = who.get(stop)
		who.set(stop, true)
		st._tick_pry(0.01)
		who.set(stop, was)
		check(not st.is_prying, "%s stops it" % stop)
		st._begin_pry(false)
		check(st.is_prying and is_equal_approx(st.pry_timer, SW.PRY_TIME * 0.5), "...and the next go picks up where it was (%.2f s left)" % st.pry_timer)
	who.pack_phase = "open"
	st._tick_pry(0.01)
	who.pack_phase = ""
	check(not st.is_prying, "opening the pack stops it")
	st._begin_pry(false)
	who.velocity.x = 40.0
	st._tick_pry(0.01)
	check(st.is_prying, "the end of the walk that brought you there does not")
	st._pry_age = 1.0
	who.velocity.x = 40.0
	st._tick_pry(0.01)
	check(not st.is_prying, "walking off does")
	who.velocity.x = 0.0
	st._begin_pry(false)
	var kit: Array = WorldState.inventory.duplicate()
	for i in range(WorldState.inventory.size() - 1, -1, -1):
		if ItemData.get_item(WorldState.inventory[i].item_id).get("is_crowbar", false):
			WorldState.inventory.remove_at(i)
	st._tick_pry(0.01)
	check(not st.is_prying and WorldState.is_stair_blocked(15), "the crowbar leaving the pack stops it: no free crossing")
	check(st.wanted_hint() == "" or st.wanted_hint() == SW.HINT_HANDS, "...and the pill offers hands")
	st._begin_pry(true)
	check(absf(st.pry_timer - SW.HAND_PRY_TIME * 0.5) < 0.1, "by hand the same half is left, at a hand's pace (%.1f s)" % st.pry_timer)
	st._cancel_pry("")
	WorldState.inventory.assign(kit)
	st.player_nearby = true
	check(st.wanted_hint() == SW.HINT_PRY, "with a crowbar the pill says pry")
	check(WorldState.is_stair_blocked(15) and heap._gone == away, "after all that it still stands, with what was pulled away still away")
	var other = heap.get_script().new()                         # the same staircase's heap, as the floor below shows it
	other.choke_floor = 15
	add_child(other)
	check(other._gone == other.pieces_off(0.5) and other._gone > 0 and not other.is_falling(), "the floor at its other end shows it half down too, at rest")
	other.free()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(WorldState.stair_pry))
	WorldState.stair_pry = saved
	check(absf(WorldState.stair_pry_done(15) - 0.5) < 0.01, "a save keeps it")
	await get_tree().process_frame


## OWNER ROUND 45 SOFTLOCK: both crowbars were spent on gun cabinets and the stairwell below was barricaded - no way down. A barricade is never a
## dead end: with no crowbar it can be torn apart by hand (3x as long, a deliberate second press, the same rest + building-shift cost).
func _hand_pry(st) -> void:
	print("[a barricade with no crowbar is never a dead end]")
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_BARRICADE
	for i in range(WorldState.inventory.size() - 1, -1, -1):
		if ItemData.get_item(WorldState.inventory[i].item_id).get("is_crowbar", false):
			WorldState.inventory.remove_at(i)
	WorldState.add_to_inventory("002")
	var kit_before: int = WorldState.inventory.size()
	WorldState.rest_available = true
	WorldState.rest_forfeit_pending = false
	WorldState.stamina = WorldState.get_max_stamina()
	check(WorldState.is_stair_blocked(15) and not WorldState.has_crowbar(), "(setup) a barricaded stairwell, no crowbar in the pack")
	check(SW.HAND_PRY_TIME >= 3.0 * SW.PRY_TIME, "by hand takes at least three times as long as a crowbar (%.0f s vs %.0f s)" % [SW.HAND_PRY_TIME, SW.PRY_TIME])
	st.is_prying = false
	st.touch_auto = false
	st._hand_confirm_time = -100.0
	st._use_stairs()
	check(not st.is_prying and WorldState.current_floor == 15, "the first press only says what it costs")
	st._use_stairs()
	check(not st.is_prying, "...and the same press twice does not start it (a touch walk calls the stairs twice in a row)")
	await get_tree().create_timer(0.45).timeout
	st._use_stairs()
	check(st.is_prying and st.pry_by_hand, "a deliberate second press starts tearing it apart by hand")
	check(is_equal_approx(st.pry_timer, SW.HAND_PRY_TIME), "...for the full hand time (%.1f s)" % st.pry_timer)
	st._cancel_pry("test over")
	check(not st.is_prying and not st.pry_by_hand, "cancelling clears the hand flag too")
	# a crowbar still does it the fast way
	WorldState.add_to_inventory("035")
	st._use_stairs()
	check(st.is_prying and not st.pry_by_hand and is_equal_approx(st.pry_timer, SW.PRY_TIME), "with a crowbar it is the short crowbar pry")
	st._cancel_pry("test over")
	for i in range(WorldState.inventory.size() - 1, -1, -1):
		if ItemData.get_item(WorldState.inventory[i].item_id).get("is_crowbar", false):
			WorldState.inventory.remove_at(i)
	# finish one by hand: the crossing opens the stairwell, spends the rest, leaves you spent, and takes NOTHING from the pack
	var kit_now: int = WorldState.inventory.size()
	st._begin_pry(true)
	st.pry_timer = 0.01
	var seed_before: int = WorldState.master_seed
	st._tick_pry(0.05)
	check(WorldState.master_seed == seed_before and WorldState.rest_available, "by hand too, nothing is paid while the last piece falls")
	st._tick_fall(9.0)
	check(WorldState.is_stair_block_cleared(15), "the hand pry clears the stairwell for the run")
	check(not WorldState.rest_available, "...and spends the rest, like a crowbar crossing")
	check(WorldState.stamina <= WorldState.get_max_stamina() * WorldState.PRY_EXHAUST_FRACTION + 0.01, "...and leaves you spent")
	check(WorldState.master_seed != seed_before, "...and the building shifts")
	check(WorldState.inventory.size() == kit_now and kit_now == kit_before, "...and nothing was taken from the pack (%d items)" % WorldState.inventory.size())
	var got_down: bool = false
	for i in 900:
		await get_tree().process_frame
		if WorldState.current_floor == 14:
			got_down = true
			break
	check(got_down, "...and the player ends up on the floor below (floor %d)" % WorldState.current_floor)
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
