class_name StairRope
extends Node2D

# THE ROPE ON A STAIRWELL'S BANISTER (round 87, owner: "rope should be able to be tied at stairwells too, not just balconies"). One node on every stairwell: on the floor it was tied on it is the knot
# round the handrail and the first of the rope going down behind it; on the floor below, the rest of it, hanging in the mouth of the stairs that go up. It reads WorldState each frame and draws nothing
# where no rope is tied.

const LIT := Color(0.82, 0.69, 0.43)
const MID := Color(0.62, 0.48, 0.27)
const DARK := Color(0.36, 0.26, 0.15)

var down := true                      # the DOWN stairwell (the knot) or the UP one (the hanging end)
var _side := "left"
var _shown := false


## Where the rope hangs in the floor's own numbers: the two ends of the building's wells (StairPan's arrival spots, straight under the banister above).
func place(stairwell: Node2D, side: String) -> void:
	_side = side
	position = Vector2((StairPan.SPAWN_LEFT_BOTTOM if side == "left" else StairPan.SPAWN_RIGHT_BOTTOM).x - stairwell.position.x, -stairwell.position.y)


## The floor this stairwell stands on (a floor built ahead for a pan knows its own number; the world has not got there yet).
func floor_here() -> int:
	var scene: Node = get_parent().get_parent()
	if scene.scene_file_path.ends_with("hallway.tscn"):
		return 30
	if scene.scene_file_path.ends_with("lobby.tscn"):
		return 0
	var f = scene.get("_built_floor")
	return int(f) if f != null and int(f) >= 0 else WorldState.current_floor


func tied() -> bool:
	var floor_num := floor_here()
	if (WorldState.stair_down_side(floor_num) == _side) != down:
		return false                                  # (the scene holds all four wells; only two of them are this floor's)
	return WorldState.is_stair_roped(floor_num if down else floor_num + 1)


func _process(_delta: float) -> void:
	if tied() != _shown:
		_shown = not _shown
		queue_redraw()


func _draw() -> void:
	_shown = tied()                                   # (a floor built ahead for a pan is not running yet: it is asked as it is drawn)
	if not _shown:
		return
	if down:
		_knot(StairPan.VAULT_RAIL_TOP)
	else:
		_line(StairPan.VAULT_OPENING_TOP, 408.0)
		draw_rect(Rect2(-2, 406, 4, 3), MID)          # the knot at its end, and the strands under it
		draw_rect(Rect2(-2, 406, 2, 1), LIT)
		draw_rect(Rect2(-2, 409, 1, 3), DARK)
		draw_rect(Rect2(1, 409, 1, 2), MID)


## Three turns round the rail and a tail.
func _knot(rail: float) -> void:
	for k in 3:
		var x := -4.0 + 3.0 * float(k)
		draw_rect(Rect2(x, rail - 2.0, 3, 8), MID)
		draw_rect(Rect2(x, rail - 2.0, 1, 7), LIT)
		draw_rect(Rect2(x + 2.0, rail, 1, 6), DARK)
	draw_rect(Rect2(4, rail + 4.0, 2, 7), MID)
	draw_rect(Rect2(5, rail + 5.0, 1, 7), DARK)


## A twisted rope, two px wide: the strands cross every three rows.
func _line(top: float, bottom: float) -> void:
	var y := top
	while y < bottom:
		draw_rect(Rect2(-1, y, 2, 3), MID)
		draw_rect(Rect2(-1, y, 1, 1), LIT)
		draw_rect(Rect2(0, y + 1.0, 1, 1), LIT)
		draw_rect(Rect2(0, y + 2.0, 1, 1), DARK)
		y += 3.0
