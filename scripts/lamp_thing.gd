class_name LampThing
extends Control

## An item's icon with a dark line round it (Lamp.thing), as a Control for the pages and tags. `side` = how big it is drawn (a multiple of 56).

var texture: Texture2D = null:
	set(v):
		texture = v
		queue_redraw()
var side: float = Lamp.SLOT_ICON
var tint: Color = Color.WHITE:
	set(v):
		tint = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(side, side)


func _draw() -> void:
	if texture != null:
		Lamp.thing(self, texture, size * 0.5, side, tint)
