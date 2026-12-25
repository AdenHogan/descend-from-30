extends Node

# THE ROT (round 63; scripts/rot.gd, enemy_zombie_rotten.gd, enemy_zombie_crawler_rotten.gd, rot_burst.gd, docs/ROT.md).
#   level   how far gone each floor is: 20-13, thinning to 10, nothing anywhere else; worse as you go down and run by run; a blaze burns it off
#   walls   what is laid: only the rot's own library, what was there in run 1 is there in run 3, never over a doorway or a window, under whatever stands in the corridor and under the plants; flats too
#   who     which slots its two take: 20-13, a Servant's and a Bloated's only, by run; a real corridor and real flats build them; the flat seen from the balcony holds the same ones
#   smell   it comes to a hurt player it cannot see, not to a well one; treating the wound stops it; it does not strike from the smell alone
#   call    its cry rouses the others from twice a Servant's reach
#   burst   the Bloated: dead and recorded at once, swells, then goes: hurts whoever stands over it and nobody else; what it leaves slows; killed alight it does neither
# Numbers are literals on purpose. Run: godot --headless res://tests/rot_test.tscn  [-- --only=level,walls,who,flats,smell,call,burst]

const Rot := preload("res://scripts/rot.gd")
const CG := preload("res://scripts/corridor_growth.gd")
const RG := preload("res://scripts/room_growth.gd")
const CD := preload("res://scripts/corridor_decals.gd")
const GROUND_SLOW := preload("res://scripts/ground_slow.gd")

var failures: int = 0
var _only: Array = []


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _ready() -> void:
	print("=== rot test ===")
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--only="):
			_only = str(a).trim_prefix("--only=").split(",")
	await get_tree().physics_frame
	var parts := {"level": _test_level, "walls": _test_walls, "who": _test_who, "flats": _test_flats, "smell": _test_smell, "call": _test_call, "burst": _test_burst}
	for p in parts:
		if _only.is_empty() or p in _only:
			await parts[p].call()
	WorldState.god_mode = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _new(floor_num: int, run: int) -> void:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.current_floor = floor_num
	WorldState.current_run = run
	WorldState.god_mode = false
	WorldState.player_health = 0
	while WorldState.fire_intensity(floor_num) >= 0:
		WorldState.master_seed += 1
		WorldState.cast_seed = -1


func _build(floor_num: int) -> Node:
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = floor_num
	add_child(bf)
	return bf


## An empty corridor with the player at `px`.
func _floor(floor_num: int = 16, px: float = 600.0) -> Node:
	_new(floor_num, 1)
	var bf := _build(floor_num)
	await _frames(6)
	for z in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(z) and bf.is_ancestor_of(z):
			z.queue_free()
	bf.get_node("Player").global_position = Vector2(px, 386.0)
	await _frames(2)
	return bf


func _one(bf: Node, x: float, kind: String):
	var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
	z.position = Vector2(x, 374.0 if kind.begins_with("crawler") else 370.0)
	z.spawn_key = "16:%d:388" % int(x)
	bf.add_child(z)
	await _frames(20)
	return z


func _hurt(bf: Node, stage: int) -> void:
	WorldState.player_health = stage
	bf.get_node("Player").health_state = stage


func _shut(bf: Node) -> void:
	bf.queue_free()
	await _frames(3)


func _test_level() -> void:
	print("[level: how far gone]")
	var sum := {}
	var bad: Array = []
	for s in range(12):
		_new(16, 1)
		for f in range(1, 31):
			for run in [1, 2, 3]:
				var l: float = Rot.level(f, run)
				if WorldState.fire_intensity(f) < 0:
					sum["%d/%d" % [f, run]] = float(sum.get("%d/%d" % [f, run], 0.0)) + l
					sum["n%d/%d" % [f, run]] = float(sum.get("n%d/%d" % [f, run], 0.0)) + 1.0
					if (l > 0.0) != (f >= 10 and f <= 20):
						bad.append("%d run %d: %.2f" % [f, run, l])
	check(bad.is_empty(), "floors 20 to 10 and no others %s" % str(bad.slice(0, 4)))
	var at := func(f: int, run: int) -> float: return float(sum["%d/%d" % [f, run]]) / float(sum["n%d/%d" % [f, run]])
	check(at.call(13, 1) > at.call(16, 1) + 0.08 and at.call(16, 1) > at.call(20, 1) + 0.08, "worse the further down (20: %.2f, 16: %.2f, 13: %.2f)" % [at.call(20, 1), at.call(16, 1), at.call(13, 1)])
	check(at.call(13, 1) > at.call(12, 1) and at.call(12, 1) > at.call(11, 1) and at.call(11, 1) > at.call(10, 1), "...then thinning out as the plants come in (12: %.2f, 11: %.2f, 10: %.2f)" % [at.call(12, 1), at.call(11, 1), at.call(10, 1)])
	check(at.call(16, 2) > at.call(16, 1) and at.call(16, 3) > at.call(16, 2), "...and run by run (%.2f %.2f %.2f)" % [at.call(16, 1), at.call(16, 2), at.call(16, 3)])
	check(Rot.room_level(16, "1601", 1, WorldState.FIRE_BLAZE) == 0.0 and Rot.level(16, 1) == Rot.level(16, 1), "a burnt-out flat has none left")


func _names(items: Array) -> Array:
	return items.map(func(d): return "%s@%d,%d" % [d["name"], int(d["pos"].x), int(d["pos"].y)])


func _test_walls() -> void:
	print("[walls: what is laid]")
	var missing: Array = []
	for k in CG.ROT_KINDS:
		for n in CG.ROT_KINDS[k][2]:
			if CG._tex(n) == null or not CG.rot_meta().has(n):
				missing.append(n)
	check(missing.is_empty(), "every sprite of its library exists %s" % str(missing))
	var foreign := 0
	var lost: Array = []
	var over: Array = []
	var kinds := {}
	var count := {1: 0, 3: 0}
	var green := 0
	for s in range(4):
		_new(14, 1)
		for f in [20, 17, 14, 13, 11]:
			if WorldState.fire_intensity(f) >= 0:
				continue
			var base: String = "corridor_" + str(f)
			var a: Array = CG.plan(f, 1, base, "rot")
			var c: Array = CG.plan(f, 3, base, "rot")
			count[1] += a.size()
			count[3] += c.size()
			var cn := _names(c)
			for n in _names(a):
				if not cn.has(n):
					lost.append("%d: %s" % [f, n])
			for d in c:
				kinds[d["kind"]] = true
				if not String(d["name"]).begins_with("rot_"):
					foreign += 1
				if d["kind"] in ["creeper", "bloom", "moss", "fungus", "hang"]:
					for zone in CD.DOORS:
						var x: float = d["pos"].x + float(CG._tex(d["name"]).get_width()) * 0.5
						if absf(x - float(zone)) < 26.0 and d["pos"].y + float(CG._tex(d["name"]).get_height()) > 84.0:
							over.append("%d: %s in a doorway" % [f, d["name"]])
		for d in CG.plan(9, 3, "corridor_9"):
			green += 1 if String(d["name"]).begins_with("rot_") else 0
	check(foreign == 0 and green == 0, "the rot lays only its own things and the plants only theirs (%d, %d)" % [foreign, green])
	check(lost.is_empty() and count[3] > count[1], "what was there in run 1 is there in run 3, among more (%d -> %d) %s" % [count[1], count[3], str(lost.slice(0, 3))])
	check(over.is_empty(), "nothing on a wall hangs in a doorway %s" % str(over.slice(0, 3)))
	check(kinds.size() == CG.ROT_KINDS.size(), "all %d kinds of it turn up (%d)" % [CG.ROT_KINDS.size(), kinds.size()])
	# a real corridor, a real flat
	_new(12, 3)
	var bf := _build(12)
	await _frames(4)
	var rot = bf.get_node_or_null("CorridorRot")
	var plants = bf.get_node_or_null("CorridorGrowth")
	check(rot != null and rot.get_child_count() > 0, "floor 12 on the third run has some left")
	check(rot != null and plants != null and rot.get_index() < plants.get_index(), "...under the plants")
	var decals = bf.get_node_or_null("CorridorDecals")
	var door = bf.get_node_or_null("apartment03")
	check(decals != null and door != null and bf.get_node("CorridorArt").get_index() < rot.get_index() and rot.get_index() < decals.get_index() and rot.get_index() < door.get_index(),
		"...over the painted wall, and under what hangs, stands or was left there and the doors")
	await _shut(bf)
	_new(14, 3)                                     # (a building with no fire on THIS floor: smoke and flame clear the rot off)
	var cache: Dictionary = {}
	var skies := 0
	var n := 0
	var seen := 0
	for art in ["living_room", "bedroom", "kitchen", "study"]:
		for i in range(10):
			for d in RG.plan(art, 14, "14%02d" % (1 + i), i % 3, 3, false, -1, cache, "rot"):
				n += 1
				skies += 0 if String(d["name"]).begins_with("rot_") else 1
				seen += 1 if d["kind"] == "bloom" else 0
	check(n > 40 and skies == 0 and seen > 5, "flats on floor 14 have it too, mould and all (%d pieces, %d of mould)" % [n, seen])
	var top := 0
	for i in range(10):
		top += RG.plan("bedroom", 24, "24%02d" % (1 + i), 0, 3, false, -1, cache, "rot").size()
	check(top == 0, "...and none on floor 24 (%d)" % top)


func _test_who() -> void:
	print("[who: the slots its two take]")
	for row in [["zombie_standard", "zombie_rotten", [0.25, 0.35, 0.45]], ["zombie_crawler", "zombie_crawler_rotten", [0.45, 0.55, 0.65]]]:
		var got: Array = []
		for run in [1, 2, 3]:
			_new(16, run)
			var n := 0
			for i in range(3000):
				n += 1 if EnemyVariants.dress(16, "16:%d:388" % i, row[0]) == row[1] else 0
			got.append(n / 3000.0)
		check(range(3).all(func(i): return absf(got[i] - row[2][i]) < 0.04), "%s: %s of the slots by run (%.2f %.2f %.2f)" % [row[1], str(row[2]), got[0], got[1], got[2]])
		var floors: Array = []
		for f in range(1, 31):
			for i in range(40):
				if EnemyVariants.dress(f, "%d:%d:388" % [f, i], row[0]) == row[1]:
					floors.append(f)
					break
		check(floors == [13, 14, 15, 16, 17, 18, 19, 20], "...only on floors 20 to 13 (%s)" % str(floors))
	var other := false
	for k in ["zombie_big", "zombie_flyer", "zombie_longarm", "zombie_spitter", "zombie_bulb"]:
		for i in range(80):
			other = other or EnemyVariants.dress(16, "16:%d:388" % i, k) != k
	check(not other, "no other kind's slot is taken")
	var seen := {"rotten": 0, "crawler_rotten": 0}
	for t in range(40):
		_new(15, 3)
		var bf := _build(15)
		await _frames(3)
		for k in seen:
			for z in get_tree().get_nodes_in_group(k):
				seen[k] += 1 if is_instance_valid(z) and bf.is_ancestor_of(z) else 0
		await _shut(bf)
		if seen["rotten"] > 0 and seen["crawler_rotten"] > 0:
			break
	check(seen["rotten"] > 0 and seen["crawler_rotten"] > 0, "real floors build both (%s)" % str(seen))


func _flat(apt: String, passive: bool) -> Node:
	WorldState.current_apartment_id = apt
	WorldState.zombie_positions.clear()
	WorldState.spawn_source = "door"
	var room = load("res://scenes/room.tscn").instantiate()
	room.apartment_id = apt
	room.passive = passive
	add_child(room)
	await _frames(4)
	return room


func _xs(root: Node, group: String) -> Array:
	var out: Array = []
	for z in get_tree().get_nodes_in_group(group):
		if is_instance_valid(z) and root.is_ancestor_of(z):
			out.append(int(round(z.global_position.x - root.global_position.x)))
	out.sort()
	return out


func _test_flats() -> void:
	print("[flats: behind the doors]")
	var taken := 0
	var all := 0
	var holders := 0
	var compared := 0
	var differ: Array = []
	for k in range(16):
		if k % 5 == 0:
			_new(15, 3)
		var apt := "150%d" % (1 + k % 5)
		if WorldState.get_door_state(apt) == WorldState.DoorState.BREACHED or WorldState.get_apartment_zombie_count(apt) <= 0 or not WorldState.flat_lays_ordinary_dead(apt):
			continue
		var room = await _flat(apt, false)
		var xs := _xs(room, "rotten")
		all += _xs(room, "zombie").size()
		taken += xs.size()
		holders += room.find_children("Rot", "Node2D", true, false).size()
		await _shut(room)
		if xs.size() > 0 and compared < 3:
			compared += 1
			var seen = await _flat(apt, true)
			if _xs(seen, "rotten").size() != xs.size():
				differ.append("%s: %s live, %s from the balcony" % [apt, xs, _xs(seen, "rotten")])
			await _shut(seen)
	check(all >= 10 and taken >= 2, "some of the Servants in the flats of floor 15 have gone off (%d of %d on the third run)" % [taken, all])
	check(holders >= 4, "...and so have the rooms (%d modules)" % holders)
	check(compared >= 1 and differ.is_empty(), "the flat seen from the balcony above holds the same ones (%d flats) %s" % [compared, str(differ)])


func _test_smell() -> void:
	print("[smell: it comes to blood]")
	# well: 260 px off, out of its sight -> nothing
	var bf = await _floor(16, 700.0)
	var pl = bf.get_node("Player")
	var z = await _one(bf, 440.0, "rotten")
	for stage in [0, 1, 2]:
		_hurt(bf, stage)
		z._sniff_t = 0.0
		await _frames(3)
		check(z.mind == "", "260 px off, %s: it knows nothing (%s)" % [WorldState.health_word(), z.mind])
	_hurt(bf, 3)
	z._sniff_t = 0.0
	await _frames(3)
	check(z.mind == "investigate" and absf(z.mind_x - pl.global_position.x) < 6.0 and z.state == "idle", "Wounded: it turns and comes to where you are, not yet chasing (%s to %.0f, you at %.0f, %s)" % [z.mind, z.mind_x, pl.global_position.x, z.state])
	pl.global_position.x = 760.0
	var x0: float = z.global_position.x
	await _frames(180)
	check(z.global_position.x > x0 + 40.0 and absf(z.mind_x - 760.0) < 3.0, "...and follows the scent when you move (walked %.0f px, now to %.0f)" % [z.global_position.x - x0, z.mind_x])
	check(z.chase_target() == null if z.has_method("chase_target") else z.state != "chase", "...still not seeing you")
	_hurt(bf, 1)
	z._sniff_t = 0.0
	var aim: float = z.mind_x
	pl.global_position.x = 900.0
	await _frames(200)
	check(z.mind_x == aim, "the wound treated, it has nothing to follow (still going to %.0f)" % z.mind_x)
	await _shut(bf)
	# a Servant does not
	bf = await _floor(16, 700.0)
	_hurt(bf, 5)
	var s = await _one(bf, 440.0, "standard")
	await _frames(200)
	check(s.mind == "" and s.state == "idle", "a Servant the same distance off never notices, however hurt you are")
	await _shut(bf)
	# out of reach, on fire, dead
	bf = await _floor(16, 1000.0)
	_hurt(bf, 5)
	z = await _one(bf, 600.0, "rotten")
	z._sniff_t = 0.0
	await _frames(3)
	check(z.mind == "", "400 px off it is out of reach even of a dying player")
	await _shut(bf)


func _test_call() -> void:
	print("[call: how far its cry carries]")
	for row in [["standard", ""], ["rotten", "investigate"]]:
		var bf = await _floor(16, 420.0)
		WorldState.god_mode = true
		var z = await _one(bf, 460.0, row[0])
		z._spread_cd = 0.0
		var far = await _one(bf, 760.0, "standard")
		far.mind = ""
		EnemyMind.spotted(z, bf.get_node("Player"))
		check(far.mind == row[1], "%s: a Servant 300 px behind it %s (%s)" % [row[0], "hears nothing" if row[1] == "" else "is roused", far.mind])
		await _shut(bf)


func _test_burst() -> void:
	print("[burst: the Rot Bloated]")
	var dead_at: String = ""
	for row in [["standing over it", 30.0, false, false, 1], ["90 px off", 90.0, false, false, 0], ["rolling", 30.0, true, false, 0], ["over one killed alight", 30.0, false, true, 0]]:
		var bf = await _floor(16, 600.0)
		var pl = bf.get_node("Player")
		var z = await _one(bf, 600.0 + float(row[1]), "crawler_rotten")
		z.set_physics_process(false)
		pl.set_physics_process(false)
		pl.global_position = Vector2(z.global_position.x - float(row[1]), 386.0)      # (the two bodies have shouldered each other apart: the distances are the test)
		z.state = "idle"
		z.on_fire = row[3]
		z.current_hp = 1
		z.receive_damage(9, "bludgeon")
		dead_at = str(z.spawn_key)
		check(z.is_dead and WorldState.killed_zombies.has(dead_at) and str(WorldState.killed_zombies[dead_at].get("type", "")) == "crawler_rotten", "%s: dead and recorded as itself at once" % row[0])
		await _frames(3)
		var bursts := get_tree().get_nodes_in_group("rot_burst").filter(func(b): return is_instance_valid(b) and bf.is_ancestor_of(b))
		if row[3]:
			await _frames(70)
			check(bursts.is_empty() and WorldState.player_health == 0, "killed alight it only dies: no burst, no harm")
			await _shut(bf)
			continue
		check(bursts.size() == 1 and get_tree().get_nodes_in_group("crawler_half").filter(func(h): return bf.is_ancestor_of(h)).is_empty(), "...it swells, and no halves come out of it")
		var b = bursts[0]
		await _frames(30)
		check(not b.burst and WorldState.player_health == 0 and z.animated_sprite.scale.y > b._scale0.y * 1.1, "...bigger half a second later, and nothing has hurt anybody yet")
		pl.is_rolling = row[2]
		await _frames(20)
		check(b.burst and WorldState.player_health == int(row[4]), "...gone at 0.75 s: %s takes %d (%d; %s, x %.0f from it)" % [row[0], row[4], WorldState.player_health, "burst" if b.burst else "not yet", pl.global_position.x - b.global_position.x])
		check(z.animated_sprite.scale == b._scale0, "...and its skin is its own size again")
		pl.is_rolling = false
		if row[1] == 30.0 and not row[2]:
			check(b.covers(z.global_position.x, 419.0) and not b.covers(z.global_position.x + 60.0, 419.0), "what it leaves lies under it, 46 px each way")
			check(absf(b.global_position.y - 419.0) < 1.5, "...on the floor's own line (%.1f)" % b.global_position.y)
			check(is_equal_approx(GROUND_SLOW.mult(), 0.5), "...and slows whoever stands in it")
			b._age = 14.9
			await _frames(12)
			check(not is_instance_valid(b), "...and is gone after fifteen seconds")
		await _shut(bf)
