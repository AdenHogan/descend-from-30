class_name Jolt
extends Node

# WHAT A BLOW FEELS LIKE (round 87, owner, of forcing a door with a screwdriver: "the player didn't get anything tangible to indicate it had done anything except the timer"): a small kick of the
# camera, the pad's motors or the phone's. One call from whatever is doing the heaving, at the moment its sound is played. Settings: "Shake and vibration" turns all of it off.

const KICK_PX := 2.6                  # world px at full strength: a nudge, never a blur
const LASTS := 0.20
const NAME := "Jolt"

static var given := 0                 # (tests)

var _t := 0.0
var _hard := 0.0
var _off := Vector2.ZERO              # what of the camera's offset is ours


## `hard` 0..1: a board working loose is about 0.35, one coming away 0.6, a door giving 1.
static func give(from: Node, hard: float) -> void:
	if not SettingsManager.shake or from == null or not from.is_inside_tree():
		return
	given += 1
	for pad in Input.get_connected_joypads():
		if SettingsManager.last_device == "pad":
			Input.start_joy_vibration(pad, clampf(hard * 0.7, 0.0, 1.0), clampf(hard * 0.5, 0.0, 1.0), 0.08 + 0.14 * hard)
	if SettingsManager.last_device == "touch":
		Input.vibrate_handheld(int(25.0 + 60.0 * hard))
	var cam := from.get_viewport().get_camera_2d()
	if cam == null:
		return
	var j := cam.get_node_or_null(NAME) as Jolt
	if j == null:
		j = Jolt.new()
		j.name = NAME
		cam.add_child(j)
	j._t = LASTS
	j._hard = maxf(hard, j._hard if j.is_processing() else 0.0)
	j.set_process(true)


func _process(delta: float) -> void:
	var cam := get_parent() as Camera2D
	cam.offset -= _off                        # (only ours is taken back: a hiding place moves the same offset)
	_t -= delta
	if _t <= 0.0:
		_off = Vector2.ZERO
		_hard = 0.0
		set_process(false)
		return
	var k: float = KICK_PX * _hard * (_t / LASTS)
	_off = Vector2(roundf(randf_range(-k, k) * 2.0) * 0.5, roundf((k if int(_t * 50.0) % 2 == 0 else -k) * 2.0) * 0.5)
	cam.offset += _off
