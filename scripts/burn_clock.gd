class_name BurnClock
extends RefCounted

# What a fire costs the player, in one place: the corridor's fire, a flat's and a Molotov splash each keep one of these and ask it every frame (WorldState "FIRE DAMAGE").
# The first touch burns at once - half a health stage, the toll for running through - and then one more every WorldState.FIRE_BURN_INTERVAL for as long as they stay in. The wait runs
# down in and out of the flames alike, so two patches crossed in one dash cost one tick, and stepping in and out never costs more than standing still in it.

var wait := 0.0


## `inside`: is the player in the flames this frame. True when a burn landed.
func tick(delta: float, inside: bool, player) -> bool:
	wait = maxf(wait - delta, 0.0)
	if not inside or wait > 0.0 or player == null or not player.has_method("receive_burn"):
		return false
	if not player.receive_burn(true):
		return false                       # nothing can land on them just now (a cutscene's end, god mode): the toll is still owed
	wait = WorldState.FIRE_BURN_INTERVAL
	return true
