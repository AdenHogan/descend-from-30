extends Node2D

# THE SPLAT OF A SPIT (owner 2026-12-07, of the Pod's glob in the creature GIFs: "it just disappears, and seemingly has no animation for when it connects with the hit box"): what a glob does where it ends.
#   BODY  - it hit a person: the blob flattens against them, bursts into a ragged star, throws drops back the way it came, sags and runs down them in two drips (0.5 s, on top of the body, and it moves with them)
#   FLOOR - it came down on the floor: it squashes, spreads into a thin wet film, throws a crown of drops up that fall as spots, and the film lies there a moment and thins away (2 s)
# Purely cosmetic: it slows no one and hurts no one (the Bulb's gloop is the thing that slows - scripts/gloop.gd). The picture is tools/art/creatures.py `write_spit_hit` -> assets/monsters/spit_hit.png, drawn in the glob's own
# four bands and dark rim (one drawing per thing); its cell, origins and ages are in assets/monsters/monsters.json -> spitter.splat and tests/pod_test.gd compares them with the constants here. The sheet is drawn for a glob that
# came in from the LEFT; one that flew left is mirrored about the cell's middle column, which is the origin's column both times.

const SHEET := preload("res://assets/monsters/spit_hit.png")

const BODY := 0
const FLOOR := 1
const FRAMES := 7
const CELL := Vector2(96.0, 64.0)
const ORIGIN_Y := [32.0, 52.0]                                  # px down the cell: the impact point (BODY) / the floor line under the landing (FLOOR)
const AGES := [[0.00, 0.04, 0.08, 0.13, 0.19, 0.26, 0.34], [0.00, 0.04, 0.08, 0.14, 0.22, 0.32, 0.50]]     # seconds since the impact at which each frame is shown (the last one holds)
const HOLD := [0.40, 0.90]                                      # seconds from the impact until it starts to fade away
const FADE := [0.10, 1.10]                                      # ...and how long that takes

var kind: int = BODY
var _dir: float = 1.0
var _age: float = 0.0
var _sprite: Sprite2D = null


## `splat_kind` BODY or FLOOR; `dir` the way the glob was flying (+1 right, -1 left).
func setup(splat_kind: int, dir: float) -> void:
	kind = clampi(splat_kind, BODY, FLOOR)
	_dir = -1.0 if dir < 0.0 else 1.0


func _ready() -> void:
	z_as_relative = false
	z_index = 2 if kind == BODY else 0                          # over the person it hit (the actors are at 1); the floor's is on the floor, like a corpse or the gloop
	_sprite = Sprite2D.new()
	_sprite.texture = SHEET
	_sprite.region_enabled = true
	_sprite.centered = true
	_sprite.flip_h = _dir < 0.0
	_sprite.offset = Vector2(0.0, CELL.y * 0.5 - float(ORIGIN_Y[kind]))         # the origin pixel sits on the node
	add_child(_sprite)
	_show_frame()


func frame_index() -> int:
	var i := 0
	for j in range(FRAMES):
		if _age >= float(AGES[kind][j]):
			i = j
	return i


## Seconds it is on screen from the impact to its last trace.
func life() -> float:
	return float(HOLD[kind]) + float(FADE[kind])


func _show_frame() -> void:
	if _sprite == null:
		return
	_sprite.region_rect = Rect2(frame_index() * CELL.x, kind * CELL.y, CELL.x, CELL.y)
	_sprite.modulate.a = 1.0 if _age <= float(HOLD[kind]) else clampf(1.0 - (_age - float(HOLD[kind])) / float(FADE[kind]), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= life():
		queue_free()
		return
	_show_frame()
