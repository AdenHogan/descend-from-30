extends Node
## THE BARRICADE COMES DOWN (scripts/barricade_prop.gd `set_progress`): every piece of every heap is its own body, pulled away one at a time as the work reaches it; it falls to the floor, breaks, and is gone. Nothing of it
## is on a layer the player, the things or a trigger can meet. (The work, what stops it and what it costs: stair_block_test.)

const PROP := preload("res://scripts/barricade_prop.gd")
const GROUND := 418.0

var fails: int = 0


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		fails += 1


func _ready() -> void:
	WorldState.new_game()
	WorldState.cast_seed = 1
	seed(7)
	var props: Array = []
	for want in ["a_wide", "a_steps", "b_wide", "b_steps", "c_wide", "c_steps"]:
		var p = PROP.new()
		p.on_steps = want.ends_with("_steps")
		p.choke_floor = -1                                     # (below 0: shown whatever the building says)
		while p.heap_name() != want:
			p.choke_floor -= 1
		p.position = Vector2(300.0 + 170.0 * props.size(), GROUND)
		add_child(p)
		props.append(p)
	await get_tree().process_frame
	for p in props:                                            # all six at once: they are far enough apart, and share no layer that matters
		_start(p)
	var runs: Array = props.map(func(p): return {"p": p, "gave": {}, "low": {}, "stray": 0, "deep": 0.0, "most": 0, "bodies": p._bodies.map(func(e): return e["node"]), "ended": -1.0})
	var t := 0.0
	while t < 5.0 and runs.any(func(r): return r["ended"] < 0.0):
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		for r in runs:
			_watch(r, t)
	for r in runs:
		_judge(r)
	for p in props:
		p.free()
	await get_tree().process_frame
	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _bodies_in(p) -> Array:
	return p.get_children().filter(func(c): return c is RigidBody2D and not c.is_queued_for_deletion())


func _start(p) -> void:
	var heap: String = p.heap_name()
	var n: int = PROP.records(heap).size()
	check(n >= 3 and _bodies_in(p).is_empty() and p._gone == 0, "%s: %d pieces, and while it stands nothing simulates" % [heap, n])
	check(p.pieces_off(0.99) == n - 1 and p.pieces_off(1.0) == n, "%s: the last piece holds until the work is done" % heap)
	check(p.set_progress(0.5 / n) == 0.0 and p._gone == 0, "%s: a first tug moves nothing" % heap)
	check(p.set_progress(1.01 / n) > 0.5 and p._gone == 1 and p._bodies.size() == 1, "%s: a piece's worth of work pulls one piece" % heap)
	check(bool(p._bodies[0]["rec"]["plank"]), "%s: the plank across the front comes first" % heap)
	p.set_progress(0.0)
	check(p._gone == 1, "%s: what is away stays away" % heap)
	var beat: float = p.set_progress(1.0)
	check(beat > 0.9 and beat < 2.5 and p._bodies.size() == n, "%s: the rest follows (%.2f s to the last)" % [heap, beat])
	p.set_meta("beat", beat)


func _watch(r: Dictionary, t: float) -> void:
	var p = r["p"]
	if r["ended"] >= 0.0:
		return
	for c in _bodies_in(p):
		if (c.collision_layer | c.collision_mask) & ((1 << 19) - 1) != 0:
			r["stray"] += 1
		r["deep"] = maxf(r["deep"], c.position.y)
	r["most"] = maxi(r["most"], p._bits.size())
	for i in r["bodies"].size():
		var b = r["bodies"][i]
		if not is_instance_valid(b) or b.is_queued_for_deletion() or b.freeze:
			continue
		if not r["gave"].has(i):
			r["gave"][i] = t
		var low := -INF
		for q in (b.get_child(1).shape as ConvexPolygonShape2D).points:
			low = maxf(low, (b.transform * q).y)
		r["low"][i] = low                                      # its lowest corner, the last time it was whole
	if not p.is_falling():
		r["ended"] = t


func _judge(r: Dictionary) -> void:
	var heap: String = r["p"].heap_name()
	var n: int = r["bodies"].size()
	var gave: Array = r["gave"].values()
	gave.sort()
	var gap := INF
	for i in range(1, gave.size()):
		gap = minf(gap, gave[i] - gave[i - 1])
	check(gave.size() == n and gap > 0.1, "%s: every piece gives, one at a time (%d of %d, closest %.2f s)" % [heap, gave.size(), n, gap])
	var down: int = r["low"].values().filter(func(y): return y > -6.0).size()
	check(down >= n - 1, "%s: they are on the floor when they break (%d of %d; lowest corners %s)" % [heap, down, n, str(r["low"].values().map(func(y): return roundi(y)))])
	check(r["deep"] < 4.0, "%s: nothing goes through the floor (%.1f)" % [heap, r["deep"]])
	check(r["most"] >= n, "%s: they break into bits (%d at once)" % [heap, r["most"]])
	check(r["stray"] == 0, "%s: no body on a layer anyone else uses" % heap)
	check(r["ended"] > 0.0 and r["ended"] < float(r["p"].get_meta("beat")) + 1.5, "%s: and it is all gone (%.2f s)" % [heap, r["ended"]])
	check(_bodies_in(r["p"]).is_empty() and r["p"]._bits.is_empty(), "%s: nothing left behind" % heap)
