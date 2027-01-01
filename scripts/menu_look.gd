class_name MenuLook
extends RefCounted

# HOW EVERY MENU LOOKS (owner 2027-01-01: "an improved font that matches our pixel work in the save select screen too, and for play settings and exit. I'm not sure I like the font for the title being used
# for other buttons and text too"... "those options buttons are so bland and small"). The logo's lettering is the logo's alone; the menus are set in Jersey 10 (OFL, assets/fonts/menu), a pixel face.
# One place for: the face and its sizes, a WORD you press (no box: it goes gold with the game's own pointer beside it), a FIELD you set (a soft dark patch), the veil a menu lies on.
# Used by the title, the save slots, the pause menu, the settings, Legacy, the door (choice_panel.gd), the two ends of a life (transition.gd, game_over.gd), and through Lamp.label / LampButton / LampCard
# by the merchant, the workbench and the sprinkler map.
#
# SIZES ARE MULTIPLES OF 16: the face's pixel is then a whole number of screen pixels (32 = 2, the same grain as the game's spoken words; 48 = 3; 64 = 4; 96 = 6). Between them only SMALL (24), for what is read over the live game: speech, prompts, the rings, the counts. One face for every word of the game (round 83).

const FONT := preload("res://assets/fonts/menu/Jersey10.ttf")
const SMALL := 24
const TEXT := 32
const WORD := 48
const HEAD := 64
const ENDING := 96
const IDLE := Color(0.80, 0.77, 0.71)
const FAINT := Color(0.60, 0.58, 0.57)
const VEIL := Color(0.012, 0.010, 0.025, 0.80)


static func label(l: Label, px: int = TEXT, col: Color = Words.CREAM) -> Label:
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", outline(px))
	l.add_theme_color_override("font_outline_color", Words.INK)
	return l


## The dark line round the letters: two of the letters' own pixels.
static func outline(px: int) -> int:
	return Words.line(px)


static func _face(b: Button, px: int) -> void:
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_constant_override("outline_size", outline(px))
	b.add_theme_color_override("font_outline_color", Words.INK)
	b.add_theme_color_override("font_color", IDLE)
	for lit in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(lit, Words.GOLD)
	b.add_theme_color_override("font_pressed_color", Words.COMBAT)
	b.add_theme_color_override("font_disabled_color", FAINT)


## A word you press. Nothing round it; the one you are on is gold with the pointer beside it (and the mouse and the keys are always on the SAME one).
static func word(b: Button, px: int = TEXT) -> Button:
	_face(b, px)
	b.flat = true
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.mouse_entered.connect(func(): if b.is_visible_in_tree() and b.focus_mode != Control.FOCUS_NONE: b.grab_focus())
	b.draw.connect(func(): _pointer(b, px))
	return b


static func is_lit(b: Button) -> bool:
	return b.has_focus() or b.is_hovered()


static func _pointer(b: Button, px: int) -> void:
	if not is_lit(b):
		return
	var x := 0.0
	if b.alignment == HORIZONTAL_ALIGNMENT_CENTER:
		x = roundf((b.size.x - FONT.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) * 0.5)
	Words.pointer(b, Vector2(x - 8.0, roundf(b.size.y * 0.5)), Words.GOLD, float(px) / 16.0 + 1.0)


static func _patch(alpha: float, warm: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.34, 0.25, 0.10, alpha) if warm else Color(0.13, 0.125, 0.15, alpha)        # a shade LIGHTER than the veil: black on black could not be seen
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	return sb


## Small capitals said as the menus say them: "TAKE NONE" -> "Take none" (a name or a sentence is left alone).
static func said(s: String) -> String:
	return s.substr(0, 1) + s.substr(1).to_lower() if s == s.to_upper() else s


## The one you are on, where a whole card is what you choose: four corners in the game's own big pixels, not a frame.
static func corners(c: Control, out: float = 6.0) -> void:
	const P := 4.0
	const LONG := 24.0
	var r := Rect2(Vector2.ZERO, c.size).grow(out)
	for cx in [0.0, 1.0]:
		for cy in [0.0, 1.0]:
			var at := r.position + Vector2(cx * r.size.x, cy * r.size.y)
			var sx: float = 1.0 - 2.0 * cx
			var sy: float = 1.0 - 2.0 * cy
			for grown in [2.0, 0.0]:
				var col: Color = Words.INK if grown > 0.0 else Words.GOLD
				c.draw_rect(Rect2(at, Vector2(sx * LONG, sy * P)).abs().grow(grown), col)
				c.draw_rect(Rect2(at, Vector2(sx * P, sy * LONG)).abs().grow(grown), col)


## The soft patch a save slot's facts lie on.
static func card(c: Control) -> void:
	c.draw_style_box(_patch(0.62), Rect2(Vector2.ZERO, c.size))


## Something you SET (a key, a choice from a list): it has a soft dark patch so it reads as a place to press.
static func field(b: Button, px: int = TEXT) -> Button:
	_face(b, px)
	b.flat = false
	b.add_theme_stylebox_override("normal", _patch(0.85))
	b.add_theme_stylebox_override("disabled", _patch(0.4))
	for st in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, _patch(0.75, true))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if b is OptionButton:
		var pop: PopupMenu = b.get_popup()
		pop.add_theme_font_override("font", FONT)
		pop.add_theme_font_size_override("font_size", px)
		pop.add_theme_color_override("font_color", IDLE)
		pop.add_theme_color_override("font_hover_color", Words.GOLD)
		pop.add_theme_stylebox_override("panel", _patch(0.95))
		pop.add_theme_stylebox_override("hover", _patch(0.9, true))
		pop.add_theme_icon_override("radio_checked", _tick(true))
		pop.add_theme_icon_override("radio_unchecked", _tick(false))
		b.add_theme_icon_override("arrow", _down())
	return b


## A yes / no: the game's own pixels for the box and the tick.
static func tick_box(c: CheckBox, px: int = TEXT) -> CheckBox:
	_face(c, px)
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		c.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	c.add_theme_color_override("font_pressed_color", IDLE)
	c.add_theme_constant_override("h_separation", 10)
	c.add_theme_icon_override("checked", _tick(true))
	c.add_theme_icon_override("unchecked", _tick(false))
	return c


static func _picture(rows: Array, p: int) -> ImageTexture:
	var ink := {"#": Words.INK, "o": Color(0.20, 0.18, 0.20), "c": Words.CREAM, "g": Words.GOLD}
	var img := Image.create_empty(String(rows[0]).length() * p, rows.size() * p, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in String(rows[y]).length():
			if ink.has(rows[y][x]):
				img.fill_rect(Rect2i(x * p, y * p, p, p), ink[rows[y][x]])
	return ImageTexture.create_from_image(img)


static func _tick(on: bool) -> ImageTexture:
	if on:
		return _picture(["###########", "#ccccccccc#", "#cooooooc##", "#coooooogg#", "#cooooogg##", "#cggooggc##", "#coggggoc##", "#cooggooc##", "#cooooooc##", "#ccccccccc#", "###########"], 2)
	return _picture(["###########", "#ccccccccc#", "#coooooooc#", "#coooooooc#", "#coooooooc#", "#coooooooc#", "#coooooooc#", "#coooooooc#", "#coooooooc#", "#ccccccccc#", "###########"], 2)


static func _down() -> ImageTexture:
	return _picture(["ccccccc", ".ccccc.", "..ccc..", "...c..."], 2)


# ---- THE HANDPRINT -----------------------------------------------------------------------------------
const HAND := preload("res://assets/logo/mark_handprint.png")
const HAND_CODE := "shader_type canvas_item;
// the logo's handprint in the game's own big pixels: every cell takes the picture's middle colour there
uniform vec2 cells = vec2(75.0, 92.0);
void fragment() {
	COLOR = textureLod(TEXTURE, (floor(UV * cells) + 0.5) / cells, 2.0);
	COLOR.a = smoothstep(0.25, 0.6, COLOR.a);
}
"


## The logo's bloody hand BEHIND one word of a centred heading (owner 2027-01-01: "add the DF30 handprint behind it to the right, right behind died"). It follows the heading when it is laid out again.
static func hand_behind(l: Label, which: String, tall: float, grain: float = 3.0) -> TextureRect:
	var t := TextureRect.new()
	t.name = "Hand"
	t.texture = HAND
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.show_behind_parent = true
	t.size = Vector2(roundf(tall * HAND.get_width() / HAND.get_height()), tall)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = HAND_CODE
	mat.set_shader_parameter("cells", (t.size / grain).round())
	t.material = mat
	l.add_child(t)
	l.resized.connect(func(): place_hand(l, which))
	place_hand(l, which)
	return t


static func place_hand(l: Label, which: String) -> void:
	var t := l.get_node_or_null("Hand") as TextureRect
	if t == null:
		return
	var at: int = l.text.find(which)
	t.visible = at >= 0
	if at < 0:
		return
	var f: Font = l.get_theme_font("font")
	var px: int = l.get_theme_font_size("font_size")
	var w := func(s: String) -> float: return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var mid: float = (l.size.x - w.call(l.text)) * 0.5 + w.call(l.text.substr(0, at)) + w.call(which) * 0.62       # a little to the right of the word's middle
	t.position = Vector2(mid - t.size.x * 0.5, l.size.y * 0.5 - t.size.y * 0.47).round()
