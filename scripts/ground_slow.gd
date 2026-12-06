extends RefCounted

# GROUND SLOW (round 51e): a sticky floor slows whoever walks on it - today the Bulb's gloop (scripts/gloop.gd). A patch calls `note(factor)` every physics frame a body's feet are in it; the player's walking speed asks `mult()`
# (player.gd, next to WorldState.get_move_speed_mult), which is 1.0 unless a patch noted within the last HOLD_FRAMES physics frames. It is a transient CONDITION, not a stat, so it lives here and not in the upgrade
# modifiers; counted in physics frames, so a pause or a slow-motion test never leaves the player stuck in it. The roll is not slowed (it has its own speed): rolling through the gloop is the way out.

const HOLD_FRAMES := 2           # the player may run before the patch in a frame: one frame of lag is normal, two is the longest a lapse lasts

static var _factor: float = 1.0
static var _frame: int = -1000


## A patch under someone's feet says so, this physics frame. The strongest slow of the frame wins.
static func note(factor: float) -> void:
	var f := Engine.get_physics_frames()
	if f != _frame:
		_factor = 1.0
		_frame = f
	_factor = minf(_factor, clampf(factor, 0.05, 1.0))


## The multiplier on walking speed right now: 1.0 = no slow.
static func mult() -> float:
	return _factor if Engine.get_physics_frames() - _frame <= HOLD_FRAMES else 1.0
