extends Control
class_name TutorialCard

# THE INSTRUCTION CARD (round 67; docs/TUTORIAL.md "The card"). A first playtest by somebody who does not play many games: the instructions were small, wordy, scrawled
# on the wall or tucked inside a speech bubble, and did not say what to press on the thing in her hands. So the first run's floor 30 has ONE place for "what do I do
# now": a card at the top of the screen with the button DRAWN on it, two or three words, and one plain line under them. One instruction at a time; it stays up until it
# is DONE; an arrow in the world points at what it is about.
#
# It holds no state of its own about the lesson: every frame it asks TutorialManager.current_task() (which asks the hallway / the flat), so it can never go stale.
# The buttons are drawn from the live bindings of the device in use - keyboard and mouse, a pad in its own family's letters, or the on-screen buttons - so a rebound
# key or a pad picked up half way through changes the card at once. TASKS below holds every word on it.

## `keys`: what to press - an input action, "move" (left / right together) or "click" (mouse only: "or" + a left-click). `sub` may be one line, or one a device.
## `done`: leaving this task means it was done (the card ticks it off); without it the task can also just be stepped away from.
const TASKS := {
	"move": {"title": "Walk", "keys": ["move", "click"], "done": true,
		"sub": {"kbm": "Go left. You can also click where you want to go.", "pad": "Go left, along the corridor.", "touch": "Go left. You can also tap where you want to go."}},
	"goto_3003": {"title": "Go to flat 3003", "keys": ["move", "click"], "sub": "Your neighbour has your spare key."},
	"enter_3003": {"title": "Go in", "keys": ["interact", "click"], "sub": "The door is open."},
	"look": {"title": "Find Mrs Delacroix", "keys": ["move", "click"], "sub": "She must be further in."},
	"shove": {"title": "Shove her back", "keys": ["push"], "done": true, "sub": "A shove buys you a few seconds."},
	"to_scavenge": {"title": "Switch to Scavenge", "keys": ["mode_toggle"], "sub": "Scavenge is for searching. You can't fight in it."},
	"to_combat": {"title": "Switch to Combat", "keys": ["mode_toggle"], "sub": "Combat is for fighting. You can't search in it."},
	"goto_spot": {"title": "Find a weapon", "keys": ["move", "click"], "sub": "Walk to a glowing spot. Something in here will do."},
	"search": {"title": "Search here", "keys": ["take", "click"], "sub": "Stand still until the search is finished."},
	"swing": {"title": "Hit her", "keys": ["attack"], "done": true, "sub": "Get close, face her, and swing. Twice should do it."},
	"backpack": {"title": "Pick up the backpack", "keys": ["take", "click"], "done": true, "sub": "It's by the door. You can carry more with it."},
	"heal": {"title": "Patch yourself up", "keys": ["item_use"], "done": true, "sub": "The bandages are in your hand."},
	"take_key": {"title": "Pick up the key", "keys": ["take", "click"], "done": true, "sub": "She dropped it."},
	"leave": {"title": "Leave the flat", "keys": ["move", "click"], "sub": "Walk back out of the front door."},
	"get_key": {"title": "Go back for the key", "keys": ["move", "click"], "sub": "It's still in 3003."},
	"goto_3002": {"title": "Go to flat 3002", "keys": ["move", "click"], "sub": "You have the key to it now."},
	"door_scavenge": {"title": "Switch to Scavenge", "keys": ["mode_toggle"], "done": true, "sub": "Locks and boards need both hands. Doors are worked in Scavenge."},
	"use_key": {"title": "Use the key", "keys": ["item_context", "click"], "done": true, "sub": "Doors like this want a key, or force."},
	"enter_3002": {"title": "Go in", "keys": ["interact", "click"], "sub": "It's unlocked."},
	"search_room": {"title": "Search the flat", "keys": ["take", "click"], "sub": "Glowing spots can be searched. Take what helps."},
	"hall_fight": {"title": "Hit it, or shove and run", "keys": ["attack", "push"], "done": true, "sub": "You don't have to fight everything."},
	"free": {"title": "Search more, or go down", "keys": [], "sub": "The stairs are at the left end. There's no coming back up."},
}

const TOP := 14.0
const GLYPH_H := 46.0
const PAD := 18.0
const PX_TITLE := MenuLook.TEXT
const PX_SUB := MenuLook.SMALL
const SUB_W := 470.0             # the longest a line under the title may be before it takes two rows
const TICK_TIME := 0.7           # a finished task stays this long with its tick on
const IN_TIME := 0.22
const EDGE := 54.0               # the arrow's distance from the screen edge when what it points at is off the screen

var task: Dictionary = {}        # what TutorialManager says now: {id, at?}
var shown_id: String = ""        # what the card is drawing (the finished task, while its tick is up)
var _tick: float = 0.0
var _in: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS       # a paused teaching beat is when it matters most
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 20
	visible = false


func _process(delta: float) -> void:
	_t += delta
	refresh(delta)


## (Split from _process so a test can step it.)
func refresh(delta: float) -> void:
	task = TutorialManager.current_task()
	var id: String = str(task.get("id", ""))
	if _tick > 0.0:
		_tick -= delta
		if _tick <= 0.0:
			shown_id = ""
	if _tick <= 0.0 and id != shown_id:
		if id != "" and shown_id != "" and bool(TASKS[shown_id].get("done", false)):
			_tick = TICK_TIME
		else:
			shown_id = id
			_in = 0.0
	_in = minf(_in + delta / IN_TIME, 1.0)
	visible = shown_id != "" and (id != "" or _tick > 0.0)
	if visible:
		queue_redraw()


func ticking() -> bool:
	return _tick > 0.0


## The words on a task's card for the device in use.
static func title_of(id: String) -> String:
	return SettingsManager.localize(str(TASKS[id]["title"]))


static func sub_of(id: String) -> String:
	var s = TASKS[id]["sub"]
	if s is Dictionary:
		s = s.get(SettingsManager.last_device, s["kbm"])
	return SettingsManager.localize(str(s))


## What to press for this task on the device in use, as [{kind, label, ...}] - what the card draws and what a test can read.
## kinds: "key", "mouse" (button 1 / 2 / 3), "face" (a pad's round button), "stick", "dpad" (dir), "bumper" (a shoulder / trigger / other pad button), "pill" (an on-screen button), "or".
static func glyphs_of(id: String) -> Array:
	var out: Array = []
	for k in TASKS[id]["keys"]:
		if k == "click":
			if SettingsManager.last_device == "kbm":
				out.append({"kind": "or", "label": "or"})
				out.append({"kind": "mouse", "button": 1, "label": "Left-click"})
		elif k == "move":
			match SettingsManager.last_device:
				"pad": out.append({"kind": "stick", "label": "Left stick"})
				"touch": out.append({"kind": "stick", "label": "Stick"})
				_:
					out.append(action_glyph("move_left"))
					out.append(action_glyph("move_right"))
		else:
			out.append(action_glyph(k))
	return out


const FACE_COLORS := {"j:0": Color(0.35, 0.72, 0.33), "j:1": Color(0.83, 0.27, 0.24), "j:2": Color(0.25, 0.48, 0.85), "j:3": Color(0.90, 0.70, 0.18)}

const TouchStick := preload("res://scripts/touch_stick.gd")

## A sign off the touch buttons, so the card shows what is really on the glass.
static func _sign(ci: CanvasItem, what: String, at: Vector2, col: Color) -> void:
	var cell: int = TouchStick.CELL
	ci.draw_texture_rect_region(TouchStick.SHEET, Rect2((at - Vector2(cell, cell)).round(), Vector2(cell, cell) * 2.0), Rect2(TouchStick.SIGNS.find(what) * cell, 0, cell, cell), col)


static func action_glyph(action: String) -> Dictionary:
	if action == "take":
		action = InteractArbiter.take_action()
	var word: String = SettingsManager.action_text(action)
	if SettingsManager.last_device == "touch":
		if action == "mode_toggle":            # the on-screen switch is labelled with the stance you are IN
			return {"kind": "pill", "label": "SCAVENGE" if WorldState.is_scavenge_mode else "COMBAT", "stance": true}
		if action == "item_use":               # the big button is named for what is in the hand; while searching it is the search, and the hand's own box is what to tap
			return {"kind": "pill", "label": "HEAL" if not WorldState.is_scavenge_mode else "TAP IT"}
		if str(SettingsManager.Scheme.entry(action).get("touch", "")) != "":
			return {"kind": "pill", "label": word, "sign": {"attack": "hit", "interact": "use", "search": "search", "item_context": "force"}.get(action, action)}
	var spec: String = SettingsManager.active_spec(action)
	if spec.begins_with("m:"):
		return {"kind": "mouse", "button": int(spec.substr(2)), "label": word}
	if FACE_COLORS.has(spec):
		return {"kind": "face", "label": word, "spec": spec, "style": SettingsManager.pad_style()}
	if spec in ["j:11", "j:12", "j:13", "j:14"]:
		return {"kind": "dpad", "dir": ["up", "down", "left", "right"][int(spec.substr(2)) - 11], "label": word}
	if spec.begins_with("a:") and int(spec.substr(2, 1)) < 4:
		return {"kind": "stick", "label": word}
	if spec.begins_with("j:") or spec.begins_with("a:"):
		return {"kind": "bumper", "label": word}
	return {"kind": "key", "label": word}


# ---------------------------------------------------------------------------------------------------------------------------------- drawing

## The line under the title, on two rows when it is a long one (never shrunk: it is read by somebody who has never played).
func _sub_lines() -> Array:
	return Array(Lamp.wrap_two("body", sub_of(shown_id), PX_SUB, SUB_W)["lines"])


func _text_w(kind: String, s: String, px: int) -> float:
	return Lamp.font(kind).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static func glyph_w(g: Dictionary, h: float) -> float:
	match str(g["kind"]):
		"or": return Lamp.font("body").get_string_size("or", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		"mouse": return h * 0.72
		"face", "dpad": return h
		"stick": return h * 1.55
	var w: float = Lamp.font("head").get_string_size(str(g["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 32 if str(g["label"]).length() <= 2 else 24).x
	if bool(g.get("stance", false)):
		return h * 1.95                        # (the switch itself: a hand and a blade)
	return maxf(h, w + 26.0) + (54.0 if TouchStick.SIGNS.has(str(g.get("sign", ""))) else 0.0)


## The card's rectangle for what it is showing.
func card_rect() -> Rect2:
	if shown_id == "":
		return Rect2()
	var gs: Array = glyphs_of(shown_id)
	var gw := 0.0
	for g in gs:
		gw += glyph_w(g, GLYPH_H) + 8.0
	var tw: float = maxf(_text_w("head", title_of(shown_id), PX_TITLE), _sub_lines().map(func(l): return _text_w("body", l, PX_SUB)).max())
	var w: float = PAD * 2.0 + gw + (10.0 if gw > 0.0 else 0.0) + tw
	return Rect2(roundf((1152.0 - w) * 0.5), TOP, w, 80.0 + 22.0 * float(_sub_lines().size() - 1))


func _draw() -> void:
	if shown_id == "":
		return
	var a: float = _in
	var done: bool = _tick > 0.0
	var r := card_rect()
	r.position.y -= (1.0 - a) * 14.0
	Lamp.panel(self, r, a)
	var x: float = r.position.x + PAD
	var cy: float = r.position.y + r.size.y * 0.5
	var press: float = 0.0 if done else maxf(0.0, sin(_t * 4.2)) * 3.0           # the button dips, as if somebody were pressing it
	for g in glyphs_of(shown_id):
		var w: float = glyph_w(g, GLYPH_H)
		draw_glyph(self, g, Rect2(x, cy - GLYPH_H * 0.5, w, GLYPH_H), press, a)
		x += w + 8.0
	if x > r.position.x + PAD:
		x += 10.0
	var tw: float = r.end.x - PAD - x + 2.0
	var rows: Array = ["Done"] if done else _sub_lines()
	var ty: float = cy - 11.0 * float(_sub_lines().size() - 1)
	Lamp.text(self, "head", Vector2(x, ty - 5.0), title_of(shown_id), PX_TITLE, Lamp.fade(Lamp.GREEN if done else Lamp.TEXT, a), tw)
	for i in rows.size():
		Lamp.text(self, "body", Vector2(x, ty + 21.0 + 22.0 * float(i)), rows[i], PX_SUB, Lamp.fade(Lamp.BODY, a), tw)
	if done:
		var c := Vector2(r.end.x - 6.0, r.position.y + 6.0)
		draw_circle(c, 15.0, Lamp.fade(Lamp.GREEN, a), true, -1.0, true)
		draw_polyline(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-2, 6), c + Vector2(8, -6)]), Lamp.ON_BRASS, 4.0, true)
		return
	if str(task.get("id", "")) != shown_id:
		return
	if TASKS[shown_id]["keys"] == ["mode_toggle"] and HUD.equip_box != null and HUD.equip_box.has_item and not HUD.ident_top:
		# ...and a ring round what it changes: the weapon beside the avatar, bright when it is out
		var m: Rect2 = HUD.equip_box.get_global_rect().grow(5.0 + 2.5 * sin(_t * 5.0))
		draw_rect(m, Lamp.fade(Lamp.BRASS_HI, a), false, 3.0)
	if task.has("at"):
		_draw_arrow(task["at"], a)


## The arrow over what the task is about: bobbing above it, or at the screen's edge pointing the way when it is out of sight.
func arrow_place(world: Vector2) -> Dictionary:
	var p: Vector2 = get_viewport().get_canvas_transform() * world
	var side_y: float = 200.0 if SettingsManager.touch_ui_wanted() else 330.0        # (above the on-screen buttons)
	if p.x < 20.0:
		return {"at": Vector2(EDGE, side_y), "dir": Vector2.LEFT}
	if p.x > 1132.0:
		return {"at": Vector2(1152.0 - EDGE, side_y), "dir": Vector2.RIGHT}
	return {"at": Vector2(p.x, maxf(p.y, 150.0)), "dir": Vector2.DOWN}


func _draw_arrow(world: Vector2, a: float) -> void:
	var pl: Dictionary = arrow_place(world)
	var d: Vector2 = pl["dir"]
	var tip: Vector2 = pl["at"] + d * (5.0 * sin(_t * 4.2) - 4.0)
	var n := d.orthogonal()
	var pts := PackedVector2Array([tip, tip - d * 20.0 + n * 18.0, tip - d * 20.0 + n * 7.0, tip - d * 42.0 + n * 7.0,
		tip - d * 42.0 - n * 7.0, tip - d * 20.0 - n * 7.0, tip - d * 20.0 - n * 18.0])
	var ring := pts.duplicate()
	ring.append(pts[0])
	draw_polyline(ring, Color(0, 0, 0, 0.75 * a), 9.0, true)
	draw_colored_polygon(pts, Lamp.fade(Lamp.BRASS_HI, a))
	draw_polyline(ring, Color(1.0, 0.93, 0.72, a), 2.0, true)


static func _word(ci: CanvasItem, s: String, c: Vector2, col: Color, px: int) -> void:
	var f: Font = Lamp.font("head")
	var w: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	ci.draw_string(f, Vector2(c.x - w * 0.5, c.y + px * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


static func _plate(ci: CanvasItem, r: Rect2, fill: Color, edge: Color, radius: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)


## One button, drawn: `press` px down.
static func draw_glyph(ci: CanvasItem, g: Dictionary, r: Rect2, press: float, a: float) -> void:
	var c := r.get_center()
	var pale := Color(0.93, 0.90, 0.82, a)
	var dark := Color(0.12, 0.10, 0.08, a)
	var lit := Lamp.fade(Lamp.BRASS_HI, a)
	match str(g["kind"]):
		"or":
			Lamp.text(ci, "body", Vector2(r.position.x, c.y + 7.0), "or", 24, Lamp.fade(Lamp.SOFT, a), r.size.x + 2.0)
		"key":
			_plate(ci, r, Color(0.48, 0.45, 0.39, a), dark, 8)                                   # the cap's side
			var top := Rect2(r.position + Vector2(0, press), r.size - Vector2(0, 6.0))
			_plate(ci, top, pale, dark, 8)
			_plate(ci, top.grow(-5.0), Color(1.0, 0.98, 0.93, a), Color(0.80, 0.76, 0.67, a), 5)
			_word(ci, str(g["label"]), top.get_center(), dark, 32 if str(g["label"]).length() <= 2 else 24)
		"mouse":
			_plate(ci, r, pale, dark, int(r.size.x * 0.5))
			var half := Rect2(r.position + Vector2(3, 3), Vector2(r.size.x * 0.5 - 4.0, r.size.y * 0.42 - 3.0))
			var b: int = int(g.get("button", 1))
			if b == 2:
				half.position.x = c.x + 1.0
			if b <= 2:
				var sb := StyleBoxFlat.new()
				sb.bg_color = lit.darkened(0.12 * press / 3.0)
				sb.corner_radius_top_left = int(r.size.x * 0.45) if b == 1 else 0
				sb.corner_radius_top_right = int(r.size.x * 0.45) if b == 2 else 0
				ci.draw_style_box(sb, half)
			ci.draw_line(Vector2(c.x, r.position.y + 2.0), Vector2(c.x, r.position.y + r.size.y * 0.42), dark, 2.0)
			ci.draw_line(Vector2(r.position.x + 2.0, r.position.y + r.size.y * 0.42), Vector2(r.end.x - 2.0, r.position.y + r.size.y * 0.42), dark, 2.0)
			_plate(ci, Rect2(c.x - 3.0, r.position.y + 7.0, 6.0, 11.0), lit if b == 3 else Color(0.35, 0.32, 0.27, a), dark, 3)
		"face":
			var rad: float = r.size.y * 0.5
			ci.draw_circle(c + Vector2(0, 2.0), rad, Color(0.05, 0.04, 0.03, a), true, -1.0, true)
			ci.draw_circle(c + Vector2(0, press - 1.0), rad - 3.0, Color(0.20, 0.19, 0.20, a), true, -1.0, true)
			var col: Color = FACE_COLORS.get(str(g.get("spec", "")), Color.WHITE)
			col.a = a
			var m := c + Vector2(0, press - 1.0)
			if str(g.get("style", "")) == "playstation":
				var k := rad * 0.40
				match str(g.get("spec", "")):
					"j:0":
						ci.draw_line(m + Vector2(-k, -k), m + Vector2(k, k), Color(0.55, 0.70, 0.95, a), 4.0, true)
						ci.draw_line(m + Vector2(k, -k), m + Vector2(-k, k), Color(0.55, 0.70, 0.95, a), 4.0, true)
					"j:1": ci.draw_arc(m, k * 1.1, 0.0, TAU, 32, Color(0.95, 0.45, 0.42, a), 4.0, true)
					"j:2": ci.draw_rect(Rect2(m - Vector2(k, k), Vector2(k, k) * 2.0), Color(0.90, 0.58, 0.80, a), false, 4.0)
					"j:3": ci.draw_polyline(PackedVector2Array([m + Vector2(0, -k * 1.2), m + Vector2(k * 1.15, k * 0.85), m + Vector2(-k * 1.15, k * 0.85), m + Vector2(0, -k * 1.2)]), Color(0.45, 0.82, 0.70, a), 4.0, true)
			else:
				ci.draw_circle(m, rad - 6.0, col if str(g.get("style", "")) != "nintendo" else Color(0.32, 0.31, 0.33, a), true, -1.0, true)
				_word(ci, str(g["label"]), m, Color(1, 1, 1, a), 27)
		"stick":
			var rad2: float = r.size.y * 0.42
			ci.draw_circle(c, rad2, Color(0.05, 0.04, 0.03, a), true, -1.0, true)
			ci.draw_arc(c, rad2 - 1.5, 0.0, TAU, 40, Color(0.62, 0.58, 0.50, a), 3.0, true)
			var knob := c + Vector2(-press * 2.0, 0)
			ci.draw_circle(knob, rad2 * 0.62, pale, true, -1.0, true)
			ci.draw_circle(knob, rad2 * 0.40, Color(0.72, 0.68, 0.60, a), true, -1.0, true)
			for s in [-1.0, 1.0]:
				var tip := c + Vector2(s * r.size.x * 0.49, 0)
				ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-s * 11.0, -9.0), tip + Vector2(-s * 11.0, 9.0)]), lit)
		"dpad":
			var arm: float = r.size.y * 0.17
			var len: float = r.size.y * 0.48
			for q in [Rect2(c.x - arm, c.y - len, arm * 2.0, len * 2.0), Rect2(c.x - len, c.y - arm, len * 2.0, arm * 2.0)]:
				ci.draw_rect(q.grow(2.0), Color(0.05, 0.04, 0.03, a))
			for q in [Rect2(c.x - arm, c.y - len, arm * 2.0, len * 2.0), Rect2(c.x - len, c.y - arm, len * 2.0, arm * 2.0)]:
				ci.draw_rect(q, Color(0.42, 0.40, 0.38, a))
			var dv: Vector2 = {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}[str(g["dir"])]
			var mid: Vector2 = c + dv * (len - (len - arm) * 0.5)
			ci.draw_rect(Rect2(mid - Vector2.ONE * arm, Vector2.ONE * arm * 2.0), lit)
		"bumper":
			_plate(ci, Rect2(r.position + Vector2(0, 5.0 + press), r.size - Vector2(0, 10.0)), Color(0.25, 0.24, 0.25, a), pale, 9)
			_word(ci, str(g["label"]), c + Vector2(0, press), pale, 21)
		"pill":
			var col2: Color = Color(0.95, 0.75, 0.3, a)
			if bool(g.get("stance", false)):
				col2 = Lamp.fade(Words.SCAVENGE if WorldState.is_scavenge_mode else Words.COMBAT, a)
			if bool(g.get("stance", false)):       # the switch as it is on the glass: the half that is lit is the stance they are in
				_plate(ci, r, Color(0.07, 0.055, 0.08, a), Color(0.5, 0.48, 0.45, a), int(r.size.y * 0.5))
				var scav: bool = WorldState.is_scavenge_mode
				for half in [-1.0, 1.0]:
					var hc := c + Vector2(half * (r.size.x - r.size.y) * 0.5, press * 0.5)
					var on: bool = (half < 0.0) == scav
					if on:
						ci.draw_circle(hc, r.size.y * 0.5 - 3.0, col2)
					_sign(ci, "use" if half < 0.0 else "blade", hc, Color(1, 1, 1, a if on else a * 0.5))
				return
			_plate(ci, r, Color(col2.r * 0.28, col2.g * 0.28, col2.b * 0.28, a), col2, int(r.size.y * 0.5))
			var shift := 0.0
			if TouchStick.SIGNS.has(str(g.get("sign", ""))):
				shift = 24.0
				_sign(ci, str(g["sign"]), Vector2(r.position.x + 32.0, c.y + press * 0.5), Color(1, 1, 1, a))
			_word(ci, str(g["label"]), c + Vector2(shift, press * 0.5), Color(1, 1, 1, a), 21)
