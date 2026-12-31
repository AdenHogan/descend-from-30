extends Node

# DARK ZONES (owner 2026-12-06: "During a night run, there's a lot of dark so the hide cue is mostly always showing. This should change. Instead of how it is now, factor in dark zones. Areas near
# back walls that are true dark, that a player can move into and actually disappear from sight. Even if there isn't much light, a dark zone should still be so black that it is still very
# recognisable"; docs/TORCH_AND_DARK.md §5):
#   - the planner (a pure function of the light it is shown): zones only where the light is really out, wide enough, apart, never over an exclusion, capped, seeded;
#   - the measure: a zone takes light out of what LightSense reads inside it, falling away smoothly at its edges, none above or below it, none once a light has cleared it;
#   - the shape (round 52e, owner: "soften the edges so it doesn't feel like a straight up rectangle of shadow"): a soft pool - full black where the player stands, no band, no straight side,
#     flared at the foot, faded out at the top - and the picture is built from the very function the measure reads;
#   - the scenes: no zone on a morning or afternoon floor, none in the title hall, zones that satisfy the rules on a real night floor and flat;
#   - the cue: "Darkness [E] Hide" shows INSIDE a zone and nowhere else in the dark, even crouched with one of the dead 100 px off (the owner's complaint, as a regression);
#   - the picture: above the actors, unshaded, drawn smooth, black enough to read; a lamp on it clears it (the picture follows the rules), and the cue goes with it;
#   - a re-plan reads the light as it is, never the zone's own darkening (a faint lamp, a faintly lit place);
#   - the owner's two rules (round 52e, "If there is a true light source within view then a darkness zone must not be available. Obviously darkness zones should only factor into Run 3 at night also"):
#       view  - a zone is not planned where a true light is in view of it (the maths of the camera's view; the planner slides it to a place whose view is clear, or drops it);
#       lights- what a true light source is (a working lamp, fire, torch, Seam; not the aura, a glint, a window's moonlight, a light that is off or too weak);
#       gate  - and while played: a true light that comes into view takes the zone away (picture, the dead's sight, the cue) by a fade, and it comes back when the light leaves;
#       run   - zones exist in Run 3 and in no other, even one laid by hand.
#       fires - a fire is a true light the moment its floor or flat is built (the zones are laid as it is), and a lamp that cuts out is still a lamp.
# Run: godot --headless res://tests/dark_zone_test.tscn   (-- --only=plan,measure,shape,view,lights,run,gate,fires,scene,cue,flat)

const STANDARD := "res://scenes/enemy_zombie_standard.tscn"
const FL := preload("res://scripts/floor_lighting.gd")

var failures: int = 0


class _Answerer extends Node2D:
	# Something else that would answer [interact] (a door): the dark must give way, and say nothing.
	func _ready() -> void:
		add_to_group(InteractArbiter.GROUP)

	func interact_ready() -> bool:
		return true

	func interact_x() -> float:
		return global_position.x

	func interact_rank() -> int:
		return InteractArbiter.RANK_DOOR


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== dark zone test ===")
	AllyCombat.performative = false
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	if _want(only, "plan"):
		_test_plan()
	if _want(only, "measure"):
		await _test_measure()
	if _want(only, "shape"):
		await _test_shape()
	if _want(only, "view"):
		_test_view()
	if _want(only, "lights"):
		_test_true_lights()
	if _want(only, "run"):
		await _test_run()
	if _want(only, "gate"):
		await _test_gate()
	if _want(only, "fires"):
		await _test_fires()
	if _want(only, "scene"):
		await _test_scenes()
	if _want(only, "cue"):
		await _test_cue()
	if _want(only, "flat"):
		await _test_flat()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# --- helpers ---------------------------------------------------------------------------------------------------------------------------------

func _want(only: Array, name: String) -> bool:
	return only.is_empty() or name in only


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _pframes(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Call `each` on every frame for `seconds` of real time.
func _watch(seconds: float, each: Callable) -> void:
	var t0: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) < seconds * 1000.0:
		await get_tree().process_frame
		each.call()


func _tap(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame


## A corridor of the real building at `run`, emptied of the dead and survivors and of the bodies a corridor scatters, on a floor with no fire.
func _corridor(run: int, near: int = 12, seed: int = 0, night_eyes: int = 0) -> Node:
	if seed != 0:
		WorldState.dev_seed = seed             # a floor whose lamps are the same every time the test is run
	WorldState.new_game()
	WorldState.dev_seed = 0
	for _i in range(night_eyes):
		WorldState.active_upgrades.append("U_nightvision")       # the merchant's Night Eyes: each one lifts the night's ambient (and widens the aura)
	WorldState.current_run = run
	WorldState.is_scavenge_mode = false
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = true
	WorldState.dev_survivors = 0
	var quiet := near
	for step in [0, 2, -2, 4, -4, 6, -6]:
		var f: int = near + step
		if f >= 2 and f <= 28 and WorldState.fire_intensity(f) < 0:
			quiet = f
			break
	WorldState.current_floor = quiet
	WorldState.seed_floor_door_states(quiet)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z):
			z.free()
	for s in get_tree().get_nodes_in_group("survivor"):
		if bf.is_ancestor_of(s):
			s.free()
	HUD.selected_slot = -1
	return bf


## Every light of the floor out (the player's own stay): a night with nothing lit.
func _lights_out(bf: Node) -> void:
	var p = bf.get_node("Player")
	for l in bf.find_children("*", "PointLight2D", true, false):
		if not p.is_ancestor_of(l):
			l.enabled = false
	LightSense.forget(bf)
	Stealth.forget_light(p)


## With the lights out, plan the corridor's zones again from that (one long dark run: one zone, under the sconce nearest its middle - 633, the wall between doors 570 and 696, where nothing else answers [interact]).
func _replan_dark(bf: Node) -> DarkZones:
	var dz := DarkZones.of(bf)
	if dz != null:
		dz.free()
	await get_tree().process_frame
	DarkZones.build_corridor(bf, WorldState.current_floor, FL.SCONCE_X)
	await get_tree().process_frame
	return DarkZones.of(bf)


func _lamp(parent: Node, at: Vector2, energy: float = 1.8) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = FL.light_texture()
	l.energy = energy
	l.texture_scale = 1.0
	parent.add_child(l)
	l.global_position = at
	LightSense.forget(parent)
	return l


func _zombie(bf: Node, x: float) -> Node:
	var z = load(STANDARD).instantiate()
	z.global_position = Vector2(x, 370.0)
	bf.add_child(z)
	z.max_hp = 8
	z.current_hp = 8
	z.DETECTION_RANGE = 100.0
	return z


func _finish(bf: Node) -> void:
	WorldState.god_mode = false
	HUD.selected_slot = -1
	bf.free()
	await get_tree().process_frame


## A probe: dark (0.03) inside any of `spans`, lit (0.5) everywhere else.
func _probe(spans: Array) -> Callable:
	return func(x: float) -> float:
		for s in spans:
			if x >= float(s.x) and x <= float(s.y):
				return 0.03
		return 0.5


# --- 1. the planner ----------------------------------------------------------------------------------------------------------------------------

func _test_plan() -> void:
	print("[the planner: a zone is where the light really is out]")
	var lo := DarkZones.CORRIDOR_SPAN.x
	var hi := DarkZones.CORRIDOR_SPAN.y
	check(DarkZones.plan(lo, hi, _probe([]), [], "s").is_empty(), "a corridor lit from end to end has no dark zone")
	var all_dark: Array = DarkZones.plan(lo, hi, _probe([Vector2(0.0, 5000.0)]), [], "s")
	check(all_dark.size() == 1, "dark from end to end: ONE zone, not a wall of them (%d)" % all_dark.size())
	if all_dark.size() == 1:
		var w: float = float(all_dark[0]["c1"]) - float(all_dark[0]["c0"])
		check(absf(w - DarkZones.CORE_MAX) < 0.01, "…as wide as a zone may be (%.0f px)" % w)
		check(absf((float(all_dark[0]["c0"]) + float(all_dark[0]["c1"])) * 0.5 - (lo + hi) * 0.5) < DarkZones.SCAN_STEP, "…in the middle of the run")

	# two real stretches of dark between lit ones
	var stretches := [Vector2(300.0, 520.0), Vector2(800.0, 1000.0)]
	var two: Array = DarkZones.plan(lo, hi, _probe(stretches), [], "s")
	check(two.size() == 2, "two dark stretches: two zones (%d)" % two.size())
	var inside := true
	var sized := true
	for i in range(two.size()):
		var z: Dictionary = two[i]
		var st: Vector2 = stretches[i]
		inside = inside and float(z["c0"]) - DarkZones.MARGIN >= st.x - 0.5 and float(z["c1"]) + DarkZones.MARGIN <= st.y + DarkZones.SCAN_STEP + 0.5
		var w2: float = float(z["c1"]) - float(z["c0"])
		sized = sized and w2 >= DarkZones.CORE_MIN - 0.01 and w2 <= DarkZones.CORE_MAX + 0.01
	check(inside, "each zone, a margin of its soft edge either side, lies inside the dark stretch it was found in")
	check(sized, "each core is between %.0f and %.0f px" % [DarkZones.CORE_MIN, DarkZones.CORE_MAX])
	check(two.size() == 2 and float(two[0]["c0"]) < float(two[1]["c0"]), "…listed left to right")

	# a corridor's zone hangs under a sconce: the one nearest the run's middle that still lets the whole zone sit inside it
	var anch: Array = DarkZones.plan(lo, hi, _probe([Vector2(0.0, 5000.0)]), [], "s", FL.SCONCE_X, DarkZones.COUNT_MAX, DarkZones.CORRIDOR_CORE_MAX)
	check(anch.size() == 1 and absf((float(anch[0]["c0"]) + float(anch[0]["c1"])) * 0.5 - 633.0) < 0.01, "a corridor's zone is centred on the sconce nearest the middle of its dark run (%s)" % str(anch))
	check(anch.size() == 1 and absf(float(anch[0]["c1"]) - float(anch[0]["c0"]) - DarkZones.CORRIDOR_CORE_MAX) < 0.01, "…and no wider than a pocket between two doors (%.0f px)" % DarkZones.CORRIDOR_CORE_MAX)

	# too short for a core and two edges
	check(DarkZones.plan(lo, hi, _probe([Vector2(300.0, 372.0)]), [], "s").is_empty(), "a dark stretch too short for a core and a margin of edge either side is no zone")
	check(DarkZones.plan(lo, hi, _probe([Vector2(300.0, 396.0)]), [], "s").size() == 1, "...one just long enough (%.0f px) is" % (DarkZones.CORE_MIN + 2.0 * DarkZones.MARGIN))
	# an exclusion (a lift, a door) is never covered, edges included
	var excl := [Vector2(600.0, 900.0)]
	var ex: Array = DarkZones.plan(lo, hi, _probe([Vector2(0.0, 5000.0)]), excl, "s")
	var clear := not ex.is_empty()
	for z in ex:
		clear = clear and (float(z["c1"]) + DarkZones.MARGIN < 600.0 or float(z["c0"]) - DarkZones.MARGIN > 900.0)
	check(clear, "a span the zone must not cover (a lift, a doorway) is not covered, a margin of edge included (%d zones)" % ex.size())
	# a cap
	var many := [Vector2(280.0, 420.0), Vector2(560.0, 700.0), Vector2(840.0, 980.0), Vector2(1000.0, 1100.0)]
	check(DarkZones.plan(lo, hi, _probe(many), [], "s").size() <= DarkZones.COUNT_MAX, "never more than %d to a floor (four stretches offered)" % DarkZones.COUNT_MAX)
	# apart
	var near := [Vector2(300.0, 440.0), Vector2(456.0, 600.0)]
	check(DarkZones.plan(lo, hi, _probe(near), [], "s").size() == 1, "two stretches whose centres are under %.0f px apart: one zone" % DarkZones.GAP)
	# seeded
	var a: Array = DarkZones.plan(lo, hi, _probe(many), [], "seed-a")
	var b: Array = DarkZones.plan(lo, hi, _probe(many), [], "seed-a")
	check(str(a) == str(b), "the same seed plans the same zones")
	var distinct := {}
	for k in range(16):
		distinct[str(DarkZones.plan(lo, hi, _probe(many), [], "seed-%d" % k))] = true
	check(distinct.size() > 1, "…another seed may plan others (%d distinct plans of 16 seeds)" % distinct.size())
	# when: the ambient gate, by run
	var saved_run: int = WorldState.current_run
	var gate := {}
	for run in [1, 2, 3]:
		WorldState.current_run = run
		gate[run] = DarkZones.ambient_ok(12)
	WorldState.current_run = saved_run
	check(not gate[1] and not gate[2] and gate[3], "true dark is possible by night only (morning %s, afternoon %s, night %s)" % [str(gate[1]), str(gate[2]), str(gate[3])])
	# the two rules about WHEN as one pure rule (owner round 52e: "only factor into Run 3 at night"): the run is a rule of its own, not left to the ambient dial
	check(DarkZones.possible(3, true), "a zone is possible in the night run under a dark ambient")
	check(not DarkZones.possible(1, true) and not DarkZones.possible(2, true), "...in no other run, whatever the ambient: a morning or an afternoon darkened by the owner's dial would still hold none")
	check(not DarkZones.possible(3, false), "...and not on a night whose ambient is lifted out of the dark (Night Eyes)")


# --- 2. the measure ----------------------------------------------------------------------------------------------------------------------------

func _test_measure() -> void:
	print("[a zone takes light out of what is read inside it]")
	WorldState.current_run = 3                     # a zone laid by hand is still only there in the night run (see "run" below)
	var root := Node2D.new()
	add_child(root)
	var grade := CanvasModulate.new()
	grade.name = "WorldGrade"
	grade.color = Color(0.5, 0.5, 0.5)
	root.add_child(grade)
	var dz := DarkZones.new()
	dz.name = DarkZones.NODE_NAME
	dz.zones = [{"c0": 400.0, "c1": 500.0}]
	root.add_child(dz)
	await get_tree().process_frame
	var y: float = DarkZones.CORRIDOR_PROBE_Y
	var out: float = LightSense.level_at(Vector2(300.0, y), root)
	var core: float = LightSense.level_at(Vector2(450.0, y), root)
	check(absf(out - 0.5) < 0.001, "outside it the measure is the room's (%.3f)" % out)
	check(absf(core - (0.5 - DarkZones.DARKEN)) < 0.001, "inside the core it is lower by DARKEN (%.3f, was %.3f)" % [core, out])
	var rx: float = dz.ramp_at(y)
	var edge_lo: float = LightSense.level_at(Vector2(400.0 - rx * 0.8, y), root)
	var edge_hi: float = LightSense.level_at(Vector2(400.0 - rx * 0.1, y), root)
	check(edge_lo > edge_hi and edge_lo < out and edge_hi > core, "…and the edge fades in between (%.3f at the rim, %.3f near the core)" % [edge_lo, edge_hi])
	check(absf(LightSense.level_at(Vector2(400.0 - rx - 1.0, y), root) - out) < 0.001, "…and nothing past the edge")
	check(absf(LightSense.level_at(Vector2(450.0, dz.y_top - 80.0), root) - out) < 0.001 and absf(LightSense.level_at(Vector2(450.0, dz.y_bottom + 80.0), root) - out) < 0.001, "nothing above or below its band")
	grade.color = Color(0.1, 0.1, 0.1)
	check(LightSense.level_at(Vector2(450.0, y), root) == 0.0, "a dark room's reading never goes under nothing")
	grade.color = Color(0.5, 0.5, 0.5)
	dz.dispel[0] = 1.0
	check(absf(LightSense.level_at(Vector2(450.0, y), root) - out) < 0.001 and dz.core_at(Vector2(450.0, y)) == -1, "a zone a light has cleared takes nothing out and is no zone to stand in")
	dz.dispel[0] = 0.0
	check(dz.core_at(Vector2(450.0, y)) == 0 and dz.core_at(Vector2(395.0, y)) == -1 and dz.core_at(Vector2(395.0, y), 6.0) == 0, "standing in the core (and a little slack for one already in)")
	check(dz.core_at(Vector2(450.0, dz.y_top - 80.0)) == -1 and dz.core_at(Vector2(450.0, dz.y_bottom + 80.0)) == -1, "no zone to stand in far above or below its band")
	root.free()
	await get_tree().process_frame


# --- 2b. the shape -------------------------------------------------------------------------------------------------------------------------------

func _test_shape() -> void:
	print("[a zone is a soft pool: no band, no straight side, no corner]")
	WorldState.current_run = 3
	var dz := DarkZones.new()
	dz.name = DarkZones.NODE_NAME
	dz.zones = [{"c0": 400.0, "c1": 500.0}]
	add_child(dz)
	dz.set_process(false)      # (the shape alone: there is no floor here, so nothing is dark and the light would clear it)
	await get_tree().process_frame
	var c0 := 400.0
	var c1 := 500.0
	var cx := 450.0
	var yr: float = dz.y_ref()
	var lane: float = dz.probe_y
	# the plateau: full black across the core from head height down to the floor
	var plateau := true
	for x in [c0, cx, c1]:
		for y in [yr, lane, dz.y_bottom]:
			plateau = plateau and absf(dz.share_at(x, y) - 1.0) < 0.0001
	check(plateau, "the black is full across the core from head height down to the floor")
	check(yr < lane - 30.0 and yr > dz.y_top, "...and head height is above the player's (%.0f over the lane at %.0f) and under the top of the band (%.0f)" % [yr, lane, dz.y_top])
	check(dz.share_at(c0 - DarkZones.EDGE, dz.y_bottom) < 0.0001 and dz.share_at(c1 + DarkZones.EDGE, dz.y_bottom) < 0.0001, "none a full ramp past the core, either side")
	check(dz.share_at(cx, dz.y_top) < 0.0001, "none at the top of the band")
	# smooth sideways at the lane: down to nothing, never up again, no step like a band's
	var rx: float = dz.ramp_at(lane)
	var prev := 1.0
	var mono := true
	var worst := 0.0
	var x := c1
	while x <= c1 + rx + 2.0:
		var s: float = dz.share_at(x, lane)
		mono = mono and s <= prev + 0.0001
		worst = maxf(worst, prev - s)
		prev = s
		x += 1.0
	check(mono and prev < 0.0001, "sideways it falls to nothing and never rises again")
	check(worst < 0.1, "...smoothly: the biggest step between two pixels is %.3f (one of six bands was %.3f)" % [worst, 1.0 / 7.0])
	# smooth up the wall
	prev = 1.0
	mono = true
	worst = 0.0
	var y2 := yr
	while y2 >= dz.y_top - 1.0:
		var s2: float = dz.share_at(cx, y2)
		mono = mono and s2 <= prev + 0.0001
		worst = maxf(worst, prev - s2)
		prev = s2
		y2 -= 1.0
	check(mono and prev < 0.0001, "up the wall it fades to nothing by the top of the band")
	check(worst < 0.1, "...smoothly (the biggest step is %.3f)" % worst)
	# not a rectangle: a rounded, faded top and a flared foot
	check(dz.share_at(cx, dz.y_top + 6.0) < 0.2, "the top is faded away, not cut off (%.2f six px under it)" % dz.share_at(cx, dz.y_top + 6.0))
	check(dz.ramp_at(dz.y_bottom) > dz.ramp_at(yr) + 1.0, "the foot reaches further than head height (a ramp of %.1f px at the floor, %.1f at the top of the plateau)" % [dz.ramp_at(dz.y_bottom), dz.ramp_at(yr)])
	var half := func(yy: float) -> float:
		var e: float = c1
		while e < c1 + DarkZones.EDGE + 2.0 and dz.share_at(e, yy) >= 0.5:
			e += 0.25
		return e - c1
	var low: float = half.call(dz.y_bottom - 1.0)
	var high: float = half.call(yr + 1.0)
	check(low > high + 1.0, "...so a side leans in as it rises (half black %.1f px out at the floor, %.1f at head height)" % [low, high])
	# the picture is built from the shape (read back at the texels' centres)
	var pic: Image = dz._img[0]
	var agree := true
	var worst_d := 0.0
	for j in range(0, pic.get_height(), 7):
		for i in range(0, pic.get_width(), 5):
			var px: float = float(dz._tex_x[0]) + (float(i) + 0.5) * DarkZones.TEXEL
			var py: float = dz.y_top + (float(j) + 0.5) * DarkZones.TEXEL
			var d: float = absf(dz.picture_alpha(0, px, py) - dz.shade_at(c0, c1, px, py))
			worst_d = maxf(worst_d, d)
			agree = agree and d <= 1.0 / 255.0 + 0.0001
	check(agree, "the picture is drawn from the shape: every texel is within one level of it (worst %.4f)" % worst_d)
	var mid_a: float = dz.picture_alpha(0, cx, lane)
	check(mid_a >= DarkZones.CORE_ALPHA - 1.0 / 255.0 - 0.0001 and mid_a >= 0.8, "...full black where the player stands (%.3f)" % mid_a)
	check(dz.picture_alpha(0, c0 - DarkZones.GATHER - 3.0, dz.y_bottom - 2.0) == 0.0 and dz.picture_alpha(0, cx, dz.y_top + 1.0) < 0.02, "...nothing past its reach, and next to nothing at the top")
	check(dz._img.size() == 1 and dz._tex.size() == 1 and dz._tex[0] is ImageTexture, "one picture to a zone, as a texture")
	# set by hand again: the picture is built again
	dz.set_zones([{"c0": 300.0, "c1": 340.0}, {"c0": 700.0, "c1": 780.0}])
	check(dz._img.size() == 2 and dz.picture_alpha(1, 740.0, lane) >= 0.8 and dz.picture_alpha(1, 450.0, lane) == 0.0, "new zones, new pictures")
	dz.free()
	await get_tree().process_frame


# --- 2c. the second rule, as maths: a place whose view holds a true light is no place for a zone ------------------------------------------------------------

const VIEW := {"half": 170.67, "lo": 115.0, "hi": 1235.0, "off": 6.0}      # a corridor's camera: 341 px wide, hung 6 px right of the player, held between the end walls


func _test_view() -> void:
	print("[the second rule, as maths: a place whose view holds a true light is no place for a zone]")
	var mid_view: Vector2 = DarkZones.view_span(600.0, 600.0, VIEW)
	check(absf(mid_view.x - 435.33) < 0.05 and absf(mid_view.y - 776.67) < 0.05, "the view from mid-floor: the screen round the player, 6 px right of them (%s)" % str(mid_view))
	var at_left: Vector2 = DarkZones.view_span(130.0, 130.0, VIEW)
	check(absf(at_left.x - 115.0) < 0.05 and absf(at_left.y - 456.34) < 0.05, "...pinned at the left end, where the camera stops at the wall (%s)" % str(at_left))
	var at_right: Vector2 = DarkZones.view_span(1200.0, 1200.0, VIEW)
	check(absf(at_right.y - 1235.0) < 0.05 and absf(at_right.x - 893.66) < 0.05, "...and at the right end (%s)" % str(at_right))
	var core: Vector2 = DarkZones.view_span(600.0, 672.0, VIEW)
	check(absf(core.x - mid_view.x) < 0.05 and absf(core.y - 848.67) < 0.05, "a zone's whole core is seen from anywhere in it: the two ends' views together (%s)" % str(core))
	var m: float = DarkZones.VIEW_MARGIN
	check(DarkZones.view_clear(600.0, 672.0, VIEW, []), "no lights: clear")
	check(not DarkZones.view_clear(600.0, 672.0, VIEW, [700.0]), "a lamp in the middle of the view: not clear")
	check(not DarkZones.view_clear(600.0, 672.0, VIEW, [core.x + 4.0]) and not DarkZones.view_clear(600.0, 672.0, VIEW, [core.y - 4.0]), "...nor one just inside either edge")
	check(not DarkZones.view_clear(600.0, 672.0, VIEW, [core.y + m - 1.0]) and DarkZones.view_clear(600.0, 672.0, VIEW, [core.y + m + 1.0]), "...a fixture a margin past the right edge is half on the screen (in); beyond it, clear")
	check(not DarkZones.view_clear(600.0, 672.0, VIEW, [core.x - m + 1.0]) and DarkZones.view_clear(600.0, 672.0, VIEW, [core.x - m - 1.0]), "...and on the left")
	check(not DarkZones.view_clear(600.0, 672.0, VIEW, [core.y + 10.0]) and DarkZones.view_clear(600.0, 672.0, VIEW, [core.y + 40.0]) and not DarkZones.view_clear(600.0, 672.0, VIEW, [core.x - 10.0]) and DarkZones.view_clear(600.0, 672.0, VIEW, [core.x - 40.0]),
			"...in px, not only in the dial's own terms: a fixture 10 px past either edge is half on the screen (in), 40 px past is not")
	var narrow: Dictionary = {"half": 300.0, "lo": 100.0, "hi": 500.0, "off": 6.0}          # a floor 400 px wide under a screen 600 px wide: the camera sits in the middle of it
	var n1: Vector2 = DarkZones.view_span(120.0, 130.0, narrow)
	var n2: Vector2 = DarkZones.view_span(450.0, 480.0, narrow)
	check(absf(n1.x) < 0.05 and absf(n1.y - 600.0) < 0.05 and absf(n2.x) < 0.05 and absf(n2.y - 600.0) < 0.05, "a floor narrower than the screen: the camera sits in its middle, so the view is the same from anywhere (%s, %s)" % [str(n1), str(n2)])

	# the planner, given the lamps
	var lo := DarkZones.CORRIDOR_SPAN.x
	var hi := DarkZones.CORRIDOR_SPAN.y
	var dark := _probe([Vector2(0.0, 5000.0)])
	var cm := DarkZones.COUNT_MAX
	var plain: Array = DarkZones.plan(lo, hi, dark, [], "s", [], cm, DarkZones.CORE_MAX)
	check(plain.size() == 1, "(setup) a floor dark from end to end plans one zone (%d)" % plain.size())
	check(str(DarkZones.plan(lo, hi, dark, [], "s", [], cm, DarkZones.CORE_MAX, VIEW, [])) == str(plain), "a view and no lights changes nothing")
	check(str(DarkZones.plan(lo, hi, dark, [], "s", [], cm, DarkZones.CORE_MAX, VIEW, [100.0, 1200.0])) == str(plain), "...nor do lights nowhere near the zone's view (%s)" % str(plain))
	# a lamp in the middle of the one dark run: a flat's zone (no wall pockets to prefer) slides to the nearest place whose view is clear
	var lit: Array = DarkZones.plan(lo, hi, dark, [], "s", [], cm, DarkZones.CORE_MAX, VIEW, [685.0])
	var span: float = hi - lo + DarkZones.SCAN_STEP
	var core_w: float = minf(span - 2.0 * DarkZones.MARGIN, DarkZones.CORE_MAX)
	var best_x := NAN
	var best_d := INF
	var x: float = lo + DarkZones.MARGIN + core_w * 0.5 - DarkZones.SCAN_STEP * 0.5
	var x_end: float = hi + DarkZones.SCAN_STEP * 0.5 - DarkZones.MARGIN - core_w * 0.5
	while x <= x_end + 0.001:
		if DarkZones.view_clear(x - core_w * 0.5, x + core_w * 0.5, VIEW, [685.0]) and absf(x - 685.0) < best_d:
			best_d = absf(x - 685.0)
			best_x = x
		x += DarkZones.SCAN_STEP
	var lit_c: float = (float(lit[0]["c0"]) + float(lit[0]["c1"])) * 0.5 if lit.size() == 1 else NAN
	check(lit.size() == 1 and not is_nan(best_x) and absf(lit_c - best_x) < 0.01, "a lamp in the middle of the dark: the zone slides to the nearest place whose view is clear (centre %.0f; a brute-force search says %.0f)" % [lit_c, best_x])
	check(lit.size() == 1 and absf(lit_c - 685.0) > 100.0 and DarkZones.view_clear(float(lit[0]["c0"]), float(lit[0]["c1"]), VIEW, [685.0]), "...a good way from where it would have stood, and from there it does not see the lamp")
	# a corridor's zone hangs under a sconce: the nearest one whose view is clear
	var under: Array = DarkZones.plan(lo, hi, dark, [], "s", FL.SCONCE_X, cm, DarkZones.CORRIDOR_CORE_MAX, VIEW, [633.0])
	var under_c: float = (float(under[0]["c0"]) + float(under[0]["c1"])) * 0.5 if under.size() == 1 else NAN
	check(absf(under_c - 885.0) < 0.01, "a corridor, the sconce in the middle lit (633): the zone goes under the nearest other whose view is clear - 885, not 507 or 762 (%.0f)" % under_c)
	var under2: Array = DarkZones.plan(lo, hi, dark, [], "s", FL.SCONCE_X, cm, DarkZones.CORRIDOR_CORE_MAX, VIEW, [633.0, 885.0])
	var under2_c: float = (float(under2[0]["c0"]) + float(under2[0]["c1"])) * 0.5 if under2.size() == 1 else NAN
	check(absf(under2_c - 380.0) < 0.01, "...with 885 lit too, 380 (%.0f)" % under2_c)
	# nowhere clear: a lamp every 100 px along the whole floor
	var lamps: Array = []
	var lx: float = 250.0
	while lx <= 1150.0:
		lamps.append(lx)
		lx += 100.0
	check(not plain.is_empty() and DarkZones.plan(lo, hi, dark, [], "s", [], cm, DarkZones.CORE_MAX, VIEW, lamps).is_empty(), "lit lamps all along the floor, every place in sight of one: no zone at all (without the rule: %d)" % plain.size())
	# many lamp layouts: what is kept is clear of every lamp, and never over the cap
	var rng := RandomNumberGenerator.new()
	rng.seed = 5211
	var kept_clear := true
	var capped := true
	var kept_some := false
	var stretches := [Vector2(280.0, 520.0), Vector2(640.0, 760.0), Vector2(880.0, 1100.0)]
	for k in range(60):
		var xs: Array = []
		for j in range(rng.randi_range(0, 6)):
			xs.append(rng.randf_range(115.0, 1235.0))
		var got: Array = DarkZones.plan(lo, hi, _probe(stretches), [], "seed-%d" % k, [], cm, DarkZones.CORE_MAX, VIEW, xs)
		capped = capped and got.size() <= cm
		kept_some = kept_some or not got.is_empty()
		for z in got:
			kept_clear = kept_clear and DarkZones.view_clear(float(z["c0"]), float(z["c1"]), VIEW, xs)
	check(kept_clear and capped and kept_some, "60 lamp layouts over three dark stretches: every zone kept sees no lamp, never more than %d, and some are kept" % cm)


# --- 2d. what a true light source is ------------------------------------------------------------------------------------------------------------------

func _test_true_lights() -> void:
	print("[what a true light source is]")
	var host := Node2D.new()
	add_child(host)
	var mk := func(energy: float, scale: float, col: Color) -> PointLight2D:
		var l := PointLight2D.new()
		l.texture = FL.light_texture()
		l.energy = energy
		l.texture_scale = scale
		l.color = col
		host.add_child(l)
		return l
	var sconce: PointLight2D = mk.call(1.9, 0.62, FL.WARM)
	check(DarkZones.is_true_light(sconce), "a working sconce is a true light source")
	sconce.enabled = false
	check(not DarkZones.is_true_light(sconce), "...a lamp that is off is not")
	sconce.enabled = true
	sconce.visible = false
	check(not DarkZones.is_true_light(sconce), "...nor one that is hidden (a dead sconce)")
	sconce.visible = true
	var weak: PointLight2D = mk.call(0.05, 0.62, FL.WARM)
	check(not DarkZones.is_true_light(weak), "...nor one too weak to lift a spot out of the dark by itself (%.2f of light)" % (0.05 * LightSense.lum(FL.WARM)))
	weak.set_meta(DarkZones.DESIGN_META, 1.9)
	check(DarkZones.is_true_light(weak), "...but a failing tube blinking off this instant is still a lamp: it is read at the energy it was made with")
	var cut: PointLight2D = mk.call(1.2, 0.42, FL.WARM)
	cut.enabled = false
	check(not DarkZones.is_true_light(cut), "a lamp that is switched off is not a true light")
	cut.set_meta(DarkZones.DESIGN_META, 1.2)
	check(not DarkZones.is_true_light(cut), "...a design energy does not keep it one: a lamp that is off for good (a test's lights-out, a dead one) is off")
	cut.set_meta(DarkZones.CUTOUT_META, true)
	check(DarkZones.is_true_light(cut), "...but a flat's lamp whose wiring is CUTTING IT OUT for a moment (the light disabled, made at 1.2) is still a lamp: the zone does not come and go with the wiring")
	cut.visible = false
	check(not DarkZones.is_true_light(cut), "...unless the fixture itself is gone (hidden)")
	var glint: PointLight2D = mk.call(1.0, 0.05, Color(1.0, 1.0, 1.0))
	check(not DarkZones.is_true_light(glint), "...a glint lights nothing round it (reach %.0f px)" % LightSense.reach_of(glint))
	var exit_sign: PointLight2D = mk.call(0.4, 0.2, Color(0.45, 1.0, 0.6))
	check(not DarkZones.is_true_light(exit_sign), "...nor does an exit sign's pinprick (reach %.1f px, under LightSense's %.0f)" % [LightSense.reach_of(exit_sign), LightSense.MIN_REACH])
	var aura: PointLight2D = mk.call(1.9, 0.62, FL.WARM)
	aura.name = "PlayerAura"
	check(not DarkZones.is_true_light(aura), "...the player's own aura is how they see, not a light to be seen by")
	var win: PointLight2D = mk.call(1.9, 0.62, Color(0.48, 0.64, 1.0))
	win.set_meta(DarkZones.WINDOW_META, true)
	check(not DarkZones.WINDOWS_COUNT and not DarkZones.is_true_light(win), "...nor is moonlight through a window (the rule as built: windows do not count)")
	var fire: PointLight2D = mk.call(0.5, 0.8, Color(1.0, 0.6, 0.25))
	check(DarkZones.is_true_light(fire), "a fire is")
	fire.energy = 0.2
	check(not DarkZones.is_true_light(fire), "...a dying one stops being one (%.2f of light)" % (0.2 * LightSense.lum(fire.color)))
	var lava: PointLight2D = mk.call(0.55, 0.26, Color(1.0, 0.45, 0.3))
	check(DarkZones.is_true_light(lava), "a lit lava lamp is (reach %.0f px)" % LightSense.reach_of(lava))
	var other: Node2D = Node2D.new()
	host.add_child(other)
	check(not DarkZones.is_true_light(other) and not DarkZones.is_true_light(null), "a node that is not a light, and no node, are not lights")
	# a light freed since the list of lights was gathered (the list is kept for 0.4 s) is skipped, never asked about
	var gone: PointLight2D = mk.call(1.9, 0.62, FL.WARM)
	LightSense.forget(host)
	var listed: Array = DarkZones.true_light_xs(host)               # gathers the list, with `gone` in it
	gone.free()
	var relisted: Array = DarkZones.true_light_xs(host)             # the kept list still holds the freed light
	check(relisted.size() == listed.size() - 1 and listed.size() >= 1, "a lamp freed while the list of lights is still kept is skipped, not asked about (%d true lights, then %d)" % [listed.size(), relisted.size()])
	host.free()
	# where a light stands is read in its scene's own x, wherever the scene is
	var shifted := Node2D.new()
	add_child(shifted)
	shifted.position = Vector2(500.0, 0.0)
	var sl := PointLight2D.new()
	sl.texture = FL.light_texture()
	sl.energy = 1.9
	sl.texture_scale = 0.62
	sl.color = FL.WARM
	shifted.add_child(sl)
	sl.position = Vector2(300.0, 0.0)
	var sxs: Array = DarkZones.true_light_xs(shifted)
	check(sxs.size() == 1 and absf(float(sxs[0]) - 300.0) < 0.01, "a lamp at 300 of a scene lying 500 along is at 300, in the scene's own x (%s)" % str(sxs))
	shifted.free()


# --- 2e. Run 3 only ---------------------------------------------------------------------------------------------------------------------------------------

func _test_run() -> void:
	print("[zones are for Run 3, the night, and for no other]")
	var saved_run: int = WorldState.current_run
	var seen := {}
	for run in [1, 2, 3]:
		WorldState.current_run = run
		var root := Node2D.new()
		add_child(root)
		var grade := CanvasModulate.new()
		grade.name = "WorldGrade"
		grade.color = Color(0.1, 0.1, 0.1)             # dark enough that no light on the zone clears it (a dark night's ambient is lower still)
		root.add_child(grade)
		var dz := DarkZones.new()
		dz.name = DarkZones.NODE_NAME
		dz.zones = [{"c0": 400.0, "c1": 500.0}]
		root.add_child(dz)
		await _pframes(3)
		var y: float = DarkZones.CORRIDOR_PROBE_Y
		seen[run] = {"active": DarkZones.active(), "core": dz.core_at(Vector2(450.0, y)), "taken": DarkZones.darkening_at(root, Vector2(450.0, y)), "left": dz.left_of(0),
				"avail": dz.avail, "drawn": dz._drawn_avail, "level": LightSense.level_at(Vector2(450.0, y), root)}
		root.free()
		await get_tree().process_frame
	WorldState.current_run = 2
	var root_b := Node2D.new()
	add_child(root_b)
	var dz_b := DarkZones.new()
	dz_b.name = DarkZones.NODE_NAME
	root_b.add_child(dz_b)
	dz_b.set_zones([{"c0": 400.0, "c1": 500.0}])
	check(dz_b.avail == 0.0 and dz_b._drawn_avail == 0.0 and dz_b.left_of(0) == 0.0, "a zone laid by hand in run 2 (set_zones) starts gone: avail %.2f, drawn %.2f" % [dz_b.avail, dz_b._drawn_avail])
	root_b.free()
	WorldState.current_run = saved_run
	for run in [1, 2]:
		var v: Dictionary = seen[run]
		check(not v["active"] and int(v["core"]) == -1 and float(v["taken"]) == 0.0 and float(v["left"]) == 0.0 and float(v["avail"]) == 0.0 and float(v["drawn"]) == 0.0 and absf(float(v["level"]) - 0.1) < 0.001,
				"run %d: a zone laid by hand does nothing - none to stand in, none of its darkness in the measure, none of it drawn (%s)" % [run, str(v)])
	var v3: Dictionary = seen[3]
	check(v3["active"] and int(v3["core"]) == 0 and absf(float(v3["taken"]) - DarkZones.DARKEN) < 0.001 and float(v3["left"]) == 1.0 and float(v3["avail"]) == 1.0 and float(v3["level"]) == 0.0,
			"run 3: the same zone is there (%s)" % str(v3))
	# a real night floor: the readers follow the run
	var bf: Node = await _corridor(3)
	var p = bf.get_node("Player")
	_lights_out(bf)
	var dz2: DarkZones = await _replan_dark(bf)
	check(dz2 != null and dz2.zones.size() == 1, "(setup) a night floor with its lights out has one zone")
	if dz2 == null or dz2.zones.is_empty():
		await _finish(bf)
		return
	var cx: float = (float(dz2.zones[0]["c0"]) + float(dz2.zones[0]["c1"])) * 0.5
	p.global_position = Vector2(cx, 386.0)
	await _seconds(0.5)
	check(DarkZones.zone_under(p) == 0 and DarkZones.darkening_at(bf, p.global_position) > 0.1, "(setup) run 3: standing in the zone")
	WorldState.current_run = 2
	check(DarkZones.zone_under(p) == -1 and DarkZones.darkening_at(bf, p.global_position) == 0.0 and dz2.left_of(0) == 0.0, "the same floor read as run 2: no zone under the player, none of its darkness in the measure")
	await _seconds(1.0)
	check(dz2.avail == 0.0 and dz2._drawn_avail == 0.0, "...and its picture is gone (avail %.2f, drawn %.2f)" % [dz2.avail, dz2._drawn_avail])
	WorldState.current_run = 3
	await _seconds(1.2)
	check(dz2.avail == 1.0 and DarkZones.zone_under(p) == 0, "...and back to run 3 it returns")
	await _finish(bf)


# --- 2f. the second rule, played: a true light that comes into view takes the zone away --------------------------------------------------------------------

func _test_gate() -> void:
	print("[the second rule, played: a true light in view takes the zone away, and gives it back]")
	var bf: Node = await _corridor(3)
	var p = bf.get_node("Player")
	var ds := p.get_node("DarkSpot") as DarkSpot
	_lights_out(bf)
	for n in get_tree().get_nodes_in_group(InteractArbiter.GROUP):
		if is_instance_valid(n) and n != ds and String(n.name).begins_with("Body_"):
			n.queue_free()
	var dz: DarkZones = await _replan_dark(bf)
	check(dz != null and dz.zones.size() == 1, "(setup) a night floor with its lights out has one zone")
	if dz == null or dz.zones.is_empty():
		await _finish(bf)
		return
	var cx: float = (float(dz.zones[0]["c0"]) + float(dz.zones[0]["c1"])) * 0.5
	p.global_position = Vector2(cx, 386.0)
	await _seconds(0.8)
	Stealth.forget_light(p)
	var view: Vector2 = dz.camera_view()
	check(not is_nan(view.x) and view.x < cx and cx < view.y and absf((view.y - view.x) - 341.33) < 1.0, "(setup) the camera's view is read: %.0f px wide, round the player (%s)" % [view.y - view.x, str(view)])
	# the view the planner works with IS the camera's: the same half-width, the same limits, and the same view from the same place
	var cam := p.get_node("Camera2D") as Camera2D
	var pv: Dictionary = DarkZones.corridor_view(bf)
	var vw: float = get_viewport().get_visible_rect().size.x
	check(not pv.is_empty() and absf(float(pv["half"]) - vw / cam.zoom.x * 0.5) < 0.05 and absf(float(pv["lo"]) - float(cam.limit_left)) <= 1.0 and absf(float(pv["hi"]) - float(cam.limit_right)) <= 1.0,
			"the view a corridor's zones are planned against is the live camera's (half %s, limits %s..%s; the camera's %.2f, %d..%d)" % [str(pv.get("half")), str(pv.get("lo")), str(pv.get("hi")), vw / cam.zoom.x * 0.5, cam.limit_left, cam.limit_right])
	var views_agree := true
	var detail := ""
	for px in [270.0, 600.0, 1090.0]:
		p.global_position = Vector2(px, 386.0)
		await _seconds(0.3)
		var real: Vector2 = dz.camera_view()
		var pred: Vector2 = DarkZones.view_span(px, px, pv)
		detail += " %.0f: camera %.0f..%.0f planner %.0f..%.0f;" % [px, real.x, real.y, pred.x, pred.y]
		views_agree = views_agree and absf(real.x - pred.x) < 1.5 and absf(real.y - pred.y) < 1.5
	check(views_agree, "...from mid-floor and pinned at either end, the camera shows what the planner says it does:%s" % detail)
	p.global_position = Vector2(cx, 386.0)
	await _seconds(0.6)
	Stealth.forget_light(p)
	view = dz.camera_view()
	var aura := p.get_node_or_null("PlayerAura") as PointLight2D
	check(aura != null and aura.enabled and aura.is_visible_in_tree() and not DarkZones.is_true_light(aura), "(setup) the player's own aura is on, and in view, all along - and is not a true light")
	check(not dz.light_in_view() and dz.avail == 1.0 and DarkZones.zone_under(p) == 0 and ds.interact_ready(), "no true light in view: the zone is there and the cue is offered")

	# a lit lamp comes into view: the dark place stays exactly as dark (owner round 77: "I don't like how the darkness appears out of nowhere when you get close"), only the cue goes
	var lamp := _lamp(bf, Vector2(view.x + 40.0, 298.0), 1.9)
	lamp.texture_scale = 0.35                     # a pool 45 px across: it does not reach the zone
	LightSense.forget(bf)
	check(DarkZones.is_true_light(lamp) and LightSense.cookie_at(lamp, Vector2(cx, 386.0)) == 0.0 and LightSense.level_at(Vector2(cx, 386.0), bf, p) < 0.1, "(setup) a lit lamp 40 px inside the left edge of the screen, its pool nowhere near the zone")
	var st := {"low": 1.0}
	await _watch(1.3, func(): st["low"] = minf(float(st["low"]), dz.drawn_strength(0)))
	check(dz.light_in_view() and float(st["low"]) == 1.0, "a true light on the screen and none of it on the zone: the black does not move (never under %.2f)" % float(st["low"]))
	Stealth.forget_light(p)
	check(DarkZones.zone_under(p) == 0 and DarkZones.darkening_at(bf, Vector2(cx, 386.0)) > 0.0 and not ds.interact_ready() and ds.prompt_text() == "", "...the dead's sight still reads its darkness; the cue is not offered")
	lamp.free()
	LightSense.forget(bf)
	await _seconds(0.5)
	Stealth.forget_light(p)
	check(not dz.light_in_view() and ds.interact_ready() and dz.drawn_strength(0) == 1.0, "the lamp gone from view: the cue is back")
	# walking the whole floor past it: wherever they stand, what is drawn is the same
	var strengths := {}
	for wx in [cx - 260.0, cx - 160.0, cx - 80.0, cx, cx + 80.0, cx + 160.0, cx + 260.0]:
		p.global_position = Vector2(clampf(wx, 150.0, 1200.0), 386.0)
		await _seconds(0.25)
		strengths[snappedf(dz.drawn_strength(0), 0.01)] = true
	check(strengths.keys() == [1.0], "walked up to from both sides it never fades in or out (%s)" % str(strengths.keys()))
	check(dz.picture_alpha(0, float(dz.zones[0]["c0"]) - DarkZones.EDGE - 10.0, 400.0) > 0.03 and dz.shape_at(float(dz.zones[0]["c0"]), float(dz.zones[0]["c1"]), float(dz.zones[0]["c0"]) - DarkZones.EDGE - 10.0, 400.0) == 0.0, "...and the night thickens toward it before it begins")
	p.global_position = Vector2(cx, 386.0)
	await _seconds(0.6)
	Stealth.forget_light(p)

	# at the screen's edge: a fixture half on it is in view, one well past it is not (in px, so the dial itself is held to a sensible value)
	var edge := _lamp(bf, Vector2(view.y + 40.0, 298.0), 1.9)
	edge.texture_scale = 0.35
	LightSense.forget(bf)
	await _seconds(1.0)
	check(not dz.light_in_view() and ds.interact_ready(), "a lamp 40 px past the right edge of the screen is not in view: the cue stays")
	edge.global_position = Vector2(view.y + 10.0, 298.0)
	LightSense.forget(bf)
	await _seconds(1.0)
	check(dz.light_in_view() and not ds.interact_ready(), "...10 px past it, it is half on the screen: the cue goes")
	edge.set_meta(DarkZones.WINDOW_META, true)
	LightSense.forget(bf)
	await _seconds(1.0)
	check(not dz.light_in_view() and ds.interact_ready(), "...the same light as a WINDOW's (moonlight) is not a true light: the cue is there")
	edge.remove_meta(DarkZones.WINDOW_META)
	edge.energy = 0.05
	edge.set_meta(DarkZones.DESIGN_META, 1.9)
	LightSense.forget(bf)
	await _seconds(1.0)
	check(dz.light_in_view() and not ds.interact_ready(), "a lamp blinking off (0.05) but made at 1.9 is still a lamp: the cue is kept away, so it does not flash in and out with the tube")
	edge.remove_meta(DarkZones.DESIGN_META)
	LightSense.forget(bf)
	await _seconds(1.0)
	check(not dz.light_in_view() and ds.interact_ready(), "...with no design energy, 0.05 is too weak to be one")
	edge.free()
	LightSense.forget(bf)
	# and the left edge likewise
	var west := _lamp(bf, Vector2(view.x - 40.0, 298.0), 1.9)
	west.texture_scale = 0.35
	LightSense.forget(bf)
	await _seconds(1.0)
	check(not dz.light_in_view() and ds.interact_ready(), "a lamp 40 px past the left edge of the screen is not in view: the cue stays")
	west.global_position = Vector2(view.x - 10.0, 298.0)
	LightSense.forget(bf)
	await _seconds(1.0)
	check(dz.light_in_view() and not ds.interact_ready(), "...10 px past it, it is half on the screen: the cue goes")
	west.free()
	LightSense.forget(bf)
	await _seconds(1.0)

	# the player's own torch is a true light in view
	WorldState.inventory.clear()
	var inst := ItemInstance.new()
	inst.setup("015")
	WorldState.inventory.append(inst)
	HUD.selected_slot = 0
	p.use_item(0)
	await _seconds(1.3)
	check(p.torch_lit() and dz.light_in_view() and not ds.interact_ready(), "the player's own torch is a true light in view: lit, it takes the cue away")
	p.use_item(0)
	await _seconds(1.3)
	check(not p.torch_lit() and not dz.light_in_view() and ds.interact_ready(), "...put out, the cue is back")

	# arriving where a light is in view: the dark is as it stands from the first frame
	var arrival := _lamp(bf, Vector2(view.x + 60.0, 298.0), 1.9)
	arrival.texture_scale = 0.35
	LightSense.forget(bf)
	dz.free()
	await get_tree().process_frame
	var fresh := DarkZones.new()
	fresh.name = DarkZones.NODE_NAME
	bf.add_child(fresh)
	fresh.set_zones([{"c0": cx - 40.0, "c1": cx + 40.0}])
	await _pframes(2)
	check(fresh.drawn_strength(0) == 1.0, "a floor arrived on with a lamp in view shows its dark at once, whole (%.2f)" % fresh.drawn_strength(0))
	arrival.free()
	await _finish(bf)


# --- 2g. fire: a true light source, burning from the moment the floor is built ----------------------------------------------------------------------------------

func _test_fires() -> void:
	print("[fire: a true light source, burning from the moment the floor is built]")
	WorldState.dev_seed = 20261020
	WorldState.new_game()
	WorldState.dev_seed = 0
	WorldState.current_run = 3
	WorldState.is_scavenge_mode = false
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = true
	WorldState.dev_survivors = 0
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE2           # floor 14 a blaze, 13 and 15 a small fire each
	WorldState.dev_fire_origin = 14
	for f in [13, 14]:
		WorldState.current_floor = f
		WorldState.seed_floor_door_states(f)
		var bf = load("res://scenes/building_floors.tscn").instantiate()
		add_child(bf)                                          # (no frame has run yet: the glows must be burning already, for the zones are laid as the floor is built)
		var field = bf._fire_field
		var lit := 0
		var all_true := true
		if field != null:
			for l in field._fire_lights:
				if l.energy > 0.0:
					lit += 1
					all_true = all_true and DarkZones.is_true_light(l)
		check(field != null and field.any_burning() and lit >= 1 and all_true, "floor %d on fire: %d of its glows are lit the moment the floor is built, each a true light source" % [f, lit])
		await get_tree().physics_frame
		LightSense.forget(bf)
		var dz := DarkZones.of(bf)
		var xs: Array = DarkZones.true_light_xs(bf)
		var view: Dictionary = DarkZones.corridor_view(bf)
		var clear := dz != null
		if dz != null:
			for z in dz.zones:
				clear = clear and DarkZones.view_clear(float(z["c0"]), float(z["c1"]), view, xs)
		check(clear, "...and none of its dark zones is laid in sight of a flame or a lamp (%d zones, %d true lights)" % [0 if dz == null else dz.zones.size(), xs.size()])
		bf.free()
		await get_tree().process_frame
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	WorldState.dev_fire_origin = -1
	WorldState.god_mode = false


# --- 3. the scenes ------------------------------------------------------------------------------------------------------------------------------

func _test_scenes() -> void:
	print("[where zones are: night floors only]")
	for run in [1, 2]:
		var bf: Node = await _corridor(run)
		check(DarkZones.of(bf) == null, "run %d (%s): no true dark on a floor this lit" % [run, "morning" if run == 1 else "afternoon"])
		await _finish(bf)
	# the Night Eyes upgrade lifts the night's dark: the same floor, the same seed - a node on the plain night, none for someone who bought sight in the dark
	var plain: Node = await _corridor(3, 12, 20261020)
	check(DarkZones.of(plain) != null and DarkZones.ambient_ok(WorldState.current_floor), "(setup) a plain night floor holds the zones' node (ambient %.3f, a true dark under %.2f)" % [LightSense.lum(WorldState.ambient_color(WorldState.current_floor)), DarkZones.LEVEL_MAX])
	await _finish(plain)
	var eyed: Node = await _corridor(3, 12, 20261020, 2)
	var eyed_amb: float = LightSense.lum(WorldState.ambient_color(WorldState.current_floor))
	check(eyed_amb > DarkZones.LEVEL_MAX and DarkZones.of(eyed) == null, "the same floor under two Night Eyes (ambient %.2f, over the %.2f a true dark takes): no node, no zone to hide in" % [eyed_amb, DarkZones.LEVEL_MAX])
	await _finish(eyed)
	var bf3: Node = await _corridor(3)
	var dz := DarkZones.of(bf3)
	var count: int = 0 if dz == null else dz.zones.size()
	check(count <= DarkZones.COUNT_MAX, "a real night floor: at most %d zones (%d)" % [DarkZones.COUNT_MAX, count])
	var ok := true
	if dz != null:
		for z in dz.zones:
			var lo: float = float(z["c0"]) - DarkZones.MARGIN
			var hi: float = float(z["c1"]) + DarkZones.MARGIN
			ok = ok and lo >= DarkZones.CORRIDOR_SPAN.x - 1.0 and hi <= DarkZones.CORRIDOR_SPAN.y + 1.0
			ok = ok and LightSense.level_at(Vector2((float(z["c0"]) + float(z["c1"])) * 0.5, DarkZones.CORRIDOR_PROBE_Y), bf3, bf3.get_node("Player")) <= LightSense.DARK
	check(ok, "…each inside the corridor's span and really dark at its centre")
	# with every light out the one long dark run makes one zone
	_lights_out(bf3)
	var forced: DarkZones = await _replan_dark(bf3)
	check(forced != null and forced.zones.size() == 1, "the floor's lights all out: one zone (%d)" % (0 if forced == null else forced.zones.size()))
	# its look
	if forced != null:
		check(forced.z_index > 1, "it is drawn ABOVE the actors (z %d over their 1): whoever steps in is swallowed" % forced.z_index)
		var mat := forced.material as CanvasItemMaterial
		check(mat != null and mat.light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED, "…unshaded, so the aura and the lamps cannot lift it")
		check(forced.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "…drawn smooth (linear filtering: a texel is two world pixels and must not show as a block on screen, or the soft edge is steps again)")
		var mid_f: float = (float(forced.zones[0]["c0"]) + float(forced.zones[0]["c1"])) * 0.5
		var a_f: float = forced.picture_alpha(0, mid_f, DarkZones.CORRIDOR_PROBE_Y)
		check(DarkZones.CORE_ALPHA >= 0.8 and a_f >= 0.8, "…black enough to read against the night (%.2f of black where they would stand)" % a_f)
	await _finish(bf3)
	# the corridor does build them: ten real night floors from a fixed seed (the same lamps every time the test is run), and the second rule is at work on them
	var with_zone := 0
	var dropped := 0
	var seen_clear := true
	var lamps_n := 0
	var lamps_bad := 0
	var windows_n := 0
	var windows_true := 0
	var beams_n := 0
	var beams_true := 0
	for fl in [3, 4, 5, 6, 8, 9, 12, 14, 17, 21]:
		var bfx: Node = await _corridor(3, fl, 20261020)
		var dzx := DarkZones.of(bfx)
		var fls = bfx.get_node_or_null("FloorLighting")
		if fls != null:
			var sconce_lights := {}
			for e in fls._lamps:                              # every working sconce carries the energy it was made with: a tube that blinks is still a lamp
				sconce_lights[e["light"]] = true
				lamps_n += 1
				if not e["light"].has_meta(DarkZones.DESIGN_META):
					lamps_bad += 1
			for c in fls.get_children():                      # the rest of the floor lighting's lights that burn are the stairwell windows' pools: moonlight
				if c is PointLight2D and (c as PointLight2D).visible and not sconce_lights.has(c):
					windows_n += 1
					if DarkZones.is_true_light(c):
						windows_true += 1
		for bl in bfx.find_children("*", "PointLight2D", true, false):                  # and the shafts of light through them
			var bpar = bl.get_parent()
			if bpar != null and bpar.get_script() != null and String(bpar.get_script().resource_path).get_file() == "window_beam.gd":
				beams_n += 1
				if DarkZones.is_true_light(bl):
					beams_true += 1
		if dzx != null:
			if not dzx.zones.is_empty():
				with_zone += 1
			LightSense.forget(bfx)
			var lamps_x: Array = DarkZones.true_light_xs(bfx)
			var pview: Dictionary = DarkZones.corridor_view(bfx)
			for z in dzx.zones:
				seen_clear = seen_clear and DarkZones.view_clear(float(z["c0"]), float(z["c1"]), pview, lamps_x)
			var kept: int = dzx.zones.size()
			dzx._plan_from["view"] = {}                  # the same floor planned as it was before the second rule
			dzx.replan()
			if kept < dzx.zones.size():
				dropped += 1
		await _finish(bfx)
	check(with_zone >= 3, "a real night corridor is given its zones: %d of ten floors have one" % with_zone)
	check(seen_clear, "...none of them sees a true light from where it stands")
	check(dropped >= 3, "...and the second rule is doing something on real floors: it took zones off %d of those ten" % dropped)
	check(lamps_n >= 10 and lamps_bad == 0, "every working sconce of those floors (%d) carries the energy it was made with, so one that blinks is still a lamp (%d that do not)" % [lamps_n, lamps_bad])
	check(windows_n >= 5 and windows_true == 0, "...the stairwell windows' pools (%d) are moonlight, not true lights (%d that are)" % [windows_n, windows_true])
	check(beams_n >= 5 and beams_true == 0, "...and so are the shafts of light through them (%d, %d that are not)" % [beams_n, beams_true])
	# the lobby: the light through its doors is the day's, not a lamp
	WorldState.current_floor = 0
	var lobby = load("res://scenes/lobby.tscn").instantiate()
	add_child(lobby)
	await get_tree().physics_frame
	var spill := lobby.find_child("ExitSpill", true, false) as PointLight2D
	var exit_beam: Node = lobby.find_child("ExitBeam", true, false)
	var exit_true := 0
	if exit_beam != null:
		for bl in exit_beam.find_children("*", "PointLight2D", true, false):
			if DarkZones.is_true_light(bl):
				exit_true += 1
	check(spill != null and exit_beam != null and spill.energy > 0.0 and not DarkZones.is_true_light(spill) and exit_true == 0, "the lobby's light through its doors (the spill on the marble, the shaft) is the day's, not a lamp")
	lobby.free()
	await get_tree().process_frame
	# the title screen's hall is left exactly as approved
	var saved_run: int = WorldState.current_run
	WorldState.current_run = 3
	var hall := Node2D.new()
	add_child(hall)
	var fl = FL.new()
	fl.classic = true
	hall.add_child(fl)
	fl.setup(12)
	await get_tree().process_frame
	check(DarkZones.of(hall) == null, "the title hall (classic lamps) gets no zone, whatever the run")
	hall.free()
	WorldState.current_run = saved_run
	await get_tree().process_frame


# --- 4. the cue -----------------------------------------------------------------------------------------------------------------------------------

func _test_cue() -> void:
	print("[the cue shows inside a zone, and nowhere else in the dark]")
	var bf: Node = await _corridor(3)
	var p = bf.get_node("Player")
	var ds := p.get_node("DarkSpot") as DarkSpot
	_lights_out(bf)
	for n in get_tree().get_nodes_in_group(InteractArbiter.GROUP):
		if is_instance_valid(n) and n != ds and String(n.name).begins_with("Body_"):
			n.queue_free()                       # a body nearer than the dark outranks it for the press (InteractArbiter): not the subject here
	var dz: DarkZones = await _replan_dark(bf)
	check(dz != null and dz.zones.size() == 1, "(setup) a night floor with its lights out has one zone")
	var cx: float = (float(dz.zones[0]["c0"]) + float(dz.zones[0]["c1"])) * 0.5
	var outside_x: float = 507.0           # between doors 444 and 570, dark like the rest and nothing like a zone
	# THE OWNER'S COMPLAINT, as a regression: in the dark but not in a zone, crouched, with one of the dead 100 px off, nothing is offered
	p.global_position = Vector2(outside_x, 386.0)
	p.is_crouching = true
	var z1 = _zombie(bf, outside_x + 100.0)
	z1.set_physics_process(false)
	await _pframes(8)
	Stealth.forget_light(p)
	check(Stealth.in_the_dark(p) and Stealth.wants_hiding(p), "(setup) outside the zone it is dark, they are crouched and one of the dead is up and near")
	check(not ds.interact_ready() and ds.prompt_text() == "", "…and the dark offers NOTHING there (it used to, on every dark step of the night)")
	z1.free()
	# inside the zone: the cue, standing, nobody about
	p.is_crouching = false
	p.global_position = Vector2(cx, 386.0)
	await _pframes(8)
	Stealth.forget_light(p)
	check(Stealth.in_the_dark(p) and DarkZones.zone_under(p) == 0, "(setup) in the zone, standing, nobody near")
	check(ds.interact_ready() and "Darkness" in ds.prompt_text() and "Hide" in ds.prompt_text(), "inside the zone the prompt shows with nobody near and no crouch (%s)" % ds.prompt_text())
	# the player's own aura is how THEY see: it does not light the zone they stand in
	await _seconds(0.5)
	check(dz.dispel[0] == 0.0, "the player's own light does not clear the zone they stand in (dispel %.3f)" % float(dz.dispel[0]))
	var aura := p.get_node_or_null("PlayerAura") as PointLight2D
	check(aura != null and aura.enabled and aura.is_visible_in_tree(), "(setup) the player carries a lit aura")
	if aura != null:
		var aura_e: float = aura.energy
		aura.energy = 3.0                                     # Night Eyes widens it a great deal: a light that bright, on a lamp, would clear the zone twice over
		LightSense.forget(bf)
		var on_centre: float = LightSense.contribution(aura, Vector2(cx, dz.probe_y))
		await _seconds(0.5)
		check(on_centre > DarkZones.DISPEL_TO and dz.dispel[0] == 0.0 and ds.interact_ready(), "...not even a very bright one: it would put %.2f on the zone's centre, and the zone is not cleared (dispel %.3f)" % [on_centre, float(dz.dispel[0])])
		aura.energy = aura_e
		LightSense.forget(bf)
		await _seconds(0.3)
	# at a run through it, nothing flashes up
	p.is_running = true
	check(not ds.offered_to(p), "sprinting through it offers nothing")
	p.is_running = false
	# the border: one already inside stays inside a little past the core, so the cue does not flicker; one outside must be in the core
	var c1x: float = float(dz.zones[0]["c1"])
	p.global_position = Vector2(c1x + DarkSpot.SLACK * 0.5, 386.0)
	Stealth.forget_light(p)
	check(ds.offered_to(p), "just past the core, having been inside: still offered (the cue does not flicker at the border)")
	p.global_position = Vector2(c1x + DarkSpot.SLACK + 8.0, 386.0)
	Stealth.forget_light(p)
	check(not ds.offered_to(p), "...but not further out than that")
	p.global_position = Vector2(c1x + DarkSpot.SLACK * 0.5, 386.0)
	Stealth.forget_light(p)
	check(not ds.offered_to(p), "...and from outside, just past the core is not yet in it")
	p.global_position = Vector2(cx, 386.0)
	await _pframes(8)
	Stealth.forget_light(p)
	# a lit torch is a light in the dark: no hiding
	WorldState.inventory.clear()
	var inst := ItemInstance.new()
	inst.setup("015")
	WorldState.inventory.append(inst)
	HUD.selected_slot = 0
	p.use_item(0)
	await _pframes(6)
	check(p.torch_lit() and not ds.interact_ready() and ds.prompt_text() == "", "with the torch lit there is no hiding in a zone either")
	p.use_item(0)
	await _pframes(6)
	check(not p.torch_lit() and ds.interact_ready(), "torch off: the zone is a hiding place again")
	# something else that answers the press takes it, and the dark says nothing
	var other := _Answerer.new()
	bf.add_child(other)
	other.global_position = Vector2(cx + 200.0, 419.0)
	await _pframes(8)
	check(InteractArbiter.beaten(ds) and ds.prompt_text() == "", "a door would take the press: the cue is not shown for a press that would open the door")
	other.free()
	await _pframes(8)
	check(ds.prompt_text() != "", "…alone, it shows again")
	# one press in, one press out
	await _tap("interact")
	check(p.hide_spot == ds and Stealth.conceal_of(p) == Stealth.HIDDEN, "one press of [interact]: hidden in the zone")
	await _pframes(20)
	check("Come out" in ds.prompt_text(), "…and the prompt says how to come out (%s)" % ds.prompt_text())
	await _seconds(0.3)
	await _tap("interact")
	check(p.hide_spot == null, "one more press: out")
	await _frames(20)
	# a light on the zone clears it, and the cue with it
	var lamp := _lamp(bf, Vector2(cx, 330.0), 1.8)
	await _seconds(1.3)
	check(dz.dispel[0] > 0.9 and dz.core_at(Vector2(cx, 386.0)) == -1, "a lamp on a zone clears it (dispel %.2f)" % float(dz.dispel[0]))
	check(float(dz._drawn[0]) > 0.9 and dz.drawn_strength(0) < 0.1, "...and the picture lightens with it (drawn %.2f cleared, %.2f of it on screen): the rules and the picture say the same" % [float(dz._drawn[0]), dz.drawn_strength(0)])
	check(not ds.interact_ready() and ds.prompt_text() == "", "…and there is nothing to hide in")
	lamp.free()
	LightSense.forget(bf)
	await _seconds(1.3)
	Stealth.forget_light(p)
	check(dz.dispel[0] < 0.1 and ds.interact_ready(), "the lamp gone, the black comes back (dispel %.2f) and so does the cue" % float(dz.dispel[0]))
	check(float(dz._drawn[0]) < 0.1 and dz.drawn_strength(0) > 0.9, "...and the picture goes black again (drawn %.2f cleared, %.2f of it on screen)" % [float(dz._drawn[0]), dz.drawn_strength(0)])
	# a light OUT of view whose pool still reaches the zone clears it too, and the picture follows: only the zone's own reading of the light acts (the screen rule is about where a light STANDS)
	var far_view: Vector2 = dz.camera_view()
	var far_lamp := _lamp(bf, Vector2(far_view.y + 60.0, 298.0), 1.0)
	far_lamp.texture_scale = 6.0                              # a big pool: its source is off the right edge of the screen, its light still falls on the zone
	var far_unit: float = LightSense.cookie_at(far_lamp, Vector2(cx, 386.0))
	far_lamp.energy = 2.0 / maxf(far_unit, 0.0001)
	LightSense.forget(bf)
	await _seconds(1.3)
	check(DarkZones.is_true_light(far_lamp) and not dz.light_in_view() and dz.avail == 1.0, "(setup) a true light standing 60 px past the right edge of the screen (%.0f): not in view, so the screen rule leaves the zone alone (avail %.2f)" % [far_view.y, dz.avail])
	check(far_unit > 0.0 and dz.dispel[0] > 0.9 and dz.core_at(Vector2(cx, 386.0)) == -1, "...but its pool reaches the zone and clears it (dispel %.2f, the lamp's own cookie %.2f there)" % [float(dz.dispel[0]), far_unit])
	check(float(dz._drawn[0]) > 0.9 and dz.drawn_strength(0) < 0.1, "...and the picture lightens with it, with the screen rule never acting (drawn %.2f cleared, %.2f of it on screen)" % [float(dz._drawn[0]), dz.drawn_strength(0)])
	far_lamp.free()
	LightSense.forget(bf)
	await _seconds(1.3)
	Stealth.forget_light(p)
	check(dz.dispel[0] < 0.1 and dz.drawn_strength(0) > 0.9 and ds.interact_ready(), "...and with that lamp gone the black is back on the screen (dispel %.2f, %.2f of it on screen) and so is the cue" % [float(dz.dispel[0]), dz.drawn_strength(0)])
	# a light that comes on while they hide puts them out of it
	await _tap("interact")
	check(p.hide_spot == ds, "(hidden again)")
	await _seconds(0.4)
	var back_on := _lamp(bf, Vector2(cx, 330.0), 1.8)
	var gone := false
	for i in range(150):
		await get_tree().physics_frame
		if p.hide_spot == null:
			gone = true
			break
	check(gone, "a lamp back on over a hidden player ends the hiding")
	back_on.free()
	LightSense.forget(bf)
	await _seconds(0.5)
	check(dz.dispel[0] < 0.1, "(setup) the strong lamp gone, the zone has its black back (dispel %.2f): the re-plan below meets a zone that is really darkening" % float(dz.dispel[0]))
	# a re-plan reads the light as it is, never the zone's own darkening: a faint lamp (0.27 on the centre) makes THAT place not dark, so no zone is left over it
	# (the rest of the corridor is still dark and may keep zones of its own, one each side of the lamp's pool, so the check is on the lit spot, not on the list)
	var faint := _lamp(bf, Vector2(cx, 330.0), 1.0)
	var unit: float = LightSense.cookie_at(faint, Vector2(cx, 386.0))
	faint.energy = 0.27 / maxf(unit, 0.0001)
	LightSense.forget(bf)
	dz.replan()
	var over_the_lamp := -1
	for zi in range(dz.zones.size()):
		if cx >= float(dz.zones[zi]["c0"]) - DarkZones.EDGE and cx <= float(dz.zones[zi]["c1"]) + DarkZones.EDGE:
			over_the_lamp = zi
	check(unit > 0.05 and over_the_lamp == -1 and dz.core_at(Vector2(cx, 386.0)) == -1,
			"a faint lamp, then a re-plan: the place it lights is not dark, so no zone is left over it (%d zones, one over the lamp: %d, lamp unit %.2f)" % [dz.zones.size(), over_the_lamp, unit])
	# the same with the whole place faintly lit (the ambient at 0.27, over the dark limit): nowhere is dark, so nothing is planned - a re-plan that kept the old zones'
	# darkening would find each core dark again, and plan it
	var grade := bf.get_node_or_null("WorldGrade") as CanvasModulate
	check(grade != null, "(setup) the floor has its WorldGrade")
	if grade != null:
		var night: Color = grade.color
		grade.color = Color(0.27, 0.27, 0.27)
		LightSense.forget(bf)
		dz.replan()
		check(dz.zones.is_empty(), "the whole place faintly lit, then a re-plan: nowhere is dark, so no zone is planned (%d): a zone's own darkening is never read as the dark" % dz.zones.size())
		grade.color = night
	faint.free()
	await _finish(bf)


# --- 5. a real flat ----------------------------------------------------------------------------------------------------------------------------------

func _test_flat() -> void:
	print("[a real flat at night]")
	var flats_with_zone := 0
	var flats_dropped := 0
	var lamps_seen := 0
	var lamps_bad := 0
	var burning := 0
	var fire_bad := 0
	var win_n := 0
	var win_true := 0
	var beam_n := 0
	var beam_true := 0
	for apt in ["2201", "2502", "1703", "1404", "2003", "1103"]:
		WorldState.dev_seed = 20261020
		WorldState.new_game()
		WorldState.dev_seed = 0
		WorldState.current_run = 3
		WorldState.is_first_run = false
		WorldState.is_scavenge_mode = false
		WorldState.tutorial_completed = true
		WorldState.god_mode = true
		WorldState.current_apartment_id = apt
		WorldState.current_floor = int(apt.substr(0, apt.length() - 2))
		WorldState.spawn_source = ""
		var room = load("res://scenes/room.tscn").instantiate()
		add_child(room)
		var fire0 = room.get("_apt_fire")                 # a burning flat: its flames are giving light the moment the flat is built (before any frame), for the zones are laid then
		if fire0 != null and is_instance_valid(fire0) and fire0.any_burning():         # (a charred husk has the node and no flame)
			burning += 1
			var born := 0
			for fl in fire0._lights:
				if fl.energy > 0.0 and DarkZones.is_true_light(fl):
					born += 1
			if born == 0:
				fire_bad += 1
		for i in range(30):
			await get_tree().physics_frame
		LightSense.forget(room)                      # (the list of lights is kept for 0.4 s: read the room as it is now)
		for c in room.get_children():                # every lit fixture of the flat carries the energy it was made with, so one that cuts out is still a lamp
			if str(c.name).begins_with("Lamps") and c.has_method("lamps"):
				for e in c.lamps():
					var lt = e["light"]
					if not is_instance_valid(lt):
						continue
					lamps_seen += 1
					var was: bool = lt.enabled
					lt.enabled = false
					if not (lt.has_meta(DarkZones.DESIGN_META) and lt.has_meta(DarkZones.CUTOUT_META) and DarkZones.is_true_light(lt)):
						lamps_bad += 1
					lt.enabled = was
		for w in get_tree().get_nodes_in_group("apt_window_light"):        # the flat's windows: moonlight, and the shafts of light through them - not lamps
			if is_instance_valid(w) and room.is_ancestor_of(w):
				win_n += 1
				if DarkZones.is_true_light(w):
					win_true += 1
		for bl in room.find_children("*", "PointLight2D", true, false):
			var bpar = bl.get_parent()
			if bpar != null and bpar.get_script() != null and String(bpar.get_script().resource_path).get_file() == "window_beam.gd":
				beam_n += 1
				if DarkZones.is_true_light(bl):
					beam_true += 1
		var dz := DarkZones.of(room)
		var n: int = 0 if dz == null else dz.zones.size()
		check(n <= DarkZones.COUNT_MAX, "flat %s: at most %d zones (%d)" % [apt, DarkZones.COUNT_MAX, n])
		if dz != null:
			var view: Dictionary = room._dark_zone_view(room._right_x())
			var cam := room.get_node_or_null("Player/Camera2D") as Camera2D
			var vw: float = get_viewport().get_visible_rect().size.x
			check(cam != null and absf(float(view["half"]) - vw / cam.zoom.x * 0.5) < 0.05 and absf(float(view["lo"]) - float(cam.limit_left)) <= 1.0 and absf(float(view["hi"]) - float(cam.limit_right)) <= 1.0,
					"flat %s: the view its zones are planned against is the live camera's" % apt)
			var lamps_x: Array = DarkZones.true_light_xs(room)
			var clear_of_lamps := true
			for z in dz.zones:
				clear_of_lamps = clear_of_lamps and DarkZones.view_clear(float(z["c0"]), float(z["c1"]), view, lamps_x)
			check(clear_of_lamps, "flat %s: no zone sees a lit lamp, a fire or a torch from where it stands (%d true lights)" % [apt, lamps_x.size()])
			dz._plan_from["view"] = {}                   # the same flat planned as it was before the second rule
			dz.replan()
			if n < dz.zones.size():
				flats_dropped += 1
			dz._plan_from["view"] = view
			dz.replan()
			n = dz.zones.size()
		if dz != null and n > 0:
			flats_with_zone += 1
			var walls = room.get_node("ModuleWalls")
			var front_x: float = float(walls.boundaries[0]["x"]) if WorldState.get_entrance_side(apt) == "left" else float(walls.boundaries[walls.boundaries.size() - 1]["x"])
			var clear := true
			for z in dz.zones:
				clear = clear and (float(z["c1"]) + DarkZones.MARGIN < front_x - 40.0 or float(z["c0"]) - DarkZones.MARGIN > front_x + 40.0)
			check(clear, "flat %s: no zone over the front door (at %.0f)" % [apt, front_x])
			check(dz.y_top == DarkZones.FLAT_BAND.x and dz.y_bottom == DarkZones.FLAT_BAND.y, "flat %s: a zone covers the room's wall and floor, not the shell's cut slab" % apt)
		WorldState.god_mode = false
		room.free()
		await get_tree().process_frame
	check(flats_with_zone >= 1, "(setup) at least one of the six night flats had a zone to check (%d)" % flats_with_zone)
	check(lamps_seen >= 1 and lamps_bad == 0, "every lit fixture of the flats (%d) carries the energy it was made with and stays a true light when its light is cut out (%d that do not)" % [lamps_seen, lamps_bad])
	check(win_n >= 6 and win_true == 0, "the flats' windows (%d pools) are moonlight, not true lights (%d that are)" % [win_n, win_true])
	check(beam_n >= 6 and beam_true == 0, "...and so are the shafts of light through them (%d, %d that are not)" % [beam_n, beam_true])
	check(burning >= 1 and fire_bad == 0, "a burning flat's flames are lit the moment it is built, each a true light (%d burning flats, %d that are not)" % [burning, fire_bad])
	check(flats_dropped >= 1, "...and the second rule did something on them: a room with a lit lamp in it lost its zone in %d of the six" % flats_dropped)
