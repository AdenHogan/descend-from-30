class_name LampGlass
extends Control

## The soft shade behind a small readout that stands in the room (the found-item tag): first child of a container, it only DRAWS, so whatever the readout holds the shade is its size.
## No edge, no plate (round 76: it was dark glass with brass corners, then a rounded chip).


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)      # offsets too: in a plain Control (not a container) the pane would otherwise stay 0 x 0 until the parent resizes
	resized.connect(queue_redraw)


func _draw() -> void:
	Words.shade(self, Rect2(Vector2.ZERO, size), 0.34, 34)      # light and wide: the words have their own dark line, this only quietens the room behind them
