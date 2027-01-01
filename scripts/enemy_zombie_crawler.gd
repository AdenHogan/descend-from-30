extends "res://scripts/enemy_zombie_standard.gd"

# The Crawler: low to the ground, SLOW, FRAGILE — but it HITS HARD. It drags itself
# along and drops in a hit or two, yet a bite from it does DOUBLE damage, so letting
# one reach you hurts. A push is a GENERAL push on it like every other enemy (real
# knockback); its collision box (scene) is TALLER than the sprite is low, so the shove
# connects even into the blank space above the body instead of whiffing on the floor.
# Stat/behaviour reskin of the standard AI; see docs/THREE_RUN_ARC.md enemy variety.
#
# THE BURST (owner 2026-12-06: "when it dies it should explode into two smaller, weaker, but faster and more dangerous halves. Easy to kill because of their effectively one hit to kill, but
# still they are dangerous. That would differentiate that enemy design from the standard enemy."). A Bloated that dies bursts - its Death strip is a burst, not a slump - and two HALVES
# (scenes/enemy_zombie_crawler_half.tscn, scripts/enemy_zombie_crawler_half.gd, which owns their numbers) squirt out of the puddle and come for you. A half is KEYLESS (never in the floor's record:
# it is not remembered when you leave and cannot follow you by the stairs), never bursts itself (a half's death is the slump), rolls no loot, and no more than HALF_CAP of them live on a floor.
const HALF_SCENE := "res://scenes/enemy_zombie_crawler_half.tscn"   # (loaded when the first burst needs it: the half's script extends THIS one, so a preload here would be a cycle)
const HALF_COUNT := 2
const HALF_CAP := 8              # live halves at once, floor-wide: a nest dying together cannot flood a room
var bursts_into_halves := true   # false for the half itself


func _ready() -> void:
	super()
	SPEED = 26.0                 # SLOW — it crawls (standard is 40)
	DETECTION_RANGE = 130.0      # still senses you from a fair way and drags over
	ATTACK_RANGE = 30.0          # its real reach is the contact floor, 60 (an 80 px body) - +8 more from floor 25 down (the descent ramp)
	BLOW_REST = 0.8
	BREACH_HP = 0
	ATTACK_DAMAGE = 2            # DOUBLE damage per bite — the trade-off for being slow/weak
	max_hp = maxi(1, int(round(max_hp * 0.55)))   # fragile
	current_hp = max_hp
	add_to_group("crawler")
	corpse_kind = "crawler"      # its own burst skin lies there when you come back, not a Servant's body (round 59)
	SYNC_CADENCE = false         # the blob's own rate: it humps forward in step with its drawn wave (`_physics_process`)


# THE HUMP (owner 2026-11-21, the motion review: "each type moving differently"): the blob has no feet to slide, so its speed follows its drawn WAVE - a surge as the heap
# humps forward, a near-stop as it gathers - averaging the old crawl speed (0.25 + 1.5 x a 0..1 wave has mean 1).
var _hump_base := 0.0
var _hump_written := 0.0


func _hump() -> void:
	if animated_sprite != null and animated_sprite.animation == "Walk" and animated_sprite.speed_scale != 1.0 and wall_mode == "":
		animated_sprite.speed_scale = 1.0                              # (back from a quick pounce bite)
	if wall_mode == "" and pounce == "" and not is_dead and animated_sprite != null and animated_sprite.animation == "Walk":
		if _hump_base <= 0.0 or absf(SPEED - _hump_written) > 0.01:
			_hump_base = SPEED                 # (first frame, or something - a revenant's boost - changed it)
		var h: float = 0.5 + 0.5 * sin(TAU * float(animated_sprite.frame) / 12.0 - 2.6)          # (fastest as its back end slides in after it, frame 8 of 12: round 89's walk)
		_hump_written = _hump_base * (0.25 + 1.5 * h)
		SPEED = _hump_written


# ---------------------------------------------------------------------------------------------
# THE POUNCE (enemy AI pass): slow as it is, a crawler that has closed to striking distance GATHERS —
# a half-second coil, flat to the floor, tinted — then LUNGES a short, fast burst at you and bites the
# instant it lands. The tell is the coil: sprint away, shove it, or hit it and the pounce is off; stand
# and let it come and a fast bite follows. One pounce per POUNCE_COOLDOWN, never while hurt, never from
# the wall (that's the drop).
# ---------------------------------------------------------------------------------------------
const POUNCE_MAX := 130.0        # starts when the gap (horizontal) is inside this...
# ...and outside its bite reach + 2 (closer than that it simply bites): 62 on the easy floors, 70 once the reach bonus is in
func _pounce_min() -> float:
	return _attack_reach() + 2.0
const POUNCE_WIND := 0.55        # the coil (the tell)
const POUNCE_TIME := 0.26        # the leap
const POUNCE_SPEED := 330.0
const POUNCE_COOLDOWN := 3.6
const POUNCE_BITE_WIND := 0.25   # the bite after a landed pounce comes quick (a normal bite winds up 0.8s)
const POUNCE_TINT := Color(1.0, 0.72, 0.68)

# The numbers above are the Bloated's; these are what the logic reads, so a kind made of its flesh (the half) can pounce its own way by setting them in its `_ready`.
var pounce_max := POUNCE_MAX
var pounce_wind := POUNCE_WIND
var pounce_time := POUNCE_TIME
var pounce_speed := POUNCE_SPEED
var pounce_cooldown := POUNCE_COOLDOWN
var pounce_bite_wind := POUNCE_BITE_WIND

var pounce: String = ""          # "" | "wind" | "leap"
var _pounce_t := 0.0
var _pounce_cd := 1.0            # the first one isn't instant on sight
var _pounce_dir := 1.0


func _ai_override(reach: float, distance: float, detection: float) -> bool:
	var dt := get_physics_process_delta_time()
	if _pounce_cd > 0.0:
		_pounce_cd -= dt
	if wall_mode != "" or tutorial_scripted or stair_mode or is_dead:
		_end_pounce(false)
		return false
	match pounce:
		"wind":
			_pounce_t -= dt
			velocity.x = 0.0
			animated_sprite.play("Idle")
			if _pounce_t <= 0.0 and not FireSense.path_clear(self, _pounce_dir, pounce_speed * pounce_time):
				_end_pounce(true)                    # a fire was lit in its way while it coiled
				return false
			if _pounce_t <= 0.0:
				pounce = "leap"
				_pounce_t = pounce_time
				animated_sprite.modulate = Color.WHITE
				animated_sprite.play("Walk")
			return true
		"leap":
			_pounce_t -= dt
			velocity.x = _pounce_dir * pounce_speed
			animated_sprite.flip_h = _pounce_dir < 0.0
			var landed: bool = reach <= _attack_reach()
			if _pounce_t <= 0.0 or landed:
				_end_pounce(true)
				if landed:
					state = "attack"                 # it bites the moment it lands
					state_timer = pounce_bite_wind
					_crowd_bonus = 0.0
					animated_sprite.play("Attack")
					animated_sprite.speed_scale = ATTACK_WIND / pounce_bite_wind          # the Attack art is timed for an ATTACK_WIND blow (0.8 s here): this bite lands in 0.25 s, so it plays that much faster
					velocity.x = 0.0
			return true
	# not pouncing: start one?
	if _pounce_cd <= 0.0 and hurt_timer <= 0.0 and distance <= detection \
			and reach < INF and reach <= pounce_max and reach > _pounce_min() \
			and FireSense.path_clear(self, signf(player.global_position.x - global_position.x), reach) \
			and ENEMY_CROWD.my_turn(self, player, [pounce_wind + _leap_time() + pounce_bite_wind]):          # (one of a pack springs at a time: enemy_crowd.gd "TAKING TURNS")
		pounce = "wind"
		_pounce_t = pounce_wind
		_pounce_dir = signf(player.global_position.x - global_position.x)
		if _pounce_dir == 0.0:
			_pounce_dir = 1.0
		animated_sprite.flip_h = _pounce_dir < 0.0
		animated_sprite.modulate = POUNCE_TINT
		velocity.x = 0.0
		state = "chase"
		EnemyVoice.say(self, "strike")               # the squeal of the coil: it lasts through the leap, so the bite it lands with has no cry of its own
		return true
	return false


## A pounce is a blow on its way from the coil on (enemy_crowd.gd "TAKING TURNS").
func blows_due() -> Array:
	match pounce:
		"wind":
			return [_pounce_t + _leap_time() + pounce_bite_wind]
		"leap":
			return [minf(_pounce_t + POUNCE_JOINS, _leap_time()) + pounce_bite_wind]
	return super()


## How long the leap will really take from here: it bites the moment it lands, so from close by that is sooner than the whole leap.
const POUNCE_JOINS := 0.06       # s: the three or four frames between the coil, the leap and the bite (each is taken up on the frame after the last one ends; measured: 0.055 to 0.066 from every distance)
func _leap_time() -> float:
	return clampf((_reach_to_player() - _attack_reach()) / pounce_speed, 0.0, pounce_time) + POUNCE_JOINS


## Stop pouncing (a hit, a shove, the leap done, the wall). `cool` = start the cooldown.
func _end_pounce(cool: bool) -> void:
	if pounce == "" and not cool:
		return
	if pounce != "" and cool:
		_pounce_cd = pounce_cooldown
	pounce = ""
	if animated_sprite != null and not is_dead:
		animated_sprite.modulate = Color.WHITE


# ---------------------------------------------------------------------------------------------
# ON THE WALL (owner round 21 — "some crawlers climbing the walls when you enter and dropping down to
# attack"). A crawler in a breach-room NEST can start clinging to the back wall (body upright, head
# up or down) or the ceiling (upside down). Up there it is OFF the plane: no body collision, can't
# reach you, can't be reached by a swing. It creeps a little; when you come close — or it's hit,
# shoved, distracted or a loud noise goes off — it twitches and DROPS: falls under gravity, turning
# the right way up, lands on its floor line and comes for you. Never stuck: every one of those drops
# it, and it's remembered on the floor, never up the wall (_exit_tree).
# ---------------------------------------------------------------------------------------------
const WALL_BODY_OFFSET := Vector2(0.0, -24.0)   # frame px: centres the drawn body (the new louse: centred on the cell, 38 px tall on the bottom row of an 87 px cell) on the node — was (-5.5, -12) for the old art
const WALL_DEPTH_SCALE := 0.85                   # on the back wall it's further away than the lane
const WALL_DROP_RANGE := 95.0                    # |dx| that sets it off (+ a seeded jitter)
const WALL_GRAVITY := 900.0
const WALL_LAND_STUN := 0.35

var wall_mode: String = ""          # "" | "wall" | "ceiling" | "drop"
var _wall_floor_y := 0.0
var _wall_trigger := 0.0            # >0 = counting down to the drop
var _wall_range := WALL_DROP_RANGE
var _wall_vy := 0.0
var _wall_rot0 := 0.0
var _wall_t := 0.0
var _wall_home_x := 0.0
var _wall_scale0 := Vector2.ONE


func start_on_wall(kind: String, floor_y: float, seed_text: String) -> void:
	if animated_sprite == null or is_dead:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	wall_mode = kind
	_wall_floor_y = floor_y
	_wall_home_x = global_position.x
	_wall_range = WALL_DROP_RANGE + rng.randf_range(-25.0, 35.0)
	_wall_t = rng.randf() * 10.0
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	z_index = 0                                           # on the wall: behind everything on the lane
	_wall_scale0 = animated_sprite.scale
	animated_sprite.scale = _wall_scale0 * WALL_DEPTH_SCALE
	animated_sprite.offset = WALL_BODY_OFFSET
	animated_sprite.flip_h = rng.randf() < 0.5
	if kind == "ceiling":
		animated_sprite.flip_v = true
		animated_sprite.rotation = 0.0
		global_position.y = floor_y - 70.0 - rng.randf_range(0.0, 6.0)
	else:
		var head_up := rng.randf() < 0.7
		var r := -PI / 2.0 if head_up else PI / 2.0
		animated_sprite.rotation = -r if animated_sprite.flip_h else r
		global_position.y = floor_y - 38.0 - rng.randf_range(0.0, 14.0)
	_wall_rot0 = animated_sprite.rotation
	animated_sprite.play("Walk")
	animated_sprite.speed_scale = 0.35
	velocity = Vector2.ZERO
	add_to_group("wall_crawler")


func is_on_wall_mode() -> bool:
	return wall_mode == "wall" or wall_mode == "ceiling"


func drop_from_wall(delay: float = 0.0) -> void:
	if not is_on_wall_mode():
		return
	if delay <= 0.0:
		_begin_drop()
	elif _wall_trigger <= 0.0:
		_wall_trigger = delay


func _begin_drop() -> void:
	_wall_trigger = 0.0
	wall_mode = "drop"
	_wall_vy = -40.0 if animated_sprite.flip_v else 0.0   # off the ceiling it kicks free first
	animated_sprite.flip_v = false
	animated_sprite.speed_scale = 1.0
	animated_sprite.play("Attack")
	EnemyVoice.say(self, "drop")


func _land() -> void:
	wall_mode = ""
	global_position.y = _wall_floor_y
	base_walk_y = _wall_floor_y
	animated_sprite.flip_v = false             # (struck on the ceiling it never went through _begin_drop, and walked about upside down for good)
	animated_sprite.speed_scale = 1.0
	animated_sprite.rotation = 0.0
	animated_sprite.offset = Vector2.ZERO
	animated_sprite.scale = _wall_scale0
	z_index = 1
	set_collision_layer_value(1, true)
	set_collision_mask_value(1, true)
	passable_to_player = false
	_make_passable_to_player()                 # solid again only once clear (never lodges you)
	remove_from_group("wall_crawler")
	state = "hit"                              # a beat to gather itself after the fall...
	state_timer = WALL_LAND_STUN
	alert_timer = maxf(alert_timer, 8.0)       # ...then it's coming for you
	animated_sprite.play("Hit")


func _wall_tick(delta: float) -> void:
	_wall_t += delta
	if on_fire and is_on_wall_mode():
		_begin_drop()                          # alight: it lets go (tick below)
	if wall_mode == "drop":
		_wall_vy += WALL_GRAVITY * delta
		global_position.y += _wall_vy * delta
		if is_instance_valid(player):
			global_position.x = move_toward(global_position.x, player.global_position.x, 40.0 * delta)
		animated_sprite.rotation = lerp_angle(animated_sprite.rotation, 0.0, minf(1.0, 10.0 * delta))
		animated_sprite.offset = animated_sprite.offset.lerp(Vector2.ZERO, minf(1.0, 10.0 * delta))
		if global_position.y >= _wall_floor_y:
			_land()
		return
	# creeping about up there
	global_position.x = _wall_home_x + sin(_wall_t * 0.4) * 6.0
	if _wall_trigger > 0.0:
		_wall_trigger -= delta
		animated_sprite.rotation = _wall_rot0 + sin(_wall_t * 40.0) * 0.05       # it twitches
		if _wall_trigger <= 0.0:
			_begin_drop()
		return
	if is_instance_valid(player) and absf(player.global_position.x - global_position.x) < _wall_range:
		drop_from_wall(0.15 + fposmod(_wall_t * 7.3, 0.45))
	elif alert_timer > 0.0:
		drop_from_wall(0.2)


func _physics_process(delta: float) -> void:
	if wall_mode != "" and not is_dead:
		_wall_tick(delta)
		return
	_hump()
	super(delta)


func receive_damage(amount: int, damage_type: String) -> void:
	if wall_mode != "":
		_land()              # hit up there / mid-fall: it's on the floor NOW (a kill never leaves it in the air)
	if pounce != "":
		_pounce_cd = pounce_cooldown * 0.6
		_end_pounce(false)   # a hit breaks the pounce
	super(amount, damage_type)


func receive_push(force: float) -> void:
	if is_on_wall_mode():
		_begin_drop()
	if pounce != "":
		_pounce_cd = pounce_cooldown
		_end_pounce(false)   # a shove breaks it too
	super(force)


func be_distracted(pos: Vector2, duration: float = 6.0) -> void:
	if is_on_wall_mode():
		_begin_drop()
	_end_pounce(false)
	super(pos, duration)


func _die() -> void:
	_end_pounce(false)       # never leave a corpse tinted mid-coil
	if wall_mode != "" and not is_dead:
		_land()              # burnt or bled to death up there: on the floor first, as a blow has it (receive_damage) - a body never hangs on the wall
	var bursts: bool = bursts_into_halves and not is_dead       # (is_dead: a second call into a body already down is not a second burst)
	super()                  # the body goes down (the Death strip IS the burst) - and, below, the halves come out of it
	if bursts:
		_burst_into_halves()


## Two halves, born in the puddle at the instant it bursts and thrown out either way (the half's `begin_emerge`). Nothing is left to chance and nothing can strand: the halves stand on the
## line its body lies on (a balcony's too), are keyless so no record of them exists, and the burst is skipped (the Bloated simply dies) when it is scripted,
## outside the tree, or when the floor already holds HALF_CAP of them.
func _burst_into_halves() -> void:
	var parent := get_parent()
	if parent == null or not is_inside_tree() or wall_mode != "" or stair_mode or tutorial_scripted:
		return
	var live := 0
	for z in get_tree().get_nodes_in_group("crawler_half"):
		if is_instance_valid(z) and z.get("is_dead") != true:
			live += 1
	var scene := load(HALF_SCENE) as PackedScene
	if scene == null:
		return
	var climbing: bool = _plane_climb != 0                                # (never, once it is dead: EnemyPlane.lay_down has put the body on one line or the other)
	var to_balcony: bool = _plane_climb > 0 or (on_balcony_plane and not climbing)
	var line_y: float = _plane_floor_y if (on_balcony_plane or climbing) else position.y      # the origin line it stands on (a balcony's: the room floor line below it)
	for i in HALF_COUNT:
		if live >= HALF_CAP:
			break
		live += 1
		var dir := -1.0 if i == 0 else 1.0
		var h = scene.instantiate()
		h.hp_floor = hp_floor                                             # its reach bonus is the floor's it was born on (a pan backdrop's, its own)
		h.position = Vector2(position.x + dir, line_y)
		parent.add_child(h)
		if to_balcony:
			ENEMY_PLANE.place(h, balcony_center_x, line_y)                # (a balcony's heap bursts on the balcony: the halves are on it too)
		h.begin_emerge(dir, self)


func _exit_tree() -> void:
	# Never remember it up the wall or mid-fall: it comes back standing on its floor line.
	if wall_mode != "":
		global_position.y = _wall_floor_y
	super()
