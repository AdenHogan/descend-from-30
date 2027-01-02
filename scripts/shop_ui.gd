extends CanvasLayer

# Merchant shop screen (docs/STORE_DESIGN.md steps 4-5). ROUND 93, in the game's OWN look (scripts/house_look.gd), the first screen to have it: the page is one slice of the corridor's wallpaper, cut straight, down
# the left; the merchant himself stands at the right, live, as near as if you were talking to him (`_face_him`: a second camera on the same world, the player left out of it), and what he says is over his head. Three
# things to do there, as words at the foot of the page: buy, sell, hear his offer. Everything is a big picture on its own tile with its price; the words are for the one you are on, once, under them.
# What you press twice is paid for (Buy -> Sure?), and so is what he offers.
# The logic is as it was: `_on_take_upgrade` / `_on_buy_pressed` / `_on_sell_pressed` do exactly what they did (the bots and the tests call them directly).

const SCREEN := Vector2(1152, 648)
const PAD := 64.0                           # (the words start at x 64, as on the save slots)
const PAGE_W := 640                         # the slice
const GROUND := "brick"                      # the corridor's wallpaper in his own colour (HouseLook.GROUNDS)
const TEXT_W := 512.0
const STAMP_BEAT := 0.55                    # seconds a chosen offer sits lit before the page moves on
const TOP := 90.0                           # where the tiles begin...
const TILES_END := 392.0                    # ...and end at the latest
const FOOT := 590.0
const HIS_X := 896.0                        # the middle of what the page leaves of the screen
const NEAR := 6.0                           # how close the second camera stands

# The band of a ware sets its name's colour.
const BAND_COLORS = {
	"common": HouseLook.CHALK,
	"quality": HouseLook.SKY,
	"legendary": HouseLook.TANGERINE,
}

var current_floor: int = 0
var stock: Array = []
var money_label: Label = null
var dialogue_label: Label = null
var detail_label: Label = null
var detail: HouseDetail = null
var _told: Dictionary:
	get: return detail.told
var rows_box: GridContainer = null
var rows_roll: HouseTiles = null
var buy_buttons: Array = []
var pending_confirm: int = -1
var sell_box: GridContainer = null
var sell_roll: HouseTiles = null
var sell_buttons: Array = []
var pending_sell_confirm: int = -1
# His offer (step 6): three things, pick one. It leads the visit; the shop is the errand.
var upgrades_box: GridContainer = null
var upgrades_roll: HouseTiles = null
var _offered: String = ""                    # the perk pressed once
var tab_shop_btn: ShopRow = null
var tab_sell_btn: ShopRow = null
var tab_upg_btn: ShopRow = null
var active_tab: String = "shop"             # "shop" (buy) / "sell" / "upgrades"
var refuse_armed: bool = false

var sheet: Control = null
var backdrop: TextureRect = null
var near_view: SubViewport = null           # him, close to
var near_pic: TextureRect = null
var _refuse_btn: ShopRow = null
var _over: int = -1                         # the ware the page is telling about
var _stamping: String = ""                  # the perk id just chosen (clicks are ignored until the beat ends)
var _health_at_open := 0


func _ready() -> void:
	visible = false
	_build_ui()
	HUD.step_back_for(self)


func _build_ui() -> void:
	backdrop = Lamp.backdrop()
	add_child(backdrop)
	near_pic = TextureRect.new()
	near_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	near_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	near_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	near_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(near_pic)

	sheet = Control.new()
	sheet.name = "Panel"
	sheet.size = SCREEN
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sheet)
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sheet.draw.connect(func():
		var paper := HouseLook.sheet(PAGE_W, int(SCREEN.y), GROUND)
		sheet.draw_texture_rect(paper, Rect2(Vector2.ZERO, paper.get_size() * 4.0), false))

	var title := HouseLook.label("Merchant", HouseLook.HEAD)
	title.position = Vector2(PAD, 14)
	sheet.add_child(title)
	money_label = HouseLook.label("", HouseLook.WORD)
	money_label.position = Vector2(PAD + TEXT_W - 100.0, 24)
	money_label.size = Vector2(100, 60)
	money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sheet.add_child(money_label)
	_coin = Lamp.coin("033", 0.0, money_label)                     # the same note as the count on the HUD
	sheet.add_child(_coin)

	dialogue_label = HouseLook.label("", HouseLook.TEXT, HouseLook.CHALK, 456.0)           # over his head, as on anybody else
	dialogue_label.position = Vector2(HIS_X - 228.0, 24)
	dialogue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogue_label.add_theme_color_override("font_outline_color", Words.INK)
	dialogue_label.add_theme_constant_override("outline_size", 8)
	sheet.add_child(dialogue_label)

	upgrades_roll = HouseTiles.new()
	rows_roll = HouseTiles.new()
	sell_roll = HouseTiles.new()
	for r in [upgrades_roll, rows_roll, sell_roll]:
		sheet.add_child(r)
	upgrades_box = upgrades_roll.box
	rows_box = rows_roll.box
	sell_box = sell_roll.box
	detail = HouseDetail.new(sheet, PAD, TEXT_W)          # the one you are on, in words
	detail_label = detail.words
	_refuse_btn = _tab_button("Take none", PAD, _on_refuse)
	_refuse_btn.toggle_mode = false
	_refuse_btn.position.y = FOOT - 56.0

	var x := PAD
	tab_shop_btn = _tab_button("Buy", x, func(): _show_tab("shop", true))
	x += HouseLook.wide("Buy") + 36.0
	tab_sell_btn = _tab_button("Sell", x, func(): _show_tab("sell", true))
	x += HouseLook.wide("Sell") + 36.0
	tab_upg_btn = _tab_button("His offer", x, func(): _show_tab("upgrades", true))
	x += HouseLook.wide("His offer") + 36.0
	_tab_button("Leave", x, close).toggle_mode = false


var _coin: TextureRect = null


func _tab_button(word: String, x: float, cb: Callable) -> ShopRow:
	var b := ShopRow.new()
	b.kind = "tab"
	b.text = word
	b.toggle_mode = true
	b.position = Vector2(x, FOOT)
	b.custom_minimum_size = Vector2(HouseLook.wide(word), 44)
	b.size = b.custom_minimum_size
	b.pressed.connect(cb)
	sheet.add_child(b)
	return b


## Back (Esc, B on a pad) puts the page away, as on every other page.
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## Nothing stops while you shop: if something gets to you, the page is gone and you can see it.
func _process(_delta: float) -> void:
	if not visible:
		return
	if WorldState.player_health > _health_at_open:
		close()
		return
	_health_at_open = WorldState.player_health
	_stand_near()


# ---- HIM, CLOSE TO ------------------------------------------------------------------------------------
const PLAYER_LAYER := 1 << 19              # a visibility layer of their own while the page is up, so the near camera can leave them out

func _him() -> Node2D:
	if get_parent() is Node2D:
		return get_parent()
	for m in get_tree().get_nodes_in_group("merchant"):
		if m.is_visible_in_tree():
			return m
	return null


func _face_him(on: bool) -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player != null:
		player.visibility_layer = PLAYER_LAYER if on else 1
	if near_view != null:
		near_view.queue_free()
		near_view = null
	near_pic.texture = null
	if not on or _him() == null:
		return
	near_view = SubViewport.new()
	var k: float = clampf(get_viewport().get_screen_transform().get_scale().x, 1.0, 3.0)        # as sharp as the rest of the screen
	near_view.size = Vector2i(SCREEN * k)
	near_view.world_2d = _him().get_world_2d()
	near_view.canvas_cull_mask = 0xFFFFFFFF & ~PLAYER_LAYER
	near_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	near_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera2D.new()
	cam.name = "Near"
	cam.zoom = Vector2(NEAR, NEAR) * k
	near_view.add_child(cam)
	add_child(near_view)
	near_pic.texture = near_view.get_texture()
	_stand_near()


func _stand_near() -> void:
	if near_view != null and _him() != null:
		(near_view.get_node("Near") as Camera2D).global_position = _him().global_position - Vector2((HIS_X - SCREEN.x * 0.5) / NEAR, 2.0)


func _exit_tree() -> void:
	if visible:
		_face_him(false)


func open(floor_num: int, greeting: String) -> void:
	current_floor = floor_num
	stock = WorldState.get_merchant_stock(floor_num)
	var said := "\"" + greeting + "\""
	# Something left for this character by one who got out (the handoff) — hinted up front, handed
	# over once this visit's upgrade is settled.
	if WorldState.handoff_pending() and not WorldState.is_upgrade_offer_resolved(floor_num):
		said += "\nSomething was left for you by the lobby door. It is yours once you have chosen."
	pending_confirm = -1
	refuse_armed = false
	_stamping = ""
	_health_at_open = WorldState.player_health
	_refresh()
	# The upgrade offer leads the visit until it is settled, then the shop.
	_show_tab("upgrades" if not WorldState.is_upgrade_offer_resolved(floor_num) else "shop", false)
	if dialogue_label.text == "":                     # (a gift he has just handed over is said instead)
		_say(said)
	visible = true
	_face_him(true)
	_arrive()


## What he says, or what just happened, over his head. A refusal is said in coral.
func _say(s: String, bad: bool = false) -> void:
	dialogue_label.text = s
	dialogue_label.add_theme_color_override("font_color", HouseLook.CORAL if bad else HouseLook.CHALK)


func _lay() -> void:
	var roll: HouseTiles = upgrades_roll if active_tab == "upgrades" else sell_roll if active_tab == "sell" else rows_roll
	detail.place(roll.lay(TOP, TILES_END, 216.0) + 8.0, FOOT)


## The page slides in from the wall's side. A touch of sound; nothing that waits on the player.
func _arrive() -> void:
	Ledger.play("sheet", -7.0)
	sheet.position.x = -90.0
	sheet.modulate.a = 0.0
	backdrop.modulate.a = 0.0
	near_pic.modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(sheet, "position:x", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for c in [sheet, backdrop, near_pic]:
		t.tween_property(c, "modulate:a", 1.0, 0.18)


func _show_tab(tab: String, user: bool = false) -> void:
	tab_shop_btn.button_pressed = tab == "shop"
	tab_sell_btn.button_pressed = tab == "sell"
	tab_upg_btn.button_pressed = tab == "upgrades"
	if user and tab == active_tab:
		return
	if user:
		Ledger.play("page", -9.0)
	active_tab = tab
	refuse_armed = false
	upgrades_roll.visible = tab == "upgrades"
	rows_roll.visible = tab == "shop"
	sell_roll.visible = tab == "sell"
	_refuse_btn.visible = false
	detail.clear()
	if tab == "upgrades":
		_refresh_upgrades()
		return
	if tab == "sell":
		if user:
			_say(_sales_left())
		_tell_first_sale()
	else:
		_tell_first_ware()
	if WorldState.is_upgrade_offer_resolved(current_floor):
		_give_handoff_gift()                  # the gift follows the upgrade pick


# THE GIFT (owner): after the visit's upgrade, the shopkeeper hands over what an escaped character
# left behind — free. What doesn't fit stays with him for a later visit (never lost).
func _give_handoff_gift() -> Dictionary:
	if not WorldState.handoff_pending():
		return {"given": [], "kept": []}
	var res: Dictionary = WorldState.collect_handoff_gifts()
	var lines: Array = []
	if not res["given"].is_empty():
		lines.append("Left by the lobby door by someone who got out: %s. Free." % ", ".join(res["given"]))
		HUD.refresh_inventory()
		HUD.show_feedback("Gift: " + ", ".join(res["given"]))
	if not res["kept"].is_empty():
		lines.append("Your pockets are full. The %s waits here until you have room." % ", ".join(res["kept"]))
	_refresh()
	_say("\n".join(lines))
	return res


func close() -> void:
	if visible:
		Ledger.play("page", -12.0)
	if visible:
		_face_him(false)
	visible = false
	pending_confirm = -1
	_stamping = ""
	dialogue_label.text = ""


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _refresh_upgrades() -> void:
	_clear(upgrades_box)
	_offered = ""
	_refuse_btn.visible = false
	detail.clear()
	if WorldState.is_upgrade_offer_resolved(current_floor):
		_render_owned_upgrades()
		return
	var offer: Array = WorldState.get_upgrade_offer(current_floor)
	# Refusal is a live choice (drawbacks make skipping sometimes right).
	_refuse_btn.visible = true
	_refuse_btn.text = "Take none" if not offer.is_empty() else "On to the wares"
	_refuse_btn.size.x = HouseLook.wide(_refuse_btn.text)
	refuse_armed = offer.is_empty()
	for id in offer:
		upgrades_box.add_child(_make_upgrade_row(id))
	if offer.is_empty():
		detail.tell("Nothing left to offer", "")
		_lay()
	else:
		_show_perk(upgrades_box.get_child(0), offer[0])


## Nothing to show: said where the pictures would be.
func _line(s: String, col: Color = HouseLook.SAGE) -> Label:
	return HouseLook.label(s, HouseLook.TEXT, col, TEXT_W)


## The word printed on a card: how rare the perk is, or that it costs you something. (Rarity is the merchant's own weight `w` — docs/PERKS.md.)
static func rarity_word(up: Dictionary) -> String:
	if up.get("drawback", false):
		return "Trade-off"
	if up.get("kind", "") == "boon":
		return "A good turn"
	var w := int(up.get("w", 3))
	if w >= 4:
		return "Common"
	if w == 3:
		return "Uncommon"
	return "Rare"


## Its colour: a trade-off is the coral of what you cannot have, a good turn the mint of what you can, the rest go from sage to sky to tangerine.
static func rarity_ink(up: Dictionary) -> Color:
	if up.get("drawback", false):
		return HouseLook.CORAL
	if up.get("kind", "") == "boon":
		return HouseLook.MINT
	var w := int(up.get("w", 3))
	if w >= 4:
		return HouseLook.SAGE
	if w == 3:
		return HouseLook.SKY
	return HouseLook.TANGERINE


func _make_upgrade_row(id: String) -> ShopRow:
	var up: Dictionary = Progression.perk_info(id)
	var row := HouseTiles.tile(UpgradePictures.picture(id), String(up.get("name", id)), GROUND)
	row.name = "Card_" + id
	row.price_ink = HouseLook.CHALK
	row.bad = up.get("drawback", false)
	row.pressed.connect(func(): _on_offer_pressed(id, row))
	row.mouse_entered.connect(_show_perk.bind(row, id))
	row.focus_entered.connect(_show_perk.bind(row, id))
	return row


## The perk you are on, in words: its name, how rare it is (or that it has been pressed once), what it does.
func _show_perk(row: ShopRow, id: String) -> void:
	if _stamping != "":
		return
	var up: Dictionary = Progression.perk_info(id)
	for r in upgrades_box.get_children():
		r.selected = r == row
	detail.tell(String(up.get("name", id)), String(up.get("desc", "")), [] if _refuse_btn.visible else [[rarity_word(up), rarity_ink(up)]], rarity_word(up) if _refuse_btn.visible else "", rarity_ink(up))
	_lay()


## The first press asks (a finger has no hover: it has to be able to look before it takes), the second takes it.
func _on_offer_pressed(id: String, row: ShopRow) -> void:
	if _offered == id:
		_on_card_chosen(id, row)
		return
	_offered = id
	for r in upgrades_box.get_children():
		r.text = "Sure?" if r == row else ""
		r.queue_redraw()
	_show_perk(row, id)


## The click: the line stays lit and says Chosen, the others are set aside, then the page moves on. The choice itself is `_on_take_upgrade` (unchanged); this is only its flourish.
func _on_card_chosen(id: String, card: Control) -> void:
	if _stamping != "":
		return
	_stamping = id
	if card is ShopRow:
		(card as ShopRow).held = true
	Ledger.play("pen", -9.0)
	for sib in card.get_parent().get_children():
		if sib != card and sib is Control:
			var t := create_tween().set_parallel(true)
			t.tween_property(sib, "modulate:a", 0.28, 0.3).set_delay(0.12)
	await get_tree().create_timer(STAMP_BEAT).timeout
	if visible and _stamping == id:
		_stamping = ""
		_on_take_upgrade(id)


func _on_take_upgrade(id: String) -> void:
	WorldState.resolve_upgrade_offer(current_floor, id)
	var player = get_tree().get_first_node_in_group("player")
	if player != null:
		HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
	HUD.refresh_inventory()
	HUD.show_feedback("Upgrade: " + String(Progression.perk_info(id).get("name", id)))
	_say("%s. It is yours now." % String(Progression.perk_info(id).get("name", id)))
	_show_tab("shop")
	Ledger.play("pen", -9.0)                       # the choice is written down


func _on_refuse() -> void:
	if not refuse_armed:
		refuse_armed = true
		_refuse_btn.text = "Take none: sure?"
		_refuse_btn.size.x = HouseLook.wide(_refuse_btn.text)
		_refuse_btn.queue_redraw()
		return
	WorldState.resolve_upgrade_offer(current_floor, "")
	_show_tab("shop")


## What you took from him before, to look at.
func _render_owned_upgrades() -> void:
	for id in WorldState.active_upgrades:
		var up: Dictionary = Progression.perk_info(id)
		var row := HouseTiles.tile(UpgradePictures.picture(id), "", GROUND)
		row.bad = up.get("drawback", false)
		row.mouse_entered.connect(_show_perk.bind(row, id))
		row.focus_entered.connect(_show_perk.bind(row, id))
		row.pressed.connect(_show_perk.bind(row, id))
		upgrades_box.add_child(row)
	if upgrades_box.get_child_count() == 0:
		upgrades_box.add_child(_line("You have taken nothing from him yet."))
		_lay()
	else:
		_show_perk(upgrades_box.get_child(0), WorldState.active_upgrades[0])


func _ware_row(box: GridContainer, item_id: String, title: String, price: int, verb: String) -> ShopRow:
	var r := HouseTiles.tile(ItemData.get_texture(item_id), str(price), GROUND)
	r.title = title
	r.text = verb
	box.add_child(r)
	return r


func _refresh() -> void:
	_clear(rows_box)
	_over = -1
	buy_buttons.clear()
	for i in range(stock.size()):
		var entry = stock[i]
		var row := _ware_row(rows_box, entry["item_id"], ware_title(entry), int(entry["price"]), "Buy")
		row.ink = BAND_COLORS.get(entry["band"], HouseLook.CHALK)
		row.mouse_entered.connect(_show_ware_detail.bind(i))
		row.focus_entered.connect(_show_ware_detail.bind(i))
		if bool(entry["sold"]):
			row.text = "Sold"
			row.disabled = true
		else:
			row.pressed.connect(_on_buy_pressed.bind(i))
		buy_buttons.append(row)
	_refresh_sell_section()
	_update_money_label()
	_tell_first_sale() if active_tab == "sell" else _tell_first_ware()


func _tell_first_ware() -> void:
	_lay()
	for i in range(stock.size()):                       # (a finger has no hover: the first one left is explained until another is pressed)
		if not stock[i]["sold"]:
			_show_ware_detail(i)
			return
	if not stock.is_empty():
		_show_ware_detail(0)


## What a thing would be to you: a weapon against the one in your hand, anything else by how many you carry already.
func _notes_on(item_id: String, inst = null) -> Array:
	var notes: Array = HouseDetail.weapon_notes(item_id, inst)
	if inst != null and WeaponUpgrades.can_upgrade(item_id):
		notes.push_front([WeaponUpgrades.tier_name(inst.level), HouseLook.CHALK])
	if not notes.is_empty() or inst != null:
		return notes
	var n := 0
	for it in WorldState.inventory:
		if it != null and it.item_id == item_id:
			n += it.count
	return [["You have %d" % n, HouseLook.SAGE]] if n > 0 else []


## The tile you are on, in words; what a press would do stands at the right.
func _tell(row: ShopRow, item_id: String, notes: Array) -> void:
	var dear: bool = row.dear and not row.disabled
	detail.tell(row.title.get_slice("  ", 0), String(ItemData.get_item(item_id).get("description", "")), notes, "Too dear" if dear else row.text, HouseLook.CORAL if dear else HouseLook.SAGE if row.disabled else HouseLook.SALMON)
	detail.head.add_theme_color_override("font_color", row.ink)
	_lay()


func _show_sale_detail(i: int) -> void:
	if i < 0 or i >= WorldState.inventory.size() or i >= sell_buttons.size() or sell_buttons[i] == null:
		return
	for k in sell_buttons.size():
		if sell_buttons[k] != null:
			sell_buttons[k].selected = k == i
	var inst = WorldState.get_instance_at(i)
	_tell(sell_buttons[i], inst.item_id, _notes_on(inst.item_id, inst))


func _tell_first_sale() -> void:
	detail.clear()
	_lay()
	for i in sell_buttons.size():
		if sell_buttons[i] != null:
			_show_sale_detail(i)
			return


## A ware's title: its name and - for a weapon - its level (the merchant sells plain ones: Lv1). He sells no bundles any more (no bullets).
func ware_title(entry: Dictionary) -> String:
	var id: String = String(entry.get("item_id", ""))
	var t: String = String(ItemData.get_item(id).get("name", "???"))
	if WeaponUpgrades.can_upgrade(id):
		t += "  %s" % WeaponUpgrades.tier_name(1)
	return t


## A carried item's title in the SELL column: its name, its stack, and a weapon's level (Lv1 .. Legendary +++).
func sell_title(inst) -> String:
	var t: String = inst.get_display_name()
	if WeaponUpgrades.can_upgrade(inst.item_id):
		t += "  %s" % WeaponUpgrades.tier_name(inst.level)
	elif inst.count > 1:
		t += " x%d" % inst.count
	return t


## What ware `i` is, under the lines; its line is the lit one.
func _show_ware_detail(i: int) -> void:
	if detail_label == null or i < 0 or i >= stock.size():
		return
	_over = i
	for k in buy_buttons.size():
		buy_buttons[k].selected = k == i
	_tell(buy_buttons[i], stock[i]["item_id"], _notes_on(stock[i]["item_id"]))


func _refresh_sell_section() -> void:
	_clear(sell_box)
	sell_buttons.clear()
	pending_sell_confirm = -1
	var remaining = WorldState.get_sales_remaining(current_floor)
	if remaining <= 0:
		sell_box.add_child(_line(_sales_left()))
		return
	for i in range(WorldState.inventory.size()):
		var instance = WorldState.get_instance_at(i)
		var price: int = WorldState.sell_price_of(instance)
		if price <= 0:
			sell_buttons.append(null)
			continue
		var row := _ware_row(sell_box, instance.item_id, sell_title(instance), price, "Sell")
		row.pressed.connect(_on_sell_pressed.bind(i))
		row.mouse_entered.connect(_show_sale_detail.bind(i))
		row.focus_entered.connect(_show_sale_detail.bind(i))
		sell_buttons.append(row)
	if sell_box.get_child_count() == 0:
		sell_box.add_child(_line("You have nothing he wants.", HouseLook.SAGE))


func _sales_left() -> String:
	var n: int = WorldState.get_sales_remaining(current_floor)
	return "He will buy %d more." % n if n > 0 else "He has bought all he will this visit."


func _on_sell_pressed(slot_index: int) -> void:
	if pending_sell_confirm != slot_index:
		if pending_sell_confirm >= 0 and pending_sell_confirm < sell_buttons.size() \
				and sell_buttons[pending_sell_confirm] != null:
			sell_buttons[pending_sell_confirm].text = "Sell"
		pending_sell_confirm = slot_index
		if slot_index < sell_buttons.size() and sell_buttons[slot_index] != null:
			sell_buttons[slot_index].text = "Sure?"
		_show_sale_detail(slot_index)
		return
	pending_sell_confirm = -1
	var why: String = WorldState.sell_blocker(slot_index)
	if why != "":
		_say(why, true)
	elif WorldState.sell_item(slot_index, current_floor):
		_say("Sold. " + _sales_left())
		Ledger.play("notes", -9.0)
	_refresh_sell_section()
	_tell_first_sale()
	_update_money_label()


func _update_money_label() -> void:
	var have: int = WorldState.get_money_total()
	money_label.text = str(have)
	_coin.position.x = roundf(PAD + TEXT_W - HouseLook.wide(money_label.text, HouseLook.WORD) - 62.0)
	for i in buy_buttons.size():
		buy_buttons[i].dear = int(stock[i]["price"]) > have
		buy_buttons[i].queue_redraw()


func _on_buy_pressed(index: int) -> void:
	# Two-click confirm: first press arms the purchase, second commits it. What cannot be paid for is refused at the first.
	_show_ware_detail(index)
	var entry = stock[index]
	var price = int(entry["price"])
	if WorldState.get_money_total() < price:
		_refuse_sale(index, "Not enough notes.")
		return
	if pending_confirm != index:
		if pending_confirm >= 0 and pending_confirm < buy_buttons.size() and \
				not buy_buttons[pending_confirm].disabled:
			buy_buttons[pending_confirm].text = "Buy"
		pending_confirm = index
		buy_buttons[index].text = "Sure?"
		_show_ware_detail(index)
		return

	pending_confirm = -1
	if not WorldState.add_to_inventory(entry["item_id"]):
		_refuse_sale(index, "Inventory full.")
		return

	WorldState.spend_money(price)
	WorldState.mark_shop_item_sold(current_floor, index)
	HUD.refresh_inventory()
	Ledger.play("notes", -8.0)
	_refresh()
	_say(ware_title(entry).split("  ")[0] + " bought.")


func _refuse_sale(index: int, why: String) -> void:
	pending_confirm = -1
	_say(why, true)
	buy_buttons[index].text = "Buy"
	_show_ware_detail(index)
	buy_buttons[index].refuse()
