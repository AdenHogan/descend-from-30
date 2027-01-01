extends Node2D

# A barricaded stairwell's heap: furniture out of the flats, wedged across the opening. PURELY decorative - the pry action lives on the stairwell trigger behind it (stairwell.gd).
# Spawned by building_floors at each active stairwell and told its `choke_floor`; it keeps itself visible ONLY while that stairwell is actually barricaded (is_stair_blocked), so the heap
# can never disagree with the block: it goes the instant it's pried, and a dev F2 toggle shows / hides it live. z 0 (backdrop) so actors at z 1 pass in front.
#
# The art (owner 2026-12-22, replacing three procedural crates): tools/art/stair_barricade.py -> assets/corridor/barricade/. Three heaps, each in a WIDE shape and a STEPS shape; which
# one is a pure function of the building and the choke, so a stair keeps its heap for the whole game and both its ends show the same furniture.

# A DOWN stairwell has a banister beside its steps (stairwell.gd), and since round 54c a barricade must not hide it: the way over the pile is the jump (docs/STAIR_BARRICADES.md). So the
# heap there is a narrow stack ON THE STEPS, its centre STEPS_SHIFT px off the stair trigger toward the wall, leaving the banister's zone (24..56 px from the trigger) in plain view.
# The up stairwells have no banister and take the wide heap.
const STEPS_SHIFT := 4.0
const STEPS_MAX_W := 50.0        # the generator refuses a steps heap wider than this
const HEAPS := ["a", "b", "c"]
const ART := {
	"a_wide": preload("res://assets/corridor/barricade/a_wide.png"), "a_steps": preload("res://assets/corridor/barricade/a_steps.png"),
	"b_wide": preload("res://assets/corridor/barricade/b_wide.png"), "b_steps": preload("res://assets/corridor/barricade/b_steps.png"),
	"c_wide": preload("res://assets/corridor/barricade/c_wide.png"), "c_steps": preload("res://assets/corridor/barricade/c_steps.png"),
}

const SHEETS := {
	"a_wide": preload("res://assets/corridor/barricade/a_wide_pieces.png"), "a_steps": preload("res://assets/corridor/barricade/a_steps_pieces.png"),
	"b_wide": preload("res://assets/corridor/barricade/b_wide_pieces.png"), "b_steps": preload("res://assets/corridor/barricade/b_steps_pieces.png"),
	"c_wide": preload("res://assets/corridor/barricade/c_wide_pieces.png"), "c_steps": preload("res://assets/corridor/barricade/c_steps_pieces.png"),
}
const LEFT := {                            # the heap with 1, 2, 3... pieces gone, side by side
	"a_wide": preload("res://assets/corridor/barricade/a_wide_left.png"), "a_steps": preload("res://assets/corridor/barricade/a_steps_left.png"),
	"b_wide": preload("res://assets/corridor/barricade/b_wide_left.png"), "b_steps": preload("res://assets/corridor/barricade/b_steps_left.png"),
	"c_wide": preload("res://assets/corridor/barricade/c_wide_left.png"), "c_steps": preload("res://assets/corridor/barricade/c_steps_left.png"),
}
const PIECES_PATH := "res://assets/corridor/barricade/pieces.json"

# TAKING IT APART (owner 2026-12-22: "apply physics to each item as a distinct unit. That way when remove the barricade they fall down individually and distinctly. Then we can animate them
# breaking and disappearing"). The heap IS the progress bar, as the boards on a flat's door are: `set_progress()` pulls the pieces away one at a time as the work reaches them (the plank, then
# from the top down, then what stood behind), the last when the job is done. What still stands is a still picture, so nothing can creep or topple on its own; a piece that goes becomes a
# RigidBody2D (its own outline, a mass by its size and material), wrenched off the FRONT of the heap and out into the corridor. It hits the floor, breaks into bits of its own picture, and
# those lie a moment and fade. The bodies live on their own physics layers: they meet the floor, the corridor's end walls and each other, NEVER the player, the things or a trigger.
const PIECE_LAYER := 1 << 19               # nothing else in the game is on these two
const FLOOR_LAYER := 1 << 20
const EVERY := 0.16                        # s between one piece giving and the next
const HOP := 0.40                          # a piece that already stood on the floor has nowhere to fall: it is wrenched up and drops...
const TOPPLE := 0.60                       # ...or, taller than it is wide, goes over; then it breaks
const AFTER := 0.25                        # the way is open this long after the last piece breaks
const BREAK_AFTER := 0.10                  # s between hitting the floor and coming apart
const LIE := 0.45                          # the bits lie this long...
const FADE := 0.40                         # ...and are gone over this
const CORRIDOR := Vector2(115.0, 1235.0)
const DENSITY := {"wood": 1.0, "metal": 1.5, "glass": 1.1, "soft": 0.6, "card": 0.4}
const DUST := {"wood": Color8(176, 132, 84), "metal": Color8(170, 178, 182), "glass": Color8(206, 226, 230), "soft": Color8(232, 224, 204), "card": Color8(186, 150, 104)}
const HEAVY: Array = [preload("res://assets/audio/impacts/impactWood_heavy_000.ogg"), preload("res://assets/audio/impacts/impactWood_heavy_001.ogg"), preload("res://assets/audio/impacts/impactWood_heavy_002.ogg")]
const PLANK: Array = [preload("res://assets/audio/impacts/impactPlank_medium_000.ogg"), preload("res://assets/audio/impacts/impactPlank_medium_002.ogg"), preload("res://assets/audio/impacts/impactPlank_medium_004.ogg")]
const GLASS: Array = [preload("res://assets/audio/impacts/glass_smash_0.wav"), preload("res://assets/audio/impacts/glass_smash_1.wav")]

static var _records: Dictionary = {}

var _gone: int = 0                         # pieces pulled away so far
var _t: float = 0.0
var _next: float = 0.0                     # the soonest the next piece may give
var _bodies: Array = []                    # [{node, rec, at (when it gives), hit (when it touched the floor, -1), for (how long it topples first)}]
var _bits: Array = []                      # [{node, born}]
var _jolt: float = 0.0
var choke_floor: int = -1   # set by building_floors; -1 = always visible (tests)
var on_steps: bool = false  # the narrow stack on the steps of a down stairwell (set by building_floors)


func _ready() -> void:
	z_index = 0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("barricade_prop")
	_gone = pieces_off(WorldState.stair_pry_done(choke_floor))          # (what an earlier go pulled away is already gone)
	_sync_visible()


func _process(delta: float) -> void:
	_sync_visible()
	if _jolt > 0.0:
		_jolt = maxf(0.0, _jolt - delta * 5.0)
		queue_redraw()


func _sync_visible() -> void:
	visible = is_falling() or choke_floor < 0 or WorldState.is_stair_blocked(choke_floor)


## (`fire_seed`: the game's own seed. A rest re-rolls `master_seed`, and the furniture must not change while the player sleeps.)
func heap_name() -> String:
	var k: int = posmod(hash(str(WorldState.fire_seed()) + "stair_heap" + str(choke_floor)), HEAPS.size())
	return HEAPS[k] + ("_steps" if on_steps else "_wide")


## The heap's box in the prop's own coordinates: centred on x, standing on the origin (placed at floor level). Add `global_position` for the world's.
func extent() -> Rect2:
	var s: Vector2 = ART[heap_name()].get_size()
	return Rect2(-floorf(s.x / 2.0), -s.y, s.x, s.y)


func _draw() -> void:
	if _gone >= records(heap_name()).size():
		return
	var box := extent()
	# a contact shadow: two soft bands on the floor under the front row
	draw_rect(Rect2(box.position.x + 1.0, -1.0, box.size.x - 2.0, 3.0), Color(0.0, 0.0, 0.0, 0.34))
	draw_rect(Rect2(box.position.x + 5.0, 2.0, box.size.x - 10.0, 1.0), Color(0.0, 0.0, 0.0, 0.20))
	box.position.x += roundf(sin(_jolt * 14.0) * 1.6 * _jolt)          # a heave on it: the whole heap jolts
	if _gone == 0:
		draw_texture_rect(ART[heap_name()], box, false)
	else:
		draw_texture_rect_region(LEFT[heap_name()], box, Rect2(box.size.x * float(_gone - 1), 0.0, box.size.x, box.size.y))


static func records(heap: String) -> Array:
	if _records.is_empty():
		_records = JSON.parse_string(FileAccess.get_file_as_string(PIECES_PATH))
	return _records[heap]


## One heave at it: the heap jolts and knocks.
func heave() -> void:
	_jolt = 1.0
	_sound(PLANK, -9.0, 0.8)


## How many of the heap's pieces are away when `done` (0..1) of the work is.
func pieces_off(done: float) -> int:
	var n: int = records(heap_name()).size()
	return n if done >= 1.0 else mini(int(done * float(n)), n - 1)


## The work has got this far: pull away what it has reached. Returns the seconds until everything pulled so far is down and broken (0.0 = nothing in the air).
func set_progress(done: float) -> float:
	var heap := heap_name()
	var recs: Array = records(heap)
	while _gone < pieces_off(done):
		if get_node_or_null("Floor") == null:
			_walls()
		var rec: Dictionary = recs.filter(func(q): return int(q["turn"]) == _gone)[0]
		var body := _piece(SHEETS[heap], rec)
		add_child(body)
		_next = maxf(_next, _t)
		_bodies.append({"node": body, "rec": rec, "at": _next, "hit": -1.0, "for": 0.0})
		_next += EVERY
		_gone += 1
		queue_redraw()
	return 0.0 if _bodies.is_empty() else maxf(0.0, float(_bodies.back()["at"]) - _t) + TOPPLE + BREAK_AFTER + AFTER


func is_falling() -> bool:
	return not (_bodies.is_empty() and _bits.is_empty())


func _walls() -> void:
	var st := StaticBody2D.new()
	st.collision_layer = FLOOR_LAYER
	st.collision_mask = 0
	for w in [[Vector2.UP, Vector2.ZERO], [Vector2.RIGHT, Vector2(CORRIDOR.x - global_position.x, 0.0)], [Vector2.LEFT, Vector2(CORRIDOR.y - global_position.x, 0.0)]]:
		var line := WorldBoundaryShape2D.new()
		line.normal = w[0]
		var cs := CollisionShape2D.new()
		cs.shape = line
		cs.position = w[1]
		st.add_child(cs)
	st.name = "Floor"
	add_child(st)


## One piece as a body of its own, held still until it is let go (also the piles in a turned-over room: scripts/upheaval.gd).
static func _piece(sheet: Texture2D, rec: Dictionary) -> RigidBody2D:
	var r: Array = rec["rect"]
	var half := Vector2(float(r[2]), float(r[3])) / 2.0
	var b := RigidBody2D.new()
	b.position = Vector2(float(rec["at"][0]), float(rec["at"][1])) + half
	b.freeze_mode = RigidBody2D.FREEZE_MODE_STATIC
	b.freeze = true
	b.mass = maxf(0.5, half.x * half.y * 4.0 / 1000.0 * float(DENSITY[rec["mat"]]))
	b.collision_layer = 0                                                  # (until it is let go)
	b.collision_mask = FLOOR_LAYER
	b.contact_monitor = true
	b.max_contacts_reported = 6
	var mat := PhysicsMaterial.new()
	mat.bounce = 0.12
	mat.friction = 0.7
	b.physics_material_override = mat
	var spr := Sprite2D.new()
	spr.texture = sheet
	spr.region_enabled = true
	spr.region_rect = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	b.add_child(spr)
	var pts := PackedVector2Array()
	for q in rec["hull"]:
		pts.append(Vector2(float(q[0]), float(q[1])) - half)
	var shape := ConvexPolygonShape2D.new()
	shape.points = pts
	var cs := CollisionShape2D.new()
	cs.shape = shape
	b.add_child(cs)
	return b


func _physics_process(delta: float) -> void:
	_t += delta
	if not is_falling():
		return
	var into := 1.0 if global_position.x < (CORRIDOR.x + CORRIDOR.y) / 2.0 else -1.0        # out of the stairwell, into the corridor
	for e in _bodies:
		var b: RigidBody2D = e["node"]
		if _t < float(e["at"]):
			continue
		if b.freeze:
			b.freeze = false
			var r: Array = e["rec"]["rect"]
			var stood: bool = float(e["rec"]["at"][1]) + float(r[3]) > -8.0
			e["for"] = 0.0 if not stood else (TOPPLE if float(r[3]) > float(r[2]) * 1.1 else HOP)
			if not bool(e["rec"]["back"]):
				b.z_index = 2                          # past whoever pulled it; what stood behind goes over behind them
				if not bool(e["rec"]["plank"]):
					b.collision_layer = PIECE_LAYER    # (the ones behind and the plank overlap the rest in the picture: they only meet the floor)
					b.collision_mask = FLOOR_LAYER | PIECE_LAYER
			b.linear_velocity = Vector2(into * randf_range(40.0, 120.0), randf_range(-130.0, -90.0))
			b.angular_velocity = into * randf_range(1.5, 4.0)
			if float(e["for"]) == TOPPLE:
				b.linear_velocity = Vector2(into * 40.0, -20.0)
				b.angular_velocity = into * 3.5
			_sound(PLANK, -8.0, 1.0)
		elif float(e["hit"]) < 0.0:
			var held: float = _t - float(e["at"])
			if held > 1.0 or (held > float(e["for"]) and b.get_colliding_bodies().any(func(o): return o is StaticBody2D)):
				e["hit"] = _t
		elif _t - float(e["hit"]) >= BREAK_AFTER:
			_break(b, e["rec"])
			e["node"] = null
	_bodies = _bodies.filter(func(e): return e["node"] != null)
	for bit in _bits:
		var age: float = _t - float(bit["born"])
		if age > LIE:
			bit["node"].modulate.a = 1.0 - (age - LIE) / FADE
		if age >= LIE + FADE:
			bit["node"].queue_free()
			bit["node"] = null
	_bits = _bits.filter(func(bit): return bit["node"] != null)


## It comes apart: its own picture torn along a crooked grid, every bit a body of its own.
func _break(b: RigidBody2D, rec: Dictionary) -> void:
	var r: Array = rec["rect"]
	var size := Vector2(float(r[2]), float(r[3]))
	var nx := clampi(int(size.x / 14.0), 2, 4)
	var ny := clampi(int(size.y / 14.0), 1, 3)
	var grid: Array = []
	for j in ny + 1:
		for i in nx + 1:
			var q := Vector2(size.x * float(i) / float(nx), size.y * float(j) / float(ny))
			if i > 0 and i < nx:
				q.x += randf_range(-3.5, 3.5)
			if j > 0 and j < ny:
				q.y += randf_range(-3.5, 3.5)
			grid.append(q)
	var tex: Texture2D = (b.get_child(0) as Sprite2D).texture
	for j in ny:
		for i in nx:
			var quad := PackedVector2Array([grid[j * (nx + 1) + i], grid[j * (nx + 1) + i + 1], grid[(j + 1) * (nx + 1) + i + 1], grid[(j + 1) * (nx + 1) + i]])
			var mid: Vector2 = (quad[0] + quad[1] + quad[2] + quad[3]) / 4.0
			var out := PackedVector2Array()
			var uv := PackedVector2Array()
			for q in quad:
				out.append(q - mid)
				uv.append(q + Vector2(float(r[0]), float(r[1])))
			var bit := RigidBody2D.new()
			bit.collision_layer = 0
			bit.z_index = b.z_index
			bit.collision_mask = FLOOR_LAYER               # (the floor and the wall; the bits pass one another)
			bit.mass = 0.3
			var poly := Polygon2D.new()
			poly.polygon = out
			poly.uv = uv
			poly.texture = tex
			bit.add_child(poly)
			var box := RectangleShape2D.new()
			box.size = Vector2(size.x / float(nx), size.y / float(ny)) * 0.7
			var cs := CollisionShape2D.new()
			cs.shape = box
			bit.add_child(cs)
			var from := mid - size / 2.0
			bit.position = b.position + from.rotated(b.rotation)
			bit.rotation = b.rotation
			add_child(bit)
			bit.linear_velocity = b.linear_velocity * 0.4 + from.rotated(b.rotation).normalized() * randf_range(30.0, 80.0) + Vector2(0.0, randf_range(-90.0, -30.0))
			bit.angular_velocity = randf_range(-9.0, 9.0)
			_bits.append({"node": bit, "born": _t})
	_puff(b.position, b.z_index, DUST[rec["mat"]], 8 + nx * ny)
	match str(rec["mat"]):
		"glass":
			_sound(GLASS, -6.0, 1.0)
			_sound(HEAVY, -6.0, 0.9)
		"metal":
			_sound(HEAVY, -4.0, 0.65)
			Jolt.give(self, 0.9)
		"wood":
			_sound(PLANK if bool(rec["plank"]) else HEAVY, -4.0, 1.0)
			Jolt.give(self, 0.5)
		_:
			_sound(HEAVY, -11.0, 0.8)
	b.queue_free()


func _puff(at: Vector2, z: int, col: Color, amount: int) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.z_index = z
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.6
	p.explosiveness = 0.95
	p.direction = Vector2.UP
	p.spread = 80.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 100.0
	p.gravity = Vector2(0, 380.0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color = col
	p.emitting = true
	p.finished.connect(p.queue_free)
	add_child(p)


func _sound(pool: Array, db: float, pitch: float) -> void:
	var a := AudioStreamPlayer2D.new()
	a.stream = pool[randi() % pool.size()]
	a.volume_db = db
	a.pitch_scale = pitch * randf_range(0.92, 1.08)
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
