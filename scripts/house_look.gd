class_name HouseLook
extends RefCounted

## OUR OWN LOOK (round 93; the owner, of a game with gold headings, boxes and a stock pixel font: "how do we avoid making similar mistakes"... "let's not be afraid of colour... but let's try to avoid AI colour
## schemes"). On trial in the merchant's shop; once the owner has seen it, MenuLook / Words take it from here and every other screen follows. The rules:
##   * the letters are ours (tools/art/house_font.py), on the same grid as the menus' face, so sizes stay multiples of 16;
##   * the colours are the BUILDING'S: the corridors' bottle green wallpaper, the salmon of its doors, the chalk of its plates. No gold, no near-black page, no purple;
##   * no boxes and no cards: a page is one torn sheet of that wallpaper, the one you are on is a salmon strip across it, and the place and the person stay in view beside it.

const FONT := preload("res://assets/fonts/house/Thirty.ttf")
const PAPER := Color(0.082, 0.208, 0.196)          # the wallpaper, in shade
const PATTERN := Color(0.106, 0.247, 0.231)        # its diamonds
const TORN := Color(0.80, 0.76, 0.66)              # the paper's own thickness where it is torn
const CHALK := Color(0.95, 0.95, 0.91)
const SOFT := Color(0.80, 0.87, 0.82)             # what a thing does, under its name
const SAGE := Color(0.62, 0.75, 0.69)              # said quietly; what you are not on
const SALMON := Color(0.93, 0.53, 0.43)            # the doors: the one you are on
const ON_SALMON := Color(0.15, 0.07, 0.09)
const MINT := Color(0.60, 0.89, 0.70)              # you can have it; better
const CORAL := Color(1.0, 0.56, 0.47)              # you cannot; worse
const SKY := Color(0.56, 0.82, 0.95)               # better than most
const TANGERINE := Color(1.0, 0.66, 0.36)          # the best there is
const LEADING := -9


static func label(s: String, px: int = MenuLook.TEXT, col: Color = CHALK, width: float = 0.0) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("line_spacing", LEADING)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width, 0)
		l.size = Vector2(width, 0)
	return l


static func wide(s: String, px: int = MenuLook.TEXT) -> float:
	return FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Words on a baseline, cut short with dots when there is no room.
static func write(ci: CanvasItem, at: Vector2, s: String, col: Color, room: float = 2000.0, px: int = MenuLook.TEXT) -> void:
	while wide(s, px) > room and s.length() > 2:
		s = s.trim_suffix("…").left(-1).strip_edges() + "…"
	ci.draw_string(FONT, at.round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## The strip across the page behind the one you are on: it comes from the page's own edge and ends unevenly, like something torn off.
static func strip(ci: CanvasItem, rect: Rect2, k: float, row: int = 0) -> void:
	const P := 4.0
	var long: float = rect.size.x * (0.72 + 0.28 * k)
	for i in int(rect.size.y / P):
		var cut: float = float([0, 2, 1, 3, 1, 0, 2, 4, 2, 1, 3, 0][(i + row * 5) % 12]) * P
		ci.draw_rect(Rect2(rect.position + Vector2(0, i * P), Vector2(long - cut, P)), Color(SALMON, k))


static var _sheets: Dictionary = {}

## The page: wallpaper torn off the wall, `wide` across and the whole screen tall, in the game's big pixels (4). Made once.
static func sheet(across: int, tall: int) -> Texture2D:
	var key := Vector2i(across, tall)
	if _sheets.has(key):
		return _sheets[key]
	const P := 4
	var w := across / P + 14
	var h := tall / P
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 30
	var edge: float = float(across) / P
	var rim := 2.0
	for y in h:
		edge = clampf(edge + rng.randi_range(-1, 1) + (rng.randi_range(-4, 4) if rng.randf() < 0.07 else 0), across / float(P) - 5.0, across / float(P) + 5.0)
		rim = clampf(rim + rng.randi_range(-1, 1), 1.0, 4.0)
		for x in w:
			if x < int(edge):
				var dx: int = absi(posmod(x + (9 if (y / 9) % 2 == 1 else 0), 18) - 9)
				var dy: int = absi(posmod(y, 9) - 4)
				var c: Color = PATTERN if dx + dy == 3 or dx + dy == 0 else PAPER
				img.set_pixel(x, y, c.darkened(0.16) if x >= int(edge) - 2 else c)
			elif x < int(edge + rim):
				img.set_pixel(x, y, TORN if x < int(edge + rim) - 1 else TORN.darkened(0.18))
			elif x < int(edge + rim) + 3:
				img.set_pixel(x, y, Color(0.02, 0.03, 0.04, 0.45))
	_sheets[key] = ImageTexture.create_from_image(img)
	return _sheets[key]
