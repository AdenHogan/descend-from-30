extends Control

# One on-screen control: a round button, a pill (the mode switch) or the thumb-stick's base (touch_overlay.gd owns the touches).
# It is a real Control in the `hud_widget_extra` group, so `HUD.pointer_over_widget` is true over it and a tap
# on a button never also walks / swings in the world; mouse_filter STOP keeps the emulated click from reaching it.

var kind: String = "button"             # "button" | "stick"
var action: String = ""
var label: String = ""
var sign_name: String = ""              # which of SIGNS it shows
var item: Texture2D = null              # what is in hand, shown instead of the sign (the big button in combat)
var shown: float = 1.0                  # 0..1 as it comes up
var quiet: bool = false                 # nothing for it to do just now: a faint ring, no sign
var loud: float = 1.0                   # ... eased
var searching: bool = false             # the stance switch: which half is lit
var centre: Vector2 = Vector2.ZERO
var radius: float = 30.0
var half_w: float = 0.0                 # > radius = a PILL that wide (half-width), `radius` tall
var hold: bool = false
var context: String = "always"          # when it shows: "always" | "primary" | "prompt" | "combat" (touch_overlay decides)
var tint: Color = Color(0.89, 0.647, 0.247)   # the rim colour: amber by default, the stance colour on the mode / attack buttons
var pulse: bool = false                 # a teaching beat is waiting for THIS button: breathe so it can't be missed
var pressed_now: bool = false

const SIGNS := ["use", "hit", "push", "stairs", "listen", "force", "pause", "stop", "blade", "rest", "search"]      # the sheet's cells, in order (tools/art/touch_icons.py)
const SHEET := preload("res://assets/ui/touch_icons.png")
const CELL := 24
const EquipBox := preload("res://scripts/hud_equip_box.gd")
const P := 3.0                                 # one pixel of a button's edge on screen
const GLASS := Color(0.045, 0.035, 0.055)
const CREAM := Color(0.93, 0.89, 0.80)
static var _discs: Dictionary = {}             # "half_w/radius/rim" -> its mask in pixels


func setup(what: String, text: String, at: Vector2, r: float) -> void:
	kind = "stick" if what == "stick" else "button"
	action = what if kind == "button" else ""
	label = text
	centre = at
	radius = r
	_fit()
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("hud_widget_extra")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sign_name = {"attack": "hit", "interact": "use", "search": "search", "item_context": "force"}.get(action, action)


## Make this button a pill: `hw` is its half-width, the setup radius its half-height.
func make_pill(hw: float) -> void:
	half_w = hw
	_fit()


## Move the widget (the prompt buttons take the next free slot in the thumb's arc — touch_overlay.PROMPT_SLOTS).
func set_centre(at: Vector2) -> void:
	centre = at
	_fit()


## The Control covers the drawn shape PLUS its hit slop, so the emulated mouse click of a near-miss is swallowed too (it would otherwise
## walk the player to wherever the thumb landed beside the button).
func _fit() -> void:
	var pad: float = HIT_SLOP if kind == "button" else STICK_SLOP
	var half := (Vector2(half_w, radius) if is_pill() else Vector2(radius, radius)) + Vector2(pad, pad)
	position = centre - half
	size = half * 2.0


func is_pill() -> bool:
	return half_w > radius


## How far `pos` is OUTSIDE the drawn shape (0 inside) — what a near-miss is measured by.
func edge_distance(pos: Vector2) -> float:
	if is_pill():                                       # a stadium: the middle segment, grown by the radius
		var dx: float = maxf(absf(pos.x - centre.x) - (half_w - radius), 0.0)
		return maxf(Vector2(dx, absf(pos.y - centre.y)).length() - radius, 0.0)
	return maxf(pos.distance_to(centre) - radius, 0.0)


## A touch that lands a little outside the drawn shape still counts — thumbs are not pixel-exact (owner round 37: "they don't always
## feel responsive to touch"): the buttons take a generous HIT_SLOP, the stick STICK_SLOP (it is hit with a thumb that has been somewhere
## else a moment ago). `touch_overlay` additionally snaps a near-miss to the NEAREST button (SNAP_DIST).
const HIT_SLOP := 26.0
const STICK_SLOP := 50.0


func contains(pos: Vector2) -> bool:
	return edge_distance(pos) <= (HIT_SLOP if kind == "button" else STICK_SLOP)


## A round (or long) shape in the game's own pixels, white: the whole of it, or only its edge.
static func disc(hw: float, r: float, rim: bool) -> Texture2D:
	var key := "%.0f/%.0f/%s" % [hw, r, rim]
	if _discs.has(key):
		return _discs[key]
	var w: int = int(round(maxf(hw, r) * 2.0 / P))
	var h: int = int(round(r * 2.0 / P))
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rr: float = h * 0.5
	var arm: float = maxf(w * 0.5 - rr, 0.0)
	for y in range(h):
		for x in range(w):
			var d: float = Vector2(maxf(absf(x + 0.5 - w * 0.5) - arm, 0.0), y + 0.5 - rr).length()
			if d <= rr and (not rim or d > rr - 1.15):
				img.set_pixel(x, y, Color.WHITE)
	_discs[key] = ImageTexture.create_from_image(img)
	return _discs[key]


func _disc(at: Vector2, r: float, col: Color, rim: bool = false, hw: float = 0.0) -> void:
	var t := disc(hw, r, rim)
	var s: Vector2 = t.get_size() * P
	draw_texture_rect(t, Rect2((at - s * 0.5).round(), s), false, col)


func _sign(what: String, at: Vector2, px: float, col: Color = Color.WHITE) -> void:
	var i: int = SIGNS.find(what)
	if i >= 0:
		var s := Vector2(CELL, CELL) * px
		draw_texture_rect_region(SHEET, Rect2((at - s * 0.5).round(), s), Rect2(i * CELL, 0, CELL, CELL), col)


## A dark glass with a thin edge, the sign (or what is in hand) on it, and a small word under that. The edge is quiet until the button is pressed; only the big button and the
## stance switch wear the stance's green / red.
func _draw() -> void:
	var c := size * 0.5
	var down: bool = pressed_now
	if kind == "stick":
		_draw_stick(down)
		return
	var k: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 6.0) if pulse else 0.0
	if is_pill():
		_disc(c, radius, Color(GLASS, 0.62 if down else 0.46), false, half_w)
		var off := Vector2(half_w - radius, 0.0)
		var lit: Vector2 = c - off if searching else c + off
		_disc(lit, radius - P, Color(tint.r * 0.62, tint.g * 0.62, tint.b * 0.62, 0.95))
		_disc(lit, radius - P, tint.lightened(0.25), true)
		_sign("use", c - off, 2.0, Color.WHITE if searching else Color(1, 1, 1, 0.42))
		_sign("blade", c + off, 2.0, Color(1, 1, 1, 0.42) if searching else Color.WHITE)
		if pulse:
			_disc(c, radius, Color(1.0, 0.8, 0.34, 0.35 + 0.65 * k), true, half_w)
		return
	var big: bool = context == "primary"
	_disc(c, radius, Color(GLASS.lerp(tint, 0.45), 0.72) if down else Color(GLASS, lerpf(0.14, 0.46, loud)))
	var edge: Color = Color(tint, lerpf(0.28, 0.95, loud)) if big else Color(CREAM, 0.9 if down else 0.42)
	if pulse:
		edge = Color(1.0, 0.8, 0.34, 0.35 + 0.65 * k)
	_disc(c, radius, edge, true)
	if big:
		_disc(c, radius - P * 2.0, Color(tint, 0.30 * loud), true)
	if loud <= 0.02:
		return
	var worded: bool = label != ""
	var at: Vector2 = c + Vector2(0.0, (-8.0 if worded else 0.0) + (2.0 if down else 0.0))
	if item != null:
		var t: Texture2D = EquipBox.fitted(item)
		var s: Vector2 = t.get_size() * 2.0
		for e in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
			draw_texture_rect(t, Rect2((at - s * 0.5).round() + e, s), false, Color(0, 0, 0, 0.85))
		draw_texture_rect(t, Rect2((at - s * 0.5).round(), s), false)
	else:
		_sign(sign_name, at, 3.0 if big else 2.0, Color(1, 1, 1, loud))
	if worded:
		var fs: int = MenuLook.SMALL
		Words.write(self, Lamp.font("head"), Vector2(c.x - radius, c.y + radius * (0.70 if big else 0.72)), MenuLook.said(label), fs, Color(CREAM, loud), radius * 2.0, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_stick(down: bool) -> void:
	# Faint while nobody holds it (owner round 37: on even floors the down staircase is bottom-LEFT, right under it - it must not hide the steps or the character), clear once a
	# thumb is on it; it stands where the thumb came down.
	var ov = get_parent()
	var held: bool = ov != null and "stick_raw" in ov
	var raw: Vector2 = ov.stick_raw if held else Vector2.ZERO
	var c: Vector2 = (ov.stick_base if held else centre) - position
	var run: bool = held and ov.sprinting
	var crouched: bool = held and ov.crouch_hint
	var gold := Color(1.0, 0.82, 0.4)
	_disc(c, radius, Color(GLASS, 0.36 if down else 0.18))
	_disc(c, radius, Color(gold, 0.9) if run else Color(CREAM, 0.5 if down else 0.22), true)
	# the marks: past the rim either side is RUN, down is DUCK (lit while it is so), up is STAND
	var far: float = radius * 1.3
	for s in [-1.0, 1.0]:
		var on: bool = run and signf(raw.x) == s
		_mark(c + Vector2(s * far, 0), Vector2(s, 0), Color(gold, 0.95 if on else (0.4 if down else 0.0)))
		_mark(c + Vector2(s * (far + 12.0), 0), Vector2(s, 0), Color(gold, 0.95 if on else (0.4 if down else 0.0)))
	_mark(c + Vector2(0, radius * 0.8), Vector2(0, 1), Color(gold, 0.95) if crouched else Color(CREAM, 0.5 if down else 0.2))
	if crouched:
		_mark(c + Vector2(0, -radius * 0.8), Vector2(0, -1), Color(CREAM, 0.5))
	var kp: Vector2 = c + raw.limit_length(1.5) * radius
	_disc(kp + Vector2(0, 3), radius * 0.40, Color(GLASS, 0.5 if down else 0.2))
	_disc(kp, radius * 0.40, Color((gold if run else CREAM) * Color(0.86, 0.86, 0.86), 0.85 if down else 0.34))
	_disc(kp, radius * 0.40, Color((gold if run else CREAM), 1.0 if down else 0.45), true)


## A small arrowhead in the same pixels, its point at `at`.
func _mark(at: Vector2, way: Vector2, col: Color) -> void:
	if col.a <= 0.0:
		return
	var side := Vector2(way.y, way.x)
	for i in range(4):
		for sg in ([1.0] if i == 0 else [-1.0, 1.0]):
			draw_rect(Rect2((at - way * P * i + side * sg * P * i - Vector2(P, P) * 0.5).round(), Vector2(P, P)), col)
