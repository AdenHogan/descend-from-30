extends Node

# Headless test for THE POD (round 51d; owner 2026-12-06 "Wire it all yeah"): the spitter slot's creature, a small walking plant (an ivory husk on six woody legs, a bud that floods plum and splits open to spit).
# scripts/enemy_zombie_spitter.gd + scripts/enemy_plant.gd; tools/art/creatures.py (the 'spitter' kind); docs/ENEMY_MOVEMENT.md "The spitter - the plant".
# Every check can fail: the numbers are read off the REAL strips, SpriteFrames and monsters.json (so the drawing and the shot cannot drift apart), the shot is fired for real and the real projectile
# flies at a stand-in player, and each guard has a control that shows the harness would see the opposite.
#   godot --headless res://tests/pod_test.tscn

const SPITTER := "res://scenes/enemy_zombie_spitter.tscn"
const STANDARD := "res://scenes/enemy_zombie_standard.tscn"
const PodScript := preload("res://scripts/enemy_zombie_spitter.gd")
const PlantScript := preload("res://scripts/enemy_plant.gd")
const PlayerScript := preload("res://scripts/player.gd")

var failures: int = 0


## A stand-in for the player that records what hit it: stands (is_crouching false) or ducks.
class StubPlayer extends Node2D:
	var hits: Array = []
	var is_crouching: bool = false

	func receive_hit(n: int) -> void:
		hits.append(n)


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== Pod test ===")
	_test_numbers_against_the_art()
	await _test_spit()
	await _test_fire()
	await _test_death()
	await _test_always_passable()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _fresh() -> void:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = false
	WorldState.current_floor = 12
	WorldState.seed_floor_door_states(12)


func _bare() -> Node2D:
	var f := Node2D.new()
	add_child(f)
	return f


func _put(parent: Node, scene: String, x: float, y: float = 374.0) -> Node:
	var z: Node = load(scene).instantiate()
	z.position = Vector2(x, y)
	parent.add_child(z)
	return z


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


## Lowest opaque row of a frame of a strip, counted from the cell's bottom row (0 = the feet row), and the opaque pixels' count.
func _drawn(img: Image, cell_w: int, frame: int) -> Dictionary:
	var top := img.get_height()
	var bottom := -1
	var left := cell_w
	var right := -1
	var n := 0
	for x in range(cell_w):
		for y in range(img.get_height()):
			if img.get_pixel(frame * cell_w + x, y).a > 0.5:
				top = mini(top, y)
				bottom = maxi(bottom, y)
				left = mini(left, x)
				right = maxi(right, x)
				n += 1
	return {"top": top, "bottom": bottom, "left": left, "right": right, "n": n, "w": right - left + 1, "h": bottom - top + 1}


func _test_numbers_against_the_art() -> void:
	print("[the numbers against the drawn strips]")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/monsters/monsters.json"))
	var m: Dictionary = meta.get("spitter", {})
	check(not m.is_empty() and m.has("muzzle"), "monsters.json carries the Pod's muzzle (where the spit leaves the bud)")
	var muzzle: Array = m.get("muzzle", [0.0, 0.0])
	check(absf(float(muzzle[0]) - PodScript.MUZZLE_DX) < 0.06 and absf(float(muzzle[1]) - PodScript.MUZZLE_HEIGHT) < 0.06,
		"the script's muzzle (%.1f forward, %.1f up) is the drawn one (%.1f, %.1f)" % [PodScript.MUZZLE_DX, PodScript.MUZZLE_HEIGHT, float(muzzle[0]), float(muzzle[1])])
	check(is_equal_approx(float(m.get("scale", 0.0)), 1.6), "it is drawn at 1.6 (the scale the owner saw it at)")
	# the glob's own extent: the lowest pixel of the shipped spit strip's frames, from the frame's centre (the projectile sprite is centred on its position)
	var spit: Image = (load("res://assets/monsters/spit.png") as Texture2D).get_image()
	var below := 0
	var above := 0
	for f in range(spit.get_width() / 64):
		var d := _drawn(spit, 64, f)
		below = maxi(below, int(d["bottom"]) - 32)
		above = maxi(above, 32 - int(d["top"]))
	var low_edge: float = PodScript.MUZZLE_HEIGHT - float(below)
	check(low_edge > PlayerScript.HEAD_HEIGHT_CROUCH, "the glob's LOWEST edge (%.1f px up) clears a crouching head (%.0f): crouching dodges it" % [low_edge, PlayerScript.HEAD_HEIGHT_CROUCH])
	check(PodScript.MUZZLE_HEIGHT - float(below) < PlayerScript.HEAD_HEIGHT_STAND and PodScript.MUZZLE_HEIGHT <= PlayerScript.HEAD_HEIGHT_STAND, "...and it is inside a standing head's height (%.0f): standing takes it" % PlayerScript.HEAD_HEIGHT_STAND)
	# the Attack strip: the spit leaves as frame 4 ends
	var sf: SpriteFrames = load("res://assets/monsters/spitter_frames.tres")
	var speed: float = sf.get_animation_speed("Attack")
	var t := 0.0
	for i in range(5):
		t += sf.get_frame_duration("Attack", i) / speed
	var z = load(SPITTER).instantiate()
	add_child(z)
	check(sf.get_frame_count("Attack") == 10 and absf(t - z.ATTACK_WIND) < 0.01, "the Attack's frame 4 ENDS as the timer launches the spit: %.3f s against ATTACK_WIND %.2f" % [t, z.ATTACK_WIND])
	# the sprite: 102 x 77 px at rest, drawn on a 192 x 102 cell, feet on its last row
	var idle: Image = (load("res://assets/monsters/spitter/Idle.png") as Texture2D).get_image()
	var cw: int = int(m.get("cell", [192, 102])[0])
	var d0 := _drawn(idle, cw, 0)
	check(int(d0["w"]) >= 96 and int(d0["w"]) <= 112 and int(d0["h"]) >= 72 and int(d0["h"]) <= 84, "its idle is about 102 x 77 px (%d x %d)" % [int(d0["w"]), int(d0["h"])])
	check(int(d0["bottom"]) == idle.get_height() - 1, "its feet are on the cell's bottom row")
	var body_cx: float = (float(d0["left"]) + float(d0["right"])) * 0.5
	check(absf(body_cx - float(cw) * 0.5) < 14.0, "the cell is centred on the body (the drawn figure's middle is %.0f of %d: the roots trailing behind do not drag it)" % [body_cx, cw])
	# the body
	var cs: CollisionShape2D = z.get_node("CollisionShape2D")
	var shape: CapsuleShape2D = cs.shape
	check(is_equal_approx(cs.position.y + shape.height * 0.5, 45.0), "the capsule's bottom is 45 px below the origin like every rig (%.1f)" % (cs.position.y + shape.height * 0.5))
	check(shape.radius >= 18.0 and shape.radius <= 30.0 and shape.height <= 80.0, "the capsule is the body (radius %.0f, height %.0f), not a gullet-sized 90" % [shape.radius, shape.height])
	var ratio: float = z.SPEED / z.WALK_DESIGN_SPEED
	check(ratio >= 0.5 and ratio <= 2.4 and is_equal_approx(z.WALK_DESIGN_SPEED, 21.6), "its walk cadence (speed %.0f / drawn stride %.1f = %.2f) is in the range the strip can play" % [z.SPEED, z.WALK_DESIGN_SPEED, ratio])
	check(z.is_in_group("plant") and z.is_in_group("spitter") and z.corpse_kind == "spitter", "it is a plant, still the spitter, and its kill is recorded as its own kind")
	z.free()
	# the death: a drying husk
	var dead: Image = (load("res://assets/monsters/spitter/Dead_Dead.png") as Texture2D).get_image()
	var dd := _drawn(dead, cw, 0)
	check(int(dd["h"]) < int(d0["h"]) * 0.6, "what lies on the floor is a low dry husk (%d px tall against %d standing)" % [int(dd["h"]), int(d0["h"])])
	var green := 0
	var live_green := 0
	for y in range(dead.get_height()):
		for x in range(cw):
			var p: Color = dead.get_pixel(x, y)
			if p.a > 0.5 and p.g > p.r + 0.06 and p.g > p.b + 0.10:
				green += 1
			var q: Color = idle.get_pixel(x, y)
			if q.a > 0.5 and q.g > q.r + 0.06 and q.g > q.b + 0.10:
				live_green += 1
	check(live_green >= 30 and green * 8 < live_green, "...with the green gone out of it (%d green pixels against %d on the live plant): it has dried" % [green, live_green])
	var death := load("res://assets/monsters/spitter_frames.tres") as SpriteFrames
	check(death.get_frame_count("Death") == 12 and not death.get_animation_loop("Death") and death.get_frame_count("Dead_Dead") == 1, "its Death is 12 frames that play once; Dead_Dead is one")


func _test_spit() -> void:
	print("[the spit leaves the bud, level, over a crouching head and into a standing one]")
	for crouch in [false, true]:
		_fresh()
		var f := _bare()
		var sp := StubPlayer.new()
		sp.add_to_group("player")
		sp.position = Vector2(700.0, 386.0)                    # the corridor's player origin: feet at 419
		sp.is_crouching = crouch
		f.add_child(sp)
		var z = _put(f, SPITTER, 500.0)
		z.player = sp
		await get_tree().physics_frame
		z.set_physics_process(false)                           # fire it by hand
		z._deliver_attack(200.0)
		var proj = null
		for c in f.get_children():
			if c != sp and c != z:
				proj = c
		check(proj != null and proj.get_script() == z.SPIT, "(%s) a spit is launched" % ("crouching" if crouch else "standing"))
		if proj == null:
			f.free()
			continue
		var want := Vector2(500.0 + PodScript.MUZZLE_DX, 419.0 - PodScript.MUZZLE_HEIGHT)
		check(proj.global_position.distance_to(want) < 0.6, "it leaves the bud's mouth: %s (want %s)" % [str(proj.global_position), str(want)])
		var y0: float = proj.global_position.y
		await _frames(70)                                      # 200 px at 260 px/s is 0.77 s
		if is_instance_valid(proj):
			check(is_equal_approx(proj.global_position.y, y0), "it flies level (y %.1f, left at %.1f)" % [proj.global_position.y, y0])
		if crouch:
			check(sp.hits.is_empty(), "a CROUCHING player is not hit: it sails over (%d hits)" % sp.hits.size())
		else:
			check(sp.hits.size() == 1, "a STANDING player is hit once (%d hits)" % sp.hits.size())
		f.free()
		await get_tree().process_frame
	# a Pod on another plane (a lane off) still lays the shot on the player's own floor line
	_fresh()
	var g := _bare()
	var sp2 := StubPlayer.new()
	sp2.add_to_group("player")
	sp2.position = Vector2(700.0, 386.0)
	g.add_child(sp2)
	var z2 = _put(g, SPITTER, 500.0, 350.0)                    # 24 px higher than the player's lane
	z2.player = sp2
	await get_tree().physics_frame
	z2.set_physics_process(false)
	z2._deliver_attack(200.0)
	var p2 = null
	for c in g.get_children():
		if c != sp2 and c != z2:
			p2 = c
	check(p2 != null and absf(p2.global_position.y - (419.0 - PodScript.MUZZLE_HEIGHT)) < 0.6, "a Pod a lane off still fires on the PLAYER's floor line (y %.1f)" % (p2.global_position.y if p2 != null else -1.0))
	g.free()
	await get_tree().process_frame


func _test_fire() -> void:
	print("[fire does double damage to a plant]")
	_fresh()
	var f := _bare()
	var pod = _put(f, SPITTER, 500.0)
	var servant = _put(f, STANDARD, 800.0, 370.0)
	await get_tree().physics_frame
	pod.set_physics_process(false)
	servant.set_physics_process(false)
	pod.current_hp = 6
	servant.current_hp = 6
	pod.burn_tick(1.6)                                          # one tick (BURN_INTERVAL 1.5)
	servant.burn_tick(1.6)
	check(servant.current_hp == 5, "a Servant loses 1 to a burn tick (control: %d left of 6)" % servant.current_hp)
	check(pod.current_hp == 4 and PlantScript.FIRE_DAMAGE == 2, "a Pod loses 2 to the same tick (%d left of 6)" % pod.current_hp)
	pod.burn_tick(0.5)
	check(pod.current_hp == 4, "no tick, no damage: half a second later it still has %d" % pod.current_hp)
	pod.current_hp = 2
	pod.burn_tick(1.6)
	check(pod.is_dead and pod.current_hp <= 0, "a Pod on 2 health is killed by ONE tick (hp %d, dead %s)" % [pod.current_hp, str(pod.is_dead)])
	servant.current_hp = 1
	servant.burn_tick(1.6)
	check(servant.is_dead, "(control) a Servant on 1 health is killed by one tick too")
	f.free()
	await get_tree().process_frame


func _test_death() -> void:
	print("[it shrivels where it stands, blocks nothing, and lies down again as its own husk]")
	_fresh()
	var f := _bare()
	var pod = _put(f, SPITTER, 500.0)
	pod.spawn_key = "pod_test_key"
	await get_tree().physics_frame
	pod.set_physics_process(false)
	check(pod.get_collision_layer_value(1) and pod.get_collision_mask_value(1), "(control) alive, it is on the physics layer the player collides with")
	pod.receive_damage(99, "melee")
	await get_tree().physics_frame
	check(pod.is_dead and pod.state == "dead", "it dies")
	check(not pod.get_collision_layer_value(1) and not pod.get_collision_mask_value(1), "the dead body blocks nothing: the player walks past it")
	check(pod.animated_sprite.animation == "Death", "it plays its Death (the shrivel)")
	var rec: Dictionary = WorldState.killed_zombies.get("pod_test_key", {})
	check(String(rec.get("type", "")) == "spitter", "its kill is recorded as 'spitter' (%s)" % str(rec.get("type", "")))
	check(CorpseSprite.kind_of("spitter") == "spitter" and CorpseSprite.kind_of("standard") == "standard", "CorpseSprite lays 'spitter' as its own kind (and a standard as a standard)")
	var husk := CorpseSprite.make("spitter")
	check(husk.animation == "Dead_Dead" and husk.sprite_frames == pod.animated_sprite.sprite_frames, "...the dry husk, from the Pod's own frames")
	husk.free()
	f.free()
	await get_tree().process_frame


func _test_always_passable() -> void:
	print("[alive, it never walls the player (a Servant beside it does, as the control)]")
	_fresh()
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for g in ["zombie", "survivor", "survivor_prey", "resident_npc"]:         # a corridor with nothing in it but the player
		for e in get_tree().get_nodes_in_group(g):
			if is_instance_valid(e) and bf.is_ancestor_of(e):
				e.free()
	var p = bf.get_node("Player")
	p.global_position = Vector2(600.0, 386.0)
	var pod = _put(bf, SPITTER, 700.0)
	var servant = _put(bf, STANDARD, 900.0, 370.0)
	await _frames(6)
	check(p is PhysicsBody2D and pod.player == p, "(the real player is the one it sees)")
	check(pod.passable_to_player, "a Pod is passable to the player every frame (a ranged skirmisher is never a wall)")
	check(not servant.passable_to_player, "(control) a Servant in the same corridor is NOT passable until it is hurt or shoved")
	bf.free()
	await get_tree().process_frame
