class_name LampPips
extends Control

## A stat's ranks as big pixels (the workbench's Tune tab): gold = set, half-lit = staged (not yet applied), dark = still to earn.

var have: int = 0
var staged: int = 0
var cap: int = 0
var box: float = 16.0
var gap: float = 5.0


func setup(have_: int, staged_: int, cap_: int) -> void:
	have = have_
	staged = staged_
	cap = cap_
	queue_redraw()


func _draw() -> void:
	var y := roundf((size.y - box) * 0.5)
	for i in range(cap):
		var r := Rect2(Vector2(float(i) * (box + gap) + 2.0, y), Vector2(box, box))
		draw_rect(r.grow(2.0), Words.INK)
		draw_rect(r, Lamp.BRASS if i < have else (Lamp.BRASS_DIM if i < have + staged else Color(0.17, 0.15, 0.19)))
