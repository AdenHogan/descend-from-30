extends Node

# Headless test for the enemy-variety escalation table (docs/THREE_RUN_ARC.md):
# heavies (Big Zombie) migrate UPWARD across the three runs, the type roll is
# deterministic (backdrop == live commit), and a corridor heavy settles on the
# measured floor line. Run:  godot --headless res://tests/enemy_variety_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== enemy variety / escalation test ===")
	_test_table_shape()
	_test_determinism()
	await _test_run1_confined_low()
	await _test_run3_reaches_high()
	await _test_big_settle_y()
	await _test_backdrop_matches_live()
	_test_mix_totals_valid()
	await _test_new_type_scenes()
	await _test_new_types_settle()
	_test_all_types_appear_run3()
	await _test_spitter_spits()
	await _test_spit_crouch_dodge()
	_test_variety_and_flavor()
	await _test_corridor_boss()
	await _test_run_opening_grace()
	await _test_crawler_behaviour()
	await _test_enemy_reach()
	_test_standard_key_full_pockets()
	await _test_hurt_state()
	await _test_hurt_targeting()
	await _test_burning_big_doubles()
	await _test_push_one_at_a_time()
	await _test_big_push_past()
	await _test_crowd_spacing()
	await _test_shuffle_steps()
	await _test_drawn_feet_level()
	await _test_spitter_kites()
	await _test_crawler_pounce()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _test_table_shape() -> void:
	# The infestation only ever gets WORSE run to run, and is always heaviest deep
	# (LOW) and lightest up high (HIGH). Morning's upper floors carry no heavies.
	print("[table shape]")
	WorldState.new_game()
	var low := [WorldState.HEAVY_CHANCE[0][0], WorldState.HEAVY_CHANCE[0][1], WorldState.HEAVY_CHANCE[0][2]]
	var monotonic := true
	for band in range(3):
		for r in range(1, 3):
			if WorldState.HEAVY_CHANCE[band][r] < WorldState.HEAVY_CHANCE[band][r - 1]:
				monotonic = false
	check(monotonic, "heavy chance never decreases across runs (per band)")
	var depth_ordered := true
	for r in range(3):
		if not (WorldState.HEAVY_CHANCE[0][r] >= WorldState.HEAVY_CHANCE[1][r] and WorldState.HEAVY_CHANCE[1][r] >= WorldState.HEAVY_CHANCE[2][r]):
			depth_ordered = false
	check(depth_ordered, "heavies are always densest deep (LOW >= MID >= HIGH)")
	check(low[0] > 0.0, "run 1 already has some heavies deep down (%.2f)" % low[0])
	WorldState.current_run = 1
	check(WorldState.heavy_chance(25) == 0.0, "run 1 upper floors carry NO heavies")
	check(WorldState.heavy_chance(15) == 0.0, "run 1 mid floors carry NO heavies")


func _test_determinism() -> void:
	# The type of a slot is a pure function of (floor, position key, run): identical
	# on repeat, and it re-rolls when the run advances (fresh infestation).
	print("[determinism]")
	WorldState.new_game()
	WorldState.current_run = 2
	var a := WorldState.enemy_type_for(8, "8:600:388")
	var b := WorldState.enemy_type_for(8, "8:600:388")
	check(a == b, "same (floor,key,run) yields the same type every time")
	var seen := {}
	for i in range(40):
		seen[WorldState.enemy_type_for(6, "6:%d:388" % (200 + i * 20))] = true
	check(seen.has("zombie_standard"), "the mix still includes standards")


func _test_run1_confined_low() -> void:
	# Run 1: heavies appear ONLY on low floors. A big sample of a high floor's slots
	# is pure standard; a low floor's sample contains at least one heavy.
	print("[run 1 heavies confined to low floors]")
	WorldState.new_game()
	WorldState.current_run = 1
	var high_heavies := 0
	for i in range(200):
		if WorldState.enemy_type_for(27, "27:%d:388" % (200 + i * 4)) == "zombie_big":
			high_heavies += 1
	check(high_heavies == 0, "no heavies on a high floor in the morning (%d)" % high_heavies)
	var low_heavies := 0
	for i in range(200):
		if WorldState.enemy_type_for(3, "3:%d:388" % (200 + i * 4)) == "zombie_big":
			low_heavies += 1
	check(low_heavies > 0, "some heavies deep down in the morning (%d of 200)" % low_heavies)
	await get_tree().process_frame


func _test_run3_reaches_high() -> void:
	# Run 3 (night): heavies have climbed — even high floors now carry some.
	print("[run 3 heavies reach the upper floors]")
	WorldState.new_game()
	WorldState.current_run = 3
	var high_heavies := 0
	for i in range(300):
		if WorldState.enemy_type_for(27, "27:%d:388" % (200 + i * 3)) == "zombie_big":
			high_heavies += 1
	check(high_heavies > 0, "night heavies reach the top of the building (%d of 300)" % high_heavies)
	await get_tree().process_frame


func _test_big_settle_y() -> void:
	# Guards BIG_ZOMBIE_SETTLED_Y: a live big zombie physically rests where the
	# constant says (its feet on the 419 floor line), so a pan-backdrop heavy placed
	# at that constant doesn't warp on arrival. Fails HERE if the collision changes.
	print("[big zombie settles on the measured line]")
	WorldState.new_game()
	WorldState.current_floor = 12
	while WorldState.fire_intensity(12) >= 0:                  # a building whose own blaze is on this floor turns the creatures round (every kind minds fire since round 59)
		WorldState.master_seed += 1
		WorldState.cast_seed = -1
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = 12
	add_child(bf)
	# Drop the floor's Player so the test enemy has no target to beat to death — a
	# player death would fire the death->time-skip flow (change_scene) and free THIS
	# test scene mid-run (a hang). We only care that the body settles on its line.
	var _pl = bf.get_node_or_null("Player")
	if _pl != null:
		_pl.queue_free()
	for i in range(6):
		await get_tree().process_frame
	var big = load("res://scenes/enemy_zombie_big.tscn").instantiate()
	bf.add_child(big)
	big.global_position = Vector2(640, 388.0)      # overlapping the floor, as a live spawn does
	for i in range(80):                            # fully settles by ~frame 60 (measured)
		await get_tree().process_frame
	check(absf(big.global_position.y - bf.BIG_ZOMBIE_SETTLED_Y) <= 1.0,
		"a live big zombie rests at BIG_ZOMBIE_SETTLED_Y (%.1f vs %.1f)" % [big.global_position.y, bf.BIG_ZOMBIE_SETTLED_Y])
	bf.queue_free()
	await get_tree().process_frame


func _test_backdrop_matches_live() -> void:
	# The pan backdrop and the live commit must pick the SAME types (else a heavy pops
	# in / vanishes at the commit). Build both for a run-3 low floor and compare the
	# set of heavy spawn keys.
	print("[backdrop type mix matches live]")
	WorldState.new_game()
	WorldState.tutorial_completed = true
	WorldState.is_first_run = false
	WorldState.current_run = 3
	# Find a deep floor that actually spawns a heavy this seed, so the parity check
	# isn't satisfied by two empty sets.
	var f := -1
	var live_keys: Array = []
	for cand in range(1, 11):
		WorldState.current_floor = cand
		WorldState.seed_floor_door_states(cand)
		var ks := await _heavy_keys(cand, false)
		if ks.size() > 0:
			f = cand
			live_keys = ks
			break
	check(f > 0, "a deep night floor spawns at least one heavy to compare (floor %d, %d heavies)" % [f, live_keys.size()])
	if f > 0:
		var back_keys := await _heavy_keys(f, true)
		check(live_keys == back_keys, "backdrop heavies match live heavies (%s vs %s)" % [str(live_keys), str(back_keys)])


const NEW_TYPES := {
	"zombie_crawler": ["res://scenes/enemy_zombie_crawler.tscn", "crawler"],
	"zombie_longarm": ["res://scenes/enemy_zombie_longarm.tscn", "longarm"],
	"zombie_spitter": ["res://scenes/enemy_zombie_spitter.tscn", "spitter"],
	"zombie_bulb": ["res://scenes/enemy_zombie_bulb.tscn", "bulb"],     # not a mix roll (scripts/plant_sites.gd places it), but a scene the floor builds: it settles on 419 like the rest
}


func _test_mix_totals_valid() -> void:
	# A mis-tune that pushes the special chances past 1.0 for any (band,run) would make
	# some slots impossible / the standard vanish. Guard the whole table stays < 1.
	print("[mix totals stay under 1.0]")
	var worst := 0.0
	for band in range(3):
		for r in range(3):
			var total: float = WorldState.HEAVY_CHANCE[band][r] + WorldState.CRAWLER_CHANCE[band][r] \
				+ WorldState.LONGARM_CHANCE[band][r] + WorldState.SPITTER_CHANCE[band][r]
			worst = maxf(worst, total)
	check(worst < 1.0, "every (band,run) leaves room for standards (worst sum %.2f)" % worst)


func _test_new_type_scenes() -> void:
	# Each new scene instantiates, joins the shared zombie group + its own, and carries
	# the full animation set the AI plays.
	print("[new type scenes]")
	WorldState.new_game()
	for id in NEW_TYPES:
		var scene = load(NEW_TYPES[id][0])
		check(scene != null, "%s scene loads" % id)
		var z = scene.instantiate()
		add_child(z)
		await get_tree().process_frame
		check(z.is_in_group("zombie"), "%s is in the shared 'zombie' group" % id)
		check(z.is_in_group(NEW_TYPES[id][1]), "%s is in its own group" % id)
		var spr = z.get_node_or_null("AnimatedSprite2D")
		var ok := spr != null
		if ok:
			for anim in ["Idle", "Walk", "Attack", "Hit", "Death"]:
				if not spr.sprite_frames.has_animation(anim):
					ok = false
		check(ok, "%s has Idle/Walk/Attack/Hit/Death animations" % id)
		z.queue_free()
		await get_tree().process_frame


func _test_new_types_settle() -> void:
	# Each new rig's feet land on the 419 floor line (origin 374) — no float, no sink,
	# so a pan-backdrop copy placed at ENEMY_SETTLED_Y doesn't warp on arrival. One floor
	# shared for all three; each settles within a handful of physics frames (break early).
	print("[new types settle on the floor line]")
	WorldState.new_game()
	WorldState.current_floor = 12
	while WorldState.fire_intensity(12) >= 0:                  # a building whose own blaze is on this floor turns the creatures round (every kind minds fire since round 59)
		WorldState.master_seed += 1
		WorldState.cast_seed = -1
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = 12
	add_child(bf)
	# Drop the Player so the test enemies can't kill it (death -> time-skip -> scene
	# change would free this test scene mid-run). We only measure their settle line.
	var _pl = bf.get_node_or_null("Player")
	if _pl != null:
		_pl.queue_free()
	for i in range(4):
		await get_tree().process_frame
	for id in NEW_TYPES:
		var z = load(NEW_TYPES[id][0]).instantiate()
		bf.add_child(z)
		z.global_position = Vector2(640, 388.0)
		for i in range(80):                 # fully settles by ~frame 60 (measured)
			await get_tree().process_frame
		var want: float = bf.ENEMY_SETTLED_Y[id]
		check(absf(z.global_position.y - want) <= 1.5, "%s settles on its line (%.1f vs %.1f)" % [id, z.global_position.y, want])
		z.queue_free()
		await get_tree().process_frame
	bf.queue_free()
	await get_tree().process_frame


func _test_all_types_appear_run3() -> void:
	# Night, deep down: over a big sample, ALL FOUR special types show up (the mix is
	# actually wired, not just the heavy).
	print("[all types appear at night, deep down]")
	WorldState.new_game()
	WorldState.current_run = 3
	var seen := {}
	for i in range(600):
		seen[WorldState.enemy_type_for(4, "4:%d:388" % (150 + i * 2))] = true
	for id in ["zombie_big", "zombie_crawler", "zombie_longarm", "zombie_spitter", "zombie_standard"]:
		check(seen.has(id), "%s appears in the run-3 deep mix" % id)


func _test_spitter_spits() -> void:
	# The Spitter's attack beat launches a projectile toward the player (ranged), not a
	# melee hit — and the projectile travels. Standalone (no floor build): a dummy target
	# stands in for the player so the spit has a direction to fly.
	print("[spitter launches a projectile]")
	WorldState.new_game()
	var holder := Node2D.new()
	add_child(holder)
	var target := Node2D.new()
	target.global_position = Vector2(700, 374.0)
	holder.add_child(target)
	var sp = load("res://scenes/enemy_zombie_spitter.tscn").instantiate()
	holder.add_child(sp)
	sp.global_position = Vector2(400, 374.0)
	await get_tree().process_frame
	sp.player = target
	var before := _count_spit(holder)
	sp._deliver_attack(250.0)
	await get_tree().process_frame
	var after := _count_spit(holder)
	check(after > before, "a spit projectile is launched on the attack beat (%d -> %d)" % [before, after])
	var proj = _first_spit(holder)
	if proj != null:
		# THE GLOB IS SMALLER THAN THE THING THAT SPAT IT (owner 2026-12-03, a screenshot of one wider than its spitter: "this green glob is way too big"): what the player SEES of it
		# (the opaque pixels of its frame x its global scale) against what they see of the spitter (its Idle frame) — it was 95 % of the spitter's width, now under half.
		var gtex: Texture2D = proj._sprite.sprite_frames.get_frame_texture("fly", 0)
		var gimg: Image = gtex.get_image()
		var gused: Rect2i = gimg.get_used_rect()
		var gscale: Vector2 = proj._sprite.get_global_transform().get_scale()
		var stex: Texture2D = sp.animated_sprite.sprite_frames.get_frame_texture("Idle", 0)
		var sused: Rect2i = stex.get_image().get_used_rect()
		var sscale: Vector2 = sp.animated_sprite.get_global_transform().get_scale()
		var gw: float = float(gused.size.x) * absf(gscale.x)
		var gh: float = float(gused.size.y) * absf(gscale.y)
		var sw: float = float(sused.size.x) * absf(sscale.x)
		var sh: float = float(sused.size.y) * absf(sscale.y)
		check(gw <= sw * 0.6 and gh <= sh * 0.4, "the glob is %.0f x %.0f px on screen against the spitter's %.0f x %.0f (at most 60 %% of its width, 40 %% of its height)" % [gw, gh, sw, sh])
		var x0: float = proj.global_position.x
		for i in range(8):
			await get_tree().process_frame
			if not is_instance_valid(proj):
				break
		check(not is_instance_valid(proj) or proj.global_position.x > x0, "the spit travels toward the player (+x)")
	holder.queue_free()
	await get_tree().process_frame


func _test_spit_crouch_dodge() -> void:
	# A CROUCHING player ducks under the spit (it sails over — a ranged dodge); STANDING takes
	# the hit. Uses a minimal player-group stub so we can count receive_hit precisely.
	print("[spit crouch dodge]")
	var StubScript := GDScript.new()
	StubScript.source_code = "extends Node2D\nvar is_crouching := false\nvar hits := 0\nfunc receive_hit(_d): hits += 1\n"
	StubScript.reload()
	for crouching in [true, false]:
		var target = StubScript.new()
		target.add_to_group("player")
		add_child(target)
		target.global_position = Vector2(700, 374.0)
		target.is_crouching = crouching
		await get_tree().process_frame
		var proj = load("res://scripts/spit_projectile.gd").new()
		proj.lob(Vector2(650, 407.0 - 53.9), 1.0, 700.0, 407.0)   # left of the target, lobbed at its x (the stub's feet are 33 below its origin: 374 + 33 = 407; the Pod's mouth is 53.9 above the floor)
		add_child(proj)
		for i in range(40):
			await get_tree().physics_frame
			if not is_instance_valid(proj):
				break
		if crouching:
			check(target.hits == 0, "crouching player DUCKS the spit (hits %d)" % target.hits)
		else:
			check(target.hits == 1, "standing player is HIT by the spit (hits %d)" % target.hits)
		if is_instance_valid(proj):
			proj.queue_free()
		target.queue_free()
		await get_tree().process_frame


func _test_crawler_behaviour() -> void:
	# The Crawler is SLOW and hits for DOUBLE. A push is now a GENERAL push on it too
	# (real knockback, like every other enemy — the old Crawler-only kick-stun was
	# dropped). Plus its run-1 frequency is ~3:1 standards across the building.
	print("[crawler behaviour: slow, double dmg, general push, 3:1]")
	WorldState.new_game()
	var std = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	add_child(std)
	await get_tree().process_frame
	var std_speed: float = std.SPEED
	std.queue_free()
	var cr = load("res://scenes/enemy_zombie_crawler.tscn").instantiate()
	add_child(cr)
	await get_tree().process_frame
	check(cr.SPEED < std_speed, "crawler is slower than a standard (%.0f < %.0f)" % [cr.SPEED, std_speed])
	check(cr.ATTACK_DAMAGE == 2, "crawler bite does DOUBLE damage (ATTACK_DAMAGE=%d)" % cr.ATTACK_DAMAGE)
	# General push: a shove now imparts real knockback velocity (not a rooted stun).
	check(cr.has_method("receive_push"), "crawler supports a general push")
	cr.receive_push(150.0)
	check(absf(cr.velocity.x) > 0.01, "a push knocks the crawler back (vel=%.1f)" % cr.velocity.x)
	# Its collision box is TALLER now so the shove connects even into the blank space
	# above the low body (measured against the standard's box height).
	var cr_shape = cr.get_node_or_null("CollisionShape2D")
	check(cr_shape != null and cr_shape.shape is RectangleShape2D and cr_shape.shape.size.y >= 50.0,
		"crawler collision box is taller (%.0f px)" % (cr_shape.shape.size.y if cr_shape != null and cr_shape.shape is RectangleShape2D else -1.0))
	cr.queue_free()
	await get_tree().process_frame
	# Run-1 frequency ~3:1 through the mid/deep floors. Sample ACROSS many LOW+MID floors (all
	# 0.25 crawler in run 1, clean of the top taper) so the fraction converges to ~0.25 regardless
	# of seed — enemy_type_for's per-slot RNG (one draw off a per-key hash) can bias a single
	# floor's small sample otherwise.
	WorldState.current_run = 1
	var craw := 0
	var fly := 0
	var total := 0
	for f in range(3, 19):
		for i in range(45):
			total += 1
			var et: String = WorldState.enemy_type_for(f, "%d:%d:388" % [f, 150 + i * 7])
			if et == "zombie_crawler" or et == "zombie_flyer":        # (a share of the crawler slots hold a flyer: FLYER_SHARE)
				craw += 1
				if et == "zombie_flyer":
					fly += 1
	var frac := float(craw) / float(total)
	check(frac >= 0.18 and frac <= 0.32, "run-1 crawlers + flyers are ~1-in-4 through the mid/deep floors (%.2f)" % frac)
	var fshare := float(fly) / maxf(1.0, float(craw))
	check(fshare >= 0.25 and fshare <= 0.55, "...and about WorldState.FLYER_SHARE (%.1f) of those slots hold a flyer (%.2f)" % [WorldState.FLYER_SHARE, fshare])
	# Run-1 TOP is mostly regulars: the 2nd floor down (29) carries FAR fewer crawlers than the
	# deep swarm, so two landing side-by-side up top is highly unlikely (owner ask).
	var top := 0
	var deep := 0
	for i in range(600):
		if WorldState.enemy_type_for(29, "29:%d:388" % (150 + i * 2)) == "zombie_crawler":
			top += 1
		if WorldState.enemy_type_for(5, "5:%d:388" % (150 + i * 2)) == "zombie_crawler":
			deep += 1
	check(float(top) / 600.0 < 0.10, "run-1 top (floor 29) is light on crawlers (%.3f)" % (float(top) / 600.0))
	check(deep > top * 3, "the crawler swarm concentrates deep, not up top (%d deep vs %d top)" % [deep, top])


func _special_share(band: int, run: int) -> float:
	return WorldState.HEAVY_CHANCE[band][run] + WorldState.CRAWLER_CHANCE[band][run] \
		+ WorldState.LONGARM_CHANCE[band][run] + WorldState.SPITTER_CHANCE[band][run]


func _run3_lead(band: int) -> String:
	# Which special type is most common in this band at night (the band's "flavour").
	var best := ""
	var best_v := -1.0
	for pair in [["big", WorldState.HEAVY_CHANCE], ["crawler", WorldState.CRAWLER_CHANCE], ["longarm", WorldState.LONGARM_CHANCE], ["spitter", WorldState.SPITTER_CHANCE]]:
		var v: float = pair[1][band][2]
		if v > best_v:
			best_v = v
			best = String(pair[0])
	return best


func _test_variety_and_flavor() -> void:
	# The rebalance's intent, locked: (1) runs 2/3 carry MORE new enemies, including up
	# the building; (2) no single type dominates (variety); (3) each section has a
	# distinct lead type so descending doesn't feel samey.
	print("[variety + sectional flavour]")
	# (1) more new enemies in runs 2/3 — MID and HIGH are no longer sparse.
	check(_special_share(1, 1) >= 0.30, "MID run2 has a real special share (%.2f)" % _special_share(1, 1))
	check(_special_share(1, 2) >= 0.55, "MID run3 is heavily mixed (%.2f)" % _special_share(1, 2))
	check(_special_share(2, 1) >= 0.18, "HIGH run2 is no longer near-empty (%.2f)" % _special_share(2, 1))
	check(_special_share(2, 2) >= 0.40, "HIGH run3 is well mixed (%.2f)" % _special_share(2, 2))
	# (2) variety in the MIXED runs (2/3) — no special type exceeds a cap in a cell there
	# (was: big at 0.30 dominating). Run 1 is exempt: the crawler is deliberately the
	# run-1 swarm at ~0.25 (see below), which isn't "dominating" — it's 1-in-4 vs standards.
	var peak := 0.0
	for t in [WorldState.HEAVY_CHANCE, WorldState.CRAWLER_CHANCE, WorldState.LONGARM_CHANCE, WorldState.SPITTER_CHANCE]:
		for band in range(3):
			for r in range(1, 3):
				peak = maxf(peak, t[band][r])
	check(peak <= 0.24, "no single special type dominates a run-2/3 cell (peak %.2f <= 0.24)" % peak)
	# (3) sectional flavour at night: LOW = swarm (crawler/big), MID = long-arm bruisers, HIGH = the lightest mix. The spitter slot is the POD now
	# (round 51e; owner 2026-12-06: "Pod also higher up, rare at the top, commoner lower"): it no longer INVERTS to own the top, it thickens with every band down.
	check(_run3_lead(0) in ["crawler", "big"], "LOW night lead is the swarm (%s)" % _run3_lead(0))
	check(_run3_lead(1) == "longarm", "MID night lead is the long-arm bruiser (%s)" % _run3_lead(1))
	check(_run3_lead(2) == "crawler", "HIGH night lead is the crawler, no longer the spitter slot (%s)" % _run3_lead(2))
	for r in [1, 2]:
		check(WorldState.SPITTER_CHANCE[0][r] > WorldState.SPITTER_CHANCE[1][r] and WorldState.SPITTER_CHANCE[1][r] > WorldState.SPITTER_CHANCE[2][r],
			"run %d: the Pod thickens with every band down (LOW %.2f > MID %.2f > HIGH %.2f)" % [r + 1, WorldState.SPITTER_CHANCE[0][r], WorldState.SPITTER_CHANCE[1][r], WorldState.SPITTER_CHANCE[2][r]])
	check(WorldState.SPITTER_CHANCE[2][2] <= 0.10 and WorldState.SPITTER_CHANCE[2][1] <= 0.05, "the Pod is RARE up top (HIGH %.2f at night, %.2f in the afternoon)" % [WorldState.SPITTER_CHANCE[2][2], WorldState.SPITTER_CHANCE[2][1]])
	check(_special_share(0, 2) >= _special_share(2, 2) + 0.25, "the deep floors carry a much heavier mix than the top at night (%.2f vs %.2f)" % [_special_share(0, 2), _special_share(2, 2)])
	# The MIGRATING types (big / long-arm / spitter) only ever grow across runs.
	var mono := true
	for t in [WorldState.HEAVY_CHANCE, WorldState.LONGARM_CHANCE, WorldState.SPITTER_CHANCE]:
		for band in range(3):
			for r in range(1, 3):
				if t[band][r] < t[band][r - 1]:
					mono = false
	check(mono, "the migrating types only grow run to run")
	# The Crawler is FRONT-LOADED: the run-1 early swarm. It concentrates DEEP (LOW/MID ~0.25,
	# where the outbreak is worst) and THINS toward the TOP (HIGH run 1 only occasional), so a
	# fresh character on the first floors down meets mostly regulars — no two-crawler ambush on
	# the 2nd floor down (owner ask). Its run-1 value is its peak per band (front-loaded).
	var craw_ok := true
	if WorldState.CRAWLER_CHANCE[0][0] < 0.20 or WorldState.CRAWLER_CHANCE[1][0] < 0.20:
		craw_ok = false                     # a real run-1 swarm deep (LOW) and mid (MID)
	if WorldState.CRAWLER_CHANCE[2][0] >= WorldState.CRAWLER_CHANCE[0][0]:
		craw_ok = false                     # HIGH (top) run-1 is thinned vs the deep swarm
	for band in range(3):
		if WorldState.CRAWLER_CHANCE[band][0] < WorldState.CRAWLER_CHANCE[band][1]:
			craw_ok = false                 # run 1 is its peak per band (front-loaded, not monotonic)
	check(craw_ok, "crawler front-loaded: run-1 swarm deep, thinned up top, its peak per band")
	# Run 1's OTHER new types stay a deep-only taste (only big, low floors).
	check(WorldState.LONGARM_CHANCE[0][0] == 0.0 and WorldState.SPITTER_CHANCE[0][0] == 0.0, "run 1 has no long-arm/spitter yet")
	check(WorldState.HEAVY_CHANCE[1][0] == 0.0 and WorldState.HEAVY_CHANCE[2][0] == 0.0, "run 1 heavies stay deep only")


func _test_run_opening_grace() -> void:
	# The descent starts at 30, so 29/28/27 are the fresh-character opening of EVERY run. They
	# get a grace: NO corridor boss, and tough types (heavy/long-arm/spitter) scaled down — so a
	# gearless run-2/3 start isn't walled. Bosses + full-strength tough types resume at floor 26.
	print("[run-opening grace]")
	WorldState.new_game()
	WorldState.master_seed = 20240117          # fixed so the statistical samples are deterministic
	WorldState.tutorial_completed = true
	WorldState.is_first_run = false
	var no_open_boss := true
	for run in [2, 3]:
		WorldState.current_run = run
		for f in [27, 28, 29]:
			if WorldState.floor_has_boss(f):
				no_open_boss = false
	check(no_open_boss, "no corridor boss on the opening floors 27-29 (runs 2/3)")
	check(WorldState.run_opening_ease(29) < WorldState.run_opening_ease(27),
		"the ease deepens toward the top (29 %.2f < 27 %.2f)" % [WorldState.run_opening_ease(29), WorldState.run_opening_ease(27)])
	check(WorldState.run_opening_ease(26) == 1.0, "floor 26 is full strength (past the opening)")
	# Tough types are rarer on floor 29 than floor 26 at night (the ease actually bites).
	WorldState.current_run = 3
	var tough29 := 0
	var tough26 := 0
	for i in range(400):
		var t29: String = WorldState.enemy_type_for(29, "29:%d:388" % (100 + i * 3))
		var t26: String = WorldState.enemy_type_for(26, "26:%d:388" % (100 + i * 3))
		if t29 == "zombie_big" or t29 == "zombie_longarm" or t29 == "zombie_spitter":
			tough29 += 1
		if t26 == "zombie_big" or t26 == "zombie_longarm" or t26 == "zombie_spitter":
			tough26 += 1
	check(tough29 < tough26, "opening floor 29 carries fewer weapon-needing enemies than floor 26 (%d < %d)" % [tough29, tough26])
	# Bosses remain possible below the opening stretch (deterministic table intent — no seed
	# gamble: positive chance at floor 26 and down, forced to zero on the graced 27-29).
	WorldState.current_run = 2
	check(WorldState.floor_boss_chance(26) > 0.0 and WorldState.floor_boss_chance(2) > 0.0,
		"bosses possible below the opening stretch (fl26 %.2f / fl2 %.2f)" % [WorldState.floor_boss_chance(26), WorldState.floor_boss_chance(2)])
	# HEADCOUNT is capped on the opening floors too (owner round 41): across many buildings, all three runs and every
	# character's multiplier, the corridor never holds more than the cap, the staircases never more than theirs — and the
	# floor just below the stretch still gets the full, uncapped roll (the cap is not a retune of the whole building).
	var worst := {29: 0, 28: 0, 27: 0}
	var worst_stairs := {29: 0, 28: 0, 27: 0}
	var worst26 := 0
	var rolled_untouched := true
	for sd in range(1, 241):
		WorldState.master_seed = sd * 7919
		for run in [1, 2, 3]:
			WorldState.current_run = run
			for f in [29, 28, 27]:
				worst[f] = maxi(int(worst[f]), WorldState.get_floor_zombie_count(f))
				worst_stairs[f] = maxi(int(worst_stairs[f]), WorldState.stair_enemy_count(f))
			worst26 = maxi(worst26, WorldState.get_floor_zombie_count(26))
		for f in [26, 20, 12, 5]:
			if WorldState._base_floor_zombie_count(f) != WorldState._rolled_floor_zombie_count(f):
				rolled_untouched = false
	check(int(worst[29]) <= 2 and int(worst[28]) <= 2 and int(worst[27]) <= 3,
		"the corridor holds at most 2 / 2 / 3 dead on floors 29 / 28 / 27 (worst seen %d / %d / %d)" % [worst[29], worst[28], worst[27]])
	check(int(worst_stairs[29]) == 0 and int(worst_stairs[28]) == 0 and int(worst_stairs[27]) <= 1,
		"no dead on the staircases of 29 / 28, at most one on 27's (worst seen %d / %d / %d)" % [worst_stairs[29], worst_stairs[28], worst_stairs[27]])
	check(worst26 >= 4, "floor 26 (just below the stretch) still rolls busy floors (worst seen %d)" % worst26)
	check(rolled_untouched, "below the opening stretch the count IS the raw seeded roll (the cap changes nothing there)")
	# THE FLATS too (owner 2026-12-26: "way too many servant enemies on the 30th… she kept dying on 30 and 29"), a body that would get up included; below them the raw roll stands
	var over: Array = []
	var deep_worst := 0
	var some := 0
	for ms in 60:
		WorldState.master_seed = 7000 + ms
		WorldState.current_run = 1 + ms % 3
		for f in [30, 29, 28, 27, 25]:
			for c in range(1, 6):
				var apt := "%d0%d" % [f, c]
				var n: int = WorldState.get_apartment_zombie_count(apt)
				if f == 25:
					deep_worst = maxi(deep_worst, n)
					continue
				some += n
				if n + (1 if WorldState.apartment_riser(apt) else 0) > int(WorldState.OPENING_FLAT_CAP[f]):
					over.append(apt)
	check(over.is_empty() and some > 100, "no flat on floors 30-27 holds more than its cap, risers counted (%s; %d things seen)" % [over.slice(0, 4), some])
	check(deep_worst > int(WorldState.OPENING_FLAT_CAP[27]), "floor 25's flats are not capped (worst %d)" % deep_worst)
	await get_tree().process_frame


func _test_corridor_boss() -> void:
	# Corridor bosses appear only in runs 2/3, are tougher, drop NO key but better loot,
	# and stand on the floor line. Deterministic per (floor, run).
	print("[corridor boss]")
	WorldState.new_game()
	WorldState.tutorial_completed = true
	WorldState.is_first_run = false
	# Run 1: NEVER (deterministic — BOSS_CHANCE run-1 column is all 0, so floor_boss_chance
	# is 0 and the roll can't pass). Not a seed gamble.
	WorldState.current_run = 1
	var r1 := 0
	for f in range(2, 30):
		if WorldState.floor_has_boss(f):
			r1 += 1
	check(r1 == 0, "no corridor bosses in run 1 (%d)" % r1)
	# Runs 2/3 CAN set bosses (deterministic table intent — no seed gamble): positive
	# chances, and run 3 is at least as likely as run 2 per band.
	var boss_intent := true
	for band in range(3):
		if WorldState.BOSS_CHANCE[band][1] <= 0.0 or WorldState.BOSS_CHANCE[band][2] <= 0.0:
			boss_intent = false
		if WorldState.BOSS_CHANCE[band][2] < WorldState.BOSS_CHANCE[band][1]:
			boss_intent = false
	check(boss_intent, "runs 2/3 can set bosses; run 3 >= run 2 per band")
	# Find an actual boss floor across runs 2 and 3 (P(none in either) is negligible) to
	# inspect a live one.
	var boss_floor := -1
	var boss_run := 2
	for run in [2, 3]:
		WorldState.current_run = run
		for f in range(2, 30):
			if WorldState.floor_has_boss(f):
				boss_floor = f
				boss_run = run
				break
		if boss_floor > 0:
			break
	check(boss_floor > 0, "a boss floor exists to inspect (floor %d, run %d)" % [boss_floor, boss_run])
	WorldState.current_run = boss_run
	# Determinism.
	if boss_floor > 0:
		check(WorldState.floor_has_boss(boss_floor) == WorldState.floor_has_boss(boss_floor), "floor_has_boss is deterministic")
	# The loot roll returns a valid pool id.
	var pool_ids := {}
	for entry in WorldState.BOSS_LOOT_POOL:
		pool_ids[String(entry[0])] = true
	check(pool_ids.has(WorldState.boss_loot_item("boss:%d:%d" % [boss_floor, boss_run])), "boss loot is drawn from the good-loot pool")
	# Spawn the boss floor and inspect the live boss.
	if boss_floor < 0:
		return
	WorldState.current_floor = boss_floor
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = boss_floor
	add_child(bf)
	var _pl = bf.get_node_or_null("Player")
	if _pl != null:
		_pl.queue_free()                    # no target — don't let the boss trigger a death/skip
	for i in range(80):
		await get_tree().process_frame
	var bosses := get_tree().get_nodes_in_group("corridor_boss")
	var mine := []
	for b in bosses:
		if bf.is_ancestor_of(b):
			mine.append(b)
	check(mine.size() == 1, "exactly one corridor boss on a boss floor (%d)" % mine.size())
	if mine.size() == 1:
		var boss = mine[0]
		check(not boss.drops_key, "the corridor boss drops NO key")
		check(boss.is_in_group("big_zombie"), "it's a Big Zombie under the hood")
		check(boss.max_hp >= 12, "it's a real wall of HP (%d)" % boss.max_hp)
		check(absf(boss.global_position.y - bf.BIG_ZOMBIE_SETTLED_Y) <= 1.5, "it stands on the floor line (%.1f)" % boss.global_position.y)
	bf.queue_free()
	await get_tree().process_frame


func _count_spit(node: Node) -> int:
	var n := 0
	for c in node.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("spit_projectile.gd"):
			n += 1
		n += _count_spit(c)
	return n


func _first_spit(node: Node):
	for c in node.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("spit_projectile.gd"):
			return c
		var r = _first_spit(c)
		if r != null:
			return r
	return null


func _heavy_keys(floor_num: int, passive: bool) -> Array:
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = floor_num
	bf.passive = passive
	add_child(bf)
	for i in range(4):
		await get_tree().process_frame
	var keys: Array = []
	for z in get_tree().get_nodes_in_group("big_zombie"):
		if bf.is_ancestor_of(z):
			keys.append(z.spawn_key)
	keys.sort()
	bf.queue_free()
	await get_tree().process_frame
	return keys


# --- repair pass: enemy reach -------------------------------------------------------------

func _hits_on_still_player(kind: String) -> Dictionary:
	# A real corridor floor, one enemy walking at a STILL, solid player for 5s. Returns the
	# closest horizontal approach and the damage dealt.
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = false
	WorldState.current_floor = 12
	while WorldState.fire_intensity(12) >= 0:                  # a building whose own blaze is on this floor turns the creatures round (every kind minds fire since round 59)
		WorldState.master_seed += 1
		WorldState.cast_seed = -1
	WorldState.seed_floor_door_states(12)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z):
			z.free()
	var p = bf.get_node("Player")
	p.global_position = Vector2(600, 386)
	var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
	z.global_position = Vector2(680, 370 if kind == "standard" else 374)
	bf.add_child(z)
	var dmg := 0
	var mind := 9999.0
	for i in range(60 * 5):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		mind = minf(mind, absf(z.global_position.x - p.global_position.x))
		if p.health_state != 0:
			dmg += int(p.health_state)
			p.health_state = 0
			WorldState.player_health = 0
			p.is_dying = false
			WorldState.is_dying = false
	var out := {"dmg": dmg, "min_dx": mind, "reach": z._attack_reach() if z.has_method("_attack_reach") else float(z.ATTACK_RANGE)}
	bf.free()
	await get_tree().process_frame
	return out


func _test_enemy_reach() -> void:
	# The AI measured reach ORIGIN-to-origin (euclidean), folding the rigs' origin gap into
	# every check, and never allowed for body width: the 80px crawler is stopped 53px from the
	# player by collision, beyond its 30px range — it could NEVER bite a solid player.
	print("[enemy reach: horizontal, never shorter than contact]")
	# Both ends of the descent ramp (round 49n): the old rules (override 0) and the new (override 1) must each let every type land hits on a still player.
	for ramp in [0.0, 1.0]:
		WorldState.dev_ramp_override = ramp
		for kind in ["standard", "crawler", "longarm", "big"]:
			var r: Dictionary = await _hits_on_still_player(kind)
			check(r["dmg"] > 0, "%s lands hits on a still, solid player at ramp %.0f (dmg %d, closest %.1f, reach %.1f)" % [kind, ramp, r["dmg"], r["min_dx"], r["reach"]])
			check(r["min_dx"] <= r["reach"] + 0.5, "%s's reach covers the gap it can close to at ramp %.0f" % [kind, ramp])
	WorldState.dev_ramp_override = -1.0
	# Reach numbers - literals, not the constants, so a retune has to come here and say so. Owner round 49m ("extend the range of enemy attack a
	# little bit"): every melee type reaches 8 px further; owner round 49n ("we don't need to change... even the first five levels of descent"): only
	# from floor 25 down - the tutorial's floor 30 and floor 29 keep the ORIGINAL reach and the four floors between ramp (28 = a quarter ... 26 = three quarters).
	#                    floor 30  29    28     27    26     25   (the old reach, +8 at the end)
	var want := {
		"standard": [30.0, 30.0, 32.0, 34.0, 36.0, 38.0],
		"longarm": [151.0, 151.0, 153.0, 155.0, 157.0, 159.0],      # the Chimera (round 51c): its red lash's reach, 144 px of drawn lash + the player's 13 - 6 (the Stretched it replaced: 62)
		"crawler": [60.0, 60.0, 62.0, 64.0, 66.0, 68.0],
		"big": [55.0, 55.0, 57.0, 59.0, 61.0, 63.0],
	}
	var floors := [30, 29, 28, 27, 26, 25]
	for kind in want:
		var scene := "res://scenes/enemy_zombie_%s.tscn" % kind
		for k in range(floors.size()):
			var z = load(scene).instantiate()
			add_child(z)
			z.hp_floor = floors[k]
			var got: float = z._attack_reach()
			check(absf(got - float(want[kind][k])) < 0.01, "%s reaches %.0f on floor %d (got %.2f)" % [kind, want[kind][k], floors[k], got])
			z.free()
	# Deeper than 25 is the full 8 px and no more, and the override forces either end on any floor:
	var deep = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	add_child(deep)
	deep.hp_floor = 5
	check(absf(deep._attack_reach() - 38.0) < 0.01, "standard reach on floor 5 is 38 (%.2f)" % deep._attack_reach())
	WorldState.dev_ramp_override = 0.0
	check(absf(deep._attack_reach() - 30.0) < 0.01, "ramp override 0 puts the old 30 back on floor 5 (%.2f)" % deep._attack_reach())
	WorldState.dev_ramp_override = -1.0
	deep.free()
	# A body that was never given a floor reads the one the player is on (a flat's dead, a tutorial neighbour):
	var neighbour = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	add_child(neighbour)
	WorldState.current_floor = 30
	check(neighbour.hp_floor < 0 and absf(neighbour._attack_reach() - 30.0) < 0.01, "an unfloored body on floor 30 (the tutorial neighbour) reaches the old 30 (%.2f)" % neighbour._attack_reach())
	WorldState.current_floor = 22
	check(absf(neighbour._attack_reach() - 38.0) < 0.01, "...and 38 once the player is on floor 22 (%.2f)" % neighbour._attack_reach())
	WorldState.current_floor = 30
	neighbour.free()
	# The spitter's range is a 300 px SPIT range: no melee bonus on any floor.
	for f in [30, 25, 5]:
		var sp = load("res://scenes/enemy_zombie_spitter.tscn").instantiate()
		add_child(sp)
		sp.hp_floor = f
		check(absf(sp._attack_reach() - 300.0) < 0.01, "the spitter's spit range is 300 on floor %d (%.2f)" % [f, sp._attack_reach()])
		sp.free()
	# The crawler pounces from beyond its bite reach on every floor (62 on the easy floors, 70 at full ramp):
	for f in [30, 25]:
		var cr = load("res://scenes/enemy_zombie_crawler.tscn").instantiate()
		add_child(cr)
		cr.hp_floor = f
		check(absf(cr._pounce_min() - (cr._attack_reach() + 2.0)) < 0.01 and cr._pounce_min() > cr._attack_reach(), "crawler (floor %d) pounces from beyond the bite (%.0f > %.1f)" % [f, cr._pounce_min(), cr._attack_reach()])
		cr.free()
	# The player's weakest swing (a knife: 32 px from the body's EDGE, a standard's half-width is 10) must still reach a
	# standard that can bite - "more dangerous" is not "unwinnable":
	var knife: float = float(load("res://scripts/player.gd").WEAPON_RANGES["knife"])
	check(knife + 10.0 >= 38.0, "a knife (%.0f from the edge) still out-reaches the standard's bite (38 from the centre)" % knife)


func _test_standard_key_full_pockets() -> void:
	# A standard zombie carrying a key (the tutorial neighbour's 3002 key) killed with full
	# pockets only REGISTERED it mid-air — no pickup until re-entry, and that key gates the stairs.
	print("[a key-carrier killed with full pockets drops a live key]")
	WorldState.new_game()
	WorldState.current_floor = 30
	WorldState.inventory.clear()
	for id in ["002", "006", "007", "009", "019"]:
		WorldState.add_to_inventory(id)
	var holder := Node2D.new()
	add_child(holder)
	var z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	z.global_position = Vector2(500, 370)
	holder.add_child(z)
	z.set_physics_process(false)
	z.key_target_apartment = "3002"
	z._drop_key()
	var live = null
	for c in holder.get_children():
		if c != z and c.get("item_id") == "022":
			live = c
	check(live != null, "the key lands as a live pickup")
	var on_floor := false
	for k in WorldState.world_drops:
		var d = WorldState.world_drops[k]
		if d["item_id"] == "022" and d.get("target_apartment", "") == "3002":
			on_floor = float(d["y"]) > 400.0      # rests by the feet (419 - REST_LIFT), not mid-air at 370
	check(on_floor, "it's registered on the floor, not at the corpse's origin")
	holder.free()
	WorldState.inventory.clear()


# --- the HURT state (scripts/enemy_hurt.gd) -------------------------------------------------

func _corridor() -> Node:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = false
	WorldState.current_floor = 12
	while WorldState.fire_intensity(12) >= 0:                  # a building whose own blaze is on this floor turns the creatures round (every kind minds fire since round 59)
		WorldState.master_seed += 1
		WorldState.cast_seed = -1
	WorldState.seed_floor_door_states(12)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z):
			z.free()
	return bf


func _test_hurt_state() -> void:
	# Owner: a hurt enemy blinks white and doesn't attack — but is NEVER immune (a knocked-down one
	# used to shrug off every hit for 3s).
	print("[hurt: blink, no attacks, never immune]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	p.global_position = Vector2(600, 386)
	var z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	z.global_position = Vector2(620, 370)
	bf.add_child(z)
	await get_tree().physics_frame
	z.current_hp = 20
	z.receive_damage(1, "blade")
	check(z.is_hurt() and z.state == "hit", "a non-lethal hit leaves it HURT (state %s)" % z.state)
	check(load("res://scripts/enemy_hurt.gd").is_blinking(z), "it blinks white")
	check(z.passable_to_player, "it can be slipped past while hurt")
	# Right next to the player, it does NOT attack for the hurt window.
	var dmg := 0
	for i in range(int(z.HURT_TIME * 60.0) - 2):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		dmg += int(p.health_state)
		p.health_state = 0
	check(dmg == 0, "no attacks while hurt (%d)" % dmg)
	# Knocked down: still takes damage.
	z._knockdown()
	var hp1: int = z.current_hp
	z.receive_damage(2, "blade")
	check(z.current_hp == hp1 - 2, "a knocked-down enemy still takes hits (%d -> %d)" % [hp1, z.current_hp])
	check(z.state == "knockdown", "and stays down")
	bf.free()
	await get_tree().process_frame


func _test_hurt_targeting() -> void:
	# A swing prefers an UNHURT enemy in reach over a nearer hurt one; hammering hurt ones in a row
	# costs up to +10% accuracy (5%, then 10%).
	print("[hurt: target priority + miss ramp]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	p.global_position = Vector2(600, 386)
	p.animated_sprite.flip_h = false
	var near = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	near.global_position = Vector2(625, 370)
	bf.add_child(near)
	var far = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	far.global_position = Vector2(640, 370)
	bf.add_child(far)
	await get_tree().physics_frame
	for z in [near, far]:
		z.set_physics_process(false)
		z.current_hp = 20
	near.hurt_timer = 0.5            # the nearer one is already hurt
	var w := ItemInstance.new()
	w.setup("003")
	WorldState.inventory = [w]
	WorldState.stamina = WorldState.get_max_stamina()
	p._hurt_streak = 0
	p.is_attacking = false
	p._do_melee_attack(w, 0)
	check(far.current_hp < 20 and near.current_hp == 20, "the swing takes the UNHURT one, not the nearer hurt one (near %d, far %d)" % [near.current_hp, far.current_hp])
	# Miss ramp (roll injected).
	p._hurt_streak = 0
	check(not p._hurt_miss(near, 0.051) and p._hurt_streak == 1, "1st hit on a hurt enemy: 5%% (0.051 lands)")
	p._hurt_streak = 0
	check(p._hurt_miss(near, 0.049), "1st hit on a hurt enemy: 5%% (0.049 misses)")
	check(p._hurt_miss(near, 0.099), "2nd in a row: 10%% (0.099 misses)")
	check(not p._hurt_miss(near, 0.101), "3rd in a row: capped at 10%% (0.101 lands)")
	far.hurt_timer = 0.0
	far.state = "idle"
	check(not p._hurt_miss(far, 0.0) and p._hurt_streak == 0, "an unhurt target never misses this way, and resets the streak")
	WorldState.inventory = []
	bf.free()
	await get_tree().process_frame


func _test_burning_big_doubles() -> void:
	# Every enemy alight hits twice as hard — the big zombie too (it used to stay at 2).
	print("[a burning big zombie hits double]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	p.global_position = Vector2(600, 386)
	var big = load("res://scenes/enemy_zombie_big.tscn").instantiate()
	big.global_position = Vector2(640, 374)
	bf.add_child(big)
	await get_tree().physics_frame
	# (round 59: alight, it runs - it only still swings when it is CORNERED. The blow itself is what this check is about, so its fire sense is off for it; then on, and it lets the swing go.)
	var row: Dictionary = EnemyTraits._kinds["big"]
	var kept: Array = row["traits"]
	for sensed in [false, true]:
		row["traits"] = kept if sensed else []
		big.on_fire = true
		big.player = p
		big.state = "attack"
		big.state_timer = 0.0
		p.health_state = 0
		await get_tree().physics_frame
		if sensed:
			check(int(p.health_state) == 0 and str(big.fire_mode) == "panic", "with room to run it drops the swing and runs (%d, %s)" % [int(p.health_state), big.fire_mode])
		else:
			check(int(p.health_state) == 4, "an alight big's blow is 4 (got %d)" % int(p.health_state))
	p.health_state = 0
	p.is_dying = false
	WorldState.is_dying = false
	bf.free()
	await get_tree().process_frame


func _test_push_one_at_a_time() -> void:
	# Owner round 9: a push into a packed crowd staggered EVERY enemy in range — it must only ever
	# take one, the nearest in front.
	print("[push: one enemy per push]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	p.global_position = Vector2(600, 386)
	p.animated_sprite.flip_h = false
	WorldState.god_mode = true
	var zs := []
	for x in [622.0, 630.0, 638.0, 585.0]:
		var z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
		z.global_position = Vector2(x, 370)
		bf.add_child(z)
		zs.append(z)
	await get_tree().physics_frame
	for z in zs:
		z.set_physics_process(false)
		z.state = "chase"
	p._do_push()
	var pushed := 0
	for z in zs:
		if z.state == "hit":
			pushed += 1
	check(pushed == 1, "a push staggers exactly ONE of 4 enemies in reach (%d)" % pushed)
	check(zs[0].state == "hit", "…the nearest one in FRONT, not the one behind (front %s, behind %s)" % [zs[0].state, zs[3].state])
	WorldState.god_mode = false
	bf.free()
	await get_tree().process_frame


func _test_big_push_past() -> void:
	# The big one can't be stunned or shoved — it keeps attacking — but a push opens a gap to slip past.
	print("[push: the big one lets you past, unstunned]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	p.global_position = Vector2(600, 386)
	p.animated_sprite.flip_h = false
	var big = load("res://scenes/enemy_zombie_big.tscn").instantiate()
	big.global_position = Vector2(660, 374)
	bf.add_child(big)
	for i in range(20):
		await get_tree().physics_frame
	big.player = p
	check(not p.get_collision_exceptions().has(big), "the big one blocks you before the push")
	var x0: float = big.global_position.x
	WorldState.stamina = WorldState.get_max_stamina()
	p.global_position.x = big.global_position.x - 50.0
	p._do_push()
	check(big.state != "hit", "no stun (state %s)" % big.state)
	check(p.get_collision_exceptions().has(big) and big.is_push_passable(), "…but you can slip past it")
	# walk straight through it
	Input.action_press("move_right")
	for i in range(110):
		await get_tree().physics_frame
	Input.action_release("move_right")
	check(p.global_position.x > big.global_position.x + 10.0, "the player got past it (%.1f vs big %.1f)" % [p.global_position.x, big.global_position.x])
	check(absf(big.global_position.x - x0) < 40.0, "the big one itself wasn't knocked back (moved %.1f)" % absf(big.global_position.x - x0))
	# once clear and the window's over, it's solid again
	p.global_position.x = big.global_position.x + 160.0
	for i in range(80):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
	check(not p.get_collision_exceptions().has(big), "solid again once you're clear")
	bf.free()
	await get_tree().process_frame


func _test_crowd_spacing() -> void:
	# Owner round 9: five enemies drew as ONE blob on top of the player. A pack now fans out by crowd
	# rank (enemy_crowd.gd): distinct x per body, the front few all still attacking.
	print("[crowd: a pack fans out into distinct, attacking bodies]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	p.global_position = Vector2(600, 386)
	WorldState.god_mode = true
	var zs := []
	for i in range(5):
		var z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
		z.global_position = Vector2(700.0 + float(i) * 2.0, 370)      # all piled on one spot
		bf.add_child(z)
		zs.append(z)
	await get_tree().physics_frame
	for z in zs:
		z.alert_timer = 30.0
		z.current_hp = 50
	var attacks := {}
	for i in range(360):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		for z in zs:
			if z.state == "attack":
				attacks[z.get_instance_id()] = true
	var xs := []
	for z in zs:
		xs.append(z.global_position.x)
	xs.sort()
	var min_gap := INF
	for i in range(1, xs.size()):
		min_gap = minf(min_gap, xs[i] - xs[i - 1])
	check(min_gap >= 9.0, "the pack stands apart (smallest gap %.1f px; xs %s)" % [min_gap, str(xs)])
	check(attacks.size() >= 3, "several of them attack together, not single file (%d attacked)" % attacks.size())
	var ranks := {}
	for z in zs:
		ranks["%d:%d" % [signf(z.global_position.x - p.global_position.x), load("res://scripts/enemy_crowd.gd").rank(z, p)]] = true      # (one may have swung round to the far side: scripts/flank.gd)
	check(ranks.size() == 5, "every body has its own place: a side and a rank (%s)" % str(ranks.keys()))
	WorldState.god_mode = false
	bf.free()
	await get_tree().process_frame


func _test_shuffle_steps() -> void:
	# Zombies SHUFFLE as they walk (enemy_steps.gd): a positional footfall at a rate that follows their
	# speed — none while standing, on the stairs or clinging to a wall.
	print("[shuffle: the dead are heard walking]")
	var bf = await _corridor()
	var z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	z.global_position = Vector2(700, 370)
	bf.add_child(z)
	await get_tree().physics_frame
	var ES = load("res://scripts/enemy_steps.gd")
	z.velocity.x = 0.0
	for i in range(30):
		ES.tick(z, 0.1)
	check(z.get_node_or_null("StepPlayer") == null, "a standing zombie makes no footsteps")
	z.velocity.x = 40.0
	ES.tick(z, 0.016)
	var sp = z.get_node_or_null("StepPlayer")
	check(sp != null and sp.playing and sp.stream != null, "a walking zombie scuffs at once")
	check(sp != null and sp.bus == Game.ENEMY_BUS, "on the Enemies bus (the stair ascent can fade it with the moans)")
	# owner round 33: "very loud and scratchy… it even overwhelms the moaning"
	var moan_db: float = z.moan_player.volume_db if z.get("moan_player") != null else -2.0
	check(sp != null and sp.volume_db <= moan_db - ES.MOAN_HEADROOM, "the shuffle sits well under the moans (%.0f dB vs %.0f dB)" % [sp.volume_db if sp else 0.0, moan_db])
	check(ES.DEFAULT_DB + 4.0 <= moan_db - 10.0, "...even a big one's heavier step")
	for st in ES.STREAMS:
		# the SOURCE file's samples (the imported stream may be compressed): 16-bit mono PCM after the "data" chunk header
		var path: String = st.resource_path
		var raw: PackedByteArray = FileAccess.get_file_as_bytes(path)
		var at: int = -1
		for i in range(12, mini(raw.size() - 8, 4096)):
			if raw[i] == 0x64 and raw[i + 1] == 0x61 and raw[i + 2] == 0x74 and raw[i + 3] == 0x61:   # "data"
				at = i + 8
				break
		var peak := 0
		var crossings := 0
		var prev := 0
		var n: int = (raw.size() - at) / 2 if at > 0 else 0
		for i in n:
			var v: int = raw.decode_s16(at + i * 2)
			peak = maxi(peak, absi(v))
			if (v >= 0) != (prev >= 0):
				crossings += 1
			prev = v
		var zc_hz: float = float(crossings) / 2.0 / (float(maxi(n, 1)) / 44100.0)
		check(n > 1000 and peak <= int(0.5 * 32767) and zc_hz < 900.0, "%s: soft + dark, not a rasp (peak %.2f, brightness %.0f Hz)" % [path.get_file(), peak / 32767.0, zc_hz])
	sp.stop()
	ES.tick(z, 0.1)
	check(not sp.playing, "...and not again within its stride")
	for i in range(20):
		ES.tick(z, 0.1)
	check(sp.playing, "...but again once the stride is up")
	# the gap follows the speed: faster feet, shorter gap
	z.velocity.x = 200.0
	z.set_meta("step_t", 0.0)
	ES.tick(z, 0.0)
	var fast: float = float(z.get_meta("step_t"))
	z.velocity.x = 20.0
	z.set_meta("step_t", 0.0)
	ES.tick(z, 0.0)
	var slow: float = float(z.get_meta("step_t"))
	check(fast < slow and fast >= ES.MIN_GAP and slow <= ES.MAX_GAP, "the gap follows the speed (fast %.2fs, slow %.2fs)" % [fast, slow])
	# lurking on the stairs: silent
	sp.stop()
	z.set_meta("step_t", 0.0)
	z.stair_mode = true
	ES.tick(z, 0.5)
	check(not sp.playing, "a stair-lurker is silent")
	z.stair_mode = false
	# a wall-clinging crawler: silent
	var c = load("res://scenes/enemy_zombie_crawler.tscn").instantiate()
	c.global_position = Vector2(800, 374)
	bf.add_child(c)
	await get_tree().physics_frame
	c.wall_mode = "wall"
	c.velocity.x = 40.0
	ES.tick(c, 0.5)
	check(c.get_node_or_null("StepPlayer") == null, "a clinging crawler makes no footsteps")
	c.wall_mode = ""
	ES.tick(c, 0.5)
	check(c.get_node_or_null("StepPlayer") != null, "a crawler on the floor does")
	# and the real AI calls it: a chasing zombie ends up with a player
	var chaser = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	chaser.global_position = Vector2(900, 370)
	bf.add_child(chaser)
	chaser.alert_timer = 30.0
	var p = bf.get_node("Player")
	p.global_position = Vector2(600, 386)
	WorldState.god_mode = true
	for i in range(90):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
	check(chaser.get_node_or_null("StepPlayer") != null, "a zombie on the hunt is heard walking (real AI path)")
	WorldState.god_mode = false
	bf.free()
	await get_tree().process_frame


func _spawn_at(bf: Node, scene: String, x: float, y: float):
	var z = load(scene).instantiate()
	z.global_position = Vector2(x, y)
	bf.add_child(z)
	await get_tree().physics_frame
	z.alert_timer = 60.0
	return z


func _test_spitter_kites() -> void:
	# The spitter HOLDS ITS RANGE: too close and it backs away, facing you, until it has room; cornered it
	# stands and spits instead.
	print("[spitter kiting: keeps its range, stands when cornered]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	WorldState.god_mode = true
	p.global_position = Vector2(600, 386)
	var sp = await _spawn_at(bf, "res://scenes/enemy_zombie_spitter.tscn", 660.0, 374.0)   # 60px off: far inside KITE_MIN
	var start_x: float = sp.global_position.x
	var saw_kite := false
	var faced_player := true
	for i in range(240):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		p.global_position.x = 600.0
		if sp.kiting:
			saw_kite = true
			if not sp.animated_sprite.flip_h:     # backing away to the RIGHT must still face LEFT (flip_h = facing left, as in the base AI)
				faced_player = false
	var gap: float = sp.global_position.x - 600.0
	check(saw_kite, "a spitter the player walks up on starts backing away")
	check(sp.global_position.x > start_x + 40.0, "...and actually gives ground (%.0f -> %.0f)" % [start_x, sp.global_position.x])
	check(faced_player, "...while still FACING the player")
	check(gap >= sp.KITE_CLEAR - 8.0, "...until it has its room (gap %.0f >= %.0f)" % [gap, sp.KITE_CLEAR])
	check(not sp.kiting, "...then it stops kiting and is a turret again")
	# at a comfortable range it does NOT creep closer than it likes
	var x_before: float = sp.global_position.x
	for i in range(60):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		p.global_position.x = 600.0
	check(absf(sp.global_position.x - x_before) < 30.0, "at range it holds still to spit (moved %.0f)" % absf(sp.global_position.x - x_before))
	sp.queue_free()
	# cornered at the corridor's end: no retreat, stands and spits
	p.global_position = Vector2(1140, 386)
	var cs = await _spawn_at(bf, "res://scenes/enemy_zombie_spitter.tscn", 1185.0, 374.0)
	var spit0 := _count_spit(bf)
	for i in range(200):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		p.global_position.x = 1140.0
	check(cs.global_position.x <= 1224.0 and not cs.kiting, "a cornered spitter doesn't try to back through the wall (x %.0f)" % cs.global_position.x)
	check(_count_spit(bf) > spit0 or cs.state == "attack", "...it stands and spits")
	cs.queue_free()
	WorldState.god_mode = false
	bf.free()
	await get_tree().process_frame


func _test_crawler_pounce() -> void:
	# A crawler at striking distance COILS (tinted, still), LEAPS a short fast burst, then bites at once.
	# A hit during the coil breaks it.
	print("[crawler pounce: coil, leap, quick bite — a hit breaks it]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	WorldState.god_mode = true
	p.global_position = Vector2(600, 386)
	var cr = await _spawn_at(bf, "res://scenes/enemy_zombie_crawler.tscn", 710.0, 374.0)   # ~110 px out
	var phases := {}
	var leap_v := 0.0
	var tinted := false
	var start_x: float = cr.global_position.x
	var min_x: float = start_x
	for i in range(300):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		p.global_position.x = 600.0
		if cr.pounce != "":
			phases[cr.pounce] = true
		if cr.pounce == "wind" and cr.animated_sprite.modulate.g < 0.9:
			tinted = true
		if cr.pounce == "leap":
			leap_v = maxf(leap_v, absf(cr.velocity.x))
		min_x = minf(min_x, cr.global_position.x)
	check(phases.has("wind") and phases.has("leap"), "it coils, then leaps (%s)" % str(phases.keys()))
	check(tinted, "the coil is tinted (the tell)")
	check(leap_v >= cr.POUNCE_SPEED - 1.0 and leap_v > cr.SPEED * 5.0, "the leap is FAST (%.0f vs its %.0f crawl)" % [leap_v, cr.SPEED])
	check(min_x < start_x - 30.0, "and it covers ground (%.0f -> %.0f)" % [start_x, min_x])
	check(cr.animated_sprite.modulate == Color.WHITE or cr.pounce != "", "the tint clears after")
	cr.queue_free()
	# a hit during the coil breaks it
	var c2 = await _spawn_at(bf, "res://scenes/enemy_zombie_crawler.tscn", 710.0, 374.0)
	var coiled := false
	for i in range(200):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		p.global_position.x = 600.0
		if c2.pounce == "wind":
			coiled = true
			break
	check(coiled, "(setup) a second crawler coils")
	if coiled:
		c2.receive_damage(1, "melee")
		check(c2.pounce == "" and c2.animated_sprite.modulate == Color.WHITE, "a hit breaks the coil and clears the tint")
		check(c2._pounce_cd > 0.0, "...and it has to wait before trying again")
	c2.queue_free()
	# too close: it just bites (no pounce)
	var c3 = await _spawn_at(bf, "res://scenes/enemy_zombie_crawler.tscn", 640.0, 374.0)
	c3._pounce_cd = 0.0
	var pounced := false
	for i in range(60):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		p.global_position.x = 600.0
		if c3.pounce != "":
			pounced = true
	check(not pounced, "inside its own reach it just bites, no pounce")
	c3.queue_free()
	WorldState.god_mode = false
	bf.free()
	await get_tree().process_frame


func _sprite_bottom_global(spr: AnimatedSprite2D) -> float:
	var tex: Texture2D = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	var lo := -1
	for y in range(img.get_height() - 1, -1, -1):
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				lo = y
				break
		if lo >= 0:
			break
	var top: float = -img.get_height() * 0.5 if spr.centered else 0.0
	return spr.to_global(Vector2(0, spr.offset.y + top + float(lo + 1))).y


## Owner round 33: "corpse bodies are below the player y plane". Every enemy type — standing AND dead — draws its feet on the
## same row as the player's while alive; a dead body is drawn CorpseDepth.DROP lower still (owner round 48i: "I can just see the players feet below the corpse").
func _test_drawn_feet_level() -> void:
	print("[drawn feet: enemies alive and dead on the player's row]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	var ps: AnimatedSprite2D = p.get_node("AnimatedSprite2D")
	for i in range(3):
		await get_tree().physics_frame
	var player_row: float = _sprite_bottom_global(ps)
	check(absf(player_row - 418.0) < 0.6, "the player's drawn feet are on the corridor row 418 (%.1f)" % player_row)
	var x := 500.0
	for n in ["standard", "big", "crawler", "longarm", "spitter"]:
		var z = load("res://scenes/enemy_zombie_%s.tscn" % n).instantiate()
		z.global_position = Vector2(x, 370 if n == "standard" else 374)
		x += 120.0
		bf.add_child(z)
		for i in range(4):
			await get_tree().physics_frame
		var spr: AnimatedSprite2D = z.get_node("AnimatedSprite2D")
		var alive: float = _sprite_bottom_global(spr)
		check(absf(alive - player_row) < 0.6, "%s standing: drawn feet %.1f = the player's %.1f" % [n, alive, player_row])
		z.receive_damage(999, "melee")
		var guard := 0
		while guard < 240 and not (spr.animation == "Death" and spr.frame == spr.sprite_frames.get_frame_count("Death") - 1):
			await get_tree().physics_frame
			guard += 1
		var dead: float = _sprite_bottom_global(spr)
		check(z.is_dead and absf(dead - (player_row + CorpseDepth.DROP)) < 0.6, "%s dead: the body is drawn DROP (%.0f px) below the player's row (%.1f)" % [n, CorpseDepth.DROP, dead])
	bf.free()
	await get_tree().process_frame
