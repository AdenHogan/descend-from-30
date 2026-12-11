class_name TitleWord
extends Button

# One of the title's three menu words (PLAY / SETTINGS / EXIT), painted from a picture instead of set in a font.
#
# Owner round 54b: "I am not fond of the font of the play game settings and exit text on the title screen. They look too clean and modern and don't match
# with the font style of the games logo."  The logo's words are Aldrich set COMPACT, heavy, warm cream and WORN; the menu was Aldrich too, but thin, wide, cool
# grey and clean - one family looking like two games.  So the words come from the logo's own pipeline (tools/art/title_menu.py -> assets/title/menu_*.png +
# menu_words.json) and this Button only paints its picture, tinted by what the button is doing: idle dim, hovered or focused bright, pressed blood.
#
# It stays a REAL Button - the text, the focus order, the hit area, the `pressed` signal, what a screen reader reads.  Its own text is simply made transparent once
# a picture is in hand; if the picture or its sidecar cannot be read the text is left as the scene set it (the old grey / white / red font), so a menu always shows.
# Where the ink sits comes from the sidecar (menu_words.json), so this script holds no number of its own about the pictures.

const META_PATH := "res://assets/title/menu_words.json"
const DIR := "res://assets/title/"
const CLEAR := Color(0, 0, 0, 0)

# the picture is cream; these multiply it (the old font's greys, kept: idle dim, lit = the picture's own cream, pressed = blood)
const IDLE := Color(0.74, 0.74, 0.74, 1.0)
const LIT := Color(1.0, 1.0, 1.0, 1.0)
const PRESSED := Color(0.85, 0.24, 0.24, 1.0)

# every colour the button's own text can be drawn in - all of them clear while the picture stands in
const TEXT_COLOURS: Array[String] = ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color",
	"font_hover_pressed_color", "font_disabled_color", "font_outline_color"]

static var _meta: Dictionary = {}        # menu_words.json, read once

var draw_count := 0                      # how many times the picture has been painted (a test reads it: a word that is never drawn is a blank menu)

var _tex: Texture2D = null
var _info: Dictionary = {}               # this word's entry in the sidecar
var _scale := 1.0                        # picture pixels per screen pixel


func _ready() -> void:
	prepare()


## Load this button's picture (idempotent) and hide the button's own text behind it. -> true when the picture is in hand.
func prepare() -> bool:
	if _tex != null:
		return true
	var meta := _read_meta()
	var words: Dictionary = meta.get("words", {}) if meta.get("words", {}) is Dictionary else {}
	var info = words.get(text, null)
	if not (info is Dictionary) or not info.has("png"):
		push_warning("TitleWord: no picture listed for '%s' in %s - keeping the font" % [text, META_PATH])
		return false
	var tex = load(DIR + String(info["png"]))
	if not (tex is Texture2D):
		push_warning("TitleWord: cannot load %s - keeping the font" % (DIR + String(info["png"])))
		return false
	_tex = tex
	_info = info
	_scale = maxf(1.0, float(meta.get("scale", 1)))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR        # the picture is drawn at 1/scale: a smooth shrink, not the game's pixel filter
	for c in TEXT_COLOURS:
		add_theme_color_override(c, CLEAR)
	queue_redraw()
	return true


func has_picture() -> bool:
	return _tex != null


func picture() -> Texture2D:
	return _tex


## The state -> tint rule, pure so a test can hold it: pressed wins, then lit (hovered or focused), else idle.
static func tint_for(lit: bool, pressed_down: bool) -> Color:
	if pressed_down:
		return PRESSED
	return LIT if lit else IDLE


## Where the picture's top-left sits in this button's own space: the first letter's INK starts on the button's left edge (the menu's left edge is the logo's - DESCEND's
## first letter), and the capital band is centred in the button's height.  Whole pixels, so the shrink samples the same texels every frame.
func origin() -> Vector2:
	if _tex == null:
		return Vector2.ZERO
	var cap_top := float(_info.get("cap_top", 0))
	var cap_px := (float(_info.get("baseline", 0)) - cap_top) / _scale
	var x := -float(_info.get("ink_x", 0)) / _scale
	var y := floorf((size.y - cap_px) / 2.0) - cap_top / _scale
	return Vector2(roundf(x), roundf(y))


## The tint the picture wears right now: what the button is doing (hovered, focused, held down) through `tint_for`.
func current_tint() -> Color:
	var mode := get_draw_mode()
	var down := mode == DRAW_PRESSED or mode == DRAW_HOVER_PRESSED
	var lit := has_focus() or mode == DRAW_HOVER or mode == DRAW_HOVER_PRESSED
	return tint_for(lit, down)


func _draw() -> void:
	if _tex == null:
		return
	draw_count += 1
	draw_texture_rect(_tex, Rect2(origin(), _tex.get_size() / _scale), false, current_tint())


static func _read_meta() -> Dictionary:
	if not _meta.is_empty():
		return _meta
	if not FileAccess.file_exists(META_PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	if parsed is Dictionary:
		_meta = parsed
	return _meta
