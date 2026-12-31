extends Node2D

# THE CITY, CLIPPED AND PANNING (owner round 33 — "walking past the window, the image in the background is static. I think there
# should be a bit of movement back there, as if the scene of the city remains in place, but because you're passing by the window
# it looks like it is moving in the distance as you walk by. You could extend the city image a little and then allow for the view
# to pan slightly as you go left to right and back. This should be implemented for balcony openings too.")
#
# A clip parent: it draws its MASK (the glass rectangle, or a mask texture — the balcony's bare-view pixels) and clips its
# children to it. FAR holds the skyline sprite and everything standing on it (fires, smoke, blasts, an aircraft light —
# scripts/city_fx.gd puts them there); the rain is NOT in FAR — it's weather on the near side of the glass, it stays put.
# Every view is drawn `pan` px wider than its opening on each side (tools/art/cityscape.py PAN), and FAR slides with the
# viewer: offset = (viewer x - the opening's x) x PARALLAX, in whole pixels (pixel art stays crisp), clamped to ±pan — a far
# scene seen through a hole drifts as your view of it changes. The viewer is the CAMERA, not the player (owner round 34 — "the
# city moves when the player moves, not when the camera moves. It's jarring when entering an apartment where the camera is
# still fixed to the left"): parallax is what the eye sees, so with the camera pinned at an end wall and the player walking, the
# city stays put; it only drifts when the picture itself scrolls. Pure visuals.

const PARALLAX := 0.06

# THE ROOFS ACROSS THE WAY (round 59 — "make sure our backgrounds have that good depth"): a second picture in front of FAR (tools/art/cityscape.py
# `near_row`). Being nearer it slides FASTER as the camera goes past, and it stands HIGHER in the opening the lower the floor: from the thirtieth you
# look down on the chimney pots, from the second you look across at the windows under them.
const NEAR_PARALLAX := 0.10
const TOP_FLOOR := 30
const LIFT_TOP := -8.0                 # px the near row is lifted at the top of the building (minus = it sits lower) …
const LIFT_FOOT := 9.0                 # … and at its foot: never more than the rows it was drawn with past its bottom edge (cityscape.py NEAR_LIFT)

var far: Node2D = null
var near: Sprite2D = null
var near_pan: float = 0.0
var _near_home := Vector2.ZERO         # its top-left at rest, before the slide and the lift
var pan: float = 0.0                   # max slide each way, px
var centre_local := Vector2.ZERO       # the opening's centre in this node's space (the window's glass / the balcony doorway)
var mask_rect := Rect2()               # a rectangular mask (a window's glass) …
var mask_tex: Texture2D = null         # … or a texture's opaque pixels (the balcony's bare view)
var mask_at := Vector2.ZERO            # where the mask texture's top-left sits


func setup_view(pan_px: float, centre: Vector2 = Vector2.ZERO) -> void:
	pan = maxf(0.0, pan_px)
	centre_local = centre
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	if far == null:
		far = Node2D.new()
		far.name = "Far"
		add_child(far)
	queue_redraw()


func set_mask_rect(r: Rect2) -> void:
	mask_rect = r
	mask_tex = null
	queue_redraw()


func set_mask_texture(t: Texture2D, at: Vector2) -> void:
	mask_tex = t
	mask_at = at
	queue_redraw()


## Lays the near row over FAR (call it after `setup_view`, before anything on the near side of the glass is added). `top_left` = the FAR picture's top-left in
## this node's space; `sizes` = the art's `_sizes`. No picture, no row: never a crash.
func add_near(path: String, top_left: Vector2, sizes: Dictionary, floor_n: int) -> void:
	if not ResourceLoader.exists(path):
		return
	near_pan = maxf(pan, float(sizes.get("near_pan", pan)))
	_near_home = top_left - Vector2(near_pan - pan, 0.0)
	near = Sprite2D.new()
	near.name = "Near"
	near.texture = load(path)
	near.centered = false
	near.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	near.material = load("res://scripts/city_fx.gd").unshaded()       # outside: the room's lights and the night's dark do not touch it
	near.position = _near_home
	add_child(near)
	set_floor(floor_n)


## Which floor this opening is on: how high the roofs across the way stand in it.
func set_floor(floor_n: int) -> void:
	if near != null and is_instance_valid(near):
		near.position.y = _near_home.y - lift_for(floor_n)


## Whole px the near row is lifted on a floor: rising steadily from the top of the building to its foot.
static func lift_for(floor_n: int) -> float:
	var down := clampf(float(TOP_FLOOR - floor_n) / float(TOP_FLOOR - 1), 0.0, 1.0)
	return roundf(lerpf(LIFT_TOP, LIFT_FOOT, down))


## The slide for a viewer at world x, for an opening at world x: whole pixels, never past ±pan.
static func offset_for(viewer_x: float, opening_x: float, pan_px: float, rate: float = PARALLAX) -> float:
	if pan_px <= 0.0:
		return 0.0
	return clampf(roundf((viewer_x - opening_x) * rate), -pan_px, pan_px)


func _process(_delta: float) -> void:
	if far == null:
		return
	far.position.x = offset_now()
	if near != null and is_instance_valid(near):
		near.position.x = _near_home.x + offset_now(near_pan, NEAR_PARALLAX)


## The slide right now: the active camera's centre against this opening's (0 with no camera — a headless / mid-change moment).
func offset_now(pan_px: float = pan, rate: float = PARALLAX) -> float:
	var cam := get_viewport().get_camera_2d() if is_inside_tree() else null
	if cam == null:
		return 0.0
	return offset_for(cam.get_screen_center_position().x, to_global(centre_local).x, pan_px, rate)


func _draw() -> void:
	# The clip mask (never shown itself — CLIP_CHILDREN_ONLY).
	if mask_tex != null:
		draw_texture(mask_tex, mask_at)
	elif mask_rect.size != Vector2.ZERO:
		draw_rect(mask_rect, Color.WHITE)
