class_name ShopRow
extends LampButton

## One line of the merchant's page (scripts/shop_ui.gd, in HouseLook): the whole line is what you press. Four kinds:
##   "ware"  a thing with its picture, its name and its price; what a press would do (Buy / Sure? / Sell) shows while you are on it
##   "perk"  something he offers: its name, how rare it is, and what it does under it
##   "pick"  one of several to work on: a salmon mark at the page's edge, its words bright, while it is the one
##   "tab"   a word at the foot of the page
## `text` is what a press would do, as on any LampButton, so the sound, the shiver of a refusal and the focus are the kit's.

var kind := "ware"
var title := ""
var price := ""
var mark := ""                      # a perk's rarity
var ink: Color = HouseLook.CHALK
var mark_ink: Color = HouseLook.SAGE
var dear := false                   # more than the player has
var dear_word := "Too dear"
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
	if kind == "pick":
		if selected:
			draw_rect(Rect2(0, 6, 12, size.y - 12.0), HouseLook.SALMON)
		var c: Color = HouseLook.CHALK if selected or on else HouseLook.SAGE
		Lamp.thing(self, icon_tex, Vector2(LEFT + 24.0, size.y * 0.5), Lamp.SLOT_ICON, Color.WHITE)
		HouseLook.write(self, Vector2(LEFT + 66.0, size.y * 0.5 + 9.0), title, ink if selected and ink != HouseLook.CHALK else c, RIGHT - LEFT - 80.0 - HouseLook.wide(mark))
		HouseLook.write(self, Vector2(RIGHT - HouseLook.wide(mark), size.y * 0.5 + 9.0), mark, c)
		return
	if _strip > 0.0:
		HouseLook.strip(self, Rect2(0, 2, size.x, size.y - 4.0), _strip)
	var lit := _strip > 0.5
	if kind == "perk":
		HouseLook.write(self, Vector2(LEFT, 30), title, HouseLook.ON_SALMON if lit else ink, 380.0)
		var m: String = "Chosen" if held else (text if on and text != "" else mark)
		HouseLook.write(self, Vector2(RIGHT - HouseLook.wide(m), 30), m, HouseLook.ON_SALMON if lit else mark_ink)
		about.add_theme_color_override("font_color", HouseLook.ON_SALMON if lit else HouseLook.SOFT)
		return
	var base: float = size.y * 0.5 + 9.0
	var at := LEFT
	if icon_tex != null:
		at += 66.0
		Lamp.thing(self, icon_tex, Vector2(LEFT + 24.0, size.y * 0.5), Lamp.SLOT_ICON, Color(1, 1, 1, 0.45) if disabled else Color.WHITE)
	var x := RIGHT - HouseLook.wide(price)
	if disabled:
		HouseLook.write(self, Vector2(at, base), title, Color(HouseLook.SAGE, 0.7), 360.0)
		HouseLook.write(self, Vector2(RIGHT - HouseLook.wide(text), base), text, Color(HouseLook.SAGE, 0.7))
		return
	HouseLook.write(self, Vector2(x, base), price, HouseLook.ON_SALMON if lit else (price_ink if price_ink.a > 0.0 else HouseLook.CORAL if dear else HouseLook.MINT))
	if on:
		var w: String = dear_word if dear else text
		x = RIGHT - maxf(62.0, HouseLook.wide(price) + 24.0) - HouseLook.wide(w)
		HouseLook.write(self, Vector2(x, base), w, HouseLook.ON_SALMON)
	else:
		x = RIGHT - maxf(62.0, HouseLook.wide(price) + 24.0)
	HouseLook.write(self, Vector2(at, base), title, HouseLook.ON_SALMON if lit else ink, x - at - 14.0)
