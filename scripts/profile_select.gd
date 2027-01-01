extends Control

# PROFILE SELECT - where things stand is in scenes/profile_select.tscn; how they LOOK is the menus' one look (menu_look.gd), put on in `_dress`. This script fills the text and the faces,
# and wires the presses.
#
# Navigation and ACTIONS sit in a left column and the cards only tell you about the slot: who you are playing, where they are, the three of the arc, what is in the wallet.
# You click a card to SELECT it; the left column then offers what that slot can actually do.
#
# An empty slot is a NEW PLAYER and runs the Floor 30 tutorial; a slot with
# history skips it. Delete returns a slot to new-player state.
#
# Node contract (rename in the scene → update here):
#   Nav/Heading, Nav/Subheading, Nav/ContinueButton, Nav/NewGameButton, Nav/DeleteButton, Nav/BackButton, Nav/Hint
#   Slot1..3/{Card, SelectBorder, Name, Playtime, Emblem, RunPlace, RunName, SurvivorFace1..3, SurvivorTag1..3, MoneyIcon, Money, RunsMade, RunsWon, SelectButton}

const Avatar := preload("res://scripts/hud_avatar.gd")

## The title screen hosts this screen OVER its live hall (owner round 48g: "have the three profiles display on top of that live scene, so no longer a black
## screen behind profiles"): it sets `embedded` before adding it, the opaque backdrop turns into a dim veil the hall shows through, and Back hands control
## to the title (`back_requested`) instead of reloading the title scene — which would restart the hall. Opened on its own (the scene file, the tests) it is
## exactly what it was.
signal back_requested

var embedded: bool = false
var _selected: int = 1
var _confirm_delete: bool = false

const EMBEDDED_VEIL_ALPHA := 0.72


func _ready() -> void:
	HUD.hide_hud()
	_connect("Nav/ContinueButton", _on_continue)
	_connect("Nav/NewGameButton", _on_new_game)
	_connect("Nav/DeleteButton", _on_delete)
	_connect("Nav/BackButton", _on_back)
	var veil := get_node_or_null("Background") as ColorRect
	if embedded and veil != null:
		veil.color.a = EMBEDDED_VEIL_ALPHA
	_add_legacy_button()
	_dress()
	for slot in range(1, WorldState.SLOT_COUNT + 1):
		var btn := get_node_or_null("Slot%d/SelectButton" % slot)
		if btn != null:
			btn.pressed.connect(func(): _select(slot))
			# Single click selects, double click plays it — clicking a save and
			# then having to cross back to the left column to say "yes, that one"
			# is a step nobody expects. The left column stays for everything
			# else the slot can do.
			btn.gui_input.connect(func(e): _on_card_input(slot, e))
	# Open on the first slot that has a run to resume, else slot 1.
	for slot in range(1, WorldState.SLOT_COUNT + 1):
		if WorldState.slot_summary(slot)["has_save"]:
			_selected = slot
			break
	_refresh()


func _dress() -> void:
	var avatar = Avatar.new()                       # only for its pictures: it is never put in the tree
	_faces = avatar
	MenuLook.label(get_node("Nav/Heading"), MenuLook.HEAD)
	MenuLook.label(get_node("Nav/Subheading"), MenuLook.TEXT, Words.GOLD)
	MenuLook.label(get_node("Nav/Hint"), MenuLook.TEXT, MenuLook.FAINT)
	if SettingsManager.touch_ui_wanted():
		get_node("Nav/Hint").text = "Double-tap a slot to play it"
	for c in get_node("Nav").get_children():
		if c is Button:
			MenuLook.word(c)
	for slot in range(1, WorldState.SLOT_COUNT + 1):
		for l in get_node("Slot%d" % slot).get_children():
			if l is Label:
				MenuLook.label(l, MenuLook.TEXT, Words.CREAM if l.name in ["Name", "RunPlace", "Money"] else MenuLook.IDLE)
		var icon := AtlasTexture.new()                # the same note, cut the same, as the count on the HUD
		icon.atlas = ItemData.get_texture("033")
		icon.region = HUD.CURRENCY_CUT
		_node(slot, "MoneyIcon").texture = icon
		var card: Control = _node(slot, "Card")
		card.draw.connect(func(): MenuLook.card(card))
		var mark: Control = _node(slot, "SelectBorder")
		mark.draw.connect(func(): _draw_corners(mark))
		var btn: Button = _node(slot, "SelectButton")
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		btn.focus_entered.connect(func(): _select(slot))      # keys and a pad walk along the cards


func _exit_tree() -> void:
	if _faces != null and is_instance_valid(_faces):
		_faces.free()
	_faces = null


## The card you are on: four corners in the game's own big pixels, not a frame.
func _draw_corners(c: Control) -> void:
	const P := 4.0
	const LONG := 24.0
	for cx in [0.0, 1.0]:
		for cy in [0.0, 1.0]:
			var at := Vector2(cx * c.size.x, cy * c.size.y)
			var sx: float = 1.0 - 2.0 * cx
			var sy: float = 1.0 - 2.0 * cy
			for grown in [2.0, 0.0]:
				var col: Color = Words.INK if grown > 0.0 else Words.GOLD
				c.draw_rect(Rect2(at, Vector2(sx * LONG, sy * P)).abs().grow(grown), col)
				c.draw_rect(Rect2(at, Vector2(sx * P, sy * LONG)).abs().grow(grown), col)


# LEGACY (docs/PROGRESSION.md, Descent Valour): the selected slot's permanent perks — its
# collection (trade out) and any unclaimed end-of-session offer. Built in code under the nav so the .tscn stays untouched.
var _legacy_btn: Button = null
var _legacy_ui = null
var _faces = null


func _add_legacy_button() -> void:
	var nav := get_node_or_null("Nav")
	if nav == null:
		return
	_legacy_btn = Button.new()
	_legacy_btn.name = "LegacyButton"
	_legacy_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_legacy_btn.position = Vector2(0, 282)
	_legacy_btn.size = Vector2(320, 42)
	_legacy_btn.pressed.connect(open_legacy)
	nav.add_child(_legacy_btn)


func open_legacy() -> void:
	WorldState.use_slot(_selected)          # the SELECTED slot's profile (its Valour + perks)
	if _legacy_ui == null or not is_instance_valid(_legacy_ui):
		_legacy_ui = preload("res://scripts/legacy_ui.gd").new()
		add_child(_legacy_ui)
	_legacy_ui.open()


func _connect(path: String, fn: Callable) -> void:
	var n := get_node_or_null(path)
	if n != null:
		n.pressed.connect(fn)


func _node(slot: int, child: String) -> Node:
	return get_node_or_null("Slot%d/%s" % [slot, child])


func _set_text(slot: int, child: String, value: String) -> void:
	var n := _node(slot, child)
	if n != null:
		n.text = value


func _select(slot: int) -> void:
	_selected = slot
	_confirm_delete = false   # changing slots disarms a pending delete
	_refresh()


func _on_card_input(slot: int, event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	if event.button_index != MOUSE_BUTTON_LEFT or not event.double_click:
		return
	_select(slot)
	play_slot(slot)


# What double-clicking a slot does: resume a run in progress, start one in a
# slot with none. It must NEVER be "new" for a slot holding a save — losing a
# playthrough to a stray double click would be unforgivable, so overwriting
# stays behind the explicit NEW GAME (OVERWRITE) button. Kept separate from
# play_slot so that rule can be asserted without launching the game.
func slot_action(slot: int) -> String:
	return "continue" if WorldState.slot_summary(slot)["has_save"] else "new"


func play_slot(slot: int) -> void:
	if slot_action(slot) == "continue":
		_on_continue()
	else:
		_on_new_game()


func _refresh() -> void:
	for slot in range(1, WorldState.SLOT_COUNT + 1):
		_fill_card(slot, WorldState.slot_summary(slot))
	_fill_nav(WorldState.slot_summary(_selected))


func _fill_card(slot: int, info: Dictionary) -> void:
	var border := _node(slot, "SelectBorder")
	if border != null:
		border.visible = slot == _selected

	var empty: bool = not info["exists"]
	_set_text(slot, "Name", "Empty" if empty else "Slot %d" % slot)
	var root := get_node_or_null("Slot%d" % slot)
	for c in root.get_children():                    # an empty card shows only its heading
		if not (c.name in ["Name", "Card", "SelectBorder", "SelectButton"]):
			c.visible = not empty
	if empty:
		return
	var who: int = clampi(int(info["run"]) - 1, 0, 2)
	var face := _node(slot, "Emblem") as TextureRect
	face.texture = _face(info, who) if info["has_save"] else null
	if info["has_save"]:
		_set_text(slot, "RunPlace", "Floor %d" % info["floor"] if int(info["floor"]) > 0 else "The lobby")
		_set_text(slot, "RunName", WorldState.run_name(info["run"]))
	else:
		_set_text(slot, "RunPlace", "No game on")
		_set_text(slot, "RunName", "")
	_set_text(slot, "Playtime", _short_time(float(info["playtime_seconds"])))
	_fill_survivors(slot, info)
	_set_text(slot, "Money", "%d" % info["wallet"])
	_set_text(slot, "RunsMade", "Runs  %d" % info["runs_made"])
	_set_text(slot, "RunsWon", "Made it out  %d" % info["runs_successful"])


## "1h 24m", "24m".
static func _short_time(seconds: float) -> String:
	var m: int = int(seconds) / 60
	return "%dh %02dm" % [m / 60, m % 60] if m >= 60 else "%dm" % m


## The i-th of the arc as the game's own avatar: dead, or well. A slot saved before the cast was kept (or never played) has no face to show.
func _face(info: Dictionary, i: int) -> Texture2D:
	var cast: Array = info.get("cast", [])
	if i >= cast.size() or not Avatar.SHEETS.has(String(cast[i])):
		return null
	var states: Array = info["survivors"]
	var state: String = String(states[i]) if i < states.size() else ""
	return _faces.cell(String(cast[i]), Avatar.ROW_DEAD if state == "dead" else 0, "calm")


# The three of the arc - morning, afternoon, night - and how each one ended.
const SURVIVOR_TAGS := {
	"alive": "Now", "survived": "Out", "dead": "Dead", "": "",
}
const SURVIVOR_COLOURS := {
	"alive": Words.GOLD, "survived": Words.FRIEND, "dead": Words.ANGRY, "": MenuLook.FAINT,
}


func _fill_survivors(slot: int, info: Dictionary) -> void:
	var states: Array = info["survivors"]
	for i in range(3):
		var state: String = String(states[i]) if i < states.size() else ""
		if state == "alive" and not info["has_save"]:
			state = ""                              # nobody is playing in there now
		var face := _node(slot, "SurvivorFace%d" % (i + 1)) as TextureRect
		face.texture = _face(info, i)
		face.modulate = Color(0.0, 0.0, 0.0, 0.75) if state == "" else (Color(0.55, 0.50, 0.52) if state == "dead" else Color.WHITE)      # somebody still to come is only a shape
		var tag := _node(slot, "SurvivorTag%d" % (i + 1)) as Label
		tag.text = SURVIVOR_TAGS.get(state, "")
		tag.add_theme_color_override("font_color", SURVIVOR_COLOURS.get(state, MenuLook.FAINT))


func _fill_nav(info: Dictionary) -> void:
	var sub := get_node_or_null("Nav/Subheading")
	if sub != null:
		sub.text = "Slot %d" % _selected

	# Only offer what this slot can actually do.
	var cont := get_node_or_null("Nav/ContinueButton")
	if cont != null:
		cont.visible = info["has_save"]
	var new_btn := get_node_or_null("Nav/NewGameButton")
	if new_btn != null:
		new_btn.text = "New game (overwrite)" if info["has_save"] else "New game"
	if _legacy_btn != null:
		_legacy_btn.text = "Legacy  %d/%d" % [int(info.get("permanent", 0)), Progression.PERMANENT_CAP]
		_legacy_btn.visible = info["exists"]
	var del := get_node_or_null("Nav/DeleteButton")
	if del != null:
		del.visible = info["exists"]
		del.text = "Delete: are you sure?" if _confirm_delete else "Delete"


func _on_back() -> void:
	if embedded:
		back_requested.emit()
	else:
		Game.go_to_scene("title")


func _on_continue() -> void:
	WorldState.use_slot(_selected)
	Game.continue_game()


func _on_new_game() -> void:
	WorldState.use_slot(_selected)
	WorldState.delete_save()      # starting fresh in this slot
	Game.new_game()


func _on_delete() -> void:
	# Two-step: the first press arms it, the second wipes. No modal needed, and
	# no way to lose a profile to a stray click.
	if not _confirm_delete:
		_confirm_delete = true
		_refresh()
		return
	WorldState.delete_slot(_selected)
	_confirm_delete = false
	_refresh()
