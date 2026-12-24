extends "res://scripts/enemy_zombie_standard.gd"

# THE PLANTS (round 51d; owner 2026-12-05 / 06): what the Pod (enemy_zombie_spitter.gd, the small one on legs) and the Bulb (enemy_zombie_bulb.gd, the big rooted one) have in common. docs/ENEMY_MOVEMENT.md "The spitter - the plant".
#
# * FIRE DOUBLES ("with the pod and bulb, fire should double damage ... This would also shake up the item meta, requiring players to find and create molotovs"): a burn tick that costs a Servant 1 health costs a
#   plant FIRE_DAMAGE. The base's `burn_tick` keeps its cadence (BURN_INTERVAL), its accumulator and its kill; this adds the rest of the tick on top of it, so every fire source that already calls `burn_tick`
#   (the floor's fire, a flat's fire, a weapon set alight: WeaponAffliction) doubles without a line of its own.
# * THEY SHRIVEL ("defeating a plant enemy, they shrivel up and that's fine. Player can walk past them"): the Death strip dries and sags where it stands (tools/art/creatures.py `_shrivel_frame`) and the body
#   blocks nothing afterwards - `_die()` takes its collision away like any body's. A plant is recorded as its own kind (`corpse_kind`, set by each), so a flat or a floor entered again lays the dry husk, not a person.
# * Group "plant".

const FIRE_DAMAGE := 2             # health a plant loses to ONE burn tick (a Servant loses 1)


func _ready() -> void:
	super()
	BLOW_REST = 0.0                                # (it takes no turns: `keeps_turn`)
	add_to_group("plant")


## A plant spits (or bursts) from across the room on a cycle of its own: it neither waits for a turn nor holds the others to its beat (enemy_crowd.gd "TAKING TURNS").
func keeps_turn() -> bool:
	return false


func burn_tick(delta: float) -> void:
	var before := current_hp
	super(delta)
	if is_dead or current_hp >= before:
		return                                    # no tick this frame, or the tick was the one that killed it
	current_hp -= FIRE_DAMAGE - (before - current_hp)       # the base took its point; this is the rest of the plant's
	if current_hp <= 0:
		_die()
