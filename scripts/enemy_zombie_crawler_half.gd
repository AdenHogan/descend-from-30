extends "res://scripts/enemy_zombie_crawler.gd"

# THE BLOATED'S HALF (owner 2026-12-06: "when it dies it should explode into two smaller, weaker, but faster and more dangerous halves. Easy to kill because of their effectively one hit to kill,
# but still they are dangerous. That would differentiate that enemy design from the standard enemy."). A Bloated that dies bursts (enemy_zombie_crawler.gd `_burst_into_halves`) and two of these come
# out of the puddle. Every number the owner can tune is a named constant here; the art is tools/art/creatures.py's `ooze_half` (0.7 of the heap's size, its own strips).
#
#   WEAKER     one hit kills it with ANY weapon (1 HP; a blade's 40 % "hangs on at 1 HP" roll is switched off - there is nothing to hang on with), it bites for ONE stage where its parent bites for two,
#              and it is a smaller body (a shorter reach: 48 px against the heap's 60, both before the descent ramp's +8).
#   FASTER     it crawls at 62 px/s on the same hump as its parent's 26 (a standard walks at 40), winds up a bite in 0.5 s (the standard and the heap: 0.8 s) and pounces from a shorter coil with a
#              quicker leap. It is still slower than a walking player (150 px/s): what makes it dangerous is the time you are not given.
#   DANGEROUS  there are TWO, born either side of the puddle, so they reach you together and from both sides; both bite quickly; and a pair biting is 2 stages in half a second.
#
# It is KEYLESS (`spawn_key == ""`): no kill record, no memory of where it stood, so it is not there when you leave a floor and come back, and `stairwell._capture_follower` skips it; it never bursts
# (`bursts_into_halves`), rolls no loot (`rolls_loot`), and its own death is the slump (the strip's Death), so the body that lies there is a small heap, not another puddle.

const HALF_SPEED := 62.0             # px/s, on the hump (the Bloated's is 26)
const HALF_SIGHT := 150.0            # it was born next to whoever killed its parent: a little further than the heap's 130
const HALF_DAMAGE := 1               # stages of the player's health per bite (the heap's bite is 2)
const HALF_WIND := 0.5               # the bite's wind-up; the Attack strip is timed to it (tools/art/creatures.py ATTACK_STRIKE['crawler_half'], checked by anim_consistency.py)
# the pounce: a shorter coil (the tell), a quicker leap, a shorter wait for the next
const HALF_POUNCE_MAX := 120.0
const HALF_POUNCE_WIND := 0.35
const HALF_POUNCE_TIME := 0.22
const HALF_POUNCE_SPEED := 380.0
const HALF_POUNCE_COOLDOWN := 2.6
const HALF_POUNCE_BITE_WIND := 0.2
# the birth: thrown out of the puddle either way, sliding to a stop, in the Hit pose (the strip's first two frames are the pale flash of the burst), unable to act - and a hit still kills it
const EMERGE_TIME := 0.6
const EMERGE_SPEED := 220.0          # px/s at the throw; it dies away as the square of what is left of EMERGE_TIME (~44 px in all)
const BORN_VOICE := 1.6              # the squeal: its voice, this much higher

var _emerge_t := 0.0
var _emerge_dir := 1.0


func _ready() -> void:
	super()
	SPEED = HALF_SPEED
	DETECTION_RANGE = HALF_SIGHT
	ATTACK_DAMAGE = HALF_DAMAGE
	ATTACK_WIND = HALF_WIND
	max_hp = 1
	current_hp = 1
	pounce_max = HALF_POUNCE_MAX
	pounce_wind = HALF_POUNCE_WIND
	pounce_time = HALF_POUNCE_TIME
	pounce_speed = HALF_POUNCE_SPEED
	pounce_cooldown = HALF_POUNCE_COOLDOWN
	pounce_bite_wind = HALF_POUNCE_BITE_WIND
	_pounce_cd = 0.8                  # (its first pounce is not the instant it is up)
	bursts_into_halves = false
	rolls_loot = false
	add_to_group("crawler_half")


## Born: thrown out of the puddle toward `dir` (-1 left, +1 right), carrying what its parent knew (that it is hunting, and where it last saw the player), and squealing. The caller has added it to the tree.
func begin_emerge(dir: float, parent_enemy: Node = null) -> void:
	_emerge_dir = signf(dir) if dir != 0.0 else 1.0
	_emerge_t = EMERGE_TIME
	state = "recovering"                  # (nothing acts while it is thrown: `_physics_process` below owns the frames)
	velocity = Vector2.ZERO
	animated_sprite.flip_h = _emerge_dir < 0.0
	animated_sprite.play("Hit")
	if is_instance_valid(parent_enemy):
		alert_timer = float(parent_enemy.get("alert_timer"))
		_alert_positional = bool(parent_enemy.get("_alert_positional"))
		_seen_x = float(parent_enemy.get("_seen_x"))
		_seen_valid = bool(parent_enemy.get("_seen_valid"))
	if moan_player != null:
		moan_player.pitch_scale = voice_pitch * BORN_VOICE
		moan_player.play()


func is_emerging() -> bool:
	return _emerge_t > 0.0


func _physics_process(delta: float) -> void:
	if _emerge_t > 0.0 and not is_dead:
		_emerge_t -= delta
		var k := clampf(_emerge_t / EMERGE_TIME, 0.0, 1.0)
		velocity.x = _emerge_dir * EMERGE_SPEED * k * k
		move_and_slide()
		ENEMY_PLANE.hold(self)            # (a balcony's rails hold it, as the base loop does after its own move)
		if _emerge_t <= 0.0:
			velocity.x = 0.0
			state = "chase"               # up and hunting: the base loop takes over from the next frame (its sight, its reach, its pounce)
			animated_sprite.play("Walk")
		return
	super(delta)


func receive_damage(amount: int, damage_type: String) -> void:
	# ONE hit kills it, with any weapon: the blade's roll to hang on at 1 HP (base receive_damage) is not for a body that has 1 HP to begin with.
	super(maxi(amount, 1), "" if damage_type == "blade" else damage_type)
