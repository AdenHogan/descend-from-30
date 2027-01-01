extends Node

# The CORNER-CLUSTER HUD (owner round 26: "combine 1 and 4, then build it in the game").
#  * the ring geometry round-trips (every slot position maps back to its own wedge — the backpack ring uses it);
#  * the Tab quick wheel is GONE (owner round 33: "B and tab do the same job… remove tab entirely");
#  * the cluster: identity bottom-left, the in-hand box, the currencies, nothing swallowing world clicks.
# Run:  godot --headless res://tests/hud_wheel_test.tscn

const Wheel := preload("res://scripts/ring_geo.gd")

var failures: int = 0
var stub: Node2D = null


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== hud cluster test ===")
	await get_tree().process_frame
	_test_geometry()
	await _test_cluster()
	await _test_identity_and_stamina()
	_test_item_size()
	_test_no_quick_wheel()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _give(id: String) -> void:
	var inst := ItemInstance.new()
	inst.setup(id)
	WorldState.inventory.append(inst)


func _stub_player() -> Node2D:
	var gs := GDScript.new()
	gs.source_code = "extends Node2D\nvar is_dead = false\nvar is_dying = false\nvar is_cutscene = false\nvar escaping = false\nvar is_lashing = false\nvar is_listening = false\n"
	gs.reload()
	var p := Node2D.new()
	p.set_script(gs)
	p.add_to_group("player")
	add_child(p)
	return p


func _test_geometry() -> void:
	print("[wheel geometry]")
	var c := Vector2(500, 300)
	check(Wheel.index_for(Vector2(0, -100), 4) == 0, "straight up = item 0")
	check(Wheel.index_for(Vector2(100, 0), 4) == 1, "right = item 1 (clockwise)")
	check(Wheel.index_for(Vector2(0, 100), 4) == 2, "down = item 2")
	check(Wheel.index_for(Vector2(-100, 0), 4) == 3, "left = item 3")
	check(Wheel.index_for(Vector2(10, -10), 4) == -1, "inside the dead zone = nothing (cancel)")
	check(Wheel.index_for(Vector2(0, -100), 0) == -1, "an empty ring picks nothing")
	check(Wheel.index_for(Vector2(0, -100), 1) == 0 and Wheel.index_for(Vector2(0, 100), 1) == 0, "a single item owns the whole ring")
	var ok := true
	for n in range(1, 7):
		for k in range(n):
			var pos: Vector2 = Wheel.slot_position(c, k, n)
			if Wheel.index_for(pos - c, n) != k:
				ok = false
				print("    round-trip broke at n=%d k=%d" % [n, k])
	check(ok, "every slot's position maps back to its own wedge, for 1..6 items")


func _test_identity_and_stamina() -> void:
	print("[identity bottom-left + the single stamina bar]")
	WorldState.new_game()
	await get_tree().process_frame
	var pr: Rect2 = HUD.portrait.get_global_rect()
	check(pr.position.x < 40.0 and pr.end.y <= HUD.SCREEN_H and pr.position.y > HUD.SCREEN_H * 0.6,
		"the portrait sits in the bottom-left corner (%s)" % str(pr))
	check(pr.size.x >= 120.0 and pr.size.y >= 150.0 and pr.end.y >= HUD.SCREEN_H - 1.0, "…LARGE, standing on the screen's edge (%.0f x %.0f)" % [pr.size.x, pr.size.y])
	check(HUD.portrait.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and HUD.portrait.get_parent() == HUD.get_node("Control"), "…in clean big pixels, with no window or frame round it")
	check(not ("health_ring" in HUD) and not ("_portrait_clip" in HUD) and not ("name_label" in HUD) and not ("mode_label" in HUD) and not ("ident_frame" in HUD), "…no ring, no card, no name and no stance pill")
	# no bloat text (owner round 26e): the portrait shows health, the wall sign shows the floor
	check(not ("condition_label" in HUD) and not ("floor_caption" in HUD) and not ("floor_total_label" in HUD) and not ("time_label" in HUD) and not ("run_pips" in HUD),
		"no condition word, no FLOOR / 30 / time-of-day text, no run pips")
	check(not HUD.floor_label.visible, "the floor numeral never shows")
	var wi: Rect2 = Rect2(HUD.wallet_icon.global_position, HUD.wallet_icon.size)
	check(wi.position.x > HUD.SCREEN_W * 0.8 and wi.position.y < 60.0, "the cash and scrap counts sit in the top-RIGHT corner (owner 2027-01-01) (%s)" % str(wi))
	HUD._layout_currency()
	var cs: Rect2 = Rect2(HUD.currency_shade.global_position, HUD.currency_shade.size)
	check(cs.end.x <= HUD.SCREEN_W and cs.position.y >= 0.0, "…all of it on the screen (%s)" % str(cs))
	# the stamina arc lies round the head, on the avatar's own grid; what is in hand is beside it
	var sb: Rect2 = Rect2(HUD.stamina_bar.global_position, HUD.stamina_bar.size)
	check(sb.is_equal_approx(pr.grow_side(SIDE_LEFT, 2.0 * HUD.AVATAR_PX)) and HUD.stamina_bar.get_index() > HUD.portrait.get_index(), "the stamina crescent shares the avatar's grid, two of its pixels out to the left, and lies IN FRONT of the shoulder (%s)" % str(sb))
	var eb: Rect2 = Rect2(HUD.equip_box.global_position, HUD.equip_box.size)
	check(eb.get_center().x - 35.0 >= pr.end.x - 6.0 and eb.position.x < pr.end.x + 20.0 and eb.end.y <= HUD.SCREEN_H and eb.size.x > 56.0,
		"what is in hand is right beside them (%s)" % str(eb))
	check(not HUD.color_rect.visible, "the opaque bottom bar is GONE")
	check(not HUD.hotbar_visible and not HUD.hbox.visible and HUD.hotbar_rect().size == Vector2.ZERO,
		"and so is the hotbar (redundant with the wheels) — hidden by default")
	var pb: Rect2 = HUD.pack_button.get_global_rect()
	var pr_end: float = HUD.portrait.position.x + HUD.portrait.size.x
	check(pb.position.x >= pr_end and pb.position.x < pr_end + 200.0 and pb.end.y <= HUD.SCREEN_H and pb.position.y > HUD.SCREEN_H * 0.7,
		"the backpack button stands beside the avatar, not in the far corner (owner 2026-12-31) (%s)" % str(pb))
	check(HUD.inventory_drop_rect().has_point(pb.get_center()), "…and dropping a loot item on it takes it into the pack")
	# with no bar there is no "HUD band": only real widgets are HUD, the rest of the screen is the world
	check(not HUD.pointer_over_widget(Vector2(576, 620)) and not HUD.pointer_over_widget(Vector2(576, 330)) and not HUD.pointer_over_widget(Vector2(576, 40)),
		"the bottom (and top) of the screen is the WORLD, not HUD (a click there is a world click)")
	check(HUD.pointer_over_widget(pb.get_center()) and HUD.pointer_over_widget(pr.get_center()),
		"…while the pack and the portrait still are")
	# the optional hotbar still works when turned on
	HUD.set_hotbar_visible(true)
	await get_tree().process_frame
	var r0: Rect2 = HUD.slots[0].get_global_rect()
	var r5: Rect2 = HUD.slots[5].get_global_rect()
	check(HUD.hbox.visible and HUD.pointer_over_widget(r0.get_center()) and absf(r0.position.x - (HUD.SCREEN_W - r5.end.x)) < 3.0 and r5.end.y <= 100.0,
		"(opt-in) the hotbar returns centred at the top, and is then a HUD widget")
	HUD.set_hotbar_visible(false)
	# the stance: the word, for a moment, when it changes - and never otherwise
	WorldState.is_scavenge_mode = true
	HUD.update_mode_indicator()
	HUD._process(3.0)
	check(not HUD.stance_word.visible, "nothing about the stance stays on screen")
	WorldState.is_scavenge_mode = false
	HUD.update_mode_indicator()
	var wr: Rect2 = Rect2(HUD.stance_word.global_position, HUD.stance_word.size)
	check(HUD.stance_word.visible and HUD.stance_word.text == "Combat" and wr.position.x >= eb.position.x and wr.end.y <= eb.position.y + 2.0, "a switch says the word once, over what is in hand (%s)" % str(wr))
	HUD.update_mode_indicator()
	for i in range(20):
		HUD._process(0.1)
	check(not HUD.stance_word.visible, "…and it goes by itself")
	HUD.update_mode_indicator()
	check(not HUD.stance_word.visible, "…and being told the same stance again says nothing")
	WorldState.is_scavenge_mode = true
	HUD.update_mode_indicator()
	check(HUD.stance_word.visible and HUD.stance_word.text == "Scavenge", "…back to scavenge: that word")
	HUD._process(3.0)
	WorldState.is_scavenge_mode = false
	HUD.update_mode_indicator()
	# the stamina bar: one continuous bar off the same numbers
	var bar = HUD.stamina_bar
	check(bar.get_script().resource_path.ends_with("hud_stamina.gd"), "the stamina gauge is one continuous bar")
	check(bar.get_child_count() == 0, "…not a row of segments")
	HUD.update_stamina(100.0, 100.0)
	bar.shown = 1.0
	bar.tail = 1.0
	HUD.update_stamina(40.0, 100.0)
	check(is_equal_approx(bar.target, 0.4), "it reads the same stamina numbers (target %.2f)" % bar.target)
	bar._process(1.0 / 60.0)
	check(bar.shown > 0.4 and bar.tail > bar.shown, "spending: the fill hasn't snapped down — it eases (%.2f), and a tail trails behind (%.2f)" % [bar.shown, bar.tail])
	for i in range(60):
		bar._process(1.0 / 60.0)
	check(absf(bar.shown - 0.4) < 0.01, "…it drains smoothly to the true value (%.3f)" % bar.shown)
	check(absf(bar.tail - bar.shown) < 0.05, "…and the tail catches up after a beat (%.3f)" % bar.tail)
	HUD.update_stamina(90.0, 100.0)
	check(bar.is_recharging(), "recharging: the bar knows it is refilling")
	for i in range(90):
		bar._process(1.0 / 60.0)
	check(absf(bar.shown - 0.9) < 0.01 and not bar.is_recharging(), "…and it fills smoothly back up (%.3f)" % bar.shown)
	var Bar = preload("res://scripts/hud_stamina.gd")
	check(Bar.reserve_colour(0.3) != Bar.reserve_colour(1.0) and Bar.reserve_colour(0.02).r > Bar.reserve_colour(0.02).g, "the reserve is red, deepening as it runs out (tests/stamina_bar_test.gd has the rest)")
	HUD.update_stamina(3.0, 100.0)
	check(bar.in_reserve(), "a spent player is flagged: the bar is down to its reserve")
	# real time: a slowed game must not freeze it
	Engine.time_scale = 0.2
	var before: float = bar.shown
	for i in range(30):
		bar._process(1.0 / 60.0 * 0.2)
	Engine.time_scale = 1.0
	check(bar.shown < before, "it keeps flowing in the quick wheel's slow motion")
	HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())


func _test_cluster() -> void:
	print("[corner cluster]")
	WorldState.new_game()
	await get_tree().process_frame
	HUD.update_portrait(0)
	HUD.update_floor_label()
	var rows := {}
	for st in range(6):
		HUD.update_portrait(st)
		rows[HUD.portrait.texture.region.position.y] = true
	check(rows.size() == 5, "health reads from the face alone: a different one at every worse stage, dying the same as severe but blinking red (tests/avatar_test.gd)")
	HUD.update_portrait(0)
	check(HUD.portrait.mouse_filter == Control.MOUSE_FILTER_STOP, "the portrait is still the button")
	# nothing new may swallow a world click (click-to-move)
	var stoppers: Array = []
	for n in [HUD.stance_word, HUD.floor_label, HUD.wallet_label, HUD.scrap_label,
			HUD.stamina_bar, HUD.wallet_icon, HUD.scrap_icon]:
		if n.mouse_filter == Control.MOUSE_FILTER_STOP:
			stoppers.append(n.name)
	check(stoppers.is_empty(), "no cluster element swallows world clicks %s" % str(stoppers))
	# (the in-hand box is the exception on purpose — owner round 36d: a tap uses what is in hand — and it is a registered HUD widget,
	# so a tap on it never also walks)
	check(HUD.equip_box.mouse_filter == Control.MOUSE_FILTER_STOP and HUD.pointer_over_widget(HUD.equip_box.get_global_rect().get_center()),
		"the in-hand box is a tap target AND a HUD widget")
	# the currency icons follow their counters
	WorldState.wallet_unlocked = false
	WorldState.scrap_unlocked = false
	HUD.update_wallet()
	HUD.update_scrap()
	check(not HUD.wallet_icon.visible and not HUD.scrap_icon.visible, "a locked wallet / scrap shows no icon")
	WorldState.wallet_unlocked = true
	WorldState.scrap_unlocked = true
	WorldState.wallet_balance = 140
	WorldState.scrap = 35
	HUD.update_wallet()
	HUD.update_scrap()
	check(HUD.wallet_icon.visible and HUD.wallet_label.text == "140" and HUD.scrap_icon.visible and HUD.scrap_label.text == "35",
		"unlocked: icon + number")
	check(HUD.wallet_icon.texture != null and HUD.scrap_icon.texture != null, "…and both icons have art")
	check(HUD.scrap_icon.position.y > HUD.wallet_icon.position.y and is_equal_approx(HUD.scrap_icon.position.x, HUD.wallet_icon.position.x),
		"scrap sits on the row under the notes")
	WorldState.wallet_unlocked = false
	HUD.update_wallet()
	check(is_equal_approx(HUD.scrap_icon.position.y, HUD.wallet_icon.position.y), "…and takes the first row while the wallet is still locked")
	WorldState.wallet_unlocked = true
	HUD.update_wallet()
	# the in-hand line
	WorldState.inventory.clear()
	_give("002")
	HUD.refresh_inventory()
	HUD.selected_slot = -1
	HUD._update_equipped_chip()
	var eq = HUD.equip_box
	check(not eq.has_item and eq.ammo_text == "" and eq.fraction < 0.0, "nothing in hand = nothing drawn")
	HUD.select_slot(0)
	check(eq.has_item and eq.icon != null, "the selected item's ICON is in the box")
	check(eq.fraction > 0.99 and not eq.broken and eq.ammo_text == "", "a fresh hammer: full condition and NO numbers")
	var fresh: Color = eq.current_tint()
	WorldState.inventory[0].current_durability = int(WorldState.inventory[0].get_max_durability() / 2)
	HUD._update_equipped_chip()
	eq._drawn_frac = eq.fraction            # (the colour eases in real time — jump to the end for the check)
	var half: Color = eq.current_tint()
	check(absf(eq.fraction - 0.5) < 0.15, "half worn: fraction about half (%.2f)" % eq.fraction)
	check(eq.ammo_text == "", "…and still no numbers")
	check(eq.pips() == 3, "…three of its five pips lit (%d)" % eq.pips())
	check(fresh.g > fresh.r and half.r > half.b and half != fresh, "the body colour moved from green toward yellow/orange as it wore (%s → %s)" % [str(fresh), str(half)])
	WorldState.inventory[0].current_durability = 1
	HUD._update_equipped_chip()
	eq._drawn_frac = eq.fraction
	var low: Color = eq.current_tint()
	check(low.r > low.g * 2.0 and low.r < half.r, "nearly gone: a dark red (%s)" % str(low))
	check(eq.pips() == 1, "…and one pip")
	var was_mode: bool = WorldState.is_scavenge_mode
	WorldState.is_scavenge_mode = true
	HUD.update_mode_indicator()
	check(eq.put_away, "scavenging: the weapon is put away, so it is dim")
	WorldState.is_scavenge_mode = false
	HUD.update_mode_indicator()
	check(not eq.put_away, "…in the combat stance it is out, and bright")
	WorldState.is_scavenge_mode = was_mode
	HUD.update_mode_indicator()
	WorldState.inventory[0].current_durability = 0
	WorldState.inventory[0].is_depleted = true
	HUD._update_equipped_chip()
	check(eq.broken and eq.fraction == 0.0 and eq.current_tint() == eq.BROKEN and eq.pips() == 0, "worn out = broken: the dull cracked look, no pips left")
	# the colour is one continuous mapping: monotone toward red as condition falls, never jumping
	var prev: Color = eq.tint_for(1.0)
	var worst_jump := 0.0
	for i in range(99, -1, -1):
		var c: Color = eq.tint_for(float(i) / 100.0)
		worst_jump = maxf(worst_jump, absf(c.r - prev.r) + absf(c.g - prev.g) + absf(c.b - prev.b))
		prev = c
	check(worst_jump < 0.09, "the gradient is smooth (largest 1%% step %.3f)" % worst_jump)
	check(eq.tint_for(-1.0) == eq.NEUTRAL and eq.tint_for(0.5, false, false) == eq.GLASS, "no-wear = slate, nothing = dark glass")
	HUD.equip_box.clear_item()
	# a GUN carries its rounds — the only number the box ever shows
	WorldState.inventory.clear()
	_give("004")
	HUD.refresh_inventory()
	HUD.selected_slot = -1
	HUD.select_slot(0)
	check(eq.ammo_text.contains("/"), "a gun shows its rounds (%s)" % eq.ammo_text)
	WorldState.inventory.clear()
	_give("002")
	HUD.refresh_inventory()
	HUD.select_slot(0)
	WorldState.wallet_unlocked = false
	WorldState.scrap_unlocked = false
	WorldState.wallet_balance = 0
	WorldState.scrap = 0


func _test_no_quick_wheel() -> void:
	print("[the Tab quick wheel is gone — the backpack (B) is the one ring]")
	check(not InputMap.has_action("item_wheel"), "no item_wheel action")
	var listed := false
	for e in SettingsManager.REMAPPABLE:
		if e[0] == "item_wheel":
			listed = true
	check(not listed, "…not in Settings either")
	check(not ("quick_wheel" in HUD) and not ("wheel_hint" in HUD), "no quick wheel and no 'Hold [Tab]' hint on the HUD")
	check(not ResourceLoader.exists("res://scripts/quick_wheel.gd"), "the quick wheel script is gone")


func _test_item_size() -> void:
	print("[what is in hand is the backpack's size]")
	HUD.apply_identity_layout()
	var eb = HUD.equip_box
	var bag: Rect2 = Rect2(HUD.pack_button.position + PackArt.texture().get_image().get_used_rect().position * 4.0, PackArt.texture().get_image().get_used_rect().size * 4.0)
	var body := Rect2(bag.position.x, bag.end.y - 60.0, bag.size.x, 60.0)        # (the bag without its carrying loop)
	var bad: Array = []
	var seen := 0
	for id in ItemData.items:
		var tex = ItemData.get_texture(id)
		if tex == null:
			continue
		seen += 1
		eb.set_item(tex, 1.0, false, "")
		var r: Rect2 = Rect2(eb.position + eb.item_rect().position, eb.item_rect().size)
		if r.size.x > 70.0 or r.size.y > body.size.y or (r.size.x < 68.0 and r.size.y < body.size.y - 2.0) or absf(r.get_center().y - body.get_center().y) > 1.6 \
				or absf(eb.item_rect().get_center().x - eb.size.x * 0.5) > 0.6 or r.end.x > bag.position.x - 12.0:
			bad.append("%s %s" % [id, r])
	eb.clear_item()
	check(seen > 30 and bad.is_empty(), "every item (%d) is as big as the bag's body %s, level with it and clear of it: %s" % [seen, body, bad])
	check(bag.size.y < HUD.portrait.size.y * 0.5 and bag.size.x < HUD.portrait.size.x * 0.5, "...and both are well under the avatar")
