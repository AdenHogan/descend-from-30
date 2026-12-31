class_name RoomDepth
extends RefCounted
## DEPTH AND LIGHT FOR A FLAT'S ROOMS (owner round 49s: "take a pass at our art... shapes, depth, and most importantly, lighting. I'm not asking for 2.5D space, but I do want deeper
## lived in looking space"; round 49q: "dynamic real lighting is so important because so much of our colour palette looks so lifeless... we need lighting, shadows").
##
## A room's art is authored FLAT (even light) so the engine's lights can work on it - and until now nothing in the engine said where the light comes FROM: every wall was the same
## brightness from corner to corner, nothing cast a shadow, and furniture read as stickers on wallpaper. This lays, per room module:
##
##   1. SHADE (every room, baked or planned) - the dark a real room keeps where light does not reach: under the ceiling, in the corners at the flat's end walls and beside each
##      partition, along the floor's near edge, and a falling-off away from the room's daylight (its window or its balcony door), so the wall is brightest by the glass.
##   2. SEAM (planned rooms only: drawn UNDER the furniture) - the wall darkening down to the skirting and the strip of floor against it.
##   3. CAST SHADOWS (planned rooms only: each piece is its own sprite) - every piece against the wall, every picture on it and everything standing on a surface throws its own
##      silhouette on the wall behind it, AWAY from the room's light: the window by day, a lit lamp in the room by night. That gap of shadow is what stands a wardrobe off the wall.
##
## All of it is BLACK with alpha, UNSHADED (never dimmed twice by the night's ambient, never brightened by a lamp), in hard bands (no blur, no dither: it is pixel art). Nothing here
## has collision, groups or input, nothing is saved, and every number is a pure function of the room - so a pan backdrop and the live room agree.
##
## Not gloom: the morning stays a bright day (WorldState's staged ramp is untouched) - the shade only says where the daylight comes from.

const ModuleGeo := preload("res://scripts/module_geo.gd")

const H := 144                       # a module's height (ModuleGeo: 240 x 144)
const SEAM_ROW := 100                # the wall meets the floor (tools/art/pixlib.SEAM_Y)
const BAND := 0.028                  # alpha is cut into steps this size: visible bands, not an airbrush

# --- 1. the shade (alpha of black; they combine as light does: 1 - product of (1 - a)) -------------------------------------------------
const CEIL_REACH := 34.0             # rows under the ceiling the dark hangs down
const CEIL_AO := 0.38
const WALL_LIFT := 0.07              # a faint darkening of the whole wall toward the ceiling (walls are lit from window height down)
const CORNER_REACH := 30.0           # px in from one of the flat's END walls
const CORNER_AO := 0.34
const PARTITION_REACH := 16.0        # px either side of a wall between two rooms
const PARTITION_AO := 0.15
const FRONT_REACH := 15.0            # rows up from the picture's bottom edge (the floor nearest the camera)
const FRONT_AO := 0.22
const FALLOFF_START := 46.0          # px from the daylight before the wall starts to dim
const FALLOFF_BY_RUN := [0.18, 0.30, 0.30]     # morning / afternoon / night: how much darker the far side of the room is than the side by the glass

# --- 2. the seam (planned rooms) -----------------------------------------------------------------------------------------------------
const SEAM_UP := 14.0                # rows of wall above the skirting that darken toward it
const SEAM_UP_AO := 0.13
const SEAM_DOWN := 10.0              # rows of floor against the wall
const SEAM_DOWN_AO := 0.24

# --- 3. cast shadows (planned rooms) ---------------------------------------------------------------------------------------------------
# per plane: [[dx, dy, alpha], ...] - dx is how far the shadow is thrown sideways when the light is fully to one side (scaled by where the piece stands), dy how far down
const CAST := {
	"wall": [[4.0, 1.0, 0.26], [7.0, 2.0, 0.12]],          # furniture standing against the back wall: a core and a longer, fainter penumbra
	"decor": [[2.0, 2.0, 0.26], [3.0, 3.0, 0.10]],         # a picture, a clock, a shelf: hangs proud of the wall
	"top": [[2.0, 1.0, 0.20]],                             # a lamp, a vase, a radio on a surface: its shadow on the wall behind
	"ceiling": [],
}
const BAKED_LIGHTS := [54.0, 120.0, 186.0]      # where the light stood when a PAINTED room's shadows were worked out (tools/art/room_cast.py `lights`; its --check holds the two equal)
const CAST_SPAN := 64.0              # px from the light at which a shadow is thrown its full length
# A piece that STANDS OUT in the room (the `front` and `floor` planes: a sofa, a bed, a table, a chair, a plant) and one against the wall throws a shadow on the FLOOR
# (owner round 49t: "so that the furniture does have its weight from shadow, lighting, that depth"): its own silhouette laid down on the boards from its foot, toward the
# camera and away from the room's light — plane -> [length as a share of the piece's height, darkness].
const FLOOR_CAST := {"front": [0.30, 0.20], "floor": [0.30, 0.18], "wall": [0.18, 0.14]}
const FLOOR_MAX_LEN := 15.0          # rows: a shadow never runs further down the floor than this (it stops short of the room's near edge)
const FLOOR_MIN_LEN := 3.0
const FLOOR_THROW := 0.9             # px sideways per row of length, at the light's full angle (away from the light)
const FLOOR_LEN_BY_RUN := [1.0, 1.35, 0.9]     # the afternoon's low sun throws them further
const CAST_LEN_BY_RUN := [1.0, 1.5, 1.0]       # the afternoon's low sun throws them further
const CAST_ALPHA_BY_RUN := [1.0, 1.1, 0.9]

static var _cache: Dictionary = {}


static func _smooth(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func _band(a: float) -> float:
	return clampf(round(a / BAND) * BAND, 0.0, 0.9)


## How much light a module ROW keeps (1 = all of it): the dark under the ceiling, the wall's faint lift toward it, the floor's near edge.
static func keep_row(y: int) -> float:
	var keep := 1.0 - CEIL_AO * pow(1.0 - clampf(float(y) / CEIL_REACH, 0.0, 1.0), 1.6)
	if y < SEAM_ROW:
		keep *= 1.0 - WALL_LIFT * (1.0 - float(y) / float(SEAM_ROW))
	keep *= 1.0 - FRONT_AO * _smooth(1.0 - float(H - 1 - y) / FRONT_REACH)
	return keep


## How much light a module COLUMN keeps: the corners (an end wall of the flat, or a partition) and the falling-off away from the room's daylight.
static func keep_col(x: int, w: int, end_l: bool, end_r: bool, light_x: float, run: int) -> float:
	var dl := float(x)
	var dr := float(w - 1 - x)
	var keep := 1.0 - (CORNER_AO if end_l else PARTITION_AO) * pow(1.0 - clampf(dl / (CORNER_REACH if end_l else PARTITION_REACH), 0.0, 1.0), 1.5)
	keep *= 1.0 - (CORNER_AO if end_r else PARTITION_AO) * pow(1.0 - clampf(dr / (CORNER_REACH if end_r else PARTITION_REACH), 0.0, 1.0), 1.5)
	var far: float = maxf(light_x, float(w) - light_x) - FALLOFF_START
	if far > 1.0:
		var t: float = (absf(float(x) - light_x) - FALLOFF_START) / far
		keep *= 1.0 - float(FALLOFF_BY_RUN[clampi(run - 1, 0, 2)]) * _smooth(t)
	return keep


## How dark the shade is at a module pixel (0 = untouched). `end_l` / `end_r`: this edge is one of the flat's end walls (else a partition); `light_x`: the room's daylight (module x).
## The darks multiply as light does, so it is one number down the rows times one along the columns.
static func shade_at(x: int, y: int, w: int, end_l: bool, end_r: bool, light_x: float, run: int) -> float:
	return _band(1.0 - keep_row(y) * keep_col(x, w, end_l, end_r, light_x, run))


## The seam's dark at a module pixel (planned rooms; drawn under the furniture).
static func seam_at(y: int) -> float:
	var a := 0.0
	if y < SEAM_ROW:
		a = SEAM_UP_AO * _smooth(1.0 - float(SEAM_ROW - y) / SEAM_UP)
	else:
		a = SEAM_DOWN_AO * (1.0 - _smooth(float(y - SEAM_ROW) / SEAM_DOWN))
	return _band(a)


## The dark a module wears at one of its two EDGE columns, per picture row (alpha of black, 0 = none): the shade as it is drawn there, and the seam's strip with it in a planned room.
## Whatever stands at that edge beyond the picture - an end wall's face, and the floor running on to the wall's foot (module_walls.gd) - wears the same, so the corner is one corner and
## not a bright strip beside a dark one (owner round 52d: "a strange triangle of different colour on the floor"). All zero for a module with no shade (a bare test node).
static func edge_alpha(module: Node, right_edge: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(H)
	if module == null:
		return out
	var img: Image = null
	var shade = module.get_node_or_null("DepthShade")
	if shade is Sprite2D and shade.texture != null:
		img = shade.texture.get_image()
	var seamed: bool = module.has_node("DepthSeam") or module.has_node("DepthCast")       # (a painted room's seam is part of its shadow sheet)
	for y in range(H):
		var a := 0.0
		if img != null and y < img.get_height():
			a = img.get_pixel(img.get_width() - 1 if right_edge else 0, y).a
		if seamed:
			a = 1.0 - (1.0 - a) * (1.0 - seam_at(y))
		out[y] = a
	return out


static func shade_texture(w: int, end_l: bool, end_r: bool, light_x: float, run: int) -> Texture2D:
	var key := "shade:%d:%s:%s:%d:%d" % [w, str(end_l), str(end_r), int(round(light_x)), run]
	if _cache.has(key):
		return _cache[key]
	# (one pass over a byte array from the two profiles: ~8 ms, where 34,560 set_pixel calls took ~40 - a hitch on walking into a flat)
	var cols := PackedFloat32Array()
	cols.resize(w)
	for x in range(w):
		cols[x] = keep_col(x, w, end_l, end_r, light_x, run)
	var data := PackedByteArray()
	data.resize(w * H * 4)                     # zero-filled: black, alpha set below
	var i := 3
	for y in range(H):
		var ky: float = keep_row(y)
		for x in range(w):
			data[i] = int(round(_band(1.0 - ky * cols[x]) * 255.0))
			i += 4
	var tex := ImageTexture.create_from_image(Image.create_from_data(w, H, false, Image.FORMAT_RGBA8, data))
	_cache[key] = tex
	return tex


static func seam_texture(w: int) -> Texture2D:
	var key := "seam:%d" % w
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(w, H, false, Image.FORMAT_RGBA8)
	for y in range(H):
		var a := seam_at(y)
		for x in range(w):
			img.set_pixel(x, y, Color(0, 0, 0, a))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static var _unshaded: CanvasItemMaterial = null


static func unshaded() -> CanvasItemMaterial:
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded


## Where a room's light comes from by night: the nearest lit fixture to the room's middle, else its daylight (the moon through the glass). `lamps` is an apartment_lights node (or null).
static func light_x_for(module: Node2D, lamps: Node, day_x: float, run: int, w: int) -> float:
	if run < 2 or lamps == null or not lamps.has_method("lamps"):
		return day_x
	var best := day_x
	var best_d := INF
	for e in lamps.lamps():
		var lt = e.get("light")
		if lt == null or not is_instance_valid(lt):
			continue
		var lx: float = (lt as Node2D).position.x            # the lamps node sits at the module's origin, so this is module-local
		var d: float = absf(lx - float(w) * 0.5)
		if d < best_d:
			best_d = d
			best = lx
	return best


## Lay the room's depth into `module`. `opts`: {width, end_l, end_r, day_x (the window / balcony door, module x), run, planned (bool), charred (bool), balcony (bool), lamps (apartment_lights or null)}.
## Returns {shade, seam, shadows: [...], cast (a painted room's sheet), light_x} - the nodes made, for tests and tools. Calling it twice on a module does nothing the second time.
static func add_to(module: Node2D, opts: Dictionary) -> Dictionary:
	var made := {"shade": null, "seam": null, "shadows": [], "light_x": 0.0, "cast": null}
	if module == null or module.has_node("DepthShade"):
		return made
	var w: int = int(opts.get("width", ModuleGeo.WIDTH))
	var run: int = clampi(int(opts.get("run", 1)), 1, 3)
	var day_x: float = float(opts.get("day_x", float(w) * 0.5))
	var planned: bool = bool(opts.get("planned", false))
	var art := module.get_node_or_null("Art")
	var under_at: int = (art.get_index() + 1) if art != null else 0
	# what the furniture stands in front of: the seam first, then every cast shadow, then (already there) the furniture itself
	if planned:
		var seam := Sprite2D.new()
		seam.name = "DepthSeam"
		seam.texture = seam_texture(w)
		seam.centered = false
		seam.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		seam.material = unshaded()
		module.add_child(seam)
		module.move_child(seam, under_at)
		under_at += 1
		made["seam"] = seam
		var lx: float = light_x_for(module, opts.get("lamps"), day_x, run, w)
		made["light_x"] = lx
		made["shadows"] = _cast_shadows(module, under_at, lx, run)
	elif not bool(opts.get("charred", false)):
		made["light_x"] = light_x_for(module, opts.get("lamps"), day_x, run, w)
		var strip := module.get_node_or_null("StripArt")                      # (over the balcony strip's picture too, whose own painted floor would hide the strip under its feet; under any drawer already pulled open)
		made["cast"] = _baked_cast(module, art, maxi(under_at, strip.get_index() + 1) if strip != null else under_at, float(made["light_x"]), run, w, bool(opts.get("balcony", false)))
	# the shade goes over the furniture and under everything that is not the room itself (the window's glass, the scavenge nodes)
	var shade := Sprite2D.new()
	shade.name = "DepthShade"
	shade.texture = shade_texture(w, bool(opts.get("end_l", false)), bool(opts.get("end_r", false)), day_x, run)
	shade.centered = false
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shade.material = unshaded()
	module.add_child(shade)
	module.move_child(shade, _over_index(module))
	made["shade"] = shade
	return made


## A PAINTED room's shadows (round 59): its furniture is one picture, so what it throws was worked out when it was painted (tools/art/room_cast.py) and lies in one sheet beside it, <name>_cast.png - a row of cells per
## run, across it the light on the left / in the middle / on the right (BAKED_LIGHTS, the nearest is taken), then the same three without the balcony strip's furniture. Black over the bare wall and floor only, never over a piece. Null for a room with no sheet.
static func _baked_cast(module: Node2D, art: Node, at: int, light_x: float, run: int, w: int, has_balcony: bool) -> Sprite2D:
	if not (art is Sprite2D) or (art as Sprite2D).texture == null:
		return null
	var base: String = (art as Sprite2D).texture.resource_path.get_file().get_basename().trim_suffix("_r2").trim_suffix("_r3")
	var path := "res://assets/rooms/%s_cast.png" % base
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	var h: int = int(tex.get_height() / 3.0)
	var col := 0
	for i in BAKED_LIGHTS.size():
		if absf(light_x - float(BAKED_LIGHTS[i])) < absf(light_x - float(BAKED_LIGHTS[col])):
			col = i
	if has_balcony and tex.get_width() >= w * BAKED_LIGHTS.size() * 2:
		col += BAKED_LIGHTS.size()
	var s := Sprite2D.new()
	s.name = "DepthCast"
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(col * w, (run - 1) * h, w, h)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = unshaded()
	module.add_child(s)
	module.move_child(s, at)
	return s


## The child index just above the room's own picture: after the Art, the strip art and every furniture sprite / opened drawer - and before the window, the front art and the nodes.
static func _over_index(module: Node2D) -> int:
	var at := 0
	var i := 0
	for c in module.get_children():
		if c.name == "Art" or c.name == "StripArt" or c.has_meta("furniture") or c.has_meta("cast_shadow") or String(c.name).begins_with("Open_") or c.name == "GrowthFront" or c.name == "RotFront" or c.name == "DepthSeam" or c.name == "DepthCast":
			at = i + 1
		i += 1
	return at


static func _cast_shadows(module: Node2D, at: int, light_x: float, run: int) -> Array:
	var out: Array = []
	var r := clampi(run - 1, 0, 2)
	var pieces: Array = []
	for c in module.get_children():
		if c is Sprite2D and c.has_meta("furniture"):
			pieces.append(c)
	for c in pieces:
		var s := c as Sprite2D
		var spec: Array = CAST.get(String(s.get_meta("plane", "")), [])
		if spec.is_empty() or s.texture == null:
			continue
		var cx: float = s.position.x + float(s.texture.get_width()) * 0.5
		var k: float = clampf((cx - light_x) / CAST_SPAN, -1.0, 1.0)
		for o in spec:
			var dx: float = round(float(o[0]) * k * float(CAST_LEN_BY_RUN[r]))
			var dy: float = float(o[1])
			var sh := Sprite2D.new()
			sh.name = "Cast_%s_%d" % [String(s.name), out.size()]
			sh.texture = s.texture
			sh.centered = false
			sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sh.position = s.position + Vector2(dx, dy)
			sh.modulate = Color(0, 0, 0, clampf(float(o[2]) * float(CAST_ALPHA_BY_RUN[r]), 0.0, 0.6))
			sh.material = unshaded()
			sh.set_meta("cast_shadow", String(s.get_meta("furniture")))
			module.add_child(sh)
			module.move_child(sh, at)
			at += 1
			out.append(sh)
	out.append_array(_floor_shadows(module, pieces, light_x, run))
	return out


## The shadow each standing piece lays on the FLOOR: its own texture, black, flipped about its foot and squashed down the boards, leaning away from the light (a shear —
## the tip of a tall piece's shadow lands furthest from it). Drawn over the rugs (a sofa's shadow falls on its rug) and under every other piece. Marked `floor_shadow`.
static func _floor_shadows(module: Node2D, pieces: Array, light_x: float, run: int) -> Array:
	var out: Array = []
	var r := clampi(run - 1, 0, 2)
	# after the rugs (which the planner lays first), before everything that stands
	var at := -1
	for c in module.get_children():
		if c is Sprite2D and c.has_meta("furniture") and String(c.get_meta("plane", "")) != "rug":
			at = c.get_index()
			break
	if at < 0:
		return out
	for c in pieces:
		var s := c as Sprite2D
		if s.texture != null and String(s.get_meta("plane", "")) in FLOOR_CAST:
			var touch := contact(s)
			if touch != null:
				touch.set_meta("floor_contact", String(s.get_meta("furniture")))
				module.add_child(touch)
				module.move_child(touch, at)
				at += 1
				out.append(touch)
		var spec: Array = FLOOR_CAST.get(String(s.get_meta("plane", "")), [])
		if spec.is_empty() or s.texture == null:
			continue
		var w: float = float(s.texture.get_width())
		var h: float = float(s.texture.get_height())
		var length: float = clampf(h * float(spec[0]) * float(FLOOR_LEN_BY_RUN[r]), FLOOR_MIN_LEN, FLOOR_MAX_LEN)
		var k: float = clampf((s.position.x + w * 0.5 - light_x) / CAST_SPAN, -1.0, 1.0)
		var throw: float = round(length * FLOOR_THROW * k)
		var sh := Sprite2D.new()
		sh.name = "Floor_%s" % String(s.name)
		sh.texture = s.texture
		sh.centered = false
		sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# texel (u, v) -> (x + u + (h - v) * throw / h,  foot + (h - v) * length / h): the foot row stays on the foot line, the top lands `length` rows down and `throw` px across
		sh.transform = Transform2D(Vector2(1.0, 0.0), Vector2(-throw / h, -length / h), s.position + Vector2(throw, h + length))
		sh.modulate = Color(0, 0, 0, clampf(float(spec[1]) * float(CAST_ALPHA_BY_RUN[r]), 0.0, 0.5))
		sh.material = unshaded()
		sh.set_meta("floor_shadow", String(s.get_meta("furniture")))
		sh.set_meta("throw", throw)
		sh.set_meta("length", length)
		module.add_child(sh)
		module.move_child(sh, at)
		at += 1
		out.append(sh)
	return out


# WHERE A THING TOUCHES THE FLOOR (round 59): the thrown shadow of a bed on legs starts with the legs' own thin shadows, so between the two the piece looked lifted off the boards. A low dark strip lies right along its
# foot row, as wide as what stands on that row (its legs, not its headboard), the darkest shadow in the room: that is what puts weight on a thing.
const CONTACT_FEET_ROWS := 3          # the sprite's bottom rows that count as its feet
const CONTACT_ALPHA := 0.95           # of GroundShadow's own three tones


static func feet_span(tex: Texture2D) -> Vector2i:
	var key := "feet:%d" % tex.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var img := tex.get_image()
	var span := Vector2i(-1, -1)
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var bottom: int = img.get_used_rect().end.y
		for x in range(img.get_width()):
			for y in range(maxi(0, bottom - CONTACT_FEET_ROWS), bottom):
				if img.get_pixel(x, y).a > 0.5:
					span.x = x if span.x < 0 else span.x
					span.y = x + 1
					break
	_cache[key] = span
	return span


## The strip under one standing sprite (top-left anchored, as the planner and the corridor's dressing lay them), in its parent's space. Null when nothing of it is solid.
static func contact(s: Sprite2D) -> Sprite2D:
	var span := feet_span(s.texture)
	if span.x < 0:
		return null
	var x0: float = float(span.x)
	if s.flip_h:
		x0 = float(s.texture.get_width() - span.y)
	var sh := Sprite2D.new()
	sh.name = "Contact_%s" % String(s.name)
	var width: int = span.y - span.x
	sh.texture = GroundShadow.texture_for(width + 6)
	sh.scale.x = float(width + 6) / float(sh.texture.get_width())
	sh.centered = true
	sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sh.position = s.position + Vector2(x0 + float(width) * 0.5, float(s.texture.get_image().get_used_rect().end.y))
	sh.modulate = Color(1, 1, 1, CONTACT_ALPHA)
	sh.material = unshaded()
	return sh


# === CORRIDORS ========================================================================================================================
# The same idea for a floor's corridor (the 1120 x 192 painted art, building_floors.add_corridor_art): the dark under the ceiling, the strip of floor against the wall, the floor's
# near edge - and a long hall's own light: daylight comes in at the stairwell windows at its ENDS, so the middle of the corridor is the dim part (where the wall lamps then do
# their work in the afternoon and at night). Two one-pixel-wide profiles stretched over the art (their darks multiply), children of the art itself so the doors, the dressing and
# every actor - drawn after it - are not shaded twice.
const HALL_W := 1120
const HALL_H := 192
const HALL_SEAM := 160               # the skirting: the wall meets the floor (art row)
const HALL_CEIL_REACH := 44.0
const HALL_CEIL_AO := 0.36
const HALL_WALL_LIFT := 0.06
const HALL_SEAM_DOWN := 9.0
const HALL_SEAM_AO := 0.20
const HALL_FRONT_REACH := 13.0
const HALL_FRONT_AO := 0.22
const HALL_WINDOW_X := [56.0, 1064.0]            # the stairwell windows, in art columns (world 171 / 1179)
const HALL_FALL_START := 110.0
const HALL_FALL_SPAN := 380.0
const HALL_FALLOFF_BY_RUN := [0.14, 0.22, 0.10]
# RELIEF (round 59; owner 2026-12-23: "make sure our backgrounds have that good depth again"). Since the building was made gloomier (round 50h) a corridor was one even dim sheet: nothing that stands proud of the wall
# threw anything on it. These are SHADOWS only (the gloom is the owner's own ask and is not lifted): under the cornice, under the dado rail, above the skirting, round every door frame, and inside it over the leaf.
const HALL_LEDGES := [[16, 12.0, 0.34], [100, 9.0, 0.36]]      # [first row under it, how far down its shadow runs, how dark]: the cornice, the dado rail (the same rows on every floor's art)
const HALL_FOOT := [154, 12.0, 0.16]                           # the wall going dark as it comes down to the skirting: [skirting's top row, rows above it, how dark]
const HALL_DOOR_HALF := 23                                     # half a door sprite (46 x 84)
const HALL_DOOR_TALL := 84
const HALL_DOOR_MID := 42                                      # its origin is its middle
const HALL_DOOR_CAST := 9                                      # px the frame's shadow reaches on the side away from the light, and...
const HALL_DOOR_NEAR := 3                                      # ...on the side toward it
const HALL_DOOR_AO := 0.42
const LEAF_FRAME := 3                                          # the architrave's width in the door sprite: the leaf sits back inside it
const LEAF_TOP_AO := 0.46
const LEAF_TOP_REACH := 9.0
const LEAF_SIDE_AO := 0.30
const LEAF_SIDE_REACH := 4.0
const LEAF_FOOT_AO := 0.22


static func hall_row_dark(y: int) -> float:
	var keep := 1.0
	keep *= 1.0 - HALL_CEIL_AO * pow(1.0 - clampf(float(y) / HALL_CEIL_REACH, 0.0, 1.0), 1.6)
	if y < HALL_SEAM:
		keep *= 1.0 - HALL_WALL_LIFT * (1.0 - float(y) / float(HALL_SEAM))
		for l in HALL_LEDGES:
			if y >= int(l[0]) and float(y - int(l[0])) < float(l[1]):
				keep *= 1.0 - float(l[2]) * pow(1.0 - float(y - int(l[0])) / float(l[1]), 1.5)
		if y < int(HALL_FOOT[0]):
			keep *= 1.0 - float(HALL_FOOT[2]) * _smooth(1.0 - float(int(HALL_FOOT[0]) - y) / float(HALL_FOOT[1]))
	else:
		keep *= 1.0 - HALL_SEAM_AO * (1.0 - _smooth(float(y - HALL_SEAM) / HALL_SEAM_DOWN))
	keep *= 1.0 - HALL_FRONT_AO * _smooth(1.0 - float(HALL_H - 1 - y) / HALL_FRONT_REACH)
	return _band(1.0 - keep)


## `sides`: which ends have a stairwell window ("left", "right"); a floor with none is evenly lit along its length.
static func hall_col_dark(x: int, sides: Array, run: int) -> float:
	var near := INF
	if sides.has("left"):
		near = minf(near, absf(float(x) - float(HALL_WINDOW_X[0])))
	if sides.has("right"):
		near = minf(near, absf(float(x) - float(HALL_WINDOW_X[1])))
	if near == INF:
		return 0.0
	return float(HALL_FALLOFF_BY_RUN[clampi(run - 1, 0, 2)]) * _smooth((near - HALL_FALL_START) / HALL_FALL_SPAN)      # (not banded: across a whole hall the steps read as upright stripes)


static func _hall_profiles(sides: Array, run: int) -> Array:
	var key := "hall:%s:%s:%d" % [str(sides.has("left")), str(sides.has("right")), run]
	if _cache.has(key):
		return _cache[key]
	var col := Image.create(1, HALL_H, false, Image.FORMAT_RGBA8)
	for y in range(HALL_H):
		col.set_pixel(0, y, Color(0, 0, 0, hall_row_dark(y)))
	var row := Image.create(HALL_W, 1, false, Image.FORMAT_RGBA8)
	for x in range(HALL_W):
		row.set_pixel(x, 0, Color(0, 0, 0, hall_col_dark(x, sides, run)))
	var pair := [ImageTexture.create_from_image(col), ImageTexture.create_from_image(row)]
	_cache[key] = pair
	return pair


## Shade a corridor's painted art (`root` holds the `CorridorArt` sprite). Idempotent. Returns the two sprites made ([] when there is no art).
static func add_to_corridor(root: Node, sides: Array, run: int) -> Array:
	if root == null:
		return []
	var art := root.get_node_or_null("CorridorArt") as Sprite2D
	if art == null or art.has_node("DepthRows"):
		return []
	var pair: Array = _hall_profiles(sides, clampi(run, 1, 3))
	var rows := Sprite2D.new()
	rows.name = "DepthRows"
	rows.texture = pair[0]
	rows.centered = false
	rows.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rows.scale = Vector2(float(HALL_W), 1.0)
	rows.material = unshaded()
	art.add_child(rows)
	var cols := Sprite2D.new()
	cols.name = "DepthCols"
	cols.texture = pair[1]
	cols.centered = false
	cols.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cols.scale = Vector2(1.0, float(HALL_H))
	cols.material = unshaded()
	art.add_child(cols)
	return [rows, cols]


## The shadow a door's frame throws on the wall behind it, `off` px from the door's middle and `row` px below its head: further on the side away from the light that reaches it (`light`: -1 it comes from the left, 1 from
## the right). Dark over the whole door, which hides it, so only what sticks out past the frame shows.
static func door_dark(off: float, row: int, light: float) -> float:
	var past: float = absf(off) - float(HALL_DOOR_HALF)
	if row < -1 or past > float(HALL_DOOR_CAST):
		return 0.0
	var reach: float = float(HALL_DOOR_CAST if signf(off) == -light else HALL_DOOR_NEAR)
	return _band(HALL_DOOR_AO * (1.0 - clampf(past / reach, 0.0, 1.0)) * clampf(float(row + 1) / 5.0, 0.0, 1.0))      # (it starts a little below the frame's head: the light is above it)


static func _door_cast_texture(rows: int, light: float) -> Texture2D:
	var key := "doorcast:%d:%d" % [rows, int(light)]
	if not _cache.has(key):
		var half: int = HALL_DOOR_HALF + HALL_DOOR_CAST + 1
		var img := Image.create(half * 2, rows, false, Image.FORMAT_RGBA8)
		for y in range(rows):
			for x in range(half * 2):
				img.set_pixel(x, y, Color(0, 0, 0, door_dark(float(x - half) + 0.5, y - 1, light)))
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


## Hang that shadow on a corridor door ITSELF (round 59b: it was painted at five fixed places, and the lobby, which has no doors in its wall, showed two of the shadows with nothing to throw them). `door` is the door node (its
## middle is its origin), `at` that middle in the corridor art's own pixels. It stops where the wall meets the floor, and lies behind everything the door draws (its number plate too).
static func add_door_cast(door: Node2D, at: Vector2, run: int) -> Sprite2D:
	var top: int = int(roundf(at.y)) - HALL_DOOR_MID
	var s := Sprite2D.new()
	s.name = "DoorCast"
	s.texture = _door_cast_texture(clampi(HALL_SEAM - top, 1, HALL_DOOR_TALL) + 1, signf(hall_light_x(at.x, clampi(run, 1, 3)) - at.x))
	s.centered = false
	s.position = Vector2(-(HALL_DOOR_HALF + HALL_DOOR_CAST + 1), -HALL_DOOR_MID - 1)
	s.show_behind_parent = true
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = unshaded()
	door.add_child(s)
	return s


## The shade a shut door's own frame keeps on its leaf (one door sprite, 46 x 84): deep under the head, a sliver down both sides, a little at the foot. The frame itself is left alone, so it stands proud.
static func leaf_dark(x: int, y: int, w: int, h: int) -> float:
	if x < LEAF_FRAME or x >= w - LEAF_FRAME or y < LEAF_FRAME:
		return 0.0
	var keep := 1.0
	keep *= 1.0 - LEAF_TOP_AO * pow(1.0 - clampf(float(y - LEAF_FRAME) / LEAF_TOP_REACH, 0.0, 1.0), 1.4)
	var side: float = float(mini(x - LEAF_FRAME, w - LEAF_FRAME - 1 - x))
	keep *= 1.0 - LEAF_SIDE_AO * (1.0 - clampf(side / LEAF_SIDE_REACH, 0.0, 1.0))
	keep *= 1.0 - LEAF_FOOT_AO * _smooth(1.0 - float(h - 1 - y) / 26.0)
	return _band(1.0 - keep)


static func leaf_texture(w: int, h: int) -> Texture2D:
	var key := "leaf:%d:%d" % [w, h]
	if not _cache.has(key):
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			for x in range(w):
				img.set_pixel(x, y, Color(0, 0, 0, leaf_dark(x, y, w, h)))
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


## Lay that shade on a door's sprite (under its barricade, which is a later sibling). Returns it; door.gd shows it only while the leaf is shut.
static func add_leaf(door_sprite: Sprite2D, size: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = "LeafShade"
	s.texture = leaf_texture(int(size.x), int(size.y))
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = unshaded()
	door_sprite.add_child(s)
	return s


# --- what stands in a corridor throws a shadow up the wall behind it -------------------------------------------------------------------
## THE MAINTENANCE ROOM's shade (one painted room, scripts/room.gd): the same dark under its ceiling, in its two end corners and along the floor's near edge.
static func add_to_maintenance(art: Sprite2D) -> Sprite2D:
	if art == null or art.texture == null or art.has_node("DepthShade"):
		return null
	var w: int = art.texture.get_width()
	var h: int = art.texture.get_height()
	var key := "maint:%d:%d" % [w, h]
	if not _cache.has(key):
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			var row: float = 1.0 - CEIL_AO * pow(1.0 - clampf(float(y) / HALL_CEIL_REACH, 0.0, 1.0), 1.6)
			row *= 1.0 - FRONT_AO * _smooth(1.0 - float(h - 1 - y) / FRONT_REACH)
			for x in range(w):
				var corner: float = clampf(1.0 - float(mini(x, w - 1 - x)) / (CORNER_REACH * 1.6), 0.0, 1.0)
				img.set_pixel(x, y, Color(0, 0, 0, _band(1.0 - row * (1.0 - CORNER_AO * corner * corner))))
		_cache[key] = ImageTexture.create_from_image(img)
	var s := Sprite2D.new()
	s.name = "DepthShade"
	s.texture = _cache[key]
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = unshaded()
	art.add_child(s)
	return s


const HALL_LAMP_X := [265.0, 392.0, 518.0, 647.0, 770.0]       # the wall lamps in art columns (FloorLighting.SCONCE_X - 115)
const HALL_CAST := [[3.0, 0.0, 0.24], [5.0, 1.0, 0.11]]


## Where the light on a corridor prop at art column `cx` comes from: the nearer stairwell window by day, the nearest wall lamp from dusk on.
static func hall_light_x(cx: float, run: int) -> float:
	var pool: Array = HALL_WINDOW_X if run <= 1 else HALL_LAMP_X
	var best: float = float(pool[0])
	for lx in pool:
		if absf(cx - float(lx)) < absf(cx - best):
			best = float(lx)
	return best


## Shadows for one standing prop `s` (a child of the corridor's decal layer `holder`), drawn just under it. Returns the sprites made.
static func add_corridor_cast(holder: Node, s: Sprite2D, run: int) -> Array:
	var out: Array = []
	if holder == null or s == null or s.texture == null:
		return out
	var r := clampi(run - 1, 0, 2)
	var cx: float = s.position.x + float(s.texture.get_width()) * 0.5
	var k: float = clampf((cx - hall_light_x(cx, run)) / CAST_SPAN, -1.0, 1.0)
	var at: int = s.get_index()
	for o in HALL_CAST:
		var dx: float = round(float(o[0]) * k * float(CAST_LEN_BY_RUN[r]))
		if absf(dx) < 1.0:
			dx = 1.0 if k >= 0.0 else -1.0                # (straight under a lamp: still a sliver, so the prop never sits flat on the paper)
		var sh := Sprite2D.new()
		sh.name = "Cast_%d_%d" % [at, out.size()]
		sh.texture = s.texture
		sh.centered = false
		sh.flip_h = s.flip_h
		sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sh.position = s.position + Vector2(dx, float(o[1]))
		sh.modulate = Color(0, 0, 0, clampf(float(o[2]) * float(CAST_ALPHA_BY_RUN[r]), 0.0, 0.6))
		sh.material = unshaded()
		sh.set_meta("cast_shadow", String(s.get_meta("decal", "")))
		holder.add_child(sh)
		holder.move_child(sh, at)
		at += 1
		out.append(sh)
	var touch := contact(s)
	if touch != null:
		touch.set_meta("floor_contact", String(s.get_meta("decal", "")))
		holder.add_child(touch)
		holder.move_child(touch, out[0].get_index())      # under the prop and its two wall shadows
		out.append(touch)
	return out
