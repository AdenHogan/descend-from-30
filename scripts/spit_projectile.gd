extends Node2D

# THE POD'S SPIT: a glob of bile LOBBED at the player. Frames are the generator's own sheet (tools/art/creatures.py write_spit: six frames of 64 x 64 at the monsters' scale), sliced at runtime so no extra .tres is needed.
#
# IT FLIES AN ARC (owner 2026-12-07, from the creature GIFs: the shot came out LEVEL while the bud's mouth opens on a diagonal, so it looked like it was clipping through the plant - "arc the attack up and down similar to its larger
# version"): it leaves the mouth rising at LOB_ANGLE - the way the open bud points (the Attack strip's frame 4) - at the same SPEED sideways as before, tops out, and comes down to be AIM_HEIGHT above the floor when it has flown to
# where the player stood when it was spat, which is chest and head to a standing player and a hand's breadth over a crouching one. Gravity is whatever makes that so for the distance (a far target gets a lazy arc, a near one
# a short sharp one); the shot is flown ANALYTICALLY (as scripts/mucus_glob.gd is), so where the picture is is where the hit is. What the arc changes, and what it does not:
#   - a player who stands still is hit standing and missed crouching, exactly as with the level shot (the numbers are in tests/pod_test.gd);
#   - the glob is not aimed AHEAD, so a player walking AT the Pod can be passed under the top of the arc (and a crouch-walk away from it is hit once they are far enough off): the Bulb's lobs are dodged the same way;
#   - it does not vanish at the end of its range any more: it comes down on the floor and splashes there (scripts/spit_splat.gd FLOOR), and on a person it bursts across them (BODY).
# A rolling player is passed through, as with every other shot.

const SHEET := preload("res://assets/monsters/spit.png")       # tools/art/creatures.py write_spit (was the bought SpittingZombie - Projectile sheet)
const SPLAT := preload("res://scripts/spit_splat.gd")
const PLAYER := preload("res://scripts/player.gd")             # the heights of a standing / crouching head (a stand-in for the player that has no body of its own is read through them)
const FRAME := 64
# The glob is drawn at its own size (owner 2026-12-03, a screenshot of one bigger than the spitter that spat it: "this green glob is way too big, it needs reducing"). The sheet is drawn at the
# monsters' own scale (tools/art/creatures.py write_spit, K = 2, as every creature is); it was shown at x2 on top of that — the stale scale of the OLD small sheet — so it flew at ~76 x 36 px against
# the spitter's 80 wide. x1: ~38 x 18.
const DRAW_SCALE := 1.0
const CENTRE_DX := 2.8             # px: the blob's middle is this far ahead of its 64 px cell's middle (write_spit draws it at design column 24.4), so the sprite is shifted back to put the BLOB on the node
const SPEED := 260.0               # px/s sideways, the whole way (unchanged since the first level shot)
const LOB_ANGLE := 24.0            # degrees above level as it leaves the mouth
const AIM_HEIGHT := 64.0           # px above the floor: where its middle is when it has flown to where the player stood (a standing head is 59, a crouching one 43)
const MIN_AIM_DIST := 40.0         # a target nearer than this (a Pod cornered against the player) is aimed at as if it were this far, so the arc stays a sane one
const MAX_AIM_DIST := 340.0
const MIN_GRAVITY := 60.0          # px/s^2: it always comes down
const MAX_LIFE := 4.0              # seconds: a safety net - it is on the floor long before this
const BODY_HALF_WIDTH := 13.0      # the player's capsule radius
const BLOB_RADIUS := 9.0           # px: the edge of the drawn glob (10 px across the sheet's frames) that counts as touching
const FEET_BELOW_ORIGIN := 33.0    # a stand-in without a body: its feet are this far below its origin (the player's: origin 386, feet 419)

var damage: int = 1                # the gun cabinet's key carrier spits for 2
var hit_player: bool = false       # it burst on the player (a record for tests / the log)
var _dir: float = 1.0
var _origin: Vector2 = Vector2.ZERO
var _vy: float = 0.0               # px/s, UP is positive (as scripts/mucus_glob.gd writes its lobs)
var _g: float = 0.0                # px/s^2 down
var _floor_y: float = INF
var _aimed: bool = false
var _t: float = 0.0
var _done: bool = false
var _sprite: AnimatedSprite2D = null
var _player: Node2D = null


## Spit it from `origin` (world, the mouth) toward `dir` (+1 right, -1 left) at where the player stands now (`aim_x`), on the floor line `floor_y`: the arc described above.
func lob(origin: Vector2, dir: float, aim_x: float, floor_y: float) -> void:
	_origin = origin
	_dir = 1.0 if dir >= 0.0 else -1.0
	_floor_y = floor_y
	var t_aim: float = clampf(absf(aim_x - origin.x), MIN_AIM_DIST, MAX_AIM_DIST) / SPEED
	_vy = SPEED * tan(deg_to_rad(LOB_ANGLE))
	var drop: float = (floor_y - AIM_HEIGHT) - origin.y                  # how far BELOW the mouth the aim point is (negative: above it)
	_g = maxf(2.0 * (drop + _vy * t_aim) / (t_aim * t_aim), MIN_GRAVITY)
	_aimed = true


## Where the glob is `t` seconds after it left `origin` (the flight with no floor and no body in the way).
static func position_at(origin: Vector2, dir: float, vy: float, g: float, t: float) -> Vector2:
	return origin + Vector2(dir * SPEED * t, -vy * t + 0.5 * g * t * t)


func _ready() -> void:
	z_index = 1                     # actor layer, like the bodies
	if _aimed:
		global_position = _origin
	else:                           # nobody aimed it: it flies level to the right from wherever it was put (it has no floor to land on, so MAX_LIFE ends it) - no spitter does this; it is only here so a stray one is harmless
		_origin = global_position
	_player = get_tree().get_first_node_in_group("player")
	_sprite = AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("fly")
	frames.set_animation_speed("fly", 12.0)
	frames.set_animation_loop("fly", true)
	@warning_ignore("integer_division")
	var n: int = int(SHEET.get_width() / FRAME)
	for i in range(n):
		var at := AtlasTexture.new()
		at.atlas = SHEET
		at.region = Rect2(i * FRAME, 0, FRAME, FRAME)
		frames.add_frame("fly", at)
	_sprite.sprite_frames = frames
	_sprite.scale = Vector2(DRAW_SCALE, DRAW_SCALE)
	_sprite.flip_h = _dir < 0.0
	_sprite.offset = Vector2(-CENTRE_DX * _dir, 0.0)
	add_child(_sprite)
	_sprite.play("fly")


func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	var p := position_at(_origin, _dir, _vy, _g, _t)
	global_position = p
	rotation = _dir * atan2(-_vy + _g * _t, SPEED)                       # nose along its flight (the sheet is drawn flying right, drops trailing behind; flipped for a glob that flies left)
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if is_instance_valid(_player) and _touches_player(p):
		hit_player = true
		if _player.has_method("receive_hit"):
			_player.receive_hit(damage)
		_end(_impact_point(p), true)
		return
	if p.y + BLOB_RADIUS >= _floor_y:
		_end(Vector2(p.x, _floor_y), false)
		return
	if _t >= MAX_LIFE:
		queue_free()


## The player's body this frame: x +- BODY_HALF_WIDTH, from the top of their head to their feet - the same measure the other shots use (player.gd feet_position / head_top_position, so a crouch, a kneel at the pack or a lane
## off is already in it); a stand-in without those is read as a body 33 below its origin and as tall as a standing or crouching head.
func _body_box() -> Rect2:
	var feet_x: float
	var feet_y: float
	var head_y: float
	if _player.has_method("feet_position") and _player.has_method("head_top_position"):
		var feet: Vector2 = _player.feet_position()
		feet_x = feet.x
		feet_y = feet.y
		head_y = _player.head_top_position().y
	else:
		var crouch: bool = _player.get("is_crouching") == true
		feet_x = _player.global_position.x
		feet_y = _player.global_position.y + FEET_BELOW_ORIGIN
		head_y = feet_y - (PLAYER.HEAD_HEIGHT_CROUCH if crouch else PLAYER.HEAD_HEIGHT_STAND)
	return Rect2(feet_x - BODY_HALF_WIDTH, head_y, BODY_HALF_WIDTH * 2.0, feet_y - head_y)


## Is the blob (a circle of BLOB_RADIUS) touching the body? A roll goes under it.
func _touches_player(p: Vector2) -> bool:
	if _player.get("is_rolling") == true:          # (a stand-in without the property reads null: `== true` is false for it, where bool(null) is an error)
		return false
	var box := _body_box()
	var nearest := Vector2(clampf(p.x, box.position.x, box.end.x), clampf(p.y, box.position.y, box.end.y))
	return p.distance_to(nearest) <= BLOB_RADIUS


## Where it struck: the nearest point of the body to the blob's middle (so a glob that clips the top of a head splashes ON the head, not in the air above it).
func _impact_point(p: Vector2) -> Vector2:
	var box := _body_box()
	return Vector2(clampf(p.x, box.position.x, box.end.x), clampf(p.y, box.position.y, box.end.y))


## It has ended: splash it where it did (on the person it hit, which carries it for its half second; or on the floor) and go.
func _end(at: Vector2, on_player: bool) -> void:
	_done = true
	var host: Node = _player if (on_player and is_instance_valid(_player)) else get_parent()
	if host != null and is_instance_valid(host):
		var splat = SPLAT.new()
		splat.setup(SPLAT.BODY if on_player else SPLAT.FLOOR, _dir)
		host.add_child(splat)
		splat.global_position = at.round()
		EnemyVoice.at(get_parent(), "spitter", "splat", at, 0.0 if on_player else -3.0, 600.0)
	queue_free()
