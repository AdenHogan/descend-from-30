extends Node

# BODIES KEEP THE SIZE THEY FELL (owner 2026-12-03, playtest, with a screenshot of the stair pan and a bathroom: "there's an issue with dead bodies expanding in size when entering rooms or going up
# stairs. massive visual bug"). A floor / flat / the lobby / floor 30 is REBUILT from the record each time it is entered (or panned to) and every body in it is laid again from its saved kill. The four
# builders laid it at a hard-coded x3 (the OLD art's scale) while the monsters are drawn at x1 now, so a thing that fell at its own size — with its blood pool drawn into the same sprite — came back
# three times as big. No test laid a body AND looked at it: they checked the z order, the drop, the record, never the size.
#
# This one lets a thing DIE LIVE in each kind of place, measures the pixels the player sees (the opaque rect of its sprite, in global space), rebuilds the place from the record and measures the body that is
# laid: the same size and the same drawn row — in a corridor, rebuilt again and again, as a stair-pan backdrop (offset a floor up), in floor 30's hallway, in the lobby and in a flat; both kinds, standard and
# big. And a source scan: nothing lays a body by hand, with a number of its own, any more. Run: godot --headless res://tests/corpse_scale_test.tscn

const EnemyFeet := preload("res://scripts/enemy_feet.gd")
const FLOOR_H := 192.0                 # a pan backdrop is held one floor's height away (stair_pan.gd)
const TOL := 0.51

var failures: int = 0
var ref: Dictionary = {}               # "standard" | "big" -> what the LIVE body measured in the corridor (the reference every other place is held to)


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== corpse scale test ===")
	WorldState.god_mode = true
	_test_helper()
	await _test_corridor()
	await _test_reentry()
	await _test_backdrop()
	await _test_hallway_and_lobby()
	await _test_flat()
	_test_no_hand_laid_bodies()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


## The pixels the player SEES of a sprite's current frame: the opaque rect (its blood pool counts), in GLOBAL space — scale, flip, position and every parent's offset included.
func _seen(spr: AnimatedSprite2D) -> Rect2:
	var tex: Texture2D = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	var used: Rect2i = img.get_used_rect()
	var size := Vector2(tex.get_width(), tex.get_height())
	var top_left: Vector2 = -size * 0.5 if spr.centered else Vector2.ZERO
	var x0: float = float(used.position.x)
	var x1: float = float(used.end.x)
	if spr.flip_h:
		var keep := x0
		x0 = size.x - x1
		x1 = size.x - keep
	var xf: Transform2D = spr.get_global_transform()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for corner in [Vector2(x0, used.position.y), Vector2(x1, used.position.y), Vector2(x0, used.end.y), Vector2(x1, used.end.y)]:
		var p: Vector2 = xf * (corner + top_left + spr.offset)
		lo = lo.min(p)
		hi = hi.max(p)
	return Rect2(lo, hi - lo)


## The living creature's own cell, drawn: its Idle frame's height x the sprite's scale (a body can never be taller than the thing that stood).
func _cell_h(kind: String) -> float:
	var inst: Node = load(CorpseSprite.SCENES[kind]).instantiate()
	var spr := inst.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var h: float = float(spr.sprite_frames.get_frame_texture("Idle", 0).get_height()) * spr.scale.y
	inst.free()
	return h


func _laid(root: Node) -> Array:
	var out := []
	for c in root.get_children():
		if c is AnimatedSprite2D and c.is_in_group("room_corpse"):
			out.append(c)
	return out


func _corridor_world(floor_n: int) -> void:
	# A building where nothing burns on this floor: a fire kills whatever stands in it, and this suite counts the bodies (a full gate in round 59 rolled one: tests/stair_body_test.gd).
	for _i in range(200):
		WorldState.new_game()
		if WorldState.fire_intensity(floor_n) < 0 and WorldState.fire_intensity(floor_n + 1) < 0 and WorldState.fire_intensity(floor_n - 1) < 0:
			break
	WorldState.tutorial_completed = true
	WorldState.is_first_run = false
	WorldState.current_floor = floor_n
	WorldState.spawn_source = "stairs"
	WorldState.stair_spawn_side = WorldState.canonical_stair_arrival_side(floor_n)
	WorldState.stair_direction = "down"
	WorldState.god_mode = true


func _floor(floor_n: int, holder: Node = null, passive: bool = false) -> Node:
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	bf.setup_floor = floor_n
	bf.passive = passive
	(holder if holder != null else self).add_child(bf)
	return bf


# --- the helper's own facts ---------------------------------------------------------------------------------------------

func _test_helper() -> void:
	print("[the helper reads the creature's own scene: nothing is a number of its own]")
	for t in ["standard", "big", "flyer", "something_else"]:
		var kind: String = CorpseSprite.kind_of(t)
		var inst: Node = load(CorpseSprite.SCENES[kind]).instantiate()
		var want: Vector2 = (inst.get_node("AnimatedSprite2D") as AnimatedSprite2D).scale
		inst.free()
		check(CorpseSprite.body_scale(t) == want, "%s lays at %s = its own scene's sprite scale %s" % [t, str(CorpseSprite.body_scale(t)), str(want)])
		var made := CorpseSprite.make(t)
		check(made.scale == want and made.sprite_frames != null, "%s: make() is at the creature's scale with its frames" % t)
		var is_big: bool = kind == "big"
		check((made.animation == "Death") == is_big and (made.animation == "Dead_Dead") == not is_big, "%s lies in the right pose (%s)" % [t, made.animation])
		made.free()
	check(CorpseSprite.kind_of("big") == "big" and CorpseSprite.kind_of("standard") == "standard" and CorpseSprite.kind_of("flyer") == "flyer" and CorpseSprite.kind_of("crawler") == "crawler" and CorpseSprite.kind_of("longarm") == "longarm" and CorpseSprite.kind_of("nobody") == "standard",
		"a recorded kill lays its own kind of body; an unknown one lays a standard")
	_test_whole()
	# round 50u: a mark is drawn with the material its living sprite has — the Seam's is UNSHADED (light does not take the night's grade), every other body is lit like the room
	var fm := CorpseSprite.make("flyer")
	var sm := CorpseSprite.make("standard")
	var bm := CorpseSprite.make("big")
	check(fm.material is CanvasItemMaterial and (fm.material as CanvasItemMaterial).light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED, "the Seam's mark is laid unshaded, as it fell")
	check(sm.material == null and bm.material == null, "…and a standard or a big body keeps the room's light, as before")
	fm.free()
	sm.free()
	bm.free()


# --- a corridor: a thing dies live, the floor is rebuilt, the body is the same ----------------------------------------

func _kill_live(parent: Node, scene: String, at: Vector2, key: String) -> Dictionary:
	var z = load(scene).instantiate()
	z.spawn_key = key
	parent.add_child(z)
	z.global_position = at
	await _frames(40)
	z.receive_damage(9999, "melee")
	await _frames(170)
	var spr: AnimatedSprite2D = z.get_node("AnimatedSprite2D")
	var info := {"dead": bool(z.is_dead), "rect": _seen(spr), "origin": z.global_position, "scale": spr.get_global_transform().get_scale(), "recorded": WorldState.killed_zombies.has(key)}
	z.free()
	return info


## A BODY IS WHOLE (round 59; owner 2026-12-23: "what does need fixing is the dead body of enemies. The asset is unfinished"): the Servant's and the Deep's were tipped through the floor and cut off at it, the Bloated's ran off
## both sides of its cell. Every drawn body stays clear of its cell's sides, rests on the last rows, and holds its share of what stood there alive (measured then: 0.52 and 0.48 cut, 0.99 and 0.77 whole).
func _test_whole() -> void:
	for t in {"standard": 0.65, "big": 0.60, "crawler": 0.60, "longarm": 0.35, "overgrown": 0.60, "rotten": 0.60, "crawler_rotten": 0.55}:
		var made := CorpseSprite.make(t)
		var body: Image = made.sprite_frames.get_frame_texture(made.animation, made.frame).get_image()
		var alive: Image = made.sprite_frames.get_frame_texture("Idle", 0).get_image()
		made.free()
		var r := body.get_used_rect()
		check(r.position.x >= 2 and r.end.x <= body.get_width() - 2, "%s: its body is not cut at the sides (%d-%d of %d)" % [t, r.position.x, r.end.x, body.get_width()])
		check(r.end.y >= body.get_height() - 2, "%s: ...and lies on the floor (%d of %d)" % [t, r.end.y, body.get_height()])
		var want: float = {"standard": 0.65, "big": 0.60, "crawler": 0.60, "longarm": 0.35, "overgrown": 0.60, "rotten": 0.60, "crawler_rotten": 0.55}[t]
		var share: float = float(_opaque(body)) / float(_opaque(alive))
		check(share >= want, "%s: ...and is all there (%.2f of the standing figure, at least %.2f)" % [t, share, want])


func _opaque(img: Image) -> int:
	var n := 0
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			if img.get_pixel(x, y).a > 0.0:
				n += 1
	return n


func _test_corridor() -> void:
	print("[a corridor: the body that is laid is the size and the row of the body that fell]")
	_corridor_world(15)
	var bf = _floor(15)
	await _frames(6)
	var std: Dictionary = await _kill_live(bf, "res://scenes/enemy_zombie_standard.tscn", Vector2(600.0, 370.0), "t:corr_std")
	var big: Dictionary = await _kill_live(bf, "res://scenes/enemy_zombie_big.tscn", Vector2(900.0, 374.0), "t:corr_big")
	check(std["dead"] and std["recorded"] and big["dead"] and big["recorded"], "both died live and were recorded")
	ref = {"standard": std, "big": big}
	bf.free()
	await get_tree().process_frame
	var bf2 = _floor(15)
	await _frames(6)
	var bodies := _laid(bf2)
	check(bodies.size() == 2, "the rebuilt floor lays both bodies (%d)" % bodies.size())
	for b in bodies:
		var kind: String = "big" if b.animation == "Death" else "standard"
		var live: Dictionary = ref[kind]
		var seen := _seen(b)
		var lrect: Rect2 = live["rect"]
		check(absf(b.get_global_transform().get_scale().y - float(live["scale"].y)) < 0.001, "%s: laid at the scale it lived at (%.2f; it lived at %.2f)" % [kind, b.get_global_transform().get_scale().y, live["scale"].y])
		check(absf(seen.size.x - lrect.size.x) < TOL and absf(seen.size.y - lrect.size.y) < TOL,
			"%s: the same drawn size, %s px laid vs %s px as it fell" % [kind, str(seen.size), str(lrect.size)])
		check(absf(seen.end.y - lrect.end.y) < TOL, "%s: the same drawn row (bottom %.1f laid vs %.1f as it fell)" % [kind, seen.end.y, lrect.end.y])
		check(seen.size.y <= _cell_h(kind) + TOL, "%s: never taller (%.0f px) than the creature's own cell (%.0f px)" % [kind, seen.size.y, _cell_h(kind)])
		check(absf(b.global_position.x - float(live["origin"].x)) < TOL, "%s: where it fell along the floor (x %.1f vs %.1f)" % [kind, b.global_position.x, live["origin"].x])
		check(b.is_in_group("room_corpse") and b.has_meta("feet_y") and absf(float(b.get_meta("feet_y")) - 419.0) < TOL,
			"%s: in the sorter's group with its feet row (%s), the floor line" % [kind, str(b.get_meta("feet_y", "none"))])
		check(b.z_index == CorpseDepth.Z, "%s: level with the player on the floor line, it draws over them like a body that fell here (z %d)" % [kind, b.z_index])
	bf2.free()
	await get_tree().process_frame


func _test_reentry() -> void:
	print("[leaving and coming back, again and again: it does not grow]")
	var first := {}
	for round_n in range(4):
		var bf = _floor(15)
		await _frames(4)
		var bodies := _laid(bf)
		check(bodies.size() == 2, "entry %d lays both bodies (%d)" % [round_n + 1, bodies.size()])
		for b in bodies:
			var key: String = str(b.animation)
			var seen := _seen(b)
			if not first.has(key):
				first[key] = seen
			check(seen.size.is_equal_approx(first[key].size) and absf(seen.end.y - first[key].end.y) < 0.01,
				"entry %d, %s: still %s px, bottom %.1f" % [round_n + 1, key, str(seen.size), seen.end.y])
		bf.free()
		await get_tree().process_frame


func _test_backdrop() -> void:
	print("[the stair pan's backdrop: the same body, a floor away — not bigger]")
	WorldState.current_floor = 16                                  # arriving from the floor above, as the pan does
	var holder := Node2D.new()
	holder.position = Vector2(0.0, -FLOOR_H)
	add_child(holder)
	var bd = _floor(15, holder, true)
	await _frames(6)
	var bodies := _laid(bd)
	check(bodies.size() == 2, "the backdrop shows both bodies (%d)" % bodies.size())
	for b in bodies:
		var kind: String = "big" if b.animation == "Death" else "standard"
		var live: Dictionary = ref[kind]
		var seen := _seen(b)
		var lrect: Rect2 = live["rect"]
		check(absf(b.get_global_transform().get_scale().y - float(live["scale"].y)) < 0.001, "%s: drawn at x%.2f in the backdrop (it lived at x%.2f)" % [kind, b.get_global_transform().get_scale().y, live["scale"].y])
		check(absf(seen.size.x - lrect.size.x) < TOL and absf(seen.size.y - lrect.size.y) < TOL, "%s: %s px in the backdrop vs %s px as it fell" % [kind, str(seen.size), str(lrect.size)])
		check(absf((seen.end.y + FLOOR_H) - lrect.end.y) < TOL, "%s: a floor away, on the same row (%.1f + %.0f vs %.1f)" % [kind, seen.end.y, FLOOR_H, lrect.end.y])
	holder.free()
	await get_tree().process_frame


# --- floor 30's hallway and the lobby: recorded kills, laid by their own builders -----------------------------------

func _test_hallway_and_lobby() -> void:
	print("[the hallway (floor 30) and the lobby lay the same body]")
	for case in [["res://scenes/hallway.tscn", 30, "hallway"], ["res://scenes/lobby.tscn", 0, "lobby"]]:
		_corridor_world(int(case[1]))
		var floor_key: int = 30 if int(case[1]) == 30 else 1               # (the lobby builds its bodies as floor 1)
		WorldState.killed_zombies["t:%s_std" % case[2]] = {"x": 500.0, "y": 370.0, "floor": floor_key, "scene": case[0], "apartment_id": "", "type": "standard"}
		WorldState.killed_zombies["t:%s_big" % case[2]] = {"x": 800.0, "y": 374.0, "floor": floor_key, "scene": case[0], "apartment_id": "", "type": "big"}
		var sc = load(case[0]).instantiate()
		add_child(sc)
		await _frames(6)
		var bodies := _laid(sc)
		check(bodies.size() == 2, "the %s lays both bodies (%d)" % [case[2], bodies.size()])
		for b in bodies:
			var kind: String = "big" if b.animation == "Death" else "standard"
			var live: Dictionary = ref[kind]
			var seen := _seen(b)
			var lrect: Rect2 = live["rect"]
			check(absf(b.get_global_transform().get_scale().y - float(live["scale"].y)) < 0.001, "%s %s: drawn at x%.2f (it lived at x%.2f)" % [case[2], kind, b.get_global_transform().get_scale().y, live["scale"].y])
			check(absf(seen.size.x - lrect.size.x) < TOL and absf(seen.size.y - lrect.size.y) < TOL, "%s %s: %s px vs %s px as it fell" % [case[2], kind, str(seen.size), str(lrect.size)])
			var rec_y: float = 370.0 if kind == "standard" else 374.0
			var live_below: float = float(lrect.end.y) - float(live["origin"].y)
			check(absf((seen.end.y - rec_y) - live_below) < TOL, "%s %s: its bottom is %.1f below where it fell (a living one's: %.1f)" % [case[2], kind, seen.end.y - rec_y, live_below])
		sc.free()
		await get_tree().process_frame


# --- a flat: the bathroom in the owner's screenshot --------------------------------------------------------------------

func _flat_world(apt: String) -> void:
	WorldState.new_game()
	WorldState.master_seed = 4242
	WorldState.is_first_run = false
	WorldState.current_run = 1
	WorldState.current_apartment_id = apt
	WorldState.current_floor = int(apt.substr(0, 2))
	WorldState.spawn_source = ""
	WorldState.god_mode = true
	WorldState.is_scavenge_mode = true


func _flat_built(room: Node) -> void:
	for i in range(120):
		await get_tree().physics_frame
		if room.get_node_or_null("CorpseDepth") != null:
			break
	for z in get_tree().get_nodes_in_group("zombie"):
		if room.is_ancestor_of(z):
			z.free()


func _test_flat() -> void:
	print("[a flat: it dies in the room, you leave and come back — the body is the same]")
	var apt := "1001"
	_flat_world(apt)
	var room = load("res://scenes/room.tscn").instantiate()
	add_child(room)
	await _flat_built(room)
	var std: Dictionary = await _kill_live(room, "res://scenes/enemy_zombie_standard.tscn", Vector2(560.0, 321.0), "t:flat_std")
	var big: Dictionary = await _kill_live(room, "res://scenes/enemy_zombie_big.tscn", Vector2(780.0, 321.0), "t:flat_big")
	check(std["dead"] and std["recorded"] and big["dead"] and big["recorded"], "both died live in the flat and were recorded")
	var kills: Dictionary = WorldState.killed_zombies.duplicate(true)
	var live := {"standard": std, "big": big}
	room.free()
	await get_tree().process_frame
	var r2 = load("res://scenes/room.tscn").instantiate()
	WorldState.killed_zombies = kills
	add_child(r2)
	await _flat_built(r2)
	var bodies := _laid(r2)
	check(bodies.size() == 2, "the flat lays both bodies on re-entry (%d)" % bodies.size())
	for b in bodies:
		var kind: String = "big" if b.animation == "Death" else "standard"
		var l: Dictionary = live[kind]
		var seen := _seen(b)
		var lrect: Rect2 = l["rect"]
		check(absf(b.get_global_transform().get_scale().y - float(l["scale"].y)) < 0.001, "flat %s: drawn at x%.2f (it lived at x%.2f)" % [kind, b.get_global_transform().get_scale().y, l["scale"].y])
		check(absf(seen.size.x - lrect.size.x) < TOL and absf(seen.size.y - lrect.size.y) < TOL, "flat %s: %s px vs %s px as it fell" % [kind, str(seen.size), str(lrect.size)])
		check(absf(seen.end.y - lrect.end.y) < TOL, "flat %s: the same drawn row (bottom %.1f vs %.1f)" % [kind, seen.end.y, lrect.end.y])
		check(seen.size.y <= _cell_h(kind) + TOL, "flat %s: never taller (%.0f px) than the creature's own cell (%.0f px)" % [kind, seen.size.y, _cell_h(kind)])
		check(absf(b.global_position.x - float(l["origin"].x)) < TOL, "flat %s: where it fell along the floor (x %.1f vs %.1f; the flat's root sits at %s)" % [kind, b.global_position.x, l["origin"].x, str(r2.get("position"))])
	r2.free()
	await get_tree().process_frame


# --- the source: nothing lays a body by hand -------------------------------------------------------------------------

func _test_no_hand_laid_bodies() -> void:
	print("[the source: a body is laid ONE way]")
	var stale := []
	var by_hand := []
	for f in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd") or f == "corpse_sprite.gd":
			continue
		var src: String = FileAccess.get_file_as_string("res://scripts/" + f)
		if src.contains("corpse.scale = Vector2(") or src.contains("corpse.scale = Vector2.ONE"):
			stale.append(f)
		if src.contains('add_to_group("room_corpse")'):
			by_hand.append(f)
	check(stale.is_empty(), "no script gives a body a scale of its own (the x3 that came back three times as big): %s" % str(stale))
	check(by_hand.is_empty(), "no script lays a recorded body except through CorpseSprite: %s" % str(by_hand))
	for f in ["building_floors.gd", "hallway.gd", "lobby.gd", "room.gd"]:
		var src2: String = FileAccess.get_file_as_string("res://scripts/" + f)
		check(src2.contains("CorpseSprite.lay("), "%s lays its bodies through CorpseSprite.lay" % f)
