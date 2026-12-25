class_name SpeechAnswers
extends GridContainer

# THE ANSWERS UNDER A LINE OF SPEECH: a grid of buttons inside somebody's speech bubble (a survivor's, a resident's). One drawing and one way of choosing for both:
# a click, or without a pointer the wheel / a controller's shoulder buttons step them (`item_next` / `item_prev`) and [interact] gives the lit one (whoever owns the bubble
# asks `pick` when their press is answered). On a controller the first is lit at once (`light_for_pad`).

signal chosen(i: int)

const UI_FONT := preload("res://assets/fonts/PixelOperator8.ttf")
const LIT := Color(1.35, 1.15, 0.7)

var open: bool = false
var pick: int = -1                     # the answer lit without a pointer (-1 = none)


func _init() -> void:
	name = "Choices"
	add_theme_constant_override("h_separation", 4)
	add_theme_constant_override("v_separation", 4)
	visible = false


## Shows `list` ([{label, enabled, hint}]).
func offer(list: Array, cols: int = 1) -> void:
	close()
	if list.is_empty():
		return
	open = true
	columns = cols
	for i in list.size():
		var c: Dictionary = list[i]
		var b := Button.new()
		b.name = "Choice%d" % i
		b.text = str(c["label"]) + ("" if bool(c["enabled"]) or str(c.get("hint", "")) == "" else "  (%s)" % str(c["hint"]))
		b.disabled = not bool(c["enabled"])
		b.add_theme_font_override("font", UI_FONT)
		b.add_theme_font_size_override("font_size", 14)
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): chosen.emit(i))
		add_child(b)
	visible = true


func close() -> void:
	open = false
	pick = -1
	visible = false
	for c in get_children():
		remove_child(c)
		c.queue_free()


func light_for_pad() -> void:
	if open and pick == -1 and SettingsManager.last_device == "pad":
		light(0)


func light(step: int) -> void:
	var able: Array = range(get_child_count()).filter(func(i): return not get_child(i).disabled)
	if able.is_empty():
		return
	var at: int = able.find(pick)
	pick = able[0 if at == -1 else posmod(at + step, able.size())]
	for i in get_child_count():
		get_child(i).modulate = LIT if i == pick else Color.WHITE


## The wheel / the shoulder buttons. True = the event was used.
func step_from(event: InputEvent) -> bool:
	if not open or event.is_echo() or not (event.is_action_pressed("item_next") or event.is_action_pressed("item_prev")):
		return false
	light(1 if event.is_action_pressed("item_next") else -1)
	return true
