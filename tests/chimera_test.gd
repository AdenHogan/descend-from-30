extends Node

# Headless test for THE CHIMERA (round 51c; owner 2026-12-06 "Wire it all yeah"): the long-arm slot's creature, a low heap with TWO lashes - a red one first, a white one after - and a long reach.
# scripts/enemy_zombie_longarm.gd; tools/art/creatures.py (the strips); docs/ENEMY_MOVEMENT.md "The Chimera".
# Every check can fail: the numbers are read off the REAL strips and SpriteFrames (so the drawing and the blows cannot drift apart), the timings off a live fight in a real corridor with the real
# player, and each guard has a control that shows the harness would see the opposite.
#   godot --headless res://tests/chimera_test.tscn

const LONGARM := "res://scenes/enemy_zombie_longarm.tscn"
const LongarmScript := preload("res://scripts/enemy_zombie_longarm.gd")

var failures: int = 0


## A stand-in for the player that only records what struck it.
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
	print("=== Chimera test ===")
	_test_numbers_against_the_art()
	await _test_blows()
	await _test_shove()
	await _test_live_combo()
	await _test_faces_the_player()
	await _test_backing_off()
	await _test_interrupted()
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


func _bare() -> Node2D:
	var f := Node2D.new()
	add_child(f)
	return f


func _put(parent: Node, x: float, y: float = 374.0) -> Node:
	var z: Node = load(LONGARM).instantiate()
	z.position = Vector2(x, y)
	parent.add_child(z)
	return z


## A corridor with nothing in it but the player: the dead AND the survivors go (a survivor nearer than the player is the Chimera's meal instead - which one the seed placed decides).
func _clear(bf: Node) -> void:
	for g in ["zombie", "survivor", "survivor_prey", "resident_npc"]:
		for e in get_tree().get_nodes_in_group(g):
			if is_instance_valid(e) and bf.is_ancestor_of(e):
				e.free()


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _drop(f: Node) -> void:
	f.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## The rightmost drawn column of one frame of a strip, from the cell's centre (the heap): what the player SEES reach.
func _tip(img: Image, cell_w: int, frame: int) -> int:
	var best := -1
	for x in range(cell_w):
		for y in range(img.get_height()):
			if img.get_pixel(frame * cell_w + x, y).a > 0.0:
				best = x
				break
	return best - cell_w / 2


func _test_numbers_against_the_art() -> void:
	print("[the numbers against the drawn strips]")
	var sf: SpriteFrames = load("res://assets/monsters/longarm_frames.tres")
	check(sf != null and sf.has_animation("Attack") and sf.get_frame_count("Attack") == 10, "the long-arm's SpriteFrames has a 10-frame Attack")
	var speed: float = sf.get_animation_speed("Attack")
	var t_red := 0.0
	var t_white := 0.0
	for i in range(8):
		var d: float = sf.get_frame_duration("Attack", i) / speed
		if i < 5:
			t_red += d
		t_white += d
	check(absf(t_red - LongarmScript.RED_BLOW_AT) < 0.01, "the red lash's frame (4) ENDS as the script lands it: %.3f s against RED_BLOW_AT %.2f" % [t_red, LongarmScript.RED_BLOW_AT])
	check(absf(t_white - LongarmScript.WHITE_BLOW_AT) < 0.01, "the white lash's frame (7) ENDS as the script lands it: %.3f s against WHITE_BLOW_AT %.2f" % [t_white, LongarmScript.WHITE_BLOW_AT])
	var tex: Texture2D = load("res://assets/monsters/longarm/Attack.png")
	var img: Image = tex.get_image()
	var cell_w: int = img.get_width() / 10
	var cell_h: int = img.get_height()
	check(cell_w * 10 == img.get_width() and cell_w % 2 == 0, "the Attack strip is 10 whole, even-width cells (%d x %d)" % [cell_w, cell_h])
	var red: int = _tip(img, cell_w, 4)
	var white: int = _tip(img, cell_w, 7)
	check(absf(float(red) - LongarmScript.RED_TIP) <= 2.0, "the drawn red lash reaches %d px from the heap (RED_TIP %.0f)" % [red, LongarmScript.RED_TIP])
	check(absf(float(white) - LongarmScript.WHITE_TIP) <= 2.0, "the drawn white lash reaches %d px from the heap (WHITE_TIP %.0f)" % [white, LongarmScript.WHITE_TIP])
	var rest: int = _tip(load("res://assets/monsters/longarm/Idle.png").get_image(), cell_w, 0)
	check(red > rest and white > red, "the lashes REACH PAST the resting whips (rest %d, red %d, white %d): the white goes furthest" % [rest, red, white])
	check(LongarmScript.RED_BLOW_AT < LongarmScript.WHITE_BLOW_AT and LongarmScript.RED_REACH < LongarmScript.WHITE_REACH, "red first and shorter, white after and longer")
	var z = load(LONGARM).instantiate()
	add_child(z)
	z.hp_floor = 29                                   # (floors 30 and 29 keep the old reach; from 25 down - floor 12 included - every melee reach is 8 px longer: the descent ramp)
	check(is_equal_approx(z.ATTACK_WIND, LongarmScript.WHITE_BLOW_AT) and is_equal_approx(z.ATTACK_RANGE, LongarmScript.RED_REACH), "the attack timer runs to the white blow; the combo starts at the red lash's reach")
	check(is_equal_approx(z._attack_reach(), LongarmScript.RED_REACH), "its reach on floor 29 is the red lash's (%.1f)" % z._attack_reach())
	z.hp_floor = 25
	check(is_equal_approx(z._attack_reach(), LongarmScript.RED_REACH + 8.0), "...and the descent ramp's 8 px more from floor 25 down (%.1f)" % z._attack_reach())
	z.hp_floor = 12
	check(is_equal_approx(z._attack_reach(), LongarmScript.RED_REACH + 8.0), "...which every floor below keeps (floor 12: %.1f)" % z._attack_reach())
	var shape: CapsuleShape2D = z.get_node("CollisionShape2D").shape
	var cs: CollisionShape2D = z.get_node("CollisionShape2D")
	check(is_equal_approx(cs.position.y + shape.height * 0.5, 45.0), "the capsule's bottom is 45 px below the origin like every rig (%.1f)" % (cs.position.y + shape.height * 0.5))
	check(shape.radius >= 24.0 and shape.radius <= 36.0, "the capsule is the heap (radius %.0f), not the whole 190 px figure" % shape.radius)
	var spr: AnimatedSprite2D = z.get_node("AnimatedSprite2D")
	check(spr.sprite_frames.get_frame_texture("Idle", 0).get_width() == cell_w, "the sprite's frames are the cell this was measured on (%d wide)" % cell_w)
	z.free()


func _test_blows() -> void:
	print("[the two blows: reach, damage, fire, the ally]")
	_fresh()
	var f := _bare()
	var z = _put(f, 500.0)
	await get_tree().physics_frame
	var sp := StubPlayer.new()
	f.add_child(sp)
	z.player = sp
	z.hp_floor = 29                                   # (no descent bonus: the bare reaches)
	z._deliver_red(LongarmScript.RED_REACH - 1.0)
	check(sp.hits == [1], "the red lash lands inside its reach (%s)" % str(sp.hits))
	sp.hits.clear()
	z._deliver_red(LongarmScript.RED_REACH + 1.0)
	check(sp.hits.is_empty(), "...and not past it")
	z._deliver_attack(LongarmScript.WHITE_REACH - 1.0)
	check(sp.hits == [1], "the white lash lands inside ITS reach (%s)" % str(sp.hits))
	sp.hits.clear()
	z._deliver_attack(LongarmScript.WHITE_REACH + 1.0)
	check(sp.hits.is_empty(), "...and not past it")
	z._deliver_attack(LongarmScript.RED_REACH + 12.0)
	check(sp.hits == [1], "the white lash lands where the red one could not (%.0f px, between the two reaches)" % (LongarmScript.RED_REACH + 12.0))
	sp.hits.clear()
	z.on_fire = true
	z._deliver_red(10.0)
	z._deliver_attack(10.0)
	check(sp.hits == [2, 2], "a burning Chimera's blows are doubled (%s)" % str(sp.hits))
	sp.hits.clear()
	z.on_fire = false
	z.hp_floor = 25
	z._deliver_red(LongarmScript.RED_REACH + 5.0)
	check(sp.hits == [1], "from floor 25 the red lash reaches 8 px further (%s)" % str(sp.hits))
	z.hp_floor = 29
	sp.hits.clear()
	check(z._combo_done, "the white blow marks the combo done (the pause follows it)")
	z._combo_done = false
	z._deliver_red(10.0)
	check(not z._combo_done, "(control) the red blow does not")
	await _frames(2)
	await _drop(f)


func _test_shove() -> void:
	print("[the shove reaches a Chimera as it reaches any body - not as far as its lashes]")
	_fresh()
	var f := _bare()
	var z = _put(f, 500.0)
	await get_tree().physics_frame
	z.hp_floor = 29
	var contact: float = maxf(30.0, z._body_half_width() + 13.0 + 7.0)
	check(is_equal_approx(z.strike_reach(), contact), "its strike reach (what the shove may touch) is its contact floor %.0f, not the %.0f px of its lashes (%.1f)" % [contact, LongarmScript.RED_REACH, z.strike_reach()])
	z.hp_floor = 25
	check(is_equal_approx(z.strike_reach(), contact + 8.0), "...plus the descent ramp's 8 from floor 25 down (%.1f)" % z.strike_reach())
	await _drop(f)
	# the real player: 100 px away it strikes and cannot be shoved; 66 px away (edge 36) it can
	_fresh()
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	_clear(bf)
	var p = bf.get_node("Player")
	p.global_position = Vector2(600, 386)
	WorldState.is_scavenge_mode = false
	p.animated_sprite.flip_h = false
	var c = _put(bf, 700.0)
	await get_tree().physics_frame
	c.set_physics_process(false)
	check(p.push_target() == null, "a Chimera 100 px off (in its lash's reach) is out of a shove's")
	c.global_position.x = 666.0
	check(p.push_target() == c, "...at 66 px (the capsule's edge within the shove's 40) it is in it")
	bf.free()
	await get_tree().process_frame


## One fight in a real corridor against the real, standing player: when does each blow land?
func _live_fight(dist: float, floor_no: int, frames: int, on_frame: Callable) -> Dictionary:
	_fresh()
	WorldState.current_floor = floor_no
	WorldState.seed_floor_door_states(floor_no)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	_clear(bf)
	var p = bf.get_node("Player")
	p.global_position = Vector2(600, 386)
	var z = _put(bf, 600.0 + dist)
	z.hp_floor = floor_no
	var hits: Array = []                 # the tick of each hit
	var attacks: Array = []              # the tick each attack began
	var was := ""
	var recover := -1
	for i in range(frames):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		if z.state == "attack" and was != "attack":
			attacks.append(i)
		if z.state == "recovering" and recover < 0 and not hits.is_empty():
			recover = i
		was = z.state
		if p.health_state != 0:
			for n in range(int(p.health_state)):
				hits.append(i)
			p.health_state = 0
			WorldState.player_health = 0
			p.is_dying = false
			WorldState.is_dying = false
		on_frame.call(i, z, p, hits, attacks)
	var out := {"hits": hits, "attacks": attacks, "recover": recover, "z": z, "bf": bf, "p": p}
	return out


func _end(out: Dictionary) -> void:
	out["bf"].free()
	await get_tree().process_frame


func _test_live_combo() -> void:
	print("[a live combo against the real player, 100 px off, floor 12]")
	var out: Dictionary = await _live_fight(100.0, 12, 150, func(_i, _z, _p, _h, _a): pass)
	var hits: Array = out["hits"]
	var attacks: Array = out["attacks"]
	check(not attacks.is_empty(), "it begins the combo at once (tick %s)" % str(attacks.slice(0, 1)))
	if attacks.is_empty() or hits.size() < 2:
		check(false, "two blows landed (%s)" % str(hits))
		await _end(out)
		return
	var t_red: float = float(hits[0] - attacks[0]) / 60.0
	var t_white: float = float(hits[1] - attacks[0]) / 60.0
	check(t_red >= LongarmScript.RED_BLOW_AT - 0.06 and t_red <= LongarmScript.RED_BLOW_AT + 0.10, "the RED lash lands %.2f s into the combo (want %.2f)" % [t_red, LongarmScript.RED_BLOW_AT])
	check(t_white >= LongarmScript.WHITE_BLOW_AT - 0.06 and t_white <= LongarmScript.WHITE_BLOW_AT + 0.10, "the WHITE lash lands %.2f s into it (want %.2f)" % [t_white, LongarmScript.WHITE_BLOW_AT])
	var in_combo := 0
	for h in hits:
		if h >= attacks[0] and h < attacks[0] + 80:
			in_combo += 1
	check(in_combo == 2, "exactly two blows in one combo (%d)" % in_combo)
	check(out["recover"] >= 0, "after the white blow it pauses (state 'recovering') as the two retract frames play")
	if out["recover"] >= 0:
		var z = out["z"]
		check(absf(float(out["recover"] - hits[1])) <= 3.0, "...at once (tick %d after the white blow's %d)" % [out["recover"], hits[1]])
		check(attacks.size() >= 2 and float(attacks[1] - hits[1]) / 60.0 >= LongarmScript.RECOVER_AFTER - 0.06, "...and the next combo starts no sooner than the pause allows (%.2f s later, pause %.2f)" % [float(attacks[1] - hits[1]) / 60.0 if attacks.size() >= 2 else -1.0, LongarmScript.RECOVER_AFTER])
	await _end(out)


func _test_faces_the_player() -> void:
	print("[it strikes FACING the player: a Chimera already in reach where it stands has never walked at them, and must still turn to them as the combo begins]")
	# (owner 2026-12-07, from the creature GIFs: "the chimera is the wrong way round" - the flip was only set by the walking branches, so a body that began its swing from a stand swung with its back to the player)
	for side in [1.0, -1.0]:
		var where: String = "on the player's right" if side > 0.0 else "on the player's left"
		var seen := {"began": false, "flip": false}
		var out: Dictionary = await _live_fight(100.0 * side, 12, 30, func(_i, z, _p, _h, _a):
			if not seen["began"] and z.state == "attack":
				seen["began"] = true
				seen["flip"] = z.animated_sprite.flip_h)
		check(seen["began"], "(%s) it begins the combo from where it stands" % where)
		var want: bool = side > 0.0                                 # the art faces right and the game flips it: on the player's right it must face LEFT
		check(seen["began"] and seen["flip"] == want, "(%s) ...facing the player: flip_h is %s (want %s)" % [where, str(seen["flip"]), str(want)])
		await _end(out)


func _test_backing_off() -> void:
	print("[backing off: after the red lash one step is not enough - the white one reaches further]")
	# a player moved mid-combo to between the two reaches still takes the white blow; past the white one's takes none (floor 12: the descent ramp's 8 px on both)
	var red: float = LongarmScript.RED_REACH + 8.0
	var white: float = LongarmScript.WHITE_REACH + 8.0
	for case in [[(red + white) * 0.5, 2, "between the two reaches"], [white + 12.0, 1, "past the white lash's reach"]]:
		var far: float = case[0]
		var want: int = case[1]
		var moved := [false]
		var out: Dictionary = await _live_fight(100.0, 12, 130, func(i, z, p, hits, _a):
			if not moved[0] and hits.size() >= 1:
				moved[0] = true
				p.global_position.x = z.global_position.x - far)
		var n := 0
		for h in out["hits"]:
			if h < 100:
				n += 1
		check(n == want, "moved to %.0f px (%s) after the red blow: %d blows in all (want %d)" % [far, case[2], n, want])
		await _end(out)


func _test_interrupted() -> void:
	print("[a hit mid-combo ends the combo: no leftover blow, and the next combo starts afresh]")
	var did := [false]
	var out: Dictionary = await _live_fight(100.0, 12, 260, func(i, z, p, hits, attacks):
		if not did[0] and hits.size() >= 1:                         # the red lash has landed: the Chimera is knocked out of the combo before the white one
			did[0] = true
			z.receive_damage(1, "melee"))                          # (not "bludgeon": that knocks a body down for 3 s on a 55 % roll, and the test would depend on the roll)
	var hits: Array = out["hits"]
	var attacks: Array = out["attacks"]
	check(did[0] and attacks.size() >= 2, "it was interrupted and then began a second combo (attacks at %s)" % str(attacks))
	if did[0] and attacks.size() >= 2:
		var between := 0
		for h in hits:
			if h > hits[0] and h < attacks[1] + 40:
				between += 1
		check(between == 0, "no white blow came from the combo that was cut short (%d blows between)" % between)
		var after: Array = hits.filter(func(h): return h >= attacks[1])
		check(not after.is_empty(), "the second combo's red lash lands (a stale 'already landed' flag would swallow it): %s" % str(after.slice(0, 2)))
		if not after.is_empty():
			var t: float = float(after[0] - attacks[1]) / 60.0
			check(t >= LongarmScript.RED_BLOW_AT - 0.06 and t <= LongarmScript.RED_BLOW_AT + 0.10, "...a full %.2f s after it began, not at once" % t)
	await _end(out)
