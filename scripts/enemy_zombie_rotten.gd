extends "res://scripts/enemy_zombie_standard.gd"

# THE ROT SERVANT (round 63; owner: "work on the rot floors and rot variants"): a Servant that has gone off, on the floors that have (scripts/enemy_variants.gd: 20-13). Its numbers are its row in
# data/enemy_kinds.json (docs/ENEMY_AI_TABLE.md section 4); what it does differently:
#
#   SMELLS BLOOD   it does not need to see you. Hurt twice or worse (INJURED and below) and it comes to where you are from SMELL_RANGE away, through the dark and past any hiding place, and looks about there; the
#                  worse you are hurt the further it carries. It is walking to the smell, not chasing: it still has to see you, or find you, before it strikes - but there is no waiting it out. Treating the
#                  wound is what stops it.
#   CALLS          its cry when it does find you rouses the others from twice as far (`herd` in its row, read by EnemyMind.spotted).
#   THE CEILING    (round 89; the owner's idea) it goes on all fours, so it goes on all fours up there too: once it is after you and not yet close it may leap to the ceiling, run along it much faster than
#                  it walks, pass over your head and drop BEHIND you. What gives it away: the leap, its claws overhead, then it stops and shakes for a moment (`CEIL_TELL`) before it lets go. Step out from
#                  under it and turn round; it is slow to get up off its hands. A bullet fetches it down in a heap, a blade cannot reach it. Landing ON you counts as its blow.
#   SLOW, HARD     slower than a Servant, tougher, and its blow is 2.
#   GOES UP        what it has turned into burns: a stage of its health a second, half as fast again as a Servant.

const SMELL_RANGE := [0.0, 0.0, 200.0, 280.0, 350.0, 350.0]      # by the player's health stage: Healthy, Hurt, Injured, Wounded, Severely Wounded, Dying
const SNIFF_EVERY := 2.5                                         # how often it takes the scent again: where it walks to is never more than this out of date
const BURN_EVERY := 1.0
const HP_SCALE := 1.3
const SMELL_LINES := ["It can't see me... it can smell the blood.", "It's the blood. I need to cover this up."]

const CEIL_FROM := 62.0           # it goes up when you are further off than this (its blow reaches 45)...
const CEIL_TO := 460.0            # ...and nearer than this
const CEIL_SIGHT := 210.0         # how far off it marks you for it (on the floor it sees 100)
const CEIL_SPEED := 190.0         # px/s along it (on the floor: 32; you walk at 150)
const CEIL_BEHIND := 58.0         # how far behind your back it means to come down
const CEIL_TELL := 0.5            # s it hangs there shaking before it lets go: the warning
const CEIL_LAND := 0.45           # s it takes to gather itself once it is down
const CEIL_SHOT_DOWN := 1.2       # ...and when it was shot off it
const CEIL_AGAIN := 11.0          # s before it goes up again
const CEIL_LONGEST := 5.0         # s it stays up at the most: then it drops where it is
const CEIL_MOST := 2              # no more than this many up there at once
const CEIL_CLIMB := 0.34
const CEIL_GRAVITY := 1100.0
const CEIL_ON_TOP := 22.0         # px: it landed on you
const CEIL_LINES := ["It's on the ceiling!", "Above me..."]

static var _told_ceil: String = ""

var wall_mode: String = ""        # "" | "climb" | "ceiling" | "drop" (the name every system that must leave a body off the floor alone already reads: enemy_zombie_crawler.gd)
var _wall_floor_y := 0.0
var _ceil_cd := 0.0
var _ceil_t := 0.0
var _ceil_shake := -1.0           # s left of the warning; below 0 = it has not stopped yet
var _ceil_vy := 0.0
var _ceil_stun := CEIL_LAND
var _ceil_spot := Vector3.ZERO    # the ceiling's line, and how far along it goes either way (the scene's own `ceiling_span`)

static var _told_run: String = ""                                # the player works it out once a run

var _sniff_t: float = 0.0


func _ready() -> void:
	super()
	SPEED = 32.0
	ATTACK_DAMAGE = 2
	ATTACK_WIND = 0.9
	BLOW_REST = 0.8
	max_hp = int(ceil(max_hp * HP_SCALE))
	current_hp = max_hp
	corpse_kind = "rotten"
	add_to_group("rotten")
	_ceil_cd = fposmod(float(hash(spawn_key + "up")) * 0.001, 1.2)         # (two of them do not leap as one)
	_sniff_t = fposmod(float(hash(spawn_key)) * 0.001, SNIFF_EVERY)        # (a floor of them does not sniff in step)


func _physics_process(delta: float) -> void:
	if wall_mode != "" and not is_dead:
		_ceiling_tick(delta)
		return
	_ceil_cd -= delta
	super(delta)
	_look_up()
	_sniff_t -= delta
	if _sniff_t <= 0.0:
		_sniff_t = SNIFF_EVERY
		_sniff()


## Is there blood on the air, from here?
func smells_player() -> bool:
	if not is_instance_valid(player) or player.get("is_dead") == true or player.get("is_dying") == true:
		return false
	var stage: int = clampi(int(player.get("health_state")), 0, SMELL_RANGE.size() - 1)
	return absf(player.global_position.x - global_position.x) <= float(SMELL_RANGE[stage]) and absf(player.global_position.y - global_position.y) < 90.0


func _sniff() -> void:
	if is_dead or stair_mode or tutorial_scripted or state != "idle" or fire_mode != "" or on_fire or not EnemyMind.can_think(self):
		return
	if mind == "leave" or get("is_distracted") == true or not smells_player():
		return
	if mind == "search" and absf(player.global_position.x - mind_x) < 40.0:
		return                                                    # it is there already: let it look (Stealth: a searcher that lingers finds you)
	if mind == "":
		EnemyMind.tell(self, "search")
		EnemyVoice.say(self, "sniff")
		_player_works_it_out()
	EnemyMind.investigate(self, player.global_position.x)


func _player_works_it_out() -> void:
	var key := "%d/%d" % [WorldState.master_seed, WorldState.current_run]
	if _told_run == key or absf(player.global_position.x - global_position.x) > 300.0:
		return
	_told_run = key
	HUD.show_feedback(SMELL_LINES[posmod(hash(spawn_key), SMELL_LINES.size())])


func burn_tick(delta: float) -> void:
	if is_dead:
		return
	_burn_acc += delta
	if _burn_acc >= BURN_EVERY:
		_burn_acc = 0.0
		current_hp -= 1
		if current_hp <= 0:
			_die()


# --- THE CEILING -----------------------------------------------------------------------------------------------------------------------------

## Is there somebody to go up there for? It means to hunt from above, so it looks further than it does on the floor (CEIL_SIGHT, by the light on them): or it has the scent, or is after them already.
func _look_up() -> void:
	if is_dead or _ceil_cd > 0.0 or not is_instance_valid(player) or not (state in ["idle", "chase"]) or player.get("is_dead") == true or player.get("is_dying") == true or not _may_climb():
		return
	var d: float = absf(player.global_position.x - global_position.x)
	if d < CEIL_FROM or d > CEIL_TO or Stealth.sight_blocked(self, player):
		return
	if state == "chase" or smells_player() or d <= CEIL_SIGHT * Stealth.sight_scale(player):
		_climb()


func _may_climb() -> bool:
	if stair_mode or tutorial_scripted or on_fire or fire_mode != "" or on_balcony_plane or _plane_climb != 0 or is_hurt() or is_in_group("pan_scenery") or not EnemyMind.can_think(self):
		return false
	if not ENEMY_PLANE.same_plane(self, player) or EnemyMind.prey_is_ally(self) or not (get_parent() != null and get_parent().has_method("ceiling_span")):
		return false
	var up := 0
	for z in get_tree().get_nodes_in_group("rotten"):
		if z != self and is_instance_valid(z) and str(z.get("wall_mode")) != "":
			up += 1
	return up < CEIL_MOST


func is_on_wall_mode() -> bool:
	return wall_mode == "climb" or wall_mode == "ceiling"


## The origin that puts its hands and feet (the strip's bottom row, turned upside down) on the ceiling's line.
func _hang_y() -> float:
	return _ceil_spot.x + float(animated_sprite.sprite_frames.get_frame_texture("Walk", 0).get_height()) * 0.5 * animated_sprite.scale.y - animated_sprite.position.y


func _climb() -> void:
	_ceil_spot = get_parent().ceiling_span()
	wall_mode = "climb"
	_wall_floor_y = global_position.y
	_ceil_t = 0.0
	_ceil_shake = -1.0
	_ceil_stun = CEIL_LAND
	state = "chase"
	velocity = Vector2.ZERO
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	animated_sprite.flip_h = player.global_position.x < global_position.x
	animated_sprite.play("Attack")
	animated_sprite.set_frame_and_progress(3, 0.0)            # both arms thrown up over its head
	animated_sprite.pause()
	EnemyVoice.say(self, "strike")
	Foley.at(get_parent(), "claw", global_position, -8.0)
	var key := "%d/%d" % [WorldState.master_seed, WorldState.current_run]
	if _told_ceil != key:
		_told_ceil = key
		HUD.show_feedback(CEIL_LINES[posmod(hash(spawn_key), CEIL_LINES.size())])


func _ceiling_tick(delta: float) -> void:
	_ceil_t += delta
	alert_timer = maxf(alert_timer, 4.0)
	match wall_mode:
		"climb":
			var k := clampf(_ceil_t / CEIL_CLIMB, 0.0, 1.0)
			global_position.y = lerpf(_wall_floor_y, _hang_y(), 1.0 - (1.0 - k) * (1.0 - k))
			if k >= 1.0:
				wall_mode = "ceiling"
				_ceil_t = 0.0
				animated_sprite.flip_v = true
				animated_sprite.play("Walk")
				Foley.at(get_parent(), "drag", global_position, -6.0)
		"ceiling":
			_along(delta)
		"drop":
			_ceil_vy += CEIL_GRAVITY * delta
			global_position.y = minf(global_position.y + _ceil_vy * delta, _wall_floor_y)
			if global_position.y >= _wall_floor_y:
				_land()


func _along(delta: float) -> void:
	if _ceil_shake >= 0.0:
		_ceil_shake -= delta
		animated_sprite.rotation = sin(_ceil_t * 55.0) * 0.05
		if _ceil_shake < 0.0:
			_let_go()
		return
	var lost: bool = not is_instance_valid(player) or player.get("is_dead") == true or player.get("is_dying") == true or Stealth.sight_blocked(self, player) or not ENEMY_PLANE.same_plane(self, player)
	if on_fire or lost or _ceil_t >= CEIL_LONGEST:
		drop_from_wall(0.25)
		return
	# Behind their back, wherever that is by now; the near side of them if there is no room behind.
	var back: float = -player.facing_sign() * CEIL_BEHIND
	var to: float = player.global_position.x + back
	if to < _ceil_spot.y or to > _ceil_spot.z or FireSense.burning_at(self, to):
		to = player.global_position.x - back
	to = clampf(to, _ceil_spot.y, _ceil_spot.z)
	var dx: float = to - global_position.x
	global_position.x += clampf(dx, -CEIL_SPEED * delta, CEIL_SPEED * delta)
	if absf(dx) > 2.0:
		animated_sprite.flip_h = dx < 0.0
	animated_sprite.speed_scale = 3.0
	if int(_ceil_t / 0.16) != int((_ceil_t - delta) / 0.16):
		Foley.at(get_parent(), "drag", global_position, -14.0)
	if absf(dx) <= 6.0 and not FireSense.burning_at(self, to):
		drop_from_wall(CEIL_TELL)


## Stop, and let go in `delay` seconds (room.gd calls it too, for a breach's onslaught).
func drop_from_wall(delay: float = 0.0) -> void:
	if wall_mode != "ceiling" or _ceil_shake >= 0.0:
		return
	_ceil_shake = maxf(delay, 0.0)
	_ceil_t = 0.0
	animated_sprite.speed_scale = 0.0
	if is_instance_valid(player):
		animated_sprite.flip_h = player.global_position.x < global_position.x
	EnemyMind.tell(self, "alert", CEIL_TELL)
	EnemyVoice.say(self, "spot")


func _let_go() -> void:
	wall_mode = "drop"
	_ceil_vy = 0.0
	animated_sprite.rotation = 0.0
	animated_sprite.flip_v = false
	animated_sprite.speed_scale = 1.0
	animated_sprite.play("Attack")
	animated_sprite.set_frame_and_progress(3, 0.0)            # it comes down claws first
	animated_sprite.pause()


## On the floor, as any other from here on. Every way off the ceiling ends here.
func _land() -> void:
	var fell: bool = wall_mode == "drop"
	wall_mode = ""
	_ceil_cd = CEIL_AGAIN
	_ceil_shake = -1.0
	global_position.y = _wall_floor_y
	animated_sprite.flip_v = false
	animated_sprite.rotation = 0.0
	animated_sprite.speed_scale = 1.0
	set_collision_layer_value(1, true)
	set_collision_mask_value(1, true)
	passable_to_player = false
	_make_passable_to_player()                                # solid again only once the player is clear of it
	velocity = Vector2.ZERO
	state = "hit"
	state_timer = _ceil_stun
	animated_sprite.play("Hit" if _ceil_stun > CEIL_LAND else "Idle")      # (shot down it lands in a heap; of its own will, on its hands)
	if not fell or not is_instance_valid(player):
		return
	animated_sprite.flip_h = player.global_position.x < global_position.x
	Foley.at(get_parent(), "fall", global_position, -7.0)
	if _ceil_stun <= CEIL_LAND and absf(player.global_position.x - global_position.x) <= CEIL_ON_TOP and ENEMY_PLANE.same_plane(self, player) and player.receive_hit(ATTACK_DAMAGE):
		EnemyVoice.blow(player, ATTACK_DAMAGE)


func receive_damage(amount: int, damage_type: String) -> void:
	if wall_mode == "":
		super(amount, damage_type)
		return
	if current_hp - amount <= 0:
		_land()                                               # a body never hangs in the air
	super(amount, damage_type)
	if wall_mode != "" and not is_dead:
		_ceil_stun = CEIL_SHOT_DOWN
		_let_go()


func receive_push(force: float) -> void:
	if wall_mode == "":
		super(force)


func be_distracted(pos: Vector2, duration: float = 6.0) -> void:
	if wall_mode == "":
		super(pos, duration)


func _die() -> void:
	if wall_mode != "" and not is_dead:
		_land()                                               # burnt to death up there
	super()


func _exit_tree() -> void:
	if wall_mode != "":
		global_position.y = _wall_floor_y                     # remembered on its floor line, never up there
	super()
