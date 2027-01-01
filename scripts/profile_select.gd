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
#   Slot1..3/{Card, SelectBorder, Name, Playtime, RunName, Place (slot_scene.gd), Survivor1..3, MoneyIcon, Money, ScrapIcon, Scrap, RunsMade, RunsWon, SelectButton}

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
				var small: bool = l.name in ["RunsMade", "RunsWon"]
				MenuLook.label(l, MenuLook.SMALL if small else MenuLook.TEXT, Words.CREAM if l.name in ["Name", "RunName", "Money", "Scrap"] else MenuLook.IDLE)
		for pair in [["MoneyIcon", "033"], ["ScrapIcon", "037"]]:
			var icon := AtlasTexture.new()            # the same note and the same scrap, cut the same, as the counts on the HUD
			icon.atlas = ItemData.get_texture(pair[1])
			icon.region = HUD.CURRENCY_CUT
			_node(slot, pair[0]).texture = icon
		for i in range(3):
			var box: Control = _node(slot, "Survivor%d" % (i + 1))
			box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			box.draw.connect(func(): _draw_survivor(box))
		var card: Control = _node(slot, "Card")
		card.draw.connect(func(): MenuLook.card(card))
		var mark: Control = _node(slot, "SelectBorder")
		mark.draw.connect(func(): MenuLook.corners(mark, 0.0))
		var btn: Button = _node(slot, "SelectButton")
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		btn.focus_entered.connect(func(): _select(slot))      # keys and a pad walk along the cards


func _exit_tree() -> void:
	if _faces != null and is_instance_valid(_faces):
		_faces.free()
	_faces = null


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
	var playing: bool = info["has_save"]
	var run: int = clampi(int(info["run"]), 1, 3)
	var cast: Array = info.get("cast", [])
	_set_text(slot, "RunName", WorldState.run_name(run) if playing else "No game on")
	var who: String = String(cast[run - 1]) if playing and cast.size() >= run else ""
	_node(slot, "Place").show_place(int(info["floor"]) if playing else 30, run if playing else 3, int(info.get("seed", 0)), who)
	_set_text(slot, "Playtime", _short_time(float(info["playtime_seconds"])))
	_fill_survivors(slot, info)
	_set_text(slot, "Money", "%d" % info["wallet"])
	_set_text(slot, "Scrap", "%d" % int(info.get("scrap", 0)))
	_set_text(slot, "RunsMade", "Descents Made: %d" % info["runs_made"])
	_set_text(slot, "RunsWon", "Descents Completed: %d" % info["runs_successful"])


## "1h 24m", "24m".
static func _short_time(seconds: float) -> String:
	var m: int = int(seconds) / 60
	return "%dh %02dm" % [m / 60, m % 60] if m >= 60 else "%dm" % m


# THE THREE OF THE ARC - morning, afternoon, night - each a face in a box (owner round 87: "box and avatar is fine, gold box outline for active character, red diagonal line through for a dead
# character"): gold round whoever is being played, a red stroke through the dead, green round one who got out, only a shape for somebody still to come.
const NOBODY := "blond_man"                       # the shape a box shows when nobody knows who it was (a slot from before the cast was kept)


func _fill_survivors(slot: int, info: Dictionary) -> void:
	var states: Array = info["survivors"]
	var cast: Array = info.get("cast", [])
	for i in range(3):
		var state: String = String(states[i]) if i < states.size() else ""
		if state == "alive" and not info["has_save"]:
			state = ""                              # nobody is playing in there now
		var who: String = String(cast[i]) if i < cast.size() else ""
		var box: Control = _node(slot, "Survivor%d" % (i + 1))
		box.set_meta("state", state)
		box.set_meta("who", who if Avatar.SHEETS.has(who) else "")
		box.queue_redraw()


func _draw_survivor(box: Control) -> void:
	const P := 2.0                                  # one of the face's own pixels
	var state: String = String(box.get_meta("state", ""))
	var who: String = String(box.get_meta("who", ""))
	var r := Rect2(Vector2.ZERO, box.size)
	box.draw_rect(r, Color(0.05, 0.045, 0.065, 0.9))
	if state != "" or who != "":
		var tint := Color.WHITE
		if who == "" or state == "":
			tint = Color(0.16, 0.15, 0.19)          # somebody still to come, or nobody knows who
		elif state == "dead":
			tint = Color(0.62, 0.58, 0.60)
		var face: Texture2D = _faces.cell(who if who != "" else NOBODY, Avatar.ROW_DEAD if state == "dead" and who != "" else 0, "calm")
		var px := Vector2(Avatar.CELL) * P
		if tint.v < 0.3:
			tint = Color(tint.r * 0.25, tint.g * 0.25, tint.b * 0.25)
			box.draw_rect(r.grow(-P), Color(0.16, 0.15, 0.19, 0.9))
		box.draw_texture_rect(face, Rect2(Vector2(roundf((r.size.x - px.x) * 0.5), r.size.y - px.y - P), px), false, tint)
	if state == "dead":                             # corner to corner, in the picture's own pixels
		var n := int(r.size.x / P)
		for pass_ in [[4, Words.INK], [2, Words.ANGRY.darkened(0.12)]]:
			for k in range(1, n - 1):
				var w: int = pass_[0]
				var y := roundf(r.size.y * (1.0 - float(k) / n) / P) * P
				box.draw_rect(Rect2(k * P, y - w * P * 0.5, P, w * P).intersection(r), pass_[1])
	var edge: Color = {"alive": Words.GOLD, "survived": Words.FRIEND}.get(state, Color(0.34, 0.32, 0.36))
	var thick: float = P * 2.0 if state in ["alive", "survived"] else P
	for side in [Rect2(0, 0, r.size.x, thick), Rect2(0, r.size.y - thick, r.size.x, thick), Rect2(0, 0, thick, r.size.y), Rect2(r.size.x - thick, 0, thick, r.size.y)]:
		box.draw_rect(side, edge)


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
