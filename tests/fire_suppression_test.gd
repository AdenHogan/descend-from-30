extends Node

# THE BLAZE WALL AND THE SPRINKLERS (owner 2026-12-22; docs/FIRE_SUPPRESSION.md):
#   floors   no fire ever on 27-30, in any run, on any seed; a rest never moves a fire
#   wall     a BLAZE stops a player walking, sprinting, rolling; one cell left is still a wall; the arrival stairs are always clear; a LIGHT fire is no wall; cut off = back up only
#   canister a blaze takes three jets a cell, a light fire one; a half-beaten blaze is still half-beaten when you come back; what a whole floor costs (three canisters)
#   toll     the first touch burns, a dash across a light fire costs exactly one tick, a roll does not dodge it
#   flood    one fuse, one floor, five floors' reach, only that floor; an origin's neighbours burn on; refusals spend nothing; save / load
#   panel    the station in the maintenance room, its map and its button
#   mist     a flooded floor hangs in mist with its creatures as shadows, in the backdrop too; another floor has none
# Literals here are written, not read from the game.  -- --only=wall,flood

var failures := 0
var _only: Array = []


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _wants(n: String) -> bool:
	return _only.is_empty() or n in _only


func _ready() -> void:
	print("=== fire suppression test ===")
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--only="):
			_only = str(a).trim_prefix("--only=").split(",")
	await get_tree().physics_frame
	for t in [["floors", _test_floors], ["wall", _test_wall], ["canister", _test_canister], ["toll", _test_toll], ["flood", _test_flood], ["panel", _test_panel], ["mist", _test_mist]]:
		if _wants(t[0]):
			print("[%s]" % t[0])
			await t[1].call()
	WorldState.god_mode = false
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.dev_fire_origin = -1
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# --- fixtures -----------------------------------------------------------------------------------------------------------------------

func _fresh() -> void:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = false
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.dev_fire_origin = -1
	WorldState.inventory.clear()


## A real corridor on `f` whose fire is `mode` (a dev hazard: lv1 LIGHT, lv2 BLAZE), nothing else alive on it.
func _floor(f: int, mode: int) -> Node:
	_fresh()
	WorldState.current_floor = f
	WorldState.current_run = 2
	WorldState.dev_hazard_mode = mode
	WorldState.dev_fire_origin = f
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	return await _build(f)


func _build(f: int, passive: bool = false) -> Node:
	var fl = load("res://scenes/building_floors.tscn").instantiate()
	fl.setup_floor = f
	fl.passive = passive
	add_child(fl)
	await _frames(4)
	return fl


func _empty(fl: Node) -> void:
	for g in ["zombie", "survivor"]:
		for z in get_tree().get_nodes_in_group(g):
			if fl.is_ancestor_of(z):
				z.free()


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _drop(fl: Node) -> void:
	for a in ["move_left", "move_right", "sprint"]:
		Input.action_release(a)
	await get_tree().process_frame
	fl.queue_free()
	await get_tree().process_frame


func _only_lit(ff, x0: float, x1: float) -> void:
	ff.set_process(false)
	ff.extinguish_span(0.0, 2000.0)
	for i in ff.cell_count:
		ff.fuel[i] = 1.0
		ff.vigour[i] = 3 if ff.stage == 1 else 1
	if x1 >= x0:
		ff.ignite_span(x0, x1)


## Hold a way for `secs`; returns the furthest x reached.
func _push(p, action: String, secs: float, sprint: bool = false) -> float:
	WorldState.stamina = WorldState.get_max_stamina() if WorldState.has_method("get_max_stamina") else 100.0
	WorldState.is_scavenge_mode = false
	var far: float = p.global_position.x
	Input.action_press(action)
	if sprint:
		Input.action_press("sprint")
	for i in range(int(secs * 60.0)):
		await get_tree().physics_frame
		far = minf(far, p.global_position.x) if action == "move_left" else maxf(far, p.global_position.x)
	Input.action_release(action)
	Input.action_release("sprint")
	return far


# --- floors -------------------------------------------------------------------------------------------------------------------------

func _test_floors() -> void:
	_fresh()
	var seen := 0
	var high := 0
	var moved := 0
	for s in range(400):
		WorldState.master_seed = 7000 + s
		WorldState.cast_seed = -1
		var before: Array = []
		for run in [1, 2, 3]:
			WorldState.current_run = run
			for f in range(1, 31):
				var st := WorldState.fire_intensity(f)
				before.append(st)
				if st >= 0:
					seen += 1
					high += 1 if f >= 27 else 0
		if s < 40:
			WorldState.shift_building()
			var after: Array = []
			for run in [1, 2, 3]:
				WorldState.current_run = run
				for f in range(1, 31):
					after.append(WorldState.fire_intensity(f))
			moved += 1 if after != before else 0
	check(seen > 4000 and high == 0, "400 buildings x 3 runs: %d floors on fire, none of them 27-30 (%d)" % [seen, high])
	check(moved == 0, "a rest (shift_building) moves no fire: %d of 40 buildings changed" % moved)
	# a canister's work is not undone by a rest
	_fresh()
	WorldState.set_fire_cells(12, [1, 2, 2], 1)
	WorldState.shift_building()
	check(WorldState.get_fire_cells(12) == [1, 2, 2], "...and what was doused stays doused")


# --- wall ---------------------------------------------------------------------------------------------------------------------------

## Where the flames nearest the arrival stairs begin.
func _first_edge(ff, down_left: bool) -> float:
	var out: float = -INF if down_left else INF
	for w in ff.walls():
		out = maxf(out, w.y) if down_left else minf(out, w.x)
	return out


func _test_wall() -> void:
	for f in [12, 15]:                                             # one of each hand: down stairs left, down stairs right
		var fl = await _floor(f, WorldState.DEV_HAZARD_FIRE2)
		_empty(fl)
		var ff = fl._fire_field
		var p = fl.get_node("Player")
		WorldState.god_mode = true
		var down_left: bool = WorldState.stair_down_side(f) == "left"
		var fwd := "move_left" if down_left else "move_right"
		var back := "move_right" if down_left else "move_left"
		var sg := -1.0 if down_left else 1.0
		check(ff.stage == 1 and not ff.walls().is_empty(), "floor %d is a blaze with walls (%d)" % [f, ff.walls().size()])
		var start: float = p.global_position.x
		var clear := true
		for w in ff.walls():
			clear = clear and not (start + 60.0 > w.x and start - 60.0 < w.y)
		check(clear, "the stairs you come down by are clear of it (x %.0f)" % start)
		for gait in [false, true]:
			p.global_position.x = start
			var first := _first_edge(ff, down_left)                  # read again for each push, and after it: the fire is alive, and in one building in 45 its edge creeps meanwhile
			var far: float = await _push(p, fwd, 5.0, gait)
			var now := _first_edge(ff, down_left)
			check(far > minf(first, now) - 1.0 and far < maxf(first, now) + 1.0, "%s at it stops at the first flames (%.0f, edge %.0f, then %.0f)" % ["sprinting" if gait else "walking", far, first, now])
		HUD.hide_dialogue()
		await _frames(3)
		p._too_hot_msec = -100000
		await _push(p, fwd, 0.3)
		check(HUD.dialogue_panel.visible and "hot" in HUD.dialogue_label.text.to_lower(), "...and says why: \"%s\"" % HUD.dialogue_label.text)
		# one mouth: what the stairs make them say and what the fire does are never up at once, and a cry never cuts a line off
		HUD.show_dialogue("Something's on the stairs above.")
		HUD.show_speech("Agh!", 2.5, true)
		check(HUD.dialogue_label.text == "Something's on the stairs above.", "a cry waits for the line that is up")
		HUD.show_speech("Too hot.", 3.0)
		check(HUD.dialogue_label.text == "Too hot." and not ("speech_panel" in HUD), "...and a new line takes its place, in the same bubble")
		HUD.show_dialogue("Read me.", "", true)
		HUD.show_speech("Too hot.", 3.0)
		check(HUD.dialogue_label.text == "Read me.", "...but never that of a line that waits to be read")
		HUD.hide_dialogue()
		# one patch, one cell: still a wall, for a roll as well
		_only_lit(ff, 640.0, 640.0)
		check(ff.burning_count() == 1 and ff.walls().size() == 1, "one burning cell left is one wall")
		p.global_position.x = 640.0 - sg * 60.0
		Input.action_press(fwd)
		await _frames(2)
		p._start_roll()
		await _frames(50)
		Input.action_release(fwd)
		check((640.0 - p.global_position.x) * sg > 15.0, "a dive roll does not carry through it (%.0f)" % p.global_position.x)
		_only_lit(ff, 0.0, -1.0)
		check(ff.walls().is_empty(), "every flame out: no wall")
		p.global_position.x = 640.0 - sg * 60.0
		var through: float = await _push(p, fwd, 1.5)
		check((through - 640.0) * sg > 30.0, "...and the way is open (%.0f)" % through)
		# every cell, alone: either it shuts the way or it is a doorway's ember, and that goes out with the next jet near it
		var loose := 0
		for i in ff.cell_count:
			if ff._barred[i] != 0:
				continue
			_only_lit(ff, ff.cell_x(i), ff.cell_x(i))
			if ff.walls().is_empty():
				ff.spray_span(ff.cell_x(i) + 60.0, ff.cell_x(i) + 80.0, 900 + i)
				loose += 1 if ff.any_burning() else 0
		check(loose == 0, "no flame is left burning that does not shut the way (%d)" % loose)
		# the stairs themselves alight: the whole stairwell is shut, the wall beside it too
		_only_lit(ff, 170.0 if down_left else 1180.0, 175.0 if down_left else 1185.0)
		check(ff.stair_fire_lit(), "(the down stairwell burns)")
		var stair = fl.get_node("stair_left_down_trigger" if down_left else "stair_right_down_trigger")
		p.global_position.x = 400.0 if down_left else 950.0
		await _push(p, fwd, 3.0)
		check(not stair.player_nearby and not stair.player_on_banister, "a burning stairwell cannot be reached, nor the wall beside it (%.0f)" % p.global_position.x)
		# cut off between two patches: back up, never on down
		_only_lit(ff, 500.0, 500.0)
		ff.ignite_span(760.0, 760.0)
		p.global_position.x = 640.0
		await _frames(3)
		check(ff.cut_off(640.0) and not ff.cut_off(start), "between two patches is cut off; by the stairs is not")
		p.global_position.x = 640.0
		var on: float = await _push(p, fwd, 3.0)
		check((on - (500.0 if down_left else 760.0)) * sg < 0.0, "cut off, the way DOWN is still shut (%.0f)" % on)
		p.global_position.x = 640.0
		var out: float = await _push(p, back, 3.0)
		check((out - (760.0 if down_left else 500.0)) * sg < -40.0, "...but they can run back toward the stairs up (%.0f)" % out)
		WorldState.god_mode = false
		await _drop(fl)
	# a light fire is no wall
	var lf = await _floor(12, WorldState.DEV_HAZARD_FIRE)
	_empty(lf)
	_only_lit(lf._fire_field, 640.0, 700.0)
	WorldState.god_mode = true
	lf.get_node("Player").global_position.x = 800.0
	var lx: float = await _push(lf.get_node("Player"), "move_left", 3.0)
	check(lf._fire_field.walls().is_empty() and lx < 560.0, "a LIGHT fire can be crossed (%.0f)" % lx)
	WorldState.god_mode = false
	await _drop(lf)


# --- canister -----------------------------------------------------------------------------------------------------------------------

## Jets a player needs from the arrival stairs to the last flame, spraying from the edge of the heat: 85 px behind, 175 ahead (Player.EXTINGUISH_*).
func _jets(ff, down_left: bool) -> int:
	var n := 0
	while ff.any_burning() and n < 60:
		var lit: Array = []
		for i in ff.cell_count:
			if ff.state_of(i) == 1:
				lit.append(ff.cell_x(i))
		var near: float = lit.max() if down_left else lit.min()
		var stand: float = near + (33.0 if down_left else -33.0)
		n += 1
		if down_left:
			ff.spray_span(stand - 175.0, stand + 85.0, n)
		else:
			ff.spray_span(stand - 85.0, stand + 175.0, n)
	return n


func _test_canister() -> void:
	var fl = await _floor(12, WorldState.DEV_HAZARD_FIRE2)
	_empty(fl)
	var ff = fl._fire_field
	var p = fl.get_node("Player")
	WorldState.god_mode = true
	_only_lit(ff, 640.0, 700.0)
	var n0: int = ff.burning_count()
	WorldState.add_to_inventory("036")
	p.global_position.x = 780.0
	p.animated_sprite.flip_h = true
	for jet in [1, 2, 3]:
		await p.use_item(0)
		await _frames(20)
		if jet == 1:
			check(ff.burning_count() == n0 and ff._fight_over(600.0, 760.0) == 2, "one jet beats a blaze back a step and puts nothing out (%d cells, %d to go)" % [ff.burning_count(), ff._fight_over(600.0, 760.0)])
			var snap: Array = ff.export_state()
			ff.import_state(snap)
			check(ff.burning_count() == n0 and ff._fight_over(600.0, 760.0) == 2, "...and it is still beaten back when the floor is rebuilt")
			check(ff.code_burning(int(snap[ff.cell_at(660.0)])), "...and the journal's map still reads it as fire")
		elif jet == 2:
			check(ff.burning_count() == n0, "two jets: still burning")
	check(not ff.any_burning(), "three jets put it out")
	check(WorldState.inventory.size() == 1 and int(WorldState.inventory[0].uses_remaining if "uses_remaining" in WorldState.inventory[0] else 2) == 2, "...for three of the canister's five uses")
	WorldState.god_mode = false
	await _drop(fl)
	# what a whole blaze costs, over real floors and seeds
	var total := 0.0
	var worst := 0
	var least := 99
	var runs := 0
	for s in range(24):
		var f: int = 5 + s % 20
		_fresh()
		WorldState.master_seed = 9100 + s
		WorldState.current_floor = f
		WorldState.current_run = 2
		WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE2
		WorldState.dev_fire_origin = f
		var b = await _build(f, true)
		b._fire_field.set_process(false)
		var j := _jets(b._fire_field, WorldState.stair_down_side(f) == "left")
		total += j
		worst = maxi(worst, j)
		least = mini(least, j)
		runs += 1
		b.queue_free()
		await get_tree().process_frame
	print("  a whole blaze takes %.1f jets on average (%d-%d) = %.1f canisters of 5" % [total / runs, least, worst, total / runs / 5.0])
	check(least > 5 and total / runs > 10.0 and total / runs < 15.0 and worst <= 20, "never one canister; two to three on average, spraying perfectly")
	# a light fire: one jet a cell, as before
	fl = await _floor(12, WorldState.DEV_HAZARD_FIRE)
	_only_lit(fl._fire_field, 640.0, 700.0)
	fl._fire_field.spray_span(600.0, 760.0, 1)
	check(not fl._fire_field.any_burning(), "a LIGHT fire still goes out to one jet")
	await _drop(fl)


# --- toll ---------------------------------------------------------------------------------------------------------------------------

func _points(p) -> int:
	return int(p.health_state) * 2 + int(p.burn_points)


func _test_toll() -> void:
	var fl = await _floor(12, WorldState.DEV_HAZARD_FIRE)
	_empty(fl)
	var ff = fl._fire_field
	var p = fl.get_node("Player")
	_only_lit(ff, 640.0, 740.0)
	p.health_state = 0
	WorldState.player_health = 0
	p.burn_points = 0
	fl._burn_clock.wait = 0.0              # in one building in a dozen they come down the stairs INTO the fire and have just paid: the dash would rightly be free
	p.global_position.x = 900.0
	var far: float = await _push(p, "move_left", 2.4, true)
	check(far < 600.0 and _points(p) == 1, "a dash across a light fire costs one tick, half a stage (%.0f, %d)" % [far, _points(p)])
	await _frames(150)
	# two patches in one dash: one tick
	_only_lit(ff, 740.0, 740.0)
	ff.ignite_span(620.0, 640.0)
	p.burn_points = 0
	p.health_state = 0
	WorldState.player_health = 0
	p.global_position.x = 860.0
	await _push(p, "move_left", 1.6, true)
	check(p.global_position.x < 590.0 and _points(p) == 1, "two patches in one dash are one toll (%.0f, %d)" % [p.global_position.x, _points(p)])
	await _frames(150)
	# the roll
	p.burn_points = 0
	p.global_position.x = 690.0
	p.animated_sprite.flip_h = true
	Input.action_press("move_left")
	await _frames(1)
	p._start_roll()
	await _frames(28)
	Input.action_release("move_left")
	check(_points(p) == 1, "a roll through the flames pays it too (%d)" % _points(p))
	await _drop(fl)
	var clock := BurnClock.new()
	check(not clock.tick(0.1, true, null) and not clock.tick(0.1, false, p if is_instance_valid(p) else null), "(nobody in the flames: no burn)")


# --- flood --------------------------------------------------------------------------------------------------------------------------

## A seed whose floor 15 is a lone origin (nothing else within three floors).
func _lone_origin() -> void:
	for s in range(1, 20000):
		WorldState.master_seed = s
		WorldState.cast_seed = -1
		if not WorldState._fire_origin_seeded(15):
			continue
		var alone := true
		for f in range(9, 22):
			alone = alone and (f == 15 or not WorldState._fire_origin_seeded(f))
		if alone:
			return


func _test_flood() -> void:
	_fresh()
	_lone_origin()
	WorldState.current_run = 2
	check(WorldState.fire_intensity(15) == 1 and WorldState.fire_intensity(14) == 0 and WorldState.fire_intensity(16) == 0, "(run 2: 15 a blaze, its neighbours alight)")
	check(WorldState.flood_floors(18) == [23, 22, 21, 20, 19, 18, 17, 16, 15, 14, 13], "the pipes reach five floors either way")
	check(WorldState.flood_floors(3) == [8, 7, 6, 5, 4, 3, 2] and WorldState.flood_floors(27)[0] == 29, "...and stop at the building's ends")
	check(WorldState.flood_refusal(18, 15) == "It needs a fuse." and not WorldState.flood_floor(18, 15), "no fuse, no water")
	for i in 3:
		WorldState.add_to_inventory("020")
	check(not WorldState.flood_floor(21, 15) and not WorldState.flood_floor(18, 18) and WorldState.fuse_count() == 3, "out of reach, or nothing burning: refused, and no fuse spent")
	check(WorldState.flood_floor(18, 15) and WorldState.fuse_count() == 2, "one fuse floods floor 15")
	check(WorldState.fire_intensity(15) == -1 and WorldState.fire_intensity(14) == 0 and WorldState.fire_intensity(16) == 0, "...and only floor 15: its neighbours burn on")
	check(WorldState.apartment_fire_stage(15, 1) == -1 and WorldState.fire_scar_zone(15) == "all", "its flats are out too, and the corridor stays black")
	check(not WorldState.is_stair_blocked(15), "no barricade appears where the flames were")
	check(WorldState.flood_refusal(18, 15) == "Already flooded." and not WorldState.flood_floor(18, 15) and WorldState.fuse_count() == 2, "twice is refused")
	# saved
	var js = JSON.parse_string(JSON.stringify({"a": WorldState.floor_flooded, "b": WorldState.fire_origin_flooded}))
	check(js["a"] == WorldState.floor_flooded and int(js["b"]["15"]) == 2, "the flood survives JSON (string keys)")
	WorldState.save_game("res://scenes/maintenance.tscn", false)
	WorldState.floor_flooded = {}
	WorldState.fire_origin_flooded = {}
	WorldState.load_game()
	check(WorldState.is_floor_flooded(15) and WorldState.fire_intensity(15) == -1 and WorldState.fire_intensity(14) == 0, "...and a save and load")
	# the next run
	WorldState.current_run = 3
	check(WorldState.fire_intensity(15) == -1, "run 3: the flooded origin never burns again")
	check(WorldState.fire_intensity(14) == 1 and WorldState.fire_intensity(16) == 1, "...the floors it had already lit got worse")
	check(WorldState.fire_intensity(13) == -1 and WorldState.fire_intensity(17) == -1, "...and it lit no new one")
	check(not WorldState.is_floor_flooded(15), "the mist is gone by the next run")
	# a floor the fire only crept onto
	_fresh()
	_lone_origin()
	WorldState.current_run = 2
	WorldState.add_to_inventory("020")
	check(WorldState.flood_floor(18, 14) and WorldState.fire_intensity(14) == -1 and WorldState.fire_intensity(15) == 1, "flooding a floor the fire crept onto leaves the source burning")
	WorldState.current_run = 3
	check(WorldState.fire_intensity(14) == 1, "...so it can catch again next run")
	WorldState.add_to_inventory("020")
	check(WorldState.fire_intensity(15) == 2 and WorldState.flood_refusal(18, 15).begins_with("Burnt out"), "a burnt-out floor cannot be flooded")
	WorldState.new_game()
	check(WorldState.floor_flooded.is_empty() and WorldState.fire_origin_flooded.is_empty(), "a new game starts dry")
	# is there always a panel in reach from above? (the reason no fire burns on 27-30)
	var none := 0
	for f in range(2, 27):
		var ok := false
		for r in range(f + 1, f + 6):
			ok = ok or WorldState.is_maintenance_floor(r)
		none += 0 if ok else 1
	check(none == 0, "every floor that can burn has a maintenance room above it, within the pipes' reach")


# --- panel --------------------------------------------------------------------------------------------------------------------------

func _test_panel() -> void:
	_fresh()
	WorldState.current_floor = 18
	WorldState.current_run = 2
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE2
	WorldState.dev_fire_origin = 15
	var room = load("res://scenes/maintenance.tscn").instantiate()
	add_child(room)
	await _frames(4)
	var p = room.get_node("Player")
	var at := {}
	for x in [150.0, 190.0, 220.0, 235.0, 264.0, 285.0, 295.0, 312.0, 355.0]:
		p.global_position.x = x
		at[x] = room._station_x()
	check(at[190.0] == 190.0 and at[264.0] == 264.0 and at[312.0] == 312.0, "bench, sprinklers and fuse box each answer in front of themselves")
	check(at[220.0] == 190.0 and at[235.0] == 264.0 and at[285.0] == 264.0 and at[295.0] == 312.0, "...and the nearest one between them")
	check(room.get_node_or_null("SprinklerPanel") != null and room.get_node("SprinklerPanel").frame == 0, "the panel is on the wall, its base empty")
	room.open_sprinklers()
	var ui = room._sprinkler_ui
	check(ui.visible and get_tree().paused and ui.is_in_group("modal_panel"), "the map opens and pauses the game")
	check(ui.rows.size() == 11 and ui.rows[15].word() == "Blaze" and ui.rows[14].word() == "Fire" and ui.rows[20].word() == "Clear", "it reads each floor: 15 BLAZE, 14 FIRE, 20 CLEAR")
	check(ui.selected == 15, "it opens on the blaze (%d)" % ui.selected)
	ui.press_flood()
	check(ui.visible and "fuse" in ui._msg.text and WorldState.fire_intensity(15) == 1, "without a fuse it says so: \"%s\"" % ui._msg.text)
	WorldState.add_to_inventory("020")
	ui.refresh()
	ui.select(20)
	ui.press_flood()
	check(ui.visible and WorldState.fuse_count() == 1, "a clear floor is refused and the fuse kept: \"%s\"" % ui._msg.text)
	ui.select(15)
	ui.press_flood()
	check(not ui.visible and not get_tree().paused and WorldState.fuse_count() == 0 and WorldState.is_floor_flooded(15), "FLOOD spends the fuse, floods 15 and closes")
	check(room.get_node("SprinklerPanel").frame == 1, "...and the panel shows its fuse burning")
	var heard := false
	for c in room.get_children():
		heard = heard or (c is AudioStreamPlayer and c.stream == room.SPRINKLER_SOUND)
	check(heard, "...and the pump is heard")
	room.open_sprinklers()
	check(ui.rows[15].word() == "Flooded", "opened again, 15 reads FLOODED")
	# the way out, with the real key: once with the HUD up (Game shuts it), once without (the panel does it itself) - a paused game nobody can leave is the worst thing a panel can do
	HUD.show_hud()
	await _esc()
	check(not ui.visible and not get_tree().paused, "ESC shuts the map and the game goes on")
	room.open_sprinklers()
	var hud_was: bool = HUD.visible
	HUD.visible = false
	await _esc()
	check(not ui.visible and not get_tree().paused, "...and with no HUD up it still does")
	HUD.visible = hud_was
	await _frames(2)
	room.queue_free()
	await get_tree().process_frame


func _esc() -> void:
	for on in [true, false]:
		var k := InputEventKey.new()
		k.physical_keycode = KEY_ESCAPE
		k.keycode = KEY_ESCAPE
		k.pressed = on
		Input.parse_input_event(k)
		await get_tree().process_frame
	await get_tree().process_frame


# --- mist ---------------------------------------------------------------------------------------------------------------------------

func _test_mist() -> void:
	_fresh()
	WorldState.current_floor = 15
	WorldState.current_run = 2
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE2
	WorldState.dev_fire_origin = 15
	WorldState.add_to_inventory("020")
	check(WorldState.flood_floor(18, 15), "(15 is flooded)")
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	WorldState.god_mode = true
	var fl = await _build(15)
	check(fl._fire_field == null and fl.get_node_or_null("FloodMist") != null, "no fire, and the mist")
	_empty(fl)
	var p = fl.get_node("Player")
	var z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	fl.add_child(z)
	z.set_physics_process(false)
	z.global_position = Vector2(p.global_position.x + (400.0 if p.global_position.x < 600.0 else -400.0), 370.0)
	await get_tree().process_frame
	await get_tree().process_frame
	check(z.modulate.get_luminance() < 0.14 and z.modulate.a > 0.8, "a creature across the corridor is a dark shape (%.2f)" % z.modulate.get_luminance())
	z.global_position.x = p.global_position.x + 30.0
	await get_tree().process_frame
	await get_tree().process_frame
	check(z.modulate.get_luminance() > 0.3 and z.modulate.get_luminance() < 0.6, "...and only half seen at arm's length (%.2f)" % z.modulate.get_luminance())
	check(p.modulate == Color.WHITE, "the player is not")
	WorldState.god_mode = false
	await _drop(fl)
	var bd = await _build(15, true)
	check(bd.get_node_or_null("FloodMist") != null, "the stair pan's backdrop has the mist too")
	bd.queue_free()
	await get_tree().process_frame
	var dry = await _build(20, true)
	check(dry.get_node_or_null("FloodMist") == null, "a floor nobody flooded has none")
	dry.queue_free()
	await get_tree().process_frame
