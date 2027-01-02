class_name Pencil
extends RefCounted

## WHAT THE JOURNAL IS DRAWN WITH (round 95; the owner: the map "should look like it's being filled in by pencil or pen"). Every stroke goes over its line twice and misses a little, always the
## same way (`sd` seeds it), on any CanvasItem. scripts/journal_book.gd is the book, scripts/building_map.gd draws the building with these.

const INK := Color(0.10, 0.14, 0.25)
const SOFT := Color(0.29, 0.33, 0.45)
const RUST := Color(0.70, 0.25, 0.19)
const LEAF := Color(0.13, 0.44, 0.32)
const BLUE := Color(0.13, 0.28, 0.66)
const WOOD := Color(0.50, 0.30, 0.13)
const PAPER := Color(0.890, 0.835, 0.710)

static func pen(n: Control, pts: Array, col: Color, w := 2.0, sd := 1) -> void:
	var rng := RandomNumberGenerator.new()
	for go in 2:
		rng.seed = sd * 17 + go * 5
		var out := PackedVector2Array()
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]
			var steps := maxi(1, int(a.distance_to(b) / 9.0))
			for s in steps: out.append(a.lerp(b, float(s) / steps) + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)))
		out.append(pts[-1] + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2)))
		n.draw_polyline(out, Color(col, col.a * (0.85 if go == 0 else 0.45)), w if go == 0 else w * 0.7, true)


static func box(n: Control, r: Rect2, col: Color, w := 2.0, sd := 1) -> void:
	pen(n, [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position], col, w, sd)


static func hatch(n: Control, r: Rect2, col: Color, gap := 5.0, w := 1.6, sd := 1) -> void:      # shaded in, side to side, over the lines a little
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	var k := 0.0
	while k < r.size.x + r.size.y:
		var a := Vector2(r.position.x + minf(k, r.size.x), r.position.y + maxf(0.0, k - r.size.x))
		var b := Vector2(r.position.x + maxf(0.0, k - r.size.y), r.position.y + minf(k, r.size.y))
		n.draw_line(a + Vector2(rng.randf_range(-1, 2), rng.randf_range(-2, 1)), b + Vector2(rng.randf_range(-2, 1), rng.randf_range(-1, 2)), Color(col, col.a * rng.randf_range(0.6, 1.0)), w, true)
		k += gap * rng.randf_range(0.75, 1.25)


static func tick(n: Control, c: Vector2, k := 1.0, col := LEAF) -> void:
	pen(n, [c + Vector2(-9, 0) * k, c + Vector2(-3, 8) * k, c + Vector2(11, -11) * k], col, 3.4, 4)


static func blob(n: Control, c: Vector2, col: Color, sd: int) -> void:
	var pts := []
	for i in 22: pts.append(c + Vector2.RIGHT.rotated(i * 0.95 + sd) * (2.0 + i * 0.32))
	pen(n, pts, col, 2.6, sd)


static func star(n: Control, c: Vector2) -> void:
	var pts := []
	for i in 6: pts.append(c + Vector2.UP.rotated(TAU * 2.0 / 5.0 * i) * 12.0)
	pen(n, pts, BLUE, 2.0, 3)


static func you_mark(n: Control, at: Vector2) -> void:
	var blue := Color(0.13, 0.28, 0.66)
	n.draw_circle(at + Vector2(0, -31), 7.0, blue)
	for q in [[0, -24, 0, -11], [0, -11, -6, 0], [0, -11, 6, 0], [-8, -18, 8, -18]]: pen(n, [at + Vector2(q[0], q[1]), at + Vector2(q[2], q[3])], blue, 3.4, 5)


static func strip(n: Control, c: Vector2, w: float, deg: float) -> void:
	n.draw_set_transform(c, deg_to_rad(deg))
	n.draw_rect(Rect2(-w * 0.5, -10, w, 20), Color(0.93, 0.84, 0.56, 0.78)); n.draw_rect(Rect2(-w * 0.5, -10, w, 4), Color(1, 0.97, 0.82, 0.35))
	n.draw_set_transform(Vector2.ZERO)


static func clip(n: Control, c: Vector2) -> void:
	for q in [[Color(0, 0, 0, 0.25), Vector2(2, 2)], [Color(0.62, 0.67, 0.74), Vector2.ZERO]]:
		for z in [[9.0, 0.0, 58.0], [5.0, 10.0, 46.0]]:
			var pts := PackedVector2Array()
			for i in 13: pts.append(c + q[1] + Vector2(-cos(PI * i / 12.0) * z[0], z[1] + 9 - sin(PI * i / 12.0) * z[0]))
			for i in 13: pts.append(c + q[1] + Vector2(cos(PI * i / 12.0) * z[0], z[2] - 9 + sin(PI * i / 12.0) * z[0]))
			n.draw_polyline(pts, q[0], 3.0, true)


## A ring round the one you are on, gone over twice.
static func ring(n: Control, c: Vector2, rx: float, ry: float, sd := 1, col := RUST) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for go in 2:
		var pts := PackedVector2Array()
		var off := rng.randf() * 0.6
		for i in 34:
			pts.append(c + Vector2(cos(i * 0.2 - 2.0 + off) * (rx + go * 3 + sin(i * 0.5) * 1.6), sin(i * 0.2 - 2.0 + off) * (ry - go * 2 + cos(i * 0.4) * 1.6)))
		n.draw_polyline(pts, Color(col, 0.9 if go == 0 else 0.55), 3.4 if go == 0 else 2.2, true)


static func arrow(n: Control, a: Vector2, b: Vector2, bend := 0.0, col := INK) -> void:
	var m := (a + b) * 0.5 + (b - a).orthogonal().normalized() * bend
	var pts := []
	for i in 12:
		pts.append(a.lerp(m, i / 11.0).lerp(m.lerp(b, i / 11.0), i / 11.0))
	pen(n, pts, Color(col, 0.85), 2.6, int(a.x))
	var d := (b - m).normalized()
	pen(n, [b - d.rotated(0.5) * 15, b, b - d.rotated(-0.5) * 15], Color(col, 0.85), 2.6, int(b.y))


## Not found yet: a thing's shape, roughed in.
static func sketch(n: Control, tex: Texture2D, c: Vector2, k: float, sd: int) -> void:
	var im := tex.get_image()
	var a := Rect2i(HouseLook.art_of(tex))
	var o := c - Vector2(a.get_center()) * k
	var solid := func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height() and im.get_pixel(x, y).a > 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for y in range(a.position.y, a.end.y):
		for x in range(a.position.x, a.end.x):
			if not solid.call(x, y):
				continue
			var p := o + Vector2(x, y) * k
			if (x + y) % 4 == 0:
				n.draw_line(p + Vector2(k, 0), p + Vector2(0, k), Color(INK, 0.34), 1.4, true)
			for q in [[-1, 0, 0, 0, 0, 1], [1, 0, 1, 0, 1, 1], [0, -1, 0, 0, 1, 0], [0, 1, 0, 1, 1, 1]]:
				if not solid.call(x + q[0], y + q[1]):
					n.draw_line(p + Vector2(q[2], q[3]) * k + Vector2(rng.randf_range(-.6, .6), rng.randf_range(-.6, .6)), p + Vector2(q[4], q[5]) * k + Vector2(rng.randf_range(-.6, .6), rng.randf_range(-.6, .6)), Color(INK, 0.62), 1.7, true)
