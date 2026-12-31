extends Node

# Headless test for THE BULB (round 51e; owner 2026-12-06 "Wire it all yeah"): the big rooted plant - 189 x 124 px of ivory husk and a bud that floods plum and splits open, which cannot be passed or pushed, has
# to be KILLED, bursts four heavy mucus globs up and out on the cans' own gravity, and leaves a sticky heap of gloop where each comes down.
# scripts/enemy_zombie_bulb.gd + mucus_glob.gd + gloop.gd + ground_slow.gd (+ enemy_plant.gd); tools/art/creatures.py (the 'bulb' kind); docs/ENEMY_MOVEMENT.md "The spitter - the plant".
# Every check can fail: the numbers are read off the REAL strips, SpriteFrames and monsters.json (so the drawing and the throw cannot drift apart), the burst is thrown for real and the real globs fly at a
# stand-in (or the real) player, the wall is walked into by the real player, and each guard has a control (a Servant in the same place) that shows the harness would see the opposite.
#   godot --headless res://tests/bulb_test.tscn

const BULB := "res://scenes/enemy_zombie_bulb.tscn"
const STANDARD := "res://scenes/enemy_zombie_standard.tscn"
const BulbScript := preload("res://scripts/enemy_zombie_bulb.gd")
const PlantScript := preload("res://scripts/enemy_plant.gd")
const GlobScript := preload("res://scripts/mucus_glob.gd")
const GloopScript := preload("res://scripts/gloop.gd")
const GroundSlow := preload("res://scripts/ground_slow.gd")
const CanScript := preload("res://scripts/thrown_can.gd")

## Where the four globs come down, in px from the body's centre (+ right): the numbers docs/ENEMY_MOVEMENT.md gives the owner. The fan in the script has to land here, within TOL.
const DOC_LANDINGS := [-176.0, -115.0, 115.0, 176.0]
const TOL := 3.0

var failures: int = 0


## A stand-in for the player that records what hit it.
class StubPlayer extends Node2D:
	var hits: Array = []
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
	print("=== Bulb test ===")
	_test_numbers_against_the_art()
	await _test_fan_landings()
	await _test_glob_hits()
	await _test_gloop()
	await _test_burst_timeline()
	await _test_wall()
	await _test_health_fire_and_guns()
	await _test_death()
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


## A real corridor with nothing in it but the real player (god mode: nothing here is about their health).
func _corridor() -> Node:
	_fresh()
	WorldState.god_mode = true
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for g in ["zombie", "survivor", "survivor_prey", "resident_npc"]:
		for e in get_tree().get_nodes_in_group(g):
			if is_instance_valid(e) and bf.is_ancestor_of(e):
				e.free()
	await get_tree().physics_frame
	return bf


## Lowest opaque row of a frame of a strip and the opaque pixels' count.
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


## The x (from the body's centre) glob `i` of the fan comes down at, worked out from the script's own numbers with no walls.
func _landing(i: int) -> float:
	var v: Vector2 = BulbScript.FAN[i]
	return BulbScript.MUZZLE_DX + v.x * GlobScript.flight_time(v.y, BulbScript.MUZZLE_HEIGHT)


func _test_numbers_against_the_art() -> void:
	print("[the numbers against the drawn strips]")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/monsters/monsters.json"))
	var m: Dictionary = meta.get("bulb", {})
	check(not m.is_empty() and m.has("muzzle") and m.has("fan") and m.has("glob") and m.has("gloop"), "monsters.json carries the Bulb's muzzle, fan, glob and gloop")
	var muzzle: Array = m.get("muzzle", [0.0, 0.0])
	check(absf(float(muzzle[0]) - BulbScript.MUZZLE_DX) < 0.06 and absf(float(muzzle[1]) - BulbScript.MUZZLE_HEIGHT) < 0.06,
		"the script's muzzle (%.1f forward, %.1f up) is the drawn one (%.1f, %.1f)" % [BulbScript.MUZZLE_DX, BulbScript.MUZZLE_HEIGHT, float(muzzle[0]), float(muzzle[1])])
	var fan: Array = m.get("fan", [])
	var same_fan: bool = fan.size() == BulbScript.FAN.size() and fan.size() == 4
	for i in range(mini(fan.size(), BulbScript.FAN.size())):
		same_fan = same_fan and absf(float(fan[i][0]) - BulbScript.FAN[i].x) < 0.01 and absf(float(fan[i][1]) - BulbScript.FAN[i].y) < 0.01
	check(same_fan, "the script's four-glob fan is the one the picture draws (monsters.json)")
	check(is_equal_approx(float(m.get("scale", 0.0)), 1.6), "it is drawn at 1.6 (the scale of the Pod's plant, the same drawing)")
	# the glob and the gloop: the sheets' numbers the scripts read their art by
	var gm: Dictionary = m.get("glob", {})
	var gt: Texture2D = load("res://assets/monsters/bulb/Glob.png")
	check(int(gm.get("frames", 0)) == GlobScript.FRAMES and int(gm.get("rows", 0)) == GlobScript.ROWS and is_equal_approx(float(gm.get("fps", 0.0)), GlobScript.FPS),
		"the glob's frames / rows / fps are the sheet's (%d x %d at %.0f)" % [GlobScript.FRAMES, GlobScript.ROWS, GlobScript.FPS])
	check(gt.get_width() == GlobScript.FRAMES * int(gm["cell"][0]) and gt.get_height() == GlobScript.ROWS * int(gm["cell"][1]), "Glob.png is %d frames by %d rows of %dx%d" % [GlobScript.FRAMES, GlobScript.ROWS, int(gm["cell"][0]), int(gm["cell"][1])])
	var radii_ok: bool = gm.get("radius", []).size() == GlobScript.RADIUS.size()
	for i in range(mini(gm.get("radius", []).size(), GlobScript.RADIUS.size())):
		radii_ok = radii_ok and absf(float(gm["radius"][i]) - float(GlobScript.RADIUS[i])) < 0.01
	check(radii_ok and absf(float(gm["centre"][0]) - GlobScript.CENTRE.x) < 0.01 and absf(float(gm["centre"][1]) - GlobScript.CENTRE.y) < 0.01, "the clot's centre and radii are the drawn ones")
	var lm: Dictionary = m.get("gloop", {})
	var lt: Texture2D = load("res://assets/monsters/bulb/Gloop.png")
	check(lt.get_width() == GloopScript.AGES.size() * int(lm["cell"][0]) and lt.get_height() == GloopScript.ROWS * int(lm["cell"][1]), "Gloop.png is %d ages by %d rows of %dx%d" % [GloopScript.AGES.size(), GloopScript.ROWS, int(lm["cell"][0]), int(lm["cell"][1])])
	var ages_ok: bool = lm.get("ages", []).size() == GloopScript.AGES.size()
	var halves_ok: bool = lm.get("half_width", []).size() == GloopScript.HALF_WIDTH.size()
	for i in range(mini(lm.get("ages", []).size(), GloopScript.AGES.size())):
		ages_ok = ages_ok and absf(float(lm["ages"][i]) - float(GloopScript.AGES[i])) < 0.001
	for i in range(mini(lm.get("half_width", []).size(), GloopScript.HALF_WIDTH.size())):
		halves_ok = halves_ok and absf(float(lm["half_width"][i]) - float(GloopScript.HALF_WIDTH[i])) < 0.01
	check(ages_ok and halves_ok and absf(float(lm["floor"][0]) - GloopScript.FLOOR_AT.x) < 0.01 and absf(float(lm["floor"][1]) - GloopScript.FLOOR_AT.y) < 0.01,
		"the heap's ages, half-widths and floor line are the drawn ones (what slows is what is drawn)")
	# the thrown can's gravity, not a made-up one
	var can_g: float = float(CanScript.GRAVITY_SCALE) * float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	check(absf(GlobScript.GRAVITY - can_g) < 0.5, "the glob falls on the cans' and bottles' gravity (%.1f px/s^2; thrown_can.gd makes it %.1f)" % [GlobScript.GRAVITY, can_g])
	# the Attack strip: frame 4 (the release) ends as the timer bursts, frames 5-9 are the recovery
	var sf: SpriteFrames = load("res://assets/monsters/bulb_frames.tres")
	var speed: float = sf.get_animation_speed("Attack")
	var t_wind := 0.0
	var t_rest := 0.0
	for i in range(sf.get_frame_count("Attack")):
		if i < 5:
			t_wind += sf.get_frame_duration("Attack", i) / speed
		else:
			t_rest += sf.get_frame_duration("Attack", i) / speed
	check(sf.get_frame_count("Attack") == 10 and absf(t_wind - BulbScript.BURST_WIND) < 0.01, "the Attack's frame 4 ENDS as the timer bursts the globs: %.3f s against BURST_WIND %.2f" % [t_wind, BulbScript.BURST_WIND])
	check(absf(t_rest - BulbScript.BURST_RECOVER) < 0.01, "...and frames 5-9 (the flower closing) take BURST_RECOVER: %.3f s against %.2f" % [t_rest, BulbScript.BURST_RECOVER])
	check(not sf.get_animation_loop("Attack") and sf.get_animation_loop("Idle") and sf.get_animation_loop("Walk"), "Attack plays once; Idle and Walk (asleep, alert) loop")
	check(sf.get_frame_count("Death") == 12 and not sf.get_animation_loop("Death") and sf.get_frame_count("Dead_Dead") == 1, "its Death is 12 frames that play once; Dead_Dead is one")
	# the sprite: about 189 x 124 at rest on a 230 x 128 cell, feet on its last row, nothing touching the cell's edge
	var idle: Image = (load("res://assets/monsters/bulb/Idle.png") as Texture2D).get_image()
	var cw: int = int(m.get("cell", [230, 128])[0])
	var d0 := _drawn(idle, cw, 0)
	check(int(d0["w"]) >= 170 and int(d0["w"]) <= 205 and int(d0["h"]) >= 100 and int(d0["h"]) <= 118, "its idle (the shut bud) is about 189 x 109 px (%d x %d)" % [int(d0["w"]), int(d0["h"])])
	var tallest := 0
	var widest := 0
	for name in ["Idle", "Walk", "Attack", "Hit"]:
		var img2: Image = (load("res://assets/monsters/bulb/%s.png" % name) as Texture2D).get_image()
		for fr in range(img2.get_width() / cw):
			var d2 := _drawn(img2, cw, fr)
			tallest = maxi(tallest, int(d2["h"]))
			widest = maxi(widest, int(d2["w"]))
	check(tallest >= 118 and tallest <= 127 and widest <= cw - 12, "...and the open flower is the tallest it gets: %d px (the cell is %d x %d), widest %d" % [tallest, cw, idle.get_height(), widest])
	check(int(d0["bottom"]) == idle.get_height() - 1 and int(m.get("feet_row", -1)) == idle.get_height() - 1, "its feet are on the cell's bottom row")
	var touching := 0
	for name in ["Idle", "Walk", "Attack", "Hit", "Death", "Dead_Dead"]:
		var img: Image = (load("res://assets/monsters/bulb/%s.png" % name) as Texture2D).get_image()
		for fr in range(img.get_width() / cw):
			var d := _drawn(img, cw, fr)
			if int(d["left"]) == 0 or int(d["right"]) == cw - 1 or int(d["top"]) == 0:
				touching += 1
	check(touching == 0, "no frame of any strip touches the cell's edge (%d frames do: a clipped drawing)" % touching)
	# the husk it lies down as: low and dry
	var dead: Image = (load("res://assets/monsters/bulb/Dead_Dead.png") as Texture2D).get_image()
	var dd := _drawn(dead, cw, 0)
	check(int(dd["h"]) < int(d0["h"]) * 0.6, "what lies on the floor is a low dry husk (%d px tall against %d standing)" % [int(dd["h"]), int(d0["h"])])
	# the body: a wall - a capsule on the body, bottom 45 px below the origin like every rig
	var z = load(BULB).instantiate()
	add_child(z)
	var cs: CollisionShape2D = z.get_node("CollisionShape2D")
	var shape: CapsuleShape2D = cs.shape
	check(is_equal_approx(cs.position.y + shape.height * 0.5, 45.0), "the capsule's bottom is 45 px below the origin like every rig (%.1f)" % (cs.position.y + shape.height * 0.5))
	check(shape.radius >= 40.0 and shape.radius * 2.0 <= float(d0["w"]), "it is a body the player cannot slip round: radius %.0f (the drawn body is %d wide)" % [shape.radius, int(d0["w"])])
	check(z.is_in_group("plant") and z.is_in_group("bulb") and z.is_in_group("zombie") and z.corpse_kind == "bulb", "it is a plant, a bulb, still a zombie for the game's groups, and its kill is recorded as its own kind")
	check(z.SPEED == 0.0 and z.DETECTION_RANGE == BulbScript.SIGHT and z.ATTACK_RANGE == BulbScript.BURST_RANGE and is_equal_approx(z.ATTACK_WIND, BulbScript.BURST_WIND), "it is rooted (speed 0) and its ranges are the burst's (sight %.0f, burst %.0f, wind %.1f s)" % [z.DETECTION_RANGE, z.ATTACK_RANGE, z.ATTACK_WIND])
	check(not z.SYNC_CADENCE, "its alert loop plays at its own rate (it never walks)")
	z.free()
	# the fan: where it comes down is what the owner was shown
	for i in range(4):
		check(absf(_landing(i) - DOC_LANDINGS[i]) <= TOL, "glob %d comes down %+.1f px from the body's centre (the docs say %+.0f)" % [i, _landing(i), DOC_LANDINGS[i]])
	var apex_ok := true
	for v in BulbScript.FAN:
		apex_ok = apex_ok and BulbScript.MUZZLE_HEIGHT + v.y * v.y / (2.0 * GlobScript.GRAVITY) <= 150.0
	check(apex_ok, "no glob climbs past 150 px (the corridor's headroom is 176): it stays in the picture")
	check(absf(_landing(1)) >= 100.0 and absf(_landing(2)) >= 100.0 and _landing(0) <= -150.0 and _landing(3) >= 150.0,
		"every heap lies well clear of the body's contact zone: the nearest is %.0f px from its centre, the body's edge and the player's is %.0f" % [minf(absf(_landing(1)), absf(_landing(2))), 46.0 + 13.0])
	check(BulbScript.BURST_RANGE >= _landing(3) + 13.0 + float(GlobScript.RADIUS[3]) * GlobScript.REACH - 4.0, "it winds up only for a player inside the ring the globs can reach (burst range %.0f, the outer hit zone ends ~%.0f)" % [BulbScript.BURST_RANGE, _landing(3) + 13.0 + float(GlobScript.RADIUS[3]) * GlobScript.REACH])


## Throw the fan from a Bulb at `bx` over a stand-in player at `px` and let it all come down. {hits, heaps (x, sorted), globs (thrown), damage (of the first glob), left (globs still flying)}.
func _throw(bx: float, px: float, rolling: bool = false, alight: bool = false) -> Dictionary:
	_fresh()
	var f := _bare()
	var sp := StubPlayer.new()
	sp.add_to_group("player")
	sp.position = Vector2(px, 386.0)                         # the corridor's player origin: feet at 419
	sp.is_rolling = rolling
	f.add_child(sp)
	var z = _put(f, BULB, bx)
	z.set_physics_process(false)                              # thrown by hand
	await get_tree().physics_frame
	if alight:
		z.on_fire = true
	var globs: Array = z.burst()
	var dmg: int = int(globs[0].damage) if globs.size() > 0 else -1
	await _frames(75)                                         # the longest flight is 0.71 s
	var xs: Array = []
	for g in get_tree().get_nodes_in_group("gloop"):
		if is_instance_valid(g) and f.is_ancestor_of(g):
			xs.append(g.global_position.x)
	xs.sort()
	var left := 0
	for g in get_tree().get_nodes_in_group("mucus_glob"):
		if is_instance_valid(g) and f.is_ancestor_of(g):
			left += 1
	var out := {"hits": sp.hits.duplicate(), "heaps": xs, "globs": globs.size(), "damage": dmg, "left": left}
	f.free()
	await get_tree().process_frame
	return out


func _test_fan_landings() -> void:
	print("[the burst: four globs, the fan the picture shows, a heap of gloop where each lands]")
	var r := await _throw(700.0, 1100.0)                      # the stand-in is 400 px off: nothing is under the fan
	check(int(r["globs"]) == 4 and int(r["left"]) == 0, "four globs are thrown and all have come down (%d thrown, %d still flying)" % [int(r["globs"]), int(r["left"])])
	check(r["heaps"].size() == 4, "each leaves a heap: %d on the floor" % r["heaps"].size())
	if r["heaps"].size() == 4:
		var want: Array = []
		for i in range(4):
			want.append(700.0 + _landing(i))
		want.sort()
		for i in range(4):
			check(absf(float(r["heaps"][i]) - float(want[i])) <= 5.0, "heap %d lies at x %.1f (the throw works out %.1f; a frame's travel is up to 4.4 px)" % [i, float(r["heaps"][i]), float(want[i])])
		check(absf(float(r["heaps"][0]) - (700.0 + DOC_LANDINGS[0])) <= 6.0 and absf(float(r["heaps"][3]) - (700.0 + DOC_LANDINGS[3])) <= 6.0, "...and the outer two are where the docs put them: %.0f left, %.0f right of the body" % [DOC_LANDINGS[0], DOC_LANDINGS[3]])
	check(r["hits"].is_empty(), "nobody 400 px away is hit (%d hits)" % r["hits"].size())
	# against a wall the globs come down BESIDE it, not inside it
	var w := await _throw(200.0, 1100.0)
	var inside := 0
	for x in w["heaps"]:
		if float(x) < BulbScript.WALL_LEFT - 0.5 or float(x) > BulbScript.WALL_RIGHT + 0.5:
			inside += 1
	check(w["heaps"].size() == 4 and inside == 0, "a Bulb 200 px from the left wall: all four heaps are within the corridor (none left of %.0f: %d are)" % [BulbScript.WALL_LEFT, inside])
	check(w["heaps"].size() == 4 and absf(float(w["heaps"][0]) - BulbScript.WALL_LEFT) <= 0.5, "...the one the wall stopped lies against it (x %.1f)" % (float(w["heaps"][0]) if w["heaps"].size() > 0 else -1.0))
	# fire: a burning Bulb's globs hit twice as hard
	var cold := await _throw(700.0, 1100.0)
	var hot := await _throw(700.0, 1100.0, false, true)
	check(int(cold["damage"]) == BulbScript.GLOB_DAMAGE and int(hot["damage"]) == BulbScript.GLOB_DAMAGE * 2, "a glob does %d; alight, %d (like every blow of a burning body)" % [int(cold["damage"]), int(hot["damage"])])


func _test_glob_hits() -> void:
	print("[a glob hurts who it comes down on, once - nobody it merely lands near, nobody pressed against the body]")
	# a glob is hit-tested over the whole of its fall, so a player is under SOME glob across a band round each landing; the single-glob spots of the ring (each hit by exactly one glob):
	# 170 left and 90 left of the centre (the outer-left / inner-left), 95 and 170 right (inner-right / outer-right)
	for off in [-170.0, -90.0, 95.0, 170.0]:
		var r := await _throw(700.0, 700.0 + off)
		check(r["hits"].size() == 1 and int(r["hits"][0]) == BulbScript.GLOB_DAMAGE, "a player %+.0f px from its centre is hit once for %d (%s)" % [off, BulbScript.GLOB_DAMAGE, str(r["hits"])])
		check(r["heaps"].size() == 4, "...it bursts on them and its heap still lies there (%d heaps)" % r["heaps"].size())
	var near := await _throw(700.0, 700.0 + _landing(3) + 40.0)
	check(near["hits"].is_empty(), "a player 40 px past the outermost landing is not hit (%d hits): only the heap is near" % near["hits"].size())
	# the pocket against the body: from the contact line (46 + 13 = 59 px) out past the player's strike reach (66), on both sides - and the ring begins just beyond it
	for off in [59.0, 62.0, 66.0, 70.0]:
		var r := await _throw(700.0, 700.0 + off)
		var l := await _throw(700.0, 700.0 - off)
		check(r["hits"].is_empty() and l["hits"].is_empty(), "a player %.0f px from its centre (on either side) is never hit: the globs go over (%d + %d hits)" % [off, r["hits"].size(), l["hits"].size()])
	var r80 := await _throw(700.0, 780.0)
	var l80 := await _throw(700.0, 620.0)
	check(r80["hits"].size() >= 1 and l80["hits"].size() >= 1, "(control) 80 px out, on either side, is already in the ring and is hit (%d + %d hits)" % [r80["hits"].size(), l80["hits"].size()])
	var rolled := await _throw(700.0, 795.0, true)
	check(rolled["hits"].is_empty() and rolled["heaps"].size() == 4, "a player rolling through the ring is passed through (%d hits)" % rolled["hits"].size())
	var burning := await _throw(700.0, 795.0, false, true)
	check(burning["hits"].size() == 1 and int(burning["hits"][0]) == BulbScript.GLOB_DAMAGE * 2, "(a burning Bulb's glob hits for %s)" % str(burning["hits"]))


func _test_gloop() -> void:
	print("[the gloop: sticky, no damage, a roll is not slowed, it thins away]")
	# a patch under a stand-in's feet slows the walk; leaving it gives the walk back
	_fresh()
	var f := _bare()
	var sp := StubPlayer.new()
	sp.add_to_group("player")
	sp.position = Vector2(600.0, 386.0)
	f.add_child(sp)
	var heap = GloopScript.new()
	heap.setup(1)
	f.add_child(heap)
	heap.global_position = Vector2(600.0, 419.0)
	await _frames(3)
	check(is_equal_approx(GroundSlow.mult(), GloopScript.SLOW), "standing in a heap, the walking speed is x%.2f (%.2f)" % [GloopScript.SLOW, GroundSlow.mult()])
	check(heap.covers(600.0 + heap.half_width() + GloopScript.FEET_SLACK - 1.0, 419.0) and not heap.covers(600.0 + heap.half_width() + GloopScript.FEET_SLACK + 1.0, 419.0), "it covers the drawn half-width (%.1f) and a foot's slack, no further" % heap.half_width())
	check(not heap.covers(600.0, 419.0 + GloopScript.PLANE_TOLERANCE + 2.0) and not heap.covers(600.0, 419.0 - GloopScript.PLANE_TOLERANCE - 2.0), "a body on another line (the balcony, a flat's other lane) is not in it")
	sp.position.x = 700.0
	await _frames(GroundSlow.HOLD_FRAMES + 3)
	check(is_equal_approx(GroundSlow.mult(), 1.0), "stepping out of it gives the walk back (x%.2f)" % GroundSlow.mult())
	sp.position.x = 600.0
	sp.is_rolling = true
	await _frames(GroundSlow.HOLD_FRAMES + 3)
	check(is_equal_approx(GroundSlow.mult(), 1.0), "a roll through it is not slowed (x%.2f)" % GroundSlow.mult())
	check(sp.hits.is_empty(), "the gloop does no damage (%d hits)" % sp.hits.size())
	# it thins away and goes
	sp.is_rolling = false
	heap._age = GloopScript.LIFE + GloopScript.FADE * 0.5
	await _frames(2)
	check(is_instance_valid(heap) and heap._sprite.modulate.a < 1.0 and heap._sprite.modulate.a > 0.0, "past its life it thins (alpha %.2f)" % heap._sprite.modulate.a)
	heap._age = GloopScript.LIFE + GloopScript.FADE
	await _frames(2)
	check(not is_instance_valid(heap), "...and goes")
	f.free()
	await get_tree().process_frame
	# with the real player: the same walk is half as far through it
	var bf := await _corridor()
	var p = bf.get_node("Player")
	var dist: Array = []
	for slowed in [false, true]:
		p.global_position = Vector2(400.0, 386.0)
		p.velocity = Vector2.ZERO
		p.set_move_target(900.0)
		var heaps: Array = []
		if slowed:
			for k in range(8):                                   # a long run of heaps, wherever the walk goes
				var h2 = GloopScript.new()
				h2.setup(k % 4)
				bf.add_child(h2)
				h2.global_position = Vector2(380.0 + 40.0 * k, 419.0)
				heaps.append(h2)
		var x0: float = p.global_position.x
		await _frames(40)
		dist.append(p.global_position.x - x0)
		for h2 in heaps:
			h2.free()
		p._clear_move_target()
		await _frames(5)
	check(float(dist[0]) > 20.0, "(control) the real player walks %.1f px in 40 frames over bare floor" % float(dist[0]))
	check(float(dist[1]) > 5.0 and float(dist[1]) < float(dist[0]) * 0.68 and float(dist[1]) > float(dist[0]) * 0.35, "...and %.1f px through the gloop: about half" % float(dist[1]))
	bf.free()
	await get_tree().process_frame


func _test_burst_timeline() -> void:
	print("[asleep, alert, the wind-up, the burst, the closing flower, the cooldown - and it never moves or turns]")
	var bf := await _corridor()
	var p = bf.get_node("Player")
	p.global_position = Vector2(600.0, 386.0)
	var z = _put(bf, BULB, 1000.0)                            # 400 px away: out of its sight
	await _frames(12)
	check(p is PhysicsBody2D and z.player == p, "(the real player is the one it sees)")
	check(z.state == "idle" and z.animated_sprite.animation == "Idle", "out of sight (400 px) it sleeps: state %s, strip %s" % [z.state, z.animated_sprite.animation])
	check(get_tree().get_nodes_in_group("mucus_glob").is_empty() and z._burst_cd <= 0.0, "...and does nothing")
	z.position.x = 880.0                                      # 280 px: in sight, out of burst range
	await _frames(12)
	check(z.state == "chase" and z.animated_sprite.animation == "Walk", "in sight (280 px) it is alert: state %s, strip %s" % [z.state, z.animated_sprite.animation])
	check(get_tree().get_nodes_in_group("mucus_glob").is_empty() and z._burst_cd <= 0.0, "...but does not burst: the player is outside its %.0f px" % BulbScript.BURST_RANGE)
	var x0: float = z.global_position.x
	z.position.x = 780.0                                      # 180 px: the burst's range - the wind-up
	await get_tree().physics_frame
	var t0: int = Engine.get_physics_frames()
	await get_tree().physics_frame
	check(z.state == "attack" and z.animated_sprite.animation == "Attack", "inside its burst range (180 px) it winds up: state %s, strip %s" % [z.state, z.animated_sprite.animation])
	var released := -1
	for i in range(100):
		await get_tree().physics_frame
		if released < 0 and not get_tree().get_nodes_in_group("mucus_glob").is_empty():
			released = Engine.get_physics_frames()
			break
	var wind: float = float(released - t0) / float(Engine.physics_ticks_per_second)
	check(released > 0 and absf(wind - BulbScript.BURST_WIND) <= 0.1, "the globs leave %.2f s after the wind-up began (BURST_WIND %.1f)" % [wind, BulbScript.BURST_WIND])
	check(get_tree().get_nodes_in_group("mucus_glob").size() == 4, "...four of them (%d)" % get_tree().get_nodes_in_group("mucus_glob").size())
	await get_tree().physics_frame
	check(z.state == "recovering" and z.animated_sprite.animation == "Attack" and z.animated_sprite.frame >= 5, "then the flower closes: state %s, strip %s frame %d" % [z.state, z.animated_sprite.animation, z.animated_sprite.frame])
	check(z._burst_cd > BulbScript.BURST_COOLDOWN - 0.3 and z._burst_cd <= BulbScript.BURST_COOLDOWN, "...and it waits out its cooldown (%.2f s left of %.1f)" % [z._burst_cd, BulbScript.BURST_COOLDOWN])
	# 2.4 s later it is still waiting: no second wind-up
	var wound := false
	for i in range(int(2.4 * float(Engine.physics_ticks_per_second))):
		await get_tree().physics_frame
		wound = wound or z.state == "attack"
	check(not wound, "for the rest of the cooldown it does not wind up again, the player 180 px away")
	# and when it is over it does (to the frame the strip shows: alert, then the tell)
	var again := false
	for i in range(int(1.0 * float(Engine.physics_ticks_per_second))):
		await get_tree().physics_frame
		if z.state == "attack":
			again = true
			break
	check(again, "once the %.1f s are up it winds up again" % BulbScript.BURST_COOLDOWN)
	# it never moved, never turned, and the player on either side is faced by nobody
	check(is_equal_approx(z.global_position.x, 780.0) and z.velocity.x == 0.0, "through all of it it never moved (x %.2f, started %.0f)" % [z.global_position.x, 780.0])
	p.global_position = Vector2(900.0, 386.0)
	await _frames(5)
	check(not z.animated_sprite.flip_h, "it never turns: with the player to its left or its right it faces front (flip_h %s)" % str(z.animated_sprite.flip_h))
	p.global_position = Vector2(660.0, 386.0)
	await _frames(5)
	check(not z.animated_sprite.flip_h and x0 == 880.0, "(and again from the other side)")
	# a blow in the middle of a wind-up does not stop it
	var z2 = _put(bf, BULB, 1000.0)
	p.global_position = Vector2(880.0, 386.0)
	await _frames(4)
	z2._burst_cd = 0.0
	await _frames(4)
	check(z2.state == "attack", "(a second Bulb, 120 px off, winds up)")
	var hp_before: int = z2.current_hp
	z2.receive_damage(1, "melee")
	check(z2.current_hp == hp_before - 1 and z2.state == "attack", "a blow mid-wind-up costs it health but does not stop the burst (state %s)" % z2.state)
	var burst_came := false
	for i in range(80):
		await get_tree().physics_frame
		if z2._burst_cd > 0.0:
			burst_came = true
			break
	check(burst_came, "...and the burst comes")
	bf.free()
	await get_tree().process_frame


func _test_wall() -> void:
	print("[the wall: nothing passes it, nothing pushes it, nothing opens it - only killing it does (a Servant beside it does, as the control)]")
	var bf := await _corridor()
	var p = bf.get_node("Player")
	p.global_position = Vector2(500.0, 386.0)
	var bulb = _put(bf, BULB, 560.0)
	var servant = _put(bf, STANDARD, 440.0, 370.0)
	await _frames(3)
	bulb.set_physics_process(false)
	servant.set_physics_process(false)
	check(bulb.keeps_player_out() and not servant.has_method("keeps_player_out"), "it keeps the player out (the Servant has no such rule)")
	# every way a body is turned passable
	bulb.receive_push(200.0)
	servant.receive_push(200.0)
	check(not bulb.passable_to_player and bulb.state != "hit" and bulb.velocity.x == 0.0, "a SHOVE does nothing to it (state %s, passable %s)" % [bulb.state, str(bulb.passable_to_player)])
	check(servant.passable_to_player and servant.state == "hit", "(control) a shove sends a Servant reeling and passable")
	bulb.make_way()
	check(not bulb.passable_to_player, "a shove aimed at its neighbour (make_way) does not open it")
	bulb.receive_damage(1, "melee")
	check(not bulb.passable_to_player and not bulb.is_dead, "a wound does not open it (%d of %d left)" % [bulb.current_hp, bulb.max_hp])
	bulb._knockdown()
	check(bulb.state != "knockdown" and not bulb.passable_to_player, "it cannot be knocked down (state %s)" % bulb.state)
	var servant2 = _put(bf, STANDARD, 330.0, 370.0)
	servant2.set_physics_process(false)
	servant2._knockdown()
	check(servant2.state == "knockdown" and servant2.passable_to_player, "(control) a Servant can")
	bulb.on_fire = true
	check(not bulb.passable_to_player, "fire does not open it (a burning Servant is passable)")
	bulb.on_fire = false
	servant2.on_fire = true
	check(servant2.passable_to_player, "(control) a burning Servant is passable")
	servant2.on_fire = false
	bulb._make_passable_to_player()
	bulb._try_resolidify()
	check(not bulb.passable_to_player, "nothing that asks it to be passable can make it so")
	check(bulb.push_spent(), "a shove aimed at it is spent (push_spent): the player's next target is the better one")
	# its reach to be struck: a hand's length from the body, never from its burst range
	check(bulb.strike_reach() <= 74.0 and bulb.strike_reach() >= bulb._body_half_width() + 13.0, "the player strikes it from contact (%.0f px from its centre, inside the pocket the globs go over), not from across the corridor" % bulb.strike_reach())
	# the player's own pass-through nets leave it alone
	var servant3 = _put(bf, STANDARD, 470.0, 370.0)
	servant3.set_physics_process(false)
	check(not servant3.push_spent() and not servant3.passable_to_player, "(control) a fresh Servant's shove is not spent, and it is solid")
	p.global_position = Vector2(500.0, 386.0)
	p._phased_bodies.clear()
	p._hide_phased.clear()
	p._unjam_ref_x = p.global_position.x
	p._stuck_time = 5.0
	p._update_unjam(true)
	check(servant3 in p._phased_bodies and servant in p._phased_bodies, "(control) the anti-stuck net phases a Servant within reach (%d phased)" % p._phased_bodies.size())
	check(not (bulb in p._phased_bodies), "...but never the Bulb 60 px away")
	p._phased_bodies.clear()
	p.global_position = Vector2(520.0, 386.0)                    # the hide phase reaches 56 px: 40 from the Bulb, 50 from the Servant
	p._hide_phase()
	check(servant3 in p._hide_phased, "(control) a hiding place's phase lets a Servant 50 px away through the player")
	check(not (bulb in p._hide_phased) and not (bulb in p._phased_bodies), "...and not the Bulb 40 px away: a rooted wall is not walked through, hidden or not")
	p.remove_collision_exception_with(servant3)
	p.remove_collision_exception_with(servant)
	servant3.remove_collision_exception_with(p)
	servant.remove_collision_exception_with(p)
	p._phased_bodies.clear()
	p._hide_phased.clear()
	check(not servant3.passable_to_player, "(a Servant is solid before the roll)")
	p._roll_pass_through()
	check(servant3.passable_to_player, "(control) a roll makes a Servant in reach passable")
	check(not bulb.passable_to_player, "...and not the Bulb: a roll does not go through it")
	bf.free()
	await get_tree().process_frame
	# the real player walks into it, and into a Servant: held, and through
	var bf2 := await _corridor()
	var p2 = bf2.get_node("Player")
	var wall = _put(bf2, BULB, 700.0)
	wall.set_physics_process(false)
	var s = _put(bf2, STANDARD, 1000.0, 370.0)
	s.set_physics_process(false)
	await _frames(3)
	p2.global_position = Vector2(450.0, 386.0)
	p2.set_move_target(1150.0)
	await _frames(220)                                           # 3.7 s: the net's half a second has come and gone six times over
	check(p2.global_position.x < 700.0 - 46.0 and p2.global_position.x > 560.0, "the real player walking at it for 3.7 s is held at its body (x %.1f of 700)" % p2.global_position.x)
	check(not wall.passable_to_player and not (wall in p2._phased_bodies), "...and it was never phased through")
	p2._clear_move_target()
	p2.global_position = Vector2(900.0, 386.0)
	p2.velocity = Vector2.ZERO
	p2.set_move_target(1150.0)
	await _frames(220)
	check(p2.global_position.x > 1000.0 + 20.0, "(control) the same walk at a Servant is let through by the anti-stuck net (x %.1f past the Servant at 1000)" % p2.global_position.x)
	bf2.free()
	await get_tree().process_frame


func _test_health_fire_and_guns() -> void:
	print("[it takes a lot of killing: extra health, fire doubles, no head shot kills it]")
	for fl in [12, 6, 1]:
		_fresh()
		WorldState.current_floor = fl
		var f := _bare()
		var bulb = _put(f, BULB, 500.0)
		var servant = _put(f, STANDARD, 500.0, 374.0)           # the same place, the same floor: the same roll
		check(bulb.max_hp == servant.max_hp * BulbScript.HP_MULT + BulbScript.HP_PLUS and bulb.current_hp == bulb.max_hp, "floor %d: a Servant here has %d, the Bulb %d (x%d + %d)" % [fl, servant.max_hp, bulb.max_hp, BulbScript.HP_MULT, BulbScript.HP_PLUS])
		check(bulb.max_hp >= 12 and bulb.max_hp <= 22, "floor %d: %d is inside the 12-22 the docs give" % [fl, bulb.max_hp])
		f.free()
		await get_tree().process_frame
	_fresh()
	var g := _bare()
	var bulb2 = _put(g, BULB, 500.0)
	var servant2 = _put(g, STANDARD, 800.0, 370.0)
	await get_tree().physics_frame
	bulb2.set_physics_process(false)
	servant2.set_physics_process(false)
	bulb2.current_hp = 12
	bulb2.max_hp = 12
	servant2.current_hp = 6
	bulb2.burn_tick(1.6)
	servant2.burn_tick(1.6)
	check(servant2.current_hp == 5 and bulb2.current_hp == 10 and PlantScript.FIRE_DAMAGE == 2, "one burn tick: a Servant loses 1 (control), the Bulb 2 (%d of 12 left)" % bulb2.current_hp)
	# a head shot kills a Servant outright; the Bulb is a big body, it takes the Deep's 3 / 2
	servant2.receive_hit_from_gun("headshot")
	check(servant2.is_dead, "(control) a head shot kills a Servant outright")
	bulb2.current_hp = 12
	bulb2.receive_hit_from_gun("headshot")
	check(not bulb2.is_dead and bulb2.current_hp == 9, "a head shot takes 3 off the Bulb (%d left of 12)" % bulb2.current_hp)
	bulb2.receive_hit_from_gun("body")
	check(not bulb2.is_dead and bulb2.current_hp == 7, "a body shot takes 2 (%d left)" % bulb2.current_hp)
	# the bludgeon's knock-down never lands, however many blows
	var downs := 0
	bulb2.current_hp = 999
	for i in range(40):
		bulb2.receive_damage(1, "bludgeon")
		if bulb2.state == "knockdown":
			downs += 1
	check(downs == 0 and not bulb2.is_dead, "forty bludgeon blows never knock it down (%d times) and it lives" % downs)
	g.free()
	await get_tree().process_frame


func _test_death() -> void:
	print("[it shrivels where it stands, blocks nothing afterwards, and lies down again as its own husk]")
	var bf := await _corridor()
	var p = bf.get_node("Player")
	var z = _put(bf, BULB, 700.0)
	z.spawn_key = "bulb_test_key"
	z.set_physics_process(false)
	await _frames(3)
	check(z.get_collision_layer_value(1) and z.get_collision_mask_value(1) and z.keeps_player_out(), "(control) alive, it is on the physics layer the player collides with and keeps them out")
	z.receive_damage(999, "melee")
	await get_tree().physics_frame
	check(z.is_dead and z.state == "dead", "it dies")
	check(not z.get_collision_layer_value(1) and not z.get_collision_mask_value(1) and not z.keeps_player_out(), "the dead body blocks nothing and the player's nets no longer skip it")
	check(z.animated_sprite.animation == "Death", "it plays its Death (the shrivel)")
	var rec: Dictionary = WorldState.killed_zombies.get("bulb_test_key", {})
	check(String(rec.get("type", "")) == "bulb", "its kill is recorded as 'bulb' (%s)" % str(rec.get("type", "")))
	check(CorpseSprite.kind_of("bulb") == "bulb" and CorpseSprite.kind_of("standard") == "standard", "CorpseSprite lays 'bulb' as its own kind (and a standard as a standard)")
	var husk := CorpseSprite.make("bulb")
	check(husk.animation == "Dead_Dead" and husk.sprite_frames == z.animated_sprite.sprite_frames, "...the dry husk, from the Bulb's own frames")
	husk.free()
	# and the player walks through where it stood
	p.global_position = Vector2(450.0, 386.0)
	p.velocity = Vector2.ZERO
	p.set_move_target(1000.0)
	await _frames(200)
	check(p.global_position.x > 760.0, "the real player walks on past the place it stood (x %.1f, it stood at 700)" % p.global_position.x)
	# a shot that kills it on the way: the same
	var z2 = _put(bf, BULB, 1100.0)
	z2.set_physics_process(false)
	z2.current_hp = 3
	z2.receive_hit_from_gun("headshot")
	await get_tree().physics_frame
	check(z2.is_dead, "a gun's head shot on its last 3 health kills it")
	bf.free()
	await get_tree().process_frame
