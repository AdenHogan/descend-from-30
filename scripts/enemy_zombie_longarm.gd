extends "res://scripts/enemy_zombie_standard.gd"

# THE CHIMERA (round 51c; owner 2026-12-06 "Wire it all yeah"): the long-arm slot's creature. The Knot (a heap of fat oxblood coils) and the Braid (an ivory cable of four tendons) made one: a low
# heap with a cable arched over it, and TWO lashes that come out of it one after the other - a RED tendril, low and straight and quick, then the WHITE one, over the top in an arc. It is slow and it
# reaches a long way: every swing of it lands from beyond a bat's length, so backing off one step is not safe - back off BEFORE the red one, or roll through it. Reuses the standard AI
# (docs/THREE_RUN_ARC.md); the attack is the only new behaviour (docs/ENEMY_MOVEMENT.md, "The Chimera").
#
# THE COMBO. The attack state runs the WHOLE combo: its timer (`ATTACK_WIND`) is the time to the WHITE blow, which the standard's attack branch delivers when it runs out (`_deliver_attack`, overridden
# for the white lash's reach). The RED blow lands on the way, `RED_BLOW_AT` seconds in (`_physics_process`, checked before the base lets the white one land, so a long frame still lands them in order).
# Both numbers are the Attack strip's own: its frame 4 (the red lash at full length) ends at RED_BLOW_AT and its frame 7 (the white one) at ATTACK_WIND (tools/art/creatures.py ATTACK_SECS;
# tools/art/anim_consistency.py and tests/chimera_test.gd both check it). A hit that stops the attack stops the rest of the combo. After the white blow the two retract frames (8, 9) play out
# as a short pause (`RECOVER_AFTER`): the window a player who dodged both has to hit back in.
#
# WHAT YOU SEE IS WHAT HITS. The drawn tips are measured off the strip (frame 4 / frame 7, from the heap's centre - the cell is centred on the heap, so the node's origin IS the heap): the red
# lash reaches RED_TIP px, the white one WHITE_TIP px; a lash lands once its tip is TIP_OVERLAP px into the player's body (the last few pixels are a hairline). The crouch does not matter: the white
# lash comes down at its far end, so there is no ducking it. The descent ramp's +8 reach (`_reach_bonus`) applies to both. Each blow is `ATTACK_DAMAGE` (doubled while it burns).
#
# THE BODY. The drawing is a long low figure (the heap is ~60 px wide, the cable arches ~70 px up and the idle whips already lie 131 px out), so the collision capsule is the HEAP (radius 30, height
# 64, its bottom 45 px below the origin like every rig at spawn origin 374) - the player's melee is measured to its edge (player.gd `_zombie_body_radius`: a bat's 65 + 30 = 95 px from the heap's
# centre, a sword's 64 + 30, a knife's 46 + 30) - and the lashes are not solid.

const SPRITE_SCALE := 1.0            # the art is drawn at its size (assets/monsters/longarm, tools/art/creatures.py): nothing to shrink. Was 2.2 over the old 3x rig.
const FEET_BELOW_CENTRE := 16.0      # (kept for the scene scale arithmetic below: with both scales 1.0 it moves nothing)
const SCENE_SCALE := 1.0

const RED_BLOW_AT := 0.77            # s into the combo: the red tendril's lash lands (the end of Attack frame 4)
const WHITE_BLOW_AT := 1.09          # s into the combo: the white tendril's lash lands (the end of Attack frame 7) = the attack timer
const RECOVER_AFTER := 0.24          # s: the two retract frames (8, 9) after the white blow, 0.12 s each
const RED_TIP := 144.0               # px: how far the red lash reaches from the heap's centre when fully out (measured off the Attack strip, frame 4)
const WHITE_TIP := 173.0             # px: ...and the white one (frame 7)
const TIP_OVERLAP := 6.0             # px: a lash lands once its tip is this far into the player's body
const RED_REACH := RED_TIP + PLAYER_HALF_WIDTH - TIP_OVERLAP        # the player's centre may be this far (151) from the heap for the red lash to land
const WHITE_REACH := WHITE_TIP + PLAYER_HALF_WIDTH - TIP_OVERLAP    # ...and this far (180) for the white

var _red_landed := false             # the red blow of THIS combo has landed (reset whenever the attack state ends)
var _combo_done := false             # the white blow landed this frame: the pause that follows is set up after the base has finished the frame


func _ready() -> void:
	super()
	if animated_sprite != null:
		animated_sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
		animated_sprite.position.y += FEET_BELOW_CENTRE * (SCENE_SCALE - SPRITE_SCALE)
	WALK_DESIGN_SPEED = 21.0         # (its drawn stride, 10 design px: 2 x 10 x 1.4 / 1.33 s; tools/art/enemy_concepts_g.py SPILL_STRIDE)
	SPEED = 24.0                     # a slow heap (a Servant walks at 40, the Deep at 25): its threat is the reach, not the pace
	DETECTION_RANGE = 190.0          # it sees as far as its white lash reaches, and a little further
	ATTACK_RANGE = RED_REACH         # it starts the combo when the red lash can land; the standard's `_attack_reach` adds the descent ramp's +8 from floor 25 down
	ATTACK_WIND = WHITE_BLOW_AT      # the whole combo: the attack timer runs to the white blow
	BLOW_REST = 0.6                  # (counted from the white blow; its retract frames are the first part of it)
	max_hp += 2                      # a heap of cords: sturdier than a Servant (the Stretched it replaces was +1)
	current_hp = max_hp
	add_to_group("longarm")
	corpse_kind = "longarm"      # its own slack heap lies there when you come back (round 59)


func _physics_process(delta: float) -> void:
	# The red lash lands in the frame the attack timer crosses RED_BLOW_AT - before the base can let the white one land at the timer's end, so a long frame still lands them in order.
	if state == "attack" and not is_dead and not _red_landed and ATTACK_WIND - (state_timer - delta) >= RED_BLOW_AT:
		_red_landed = true
		_deliver_red(_reach_to_player())
	super(delta)
	if _combo_done:
		_combo_done = false
		if not is_dead and state == "chase":                     # the combo ran its course: the two retract frames play out as a short pause the player can hit back in
			state = "recovering"
			state_timer = RECOVER_AFTER
			velocity.x = 0.0
			if animated_sprite != null:
				animated_sprite.play("Attack")
				animated_sprite.set_frame_and_progress(8, 0.0)
				animated_sprite.speed_scale = 1.0
	if state != "attack":
		_red_landed = false                                      # a hit, a push or the end of the combo: the next combo starts afresh


## Its attack is two blows: the first lands long before the timer runs out (enemy_crowd.gd "TAKING TURNS").
func swing_blows() -> Array:
	return [RED_BLOW_AT, WHITE_BLOW_AT]


func blows_due() -> Array:
	if state != "attack":
		return []
	return [state_timer] if _red_landed else [state_timer - (WHITE_BLOW_AT - RED_BLOW_AT), state_timer]


## The RED lash (low, straight, quick). A survivor in its jaws takes the one blow at the end (the base's `deliver_ally_attack`), not two.
func _deliver_red(distance: float) -> void:
	EnemyVoice.at(get_parent(), "longarm", "lash_red", global_position)
	if EnemyMind.prey_is_ally(self):
		return
	if distance <= RED_REACH + _reach_bonus() + _crowd_bonus:
		if player and player.has_method("receive_hit"):
			var hit: int = ATTACK_DAMAGE * (2 if on_fire else 1)
			if player.receive_hit(hit):
				EnemyVoice.blow(player, hit)


## The WHITE lash (over the top in an arc), as the attack timer runs out: reaches further than the red one.
func _deliver_attack(distance: float) -> void:
	_red_landed = false
	_combo_done = true
	EnemyVoice.at(get_parent(), "longarm", "lash_white", global_position)
	if distance <= WHITE_REACH + _reach_bonus() + _crowd_bonus:
		if player and player.has_method("receive_hit"):
			var hit: int = ATTACK_DAMAGE * (2 if on_fire else 1)
			if player.receive_hit(hit):
				EnemyVoice.blow(player, hit)


## What the player's SHOVE may reach (player.gd `_can_strike_me`: "anything that can strike you can be shoved"). NOT the lashes' length - a shove is a hand's length - so a Chimera is shoved as any
## body is: from its contact floor (the heap's half-width + the player's 13 + 7), the descent ramp's bonus and its crowd rank's.
func strike_reach() -> float:
	var contact: float = maxf(STANDARD_ATTACK_RANGE, _body_half_width() + PLAYER_HALF_WIDTH + REACH_PAST_CONTACT) + _reach_bonus()
	if not is_instance_valid(player):
		return contact
	return contact + ENEMY_CROWD.reach_bonus(ENEMY_CROWD.rank(self, player))
