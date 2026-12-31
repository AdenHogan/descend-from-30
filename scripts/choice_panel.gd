class_name ChoicePanel
extends CanvasLayer

# Shared base for the small PAUSING choice panels (the door, legacy): a dark screen with the words
# straight on it (round 76: no card), pixel fonts, ESC/✕ to close, and the pause restored on close. Joins
# "modal_panel" so Game._input closes it on ESC before the pause menu opens.

const INK := Words.CREAM
const DIM := Color(0.74, 0.72, 0.68)
const GOLD := Words.GOLD
const BAD := Color(0.95, 0.45, 0.38)
const FONT := preload("res://assets/fonts/PixelOperator8.ttf")
const FONT_BOLD := preload("res://assets/fonts/PixelOperator8-Bold.ttf")

var card: Panel = null
var _prev_paused := false
var _was_open := false


func build_card(title: String, w: float, h: float) -> void:
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_panel")
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.035, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	card = Panel.new()
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	card.size = Vector2(w, h)
	card.position = Vector2((1152.0 - w) * 0.5, (648.0 - h) * 0.5)
	add_child(card)
	var t := label(title, 24, GOLD, FONT_BOLD)
	t.position = Vector2(24, 16)
	card.add_child(t)
	var x := Button.new()
	x.text = "✕"
	x.position = Vector2(w - 44, 12)
	x.size = Vector2(30, 30)
	dress(x, 24)
	x.pressed.connect(close)
	card.add_child(x)
	visible = false


func label(text: String, size: int, col: Color, font: Font = FONT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	Words.ink(l, size)
	return l


## A button here is its words: gold, white under the pointer, grey when it cannot be pressed.
static func dress(b: Button, px: int = 16) -> void:
	var room := StyleBoxEmpty.new()
	room.set_content_margin_all(6)
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(s, room)
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", px)
	Words.ink(b, px)
	b.add_theme_color_override("font_color", GOLD)
	for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Words.FAINT)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func choice_button(title: String, desc: String, w: float, h: float) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, h)
	b.text = "%s\n\n%s" % [title, desc]
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dress(b)
	return b


func show_panel() -> void:
	if not _was_open:
		_prev_paused = get_tree().paused
	_was_open = true
	get_tree().paused = true
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	_was_open = false
	get_tree().paused = _prev_paused


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
