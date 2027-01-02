class_name HouseNeeds
extends LampNeeds

## The workbench's checklist in HouseLook: what a level takes at the left, what you have at the right, mint when it is enough and coral when it is not. The rows and the plain `text` are LampNeeds's own.


func tall() -> float:
	return HouseLook.LINE * float(rows.size())


func _draw() -> void:
	for i in rows.size():
		var r: Dictionary = rows[i]
		var y: float = HouseLook.LINE * float(i) + 21.0
		var have: String = String(r["have"])
		have = have.left(1).to_upper() + have.substr(1)
		var col: Color = HouseLook.MINT if bool(r["ok"]) else HouseLook.CORAL
		var left: String = "%s: %s" % [r["label"], r["need"]]
		HouseLook.write(self, Vector2(0, y), left, HouseLook.CHALK, 380.0)
		var room: float = size.x - minf(HouseLook.wide(left), 380.0) - 24.0
		HouseLook.write(self, Vector2(size.x - minf(HouseLook.wide(have), room), y), have, col, room)
