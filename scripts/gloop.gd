extends Node2D

# THE GLOOP (round 51e; owner 2026-12-05: the Bulb's globs "potentially leave a green residue on the floor"; what it DOES was left to us): the heap of green mucus a glob leaves where it comes down. The picture is the
# concept's own puddle (tools/art/creatures.py `write_mucus` -> assets/monsters/bulb/Gloop.png: one row per glob of the fan, the splash spreading over GLOOP_AGES, then the heap that stays). It is STICKY: while the
# player's feet are in it they walk at SLOW of their speed (scripts/ground_slow.gd) - no damage - so the ring of heaps round a Bulb is a toll on the way in (and out), not a wall; rolling is not slowed. It lies for LIFE
# seconds, thins away over FADE, and goes: a floor left and entered again has none (nothing is remembered). The width that slows is the width that is drawn (HALF_WIDTH, read off the drawing into monsters.json).

const SHEET := preload("res://assets/monsters/bulb/Gloop.png")
const GROUND_SLOW := preload("res://scripts/ground_slow.gd")
const EnemyFeet := preload("res://scripts/enemy_feet.gd")

const ROWS := 4
const AGES := [0.02, 0.05, 0.09, 0.16, 0.26, 0.50]            # tools/art/creatures.py GLOOP_AGES: seconds since the glob landed, one frame each (the last holds)
const FLOOR_AT := Vector2(42.0, 28.0)                          # the floor line at the heap's middle, in the cell (monsters.json bulb.gloop.floor): the node's origin is that pixel
const HALF_WIDTH := [20.6, 22.8, 22.1, 21.3]                   # px each side of the middle the heap is drawn at full spread (monsters.json bulb.gloop.half_width)
const SLOW := 0.5                                              # x the walking speed while a foot is in it
const FEET_SLACK := 6.0                                        # a foot is wider than a point: the heap catches a body this far past its drawn edge
const PLANE_TOLERANCE := 24.0                                  # feet this far off the floor line it lies on (the balcony plane, a flat's other lane) are not in it
const LIFE := 25.0
const FADE := 3.0

var row: int = 0
var _age: float = 0.0
var _sprite: Sprite2D = null
var _player: Node2D = null


func setup(glob_row: int) -> void:
	row = clampi(glob_row, 0, ROWS - 1)


func _ready() -> void:
	z_index = 0                                     # the floor layer: bodies stand over it, like a corpse
	add_to_group("gloop")
	_player = get_tree().get_first_node_in_group("player")
	_sprite = Sprite2D.new()
	_sprite.texture = SHEET
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.offset = -FLOOR_AT
	add_child(_sprite)
	_show_frame()


func half_width() -> float:
	return float(HALF_WIDTH[row])


## Is a body whose feet stand at (x, feet_y) standing in it?
func covers(x: float, feet_y: float) -> bool:
	return absf(x - global_position.x) <= half_width() + FEET_SLACK and absf(feet_y - global_position.y) <= PLANE_TOLERANCE


func _frame_index() -> int:
	var i := 0
	for j in range(AGES.size()):
		if _age >= float(AGES[j]):
			i = j
	return i


func _show_frame() -> void:
	if _sprite == null:
		return
	var cell_w: int = int(SHEET.get_width() / float(AGES.size()))
	var cell_h: int = int(SHEET.get_height() / float(ROWS))
	_sprite.region_rect = Rect2(_frame_index() * cell_w, row * cell_h, cell_w, cell_h)
	_sprite.modulate.a = 1.0 if _age <= LIFE else clampf(1.0 - (_age - LIFE) / FADE, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= LIFE + FADE:
		queue_free()
		return
	_show_frame()
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if not is_instance_valid(_player):
			return
	if bool(_player.get("is_rolling")):
		return                                      # a roll is not slowed by it
	var below: float = EnemyFeet.collision_bottom(_player)
	var feet_y: float = _player.global_position.y + (below if below > 0.0 else 33.0)
	if covers(_player.global_position.x, feet_y):
		GROUND_SLOW.note(SLOW)
