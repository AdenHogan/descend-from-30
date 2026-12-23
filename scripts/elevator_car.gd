extends Node2D
# The drawn interior of the elevator car (used by elevator_interior.gd). A snug but
# not cramped car — roomy enough for the rider AND a future NPC without squeezing,
# keeping a believable elevator shape (not a spacious hall). Drawn in WORLD space
# centred on the origin so the manager's Camera2D frames it and RUMBLES the whole view
# (car + occupants) together. A dark shaft fills the screen around it.
#
# Motion (phase == "moving") is shown by soft, dim COOL light bands sweeping down/up the
# BACK WALL — passing-floor light washing through — plus the camera rumble and the
# ticking floor counter. (No bright side-wall bars; those read as tacky signage.)

const HALF_W := 96.0                 # interior 192 wide  (holds two without a squeeze)
const HALF_H := 80.0                 # interior 160 tall

var phase: String = "idle"          # "idle" | "moving" | "arriving"
var direction: int = -1             # -1 down, +1 up
var door_open: float = 0.0          # 0 closed .. 1 fully open (the manager tweens it on arrival)
var _sweep: float = 0.0             # scroll offset for the passing-floor light sweep

# The car itself is two pictures (tools/art/lift_car.py, round 59): the inside with its doorway cut out, and one door panel. Behind the doorway stands the corridor of the floor the lift has come to
# (the floor's own art, on the same feet line as the car), then the two panels; the car goes over them, so an opening door slides away behind the wall.
const CAR_TEX := preload("res://assets/rooms/lift_car.png")
const DOOR_TEX := preload("res://assets/rooms/lift_door.png")
const DOORWAY := Rect2(42, 45, 108, 96)      # in the car picture (tools/art/lift_car.py DOOR)
const HALL_FEET_ROW := 166                   # the corridor art's row that meets the car's sill: the front of the skirting's floor
const HALL_AT_X := 338                       # ...and the column the doorway looks out on: a stretch of wall between two doors

var floor_num: int = 0                       # whose corridor shows through the opening doors (the manager sets it)
var _hall: Texture2D = null
var _hall_of: int = -1


func _process(delta: float) -> void:
	if phase == "moving":
		_sweep += delta * 150.0
	queue_redraw()


func _draw() -> void:
	# Dark shaft/void filling the screen behind the car.
	draw_rect(Rect2(-4000, -4000, 8000, 8000), Color(0.03, 0.03, 0.04))
	var at := Vector2(-HALF_W, -HALF_H)
	var way := Rect2(at + DOORWAY.position, DOORWAY.size)
	draw_rect(way, Color(0.05, 0.05, 0.06))
	if door_open > 0.01:
		_draw_hallway(way)
	# Two sliding panels, each going away behind the wall on its own side.
	var slide: float = round(door_open * DOORWAY.size.x * 0.5)
	var half: float = DOORWAY.size.x * 0.5
	if slide < half:
		var part := Vector2(half - slide, DOORWAY.size.y)
		draw_texture_rect_region(DOOR_TEX, Rect2(way.position, part), Rect2(Vector2(slide, 0), part))
		draw_set_transform(Vector2(way.end.x, way.position.y), 0.0, Vector2(-1, 1))
		draw_texture_rect_region(DOOR_TEX, Rect2(Vector2.ZERO, part), Rect2(Vector2(slide, 0), part))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_texture(CAR_TEX, at)
	# Passing-floor light washing over the back wall.
	if phase == "moving":
		_draw_sweep(-HALF_W + 17.0, HALF_W * 2.0 - 34.0, -HALF_H + 14.0, 130.0)


## The corridor beyond the doors: that floor's own wall and floor.
func _draw_hallway(way: Rect2) -> void:
	if _hall == null or _hall_of != floor_num:
		_hall_of = floor_num
		var bf := preload("res://scripts/building_floors.gd")
		var path: String = bf.corridor_art_path(clampi(floor_num, 1, 29), WorldState.current_run)
		_hall = load(path) if ResourceLoader.exists(path) else null
	if _hall == null:
		return
	var src := Rect2(Vector2(HALL_AT_X, HALL_FEET_ROW - DOORWAY.size.y), DOORWAY.size)
	draw_texture_rect_region(_hall, way, src, WorldState.ambient_color(floor_num).lerp(Color.WHITE, 0.25))


func _draw_sweep(x0: float, w: float, y0: float, span: float) -> void:
	# A couple of soft, dim, cool light bands drifting across the back wall — like the
	# car passing floor lights. Feathered (stacked low-alpha rects), no hard edges.
	var spacing := span * 0.75
	var scroll := _sweep if direction > 0 else -_sweep
	for i in range(3):
		var yy := y0 + fposmod(i * spacing + scroll, span + spacing) - spacing * 0.5
		for k in range(-5, 6):
			var a: float = 0.10 * (1.0 - absf(k) / 6.0)
			draw_rect(Rect2(x0, yy + k * 3.0, w, 3.0), Color(0.72, 0.8, 0.95, a))
