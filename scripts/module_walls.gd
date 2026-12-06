extends Node2D

# MODULE WALLS — the apartment reads as the inside of a cube (owner round 9: "the module is a
# clear hard location… build a boundary wall… so when you move through the door frame to the next
# module it still looks geometrically accurate rather than inverted").
#
# The two END walls run from the BACK wall toward the viewer, drawn in perspective from a FIXED eye (where the room camera stands when it is pinned at that end: `end_eye`), so the room
# reads as a box you can walk out of — and, like the rest of the flat's art, an end wall never moves as the player nears it (owner round 52d: "the end wall moving as the player gets
# closer"; it used to be drawn from the LIVE camera, so its face swung with every step):
#   * the ENTRANCE end has the flat's front door (dark — the corridor beyond); the other is solid;
#   * each face wears ITS OWN room's wall: every back-plane row samples that module's art at its edge
#     column (wallpaper, chair rail, panelling, skirting line up exactly), a touch darker as a turned
#     surface (ambient form only — the engine lights it);
#   * a dark CUT at the front edge (a dollhouse section).
# Every end wall AND the floor that runs on to its foot wear the shade the module keeps at that edge (RoomDepth.edge_alpha), so the corner is one corner — the floor used to change colour where
# the picture ended (owner round 52d: "a strange triangle of different colour on the floor").
# Between two rooms the boundary is a STATIC door frame straight on (owner round 18, _door_frame): the
# wall over the door seen cut, the head casing, a timber jamb with a plinth, a wooden saddle across the
# floor — it never moves, like the rest of the flat's art. Purely visual: no collision.
# Positions are the room's LOCAL space (a BalconyPan backdrop sits a floor down; live, local==world).

const TOP := 224.0          # module top (back-plane row 0) — room.gd places modules at y 224
const SEAM := 324.0         # where the back wall meets the floor (module-local 100)
const ROWS := 100           # back-plane rows from TOP to SEAM
const VY := 224.0           # the horizon (eye height) = the CEILING line (owner round 9: the old 190
                            # tipped every wall top down into a heavy slab wedge — "ceilings too low").
                            # Wall tops stay level on the ceiling; only the floor recedes.
const FRONT_FLOOR := 360.0  # the near cut plane's floor line (just in front of the feet line 353)
const DOOR_FLOOR := 338.0   # the doorway starts this deep (floor y) — the lane runs through it
const DOOR_ROWS := 18       # the lintel: back-plane rows 0..17 are wall above the doorway — high enough
                            # that the tallest enemy (spitter, drawn top 257) walks under it at the lane
const ENTRANCE_FRONT := 356.0  # the FRONT door's near jamb (floor y): wall stands between it and
                               # the front cut, so it reads as a door IN the wall
const MOD_ROWS := 144       # the module's full height (wall + floor) — the floor rows are sampled too
const BAND_BOTTOM := 375.0  # room.ROOM_BAND_TOP + 160: never draw into the flat below (a balcony pan stacks them)
const HALF_T := 2.0         # half the wall's thickness (back-plane px)
const FACE_SHADE := 0.82    # a turned surface reads a little darker (ambient only)
const CUT_COL := Color(0.24, 0.18, 0.13)   # the cut section: warm plaster-brown, not a black bar
const TRIM_COL := Color(0.30, 0.21, 0.14)
const TRIM_LT := Color(0.40, 0.29, 0.19)
const SADDLE_COL := Color(0.47, 0.34, 0.21)     # a doorway's wooden threshold strip (_threshold)
const SADDLE_LT := Color(0.62, 0.47, 0.30)
const SADDLE_DK := Color(0.24, 0.16, 0.10)
const SADDLE_GRAIN := Color(0.40, 0.28, 0.17)
const OUTSIDE_COL := Color(0.05, 0.045, 0.05)
const CORRIDOR_FLOOR := Color(0.16, 0.12, 0.09)   # a glimpse of the corridor floor through the door
const THRESHOLD := Color(0.46, 0.36, 0.24)

const ModuleGeo = preload("res://scripts/module_geo.gd")
const MODULE_W := float(ModuleGeo.WIDTH)      # a module's width (room.MODULE_WIDTH)
const FLOOR_EXT_M := 96.0    # how far past each edge a module's <name>_floor_ext.png runs (tools/art pixlib)
var boundaries: Array = []     # [{x, left_mod, right_mod, door, outside}]
var _exts: Dictionary = {}     # module instance id + texture path → its perspective floor export
var _kx := 0.0                 # a horizontal shift every projected point takes (0 — kept for _p)
var eye_l := NAN               # the x (local) the LEFT end wall is drawn from: the room camera pinned at that end (room.gd `_set_end_eyes`); NAN = not told yet
var eye_r := NAN               # …and the RIGHT end wall's
var _cols: Dictionary = {}     # module instance id + side → Array[Color] (ROWS rows)
var breached := false          # the flat's front door was torn out from the corridor side (owner round 45b: "should look breached from the inside too")
var _breach_seed := 0          # the wreck's own pattern, per flat (stable across frames, runs and re-entry)


func setup(module_nodes: Array, left_x: float, width: float, entrance_side: String) -> void:
	# module_nodes = the room's three modules in order (left → right).
	boundaries.clear()
	var n := module_nodes.size()
	for i in range(n + 1):
		var x := left_x + width * float(i)
		var lm = module_nodes[i - 1] if i > 0 else null
		var rm = module_nodes[i] if i < n else null
		var is_end := lm == null or rm == null
		var entrance := is_end and ((i == 0 and entrance_side == "left") or (i == n and entrance_side != "left"))
		boundaries.append({"x": x, "left": lm, "right": rm, "door": (not is_end) or entrance, "outside": entrance})
	z_index = 0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


## A BREACHED flat's front door seen from inside: the doorway is a wreck, not an opening (see _front_door_breached).
func set_breached(on: bool, apartment_id: String) -> void:
	breached = on
	_breach_seed = absi(hash(apartment_id + "_breach_door"))
	queue_redraw()


## Where the two end walls are drawn from (see `end_eye`). Redraws: nothing else about the walls changes while the flat is lived in, so they are not redrawn every frame.
func set_eyes(left_eye: float, right_eye: float) -> void:
	eye_l = left_eye
	eye_r = right_eye
	queue_redraw()


## The point END boundary `b` is drawn from (its vanishing point, on the horizon): FIXED - where the camera stands when it is pinned at that end, so what the player sees standing at the
## end is what is drawn whenever the end is on screen. Not told (a bare test node): the end room's middle.
func end_eye(b: Dictionary) -> float:
	var left_end: bool = b["left"] == null
	var e: float = eye_l if left_end else eye_r
	if is_nan(e):
		return float(b["x"]) + (MODULE_W * 0.5 if left_end else -MODULE_W * 0.5)
	return e


func _column(mod: Node, right_edge: bool) -> Array:
	# The module's wall, one colour per back-plane row, sampled a few px in from the given edge - in the shade the module keeps there (RoomDepth.edge_alpha), so the face is the same wall
	# as the corner beside it, not a brighter one.
	var key := str(mod.get_instance_id()) + (":r" if right_edge else ":l")
	if _cols.has(key):
		return _cols[key]
	var out: Array = []
	var art = mod.get_node_or_null("Art")
	var img: Image = null
	if art is Sprite2D and art.texture != null:
		img = art.texture.get_image()
	var flat := Color(0.4, 0.4, 0.4)
	var rect = mod.get_node_or_null("ColorRect")
	if rect is ColorRect:
		flat = rect.color
	var dark: PackedFloat32Array = RoomDepth.edge_alpha(mod, right_edge)
	for r in range(MOD_ROWS):
		var c: Color = flat
		if img != null:
			var sx: int = img.get_width() - 4 if right_edge else 3
			c = img.get_pixel(sx, clampi(r, 0, img.get_height() - 1))
		var keep: float = 1.0 - (dark[r] if r < dark.size() else 0.0)
		out.append(Color(c.r * keep, c.g * keep, c.b * keep, c.a))
	_cols[key] = out
	return out


# The doorway BETWEEN two rooms is STATIC (owner round 18 — "this wall boundary moving left and right
# when passing through it, but the floor stays the same and none of the graphics or furniture changes
# perspective… keep a static boundary between the rooms that doesn't move… more visually clear with
# where the door frame is"). The rooms' art is flat, so any wall that turns with the camera (round 9's
# live perspective, round 14's clamped swing) reads as the only thing in the flat that moves. It is now
# drawn straight on, where the two rooms meet — see _door_frame. The two END walls are drawn in perspective from a fixed eye (`end_eye`, round 52d: they too never move; room.gd stops the
# player at their drawn foot, and the walk-out goes through the front door).
const FRAME_HALF := 3.0      # half the door frame's width (px) — the saddle below it is as wide
const HEAD_Y := 245.0        # the top of the opening (the lintel ~247 clears the tallest enemy at the lane)
const HEAD_H := 3.0          # the head casing's height
const PLINTH_H := 7.0        # the plinth block at the foot of the jamb
const SECTION_COL := Color(0.16, 0.13, 0.11)   # the wall over the door, seen cut (room_shell.SECTION)
const PLASTER_COL := Color(0.66, 0.61, 0.53)   # its plaster skims (room_shell.PLASTER)
const TRIM_DK := Color(0.20, 0.14, 0.09)


# A back-plane point (x, y) pushed out to depth scale s (1 = on the back wall), perspective about
# the vanishing point (the end's fixed eye `cx`, horizon VY).
func _p(cx: float, x: float, y: float, s: float) -> Vector2:
	return Vector2(cx + (x - cx) * s + _kx, VY + (y - VY) * s)


static func _s_for_floor(floor_y: float) -> float:
	return (floor_y - VY) / (SEAM - VY)


func _face(cx: float, x: float, s0: float, s1: float, r0: int, r1: int, cols: Array, shade: float) -> void:
	for r in range(r0, r1):
		var y0 := TOP + float(r)
		var col: Color = cols[r] if cols.size() > r else Color(0.4, 0.4, 0.4)
		col = Color(col.r * shade, col.g * shade, col.b * shade, 1.0)
		draw_colored_polygon(PackedVector2Array([_p(cx, x, y0, s0), _p(cx, x, y0, s1),
			_p(cx, x, y0 + 1.0, s1), _p(cx, x, y0 + 1.0, s0)]), col)


func _slab(cx: float, x: float, s: float, r0: int, r1: int, col: Color) -> void:
	# The wall's thickness seen end-on at depth s (its cut section / jamb).
	draw_colored_polygon(PackedVector2Array([_p(cx, x - HALF_T, TOP + r0, s), _p(cx, x + HALF_T, TOP + r0, s),
		_p(cx, x + HALF_T, TOP + r1, s), _p(cx, x - HALF_T, TOP + r1, s)]), col)


# Which room's face of boundary `b` points at a camera at local x `cam_x`: camera LEFT of the wall →
# the wall's left face = the right wall of the LEFT room (and vice versa). Never the far side.
func facing_room(b: Dictionary, cam_x: float):
	return b["left"] if cam_x < float(b["x"]) else b["right"]


func _draw() -> void:
	var s_front := _s_for_floor(FRONT_FLOOR)
	var s_door := _s_for_floor(DOOR_FLOOR)
	# FLOORS first. Between two rooms the join is FIXED (owner round 14 — "depending on where you move
	# to the corpse's head is either in one room or the other. The head didn't move, the perspective of
	# the floor moved"): the rooms' floors are painted art that never moves, so their join must not
	# either — each floor runs to its own module edge and a wooden saddle covers the line. Only at the
	# two END walls (no room beyond) does the facing room's floor run on to the wall's base line (from its fixed eye).
	for b in boundaries:
		var xb: float = b["x"]
		if b["left"] == null or b["right"] == null:
			var eye: float = end_eye(b)
			var room_f = facing_room(b, eye)
			if room_f != null:
				_floor_wedge(eye, xb, room_f, eye < xb)
		elif b["door"]:
			_threshold(xb)
	for b in boundaries:
		var xb: float = b["x"]
		var interior: bool = b["left"] != null and b["right"] != null
		if interior:
			_door_frame(xb, b["door"])
			continue
		# An END wall: drawn from its fixed eye. The face that points at it: eye LEFT of the wall → the
		# wall's left face, i.e. the right wall of the LEFT room (and vice versa).
		var cx: float = end_eye(b)
		_kx = 0.0
		var cam_left: bool = cx < xb
		var room = facing_room(b, cx)
		var face_x: float = xb - HALF_T if cam_left else xb + HALF_T
		if room == null:
			continue      # looking at an end wall from outside the room — never happens in play
		var cols: Array = _column(room, cam_left)
		if b["outside"]:
			_front_door(cx, xb, face_x, cols, s_door, s_front)
		else:
			_face(cx, face_x, 1.0, s_front, 0, ROWS, cols, FACE_SHADE)
			_slab(cx, xb, s_front, 0, ROWS, CUT_COL)
		# the corner where the wall meets the back wall
		draw_line(_p(cx, face_x, TOP, 1.0), _p(cx, face_x, SEAM, 1.0), Color(0, 0, 0, 0.25), 1.0)
	_kx = 0.0


func _door_frame(xb: float, door: bool) -> void:
	draw_door_frame(self, xb, door)


## The doorway between two rooms, straight on and STATIC (see HEAD_Y): the wall over the door seen
## cut (dark section between two plaster skims) from the ceiling down to the head casing; then the
## door frame's timber jamb down to the floor at the back of the opening, lit on its left edge, a
## stop line down it and a plinth block at its foot; the saddle (_threshold) carries on across the
## floor from there. It stands exactly on the join between the two rooms' walls and floors.
## Static, on any canvas item, in the room's space: the walls draw it, and so does the cover laid over a player pressed against the wall beside the doorway
## (stealth_spot.gd — the frame is what they are behind).
static func draw_door_frame(ci: CanvasItem, xb: float, door: bool) -> void:
	var l := xb - FRAME_HALF
	var w := FRAME_HALF * 2.0 + 1.0
	var foot := DOOR_FLOOR
	var head := HEAD_Y if door else foot
	# the wall over the door (all the way down when there's no doorway)
	ci.draw_rect(Rect2(l, TOP, w, head - TOP), SECTION_COL)
	ci.draw_rect(Rect2(l, TOP, 1.0, head - TOP), PLASTER_COL)
	ci.draw_rect(Rect2(l + w - 1.0, TOP, 1.0, head - TOP), PLASTER_COL)
	ci.draw_rect(Rect2(l + 1.0, TOP, 1.0, head - TOP), Color(0.47, 0.43, 0.37))
	ci.draw_rect(Rect2(l + w - 2.0, TOP, 1.0, head - TOP), Color(0.47, 0.43, 0.37))
	if not door:
		return
	# the head casing, a touch wider than the jamb
	ci.draw_rect(Rect2(l - 1.0, head, w + 2.0, HEAD_H), TRIM_COL)
	ci.draw_rect(Rect2(l - 1.0, head, w + 2.0, 1.0), TRIM_LT)
	ci.draw_rect(Rect2(l - 1.0, head + HEAD_H - 1.0, w + 2.0, 1.0), TRIM_DK)
	# the jamb
	var j0 := head + HEAD_H
	ci.draw_rect(Rect2(l, j0, w, foot - j0), TRIM_COL)
	ci.draw_rect(Rect2(l, j0, 1.0, foot - j0), TRIM_LT)
	ci.draw_rect(Rect2(l + w - 1.0, j0, 1.0, foot - j0), TRIM_DK)
	ci.draw_rect(Rect2(xb, j0 + 2.0, 1.0, foot - j0 - PLINTH_H - 2.0), TRIM_DK)       # the door stop
	# the plinth block at its foot
	ci.draw_rect(Rect2(l - 1.0, foot - PLINTH_H, w + 2.0, PLINTH_H), TRIM_COL)
	ci.draw_rect(Rect2(l - 1.0, foot - PLINTH_H, w + 2.0, 1.0), TRIM_LT)
	ci.draw_rect(Rect2(l - 1.0, foot - PLINTH_H, 1.0, PLINTH_H), TRIM_LT)
	ci.draw_rect(Rect2(l + w, foot - PLINTH_H, 1.0, PLINTH_H), TRIM_DK)


func _floor_wedge(cx: float, xb: float, room: Node, room_is_left: bool) -> void:
	var ext: Texture2D = _floor_ext(room)
	for poly in wedge_polys(cx, xb, room, room_is_left):
		var col: Color = poly["col"]
		draw_polygon(poly["pts"], PackedColorArray([col, col, col, col]), poly["uvs"], ext)


## The floor that runs on past an END wall's module edge, as the rows it is drawn in: [{pts, uvs, col}], one per floor row (1 px tall), top to bottom.
## The triangle between the module edge (x = xb) and the wall's base line x_w(y) = cx + (xb−cx)·s(y) - zero at the seam, widest at the front - is still the room's floor. It is painted from
## the module's perspective floor export, which runs FLOOR_EXT_M px past each edge, and each row wears the shade the module keeps at that edge in that row (`wedge_keep`): the floor is the
## same colour either side of the module's edge (it was lit in full out here and shaded in there: a bright triangle, owner round 52d). Pure: it reads no camera.
static func wedge_polys(cx: float, xb: float, room: Node, room_is_left: bool) -> Array:
	var out: Array = []
	var ew: float = MODULE_W + 2.0 * FLOOR_EXT_M                  # the export's width (tools/art pixlib.floor_ext)
	var bot := minf(TOP + float(MOD_ROWS), BAND_BOTTOM)
	var span := float(MOD_ROWS - ROWS)                            # the floor strip's rows
	var u_edge := (FLOOR_EXT_M + (MODULE_W if room_is_left else 0.0)) / ew
	var keep: PackedFloat32Array = wedge_keep(room, room_is_left)
	for k in range(int(bot - SEAM)):
		var y0: float = SEAM + float(k)
		var y1: float = y0 + 1.0
		var o0: float = clampf((xb - cx) * (_s_for_floor(y0) - 1.0), -FLOOR_EXT_M, FLOOR_EXT_M)
		var o1: float = clampf((xb - cx) * (_s_for_floor(y1) - 1.0), -FLOOR_EXT_M, FLOOR_EXT_M)
		var v0: float = float(k) / span
		var v1: float = float(k + 1) / span
		var m: float = keep[k] if k < keep.size() else 1.0
		out.append({
			"pts": PackedVector2Array([Vector2(xb, y0), Vector2(xb + o0, y0), Vector2(xb + o1, y1), Vector2(xb, y1)]),
			"uvs": PackedVector2Array([Vector2(u_edge, v0), Vector2(u_edge + o0 / ew, v0), Vector2(u_edge + o1 / ew, v1), Vector2(u_edge, v1)]),
			"col": Color(m, m, m, 1.0)})
	return out


## How much light each floor row of the wedge keeps (1 = all of it): what the module keeps at the edge the wedge runs on from (RoomDepth.edge_alpha at the floor's rows). Index 0 = the
## floor's first row, just under the seam. For the wedge's drawing and for tests.
static func wedge_keep(room: Node, room_is_left: bool) -> PackedFloat32Array:
	var dark: PackedFloat32Array = RoomDepth.edge_alpha(room, room_is_left)
	var out := PackedFloat32Array()
	for r in range(ROWS, MOD_ROWS):
		out.append(1.0 - (dark[r] if r < dark.size() else 0.0))
	return out


func _threshold(xb: float) -> void:
	# A doorway's SADDLE (owner round 14): a wooden strip the wall's width over the FIXED join between
	# the two rooms' floors, from the jamb at the back of the opening to the floor's front edge. It is
	# laid in the floor's own perspective and never moves with the camera — so whatever lies on the
	# floor stays in the room it's in. A lit edge on the left, a shadowed edge on the right, a grain
	# line down it.
	var y0 := DOOR_FLOOR
	var y1 := minf(TOP + float(MOD_ROWS), BAND_BOTTOM)
	var s0 := _s_for_floor(y0)
	var s1 := _s_for_floor(y1)
	var hw := FRAME_HALF + 0.5
	var q := PackedVector2Array([Vector2(xb - hw * s0, y0), Vector2(xb + hw * s0, y0),
		Vector2(xb + hw * s1, y1), Vector2(xb - hw * s1, y1)])
	draw_colored_polygon(q, SADDLE_COL)
	draw_line(q[0], q[3], SADDLE_LT, 1.0)
	draw_line(q[1], q[2], SADDLE_DK, 1.0)
	draw_line((q[0] + q[1]) * 0.5, (q[2] + q[3]) * 0.5, SADDLE_GRAIN, 1.0)
	draw_line(q[0], q[1], SADDLE_DK, 1.0)                         # its back end, against the jamb


func floor_boundary_x(b: Dictionary, cam_x: float, floor_y: float) -> float:
	# Where the floor on one side of boundary `b` meets the other at a floor depth — for tests/tools.
	# Between two rooms: the module edge, whatever the camera. At an end wall: the wall's base line, seen from `cam_x` (the end's `end_eye` in the game).
	var xb: float = b["x"]
	if b["left"] != null and b["right"] != null:
		return xb
	return cam_x + (xb - cam_x) * _s_for_floor(floor_y)


func jamb_x(xb: float, _cam_x: float) -> float:
	# Where an interior doorway's jamb stands on the floor: on the join, wherever the camera is.
	return xb


func _floor_ext(mod: Node) -> Texture2D:
	# The module's perspective floor, FLOOR_EXT_M px past each edge (tools/art: <name>_floor_ext.png —
	# floor only, so nothing standing near the edge is carried on). Each run texture has its own.
	var art = mod.get_node_or_null("Art")
	var path := ""
	if art is Sprite2D and art.texture != null and art.texture.resource_path != "":
		path = art.texture.resource_path.get_basename() + "_floor_ext.png"
	var key := str(mod.get_instance_id()) + ":" + path
	if _exts.has(key):
		return _exts[key]
	var tex: Texture2D = null
	if path != "" and ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		# a placeholder module: its flat colour
		var img := Image.create(int(MODULE_W + 2.0 * FLOOR_EXT_M), MOD_ROWS - ROWS, false, Image.FORMAT_RGBA8)
		var flat := Color(0.4, 0.4, 0.4)
		var rect = mod.get_node_or_null("ColorRect")
		if rect is ColorRect:
			flat = rect.color
		img.fill(flat)
		tex = ImageTexture.create_from_image(img)
	_exts[key] = tex
	return tex


func _front_door(cx: float, xb: float, face_x: float, cols: Array, s_door: float, s_front: float) -> void:
	# The flat's FRONT DOOR in the entrance end wall: a real opening with wall on both sides (the
	# stub to the back wall, a jamb between it and the front cut), an architrave round it, a
	# threshold, and the dark corridor beyond with a sliver of its floor.
	var s_ent := _s_for_floor(ENTRANCE_FRONT)
	if breached:
		_front_door_breached(cx, xb, face_x, cols, s_door, s_ent, s_front)
		return
	_face(cx, face_x, 1.0, s_door, 0, ROWS, cols, FACE_SHADE)          # back stub
	_face(cx, face_x, s_door, s_ent, 0, DOOR_ROWS, cols, FACE_SHADE)   # over the door
	_face(cx, face_x, s_ent, s_front, 0, ROWS, cols, FACE_SHADE)       # front jamb
	var top := TOP + DOOR_ROWS
	var q := PackedVector2Array([_p(cx, face_x, top, s_door), _p(cx, face_x, top, s_ent),
		_p(cx, face_x, SEAM, s_ent), _p(cx, face_x, SEAM, s_door)])
	draw_colored_polygon(q, OUTSIDE_COL)
	# the corridor's floor, just visible past the threshold (the bottom few rows of the opening)
	draw_colored_polygon(PackedVector2Array([_p(cx, face_x, SEAM - 5.0, s_door), _p(cx, face_x, SEAM - 5.0, s_ent),
		_p(cx, face_x, SEAM, s_ent), _p(cx, face_x, SEAM, s_door)]), CORRIDOR_FLOOR)
	# architrave: head + both jambs, a light inner edge, and the threshold across the floor
	draw_line(_p(cx, face_x, top - 1.0, s_door), _p(cx, face_x, top - 1.0, s_ent), TRIM_COL, 3.0)
	draw_line(_p(cx, face_x, top - 1.0, s_door), _p(cx, face_x, SEAM, s_door), TRIM_COL, 3.0)
	draw_line(_p(cx, face_x, top - 1.0, s_ent), _p(cx, face_x, SEAM, s_ent), TRIM_COL, 3.0)
	draw_line(_p(cx, face_x, top + 1.0, s_door), _p(cx, face_x, top + 1.0, s_ent), TRIM_LT, 1.0)
	draw_line(_p(cx, face_x, SEAM, s_door), _p(cx, face_x, SEAM, s_ent), THRESHOLD, 2.0)
	_slab(cx, xb, s_front, 0, ROWS, CUT_COL)


# --- a BREACHED front door, from the inside ------------------------------------------------------------------------------------
# Owner round 45b: "for a breach apartment, visually the doorway still looks like a regular doorway. It should also look breached from
# the inside too." Whatever came through came IN: the door is torn off its hinges (a splintered stile and a torn panel still hang from the
# back jamb), the architrave is ripped away (a stub of jamb, a casing board sagging from the head), the wall round the opening is chewed
# back to its core, and the corridor beyond is no longer black - its light spills across the boards. Planks and plaster lie on the floor.
# Everything is a pure function of the flat (`_breach_seed`) and drawn in the same (depth u across the opening, wall row) frame as the
# clean door, so it shifts with the camera exactly as the clean one does. `u` = 0 at the back jamb, 1 at the front jamb.
const WRECK_WOOD := Color(0.30, 0.20, 0.12)
const WRECK_WOOD_LT := Color(0.50, 0.36, 0.22)
const WRECK_CORE := Color(0.12, 0.10, 0.09)
const WRECK_LATH := Color(0.42, 0.32, 0.21)
const HINGE_STEEL := Color(0.55, 0.57, 0.60)
const SPILL := Color(0.62, 0.74, 0.95)


func _dp(cx: float, face_x: float, s_door: float, s_ent: float, u: float, y: float) -> Vector2:
	return _p(cx, face_x, y, lerpf(s_door, s_ent, u))


func _front_door_breached(cx: float, xb: float, face_x: float, cols: Array, s_door: float, s_ent: float, s_front: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _breach_seed
	var into := -1.0 if cx < xb else 1.0                  # toward the room's inside along x
	_face(cx, face_x, 1.0, s_door, 0, ROWS, cols, FACE_SHADE)          # back stub
	_face(cx, face_x, s_door, s_ent, 0, DOOR_ROWS, cols, FACE_SHADE)   # over the door
	_face(cx, face_x, s_ent, s_front, 0, ROWS, cols, FACE_SHADE)       # front jamb
	var top := TOP + DOOR_ROWS
	var foot := SEAM
	# the wall chewed back round the opening: bites into the back stub, the front jamb and the header, down to the lath / core
	var y := top + 2.0
	while y < foot - 8.0:
		var h := rng.randf_range(4.0, 9.0)
		var bite := rng.randf_range(0.04, 0.17)
		var col := WRECK_CORE if rng.randf() < 0.7 else WRECK_LATH
		draw_colored_polygon(PackedVector2Array([_dp(cx, face_x, s_door, s_ent, 0.0, y), _dp(cx, face_x, s_door, s_ent, 0.0, y + h),
			_dp(cx, face_x, s_door, s_ent, -bite, y + h * rng.randf_range(0.3, 0.8))]), col)
		y += h * rng.randf_range(0.7, 1.0)
	y = top + 3.0
	while y < foot - 12.0:
		var h2 := rng.randf_range(4.0, 8.0)
		var bite2 := rng.randf_range(0.03, 0.13)
		var col2 := WRECK_CORE if rng.randf() < 0.75 else WRECK_LATH
		draw_colored_polygon(PackedVector2Array([_dp(cx, face_x, s_door, s_ent, 1.0, y), _dp(cx, face_x, s_door, s_ent, 1.0, y + h2),
			_dp(cx, face_x, s_door, s_ent, 1.0 + bite2, y + h2 * rng.randf_range(0.3, 0.8))]), col2)
		y += h2 * rng.randf_range(0.7, 1.0)
	var u0 := 0.0
	while u0 < 1.0:                                       # the lintel, knocked up and ragged
		var w := rng.randf_range(0.12, 0.28)
		var up := rng.randf_range(2.0, 7.0)
		var u1 := minf(1.0, u0 + w)
		draw_colored_polygon(PackedVector2Array([_dp(cx, face_x, s_door, s_ent, u0, top), _dp(cx, face_x, s_door, s_ent, u1, top),
			_dp(cx, face_x, s_door, s_ent, (u0 + u1) * 0.5, top - up)]), WRECK_CORE)
		u0 = u1
	# the opening: the corridor's cold light now reaches in (dark above, paler toward its floor)
	draw_polygon(PackedVector2Array([_dp(cx, face_x, s_door, s_ent, 0.0, top), _dp(cx, face_x, s_door, s_ent, 1.0, top),
		_dp(cx, face_x, s_door, s_ent, 1.0, foot), _dp(cx, face_x, s_door, s_ent, 0.0, foot)]),
		PackedColorArray([OUTSIDE_COL, OUTSIDE_COL, Color(0.20, 0.22, 0.29), Color(0.20, 0.22, 0.29)]))
	draw_colored_polygon(PackedVector2Array([_dp(cx, face_x, s_door, s_ent, 0.0, foot - 6.0), _dp(cx, face_x, s_door, s_ent, 1.0, foot - 6.0),
		_dp(cx, face_x, s_door, s_ent, 1.0, foot), _dp(cx, face_x, s_door, s_ent, 0.0, foot)]), Color(0.33, 0.30, 0.27))
	# the architrave ripped away: a jagged stub of the back jamb, the front jamb gone to its plinth, a casing board sagging from the head
	var jag := PackedVector2Array([_dp(cx, face_x, s_door, s_ent, 0.0, foot), _dp(cx, face_x, s_door, s_ent, 0.0, top + 34.0),
		_dp(cx, face_x, s_door, s_ent, 0.05, top + 28.0), _dp(cx, face_x, s_door, s_ent, -0.01, top + 22.0), _dp(cx, face_x, s_door, s_ent, 0.04, top + 16.0)])
	draw_polyline(jag, TRIM_COL, 3.0)
	draw_polyline(PackedVector2Array([_dp(cx, face_x, s_door, s_ent, 1.0, foot), _dp(cx, face_x, s_door, s_ent, 1.0, foot - 13.0),
		_dp(cx, face_x, s_door, s_ent, 0.93, foot - 16.0), _dp(cx, face_x, s_door, s_ent, 1.02, foot - 19.0)]), TRIM_COL, 3.0)
	draw_polyline(PackedVector2Array([_dp(cx, face_x, s_door, s_ent, 0.0, top - 1.0), _dp(cx, face_x, s_door, s_ent, 0.38, top - 1.0),
		_dp(cx, face_x, s_door, s_ent, 0.55, top + 8.0)]), TRIM_COL, 3.0)               # the casing, snapped, drooping
	draw_polyline(PackedVector2Array([_dp(cx, face_x, s_door, s_ent, 0.0, top + 1.0), _dp(cx, face_x, s_door, s_ent, 0.36, top + 1.0),
		_dp(cx, face_x, s_door, s_ent, 0.52, top + 9.0)]), TRIM_LT, 1.0)
	for i in range(7):                                    # splinters: pale slivers poking out of the snapped ends
		var ux := rng.randf_range(-0.04, 0.5) if i % 2 == 0 else rng.randf_range(0.88, 1.04)
		var uy := top + rng.randf_range(10.0, 34.0) if i % 2 == 0 else foot - rng.randf_range(12.0, 22.0)
		var tip := Vector2(rng.randf_range(0.05, 0.14) * (1.0 if i % 2 == 0 else -1.0), rng.randf_range(-6.0, 4.0))
		draw_line(_dp(cx, face_x, s_door, s_ent, ux, uy), _dp(cx, face_x, s_door, s_ent, ux + tip.x, uy + tip.y), WRECK_WOOD_LT, 1.0)
	# what is left of the door: the hinge-side stile still on the back jamb, a torn panel hanging from the top hinge
	draw_colored_polygon(PackedVector2Array([_dp(cx, face_x, s_door, s_ent, 0.0, top + 3.0), _dp(cx, face_x, s_door, s_ent, 0.06, top + 3.0),
		_dp(cx, face_x, s_door, s_ent, 0.09, top + 26.0), _dp(cx, face_x, s_door, s_ent, 0.04, top + 46.0), _dp(cx, face_x, s_door, s_ent, 0.08, foot - 22.0),
		_dp(cx, face_x, s_door, s_ent, 0.0, foot - 16.0)]), WRECK_WOOD)
	draw_colored_polygon(PackedVector2Array([_dp(cx, face_x, s_door, s_ent, 0.05, top + 4.0), _dp(cx, face_x, s_door, s_ent, 0.50, top + 6.0),
		_dp(cx, face_x, s_door, s_ent, 0.40, top + 20.0), _dp(cx, face_x, s_door, s_ent, 0.30, top + 33.0), _dp(cx, face_x, s_door, s_ent, 0.12, top + 38.0)]), WRECK_WOOD)
	draw_line(_dp(cx, face_x, s_door, s_ent, 0.10, top + 12.0), _dp(cx, face_x, s_door, s_ent, 0.42, top + 13.0), WRECK_CORE, 1.0)      # a panel groove
	draw_line(_dp(cx, face_x, s_door, s_ent, 0.10, top + 26.0), _dp(cx, face_x, s_door, s_ent, 0.32, top + 27.0), WRECK_CORE, 1.0)
	draw_line(_dp(cx, face_x, s_door, s_ent, 0.05, top + 4.0), _dp(cx, face_x, s_door, s_ent, 0.50, top + 6.0), WRECK_WOOD_LT, 1.0)  # the broken top edge, lit
	for hy in [top + 8.0, top + 36.0, foot - 28.0]:     # hinge plates, one bent
		var hp := _dp(cx, face_x, s_door, s_ent, 0.0, hy)
		draw_rect(Rect2(hp.x - 1.0, hp.y, 2.5, 3.0), HINGE_STEEL)
	# the room floor: the corridor's light across the boards, planks and plaster where the door and the wall landed
	var floor_near := _p(cx, face_x, foot, lerpf(s_door, s_ent, -0.18))
	var floor_near2 := _p(cx, face_x, foot, lerpf(s_door, s_ent, 1.18))
	var far_a := _p(cx + 0.0, face_x + into * 64.0, foot, lerpf(s_door, s_ent, -0.55))
	var far_b := _p(cx + 0.0, face_x + into * 64.0, foot, lerpf(s_door, s_ent, 1.55))
	var lit := Color(SPILL.r, SPILL.g, SPILL.b, 0.20)
	var dim := Color(SPILL.r, SPILL.g, SPILL.b, 0.0)
	draw_polygon(PackedVector2Array([floor_near, floor_near2, far_b, far_a]), PackedColorArray([lit, lit, dim, dim]))
	for k in range(4):
		var px := face_x + into * rng.randf_range(2.0, 12.0)
		var pu := rng.randf_range(-0.2, 1.2)
		var a := _p(cx, px, foot, lerpf(s_door, s_ent, pu))
		var w := rng.randf_range(2.5, 5.0)
		draw_colored_polygon(PackedVector2Array([a + Vector2(-w, 0.0), a + Vector2(w, 0.0), a + Vector2(rng.randf_range(-1.5, 1.5), -rng.randf_range(1.5, 3.0))]), Color(0.42, 0.39, 0.34))
	for k in range(3):                                    # planks of the door
		var px2 := face_x + into * rng.randf_range(6.0, 30.0)
		var pu2 := rng.randf_range(0.05, 0.85)
		var plen := rng.randf_range(9.0, 20.0)
		var tilt := rng.randf_range(-0.05, 0.05)
		var p0 := _p(cx, px2, foot, lerpf(s_door, s_ent, pu2))
		var p1 := _p(cx, px2 + into * plen, foot, lerpf(s_door, s_ent, pu2 + tilt))
		draw_line(p0, p1, WRECK_WOOD, 2.0)
		draw_line(p0 + Vector2(0.0, -1.0), p1 + Vector2(0.0, -1.0), WRECK_WOOD_LT, 1.0)
	draw_line(_dp(cx, face_x, s_door, s_ent, 0.0, foot), _dp(cx, face_x, s_door, s_ent, 1.0, foot), THRESHOLD.darkened(0.35), 2.0)   # the threshold, scarred
	_slab(cx, xb, s_front, 0, ROWS, CUT_COL)
