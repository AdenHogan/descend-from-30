extends Control

# ONE PROMPT IN THE WORLD, as it is drawn (round 75: no more dark box behind it - the owner: "clean and clear without needing giant rectangular boxes to indicate what is what"). The words lie
# straight on the picture with a dark line round every letter, and the KEY to press is drawn as a key. It reads the prompt's own text ("2509 - [E] Enter"): what is in square brackets is a key.
# HUD.show_world_prompt owns the text, the place and the stacking; this only draws it and says how wide it is.

const SIZE := MenuLook.SMALL
const GAP := 7.0                          # between a word and a key
const CAP_PAD := 7.0
const CAP_H := 23.0
const INK := Words.INK
const WORDS := Words.CREAM
const CAP := Color(0.94, 0.91, 0.83)
const CAP_SIDE := Color(0.55, 0.51, 0.44)
const CAP_WORD := Color(0.13, 0.10, 0.09)

var text := "":
	set(v):
		if v != text:
			text = v
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## [{key: bool, text}] in reading order. A bracket that never closes is only a bracket.
static func runs(t: String) -> Array:
	var out: Array = []
	var at := 0
	while at < t.length():
		var a: int = t.find("[", at)
		var b: int = t.find("]", a + 1) if a >= 0 else -1
		if a < 0 or b < 0:
			_word(out, t.substr(at))
			break
		_word(out, t.substr(at, a - at))
		if b > a + 1:
			out.append({"key": true, "text": t.substr(a + 1, b - a - 1)})
		at = b + 1
	return out


static func _word(out: Array, t: String) -> void:
	if t.strip_edges() != "":
		out.append({"key": false, "text": t.strip_edges()})


static func _run_w(r: Dictionary, font: Font) -> float:
	var w: float = font.get_string_size(r["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	return ceilf(maxf(w + CAP_PAD * 2.0, CAP_H) if r["key"] else w)


static func width(t: String, font: Font) -> float:
	var w := 0.0
	for r in runs(t):
		w += _run_w(r, font) + (GAP if w > 0.0 else 0.0)
	return w


func _draw() -> void:
	var font: Font = get_theme_default_font()
	paint(self, font, text, floorf((size.x - width(text, font)) * 0.5), size.y * 0.5)


## The words and keys of `t`, from `x`, centred on the line `mid`. (KeyLabel paints with it too.)
static func paint(ci: CanvasItem, font: Font, t: String, x: float, mid: float) -> void:
	var base: float = floorf(mid + (font.get_ascent(SIZE) - font.get_descent(SIZE)) * 0.5)
	for r in runs(t):
		var w: float = _run_w(r, font)
		if r["key"]:
			var cap := Rect2(x, floorf(mid - CAP_H * 0.5), w, CAP_H)
			# a key: a dark line round it with its corners off, its side, its top
			ci.draw_rect(cap.grow_individual(2, 0, 2, 0), INK)
			ci.draw_rect(cap.grow_individual(0, 2, 0, 2), INK)
			ci.draw_rect(cap, CAP_SIDE)
			ci.draw_rect(cap.grow_individual(0, 0, 0, -4), CAP)
			var tw: float = font.get_string_size(r["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
			ci.draw_string(font, Vector2(floorf(x + (w - tw) * 0.5), base - 2.0), r["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, CAP_WORD)
		else:
			Words.write(ci, font, Vector2(x, base), r["text"], SIZE, WORDS)
		x += w + GAP
