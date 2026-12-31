extends Node

# THE BANISTER (owner round 31e): "If it's a down stairwell rather than having a wall we should have a bannister that players can
# jump down just like with a balcony. If they jump down they can get hurt but their landing would be in the correct position for
# arrival on the next floor down." Checks: every DOWN stairwell carries a banister zone exactly over the floor below's arrival
# spot; the jump needs two presses; it's refused in the same states as the stairs (NOT by a barricade since round 54c: the pile sits on
# the steps, the banister is the way past it - a second live jump goes over a real barricade and checks it cost no rest slot, no building
# shift and no stamina, and left the barricade up); a real jump pans down a
# floor, lands on the arrival spot, hurts 1-2 (none in god mode), takes no follower and hands control back clean.
# Run: godot --headless res://tests/banister_test.tscn

var failures: int = 0
const SW := preload("res://scripts/stairwell.gd")


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== banister test ===")
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.opener_seen = true
	_test_banister_over_arrival()
	_test_fall_geometry()
	_test_one_hint_at_a_time()
	await _test_live_vault()
	await _test_live_vault(true)       # round 54c: the same jump, over a barricade
	await _test_live_vault(false, true)       # round 54c: the same jump with Soft Landing (twice, so the fall is not left to a die roll)
	_test_soft_landing_roll()
	Engine.time_scale = 1.0
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


## The fall's roll on its own (no scene): one or two states, Soft Landing takes one off, god mode takes none. 200 rolls cannot all land on one face by chance (0.5^200).
func _test_soft_landing_roll() -> void:
	print("[the vault's injury roll, with and without Soft Landing]")
	WorldState.permanent_perks.clear()
	WorldState.quest_upgrades.clear()
	WorldState.god_mode = false
	var sw = SW.new()
	WorldState.active_upgrades = []
	var plain := {}
	for i in 200:
		plain[sw.vault_injury()] = true
	check(plain.has(SW.VAULT_INJURY_MIN) and plain.has(SW.VAULT_INJURY_MAX) and plain.size() == 2, "a bare character takes one or two states (%s)" % str(plain.keys()))
	WorldState.active_upgrades = ["U_soft"]
	var soft := {}
	for i in 200:
		soft[sw.vault_injury()] = true
	check(soft.has(SW.VAULT_INJURY_MIN - 1) and soft.has(SW.VAULT_INJURY_MAX - 1) and soft.size() == 2, "Soft Landing takes a state off: nothing or one (%s)" % str(soft.keys()))
	WorldState.active_upgrades = ["U_soft", "U_soft", "U_soft"]
	check(sw.vault_injury() == 0, "…and never under zero, however many are stacked")
	WorldState.active_upgrades = []
	WorldState.god_mode = true
	check(sw.vault_injury() == 0, "god mode takes none")
	WorldState.god_mode = false
	sw.free()


func _live_down(root: Node, fnum: int = -1) -> Node:
	# The floor's real DOWN stairwell: by its side (a passive build has every trigger switched off, so not by process mode).
	for n in root.get_children():
		if n is Area2D and n.get_script() == SW and n.direction == "down":
			if fnum >= 0 and n.stair_side != WorldState.stair_down_side(fnum):
				continue
			if fnum < 0 and n.process_mode == Node.PROCESS_MODE_DISABLED:
				continue
			return n
	return null


func _shown(owner: Node) -> String:
	var p: Panel = HUD.world_prompt_panel(owner)
	if p == null or not p.visible:
		return ""
	return (p.find_children("*", "Label", true, false)[0] as Label).text


## Owner round 33: "the text for listen and jump over overlap… we also don't need both texts to be there. Players can have it
## once in tutorial, one followed by the other. Doesn't always need both when descending."
func _test_one_hint_at_a_time() -> void:
	print("[stair hints: never both, listen then jump, each taught once]")
	var saved: Dictionary = WorldState.hints_taught.duplicate()
	WorldState.hints_taught = {}
	if WorldState.is_stair_blocked(15):                     # (a building of its own every time: some have a pile on these very steps, and then the steps speak of the pile - asked for at the end)
		WorldState.clear_stair_block(15)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = 15
	bf.passive = true
	WorldState.current_floor = 15
	add_child(bf)
	var t = _live_down(bf, 15)
	check(t != null and t.banister != null, "floor 15 has a down stairwell with a banister")
	if t == null or t.banister == null:
		bf.free()
		WorldState.hints_taught = saved
		return
	# First pass at the half-wall (you cross it before the steps): listen not yet taught → no jump hint.
	t.player_on_banister = true
	t._update_hint(0.1)
	check(_shown(t.banister) == "" and _shown(t) == "", "first visit to the half-wall: no hint before listening is taught")
	t.player_on_banister = false
	t._on_banister_exited(_fake_player())
	# The steps: the listen hint, alone.
	t.player_nearby = true
	t._update_hint(0.1)
	check(_shown(t).contains("Listen below") and _shown(t.banister) == "", "at the steps: the listen hint, alone")
	t._update_hint(1.0)
	check(not WorldState.hint_taught(t.HINT_LISTEN), "not taught after 1.1 s")
	t._update_hint(2.0)
	check(WorldState.hint_taught(t.HINT_LISTEN), "taught after 3 s up")
	check(_shown(t).contains("Listen below"), "…but it stays up until you leave the steps")
	t._on_body_exited(_fake_player())
	check(_shown(t) == "", "leaving the steps hides it")
	# Now the half-wall: the jump hint, alone.
	t.player_on_banister = true
	t._update_hint(0.1)
	check(_shown(t.banister).contains("Jump over the wall") and _shown(t) == "", "then at the half-wall: the jump hint, alone")
	t._update_hint(3.0)
	check(WorldState.hint_taught(t.HINT_JUMP), "the jump is taught after 3 s up")
	t._on_banister_exited(_fake_player())
	check(_shown(t.banister) == "", "leaving the half-wall hides it")
	# Both taught: a later descent shows neither, in either zone.
	t.player_nearby = true
	t._update_hint(0.1)
	check(_shown(t) == "" and _shown(t.banister) == "", "later visit to the steps: no hint")
	t._on_body_exited(_fake_player())
	t.player_on_banister = true
	t._update_hint(0.1)
	check(_shown(t) == "" and _shown(t.banister) == "", "later visit to the half-wall: no hint")
	t._on_banister_exited(_fake_player())
	# Using the key teaches it too, and the profile keeps it.
	WorldState.hints_taught = {}
	WorldState.note_hint_taught(t.HINT_LISTEN)
	WorldState.load_profile()
	check(WorldState.hint_taught(t.HINT_LISTEN) and not WorldState.hint_taught(t.HINT_JUMP), "taught hints survive a profile reload")
	# A pile on the steps is what the steps speak of, whatever has or has not been taught: never the listening as well.
	WorldState.hints_taught = {}
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_BARRICADE
	WorldState.stair_blocks_cleared.clear()
	t.player_nearby = true
	t._update_hint(3.0)
	check(WorldState.is_stair_blocked(15) and (_shown(t).contains("Tear it down") or _shown(t).contains("Pry it open")) and not _shown(t).contains("Listen") and _shown(t.banister) == "",
		"barricaded steps: the prompt is the pile's, alone (%s)" % _shown(t))
	check(not WorldState.hint_taught(t.HINT_LISTEN), "…and that teaches nobody to listen")
	t._on_body_exited(_fake_player())
	check(_shown(t) == "", "…and it goes with them")
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	bf.free()
	_fake.free()
	WorldState.hints_taught = saved
	WorldState.save_profile()


var _fake: Node2D = null


func _fake_player() -> Node2D:
	# The stairwell matches its body by name (one stand-in, kept for the whole check — freed ones linger a frame and rename the next).
	if _fake == null:
		_fake = Node2D.new()
		add_child(_fake)
		_fake.name = "Player"
	return _fake


func _test_banister_over_arrival() -> void:
	print("[every DOWN stairwell has a banister, straight over the floor below's arrival spot]")
	for fnum in [30, 29, 16, 15, 2, 1]:
		var scene_path: String = StairPan.scene_for_floor(fnum)
		var s = load(scene_path).instantiate()
		if "setup_floor" in s:
			s.setup_floor = fnum
			s.passive = true
		WorldState.current_floor = fnum
		add_child(s)
		var t = _live_down(s, fnum)
		check(t != null and t.banister != null, "floor %d: the down stairwell has a banister zone" % fnum)
		if t != null and t.banister != null:
			var want: float = StairPan.dest_spawn(fnum - 1, true).x
			check(is_equal_approx(t.banister_x(), want),
				"floor %d: banister at x %.0f = floor %d's arrival x %.0f" % [fnum, t.banister_x(), fnum - 1, want])
			var shape := t.banister.get_child(0) as CollisionShape2D
			check(shape != null and is_equal_approx(t.banister.global_position.x + shape.position.x, want),
				"floor %d: its trigger is centred there too" % fnum)
			check(t.prefers_banister(want) and not t.prefers_banister(t.global_position.x),
				"floor %d: at the banister W jumps, at the steps W takes the stairs" % fnum)
		s.free()
	# The UP stairwells have none.
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = 15
	bf.passive = true
	add_child(bf)
	var ups := 0
	for n in bf.get_children():
		if n is Area2D and n.get_script() == SW and n.direction == "up" and n.banister != null:
			ups += 1
	check(ups == 0, "no UP stairwell has a banister (%d)" % ups)
	bf.free()


func _test_fall_geometry() -> void:
	print("[the fall: the cut flips only while the player is wholly between the two floors]")
	var off: float = StairPan.FLOOR_BAND_H
	var gap: Vector2 = StairPan.vault_gap(off)
	check(gap.x == StairPan.VAULT_RAIL_TOP and gap.y == StairPan.VAULT_OPENING_TOP + off and gap.x < gap.y,
		"hidden from the handrail (%.0f) to the next floor's opening top (%.0f)" % [gap.x, gap.y])
	# The floor below's corridor ceiling starts INSIDE the gap — what's hidden is the slab between the floors, nothing on either.
	check(gap.x < StairPan.FLOOR_BAND_TOP + off and StairPan.FLOOR_BAND_TOP + off < gap.y,
		"the floor-to-floor seam (%.0f) lies inside the hidden band" % (StairPan.FLOOR_BAND_TOP + off))
	# The shader's band is inert by default (the stairs' own slice is untouched by it).
	check(StairPan.SHRED_SHADER.contains("gap_top = 999999.0") and StairPan.SHRED_SHADER.contains("gap_bottom = -999999.0"),
		"the gap band defaults to off")
	# The rail the player climbs is the rail the art draws: the sprite's top + EXT rows + the art's RAIL_Y (66).
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	var spr: Sprite2D = bf.get_node("HallwayStaircaseLeft")
	var top: float = spr.position.y - spr.texture.get_height() * 0.5
	check(is_equal_approx(top, StairPan.VAULT_OPENING_TOP), "the stair art's top is VAULT_OPENING_TOP (%.1f)" % top)
	check(is_equal_approx(top + 29.0 + 66.0, StairPan.VAULT_RAIL_TOP), "VAULT_RAIL_TOP is the drawn cap (%.1f)" % (top + 95.0))
	# ...and measured from the texture: down the column through the half-wall, the first row that isn't the dark well is the cap's
	# top (owner round 31g: a solid half-wall with a timber capping rail, not spindles).
	var img: Image = spr.texture.get_image()
	var cap_row := -1
	for yy in range(62, img.get_height()):   # below the window (its sill ends ~row 60)
		var c: Color = img.get_pixel(60, yy)
		if c.r > 0.45 and c.r > c.b + 0.12:
			cap_row = yy
			break
	check(cap_row >= 0 and is_equal_approx(top + float(cap_row), StairPan.VAULT_RAIL_TOP),
		"the drawn cap's top (world %.0f) is where the jump climbs to (%.0f)" % [top + float(cap_row), StairPan.VAULT_RAIL_TOP])
	var solid := true
	for yy in range(cap_row + 5, cap_row + 24, 3):
		for xx in range(43, 77):                           # the whole width — spindles would leave gaps onto the dark well
			if img.get_pixel(xx, yy).get_luminance() < 0.12:
				solid = false
	check(solid, "below the cap is a solid wall face, not gaps onto the dark well")
	bf.free()


func _test_live_vault(barricaded: bool = false, soft: bool = false) -> void:
	print("[a real jump from floor 15%s%s: two presses, a pan down, landed on the arrival spot, %s]" % [" OVER A BARRICADE" if barricaded else "", " WITH TWO SOFT LANDINGS" if soft else "", "unhurt" if soft else "hurt"])
	# Exact injuries need a bare character (a perk the sandbox profile kept would shave the fall), and two Soft Landings take BOTH of the fall's one-or-two states off, so the landing is deterministic.
	WorldState.permanent_perks.clear()
	WorldState.quest_upgrades.clear()
	WorldState.active_upgrades = ["U_soft", "U_soft"] if soft else []
	var found := false
	for sd in range(5150, 6150):
		WorldState.master_seed = sd
		if WorldState.is_stair_blocked(15) == barricaded and WorldState.fire_intensity(15) <= 0 and WorldState.fire_intensity(14) <= 0 \
				and WorldState.stair_enemy_count(15) == 0:
			found = true
			break
	check(found, "setup: a seed where floor 15's stairwell is %s" % ("BARRICADED (a real seeded one)" if barricaded else "clear"))
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.god_mode = false
	# What a hand-pried crossing would have cost - the jump must cost none of it (round 54c).
	var seed0: int = WorldState.master_seed
	var rest0: bool = WorldState.rest_available
	var forfeit0: bool = WorldState.rest_forfeit_pending
	WorldState.stamina = 77.0
	if barricaded:
		check(WorldState.is_stair_blocked(15) and not WorldState.is_stair_block_cleared(15), "setup: the stairwell is barricaded and not cleared")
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
	var t = _live_down(get_tree().current_scene)
	check(t != null, "floor 15 has a live down stairwell")
	if t == null:
		return
	var player = get_tree().get_first_node_in_group("player")
	player.global_position = Vector2(t.banister_x(), 386.0)
	# Refusals — no side effects, no jump.
	player.is_dead = true
	check(t.vault_refusal(player) == "busy", "refused while dead")
	player.is_dead = false
	player.is_cutscene = true
	check(t.vault_refusal(player) == "busy", "refused mid-cutscene")
	player.is_cutscene = false
	# Round 54c: a barricade no longer refuses the jump (the pile is on the steps, the banister is clear) - the way past it with no crowbar.
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_BARRICADE
	check(WorldState.is_stair_blocked(15) and t.vault_refusal(player) == "", "a barricaded stairwell does NOT refuse the jump (the pile is on the steps)")
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	check(t.vault_refusal(player) == "", "free to jump otherwise")
	# Two presses.
	t._vault_confirm_time = -100.0
	check(not t.vault_banister(), "the first press only warns")
	check(HUD.feedback_label.text.contains("long drop") and HUD.feedback_label.text.contains("choked") == barricaded,
		"…and says what it is%s (%s)" % [" - and that the stairs are choked but the banister is clear" if barricaded else "", HUD.feedback_label.text])
	check(not StairPan.panning and WorldState.current_floor == 15, "…and nothing moves")
	var hp0: int = player.health_state
	var scale0: Vector2 = player.get_node("AnimatedSprite2D").scale
	Engine.time_scale = 4.0
	check(t.vault_banister(), "the second press jumps")
	check(StairPan.panning, "the jump is a pan (no fade)")
	var guard := 0
	while (StairPan.panning or Transition.busy) and guard < 3000:
		await get_tree().process_frame
		guard += 1
	var hurt: int = player.health_state - hp0 if is_instance_valid(player) else -1
	await get_tree().create_timer(StairPan.VAULT_LAND_TIME + 0.1).timeout
	Engine.time_scale = 1.0
	var scene = get_tree().current_scene
	check(WorldState.current_floor == 14 and scene != null and scene.get("setup_floor") != null, "landed on floor 14")
	var players := get_tree().get_nodes_in_group("player")
	check(players.size() == 1 and players[0] == player, "the same player, only one")
	var arrive: Vector2 = StairPan.dest_spawn(14, true)
	check(player.global_position.distance_to(arrive) < 1.0,
		"on the arrival spot %s (at %s)" % [arrive, player.global_position])
	if soft:
		check(hurt == 0, "two Soft Landings take both states off the fall: it hurts nothing (%d)" % hurt)
	else:
		check(hurt >= SW.VAULT_INJURY_MIN and hurt <= SW.VAULT_INJURY_MAX, "hurt by the fall (%d)" % hurt)
	check(not player.is_cutscene, "control handed back")
	var spr: AnimatedSprite2D = player.get_node("AnimatedSprite2D")
	check(spr.material == null or not (spr.material is ShaderMaterial and spr.material.shader.code.contains("cut_y")),
		"the fall's cut is off the sprite")
	check(spr.scale.is_equal_approx(scale0), "the sprite is back to full size (%s)" % spr.scale)
	check(WorldState.follower_node == null, "nothing followed the jump")
	# A jump costs the fall and NOTHING else - in particular none of what a hand-pry costs (round 54c).
	check(WorldState.master_seed == seed0, "the building did not shift (a hand-pry would have re-rolled the seed)")
	check(WorldState.rest_available == rest0 and WorldState.rest_forfeit_pending == forfeit0, "no rest slot spent")
	check(WorldState.stamina >= 70.0, "not spent: a hand-pry would have left the bar near empty (%.1f)" % WorldState.stamina)
	if barricaded:
		check(WorldState.is_stair_blocked(15) and not WorldState.is_stair_block_cleared(15), "the barricade is STILL up: climbing back needs a crowbar or hands")
	WorldState.god_mode = true
