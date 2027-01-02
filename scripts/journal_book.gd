class_name JournalBook
extends Control

## THE JOURNAL AS A BOOK (round 95, the owner's third mock-up, "much better"): a well-used exercise book lying open over the paused game, its leaves bowed up from the spine, the
## tabs stuck to leaves further in. It knows nothing of what is written: character_panel.gd clears a leaf and lays labels, photographs and drawings on it.
##   * a leaf is drawn FLAT in its own viewport (528 x 540) and shown through a shader that lifts each column by whole pixels, shades the fold and frays the edge. It is drawn once a change, not
##     once a frame (`redraw`), and at the window's own scale, so its letters are as sharp as the game's;
##   * what can be pointed at is a SPOT ({id, side, rect, press}) in the leaf's own flat px. `spot_at` undoes the bow. Mouse, finger, keys and pad all go through the same list;
##   * the SLIP is a scrap of paper laid beside a spot with what is known about it.

signal tab_picked(i: int)
signal closed
signal spot_lit(id: String)
signal spot_pressed(id: String)

const PW := 528.0
const PH := 540.0
const TOP := 74.0                      # where a leaf's top edge would lie if the book were flat
const SPINE := 576.0
const IN := 46.0                       # a leaf's margin
const TAB_X := 72.0                    # the tabs: all over the left leaf
const TAB_PAD := 30.0
const TAB_GAP := 8.0
const TABS := ["You", "Quests", "Map", "Codex"]
const TAB_SHUT := Color(0.60, 0.53, 0.42)          # the same paper, gone brown; the open one is the leaf's own
const PHOTO := Color(0.196, 0.247, 0.365)
const CLOSE := Rect2(960, 4, 120, 52)
const SHADER := """shader_type canvas_item;
uniform float side; uniform float w; uniform float h;
void fragment() {
	float u = side < 0.5 ? 1.0 - UV.x : UV.x;
	float up = floor(34.0 * (1.0 - exp(-u * 13.0)) * (1.0 - 0.80 * u * u) + 0.5);
	float y = UV.y * (h + 40.0) - (40.0 - up);
	vec4 c = texture(TEXTURE, vec2(UV.x, y / h));
	float fold = exp(-u * 15.0) * 0.50 + exp(-u * 4.5) * 0.10;
	float sheen = exp(-pow((u - 0.30) / 0.16, 2.0)) * 0.045;
	c.rgb *= 1.0 - fold - smoothstep(0.80, 1.0, u) * 0.07;
	c.rgb += sheen;
	float wob = 2.0 + 1.6 * sin(UV.x * 61.0 + side * 3.0) + 1.3 * sin(UV.x * 143.0) + 1.0 * sin(UV.x * 307.0);
	float wox = 2.0 + 1.6 * sin(y * 0.09) + 1.4 * sin(y * 0.23 + side) + 1.0 * sin(y * 0.61);
	COLOR = (y < wob * 0.5 || y > h - wob || (1.0 - u) * w < wox) ? vec4(0.0) : c;
}"""

var tab: int = 0
var look: int = 0                      # which page's stains are on the paper
var leaf: Array = []                   # the two flat leaves, what is on a page is their child
var views: Array = []
var spots: Array = []                  # [{id, side, rect, press: bool}]
var lit: String = ""
var under: Control
var over: Control
var slip: Control


static func bow(u: float) -> float:       # how far a leaf stands up, from the spine (0) to its outer edge (1)
	return 34.0 * (1.0 - exp(-u * 13.0)) * (1.0 - 0.80 * u * u)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	under = Control.new()
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(under)
	under.draw.connect(_book.bind(under))
	for side in 2:
		var v := SubViewport.new()
		v.transparent_bg = true
		v.msaa_2d = Viewport.MSAA_4X
		v.size = Vector2i(int(PW), int(PH))
		v.size_2d_override = Vector2i(int(PW), int(PH))
		v.size_2d_override_stretch = true
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		v.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		add_child(v)
		views.append(v)
		var root := Control.new()
		root.size = Vector2(PW, PH)
		v.add_child(root)
		leaf.append(root)
		root.draw.connect(_paper.bind(root, side))
		var show := TextureRect.new()
		show.texture = v.get_texture()
		show.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		show.mouse_filter = Control.MOUSE_FILTER_IGNORE
		show.position = Vector2(SPINE - PW if side == 0 else SPINE, TOP - 40)
		show.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		show.stretch_mode = TextureRect.STRETCH_SCALE
		show.size = Vector2(PW, PH + 40)
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = SHADER
		m.set_shader_parameter("side", float(side))
		m.set_shader_parameter("w", PW)
		m.set_shader_parameter("h", PH)
		show.material = m
		add_child(show)
	over = Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(over)
	over.draw.connect(_ribbon.bind(over))
	slip = Control.new()
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(slip)


## Everything on both leaves is taken off; the page then lays its own and calls `redraw`.
func clear(tab_now: int) -> void:
	tab = tab_now
	look = tab_now
	spots.clear()
	hide_slip()
	for l in leaf:
		for c in l.get_children():
			l.remove_child(c)
			c.queue_free()
		l.queue_redraw()
	under.queue_redraw()


func redraw() -> void:
	var k := clampf(get_viewport().get_stretch_transform().get_scale().x if is_inside_tree() else 1.0, 1.0, 3.0)
	for v in views:
		v.size = Vector2i(roundi(PW * k), roundi(PH * k))
		v.render_target_update_mode = SubViewport.UPDATE_ONCE


# ---- what can be pointed at
func add_spot(id: String, side: int, rect: Rect2, press := true) -> void:
	spots.append({"id": id, "side": side, "rect": rect, "press": press})


## Flat leaf px -> the screen, and back (the bow undone).
static func to_screen(side: int, p: Vector2) -> Vector2:
	var u := (1.0 - p.x / PW) if side == 0 else p.x / PW
	return Vector2((SPINE - PW if side == 0 else SPINE) + p.x, TOP + p.y - roundf(bow(clampf(u, 0.0, 1.0))))


static func to_leaf(at: Vector2) -> Array:
	var side := 0 if at.x < SPINE else 1
	var x := at.x - (SPINE - PW if side == 0 else SPINE)
	var u := (1.0 - x / PW) if side == 0 else x / PW
	return [side, Vector2(x, at.y - TOP + roundf(bow(clampf(u, 0.0, 1.0))))]


func spot(id: String) -> Dictionary:
	for s in spots:
		if s["id"] == id:
			return s
	return {}


func spot_at(at: Vector2) -> String:
	var l := to_leaf(at)
	for k in range(spots.size() - 1, -1, -1):                    # the last laid is on top
		if spots[k]["side"] == l[0] and (spots[k]["rect"] as Rect2).has_point(l[1]):
			return spots[k]["id"]
	return ""


## The nearest spot that way from the one lit ("" = there is none).
func spot_beside(id: String, dir: Vector2) -> String:
	var from := spot(id)
	if from.is_empty():
		return str(spots[0]["id"]) if not spots.is_empty() else ""
	var c := to_screen(from["side"], (from["rect"] as Rect2).get_center())
	var best := ""
	var least := 1e9
	for s in spots:
		if s["id"] == id:
			continue
		var d := to_screen(s["side"], (s["rect"] as Rect2).get_center()) - c
		var along := d.dot(dir)
		if along < 6.0:
			continue
		var cost := along + absf(d.dot(dir.orthogonal())) * 2.5
		if cost < least:
			least = cost
			best = s["id"]
	return best


func light(id: String) -> void:
	if id == lit:
		return
	lit = id
	hide_slip()
	spot_lit.emit(id)


static func tab_rect(i: int) -> Rect2:
	var x := TAB_X
	for k in i:
		x += HouseLook.wide(TABS[k], 36) + TAB_PAD + TAB_GAP
	var w: float = HouseLook.wide(TABS[i], 36) + TAB_PAD
	return Rect2(x, TOP - bow((SPINE - x - w * 0.5) / PW) - 40.0, w, 46.0)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var id := spot_at(e.position)
		if id != "":
			light(id)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if id != "" or _tab_at(e.position) >= 0 or CLOSE.has_point(e.position) else Control.CURSOR_ARROW
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var k := _tab_at(e.position)
		if k >= 0:
			tab_picked.emit(k)
			return
		var id := spot_at(e.position)
		if id != "":
			light(id)
			spot_pressed.emit(id)
		elif CLOSE.has_point(e.position) or not Rect2(SPINE - PW - 30, 20, PW * 2 + 60, 628).has_point(e.position):
			closed.emit()                                             # the word, or anywhere off the book
		else:
			light("")


func _tab_at(at: Vector2) -> int:
	for i in TABS.size():
		if tab_rect(i).grow_individual(3, 6, 3, 0).has_point(at):
			return i
	return -1


# ---- the slip of paper beside a spot
## `lines`: [[words, colour]]; `pics`: item ids drawn in a row under them.
func show_slip(id: String, title: String, lines: Array, pics: Array = []) -> void:
	hide_slip()
	var s := spot(id)
	if s.is_empty():
		return
	var w := HouseLook.wide(title, 36)
	for l in lines:
		w = maxf(w, HouseLook.wide(str(l[0])))
	w = clampf(maxf(w, pics.size() * 52.0) + 36.0, 150.0, 450.0)
	var y := 56.0
	var laid := []
	for l in lines:
		laid.append([l, y])
		y += HouseLook.lines_of(str(l[0]), w - 32.0) * HouseLook.LINE
	var pics_y := y
	if not pics.is_empty():
		y += 52.0
	var size_ := Vector2(w, y + 12.0)
	var r: Rect2 = s["rect"]
	r.size.x = minf(r.size.x, 60.0)                                  # (a floor nobody has seen is one wide spot: the slip lies by its number)
	var at := to_screen(s["side"], r.get_center())
	var pos := Vector2(at.x + r.size.x * 0.5 + 16.0, at.y - size_.y * 0.5)
	if pos.x + size_.x > 1120.0:
		pos.x = at.x - r.size.x * 0.5 - 16.0 - size_.x
	pos = Vector2(clampf(pos.x, 20.0, 1132.0 - size_.x), clampf(pos.y, 14.0, 634.0 - size_.y)).round()
	slip.position = pos
	slip.set_meta("words", [title] + lines.map(func(l): return str(l[0])))
	var mark := Control.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slip.add_child(mark)
	mark.draw.connect(func(): Pencil.ring(mark, at - pos, r.size.x * 0.5 + 8.0, r.size.y * 0.5 + 6.0, 3))
	var back := Control.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	slip.add_child(back)
	back.draw.connect(func():
		var e := PackedVector2Array()                                   # torn off along the bottom
		e.append_array([Vector2(0, 0), Vector2(size_.x, 0), Vector2(size_.x, size_.y)])
		var x := size_.x
		var i := 0
		while x > 7.0:
			x -= 7.0
			i += 1
			e.append(Vector2(x, size_.y + [0.0, 3.0, -2.0, 4.0, 1.0][i % 5]))
		e.append(Vector2(0, size_.y))
		var sh := PackedVector2Array()
		for p in e:
			sh.append(p + Vector2(5, 7))
		back.draw_colored_polygon(sh, Color(0, 0, 0, 0.32))
		back.draw_colored_polygon(e, Color(0.965, 0.935, 0.845))
		for q in pics.size():
			var tex := ItemData.get_texture(str(pics[q]))
			if tex != null:
				var a := HouseLook.art_of(tex)
				var z := 2.0 if maxf(a.size.x, a.size.y) <= 24.0 else 1.0
				back.draw_texture_rect(tex, Rect2((Vector2(16 + q * 52 + 24, pics_y + 24) - a.get_center() * z).round(), tex.get_size() * z), false))
	var head := HouseLook.label(title, 36, Pencil.INK)
	head.position = Vector2(16, 6)
	slip.add_child(head)
	for l in laid:
		var b := HouseLook.label(str(l[0][0]), 24, l[0][1], w - 32.0)
		b.position = Vector2(16, l[1])
		slip.add_child(b)


func hide_slip() -> void:
	slip.set_meta("words", [])
	for c in slip.get_children():
		slip.remove_child(c)
		c.queue_free()


# ---- what is laid on a leaf
func words(side: int, s: String, at: Vector2, px := 24, col := Pencil.INK, w := 0.0) -> Label:
	var l := HouseLook.label(s, px, col, w)
	l.position = at.round()
	leaf[side].add_child(l)
	return l


func middle(side: int, s: String, x: float, y: float, col := Pencil.INK, px := 24) -> Label:
	return words(side, s, Vector2(x - HouseLook.wide(s, px) * 0.5, y), px, col)


## `f` draws on the node it is given.
func on(side: int, f: Callable) -> Control:
	var n := Control.new()
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	leaf[side].add_child(n)
	n.draw.connect(f.bind(n))
	return n


func under_line(side: int, x: float, y: float, w: float, col := Pencil.RUST) -> void:
	on(side, func(n): Pencil.pen(n, [Vector2(x, y), Vector2(x + w, y - 2)], col, 3.0, int(x + y)))


## A word that does something: rust, underlined while you are on it.
func link(side: int, id: String, s: String, right: float, y: float) -> void:
	var w := HouseLook.wide(s, 36)
	words(side, s, Vector2(right - w, y), 36, Pencil.RUST)
	if lit == id:
		under_line(side, right - w - 2, y + 44, w + 4)
	add_spot(id, side, Rect2(right - w - 12, y - 4, w + 24, 54))


## A photograph stuck in: `k` game px to the pixel, `tape` 0 none, 1 a strip, 2 two corners, 3 a paper clip.
func photo(side: int, tex: Texture2D, c: Vector2, size_: Vector2, k: float, deg: float, lit_ := false, tint := Color.WHITE, tape := 1) -> void:
	if tex == null:
		return
	var n := on(side, func(n):
		var r := Rect2(-size_ * 0.5, size_)
		n.draw_rect(Rect2(r.position + Vector2(5, 7), r.size), Color(0.15, 0.10, 0.05, 0.28))
		n.draw_rect(r, Color(0.945, 0.915, 0.83)); n.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 2), Vector2(r.size.x, 2)), Color(0.78, 0.74, 0.66))
		var i := r.grow(-9); i.size.y -= 8
		n.draw_rect(i, HouseLook.SALMON if lit_ else PHOTO)
		n.draw_rect(Rect2(i.position, Vector2(i.size.x, i.size.y * 0.45)), Color(1, 1, 1, 0.05))
		var a := HouseLook.art_of(tex)
		var at := i.get_center() - a.get_center() * k
		at.y = i.end.y - a.end.y * k
		n.draw_texture_rect(tex, Rect2(at, tex.get_size() * k), false, tint)
		n.draw_line(i.position + Vector2(0, i.size.y * 0.26), i.position + Vector2(i.size.x * 0.24, 0), Color(1, 0.97, 0.88, 0.42), 2.0, true)
		n.draw_line(i.end - Vector2(i.size.x * 0.34, 0), i.end - Vector2(0, i.size.y * 0.20), Color(1, 0.97, 0.88, 0.30), 1.6, true)
		for q in 7: n.draw_rect(Rect2(i.position + Vector2(fposmod(q * 53.7 + c.x, i.size.x - 8), fposmod(q * 91.3 + c.y, i.size.y - 4)), Vector2(3 + q % 4, 1.5)), Color(1, 0.97, 0.88, 0.30))
		if tape == 1: Pencil.strip(n, Vector2(0, r.position.y + 1), 62, -4.0)
		elif tape == 2: Pencil.strip(n, r.position + Vector2(10, 8), 58, -42.0); Pencil.strip(n, Vector2(r.end.x - 10, r.position.y + 8), 58, 40.0)
		elif tape == 3: Pencil.clip(n, Vector2(r.end.x - 48, r.position.y - 16)))
	n.position = c.round()
	n.rotation_degrees = deg


## Cut out and stuck straight on the leaf.
func thing(side: int, tex: Texture2D, c: Vector2, k: float, deg := 0.0) -> void:
	if tex == null:
		return
	var n := on(side, func(n):
		var a := HouseLook.art_of(tex)
		var r := Rect2((-a.get_center() * k).round(), tex.get_size() * k)
		n.draw_texture_rect(tex, Rect2(r.position + Vector2(k, k), r.size), false, Color(0.15, 0.10, 0.05, 0.30))
		n.draw_texture_rect(tex, r, false))
	n.position = c.round()
	n.rotation_degrees = deg


# ---- the book itself
static func edge(side: int, dx: float, dy: float) -> PackedVector2Array:        # a leaf's outline, bowed, pushed out by dx and down by dy
	var s := -1.0 if side == 0 else 1.0
	var out := PackedVector2Array()
	for i in 45: out.append(Vector2(SPINE + s * (PW + dx) * i / 44.0, TOP + dy - bow(i / 44.0)))
	for i in range(44, -1, -1): out.append(Vector2(SPINE + s * (PW + dx) * i / 44.0, TOP + PH + dy - bow(i / 44.0)))
	return out


func _book(n: Control) -> void:
	var navy: Color = HouseLook.GROUNDS["navy"][1]
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		for q in [[30.0, 30.0, Color(0, 0, 0, 0.35)], [24.0, 20.0, navy.darkened(0.45)], [22.0, 15.0, navy], [18.0, 12.0, navy.lightened(0.10)], [17.0, 12.0, navy]]:
			n.draw_colored_polygon(edge(side, q[0], q[1]), q[2])
		var x := 0.0
		for k in range(6, 0, -1):                                    # the leaves beneath
			var e := edge(side, k * 2.4, k * 2.6)
			n.draw_colored_polygon(e, Pencil.PAPER.darkened(0.10 + 0.05 * (k % 3)))
			n.draw_polyline(e.slice(44), Pencil.PAPER.darkened(0.42), 1.0, true)
	for i in TABS.size():                                             # the tabs, stuck to leaves further in
		var r := tab_rect(i)
		var open := i == tab
		var y := r.position.y - (4.0 if open else 0.0)
		var u := (SPINE - r.get_center().x) / PW
		var lean := (bow(u + 0.02) - bow(u - 0.02)) * 1.2
		for q in [[Vector2(3, 0), Color(0, 0, 0, 0.3)], [Vector2.ZERO, Pencil.PAPER if open else TAB_SHUT.darkened(0.05 * (i % 2))]]:
			var o: Vector2 = Vector2(r.position.x, y) + q[0]
			n.draw_colored_polygon(PackedVector2Array([o + Vector2(0, 66), o + Vector2(0, 8 + lean), o + Vector2(8, lean), o + Vector2(r.size.x - 8, -lean), o + Vector2(r.size.x, 8 - lean), o + Vector2(r.size.x, 66)]), q[1])
		HouseLook.write(n, Vector2(r.position.x + TAB_PAD * 0.5, y + 34), TABS[i], Pencil.INK if open else Color(0.17, 0.15, 0.16), 400, 36)
	HouseLook.write(n, Vector2(1064 - HouseLook.wide("Close", 36), 40), "Close", HouseLook.CHALK, 300, 36)


func _paper(n: Control, side: int) -> void:
	var pg := look
	n.draw_rect(Rect2(0, 0, PW, PH), Pencil.PAPER)
	var rng := RandomNumberGenerator.new(); rng.seed = 30 + side + pg * 10
	var outx := PW if side == 1 else 0.0
	for i in 16:                                                     # years of thumbs: the edges have gone brown
		var a := 0.030 * (1.0 - i / 16.0)
		for e in [Rect2(0, 0, PW, 4 + i * 3), Rect2(0, PH - 6 - i * 4, PW, 6 + i * 4), Rect2(outx - (6 + i * 4 if side == 1 else 0), 0, 6 + i * 4, PH)]: n.draw_rect(e, Color(0.42, 0.25, 0.08, a))
	for i in 260: n.draw_rect(Rect2(2 * rng.randi_range(0, 264), 2 * rng.randi_range(0, 270), 2 * rng.randi_range(1, 6), 2), Color(0.42, 0.28, 0.12, rng.randf_range(0.03, 0.13)))
	for i in 9: blotch(n, Vector2(rng.randf_range(0, PW), rng.randf_range(0, PH)), rng.randf_range(20, 80), Color(0.50, 0.33, 0.12, 0.035), rng)
	for y in range(64, 530, 32): n.draw_line(Vector2(0, y), Vector2(PW, y), Color(0.28, 0.42, 0.60, 0.13), 2.0)      # an exercise book's lines
	# where it has been folded in a pocket
	for q in [[Vector2(0, 262 + side * 9), Vector2(PW, 270 - side * 6)], [Vector2(outx, 120 + pg * 30), Vector2(absf(outx - 130), 0)]]:
		n.draw_line(q[0], q[1], Color(0.30, 0.18, 0.08, 0.20), 2.0, true); n.draw_line(q[0] + Vector2(0, 2), q[1] + Vector2(0, 2), Color(1, 0.98, 0.90, 0.40), 2.0, true)
	# marks that lie only where nothing is ever written: the outer corners, the edges (a word or a door is never under one)
	if side == (pg + 1) % 2: damp(n, Vector2(outx, PH), 90.0, rng)
	if side == 0:
		if pg != 2: thumb(n, Vector2(14, [440, 262, 0, 262][pg]), 1.1, -0.5, rng)
		if pg == 0: thumb(n, Vector2(9, 490), 0.9, -0.2, rng)
	else:
		thumb(n, Vector2(PW - 14, [214, 180, 236, 196][pg]), 1.1, 0.5, rng)
		for i in 7:
			var at := Vector2(PW - 16, [262, 232, 292, 250][pg]) + Vector2(rng.randfn(0, 8), rng.randfn(0, 22))
			var z := rng.randf_range(1.5, 4.0)
			n.draw_circle(at, z, Color(0.47, 0.07, 0.06, 0.80), true, -1.0, true)


func blotch(n: Control, c: Vector2, z: float, col: Color, rng: RandomNumberGenerator) -> void:
	for k in 3:
		var pts := PackedVector2Array(); var o := rng.randf() * 6.0
		for i in 26: pts.append(c + Vector2.RIGHT.rotated(TAU * i / 26.0) * z * (1.0 - k * 0.13) * (1.0 + 0.13 * sin(i * 0.9 + o) + 0.07 * sin(i * 2.3 + o)))
		n.draw_colored_polygon(pts, col)


func damp(n: Control, c: Vector2, z: float, rng: RandomNumberGenerator) -> void:            # got wet once: a tide line
	blotch(n, c, z, Color(0.46, 0.30, 0.10, 0.07), rng)
	var pts := PackedVector2Array(); var o := rng.randf() * 6.0
	for i in 61: pts.append(c + Vector2.RIGHT.rotated(TAU * i / 60.0) * z * (1.04 + 0.10 * sin(i * 0.42 + o) + 0.05 * sin(i * 1.1 + o)))
	n.draw_polyline(pts, Color(0.42, 0.25, 0.08, 0.30), 3.0, true)


func thumb(n: Control, c: Vector2, k: float, rot: float, rng: RandomNumberGenerator) -> void:      # a print, its ridges and the smear it was dragged into
	n.draw_set_transform(c, rot, Vector2(k, k))
	var red := Color(0.50, 0.08, 0.07)
	var pts := PackedVector2Array()
	for i in 30: pts.append(Vector2(cos(TAU * i / 30.0) * 17.0, sin(TAU * i / 30.0) * 24.0) * (1.0 + 0.05 * sin(i * 1.7)))
	n.draw_colored_polygon(pts, Color(red, 0.32))
	for g in 6:
		var a := rng.randf_range(2.6, 3.6)
		while a < 9.2:
			var b := a + rng.randf_range(0.5, 1.9); var arc := PackedVector2Array()
			for i in 10:
				var z := lerpf(a, b, i / 9.0); arc.append(Vector2(cos(z) * (2.2 + g * 2.9), 3.0 + sin(z) * (3.0 + g * 4.0)))
			n.draw_polyline(arc, Color(red, rng.randf_range(0.5, 0.95)), 1.7, true); a = b + rng.randf_range(0.10, 0.35)
	for i in 9: n.draw_line(Vector2(-12 + i * 3, 20 + rng.randf() * 6), Vector2(-15 + i * 3.4, 30 + rng.randf() * 26), Color(red, rng.randf_range(0.12, 0.40)), 2.4, true)
	n.draw_set_transform(Vector2.ZERO)


func _ribbon(n: Control) -> void:
	var pts := [Vector2(573, 58), Vector2(579, 200), Vector2(574, 400), Vector2(584, 560), Vector2(596, 640)]
	var l := PackedVector2Array(); var r := PackedVector2Array()
	for i in 41:
		var f := i / 40.0 * 4.0; var k := mini(int(f), 3)
		var a: Vector2 = (pts[k] as Vector2).cubic_interpolate(pts[k + 1], pts[maxi(k - 1, 0)], pts[mini(k + 2, 4)], f - k)
		l.append(a - Vector2(7, 0)); r.append(a + Vector2(7, 0))
	r.reverse(); var shp := PackedVector2Array(l); shp.append_array(r)
	var sd := PackedVector2Array(); for q in shp: sd.append(q + Vector2(5, 4))
	n.draw_colored_polygon(sd, Color(0, 0, 0, 0.22)); n.draw_colored_polygon(shp, Color(0.78, 0.33, 0.27))
	n.draw_polyline(l, Color(0.90, 0.50, 0.42), 2.0, true)
	n.draw_set_transform(Vector2(1106, 372), deg_to_rad(8.0))           # the pencil it is written with, chewed
	n.draw_rect(Rect2(-3, 8, 16, 214), Color(0, 0, 0, 0.30))
	var body := Color(0.86, 0.62, 0.16)
	for q in [[-8, 0, 5, 1.0], [-3, 0, 7, 1.18], [4, 0, 4, 0.78]]: n.draw_rect(Rect2(q[0], 22, q[2], 170), Color(body.r * q[3], body.g * q[3], body.b * q[3]))
	n.draw_rect(Rect2(-8, 190, 16, 14), Color(0.62, 0.66, 0.68)); n.draw_rect(Rect2(-8, 194, 16, 2), Color(0.42, 0.45, 0.48)); n.draw_rect(Rect2(-8, 200, 16, 2), Color(0.42, 0.45, 0.48))
	n.draw_rect(Rect2(-7, 204, 14, 13), Color(0.80, 0.45, 0.42)); n.draw_rect(Rect2(-7, 212, 9, 5), Color(0.52, 0.30, 0.30))
	n.draw_colored_polygon(PackedVector2Array([Vector2(-8, 23), Vector2(-3, 20), Vector2(4, 23), Vector2(8, 20), Vector2(2, 2), Vector2(-2, 2)]), Color(0.90, 0.76, 0.55))
	n.draw_colored_polygon(PackedVector2Array([Vector2(-3, 6), Vector2(3, 6), Vector2(1, -3), Vector2(-1, -3)]), Color(0.14, 0.15, 0.20))
	for q in [[-8, 168, 5, 3], [2, 160, 5, 3], [-5, 178, 6, 3], [3, 150, 4, 2]]: n.draw_rect(Rect2(q[0], q[1], q[2], q[3]), Color(0.55, 0.36, 0.10))
	n.draw_set_transform(Vector2.ZERO)
