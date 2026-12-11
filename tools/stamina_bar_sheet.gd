extends Node

# DEV TOOL - the stamina bar, SEEN (round 54d). Draws the REAL scripts/hud_stamina.gd bar at 1x - the pixels the game puts on screen - into a SubViewport and saves them as plain PNGs, for
# tools/stamina_bar_gifs.sh to magnify (nearest-neighbour: the same pixels, bigger) and caption. Needs a rendering driver:
#
#   xvfb-run -a -s "-screen 0 1152x648x24" godot --rendering-driver opengl3 --fixed-fps 25 res://tools/stamina_bar_sheet.tscn -- --out=DIR [--mode=sheet|timeline|both]
#
# SHEET mode writes sheet.png (one bar per row, ROW_PITCH px apart), sheet_calm.png (the same rows with the "Reduce flashing" option on - in memory only, nothing is saved to the settings
# file) and rows.txt (one label per row). TIMELINE mode plays one scripted spell of play through a live bar, a frame per engine tick, and writes t0000.png ... and timeline.txt (the
# caption of each frame). The bar is driven only through its public API (set_values every time the points change, set_context every frame) exactly as the HUD does it.

const Bar := preload("res://scripts/hud_stamina.gd")
const BAR_W := 170.0                       # the HUD's own STAMINA_BAR_W / _H (the bar is the name row's underline)
const BAR_H := 5.0
const MARGIN := 6                          # room round the bar for the Adrenaline glow
const ROW_PITCH := 14
const GROUND := Color(0.105, 0.098, 0.115, 1.0)

var out_dir := "/tmp/stamina_bar"
var mode := "both"
var _vp: SubViewport = null
var _bars: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--mode="):
			mode = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out_dir)
	await get_tree().process_frame
	if mode == "sheet" or mode == "both":
		await _sheet()
	if mode == "timeline" or mode == "both":
		await _timeline()
	print("stamina_bar_sheet: done -> ", out_dir)
	get_tree().quit(0)


func _make_viewport(w: int, h: int) -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(w, h)
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var ground := ColorRect.new()
	ground.color = GROUND
	ground.size = Vector2(w, h)
	_vp.add_child(ground)


func _new_bar(at: Vector2) -> Control:
	var bar: Control = Bar.new()
	bar.position = at
	bar.size = Vector2(BAR_W, BAR_H)
	_vp.add_child(bar)
	return bar


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _vp.get_texture().get_image()
	img.save_png(path)


# ---- the sheet -------------------------------------------------------------------------------------------------------------------------------------------------------------------

## A moment in the bar's life: `from` -> `cur` points (a drop is a spend: it leaves a tail and, in the reserve, a hot pulse), the numbers it is cut from, `steps` ticks of 1/30 s after the
## change, and the bar's own clock `t` for the animated looks.
func _row(label: String, cur: float, o: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"label": label, "cur": cur}
	r.merge(o, true)
	return r


func _rows() -> Array:
	var lit_t := 0.0                         # a time at which the flicker is lit / dark (it is an irregular stutter, so look for one)
	var dark_t := 0.0
	var t := 0.0
	while t < 2.0:
		if lit_t == 0.0 and Bar.flicker(t, false) > 0.9:
			lit_t = t
		if dark_t == 0.0 and Bar.flicker(t, false) < 0.5:
			dark_t = t
		t += 0.001
	return [
		_row("Full: the reserve block (left) and five shoves", 100.0),
		_row("Joe: a cheaper shove, so seven narrower cells", 100.0, {"push": 12.0}),
		_row("Vivianne: a deeper reserve (36), so four cells", 100.0, {"line": 36.0}),
		_row("Alex: a dearer shove (18)", 100.0, {"push": 18.0}),
		_row("Two shoves later (68 left)", 68.0),
		_row("Just spent: a lighter tail trails the fill", 52.0, {"from": 68.0, "steps": 3}),
		_row("Down to the reserve: the brass block, no cells", 20.0),
		_row("The reserve half gone: amber", 10.0),
		_row("The reserve almost out: red", 3.0),
		_row("Running it down: the block pulses hot (bright)", 10.0, {"from": 14.0, "steps": 2, "t": Bar.HOT_PERIOD * 0.25}),
		_row("... and back to its own colour", 10.0, {"from": 14.0, "steps": 2, "t": Bar.HOT_PERIOD * 0.75}),
		_row("Scavenging, refilling the reserve: it breathes (at rest)", 10.0, {"scav": true, "t": 0.0}),
		_row("... and swells lighter", 10.0, {"scav": true, "t": Bar.BREATH_PERIOD * 0.5}),
		_row("An Ice Pack or a rest: a highlight sweeps the fill", 60.0, {"from": 30.0, "steps": 3, "sweep": 0.5}),
		_row("Collapse: the flash", 0.0, {"down": true, "steps": 1}),
		_row("Down on the floor: dim, a red edge, still refilling", 8.0, {"down": true, "from": 0.0, "steps": 40, "t": Bar.BREATH_PERIOD * 0.5}),
		_row("Adrenaline: a gold glow round the bar (a run is free)", 14.0, {"surge": 8.0, "t": Bar.GLOW_PERIOD * 0.25}),
		_row("Adrenaline, last 2 seconds: it flickers (lit)", 14.0, {"surge": 1.5, "t": lit_t}),
		_row("... and the flicker's dark beat", 14.0, {"surge": 1.5, "t": dark_t}),
	]


func _pose(bar: Control, r: Dictionary) -> void:
	var mx: float = float(r.get("max", 100.0))
	var line: float = float(r.get("line", 20.0))
	var push: float = float(r.get("push", 16.0))
	var scav: bool = bool(r.get("scav", false))
	var surge: float = float(r.get("surge", 0.0))
	var cur: float = float(r["cur"])
	var from: float = float(r.get("from", cur))
	bar.set_process(false)                    # the tool steps the bar itself: every row is the same moment, whatever the frame it renders on
	bar.set_values(from, mx)
	bar.set_context(line, push, scav, surge, false)
	for i in 80:
		bar._process(1.0 / 30.0)              # settle: the fill, the tail, every timer
	if absf(cur - from) > 0.0005:
		bar.set_values(cur, mx)
	if bool(r.get("down", false)):
		bar.set_context(line, push, scav, surge, true)
	for i in int(r.get("steps", 0)):
		bar._process(1.0 / 30.0)
	if r.has("t"):
		bar._t = float(r["t"])
	if r.has("sweep"):
		bar._sweep = float(r["sweep"])
	bar._refresh()
	bar.queue_redraw()


func _sheet() -> void:
	var rows: Array = _rows()
	var w: int = int(BAR_W) + 2 * MARGIN
	var h: int = rows.size() * ROW_PITCH + MARGIN
	var lines: PackedStringArray = PackedStringArray()
	for r in rows:
		lines.append(r["label"])
	var f := FileAccess.open(out_dir.path_join("rows.txt"), FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	for pass_i in 2:
		SettingsManager.reduce_flashing = pass_i == 1       # in memory only: the second sheet is the accessibility option's look
		_make_viewport(w, h)
		_bars.clear()
		for i in rows.size():
			var bar: Control = _new_bar(Vector2(MARGIN, MARGIN + i * ROW_PITCH))
			_bars.append(bar)
		await get_tree().process_frame
		for i in rows.size():
			_pose(_bars[i], rows[i])
		await get_tree().process_frame
		await _save(out_dir.path_join("sheet.png" if pass_i == 0 else "sheet_calm.png"))
		_vp.queue_free()
		_vp = null
		await get_tree().process_frame
	SettingsManager.reduce_flashing = false


# ---- the timeline ----------------------------------------------------------------------------------------------------------------------------------------------------------------

var _pts := 100.0
var _scav := false
var _down := false
var _surge := 0.0
var _caption := ""
var _frame_i := 0


## One spell of play. Each entry is [seconds, what]: "hold" waits, "spend" pays a lump (a shove, a swing), "run" drains 3 a second, "collapse" drops them, "up" gets them up in the scavenge stance,
## "refill" waits for the reserve to refill itself, "surge" starts the Adrenaline clock at that many seconds, "ice" adds an Ice Pack's 25.
func _timeline() -> void:
	var dt: float = 1.0 / 25.0
	var w: int = int(BAR_W) + 2 * MARGIN
	var h: int = int(BAR_H) + 2 * MARGIN
	_make_viewport(w, h)
	var bar: Control = _new_bar(Vector2(MARGIN, MARGIN))
	var Rules = StaminaRules
	var line: float = Rules.RESERVE_LINE
	var push: float = Rules.PUSH_COST
	SettingsManager.reduce_flashing = false
	_pts = Rules.BAR
	_scav = false
	_down = false
	_surge = 0.0
	bar.set_values(_pts, Rules.BAR)
	bar.set_context(line, push, _scav, _surge, _down)
	var captions: PackedStringArray = PackedStringArray()
	var plan: Array = [
		["hold", 1.0, "Full bar"],
		["spend", 16.0, "A shove (16)"], ["hold", 0.6, "A shove (16)"],
		["spend", 16.0, "Another shove (16)"], ["hold", 0.6, "Another shove (16)"],
		["spend", 13.0, "A bat swing (13)"], ["hold", 0.6, "A bat swing (13)"],
		["run", 4.0, "Running: 3 a second"],
		["spend", 16.0, "A shove (16)"], ["hold", 0.5, "A shove (16)"],
		["spend", 16.0, "The emergency shove, from the reserve"], ["hold", 0.5, "The emergency shove, from the reserve"],
		["run", 3.8, "Running the reserve down: the block pulses hot"],
		["collapse", 3.0, "Collapse: nothing moves for three seconds"],
		["up", 0.0, "Up again, scavenging"],
		["refill", 0.0, "The reserve refills by itself - and only to the line"],
		["hold", 0.9, "Back at the line"],
		["surge", 4.0, "Adrenaline: a run costs nothing (the last 4 of its 10 seconds)"],
		["hold", 0.8, "The surge has worn off"],
		["ice", 25.0, "An Ice Pack (+25)"],
		["hold", 1.0, "An Ice Pack (+25)"],
	]
	var idx := 0
	for step in plan:
		var kind: String = step[0]
		var cap: String = step[2]
		match kind:
			"hold":
				for i in int(round(float(step[1]) / dt)):
					await _tick(bar, dt, cap, captions)
			"spend":
				_pts = maxf(_pts - float(step[1]), 0.0)
				bar.set_values(_pts, Rules.BAR)
				await _tick(bar, dt, cap, captions)
			"ice":
				_pts = minf(_pts + float(step[1]), Rules.BAR)
				bar.set_values(_pts, Rules.BAR)
				await _tick(bar, dt, cap, captions)
			"run":
				var n: int = int(round(float(step[1]) / dt))
				for i in n:
					if _pts <= 0.0:
						break
					_pts = maxf(_pts - Rules.RUN_DRAIN * dt, 0.0)
					bar.set_values(_pts, Rules.BAR)
					await _tick(bar, dt, cap, captions)
			"collapse":
				_pts = 0.0
				bar.set_values(_pts, Rules.BAR)
				_down = true
				var n2: int = int(round(float(step[1]) / dt))
				for i in n2:
					_pts = minf(_pts + Rules.REFILL_RATE * dt, line)
					bar.set_values(_pts, Rules.BAR)
					await _tick(bar, dt, cap, captions)
				_down = false
			"up":
				_scav = true
				await _tick(bar, dt, cap, captions)
			"refill":
				while _pts < line - 0.001:
					_pts = minf(_pts + Rules.REFILL_RATE * dt, line)
					bar.set_values(_pts, Rules.BAR)
					await _tick(bar, dt, cap, captions)
				_scav = true
			"surge":
				_scav = false
				_surge = float(step[1])
				while _surge > 0.0:
					await _tick(bar, dt, cap, captions)
					_surge = maxf(_surge - dt, 0.0)
				await _tick(bar, dt, cap, captions)
		idx += 1
	var tf := FileAccess.open(out_dir.path_join("timeline.txt"), FileAccess.WRITE)
	tf.store_string("\n".join(captions) + "\n")
	tf.close()
	_vp.queue_free()
	_vp = null
	await get_tree().process_frame


## One frame of the spell: tell the bar its context (as the HUD does, every frame), let the engine run the bar's own _process for it, then save what it drew.
func _tick(bar: Control, _dt: float, cap: String, captions: PackedStringArray) -> void:
	bar.set_context(StaminaRules.RESERVE_LINE, StaminaRules.PUSH_COST, _scav, _surge, _down)
	await get_tree().process_frame
	await _save(out_dir.path_join("t%04d.png" % _frame_i))
	captions.append(cap)
	_frame_i += 1
