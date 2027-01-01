extends Control

# WHAT IS IN HAND, beside the avatar. Round 75: no box and no vial any more (the owner: no "giant rectangular boxes to indicate what is what"): the item itself with a dark line round it, and under it
# a short row of big pixels, its CONDITION - fewer as it wears, one colour drifting from green through yellow and orange to a dark red (owner round 27: the only number this ever shows is a
# gun's rounds). An item that doesn't wear has no row; empty hands show nothing. A weapon that is PUT AWAY (the scavenge stance) is dim, one that is out is bright: that is the stance display.
# The exact wear per item is written down in the journal's Codex tab (`item_codex.gd`). A pure VIEW: the HUD feeds it through `set_item`; the drawing is all in `_Overlay`.

const SIZE := 80.0
## The item is made the BACKPACK's size, whatever its icon's own (owner, 2026-12-31: "weapons/items in the UI match the size of the bag too. That way nothing feels or looks mismatched"):
## its drawing is as tall as the bag's body (60), a wide one (a gun) a little wider than the bag so it weighs as much, centred on the bag's height (the body ends at FOOT, from this box's top),
## in bigger pixels, nearer the bag's own.
const FIT := Vector2(70.0, 60.0)
const FOOT := 61.0
const GRAIN := 2                              # one of the item's pixels on screen (the bag's are 4)
const EDGE := 2.0                             # the dark line round it, inside FIT
const INK := Color(0.93, 0.89, 0.82)

## Condition stops, worst → best (fraction left, colour). Muted on purpose: a colour to glance at, not a siren.
const STOPS := [
	[0.00, Color(0.30, 0.08, 0.08)],
	[0.16, Color(0.52, 0.13, 0.12)],   # dark red
	[0.38, Color(0.86, 0.47, 0.17)],   # orange
	[0.60, Color(0.80, 0.68, 0.24)],   # yellow
	[1.00, Color(0.30, 0.56, 0.36)],   # green
]
const NEUTRAL := Color(0.36, 0.42, 0.50)      # an item that doesn't wear
const GLASS := Color(0.14, 0.15, 0.19)        # empty-handed
const BROKEN := Color(0.20, 0.15, 0.15)       # worn out: dull, cracked

const AWAY := Color(0.42, 0.42, 0.46)         # a weapon that is put away
const PIPS := 5
const PIP := 6.0                              # (the avatar's own big pixel)
const LINE := Color(0.07, 0.055, 0.08)

static var _fitted: Dictionary = {}            # icon path -> the item cut to its drawing and laid on the coarser grid


## The icon's drawing alone, resampled so that at GRAIN screen px a pixel it fills FIT (less the line) one way and stays inside it the other. Made once an icon.
static func fitted(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var key = tex.resource_path if tex.resource_path != "" else tex.get_rid().get_id()
	if _fitted.has(key):
		return _fitted[key]
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var lo := Vector2i(img.get_width(), img.get_height())
	var hi := Vector2i.ZERO
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.6:             # (solid only: an icon's faint floor shadow is not the item)
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x + 1), maxi(hi.y, y + 1))
	if hi.x <= lo.x or hi.y <= lo.y:
		return tex
	var src := Vector2(hi - lo)
	var room := (FIT - Vector2(EDGE, EDGE) * 2.0) / float(GRAIN)
	var k: float = minf(room.x / src.x, room.y / src.y)
	var n := Vector2i(maxi(1, roundi(src.x * k)), maxi(1, roundi(src.y * k)))
	var out := Image.create(n.x, n.y, false, Image.FORMAT_RGBA8)
	for y in n.y:
		for x in n.x:
			out.set_pixel(x, y, _mean(img, Vector2(lo) + Vector2(x, y) * src / Vector2(n), src / Vector2(n)))
	_fitted[key] = ImageTexture.create_from_image(out)
	return _fitted[key]


## What a rectangle of the picture averages to: solid or nothing, so the edge stays a pixel edge.
static func _mean(img: Image, at: Vector2, size_px: Vector2) -> Color:
	var sum := Vector4.ZERO
	var area := 0.0
	for y in range(floori(at.y), mini(ceili(at.y + size_px.y - 0.001), img.get_height())):
		var h: float = minf(y + 1.0, at.y + size_px.y) - maxf(y, at.y)
		for x in range(floori(at.x), mini(ceili(at.x + size_px.x - 0.001), img.get_width())):
			var w: float = h * (minf(x + 1.0, at.x + size_px.x) - maxf(x, at.x))
			var c := img.get_pixel(x, y)
			if c.a < 0.6:
				c.a = 0.0
			sum += Vector4(c.r * c.a, c.g * c.a, c.b * c.a, c.a) * w
			area += w
	if area <= 0.0 or sum.w / area < 0.43:
		return Color(0, 0, 0, 0)
	return Color(sum.x / sum.w, sum.y / sum.w, sum.z / sum.w, 1.0)


## Where the item is drawn in this box, its dark line included.
func item_rect() -> Rect2:
	if icon == null:
		return Rect2()
	var s: Vector2 = fitted(icon).get_size() * GRAIN + Vector2(EDGE, EDGE) * 2.0
	return Rect2(Vector2(roundf((SIZE - s.x) * 0.5), FOOT - FIT.y + floorf((FIT.y - s.y) * 0.5)), s)


var icon: Texture2D = null
## Fraction of durability left, 0..1 — or -1 when the item doesn't wear (neutral).
var fraction: float = -1.0
var broken: bool = false
var has_item: bool = false
## "10/10" for a gun's magazine; "" for everything else (no other numbers, ever).
var ammo_text: String = ""
var overlay: Control = null
var is_weapon: bool = false
var put_away: bool = false                    # a weapon in the scavenge stance: on their back, so dim here
var _t: float = 0.0
var _drawn_frac: float = -1.0


signal tapped

func _ready() -> void:
	# A readout that is ALSO the "use what's in my hand" button (owner round 36d: a phone player tapped it expecting a first aid kit
	# to be used). The HUD decides what a tap does (`HUD.use_equipped`); the box only reports it. Its tooltip stays hover-driven.
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS          # keeps easing / pulsing under a teaching pause too
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = Vector2(SIZE, SIZE)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay = _Overlay.new()
	overlay.name = "Overlay"
	overlay.box = self
	overlay.size = Vector2(SIZE, SIZE)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	_apply()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tapped.emit()


func set_item(tex: Texture2D, frac: float, is_broken: bool, ammo: String, weapon: bool = false) -> void:
	has_item = tex != null
	icon = tex
	fraction = frac
	broken = is_broken
	ammo_text = ammo
	is_weapon = weapon
	put_away = weapon and WorldState.is_scavenge_mode
	if _drawn_frac < 0.0 or not has_item:
		_drawn_frac = maxf(frac, 0.0)          # snap when the item changes; ease as it wears
	_apply()


func clear_item() -> void:
	icon = null
	has_item = false
	fraction = -1.0
	broken = false
	ammo_text = ""
	_drawn_frac = -1.0
	_apply()


## The body colour for a condition: the gradient above for a wearing item, slate for one that doesn't wear,
## dark glass for nothing, dull grey-red for broken. THE one mapping (the codex legend uses it too).
static func tint_for(frac: float, is_broken: bool = false, item_present: bool = true) -> Color:
	if not item_present:
		return GLASS
	if is_broken:
		return BROKEN
	if frac < 0.0:
		return NEUTRAL
	var f: float = clampf(frac, 0.0, 1.0)
	for i in range(1, STOPS.size()):
		var lo: Array = STOPS[i - 1]
		var hi: Array = STOPS[i]
		if f <= float(hi[0]):
			var t: float = (f - float(lo[0])) / maxf(float(hi[0]) - float(lo[0]), 0.0001)
			return (lo[1] as Color).lerp(hi[1] as Color, t)
	return STOPS[STOPS.size() - 1][1]


## The colour the body is showing right now (what the tests read).
func current_tint() -> Color:
	return tint_for(_drawn_frac if fraction >= 0.0 else -1.0, broken, has_item)


func _apply() -> void:
	if overlay != null:
		overlay.queue_redraw()


## How many of the PIPS are lit: none only when it is broken.
func pips() -> int:
	if not has_item or fraction < 0.0:
		return 0
	return 0 if broken else clampi(ceili(_drawn_frac * PIPS - 0.001), 1, PIPS)


func _process(delta: float) -> void:
	_t += delta
	if fraction >= 0.0 and absf(_drawn_frac - fraction) > 0.001:
		_drawn_frac = move_toward(_drawn_frac, fraction, delta * 1.0)      # the colour drifts, it doesn't jump
		_apply()
	if has_item and not broken and fraction >= 0.0 and fraction <= 0.16:
		overlay.queue_redraw()                   # nearly gone: the last pip throbs


## The icon, a crack when broken, and a gun's rounds — drawn over the body.
class _Overlay extends Control:
	var box: Control = null

	func _draw() -> void:
		if box == null:
			return
		var sz: float = box.SIZE
		if box.icon != null:
			var tint: Color = Color(0.62, 0.50, 0.50, 0.85) if box.broken else (box.AWAY if box.put_away else Color(1, 1, 1))
			var art: Texture2D = box.fitted(box.icon)
			var at: Rect2 = box.item_rect().grow(-box.EDGE)
			for d in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
				draw_texture_rect(art, Rect2(at.position + d, at.size), false, Color(0, 0, 0, 0.85))      # its own shape in black behind it: the dark line
			draw_texture_rect(art, at, false, tint)
		if box.broken and box.has_item:
			var c := Vector2(sz * 0.5, 30.0)
			var crack := PackedVector2Array([c + Vector2(-4, -26), c + Vector2(2, -12), c + Vector2(-5, -2), c + Vector2(6, 10), c + Vector2(1, 26)])
			draw_polyline(crack, Color(0.05, 0.03, 0.03, 0.9), 2.0)
		if box.has_item and box.fraction >= 0.0 and box.ammo_text == "":
			var lit: int = box.pips()
			var col: Color = box.current_tint().lightened(0.18)
			if lit == 1:
				col = col.lerp(Color(0.95, 0.35, 0.28), 0.5 + 0.5 * sin(box._t * 5.0))
			if box.put_away:
				col = col.darkened(0.35)
			var x0: float = (sz - box.PIPS * (box.PIP + 2.0) + 2.0) * 0.5
			for i in box.PIPS:
				var pr := Rect2(x0 + i * (box.PIP + 2.0), sz - box.PIP - 6.0, box.PIP, box.PIP)
				draw_rect(pr.grow(2.0), box.LINE)
				draw_rect(pr, col if i < lit else Color(0.17, 0.15, 0.19))
		if box.ammo_text != "":
			var font: Font = get_theme_default_font()
			var fs := MenuLook.SMALL
			var tw: float = font.get_string_size(box.ammo_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var p := Vector2((sz - tw) * 0.5, sz - 2.0)
			draw_string_outline(font, p, box.ammo_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.9))
			draw_string(font, p, box.ammo_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, box.INK if not box.put_away else box.INK.darkened(0.35))
