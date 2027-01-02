class_name HouseTiles
extends ScrollContainer

## Things to choose from, as big pictures (round 93; the owner of the lines of words: "walls of text... I miss having nice big pictures and options", then "separate them by adding boxes around images. That way players can
## quickly see what is what"). Each has a flat tile of its own, a clear gap from the next: a lighter square of the page's paper, no border and no ornament. Up to three rows' worth stands on the page; more rolls.
## Its children are ShopRows of kind "tile" (or one Label, when there is nothing to show).

const GAP := 12.0
const X := 64.0
const W := 512.0
var box: GridContainer = null


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	follow_focus = true
	position.x = X
	box = GridContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_theme_constant_override("h_separation", int(GAP))
	box.add_theme_constant_override("v_separation", int(GAP))
	add_child(box)


## From `top` down, two rows deep by `foot` at the most (`tallest` for one tile). Two and four stand in twos, anything else in threes. Says where the last one ends.
func lay(top: float, foot: float, tallest: float = 176.0) -> float:
	var n := box.get_child_count()
	position.y = top
	if n == 0:
		size = Vector2(W, 0)
		return top
	if not (box.get_child(0) is ShopRow):
		box.columns = 1
		size = Vector2(W, 40)
		return top + 40.0
	box.columns = 2 if n in [1, 2, 4] else 3
	var rows := ceili(float(n) / box.columns)
	var tall := floorf(minf((foot - top - GAP * (mini(rows, 2) - 1)) / mini(rows, 2), tallest))
	for c in box.get_children():
		c.custom_minimum_size = Vector2(floorf((W - GAP * (box.columns - 1)) / box.columns), tall)
	size = Vector2(W, tall * mini(rows, 2) + GAP * (mini(rows, 2) - 1))
	return top + size.y


## One row that rolls sideways: the weapons on the bench.
func lay_strip(top: float, tall: float) -> float:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var n := box.get_child_count()
	box.columns = maxi(1, n)
	for c in box.get_children():
		c.custom_minimum_size = Vector2(floorf((W - GAP * 2.0) / 3.0) if n <= 3 else 112.0, tall)      # (five and more: the next one shows at the edge)
	position.y = top
	size = Vector2(W, tall if n > 0 else 0.0)
	return top + size.y


static func tile(tex: Texture2D, word: String, ground: String) -> ShopRow:
	var r := ShopRow.new()
	r.kind = "tile"
	r.icon_tex = tex
	r.price = word
	r.ground = ground
	return r
