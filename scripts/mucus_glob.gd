extends Node2D

# ONE GLOB OF THE BULB'S BURST (round 51e; owner 2026-12-05: "it fires out in a quick burst upwards using the same physics as our bottles and cans" / "Four would be good, for the big one, they should be bigger, mucusey and
# gross, and potentially leave a green residue on the floor"): a clot of mucus lobbed up and out of the bud on scripts/thrown_can.gd's own gravity (GRAVITY_SCALE 1.44 x the engine's 980 = 1411 px/s^2), coming down on the
# floor line it was thrown from, where it leaves a heap of gloop (scripts/gloop.gd).
#
# It is flown ANALYTICALLY, not by the physics engine: a can bounces and rolls, a glob must land where the picture said it would (the fan's landing spots are what the player reads and dodges: tests/bulb_test.gd checks
# them against the fan in assets/monsters/monsters.json). It hurts whoever it passes through (a direct hit, once, for `damage`) and bursts on them, leaving its heap at their feet; a rolling player is passed through
# (nothing lands on a roll). It does not hurt anyone it merely lands NEAR - the heap is what stays - and there is no crouching it: it comes down from above.
# The picture is the concept's own clot (tools/art/creatures.py `write_mucus` -> assets/monsters/bulb/Glob.png: one row per glob of the fan, frames over its flight, the strings growing as it leaves the bud).

const SHEET := preload("res://assets/monsters/bulb/Glob.png")
const GLOOP := preload("res://scripts/gloop.gd")

const GRAVITY := 1411.2                              # px/s^2: thrown_can.gd GRAVITY_SCALE (1.44) x 980 (tests/bulb_test.gd compares it)
const ROWS := 4
const FRAMES := 8
const FPS := 12.0                                     # Glob.png: 8 frames at 12 fps = 0.67 s, the longest flight is 0.71 (the last frame holds)
const CENTRE := Vector2(11.0, 11.0)                   # the clot's middle in its cell (monsters.json bulb.glob.centre): the node's origin is that pixel
const RADIUS := [8.96, 9.92, 9.6, 9.28]               # px, the drawn clot's radius per glob (monsters.json bulb.glob.radius)
const BODY_HALF_WIDTH := 13.0                         # the player's capsule radius
const REACH := 0.8                                    # the share of its radius at which a clot counts as touching a body (its edge is ragged, and it is a wet thing)

signal landed(x: float)

var row: int = 0
var damage: int = 1
var hit_player: bool = false                          # it burst on the player (a record for tests / the log)
var _origin: Vector2 = Vector2.ZERO
var _vx: float = 0.0
var _vy: float = 0.0                                  # px/s, UP is positive here (as the concept's fan is written)
var _floor_y: float = 0.0
var _x_min: float = -INF
var _x_max: float = INF
var _t: float = 0.0
var _sprite: Sprite2D = null
var _player: Node2D = null
var _done: bool = false


## Throw glob `glob_row` of the fan from `origin` (world) at (vx, vy) px/s - vy UP - to come down on the floor line `floor_y`, between the walls `x_min` / `x_max`.
func launch(glob_row: int, origin: Vector2, vx: float, vy: float, floor_y: float, dmg: int, x_min: float = -INF, x_max: float = INF) -> void:
	row = clampi(glob_row, 0, ROWS - 1)
	_origin = origin
	_vx = vx
	_vy = vy
	_floor_y = floor_y
	damage = dmg
	_x_min = x_min
	_x_max = x_max


func _ready() -> void:
	z_index = 1                                       # the actor layer, like every shot
	add_to_group("mucus_glob")
	global_position = _origin
	_player = get_tree().get_first_node_in_group("player")
	_sprite = Sprite2D.new()
	_sprite.texture = SHEET
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.offset = -CENTRE
	add_child(_sprite)
	_show_frame()


## Where the glob is `t` seconds after it left the bud (no walls): thrown_can's gravity on the throw (the same formula the concept draws it with: enemy_concepts_f.throw).
static func position_at(origin: Vector2, vx: float, vy: float, t: float) -> Vector2:
	return origin + Vector2(vx * t, -vy * t + 0.5 * GRAVITY * t * t)


## Seconds until a glob thrown from `h0` px above the floor at vertical speed `vy` (up) is back down on it.
static func flight_time(vy: float, h0: float) -> float:
	return (vy + sqrt(vy * vy + 2.0 * GRAVITY * h0)) / GRAVITY


func _show_frame() -> void:
	if _sprite == null:
		return
	var cell_w: int = int(SHEET.get_width() / float(FRAMES))
	var cell_h: int = int(SHEET.get_height() / float(ROWS))
	_sprite.region_rect = Rect2(mini(int(_t * FPS), FRAMES - 1) * cell_w, row * cell_h, cell_w, cell_h)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	var p := position_at(_origin, _vx, _vy, _t)
	p.x = clampf(p.x, _x_min, _x_max)                 # it comes down against a wall rather than through it
	global_position = p
	_show_frame()
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if is_instance_valid(_player) and _touches_player(p):
		hit_player = true
		if _player.has_method("receive_hit"):
			_player.receive_hit(damage)
		_burst(p.x)
		return
	if p.y >= _floor_y:
		_burst(p.x)


## Is the clot inside the player's body this frame? Their feet and the top of their head, read the way the shots and the speech bubble read them (player.gd `feet_position` / `head_top_position`).
func _touches_player(p: Vector2) -> bool:
	if bool(_player.get("is_rolling")):
		return false
	var feet: Vector2
	var head: Vector2
	if _player.has_method("feet_position") and _player.has_method("head_top_position"):
		feet = _player.feet_position()
		head = _player.head_top_position()
	else:
		feet = Vector2(_player.global_position.x, _player.global_position.y + 33.0)
		head = feet - Vector2(0.0, 59.0)
	var r: float = float(RADIUS[row]) * REACH
	return absf(p.x - feet.x) <= BODY_HALF_WIDTH + r and p.y >= head.y - r and p.y <= feet.y + r * 0.5


func _burst(x: float) -> void:
	_done = true
	var parent := get_parent()
	if parent != null:
		var g = GLOOP.new()
		g.setup(row)
		parent.add_child(g)
		g.global_position = Vector2(x, _floor_y)
		EnemyVoice.at(parent, "bulb", "splat", Vector2(x, _floor_y), -2.0, 600.0)
	landed.emit(x)
	queue_free()
