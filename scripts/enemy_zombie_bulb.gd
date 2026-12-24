extends "res://scripts/enemy_plant.gd"

# THE BULB (round 51e; owner 2026-12-05 / 06, "Wire it all yeah"): the BIG plant - the Pod's own plant (an ivory husk streaked with wine, a shut bud of dry sheaths that floods plum and splits open to spit) 189 x 124 px, ROOTED:
# it never moves, it can NOT be passed or pushed ("I actually meant can't. So push would be useless"), so it MUST be killed - it has extra health, fire does double damage (enemy_plant.gd) and a floor that has one has the parts
# of a molotov lying on it (round 51f). Its attack is a quick burst UP: four heavy globs of mucus lobbed up and out of the bud on the cans' and bottles' own gravity (scripts/mucus_glob.gd), which come down in a fixed fan -
# 176 and 115 px to its left, 115 and 176 px to its right - and leave a heap of sticky gloop each (scripts/gloop.gd). The art is tools/art/creatures.py (the 'bulb' kind, drawn by enemy_concepts_f.pod_b_big);
# docs/ENEMY_MOVEMENT.md "The spitter - the plant".
#
# WHAT A PLAYER LEARNS. Out of sight it sleeps (the Idle strip, ivory); in sight (SIGHT) it is alert (the Walk strip: the same ivory husk, the bud lifting a little - "sleeping, moving, idle, just not attack"); with the
# player inside BURST_RANGE it winds up for BURST_WIND seconds (plum floods over the husk, the sheaths turn green, the cracks light: the TELL), the bud splits and the four globs leave on the frame the strip shows
# the release (the Attack strip's frame 4 ends at BURST_WIND, tools/art/creatures.py ATTACK_STRIKE), then the flower closes over BURST_RECOVER and it waits out BURST_COOLDOWN before it will wind up again. The fan
# is FIXED: the safe places are against the body (within ~72 px of its centre: the globs go over it - the player strikes from 66) and beyond the fan (past ~197 px); the ring between is where the globs come down and the gloop lies. It does not flinch in the middle of a burst (a hit does not stop the wind-up:
# a rooted body that every blow interrupted could be beaten to death without ever firing).
#
# THE WALL. `_make_passable_to_player` does nothing, so nothing that turns a body passable - a shove, a roll, a staggered body, fire, the stair-mode landing, the make-way of a shove aimed at its neighbour - can open the
# corridor; `keeps_player_out()` makes the player's own pass-through nets (the anti-stuck net and the hiding place's phase, player.gd) leave it alone. It is killable by anyone (fists included: it has health and
# never fights back at a body standing against it), and the place it stands is kept clear of every door and stair (building_floors.gd) so no one is ever born inside it.

const MUCUS_GLOB := preload("res://scripts/mucus_glob.gd")

const SIGHT := 300.0                  # px: it is alert to a player this close
const BURST_RANGE := 200.0            # px: it begins to wind up for one this close (the fan reaches 176 px and its hit zone ~197: the ring ends where the wind-up begins)
const BURST_WIND := 1.0               # s: the whole wind-up. The Attack strip's frame 4 (the release) ends here: tools/art/creatures.py ATTACK_STRIKE['bulb'], checked by tests/bulb_test.gd
const BURST_RECOVER := 0.35           # s: frames 5-9 of the strip (0.07 s each): the flower closing, the colour draining back
const BURST_COOLDOWN := 3.0           # s after a burst before it will wind up again
const GLOB_DAMAGE := 1                # per glob that bursts on the player (x2 while it burns, like every blow of a burning body)
const HP_MULT := 2                    # "The bulb needs to have additional health too": twice a Servant's on its floor, and 6 more - 12-16 on floor 12, 18-22 on floor 1 (the Deep is 6-20, a corridor boss x1.6 + 6)
const HP_PLUS := 6

# WHERE THE GLOBS LEAVE and the FAN they leave in: the bud's mouth in the Attack strip's frame 4 (the pose of the release), read off the drawing by tools/art/creatures.py `bulb_muzzle` into
# assets/monsters/monsters.json ("muzzle", "fan"); tests/bulb_test.gd checks these against it. (vx, vy) in px/s, vy UP: the concept's fan (enemy_concepts_f.FAN_B, widened in round 51e) - an outer flat lob and an inner high one each side.
const MUZZLE_DX := 3.2                # px in front of the body's centre
const MUZZLE_HEIGHT := 72.7           # px above the floor
const FAN := [Vector2(-300.0, 300.0), Vector2(-167.0, 395.0), Vector2(160.0, 388.0), Vector2(286.0, 306.0)]
const WALL_LEFT := 140.0              # the corridor's walls stand at 128 / 1224: a glob comes down against one, not through it
const WALL_RIGHT := 1212.0

var _burst_cd: float = 0.0
var _burst_done: bool = false         # the burst went off this frame: the strip's recovery frames are set up after the base has finished the frame


func _ready() -> void:
	super()
	corpse_kind = "bulb"              # its kill is recorded as its own kind: what lies there again is the dry husk (CorpseSprite)
	SYNC_CADENCE = false              # it never walks: its alert loop plays at its own rate
	SPEED = 0.0                       # ROOTED
	DETECTION_RANGE = SIGHT
	ATTACK_RANGE = BURST_RANGE
	ATTACK_WIND = BURST_WIND
	max_hp = max_hp * HP_MULT + HP_PLUS
	current_hp = max_hp
	add_to_group("bulb")


## It stands where it grows: nothing can make it passable, so nothing can open the way past it but killing it.
func _make_passable_to_player() -> void:
	pass


func _try_resolidify() -> void:
	pass


func make_way() -> void:
	pass


## A shove cannot move it, stun it or open the way ("I actually meant can't. So push would be useless").
func receive_push(_force: float) -> void:
	pass


func push_spent() -> bool:
	return true                       # a shove aimed here is wasted: the next body in reach is the better target


## The player's own pass-through nets (player.gd `_update_unjam`, `_hide_phase`) skip a body that answers true: a wall that has to be killed is not "stuck".
func keeps_player_out() -> bool:
	return not is_dead


## A shove reaches it only from a hand's length (it cannot strike anyone near it: its globs come down 115 px and more away), never from its burst range.
func strike_reach() -> float:
	return maxf(STANDARD_ATTACK_RANGE, _body_half_width() + PLAYER_HALF_WIDTH + REACH_PAST_CONTACT)


## It cannot be knocked down (a rooted body, and a knocked-down body gets up or dies at random).
func _knockdown() -> void:
	pass


## It does not flinch in the middle of its burst: the blow lands (its health goes, it blinks) but the wind-up carries on. At any other time the base's hurt stagger plays.
func _hurt() -> void:
	if state == "attack":
		hurt_timer = HURT_TIME
		ENEMY_HURT.blink(self, HURT_TIME)
		EnemyVoice.at(get_parent(), "bulb", "hurt", global_position)          # (beside the swell, not instead of it: the swell is the warning)
		return
	super()


## A big body takes a gun like the Deep does (enemy_zombie_big.gd): no head shot kills it outright.
func receive_hit_from_gun(outcome: String) -> void:
	if is_dead:
		return
	match outcome:
		"headshot":
			receive_damage(3, "bullet")
		"body":
			receive_damage(2, "bullet")


## Its ranges are the burst's, not a melee reach: the descent ramp's extra reach does not apply.
func _reach_bonus() -> float:
	return 0.0


## It only ever bursts at the player.
func allows_survivor_prey() -> bool:
	return false


func _physics_process(delta: float) -> void:
	if _burst_cd > 0.0:
		_burst_cd -= delta
	super(delta)
	if _burst_done:
		_burst_done = false
		if not is_dead and state == "chase":              # the base has just put it back to "chase" / Walk: the flower's closing plays out first, standing still
			state = "recovering"
			state_timer = BURST_RECOVER
			velocity.x = 0.0
			if animated_sprite != null:
				animated_sprite.play("Attack")
				animated_sprite.set_frame_and_progress(5, 0.0)
				animated_sprite.speed_scale = 1.0


## Its whole tactic, every frame it is in chase / idle with a live player (the base's hook): stand where it is, face front, and either wind up for a burst or watch.
func _ai_override(reach: float, distance: float, detection: float) -> bool:
	if stair_mode or tutorial_scripted or is_dead:
		return false
	velocity.x = 0.0
	animated_sprite.flip_h = false                  # a rooted plant faces nobody: its light is the picture's
	var sees: bool = distance <= detection
	if sees and _burst_cd <= 0.0 and reach <= _attack_reach():
		_crowd_bonus = 0.0
		state = "attack"
		state_timer = ATTACK_WIND
		animated_sprite.play("Attack")
		EnemyVoice.say(self, "strike")               # it swells
		return true
	state = "chase" if sees else "idle"
	animated_sprite.play("Walk" if sees else "Idle")
	return true


## The attack's moment (the release frame): four globs leave the bud. They come down on the floor line this body stands on.
func _deliver_attack(_distance: float) -> void:
	if is_dead or _burst_cd > 0.0:
		return
	_burst_cd = BURST_COOLDOWN
	_burst_done = true
	burst()


## Throw the four globs of the fan (also what a test calls to see where they come down).
func burst() -> Array:
	var out: Array = []
	var parent := get_parent()
	if parent == null:
		return out
	EnemyVoice.at(parent, "bulb", "burst", global_position)
	var feet_y: float = _own_feet_y()
	var dmg: int = GLOB_DAMAGE * (2 if on_fire else 1)
	for i in range(FAN.size()):
		var g = MUCUS_GLOB.new()
		g.launch(i, Vector2(global_position.x + MUZZLE_DX, feet_y - MUZZLE_HEIGHT), FAN[i].x, FAN[i].y, feet_y, dmg, WALL_LEFT, WALL_RIGHT)
		parent.add_child(g)
		out.append(g)
	return out


## The floor line this body stands on: its origin plus the bottom of its collision box (the same measure the other enemies' feet use, EnemyFeet).
func _own_feet_y() -> float:
	var below: float = EnemyFeet.collision_bottom(self)
	return global_position.y + (below if below > 0.0 else 45.0)
