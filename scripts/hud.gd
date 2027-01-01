extends CanvasLayer

# THE AVATAR (round 75): the character's own in-game head and shoulders, alive (hud_avatar.gd picks the face), with the stamina arc close round it (hud_stamina.gd). One sheet a character.
const Avatar := preload("res://scripts/hud_avatar.gd")
var avatar: Node = null
var _loaded_char: String = ""

# The health portrait is a CLICKABLE BUTTON: hovering gives it a mild shiny white outline
# + a gentle bounce so it reads as clickable, and a click opens the character profile panel
# (lore, with tabs for NPC stories).
var character_panel: Control = null
var _portrait_outline_mat: ShaderMaterial = null
var _stance_line := Color.TRANSPARENT     # the colour of the line round the avatar
var _portrait_bounce: Tween = null

@onready var portrait = $Control/Portrait
@onready var floor_label = $Control/FloorLabel
@onready var color_rect = $Control/ColorRect
@onready var hbox = $Control/HBoxContainer
@onready var slots = [
	$Control/HBoxContainer/Slot1,
	$Control/HBoxContainer/Slot2,
	$Control/HBoxContainer/Slot3,
	$Control/HBoxContainer/Slot4,
	$Control/HBoxContainer/Slot5
]
@onready var slot_locked = $Control/HBoxContainer/SlotLocked

var stance_word: Label = null            # SCAVENGE / COMBAT by the avatar for a moment after a switch (what stays: the line round the avatar, green / red)
var _stance_t: float = 0.0
const STANCE_WORD_TIME := 1.8
var slot_icons: Array = []
var slot_durability_bars: Array = []
var selected_slot: int = -1
var feedback_label: Label = null
var feedback_pill: PanelContainer = null     # the Lamplight pill round the feedback line (what fades)
const FEEDBACK_MAX_W := 290.0                # a longer line wraps at this width (a dialogue bubble's own column)
# the speech bubble's look, shared by the player's lines (`dialogue_panel`) and what the game says in passing (`feedback_pill`)
const BUBBLE_TEXT := Words.CREAM                 # the player's words (a resident's are their temper's colour)
const BUBBLE_PX := Words.SPEECH_PX
var feedback_timer: float = 0.0
# Player-speech dialogue (tutorial prompts): a centred first-person line, its
# own panel above the action bar. Transient lines auto-hide; prompt lines
# persist (a paused teaching beat) until TutorialManager dismisses them.
var dialogue_panel: PanelContainer = null
var quest_banner: PanelContainer = null     # the NEW QUEST / OBJECTIVE UPDATED plate (quest_banner.gd)
var fg_cat: Control = null                  # Vivianne's cat dashing across the foreground (fg_cat.gd)
var dialogue_label: Label = null
var dialogue_hint: Label = null
var dialogue_timer: float = 0.0
var context_menu: Control = null
var context_slot: int = -1
var last_click_time: float = 0.0
var last_click_slot: int = -1
const DOUBLE_CLICK_TIME = 0.4
var slot_key_labels: Array = []

# Drag-and-drop inventory: hold LMB on a slot and move to drag its item.
# Drop on another slot to swap; bullets onto a gun (or gun onto bullets)
# loads the magazine; drop on the game world to discard.
const DRAG_THRESHOLD = 6.0
var drag_from: int = -1
var drag_armed_pos: Vector2 = Vector2.ZERO
var drag_active: bool = false
var drag_icon: TextureRect = null

var stamina_bar: Control = null
var wallet_label: Label = null
var scrap_label: Label = null
var slot_level_labels: Array = []
var listen_overlay: CanvasLayer = null
const SCREEN_W = 1152.0
const SCREEN_H = 648.0
const SLOT_SIZE = 64.0

# NO BOTTOM BAR (owner round 26c: "remove the bottom bar entirely"): the world fills the whole screen
# (StairPan.HUD_BAR_H = 0) and the HUD floats over it, and since round 75 NO FRAMES either ("we can still have clean and clear
# without needing giant rectangular boxes"): the avatar in its arc bottom-left, what is in their hand beside it, the backpack
# bottom-right, notes + scrap top-right. There is NO hotbar (owner: "redundant if we have the
# wheel"): the six slots still exist as an OPT-IN (`set_hotbar_visible`), hidden by default — the pack
# ring is the inventory, number keys 1-5 still equip. Because there is no band to test a click against any more,
# "is the pointer on the HUD" is a hit-test of the real widgets (`pointer_over_widget`), never a y-range.
const CLUSTER_MARGIN = 16.0
const AVATAR_PX = 6.0                                # one of the avatar's own pixels on screen
const PORTRAIT_W = 28.0 * AVATAR_PX                  # (hud_avatar.gd CELL)
const PORTRAIT_H = 27.0 * AVATAR_PX
const HOTBAR_Y = 12.0
const HOTBAR_W = SLOT_SIZE * 6 + 8 * 5
const IDENT_X = 18.0                                # (the stamina crescent stands out two of its pixels to the left)
const IDENT_Y = SCREEN_H - PORTRAIT_H                # they stand on the bottom edge of the screen
# TOUCH LAYOUT (owner round 36f: "the left direction pad is over the player avatar UI… get our avatar on the top left… the avatar then may
# need a frame"): with a touchscreen in use the avatar rides the TOP-left instead, half the size, what is in hand at its right. (The frame went in round 75
# with all the others.) The stance has the touch overlay's own colour-coded button.
const TOP_AVATAR_PX = 5.0
const TOP_PORTRAIT_W = 28.0 * TOP_AVATAR_PX
const TOP_PORTRAIT_H = 27.0 * TOP_AVATAR_PX
const TOP_PAD = 8.0
const CURRENCY_RIGHT := true                             # mouse, keyboard and pad: the counts in the top-RIGHT corner (owner 2027-01-01); false = top-left
const CURRENCY_TOUCH := Vector2(18.0, 158.0)             # under a touchscreen the avatar, what is in hand and the bag have the top-left (owner 2026-12-31), so the counts go under them
# Each count is a picture, its word and the number, on a soft shade (owner 2026-12-31: "it should say cash and scrap... a little larger... a slight opaque background").
const CURRENCY_BESIDE := false                           # false = scrap under cash; true = the two on one line
const CURRENCY_CUT := Rect2(3.0, 9.0, 50.0, 40.0)        # the part of the 56 px icons both are drawn in, shown 1:1: every pixel of them whole
const CURRENCY_WORD_X := 56.0                            # from the picture's left: the word ...
const CURRENCY_NUM_X := 120.0                            # ... and the number, in one column
const CURRENCY_W := 170.0
const CURRENCY_X := SCREEN_W - CURRENCY_W - 20.0 if CURRENCY_RIGHT else 20.0
var _currency_x: float = CURRENCY_X
const CURRENCY_Y = 12.0
const CURRENCY_ROW = 42.0
const PACK_BTN_W = 64.0
const PACK_BTN_H = 96.0
const KIT_BAG_TOP := -2.0                              # where the shut bag's drawing starts and ends inside its button
const KIT_BAG_FOOT := 88.0
const INK := Color(0.075, 0.07, 0.085, 1.0)
const AMBER := Color(0.89, 0.647, 0.247, 1.0)

var wallet_icon: TextureRect = null
var scrap_icon: TextureRect = null
var wallet_word: Label = null
var scrap_word: Label = null
var currency_shade: Control = null       # the soft dark behind the counts
var kit_shade: Control = null            # ... and the same behind what is in hand and the bag, together (owner 2027-01-01)
var equip_box: Control = null            # the in-hand item box right of the name row (hud_equip_box.gd)
var touch_overlay: Control = null        # on-screen stick + buttons (touch_overlay.gd)
var tutorial_card: Control = null        # the first run's instruction card (tutorial_card.gd)
var pack_wheel: Control = null           # the backpack ring (pack_wheel.gd) — real time, whole bag
var body_ring: Control = null            # a searched body's ring, beside the pack's (body_ring.gd, owner round 48i)
var pack_button: Control = null          # the clickable backpack in the strip (hud_pack_button.gd)
var ident_top: bool = false              # touch: the identity block is top-left (apply_identity_layout)

func _ready() -> void:
	# The HUD is the LAST node to process each frame (owner round 52: "when walking and prompts are available like hide or search... the text boxes judder and flash almost very quickly").
	# An autoload sits ahead of the whole scene in the tree, so at the default priority its `_process` ran BEFORE every owner's: a hide / talk pill hung over the player's head was placed at where the
	# head was a frame AGO (8.4 px behind at a step a tick; when the screen draws faster than the 60 ticks the lag came and went with them = a judder), and a pill an owner had just shown was
	# drawn for one frame wherever it last stood (the top-left corner, the first time). A later priority puts the placing after every anchor is set (`WORLD_PROMPT_*`, `_update_world_prompt`).
	process_priority = PROCESS_PRIORITY
	_layout()
	_create_cluster()
	_create_slot_icons()
	_create_item_tip()
	_create_feedback_label()
	_create_dialogue_panel()
	_create_quest_banner()
	tutorial_card = preload("res://scripts/tutorial_card.gd").new()
	$Control.add_child(tutorial_card)
	_create_fg_cat()
	_create_context_menu()
	_create_stamina_bar()
	_create_wallet_label()
	_create_scrap_label()
	_create_pack()
	_create_dev_warp_prompt()
	_create_dev_item_prompt()
	_create_dev_menu()
	# Listen-mode grey/ping/report overlay (own CanvasLayer above the HUD).
	listen_overlay = preload("res://scripts/listen_overlay.gd").new()
	add_child(listen_overlay)
	_create_smoke_fog()
	_create_speech_bubble()
	update_floor_label()
	update_portrait(0)
	_setup_portrait_button()
	_create_character_panel()
	update_mode_indicator()
	refresh_inventory()
	SettingsManager.device_changed.connect(func(_k): apply_identity_layout())
	apply_identity_layout()

func _layout() -> void:
	# The root Control spans the whole screen: it must NOT swallow mouse
	# events or click-to-move/world clicks never reach the game (playtest
	# bug). Children (slots, buttons) keep their own filters and stay
	# clickable.
	$Control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Floating text labels must never swallow a world click (click-to-move):
	# an IGNORE parent does NOT shield STOP children, so set each explicitly.
	floor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The old opaque bottom strip is gone (owner round 26c) — the node stays in hud.tscn but never shows.
	color_rect.visible = false
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# No floor / time / run text any more (owner round 26e: "extra bloat that isn't clean" — the floor is
	# announced on the stairs, and the sign on the wall says it). The scene's FloorLabel node stays (many
	# callers still `update_floor_label()`) but never shows; the top-right is the wallet + scrap now.
	floor_label.visible = false

	# The hotbar floats top-centre (there is no bar to sit in).
	hbox.set_anchors_preset(Control.PRESET_TOP_LEFT)        # the scene anchors it right-centre; pin it where we say
	hbox.grow_horizontal = Control.GROW_DIRECTION_END
	hbox.grow_vertical = Control.GROW_DIRECTION_END
	hbox.position = Vector2((SCREEN_W - HOTBAR_W) / 2.0, HOTBAR_Y)
	hbox.add_theme_constant_override("separation", 8)
	hbox.visible = hotbar_visible                       # hidden by default (see set_hotbar_visible)
	# The former "locked 6th slot" is now the inventory-upgrade unlock target,
	# so it joins the real slot list; _update_slot_locks() greys it until an
	# upgrade grants it.
	slots.append(slot_locked)
	for slot in slots:
		slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		slot.add_theme_stylebox_override("panel", _make_slot_style(false))


func _hud_label(text: String, size: int, col: Color, pos: Vector2, dim: Vector2, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	# One floating HUD line: never swallows a world click (click-to-move), outlined so it reads on any wall.
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", Words.line(size))
	l.position = pos
	l.size = dim
	l.horizontal_alignment = align
	$Control.add_child(l)
	return l


func _create_cluster() -> void:
	# --- bottom-left: the character themselves, close up, is THE clickable button (hover rim / bounce / profile panel). Their face IS the health display and shows what they
	# are going through (hud_avatar.gd). ---
	portrait.get_parent().remove_child(portrait)
	$Control.add_child(portrait)
	portrait.set_anchors_preset(Control.PRESET_TOP_LEFT)
	portrait.grow_vertical = Control.GROW_DIRECTION_END      # (the scene had it growing upward from the foot: a smaller size then hung off the bottom of the screen)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	avatar = Avatar.new()
	avatar.portrait = portrait
	add_child(avatar)

	# --- beside it: what is in hand (hud_equip_box.gd) ---
	equip_box = preload("res://scripts/hud_equip_box.gd").new()
	$Control.add_child(equip_box)
	equip_box.tapped.connect(use_equipped)
	stance_word = _hud_label("", 24, Color.WHITE, Vector2.ZERO, Vector2(140, 22))
	stance_word.visible = false


func _create_pack() -> void:
	# The backpack: THE inventory. A button in the bottom-right corner + its ring. (Dropping a loot item onto
	# this button takes it into the pack.)
	pack_button = preload("res://scripts/hud_pack_button.gd").new()
	pack_button.position = Vector2(SCREEN_W - CLUSTER_MARGIN - PACK_BTN_W, SCREEN_H - PACK_BTN_H - 8.0)
	$Control.add_child(pack_button)
	pack_button.pressed.connect(func() -> void:
		if pack_wheel != null:
			pack_wheel.toggle())
	pack_wheel = preload("res://scripts/pack_wheel.gd").new()
	$Control.add_child(pack_wheel)
	body_ring = preload("res://scripts/body_ring.gd").new()        # added AFTER the pack ring so its _input runs first (a press on it is never the pack's "click in the world")
	$Control.add_child(body_ring)
	# On-screen controls for a touchscreen (hidden unless one is in use — docs/CONTROLS.md).
	touch_overlay = preload("res://scripts/touch_overlay.gd").new()
	add_child(touch_overlay)
	pack_button.key_text = action_key_name("open_pack", "B")


func _create_slot_icons() -> void:
	for i in range(slots.size()):
		var slot = slots[i]
		var icon = TextureRect.new()
		icon.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# centred in the slot (owner round 25: the icon sat in the top-left corner — setting
		# anchors_preset on a code-built Control did nothing, so it stayed at the slot's origin)
		icon.position = Vector2(SLOT_SIZE - ICON_PX, SLOT_SIZE - ICON_PX) * 0.5
		icon.size = Vector2(ICON_PX, ICON_PX)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.visible = false
		slot.add_child(icon)
		slot_icons.append(icon)

		# Durability bar — thin strip at bottom of slot
		var dur_bg = ColorRect.new()
		dur_bg.size = Vector2(SLOT_SIZE - 4, 4)
		dur_bg.position = Vector2(2, SLOT_SIZE - 6)
		dur_bg.color = Color(0.2, 0.2, 0.2, 1.0)
		dur_bg.visible = false
		slot.add_child(dur_bg)

		var dur_fill = ColorRect.new()
		dur_fill.size = Vector2(SLOT_SIZE - 4, 4)
		dur_fill.position = Vector2(2, SLOT_SIZE - 6)
		dur_fill.color = Color(0.2, 0.8, 0.2, 1.0)
		dur_fill.visible = false
		slot.add_child(dur_fill)
		
		var key_label = Label.new()
		key_label.add_theme_font_size_override("font_size", 12)
		key_label.add_theme_color_override("font_color", Color(0.05, 0.05, 0.05, 1.0))
		key_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
		key_label.add_theme_constant_override("outline_size", 2)
		key_label.position = Vector2(2, 2)
		key_label.size = Vector2(SLOT_SIZE - 4, 16)
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_label.visible = false
		slot.add_child(key_label)
		slot_key_labels.append(key_label)
		# Workbench level tag ("Lv3") in the slot's bottom-left, clear of the top tag.
		var lv_label = Label.new()
		lv_label.add_theme_font_size_override("font_size", 10)
		lv_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.3, 1.0))
		lv_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		lv_label.add_theme_constant_override("outline_size", 3)
		lv_label.position = Vector2(3, SLOT_SIZE - 22)
		lv_label.size = Vector2(SLOT_SIZE - 6, 14)
		lv_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lv_label.visible = false
		slot.add_child(lv_label)
		slot_level_labels.append(lv_label)

		slot_durability_bars.append({"bg": dur_bg, "fill": dur_fill})

		slot.gui_input.connect(_on_slot_gui_input.bind(i))

func _create_feedback_label() -> void:
	# What the game says in passing ("Equipped Hammer.", "Inventory full.", "Nothing.", "Hammer picked up.") is a SPEECH BUBBLE over the player's head - the same dark bordered bubble and
	# pixel face as their other lines (owner round 49o: "this text box at the top of the screen needs to go and be replaced with a conversation bubble like we have in other areas";
	# it was a pill pinned to the top of the screen from round 48l). A refusal (`show_feedback(text, true)`) is red-edged and red. `feedback_label` stays the Label (callers and tests read its
	# text), `feedback_pill` the bubble that fades; `_position_feedback` pins it over the head and steps it above the player's own dialogue bubble and any world pill.
	feedback_pill = PanelContainer.new()
	feedback_pill.name = "FeedbackPill"
	feedback_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE  # never eat world clicks
	feedback_pill.z_index = 29
	feedback_pill.add_theme_stylebox_override("panel", Words.bare(BUBBLE_PAD))
	feedback_label = Words.spoken(BUBBLE_TEXT, 0.0)
	feedback_pill.add_child(feedback_label)
	feedback_pill.position = Vector2(SCREEN_W / 2 - 100, 96.0)
	feedback_pill.visible = false
	$Control.add_child(feedback_pill)
	feedback_tail = _make_bubble_tail()


# --- World-anchored loot prompt -------------------------------------------
# A lootable's "<name>  [Click] Take" used to be a Label sitting in the WORLD,
# so the zoomed-in room camera blew it up huge and blurry and it spilled past
# the walls. Instead it's a screen-space HUD label (crisp, exactly like the
# dialogue box) that TRACKS the item's projected screen position each frame and
# is clamped inside the viewport, so it's sharp, small, and never out of bounds.
# --- Crisp, world-anchored interaction prompts (screen-space) --------------
# Doors, stairwells, balcony zones and dropped loot all post their prompt here.
# Each is a line of outlined words with the key drawn as a key (prompt_line.gd; a dark pill until round 75), at ONE
# consistent size, projected from the owner's world anchor each
# frame and clamped fully on-screen and above the HUD bar. Several can show at
# once (e.g. a door prompt AND a loot prompt) — one per owner, so one leaving
# range never wipes another's.
const PromptLine := preload("res://scripts/prompt_line.gd")
const WORLD_PROMPT_FONT_SIZE := PromptLine.SIZE
const WORLD_PROMPT_PAD := Vector2(6, 5)    # the room kept clear round the words
const WORLD_PROMPT_GAP := 12.0             # screen px the pill floats above its anchor
const WORLD_PROMPT_STACK_GAP := 3.0        # screen px kept between two pills that would overlap (they stack)
const PROMPT_MAX_RISE := 12.0              # world px: the highest a pill's anchor may stand above the top of the player's head (owner round 49q: "we really need to stop having text so high")
const PROCESS_PRIORITY := 1000             # the HUD processes after every node left at the default 0 (see `_ready`: the pills are placed from anchors the owners set in THEIR `_process`)
var _world_prompts: Dictionary = {}        # owner instance_id -> {panel, label, pos}


func _make_world_prompt() -> Dictionary:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE   # never eat world clicks
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())      # (the rectangle is only the room it takes: prompt_line.gd draws the words and the key)
	var label := Label.new()                             # what it says, for the code that asks (never seen itself)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.visible = false
	var line := PromptLine.new()
	panel.add_child(line)
	panel.add_child(label)
	panel.visible = false
	$Control.add_child(panel)
	return {"panel": panel, "label": label, "line": line, "pos": Vector2.ZERO}


func show_world_prompt(prompt_owner: Node, text: String, world_pos: Vector2) -> void:
	if prompt_owner == null:
		return
	var id := prompt_owner.get_instance_id()
	if not _world_prompts.has(id):
		_world_prompts[id] = _make_world_prompt()
	var e = _world_prompts[id]
	e["raw"] = text
	e["label"].text = SettingsManager.localize(text)
	e["line"].text = e["label"].text
	e["pos"] = world_pos
	if not e["panel"].visible:
		# Shown now, but its position and size are whatever it last had (nothing at all, the top-left corner, the first time): it is unseen until `_update_world_prompt` has placed it
		# for this frame - which is the same frame, the HUD processing last, unless an owner shows it from a node that runs later still.
		e["panel"].modulate.a = 0.0
	e["panel"].visible = true


## Is a world prompt that mentions `token` (e.g. "[FORCE]") on screen? The touch overlay uses it to offer a context button
## (Force / Listen) only when the prompt next to the player actually says it will do something.
func world_prompt_mentions(token: String) -> bool:
	for e in _world_prompts.values():
		if e["panel"].is_visible_in_tree() and String(e["label"].text).contains(token):
			return true
	return false


func hide_world_prompt(prompt_owner: Node) -> void:
	# Only this owner's own pill is hidden, so one drop/door leaving range can't
	# wipe another's prompt.
	if prompt_owner == null:
		return
	var e = _world_prompts.get(prompt_owner.get_instance_id())
	if e != null:
		e["panel"].visible = false


func _update_world_prompt() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	# The pack ring is open: every world pill steps aside (owner round 33 — "When opening the bag, in game text like that door
	# behind being locked, it should disappear. it overlaps the wheel"). Faded, not hidden — `visible` is the pill's own state,
	# so each comes straight back when the ring closes.
	var hush: bool = pack_wheel != null and pack_wheel.is_visible_in_tree()
	var ceiling_y: float = _prompt_ceiling_y()
	var face := _player_face(cam)
	var shown: Array = []
	for id in _world_prompts.keys():
		# Owner gone (scene change, freed drop): drop its pill so nothing leaks.
		if instance_from_id(id) == null:
			_world_prompts[id]["panel"].queue_free()
			_world_prompts.erase(id)
			continue
		var e = _world_prompts[id]
		var panel: Panel = e["panel"]
		if not panel.visible:
			continue
		panel.modulate.a = 0.0 if hush else 1.0
		# ONE KEY, ONE MEANING (owner round 77, a door and a body each saying [E]: "two opportunities to press E, but when doing so enters the room. It's confusing"): only the thing the press would
		# really go to (InteractArbiter) shows it. The other keeps what else it offers (a door's Listen), or steps aside.
		if String(e["raw"]).contains("{take}"):            # the key that takes changes with the stance
			e["label"].text = SettingsManager.localize(e["raw"])
		var says: String = answer_free(e["label"].text, InteractArbiter.action_of(instance_from_id(id) as Node)) if _press_goes_elsewhere(instance_from_id(id)) else e["label"].text
		e["line"].text = says
		if says == "":
			panel.modulate.a = 0.0
			continue
		var tw: float = PromptLine.width(says, e["line"].get_theme_default_font())
		var pw: float = tw + WORLD_PROMPT_PAD.x * 2.0
		var ph: float = float(WORLD_PROMPT_FONT_SIZE) + WORLD_PROMPT_PAD.y * 2.0
		panel.size = Vector2(pw, ph)
		# Project the anchor into design pixels, float the pill above it, then clamp
		# fully on-screen and above the HUD bar.
		var anchor: Vector2 = e["pos"]
		anchor.y = maxf(anchor.y, ceiling_y)       # a pill is for the person at the thing: never a screen's height above their head
		var screen: Vector2 = (anchor - cam.get_screen_center_position()) * cam.zoom \
			+ Vector2(SCREEN_W, SCREEN_H) / 2.0
		var x: float = clampf(screen.x - pw / 2.0, 6.0, SCREEN_W - pw - 6.0)
		var y: float = clampf(screen.y - ph - WORLD_PROMPT_GAP, 6.0, SCREEN_H - 6.0 - ph)
		if face.size.x > 0.0 and face.intersects(Rect2(x, y, pw, ph)):
			y = maxf(6.0, face.position.y - ph - 4.0)      # never across the player's own face (round 86: the extinguisher's on the wall hangs at head height)
		panel.position = Vector2(x, y)      # (`_separate_world_prompts`, next, has the last word: it puts it on whole pixels)
		shown.append({"id": id, "panel": panel, "sx": screen.x})
	_separate_world_prompts(shown)


const FACE := Vector2(26.0, 27.0)      # world px: the player's head as drawn, from the top of the hair to the chin


## Where the player's face is on the screen (an empty Rect2 with nobody there).
func _player_face(cam: Camera2D) -> Rect2:
	var p = get_tree().get_first_node_in_group("player")
	if p == null or not is_instance_valid(p) or not p.has_method("drawn_head_top_position") or p.get("hide_spot") != null:
		return Rect2()
	var top: Vector2 = (p.drawn_head_top_position() - cam.get_screen_center_position()) * cam.zoom + Vector2(SCREEN_W, SCREEN_H) / 2.0
	return Rect2(top.x - FACE.x * 0.5 * cam.zoom.x, top.y, FACE.x * cam.zoom.x, FACE.y * cam.zoom.y)


## Would an [interact] press go to something other than `who` right now?
func _press_goes_elsewhere(who: Object) -> bool:
	return who is Node and who.is_inside_tree() and who.is_in_group(InteractArbiter.GROUP) and InteractArbiter.beaten(who)


## A prompt without its [interact] key and what that key would do; "" when no other key is left in it.
static func answer_free(text: String, action: String = "interact") -> String:
	var key := "[%s]" % SettingsManager.action_text(action)
	var a: int = text.find(key)
	if a < 0:
		return text
	var next: int = text.find("[", a + key.length())
	return text.substr(next).strip_edges() if next >= 0 else (text.substr(0, a).strip_edges() if text.substr(0, a).contains("[") else "")


## The world y above which no pill's anchor may stand: `PROMPT_MAX_RISE` over the top of the player's head (-INF when there is no player, so nothing is clamped between scenes).
func _prompt_ceiling_y() -> float:
	var pl = get_tree().get_first_node_in_group("player")
	if pl == null or not is_instance_valid(pl):
		return -INF
	var head: Vector2
	if pl.has_method("drawn_head_top_position"):
		head = pl.drawn_head_top_position()           # the DRAWN head (round 54b): on the body's number a pill held for Joe was pulled 21 px down onto his face
	elif pl.has_method("head_top_position"):
		head = pl.head_top_position()
	else:
		head = pl.global_position + Vector2(0, -26)
	return head.y - PROMPT_MAX_RISE


## Two pills never overlap (owner round 48i, on a screenshot of "Fire…" hidden behind "Torn Clothes [Click] Take": two pickups lay side by side, so their pills
## floated at the same spot). They are laid left to right by their anchor's screen x (a stable order: a pill never swaps places as the player walks), and one that
## would land on an earlier pill steps UP above it; if that leaves the screen it goes BELOW the stack instead, so every pill stays readable and on-screen.
func _separate_world_prompts(shown: Array) -> void:
	shown.sort_custom(func(a, b): return a["sx"] < b["sx"] or (a["sx"] == b["sx"] and int(a["id"]) < int(b["id"])))
	var placed: Array[Rect2] = _bubble_rects()      # a speech bubble keeps its place over the head (owner round 49q): the pills are the ones that step round it
	if quest_banner != null and quest_banner.visible:
		placed.append(Rect2(quest_banner.position, quest_banner.size))
	for e in shown:
		var panel: Panel = e["panel"]
		var r := Rect2(panel.position, panel.size)
		var up := _free_spot(r, placed, true)
		if up.position.y < 6.0:
			up = _free_spot(r, placed, false)
		panel.position = Vector2(roundf(up.position.x), roundf(up.position.y))      # whole screen pixels: a pill sliding past on a scrolling camera shimmers at a fraction (its text and its edge would step apart)
		placed.append(up)


## Every speech bubble that is up right now (the player's dialogue and passing words, a resident's / survivor's), as screen rects.
func _bubble_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for c in [dialogue_panel, feedback_pill]:
		if c is Control and is_instance_valid(c) and c.visible:
			out.append(Rect2(c.position, c.size))
	for b in get_tree().get_nodes_in_group("speech_bubble"):
		if b is Control and b.is_visible_in_tree() and b != dialogue_panel and b != feedback_pill:
			out.append(b.get_global_rect())
	return out


func _free_spot(r: Rect2, placed: Array[Rect2], upward: bool) -> Rect2:
	for _i in range(placed.size() + 1):
		var blocker := -1
		for k in range(placed.size()):
			if r.grow(WORLD_PROMPT_STACK_GAP).intersects(placed[k]):
				blocker = k
				break
		if blocker < 0:
			break
		r.position.y = placed[blocker].position.y - r.size.y - WORLD_PROMPT_STACK_GAP if upward else placed[blocker].end.y + WORLD_PROMPT_STACK_GAP
	return r


func world_prompt_panel(prompt_owner: Node) -> Panel:
	# Test/inspection accessor: the on-screen pill Panel for an owner, or null.
	if prompt_owner == null:
		return null
	var e = _world_prompts.get(prompt_owner.get_instance_id())
	return e["panel"] if e != null else null

## The player's lines are a SPEECH BUBBLE over their own head, like the residents' and survivors' (owner round 49f: "when player says things, the text should
## not be at the top of the screen… it should be one of those text bubbles like NPCs have. This is a necessary change please" - and it used to sit over the
## [E] Talk pill). The same dark bordered bubble, the same pixel face; `_position_dialogue` pins it above the head and steps it clear of any pill or other bubble.
const DIALOGUE_FONT := Words.SPEECH_FONT
const BEAT_PX := MenuLook.TEXT           # a line that WAITS to be read (a paused beat) is set a size up: a first player could not read the small one quickly (round 67)
const BEAT_HINT_PX := MenuLook.SMALL
const BEAT_W := 430.0
const DIALOGUE_W := 290.0               # the words' column
const BUBBLE_PAD := 6.0                 # room round them
const BUBBLE_HEAD_GAP := 3.0            # screen px between the top of the head and the tip of the tail
const BUBBLE_TAIL_H := 9.0              # the tail's height (scripts/bubble_tail.gd)
const BUBBLE_TAILED_SLACK := 6.0        # a bubble stacked more than this above its own head spot has been pushed up out of reach of it: no tail
const BUBBLE_SIDE_SHIFT := 0.3          # the PLAYER's bubble stands this fraction of its own width off to the side the figure is NOT facing: up and beside the head with its tail leaning in, so the face and the way ahead stay in view (owner round 54b)
const SPEAKER_HEAD_DY := -56.0          # world px above somebody ELSE's origin (the merchant's) where their head is
var dialogue_tail: Control = null
var feedback_tail: Control = null
var _dialogue_speaker_at := Vector2.INF  # a line that is NOT the player's (the merchant's) hangs over this WORLD point (the speaker's origin) instead of the player's head
const DIALOGUE_GAP := 6.0


func _create_dialogue_panel() -> void:
	dialogue_panel = PanelContainer.new()
	# Renders while the tree is paused (teaching beats pause the game); a
	# CanvasItem draws regardless of pause, but keep it ALWAYS to be safe.
	dialogue_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	# Pure display — must NEVER swallow world clicks (click-to-move).
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_panel.add_theme_stylebox_override("panel", Words.bare(BUBBLE_PAD))
	dialogue_panel.position = Vector2((SCREEN_W - DIALOGUE_W) / 2, 96)
	dialogue_panel.custom_minimum_size = Vector2(DIALOGUE_W + BUBBLE_PAD * 2.0, 0)
	dialogue_panel.visible = false

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	# IGNORE doesn't shield children — they hit-test independently.
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_panel.add_child(vbox)

	dialogue_label = Words.spoken(BUBBLE_TEXT, DIALOGUE_W)
	vbox.add_child(dialogue_label)

	dialogue_hint = Label.new()
	dialogue_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_hint.add_theme_font_override("font", DIALOGUE_FONT)
	dialogue_hint.add_theme_font_size_override("font_size", BUBBLE_PX)
	dialogue_hint.add_theme_color_override("font_color", Words.GOLD)
	Words.ink(dialogue_hint, BUBBLE_PX)
	dialogue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogue_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_hint.custom_minimum_size = Vector2(DIALOGUE_W, 0)
	dialogue_hint.visible = false
	vbox.add_child(dialogue_hint)

	$Control.add_child(dialogue_panel)
	dialogue_tail = _make_bubble_tail()


func _make_bubble_tail() -> Control:
	var t: Control = preload("res://scripts/bubble_tail.gd").new()
	t.visible = false
	$Control.add_child(t)
	return t


## Pin the bubble right over the player's head with a tail at it (owner round 49q: "it's still far too high, I don't like how disconnected it is from everything below"): the tail's
## tip sits `BUBBLE_HEAD_GAP` above the top of the head (`Player.head_top_position`), so the bubble is read as the person's, at every zoom. The bubble keeps the head: it steps only clear of
## another SPEECH BUBBLE (a resident's, the player's own other line) - world pills step round the bubble instead (`_separate_world_prompts`), a pill is the one that moves.
## With no player (a cut-scene between scenes) it falls back to the top-centre of the screen.
func _position_dialogue() -> void:
	if dialogue_panel == null or not dialogue_panel.visible:
		if dialogue_tail != null:
			dialogue_tail.visible = false
		return
	dialogue_panel.reset_size()
	var lay := _bubble_layout(dialogue_panel.size, _dialogue_speaker_at, dialogue_panel, [])
	dialogue_panel.position = lay["rect"].position
	_place_tail(dialogue_tail, lay)


## Where a bubble of size `sz` hangs: its tail's tip just over the player's head (or `speaker_at`, a world point, for somebody else's line), inside the screen. It rises only to clear another speech bubble
## (and the `also_avoid` panels, if they are showing); `me` is never counted against itself. Returns {rect, tip, tailed}: `tailed` is false once it was pushed up (or clamped) away from the head - a tail
## that no longer points at anyone is not drawn. With no player it falls back to the top-centre of the screen (no tail).
func _bubble_layout(sz: Vector2, speaker_at: Vector2, me: Control, also_avoid: Array) -> Dictionary:
	var pos := Vector2((SCREEN_W - sz.x) * 0.5, 96.0)
	var tip := Vector2.INF
	var shift := 0.0                                        # sideways, screen px: only the player's own bubble leans off to one side
	var player = get_tree().get_first_node_in_group("player")
	if speaker_at != Vector2.INF:
		tip = get_viewport().get_canvas_transform() * (speaker_at + Vector2(0, SPEAKER_HEAD_DY))
	elif player != null and is_instance_valid(player):
		var head_world: Vector2
		if player.has_method("drawn_head_top_position"):    # the DRAWN head (Joe is 80 px tall, the body's number 59: a bubble hung on that covered his face)
			head_world = player.drawn_head_top_position()
		elif player.has_method("head_top_position"):
			head_world = player.head_top_position()
		else:
			head_world = player.global_position + Vector2(0, -26)
		tip = get_viewport().get_canvas_transform() * head_world
		if player.has_method("facing_sign"):
			shift = -float(player.facing_sign()) * sz.x * BUBBLE_SIDE_SHIFT
	if tip != Vector2.INF:
		tip.y -= BUBBLE_HEAD_GAP
		pos = Vector2(tip.x - sz.x * 0.5 + shift, tip.y - BUBBLE_TAIL_H - sz.y)
	var home := pos.y
	pos = Vector2(clampf(pos.x, 8.0, SCREEN_W - sz.x - 8.0), clampf(pos.y, 8.0, SCREEN_H - sz.y - 8.0))
	var r := Rect2(pos, sz)
	var others: Array = []
	for b in get_tree().get_nodes_in_group("speech_bubble"):
		if b is Control and b.is_visible_in_tree() and b != me:
			others.append(b.get_global_rect())
	for c in also_avoid:
		if c is Control and is_instance_valid(c) and c.visible and c != me:
			others.append(Rect2(c.position, c.size))
	for pass_i in range(4):                                  # a few steps up is always enough; never loop for ever
		var hit := -1
		for i in range(others.size()):
			if r.grow(DIALOGUE_GAP * 0.5).intersects(others[i]):
				hit = i
				break
		if hit < 0:
			break
		r.position.y = others[hit].position.y - r.size.y - DIALOGUE_GAP
	r.position.y = clampf(r.position.y, 8.0, SCREEN_H - sz.y - 8.0)
	return {"rect": r, "tip": tip, "tailed": tip != Vector2.INF and absf(r.position.y - home) <= BUBBLE_TAILED_SLACK}


## Hang a bubble's tail on its bottom edge, pointing at the head the layout found - or hide it (stacked up out of reach, no speaker).
func _place_tail(tail: Control, lay: Dictionary) -> void:
	if tail == null:
		return
	var rect: Rect2 = lay["rect"]
	tail.visible = bool(lay["tailed"])
	if not tail.visible:
		return
	var tip: Vector2 = lay["tip"]
	# the tail stays inside the bubble's width, so a bubble clamped against the screen edge still points at the head's side of itself
	var x := clampf(tip.x, rect.position.x + 14.0, rect.end.x - 14.0)
	tail.point_at(Vector2(x, rect.end.y + BUBBLE_TAIL_H - 1.0))


## What the game says in passing hangs over the player's head too - above their own dialogue bubble when both are up.
func _position_feedback() -> void:
	if feedback_pill == null or not feedback_pill.visible:
		if feedback_tail != null:
			feedback_tail.visible = false
		return
	feedback_pill.reset_size()
	var lay := _bubble_layout(feedback_pill.size, Vector2.INF, feedback_pill, [dialogue_panel])
	feedback_pill.position = lay["rect"].position
	_place_tail(feedback_tail, lay)
	if feedback_tail != null:
		feedback_tail.modulate.a = feedback_pill.modulate.a


func show_dialogue(text: String, hint: String = "", persist: bool = false, seconds: float = 5.0, speaker_at: Vector2 = Vector2.INF) -> void:
	# Player-speech line. `persist` = a paused teaching beat that stays up until
	# hide_dialogue(); otherwise it auto-hides after `seconds`. `speaker_at` (a world point) is for a line somebody ELSE says (the merchant behind the lift's
	# doors): the same bubble hangs over THEM, so it never reads as the player talking and needs no "Merchant:" label.
	if dialogue_panel == null:
		return
	_dialogue_speaker_at = speaker_at
	dialogue_label.text = SettingsManager.localize(text)
	if hint != "":
		dialogue_hint.text = SettingsManager.localize(hint)
		dialogue_hint.visible = true
	else:
		dialogue_hint.visible = false
	_dress_dialogue(persist)
	dialogue_panel.visible = true
	dialogue_timer = 0.0 if persist else seconds
	_position_dialogue()
	call_deferred("_position_dialogue")        # the label's wrapped height settles a frame later (and a paused beat has no _process to fix it)


## The bubble's two dresses: a passing line in the pixel face every bubble has, and a line that waits for a press - larger, in the reading face, no wider than its words need.
func _dress_dialogue(beat: bool) -> void:
	var face: Font = DIALOGUE_FONT
	var px: int = BEAT_PX if beat else BUBBLE_PX
	var col_w: float = DIALOGUE_W
	if beat:
		col_w = clampf(face.get_string_size(dialogue_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 4.0, 200.0, BEAT_W)
	for l in [dialogue_label, dialogue_hint]:
		l.add_theme_font_override("font", face)
		l.custom_minimum_size = Vector2(col_w, 0)
		l.size = Vector2(col_w, 0)
	dialogue_label.add_theme_font_size_override("font_size", px)
	dialogue_hint.add_theme_font_size_override("font_size", BEAT_HINT_PX if beat else BUBBLE_PX)
	dialogue_panel.custom_minimum_size = Vector2(col_w + 16.0, 0)


## The personal-quest banner (scripts/quest_banner.gd; docs/CHARACTER_STORIES.md): a kicker, the quest's title, the objective.
func _create_quest_banner() -> void:
	quest_banner = preload("res://scripts/quest_banner.gd").new()
	$Control.add_child(quest_banner)


func show_quest_banner(kicker: String, title_text: String, objective: String) -> void:
	Game.music_sting({"NEW QUEST": "quest_new", "QUEST COMPLETE": "quest_done"}.get(kicker, "quest_step"))
	if quest_banner != null:
		quest_banner.show_banner(kicker, title_text, objective)


## Vivianne's cat running across the foreground now and then (scripts/fg_cat.gd).
func _create_fg_cat() -> void:
	fg_cat = preload("res://scripts/fg_cat.gd").new()
	$Control.add_child(fg_cat)


func hide_dialogue() -> void:
	_dialogue_speaker_at = Vector2.INF
	if dialogue_panel == null:
		return
	dialogue_panel.visible = false
	if dialogue_tail != null:
		dialogue_tail.visible = false
	dialogue_timer = 0.0


func _create_context_menu() -> void:
	context_menu = PanelContainer.new()
	context_menu.visible = false
	var vbox = VBoxContainer.new()
	context_menu.add_child(vbox)

	var use_btn = Button.new()
	use_btn.text = "Use"
	use_btn.pressed.connect(_context_use)
	vbox.add_child(use_btn)

	var discard_btn = Button.new()
	discard_btn.text = "Discard"
	discard_btn.pressed.connect(_context_discard)
	vbox.add_child(discard_btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.pressed.connect(_context_cancel)
	vbox.add_child(cancel_btn)

	$Control.add_child(context_menu)

func _create_stamina_bar() -> void:
	# The stamina ARC (hud_stamina.gd) lies behind the avatar, on the same grid of big pixels: it fills, dries up and shows what the breath is doing (docs/STAMINA.md "The arc").
	# The stamina itself arrives through update_stamina(); what the numbers MEAN (the reserve line, a shove, the stance, the Adrenaline clock, a collapse) is fed every frame by
	# _feed_stamina_bar(). apply_identity_layout() puts it in place.
	stamina_bar = preload("res://scripts/hud_stamina.gd").new()
	$Control.add_child(stamina_bar)
	$Control.move_child(stamina_bar, portrait.get_index() + 1)      # in front of the shoulder it goes round


func _currency_icon(item_id: String, x: float) -> TextureRect:
	var t := TextureRect.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cut := AtlasTexture.new()
	cut.atlas = ItemData.get_texture(item_id)
	cut.region = CURRENCY_CUT
	t.texture = cut
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.position = Vector2(x, CURRENCY_Y)
	t.size = CURRENCY_CUT.size
	t.visible = false
	$Control.add_child(t)
	return t


func _create_wallet_label() -> void:
	# Cash: the wallet's balance.
	currency_shade = _soft_shade()
	wallet_icon = _currency_icon("033", _currency_x)
	wallet_label = _hud_label("", 32, Color(0.80, 0.72, 0.90), Vector2.ZERO, Vector2(60, 28))
	wallet_word = _hud_label("Cash", 24, Words.CREAM, Vector2.ZERO, Vector2(50, 24))
	wallet_label.visible = false
	update_wallet()


func _create_dev_warp_prompt() -> void:
	# DEV: F6 floor-warp prompt (see dev_warp_prompt.gd). Lives on the HUD
	# layer so it exists in every gameplay scene.
	var warp = preload("res://scripts/dev_warp_prompt.gd").new()
	$Control.add_child(warp)


func _create_dev_item_prompt() -> void:
	# DEV: item-spawn prompt (see dev_item_prompt.gd). Opened from the F1 dev menu.
	# Lives on the HUD layer so it exists in every gameplay scene.
	var spawn = preload("res://scripts/dev_item_prompt.gd").new()
	$Control.add_child(spawn)


func _create_dev_menu() -> void:
	# DEV: the F1 consolidated dev-tools menu (see dev_menu.gd). One panel for god
	# mode / health / run / hazard / wallet / tutorial / warp / item — no more juggling
	# eight function keys (and nothing on F8, which the editor steals as Stop).
	var menu = preload("res://scripts/dev_menu.gd").new()
	$Control.add_child(menu)


func _create_scrap_label() -> void:
	# Scrap: the same treatment, on the row under the notes (docs/SCRAP_UPGRADES.md).
	scrap_icon = _currency_icon("037", _currency_x)
	scrap_label = _hud_label("", 32, Color(0.85, 0.75, 0.5), Vector2.ZERO, Vector2(60, 28))
	scrap_word = _hud_label("Scrap", 24, Words.CREAM, Vector2.ZERO, Vector2(50, 24))
	scrap_label.visible = false
	update_scrap()


func update_scrap() -> void:
	if scrap_label == null:
		return
	scrap_label.visible = WorldState.scrap_unlocked
	if scrap_icon != null:
		scrap_icon.visible = WorldState.scrap_unlocked
	scrap_label.text = str(WorldState.scrap)
	_layout_currency()


## Notes on the first row, scrap under it — or scrap alone on the first row while the wallet is still locked.
func _layout_currency() -> void:
	if scrap_label == null or scrap_icon == null:
		return
	var at := CURRENCY_TOUCH if ident_top else Vector2(_currency_x, CURRENCY_Y)
	var step := Vector2(CURRENCY_W + 14.0, 0.0) if CURRENCY_BESIDE else Vector2(0.0, CURRENCY_ROW)
	var n := 0.0
	for row in [[wallet_icon, wallet_word, wallet_label, WorldState.wallet_unlocked], [scrap_icon, scrap_word, scrap_label, WorldState.scrap_unlocked]]:
		for part in row.slice(0, 3):
			if part != null:
				part.visible = row[3]
		if row[0] != null:
			row[0].position = at + step * n
			row[1].position = row[0].position + Vector2(CURRENCY_WORD_X, 7.0)
			row[2].position = row[0].position + Vector2(CURRENCY_NUM_X, 0.0)
		if row[3]:
			n += 1.0
	if currency_shade != null:
		currency_shade.visible = n > 0.0
		currency_shade.position = at - Vector2(8.0, 4.0)
		currency_shade.size = Vector2(CURRENCY_W, CURRENCY_CUT.size.y) + step * maxf(n - 1.0, 0.0) + Vector2(16.0, 8.0)
		currency_shade.queue_redraw()


## A soft dark patch for HUD things to sit on: no frame, no edge. Everything on the HUD that has one has THIS one.
func _soft_shade() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func(): Words.shade(c, Rect2(Vector2.ZERO, c.size), 0.42, 10))
	$Control.add_child(c)
	return c


func _layout_kit_shade() -> void:
	if equip_box == null or portrait == null:
		return
	if kit_shade == null:
		kit_shade = _soft_shade()
		$Control.move_child(kit_shade, portrait.get_index())       # behind the avatar too
	var r := Rect2(equip_box.position, equip_box.size) if equip_box.has_item else Rect2()          # with empty hands there is only the bag to lie behind
	var bag: bool = pack_button != null and is_instance_valid(pack_button) and pack_button.visible
	kit_shade.visible = bag or equip_box.has_item
	if bag:
		r = Rect2(pack_button.position + Vector2(0.0, KIT_BAG_TOP), Vector2(PACK_BTN_W, KIT_BAG_FOOT - KIT_BAG_TOP)) if not equip_box.has_item else r.merge(Rect2(pack_button.position + Vector2(0.0, KIT_BAG_TOP), Vector2(PACK_BTN_W, KIT_BAG_FOOT - KIT_BAG_TOP)))
	r = r.grow_individual(2.0, 6.0, 8.0, 4.0)
	kit_shade.position = r.position
	kit_shade.size = r.size
	kit_shade.queue_redraw()


func update_wallet() -> void:
	if wallet_label == null:
		return
	wallet_label.visible = WorldState.wallet_unlocked
	if wallet_icon != null:
		wallet_icon.visible = WorldState.wallet_unlocked
	wallet_label.text = str(WorldState.wallet_balance)
	_layout_currency()


func update_stamina(current: float, maximum: float) -> void:
	if stamina_bar != null and stamina_bar.has_method("set_values"):
		stamina_bar.set_values(current, maximum)


## The stamina bar's context, every frame: the reserve line, what one shove costs THIS character, the stance, the Adrenaline surge's clock and whether the player is down on the
## floor. Event-driven `update_stamina` only fires when the points CHANGE, and a free (Adrenaline) run changes none - so the glow and the flicker would never repaint. The points
## themselves are re-synced here too whenever the bar has drifted from the truth (a perk that changed the bar's size, a value set without an event): it can never show a stale bar.
func _feed_stamina_bar() -> void:
	if stamina_bar == null or not stamina_bar.has_method("set_context"):
		return
	var maximum: float = WorldState.get_max_stamina()
	var points: float = clampf(WorldState.stamina, 0.0, maximum)
	if absf(points - stamina_bar.cur_pts) > 0.0005 or not is_equal_approx(maximum, stamina_bar.max_pts):
		stamina_bar.set_values(points, maximum)
	var pl = get_tree().get_first_node_in_group("player")
	var down_v = pl.get("is_exhausted") if pl != null and is_instance_valid(pl) else null     # a stand-in in the group (a test's, a cut-scene double) has no breath of its own: read it as "not down"
	var is_down: bool = typeof(down_v) == TYPE_BOOL and down_v
	stamina_bar.set_context(WorldState.get_reserve_line(), WorldState.is_scavenge_mode, WorldState.surge_left, is_down)

# --- smoke fog (reduced visibility while standing in a blaze's smoke) --------
var smoke_fog_rect: TextureRect = null
var _fog_alpha: float = 0.0
var _fog_target: float = 0.0
const FOG_MAX_ALPHA := 0.34


func _create_smoke_fog() -> void:
	# A SUBTLE, washed-out haze — a warm-grey veil that hangs a little denser up top
	# (where smoke gathers) but touches the whole screen, so a fire floor reads as
	# gradually hazy / slightly washed-out and darker. NOT a heavy black fog, and NOT
	# something you have to crouch under — pure atmosphere. Proper smoke art later.
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color(0.44, 0.41, 0.37, 0.95),  # top: light warm-grey haze
		Color(0.44, 0.41, 0.37, 0.6),   # middle
		Color(0.44, 0.41, 0.37, 0.38),  # floor: still a touch of haze (washes the whole view)
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)         # vertical
	tex.width = 8
	tex.height = 64
	smoke_fog_rect = TextureRect.new()
	smoke_fog_rect.texture = tex
	smoke_fog_rect.stretch_mode = TextureRect.STRETCH_SCALE
	smoke_fog_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	smoke_fog_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	smoke_fog_rect.modulate.a = 0.0
	$Control.add_child(smoke_fog_rect)
	$Control.move_child(smoke_fog_rect, 0)   # behind the HUD elements, over the world


# --- speech bubble (small line above the player's head) ----------------------
var speech_panel: PanelContainer = null
var speech_label: Label = null
var speech_timer: float = 0.0


func _create_speech_bubble() -> void:
	speech_panel = PanelContainer.new()
	speech_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speech_panel.add_theme_stylebox_override("panel", Words.bare(BUBBLE_PAD))
	speech_label = Words.spoken(BUBBLE_TEXT, 0.0)
	speech_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	speech_panel.add_child(speech_label)
	speech_panel.visible = false
	speech_panel.z_index = 30
	$Control.add_child(speech_panel)


func show_speech(text: String, seconds: float = 2.5) -> void:
	# A small speech bubble above the player's head (used for fire/smoke reactions).
	if speech_panel == null:
		return
	speech_label.text = text
	speech_panel.visible = true
	speech_timer = seconds
	_position_speech()


func _position_speech() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player == null or not is_instance_valid(player):
		speech_panel.visible = false
		return
	speech_panel.reset_size()
	var sz := speech_panel.size
	var head: Vector2 = get_viewport().get_canvas_transform() * (player.global_position + Vector2(0, -52))
	var px := clampf(head.x - sz.x * 0.5, 6.0, SCREEN_W - sz.x - 6.0)
	var py := clampf(head.y - sz.y, 6.0, SCREEN_H - sz.y - 6.0)
	speech_panel.position = Vector2(px, py)


func set_smoke_fog(on: bool, intensity: float = 1.0) -> void:
	# Atmosphere only: a gradual hazy wash whose strength scales with how much of the
	# floor is alight, building up from nothing (no crouch, no damage). It eases in via
	# _update_smoke_fog, so it thickens gradually rather than snapping on.
	_fog_target = clampf(intensity, 0.0, 1.0) if on else 0.0


func _update_smoke_fog(delta: float) -> void:
	if smoke_fog_rect == null:
		return
	_fog_alpha = move_toward(_fog_alpha, _fog_target, delta * 0.5)   # slow, gradual build
	smoke_fog_rect.modulate.a = _fog_alpha * FOG_MAX_ALPHA


func _process(delta: float) -> void:
	_fade_identity_over_player(delta)
	_feed_stamina_bar()
	_update_stance_line()
	if equip_box != null and equip_box.has_item and equip_box.put_away != (equip_box.is_weapon and WorldState.is_scavenge_mode):
		_update_equipped_chip()             # (a scene can change the stance without saying so)
	if _stance_t > 0.0:
		_stance_t -= delta
		stance_word.modulate.a = clampf(_stance_t / 0.4, 0.0, 1.0)
		stance_word.visible = _stance_t > 0.0
	if pack_button != null:
		var pl = get_tree().get_first_node_in_group("player")
		pack_button.is_pack_open = pl != null and is_instance_valid(pl) and str(pl.get("pack_phase")) in ["kneel", "open"]
	_update_drag()
	_update_item_tip(delta)
	_position_dialogue()          # the speech bubbles first: a world pill steps round them, never the other way
	_position_feedback()
	_update_world_prompt()
	_update_smoke_fog(delta)
	if speech_timer > 0.0:
		speech_timer -= delta
		_position_speech()
		if speech_timer <= 0.0:
			speech_panel.visible = false
	if feedback_timer > 0:
		feedback_timer -= delta
		var alpha = min(feedback_timer / 0.5, 1.0)
		feedback_pill.modulate = Color(1, 1, 1, alpha)
		if feedback_timer <= 0:
			feedback_pill.visible = false
			if feedback_tail != null:
				feedback_tail.visible = false

	# Transient dialogue auto-hide (persistent prompt lines keep timer at 0).
	if dialogue_timer > 0:
		dialogue_timer -= delta
		if dialogue_timer <= 0:
			hide_dialogue()

	# Close context menu on click outside
	if context_menu and context_menu.visible:
		if Input.is_action_just_pressed("interact") or \
		   (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and \
		   not context_menu.get_global_rect().has_point(get_viewport().get_mouse_position())):
			context_menu.visible = false

func _on_slot_gui_input(event: InputEvent, slot_index: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# Arm a potential drag; the actual drag start / drop / cancel is driven
		# by mouse polling in _process, since a slot's gui_input stops firing
		# once the cursor leaves it. A plain press (no drag) still selects, and
		# a double-press still uses the item.
		if slot_index < WorldState.inventory.size():
			drag_from = slot_index
			drag_armed_pos = get_viewport().get_mouse_position()
		var now = Time.get_ticks_msec() / 1000.0
		if last_click_slot == slot_index and (now - last_click_time) < DOUBLE_CLICK_TIME:
			var player = get_tree().get_first_node_in_group("player")
			if player and player.has_method("use_item"):
				player.use_item(slot_index)
			last_click_slot = -1
			drag_from = -1
		else:
			select_slot(slot_index)
			last_click_time = now
			last_click_slot = slot_index
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if slot_index < WorldState.inventory.size():
			show_context_menu(slot_index)


func _update_drag() -> void:
	# Whole drag lifecycle, polled so it survives the cursor leaving the slot.
	if drag_from < 0:
		return
	var held = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if not drag_active:
		if not held:
			drag_from = -1  # released without moving — it was just a click
			return
		if get_viewport().get_mouse_position().distance_to(drag_armed_pos) > DRAG_THRESHOLD:
			_start_drag()
	else:
		drag_icon.position = get_viewport().get_mouse_position() - Vector2(ICON_PX, ICON_PX) * 0.5
		if not held:
			_finish_drag()


func _start_drag() -> void:
	drag_active = true
	# The item lifts out of its slot: the slot keeps a faint ghost of it, and just the item — no box
	# behind it — follows the pointer, centred on it.
	if drag_from >= 0 and drag_from < slot_icons.size():
		slot_icons[drag_from].modulate.a = 0.3
	drag_icon = TextureRect.new()
	drag_icon.texture = ItemData.get_texture(WorldState.get_item_id_at(drag_from))
	drag_icon.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
	drag_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	drag_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_icon.modulate = Color(1, 1, 1, 0.9)
	drag_icon.size = Vector2(ICON_PX, ICON_PX)
	drag_icon.position = get_viewport().get_mouse_position() - drag_icon.size * 0.5
	$Control.add_child(drag_icon)


func _finish_drag() -> void:
	drag_active = false
	if drag_icon != null:
		drag_icon.queue_free()
		drag_icon = null
	var from = drag_from
	drag_from = -1
	refresh_inventory()                         # the lifted slot's icon back to full (every outcome)
	if from < 0 or from >= WorldState.inventory.size():
		return
	var mouse = get_viewport().get_mouse_position()
	# Dropped on another slot?
	for i in range(slots.size()):
		if slots[i].get_global_rect().has_point(mouse) and i != from:
			_drop_on_slot(from, i)
			return
	# Dropped on the game world (anywhere that isn't a HUD widget) = discard, thrown the way it was dragged (owner round 48h).
	if not pointer_over_widget(mouse):
		_discard_slot(from, drop_dir_for(mouse))


func _drop_on_slot(from: int, to: int) -> void:
	if slot_is_locked(to):
		return  # can't place into a still-locked slot
	var from_inst = WorldState.get_instance_at(from)
	# Dropping onto an empty slot reorders to the end.
	if to >= WorldState.inventory.size():
		WorldState.move_inventory_slot_to_end(from)
		refresh_inventory()
		return
	# Bullets onto a gun (either direction) load the magazine.
	if to < WorldState.inventory.size():
		var gun_inst: ItemInstance = WorldState.ammo_gun_pair(from_inst, WorldState.get_instance_at(to))
		if gun_inst != null:
			show_feedback(String(WorldState.load_gun_from_pack(gun_inst)["msg"]))
			return
		# A battery onto a torch (either direction) refills it.
		var torch_inst: ItemInstance = WorldState.battery_torch_pair(from_inst, WorldState.get_instance_at(to))
		if torch_inst != null:
			var tres: Dictionary = WorldState.load_torch_battery(torch_inst)
			show_feedback(String(tres["msg"]), not bool(tres["loaded"]))
			return
		# The same medical item onto itself: pour the units across (up to three a slot).
		if WorldState.merge_medical_slots(from, to) > 0:
			refresh_inventory()
			return
	WorldState.swap_inventory_slots(from, to)
	refresh_inventory()


func _discard_slot(slot_index: int, dir_x: float = 0.0) -> void:
	if slot_index < 0 or slot_index >= WorldState.inventory.size():
		return
	var instance = WorldState.get_instance_at(slot_index)
	var item_data = instance.get_data()
	_drop_to_world(instance, dir_x)
	if selected_slot > slot_index:
		selected_slot -= 1
	elif selected_slot == slot_index:
		selected_slot = -1
	WorldState.remove_from_inventory(slot_index)
	_update_slot_highlights()
	refresh_inventory()
	show_feedback(item_data.get("name", "Item") + " dropped.")

# Put a discarded item on the floor WITH ITS MEMORY (docs/SCRAP_UPGRADES.md "discard memory"):
# a weapon keeps its durability / magazine / damage / workbench level + perks, a stack keeps its
# count, and a BROKEN weapon or tool still drops (it's repairable, and upgrade feed) — an accidental
# drop is always recoverable exactly as it was. Only a used-up consumable just goes.
func _drop_to_world(instance, dir_x: float = 0.0) -> void:
	if instance.is_depleted and not instance.is_repairable():
		return
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var d: Dictionary = instance.get_data()
	var extra = {}
	if instance.target_apartment != "":
		extra["target_apartment"] = instance.target_apartment
	if d.get("is_money", false) or d.get("is_ammo", false) or d.get("is_fuse", false) \
			or (d.get("is_throwable", false) and instance.count > 1):
		extra["amount"] = instance.count          # a stack comes back as the same count
	else:
		extra["instance"] = WorldState.instance_to_dict(instance)
	WorldState.drop_item_from(player, instance.item_id, extra, dir_x)


## Which way an item let go at screen point `pos` is thrown (owner round 48h: "if I drag an item out to drop it, it should fall out in the direction I dragged it
## out"): toward the side of the player it was dragged to, -1 left / +1 right; 0 = let go right over them (a short toss either way, as before).
const DROP_DEADZONE := 14.0
const NO_CAMERA := -99999.0


## The player's x on screen, or NO_CAMERA while there is none (a test, a scene change).
func player_screen_x() -> float:
	var p = get_tree().get_first_node_in_group("player")
	var cam = p.get_node_or_null("Camera2D") if p != null else null
	if cam == null or not cam.is_inside_tree():
		return NO_CAMERA
	return (p.global_position.x - cam.get_screen_center_position().x) * cam.zoom.x + get_viewport().get_visible_rect().size.x * 0.5


func drop_dir_for(pos: Vector2, fallback_x: float = NO_CAMERA) -> float:
	var sx: float = player_screen_x()
	if sx == NO_CAMERA:
		sx = fallback_x
	if sx == NO_CAMERA:
		return 0.0
	var dx: float = pos.x - sx
	return 0.0 if absf(dx) < DROP_DEADZONE else signf(dx)


# --- ITEM TOOLTIP: hover a slot for the details (owner: "recognise the item instantly, then hover
# over it if they want more information"). The icon says WHAT it is; this says how it's doing. ---------
const ICON_PX := 56.0                  # icons are drawn 56x56 (tools/art/item_icons.py) — shown 1:1
const TIP_DELAY := 0.18
const TIP_W := 250.0
var item_tip: PanelContainer = null
var _tip_title: Label = null
var _tip_stats: Label = null
var _tip_desc: Label = null
var _tip_hint: Label = null
var _tip_slot: int = -1
var _tip_t: float = 0.0
var tip_mouse_override = null          # tests only: a Vector2 stands in for the pointer (headless has none)


const STANCE_COL_SCAV := Words.SCAVENGE
const STANCE_COL_COMBAT := Words.COMBAT


## Put the identity block where the device wants it (re-run when the device / the touch setting changes).
func apply_identity_layout() -> void:
	ident_top = SettingsManager.touch_ui_wanted()
	_currency_x = CURRENCY_TOUCH.x if ident_top else CURRENCY_X
	_layout_currency()
	if pack_button != null and is_instance_valid(pack_button) and pack_button.has_method("set_touch_pad"):
		pack_button.set_touch_pad(ident_top)        # a bigger hit area for a thumb (the art stays put)
	if portrait == null:
		return
	if ident_top:
		portrait.size = Vector2(TOP_PORTRAIT_W, TOP_PORTRAIT_H)
		portrait.position = Vector2(TOP_PAD + 2.0 * TOP_AVATAR_PX, TOP_PAD)
	else:
		portrait.size = Vector2(PORTRAIT_W, PORTRAIT_H)
		portrait.position = Vector2(IDENT_X, IDENT_Y)
	portrait.pivot_offset = portrait.size * 0.5
	var pr := Rect2(portrait.position, portrait.size)
	if stamina_bar != null:
		var big: float = pr.size.x / 28.0
		stamina_bar.position = pr.position - Vector2(stamina_bar.PAD) * big
		stamina_bar.size = Vector2(stamina_bar.CELLS) * big
		if _portrait_outline_mat != null:             # nothing of the figure shows outside the crescent's own circle, below its middle
			_portrait_outline_mat.set_shader_parameter("ring", Vector3((stamina_bar.CENTRE.x - stamina_bar.PAD.x) * big, stamina_bar.CENTRE.y * big, (stamina_bar.RADIUS - 0.5) * big))
	if equip_box != null:
		equip_box.position = Vector2(pr.end.x + (0.0 if ident_top else -8.0), pr.end.y - equip_box.size.y - (0.0 if ident_top else 8.0))
	if stance_word != null:
		stance_word.position = Vector2(equip_box.position.x + 4.0, equip_box.position.y - 30.0)
	if pack_button != null and is_instance_valid(pack_button) and not ident_top:
		# the backpack stands NEXT to the avatar (owner 2026-12-31: "so empty having it all the way to the right"): just right of the in-hand box
		pack_button.position = Vector2((equip_box.position.x + equip_box.size.x if equip_box != null else pr.end.x + 64.0) + 12.0, SCREEN_H - PACK_BTN_H - 8.0)
	elif pack_button != null and is_instance_valid(pack_button) and equip_box != null:          # a touchscreen: the same three in the same order, along the top; the bag's body on the item's line
		pack_button.position = Vector2(equip_box.position.x + equip_box.size.x + 4.0, equip_box.position.y + equip_box.FOOT - 76.0)
	_layout_kit_shade()


func _create_item_tip() -> void:
	item_tip = PanelContainer.new()
	item_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_tip.visible = false
	item_tip.z_index = 50
	item_tip.add_theme_stylebox_override("panel", Words.bare(8))
	item_tip.draw.connect(func(): Words.shade(item_tip, Rect2(Vector2.ZERO, item_tip.size), 0.78))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 3)
	item_tip.add_child(box)
	_tip_title = _tip_label(box, 32, Words.CREAM)
	_tip_stats = _tip_label(box, 24, Color(0.80, 0.86, 0.92))
	_tip_desc = _tip_label(box, 24, Color(0.80, 0.77, 0.72))
	_tip_hint = _tip_label(box, 24, Words.GOLD)
	$Control.add_child(item_tip)


func _tip_label(box: Node, size: int, col: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	Words.ink(l, size)
	l.add_theme_constant_override("line_spacing", Words.LEADING)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(TIP_W, 0)
	box.add_child(l)
	return l


## What the tooltip says about an item: {title, stats (lines), desc, hint, broken}.
func item_tip_content(inst) -> Dictionary:
	var d: Dictionary = inst.get_data()
	var stats: Array = []
	var broken := false
	var tier: String = inst.tier_label()
	if tier != "":
		stats.append(tier)
	var max_d: int = inst.get_max_durability()
	if inst.is_depleted and max_d > 0:
		broken = true
		stats.append("BROKEN — repair it with a toolbox or at a workbench")
	elif d.get("is_weapon", false) and _is_gun_data(d):
		stats.append("Magazine %d / %d" % [inst.mag_count, inst.get_mag_cap()])
		if inst.is_damaged:
			broken = true
			stats.append("Damaged — shoots wide until repaired")
	elif d.get("is_torch", false):
		var tf: float = WorldState.torch_fraction(inst)
		stats.append("Battery %d%%" % int(round(tf * 100.0)) if tf > 0.0 else "Battery dead")
	elif max_d > 1:
		stats.append(("Durability %d / %d" if d.get("is_weapon", false) else "Uses left %d / %d") % [inst.current_durability, max_d])
	if d.get("is_money", false):
		stats.append("%d in notes" % inst.count)
	elif d.get("is_ammo", false):
		stats.append("%d rounds" % inst.count)
	elif inst.count > 1:
		stats.append("x%d" % inst.count)
	if d.get("is_health_item", false):
		stats.append("Heals %d%s" % [inst.base_heals() + WorldState.get_heal_bonus(), "  (part used)" if inst.heal_scale < 0.999 else ""])
		if inst.heal_breath() > 0.0:
			stats.append("Restores %d stamina" % int(inst.heal_breath()))
	var hint := ""
	if d.get("is_key", false) and str(inst.target_apartment) != "":
		var tgt: String = str(inst.target_apartment)
		if tgt.begins_with(WorldState.CABINET_KEY_PREFIX):
			hint = ("Opens the gun cabinet in the living room of " + WorldState.key_where(tgt)) if not WorldState.key_is_dead(tgt) \
				else ("Its cabinet is gone — nothing in " + WorldState.key_where(tgt) + " takes this key now")
		else:
			hint = "Opens the front door of " + WorldState.key_where(tgt)
	elif d.get("is_torch", false):
		hint = "Use it to switch it on and off · a lit torch shows you the dark, and shows you to the things"
	elif d.get("is_battery", false):
		hint = "Use it, or drag it onto a torch, to refill the torch"
	elif d.get("is_molotov", false):
		hint = "Double-click to throw — it bursts into flame where it lands"
	elif d.get("is_bottle", false):
		hint = "Double-click to throw — it smashes where it lands"
	elif d.get("is_junk", false):
		hint = "Junk — break it down at a workbench, or drag it out to drop it"
	elif d.get("is_weapon", false):
		hint = "Click to equip · double-click to use"
	elif d.get("is_health_item", false) or d.get("is_speed_boost", false) or d.get("is_extinguisher", false) \
			or d.get("is_throwable", false) or d.get("can_repair", false):
		hint = "Double-click to use"
	var key_tgt: String = str(inst.target_apartment) if d.get("is_key", false) else ""
	return {"title": inst.get_display_name(), "stats": stats, "desc": str(d.get("description", "")),
		"hint": hint, "broken": broken, "legendary": inst.level >= WeaponUpgrades.LEGENDARY_LEVEL,
		"key_target": key_tgt}


func _is_gun_data(d: Dictionary) -> bool:
	return str(d.get("name", "")).to_lower() == "gun"


func _hovered_slot() -> int:
	var mouse: Vector2 = tip_mouse_override if tip_mouse_override is Vector2 else get_viewport().get_mouse_position()
	# the IN-HAND box (owner round 33: "If I hover the mouse over the item, we should get a little text box saying what the
	# item is/level/durability… unless I check the wheel I don't know what this key is for")
	if equip_box != null and equip_box.is_visible_in_tree() and selected_slot >= 0 and selected_slot < WorldState.inventory.size() \
			and equip_box.get_global_rect().has_point(mouse):
		return selected_slot
	if not hotbar_visible:
		return -1
	for i in range(slots.size()):
		if i < WorldState.inventory.size() and slots[i].get_global_rect().has_point(mouse):
			return i
	return -1


## Is the pointer on the in-hand box (rather than a hotbar slot)? The tip then rises ABOVE it (it sits at the screen's foot).
func _tip_on_equip_box() -> bool:
	var mouse: Vector2 = tip_mouse_override if tip_mouse_override is Vector2 else get_viewport().get_mouse_position()
	return equip_box != null and equip_box.is_visible_in_tree() and equip_box.get_global_rect().has_point(mouse)


func _update_item_tip(delta: float) -> void:
	if item_tip == null:
		return
	var i := -1 if (drag_active or (context_menu != null and context_menu.visible)) else _hovered_slot()
	if i != _tip_slot:
		_tip_slot = i
		_tip_t = 0.0
		item_tip.visible = false
	if i < 0:
		return
	_tip_t += delta
	if _tip_t < TIP_DELAY:
		return
	show_item_tip(i)


## Fill + place the tooltip for slot i (public so tests and the drag code can drive it).
func show_item_tip(i: int) -> void:
	var inst = WorldState.get_instance_at(i) if i >= 0 and i < WorldState.inventory.size() else null
	if inst == null:
		item_tip.visible = false
		return
	var c: Dictionary = item_tip_content(inst)
	_tip_title.text = c["title"]
	_tip_title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.3) if c["legendary"] else Color(0.97, 0.94, 0.84))
	_tip_stats.text = "\n".join(c["stats"])
	_tip_stats.visible = not c["stats"].is_empty()
	_tip_stats.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4) if c["broken"] else Color(0.78, 0.82, 0.86))
	_tip_desc.text = c["desc"]
	_tip_desc.visible = c["desc"] != ""
	var hint: String = c["hint"]
	if _tip_on_equip_box() and inst.get_data().get("is_weapon", false):
		hint = "[%s] %s" % [action_key_name("mode_toggle", "F"), "Take it out" if WorldState.is_scavenge_mode else "Put it away"]
	_tip_hint.text = hint
	_tip_hint.visible = hint != ""
	item_tip.reset_size()
	var sz: Vector2 = item_tip.get_combined_minimum_size()
	if _tip_on_equip_box():
		var er: Rect2 = equip_box.get_global_rect()
		item_tip.position = Vector2(clampf(er.position.x + er.size.x * 0.5 - sz.x * 0.5, 8.0, SCREEN_W - sz.x - 8.0),
			maxf(8.0, er.position.y - sz.y - 8.0))       # the in-hand box is at the screen's foot: the tip rises above it
	else:
		var r: Rect2 = slots[i].get_global_rect()
		item_tip.position = Vector2(clampf(r.position.x + r.size.x * 0.5 - sz.x * 0.5, 8.0, SCREEN_W - sz.x - 8.0),
			r.end.y + 8.0)                              # the hotbar is at the top now: the tip hangs below it
	item_tip.visible = true


func select_slot(index: int) -> void:
	var was: int = selected_slot
	if selected_slot == index:
		selected_slot = -1
	else:
		selected_slot = index
	_update_slot_highlights()
	context_menu.visible = false
	_announce_weapon_selection(was)


## Step the in-hand item through the bag: empty hands → slot 1 → … → last → empty hands (wheel / LB RB).
func cycle_item(step: int) -> void:
	var n: int = WorldState.inventory.size()
	if n == 0:
		return
	var at: int = selected_slot if selected_slot >= 0 and selected_slot < n else -1
	var nxt: int = at + step
	if nxt >= n:
		nxt = -1
	elif nxt < -1:
		nxt = n - 1
	if nxt == -1:
		if at != -1:
			select_slot(at)        # re-selecting the equipped slot puts it away
		return
	if nxt == selected_slot:
		return
	select_slot(nxt)


func _announce_weapon_selection(was: int) -> void:
	# Re-selecting the equipped slot TOGGLES it off. That used to be silent, so a stray click or
	# key-press left the player swinging nothing without knowing why. Say it every time.
	var now_inst = WorldState.get_instance_at(selected_slot) if selected_slot >= 0 and selected_slot < WorldState.inventory.size() else null
	if now_inst != null and now_inst.get_data().get("is_weapon", false):
		var n: String = now_inst.get_data().get("name", "weapon")
		show_feedback(("Equipped %s — it's broken." if now_inst.is_depleted else "Equipped %s.") % n)
		return
	if selected_slot == -1 and was >= 0 and was < WorldState.inventory.size():
		var old = WorldState.get_instance_at(was)
		if old != null and old.get_data().get("is_weapon", false):
			show_feedback("Put away %s." % old.get_data().get("name", "weapon"))

func _update_slot_highlights() -> void:
	for i in range(slots.size()):
		if i == selected_slot:
			slots[i].add_theme_stylebox_override("panel", _make_slot_style_selected())
		else:
			slots[i].add_theme_stylebox_override("panel", _make_slot_style(false))
	_update_equipped_chip()


## The in-hand BOX: the selected item's icon inside an outline that is its durability (draining as it wears,
## empty = broken). Numbers appear ONLY as a gun's rounds (owner round 27) — no "10/10 uses" text any more.
func _update_equipped_chip() -> void:
	if equip_box == null:
		return
	var inst = WorldState.get_instance_at(selected_slot) if selected_slot >= 0 and selected_slot < WorldState.inventory.size() else null
	if inst == null:
		equip_box.clear_item()
		_layout_kit_shade()
		return
	var d: Dictionary = inst.get_data()
	var max_d: int = inst.get_max_durability()
	var wears: bool = max_d > 1 and not d.get("single_use", false)
	var broken: bool = inst.is_depleted and max_d > 0
	var frac: float = -1.0
	if broken:
		frac = 0.0
	elif wears:
		frac = clampf(float(inst.current_durability) / float(max_d), 0.0, 1.0)
	var ammo := ""
	if d.get("is_weapon", false) and _is_gun_data(d) and not broken:
		ammo = "%d/%d" % [inst.mag_count, inst.get_mag_cap()]
	if d.get("is_torch", false):
		frac = WorldState.torch_fraction(inst)          # the vial is the battery: it drains as the torch burns, and is empty when the torch is dead
	equip_box.set_item(ItemData.get_texture(inst.item_id), frac, broken, ammo, d.get("is_weapon", false))
	_layout_kit_shade()


## What the player's hand can DO right now, for the touch overlay's big contextual button and the in-hand box's tap
## (owner round 36d: "if you have a weapon then it's fight; if it's an item then it's an item button").
## Returns {"label", "action"} — `action` is the input action to press ("attack" / "item_use") — or {} when there is nothing
## useful to offer. Weapons ride the attack action (HIT / SHOOT; DRAW while scavenging — the attack key draws a weapon);
## every other usable thing rides item_use, labelled for what it does. Empty hands (or a key / junk / a worn-out thing in hand):
## HIT in combat (the bare-handed swing), nothing while scavenging.
func hand_context() -> Dictionary:
	var inst = WorldState.get_instance_at(selected_slot) if selected_slot >= 0 and selected_slot < WorldState.inventory.size() else null
	if inst != null:
		var d: Dictionary = inst.get_data()
		var broken: bool = inst.is_depleted and inst.get_max_durability() > 0
		if d.get("is_weapon", false):
			if WorldState.is_scavenge_mode:
				return {"label": "DRAW", "action": "attack"}
			return {"label": "SHOOT" if _is_gun_data(d) else "HIT", "action": "attack"}
		if not broken:
			if d.get("is_torch", false):
				return {"label": "LIGHT", "action": "item_use"}
			if d.get("is_battery", false) and WorldState.torch_wanting_battery() != null:
				return {"label": "LOAD", "action": "item_use"}
			if d.get("is_health_item", false):
				return {"label": "HEAL", "action": "item_use"}
			if d.get("is_extinguisher", false):
				return {"label": "SPRAY", "action": "item_use"}
			if d.get("is_molotov", false) or d.get("is_throwable", false):
				return {"label": "THROW", "action": "item_use"}
			if d.get("is_speed_boost", false):
				return {"label": "USE", "action": "item_use"}              # (an Ice Pack: it is pressed on, not drunk)
			if d.get("can_repair", false):
				return {"label": "FIX", "action": "item_use"}
	if not WorldState.is_scavenge_mode:
		return {"label": "HIT", "action": "attack"}
	return {}


## A tap / click on the in-hand box: use what is in hand. A usable item is used (a first aid kit heals, a can is thrown, a gun
## reloads); a melee weapon is taken out, or put away; empty hands open the backpack. Same guards as the item key (Q).
func use_equipped() -> void:
	var pl = get_tree().get_first_node_in_group("player")
	if pl == null or not is_instance_valid(pl) or pl.is_dead or pl.is_dying or pl.is_cutscene or WorldState.loot_open:
		return
	var inst = WorldState.get_instance_at(selected_slot) if selected_slot >= 0 and selected_slot < WorldState.inventory.size() else null
	if inst == null:
		if pack_wheel != null and WorldState.has_backpack:
			pack_wheel.toggle()
		return
	var ctx: Dictionary = hand_context()
	if ctx.get("action", "") == "item_use" or (inst.get_data().get("is_weapon", false) and _is_gun_data(inst.get_data())):
		pl.use_item(selected_slot)
	elif ctx.get("action", "") == "attack":
		pl.request_mode_toggle()                 # a blade or a bat: out of its strap, or back into it


## The identity block (the avatar, its arc, what is in hand) sits over the bottom-left of the WORLD now, and the
## left staircase is right there: while the player (or anyone) stands under it, it fades back so nobody is
## hidden behind a HUD panel. Cosmetic; never touches input.
const IDENT_FADE_ALPHA := 0.3
func _fade_identity_over_player(delta: float) -> void:
	if portrait == null:
		return
	var block := Rect2()
	block = Rect2(portrait.position, portrait.size)
	if equip_box != null:
		block = block.merge(Rect2(equip_box.position, equip_box.size))
	var under := false
	var pl = get_tree().get_first_node_in_group("player")
	if pl != null and is_instance_valid(pl) and pl is Node2D:
		var sp: Vector2 = get_viewport().get_canvas_transform() * (pl as Node2D).global_position
		under = block.grow(20.0).has_point(sp)
	var a: float = IDENT_FADE_ALPHA if under else 1.0
	for n in [portrait, stamina_bar, equip_box]:
		if n != null and is_instance_valid(n):
			n.modulate.a = lerpf(n.modulate.a, a, clampf(delta * 8.0, 0.0, 1.0))


## The six-slot hotbar is OPT-IN and hidden by default (owner: "redundant if we have the wheel"). Everything
## that exists to serve it (drag / drop, tooltips, click to equip) only runs while it's shown. (A pack-less
## character does NOT get a pocket bar either — owner round 27: the two empty boxes at the top were noise; the
## in-hand box shows what they hold, number keys 1-2 switch.)
var hotbar_visible: bool = false
var _hotbar_w: float = HOTBAR_W


func set_hotbar_visible(on: bool) -> void:
	hotbar_visible = on
	_apply_hotbar()


func _apply_hotbar() -> void:
	hbox.visible = hotbar_visible
	for s in slots:
		s.visible = true
	_hotbar_w = HOTBAR_W
	hbox.position = Vector2((SCREEN_W - _hotbar_w) / 2.0, HOTBAR_Y)
	if not hotbar_visible:
		item_tip.visible = false
		context_menu.visible = false


## Follow WorldState.has_backpack: the pack button exists only once the character has a
## backpack.
func update_backpack_state() -> void:
	var has: bool = WorldState.has_backpack
	if pack_button != null and is_instance_valid(pack_button):
		pack_button.visible = has
		_layout_kit_shade()
	_apply_hotbar()


## The hotbar's screen rectangle (the slots showing), padded a little — empty while it is hidden.
func hotbar_rect() -> Rect2:
	if not hotbar_visible:
		return Rect2()
	return Rect2(hbox.position - Vector2(6, 6), Vector2(_hotbar_w + 12.0, SLOT_SIZE + 12.0))


## Where a dragged loot item is dropped to take it: the backpack button (or the hotbar, when shown).
func inventory_drop_rect() -> Rect2:
	if hotbar_visible:
		return hotbar_rect()
	if pack_button != null and is_instance_valid(pack_button):
		return pack_button.get_global_rect().grow(14.0)
	return Rect2()


## Is a screen point over something the player would click ON (a slot, the pack, the mode toggle, the
## portrait, an open context menu)? Clicks anywhere else belong to the world. This replaces
## the old "below y 528 is the bar" band test now that there is no bar.
func pointer_over_widget(pos: Vector2) -> bool:
	if hotbar_rect().has_point(pos):
		return true
	for w in [pack_button, portrait, context_menu, equip_box]:
		if w != null and is_instance_valid(w) and w.visible and w.get_global_rect().has_point(pos):
			return true
	# An open pack ring (+ its right-click menu) is the ring's, not the world's: without this a ring slot lying over a scavenge node
	# was swallowed by the room's click-to-search and could not be dragged (owner round 36f).
	if pack_wheel != null and is_instance_valid(pack_wheel) and pack_wheel.is_open and pack_wheel.owns_point(pos):
		return true
	if body_ring != null and is_instance_valid(body_ring) and body_ring.owns_point(pos):
		return true
	# Clickable things that live elsewhere (a resident's speech bubble with its trade buttons).
	for w in get_tree().get_nodes_in_group("hud_widget_extra"):
		if w is Control and w.is_visible_in_tree() and w.get_global_rect().has_point(pos):
			return true
	return false


## The CURRENT binding of an action as short text, straight from the InputMap (a hint must never
## name a key the player has rebound away). `fallback` is shown if the action has no event.
func action_key_name(action: String, fallback: String) -> String:
	if not InputMap.has_action(action):
		return fallback
	return SettingsManager.action_text(action)



func _make_slot_style_selected() -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.2, 0.16, 0.1, 1.0)
	style.set_border_width_all(2)
	style.border_color = AMBER
	return style

func show_context_menu(slot_index: int) -> void:
	context_slot = slot_index
	var slot_pos = slots[slot_index].global_position
	context_menu.position = Vector2(slot_pos.x, slot_pos.y + SLOT_SIZE + 6.0)
	context_menu.visible = true

func _context_use() -> void:
	context_menu.visible = false
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("use_item"):
		player.use_item(context_slot)

func _context_discard(dir_x: float = 0.0) -> void:
	context_menu.visible = false
	if context_slot >= 0 and context_slot < WorldState.inventory.size():
		var instance = WorldState.get_instance_at(context_slot)
		_drop_to_world(instance, dir_x)
		if selected_slot > context_slot:
			selected_slot -= 1
		elif selected_slot == context_slot:
			selected_slot = -1
		WorldState.remove_from_inventory(context_slot)
		_update_slot_highlights()
		refresh_inventory()
		show_feedback("Item dropped.")

## Drop the item in inventory slot `slot` at the player's feet (the pack ring's Delete; the hotbar's
## context-menu Discard — one path, so nothing is ever deleted, only put on the floor).
func discard_slot(slot: int, dir_x: float = 0.0) -> void:
	context_slot = slot
	_context_discard(dir_x)


func _context_cancel() -> void:
	context_menu.visible = false

## `bad` = a refusal (red): the pack is full, there are not enough notes. Everything else is the kit's cream on glass.
func show_feedback(text: String, bad: bool = false) -> void:
	feedback_label.text = SettingsManager.localize(text)
	var w: float = minf(DIALOGUE_FONT.get_string_size(feedback_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, BUBBLE_PX).x + 2.0, FEEDBACK_MAX_W)
	feedback_label.custom_minimum_size = Vector2(w, 0)
	feedback_label.size = Vector2(w, 0)                        # an autowrapping label measures its height at its CURRENT width: give it the new one first, or the bubble keeps the last (taller) line's height
	feedback_label.add_theme_color_override("font_color", Lamp.RED if bad else BUBBLE_TEXT)
	if feedback_tail != null:
		feedback_tail.colour(Lamp.RED if bad else BUBBLE_TEXT)
	feedback_timer = 2.4 if not TutorialManager.is_active() else 5.0       # the first floor of a first run: a slow reader gets twice as long
	feedback_pill.visible = true
	feedback_pill.reset_size()
	feedback_pill.modulate = Color(1, 1, 1, 1)
	_position_feedback()
	call_deferred("_position_feedback")        # the label's wrapped height settles a frame later


## A page that covers the screen and stops the game (the workbench, the sprinkler map) has the screen to itself: what the HUD was showing read through the dark behind its words (round 86).
func step_back_for(page: CanvasLayer) -> void:
	page.visibility_changed.connect(func(): $Control.visible = not page.visible)
	page.tree_exiting.connect(func(): $Control.visible = true)


## Take the toast down NOW. Its 2.4 s is a courtesy, not a duty: a line about something that has just been dealt with ("press [W] again to jump", once they have) must not hang over what comes next.
func hide_feedback() -> void:
	feedback_timer = 0.0
	if feedback_pill != null:
		feedback_pill.visible = false
	if feedback_tail != null:
		feedback_tail.visible = false

func _make_slot_style(locked: bool) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.153, 0.141, 0.165, 1.0) if not locked else Color(0.1, 0.095, 0.11, 1.0)
	style.set_border_width_all(2)
	style.border_color = Color(0.294, 0.275, 0.318, 1.0) if not locked else Color(0.2, 0.19, 0.22, 1.0)
	return style

func update_floor_label() -> void:
	floor_label.text = str(WorldState.current_floor)          # hidden (see _layout) — kept for the many callers

func update_portrait(health_index: int) -> void:
	if portrait == null:
		return
	_loaded_char = WorldState.current_character()
	avatar.set_health(_loaded_char, health_index)


# --- Portrait-as-button (hover glow + bounce, click opens the character profile) ----------

# Outline shader: paints a soft white rim on the transparent pixels adjacent to the
# character silhouette when `on` is 1, with a gentle shimmer so it reads "shiny/clickable".
const _PORTRAIT_OUTLINE_SHADER := """
shader_type canvas_item;
uniform float on = 0.0;
uniform float width = 0.5;          // half of one of the avatar's own big pixels
uniform float danger = 0.0;         // dying: the whole picture goes red (hud_avatar.gd)
uniform vec4 stance : source_color = vec4(0.07, 0.055, 0.08, 1.0);   // the line round the figure: green = scavenge, red = combat
uniform vec4 rim : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec2 cell = vec2(0.0);      // one face on the sheet, px: the line looks no further (the face above lent its bottom row to it)
uniform vec3 ring = vec3(0.0);      // the stamina crescent's circle (middle, radius; px of this control): the figure stands in it: cut to it all the way round, below its middle
varying vec2 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec4 col = texture(TEXTURE, UV);
	vec4 outc = col;
	if (col.a < 0.35) {
		// the line: half a big pixel wide, outside the drawing's own dark edge, and only where it is open beyond (never in a gap between hair and neck)
		vec2 px = TEXTURE_PIXEL_SIZE * width;
		vec2 one = TEXTURE_PIXEL_SIZE * cell;
		vec2 mine = floor(UV / one);
		float a = 0.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 d = vec2(float(x), float(y)) * px;
				if (floor((UV + d) / one) == mine && texture(TEXTURE, UV + d).a > 0.35 && (floor((UV - d * 6.0) / one) != mine || texture(TEXTURE, UV - d * 6.0).a < 0.35) && (floor((UV - d * 3.0) / one) != mine || texture(TEXTURE, UV - d * 3.0).a < 0.35))
					a = 1.0;
			}
		}
		if (a > 0.35) {
			float shimmer = 0.72 + 0.28 * sin(TIME * 4.0 + UV.y * 12.0);
			outc = on > 0.5 ? vec4(rim.rgb, rim.a * shimmer) : stance;
		}
	}
	float lum = dot(col.rgb, vec3(0.333));
	outc.rgb = mix(outc.rgb, clamp((lum * 0.45 + 0.27) * vec3(1.35, 0.12, 0.14), 0.0, 1.0), danger * step(0.35, col.a));
	if (ring.z > 0.0 && at.y > ring.y && distance(at, ring.xy) > ring.z)
		outc.a = 0.0;
	COLOR = outc;
}
"""


## Which stance they are in, all the time, by the line round the avatar (owner, round 76: "a green outline around the avatar when scavenge mode, and red outline when in combat"). The dead have neither.
func _update_stance_line() -> void:
	if _portrait_outline_mat == null:
		return
	var col: Color = Words.INK if avatar != null and avatar.shown_mood == "dead" else (STANCE_COL_SCAV if WorldState.is_scavenge_mode else STANCE_COL_COMBAT)
	if col != _stance_line:
		_stance_line = col
		_portrait_outline_mat.set_shader_parameter("stance", col)


func _setup_portrait_button() -> void:
	if portrait == null:
		return
	# Capture hover/click ON the portrait only (the root Control stays IGNORE, so world
	# clicks elsewhere — click-to-move — are untouched; this just makes the corner bust live).
	portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	portrait.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	portrait.tooltip_text = "Character profile"
	var sh := Shader.new()
	sh.code = _PORTRAIT_OUTLINE_SHADER
	_portrait_outline_mat = ShaderMaterial.new()
	_portrait_outline_mat.shader = sh
	_portrait_outline_mat.set_shader_parameter("cell", Vector2(Avatar.CELL))
	_portrait_outline_mat.set_shader_parameter("on", 0.0)
	portrait.material = _portrait_outline_mat
	portrait.mouse_entered.connect(func(): _set_portrait_hover(true))
	portrait.mouse_exited.connect(func(): _set_portrait_hover(false))
	portrait.gui_input.connect(_on_portrait_gui_input)


func _set_portrait_hover(hovered: bool) -> void:
	if portrait == null:
		return
	if _portrait_outline_mat != null:
		_portrait_outline_mat.set_shader_parameter("on", 1.0 if hovered else 0.0)
	# Scale from the centre so the bounce doesn't drift the anchored bust.
	portrait.pivot_offset = portrait.size * 0.5
	if _portrait_bounce != null and _portrait_bounce.is_valid():
		_portrait_bounce.kill()
		_portrait_bounce = null
	if hovered:
		# A quick pop, then a gentle continuous pulse — "clickable button" feel.
		_portrait_bounce = create_tween().set_loops()
		_portrait_bounce.tween_property(portrait, "scale", Vector2(1.05, 1.05), 0.5)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_portrait_bounce.tween_property(portrait, "scale", Vector2(1.0, 1.0), 0.5)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		portrait.scale = Vector2.ONE


func _on_portrait_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		open_character_panel()
		portrait.accept_event()   # Control method — the handler runs on the HUD (a CanvasLayer)


func _create_character_panel() -> void:
	character_panel = preload("res://scripts/character_panel.gd").new()
	add_child(character_panel)


func open_character_panel() -> void:
	if character_panel != null and not Game.between_places():
		character_panel.open()

## The stance changed (or a scene has just put the HUD right): the weapon in the corner lights or dims, and the word says it once.
var _stance_shown := -1
func update_mode_indicator() -> void:
	var now: int = 1 if WorldState.is_scavenge_mode else 0
	_update_equipped_chip()
	if stance_word == null or now == _stance_shown:
		return
	var first: bool = _stance_shown < 0
	_stance_shown = now
	if first:
		return
	stance_word.text = "Scavenge" if now == 1 else "Combat"
	stance_word.add_theme_color_override("font_color", STANCE_COL_SCAV if now == 1 else STANCE_COL_COMBAT)
	_stance_t = STANCE_WORD_TIME
	stance_word.visible = true


func refresh_inventory() -> void:
	# The two counters ride along: a New Game / load / time skip changes them without a wallet
	# or scrap event, and they used to show the previous game's values until the next pickup.
	update_wallet()
	update_scrap()
	update_backpack_state()
	WorldState.sync_overload()
	for i in range(slots.size()):
		var dur = slot_durability_bars[i]
		if i < WorldState.inventory.size():
			var instance = WorldState.inventory[i]
			var item_id = instance.item_id
			var texture = ItemData.get_texture(item_id)
			slot_icons[i].modulate = Color(1, 1, 1, 1.0)  # reset (broken items tint below)
			if texture != null:
				slot_icons[i].texture = texture
				slot_icons[i].visible = true
			else:
				slot_icons[i].visible = false

			var item_data = ItemData.get_item(item_id)

			var key_label = slot_key_labels[i]
			var item_name_l = item_data.get("name", "").to_lower()
			if item_data.get("is_key", false) and instance.target_apartment != "":
				key_label.text = WorldState.key_tag(instance.target_apartment)
				key_label.visible = true
			elif item_data.get("is_money", false) or item_data.get("is_ammo", false) \
					or (item_data.get("is_throwable", false) and instance.count > 1) \
					or (item_data.get("is_fuse", false) and instance.count > 1) \
					or (item_data.get("is_medical", false) and instance.count > 1):
				key_label.text = "x" + str(instance.count)
				key_label.visible = true
			elif instance.is_depleted and int(item_data.get("max_durability", -1)) > 0:
				# Broken durability item — repairable with a toolbox.
				key_label.text = "BROKEN"
				key_label.add_theme_color_override("font_color", Color(0.9, 0.3, 0.25, 1.0))
				key_label.visible = true
				slot_icons[i].modulate = Color(0.5, 0.4, 0.4, 1.0)
			elif item_data.get("is_weapon", false) and item_name_l.contains("gun"):
				key_label.text = ("%d/%d" % [instance.mag_count, instance.get_mag_cap()]) + (" DMG" if instance.is_damaged else "")
				key_label.add_theme_color_override("font_color", Color(0.05, 0.05, 0.05, 1.0))
				key_label.visible = true
			elif texture == null:
				# No art yet (e.g. a new item's .png not added): show the name so
				# the item is visible in the slot instead of a blank square.
				key_label.text = item_data.get("name", "?").left(9)
				key_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95, 1.0))
				key_label.visible = true
			else:
				key_label.add_theme_color_override("font_color", Color(0.05, 0.05, 0.05, 1.0))
				key_label.visible = false

			if i < slot_level_labels.size():
				slot_level_labels[i].text = instance.tier_tag()
				slot_level_labels[i].visible = instance.level > 1
			var max_dur = instance.get_max_durability()   # perks can raise it (Reinforced Handle)
			if max_dur > 0 and not item_data.get("single_use", false):
				var ratio = float(instance.current_durability) / float(max_dur)
				dur["bg"].visible = true
				dur["fill"].visible = true
				dur["fill"].size.x = (SLOT_SIZE - 4) * ratio
				if ratio > 0.5:
					dur["fill"].color = Color(0.2, 0.8, 0.2, 1.0)
				elif ratio > 0.25:
					dur["fill"].color = Color(0.9, 0.7, 0.1, 1.0)
				else:
					dur["fill"].color = Color(0.9, 0.2, 0.2, 1.0)
			else:
				dur["bg"].visible = false
				dur["fill"].visible = false
		else:
			slot_icons[i].visible = false
			dur["bg"].visible = false
			dur["fill"].visible = false
			slot_key_labels[i].visible = false
			if i < slot_level_labels.size():
				slot_level_labels[i].visible = false
	_update_slot_highlights()
	_update_slot_locks()


func _update_slot_locks() -> void:
	# Slots beyond current inventory capacity show a greyed lock; the inventory
	# upgrade lifts it (the last slot is the classic "6th slot" unlock).
	var unlocked = WorldState.get_inventory_slots()
	for i in range(slots.size()):
		slots[i].modulate = Color(1, 1, 1, 1.0) if i < unlocked else Color(0.3, 0.3, 0.3, 1.0)


func slot_is_locked(index: int) -> bool:
	return index >= WorldState.get_inventory_slots()


func show_hud() -> void:
	visible = true

func hide_hud() -> void:
	visible = false
