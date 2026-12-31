extends "res://scripts/gloop.gd"

# WHAT A ROT BLOATED DOES WHEN IT DIES (round 63): SWELL seconds of its body filling where it lies - the warning: it grows, it darkens, it creaks - then it goes. Whoever's feet are within BLAST of its middle at that moment
# takes HARM (a roll carries you through it; a guard has nothing to guard). What is left is a slick: the Bulb's gloop by another name (this script is that one with another picture), it slows whoever wades in it for
# POOL_LIFE seconds and thins away. The body's own Death strip waits while it swells and begins when it bursts, so the picture and the harm are the same moment.
# The node owns the timing and the picture only: the creature was dead, recorded and passable before it was made, so leaving in the middle of it loses nothing.

const SWELL := 0.75
const BLAST := 62.0
const HARM := 1
const POOL_LIFE := 12.0
const POOL := preload("res://assets/rot/pool.png")               # tools/art/rot.py `pool`: POOL_FRAMES cells, the slick spreading
const POOL_FRAMES := 5
const POOL_AT := Vector2(60.0, 13.0)                             # the floor line at its middle, in the cell
const POOL_HALF := 46.0
const POOL_STEP := 0.07
const TONES := [Color("2f2715"), Color("6d602e"), Color("8f8048"), Color("5a4d4e")]

var burst: bool = false
var _body: AnimatedSprite2D = null
var _scale0: Vector2 = Vector2.ONE
var _pos0: Vector2 = Vector2.ZERO
var _low: float = 0.0


## `body` = the dead thing's own sprite, already playing its Death: it is put back on its feet, breathing, until it goes.
func setup(body) -> void:
	_body = body
	_scale0 = body.scale
	_pos0 = body.position
	body.play("Idle")
	var tex: Texture2D = body.sprite_frames.get_frame_texture("Idle", 0)
	_low = tex.get_size().y * 0.5 * absf(body.scale.y) if tex != null else 0.0


func _ready() -> void:
	super()
	add_to_group("rot_burst")
	_sprite.texture = POOL
	_sprite.offset = -POOL_AT
	_sprite.visible = false
	EnemyVoice.at(self, "crawler_rotten", "swell", global_position)


func half_width() -> float:
	return POOL_HALF


func _physics_process(delta: float) -> void:
	if burst:
		super(delta)
		return
	_age += delta
	if is_instance_valid(_body):
		var k := clampf(_age / SWELL, 0.0, 1.0)
		var s := Vector2(1.0 + 0.22 * k, 1.0 + 0.62 * k * k) * (1.0 + 0.025 * sin(_age * 38.0) * k)
		_body.scale = _scale0 * s
		_body.position = _pos0 - Vector2(0.0, _low * (s.y - 1.0))          # it fills upward: its underside stays on the boards
		_body.self_modulate = Color.WHITE.lerp(Color(1.0, 0.86, 0.62), k)
	if _age >= SWELL:
		_go()


func _go() -> void:
	burst = true
	_age = 0.0
	_sprite.visible = true
	_show_frame()
	if is_instance_valid(_body):
		_body.scale = _scale0
		_body.position = _pos0
		_body.self_modulate = Color.WHITE
		_body.play("Death")
	EnemyVoice.at(self, "crawler_rotten", "burst", global_position)
	_spray()
	if in_blast():
		_player.receive_hit(HARM)


## Is the player standing in it as it goes?
func in_blast() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if not is_instance_valid(_player) or bool(_player.get("is_rolling")):
		return false
	var below: float = EnemyFeet.collision_bottom(_player)
	var feet_y: float = _player.global_position.y + (below if below > 0.0 else 33.0)
	return absf(_player.global_position.x - global_position.x) <= BLAST and absf(feet_y - global_position.y) <= PLANE_TOLERANCE


func _show_frame() -> void:
	if _sprite == null:
		return
	var w := POOL.get_width() / POOL_FRAMES
	_sprite.region_rect = Rect2(mini(int(_age / POOL_STEP), POOL_FRAMES - 1) * w, 0, w, POOL.get_height())
	_sprite.modulate.a = 1.0 if _age <= POOL_LIFE else clampf(1.0 - (_age - POOL_LIFE) / FADE, 0.0, 1.0)
	if _age >= POOL_LIFE + FADE:
		queue_free()


func _spray() -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 26
	p.lifetime = 0.8
	p.z_index = 2
	p.position = Vector2(0.0, -16.0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(24.0, 8.0)
	p.direction = Vector2(0.0, -1.0)
	p.spread = 80.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 190.0
	p.gravity = Vector2(0.0, 420.0)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.6, 0.85])
	g.colors = PackedColorArray(TONES)
	p.color_initial_ramp = g
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
