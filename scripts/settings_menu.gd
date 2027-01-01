extends CanvasLayer

# CONTROLS menu (reachable from the title and the pause menu). Every action, grouped, with its FOUR
# slots — keyboard/mouse, alternate, gamepad, gamepad alternate (docs/CONTROLS.md). Click (or press A on)
# a slot, then press the key / mouse button / pad button you want; Del clears it, Esc cancels. A button
# another action already uses is swapped, never doubled. Saves through SettingsManager.

const Scheme := preload("res://scripts/input_scheme.gd")

const SCREEN_W = 1152.0
const SCREEN_H = 648.0
const COLS := [176.0, 140.0, 224.0, 130.0]          # the four slots, as wide as their longest word ("Left stick right")
const HEADS := ["Keyboard", "Or", "Gamepad", "Or"]
const LABEL_W := 356.0
const ROW_H := 38.0
const EDGE := 40.0

var rows: VBoxContainer = null
var listening_action: String = ""
var listening_slot: int = -1
var listening_button: Button = null
var bind_buttons: Dictionary = {}      # "action:slot" -> Button
var note_label: Label = null
var pad_style_pick: OptionButton = null
var touch_pick: OptionButton = null
var flash_check: CheckBox = null
var shake_check: CheckBox = null
var first_focus: Control = null
var pad_override = null                # tests only: an axis event stands in for the pad
const AXIS_CAPTURE := 0.6


func _ready() -> void:
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	SettingsManager.bindings_changed.connect(_refresh_labels)


func _build() -> void:
	var dim = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(MenuLook.VEIL, 1.0)      # its own screen (round 87): nothing of the one before shows through
	add_child(dim)

	# the whole screen, no panel: big words (owner 2027-01-01: "those options buttons are so bland and small too")
	var margin = MarginContainer.new()
	margin.position = Vector2(EDGE, 14)
	margin.custom_minimum_size = Vector2(SCREEN_W - EDGE * 2.0, SCREEN_H - 26)
	margin.size = margin.custom_minimum_size
	add_child(margin)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)

	var title = Label.new()
	title.text = "Settings"
	MenuLook.label(title, MenuLook.HEAD)
	vbox.add_child(title)
	# --- options -------------------------------------------------------------------------------
	var opts = HBoxContainer.new()
	opts.add_theme_constant_override("separation", 12)
	vbox.add_child(opts)
	var l1 = Label.new()
	l1.text = "Controller"
	MenuLook.label(l1)
	opts.add_child(l1)
	pad_style_pick = OptionButton.new()
	for t in ["Auto-detect", "Xbox", "PlayStation", "Nintendo"]:
		pad_style_pick.add_item(t)
	pad_style_pick.item_selected.connect(func(i: int): SettingsManager.set_pad_style(["auto", "xbox", "playstation", "nintendo"][i]))
	MenuLook.field(pad_style_pick)
	pad_style_pick.custom_minimum_size = Vector2(190, ROW_H)
	opts.add_child(pad_style_pick)
	var l2 = Label.new()
	l2.text = "  Touch"
	MenuLook.label(l2)
	opts.add_child(l2)
	touch_pick = OptionButton.new()
	for t in ["Auto", "Always on", "Off"]:
		touch_pick.add_item(t)
	touch_pick.item_selected.connect(func(i: int): SettingsManager.set_touch_mode(["auto", "on", "off"][i]))
	MenuLook.field(touch_pick)
	touch_pick.custom_minimum_size = Vector2(160, ROW_H)
	opts.add_child(touch_pick)
	opts = HBoxContainer.new()                         # (a row of their own: five things in one ran off the screen)
	opts.add_theme_constant_override("separation", 24)
	vbox.add_child(opts)
	flash_check = CheckBox.new()                       # round 50u: the Seam's colours go round slower, its slash animates at half speed, its death flash is capped
	flash_check.text = "Reduce flashing lights"
	flash_check.tooltip_text = "Slows the colours of the glowing things and softens their flashes."
	flash_check.toggled.connect(func(on: bool): SettingsManager.set_reduce_flashing(on))
	MenuLook.tick_box(flash_check)
	opts.add_child(flash_check)
	shake_check = CheckBox.new()
	shake_check.text = "Shake and vibration"
	shake_check.tooltip_text = "The screen's small kick, and the controller's or phone's buzz, when something heavy gives."
	shake_check.toggled.connect(func(on: bool): SettingsManager.set_shake(on))
	MenuLook.tick_box(shake_check)
	opts.add_child(shake_check)
	var hint = Label.new()
	hint.text = "Pick one, then press the new button.  Del clears it, Esc cancels."
	MenuLook.label(hint, MenuLook.TEXT, MenuLook.FAINT)
	vbox.add_child(hint)

	# --- column heads ----------------------------------------------------------------------------
	var head = HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	vbox.add_child(head)
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(LABEL_W, 0)
	head.add_child(spacer)
	for s in Scheme.SLOTS:
		var h = Label.new()
		h.text = HEADS[Scheme.SLOTS.find(s)]
		h.custom_minimum_size = Vector2(COLS[Scheme.SLOTS.find(s)], 0)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.clip_text = true
		MenuLook.label(h, MenuLook.TEXT, Words.GOLD)
		head.add_child(h)

	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 200)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)

	var group := ""
	for a in Scheme.ACTIONS:
		if a["group"] != group:
			group = a["group"]
			var g = Label.new()
			g.text = group
			MenuLook.label(g, MenuLook.TEXT, Words.GOLD)
			rows.add_child(g)
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var label = Label.new()
		label.text = a["label"]
		MenuLook.label(label)
		label.clip_text = true
		label.custom_minimum_size = Vector2(LABEL_W, 0)
		row.add_child(label)
		for slot in range(4):
			var btn = Button.new()
			MenuLook.field(btn)
			btn.custom_minimum_size = Vector2(COLS[slot], ROW_H)
			btn.clip_text = true
			btn.pressed.connect(_on_bind_pressed.bind(a["id"], slot, btn))
			row.add_child(btn)
			bind_buttons["%s:%d" % [a["id"], slot]] = btn
			if first_focus == null:
				first_focus = btn
		rows.add_child(row)

	note_label = Label.new()
	MenuLook.label(note_label, MenuLook.TEXT, Words.GOLD)
	note_label.text = " "

	var footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 30)
	vbox.add_child(footer)
	var back = Button.new()
	back.name = "BackButton"
	back.text = "Back"
	back.pressed.connect(close)
	var reset = Button.new()
	reset.text = "Reset to defaults"
	reset.pressed.connect(_on_reset)
	for b in [back, reset]:
		MenuLook.word(b)
		b.custom_minimum_size = Vector2(150, 40)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		footer.add_child(b)
	reset.custom_minimum_size.x = 260
	footer.add_child(note_label)                     # what just happened, beside the two words
	_refresh_labels()


func open() -> void:
	_refresh_labels()
	visible = true
	if first_focus != null and SettingsManager.last_device == "pad":
		first_focus.grab_focus()


func close() -> void:
	_cancel_listen()
	visible = false


func _slot_text(action: String, slot: int) -> String:
	var spec: String = SettingsManager.slot_spec(action, slot)
	return "—" if spec == "" else SettingsManager.slot_label(action, slot)


func _on_bind_pressed(action: String, slot: int, btn: Button) -> void:
	if listening_button != null:
		listening_button.text = _slot_text(listening_action, listening_slot)
	listening_action = action
	listening_slot = slot
	listening_button = btn
	btn.text = "press…" if slot < 2 else "press one…"
	note_label.text = " "


func _cancel_listen() -> void:
	if listening_button != null and is_instance_valid(listening_button):
		listening_button.text = _slot_text(listening_action, listening_slot)
	listening_action = ""
	listening_slot = -1
	listening_button = null


## What a captured event means for the slot being set: a spec, "" to clear, or null for "not for this slot".
func capture_spec(event: InputEvent, slot: int) -> Variant:
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if code == KEY_ESCAPE:
			return null
		if code == KEY_DELETE or code == KEY_BACKSPACE:
			return ""
		return Scheme.event_to_spec(event) if slot < 2 else null
	if slot < 2:
		if event is InputEventMouseButton and event.pressed:
			return Scheme.event_to_spec(event)
		return null
	if event is InputEventJoypadButton and event.pressed:
		return Scheme.event_to_spec(event)
	if event is InputEventJoypadMotion and absf(event.axis_value) >= AXIS_CAPTURE:
		return Scheme.event_to_spec(event)
	return null


func _input(event: InputEvent) -> void:
	if not visible or listening_action == "":
		return
	if event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE):
		_cancel_listen()
		get_viewport().set_input_as_handled()
		return
	var spec = capture_spec(event, listening_slot)
	if spec == null:
		# Anything else while capturing is swallowed, so a stray press can't drive the menu behind.
		if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.pressed:
			get_viewport().set_input_as_handled()
		return
	_apply_capture(String(spec))
	get_viewport().set_input_as_handled()


## Set the slot being listened to (tests call this directly). "" clears it.
func _apply_capture(spec: String) -> void:
	var action := listening_action
	var slot := listening_slot
	var res: Dictionary = SettingsManager.rebind_slot(action, slot, spec)
	listening_action = ""
	listening_slot = -1
	listening_button = null
	_refresh_labels()
	if bool(res.get("ok", false)):
		var sw: Array = res.get("swapped", [])
		if not sw.is_empty():
			var names: Array = []
			for id in sw:
				names.append(String(Scheme.entry(id).get("label", id)))
			note_label.text = "Swapped with: " + ", ".join(names)
		else:
			note_label.text = " "
	elif res.get("reason", "") == "essential":
		note_label.text = "That one can't be left empty — it's needed to play."
	else:
		note_label.text = "That can't go in this slot."


func _refresh_labels() -> void:
	for key in bind_buttons:
		var parts: PackedStringArray = String(key).split(":")
		bind_buttons[key].text = _slot_text(parts[0], int(parts[1]))
	if pad_style_pick != null:
		pad_style_pick.select(["auto", "xbox", "playstation", "nintendo"].find(SettingsManager.pad_style_setting))
	if touch_pick != null:
		touch_pick.select(["auto", "on", "off"].find(SettingsManager.touch_mode))
	if flash_check != null:
		flash_check.set_pressed_no_signal(SettingsManager.reduce_flashing)
	if shake_check != null:
		shake_check.set_pressed_no_signal(SettingsManager.shake)


func _on_reset() -> void:
	SettingsManager.reset_defaults()
	_refresh_labels()
	note_label.text = "Controls reset to the defaults."
