extends "res://scripts/enemy_zombie_standard.gd"

# THE OVERGROWN SERVANT (round 59; owner 2026-12: "a standard servant enemy that is now overgrown with plant rot, and hits hard but is more fire damagable"; "do the variant AI types. Change their
# behaviours and stats"). A Servant the plants have taken, on the floors they have taken (scripts/enemy_variants.gd says which slots: floors 12-6, standing by something growing). Its numbers are its row in
# data/enemy_kinds.json (docs/ENEMY_AI_TABLE.md section 4); what it does differently:
#
#   ROOTED      it stands where it has taken root and makes no sound: no moan, no wandering, and it is not a wall (you can squeeze by). It wakes when somebody walks within WAKE_RANGE, at a noise, at a hit or a
#               shove, or when a fire comes near. Somebody CREEPING past (crouched, not hidden from it, simply slow and low) does not wake it. That is the way round it, and it costs time.
#   TEARS LOOSE waking takes TEAR_TIME: a "!", a rustle, a shudder and a burst of leaves, then it comes. That is the warning: it never strikes from the root.
#   SLOW, HARD  slower and shorter-sighted than a Servant, tougher, and its blow is 2 with a longer wind-up.
#   ROOTS AGAIN lost you and found nothing for REROOT_AFTER: it takes root where it stands.
#   DRY TINDER  fire bites every BURN_EVERY (a Servant: 1.5 s) for BURN_DAMAGE (a Servant: 1). It knows it, too: `fire_sense` with a wider margin.

const WAKE_RANGE := 80.0
const TEAR_TIME := 0.7
const REROOT_AFTER := 14.0
const BURN_EVERY := 1.0
const BURN_DAMAGE := 2
const HP_SCALE := 1.6
const RUSTLE := [preload("res://assets/audio/room/rustle_0.wav"), preload("res://assets/audio/room/rustle_1.wav"), preload("res://assets/audio/room/rustle_2.wav")]
const LEAF_TONES := [Color("7cb84c"), Color("3f7a34"), Color("a8c45c"), Color("bca45a")]

var rooted: bool = true
var _tear_t: float = 0.0
var _still_t: float = 0.0
var _root_look: float = 0.0
var _sway0: Vector2 = Vector2.ZERO


func _ready() -> void:
	super()
	SPEED = 28.0
	DETECTION_RANGE = 70.0
	ATTACK_DAMAGE = 2
	ATTACK_WIND = 1.0
	max_hp = int(ceil(max_hp * HP_SCALE))
	current_hp = max_hp
	corpse_kind = "overgrown"
	add_to_group("overgrown")
	_sway0 = animated_sprite.position


## Is it standing in its roots? (Not on the stairs, not scripted, not tearing loose.)
func is_rooted() -> bool:
	return rooted and not is_dead and not stair_mode and not tutorial_scripted


func _physics_process(delta: float) -> void:
	if _tear_t > 0.0 and not is_dead:
		_tear_tick(delta)
		return
	if is_rooted():
		_rooted_tick(delta)
		return
	super(delta)
	if is_dead or stair_mode:
		return
	if state == "idle" and mind == "" and alert_timer <= 0.0 and fire_mode == "":
		_still_t += delta
		if _still_t >= REROOT_AFTER:
			_take_root()
	else:
		_still_t = 0.0


func _take_root() -> void:
	rooted = true
	_still_t = 0.0
	velocity.x = 0.0
	prey = null
	_seen_valid = false


func _rooted_tick(delta: float) -> void:
	state = "idle"
	velocity.x = 0.0
	hurt_timer = maxf(0.0, hurt_timer - delta)
	if ENEMY_PLANE.tick(self, delta):
		return
	_make_passable_to_player()
	if animated_sprite.animation != "Idle":
		animated_sprite.play("Idle")
	animated_sprite.speed_scale = 0.45                    # it barely breathes
	move_and_slide()
	ENEMY_PLANE.hold(self)
	if on_fire or alert_timer > 0.0:                      # (a remembered one that was awake when you left is awake still)
		wake()
		return
	_root_look -= delta
	if _root_look > 0.0:
		return
	_root_look = 0.1
	if _somebody_near() or _fire_near():
		wake()


func _somebody_near() -> bool:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	if is_instance_valid(player) and _reach_to_player() <= WAKE_RANGE and player.get("is_crouching") != true and not Stealth.sight_blocked(self, player):
		return true
	return false


func _fire_near() -> bool:
	var fx := FireSense.nearest_fire_x(self)
	return not is_nan(fx) and absf(fx - global_position.x) < FireSense.RETREAT * FireSense.margin(self)


## It comes out of its roots. `now` skips the shudder (a blow has already landed on it).
func wake(now: bool = false) -> void:
	if not rooted or is_dead:
		return
	rooted = false
	_still_t = 0.0
	animated_sprite.speed_scale = 1.0
	_leaf_burst()
	moan_player.stream = RUSTLE.pick_random()
	moan_player.pitch_scale = randf_range(0.62, 0.78)
	moan_player.play()
	EnemyMind.tell(self, "alert")
	if not now:
		_tear_t = TEAR_TIME


func _tear_tick(delta: float) -> void:
	_tear_t -= delta
	velocity.x = 0.0
	state = "recovering"
	state_timer = 0.0
	var k := clampf(_tear_t / TEAR_TIME, 0.0, 1.0)
	animated_sprite.position = _sway0 + Vector2(sin(_tear_t * 46.0) * 2.0 * k, 0.0)       # it strains at the roots
	if is_instance_valid(player):
		animated_sprite.flip_h = player.global_position.x < global_position.x
	move_and_slide()
	ENEMY_PLANE.hold(self)
	if _tear_t <= 0.0:
		_free()


func _free() -> void:
	_tear_t = 0.0
	animated_sprite.position = _sway0
	if is_dead:
		return
	state = "chase"
	state_timer = 0.0
	animated_sprite.play("Walk")
	if is_instance_valid(player) and _reach_to_player() <= WAKE_RANGE * 1.6 and not Stealth.sight_blocked(self, player):
		super.alert_to_noise(6.0)                         # it was you: it knows where you are


func alert_to_noise(duration: float = 6.0, source: Vector2 = Vector2.INF) -> void:
	super(duration, source)
	wake()


func receive_damage(amount: int, damage_type: String) -> void:
	_struck()
	super(amount, damage_type)


func receive_push(force: float) -> void:
	_struck()
	super(force)


func _struck() -> void:
	wake(true)
	if _tear_t > 0.0:
		_free()


func burn_tick(delta: float) -> void:
	if is_dead:
		return
	_burn_acc += delta
	if _burn_acc >= BURN_EVERY:
		_burn_acc = 0.0
		current_hp -= BURN_DAMAGE
		if current_hp <= 0:
			_die()


func _die() -> void:
	rooted = false
	_tear_t = 0.0
	animated_sprite.position = _sway0
	animated_sprite.speed_scale = 1.0
	super()


## Leaves shaken off it, falling: one short burst, lit like everything else in the corridor.
func _leaf_burst() -> void:
	var p := CPUParticles2D.new()
	p.name = "LeafBurst"
	p.one_shot = true
	p.explosiveness = 0.75
	p.amount = 14
	p.lifetime = 1.1
	p.position = Vector2(0.0, 2.0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(15.0, 24.0)
	p.direction = Vector2(0.0, -1.0)
	p.spread = 75.0
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 46.0
	p.gravity = Vector2(0.0, 95.0)
	p.angular_velocity_min = -220.0
	p.angular_velocity_max = 220.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.0
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.6, 0.85])
	g.colors = PackedColorArray(LEAF_TONES)
	p.color_initial_ramp = g
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
