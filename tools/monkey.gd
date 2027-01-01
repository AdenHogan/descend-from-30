extends Node
## THE MONKEY (round 57): random keys and clicks at the real game, floor after floor, looking for what cannot be. It does not play to win (tools/bot_run does): it mashes, in the middle of everything,
## the way a cat on the keyboard would, and after every frame asks whether the game is still in a state a player could be in. A script error is found by reading the log.
##   godot --headless --fixed-fps 60 res://tools/monkey.tscn -- --seed=1 --minutes=10 [--mortal]
## `--minutes` are GAME minutes (headless at a fixed frame rate they pass many times faster). Prints one line per kind of impossible state (first seen, how often), then MONKEY: n kinds.

const EnemyFeet = preload("res://scripts/enemy_feet.gd")
const KIT := ["002", "035", "030", "015", "016", "021", "003", "010", "012", "020"]
const PRESS := {"interact": 14, "search": 9, "move_up": 9, "attack": 9, "push": 4, "mode_toggle": 6, "item_context": 9, "listen": 3, "crouch_toggle": 3, "whistle": 1, "rest": 1, "open_pack": 4, "item_use": 4, "item_next": 3,
	"item_prev": 2, "item_slot_1": 2, "item_slot_2": 2, "item_slot_3": 1, "move_down": 4, "open_journal": 1, "pause": 1, "ui_cancel": 2, "ui_accept": 3, "ui_focus_next": 2, "ui_left": 1, "ui_right": 1}

var rng := RandomNumberGenerator.new()
var minutes := 5.0
var mortal := false
var frame := 0
var seen: Dictionary = {}              # kind -> [count, first]
var held: Dictionary = {}              # action -> frames left
var since: Dictionary = {}             # condition -> frames it has held
var last: Array = []                   # the last presses
var next_floor := 0
var bag: Array = []
var visits: Dictionary = {}
var trips := 0
var escs := 0                          # times a long pause had to be ended with ESC
# WHERE THINGS LIE (round 59: a Servant killed on the stairs hung across the stairwell and a Bloated struck on the ceiling walked upside down for ever, and only luck found either). The rows a foot or a
# body can be on in each place (docs/Y_PLANES.md; literals, so a slip in the game cannot move the check with it), looked at every LOOK frames; wrong LOOKS looks running is a find.
const LINES := {"building_floors.tscn": [419.0], "hallway.tscn": [419.0], "lobby.tscn": [419.0], "room.tscn": [353.0, 319.0]}
const OFF_LINE := 7.0
const LOOK := 15
const LOOKS := 8
var wrong_for: Dictionary = {}         # "<kind>:<instance>" -> looks in a row
var looked := {"bodies": 0, "laid": 0, "drops": 0, "alive": 0, "people": 0}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	rng.seed = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			rng.seed = int(a.substr(7))
		elif a.begins_with("--minutes="):
			minutes = float(a.substr(10))
		elif a == "--mortal":
			mortal = true
	seed(rng.seed)
	for k in PRESS:
		for i in int(PRESS[k]):
			bag.append(k)
	var stub := Node.new()
	get_tree().root.add_child.call_deferred(stub)
	await get_tree().process_frame
	get_tree().current_scene = stub
	TutorialManager.min_read_ms = 0                # (real milliseconds: headless, a third of a second is thousands of frames)
	_new_floor()


func _new_floor() -> void:
	var tutorial: bool = rng.randf() < 0.12
	WorldState.set_tutorial_completed(not tutorial)
	WorldState.dev_seed = rng.randi_range(1, 1 << 30)
	WorldState.new_game()
	WorldState.dev_seed = 0
	if tutorial:                                  # the very first game, from its first screen
		get_tree().paused = false
		since.clear()
		get_tree().change_scene_to_file("res://scenes/hallway.tscn")
		next_floor = frame + rng.randi_range(3000, 9000)
		return
	WorldState.is_first_run = false
	WorldState.survivor_rule = true
	WorldState.current_run = rng.randi_range(1, 3)
	WorldState.god_mode = not mortal
	WorldState.has_backpack = true
	for id in KIT:
		if rng.randf() < 0.6 and not ItemData.get_item(id).is_empty():
			WorldState.add_to_inventory(id)
	var f: int = rng.randi_range(1, 29)
	WorldState.current_floor = f
	WorldState.spawn_source = "stair"
	WorldState.stair_direction = "down"
	WorldState.stair_spawn_side = WorldState.canonical_stair_arrival_side(f)
	WorldState.seed_floor_door_states(f)
	get_tree().paused = false
	since.clear()
	var to := "building_floors"
	var dice := rng.randf()
	if dice < 0.45:                               # straight into a flat
		to = "room"
		WorldState.current_apartment_id = "%d%02d" % [f, rng.randi_range(1, 5)]
		WorldState.spawn_source = "door"
	elif dice < 0.5:
		to = "lobby"
		WorldState.current_floor = 0
	elif dice < 0.55 and f % 3 == 0:
		to = "maintenance"
	get_tree().change_scene_to_file("res://scenes/%s.tscn" % to)
	next_floor = frame + rng.randi_range(1500, 5000)


## Put the player beside something that answers a key (a door, a stairwell, a body, a drop, a wardrobe, a balcony, the lift): that is where things go wrong.
func _seek() -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p == null or p.is_cutscene or p.is_dead or p.escaping or p.on_balcony_plane or p.back_spot != null or p.hide_spot != null or Transition.busy or StairPan.panning or BalconyPan.panning:
		return
	var here: Array = get_tree().current_scene.find_children("*", "Area2D", true, false).filter(func(n): return n.visible and n.process_mode != PROCESS_MODE_DISABLED and not n.is_ancestor_of(p) and not p.is_ancestor_of(n))
	if here.is_empty():
		return
	var to: float = here[rng.randi() % here.size()].global_position.x + rng.randf_range(-14.0, 14.0)
	var room: bool = get_tree().current_scene.scene_file_path.ends_with("room.tscn")
	p.global_position.x = clampf(to, 135.0, 560.0 if room else 1215.0)
	last.append("->%d" % int(to))


func _process(_d: float) -> void:
	frame += 1
	if frame < 5:
		return
	if frame > minutes * 3600.0:
		_report()
		return
	if frame > next_floor and not Transition.busy and not StairPan.panning and not BalconyPan.panning:
		_let_go()
		_new_floor()
		return
	_mash()
	_judge()
	if frame % LOOK == 0:
		_judge_things()
	if rng.randf() < 0.0008:
		_round_trip()


## Save, load, save again: whatever differs was lost or changed by the trip.
func _round_trip() -> void:
	var sc = get_tree().current_scene
	if sc == null or Transition.busy or StairPan.panning or BalconyPan.panning or not (sc.scene_file_path.ends_with("room.tscn") or sc.scene_file_path.ends_with("building_floors.tscn")):
		return
	WorldState.save_game(sc.scene_file_path)
	var a = JSON.parse_string(FileAccess.get_file_as_string(WorldState.slot_save_path()))
	if WorldState.load_game() == "":
		_bad("a save that does not load")
		return
	WorldState.save_game(sc.scene_file_path, false)
	var b = JSON.parse_string(FileAccess.get_file_as_string(WorldState.slot_save_path()))
	for k in a:
		if k == "apartment_layouts":                  # (a cache of the seed: it may grow on the way, never lose or change a flat)
			for apt in a[k]:
				if JSON.stringify(a[k][apt]) != JSON.stringify(b[k].get(apt)):
					_bad("a flat's rooms changed in a save", str(apt))
		elif JSON.stringify(a[k]) != JSON.stringify(b.get(k)):
			_bad("lost in a save: " + str(k), "%s -> %s" % [JSON.stringify(a[k]).left(160), JSON.stringify(b.get(k)).left(160)])
	trips += 1
	_restart(sc.scene_file_path)


## ...and Continue from it, as the title does.
func _restart(path: String) -> void:
	since.clear()
	get_tree().paused = false
	get_tree().change_scene_to_file(path)


func _event(action: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = on
	Input.parse_input_event(e)


func _let_go() -> void:
	for a in held:
		_event(a, false)
	held.clear()


func _mash() -> void:
	for a in held.keys():
		held[a] -= 1
		if held[a] <= 0:
			_event(a, false)
			held.erase(a)
	if PauseMenu.visible:                         # (its buttons quit the game: only the way out)
		if frame % 20 == 0:
			_hit("pause")
		return
	if rng.randf() < 0.02:
		_let_go()
		var way: String = "move_left" if rng.randf() < 0.5 else "move_right"
		held[way] = rng.randi_range(20, 260)
		_event(way, true)
		if rng.randf() < 0.3:
			held["sprint"] = held[way]
			_event("sprint", true)
	if rng.randf() < 0.012:
		_seek()
	if rng.randf() < 0.07:
		_hit(bag[rng.randi() % bag.size()])
	if rng.randf() < 0.01:
		var at := Vector2(rng.randf_range(0, 1152), rng.randf_range(200, 560))
		for on in [true, false]:
			var m := InputEventMouseButton.new()
			m.button_index = MOUSE_BUTTON_LEFT
			m.position = at
			m.global_position = at
			m.pressed = on
			Input.parse_input_event(m)
		last.append("click")


func _hit(a: String) -> void:
	if held.has(a):
		return
	held[a] = rng.randi_range(1, 4)
	_event(a, true)
	last.append(a)
	if last.size() > 14:
		last.pop_front()


func _bad(kind: String, detail: String = "") -> void:
	if seen.has(kind):
		seen[kind][0] += 1
		return
	seen[kind] = [1, detail]
	var sc = get_tree().current_scene
	print("ODD  %s  %s | frame %d floor %d flat %s scene %s seed %d run %d | %s" % [kind, detail, frame, WorldState.current_floor, WorldState.current_apartment_id,
			sc.scene_file_path.get_file() if sc != null else "-", WorldState.master_seed, WorldState.current_run, " ".join(last)])


## Every node that runs while the game is paused and shows something (what a player would be looking at).
func _who_pauses() -> String:
	var out: Array = []
	for n in get_tree().root.find_children("*", "", true, false):
		if n.process_mode in [Node.PROCESS_MODE_ALWAYS, Node.PROCESS_MODE_WHEN_PAUSED] and n.get_script() != null and n != self:
			var shown = n.get("visible")
			if shown == null or bool(shown):
				out.append(String(n.get_script().resource_path).get_file())
	return " (on screen: %s)" % ", ".join(out)


## `cond` has held for `secs` of game time without a break.
func _long(kind: String, cond: bool, secs: float, detail: String = "") -> void:
	since[kind] = int(since.get(kind, 0)) + 1 if cond else 0
	if int(since[kind]) == int(secs * 60.0):
		_bad(kind, detail)


func _judge() -> void:
	var sc = get_tree().current_scene
	if sc == null:
		_long("no scene", true, 1.0)
		return
	visits[sc.scene_file_path.get_file()] = int(visits.get(sc.scene_file_path.get_file(), 0)) + 1
	var moving: bool = Transition.busy or StairPan.panning or BalconyPan.panning
	_long("screen never comes back", Transition.busy, 45.0)
	_long("pan never ends", (StairPan.panning or BalconyPan.panning) and not get_tree().paused, 20.0)
	# Paused for 40 s: random keys may simply never have met the way out (a panel shuts on ESC and little else). Ask for it as a player would, ESC and ESC again; only what is still paused after that is a dead end.
	var shut: int = int(since.get("paused", 0)) + 1 if get_tree().paused else 0
	since["paused"] = shut
	if shut == 2400 or shut == 2430:
		escs += 1
		_hit("ui_cancel")
	elif shut == 2520:
		_bad("paused for ever", "ESC does nothing" + _who_pauses())
	if WorldState.current_floor < 0 or WorldState.current_floor > 30:
		_bad("floor off the building", str(WorldState.current_floor))
	if WorldState.stamina < -0.01 or WorldState.stamina > WorldState.get_max_stamina() + 0.6:
		_bad("stamina out of its bar", "%.1f of %.1f" % [WorldState.stamina, WorldState.get_max_stamina()])
	for it in WorldState.inventory:
		if it == null or ItemData.get_item(it.item_id).is_empty() or it.count <= 0:
			_bad("a broken item in the pack", "null" if it == null else "%s x%d" % [it.item_id, it.count])
	var ps := get_tree().get_nodes_in_group("player").filter(func(n): return not n.is_queued_for_deletion())
	if not moving:
		_long("not one player", ps.size() != 1 and ("room" in sc.scene_file_path or "building_floors" in sc.scene_file_path), 1.0, str(ps.size()))
	if ps.is_empty():
		return
	var p = ps[0]
	_long("held for ever", p.is_cutscene and not get_tree().paused, 25.0, "pos %s" % str(p.global_position))
	_long("untouchable for ever", p.untouchable, 5.0)
	_long("down for ever", p.is_exhausted and not get_tree().paused, 30.0)
	_long("hit for ever", p.is_hit and not get_tree().paused, 5.0)
	_long("dead with no end", p.is_dead and not moving, 12.0)
	_long("a dead man walking", int(p.health_state) == int(p.HealthState.DYING) and not p.is_dying and not p.is_dead, 1.0)
	_long("loot panel with no panel", WorldState.loot_open and not get_tree().paused, 60.0)
	if not (p.global_position.is_finite()):
		_bad("a body nowhere")
	if sc.scene_file_path.ends_with("building_floors.tscn") and not moving and not p.is_cutscene and not p.escaping:
		if p.global_position.x < 90.0 or p.global_position.x > 1260.0:
			_long("outside the corridor", true, 0.5, "x %.0f" % p.global_position.x)
		var upright: bool = p.hide_spot == null and p.back_spot == null and not p.on_balcony_plane and not p.is_rolling
		_long("off the floor line", upright and absf(p.global_position.y - 386.0) > 3.0, 1.0, "y %.1f" % p.global_position.y)
	elif sc.scene_file_path.ends_with("room.tscn") and not moving:
		# In a flat: the lane, the row in front of the furniture, the balcony (feet 353 / 339 / 319). Down, dead or in a hiding place the body is where that puts it.
		var loose: bool = not p.is_cutscene and not p.escaping and p.hide_spot == null and not p.is_rolling and not p.is_dead and not p.is_dying and not get_tree().paused
		_long("off every line of the flat", loose and [320.0, 306.0, 286.0].all(func(l): return absf(p.global_position.y - l) > 3.0), 1.0, "y %.1f" % p.global_position.y)
		_long("outside the flat", loose and (p.global_position.x < 95.0 or p.global_position.x > 860.0), 1.0, "x %.1f" % p.global_position.x)
	_judge_state(p, sc, moving)
	for z in get_tree().get_nodes_in_group("zombie"):
		if not z.global_position.is_finite():
			_bad("a thing nowhere", str(z.name))


## THE BODY, THE SCREEN AND THE BAG (round 59): faults a player would see at once and that never raise an error.
func _judge_state(p: Node, sc: Node, moving: bool) -> void:
	var calm: bool = not moving and not get_tree().paused and not p.is_cutscene and not p.escaping and not p.is_dead and not p.is_dying and not p.is_rolling
	var hidden: bool = p.hide_spot != null
	var on_lane: bool = calm and not hidden and p.back_spot == null and not p.on_balcony_plane
	_long("in a hiding place and somewhere else", hidden and (p.back_spot != null or p.on_balcony_plane), 0.5)
	_long("unseen in plain view", calm and not hidden and p.conceal == Stealth.HIDDEN, 1.0)
	_long("in plain view in a hiding place", calm and hidden and p.conceal == Stealth.NONE, 1.0)
	_long("the hide screen never lifts", calm and not hidden and p.get_children().any(func(c): return c is StealthFx), 4.0)
	_long("the player cannot be seen", calm and (not p.visible or p.modulate.a < 0.2), 2.0)
	# the size the figure is drawn at, and the camera's zoom, as each player's first calm moment on the floor had them
	var spr: Node2D = p.animated_sprite
	var cam: Camera2D = get_viewport().get_camera_2d()
	if on_lane and not p.has_meta("monkey_base"):
		p.set_meta("monkey_base", [spr.scale, spr.position, cam.zoom if cam != null else Vector2.ONE])
	if p.has_meta("monkey_base"):
		var base: Array = p.get_meta("monkey_base")
		_long("drawn at the wrong size", on_lane and not spr.scale.is_equal_approx(base[0]), 1.5, "%s, was %s" % [str(spr.scale), str(base[0])])
		_long("drawn off its body", on_lane and spr.position.distance_to(base[1]) > 4.0, 1.5, "%s, was %s" % [str(spr.position), str(base[1])])
		_long("the camera stays where it was", on_lane and cam != null and not cam.zoom.is_equal_approx(base[2]), 4.0, "%s, was %s" % [str(cam.zoom) if cam != null else "", str(base[2])])
	_long("time at the wrong speed", not is_equal_approx(Engine.time_scale, 1.0), 5.0, str(Engine.time_scale))
	if WorldState.inventory.size() > WorldState.get_inventory_slots():
		_bad("more in the pack than it holds", "%d of %d" % [WorldState.inventory.size(), WorldState.get_inventory_slots()])
	if WorldState.scrap < 0 or WorldState.get_money_total() < 0:
		_bad("less than nothing", "scrap %d money %d" % [WorldState.scrap, WorldState.get_money_total()])


func _judge_things() -> void:
	var sc = get_tree().current_scene
	var lines = LINES.get(sc.scene_file_path.get_file()) if sc != null else null
	if lines == null or Transition.busy or StairPan.panning or BalconyPan.panning or get_tree().paused:
		wrong_for.clear()
		return
	var now := {}
	var off := func(y: float) -> bool: return lines.all(func(l): return absf(y - float(l)) > OFF_LINE)
	for n in get_tree().get_nodes_in_group("zombie") + get_tree().get_nodes_in_group("survivor") + get_tree().get_nodes_in_group("resident_npc"):
		if not (n is Node2D) or n.is_queued_for_deletion() or not n.visible or WorldState.owning_scene_root(n) != sc:
			continue
		var what: String = String(n.get_script().resource_path).get_file().get_basename()
		var feet: float = n.global_position.y + (EnemyFeet.collision_bottom(n) if n is CharacterBody2D else 0.0)      # (a survivor's or a neighbour's origin IS its feet)
		var dead: bool = n.get("is_dead") == true
		looked["bodies" if dead else ("alive" if n.is_in_group("zombie") else "people")] += 1
		var up: bool = str(n.get("wall_mode")) not in ["", "<null>"]
		var busy: bool = up or n.get("stair_mode") == true or n.get("_stair_settling") == true or (n.get("_plane_climb") != null and int(n.get("_plane_climb")) != 0)
		if off.call(feet) and (dead or not busy):
			_wrong(now, "a body hangs" if dead else "off the floor", n, "%s feet %.0f x %.0f state %s" % [what, feet, n.global_position.x, str(n.get("state"))])
		if dead and n is CollisionObject2D and n.get_collision_layer_value(1):
			_wrong(now, "a body still blocks the way", n, "%s x %.0f" % [what, n.global_position.x])
		if not dead and n.is_in_group("zombie") and not busy and str(n.get("riser_phase")) in ["", "<null>"]:
			if n.modulate.a < 0.1 or not n.animated_sprite.visible:
				_wrong(now, "a thing that cannot be seen", n, "%s x %.0f state %s" % [what, n.global_position.x, str(n.get("state"))])
			if n.global_position.x < 60.0 or n.global_position.x > (1300.0 if lines == [419.0] else 880.0):
				_wrong(now, "a thing outside the walls", n, "%s x %.0f state %s" % [what, n.global_position.x, str(n.get("state"))])
		var spr = n.get("animated_sprite")
		if spr is AnimatedSprite2D and spr.flip_v and not up:
			_wrong(now, "upside down", n, "%s x %.0f state %s" % [what, n.global_position.x, str(n.get("state"))])
	for c in get_tree().get_nodes_in_group("room_corpse"):
		if WorldState.owning_scene_root(c) == sc:
			looked["laid"] += 1
			if off.call(float(c.get_meta("feet_y", 0.0))):
				_wrong(now, "a laid body hangs", c, "feet %.0f x %.0f" % [float(c.get_meta("feet_y", 0.0)), c.global_position.x])
	for d in sc.find_children("*", "", true, false):
		var on_its_bracket: bool = str(d.get("item_id")) == "036" and absf(d.position.y - 360.0) < 1.0 if d is Node2D else false       # (the corridor's extinguisher hangs on the wall)
		if d.get_script() != null and String(d.get_script().resource_path).ends_with("/world_drop.gd") and d.get("_tossing") != true and not on_its_bracket:
			looked["drops"] += 1
			if off.call(d.global_position.y + d.REST_LIFT):
				_wrong(now, "a drop hangs", d, "%s y %.0f x %.0f" % [str(d.get("item_id")), d.global_position.y, d.global_position.x])
	wrong_for = now


func _wrong(now: Dictionary, kind: String, n: Node, detail: String) -> void:
	var k := "%s:%d" % [kind, n.get_instance_id()]
	now[k] = int(wrong_for.get(k, 0)) + 1
	if int(now[k]) == LOOKS:
		_bad(kind, detail)


func _report() -> void:
	set_process(false)
	_let_go()
	get_tree().paused = false
	print("left over at the end: orphan nodes %d, nodes outside the scene %d" % [int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
			get_tree().get_node_count() - (get_tree().current_scene.find_children("*", "", true, false).size() if get_tree().current_scene != null else 0)])
	print("scenes (frames): ", visits, "  save trips: ", trips, "  long pauses that took an ESC: ", escs, "  looked at: ", looked)
	for k in seen:
		print("  %-28s x%d" % [k, seen[k][0]])
	print("MONKEY: %d kinds of impossible state in %.1f game minutes" % [seen.size(), frame / 3600.0])
	get_tree().quit(1 if seen.size() > 0 else 0)
