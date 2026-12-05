extends "res://scripts/enemy_zombie_standard.gd"

# The Long Arm: ordinary pace, but a LONG reach — it lands its swing from much
# further back than any other zombie, so simply backing off a step isn't safe. A
# touch tougher than a standard. Reuses the standard AI (docs/THREE_RUN_ARC.md).
#
# Drawn as THE STRETCHED (owner 2026-12-05): a person pulled far too tall, arms to the floor, one arm
# chopping over its head and down. About 107 px tall (Joe is 80), so its collision capsule is a thin, tall one
# (the standard's is 10 px wide, this is 14) with its bottom still 45 px below the origin (spawn origin 374).
# The player's melee is measured to the capsule's EDGE (player.gd `_zombie_body_radius`), so against this slimmer
# body (it was radius 26) a swing has to start 12 px closer (a bat's 65 + 14 = 79 px from its centre, a sword's 64, a knife's 46).

const SPRITE_SCALE := 1.0            # the new art is drawn at its size (assets/monsters, tools/art/creatures.py): nothing to shrink. Was 2.2 over the old 3x rig.
const FEET_BELOW_CENTRE := 16.0      # frame px (LongArmZombie sheets: every frame's feet on row 80)
const SCENE_SCALE := 1.0


func _ready() -> void:
	super()
	if animated_sprite != null:
		animated_sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
		animated_sprite.position.y += FEET_BELOW_CENTRE * (SCENE_SCALE - SPRITE_SCALE)
	WALK_DESIGN_SPEED = 36.0         # (its drawn stride, 12 design px: 2 x 12 x 2.0 / 1.33 s; tools/art/creatures.py `stretch`, STR_STRIDE)
	SPEED = 38.0
	DETECTION_RANGE = 120.0
	ATTACK_RANGE = 62.0          # the reach threat — standard is 30 (both +8 from floor 25 down: the descent ramp). The drawn strike's hand reaches 69 px from the sprite centre (Attack frame 4, measured off the strip).
	max_hp += 1                  # slightly sturdier
	current_hp = max_hp
	add_to_group("longarm")
