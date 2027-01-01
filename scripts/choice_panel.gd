class_name ChoicePanel
extends CanvasLayer

# Shared base for the small PAUSING choice panels (the door, legacy): a dark screen with the words
# straight on it (round 76: no card), in the menus' own look (menu_look.gd), ESC/✕ to close, and the pause restored on close. Joins
# "modal_panel" so Game._input closes it on ESC before the pause menu opens.

const INK := Words.CREAM
const DIM := MenuLook.IDLE
const GOLD := Words.GOLD
const BAD := Color(0.95, 0.45, 0.38)

var card: Panel = null
var _prev_paused := false
var _was_open := false


func build_card(title: String, w: float, h: float) -> void:
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_panel")
	var dim := ColorRect.new()
	dim.color = Color(MenuLook.VEIL, 0.93)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	card = Panel.new()
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	card.size = Vector2(w, h)
	card.position = Vector2((1152.0 - w) * 0.5, (648.0 - h) * 0.5)
	add_child(card)
	var t := label(title, INK, MenuLook.HEAD)
	t.position = Vector2(24, 6)
	card.add_child(t)
	var x := Button.new()
	x.text = "×"
	x.position = Vector2(w - 64, 12)
	x.size = Vector2(40, 44)
	MenuLook.word(x, MenuLook.WORD)
	x.pressed.connect(close)
	card.add_child(x)
	visible = false


func label(text: String, col: Color = INK, px: int = MenuLook.TEXT, wrap: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	MenuLook.label(l, px, col)
	l.add_theme_constant_override("line_spacing", -4)
	if wrap > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # before the size, or it grows to one line
		l.custom_minimum_size.x = wrap
		l.size.x = wrap
	return l


## A word to press, at its place on the page.
func word(text: String, parent: Node, pos: Vector2 = Vector2.ZERO, w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	MenuLook.word(b)
	parent.add_child(b)
	b.position = pos
	b.custom_minimum_size = Vector2(w, 42)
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
