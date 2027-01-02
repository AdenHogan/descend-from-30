extends CanvasLayer

# THE WORKBENCH (docs/SCRAP_UPGRADES.md) — opened at a maintenance room's bench. Pauses the game
# (like the journal / shop). Three things to do, the words at the foot of the page:
#   UPGRADE — the next level: what it NEEDS (scrap, any spare stripped for parts, each against what you HAVE) and what it gives.
#             Lv2 is the plain first step (nothing to choose); from Lv3 a weapon picks one of two upgrades (specials, stats like Weight and Reach, or its tree's pair).
#             Past Legendary (Lv5) it's the HEIRLOOM forge: scrap put in by instalments (it rides the weapon) and a door-crossing requirement.
#             A legendary weapon can be renamed here (a line to write on, under the list). An upgrade never mends the weapon.
#   REPAIR  — one use of a Toolbox mends a worn, broken or damaged weapon in full (round 87): every one that needs it. Scrap does not.
#   SALVAGE — break carried items down for scrap (values in Salvage, action WorldState.salvage_item).
# All rules/costs/perks/prices live in WeaponUpgrades; the actions are WorldState.upgrade_weapon / repair_weapon / forge_heirloom / rename_weapon. Built in code (no .tscn).
# ROUND 93, in the merchant's look (scripts/house_look.gd): the page is a slice of the corridor's green wallpaper down the left, the bench itself stands close at the right. One line a thing, and the
# whole line is what you press; what spends scrap or is gone for good is pressed twice (Upgrade -> Sure?). A press that cannot be done says why in coral, and the line shivers.

const SCREEN := Vector2(1152, 648)
const PAD := 64.0
const PAGE_W := 640
const TEXT_W := 512.0
const ROW_H := 52.0
const SAID_Y := 80.0                    # what the page says, or what was just done, under the title
const FOOT := 590.0
const GROUND := "green"
const FORGE_STEP := 25                 # "Put in 25" at the heirloom forge
const ART := preload("res://assets/rooms/maintenance.png")
const ART_AT := Vector2(41, 30)        # the corner of the room's picture that shows the whole bench...
const ART_BY := 5.0                    # ...this close
var selected_slot: int = -1
var chosen_perk: String = ""
var _armed := ""                       # the line pressed once: a perk's id, or "step" for a level with nothing to choose
var _prev_paused := false

var _card: Control = null              # the page
var _bench_pic: Control = null
var _scrap_label: Label = null
var _coin: TextureRect = null
var _upgrade_page: Control = null
var _repair_page: Control = null
var _salvage_page: Control = null
var _list: VBoxContainer = null
var _list_roll: ScrollContainer = null
var _next_caption: Label = null
var _perk_box: VBoxContainer = null
var _forge_box: VBoxContainer = null
var _needs: HouseNeeds = null
var _stats: Control = null             # what the weapon does now, in numbers
var _stat_notes: Array = []
var _msg: Label = null
var tab := "upgrade"                 # "upgrade" | "repair" | "salvage"
var _salvage_grid: VBoxContainer = null
var _repair_grid: VBoxContainer = null
var _repair_hint: Label = null
var _rolls: Dictionary = {}            # tab -> the scroll its lines are in
var _detail: HouseDetail = null        # Repair / Salvage: the thing you are on
var _name_row: Control = null          # a legendary weapon's name field (+ Rename)
var _name_edit: LineEdit = null
var _tab_up: ShopRow = null
var _tab_repair: ShopRow = null
var _tab_salv: ShopRow = null
var _confirm_salvage: Object = null  # the item whose Break down was pressed once (confirm)
var _msg_kind := "hint"              # "hint" (the tab's own guidance) | "err" | "ok"


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_panel")      # Game._input closes a visible modal on ESC before the pause menu
	_bench_pic = Control.new()
	_bench_pic.size = SCREEN
	_bench_pic.mouse_filter = Control.MOUSE_FILTER_STOP
	_bench_pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bench_pic.draw.connect(func():
		var room := Vector2(SCREEN.x - PAGE_W + 8.0, SCREEN.y)
		_bench_pic.draw_texture_rect_region(ART, Rect2(Vector2(PAGE_W - 8.0, 0), room), Rect2(ART_AT - Vector2(8.0 / ART_BY, 0), room / ART_BY)))
	add_child(_bench_pic)
	_card = Control.new()
	_card.name = "Card"
	_card.size = SCREEN
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_card.draw.connect(func():
		var paper := HouseLook.sheet(PAGE_W, int(SCREEN.y), GROUND)
		_card.draw_texture_rect(paper, Rect2(Vector2.ZERO, paper.get_size() * 4.0), false))
	add_child(_card)

	var title := HouseLook.label("Workbench", HouseLook.HEAD)
	title.position = Vector2(PAD, 14)
	_card.add_child(title)
	_scrap_label = HouseLook.label("", HouseLook.WORD)
	_scrap_label.position = Vector2(PAD + TEXT_W - 100.0, 24)
	_scrap_label.size = Vector2(100, 40)
	_scrap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_scrap_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card.add_child(_scrap_label)
	_coin = Lamp.coin("037", 0.0, _scrap_label)                      # the same bag as the count on the HUD
	_card.add_child(_coin)
	_msg = HouseLook.label("", HouseLook.TEXT, HouseLook.SAGE, TEXT_W)
	_msg.position = Vector2(PAD, SAID_Y)
	_msg.max_lines_visible = 2
	_msg.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_card.add_child(_msg)

	_upgrade_page = _page()
	_repair_page = _page()
	_salvage_page = _page()
	_build_upgrade_page()
	_build_name_row()
	_repair_hint = HouseLook.label("", HouseLook.TEXT, HouseLook.CHALK, TEXT_W)
	_repair_hint.position.x = PAD
	_repair_page.add_child(_repair_hint)
	_repair_grid = _lines(_repair_page, "repair")
	_salvage_grid = _lines(_salvage_page, "salvage")
	_detail = HouseDetail.new(_card, PAD, TEXT_W)

	var x := PAD
	_tab_up = _tab_button("Upgrade", x, func(): show_tab("upgrade"))
	x += HouseLook.wide("Upgrade") + 36.0
	_tab_repair = _tab_button("Repair", x, func(): show_tab("repair"))
	x += HouseLook.wide("Repair") + 36.0
	_tab_salv = _tab_button("Salvage", x, func(): show_tab("salvage"))
	x += HouseLook.wide("Salvage") + 36.0
	_tab_button("Leave", x, close).toggle_mode = false
	visible = false
	HUD.step_back_for(self)


func _page() -> Control:
	var c := Control.new()
	c.size = SCREEN
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(c)
	return c


func _tab_button(word: String, x: float, cb: Callable) -> ShopRow:
	var b := ShopRow.new()
	b.kind = "tab"
	b.text = word
	b.toggle_mode = true
	b.position = Vector2(x, FOOT)
	b.custom_minimum_size = Vector2(HouseLook.wide(word), 44)
	b.size = b.custom_minimum_size
	b.pressed.connect(cb)
	_card.add_child(b)
	return b


## A column of lines that rolls when it is longer than its room.
func _lines(page: Control, which: String) -> VBoxContainer:
	var roll := ScrollContainer.new()
	roll.size = Vector2(PAGE_W - 20.0, 100)
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	roll.follow_focus = true
	page.add_child(roll)
	_rolls[which] = roll
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(PAGE_W - 20.0, 0)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_theme_constant_override("separation", 0)
	roll.add_child(box)
	return box


func _build_upgrade_page() -> void:
	_list = _lines(_upgrade_page, "upgrade")
	_list_roll = _rolls["upgrade"]
	_next_caption = HouseLook.label("", HouseLook.TEXT)
	_next_caption.position.x = PAD
	_upgrade_page.add_child(_next_caption)
	_perk_box = VBoxContainer.new()
	_forge_box = VBoxContainer.new()
	for box in [_perk_box, _forge_box]:
		box.size = Vector2(PAGE_W - 20.0, 0)
		box.custom_minimum_size = Vector2(PAGE_W - 20.0, 0)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 0)
		_upgrade_page.add_child(box)
	_needs = HouseNeeds.new()
	_needs.position.x = PAD
	_needs.size = Vector2(TEXT_W, 0)
	_upgrade_page.add_child(_needs)
	_stats = Control.new()
	_stats.position.x = PAD
	_stats.size = Vector2(TEXT_W, HouseLook.LINE)
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.draw.connect(func(): HouseDetail.write_notes(_stats, Vector2(0, 21), _stat_notes, TEXT_W))
	_upgrade_page.add_child(_stats)


## The legendary weapon's name: a line to write on, under the list (Upgrade, only while a legendary weapon is the one).
func _build_name_row() -> void:
	_name_row = HBoxContainer.new()
	_name_row.position.x = PAD
	_name_row.size = Vector2(TEXT_W, 40)
	_name_row.add_theme_constant_override("separation", 16)
	_name_row.visible = false
	_upgrade_page.add_child(_name_row)
	_name_edit = LineEdit.new()
	_name_edit.max_length = WeaponUpgrades.TITLE_MAX_LEN
	_name_edit.custom_minimum_size = Vector2(0, 38)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.add_theme_font_override("font", HouseLook.FONT)
	_name_edit.add_theme_font_size_override("font_size", HouseLook.TEXT)
	_name_edit.add_theme_color_override("font_color", HouseLook.TANGERINE)
	_name_edit.add_theme_color_override("caret_color", HouseLook.CHALK)
	var line := StyleBoxFlat.new()
	line.bg_color = Color(0, 0, 0, 0)
	line.border_color = HouseLook.SAGE
	line.border_width_bottom = 4
	_name_edit.add_theme_stylebox_override("normal", line)
	var lit := line.duplicate() as StyleBoxFlat
	lit.border_color = HouseLook.SALMON
	_name_edit.add_theme_stylebox_override("focus", lit)
	_name_edit.text_submitted.connect(func(t): rename(t))
	_name_row.add_child(_name_edit)
	var nb := ShopRow.new()
	nb.kind = "tab"
	nb.text = "Rename"
	nb.custom_minimum_size = Vector2(HouseLook.wide("Rename"), 38)
	nb.pressed.connect(func(): rename(_name_edit.text))
	_name_row.add_child(nb)


func show_tab(which: String) -> void:
	tab = which
	_confirm_salvage = null
	_armed = ""
	_clear_msg()
	refresh()


func open() -> void:
	_prev_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	_arrive()
	selected_slot = -1
	chosen_perk = ""
	_armed = ""
	tab = "upgrade"
	_confirm_salvage = null
	var slots := upgradable_slots()
	if not slots.is_empty():
		selected_slot = slots[0]
	_clear_msg()
	refresh()


## The page slides in from the wall's side, as the merchant's does.
func _arrive() -> void:
	Ledger.play("sheet", -7.0)
	_card.position.x = -90.0
	_card.modulate.a = 0.0
	_bench_pic.modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(_card, "position:x", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(_card, "modulate:a", 1.0, 0.18)
	t.tween_property(_bench_pic, "modulate:a", 1.0, 0.18)


func close() -> void:
	if not visible:
		return
	Ledger.play("page", -12.0)
	visible = false
	get_tree().paused = _prev_paused


# Inventory slots holding a weapon the bench can rework, in slot order.
func upgradable_slots() -> Array:
	var out := []
	for i in WorldState.inventory.size():
		if WeaponUpgrades.can_upgrade(WorldState.inventory[i].item_id):
			out.append(i)
	return out


func select_weapon(slot: int) -> void:
	selected_slot = slot
	chosen_perk = ""
	_armed = ""
	_clear_msg()
	refresh()


func choose_perk(perk_id: String) -> void:
	chosen_perk = perk_id
	_clear_msg()
	refresh()


func _selected():
	return WorldState.get_instance_at(selected_slot) if selected_slot >= 0 else null


## A press on what the next level gives (`pid`, "" for a level with nothing to choose): the first asks, the second does it. What cannot be done is refused at the first, and says why.
func press_perk(pid: String) -> void:
	var id: String = pid if pid != "" else "step"
	var can: bool = WeaponUpgrades.check(_selected(), WorldState.inventory, WorldState.scrap)["ok"]
	if can and _armed != id:
		_armed = id
		choose_perk(pid)
		return
	_armed = ""
	chosen_perk = pid
	if confirm() != "":
		chosen_perk = ""
		for c in _perk_box.get_children():
			if c is ShopRow and String(c.get_meta("perk", "")) == pid:
				c.text = "Upgrade"
				c.held = false
				c.refuse()


# Apply the next level. Returns "" on success, else why not (also shown at the foot of the panel).
func confirm() -> String:
	if selected_slot < 0:
		return _say("Pick a weapon first.")
	var inst = _selected()
	if inst == null:
		return _say("Pick a weapon first.")
	var choices: Array = WeaponUpgrades.next_choices(inst)
	if not choices.is_empty() and chosen_perk == "":
		return _say("Pick one of the two upgrades.")
	var was_titled: bool = inst.title != ""
	var err: String = WorldState.upgrade_weapon(selected_slot, chosen_perk)
	if err != "":
		return _say(err)
	# The feed copy may have sat BEFORE the target, shifting its slot — find it again.
	selected_slot = WorldState.inventory.find(inst)
	var perk_name: String = String(WeaponUpgrades.perk(chosen_perk).get("name", "")) if chosen_perk != "" else ""
	chosen_perk = ""
	_play_clank()
	refresh()
	if not was_titled and inst.title != "":
		_say_ok("LEGENDARY. It has earned a name: \"%s\"." % inst.title)
	else:
		var perk_part := (" — " + perk_name) if perk_name != "" and inst.level != WeaponUpgrades.REINFORCE_LEVEL else ""
		if inst.level == WeaponUpgrades.REINFORCE_LEVEL:
			perk_part = " — Reinforced"
		_say_ok("Upgraded to %s%s." % [_tier_word(inst, true), perk_part])
	return ""


# HEIRLOOM: put up to `amount` scrap into the selected legendary weapon's next tier.
func forge(amount: int) -> String:
	var inst = _selected()
	if inst == null:
		return _say("Pick a weapon first.")
	var before: int = inst.level
	var paid_before: int = inst.forge_paid
	var err: String = WorldState.forge_heirloom(selected_slot, amount)
	if err != "":
		return _say(err)
	_play_clank()
	refresh()
	if inst.level > before:
		_say_ok("Upgraded to %s." % _tier_word(inst, true))
	else:
		_say_ok("Put in %d scrap. It stays in the weapon." % (inst.forge_paid - paid_before))
	return ""


# --- REPAIR ----------------------------------------------------------------------------
## Mend the item in inventory slot `slot` with one use of a Toolbox. "" on success, else why not (also shown at the foot, in red).
func repair(slot: int) -> String:
	var inst = WorldState.get_instance_at(slot)
	if inst == null:
		return _say("Nothing there.")
	var disp_name: String = inst.get_display_name()
	var err: String = WorldState.repair_weapon(slot)
	if err != "":
		return _say(err)
	_play_clank()
	refresh()
	return _say_ok("%s is as good as new." % disp_name)


func rename(text: String) -> String:
	var err: String = WorldState.rename_weapon(selected_slot, text)
	if err != "":
		return _say(err)
	refresh()
	return _say_ok("It answers to \"%s\" now." % _selected().title)


# --- what the page says under its title: the tab's own guidance, until something is said --------------------------
func _clear_msg() -> void:
	_put("hint", _hint_for_tab(), HouseLook.SAGE)


func _put(kind: String, t: String, col: Color) -> void:
	_msg_kind = kind
	_msg.text = t
	_msg.add_theme_color_override("font_color", col)
	_lay()


## A refusal or an error: shown in coral, returned to the caller (which reports non-empty = failed).
func _say(t: String) -> String:
	_put("err", t, HouseLook.CORAL)
	return t


## A success line: shown in mint, but the action still reports "" (success) to its caller.
func _say_ok(t: String) -> String:
	_put("ok", t, HouseLook.MINT)
	return ""


func _hint_for_tab() -> String:
	if tab == "repair":
		return "One use mends one weapon in full."
	if tab == "salvage":
		return "Worn things give less."
	var inst = _selected()
	if inst == null:
		return "Bring a gun, a blade, a bat or a hammer." if upgradable_slots().is_empty() else "Pick a weapon."
	return _perks_line(inst)


func refresh() -> void:
	_scrap_label.text = str(WorldState.scrap)
	_coin.position.x = roundf(PAD + TEXT_W - HouseLook.wide(_scrap_label.text, HouseLook.WORD) - 62.0)
	_tab_up.button_pressed = tab == "upgrade"
	_tab_repair.button_pressed = tab == "repair"
	_tab_salv.button_pressed = tab == "salvage"
	_upgrade_page.visible = tab == "upgrade"
	_repair_page.visible = tab == "repair"
	_salvage_page.visible = tab == "salvage"
	_detail.show(tab != "upgrade")
	if _msg_kind == "hint":
		_msg.text = _hint_for_tab()
	if tab == "salvage":
		_refresh_salvage()
	elif tab == "repair":
		_refresh_repair()
	else:
		_refresh_list()
		_refresh_upgrade()
	_lay()


## Everything under what the page says, top to bottom. What the next level gives keeps its room; a long list of weapons rolls in what is left.
func _lay() -> void:
	if _detail == null:
		return
	var y: float = SAID_Y + HouseLook.LINE * float(maxi(1, _msg.get_visible_line_count())) + 12.0
	if tab != "upgrade":
		var roll: ScrollContainer = _rolls[tab]
		if tab == "repair":
			_repair_hint.position.y = y
			y += HouseLook.LINE + 6.0
		var grid: VBoxContainer = _repair_grid if tab == "repair" else _salvage_grid
		var tall: float = ROW_H * float(grid.get_child_count())
		roll.position.y = y
		roll.size.y = minf(tall, FOOT - HouseDetail.BIG - 40.0 - y)
		_detail.place(roll.position.y + roll.size.y + 14.0, FOOT)
		return
	var under := 0.0
	for c in _perk_box.get_children() + _forge_box.get_children():
		under += c.custom_minimum_size.y
	under += _needs.tall() + (HouseLook.LINE + 8.0 if _next_caption.text != "" else 0.0) + (48.0 if _name_row.visible else 0.0)
	_list_roll.position.y = y
	_list_roll.size.y = clampf(ROW_H * float(_list.get_child_count()), 0.0, maxf(ROW_H * 1.5, FOOT - 24.0 - y - under))
	y += _list_roll.size.y + 8.0
	if _name_row.visible:
		_name_row.position.y = y
		y += 48.0
	_next_caption.position.y = y
	if _next_caption.text != "":
		y += HouseLook.LINE + 8.0
	_perk_box.position.y = y
	_forge_box.position.y = y
	for c in _perk_box.get_children() + _forge_box.get_children():
		y += c.custom_minimum_size.y
	_needs.position.y = y + 4.0
	y += _needs.tall() + 12.0
	_stats.position.y = y
	_stats.visible = y + HouseLook.LINE <= FOOT


func _refresh_list() -> void:
	_clear(_list)
	for i in upgradable_slots():
		var inst = WorldState.inventory[i]
		var b := ShopRow.new()
		b.kind = "pick"
		b.title = inst.get_display_name()
		b.mark = _tier_word(inst, true)
		b.icon_tex = ItemData.get_texture(inst.item_id)
		b.selected = i == selected_slot
		if inst.level >= WeaponUpgrades.LEGENDARY_LEVEL:
			b.ink = HouseLook.TANGERINE
		b.custom_minimum_size = Vector2(0, ROW_H)
		b.pressed.connect(select_weapon.bind(i))
		_list.add_child(b)


## "LV 3" / "LEGENDARY" / "LEGENDARY +" — `mixed` gives "Lv 3" for a sentence.
func _tier_word(inst, mixed: bool) -> String:
	if inst.level < WeaponUpgrades.LEGENDARY_LEVEL:
		return "Lv %d" % inst.level
	var w: String = WeaponUpgrades.tier_name(inst.level)
	return w


func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _refresh_upgrade() -> void:
	_clear(_perk_box)
	_clear(_forge_box)
	_needs.set_rows([])
	_next_caption.text = ""
	_name_row.visible = false
	_stat_notes = []
	_stats.queue_redraw()
	var inst = _selected()
	if inst == null or not WeaponUpgrades.can_upgrade(inst.item_id):
		return
	for r in ItemCompare.card(inst, null).get("rows", []):
		if String(r["label"]) != "Stamina":
			_stat_notes.append(["%s %s" % [r["label"], String(r["text"]).replace(" /s", "")], HouseLook.SAGE])
	if inst.level >= WeaponUpgrades.LEGENDARY_LEVEL:
		_name_row.visible = true
		if not _name_edit.has_focus():
			_name_edit.text = inst.title
	if inst.level >= WeaponUpgrades.MAX_LEVEL:
		_next_caption.text = "Fully upgraded."
		return
	var chk: Dictionary = WeaponUpgrades.check(inst, WorldState.inventory, WorldState.scrap)
	if chk["heirloom"] and not chk["ok"]:
		_refresh_forge(inst)
		return
	var to: int = inst.level + 1
	var choices: Array = WeaponUpgrades.next_choices(inst)
	_next_caption.text = ("Next: Lv %d." % to if to < WeaponUpgrades.LEGENDARY_LEVEL else "Next: %s." % WeaponUpgrades.tier_name(to)) + ("" if choices.is_empty() else " Pick one.")
	for pid in choices:
		_perk_box.add_child(_perk_row(inst, pid))
	if choices.is_empty():
		if WeaponUpgrades.is_plain_step(to):
			var rd: Dictionary = WeaponUpgrades.perk(WeaponUpgrades.auto_perk(inst.item_id, to))
			_perk_box.add_child(_offer_row("", String(rd.get("name", "Reinforced")), String(rd.get("desc", ""))))
		else:
			_perk_box.add_child(_offer_row("", "Tougher", "+15% durability. It has every other upgrade already."))
	# What it needs, against what you have.
	var rows: Array = []
	var scrap_need: int = int(chk["scrap"])
	rows.append({"label": "Scrap", "need": str(scrap_need), "have": "you have %d" % WorldState.scrap, "ok": WorldState.scrap >= scrap_need})
	if int(chk["feed_level"]) > 0:
		var fi: int = int(chk["feed_index"])
		rows.append({"label": "Spare", "need": WeaponUpgrades.feed_short(inst, int(chk["feed_level"])),
			"have": ("your " + WorldState.inventory[fi].get_display_name()) if fi >= 0 else "none in your pack", "ok": fi >= 0})
	_needs.set_rows(rows)


## What the weapon already has, by name only — "Heavy Head · Door Breaker" (the numbers are on the lines when it matters).
func _perks_line(inst) -> String:
	var names: PackedStringArray = []
	for p in inst.perks:
		names.append(String(WeaponUpgrades.perk(p).get("name", p)))
	var line: String = " · ".join(names) if not names.is_empty() else "No upgrades yet."
	if inst.forged_by != "":
		var parts: PackedStringArray = inst.forged_by.split(":")
		line += "   (forged by %s%s)" % [WorldState.character_display_name(parts[0]), (", crossed the door %d×" % inst.crossings) if inst.crossings > 0 else ""]
	return line


func _perk_row(inst, pid: String) -> ShopRow:
	var d: Dictionary = WeaponUpgrades.perk(pid)
	var row := _offer_row(pid, String(d.get("name", pid)), WeaponUpgrades.describe(inst, pid))
	if WeaponUpgrades.is_mod(pid):
		row.mark = "Special"
		row.mark_ink = HouseLook.TANGERINE
	elif WeaponUpgrades.is_stat(pid):
		row.mark = "Rank %d of %d" % [WeaponUpgrades.rank_of(inst, pid) + 1, WeaponUpgrades.cap_at(inst.level + 1, pid)]
	return row


## What a level gives, as one of his offers is written (`ShopRow` "perk"). `pid` "" = nothing to choose.
func _offer_row(pid: String, name_text: String, desc: String) -> ShopRow:
	var row := ShopRow.new()
	row.kind = "perk"
	row.name = "Card_" + (pid if pid != "" else "step")
	row.set_meta("perk", pid)
	row.title = name_text
	row.say_about(desc)
	var armed: bool = _armed == (pid if pid != "" else "step")
	row.text = "Sure?" if armed else "Upgrade"
	row.selected = armed or (pid != "" and pid == chosen_perk)
	row.pressed.connect(press_perk.bind(pid))
	return row


# The heirloom forge: instalments + the crossing requirement.
func _refresh_forge(inst) -> void:
	var to: int = inst.level + 1
	var need: Dictionary = WeaponUpgrades.HEIRLOOM[to]
	var total: int = int(need["scrap"])
	_next_caption.text = "The forge: %s." % WeaponUpgrades.tier_name(to)
	var owed: int = total - inst.forge_paid
	_needs.set_rows([
		{"label": "Scrap", "need": "%d" % total, "have": "%d in so far" % mini(inst.forge_paid, total), "ok": owed <= 0},
		{"label": "Door", "need": "out the lobby door %d×" % int(need["crossings"]), "have": "done %d×" % inst.crossings, "ok": inst.crossings >= int(need["crossings"])},
	])
	if owed > 0:
		_forge_box.add_child(_forge_row("Put in %d" % mini(FORGE_STEP, owed), "Scrap put in stays in the weapon, whoever carries it next.", FORGE_STEP))
		if mini(WorldState.scrap, owed) > FORGE_STEP:
			_forge_box.add_child(_forge_row("Put in all you can", "%d scrap." % mini(WorldState.scrap, owed), owed))
	# The tier completes the moment it's paid AND crossed (forge_heirloom) — no separate line.


func _forge_row(title: String, about: String, amount: int) -> ShopRow:
	var row := ShopRow.new()
	row.kind = "perk"
	row.title = title
	row.say_about(about)
	row.pressed.connect(func(): if forge(amount) != "": row.refuse())
	return row


## A line of the Repair / Salvage pages: the thing, its picture, a word at the right, and what a press does.
func _thing_row(grid: VBoxContainer, inst, word: String, verb: String, ink: Color) -> ShopRow:
	var row := ShopRow.new()
	row.icon_tex = ItemData.get_texture(inst.item_id)
	row.title = inst.get_display_name()
	if inst.count > 1:
		row.title += " x%d" % inst.count
	if inst.level >= WeaponUpgrades.LEGENDARY_LEVEL:
		row.ink = HouseLook.TANGERINE
	row.price = word
	row.price_ink = ink
	row.text = verb
	row.custom_minimum_size = Vector2(0, ROW_H)
	row.mouse_entered.connect(_show_thing.bind(row, inst))
	row.focus_entered.connect(_show_thing.bind(row, inst))
	grid.add_child(row)
	return row


## The line you are on is the lit one, and the foot of the page tells about it.
func _show_thing(row: ShopRow, inst) -> void:
	for r in row.get_parent().get_children():
		if r is ShopRow:
			r.selected = r == row
	var notes: Array = []
	if inst.level > 1:
		notes.append([_tier_word(inst, true), HouseLook.CHALK])
	if _condition(inst) != "":
		notes.append([_condition(inst).capitalize() if not _condition(inst).contains("/") else _condition(inst), HouseLook.CORAL if inst.is_depleted else HouseLook.SAGE])
	_detail.tell(inst.item_id, notes)
	_lay()


func _say_none(grid: VBoxContainer, t: String) -> void:
	var l := HouseLook.label(t, HouseLook.TEXT, HouseLook.SAGE)
	var room := MarginContainer.new()
	room.add_theme_constant_override("margin_left", int(PAD))
	room.custom_minimum_size = Vector2(0, ROW_H)
	room.add_child(l)
	grid.add_child(room)


func _refresh_repair() -> void:
	var was: Variant = _clear_things(_repair_grid)
	var uses: int = WorldState.toolbox_uses()
	_repair_hint.text = "You need a Toolbox. You have none." if uses <= 0 else "Toolbox: %d repair%s left." % [uses, "" if uses == 1 else "s"]
	var on: ShopRow = null
	for i in WorldState.inventory.size():
		var inst = WorldState.inventory[i]
		if not WeaponUpgrades.needs_mending(inst):
			continue
		var word := "Broken" if inst.is_depleted else ("%d/%d" % [inst.current_durability, inst.get_max_durability()] if inst.current_durability < inst.get_max_durability() else "Damaged")
		var row := _thing_row(_repair_grid, inst, word, "Repair", HouseLook.CORAL if inst.is_depleted else HouseLook.SAGE)
		row.looks_off = uses <= 0                           # pressing says what is missing
		row.pressed.connect(func(): if repair(i) != "": row.refuse())
		row.set_meta("inst", inst)
		if on == null or inst == was:
			on = row
	_repair_hint.add_theme_color_override("font_color", HouseLook.CORAL if uses <= 0 and on != null else HouseLook.CHALK)
	if on == null:
		_say_none(_repair_grid, "Nothing you carry needs mending.")
	else:
		_show_thing(on, on.get_meta("inst"))


# --- SALVAGE ---------------------------------------------------------------------------
func _refresh_salvage() -> void:
	var was: Variant = _clear_things(_salvage_grid)
	var on: ShopRow = null
	for i in WorldState.inventory.size():
		var inst = WorldState.inventory[i]
		if not Salvage.can_salvage(inst):
			continue
		var row := _thing_row(_salvage_grid, inst, "+%d" % Salvage.value_of(inst), "Sure?" if _confirm_salvage == inst else "Scrap it", HouseLook.MINT)
		row.pressed.connect(func(): salvage(i))
		row.set_meta("inst", inst)
		if on == null or inst == was:
			on = row
	if on == null:
		_say_none(_salvage_grid, "Nothing you carry is worth breaking down.")
	else:
		_show_thing(on, on.get_meta("inst"))


## Empties a page of things and says which one was lit.
func _clear_things(grid: VBoxContainer) -> Variant:
	var was: Variant = null
	for r in grid.get_children():
		if r is ShopRow and r.selected:
			was = r.get_meta("inst", null)
	_clear(grid)
	_detail.clear()
	return was


func _condition(inst) -> String:
	if inst.get_data().get("is_junk", false):
		return "junk"
	if inst.is_depleted:
		return "broken"
	var max_d: int = inst.get_max_durability()
	var t := ""
	if max_d > 0 and not inst.get_data().get("single_use", false):
		t = "Durability %d/%d" % [inst.current_durability, max_d]
	if inst.is_damaged:
		t += ("  " if t != "" else "") + "damaged"
	return t


# Break the item in `slot` down. Anything but junk takes two presses (arm, then confirm).
# Returns the scrap gained (0 = armed / nothing).
func salvage(slot: int) -> int:
	var inst = WorldState.get_instance_at(slot)
	if inst == null or not Salvage.can_salvage(inst):
		return 0
	var blocked: String = WorldState.salvage_blocker(slot)
	if blocked != "":
		_confirm_salvage = null
		_say(blocked)
		refresh()
		return 0
	if Salvage.needs_confirm(inst) and _confirm_salvage != inst:
		_confirm_salvage = inst
		_clear_msg()
		_say("Press again. It is gone for good.")
		refresh()
		return 0
	_confirm_salvage = null
	var disp_name: String = inst.get_display_name()
	var got: int = WorldState.salvage_item(slot)
	if got > 0:
		_play_clank()
		_say_ok("%s broken down: +%d scrap." % [disp_name, got])
	refresh()
	return got


func _play_clank() -> void:
	Ledger.play("pen", -10.0)                           # what was done is written down; the clank is the bench itself
	var p := AudioStreamPlayer.new()
	p.stream = preload("res://assets/audio/doors/metalLatch.ogg")
	p.volume_db = -6.0
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
