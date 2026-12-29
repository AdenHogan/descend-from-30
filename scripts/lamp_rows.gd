class_name LampRows
extends Control

## A found weapon's numbers, set beside the one in hand (ItemCompare.card): "Damage 3 ▲ +2" per row under a small caption ("VS KNIFE"). Drawn here, with drawn ▲ / ▼, so the marks are the same on every machine. `text` is a plain dump of what it says (tests, and anything that wants to read it).

const ROW_H := 26.0
const HEAD_H := 28.0

var rows: Array = []
var versus: String = ""
var text: String = ""


## Show an ItemCompare card (an empty one clears and hides it).
func set_card(c: Dictionary) -> void:
	rows = c.get("rows", [])
	versus = String(c.get("vs", ""))
	var lines: PackedStringArray = []
	if versus != "":
		lines.append("vs " + versus)
	for r in rows:
		lines.append("%s  %s  %s" % [r["label"], r["text"], r["delta"]])
	text = "\n".join(lines)
	custom_minimum_size.y = height()
	queue_redraw()


func height() -> float:
	if rows.is_empty():
		return 0.0
	return (HEAD_H if versus != "" else 6.0) + ROW_H * float(rows.size()) + 6.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if rows.is_empty():
		return
	var y := 3.0
	if versus != "":
		Lamp.text(self, "label", Vector2(2.0, 20.0), "VS " + versus.to_upper(), 16, Lamp.LABEL, size.x - 24.0)
		y = HEAD_H - 3.0
	for i in range(rows.size()):
		Lamp.row(self, 2.0, y + ROW_H * float(i), size.x - 6.0, rows[i], 1.0, 98.0, 20, ROW_H)
