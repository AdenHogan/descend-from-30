class_name Words
extends RefCounted

## WORDS STRAIGHT ON THE PICTURE (round 76; the owner: "clean and clear without needing giant rectangular boxes to indicate what is what"): the one look for everything somebody says, every answer
## to give them, every banner and every name in the rings. No plate, no border: a dark line round every letter, and where a lot of words lie on a busy wall, a soft shade with no edge behind them.
## A speaker is told by the COLOUR of their words and the small tail under them (scripts/bubble_tail.gd).

const INK := Color(0.07, 0.055, 0.08)
const CREAM := Color(0.97, 0.95, 0.90)            # the player's own words
const GOLD := Color(1.0, 0.80, 0.34)              # what you can press, what you have chosen
const FAINT := Color(0.66, 0.64, 0.62)            # cannot be pressed now
const PALE := Color(0.80, 0.88, 1.0)              # somebody frightened
const ANGRY := Color(1.0, 0.58, 0.48)             # somebody who wants you gone
const TRADE := Color(1.0, 0.84, 0.50)             # somebody with something to sell, or waiting for somebody
const FRIEND := Color(0.68, 0.94, 0.66)           # somebody on your side
const SCAVENGE := Color(0.44, 0.76, 0.42)         # the two stances, one green and one red everywhere: the line round the avatar, the word beside it, the touch buttons, the tutorial card
const COMBAT := Color(0.86, 0.32, 0.27)

const SPEECH_FONT := preload("res://assets/fonts/menu/Jersey10.ttf")
const SPEECH_PX := 24                             # MenuLook.SMALL: what is said and read over the live game (its capitals 15 px tall)

const LEADING := -8                               # the face carries a lot of air above its capitals: lines are set this much closer

static var _shade: StyleBoxFlat = null


## How thick the dark line is for letters `px` tall.
static func line(px: int) -> int:
	return maxi(4, int(round(float(px) * 0.25)))


## Give a Label (or a Button) the dark line.
static func ink(c: Control, px: int) -> void:
	c.add_theme_constant_override("outline_size", line(px))
	c.add_theme_color_override("font_outline_color", INK)


## A Label for something said.
static func spoken(col: Color, width: float) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", SPEECH_FONT)
	l.add_theme_font_size_override("font_size", SPEECH_PX)
	l.add_theme_color_override("font_color", col)
	ink(l, SPEECH_PX)
	l.add_theme_constant_override("line_spacing", LEADING)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	return l


## What holds the words of one bubble: room round them and nothing drawn.
static func bare(margin: float) -> StyleBoxEmpty:
	var sb := StyleBoxEmpty.new()
	sb.set_content_margin_all(margin)
	return sb


## A soft dark patch behind words, fading out on every side.
static func shade(ci: CanvasItem, rect: Rect2, alpha: float = 0.6, soft: int = 22) -> void:
	if _shade == null:
		_shade = StyleBoxFlat.new()
	_shade.set_corner_radius_all(int(soft * 1.2))
	_shade.shadow_size = soft
	_shade.bg_color = Color(0.03, 0.02, 0.035, alpha)
	_shade.shadow_color = Color(0.03, 0.02, 0.035, alpha)
	ci.draw_style_box(_shade, rect.grow(-float(soft) * 0.35))


## A line of letters with the dark line round them, on a baseline.
static func write(ci: CanvasItem, font: Font, at: Vector2, s: String, px: int, col: Color, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	ci.draw_string_outline(font, at, s, align, width, px, line(px), Color(INK.r, INK.g, INK.b, col.a))
	ci.draw_string(font, at, s, align, width, px, col)


## The small pointer beside what is chosen, in the game's own big pixels. `at` = its point.
static func pointer(ci: CanvasItem, at: Vector2, col: Color, p: float = 3.0) -> void:
	for grown in [2.0, 0.0]:
		for i in 3:
			var h: float = p * float(2 * i + 1)
			var r := Rect2(at.x - p * float(i + 1), floorf(at.y - h * 0.5), p, h)
			ci.draw_rect(r.grow(grown), Color(INK.r, INK.g, INK.b, col.a) if grown > 0.0 else col)
