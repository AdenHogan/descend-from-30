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
const SpitScript := preload("res://scripts/spit_projectile.gd")
const SplatScript := preload("res://scripts/spit_splat.gd")

var failures: int = 0


## A stand-in for the player that records what hit it: stands (is_crouching false), ducks, or rolls.
class StubPlayer extends Node2D:
	var hits: Array = []
	var is_crouching: bool = false
	var is_rolling: bool = false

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
	await _test_cycle()
	await _test_splat()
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
	while WorldState.fire_intensity(12) >= 0:                  # a building whose own blaze is on this floor turns the creatures round (every kind minds fire since round 59)
		WorldState.master_seed += 1
		WorldState.cast_seed = -1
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
	_test_splat_numbers(m)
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
	# the petals: the strip names the frames they are OPEN in; the spit leaves on one of them, and the strip begins and ends shut
	var open: Array = m.get("open", [])
	check(open.size() == 2 and int(open[0]) > 0 and int(open[1]) < sf.get_frame_count("Attack") - 1, "monsters.json names the frames the petals are open in, and the strip begins and ends shut (%s of %d)" % [str(open), sf.get_frame_count("Attack")])
	check(open.size() == 2 and PodScript.RECOVER_FRAME > int(open[0]) - 1 and PodScript.RECOVER_FRAME <= int(open[1]) and PodScript.RECOVER_FRAME == 5,
		"the frame on screen as the spit leaves (RECOVER_FRAME %d, the one after the strike frame) is an open one" % PodScript.RECOVER_FRAME)
	check(is_equal_approx(PodScript.CYCLE - z.ATTACK_WIND, 0.8) and PodScript.SPIT_COOLDOWN < PodScript.CYCLE, "one cycle is %.2f s: the %.2f s wind-up and a rest, and the cooldown (%.2f) is under it so a cycle never meets its own cooldown" % [PodScript.CYCLE, z.ATTACK_WIND, PodScript.SPIT_COOLDOWN])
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


## The generator's numbers for the splat (tools/art/creatures.py write_spit_hit -> monsters.json spitter.splat) are the script's, and the sheet is what they describe.
func _test_splat_numbers(m: Dictionary) -> void:
	var sm: Dictionary = m.get("splat", {})
	check(not sm.is_empty(), "monsters.json carries the spit's splat (the picture a glob leaves where it ends)")
	var cell: Array = sm.get("cell", [0, 0])
	check(int(cell[0]) == int(SplatScript.CELL.x) and int(cell[1]) == int(SplatScript.CELL.y) and int(sm.get("frames", 0)) == SplatScript.FRAMES,
		"the script's cell (%.0f x %.0f) and %d frames are the generator's (%s, %s frames)" % [SplatScript.CELL.x, SplatScript.CELL.y, SplatScript.FRAMES, str(cell), str(sm.get("frames", 0))])
	var origin: Dictionary = sm.get("origin", {})
	var ob: Array = origin.get("body", [0, 0])
	var of: Array = origin.get("floor", [0, 0])
	check(float(ob[1]) == float(SplatScript.ORIGIN_Y[SplatScript.BODY]) and float(of[1]) == float(SplatScript.ORIGIN_Y[SplatScript.FLOOR]),
		"the origin rows are the generator's (body %s, floor %s)" % [str(ob[1]), str(of[1])])
	check(float(ob[0]) == SplatScript.CELL.x * 0.5 and float(of[0]) == SplatScript.CELL.x * 0.5,
		"...and the origin's column is the cell's middle, so a mirrored sheet stays on its origin")
	var ages: Dictionary = sm.get("ages", {})
	var same := true
	for row in ["body", "floor"]:
		var arr: Array = ages.get(row, [])
		var idx: int = SplatScript.BODY if row == "body" else SplatScript.FLOOR
		same = same and arr.size() == SplatScript.FRAMES
		for i in range(mini(arr.size(), SplatScript.FRAMES)):
			same = same and absf(float(arr[i]) - float(SplatScript.AGES[idx][i])) < 0.0001
	check(same, "the frame times are the generator's, row for row")
	var sheet: Image = (load("res://assets/monsters/spit_hit.png") as Texture2D).get_image()
	check(sheet.get_width() == SplatScript.FRAMES * int(SplatScript.CELL.x) and sheet.get_height() == 2 * int(SplatScript.CELL.y),
		"the sheet is two rows of %d cells (%d x %d)" % [SplatScript.FRAMES, sheet.get_width(), sheet.get_height()])
	var thin := []
	for r in range(2):
		for f in range(SplatScript.FRAMES):
			var n := 0
			for y in range(int(SplatScript.CELL.y)):
				for x in range(int(SplatScript.CELL.x)):
					if sheet.get_pixel(f * int(SplatScript.CELL.x) + x, r * int(SplatScript.CELL.y) + y).a > 0.5:
						n += 1
			if n < 40:
				thin.append("%s %d: %d px" % ["body" if r == 0 else "floor", f, n])
	check(thin.is_empty(), "every one of the %d cells is drawn (none blank or a speck): %s" % [2 * SplatScript.FRAMES, str(thin)])
	# frame 0 of each row is the glob itself, flattened: no bigger than a glob (the splat takes over from it without a jump); the burst that follows is bigger than that
	var counts: Array = []
	for r in range(2):
		var row_counts: Array = []
		for f in range(SplatScript.FRAMES):
			var n2 := 0
			for y in range(int(SplatScript.CELL.y)):
				for x in range(int(SplatScript.CELL.x)):
					if sheet.get_pixel(f * int(SplatScript.CELL.x) + x, r * int(SplatScript.CELL.y) + y).a > 0.5:
						n2 += 1
			row_counts.append(n2)
		counts.append(row_counts)
	check(int(counts[0][2]) > int(counts[0][0]) * 1.6, "the BODY burst (%d px) is a good deal bigger than the glob it began as (%d px)" % [int(counts[0][2]), int(counts[0][0])])


func _spit_of(f: Node, sp: Node, z: Node) -> Node:
	for c in f.get_children():
		if c != sp and c != z and c.get_script() == SpitScript:
			return c
	return null


func _splat_in(host: Node) -> Node:
	for c in host.get_children():
		if c.get_script() == SplatScript:
			return c
	return null


func _test_spit() -> void:
	print("[the spit is LOBBED from the bud: up the way it opens, over, and down to head height as it reaches the player]")
	for crouch in [false, true]:
		var tag := "crouching" if crouch else "standing"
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
		var proj = _spit_of(f, sp, z)
		check(proj != null, "(%s) a spit is launched" % tag)
		if proj == null:
			f.free()
			continue
		var want := Vector2(500.0 + PodScript.MUZZLE_DX, 419.0 - PodScript.MUZZLE_HEIGHT)
		check(proj.global_position.distance_to(want) < 0.6, "(%s) it leaves the bud's mouth: %s (want %s)" % [tag, str(proj.global_position), str(want)])
		var y0: float = proj.global_position.y
		var top: float = y0
		var at_aim := Vector2(-1.0, -1.0)
		var rot_up := 0.0
		var rot_down := 0.0
		var last := Vector2.ZERO
		for i in range(160):
			await get_tree().physics_frame
			if not is_instance_valid(proj):
				break
			last = proj.global_position
			top = minf(top, last.y)
			if i == 1:
				rot_up = proj.rotation
			rot_down = proj.rotation
			if at_aim.x < 0.0 and last.x >= 700.0:
				at_aim = last
		check(top < y0 - 15.0, "(%s) it RISES first (apex %.0f px above the mouth), it does not fly level" % [tag, y0 - top])
		check(rot_up < -0.25, "(%s) its nose points up as it climbs (rotation %.2f rad)" % [tag, rot_up])
		if crouch:
			check(sp.hits.is_empty(), "a CROUCHING player is not hit: it goes over them (%d hits)" % sp.hits.size())
			check(at_aim.x > 0.0 and absf(at_aim.y - (419.0 - SpitScript.AIM_HEIGHT)) < 5.0, "...at %.0f px up as it reaches where they stood (the aim is %.0f above the floor, a crouching head is 43)" % [419.0 - at_aim.y, SpitScript.AIM_HEIGHT])
			check(rot_down > 0.2, "its nose points down as it comes in to land (rotation %.2f rad)" % rot_down)
			check(not is_instance_valid(proj), "it is gone once it has come down")
			var fl = _splat_in(f)
			check(fl != null and fl.kind == SplatScript.FLOOR, "(crouching) it splashes on the FLOOR where it lands, not nowhere")
			if fl != null:
				check(is_equal_approx(fl.global_position.y, 419.0) and fl.global_position.x > 730.0 and fl.global_position.x < 950.0, "...on the player's floor line (419), beyond them (%s)" % str(fl.global_position))
		else:
			check(sp.hits.size() == 1 and sp.hits[0] == 1, "a STANDING player is hit once, for 1 (%s)" % str(sp.hits))
			check(not is_instance_valid(proj), "the glob is gone once it has hit")
			var bd = _splat_in(sp)
			check(bd != null and bd.kind == SplatScript.BODY, "it bursts ON the person it hit (a BODY splat, carried by them)")
			if bd != null:
				var p: Vector2 = bd.global_position
				check(p.x >= 686.0 and p.x <= 714.0 and p.y >= 359.0 and p.y <= 420.0, "...inside their body (x 687-713, y 360-419): %s" % str(p))
				check(not bd._sprite.flip_h, "...drawn as it came in from the left (not mirrored)")
		f.free()
		await get_tree().process_frame
	# from the player's RIGHT it flies left: mirrored, and still a hit on a standing player
	_fresh()
	var h := _bare()
	var sp4 := StubPlayer.new()
	sp4.add_to_group("player")
	sp4.position = Vector2(700.0, 386.0)
	h.add_child(sp4)
	var z4 = _put(h, SPITTER, 900.0)
	z4.player = sp4
	await get_tree().physics_frame
	z4.set_physics_process(false)
	z4._deliver_attack(200.0)
	var p4 = _spit_of(h, sp4, z4)
	check(p4 != null and p4._sprite.flip_h and p4.global_position.x < 900.0, "(from the right) it flies LEFT, mirrored")
	await _frames(70)
	check(sp4.hits.size() == 1, "(from the right) a standing player is hit once (%d)" % sp4.hits.size())
	var bd4 = _splat_in(sp4)
	check(bd4 != null and bd4._sprite.flip_h, "(from the right) the burst is mirrored too")
	h.free()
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
	var p2 = _spit_of(g, sp2, z2)
	check(p2 != null and absf(p2.global_position.y - (419.0 - PodScript.MUZZLE_HEIGHT)) < 0.6, "a Pod a lane off still fires on the PLAYER's floor line (y %.1f)" % (p2.global_position.y if p2 != null else -1.0))
	g.free()
	await get_tree().process_frame
	# a player who is ROLLING is passed through (nothing lands on a roll); the control is the standing hit above
	_fresh()
	var r := _bare()
	var sp5 := StubPlayer.new()
	sp5.add_to_group("player")
	sp5.position = Vector2(700.0, 386.0)
	sp5.is_rolling = true
	r.add_child(sp5)
	var z5 = _put(r, SPITTER, 500.0)
	z5.player = sp5
	await get_tree().physics_frame
	z5.set_physics_process(false)
	z5._deliver_attack(200.0)
	await _frames(160)
	check(sp5.hits.is_empty(), "a ROLLING player is passed through (%d hits)" % sp5.hits.size())
	var fl5 = _splat_in(r)
	check(fl5 != null and fl5.kind == SplatScript.FLOOR and fl5.global_position.x > 730.0, "...and it comes down on the floor behind them (%s)" % (str(fl5.global_position) if fl5 != null else "nowhere"))
	r.free()
	await get_tree().process_frame


## The splat's own life: it plays its frames from the sheet's times, fades and frees itself (a plain timer in _physics_process: no coroutine waits on it).
## THE PETALS AND THE SPIT (owner 2026-12-07, from the GIF: "The petals open, and then close. There is a fraction of a second in delay before the actual attack happens meaning the glob comes out when the petals are closed"):
## a live Pod against the real, standing player in a real corridor, tick by tick. The base AI cut the Attack to Walk in the very tick the spit left (the petals shut as it came out) and every second beat was a feint (the petals
## opened, nothing came out). Now: the spit leaves with the strip on RECOVER_FRAME, an OPEN frame; the strip then plays on, never interrupted, to its shut last frame; every wind-up ends in a spit; the gap is CYCLE; and a shove
## during the rest sets it free (the rest is not a trap).
func _test_cycle() -> void:
	print("[a live Pod: the spit leaves on the open petals, the strip plays on, every opening lets a spit out]")
	_fresh()
	WorldState.god_mode = true
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for g in ["zombie", "survivor", "survivor_prey", "resident_npc"]:
		for e in get_tree().get_nodes_in_group(g):
			if is_instance_valid(e) and bf.is_ancestor_of(e):
				e.free()
	var p = bf.get_node("Player")
	p.global_position = Vector2(600.0, 386.0)
	var z = _put(bf, SPITTER, 850.0)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/monsters/monsters.json"))
	var open: Array = meta["spitter"]["open"]
	var last_strip: int = (load("res://assets/monsters/spitter_frames.tres") as SpriteFrames).get_frame_count("Attack") - 1
	var seen: Dictionary = {}
	var spits: Array = []                       # [tick, animation, frame] when a spit first exists
	var winds: Array = []                       # the ticks a wind-up began (the attack state, not resting, the strip at its frame 0)
	var after: Array = []                       # [animation, frame] of every tick from a spit until the next wind-up
	var rest_open := false
	var was_wind := false
	var broke := ""                             # the first thing that cut the strip short
	var prev_frame := -1
	for i in range(480):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		var a: AnimatedSprite2D = z.animated_sprite
		var is_wind: bool = z.state == "attack" and not z._resting
		if is_wind and not was_wind:
			winds.append(i)
			rest_open = false
		was_wind = is_wind
		for c in bf.get_children():
			if c.get_script() == SpitScript and not seen.has(c.get_instance_id()):
				seen[c.get_instance_id()] = i
				spits.append([i, String(a.animation), a.frame])
				rest_open = true
				prev_frame = -1
		if rest_open and not is_wind:
			after.append([String(a.animation), a.frame])
			if String(a.animation) != "Attack" and broke == "":
				broke = "tick %d: %s (frame %d) in the rest" % [i, a.animation, a.frame]
			if prev_frame > a.frame and broke == "":
				broke = "tick %d: the strip ran backwards / restarted (%d -> %d) in the rest" % [i, prev_frame, a.frame]
			prev_frame = a.frame
	check(spits.size() >= 3, "it spat at least three times in 8 s (%d)" % spits.size())
	var at_open := true
	for s in spits:
		at_open = at_open and s[1] == "Attack" and s[2] == PodScript.RECOVER_FRAME and s[2] >= int(open[0]) and s[2] <= int(open[1])
	check(at_open, "every spit leaves with the Attack strip on frame %d, one of the open frames %s (%s)" % [PodScript.RECOVER_FRAME, str(open), str(spits)])
	check(broke == "", "the strip is never cut after a spit: it plays on in Attack, frame after frame (%s)" % broke)
	var reached := false
	for f in after:
		reached = reached or f[1] == last_strip
	check(reached, "...to its shut last frame (%d), where the bud rests" % last_strip)
	check(winds.size() - spits.size() >= 0 and winds.size() - spits.size() <= 1, "every wind-up ends in a spit: no feints (%d wind-ups, %d spits)" % [winds.size(), spits.size()])
	var gaps_ok := spits.size() >= 2
	var worst := 0.0
	for k in range(1, spits.size()):
		var gap: float = float(int(spits[k][0]) - int(spits[k - 1][0])) / 60.0
		worst = maxf(worst, absf(gap - PodScript.CYCLE))
		gaps_ok = gaps_ok and absf(gap - PodScript.CYCLE) <= 0.06
	check(gaps_ok, "the gap between spits is the cycle, %.2f s, within 0.06 (worst %.3f off)" % [PodScript.CYCLE, worst])
	# a shove in the rest sets it free, and it carries on: the rest is not a trap
	var spits_before: int = spits.size()
	var guard := 0
	while not z._resting and guard < 300:
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		guard += 1
	check(z._resting and z.state == "attack", "(caught it resting after a spit: state %s)" % z.state)
	z.receive_push(120.0)
	await get_tree().physics_frame
	check(z.state == "hit" and not z._resting, "a shove in the rest takes it (state %s) and ends the rest" % z.state)
	var more := 0
	for i in range(260):
		await get_tree().physics_frame
		p.velocity = Vector2.ZERO
		for c in bf.get_children():
			if c.get_script() == SpitScript and not seen.has(c.get_instance_id()):
				seen[c.get_instance_id()] = 1000 + i
				more += 1
	check(more >= 1 and spits_before >= 3, "...and it winds up and spits again afterwards (%d more)" % more)
	bf.free()
	await get_tree().process_frame


func _test_splat() -> void:
	print("[the splat plays its frames, fades and goes]")
	for kind in [SplatScript.BODY, SplatScript.FLOOR]:
		var tag := "BODY" if kind == SplatScript.BODY else "FLOOR"
		var f := _bare()
		var s = SplatScript.new()
		s.setup(kind, -1.0)
		f.add_child(s)
		s.global_position = Vector2(300.0, 400.0)
		await get_tree().physics_frame
		check(s.frame_index() == 0 and s._sprite.flip_h, "(%s) it starts on frame 0, mirrored for a glob that flew left" % tag)
		check(s._sprite.region_rect.position.y == float(kind) * SplatScript.CELL.y, "(%s) it shows its own row of the sheet" % tag)
		check(s.z_index == (2 if kind == SplatScript.BODY else 0) and not s.z_as_relative, "(%s) it is drawn %s" % [tag, "over the body it hit (z 2)" if kind == SplatScript.BODY else "on the floor (z 0), like the gloop"])
		var mid_frames: int = int(float(SplatScript.AGES[kind][3]) * 60.0) + 3
		await _frames(mid_frames)
		check(s.frame_index() >= 3, "(%s) a fifth of a second on it is at frame %d or later (%d)" % [tag, 3, s.frame_index()])
		var fade_at: int = int((float(SplatScript.HOLD[kind]) + float(SplatScript.FADE[kind]) * 0.5) * 60.0)
		await _frames(fade_at - mid_frames)
		check(s._sprite.modulate.a > 0.05 and s._sprite.modulate.a < 0.95, "(%s) halfway through its fade it is part transparent (%.2f)" % [tag, s._sprite.modulate.a])
		var life_s: float = s.life()                  # (read before the wait: it frees itself in it, and a freed splat cannot be asked)
		await _frames(int(life_s * 60.0) - fade_at + 6)
		check(not is_instance_valid(s), "(%s) it has gone (%.2f s after the impact)" % [tag, life_s])
		f.free()
		await get_tree().process_frame
	var ctl = SplatScript.new()
	check(ctl.life() > 0.3, "(control) a BODY splat lives longer than a third of a second")
	ctl.free()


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
