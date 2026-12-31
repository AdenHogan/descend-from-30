class_name LampButton
extends Button

## A button in the Lamplight (scripts/lamp.gd): a WORD, gold, bright with a small pointer beside it when you are on it. The chosen tab (`toggle_mode` + pressed) is bright with a gold line of big
## pixels under it. Only THE action of a screen (`solid`) is a shape: a key, in gold, the way every key to press is drawn (prompt_line.gd). Letter-spaced capitals in the kit's label face, an optional brass `tag` at the right (a level, a price). A real Button — focus, shortcut and the pad all work; only the drawing is the kit's.
## `looks_off` draws it as unavailable while it stays PRESSABLE: pressing it says why (the owner: "if I press, it doesn't say if I have enough scrap") — a disabled button says nothing.

@export var px: int = Lamp.PX_LABEL
@export var solid: bool = false:
	set(v):
		solid = v
		queue_redraw()
@export var align_left: bool = false:
	set(v):
		align_left = v
		queue_redraw()
@export var tag: String = "":
	set(v):
		tag = v
		queue_redraw()
@export var tone: Color = Color(0, 0, 0, 0):       # a text colour for a warning action (alpha 0 = the normal one)
	set(v):
		tone = v
		queue_redraw()
@export var looks_off: bool = false:
	set(v):
		looks_off = v
		queue_redraw()
@export var pad_x: float = 14.0
var icon_tex: Texture2D = null                     # a thing drawn before the word (align_left only)

var _hover := false
var _lit := 0.0


func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for sb in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(sb, StyleBoxEmpty.new())
	mouse_entered.connect(func():
		_hover = true
		if not disabled:
			Ledger.play("tick", -16.0, 0.07))
	mouse_exited.connect(func(): _hover = false)
	pressed.connect(func(): Ledger.play("tick", -9.0, 0.0))
	toggled.connect(func(_on): queue_redraw())


func _ready() -> void:
	add_theme_font_override("font", Lamp.font("label"))
	add_theme_font_size_override("font_size", px)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color", "font_outline_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))              # the Button's own label is invisible: _draw writes it
	if custom_minimum_size.y <= 0.0:
		custom_minimum_size.y = 40.0


## A refused press: the button shivers once and the knock sounds.
func refuse() -> void:
	Ledger.play("deny", -8.0)
	var base := position
	var t := create_tween()
	t.tween_property(self, "position", base + Vector2(3, 0), 0.04)
	t.tween_property(self, "position", base + Vector2(-3, 0), 0.05)
	t.tween_property(self, "position", base, 0.05)


func _process(delta: float) -> void:
	var want := 1.0 if ((_hover or has_focus()) and not disabled) else 0.0
	var n := move_toward(_lit, want, delta * 7.0)
	if n != _lit:
		_lit = n
		queue_redraw()


func _draw() -> void:
	var off: bool = disabled or looks_off
	var chosen: bool = toggle_mode and button_pressed and not disabled
	var txt: Color = Lamp.BRASS.lerp(Color.WHITE, 0.75 * _lit)
	if tone.a > 0.0:
		txt = tone.lerp(Color.WHITE, 0.4 * _lit)
	if chosen:
		txt = Color.WHITE
	elif off:
		txt = Lamp.DIM.lerp(Lamp.SOFT, _lit)
	elif toggle_mode:
		txt = Lamp.SOFT.lerp(Color.WHITE, _lit)
	if align_left and chosen:
		Lamp.lit_row(self, Rect2(Vector2.ZERO, size), 1.0)
	if solid:
		var top: Color = Color(0.42, 0.38, 0.36) if off else Lamp.BRASS.lerp(Lamp.BRASS_HI, _lit)
		var down: float = 3.0 if button_pressed else 0.0
		var r := Rect2(Vector2(3, 3), size - Vector2(6, 6))
		draw_rect(r.grow_individual(3, 0, 3, 0), Words.INK)
		draw_rect(r.grow_individual(0, 3, 0, 3), Words.INK)
		draw_rect(r, top.darkened(0.42))
		draw_rect(Rect2(r.position + Vector2(0, down), r.size - Vector2(0, 6)), top)
		draw_rect(Rect2(r.position + Vector2(0, down), Vector2(r.size.x, 3)), top.lightened(0.35))
		var f := Lamp.font("label")
		var p: int = Lamp.fit(f, text.to_upper(), px, size.x - pad_x * 2.0)
		draw_string(f, Vector2(pad_x, size.y * 0.5 + float(p) * 0.33 - 3.0 + down), text.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x - pad_x * 2.0, p, Color(0.72, 0.69, 0.66) if off else Lamp.ON_BRASS)
		return
	var tag_w := 0.0
	var base_y: float = size.y * 0.5 + float(px) * 0.33
	if tag != "":
		tag_w = Lamp.font("label").get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		Lamp.text(self, "label", Vector2(size.x - pad_x - tag_w, base_y), tag, px, Lamp.DIM if off else Lamp.BRASS, tag_w + 2.0)
	var left: float = pad_x + (10.0 if align_left else 0.0)
	if icon_tex != null and align_left:
		Lamp.thing(self, icon_tex, Vector2(left + 28.0, size.y * 0.5), Lamp.SLOT_ICON, Color.WHITE if (chosen or _lit > 0.5) else Color(0.72, 0.72, 0.74))
		left += 68.0
	var avail: float = size.x - left - pad_x - (tag_w + 10.0 if tag != "" else 0.0)
	Lamp.text(self, "label", Vector2(left, base_y), text.to_upper(), px, txt, avail, HORIZONTAL_ALIGNMENT_LEFT if align_left else HORIZONTAL_ALIGNMENT_CENTER)
	var w: float = minf(Lamp.font("label").get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, avail)
	var x0: float = left if align_left else left + (avail - w) * 0.5
	if chosen and not align_left:
		draw_rect(Rect2(roundf(x0) - 2.0, base_y + 5.0, roundf(w) + 4.0, 7.0), Words.INK)
		draw_rect(Rect2(roundf(x0), base_y + 7.0, roundf(w), 3.0), Lamp.BRASS)
	if (_lit > 0.5 and text.length() > 1) or (chosen and align_left):
		Words.pointer(self, Vector2(9.0 if align_left else maxf(x0 - 6.0, 9.0), size.y * 0.5), txt, 2.0)
