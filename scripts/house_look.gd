class_name HouseLook
extends RefCounted

## THE LOOK ON TRIAL (round 93; the owner, of a game with gold headings, boxes and a stock pixel font: "how do we avoid making similar mistakes"... "let's not be afraid of colour... but let's try to avoid AI colour
## schemes"). On trial in the merchant's shop; once the owner has seen it, MenuLook / Words take it from here and every other screen follows. The rules:
##   * the letters are Fusion Pixel 12px (TakWolf, OFL: assets/fonts/house), a plain pixel face with a licence; never letters of our own (the owner: they could overlap with somebody else's). Multiples of 12;
##   * the colours are the BUILDING'S: the corridors' bottle green wallpaper, the salmon of its doors, the chalk of its plates. No gold, no near-black page, no purple;
##   * a page is one slice of that wallpaper across the screen, cut straight (a torn edge, a fade and a slant were tried), and the place and the person stay in view beside it;
##   * you choose from PICTURES, each on a flat square of its own (house_tiles.gd), the one you are on salmon; words stand once, under them, for that one (house_detail.gd). No borders, no ornament.

const FONT := preload("res://assets/fonts/house/FusionPixel12.ttf")
const TEXT := 24
const WORD := 36
const HEAD := 48
const LINE := 30.0                                  # from one line of TEXT to the next
const CAP := 0.75                                   # a capital's height, in the face's own size
## The corridor's wallpaper, in shade, and its diamonds: a place has its own colour of it.
const GROUNDS := {
	"green": [Color(0.082, 0.208, 0.196), Color(0.106, 0.247, 0.231)],       # as it hangs in the corridor: the workbench
	"navy": [Color(0.098, 0.137, 0.224), Color(0.129, 0.176, 0.275)],
	"brick": [Color(0.243, 0.106, 0.110), Color(0.290, 0.137, 0.137)],
	"umber": [Color(0.196, 0.137, 0.090), Color(0.239, 0.173, 0.114)],
	"slate": [Color(0.133, 0.145, 0.169), Color(0.169, 0.184, 0.212)],
}
const CHALK := Color(0.95, 0.95, 0.91)
const SOFT := Color(0.80, 0.87, 0.82)             # what a thing does, under its name
const SAGE := Color(0.62, 0.75, 0.69)              # said quietly; what you are not on
const SALMON := Color(0.93, 0.53, 0.43)            # the doors: the one you are on
const ON_SALMON := Color(0.15, 0.07, 0.09)
const MINT := Color(0.60, 0.89, 0.70)              # you can have it; better
const CORAL := Color(1.0, 0.56, 0.47)              # you cannot; worse
const SKY := Color(0.56, 0.82, 0.95)               # better than most
const TANGERINE := Color(1.0, 0.66, 0.36)          # the best there is
const LEADING := -2


static func label(s: String, px: int = TEXT, col: Color = CHALK, width: float = 0.0) -> Label:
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


static func wide(s: String, px: int = TEXT) -> float:
	return FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## How many lines `s` takes in `width`, before anything is on the page.
static func lines_of(s: String, width: float, px: int = TEXT) -> int:
	var p := TextParagraph.new()
	p.add_string(s, FONT, px)
	p.width = width
	p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	return maxi(1, p.get_line_count())


## Words on a baseline, cut short with dots when there is no room.
static func write(ci: CanvasItem, at: Vector2, s: String, col: Color, room: float = 2000.0, px: int = TEXT) -> void:
	while wide(s, px) > room and s.length() > 2:
		s = s.trim_suffix("…").left(-1).strip_edges() + "…"
	ci.draw_string(FONT, at.round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


const P := 4                                       # the game's big pixel

## The strip across the page behind the one you are on: from the screen's edge to just short of the page's.
static func strip(ci: CanvasItem, rect: Rect2, k: float) -> void:
	ci.draw_rect(Rect2(rect.position, Vector2(roundf(rect.size.x * (0.8 + 0.2 * k)), rect.size.y)), Color(SALMON, k))


## A tile: a flat square with its corners taken off by one big pixel.
static func square(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(P, 0), r.size - Vector2(P * 2, 0)), col)
	ci.draw_rect(Rect2(r.position + Vector2(0, P), Vector2(P, r.size.y - P * 2)), col)
	ci.draw_rect(Rect2(r.position + Vector2(r.size.x - P, P), Vector2(P, r.size.y - P * 2)), col)


static var _arts: Dictionary = {}

## What is drawn in a picture, without the air round it.
static func art_of(tex: Texture2D) -> Rect2:
	if not _arts.has(tex):
		_arts[tex] = Rect2(tex.get_image().get_used_rect())
	return _arts[tex]


static var _sheets: Dictionary = {}

## The page: wallpaper in the colour `ground`, `across` wide and the whole screen tall, in the game's big pixels. A salmon edge, and its shadow on what is behind. Made once.
static func sheet(across: int, tall: int, ground: String = "green") -> Texture2D:
	var key := "%d %d %s" % [across, tall, ground]
	if _sheets.has(key):
		return _sheets[key]
	var w := across / P + 6
	var h := tall / P
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var edge := across / P
	var paper: Color = GROUNDS[ground][0]
	var motif: Color = GROUNDS[ground][1]
	for y in h:
		for x in w:
			if x < edge - 2:
				var dx: int = absi(posmod(x + (9 if (y / 9) % 2 == 1 else 0), 18) - 9)
				var dy: int = absi(posmod(y, 9) - 4)
				img.set_pixel(x, y, motif if dx + dy == 3 or dx + dy == 0 else paper)
			elif x < edge:
				img.set_pixel(x, y, paper.darkened(0.35) if x == edge - 2 else SALMON)
			elif x < edge + 5:
				img.set_pixel(x, y, Color(0.02, 0.03, 0.04, 0.45 if x < edge + 3 else 0.22))
	_sheets[key] = ImageTexture.create_from_image(img)
	return _sheets[key]
