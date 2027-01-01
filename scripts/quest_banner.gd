extends PanelContainer

# The QUEST BANNER (owner round 37): when a run's personal quest begins, and each time its objective turns over, three
# lines settle just above the middle of the screen — a gold kicker ("NEW QUEST" / "OBJECTIVE UPDATED"), the quest's title, ONE short
# line (the journal has the rest) — hold a few seconds and fade; no plate, only a soft shade behind them (round 76). It waits its turn: never up while a line is being said over the same spot (owner round 68).
# Pure display (never swallows a click), runs while the game is paused so a
# line that pauses can't strand it. `show_banner` is the one entry (HUD.show_quest_banner → here).

const FONT := MenuLook.FONT
const WIDTH := 480.0
const MIDDLE := 252.0            # where its middle comes to rest: just above the screen's own (324), over the heads of whoever stands in a corridor
const FADE := 0.45
const HOLD := 4.0
const PATIENCE := 9.0            # it lets talk finish for this long, then comes up anyway (an open question is waited for however long it takes)

var kicker_label: Label = null
var title_label: Label = null
var objective_label: Label = null
var age: float = 0.0
var active: bool = false        # one is showing, or waiting to
var waited: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "QuestBanner"
	add_theme_stylebox_override("panel", Words.bare(9))
	draw.connect(func(): Words.shade(self, Rect2(Vector2.ZERO, size).grow_individual(-20, 4, -20, 4), 0.34, 40))
	custom_minimum_size = Vector2(WIDTH, 0)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", -11)
	add_child(box)
	kicker_label = _label(FONT, MenuLook.SMALL, Words.GOLD)
	title_label = _label(FONT, MenuLook.TEXT, Words.CREAM)
	objective_label = _label(FONT, MenuLook.SMALL, Words.PALE)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.custom_minimum_size = Vector2(WIDTH - 18.0, 0)
	for l in [kicker_label, title_label, objective_label]:
		box.add_child(l)
	visible = false
	modulate.a = 0.0


func _label(font: Font, size: int, col: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	Words.ink(l, size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func show_banner(kicker: String, title_text: String, objective: String) -> void:
	kicker_label.text = MenuLook.said(SettingsManager.localize(kicker))
	title_label.text = SettingsManager.localize(title_text)
	objective_label.text = SettingsManager.localize(objective)
	age = 0.0
	active = true
	waited = 0.0
	visible = false
	modulate.a = 0.0
	reset_size()
	_place()


func _process(delta: float) -> void:
	if not active:
		return
	if not visible:
		waited += delta
		if _in_the_way():
			return
		visible = true
		reset_size()
	elif age < FADE + HOLD and (_somebody_asks() or _under_words()):
		age = FADE + HOLD                    # a question has opened, or somebody has spoken, while it was up: it makes way
	age += delta
	var a: float = clampf(age / FADE, 0.0, 1.0)
	if age > FADE + HOLD:
		a = 1.0 - clampf((age - FADE - HOLD) / FADE, 0.0, 1.0)
	modulate.a = a
	_place(-10.0 * (1.0 - clampf(age / FADE, 0.0, 1.0)))      # settles down into place
	if age >= FADE * 2.0 + HOLD:
		active = false
		visible = false


func _place(up: float = 0.0) -> void:
	position = Vector2((1152.0 - WIDTH) * 0.5, MIDDLE - size.y * 0.5 + up)


## Somebody is being asked something, or a line is up where this would go.
func _in_the_way() -> bool:
	if _somebody_asks():
		return true
	if waited >= PATIENCE:
		return false
	return _under_words()


## A spoken line is up where this is (round 87: one came up through it).
func _under_words() -> bool:
	var mine := Rect2(position, size).grow(8.0)
	return HUD._bubble_rects().any(func(r): return r.intersects(mine))


func _somebody_asks() -> bool:
	return get_tree().get_nodes_in_group(InteractArbiter.GROUP).any(func(n): return n.has_method("has_choices") and n.has_choices())
