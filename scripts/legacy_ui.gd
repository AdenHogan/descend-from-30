extends ChoicePanel

# LEGACY — the profile's permanent tier (docs/PROGRESSION.md, "Descent Valour"). Two tabs:
#   DESCENT OFFER — at the end of a three-run session, up to Progression.OFFER_COUNT perks the player
#                   acquired that session (drawn at random, no weighting). Buy ONE with Valour to keep
#                   forever, or keep the Valour for later. Opened automatically by game_over.gd.
#   COLLECTION    — the perks kept forever (max Progression.PERMANENT_CAP); trade one out for a
#                   partial refund. Opened from the profile screen's LEGACY button.
# State: WorldState.valour / permanent_perks / valour_offer / last_valour (the profile file).

const W := 1072.0                # the whole screen, as the save slots it is opened from
const H := 620.0
const INNER := W - 48.0
const TAB_OFFER := "offer"
const TAB_COLLECTION := "collection"

var tab := TAB_OFFER
var _valour: Label = null
var _tab_offer: Button = null
var _tab_coll: Button = null
var _body: Control = null
var _msg: Label = null
var _pending_buy := ""          # offer perk waiting for a trade-out pick (collection full)
var _confirm_trade := ""        # collection perk whose Trade out was pressed once (confirm)


func _ready() -> void:
	build_card("Legacy", W, H)
	_valour = label("", GOLD)
	_valour.position = Vector2(W - 380, 20)
	_valour.size = Vector2(290, 36)
	_valour.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	card.add_child(_valour)
	_tab_offer = _tab_button("Descent offer", Vector2(24, 82), 230)
	_tab_offer.pressed.connect(func(): show_tab(TAB_OFFER))
	_tab_coll = _tab_button("Collection", Vector2(264, 82), 260)
	_tab_coll.pressed.connect(func(): show_tab(TAB_COLLECTION))
	_body = Control.new()
	_body.position = Vector2(24, 136)
	_body.size = Vector2(INNER, H - 136 - 46)
	card.add_child(_body)
	_msg = label("", GOLD)
	_msg.position = Vector2(24, H - 42)
	_msg.size = Vector2(INNER, 36)
	_msg.clip_text = true
	card.add_child(_msg)


func _tab_button(text: String, pos: Vector2, w: float) -> Button:
	var b := word(text, card, pos, w)
	b.toggle_mode = true
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.draw.connect(func():                            # the page you are on is underlined
		if b.button_pressed:
			b.draw_rect(Rect2(0, 38, MenuLook.FONT.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, MenuLook.TEXT).x, 3), GOLD))
	return b


func open(which: String = "") -> void:
	_msg.text = ""
	_pending_buy = ""
	_confirm_trade = ""
	if which == "":
		which = TAB_OFFER if not WorldState.valour_offer.is_empty() else TAB_COLLECTION
	show_tab(which)
	show_panel()


func show_tab(which: String) -> void:
	tab = which
	_msg.text = ""
	refresh()


func refresh() -> void:
	_valour.text = "Valour  %d" % WorldState.valour
	_tab_offer.button_pressed = tab == TAB_OFFER
	_tab_coll.button_pressed = tab == TAB_COLLECTION
	_tab_coll.text = "Collection  %d/%d" % [WorldState.permanent_perks.size(), Progression.PERMANENT_CAP]
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	if tab == TAB_OFFER:
		_build_offer()
	else:
		_build_collection()


# --- the end-of-session offer --------------------------------------------------------------
func _build_offer() -> void:
	var offer: Array = WorldState.valour_offer
	var total: int = int(WorldState.last_valour.get("total", 0))
	var head := label("", INK, MenuLook.TEXT, INNER)
	_body.add_child(head)
	if offer.is_empty():
		head.text = "Nothing on offer.\n\nAfter three runs you are offered perks your characters found on the way. Keep one forever, for Valour."
		head.add_theme_color_override("font_color", DIM)
		return
	head.text = "You earned %d Valour. Keep ONE perk forever." % total
	var full: bool = WorldState.permanent_perks.size() >= Progression.PERMANENT_CAP
	var cw := (INNER - 40.0) / 3.0
	for i in offer.size():
		var id: String = offer[i]
		var d: Dictionary = Progression.perk_info(id)
		var cost: int = int(d.get("cost", 0))
		var short := maxi(0, cost - WorldState.valour)
		var c := LampCard.new()
		c.name = "Card_" + id
		c.position = Vector2(i * (cw + 20.0), 48)
		c.margin = 16
		c.clickable = short == 0 or full
		c.tag_word = ""
		c.held = id == _pending_buy
		_body.add_child(c)
		c.size = Vector2(cw, 220 if full else 290)
		c.content.add_child(label(String(d.get("name", id)), INK, MenuLook.TEXT, cw - 32.0))
		var ds := label(String(d.get("desc", "")), DIM, MenuLook.TEXT, cw - 32.0)
		ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.content.add_child(ds)
		c.content.add_child(label("%d Valour" % cost if short == 0 else "%d Valour, %d short" % [cost, short], GOLD if short == 0 else BAD))
		c.chosen.connect(buy.bind(id))
	if _pending_buy != "":
		_build_trade_picker()
		return
	word("Keep my Valour", _body, Vector2(0, 284 if full else 356), 260).pressed.connect(decline)


# Collection full: pick which kept perk to trade out for the new one.
func _build_trade_picker() -> void:
	var hint := label("You can only keep %d. Trade one for %s:" % [Progression.PERMANENT_CAP,
		Progression.perk_info(_pending_buy).get("name", _pending_buy)], BAD)
	hint.position = Vector2(0, 274)
	_body.add_child(hint)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(0, 308)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", -8)
	_body.add_child(grid)
	for id in WorldState.permanent_perks:
		var b := word("%s  +%d" % [Progression.perk_info(id).get("name", id), Progression.trade_refund(id)], grid, Vector2.ZERO, (INNER - 12.0) / 3.0)
		b.clip_text = true
		b.pressed.connect(buy.bind(_pending_buy, id))


func buy(perk_id: String, trade_out_id: String = "") -> String:
	if trade_out_id == "" and WorldState.permanent_perks.size() >= Progression.PERMANENT_CAP:
		_pending_buy = "" if _pending_buy == perk_id else perk_id      # click again to cancel
		_msg.text = ""
		refresh()
		return "full"
	var err: String = WorldState.buy_permanent(perk_id, trade_out_id)
	_pending_buy = ""
	_msg.text = err if err != "" else "%s is yours for good." % Progression.perk_info(perk_id).get("name", perk_id)
	if err == "":
		tab = TAB_COLLECTION
	refresh()
	return err


func decline() -> void:
	WorldState.decline_valour_offer()
	_msg.text = "Valour kept for another descent."
	tab = TAB_COLLECTION
	refresh()


# --- the collection --------------------------------------------------------------------
func _build_collection() -> void:
	if WorldState.permanent_perks.is_empty():
		_body.add_child(label("Nothing kept yet.\n\nFinish three runs, then spend Valour on a perk you found. It stays with every new game in this slot.", DIM, MenuLook.TEXT, INNER))
		return
	var grid := GridContainer.new()                   # name | trade out: two columns of them, what the one you are on does at the foot
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 0)
	_body.add_child(grid)
	var half := (INNER - 12.0)
	for id in WorldState.permanent_perks:
		var d: Dictionary = Progression.perk_info(id)
		var n := label(String(d.get("name", id)), INK)
		n.custom_minimum_size = Vector2(half - 250.0, 42)
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		n.clip_text = true
		n.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(n)
		var b := word(("Sure?  +%d" if _confirm_trade == id else "Trade  +%d") % Progression.trade_refund(id), grid, Vector2.ZERO, 250)
		b.pressed.connect(trade_out.bind(id))
		var say := func(): if _confirm_trade != id: _msg.text = String(d.get("desc", ""))
		n.mouse_entered.connect(say)
		b.focus_entered.connect(say)
		if _confirm_trade == id:
			(func(): if is_instance_valid(b) and b.is_inside_tree(): b.grab_focus()).call_deferred()          # (the page may have been built again by then)
	if _confirm_trade == "" and _msg.text == "":
		_msg.text = String(Progression.perk_info(WorldState.permanent_perks[0]).get("desc", ""))


# Two presses: the first arms it, the second trades it out (refunds part of its cost).
func trade_out(perk_id: String) -> int:
	if _confirm_trade != perk_id:
		_confirm_trade = perk_id
		_msg.text = "Trade %s? New games lose it." % Progression.perk_info(perk_id).get("name", perk_id)
		refresh()
		return 0
	_confirm_trade = ""
	var refund: int = WorldState.trade_out_permanent(perk_id)
	_msg.text = "Traded for %d Valour." % refund
	refresh()
	return refund
