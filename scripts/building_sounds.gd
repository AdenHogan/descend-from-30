class_name BuildingSounds
extends Node

# THE BUILDING ROUND YOU (round 78; docs/AUDIO.md): now and then something falls, a door goes or somebody runs, floors away and through walls, and the boards settle nearer by. A child of the player, so it is
# wherever they are. It is scenery: nothing hears it, it says nothing about the things on this floor (they are never muffled), and it keeps quiet while the player is listening at a door.

const GAP := Vector2(16.0, 42.0)
const FAR := ["far_thud", "far_thud", "far_door", "far_steps", "far_shout"]
const NEAR_SHARE := 0.35             # a creak, rather than something floors away

static var wait := 20.0              # carries on across a change of floor, so a new scene does not start the clock again

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "BuildingSounds"
	_rng.randomize()                 # (its own dice: it must not move anybody else's)


func _process(delta: float) -> void:
	wait -= delta
	if wait > 0.0:
		return
	wait = _rng.randf_range(GAP.x, GAP.y)
	speak()


func speak() -> AudioStreamPlayer2D:
	var p = get_parent()
	if not (p is Node2D) or not p.is_inside_tree() or p.get("is_listening") == true or p.get("is_dead") == true:
		return null
	var where: Vector2 = p.global_position + Vector2(_rng.randf_range(-420.0, 420.0), -120.0)
	if _rng.randf() < NEAR_SHARE:
		return Foley.at(p.get_parent(), "creak", where, -4.0, 1.0, 1400.0)
	return Foley.at(p.get_parent(), FAR[_rng.randi() % FAR.size()], where, -3.0, 1.0, 1400.0)
