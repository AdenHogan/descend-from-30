extends CanvasLayer

# Merchant shop screen (docs/STORE_DESIGN.md steps 4-5). ROUND 93, in the game's OWN look (scripts/house_look.gd), the first screen to have it: the page is one slice of the corridor's wallpaper, cut straight, down
# the left; the merchant himself stands at the right, live, as near as if you were talking to him (`_face_him`: a second camera on the same world, the player left out of it). Three things to do there, as words at
# the foot of the page: buy, sell, hear his offer. One line a thing, and the whole line is what you press; what you press twice is paid for (Buy -> Sure?).
# The logic is as it was: `_on_take_upgrade` / `_on_buy_pressed` / `_on_sell_pressed` do exactly what they did (the bots and the tests call them directly).

const SCREEN := Vector2(1152, 648)
const PAD := 64.0                           # (the words start at x 64, as on the save slots)
const PAGE_W := 640                         # the slice
const PLAIN_BLACK := true                   # the page is plain black (the owner's pick, 2027-01-02); false = the wallpaper
const BIG := 112.0                          # the thing you are on, shown at twice its size under the lines
const TEXT_W := 512.0
const STAMP_BEAT := 0.55                    # seconds a chosen offer sits lit before the page moves on
const ROW_H := 52.0
const TOP := 166.0                          # where the lines begin, under two lines of what he says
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
var detail_pic: Control = null              # ...its picture, and what it would be to you
var _told: Dictionary = {}                  # {item_id, notes: [[words, colour]]}: what the foot of the page tells about
var _tell_rows := 0                         # how many lines stand above it
var rows_box: VBoxContainer = null
var buy_buttons: Array = []
var pending_confirm: int = -1
var sell_box: VBoxContainer = null
var sell_roll: ScrollContainer = null
var sell_buttons: Array = []
var pending_sell_confirm: int = -1
# His offer (step 6): three things, pick one. It leads the visit; the shop is the errand.
var upgrades_box: VBoxContainer = null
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
		var paper := HouseLook.sheet(PAGE_W, int(SCREEN.y), PLAIN_BLACK)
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

	dialogue_label = HouseLook.label("", HouseLook.TEXT, HouseLook.SAGE, TEXT_W)
	dialogue_label.position = Vector2(PAD, 88)
	sheet.add_child(dialogue_label)

	upgrades_box = _column(8)
	sheet.add_child(upgrades_box)
	rows_box = _column(0)
	sheet.add_child(rows_box)
	detail_label = HouseLook.label("", HouseLook.TEXT, HouseLook.CHALK, TEXT_W)          # what the ware you are on is
	detail_label.max_lines_visible = 3
	detail_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sheet.add_child(detail_label)
	detail_pic = Control.new()
	detail_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_pic.draw.connect(_draw_detail)
	sheet.add_child(detail_pic)
	sell_box = _column(0)
	sell_roll = ScrollContainer.new()                  # a full backpack is longer than the page
	sell_roll.position = Vector2(0, TOP)
	sell_roll.size = Vector2(PAGE_W - 20.0, FOOT - TOP - 14.0)
	sell_roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sell_roll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sell_roll.add_child(sell_box)
	sheet.add_child(sell_roll)

	var x := PAD
	tab_shop_btn = _tab_button("Buy", x, func(): _show_tab("shop", true))
	x += tab_shop_btn.size.x + 36.0
	tab_sell_btn = _tab_button("Sell", x, func(): _show_tab("sell", true))
	x += tab_sell_btn.size.x + 36.0
	tab_upg_btn = _tab_button("His offer", x, func(): _show_tab("upgrades", true))
	x += tab_upg_btn.size.x + 36.0
	_tab_button("Leave", x, close).toggle_mode = false


var _coin: TextureRect = null


func _column(gap: int) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.position = Vector2(0, TOP)
	b.size = Vector2(PAGE_W - 20.0, 0)
	b.custom_minimum_size = Vector2(PAGE_W - 20.0, 0)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_constant_override("separation", gap)
	return b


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


## What he says, or what just happened, under his name. A refusal is said in coral. What is below moves down for a long one.
func _say(s: String, bad: bool = false) -> void:
	dialogue_label.text = s
	dialogue_label.add_theme_color_override("font_color", HouseLook.CORAL if bad else HouseLook.SAGE)
	_lay()


func _lay() -> void:
	var y: float = maxf(TOP, dialogue_label.position.y + 16.0 + HouseLook.LINE * float(dialogue_label.get_line_count()))
	upgrades_box.position.y = y
	rows_box.position.y = y
	sell_roll.position.y = y
	sell_roll.size.y = FOOT - 14.0 - y
	_place_detail(_tell_rows if active_tab == "sell" else stock.size())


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
	upgrades_box.visible = tab == "upgrades"
	rows_box.visible = tab == "shop"
	detail_label.visible = tab != "upgrades"
	detail_pic.visible = tab != "upgrades"
	sell_roll.visible = tab == "sell"
	if tab == "upgrades":
		_refresh_upgrades()
		return
	if tab == "sell":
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
	_refuse_btn = null
	if WorldState.is_upgrade_offer_resolved(current_floor):
		_render_owned_upgrades()
		return
	var offer: Array = WorldState.get_upgrade_offer(current_floor)
	if offer.is_empty():
		upgrades_box.add_child(_line("Nothing left to offer"))
		_plain_row("On to the wares", func(): WorldState.resolve_upgrade_offer(current_floor, ""); _show_tab("shop"))
		return
	upgrades_box.add_child(_line("Take one. You keep it for the whole descent."))
	for id in offer:
		upgrades_box.add_child(_make_upgrade_row(id))
	# Refusal is a live choice (drawbacks make skipping sometimes right).
	_refuse_btn = _plain_row("Take none", _on_refuse)


## A line that is only said, in the page's own margins.
func _line(s: String, col: Color = HouseLook.CHALK) -> Control:
	var room := MarginContainer.new()
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.add_theme_constant_override("margin_left", int(PAD))
	room.add_child(HouseLook.label(s, HouseLook.TEXT, col, TEXT_W))
	return room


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
	var row := ShopRow.new()
	row.name = "Card_" + id
	row.kind = "perk"
	row.title = String(up.get("name", id))
	row.mark = rarity_word(up)
	row.mark_ink = rarity_ink(up)
	row.ink = rarity_ink(up)
	row.say_about(String(up.get("desc", "")))
	row.pressed.connect(func(): _on_card_chosen(id, row))
	return row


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
		if _refuse_btn != null:
			_refuse_btn.title = "Take none: sure?"
			_refuse_btn.queue_redraw()
		return
	WorldState.resolve_upgrade_offer(current_floor, "")
	_show_tab("shop")


func _render_owned_upgrades() -> void:
	upgrades_box.add_child(_line("Yours this descent"))
	if WorldState.active_upgrades.is_empty():
		upgrades_box.add_child(_line("Nothing yet.", HouseLook.SAGE))
	for id in WorldState.active_upgrades:
		var up: Dictionary = Progression.perk_info(id)
		upgrades_box.add_child(_line(String(up.get("name", id)), rarity_ink(up)))
		if WorldState.active_upgrades.size() <= 3:
			upgrades_box.add_child(_line(String(up.get("desc", "")), HouseLook.SAGE))


## A line with only a word on it, to press.
func _plain_row(s: String, cb: Callable) -> ShopRow:
	var b := ShopRow.new()
	b.title = s
	b.ink = HouseLook.SAGE
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(cb)
	upgrades_box.add_child(b)
	return b


func _ware_row(box: VBoxContainer, item_id: String, title: String, price: int, verb: String) -> ShopRow:
	var r := ShopRow.new()
	r.icon_tex = ItemData.get_texture(item_id)
	r.title = title
	r.price = str(price)
	r.text = verb
	r.custom_minimum_size = Vector2(0, ROW_H)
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


## The thing you are on stands large under the lines, with what it is beside it. A long list leaves it no room: then only the words.
func _place_detail(rows: int) -> void:
	var y: float = rows_box.position.y + float(rows) * (ROW_H + 1.0) + 14.0
	if active_tab == "sell":
		y = minf(y + HouseLook.LINE, FOOT - BIG - 24.0)          # (the line that says how many more he takes; a full pack rolls above it)
		sell_roll.size.y = y - 14.0 - sell_roll.position.y
	var notes: float = HouseLook.LINE if not _told.get("notes", []).is_empty() else 0.0
	var big := FOOT - y >= BIG + 12.0
	if big:                                                      # ...and never at the price of its words
		_size_detail(TEXT_W - BIG - 24.0)
		big = y + 10.0 + _words_tall() + notes <= FOOT
	if not big:
		_size_detail(TEXT_W)
	var lines: int = clampi(int((FOOT - y - (10.0 if big else 0.0)) / HouseLook.LINE), 1, 6)
	detail_label.max_lines_visible = lines
	detail_label.position = Vector2(PAD + (BIG + 24.0 if big else 0.0), y + (10.0 if big else 0.0))
	detail_label.size.y = HouseLook.LINE * lines + 9.0
	detail_pic.position = Vector2(PAD, y)
	detail_pic.size = Vector2(TEXT_W, BIG)
	detail_pic.set_meta("big", big)
	detail_pic.set_meta("notes_at", detail_label.position.y - y + _words_tall() + 27.0 if y + _words_tall() + notes + (10.0 if big else 0.0) <= FOOT + 2.0 else -1.0)
	detail_pic.queue_redraw()


func _size_detail(wide: float) -> void:
	detail_label.max_lines_visible = -1
	detail_label.custom_minimum_size.x = wide
	detail_label.size = Vector2(wide, 0)


func _words_tall() -> float:
	return HouseLook.LINE * float(detail_label.get_line_count())


func _draw_detail() -> void:
	if not _told.has("item_id"):
		return
	if detail_pic.get_meta("big", false):
		Lamp.thing(detail_pic, ItemData.get_texture(_told["item_id"]), Vector2(BIG, BIG) * 0.5, BIG, Color.WHITE, Color(0, 0, 0, 0), HouseLook.RIM)
	var y: float = detail_pic.get_meta("notes_at", -1.0)
	if y < 0.0:
		return
	var x: float = detail_label.position.x - PAD
	for n in _told["notes"]:
		if x + HouseLook.wide(n[0]) > TEXT_W:
			break
		HouseLook.write(detail_pic, Vector2(x, y), n[0], n[1])
		x += HouseLook.wide(n[0]) + 24.0


## What a thing would be to you: a weapon against the one in your hand, anything else by how many you carry already.
func _notes_on(item_id: String, inst = null) -> Array:
	var out: Array = []
	var plain := ItemInstance.new()                              # (the one he sells is as made)
	plain.setup(item_id)
	var card: Dictionary = ItemCompare.card(inst if inst != null else plain, ItemCompare.held_weapon())
	if not card.is_empty():
		for r in card["rows"]:
			if String(card["vs"]) == "" or inst == ItemCompare.held_weapon():
				if out.size() < 2:
					out.append(["%s %s" % [r["label"], r["text"]], HouseLook.SAGE])
			elif int(r["tone"]) != 0:
				out.append(["%s %s" % [r["label"], String(r["delta"]).get_slice(" ", 1)], HouseLook.MINT if int(r["tone"]) > 0 else HouseLook.CORAL])
		return out
	if inst != null:
		return out
	var n := 0
	for it in WorldState.inventory:
		if it != null and it.item_id == item_id:
			n += it.count
	return [["You have %d" % n, HouseLook.SAGE]] if n > 0 else []


func _tell(item_id: String, notes: Array) -> void:
	_told = {"item_id": item_id, "notes": notes}
	detail_label.text = String(ItemData.get_item(item_id).get("description", ""))
	_lay()


func _show_sale_detail(i: int) -> void:
	if i < 0 or i >= WorldState.inventory.size() or i >= sell_buttons.size() or sell_buttons[i] == null:
		return
	for k in sell_buttons.size():
		if sell_buttons[k] != null:
			sell_buttons[k].selected = k == i
	var inst = WorldState.get_instance_at(i)
	_tell(inst.item_id, _notes_on(inst.item_id, inst))


func _tell_first_sale() -> void:
	_told = {}
	detail_label.text = ""
	_tell_rows = 0
	for b in sell_buttons:
		_tell_rows += 1 if b != null else 0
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
	_tell(stock[i]["item_id"], _notes_on(stock[i]["item_id"]))


func _refresh_sell_section() -> void:
	_clear(sell_box)
	sell_buttons.clear()
	pending_sell_confirm = -1
	var remaining = WorldState.get_sales_remaining(current_floor)
	if remaining <= 0:
		sell_box.add_child(_line("He has bought all he will this visit."))
		return
	sell_box.add_child(_line("He will buy %d more." % remaining))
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
	if sell_box.get_child_count() == 1:
		sell_box.add_child(_line("You have nothing he wants.", HouseLook.SAGE))


func _on_sell_pressed(slot_index: int) -> void:
	_show_sale_detail(slot_index)
	if pending_sell_confirm != slot_index:
		if pending_sell_confirm >= 0 and pending_sell_confirm < sell_buttons.size() \
				and sell_buttons[pending_sell_confirm] != null:
			sell_buttons[pending_sell_confirm].text = "Sell"
		pending_sell_confirm = slot_index
		if slot_index < sell_buttons.size() and sell_buttons[slot_index] != null:
			sell_buttons[slot_index].text = "Sure?"
		return
	pending_sell_confirm = -1
	var why: String = WorldState.sell_blocker(slot_index)
	if why != "":
		_say(why, true)
	elif WorldState.sell_item(slot_index, current_floor):
		_say("Sold.")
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
		buy_buttons[index].queue_redraw()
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
	buy_buttons[index].refuse()
