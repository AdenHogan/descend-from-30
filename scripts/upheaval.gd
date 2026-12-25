class_name Upheaval
extends Node2D

# ROOMS TURNED OVER (owner 2026-12-22: "if those items have physics and weight and are real distinct assets, couldn't they then be repopulated into rooms and allow for more distinct positioning in
# apartments?"; docs/FURNITURE.md "Turned over"). A flat somebody has already been through - its door stood OPEN, or was broken in - has furniture tipped, leaning and piled on its floor.
#
#   THE ART   tools/art/upheaval.py -> assets/furniture/upheaval/: the library's own pieces tipped, the chairs of the room's own set knocked over, what a cupboard held tipped out.
#   HOME LOGIC (round 59: a second washing basket lay beside the bathroom's own): a mess lies only in a room, of a STYLE, where every piece of it belongs. What a room has one of is never doubled: its own
#             piece is the one that went over (`_own_pieces`: the standing one is taken away), or, if that one has to stay (it can be searched, hidden behind, it holds a lamp), there is no such mess.
#   WHERE     `find_place`: on the floor in front of the furniture and BEHIND the lane the player walks, never over a search spot, a hiding place, a body, the balcony's doors, the foot of a doorway,
#             or a spot the player steps up to. No clear place = no mess. A small loose thing already lying there (nothing in it) is what the mess took the place of.
#   STILL     it is a picture until something barges into it: the player running, rolling or knocked back through it, or a thing thrown into it. Walking past never touches it. Then whatever was only
#             resting on top comes down (its own bodies, on the barricades' physics layers: they meet the floor and one another, never a person), as loud as running, and lies where it fell for good
#             (WorldState.fallen_messes).
# Seeded by the building (WorldState.fire_seed), not by the run: what was tipped over in the morning still lies there at night.

const DIR := "res://assets/furniture/upheaval/"
const Barricade := preload("res://scripts/barricade_prop.gd")
const ModuleGeo := preload("res://scripts/module_geo.gd")
const FEET_ROW := 121.0            # module y of the floor it lies on: nearer than any furniture (at most 120), behind the lane (FurniturePlanner.LANE_CLEAR_ROW 122)
const MARGIN := 34.0               # kept clear at both ends of a room (the doorways, their hiding places, the front door)
const FLAT_CHANCE := {"open": 0.6, "breached": 1.0}      # by what the flat's door was (WorldState.door_loot_tier)
const ROOM_CHANCE := 0.75
const TOP_FLOOR := 29              # nobody has been through floor 30
const TRIES := 40
const OWN_NEAR := 24.0             # px either side of where the room's own piece stood, that it lies now
const NODE_GAP := 6.0              # px between a mess and a search spot in reach of the lane
const STEP_GAP := 17.0             # ...and the foot of a spot the player steps up to (their half width + a little)
const BODY_GAP := 52.0             # ...and the middle of a body lying there
const BARGE_SPEED := 60.0
const HOP_UP := 90.0               # px/s the loose piece is knocked up as it goes
const CALM := 0.5                  # s it has to lie still before it is a picture again (a piece half way over a corner is still for a moment)
const SETTLE_MAX := 4.0
const FOOT := 2.0                  # px: corners this near the lowest one stand on the floor with it
const TIP_OVER := 1.6              # rad/s a piece caught standing on a corner is set going at

static var _table: Dictionary = {}

var mess := ""
var key := ""
var live := false
var _fallen: Array = []            # [[x, y, rotation], ...] of the loose pieces, once they are down
var _bodies: Array = []
var _t := 0.0
var _calm := 0.0


static func _data() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(DIR + "upheaval.json"))
	return _table


## Every mess: {name: {rooms: {room: [styles]}, one, with, w, h, falls, pieces}}.
static func table() -> Dictionary:
	return _data()["messes"]


## What a painted room shows of the things a room has one of, and its table ([] for a laid-out room: that one can be asked).
static func shown_in(module: Node2D) -> Array:
	return _data()["painted"].get(module.scene_file_path.get_file().get_basename(), [])


## Has somebody been through this flat?
static func turned_over(apt: String) -> bool:
	if WorldState._apartment_floor(apt) > TOP_FLOOR:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.fire_seed()) + "upheaval" + apt)
	return rng.randf() < float(FLAT_CHANCE.get(WorldState.door_loot_tier(apt), 0.0))


## Turn over one room: at most one mess. `style` = the room's (FurniturePlanner's word for it: painted rooms have one too). `obstacles` = [[x, half width], ...] stretches of floor to keep clear, module px
## (hiding places, bodies, balcony doors). Returns the mess or null.
static func add_to(module: Node2D, apt: String, slot: int, room_type: String, style: String, obstacles: Array, live_: bool) -> Upheaval:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.fire_seed()) + "mess" + apt + ":" + str(slot) + room_type)
	if rng.randf() >= ROOM_CHANCE:
		return null
	var place := find_place(module, room_type, style, obstacles, rng)
	if place.is_empty():
		return null
	for s in place["under"]:
		s.free()
	var u := Upheaval.new()
	u.name = "Upheaval"
	u.mess = place["mess"]
	u.live = live_
	u.key = "%s:%d:%s:%d" % [apt, slot, u.mess, int(place["x"])]
	u.position = Vector2(place["x"], FEET_ROW)
	module.add_child(u)
	module.move_child(u, RoomDepth._over_index(module))
	return u


## {mess, x, under: what it takes the place of (loose things lying there, and the room's own piece, if that is what went over)}, or {} when nothing fits.
static func find_place(module: Node2D, room_type: String, style: String, obstacles: Array, rng: RandomNumberGenerator) -> Dictionary:
	var names: Array = []
	var own := {}
	for n in table():
		if style in table()[n]["rooms"].get(room_type, []):
			var o = _own_pieces(module, table()[n])
			if o != null:
				names.append(n)
				own[n] = o
	var fell := names.filter(func(n): return not own[n].is_empty())
	if not fell.is_empty():                         # (few rooms have a piece that can go: most are searched, sat behind or stood on. Where there is one, that is what went over)
		names = fell
	if names.is_empty():
		return {}
	var pool := names.map(func(n): return [n, float(table()[n]["weight"])])
	for i in range(TRIES):
		var n := FurniturePlanner._wpick(rng, pool)
		var half: float = float(table()[n]["w"]) / 2.0
		var x := rng.randf_range(MARGIN + half, float(ModuleGeo.WIDTH) - MARGIN - half)
		if not own[n].is_empty():                   # the room's own: it lies about where it stood
			var stood: Sprite2D = own[n][0]
			x = clampf(stood.position.x + stood.texture.get_width() / 2.0 + rng.randf_range(-OWN_NEAR, OWN_NEAR), MARGIN + half, float(ModuleGeo.WIDTH) - MARGIN - half)
		x = roundf(x)
		var under = _clear(module, x, half, float(table()[n]["h"]), obstacles)
		if under != null:
			for s in own[n]:
				if not (s in under):
					under.append(s)
			return {"mess": n, "x": x, "under": under}
	return {}


## The room's own pieces that this mess IS, still standing ([] = the room had none of the kind). null = the mess cannot be here: the room has one already, and it stays; or two, a pair that must go on
## matching; or a chair's table is not in the room. (`one` holds the library's ids and "kind:<kind>".)
static func _own_pieces(module: Node2D, t: Dictionary):
	var has: Array = shown_in(module).duplicate()
	if t["one"].any(func(o): return o in has):
		return null
	var standing := {}                              # what it is called -> the pieces that are one
	for s in module.get_children():
		if s is Sprite2D and s.has_meta("furniture"):
			var id := String(s.get_meta("furniture"))
			has.append(id)
			for called in [id, "kind:" + FurniturePlanner._kind_of(id)]:
				standing.get_or_add(called, []).append(s)
	if t["with"].any(func(w): return not (w in has)):
		return null
	var out: Array = []
	for o in t["one"]:
		var them: Array = standing.get(o, [])
		if them.size() > 1 or them.any(func(s): return not _can_go(module, s)):
			return null
		out.append_array(them.filter(func(s): return not (s in out)))
	return out


## May this standing piece be the one that went over? Not if it is searched, lights the room, moves, has something standing on it, or is a hiding place.
## (Asked of the pieces themselves, never of the StealthSpot nodes: a flat seen from the balcony above has none, and must show the same pile.)
static func _can_go(module: Node2D, s: Sprite2D) -> bool:
	var r := Rect2(s.position, s.texture.get_size())
	if Stealth.HIDE_PIECES.has(String(s.get_meta("furniture"))) or _holds_something(module, r.grow(1.0)):
		return false
	return not module.get_children().any(func(c): return c is Sprite2D and c != s and str(c.get_meta("plane", "")) == "top" \
		and r.has_point(c.position + Vector2(c.texture.get_width() / 2.0, c.texture.get_height() - 1.0)))


## null = something is in the way; else the loose floor things lying there.
static func _clear(module: Node2D, x: float, half: float, h: float, obstacles: Array):
	for o in obstacles:
		if absf(float(o[0]) - x) < half + float(o[1]):
			return null
	var box := Rect2(x - half, FEET_ROW - h, half * 2.0, h)
	for a in module.get_children():
		if not (a is Marker2D):
			continue
		if a.has_meta("back_plane"):
			if absf(a.position.x - x) < half + STEP_GAP:
				return null
		elif box.grow(NODE_GAP).has_point(a.position) or a.position.y > FEET_ROW and absf(a.position.x - x) < half + NODE_GAP:
			return null
	var under: Array = []
	for s in module.get_children():
		if s is Sprite2D and str(s.get_meta("plane", "")) == "floor":
			var r := Rect2(s.position, s.texture.get_size())
			if not r.intersects(box):
				continue
			if _holds_something(module, r.grow(2.0)):
				return null
			under.append(s)
	return under


static func _holds_something(module: Node2D, r: Rect2) -> bool:
	var things := module.get_children().filter(func(c): return c is Marker2D)
	for holder in ["Lights", "Anims"]:
		if module.has_node(holder):
			things += module.get_node(holder).get_children()
	return things.any(func(t): return r.has_point(t.position))


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("upheaval")
	modulate = RoomFurniture.tint_for(WorldState.current_run)
	var had = WorldState.fallen_messes.get(key)
	if had is Array and had.size() == loose().size():
		_fallen = had
	set_physics_process(live and can_fall())


func loose() -> Array:
	return table()[mess]["pieces"].filter(func(p): return p["loose"])


func can_fall() -> bool:
	return bool(table()[mess]["falls"]) and _fallen.is_empty() and _bodies.is_empty()


func _draw() -> void:
	var rec: Dictionary = table()[mess]
	var standing: bool = _fallen.is_empty() and _bodies.is_empty()
	var tex: Texture2D = RoomFurniture.texture("upheaval/" + mess + ("" if standing or not rec["falls"] else "_base"))
	if tex == null:
		return
	var at := Vector2(-floorf(tex.get_width() / 2.0), -tex.get_height())
	draw_rect(Rect2(at.x + 1.0, -1.0, tex.get_width() - 2.0, 2.0), Color(0.0, 0.0, 0.0, 0.32))
	draw_rect(Rect2(at.x + 4.0, 1.0, tex.get_width() - 8.0, 1.0), Color(0.0, 0.0, 0.0, 0.18))
	draw_texture(tex, at)
	var sheet: Texture2D = RoomFurniture.texture("upheaval/" + mess + "_pieces")
	for i in range(_fallen.size()):
		var r: Array = loose()[i]["rect"]
		var f: Array = _fallen[i]
		var size := Vector2(float(r[2]), float(r[3]))
		draw_set_transform(Vector2(float(f[0]), float(f[1])), float(f[2]))
		draw_texture_rect_region(sheet, Rect2(-size / 2.0, size), Rect2(float(r[0]), float(r[1]), size.x, size.y))
	draw_set_transform(Vector2.ZERO)


func _physics_process(delta: float) -> void:
	if not _bodies.is_empty():
		_t += delta
		_calm = _calm + delta if _bodies.all(func(b): return b.linear_velocity.length() < 5.0 and absf(b.angular_velocity) < 0.15) else 0.0
		if _calm > CALM and _t < SETTLE_MAX and _tip_over():
			_calm = 0.0
		elif _t > SETTLE_MAX or _calm > CALM:
			_lie()
		return
	var dir := _barged()
	if dir != 0.0:
		fall(dir)


## Still, but not at rest: a piece at the very top of its tip stands on one corner for longer than CALM (one fall in 230 of the two dining chairs left the upper one on the point of its back; found by a full gate, round 60).
## Whatever stands so, leaning on nothing, goes over the way it leans already. Is anything still to come down?
func _tip_over() -> bool:
	var any := false
	for b in _bodies:
		var way := _balancing(b)
		if way != 0.0:
			b.angular_velocity = way * TIP_OVER
			any = true
	return any


## Which way a piece that stands on one corner leans (-1 / 1); 0 = it lies on a side of itself, or against another piece or the room's end.
func _balancing(b: RigidBody2D) -> float:
	if b.get_colliding_bodies().any(func(c): return c is RigidBody2D):
		return 0.0
	var pts: Array = Array((b.get_child(1) as CollisionShape2D).shape.points).map(func(q): return b.transform * q)
	var low: float = pts.map(func(q): return q.y).max()
	var foot: Array = pts.filter(func(q): return q.y > low - FOOT).map(func(q): return q.x)
	if foot.min() < b.position.x - 1.0 and foot.max() > b.position.x + 1.0:
		return 0.0                               # (its weight is at its middle: something of it stands on either side)
	if pts.any(func(q): return absf(q.x + position.x - 14.0) < 1.5 or absf(q.x + position.x - (float(ModuleGeo.WIDTH) - 14.0)) < 1.5):
		return 0.0
	return -1.0 if b.position.x < (foot.min() + foot.max()) / 2.0 else 1.0


## Which way something is barging through it now (0 = nobody is).
func _barged() -> float:
	var half: float = float(table()[mess]["w"]) / 2.0
	var p = get_tree().get_first_node_in_group("player")
	if p is CharacterBody2D and absf(p.global_position.x - global_position.x) < half and absf(p.velocity.x) > BARGE_SPEED \
			and (p.get("is_running") == true or p.get("is_rolling") == true or p.get("is_hit") == true) and p.get("on_balcony_plane") != true and p.get("back_spot") == null:
		return signf(p.velocity.x)
	for z in get_tree().get_nodes_in_group("zombie"):
		if z is CharacterBody2D and z.get("state") == "hit" and absf(z.global_position.x - global_position.x) < half and absf(z.velocity.x) > BARGE_SPEED and z.get("on_balcony_plane") != true:
			return signf(z.velocity.x)
	return 0.0


func fall(dir: float) -> void:
	if not can_fall():
		return
	var ground := StaticBody2D.new()
	ground.collision_layer = Barricade.FLOOR_LAYER
	ground.collision_mask = 0
	# the floor, and the room's own ends: nothing rolls into a doorway
	for w in [[Vector2.UP, 0.0], [Vector2.RIGHT, 14.0 - position.x], [Vector2.LEFT, float(ModuleGeo.WIDTH) - 14.0 - position.x]]:
		var line := WorldBoundaryShape2D.new()
		line.normal = w[0]
		var cs := CollisionShape2D.new()
		cs.shape = line
		cs.position.x = w[1]
		ground.add_child(cs)
	add_child(ground)
	var sheet: Texture2D = RoomFurniture.texture("upheaval/" + mess + "_pieces")
	for rec in table()[mess]["pieces"]:
		var b: RigidBody2D = Barricade._piece(sheet, rec)
		b.collision_layer = Barricade.PIECE_LAYER
		add_child(b)
		if not rec["loose"]:
			b.get_child(0).visible = false            # (it lies on the floor already: part of the picture, something to fall off)
			continue
		b.collision_mask = Barricade.FLOOR_LAYER | Barricade.PIECE_LAYER
		b.freeze = false
		# flung clear of what it stood on: far enough sideways, in the time it takes to come down, to land beside it
		var clear: float = float(table()[mess]["w"]) / 2.0 + float(rec["rect"][2]) / 2.0 - dir * b.position.x
		var drop: float = sqrt(2.0 * maxf(4.0, -b.position.y) / 980.0) + 2.0 * HOP_UP / 980.0
		b.linear_velocity = Vector2(dir * clampf(clear / drop, 80.0, 260.0), -HOP_UP)
		b.angular_velocity = dir * randf_range(1.0, 2.5)
		b.physics_material_override.friction = 0.45
		b.can_sleep = false
		_bodies.append(b)
	_t = 0.0
	queue_redraw()
	var a := AudioStreamPlayer2D.new()
	a.stream = Barricade.HEAVY.pick_random()
	a.volume_db = -5.0
	a.pitch_scale = randf_range(0.9, 1.05)
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
	WorldState.emit_noise(global_position, WorldState.NOISE_RADIUS["run"], 0.5)


## Down and at rest: it is a picture again, and the flat remembers how it lies.
func _lie() -> void:
	for b in _bodies:
		_fallen.append([snappedf(b.position.x, 0.5), snappedf(b.position.y, 0.5), snappedf(b.rotation, 0.01)])
	_bodies.clear()
	for c in get_children():
		if c is PhysicsBody2D:
			c.queue_free()
	WorldState.fallen_messes[key] = _fallen
	set_physics_process(false)
	queue_redraw()
