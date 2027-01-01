extends "res://tools/fight_lab.gd"

# THE BREACH LAB (round 88): a whole BREACH FLAT, met through its front door by somebody with a good weapon - the real room, the real pack, everything that comes in after them. What it is for: "breach room with that
# upgraded weapon was not a challenge" has to be a number before it is changed and after.
#   godot --headless res://tools/breach_lab.tscn -- --floor=18 --trials=6 --weapon=013 --perks=X_cleave,R_melee [--run=2] [--style=push|hold]
# `push`: goes to them when nothing is coming, as the owner played it. `hold`: stays in the first room and takes what comes.

const CLEAR_LIMIT := 150.0
var _style := "push"
var _run := 2


func _ready() -> void:
	_trials = 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--trials="): _trials = int(a.trim_prefix("--trials="))
		elif a.begins_with("--floor="): _floor = int(a.trim_prefix("--floor="))
		elif a.begins_with("--weapon="): _weapon = a.trim_prefix("--weapon=")
		elif a.begins_with("--perks="): _perks = Array(a.trim_prefix("--perks=").split(","))
		elif a.begins_with("--run="): _run = int(a.trim_prefix("--run="))
		elif a.begins_with("--style="): _style = a.trim_prefix("--style=")
	await get_tree().process_frame
	_rng.seed = 88
	_fresh()
	WorldState.current_run = _run
	Engine.physics_ticks_per_second = 60 * _speed
	Engine.max_physics_steps_per_frame = 64
	Engine.time_scale = float(_speed)
	print("[BREACH floor %d run %d, %s %s, %s]" % [_floor, _run, ItemData.get_item(_weapon).get("name", _weapon), str(_perks), _style])
	print("  %-8s %-10s %6s %6s %6s %8s %8s %8s %6s" % ["flat", "leader", "met", "killed", "time", "1st blow", "blows", "stages", "end"])
	var all: Array = []
	var s0 := 100
	while all.size() < _trials and s0 < 400:
		s0 += 1
		WorldState.master_seed = s0
		WorldState.zombie_positions.clear()
		WorldState.killed_zombies.clear()
		var apt := "%d%02d" % [_floor, 1 + s0 % 5]
		if WorldState.is_two_room(apt) if WorldState.has_method("is_two_room") else WorldState.get_apartment_layout(apt).size() < 3:
			continue
		if WorldState.apartment_fire_stage(_floor, 1 + s0 % 5) in [WorldState.FIRE_CHARRED, WorldState.FIRE_BLAZE] or QuestBreach.holds(apt):
			continue
		all.append(await _flat(apt))
	print("  mean: met %.1f killed %.1f time %.0f blows %.1f stages %.1f down %d/%d" % [_mean(all.map(func(r): return r[0])), _mean(all.map(func(r): return r[1])), _mean(all.map(func(r): return r[2])),
		_mean(all.map(func(r): return r[3])), _mean(all.map(func(r): return r[4])), all.filter(func(r): return r[5]).size(), all.size()])
	await get_tree().process_frame
	get_tree().quit(0)


func _flat(apt: String) -> Array:
	WorldState.current_apartment_id = apt
	WorldState.current_floor = _floor
	WorldState.spawn_source = ""
	WorldState.set_door_state(apt, WorldState.DoorState.BREACHED)
	_bf = load("res://scenes/room.tscn").instantiate()
	add_child(_bf)
	_bf.get_node("Area2D").monitoring = false          # (the lab never leaves by the front door)
	var p = _bf.get_node("Player")
	var at: Vector2 = p.global_position
	_reset_player(p, _weapon)
	p.global_position = at
	var me := _new_person()
	var seen := {}
	var dead := {}
	var t := 0.0
	var first := -1.0
	var blows := 0
	var last_h := 0
	var quiet := 0.0
	var inward := 1.0 if WorldState.get_entrance_side(apt) == "left" else -1.0
	while t < CLEAR_LIMIT:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if int(p.health_state) > last_h:
			blows += 1
			if first < 0.0:
				first = t
			last_h = int(p.health_state)
		if p.is_dying or p.is_dead:
			break
		var zs: Array = []
		var coming := false
		var near := INF
		for z in get_tree().get_nodes_in_group("zombie"):
			if not _bf.is_ancestor_of(z):
				continue
			seen[z.get_instance_id()] = true
			if z.is_dead:
				dead[z.get_instance_id()] = true
				continue
			zs.append(z)
			near = minf(near, absf(z.global_position.x - p.global_position.x))
			if str(z.state) in ["chase", "attack"]:
				coming = true
		if zs.is_empty():
			_walk(0.0)
			quiet += 1.0 / 60.0
			if quiet > 1.0 and not _bf.breach_threat_alive():
				break
			if _bf._entrant_todo.is_empty() or absf(p.global_position.x - at.x) > 160.0:
				continue
			_walk(inward)                      # (today's stragglers wait until somebody is well inside)
			continue
		quiet = 0.0
		if _style == "hold" and absf(p.global_position.x - at.x) < 60.0 and near > 80.0:
			_walk(inward)
		elif _style == "push" and not coming:
			_walk(signf(_nearest(zs, p).global_position.x - p.global_position.x))
		else:
			_person(me, p, zs, _weapon, 1.0 / 60.0)
	_walk(0.0)
	var fell: bool = p.is_dying or p.is_dead
	print("  %-8s %-10s %6d %6d %5.0fs %7.1fs %8d %8d %6s" % [apt, WorldState.breach_leader(apt), seen.size(), dead.size(), t, first, blows, int(p.health_state), "DOWN" if fell else ("ok" if t < CLEAR_LIMIT else "time")])
	_reset_player(p, "")
	_bf.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	return [seen.size(), dead.size(), t, blows, int(last_h), fell]


func _nearest(zs: Array, p: Node) -> Node:
	var best: Node = null
	for z in zs:
		if best == null or absf(z.global_position.x - p.global_position.x) < absf(best.global_position.x - p.global_position.x):
			best = z
	return best
