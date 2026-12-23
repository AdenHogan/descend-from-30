extends CanvasLayer

# THE SPRINKLER PANEL'S MAP (docs/FIRE_SUPPRESSION.md) — opened at the red box in a maintenance room. Pauses the game like the workbench. A section through the building, the floors
# this room's pipes can reach (WorldState.flood_floors: five either way) stacked as they stand, each showing what its heat sensors read THIS run. Pick one, press FLOOD: one fuse, one
# floor. It opens without a fuse too — a player who has none can still see where the fires are — and a refusal says exactly why. The rules are all in WorldState (flood_refusal /
# flood_floor); this only draws and asks. Lamplight kit (scripts/lamp.gd). Close: ×, ESC.

signal flooded(floor_num: int)

const W := 700.0
const PAD := 26.0
const ROW_H := 34.0
const ROW_GAP := 4.0
const TOP := 74.0
const FOOT := 84.0

var here: int = 0
var selected: int = -1
var rows: Dictionary = {}              # floor -> its FloorRow
var _card: Control = null
var _msg: Label = null
var _fuses: Label = null
var _flood_btn: LampButton = null
var _prev_paused := false


func setup(floor_num: int) -> void:
	here = floor_num


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_panel")      # Game._input closes a visible modal on ESC before the pause menu
	add_child(Lamp.backdrop())
	var floors: Array = WorldState.flood_floors(here)
	var h: float = TOP + float(floors.size()) * (ROW_H + ROW_GAP) + FOOT
	_card = Control.new()
	_card.name = "Card"
	_card.size = Vector2(W, h)
	_card.position = Vector2((1152.0 - W) * 0.5, maxf(8.0, (648.0 - h) * 0.5))
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)
	var glass := LampGlass.new()
	glass.corners = Lamp.ALL
	_card.add_child(glass)
	var title := Lamp.label("SPRINKLERS", "head", Lamp.PX_TITLE, Lamp.TEXT)
	title.position = Vector2(PAD, 16)
	_card.add_child(title)
	_fuses = Lamp.label("", "label", Lamp.PX_LABEL, Lamp.BRASS)
	_fuses.position = Vector2(W - PAD - 40.0 - 14.0 - 200.0, 14)
	_fuses.size = Vector2(200, 40)
	_fuses.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fuses.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_card.add_child(_fuses)
	var x := LampButton.new()
	x.text = "×"
	x.px = Lamp.PX_TITLE
	x.position = Vector2(W - PAD - 40.0, 14)
	x.size = Vector2(40, 40)
	x.custom_minimum_size = Vector2(40, 40)
	x.pressed.connect(close)
	_card.add_child(x)
	for i in floors.size():
		var r := FloorRow.new()
		r.floor_num = int(floors[i])
		r.here = r.floor_num == here
		r.position = Vector2(PAD, TOP + float(i) * (ROW_H + ROW_GAP))
		r.size = Vector2(W - 2.0 * PAD, ROW_H)
		r.pressed.connect(select.bind(r.floor_num))
		_card.add_child(r)
		rows[r.floor_num] = r
	_msg = Lamp.label("", "body", Lamp.PX_BODY, Lamp.SOFT, true)
	_msg.position = Vector2(PAD, h - FOOT + 18.0)
	_msg.size = Vector2(W - 2.0 * PAD - 190.0, 50)
	_msg.custom_minimum_size = Vector2(_msg.size.x, 0)
	_card.add_child(_msg)
	_flood_btn = LampButton.new()
	_flood_btn.text = "FLOOD"
	_flood_btn.solid = true
	_flood_btn.px = Lamp.PX_NAME
	_flood_btn.position = Vector2(W - PAD - 170.0, h - FOOT + 18.0)
	_flood_btn.size = Vector2(170, 46)
	_flood_btn.custom_minimum_size = Vector2(170, 46)
	_flood_btn.pressed.connect(press_flood)
	_card.add_child(_flood_btn)
	visible = false


func open() -> void:
	_prev_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	Ledger.play("sheet", -7.0)
	# start on the nearest floor that can be flooded, below first: that is the one in the way
	selected = -1
	var best := 99
	for f in rows:
		var st := WorldState.fire_intensity(f)
		if st == WorldState.FIRE_LIGHT or st == WorldState.FIRE_BLAZE:
			var d: int = absi(f - here) * 2 + (1 if f > here else 0) - (20 if st == WorldState.FIRE_BLAZE else 0)
			if d < best:
				best = d
				selected = f
	refresh()
	if selected >= 0:
		rows[selected].grab_focus()
	elif not rows.is_empty():
		rows[here if rows.has(here) else rows.keys()[0]].grab_focus()


func close() -> void:
	if not visible:
		return
	Ledger.play("page", -12.0)
	visible = false
	get_tree().paused = _prev_paused


## The panel's own way out, as the workbench has (Game._input shuts it first, but only while the HUD is up).
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func select(floor_num: int) -> void:
	selected = floor_num
	refresh()


func refresh() -> void:
	var n := WorldState.fuse_count()
	_fuses.text = "FUSES %d" % n
	for f in rows:
		rows[f].chosen = f == selected
		rows[f].read()
	var why := WorldState.flood_refusal(here, selected) if selected >= 0 else "No fire in reach of these pipes."
	_flood_btn.looks_off = why != ""
	if why == "":
		_say("Floor %d. One fuse, and it's gone for good." % selected, Lamp.SOFT)
	else:
		_say(("Floor %d. " % selected if selected >= 0 else "") + why, Lamp.SOFT)


func press_flood() -> void:
	var why := WorldState.flood_refusal(here, selected) if selected >= 0 else "Pick a floor."
	if why != "" or not WorldState.flood_floor(here, selected):
		_flood_btn.refuse()
		_say(why, Lamp.RED)
		return
	var f := selected
	close()
	flooded.emit(f)


func _say(text: String, col: Color) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", col)


# One floor of the section: its number, the corridor with its five doors and the heat along it, and one word for what the sensors read.
class FloorRow extends Button:
	const MAP := preload("res://scripts/building_map.gd")
	const NUM_W := 50.0
	const WORD_W := 128.0
	var floor_num := 0
	var here := false
	var chosen := false
	var stage := -1
	var wet := false
	var heat: Array = []               # world x's the fire was last seen standing at ([] = never seen: the sensors only give the stage)

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for sb in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(sb, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func read() -> void:
		stage = WorldState.fire_intensity(floor_num)
		wet = WorldState.is_floor_flooded(floor_num)
		heat = []
		if stage == WorldState.FIRE_LIGHT or stage == WorldState.FIRE_BLAZE:
			heat = MAP.row_model(floor_num)["fire"]
		queue_redraw()

	func word() -> String:
		if wet:
			return "FLOODED"
		return {-1: "CLEAR", WorldState.FIRE_LIGHT: "FIRE", WorldState.FIRE_BLAZE: "BLAZE", WorldState.FIRE_CHARRED: "BURNT OUT"}.get(stage, "CLEAR")

	func colour() -> Color:
		if wet:
			return Lamp.STEEL
		match stage:
			WorldState.FIRE_LIGHT:
				return Lamp.BRASS_HI
			WorldState.FIRE_BLAZE:
				return Lamp.RED
			WorldState.FIRE_CHARRED:
				return Lamp.DIM
		return Lamp.LABEL

	func _draw() -> void:
		var lit := is_hovered() or has_focus()
		var r := Rect2(Vector2.ZERO, size)
		Lamp.card(self, r, Lamp.CARD if (chosen or lit) else Lamp.WELL, Lamp.BRASS if chosen else (Lamp.EDGE if lit else Lamp.EDGE_DIM), 1.0)
		if chosen:
			Lamp.brackets(self, r, Lamp.BRASS_HI, 8.0, 2.0, Lamp.ALL, 0.0)
		var by := size.y * 0.5 + float(Lamp.PX_LABEL) * 0.33
		Lamp.text(self, "head", Vector2(12, by + 1), str(floor_num), Lamp.PX_BODY, Lamp.BRASS_HI if here else Lamp.TEXT, NUM_W - 14.0)
		# the corridor: a lit strip between two walls, its floor line, five doors, the stairs at either end
		var bx := NUM_W + 4.0
		var bw := size.x - NUM_W - WORD_W - 8.0
		var y0 := 5.0
		var y1 := size.y - 5.0
		draw_rect(Rect2(bx, y0, bw, y1 - y0), Color(0.03, 0.022, 0.015))
		var to_x := func(wx: float) -> float: return bx + clampf((wx - 115.0) / 1120.0, 0.0, 1.0) * bw
		if stage == WorldState.FIRE_LIGHT or stage == WorldState.FIRE_BLAZE:
			var xs: Array = heat.duplicate()
			if xs.is_empty():                           # nobody has been there: the stage's own spread about where it broke out
				var ox: float = WorldState.get_fire_origin_x(floor_num)
				if stage == WorldState.FIRE_LIGHT:
					xs = [ox - 30.0, ox + 22.0]
				else:
					for k in 14:
						xs.append(170.0 + 76.0 * float(k))
			for wx in xs:
				var cx: float = to_x.call(float(wx))
				for g in 5:
					var gw := 34.0 - 6.0 * float(g)
					draw_rect(Rect2(clampf(cx - gw * 0.5, bx, bx + bw - gw), y0, gw, y1 - y0), Color(0.85, 0.32, 0.10, 0.045))
			for i in xs.size():
				_flame(to_x.call(float(xs[i])), y1 - 1.0, (13.0 if stage == WorldState.FIRE_BLAZE else 9.0) + 3.0 * float((i * 7 + floor_num) % 3))
		elif stage == WorldState.FIRE_CHARRED:
			for i in 26:
				var h := 4.0 + float((i * 5 + floor_num * 3) % 9)
				draw_rect(Rect2(bx + 4.0 + float(i) * (bw - 10.0) / 26.0, y1 - h, 5.0 + float(i % 3) * 3.0, h), Color(0.16, 0.14, 0.12))
		elif wet:
			for i in 40:
				var dx := bx + 6.0 + fmod(float(i) * 37.0, bw - 12.0)
				var dy := y0 + 1.0 + float((i * 11) % 14)
				draw_line(Vector2(dx, dy), Vector2(dx - 1.0, dy + 5.0), Color(Lamp.STEEL, 0.55), 1.0)
		var line: Color = Lamp.BRASS_DIM if (chosen or lit) else Lamp.EDGE
		draw_rect(Rect2(bx, y0, bw, y1 - y0), line, false, 1.0)
		for apt in WorldState.APARTMENT_X:
			var ax: float = to_x.call(float(WorldState.APARTMENT_X[apt]))
			draw_rect(Rect2(ax - 4.0, y1 - 14.0, 8.0, 14.0), Color(0.10, 0.075, 0.045, 0.9))
			draw_rect(Rect2(ax - 4.0, y1 - 14.0, 8.0, 14.0), line, false, 1.0)
		if here:
			draw_circle(Vector2(to_x.call(959.0), y1 - 6.0), 4.0, Lamp.BRASS_HI)
		Lamp.text(self, "label", Vector2(size.x - WORD_W + 4.0, by), word(), Lamp.PX_LABEL, colour(), WORD_W - 14.0, HORIZONTAL_ALIGNMENT_RIGHT)

	func _flame(cx: float, base: float, h: float) -> void:
		var w := h * 0.62
		draw_colored_polygon(PackedVector2Array([Vector2(cx - w * 0.5, base), Vector2(cx - w * 0.42, base - h * 0.45), Vector2(cx - w * 0.08, base - h), Vector2(cx + w * 0.16, base - h * 0.6),
			Vector2(cx + w * 0.42, base - h * 0.68), Vector2(cx + w * 0.5, base)]), Color(0.86, 0.36, 0.12))
		draw_colored_polygon(PackedVector2Array([Vector2(cx - w * 0.24, base), Vector2(cx - w * 0.04, base - h * 0.55), Vector2(cx + w * 0.26, base)]), Color(0.98, 0.76, 0.34))
