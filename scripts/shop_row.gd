class_name ShopRow
extends LampButton

## What you press on a HouseLook page (the merchant's, the workbench's). Three kinds:
##   "tile"  a thing as a big picture on a square of its own (scripts/house_tiles.gd), one short word under it (a price, a name); salmon all over while it is the one
##   "perk"  a line with its name, a word at the right, and what it does under it (the heirloom forge)
##   "tab"   a word at the foot of the page
## `text` is what a press would do, as on any LampButton, so the sound, the shiver of a refusal and the focus are the kit's.

var kind := "tile"
var ground := "green"               # the page's paper, for the tile's own square
var sign_tex: Texture2D = null      # a second picture beside the first: what is done to the thing
var marks := false                  # only marked while it is the one (the weapon being worked on), not lit
var bad := false                    # a trade-off: it costs you something too
var title := ""
var price := ""
var mark := ""                      # a perk's rarity
var ink: Color = HouseLook.CHALK
var mark_ink: Color = HouseLook.SAGE
var dear := false                   # more than the player has
var price_ink := Color(0, 0, 0, 0)  # the right-hand word's own colour (none: mint, or coral when dear)
var selected := false:
	set(v):
		selected = v
		queue_redraw()
var held := false:                  # a perk just chosen
	set(v):
		held = v
		queue_redraw()
var about: Label = null
const LEFT := 64.0
const RIGHT := 576.0


func say_about(s: String) -> void:
	about = HouseLook.label(s, HouseLook.TEXT, HouseLook.SAGE, RIGHT - LEFT)
	about.position = Vector2(LEFT, 32)
	add_child(about)
	custom_minimum_size.y = 46.0 + float(HouseLook.lines_of(s, RIGHT - LEFT)) * HouseLook.LINE      # (a label counts one line until it is on the page)


func _process(delta: float) -> void:
	super(delta)
	var want := 1.0 if _on() else 0.0
	if kind != "tab" and _strip != want:
		_strip = move_toward(_strip, want, delta * 9.0)
		queue_redraw()


var _strip := 0.0

func _on() -> bool:
	return (selected or held or _hover or has_focus()) and not disabled


func _draw() -> void:
	var on := _on()
	if kind == "tab":
		var col: Color = HouseLook.CHALK if button_pressed or on else HouseLook.SAGE
		HouseLook.write(self, Vector2(0, 28), text, col)
		if button_pressed or on:
			draw_rect(Rect2(0, 34, HouseLook.wide(text) - 2.0, 4), HouseLook.SALMON if button_pressed else HouseLook.SAGE)
		return
	if kind == "tile":
		_draw_tile()
		return
	if _strip > 0.0:
		HouseLook.strip(self, Rect2(0, 2, size.x, size.y - 4.0), _strip)
	var lit := _strip > 0.5
	HouseLook.write(self, Vector2(LEFT, 30), title, HouseLook.ON_SALMON if lit else ink, 380.0)
	var m: String = text if on and text != "" else mark
	HouseLook.write(self, Vector2(RIGHT - HouseLook.wide(m), 30), m, HouseLook.ON_SALMON if lit else mark_ink)
	about.add_theme_color_override("font_color", HouseLook.ON_SALMON if lit else HouseLook.SOFT)


const WORD_H := 32.0

## The word under the picture: "Sure?" once it has been pressed, otherwise its price or its name, on as many lines as it takes.
func word() -> String:
	return text if text in ["Sure?", "Sold"] else price


func _word_lines() -> PackedStringArray:
	var out: PackedStringArray = []
	for w in word().split(" ", false):
		if not out.is_empty() and HouseLook.wide(out[-1] + " " + w) <= size.x - 12.0:
			out[-1] += " " + w
		else:
			out.append(w)
	return out


func _draw_tile() -> void:
	var square := Rect2(Vector2.ZERO, size)
	HouseLook.square(self, square, HouseLook.GROUNDS[ground][1].lightened(0.07))
	if _strip > 0.0 and not marks:
		HouseLook.square(self, square, Color(HouseLook.SALMON, _strip))
	var lit := _strip > 0.5 and not marks
	if marks and selected:
		draw_rect(Rect2(4, size.y - 8.0, size.x - 8.0, 8), HouseLook.SALMON)
	var lines := _word_lines() if not marks else PackedStringArray()       # (a weapon's level stands in the corner: the picture has the whole tile)
	var room := Vector2(size.x, size.y - 6.0 - 26.0 * lines.size() - (4.0 if lines.size() > 0 else 0.0))
	var tint := Color(1, 1, 1, 0.4) if disabled else Color(1, 1, 1, 0.55) if looks_off and not _on() else Color.WHITE
	var mid := Vector2(room.x * 0.5, 4.0 + room.y * 0.5)
	if sign_tex != null and icon_tex != null:
		_picture(icon_tex, mid - Vector2(34, 0), room, tint)
		_picture(sign_tex, mid + Vector2(52, 0), room, tint)
	elif icon_tex != null:
		_picture(icon_tex, mid, room, tint)
	if bad:
		for q in [[0, 0, 12, 12], [-8, 12, 28, 4], [-4, 16, 20, 4], [0, 20, 12, 4], [4, 24, 4, 4]]:
			draw_rect(Rect2(size.x - 28.0 + q[0], 10.0 + q[1], q[2], q[3]), HouseLook.ON_SALMON if lit else HouseLook.CORAL)
	var col: Color = HouseLook.ON_SALMON if lit else Color(HouseLook.SAGE, 0.8) if disabled else price_ink if price_ink.a > 0.0 else HouseLook.CORAL if dear else HouseLook.MINT
	if marks:
		HouseLook.write(self, Vector2(10, 26), price, col)
	for i in lines.size():
		HouseLook.write(self, Vector2((size.x - HouseLook.wide(lines[i])) * 0.5, size.y - 12.0 - 26.0 * (lines.size() - 1 - i)), lines[i], col, size.x - 8.0)


## A picture at the largest whole size that fits, by what is DRAWN in it, not by its sheet.
func _picture(tex: Texture2D, mid: Vector2, room: Vector2, tint: Color) -> void:
	var art := HouseLook.art_of(tex)
	var k: float = _size_of(tex, room)
	Lamp.thing(self, tex, (mid - (art.get_center() - tex.get_size() * 0.5) * k).round(), tex.get_width() * k, tint)


func _size_of(tex: Texture2D, room: Vector2) -> float:
	var art := HouseLook.art_of(tex)
	var k: float = 3.0 if tex.get_width() <= 32 and sign_tex == null else 2.0
	while k > 1.0 and (art.size.y * k > room.y + 14.0 or art.size.x * k > room.x):
		k -= 1.0
	return k
