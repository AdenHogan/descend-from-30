extends Node

# TAKING TURNS (round 60; scripts/enemy_crowd.gd, docs/ENEMY_TUNING.md). Three Servants used to wind up on one beat and put a player from healthy to Dying in 1.1 s. What must hold now, with the real bodies:
#   * a body rests after its own blow, and the arms of its Attack strip come all the way back before it takes a step;
#   * no two blows from ONE side land closer than the beat; from the two sides never on one instant, but twice as many: being surrounded is the danger;
#   * the beat quickens with depth; everybody gets a turn; nobody waits for ever; a blow that is stopped (a hit, a shove, a death) gives its place away at once;
#   * a pounce and a dive are blows like any other; a plant spits on its own cycle and nobody waits for it; the tutorial's scripted body is as it was;
#   * a shove goes to the one whose blow is on its way;
#   * a knife, a sword and a blunt weapon cost about the same breath a kill (a rare sword cost twice a hammer's).
# Run: godot --headless res://tests/enemy_turns_test.tscn   (--only=beat,alone,side,order,both,depth,word,mixed,crowds,pounce,dive,plant,stopped,gone,follow,tutorial,shove,weapons)

const CROWD := preload("res://scripts/enemy_crowd.gd")
const LINE := {"standard": 370.0, "overgrown": 370.0, "rotten": 370.0}
const FAST := 6                          # game time runs this many times faster (each step is still 1/60 s)
const FRAME := 1.0 / 60.0

var failures: int = 0
var _floor: Node2D = null
var _p: Node2D = null


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== enemy turns test ===")
	await get_tree().process_frame
	WorldState.new_game()
	WorldState.survivor_rule = false
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	Engine.physics_ticks_per_second = 60 * FAST
	Engine.max_physics_steps_per_frame = 64
	Engine.time_scale = float(FAST)
	var parts := {"beat": _test_beat, "alone": _test_alone, "side": _test_one_side, "order": _test_order, "both": _test_both_sides, "depth": _test_depth, "word": _test_word, "mixed": _test_mixed, "crowds": _test_crowds, "pounce": _test_pounce, "dive": _test_dive,
		"plant": _test_plant, "stopped": _test_stopped, "gone": _test_gone, "follow": _test_follow_through, "tutorial": _test_tutorial, "shove": _test_shove, "weapons": _test_weapons}
	for part in parts:
		if only == "" or part in only.split(","):
			await parts[part].call()
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# ------------------------------------------------------------------------------------------------------------------------------------------- the ground they stand on

func _open(floor_num: int) -> void:
	WorldState.current_floor = floor_num
	WorldState.player_health = 0                    # (kept between scenes)
	WorldState.is_dying = false
	_floor = Node2D.new()
	var body := StaticBody2D.new()
	body.position = Vector2(0, 449)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(9000, 60)
	cs.shape = r
	body.add_child(cs)
	_floor.add_child(body)
	add_child(_floor)
	_p = load("res://scenes/player.tscn").instantiate()
	_p.name = "Player"
	_p.position = Vector2(0, 386.0)
	_floor.add_child(_p)
	await get_tree().physics_frame
	_p.untouchable = true                           # the blows are counted off the bodies; nobody has to die of them


func _shut() -> void:
	_floor.free()
	_floor = null
	_p = null
	await get_tree().process_frame


func _put(kind: String, x: float) -> Node:
	var z: Node = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
	z.position = Vector2(x, float(LINE.get(kind, 374.0)))
	_floor.add_child(z)
	z.max_hp = 90
	z.current_hp = 90
	z.alert_timer = 300.0                           # it knows where the player is
	return z


## Everything that comes down on the player in `secs` of game: [[time, body, side], ...] (a blow = the frame a body's `blow_ago` goes back to nothing; the side it came from, since one of a crowd walks round: flank.gd).
func _blows(zs: Array, secs: float) -> Array:
	var out: Array = []
	var was := {}
	for z in zs:
		was[z] = z.blow_ago
	var t := 0.0
	while t < secs:
		await get_tree().physics_frame
		t += FRAME
		for z in zs:
			if not is_instance_valid(z) or z.is_dead:
				continue
			var ago: float = z.blow_ago
			if ago < float(was[z]) - 0.0001:
				out.append([t, z, signf(z.global_position.x - _p.global_position.x)])
			was[z] = ago
	return out


## The least time between two blows from the same side.
func _least_on_a_side(blows: Array) -> float:
	var least := 99.0
	for side in [-1.0, 1.0]:
		least = minf(least, _least(_gaps(blows.filter(func(x): return x[2] == side))))
	return least


## The least time between a blow and the next when they come from different sides.
func _least_across(blows: Array) -> float:
	var least := 99.0
	for i in range(1, blows.size()):
		if blows[i][2] != blows[i - 1][2]:
			least = minf(least, float(blows[i][0]) - float(blows[i - 1][0]))
	return least


func _gaps(blows: Array) -> Array:
	var out: Array = []
	for i in range(1, blows.size()):
		out.append(float(blows[i][0]) - float(blows[i - 1][0]))
	return out


func _least(a: Array) -> float:
	return 99.0 if a.is_empty() else float(a.min())


func _most(a: Array) -> float:
	return 99.0 if a.is_empty() else float(a.max())


func _crowd(n: int, side: float = 1.0, kind: String = "standard") -> Array:
	var zs: Array = []
	for i in n:
		zs.append(_put(kind, side * (70.0 + 24.0 * i)))
	return zs


# ------------------------------------------------------------------------------------------------------------------------------------------- the rules

func _test_beat() -> void:
	print("[the beat quickens with depth]")
	var falls := true
	for f in range(29, 1, -1):
		falls = falls and EnemyCrowdBeat.at(f - 1) <= EnemyCrowdBeat.at(f)
	check(is_equal_approx(EnemyCrowdBeat.at(30), 1.0) and is_equal_approx(EnemyCrowdBeat.at(25), 1.0) and is_equal_approx(EnemyCrowdBeat.at(1), 0.65) and falls,
		"one second a blow down to floor 25 (%.2f), then steadily quicker to %.2f on floor 1" % [EnemyCrowdBeat.at(25), EnemyCrowdBeat.at(1)])
	check(2.0 * (CROWD.CROSS_GAP - CROWD.BEAT_SLACK) <= EnemyCrowdBeat.at(1) - CROWD.BEAT_SLACK, "...and even there a side that keeps a full beat leaves the other a moment to strike in (2 x %.2f in %.2f)" % [CROWD.CROSS_GAP, EnemyCrowdBeat.at(1)])


class EnemyCrowdBeat:
	static func at(f: int) -> float:
		return CROWD.beat(f)


func _test_alone() -> void:
	print("[one body rests after its own blow]")
	for row in [["standard", 1.5], ["overgrown", 1.8], ["rotten", 1.7], ["big", 1.8]]:
		await _open(24)
		var z := _put(row[0], 60.0)
		var g := _gaps(await _blows([z], 12.0))
		check(g.size() >= 4 and _least(g) >= float(row[1]) - 0.05 and _most(g) <= float(row[1]) + 0.12, "%s: a blow every %.1f s, its wind-up and its rest (%.2f to %.2f over %d)" % [row[0], row[1], _least(g), _most(g), g.size() + 1])
		await _shut()


func _test_one_side() -> void:
	print("[a crowd on one side takes turns]")
	for n in [2, 3, 5]:
		await _open(24)
		var zs := _crowd(n)
		await _blows(zs, 3.0)                       # (they close in)
		var b := await _blows(zs, 14.0)
		var g := _gaps(b)
		var who := {}
		for x in b:
			who[x[1]] = int(who.get(x[1], 0)) + 1
		check(g.size() >= 9 and _least_on_a_side(b) >= 1.0 - 0.06 and _least_across(b) >= CROWD.CROSS_GAP - 0.06, "%d Servants: no two blows from one side closer than the beat of a second (least %.2f, %d blows in 14 s%s)" % [n, _least_on_a_side(b), b.size(),
			"" if _least_across(b) > 90.0 else "; one of them went round: %.2f s across" % _least_across(b)])
		check(_most(g) <= 1.0 + 0.7, "...and the blows keep coming: the longest pause is %.2f s" % _most(g))
		var strikers := mini(n, 4)                  # (ranks 0-3 reach from where they stand; anybody further back has no place yet)
		check(who.size() >= strikers, "...from %d of them, not always the same one (%s)" % [who.size(), str(who.values())])
		await _shut()


func _test_order() -> void:
	print("[who goes first, and ALL of a blow keeps clear]")
	await _open(24)
	var a := _put("standard", 40.0)
	var b := _put("standard", 60.0)
	var c := _put("longarm", 90.0)
	for z in [a, b, c]:
		z.set_physics_process(false)
		z.player = _p
		z.state = "chase"
	a.blow_ago = 3.0
	b.blow_ago = 5.0
	a.waited_frame = Engine.get_physics_frames()
	b.waited_frame = a.waited_frame
	check(CROWD.my_turn(b, _p) and not CROWD.my_turn(a, _p), "two who wait: the one who struck longer ago goes, though the other stands nearer")
	b.waited_frame = -999
	check(CROWD.my_turn(a, _p), "...and nobody waits for one that is only on its way")
	b.waited_frame = a.waited_frame
	b.BLOW_REST = 6.0                               # (a kind that rests longer: it struck longer ago and is not ready yet)
	check(CROWD.my_turn(a, _p) and not CROWD.my_turn(b, _p), "...nor for one that is resting after its own blow")
	b.BLOW_REST = 0.7
	# (the Chimera's lashes land 0.77 and 1.09 s in: a dive due 1.9 s from now is clear of the first and not of the second)
	a.waited_frame = -999
	b.waited_frame = -999
	b.blow_ago = 9.0
	b.state = "attack"
	b.state_timer = 1.9
	check(not CROWD.my_turn(c, _p), "a Chimera does not begin when its SECOND lash would fall on another's blow")
	b.state_timer = 2.2
	check(CROWD.my_turn(c, _p), "...and does when both are clear")
	b.state_timer = 0.77 + 0.5
	c.global_position.x = _p.global_position.x - 90.0
	check(not CROWD.my_turn(c, _p), "...from the other side too, by the smaller gap (0.18 s from the second)")
	b.state_timer = 1.5
	check(CROWD.my_turn(c, _p), "...which 0.41 s is")
	await _shut()


func _test_both_sides() -> void:
	print("[from both sides: twice as many, never two on one instant]")
	await _open(24)
	var left := _crowd(2, -1.0)
	var right := _crowd(2, 1.0)
	await _blows(left + right, 3.0)
	var b := await _blows(left + right, 14.0)
	var cross := _least_across(b)
	check(_least_on_a_side(b) >= 0.94, "each side keeps its own beat (least %.2f s between two from one side)" % _least_on_a_side(b))
	check(cross >= CROWD.CROSS_GAP - 0.06 and cross < 99.0, "a blow from the left and one from the right never land together (least %.2f s apart)" % cross)
	check(b.size() >= 20, "...and there are about twice as many as from one side (%d in 14 s)" % b.size())
	await _shut()
	# at the quickest beat neither side may crowd the other out of its moments
	await _open(1)
	left = _crowd(2, -1.0)
	right = _crowd(2, 1.0)
	await _blows(left + right, 3.0)
	b = await _blows(left + right, 14.0)
	var from_left := b.filter(func(x): return x[2] < 0.0).size()
	var from_right := b.size() - from_left
	check(mini(from_left, from_right) >= 12 and mini(from_left, from_right) * 2 >= maxi(from_left, from_right), "floor 1: both sides get their blows in (%d from the left, %d from the right in 14 s)" % [from_left, from_right])
	await _shut()


func _test_depth() -> void:
	print("[deeper down they press harder]")
	await _open(2)
	var zs := _crowd(3)
	await _blows(zs, 3.0)
	var b := await _blows(zs, 12.0)
	var beat := EnemyCrowdBeat.at(2)
	check(b.size() >= 16 and _least_on_a_side(b) >= beat - 0.06, "floor 2: three Servants, %.2f s between two blows from a side at the closest (the beat there is %.2f), %d blows in 12 s" % [_least_on_a_side(b), beat, b.size()])
	await _shut()


func _test_mixed() -> void:
	print("[different kinds keep one beat]")
	await _open(24)
	var zs := [_put("big", 80.0), _put("standard", 60.0), _put("standard", 110.0), _put("crawler", 130.0)]
	await _blows(zs, 3.0)
	var b := await _blows(zs, 16.0)
	var kinds := {}
	for x in b:
		kinds[x[1].scene_file_path.get_file()] = true
	check(_least_on_a_side(b) >= 0.94 and b.size() >= 12, "the Deep, two Servants and a Bloated: no two blows from a side closer than a second (least %.2f, %d blows in 16 s)" % [_least_on_a_side(b), b.size()])
	check(kinds.size() >= 2, "...and more than one kind of them strikes (%s)" % str(kinds.keys()))
	await _shut()
	# the Chimera's attack is TWO blows: both of them keep clear of everybody else's
	await _open(24)
	var chimera := _put("longarm", 90.0)
	zs = [chimera, _put("standard", 60.0), _put("standard", 110.0)]
	var landed: Array = []                           # [time, whose, side]: the Chimera's red lash is seen in `_red_landed` going up, its white one and the others' in `blow_ago` going back
	var was := {}
	var red := false
	var t := 0.0
	while t < 18.0:
		await get_tree().physics_frame
		t += FRAME
		for z in zs:
			var side := signf(z.global_position.x - _p.global_position.x)
			if z.blow_ago < float(was.get(z, 0.0)) - 0.0001:
				landed.append([t, z, side])
			was[z] = z.blow_ago
		if chimera._red_landed and not red:
			landed.append([t, chimera, signf(chimera.global_position.x - _p.global_position.x)])
		red = chimera._red_landed
	var lashes := 0
	var close := 99.0
	for i in landed.size():
		lashes += 1 if landed[i][1] == chimera else 0
		if i > 0 and landed[i][1] != landed[i - 1][1]:
			close = minf(close, (float(landed[i][0]) - float(landed[i - 1][0])) + (0.0 if landed[i][2] == landed[i - 1][2] else 0.7))          # (from the two sides the gap is the smaller one)
	check(lashes >= 6 and landed.size() - lashes >= 4 and close >= 0.94, "a Chimera and two Servants: neither lash comes down with another's blow (least %.2f s, %d lashes, %d other blows in 18 s)" % [close, lashes, landed.size() - lashes])
	await _shut()


## The others wait by what a body SAYS of its own blow, so what it says has to be what happens: every kind, every way it has of striking.
func _test_word() -> void:
	print("[a body's word]")
	for row in [["standard", 45.0], ["overgrown", 45.0], ["rotten", 45.0], ["crawler_rotten", 45.0], ["crawler_rotten", 130.0], ["big", 60.0], ["longarm", 80.0], ["crawler", 45.0], ["crawler", 130.0], ["crawler", 170.0], ["crawler_half", 40.0], ["crawler_half", 130.0], ["flyer", 50.0], ["flyer", 130.0], ["flyer", 170.0]]:
		await _open(24)
		var z := _put(row[0], row[1])
		var began := -1.0
		var said := 0.0
		var came := -1.0
		var how := ""
		var was: float = z.blow_ago
		var t := 0.0
		while t < 10.0 and came < 0.0:
			await get_tree().physics_frame
			t += FRAME
			var due: Array = z.blows_due()
			if began < 0.0 and not due.is_empty():
				began = t
				said = due[0]
				how = "a dive" if str(z.get("dive")) == "scream" else ("a pounce" if str(z.get("pounce")) == "wind" else "a blow")
			if began >= 0.0 and (z.blow_ago < was - 0.0001 or z.get("_red_landed") == true):
				came = t - began
			was = z.blow_ago
		check(came >= 0.0 and absf(came - said) <= 0.035, "%s from %.0f px: %s it says will land in %.2f s lands in %.2f" % [row[0], row[1], how, said, came])
		await _shut()


## Every kind with every other, at any distance, on any floor, from one side or both. (Written after a playthrough's last seconds showed two blows half a second apart: the checks above had each kind in ONE arrangement, and
## what a body SAYS of its blow - `blows_due` - was wrong for a Seam from close by and 0.06 s out for a Bloated's pounce. 208 such crowds were run then, about 4,150 blows, none too close; these are a dozen of them.)
func _test_crowds() -> void:
	print("[any crowd, any floor]")
	var rng := RandomNumberGenerator.new()
	rng.seed = 60
	var kinds := ["standard", "big", "crawler", "crawler_half", "flyer", "longarm", "overgrown", "rotten", "crawler_rotten"]
	var total := 0
	var close: Array = []
	var idle: Array = []
	var seen := {}
	for i in 12:
		var f := rng.randi_range(2, 29)
		await _open(f)
		var zs: Array = []
		var who := "floor %d:" % f
		for k in rng.randi_range(2, 5):
			var kind: String = kinds[rng.randi() % kinds.size()]
			var x := rng.randf_range(35.0, 200.0) * (1.0 if rng.randf() < 0.6 else -1.0)
			seen[kind] = true
			zs.append(_put(kind, x))
			who += " %s %.0f" % [kind, x]
		var b := await _blows(zs, 12.0)
		total += b.size()
		if _least_on_a_side(b) < CROWD.beat(f) - 0.06 or _least_across(b) < CROWD.CROSS_GAP - 0.06:
			close.append("%s: %.2f s on a side (the beat is %.2f), %.2f s across" % [who, _least_on_a_side(b), CROWD.beat(f), _least_across(b)])
		if b.size() < 6:
			idle.append("%s: %d blows in 12 s" % [who, b.size()])
		await _shut()
	check(close.is_empty() and seen.size() == kinds.size(), "a dozen crowds of any kinds at any distance keep the beat (%d blows, all %d kinds)%s" % [total, seen.size(), "" if close.is_empty() else " - too close: " + str(close)])
	check(idle.is_empty(), "...and none of them stands and looks (%d blows in 144 s)%s" % [total, "" if idle.is_empty() else " - idle: " + str(idle)])


func _test_pounce() -> void:
	print("[a pack springs one at a time]")
	await _open(24)
	var zs := []
	for i in 4:
		zs.append(_put("crawler_half", 95.0 + 14.0 * i))
	var most := 0
	var b: Array = []
	var was := {}
	var t := 0.0
	while t < 12.0:
		await get_tree().physics_frame
		t += FRAME
		var up := 0
		for z in zs:
			if not is_instance_valid(z) or z.is_dead:
				continue
			up += 1 if z.pounce != "" else 0
			if z.blow_ago < float(was.get(z, 99.0)) - 0.0001:
				b.append([t, z])
			was[z] = z.blow_ago
		most = maxi(most, up)
	check(most == 1, "four halves: never more than one in the air at a time (%d)" % most)
	check(b.size() >= 8 and _least(_gaps(b)) >= 0.9, "...and their bites come one after another (least %.2f s apart, %d bites)" % [_least(_gaps(b)), b.size()])
	await _shut()


func _test_dive() -> void:
	print("[two Seams dive in turn]")
	await _open(24)
	var zs := [_put("flyer", 150.0), _put("flyer", 185.0)]
	var from := {zs[0]: 150.0, zs[1]: 185.0}
	var together := 0
	var dives := 0
	var was := {}
	var over: Array = []                             # when each lunge was over
	var ended: Array = []                            # `blow_ago` on the frame a lunge is over
	var t := 0.0
	while t < 16.0:
		await get_tree().physics_frame
		t += FRAME
		var now := 0
		for z in zs:
			now += 1 if z.dive == "spin" else 0
			dives += 1 if z.dive == "scream" and was.get(z, "") == "" else 0
			if was.get(z, "") == "spin" and z.dive == "":
				ended.append(z.blow_ago)
				over.append(t)
			was[z] = z.dive
			if z.dive == "":
				z.global_position.x = _p.global_position.x + float(from[z])      # (held out where a dive begins: let come they bite at arm's length instead, two dives in 16 s, and in one pair of fifteen only one)
		together = maxi(together, now)
	var least := INF
	for i in range(1, over.size()):
		least = minf(least, over[i] - over[i - 1])
	check(together == 1 and dives >= 6, "never two in a lunge at once (%d), and they do dive (%d in 16 s)" % [together, dives])
	check(over.size() >= 6 and least >= 0.94, "...and one is over a beat after the other (least %.2f s apart, %d lunges): the second may be drawing breath as the first arrives, it never arrives with it" % [least, over.size()])
	check(ended.size() >= 6 and float(ended.max()) < 0.05, "a lunge is a blow like any other: the rest is counted from its end (%s)" % str(ended))
	await _shut()
	# what it says of itself, shrieking (0.4 s of it left) and lunging, 34 px short of its reach: 340 px a second, so a tenth of a second (and the two frames of DIVE_JOINS)
	await _open(24)
	var one := _put("flyer", 100.0)
	one.set_physics_process(false)
	one.player = _p
	one.state = "chase"
	one.global_position.x = _p.global_position.x + one._attack_reach() + 34.0
	one.dive = "scream"
	one._dive_t = 0.4
	var said_scream: float = one.blows_due()[0]
	one.dive = "spin"
	one._dive_t = 0.5
	var said_spin: float = one.blows_due()[0]
	check(absf(said_scream - 0.53) < 0.02 and absf(said_spin - 0.13) < 0.02, "a Seam knows when its bite will land from where it is (%.2f s shrieking, %.2f s lunging)" % [said_scream, said_spin])
	await _shut()
	# a lunge from close by arrives long before a whole one would (half a second sooner: a playthrough found the two blows)
	for row in [[["standard", 40.0], ["flyer", 62.0]], [["flyer", 60.0], ["flyer", 90.0]], [["flyer", 120.0], ["standard", 60.0]]]:
		await _open(24)
		var near: Array = []
		for c in row:
			near.append(_put(c[0], c[1]))
		var b := await _blows(near, 20.0)
		check(_least_on_a_side(b) >= 0.94 and b.size() >= 14, "%s: a Seam's lunge from close by comes in its turn too (least %.2f s apart, %d blows in 20 s)" % [str(row), _least_on_a_side(b), b.size()])
		await _shut()


func _test_plant() -> void:
	print("[a plant spits on its own cycle, and nobody waits for it]")
	await _open(12)
	var pod := _put("spitter", 210.0)
	var z := _put("standard", 60.0)
	check(not pod.keeps_turn() and z.keeps_turn(), "a Pod takes no turns; a Servant does")
	await _blows([pod, z], 2.0)
	var b := await _blows([pod, z], 12.0)
	var his := b.filter(func(x): return x[1] == z)
	var pods := b.filter(func(x): return x[1] == pod)
	check(_most(_gaps(his)) <= 1.62 and his.size() >= 7, "the Servant beside it strikes at its own pace (%.2f to %.2f s apart)" % [_least(_gaps(his)), _most(_gaps(his))])
	check(pods.size() >= 4, "...and the Pod goes on spitting (%d in 12 s)" % pods.size())
	await _shut()


func _test_stopped() -> void:
	print("[a blow that is stopped gives its place away]")
	await _open(24)
	var zs := _crowd(3)
	await _blows(zs, 3.0)
	for how in ["shoved", "struck", "killed"]:
		var striker: Node = null
		for i in 240:
			await get_tree().physics_frame
			for z in zs:
				if is_instance_valid(z) and not z.is_dead and str(z.state) == "attack" and z.state_timer < 0.5:
					striker = z
			if striker != null:
				break
		if striker == null:
			check(false, "(setup) somebody was mid-swing")
			break
		match how:
			"shoved":
				striker.receive_push(100.0)
			"struck":
				striker.receive_damage(1, "blunt")
			"killed":
				striker.receive_damage(999, "blunt")
		var next := -1.0
		for i in 120:
			await get_tree().physics_frame
			for z in zs:
				if z != striker and is_instance_valid(z) and not z.is_dead and str(z.state) == "attack":
					next = (i + 1) * FRAME
			if next >= 0.0:
				break
		check(next >= 0.0 and next <= 0.75, "%s mid-swing: another begins %.2f s later" % [how, next])
	await _shut()


## One that was waiting and has gone somewhere else (up a wall, over the balcony's rail, to a survivor) holds nobody back: it says "I am waiting" afresh every frame, or it is not.
func _test_gone() -> void:
	print("[one that waited and went away holds nobody back]")
	await _open(24)
	var zs := _crowd(2)
	var gone: Node = null
	for i in 600:
		await get_tree().physics_frame
		for z in zs:
			if CROWD.is_waiting(z) and z.blow_ago > 2.0:
				gone = z
		if gone != null:
			break
	if gone == null:
		check(false, "(setup) somebody was waiting")
		await _shut()
		return
	gone.set_physics_process(false)                  # (as a body on a wall or half way over a rail: its thinking does not run, and its state still says "chase")
	var other: Node = zs[0] if gone == zs[1] else zs[1]
	var b := await _blows([other], 8.0)
	check(b.size() >= 4 and _most(_gaps(b)) <= 1.62, "the other goes on at its own pace (%d blows in 8 s, %.2f s apart at most)" % [b.size(), _most(_gaps(b))])
	await _shut()


func _test_follow_through() -> void:
	print("[its arms come back before it takes a step]")
	Engine.max_physics_steps_per_frame = 1           # (a drawing moves on between frames, not between steps: on a busy machine sixty steps in one frame would leave the strip standing where it was)
	for kind in ["standard", "big", "crawler"]:
		await _open(24)
		var z := _put(kind, 60.0)
		for i in 400:
			await get_tree().physics_frame
			if z.blow_ago < 0.02:
				break
		_p.global_position.x -= 260.0                # the player is gone from under the blow
		var x: float = z.global_position.x
		var held := 0.0
		var frames := {}
		while held < 0.3:
			await get_tree().physics_frame
			held += FRAME
			if z.animated_sprite.animation == "Attack":
				frames[z.animated_sprite.frame] = true
		check(absf(z.global_position.x - x) < 1.0, "%s: it stands where it struck (moved %.1f px in 0.3 s)" % [kind, absf(z.global_position.x - x)])
		check(z.animated_sprite.animation == "Attack" and frames.keys().max() >= 7, "...and the end of its Attack drawing is seen (frames %s)" % str(frames.keys()))
		for i in 60:
			await get_tree().physics_frame
		check(z.global_position.x < x - 2.0, "...then it comes on")
		# (a blow at a survivor who falls to it: that strip was cut short, there is nothing to stand there for - it would walk on the spot)
		z.blow_ago = 0.0
		z.animated_sprite.play("Walk")
		x = z.global_position.x
		for i in 6:
			await get_tree().physics_frame
		check(z.global_position.x < x - 1.0 and z.animated_sprite.animation != "Attack", "...at once, when no arms are coming back (moved %.1f px in 0.1 s)" % (x - z.global_position.x))
		await _shut()
	Engine.max_physics_steps_per_frame = 64


func _test_tutorial() -> void:
	print("[the tutorial's own body is as it was]")
	await _open(30)
	var z := _put("standard", 40.0)
	z.tutorial_scripted = true
	z.tutorial_frozen = false
	var g := _gaps(await _blows([z], 8.0))
	check(g.size() >= 6 and _most(g) < 1.0, "it strikes every %.2f s, with no rest (as before round 60)" % _most(g))
	await _shut()


func _test_shove() -> void:
	print("[a shove goes to the one whose blow is coming]")
	await _open(24)
	var near := _put("standard", 40.0)
	var far := _put("standard", 52.0)               # (where the second of a crowd stands: 38 + 13)
	var behind := _put("standard", -40.0)
	for z in [near, far, behind]:
		z.set_physics_process(false)
		z.player = _p
		z.state = "chase"
	_p.set_physics_process(false)
	_p.animated_sprite.flip_h = false
	check(_p.push_target() == near, "nobody mid-swing: the nearest in front")
	far.state = "attack"
	far.state_timer = 0.4
	check(_p.push_target() == far, "the one behind it mid-swing: that one")
	near.state = "attack"
	near.state_timer = 0.4
	check(_p.push_target() == near, "both mid-swing: the nearest again")
	far.state = "chase"
	near.state = "chase"
	behind.state = "attack"
	behind.state_timer = 0.4
	check(_p.push_target() == near, "somebody mid-swing BEHIND: still the one in front (you shove what you face)")
	await _shut()


func _test_weapons() -> void:
	print("[a knife, a sword and a hammer: the breath a kill costs]")
	var lab = load("res://tools/fight_lab.gd").new()
	for f in [25, 15, 5]:
		var knife: Dictionary = lab._kill_numbers("001", f, 0)
		var sword: Dictionary = lab._kill_numbers("003", f, 0)
		var hammer: Dictionary = lab._kill_numbers("002", f, 0)
		check(sword["breath"] <= hammer["breath"] * 1.35 and knife["breath"] <= hammer["breath"] * 1.25, "floor %d: %.0f / %.0f / %.0f points a kill (a sword was twice a hammer's)" % [f, knife["breath"], sword["breath"], hammer["breath"]])
		check(sword["life"] >= hammer["life"] * 0.6 and knife["life"] < sword["life"], "...and a sword wears faster than a blunt thing (round 87), a kitchen knife faster still (%.1f kills to %.1f) and %.1f)" % [sword["life"], hammer["life"], knife["life"]])
	lab.free()
