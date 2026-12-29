extends Control

# WHAT IS IN HAND, beside the avatar. Round 75: no box and no vial any more (the owner: no "giant rectangular boxes to indicate what is what"): the item itself with a dark line round it, and under it
# a short row of big pixels, its CONDITION - fewer as it wears, one colour drifting from green through yellow and orange to a dark red (owner round 27: the only number this ever shows is a
# gun's rounds). An item that doesn't wear has no row; empty hands show nothing. A weapon that is PUT AWAY (the scavenge stance) is dim, one that is out is bright: that is the stance display.
# The exact wear per item is written down in the journal's Codex tab (`item_codex.gd`). A pure VIEW: the HUD feeds it through `set_item`; the drawing is all in `_Overlay`.

const SIZE := 76.0
const ICON_PX := 56.0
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

## Icon art isn't drawn centred in its 56x56 cell (a hammer sits low and left, a bat high): the box centres the
## icon's VISIBLE bounds instead, by a per-texture offset measured once from its alpha.
static var _icon_offsets: Dictionary = {}


static func icon_offset(tex: Texture2D) -> Vector2:
	if tex == null:
		return Vector2.ZERO
	var key: int = tex.get_rid().get_id()
	if _icon_offsets.has(key):
		return _icon_offsets[key]
	var off := Vector2.ZERO
	var img: Image = tex.get_image()
	if img != null and not img.is_empty():
		var used := Rect2i()
		var first := true
		for y in range(img.get_height()):
			for x in range(img.get_width()):
				if img.get_pixel(x, y).a > 0.08:
					if first:
						used = Rect2i(x, y, 1, 1)
						first = false
					else:
						used = used.expand(Vector2i(x, y))
		if not first:
			var c := Vector2(used.position) + Vector2(used.size + Vector2i.ONE) * 0.5
			off = (Vector2(img.get_size()) * 0.5 - c).round()      # whole pixels: the art stays crisp
	_icon_offsets[key] = off
	return off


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
			var o: Vector2 = Vector2((sz - box.ICON_PX) * 0.5, 2.0) + box.icon_offset(box.icon)
			var at := Rect2(o, Vector2(box.ICON_PX, box.ICON_PX))
			for d in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
				draw_texture_rect(box.icon, Rect2(at.position + d, at.size), false, Color(0, 0, 0, 0.85))      # its own shape in black behind it: the dark line
			draw_texture_rect(box.icon, at, false, tint)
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
			var fs := 16
			var tw: float = font.get_string_size(box.ammo_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var p := Vector2((sz - tw) * 0.5, sz - 4.0)
			draw_string_outline(font, p, box.ammo_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.9))
			draw_string(font, p, box.ammo_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, box.INK if not box.put_away else box.INK.darkened(0.35))
