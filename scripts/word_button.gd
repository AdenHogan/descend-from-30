class_name WordButton
extends Button

## An answer you can give, as words: gold, with the small pointer beside it and bright when it is the one you are on; grey when it cannot be given. A real Button, no plate round it.

const ROOM := 20.0                    # left of the words, for the pointer

var lit := false:                     # chosen without a pointer (the wheel, a controller)
	set(v):
		lit = v
		_recolour()


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_font_override("font", Words.SPEECH_FONT)
	add_theme_font_size_override("font_size", Words.SPEECH_PX)
	Words.ink(self, Words.SPEECH_PX)
	var room := StyleBoxEmpty.new()
	room.content_margin_left = ROOM
	room.content_margin_right = 6
	room.content_margin_top = 6
	room.content_margin_bottom = 6
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(s, room)
	for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color.WHITE)
	add_theme_color_override("font_disabled_color", Words.FAINT)
	_recolour()


func _recolour() -> void:
	add_theme_color_override("font_color", Color.WHITE if lit else Words.GOLD)
	queue_redraw()


func on_it() -> bool:
	return not disabled and (lit or is_hovered())


func _draw() -> void:
	if on_it():
		Words.pointer(self, Vector2(ROOM - 6.0, size.y * 0.5), Color.WHITE)
