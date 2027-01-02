extends Control
## The little tail under somebody's words: a small wedge in the words' own colour, a dark line round it, pointing DOWN at the speaker's head (owner round 49q: a line
## "is disconnected from everything below" - with a tail it reads as somebody saying it; round 76: the box over it is gone, the tail stays). A pure drawing the HUD places under the
## words and hides when they have been stacked up out of reach of the head. It never takes a click.

var ink: Color = Words.CREAM
var width_px: float = 14.0       # across the base
var height_px: float = 9.0       # from the base to the tip


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 30
	size = Vector2(width_px, height_px)


## Hang the tail so its tip touches `tip` (screen px).
func point_at(tip: Vector2) -> void:
	size = Vector2(width_px, height_px)
	position = Vector2(tip.x - width_px * 0.5, tip.y - height_px)
	queue_redraw()


func colour(col: Color) -> void:
	ink = col
	queue_redraw()


func _draw() -> void:
	paint(self, Vector2(width_px * 0.5, height_px), ink)


const FACE := Vector2(15.0, 30.0)   # half the player's head, and how far down it goes (world px)
const CLEAR := 8.0                  # screen px kept between a bubble and the face

## Put somebody's bubble over `head` (screen px), inside the screen and off the player's face: it slides to the speaker's side of it (round 92: an answer lay across Joe's eyes). Returns where the tail goes.
static func seat(bubble: Control, head: Vector2) -> float:
	var sz := bubble.size
	var vp := bubble.get_viewport().get_visible_rect().size
	var at := Vector2(clampf(head.x - sz.x * 0.5, 8.0, vp.x - sz.x - 8.0), clampf(head.y - sz.y, 8.0, vp.y - sz.y - 8.0))
	var want := 0.0
	var face := face_of(bubble)
	if face.has_area() and Rect2(at, sz).intersects(face):
		var x: float = face.end.x + CLEAR if head.x >= face.get_center().x else face.position.x - CLEAR - sz.x
		want = clampf(x, 8.0, vp.x - sz.x - 8.0) - at.x
	var slid: float = lerpf(float(bubble.get_meta("slid", 0.0)), want, 0.25)
	if absf(slid - want) < 0.5:
		slid = want
	bubble.set_meta("slid", slid)
	bubble.position = at + Vector2(slid, 0.0)
	return head.x - bubble.position.x


## Where the player's face is on the screen (no area when there is no player here).
static func face_of(ci: CanvasItem) -> Rect2:
	var p := ci.get_tree().get_first_node_in_group("player") as CanvasItem
	if p == null or not p.has_method("drawn_head_top_position") or not p.is_visible_in_tree():
		return Rect2()
	var top: Vector2 = p.drawn_head_top_position()
	return p.get_canvas_transform() * Rect2(top.x - FACE.x, top.y, FACE.x * 2.0, FACE.y)


## Three rows of big pixels, each narrower than the one above, the last the tip at `tip`.
static func paint(ci: CanvasItem, tip: Vector2, col: Color) -> void:
	for grown in [2.0, 0.0]:
		for i in 3:
			var w: float = 3.0 * float(2 * (2 - i) + 1) * 0.8
			var r := Rect2(floorf(tip.x - w * 0.5), tip.y - 9.0 + 3.0 * float(i), ceilf(w), 3.0)
			ci.draw_rect(r.grow(grown), Words.INK if grown > 0.0 else col)
