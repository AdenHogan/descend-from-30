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


## Three rows of big pixels, each narrower than the one above, the last the tip at `tip`.
static func paint(ci: CanvasItem, tip: Vector2, col: Color) -> void:
	for grown in [2.0, 0.0]:
		for i in 3:
			var w: float = 3.0 * float(2 * (2 - i) + 1) * 0.8
			var r := Rect2(floorf(tip.x - w * 0.5), tip.y - 9.0 + 3.0 * float(i), ceilf(w), 3.0)
			ci.draw_rect(r.grow(grown), Words.INK if grown > 0.0 else col)
