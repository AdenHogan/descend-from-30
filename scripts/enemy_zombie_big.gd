extends CharacterBody2D

const EnemyFeet = preload("res://scripts/enemy_feet.gd")

const SPEED = 25.0
const DETECTION_RANGE = 130.0
const DETECTION_VARIANCE = 45.0   # +/- band for per-zombie aggro variance
const SEPARATION_RADIUS = 14.0    # small: allow tight overlap, just avoid perfect stacking
const SEPARATION_STRENGTH = 12.0
const ATTACK_RANGE = 50.0   # its contact floor (35 + 13 + 7 = 55) wins; +8 more from floor 25 down (the descent ramp, `_reach_bonus`)
const PUSH_FRICTION = 0.70
const HIT_DURATION = 0.6
# No knockdown state — big zombie cannot be knocked down

var animated_sprite: AnimatedSprite2D
var player: Node2D = null
var state = "idle"
var state_timer = 0.0
var spawn_key: String = ""
# The floor this enemy belongs to, for its seeded HP roll. A stair-pan backdrop builds the
# NEXT floor while current_floor is still this one, so the spawner sets it explicitly —
# otherwise the same enemy rolled different HP depending on whether you arrived by stairs
# or by a fade. -1 = WorldState.current_floor (the live spawn, where they're the same).
var hp_floor: int = -1
var drops_key: bool = false
var key_target_apartment: String = ""
var key_dropped: bool = false  # Guard against double drops
# Corridor BOSS (runs 2/3, docs/THREE_RUN_ARC.md): a tougher roaming Big Zombie set
# loose on a building floor. Guards nothing, so drops NO key — but drops BETTER loot.
# building_floors sets this true (before add_child) for a floor_has_boss spawn.
var is_corridor_boss: bool = false

var max_hp: int = 20
var current_hp: int = 20
var is_dead: bool = false
var detection_range: float = DETECTION_RANGE
# The balcony plane + hurt blink — same rules as the standard family (scripts/enemy_plane.gd,
# scripts/enemy_hurt.gd).
const ENEMY_PLANE := preload("res://scripts/enemy_plane.gd")
const ENEMY_HURT := preload("res://scripts/enemy_hurt.gd")
const ENEMY_CROWD := preload("res://scripts/enemy_crowd.gd")
const PUSH_PASS_TIME := 1.6   # a shove can't stun or move the big one — it opens a gap to slip past (the
							  # push itself locks you 0.8s, so this leaves ~0.8s to step in; once
							  # overlapping it stays passable until you're clear — never a jam)
var on_balcony_plane: bool = false
var balcony_center_x: float = 0.0
@warning_ignore("unused_private_class_variable")
var _plane_floor_y: float = 0.0
@warning_ignore("unused_private_class_variable")
var _plane_climb: int = 0
@warning_ignore("unused_private_class_variable")
var _plane_idle_t: float = randf_range(3.0, 10.0)
@warning_ignore("unused_private_class_variable")
var _plane_scale0: Vector2 = Vector2.ZERO
@warning_ignore("unused_private_class_variable")
var _plane_pos0: Vector2 = Vector2.ZERO
var _plane_passable: bool = false
var _crowd_bonus: float = 0.0      # extra reach my crowd rank gave the attack in progress (enemy_crowd.gd)
var ATTACK_WIND := 1.2             # s: the blow lands this long after it begins
var ATTACK_DAMAGE := 2             # stages of health a blow takes (doubled while it is alight, as every kind's)
const FOLLOW_THROUGH := 0.35       # the end of its Attack strip: the arms coming back (as every kind's: enemy_zombie_standard.gd)
var BLOW_REST := 0.6               # after its own blow, before it may begin another (enemy_crowd.gd "TAKING TURNS"; `attack_rest` in data/enemy_kinds.json)
var blow_ago := 99.0               # seconds since its last blow came down (landed or not)
var waited_frame := -999           # the last physics frame on which it was in reach with its swing ready and held for its turn
var _push_pass_timer: float = 0.0  # a push can't move me, but lets the player slip past for this long
var hurt_timer: float = 0.0

# On fire: a big zombie standing in flame catches too (flame overlay + burn DoT).
# Big and slow, so it cooks in the fire — same rule as the player and the standard.
const ENEMY_FIRE := preload("res://scripts/enemy_fire.gd")
const BODY_SMOKE := preload("res://scripts/body_smoke.gd")
var on_fire: bool = false: set = _set_on_fire
var _fire_fx = null
# Set alight by a WEAPON (a Fuel-Soaked / Incendiary mod — WeaponAffliction): the floor's fire
# bookkeeping resets on_fire from the fire field every frame, so while this is set it can't put
# the weapon's fire out. Cleared when the burn runs out or I die.
var weapon_lit: bool = false
var _burn_acc: float = 0.0
const BURN_INTERVAL := 1.5


func _set_on_fire(v: bool) -> void:
	if v == on_fire:
		return
	if not v and weapon_lit and not is_dead:
		return                         # a weapon-set fire burns on until WeaponAffliction ends it
	on_fire = v
	if not v:
		_burn_acc = 0.0
	if v and _fire_fx == null:
		_fire_fx = ENEMY_FIRE.new()
		_fire_fx.position = Vector2(0, -10)
		add_child(_fire_fx)
		FireSound.caught(self)
		if not is_dead:
			EnemyVoice.say(self, "hurt")
	elif not v and _fire_fx != null:
		_fire_fx.queue_free()
		_fire_fx = null


func burn_tick(delta: float) -> void:
	# Fire damage-over-time: a quiet hit on a cadence (no flinch) until it kills me.
	if is_dead:
		return
	_burn_acc += delta
	if _burn_acc >= BURN_INTERVAL:
		_burn_acc = 0.0
		current_hp -= 1
		if current_hp <= 0:
			_die()
# Gunfire (and future noise sources) override detection range while this runs.
var alert_timer: float = 0.0
# THE DEAD THINK A LITTLE (scripts/enemy_mind.gd, docs/NPC_AI.md) — the same fields the standard zombie carries.
var _alert_positional: bool = false
var prey: Node2D = null
var mind: String = ""
var mind_x: float = 0.0
var mind_t: float = 0.0
var _seen_x: float = 0.0
var _seen_valid: bool = false
var _look_t: float = 0.0
var _spread_cd: float = 0.0
var ai_tell: AiTell = null
var flank := Flank.new()         # swing round (scripts/flank.gd)
# Fire intelligence (scripts/fire_sense.gd): the same fields the Servant carries.
var fire_mode: String = ""
var _fire_t: float = 0.0
var _fire_x: float = NAN
var _fire_dir: float = 0.0
var _panic_t: float = 0.0
var _fire_swing: bool = false

# Its voice (scripts/enemy_voice.gd): the same fields the Servant carries. The big one sounds heavier and carries further.
var moan_player: AudioStreamPlayer2D = null
var moan_timer: float = 0.0
var voice_pitch: float = 1.0
var voice_kind: String = ""
var voice_moment: String = ""
var voice_ms: int = -100000


## ONE OF A BREACH'S (round 88, docs/ENEMY_TUNING.md "The breach onslaught"; room.gd `_onslaught_tick`): tougher than its kind, gets up when it is knocked down instead of sometimes dying of it, and hurries while the
## player is still a way off. `rush` is its pace across the room (1 = its own).
var BREACH_HP := 2
var breach_body := false
var rush := 1.0


func make_breach_body() -> void:
	breach_body = true
	max_hp += BREACH_HP
	current_hp = max_hp


func _pace() -> float:
	return rush if rush > 1.0 and is_instance_valid(player) and absf(player.global_position.x - global_position.x) > WorldState.BREACH_RUSH_TO else 1.0


## A noise reached me. With a `source` I go and INVESTIGATE the spot; without one I know where the player is (as before).
func alert_to_noise(duration: float = 6.0, source: Vector2 = Vector2.INF) -> void:
	var was_active := alert_timer > 0.0
	alert_timer = max(alert_timer, duration)
	if source.is_finite():
		if not was_active:
			_alert_positional = true
		EnemyMind.hear(self, source.x)
	else:
		_alert_positional = false


func allows_survivor_prey() -> bool:
	return true


func _ready() -> void:
	# ACTOR LAYER (z 1) — always in front of wall/door backdrop (z 0).
	z_index = 1
	animated_sprite = $AnimatedSprite2D
	animated_sprite.play("Idle")
	EnemyFeet.lift_sprite(self, animated_sprite)   # drawn feet on the player's line, alive or dead (round 33)
	GroundShadow.attach(self, animated_sprite)     # the contact shadow under the feet (scripts/ground_shadow.gd)
	ai_tell = AiTell.attach(self, 112.0, animated_sprite)         # over the DRAWN head (112 is only the fallback for art that cannot be read)
	player = get_tree().get_first_node_in_group("player")
	add_to_group("zombie")
	add_to_group("big_zombie")
	_set_hp_from_floor()
	if is_corridor_boss:
		# A real wall: markedly tougher than an ordinary corridor big, and tinted so it
		# reads as elite even under the time-of-day grade (a per-node modulate stacks with
		# the world CanvasModulate, so it's always "redder than normal"). Scale is left
		# alone — bumping it would move the feet off the 419 floor line (docs/Y_PLANES.md).
		max_hp = int(round(max_hp * 1.6)) + 6
		current_hp = max_hp
		add_to_group("corridor_boss")
		modulate = Color(1.0, 0.66, 0.62)
	_register_zombie_exceptions()
	moan_player = EnemyVoice.open(self)


func _register_zombie_exceptions() -> void:
	# Swarm fix: zombies ignore collisions with each other (mutually), so a group
	# converges and overlaps instead of queueing behind the front one. No layer or
	# mask changes anywhere — walls, player, doors, stairs all untouched.
	for other in get_tree().get_nodes_in_group("zombie"):
		if other != self and other is PhysicsBody2D:
			add_collision_exception_with(other)
			other.add_collision_exception_with(self)


func _set_hp_from_floor() -> void:
	var floor_num = hp_floor if hp_floor >= 0 else WorldState.current_floor
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + str(global_position) + str(floor_num))
	var base = lerp(15.0, 8.0, float(floor_num - 1) / 29.0)
	var variance = rng.randi() % 3 - 1
	max_hp = clamp(int(base) + variance, 6, 20)
	current_hp = max_hp
	var aggro_roll = rng.randf() * 2.0 - 1.0
	detection_range = DETECTION_RANGE + aggro_roll * DETECTION_VARIANCE


func receive_push(_force: float) -> void:
	# The big one can't be shoved back or stunned — it keeps attacking — but a push still makes
	# ROOM: for PUSH_PASS_TIME the player can slip past it (owner round 9: "push to allow movement
	# past it… could help turn the battle"). It stays passable until the player is clear.
	if is_dead:
		return
	_push_pass_timer = PUSH_PASS_TIME
	if is_instance_valid(player) and player is PhysicsBody2D and not _plane_passable:
		add_collision_exception_with(player)
		player.add_collision_exception_with(self)
		_plane_passable = true
	# a small visible give (the sprite rocks back), no knockback and no stun
	if animated_sprite != null:
		var back := -4.0 if (is_instance_valid(player) and player.global_position.x > global_position.x) else 4.0
		var tw := create_tween()
		tw.tween_property(animated_sprite, "position:x", back, 0.08)
		tw.tween_property(animated_sprite, "position:x", 0.0, 0.14)


func strike_reach() -> float:
	if not is_instance_valid(player):
		return _attack_reach()
	return _attack_reach() + ENEMY_CROWD.reach_bonus(ENEMY_CROWD.rank(self, player))


## A shove can't move or stun me, so one that already opened the way again is wasted.
func push_spent() -> bool:
	return is_dead or _push_pass_timer > PUSH_PASS_TIME * 0.6


## The player shouldered a shove into the line I'm standing in: let them slip past, same as a push on me (no rock back).
func make_way() -> void:
	if is_dead:
		return
	_push_pass_timer = maxf(_push_pass_timer, PUSH_PASS_TIME)
	if is_instance_valid(player) and player is PhysicsBody2D and not _plane_passable:
		add_collision_exception_with(player)
		player.add_collision_exception_with(self)
		_plane_passable = true


func is_push_passable() -> bool:
	return _push_pass_timer > 0.0 or _plane_passable


func receive_damage(amount: int, damage_type: String) -> void:
	if is_dead:
		return
	var effective_amount = amount
	match damage_type:
		"bludgeon": effective_amount = max(1, amount - 1)
		"blade":    effective_amount = amount
		"bullet":   effective_amount = amount + 1
	current_hp -= effective_amount
	if current_hp <= 0:
		_die()
		return
	# Enter hit stagger state: blink white, no attacking (never immune — the next hit lands too).
	hurt_timer = HIT_DURATION
	ENEMY_HURT.blink(self, HIT_DURATION)
	state = "hit"
	state_timer = HIT_DURATION
	animated_sprite.play("Hit")
	EnemyVoice.say(self, "hurt")


func is_hurt() -> bool:
	return hurt_timer > 0.0


## A survivor's pretend blow (see enemy_zombie_standard.show_hit): the white flash, no damage, no stagger.
func show_hit() -> void:
	if is_dead:
		return
	ENEMY_HURT.blink(self, 0.24)


func place_on_balcony(cx: float, floor_y: float) -> void:
	ENEMY_PLANE.place(self, cx, floor_y)


# Different planes never collide (the balcony line overlaps the room floor in space). The big has
# no push/passable API of its own, so it keeps the exception itself.
func _plane_collision() -> void:
	if not is_instance_valid(player) or not (player is PhysicsBody2D):
		return
	var differ := not ENEMY_PLANE.same_plane(self, player)
	if differ and not _plane_passable:
		add_collision_exception_with(player)
		player.add_collision_exception_with(self)
		_plane_passable = true
	elif not differ and _plane_passable and _push_pass_timer <= 0.0 \
			and absf(global_position.x - player.global_position.x) > _body_clearance():
		remove_collision_exception_with(player)
		player.remove_collision_exception_with(self)
		_plane_passable = false


func receive_hit_from_gun(outcome: String) -> void:
	if is_dead:
		return
	match outcome:
		"headshot": receive_damage(3, "bullet")
		"body":     receive_damage(2, "bullet")
		"miss":     pass


func _exit_tree() -> void:
	# Same living-enemy memory as the standard zombie: snapshot my state when the
	# floor is left so I'm not re-seeded on return. See WorldState.record_zombie.
	if is_instance_valid(WorldState):
		WorldState.record_zombie(self)


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	EnemyVoice.say(self, "death")
	Foley.fall(self)
	ENEMY_PLANE.lay_down(self)
	if ai_tell != null and is_instance_valid(ai_tell):
		ai_tell.clear()
	prey = null
	WorldState.note_kill()          # journal stat: enemies felled this run
	if is_inside_tree():
		get_tree().call_group("survivor", "on_dead_down", self)     # a defender fighting nearby has been helped (Survivor.on_dead_down)
	if on_fire:                    # died alight → the corpse smoulders (smoke, not flame)
		var sm = BODY_SMOKE.new()
		sm.position = Vector2(0, -10)
		add_child(sm)
	on_fire = false                # the flames go out the instant it dies (clears the fx)
	state = "dead"
	velocity.x = 0
	z_index = 0                    # corpse drops to the floor layer, under the living
	animated_sprite.play("Death")
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)

	if spawn_key != "" and not WorldState.killed_zombies.has(spawn_key):
		WorldState.killed_zombies[spawn_key] = {
			"x": snappedf(global_position.x, 1.0),
			"y": snappedf(global_position.y, 1.0),
			"floor": WorldState.current_floor,
			"scene": WorldState.world_scene_of(self),   # the floor it's IN, not current_scene
			"apartment_id": WorldState.current_apartment_id,
			"type": "big"
		}

	# Big Zombie ALWAYS drops a Bank Notes bundle — a corridor BOSS drops a fatter one. Each
	# drop is REGISTERED at its rested floor position (so a re-entry loads it on the floor, not
	# floating) and the live pickup is TOSSED out of the corpse to bounce down onto it.
	var feet := _drop_feet_y()
	var money_amount = WorldState.cash_found((70 + randi() % 61) if is_corridor_boss else (30 + randi() % 31))   # +20% like every found bundle
	var money_rest = Vector2(global_position.x + 26.0, feet - WORLD_DROP.REST_LIFT)
	var money_key: String = WorldState.add_world_drop("033", money_rest, WorldState.current_floor, {"amount": money_amount})
	var money_drop = preload("res://scenes/world_drop.tscn").instantiate()
	money_drop.item_id = "033"
	money_drop.amount = money_amount
	money_drop.drop_key = money_key
	get_parent().add_child(money_drop)
	money_drop.toss(global_position, feet, 1.0)

	# A corridor boss ALSO drops one genuinely good item (never a key — it guards nothing).
	if is_corridor_boss:
		var loot_id: String = WorldState.boss_loot_item(spawn_key)
		var loot_rest = Vector2(global_position.x - 26.0, feet - WORLD_DROP.REST_LIFT)
		var loot_key: String = WorldState.add_world_drop(loot_id, loot_rest, WorldState.current_floor, {})
		var loot_drop = preload("res://scenes/world_drop.tscn").instantiate()
		loot_drop.item_id = loot_id
		loot_drop.drop_key = loot_key
		get_parent().add_child(loot_drop)
		loot_drop.toss(global_position, feet, -1.0)

	if drops_key and key_target_apartment != "" and not key_dropped:
		key_dropped = true
		_drop_key()

	await animated_sprite.animation_finished
	animated_sprite.pause()


const WORLD_DROP := preload("res://scripts/world_drop.gd")   # for REST_LIFT (rest position)


func _drop_feet_y() -> float:
	# The floor line this rig's feet rest on (collision-bottom) — where a drop settles.
	var cs = get_node_or_null("CollisionShape2D")
	if cs != null and cs.shape is CapsuleShape2D:
		return global_position.y + cs.position.y + (cs.shape as CapsuleShape2D).height * 0.5
	if cs != null and cs.shape is RectangleShape2D:
		return global_position.y + cs.position.y + (cs.shape as RectangleShape2D).size.y * 0.5
	return global_position.y + 45.0


# Reach: horizontal + plane tolerance, never shorter than contact — see the standard's
# _attack_reach (its 35px capsule stops it 48px from the player; the old 50px euclidean range
# only just reached across the origin gap).
func _reach_to_player() -> float:
	if not is_instance_valid(player):
		return INF
	if not ENEMY_PLANE.same_plane(self, player):
		return INF
	if absf(player.global_position.y - global_position.y) > 48.0:
		return INF
	return absf(player.global_position.x - global_position.x)

func _body_clearance() -> float:
	# Horizontal gap at which my body and the player's are guaranteed apart (re-solidify only then).
	var half := 35.0
	var cs = get_node_or_null("CollisionShape2D")
	if cs != null and cs.shape is CapsuleShape2D:
		half = cs.shape.radius
	return half + 13.0 + 8.0


# --- its turn in a crowd (enemy_crowd.gd "TAKING TURNS"; the Servant's script has the same three) ---
func keeps_turn() -> bool:
	return true


func swing_blows() -> Array:
	return [ATTACK_WIND]


func blows_due() -> Array:
	return [state_timer] if state == "attack" else []


func _attack_reach() -> float:
	var half := 35.0
	var cs = get_node_or_null("CollisionShape2D")
	if cs != null and cs.shape is CapsuleShape2D:
		half = cs.shape.radius
	return maxf(ATTACK_RANGE, half + 13.0 + 7.0) + _reach_bonus()


## The public form of `_attack_reach` (see `enemy_zombie_standard.attack_reach`): how far from the player's centre this body strikes.
func attack_reach() -> float:
	return _attack_reach()


## The descent ramp's extra reach for this body's floor (see `enemy_zombie_standard._reach_bonus`).
func _reach_bonus() -> float:
	return WorldState.reach_bonus_for(hp_floor if hp_floor >= 0 else WorldState.current_floor)


func _drop_key() -> void:
	var added = WorldState.add_key_to_inventory(key_target_apartment)
	if added:
		HUD.show_feedback(WorldState.key_display(key_target_apartment) + " found!")
	else:
		# Inventory full — the key lands on the floor by the corpse. It used to be only REGISTERED
		# (at the corpse's origin, mid-air) with no pickup spawned, so it was invisible until you
		# left and came back. Now it's registered at the rested floor spot AND tossed out live.
		var feet := _drop_feet_y()
		var rest := Vector2(global_position.x, feet - WORLD_DROP.REST_LIFT)
		var scene_path: String = WorldState.world_scene_of(self)
		var dk: String = WorldState.add_world_drop(WorldState.key_item_for(key_target_apartment), rest, WorldState.current_floor,
			{"target_apartment": key_target_apartment, "scene": scene_path})
		var kd = preload("res://scenes/world_drop.tscn").instantiate()
		kd.item_id = WorldState.key_item_for(key_target_apartment)
		kd.target_apartment = key_target_apartment
		kd.drop_key = dk
		get_parent().add_child(kd)
		kd.toss(global_position, feet, 1.0)
		HUD.show_feedback("Key dropped nearby — inventory full.", true)


func _separation_nudge() -> float:
	var nudge := 0.0
	for other in get_tree().get_nodes_in_group("zombie"):
		if other == self or other.is_dead:
			continue
		var dx = global_position.x - other.global_position.x
		var ady = abs(global_position.y - other.global_position.y)
		if ady > SEPARATION_RADIUS:
			continue
		var adx = abs(dx)
		if adx < SEPARATION_RADIUS and adx > 0.01:
			var strength = (1.0 - adx / SEPARATION_RADIUS) * SEPARATION_STRENGTH
			nudge += sign(dx) * strength
	return clamp(nudge, -SEPARATION_STRENGTH, SEPARATION_STRENGTH)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if alert_timer > 0:
		alert_timer -= delta
		if alert_timer <= 0:
			_alert_positional = false
	_spread_cd = maxf(0.0, _spread_cd - delta)
	if hurt_timer > 0.0:
		hurt_timer -= delta
	blow_ago += delta
	if _push_pass_timer > 0.0:
		_push_pass_timer -= delta
	if ENEMY_PLANE.tick(self, delta):
		return
	_plane_collision()

	EnemyVoice.tick(self, delta)
	EnemySteps.tick(self, delta, 0.9, EnemySteps.DEFAULT_DB + 4.0, "heavy_step")        # heavy: lower + a touch louder than the standards
	FireSense.before(self, delta)

	match state:
		"hit":
			velocity.x *= PUSH_FRICTION
			state_timer -= delta
			if state_timer <= 0:
				state = "chase"
				animated_sprite.play("Walk")
		"attack":
			velocity.x = 0
			state_timer -= delta
			if state_timer <= 0:
				Foley.at(get_parent(), "claw", global_position, -9.0, 0.7)
				var at_player := not EnemyMind.prey_is_ally(self)
				if not at_player:
					EnemyMind.deliver_ally_attack(self, ATTACK_DAMAGE * (2 if on_fire else 1))      # the swing was for a survivor
				elif _reach_to_player() <= _attack_reach() + _crowd_bonus:
					if is_instance_valid(player) and player.has_method("receive_hit"):
						var hit: int = ATTACK_DAMAGE * (2 if on_fire else 1)         # alight = double, like every enemy
						if player.receive_hit(hit):
							EnemyVoice.blow(player, hit)
				blow_ago = 0.0
				state = "chase"
				if not at_player:
					animated_sprite.play("Walk")            # (at the player the strip plays on: its arms come back, FOLLOW_THROUGH)
		"chase", "idle":
			if player == null:
				player = get_tree().get_first_node_in_group("player")
			if player != null:
				var distance = global_position.distance_to(player.global_position)
				var effective_detection = detection_range * Stealth.sight_scale(player) * EnemyMind.sight_scale(self) if (alert_timer <= 0 or _alert_positional) else 2000.0
				# STEALTH (docs/STEALTH_SPACES.md): a player hiding in furniture is outside my sight, whatever my alert; a search that ends at their hiding place can find them
				var concealed: bool = Stealth.sight_blocked(self, player)
				if concealed:
					effective_detection = -1.0
					if mind == "" and alert_timer > 0.0 and not _alert_positional:
						Stealth.lose_track(self, player)
				Stealth.tick_finding(self, player, delta)
				var reach := _reach_to_player()
				if concealed:
					reach = INF
				var crank: int = ENEMY_CROWD.rank(self, player)
				var stand: float = ENEMY_CROWD.stand_distance(crank, _attack_reach())
				var ally: Node2D = EnemyMind.pick_prey(self, detection_range, reach, distance <= effective_detection)
				var was_state: String = state
				if ally != null:
					EnemyMind.tick_ally(self, ally, SPEED, ATTACK_WIND)
				elif blow_ago < FOLLOW_THROUGH and animated_sprite.animation == &"Attack":
					state = "chase"
					velocity.x = 0           # it has just struck: the end of the Attack strip plays out where it stands
				elif crank > 0 and reach < stand - 6.0:
					# too close for my crowd spot (enemy_crowd.gd): shuffle back, facing the player
					state = "chase"
					var face = sign(player.global_position.x - global_position.x)
					velocity.x = -face * SPEED * 0.5
					animated_sprite.flip_h = face < 0
					animated_sprite.play("Walk")
				elif reach <= _attack_reach() + ENEMY_CROWD.reach_bonus(crank) and not ENEMY_CROWD.my_turn(self, player):
					# in reach, and not its turn (enemy_crowd.gd "TAKING TURNS"): it stands there facing them, ready
					waited_frame = Engine.get_physics_frames()
					state = "chase"
					velocity.x = 0
					animated_sprite.flip_h = player.global_position.x < global_position.x
					animated_sprite.play("Idle")
				elif reach <= _attack_reach() + ENEMY_CROWD.reach_bonus(crank):
					_crowd_bonus = ENEMY_CROWD.reach_bonus(crank)
					state = "attack"
					state_timer = ATTACK_WIND
					animated_sprite.flip_h = (player.global_position.x - global_position.x) < 0
					animated_sprite.play("Attack")
					EnemyVoice.say(self, "strike")
				elif crank > ENEMY_CROWD.MAX_ATTACK_RANK and reach <= stand and distance <= effective_detection:
					state = "chase"
					velocity.x = 0
					animated_sprite.flip_h = player.global_position.x < global_position.x
					animated_sprite.play("Idle")
				elif distance <= effective_detection:
					state = "chase"
					var direction = sign(player.global_position.x - global_position.x)
					velocity.x = direction * SPEED * _pace() + _separation_nudge()
					animated_sprite.flip_h = direction < 0
					animated_sprite.play("Walk")
				else:
					# Out of sight: go to where I last saw them / heard something, and look (EnemyMind).
					if state == "chase" and _seen_valid and mind == "":
						if concealed:
							Stealth.pass_by(self, player)         # a hidden player: carry on THROUGH the place they hide, look about on the far side
						else:
							EnemyMind.lose(self)
					if not EnemyMind.idle_tick(self, delta, SPEED):
						state = "idle"
						velocity.x = 0
						animated_sprite.play("Idle")
				if ally != null:
					prey = ally
					_seen_x = ally.global_position.x          # lose a survivor and it hunts the last-seen spot too
					_seen_valid = true
				elif state == "chase" or state == "attack":
					prey = player
					_seen_x = player.global_position.x
					_seen_valid = true
					if was_state == "idle":
						EnemyMind.spotted(self, player)
				else:
					prey = null
	flank.tick(self, delta)
	FireSense.after(self, delta)
	move_and_slide()
	_sync_walk_cadence()
	ENEMY_PLANE.hold(self)

# WALK CADENCE (owner 2026-11-21, the motion review): every kind's Walk plays at one fixed rate, but the kinds move at 15-40 px/s, so the feet slid (a standard's
# planted foot is dragged ~1.5x too fast, a long arm's ~4x). The Walk now plays at the rate its drawn stride covers the ground at the speed the body is really going:
# speed_scale = |velocity.x| / WALK_DESIGN_SPEED (the speed the drawing's stride is right for: 2 x stride x scale / 1.33 s), clamped. Slower = a slower shamble, a surge = quicker steps.
var WALK_DESIGN_SPEED := 38.0         # (round 89, its new walk: a planted tentacle goes back 4.3 px a frame at 9 frames a second)
var SYNC_CADENCE := true               # false for a kind that sets its own rate (the blob's hump, the flyer's shiver)
var _cadence_set := false


func _sync_walk_cadence() -> void:
	if animated_sprite == null or is_dead:
		return
	if not SYNC_CADENCE:
		return
	if animated_sprite.animation == "Walk":
		animated_sprite.speed_scale = clampf(absf(velocity.x) / WALK_DESIGN_SPEED, 0.3, 2.4)
		_cadence_set = true
	elif _cadence_set:
		animated_sprite.speed_scale = 1.0              # an Attack / Hit / Idle plays at its own rate
		_cadence_set = false
