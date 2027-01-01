extends Node
# THE NEIGHBOURS' BODIES (round 60: everybody alive in the building redrawn on Joe's own frames - tools/art/neighbours.py, scripts/neighbour_rig.gd). What the headless game can check:
# everyone who may turn up has a body, it stands on the floor and is a grown person's size, what they carry is in the FIST in every frame both ways round, the legs keep time with the ground
# at every speed the two scripts use, a blow lands when its arm does, nobody pops up or down, and a speech bubble hangs from the head and not from a raised arm.
# (Whether each drawing is whole, on the floor and unlike the others is checked where it is drawn: tools/art/neighbours.py --check, in the gate.) Run: godot --headless res://tests/neighbour_test.tscn

const RESIDENT := preload("res://scripts/resident_npc.gd")
const ZOMBIE := preload("res://scenes/enemy_zombie_standard.tscn")
const FLOOR := 419.0
const QUEST_LOOKS := [21, 22, 23]

var failures: int = 0
var _n := 0
var _sheets: Dictionary = {}


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== neighbour test ===")
	WorldState.new_game()
	WorldState.is_first_run = false
	await get_tree().process_frame
	_test_who()
	_test_feet_and_size()
	_test_in_the_fist()
	await _test_legs()
	await _test_blow()
	await _test_down_and_up()
	await _test_what_they_do()
	await _test_fall()
	await _test_head()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# --- helpers -----------------------------------------------------------------------------------------------------------------------------------------

func _everyone() -> Array:
	return NeighbourRig.pool() + QUEST_LOOKS


## The picture of one frame, off the sheet itself.
func _cell(rig: NeighbourRig, anim: String, i: int) -> Image:
	var at: AtlasTexture = rig.sprite_frames.get_frame_texture(anim, i)
	var path: String = at.atlas.resource_path
	if not _sheets.has(path):
		var im: Image = at.atlas.get_image()
		if im.is_compressed():
			im.decompress()
		_sheets[path] = im
	return (_sheets[path] as Image).get_region(Rect2i(at.region))


## A point of the frame (px in the cell) as the engine draws it, and back.
func _to_world(rig: NeighbourRig, p: Vector2) -> Vector2:
	var size := Vector2(64, 60)
	return rig.to_global(rig.offset + p - size * 0.5)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _rec(role: String, weapon: String = "", extra: Dictionary = {}) -> Dictionary:
	var key := "nb:%d" % _n
	_n += 1
	var rec := {"key": key, "role": role, "floor": 12, "apt": "", "look": 4, "weapon": weapon, "ammo": 6, "gift": "006", "gift_n": 0, "hp": 8, "max_hp": 8, "dead": false, "x": -1.0,
		"post": 500.0, "post_kind": "", "spot": 0.5, "met": 0, "aided": false, "calm": false, "gave": false, "quest": ""}
	rec.merge(extra, true)
	WorldState.survivors[key] = rec
	return rec


func _pose_of(s: Node) -> String:
	return String(s.animated_sprite.animation)


# --- the checks --------------------------------------------------------------------------------------------------------------------------------------

func _test_who() -> void:
	print("[who there is]")
	var pool: Array = NeighbourRig.pool()
	check(pool.size() >= 12, "%d people anybody may be: %s" % [pool.size(), str(pool)])
	var none: Array = []
	for k in [1, 2, 3, 4, 5, 6] + QUEST_LOOKS:
		if not NeighbourRig.known(k):
			none.append(k)
	check(none.is_empty(), "looks 1-6 (what an old save's people have) and the quests' own are all somebody (missing: %s)" % str(none))
	var quest_in_pool: Array = QUEST_LOOKS.filter(func(k): return k in pool)
	check(quest_in_pool.is_empty(), "…and nobody is dealt a quest person's face by chance (%s)" % str(quest_in_pool))
	var quests = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests.json"))
	var stray: Array = []
	var looks: Array = []
	var walk: Array = [quests]
	while not walk.is_empty():                                                     # every "look" anywhere in the quests
		var v = walk.pop_back()
		if v is Dictionary:
			if v.has("look"):
				looks.append(int(v["look"]))
				if not NeighbourRig.known(int(v["look"])) or int(v["look"]) in pool:
					stray.append(v["look"])
			walk.append_array(v.values())
		elif v is Array:
			walk.append_array(v)
	check(looks.size() >= 3 and stray.is_empty(), "the quests' people have faces of their own (%s; wrong: %s)" % [str(looks), str(stray)])
	var held: Array = NeighbourRig.meta()["held"]["items"]
	var unarmed: Array = []
	for w in WorldState.RESIDENT_HOSTILE_WEAPONS + WorldState.RESIDENT_SIDE_WEAPONS + ["004"]:
		if not held.has(w):
			unarmed.append(w)
	for run in SurvivorPlan.DEFENDER_WEAPONS:
		for w in SurvivorPlan.DEFENDER_WEAPONS[run]:
			if not held.has(w):
				unarmed.append(w)
	check(unarmed.is_empty(), "everything they may be given to fight with is drawn (missing: %s)" % str(unarmed))
	var odd := NeighbourRig.make(777, "001")
	check(odd.look == 1 and odd.sprite_frames != null, "a look nobody has is somebody anyway, not an empty body (%d)" % odd.look)
	odd.free()


func _test_feet_and_size() -> void:
	print("[feet on the floor, a grown person's height]")
	var holder := Node2D.new()
	holder.position = Vector2(300.0, FLOOR)
	add_child(holder)
	var worst := 0.0
	var where := ""
	var tall: Array = []
	for who in _everyone():
		var rig := NeighbourRig.make(who)
		holder.add_child(rig)
		for anim in rig.sprite_frames.get_animation_names():
			if anim == "Run":
				continue                                                      # (both feet leave the floor)
			for i in rig.sprite_frames.get_frame_count(anim):
				var used := _cell(rig, anim, i).get_used_rect()
				var off: float = absf(_to_world(rig, Vector2(0, used.end.y)).y - FLOOR)
				if off > worst:
					worst = off
					where = "%d %s %d" % [who, anim, i]
		var u := _cell(rig, "Idle", 0).get_used_rect()
		tall.append(snappedf(FLOOR - _to_world(rig, Vector2(0, u.position.y)).y, 0.1))
		rig.free()
	check(worst < 0.01, "everyone's lowest pixel is on the floor line in every frame of every pose (worst %.2f px, %s)" % [worst, where])
	check(tall.min() >= 70.0 and tall.max() <= 90.0, "they stand %.0f to %.0f px tall beside a Joe of 80" % [tall.min(), tall.max()])
	holder.free()


func _test_in_the_fist() -> void:
	print("[what they carry is in the fist: every person, every frame, both ways round]")
	var holder := Node2D.new()
	holder.position = Vector2(300.0, FLOOR)
	add_child(holder)
	var bad: Array = []
	var n := 0
	for who in _everyone():
		var rig := NeighbourRig.make(who, "014")
		holder.add_child(rig)
		# their skin: the colours of the bare face, off the first standing frame
		var skin: Dictionary = {}
		var face := _cell(rig, "Idle", 0)
		var top := face.get_used_rect().position.y
		for y in range(top + 6, top + 15):
			for x in range(26, 42):
				if face.get_pixel(x, y).a > 0.5:
					skin[face.get_pixel(x, y).to_html(false)] = true
		var grips: Dictionary = NeighbourRig.meta()["people"][str(who)]["grips"]
		for anim in grips:
			for i in (grips[anim] as Array).size():
				if grips[anim][i] == null:
					continue
				rig.animation = anim
				rig.frame = i
				for side in [1.0, -1.0]:
					rig.face(side)
					n += 1
					if not rig.holding():
						bad.append("%d %s %d: not shown" % [who, anim, i])
						continue
					var p: Vector2 = rig.to_local(rig.held.global_position) - rig.offset + Vector2(32, 30)
					if rig.flip_h:
						p.x = 64.0 - p.x                                         # (the picture is mirrored about the cell's middle)
					var c := _cell(rig, anim, i).get_pixelv(Vector2i(p.floor()))
					if c.a < 0.5 or not skin.has(c.to_html(false)) or rig.held.flip_h != rig.flip_h:
						bad.append("%d %s %d %s: %s at %s" % [who, anim, i, "right" if side > 0.0 else "left", c.to_html(), str(p.floor())])
		rig.free()
	check(n > 1000 and bad.is_empty(), "the middle of it is on a hand in all %d (%d are not: %s)" % [n, bad.size(), str(bad.slice(0, 4))])
	var rig2 := NeighbourRig.make(5, "001")
	holder.add_child(rig2)
	check(not rig2.holding(), "a kitchen knife stays in the pocket until it is wanted")
	rig2.show_held(true)
	check(rig2.holding(), "…and then it is in the hand")
	rig2.pose("Cower", true)
	check(not rig2.holding(), "…and not while both hands are over the head")
	rig2.free()
	var rig3 := NeighbourRig.make(5, "013")
	holder.add_child(rig3)
	check(rig3.holding(), "a cricket bat does not go in a pocket: it is in the hand the whole time")
	rig3.free()
	holder.free()


func _test_legs() -> void:
	print("[the legs keep time with the floor]")
	var rig := NeighbourRig.make(4, "014")
	add_child(rig)
	var bad: Array = []
	var said: Array = []
	for spec in [[Survivor.WALK, false], [Survivor.WALK * 1.4, false], [Survivor.WALK * 1.5, true], [Survivor.BACK_OFF, true], [Survivor.RUN, false], [RESIDENT.WALK, true], [RESIDENT.WALK * 1.5, false],
			[RESIDENT.CHARGE, true], [RESIDENT.RUN, false], [RESIDENT.RUN * 1.15, false]]:
		rig.face(1.0)
		rig.stride(spec[0], spec[1])
		var anim := String(rig.animation)
		var right: float = float(NeighbourRig.meta()["anims"][anim]["speed"])       # the ground speed the drawn step is right for
		said.append("%.0f %s x%.2f" % [spec[0], anim, rig.speed_scale])
		if absf(rig.speed_scale * right - spec[0]) > 0.5 or rig.speed_scale < 0.6 or rig.speed_scale > 1.6:
			bad.append(said[-1])
	check(bad.is_empty(), "at every speed they move the feet cover the ground they cross, at a pace a person walks at (%s; wrong: %s)" % [", ".join(said), str(bad)])
	rig.face(1.0)
	rig.stride(-60.0, true)
	check(rig.speed_scale < 0.0 and String(rig.animation) == "Advance", "going the other way without turning round the step is played backwards (x%.2f)" % rig.speed_scale)
	rig.set_frame_and_progress(5, 0.5)
	await _wait(0.3)
	check(rig.frame < 5 and rig.is_playing(), "…and really runs that way (frame 5 -> %d)" % rig.frame)
	rig.stride(3.0, true)
	check(String(rig.animation) == "Guard", "hardly moving is standing (%s)" % rig.animation)
	rig.free()


func _test_blow() -> void:
	print("[a blow lands with the arm]")
	var rig := NeighbourRig.make(4, "014")
	add_child(rig)
	for after in [Survivor.WINDUP, RESIDENT.WINDUP]:
		rig.swing(after)
		var t := 0.0
		while rig.frame < 3 and t < 2.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		check(absf(t - after) < 0.06, "asked to land after %.2f s, the arm is down after %.2f" % [after, t])
		rig.pose("Idle")
		check(String(rig.animation) == "Swing", "…and the follow-through is not cut off by standing")
		await _wait(0.6)
	rig.pose("Idle")
	check(String(rig.animation) == "Idle", "…which it does once it is over")
	rig.swing(0.4)
	rig.pose("Hurt")
	check(String(rig.animation) == "Hurt", "being hurt does not wait for the swing")
	rig.free()
	# the real thing: a defender and one of the things within reach
	var holder := Node2D.new()
	add_child(holder)
	var s: Survivor = Survivor.spawn(holder, _rec("defender", "002"), FLOOR, 500.0)
	var z = ZOMBIE.instantiate()
	z.position = Vector2(536.0, 370.0)
	holder.add_child(z)
	z.set_physics_process(false)
	await get_tree().physics_frame
	var drew := false
	var landed := -1
	var steps := Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = 1                # (the drawing moves on between frames: on a busy machine several steps in one frame would leave it behind the blow)
	for k in 240:
		var before: float = s._wind
		await get_tree().physics_frame
		if s._wind >= 0.0:
			drew = true
		if drew and before >= 0.0 and s._wind < 0.0:
			landed = s.animated_sprite.frame
			break
	Engine.max_physics_steps_per_frame = steps
	check(drew and _pose_of(s) == "Swing" and landed in [2, 3, 4], "a defender's blow lands on the frame the hammer is down (%s, frame %d)" % [_pose_of(s), landed])
	check(s.animated_sprite.holding(), "…with the hammer in the hand")
	holder.free()
	await get_tree().process_frame


func _test_down_and_up() -> void:
	print("[nobody pops up or down]")
	var rig := NeighbourRig.make(7)
	add_child(rig)
	rig.pose("Crouch")
	check(String(rig.animation) == "Down", "crouching starts by going down (%s)" % rig.animation)
	await _wait(0.5)
	check(String(rig.animation) == "Crouch", "…and then they are (%s)" % rig.animation)
	rig.pose("Cower")
	check(String(rig.animation) == "Cower", "from there the arms go over the head at once")
	rig.pose("Idle")
	check(String(rig.animation) == "Down", "standing starts by getting up")
	await _wait(0.1)
	rig.pose("Idle")
	await _wait(0.4)
	check(String(rig.animation) == "Idle", "…and then they stand (%s)" % rig.animation)
	rig.pose("Crouch")
	rig.stride(150.0)
	check(String(rig.animation) == "Run", "somebody who has to run does not finish crouching first")
	rig.free()


func _test_what_they_do() -> void:
	print("[each thing they do looks like it]")
	var holder := Node2D.new()
	add_child(holder)
	var hider: Survivor = Survivor.spawn(holder, _rec("hider"), FLOOR, 500.0)
	var patient: Survivor = Survivor.spawn(holder, _rec("patient"), FLOOR, 300.0)
	var mourner: Survivor = Survivor.spawn(holder, _rec("host", "", {"mood": "mourn"}), FLOOR, 700.0)
	check(_pose_of(hider) == "Crouch" and _pose_of(patient) == "Sit" and _pose_of(mourner) == "Kneel", "you come upon them already hiding, sitting, on their knees (%s / %s / %s)" % [_pose_of(hider), _pose_of(patient), _pose_of(mourner)])
	for s in [patient, mourner]:
		s._physics_process(0.016)
	check(_pose_of(patient) == "Sit" and _pose_of(mourner) == "Kneel", "…and they stay so (%s / %s)" % [_pose_of(patient), _pose_of(mourner)])
	var z = ZOMBIE.instantiate()
	z.position = Vector2(530.0, 370.0)
	holder.add_child(z)
	z.set_physics_process(false)
	for s in [hider, patient, mourner]:
		s.set_physics_process(false)
	hider._hider_panic({"z": z, "gap": 30.0}, 0.016)
	check(_pose_of(hider) == "Run", "found, a hider runs (%s)" % _pose_of(hider))
	hider.global_position.x = hider._bounds().x                                  # nowhere left to go, away from it
	hider._hider_panic({"z": z, "gap": 30.0}, 0.016)
	await _wait(0.5)
	hider._hider_panic({"z": z, "gap": 30.0}, 0.016)
	check(_pose_of(hider) == "Cower", "…and against the wall has the arms over the head (%s)" % _pose_of(hider))
	var waiter: Survivor = Survivor.spawn(holder, _rec("waiter"), FLOOR, 900.0)
	waiter.set_physics_process(false)
	waiter._bang_once()
	check(_pose_of(waiter) == "Knock", "a knock is a fist on the doors (%s)" % _pose_of(waiter))
	var left: Survivor = Survivor.spawn(holder, _rec("waiter"), FLOOR, SurvivorPlan.LIFT_X - 16.0)
	var right: Survivor = Survivor.spawn(holder, _rec("waiter"), FLOOR, SurvivorPlan.LIFT_X + 16.0)
	check(_pose_of(left) == "Wait" and _pose_of(right) == "Wait" and not left.animated_sprite.flip_h and right.animated_sprite.flip_h, "whichever door they stand at, the fist that comes up is the one nearer the middle")
	var gunman: Survivor = Survivor.spawn(holder, _rec("defender", "004"), FLOOR, 400.0)
	gunman.set_physics_process(false)
	gunman._show_weapon(true)
	gunman._stand(true)
	check(_pose_of(gunman) == "Aim" and gunman.animated_sprite.holding(), "a gun is aimed with both hands (%s)" % _pose_of(gunman))
	gunman._draw_back()
	check(_pose_of(gunman) == "Shoot", "…and fired (%s)" % _pose_of(gunman))
	gunman._hurt_t = 0.0
	await _wait(0.7)
	gunman._face = 1.0
	gunman._back_off(z, 0.016)
	check(gunman.animated_sprite.speed_scale < 0.0 and not gunman.animated_sprite.flip_h, "giving ground, a gun-holder steps back and keeps facing it (x%.2f)" % gunman.animated_sprite.speed_scale)
	var fencer: Survivor = Survivor.spawn(holder, _rec("defender", "003"), FLOOR, 420.0)
	fencer.set_physics_process(false)
	fencer._show_weapon(true)
	fencer._stand(true)
	check(_pose_of(fencer) == "Aim" and fencer.animated_sprite._turn_of([0, 0, 0]) == NeighbourRig.LEVEL_TURN, "a sword is levelled low and ahead, as the player's is (%s, turn %s)" % [_pose_of(fencer), fencer.animated_sprite._turn_of([0, 0, 0])])
	var fists: Survivor = Survivor.spawn(holder, _rec("defender"), FLOOR, 450.0)
	fists.set_physics_process(false)
	fists._stand(true)
	check(_pose_of(fists) == "Idle", "with nothing to raise they just stand (%s)" % _pose_of(fists))
	holder.free()
	await get_tree().process_frame


func _test_fall() -> void:
	print("[how they fall, and how they are found]")
	var holder := Node2D.new()
	add_child(holder)
	var a: Survivor = Survivor.spawn(holder, _rec("defender", "014"), FLOOR, 500.0)
	a.set_physics_process(false)
	a._die()
	await _wait(1.8)
	var last: int = a.animated_sprite.sprite_frames.get_frame_count("Death") - 1
	check(_pose_of(a) == "Death" and a.animated_sprite.frame == last and not a.animated_sprite.is_playing(), "they fall and lie there (%s %d of %d)" % [_pose_of(a), a.animated_sprite.frame, last])
	check(not a.animated_sprite.holding(), "…and what they held has left the hand")
	var b: Survivor = Survivor.spawn(holder, _rec("patient"), FLOOR, 600.0)
	b.set_physics_process(false)
	b._die()
	check(_pose_of(b) == "Slump", "a man sitting on the floor goes over where he sits: he does not get up to die (%s)" % _pose_of(b))
	for role in ["defender", "patient"]:
		var c: Survivor = Survivor.spawn(holder, _rec(role, "", {"dead": true}), FLOOR, 700.0)
		var want := "Slump" if role == "patient" else "Death"
		check(_pose_of(c) == want and c.animated_sprite.frame == c.animated_sprite.sprite_frames.get_frame_count(want) - 1 and not c.animated_sprite.is_playing(),
			"found dead, a %s is already lying there (%s %d)" % [role, _pose_of(c), c.animated_sprite.frame])
	holder.free()
	await get_tree().process_frame


func _test_head() -> void:
	print("[what they say hangs from the head]")
	var holder := Node2D.new()
	holder.position = Vector2(0.0, 0.0)
	add_child(holder)
	var worst := 0.0
	var where := ""
	var seen := 0
	for who in _everyone():
		var rig := NeighbourRig.make(who)
		rig.position = Vector2(300.0, FLOOR)
		holder.add_child(rig)
		for anim in NeighbourRig.meta()["anims"]:                  # (every pose: since round 61 the arms are Joe's own, and none of them goes higher than the head it belongs to - a hand waved is beside it)
			rig.pose(anim, true)
			var top := 99
			for i in (rig.sprite_frames.get_frame_count(anim) if rig.sprite_frames.get_animation_loop(anim) else 1):
				top = mini(top, _cell(rig, anim, i).get_used_rect().position.y)
			var off: float = absf(_to_world(rig, Vector2(0, top)).y - rig.head_top())
			seen += 1
			if off > worst:
				worst = off
				where = "%s %s" % [str(who), anim]
		rig.free()
	check(worst < 0.01 and seen > 300, "the head's top is where the drawing's is, whoever it is and whatever they are doing (%d looks, worst %.2f px off %s)" % [seen, worst, where])
	var s: Survivor = Survivor.spawn(holder, _rec("defender", "002"), FLOOR, 500.0)
	s.set_physics_process(false)
	s.say_text("test", "Hello there.", 5.0)
	for k in 4:
		await get_tree().process_frame
	var head: Vector2 = s.get_global_transform_with_canvas() * Vector2(0.0, s.animated_sprite.head_top())
	var gap: float = head.y - (s._bubble.position.y + s._bubble.size.y)
	check(absf(gap - Survivor.BUBBLE_GAP) < 1.5, "the bubble's foot is %.1f px over the head (wants %.0f)" % [gap, Survivor.BUBBLE_GAP])
	check(absf(s.animated_sprite.prompt_at().y - (s.global_position.y + s.animated_sprite.head_top())) < 0.01, "[Talk] hangs over the head, not on them")
	holder.free()
	await get_tree().process_frame
