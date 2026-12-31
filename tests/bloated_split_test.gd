extends Node

# Headless test for THE BLOATED'S SPLIT (owner 2026-12-06: "when it dies it should explode into two smaller, weaker, but faster and more dangerous halves. Easy to kill because of their effectively
# one hit to kill, but still they are dangerous"). scripts/enemy_zombie_crawler.gd bursts into two of scripts/enemy_zombie_crawler_half.gd; docs/ENEMY_MOVEMENT.md.
# Every check can fail: the blade's 40 % roll, the cap, the keyless guard and the loot guard each have a control that shows the harness would see the opposite.
#   godot --headless res://tests/bloated_split_test.tscn

const CRAWLER := "res://scenes/enemy_zombie_crawler.tscn"
const HALF := "res://scenes/enemy_zombie_crawler_half.tscn"
const CrawlerScript := preload("res://scripts/enemy_zombie_crawler.gd")
const EnemyFeet := preload("res://scripts/enemy_feet.gd")
const EnemyPlane := preload("res://scripts/enemy_plane.gd")

var failures: int = 0


## A stand-in for the player that only records what bit it.
class StubPlayer extends Node2D:
	var hits: Array = []

	func receive_hit(n: int) -> void:
		hits.append(n)


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== Bloated split test ===")
	await _test_numbers()
	await _test_burst()
	await _test_one_hit()
	await _test_half_is_final()
	await _test_cap()
	await _test_guards()
	await _test_plane()
	await _test_bite()
	await _test_kill_count()
	await _test_not_remembered_or_followed()
	await _test_live_speed()
	await _test_live_pounce()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _fresh() -> void:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = false
	WorldState.current_floor = 12
	while WorldState.fire_intensity(12) >= 0:                  # a building whose own blaze is on this floor turns the creatures round (every kind minds fire since round 59)
		WorldState.master_seed += 1
		WorldState.cast_seed = -1
	WorldState.seed_floor_door_states(12)


## A bare floor: a plain Node2D to hold what the test spawns (no player: nothing acts on anyone).
func _bare() -> Node2D:
	var f := Node2D.new()
	add_child(f)
	return f


func _put(parent: Node, scene: String, x: float, y: float = 374.0) -> Node:
	var z: Node = load(scene).instantiate()
	z.position = Vector2(x, y)
	parent.add_child(z)
	return z


func _halves(parent: Node) -> Array:
	var out: Array = []
	for z in get_tree().get_nodes_in_group("crawler_half"):
		if is_instance_valid(z) and parent.is_ancestor_of(z):
			out.append(z)
	return out


func _live_halves(parent: Node) -> Array:
	return _halves(parent).filter(func(z): return z.is_dead == false)


func _drop(parent: Node) -> void:
	parent.free()
	await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


# ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_numbers() -> void:
	print("[the half: weaker, faster, more dangerous than a lone Bloated - and its art agrees with its script]")
	_fresh()
	var f := _bare()
	var b = _put(f, CRAWLER, 300.0)
	var h = _put(f, HALF, 600.0)
	await _frames(2)
	check(h.max_hp == 1 and h.current_hp == 1, "a half has ONE hit point (the Bloated: %d)" % b.max_hp)
	check(h.ATTACK_DAMAGE == 1 and b.ATTACK_DAMAGE == 2, "...bites for one stage where the heap bites for two (%d vs %d)" % [h.ATTACK_DAMAGE, b.ATTACK_DAMAGE])
	check(h._attack_reach() < b._attack_reach(), "...reaches less far (%.0f vs %.0f: a smaller body)" % [h._attack_reach(), b._attack_reach()])
	check(h.SPEED > 2.0 * b.SPEED, "it crawls more than twice as fast (%.0f vs %.0f px/s)" % [h.SPEED, b.SPEED])
	check(h.ATTACK_WIND < b.ATTACK_WIND and is_equal_approx(h.ATTACK_WIND, 0.5), "...winds a bite up in half a second (%.2f vs %.2f)" % [h.ATTACK_WIND, b.ATTACK_WIND])
	check(h.pounce_wind < b.pounce_wind and h.pounce_speed > b.pounce_speed and h.pounce_cooldown < b.pounce_cooldown and h.pounce_bite_wind < b.pounce_bite_wind,
		"...pounces from a shorter coil, faster, more often")
	check(h.DETECTION_RANGE > b.DETECTION_RANGE, "...and sees a little further (%.0f vs %.0f)" % [h.DETECTION_RANGE, b.DETECTION_RANGE])
	check(h.spawn_key == "" and h.is_in_group("zombie") and h.is_in_group("crawler_half"), "it is keyless, a zombie-group enemy and a crawler_half")
	check(b.bursts_into_halves and not h.bursts_into_halves, "only the Bloated bursts")
	check(b.rolls_loot and not h.rolls_loot, "...only the Bloated's death rolls loot")
	check(is_equal_approx(EnemyFeet.collision_bottom(h), EnemyFeet.collision_bottom(b)), "a half's collision feet are the Bloated's (%.0f)" % EnemyFeet.collision_bottom(h))
	check(is_equal_approx(EnemyFeet.drawn_bottom(h.animated_sprite), EnemyFeet.drawn_bottom(b.animated_sprite)), "...and its drawn feet sit on the same row (%.0f vs %.0f)" % [EnemyFeet.drawn_bottom(h.animated_sprite), EnemyFeet.drawn_bottom(b.animated_sprite)])
	var fr: SpriteFrames = h.animated_sprite.sprite_frames
	var names := ["Idle", "Walk", "Attack", "Hit", "Death", "Dead_Dead"]
	var have := true
	for n in names:
		have = have and fr.has_animation(n) and fr.get_frame_count(n) >= 1
	check(have, "its frames carry all six animations")
	check(not fr.get_animation_loop("Death") and not fr.get_animation_loop("Attack"), "...the Death and the Attack play once")
	# the strike frame ENDS when the script's timer delivers the blow (the same check anim_consistency.py makes on the files), for the heap and for the half
	for pair in [[b, b.ATTACK_WIND], [h, h.ATTACK_WIND]]:
		var z = pair[0]
		var t := 0.0
		var sf: SpriteFrames = z.animated_sprite.sprite_frames
		for i in 5:
			t += sf.get_frame_duration("Attack", i) / sf.get_animation_speed("Attack")
		check(absf(t - float(pair[1])) < 0.06, "%s: the Attack's strike frame ends at %.2f s, the script lands the blow at %.2f s" % [z.name if z != h else "half", t, float(pair[1])])
	# the half's Walk is quicker than the heap's: its 12-frame wave (the hump) runs in less time
	check(h.animated_sprite.sprite_frames.get_animation_speed("Walk") > b.animated_sprite.sprite_frames.get_animation_speed("Walk"), "its Walk strip plays quicker than the heap's (%.0f vs %.0f fps)" % [
		h.animated_sprite.sprite_frames.get_animation_speed("Walk"), b.animated_sprite.sprite_frames.get_animation_speed("Walk")])
	await _drop(f)


func _test_burst() -> void:
	print("[the burst: two halves, one each side, on its line, born throwing outward - once]")
	_fresh()
	var f := _bare()
	var b = _put(f, CRAWLER, 400.0)
	await _frames(2)
	check(_halves(f).is_empty(), "(setup) no halves before it dies")
	b.receive_damage(99, "bludgeon")
	var hs := _halves(f)
	check(hs.size() == 2, "the instant it dies, two halves exist (%d)" % hs.size())
	check(b.is_dead and b.state == "dead", "the heap itself is down (its Death strip is the burst)")
	if hs.size() == 2:
		var xs := [hs[0].position.x, hs[1].position.x]
		xs.sort()
		check(xs[0] < b.position.x and xs[1] > b.position.x, "one is born either side of it (%.1f | %.1f around %.1f)" % [xs[0], xs[1], b.position.x])
		check(is_equal_approx(hs[0].position.y, b.position.y) and is_equal_approx(hs[1].position.y, b.position.y), "both stand on the line it stood on (y %.0f)" % b.position.y)
		check(hs[0].is_emerging() and hs[1].is_emerging() and hs[0].animated_sprite.animation == "Hit", "both are being thrown out, in the Hit pose")
		check(hs[0].spawn_key == "" and hs[1].spawn_key == "", "both are keyless (no record of them is ever made)")
		check(hs[0].is_in_group("zombie") and not hs[0].is_dead, "...and count as live threats at once (a breach room's 'still something here' sees them)")
		check(hs[0].z_index == 1 and b.z_index == 0, "they draw above the puddle (z %d over %d)" % [hs[0].z_index, b.z_index])
		# a hit while it is still being thrown kills it (the player may swing at once)
		hs[0].receive_damage(1, "blade")
		check(hs[0].is_dead, "a hit during the birth kills it")
		# the toss slides each out of the puddle, then it is up and hunting
		await _frames(int(hs[1].EMERGE_TIME * 60.0) + 12)
		check(not hs[1].is_emerging(), "the throw ends (%.2f s)" % hs[1].EMERGE_TIME)
		check(absf(hs[1].position.x - b.position.x) > 20.0, "...having slid it clear of the puddle (%.0f px)" % absf(hs[1].position.x - b.position.x))
		check(hs[1].state != "recovering" and not hs[1].is_dead, "...and it is on its feet (%s)" % hs[1].state)
	b._die()                                                    # a second call into a body already down
	check(_halves(f).size() == 2, "a second _die() on the same body does not burst again (%d halves ever)" % _halves(f).size())
	await _drop(f)


func _test_one_hit() -> void:
	print("[one hit kills a half, whatever the weapon - the blade's 40 % 'hangs on' roll included]")
	_fresh()
	var f := _bare()
	var h0 = _put(f, HALF, 100.0)
	await _frames(2)
	check(h0.current_hp == 1, "(setup) a half has one hit point")
	h0.free()
	var survived := 0
	var total := 0
	for dmg_type in ["blade", "bludgeon", "melee", ""]:
		for i in 12:
			var h = _put(f, HALF, 200.0 + 40.0 * i)
			await get_tree().physics_frame
			h.receive_damage(1, dmg_type)
			total += 1
			if not h.is_dead:
				survived += 1
	check(survived == 0, "%d of %d halves hit once (blade / bludgeon / melee / plain) are all dead (%d survived)" % [total - survived, total, survived])
	# control: a plain 1-HP standard hit by a blade DOES sometimes hang on (the roll the half switches off) - so the harness could have seen survivors
	var hung := 0
	for i in 40:
		var s = _put(f, "res://scenes/enemy_zombie_standard.tscn", 300.0 + 10.0 * i, 370.0)
		await get_tree().physics_frame
		s.current_hp = 1
		s.receive_damage(1, "blade")
		if not s.is_dead:
			hung += 1
	check(hung > 0, "(control) a 1-HP standard hit by a blade 40 times hung on %d times: the roll exists, and the half is immune to it" % hung)
	await _frames(2)
	await _drop(f)


func _test_half_is_final() -> void:
	print("[a half's death is final: no more halves, no loot, a small slump]")
	_fresh()
	var f := _bare()
	var drops_before := WorldState.world_drops.size()
	for i in 60:
		var h = _put(f, HALF, 120.0 + 13.0 * i)
		await get_tree().physics_frame
		h.receive_damage(1, "melee")
	check(_halves(f).size() == 60 and _live_halves(f).is_empty(), "60 halves killed: 60 bodies, none alive, none new (%d bodies)" % _halves(f).size())
	check(WorldState.world_drops.size() == drops_before, "...and not one rolled a drop (%d -> %d; at 18 %% each, 60 rolls would have left some)" % [drops_before, WorldState.world_drops.size()])
	# control: the Bloated's own death rolls (deterministic by its x): find an x where it would drop and see the drop appear
	var any_drop := false
	for i in 40:
		var before := WorldState.world_drops.size()
		var b = _put(f, CRAWLER, 1000.0 + 7.0 * i)
		await get_tree().physics_frame
		b.receive_damage(99, "bludgeon")
		if WorldState.world_drops.size() > before:
			any_drop = true
			break
	check(any_drop, "(control) a Bloated's death can drop a consumable - so the halves' empty hands are the guard, not luck")
	var h2 = _halves(f)[0]
	check(h2.animated_sprite.animation == "Death" and h2.z_index == 0, "a dead half plays its own Death and lies on the floor layer")
	await _frames(2)
	await _drop(f)


func _test_cap() -> void:
	print("[the cap: no more than HALF_CAP halves live at once]")
	_fresh()
	var f := _bare()
	var cap: int = CrawlerScript.HALF_CAP
	# a floor already holding cap - 1: one more is born, no more
	for i in cap - 1:
		_put(f, HALF, 50.0 + 60.0 * i)
	await _frames(2)
	var b = _put(f, CRAWLER, 900.0)
	await get_tree().physics_frame
	b.receive_damage(99, "bludgeon")
	check(_live_halves(f).size() == cap, "with %d alive, a burst makes exactly one more (%d alive)" % [cap - 1, _live_halves(f).size()])
	var b2 = _put(f, CRAWLER, 1000.0)
	await get_tree().physics_frame
	b2.receive_damage(99, "bludgeon")
	check(b2.is_dead and _live_halves(f).size() == cap, "at the cap the Bloated simply dies (%d alive, never more)" % _live_halves(f).size())
	check(cap >= 4 and cap <= 12, "(sanity) the cap leaves room for a nest's broods and is still a cap (%d)" % cap)
	await _frames(2)
	await _drop(f)


func _test_guards() -> void:
	print("[no burst when it is scripted or told not to; one that dies on the wall comes down first and bursts there]")
	_fresh()
	var f := _bare()
	var t = _put(f, CRAWLER, 500.0)
	await get_tree().physics_frame
	t.tutorial_scripted = true
	t.receive_damage(99, "bludgeon")
	check(_halves(f).is_empty(), "a scripted (tutorial) one leaves none")
	var n = _put(f, CRAWLER, 700.0)
	await get_tree().physics_frame
	n.bursts_into_halves = false
	n.receive_damage(99, "bludgeon")
	check(_halves(f).is_empty(), "one told not to burst does not")
	var c = _put(f, CRAWLER, 900.0)
	await get_tree().physics_frame
	c.receive_damage(99, "bludgeon")
	check(_halves(f).size() == 2, "(control) an ordinary one beside them DOES (%d)" % _halves(f).size())
	var w = _put(f, CRAWLER, 300.0)
	await get_tree().physics_frame
	w.start_on_wall("wall", 374.0, "bloated-split-test")
	w._die()                                             # burnt or bled to death up there (a blow has always brought it down first)
	var born: Array = _halves(f).filter(func(h): return absf(h.position.x - 300.0) < 60.0)
	check(w.is_dead and absf(w.position.y - 374.0) < 0.6 and born.size() == 2 and born.all(func(h): return h.position.y > 330.0),
		"one that dies clinging to the wall is on the floor, and its two halves with it (%d, y %.0f)" % [born.size(), w.position.y])
	await _frames(2)
	await _drop(f)


func _test_plane() -> void:
	print("[the balcony: a heap that bursts on the balcony leaves its halves on the balcony]")
	_fresh()
	var f := _bare()
	var b = _put(f, CRAWLER, 600.0)
	await get_tree().physics_frame
	EnemyPlane.place(b, 600.0, 374.0)
	check(b.on_balcony_plane and is_equal_approx(b.position.y, 374.0 - EnemyPlane.RISE), "(setup) the heap stands on the balcony line (y %.0f)" % b.position.y)
	b.receive_damage(99, "bludgeon")
	var hs := _halves(f)
	check(hs.size() == 2, "it bursts there (%d halves)" % hs.size())
	for h in hs:
		check(h.on_balcony_plane and is_equal_approx(h.balcony_center_x, 600.0) and is_equal_approx(h.position.y, 374.0 - EnemyPlane.RISE),
			"a half is on the balcony at its centre (on %s, cx %.0f, y %.0f)" % [str(h.on_balcony_plane), h.balcony_center_x, h.position.y])
	# a heap on the room floor leaves floor halves
	var g = _put(f, CRAWLER, 200.0)
	await get_tree().physics_frame
	g.receive_damage(99, "bludgeon")
	var floor_halves := _halves(f).filter(func(z): return not z.on_balcony_plane)
	check(floor_halves.size() == 2 and is_equal_approx(floor_halves[0].position.y, 374.0), "(control) a heap on the floor leaves floor halves on its line (%d at y %.0f)" % [floor_halves.size(), floor_halves[0].position.y if floor_halves.size() > 0 else -1.0])
	await _frames(2)
	await _drop(f)


func _test_bite() -> void:
	print("[the bite: one stage from a half, two from the heap, doubled in flame]")
	_fresh()
	var f := _bare()
	var b = _put(f, CRAWLER, 300.0)
	var h = _put(f, HALF, 500.0)
	await get_tree().physics_frame
	var sp := StubPlayer.new()
	f.add_child(sp)
	b.player = sp
	h.player = sp
	b._deliver_attack(0.0)
	h._deliver_attack(0.0)
	check(sp.hits == [2, 1], "the heap bites for 2, the half for 1 (%s)" % str(sp.hits))
	sp.hits.clear()
	h.on_fire = true
	h._deliver_attack(0.0)
	check(sp.hits == [2], "a burning half still bites double (%s)" % str(sp.hits))
	sp.hits.clear()
	h.on_fire = false
	h._deliver_attack(h._attack_reach() + 5.0)
	check(sp.hits.is_empty(), "...and a bite out of reach hits nothing")
	# a half left burning dies at the next tick: it has one hit point
	var h2 = _put(f, HALF, 700.0)
	await get_tree().physics_frame
	h2.burn_tick(h2.BURN_INTERVAL + 0.1)
	check(h2.is_dead, "a half in the flames dies at the first burn tick")
	await _frames(2)
	await _drop(f)


func _test_kill_count() -> void:
	print("[the felled count: a Bloated and its two halves are three]")
	_fresh()
	var f := _bare()
	var k0: int = WorldState.run_kills
	var b = _put(f, CRAWLER, 400.0)
	await get_tree().physics_frame
	b.receive_damage(99, "bludgeon")
	for h in _live_halves(f):
		h.receive_damage(1, "melee")
	check(WorldState.run_kills - k0 == 3, "three things felled (%d)" % (WorldState.run_kills - k0))
	await _frames(2)
	await _drop(f)


func _test_not_remembered_or_followed() -> void:
	print("[keyless: not in the floor's record when it is freed, and the stairs cannot take it along]")
	_fresh()
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z):
			z.free()
	var sws := get_tree().get_nodes_in_group("stairwell")
	check(not sws.is_empty(), "(setup) the corridor has a stairwell")
	if not sws.is_empty():
		var sw: Node = sws[0]
		var near: float = sw.global_position.x
		# a keyless half on the steps' heels, chasing: the stairs leave it behind
		var h = load(HALF).instantiate()
		h.global_position = Vector2(near + 30.0, 374.0)
		bf.add_child(h)
		await get_tree().physics_frame
		h.state = "chase"
		h.alert_timer = 30.0
		WorldState.follower_node = null
		var away_before := WorldState.followed_away.size()
		sw._capture_follower(11)
		check(WorldState.follower_node == null and not h.is_follower and not WorldState.followed_away.has("") and WorldState.followed_away.size() == away_before,
			"a keyless chasing half is not captured as a follower (no '' slot marked left)")
		h.free()
		# control: a KEYED chaser at the same spot IS captured, so the guard is what is being tested
		var z = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
		z.spawn_key = "bloated_split_test:ctl"
		z.global_position = Vector2(near + 30.0, 370.0)
		bf.add_child(z)
		await get_tree().physics_frame
		z.state = "chase"
		z.alert_timer = 30.0
		sw._capture_follower(11)
		check(WorldState.follower_node == z and z.is_follower, "(control) a keyed chaser at the same place IS captured: the harness sees followers")
		WorldState.followed_away.erase("bloated_split_test:ctl")
		WorldState.follower_node = null
		WorldState.follower_streak = 0
		z.free()
	# a live half is not written into the memory when its floor goes
	var h3 = load(HALF).instantiate()
	h3.global_position = Vector2(500.0, 374.0)
	bf.add_child(h3)
	await get_tree().physics_frame
	var pos_before := WorldState.zombie_positions.size()
	bf.free()
	await get_tree().process_frame
	check(WorldState.zombie_positions.size() == pos_before and not WorldState.zombie_positions.has(""), "freeing the floor with a live half writes nothing to the zombie memory (%d -> %d)" % [pos_before, WorldState.zombie_positions.size()])
	await get_tree().process_frame


func _corridor() -> Node:
	_fresh()
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z):
			z.free()
	return bf


func _test_live_speed() -> void:
	print("[live: a half closes ground more than twice as fast as the heap]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	WorldState.god_mode = true
	p.global_position = Vector2(100, 386)
	var b = _put(bf, CRAWLER, 560.0)
	var h = _put(bf, HALF, 900.0)
	await get_tree().physics_frame
	for z in [b, h]:
		z.alert_timer = 60.0
		z._pounce_cd = 999.0              # (it is the crawl that is measured: no pounce)
	h._emerge_t = 0.0
	var b0: float = b.global_position.x
	var h0: float = h.global_position.x
	for i in 240:                                       # 4 s
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		p.global_position.x = 100.0
	var db: float = b0 - b.global_position.x
	var dh: float = h0 - h.global_position.x
	check(db > 20.0 and dh > 20.0, "(setup) both crawled toward the player (%.0f and %.0f px in 4 s)" % [db, dh])
	check(dh > 1.6 * db, "the half covered %.0f px to the heap's %.0f: %.1fx" % [dh, db, dh / maxf(db, 1.0)])
	WorldState.god_mode = false
	bf.free()
	await get_tree().process_frame


func _test_live_pounce() -> void:
	print("[live: a half coils briefly, then leaps fast]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	WorldState.god_mode = true
	p.global_position = Vector2(600, 386)
	var h = _put(bf, HALF, 706.0)                       # ~106 px out: inside its pounce range and outside its bite
	await get_tree().physics_frame
	h.alert_timer = 60.0
	h._emerge_t = 0.0
	h._pounce_cd = 0.0
	var wind_frames := 0
	var leap_v := 0.0
	var phases := {}
	for i in 240:
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		p.global_position.x = 600.0
		if h.pounce != "":
			phases[h.pounce] = true
		if h.pounce == "wind":
			wind_frames += 1
		if h.pounce == "leap":
			leap_v = maxf(leap_v, absf(h.velocity.x))
	check(phases.has("wind") and phases.has("leap"), "it coils, then leaps (%s)" % str(phases.keys()))
	check(float(wind_frames) / 60.0 <= h.pounce_wind + 0.1 and wind_frames > 0, "the coil is short (%.2f s, the Bloated's is %.2f)" % [float(wind_frames) / 60.0, h.POUNCE_WIND])
	check(leap_v >= h.pounce_speed - 1.0 and leap_v > h.POUNCE_SPEED, "the leap is faster than the heap's (%.0f vs %.0f px/s)" % [leap_v, h.POUNCE_SPEED])
	WorldState.god_mode = false
	bf.free()
	await get_tree().process_frame
