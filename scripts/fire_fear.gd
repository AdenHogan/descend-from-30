class_name FireFear
extends RefCounted

# THE LIVING AND FIRE (round 64): a survivor in a corridor or a resident in their flat runs from flames, will not walk into them, and is burnt if they are caught in them.
# The question "where is it burning" and the distances are the things' own (scripts/fire_sense.gd), so a Molotov between two of them is a wall to everybody alike.
# One of these per person. `tick` every physics frame -> which way to run (-1 / +1), or 0 when there is nothing to run from (or nowhere to go).

const BURN_EVERY := 1.0                # s between hurts while they are in the flames themselves

var fire_x: float = NAN
var running: bool = false
var _look: float = 0.0
var _burn: float = 0.0
var _dir: float = 0.0


func tick(who: Node2D, delta: float, bounds: Vector2) -> float:
	_burn = maxf(0.0, _burn - delta)
	_look -= delta
	if _look <= 0.0:
		_look = FireSense.SENSE_EVERY
		fire_x = FireSense.nearest_fire_x(who)
		var gap: float = INF if is_nan(fire_x) else absf(fire_x - who.global_position.x)
		running = gap < (FireSense.CLEAR if running else FireSense.RETREAT)
		_dir = 0.0
		if running:
			_dir = FireSense.way_out(who, fire_x)
			var inside: bool = _dir != 0.0
			if not inside:
				_dir = signf(who.global_position.x - fire_x)
			if _walled(who, bounds, _dir):
				_dir = -_dir if inside and not _walled(who, bounds, -_dir) else 0.0       # (in the flames with a wall behind: through them; only beside them: stay put)
	return _dir


## Are the flames hurting them this frame? True once every BURN_EVERY.
func burns(who: Node2D) -> bool:
	if _burn > 0.0 or is_nan(fire_x) or not hot_at(who):
		return false
	_burn = BURN_EVERY
	return true


## A step that way goes into the fire: they stop short of it.
func bars(who: Node2D, dir: float) -> bool:
	return _dir == 0.0 and not is_nan(fire_x) and signf(fire_x - who.global_position.x) == dir and absf(fire_x - who.global_position.x) < FireSense.HOLD


static func hot_at(who: Node2D) -> bool:
	var root: Node = WorldState.owning_scene_root(who)
	var x := who.global_position.x
	for f in who.get_tree().get_nodes_in_group("fire_field"):
		if is_instance_valid(f) and f.has_method("fire_hot_at") and WorldState.owning_scene_root(f) == root and f.fire_hot_at(x):
			return true
	for m in who.get_tree().get_nodes_in_group("molotov_fire"):
		if is_instance_valid(m) and WorldState.owning_scene_root(m) == root and m.in_fire(x, m.global_position.y, true):
			return true
	return false


static func _walled(who: Node2D, bounds: Vector2, dir: float) -> bool:
	return absf((bounds.y if dir > 0.0 else bounds.x) - who.global_position.x) < 8.0
