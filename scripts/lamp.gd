class_name Lamp
extends RefCounted

## THE LAMPLIGHT — the look everything the player operates shares: the pack ring, the body ring, the found-item tag, the merchant, the workbench, the sprinkler map.
## ROUND 76 took its frames away (the owner, of the game screen: "clean and clear without needing giant rectangular boxes to indicate what is what"): there is no panel, no edge, no bracket, no
## plate anywhere in it now. The rules (a gate on any later UI in this look):
##   * the THING itself and its WORDS lie straight on the picture, each with a dark line round it (scripts/words.gd); where many words lie over a room, the room behind goes dark, softly;
##   * information first — a word is ONE word (EQUIP, DROP, HELD, LOCKED); a number carries a coloured ▲ / ▼, never a sentence; no help strips;
##   * gold is what is YOURS, chosen, or can be pressed; green / red are better / worse, and only that; a cool steel blue marks a body's things, so two rings side by side are never mistaken;
##   * a key to press is drawn as a key; the ONE action of a screen is drawn like a key too, in gold (LampButton.solid);
##   * the journal stays paper (scripts/ledger.gd — it is the character's own diary); EVERYTHING ELSE the player operates is this look (owner round 48l: "there's a big UI disconnect");
##   * ONE type scale (the PX_* constants below): the sizes of MenuLook, one face, no handwriting;
##   * words are short and say what to DO or what it MEANS: a cost is shown against what you have, a refusal says exactly what is missing;
##   * drawing only: every function paints on the CanvasItem it is handed and returns; nothing here owns state or decides anything the rings did before.
## The type is the menus' pixel face (MenuLook.FONT; round 83: one face for the whole game, the journal's paper apart).

const WELL := Color(0.17, 0.15, 0.19)                    # an unlit big pixel, the empty part of a bar
const EDGE := Color(0.46, 0.42, 0.44)                    # a thin drawn line (the sprinkler map's corridors)
const BRASS := Color(0.98, 0.74, 0.27)
const BRASS_HI := Color(1.0, 0.85, 0.45)
const BRASS_DIM := Color(0.541, 0.416, 0.204)             # #8a6a34
const LABEL := Color(0.86, 0.66, 0.36)
const TEXT := Words.CREAM
const BODY := Color(0.88, 0.85, 0.79)
const SOFT := Color(0.76, 0.73, 0.69)
const DIM := Color(0.58, 0.55, 0.54)
const GREEN := Color(0.56, 0.90, 0.46)
const RED := Color(1.0, 0.45, 0.38)
const STEEL := Color(0.47, 0.74, 0.98)                 # a body's things
const ON_BRASS := Color(0.102, 0.071, 0.031)              # #1a1208 — text on a brass fill

## THE TYPE SCALE (px at the 1152 x 648 screen): a name, and everything else. 16 is only where `fit` has nothing bigger left.
const PX_NAME := MenuLook.TEXT         # a thing's name
const PX_BODY := MenuLook.SMALL       # everything else that is read over the live game
const PX_LABEL := MenuLook.SMALL



# ---------------------------------------------------------------------------------------------------------------------------------- type
## ONE FACE (round 83, the owner: "get it all looking uniform"): the menus' pixel face for every word of the game. `kind` still says what a word is FOR ("head", "label", "body", "menu").
static func font(_kind: String = "") -> Font:
	return MenuLook.FONT


## The biggest size (<= px) at which `s` fits in `width`; the face has only these sizes, and 16 is the last of them.
static func fit(f: Font, s: String, px: int, width: float) -> int:
	for size in [MenuLook.ENDING, MenuLook.HEAD, MenuLook.WORD, MenuLook.TEXT, MenuLook.SMALL]:
		if size <= px and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
			return size
	return 16


## Text on a baseline, shrunk to fit `width`. `align` is a HORIZONTAL_ALIGNMENT_*; the string is placed in [baseline.x, baseline.x + width].
static func text(ci: CanvasItem, kind: String, baseline: Vector2, s: String, px: int, col: Color, width: float, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f: Font = font(kind)
	Words.write(ci, f, baseline, s, fit(f, s, px, width), col, width, align)


## A Label of a PAGE (merchant, workbench, sprinkler map): the menus' face, in one of its sizes (MenuLook.TEXT / WORD / HEAD).
static func label(text: String, px: int, col: Color, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	MenuLook.label(l, px, col)
	l.add_theme_constant_override("line_spacing", -4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Cash or Scrap as the HUD shows it (the same picture, cut the same), to stand at `x` before a number: level with the middle of its digits, whatever the picture's own margins (owner, round 92: the note stood higher than the number).
static func coin(item_id: String, x: float, number: Label) -> TextureRect:
	var cut := AtlasTexture.new()
	cut.atlas = ItemData.get_texture(item_id)
	cut.region = Rect2(3.0, 9.0, 50.0, 40.0)                 # (HUD.CURRENCY_CUT)
	var t := TextureRect.new()
	t.texture = cut
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var inked := Rect2(ItemData.get_texture(item_id).get_image().get_used_rect())
	t.position = Vector2(x, roundf(digits_middle(number) - (inked.get_center().y - cut.region.position.y)))
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## How far down its parent the middle of a one-line label's digits is (a digit of the menus' face is 10 of its 16 rows tall, standing on the baseline).
static func digits_middle(l: Label) -> float:
	var f: Font = l.get_theme_font("font")
	var px: int = l.get_theme_font_size("font_size")
	var tall: float = f.get_height(px)
	return l.position.y + (maxf(l.size.y, tall) - tall) * 0.5 + f.get_ascent(px) - float(px) * (HouseLook.CAP * 0.5 if f == HouseLook.FONT else 0.3125)


## A RichTextLabel set up the same way: Barlow at the body size in the body colour, bold = Barlow Condensed. Colour a word with [color=#hex] (use the `hex` helper).
static func rich(px: int = PX_BODY, col: Color = BODY) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.scroll_active = false
	r.fit_content = true
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", font("body"))
	r.add_theme_font_override("bold_font", font("head"))
	r.add_theme_font_size_override("normal_font_size", px)
	r.add_theme_font_size_override("bold_font_size", px + 2)
	r.add_theme_color_override("default_color", col)
	Words.ink(r, px)
	return r


static func hex(c: Color) -> String:
	return c.to_html(false)


## The room goes dark behind a screen, darkest where the words are (round 76: this IS the page - no panel lies on it), and it stops clicks, because the game is paused behind it.
static func backdrop() -> TextureRect:
	var t := TextureRect.new()
	t.name = "Backdrop"
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(0.035, 0.025, 0.045, 0.94), Color(0.035, 0.025, 0.045, 0.92), Color(0.02, 0.012, 0.025, 0.84)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 1.0)
	gt.width = 256
	gt.height = 144
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	return t


static func fade(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


# ---------------------------------------------------------------------------------------------------------------------------------- frames
## What a small readout lies on: a soft shade with no edge.
static func panel(ci: CanvasItem, rect: Rect2, alpha: float = 1.0) -> void:
	Words.shade(ci, rect.grow(6.0), 0.72 * alpha)


## The one under the pointer, or the chosen one: a faint warm light behind it, no edge.
static func lit_row(ci: CanvasItem, rect: Rect2, k: float) -> void:
	if k <= 0.0:
		return
	var a := Color(BRASS.r, BRASS.g, BRASS.b, 0.20 * k)
	var b := Color(BRASS.r, BRASS.g, BRASS.b, 0.0)
	ci.draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]), PackedColorArray([a, b, b, a]))


# ---------------------------------------------------------------------------------------------------------------------------------- a thing, with a line round it
static var _shapes: Dictionary = {}

## A picture's own shape in white, so a line of any colour can be drawn round it. Made once per picture.
static func shape_of(tex: Texture2D) -> Texture2D:
	if _shapes.has(tex):
		return _shapes[tex]
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if img.get_pixel(x, y).a > 0.3 else 0.0))
	_shapes[tex] = ImageTexture.create_from_image(img)
	return _shapes[tex]


## An item's icon with a dark line round it, and outside that a second line in `ring` when it has one (in the hand, under the pointer, will craft).
static func thing(ci: CanvasItem, tex: Texture2D, centre: Vector2, side: float, tint: Color, ring: Color = Color(0, 0, 0, 0), line: Color = Words.INK) -> void:
	var at := Rect2((centre - Vector2(side, side) * 0.5).round(), Vector2(side, side))
	var sh := shape_of(tex)
	if ring.a > 0.0:
		for d in [Vector2(-4, 0), Vector2(4, 0), Vector2(0, -4), Vector2(0, 4), Vector2(-3, -3), Vector2(3, -3), Vector2(-3, 3), Vector2(3, 3)]:
			ci.draw_texture_rect(sh, Rect2(at.position + d, at.size), false, Color(ring.r, ring.g, ring.b, ring.a * tint.a))
	for d in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
		ci.draw_texture_rect(sh, Rect2(at.position + d, at.size), false, Color(line, tint.a))
	ci.draw_texture_rect(tex, at, false, tint)


const PIPS := 5
const PIP := 5.0
const EQUIP := preload("res://scripts/hud_equip_box.gd")

## What is left of a thing, as the five big pixels the hand's own icon has under it (hud_equip_box.gd), centred on `at`.
static func wear(ci: CanvasItem, at: Vector2, frac: float, a: float = 1.0) -> void:
	var n: int = clampi(ceili(frac * PIPS - 0.001), 1, PIPS)
	var col: Color = EQUIP.tint_for(frac).lightened(0.18)
	var x := roundf(at.x - (PIPS * (PIP + 2.0) - 2.0) * 0.5)
	for i in PIPS:
		var r := Rect2(x + i * (PIP + 2.0), roundf(at.y), PIP, PIP)
		ci.draw_rect(r.grow(2.0), Color(Words.INK, a))
		ci.draw_rect(r, fade(col if i < n else Color(0.17, 0.15, 0.19), a))


## Where a lifted thing was: its own shape, dark.
static func gap_left(ci: CanvasItem, inst, centre: Vector2, a: float) -> void:
	var tex: Texture2D = ItemData.get_texture(inst.item_id) if inst != null else null
	if tex != null:
		ci.draw_texture_rect(shape_of(tex), Rect2((centre - Vector2(SLOT_ICON, SLOT_ICON) * 0.5).round(), Vector2(SLOT_ICON, SLOT_ICON)), false, Color(Words.INK, 0.55 * a))


static var _pool: GradientTexture2D = null

## The dark the ring lies in: a pool that fades out, with no rim and no track.
static func ring_base(ci: CanvasItem, centre: Vector2, radius: float, t: float) -> void:
	if _pool == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.80, 1.0])
		g.colors = PackedColorArray([Color(0.03, 0.02, 0.035, 0.80), Color(0.03, 0.02, 0.035, 0.70), Color(0.03, 0.02, 0.035, 0.0)])
		_pool = GradientTexture2D.new()
		_pool.gradient = g
		_pool.fill = GradientTexture2D.FILL_RADIAL
		_pool.fill_from = Vector2(0.5, 0.5)
		_pool.fill_to = Vector2(1.0, 0.5)
		_pool.width = 256
		_pool.height = 256
	var r := radius * 1.06
	ci.draw_texture_rect(_pool, Rect2(centre - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, t))


## A triangle that says higher / lower (▲ / ▼), drawn — not a font glyph — so it is the same on every machine.
static func arrow(ci: CanvasItem, centre: Vector2, up: bool, col: Color, size: float = 4.0) -> void:
	var s := size
	if up:
		ci.draw_colored_polygon(PackedVector2Array([centre + Vector2(0, -s), centre + Vector2(s, s * 0.8), centre + Vector2(-s, s * 0.8)]), col)
	else:
		ci.draw_colored_polygon(PackedVector2Array([centre + Vector2(0, s), centre + Vector2(s, -s * 0.8), centre + Vector2(-s, -s * 0.8)]), col)


## A padlock, in big pixels (the locked slot).
static func padlock(ci: CanvasItem, pos: Vector2, col: Color) -> void:
	var p := 3.0
	for grown in [2.0, 0.0]:
		for b in [Rect2(-4, -1, 8, 6), Rect2(-3, -5, 6, 1), Rect2(-3, -4, 1, 3), Rect2(2, -4, 1, 3)]:
			var r := Rect2(pos.round() + b.position * p, b.size * p)
			ci.draw_rect(r.grow(grown), Color(Words.INK, col.a) if grown > 0.0 else col)
	ci.draw_rect(Rect2(pos.round() + Vector2(-1, 1) * p, Vector2(2, 2) * p), Color(Words.INK, col.a))


# ---------------------------------------------------------------------------------------------------------------------------------- a slot
const SLOT_ICON := 56.0

## One place in a ring: the thing itself with a dark line round it, its key number, a count, and what is left of it. An empty place is only its number.
## `o`: on (the pointer is on it), held (in hand), plan (-1 none / 0 will not work / 1 will — a craft being dragged over it), accent (the line round what is in hand), lit (round what is pointed at),
## t (open 0..1), num (key number or 0), pulse (0..1).
static func slot(ci: CanvasItem, rect: Rect2, inst, o: Dictionary) -> void:
	var t: float = o.get("t", 1.0)
	var on: bool = o.get("on", false)
	var held: bool = o.get("held", false)
	var plan: int = o.get("plan", -1)
	var num: int = o.get("num", 0)
	var c := rect.get_center().round()
	if inst == null:
		if num > 0:
			text(ci, "label", Vector2(rect.position.x, c.y + 7.0), str(num), 24, fade(TEXT if on else DIM, (1.0 if on else 0.75) * t), rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			ci.draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), fade(DIM, 0.6 * t))
		return
	var ring := Color(0, 0, 0, 0)
	if plan >= 0:
		ring = GREEN if plan > 0 else RED
		ring = ring.lerp(Color.WHITE, 0.25 * float(o.get("pulse", 0.0)))
	elif held:
		ring = o.get("accent", BRASS)
	elif on:
		ring = o.get("lit", TEXT)
	var tex: Texture2D = ItemData.get_texture(inst.item_id)
	var up := Vector2(0, -5) if on else Vector2.ZERO                       # lifted a little toward you
	if tex != null:
		var broken: bool = inst.is_depleted and inst.get_max_durability() > 0
		thing(ci, tex, c + up, SLOT_ICON, Color(0.62, 0.45, 0.45, t) if broken else Color(1, 1, 1, t), ring)
	if num > 0:
		text(ci, "label", Vector2(rect.position.x - 6.0, rect.position.y + 14.0), str(num), 24, fade(ring if held else TEXT, 0.9 * t), 24.0)
	var max_d: int = inst.get_max_durability()
	if max_d > 1 and not inst.is_depleted:
		wear(ci, Vector2(c.x, rect.end.y + 1.0), clampf(float(inst.current_durability) / float(max_d), 0.0, 1.0), t)
	if inst.count > 1:
		text(ci, "head", Vector2(rect.end.x - 40.0, rect.end.y), "x%d" % inst.count, 24, fade(TEXT, t), 44.0, HORIZONTAL_ALIGNMENT_RIGHT)
	if held:
		tab(ci, Vector2(c.x, rect.position.y - 9.0), "Held", ring, t)


## One word standing over a thing (HELD; whose body this is), centred on `at`.
static func tab(ci: CanvasItem, at: Vector2, word: String, col: Color, t: float = 1.0) -> Rect2:
	var w := font("label").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 14.0
	var r := Rect2(at - Vector2(w * 0.5, 9.0), Vector2(w, 18.0))
	text(ci, "label", Vector2(r.position.x + 1.0, r.end.y - 3.0), word, 24, fade(col, t), w, HORIZONTAL_ALIGNMENT_CENTER)
	return r


# ---------------------------------------------------------------------------------------------------------------------------------- the card in the middle
## The readout in the middle of a ring (owner round 48l, on two screenshots of the ring: "this text needs optimising. It's way too small and unreadable"): every size is from the type scale
## — a name 22, a figure 20, a note 18, a caption 16 — so the card is read at a glance from where the player sits; it WRAPS a long name onto a second line rather than shrinking it to nothing,
## and the ring is sized to leave it room (pack_wheel.RING_R; tests/lamp_test measures it never touches a slot).
const ROW_H := 23.0                  # a stat row
const INFO_PAD := 12.0
const INFO_W := 168.0                # a card of words
const INFO_W_ROWS := 212.0           # a card with stat rows: label | figure | the ▲ / ▼
const PX_INFO_TITLE := 24
const PX_INFO_NOTE := 24
const PX_INFO_WORD := 24
const PX_INFO_BIG := 32
const INFO_LINE_MIN := 16            # the smallest a line is ever shrunk to when even two lines will not hold it

## Which of an ItemCompare card's rows are worth a glance: the ones that differ from the weapon in hand first, then the usual three — at most `n`.
static func pick_rows(rows: Array, n: int = 3) -> Array:
	var order := ["Damage", "Durability", "Speed", "Reach", "Close hit", "Magazine", "Stamina"]
	var out: Array = []
	for r in rows:
		if String(r["delta"]) != "":
			out.append(r)
	for want in order:
		if out.size() >= n:
			break
		for r in rows:
			if String(r["label"]) == want and not out.has(r):
				out.append(r)
				break
	out = out.slice(0, n)
	var sorted: Array = []                      # keep the card's own order so the rows never shuffle between items
	for r in rows:
		if out.has(r):
			sorted.append(r)
	return sorted


## One stat row: the label soft, the value in the bright head face, then the ▲ / ▼ and the difference in green (better) or red (worse). Draws in [x, x + w]; `y` is the row's top, the
## row is `row_h` tall and `big` is the value's size (the label and the mark follow it).
static func row(ci: CanvasItem, x: float, y: float, w: float, r: Dictionary, t: float = 1.0, label_w: float = 52.0, big: int = 24, row_h: float = ROW_H) -> void:
	var base := y + row_h * 0.5 + float(big) * 0.33
	var k := 1.3
	text(ci, "body", Vector2(x, base), String(r["label"]), big, fade(SOFT, t), label_w)
	text(ci, "head", Vector2(x + label_w, base), String(r["text"]).replace(" /s", "").replace(" / ", "/"), big, fade(TEXT, t), 44.0 * k)
	var d: String = String(r.get("delta", ""))
	if d == "":
		return
	var tone := int(r.get("tone", 0))
	var col: Color = GREEN if tone > 0 else (RED if tone < 0 else DIM)
	var f := font("head")
	var num: String = d.substr(1).strip_edges()                    # "▲ +18" -> "+18"
	var nw := f.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	Words.write(ci, f, Vector2(x + w - nw, base), num, big, fade(col, t))
	arrow(ci, Vector2(x + w - nw - 3.0 - 3.5 * k, base - 4.0 * k - 1.0), d.begins_with("▲"), fade(col, t), 3.5 * k)


## `s` set in `width`: at `px` on one line if it fits, else on two lines (split at the space that balances them) at `px`, else shrunk — never below INFO_LINE_MIN — to the width.
## Returns {lines: PackedStringArray, px: int}. Pure (it reads the font's metrics only), so a card's size can be known before it is drawn.
static func wrap_two(kind: String, s: String, px: int, width: float) -> Dictionary:
	var f: Font = font(kind)
	if f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width:
		return {"lines": PackedStringArray([s]), "px": px}
	var best := -1
	var best_w := 1.0e9
	for i in range(s.length()):
		if s[i] != " ":
			continue
		var w1 := f.get_string_size(s.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var w2 := f.get_string_size(s.substr(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if maxf(w1, w2) < best_w:
			best_w = maxf(w1, w2)
			best = i
	if best >= 0 and best_w <= width:
		return {"lines": PackedStringArray([s.substr(0, best), s.substr(best + 1)]), "px": px}
	var small := maxi(INFO_LINE_MIN, fit(f, s, px, width))
	if best >= 0:
		var two := wrap_two(kind, s, maxi(INFO_LINE_MIN, px - 8), width) if px - 8 >= INFO_LINE_MIN else {}
		if not two.is_empty() and (two["lines"] as PackedStringArray).size() == 2:
			return two
	return {"lines": PackedStringArray([s]), "px": small}


static func _line_h(px: int) -> float:
	return float(px) * 0.95


## The info card in the middle of a ring (and the heart of any small readout). `info_size` is its size for `lines` (pure); `info` draws it, centred. `lines`:
##   {"title": s, "col"?}   the item's name, the bright head face (two lines if long)       {"word": s, "col"?}  one letter-spaced caption word (CRAFT, LOCKED…)
##   {"big": s, "col"?}     one large word (DROP)                                           {"note": s, "col"?}  a short plain line (two if long)
##   {"row": true, label, text, delta, tone}   a stat row
## Returns its rect. A card with a stat row is wider so the row has room.
static func _inner_w(lines: Array) -> float:
	for l in lines:
		if l.has("row"):
			return INFO_W_ROWS - 2.0 * INFO_PAD
	return INFO_W - 2.0 * INFO_PAD


static func _line_block(l: Dictionary, inner: float) -> Dictionary:
	if l.has("title"):
		var w := wrap_two("head", String(l["title"]), PX_INFO_TITLE, inner)
		return {"kind": "head", "w": w, "col": l.get("col", TEXT), "gap": 4.0}
	if l.has("note"):
		var w2 := wrap_two("body", String(l["note"]), PX_INFO_NOTE, inner)
		return {"kind": "body", "w": w2, "col": l.get("col", SOFT), "gap": 2.0}
	return {}


static func info_size(lines: Array) -> Vector2:
	var inner := _inner_w(lines)
	var h := 2.0 * INFO_PAD - 2.0
	for l in lines:
		if l.has("row"):
			h += ROW_H
		elif l.has("big"):
			h += 38.0
		elif l.has("word"):
			h += 24.0
		else:
			var b := _line_block(l, inner)
			h += _line_h(int(b["w"]["px"])) * float((b["w"]["lines"] as PackedStringArray).size()) + float(b["gap"])
	return Vector2(INFO_W_ROWS if inner > INFO_W - 2.0 * INFO_PAD else INFO_W, maxf(h, 44.0))


static func info(ci: CanvasItem, centre: Vector2, lines: Array, t: float = 1.0) -> Rect2:
	var sz := info_size(lines)
	var rect := Rect2((centre - sz * 0.5).round(), sz)
	var inner := sz.x - 2.0 * INFO_PAD
	var x := rect.position.x + INFO_PAD
	var y := rect.position.y + INFO_PAD - 1.0
	for l in lines:
		if l.has("row"):
			row(ci, x, y, inner, l, t, 98.0, 24, ROW_H)
			y += ROW_H
		elif l.has("big"):
			text(ci, "head", Vector2(x, y + 29.0), MenuLook.said(String(l["big"])), PX_INFO_BIG, fade(l.get("col", TEXT), t), inner, HORIZONTAL_ALIGNMENT_CENTER)
			y += 38.0
		elif l.has("word"):
			text(ci, "label", Vector2(x, y + 17.0), MenuLook.said(String(l["word"])), PX_INFO_WORD, fade(l.get("col", LABEL), t), inner, HORIZONTAL_ALIGNMENT_CENTER)
			y += 24.0
		else:
			var b := _line_block(l, inner)
			var px: int = int(b["w"]["px"])
			for ln in (b["w"]["lines"] as PackedStringArray):
				text(ci, String(b["kind"]), Vector2(x, y + float(px) * 0.78), String(ln), px, fade(b["col"], t), inner, HORIZONTAL_ALIGNMENT_CENTER)
				y += _line_h(px)
			y += float(b["gap"])
	return rect


## The right-click menu: one word a row on a soft shade, the one under the pointer bright with the small pointer beside it (a drop in red). `rows`: [[label, action]]. `hot` = that row or -1.
static func menu(ci: CanvasItem, pos: Vector2, w: float, row_h: float, rows: Array, hot: int) -> void:
	panel(ci, Rect2(pos, Vector2(w, row_h * float(rows.size()) + 8.0)), 1.25)
	for i in range(rows.size()):
		var y := pos.y + 4.0 + row_h * float(i)
		var col: Color = RED if String(rows[i][1]) == "drop" else BRASS_HI
		if i == hot:
			col = col.lerp(Color.WHITE, 0.6)
			Words.pointer(ci, Vector2(pos.x + 15.0, y + row_h * 0.5), col, 2.0)
		text(ci, "label", Vector2(pos.x + 22.0, y + row_h - 6.0), MenuLook.said(String(rows[i][0]).to_upper()), 24, col, w - 28.0)


## What the middle of a ring says about an item under the pointer: its name, then the few numbers that matter — a weapon's (set against the one in hand when it is another weapon:
## the rows that differ come first), a single short line for anything else, one word when it is broken. Both rings read this, so a thing reads the same on either.
static func item_lines(inst) -> Array:
	var tip: Dictionary = HUD.item_tip_content(inst)
	var kt: String = String(tip.get("key_target", ""))
	if kt != "":                                  # a key: its name, then WHERE it opens — floor and flat in full — or that nothing takes it any more
		var kl: Array = [{"title": WorldState.key_name(kt)}, {"note": WorldState.key_where(kt)}]
		if WorldState.key_is_dead(kt):
			kl.append({"word": "NO CABINET", "col": RED})
		return kl
	var lines: Array = [{"title": String(tip["title"]), "col": BRASS_HI if bool(tip.get("legendary", false)) else TEXT}]
	var cmp: Dictionary = ItemCompare.card(inst, ItemCompare.held_weapon())
	if not cmp.is_empty():
		for r in pick_rows(cmp["rows"], 3):
			var rr: Dictionary = r.duplicate()
			rr["row"] = true
			lines.append(rr)
	if bool(tip.get("broken", false)):
		lines.append({"word": "BROKEN", "col": RED})
	if cmp.is_empty():
		for s in tip["stats"]:                     # the first short fact: "Heals 2", "40 in notes", "6 rounds" — the long sentences are the tooltip's
			var str_s := String(s)
			if str_s.length() <= 16 and str_s != inst.tier_label() and not str_s.begins_with("BROKEN"):
				lines.append({"note": str_s})
				break
	return lines


## What an item IS, in one word, for a panel's small caption: a weapon's kind, else the first flag that fits, else FOUND.
static func kind_word(d: Dictionary) -> String:
	var wk: String = ItemCompare.weapon_kind(d)
	if wk != "":
		# "bat" is the combat table's name for the whole blunt family — a hammer is not a bat
		return {"bat": "BLUNT", "knife": "BLADE", "sword": "BLADE", "gun": "GUN"}.get(wk, wk.to_upper())
	for pair in [["is_key", "KEY"], ["is_ammo", "AMMO"], ["is_money", "CASH"], ["is_scrap", "SCRAP"], ["is_molotov", "FIRE"], ["is_throwable", "THROWN"],
			["is_health_item", "MEDICAL"], ["is_speed_boost", "MEDICAL"], ["is_junk", "JUNK"], ["is_extinguisher", "TOOL"], ["is_tool", "TOOL"], ["is_fuse", "TOOL"]]:
		if d.get(pair[0], false):
			return String(pair[1])
	return "FOUND"
