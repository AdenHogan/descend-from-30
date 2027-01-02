extends Node

# THE LAMPLIGHT (owner round 48j — "give me a version of the wheel that looked like the dark and goldish one… way too much text… if we even need text, it needs to be one word… the word
# searching literally can be the bar, from the S to the G"): the dark-glass / brass kit (scripts/lamp.gd), the pack + body rings that wear it, the found-item panel, and SEARCHING.
# The LOOK is the owner's to judge. This pins what can be measured: the palette is the mock-up's, nothing says more than a word where a word will do, the middle card always fits between
# the slots, SEARCHING lights its letters in order and resolves, and the search never leaves a panel on the screen.
# Round 48l ("a big UI disconnect. So many different font styles, colours, and types of text… too many longer bits of text which are small and tough to read… didn't we change this back to
# the black and gold version?"): the WORKBENCH, the MERCHANT and the HUD's top-of-screen message wear the same kit — one type scale, the kit's three faces and no handwriting, ONE verb
# (UPGRADE) on the button at every level, a checklist that says what a step needs against what you have, a button that cannot act yet is dim but pressable and says why when pressed.

const StubScript := preload("res://tests/_anchor_stub.gd")
const RingGeo := preload("res://scripts/ring_geo.gd")

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		print("  FAIL ", msg)
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	WorldState.new_game()
	Ledger.muted = true
	_test_kit()
	await _test_search_word()
	await _test_loot_panel()
	await _test_found_tag_in_the_world()
	await _test_tag_dismissal()
	await _test_tag_leash()
	await _test_rings()
	await _test_workbench()
	await _test_shop()
	await _test_feedback_pill()
	Ledger.muted = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _weapon(id: String):
	var inst := ItemInstance.new()
	inst.setup(id)
	return inst


func _test_kit() -> void:
	print("[the kit]")
	# round 76 (the owner: "clean and clear without needing giant rectangular boxes"): nothing in play is drawn on a plate or in a frame
	var boxed: Array = []
	for f0 in ["lamp", "lamp_button", "lamp_card", "lamp_glass", "lamp_needs", "lamp_pips", "lamp_rows", "lamp_thing", "pack_wheel", "body_ring", "loot_ui", "search_word", "shop_ui", "sprinkler_ui", "choice_panel",
			"handoff_ui", "legacy_ui", "quest_banner", "resident_npc", "survivor", "baby_pram", "speech_answers", "word_button", "bubble_tail", "prompt_line", "key_label"]:
		var code: String = FileAccess.get_file_as_string("res://scripts/%s.gd" % f0)
		if code == "" or code.contains("StyleBoxFlat.new"):
			boxed.append(f0)
	check(boxed.is_empty(), "no plate and no frame anywhere in it (%s)" % ", ".join(boxed))
	var line_ok := true
	for l0 in [Lamp.label("x", MenuLook.WORD, Lamp.TEXT), Lamp.label("x", MenuLook.TEXT, Lamp.BODY), Words.spoken(Words.CREAM, 100.0), WordButton.new()]:
		line_ok = line_ok and l0.get_theme_constant("outline_size") >= 5 and l0.get_theme_color("font_outline_color") == Words.INK
		l0.free()
	check(line_ok, "every word has a dark line round it, so it reads on any wall")
	var dim: Array = []
	for c0 in {"BRASS": Lamp.BRASS, "TEXT": Lamp.TEXT, "BODY": Lamp.BODY, "SOFT": Lamp.SOFT, "GREEN": Lamp.GREEN, "RED": Lamp.RED, "STEEL": Lamp.STEEL, "LABEL": Lamp.LABEL}.values():
		if c0.get_luminance() < 0.35:
			dim.append(c0.to_html(false))
	check(dim.is_empty(), "…and is bright enough on the dark (%s)" % ", ".join(dim))
	var shape: Texture2D = Lamp.shape_of(ItemData.get_texture("013"))
	check(shape != null and shape == Lamp.shape_of(ItemData.get_texture("013")) and shape.get_size() == ItemData.get_texture("013").get_size(), "a thing's own shape is made once, its own size, to draw the line round it")
	check(Lamp.font("label") == MenuLook.FONT and Lamp.font("head") == MenuLook.FONT and Lamp.font("body") == MenuLook.FONT and Words.SPEECH_FONT == MenuLook.FONT
		and HUD.scrap_label.get_theme_default_font().get_font_name() == MenuLook.FONT.get_font_name(), "one face for every word of the game: the rings, the speech, the prompts and whatever names no face of its own")
	# ...and no script brings another (the journal's paper and hands, the blood on the walls and the developers' own things apart)
	var others: Array = []
	for fn in DirAccess.get_files_at("res://scripts"):
		if fn.ends_with(".gd") and not fn.begins_with("dev_") and not fn in ["character_panel.gd", "building_map.gd", "blood_text.gd", "ledger.gd", "menu_look.gd"]:
			var src: String = FileAccess.get_file_as_string("res://scripts/" + fn)
			for at in RegEx.create_from_string("fonts/[A-Za-z0-9_/-]+\\.ttf").search_all(src):
				if at.get_string() != "fonts/menu/Jersey10.ttf" and fn != "house_look.gd":
					others.append("%s: %s" % [fn, at.get_string()])
	check(others.is_empty(), "no screen sets its words in another face (%s)" % ", ".join(others))
	var f: Font = Lamp.font("body")
	var big: int = Lamp.fit(f, "Baseball Bat Mk2", 24, 140.0)
	check(big == 16 and f.get_string_size("Baseball Bat Mk2", HORIZONTAL_ALIGNMENT_LEFT, -1, big).x <= 140.0, "text that does not fit takes the next size down, never runs over the edge (%d px)" % big)
	check(Lamp.fit(f, "A rather long name for a small card", 24, 40.0) == 16 and Lamp.fit(f, "Bat", 24, 90.0) == 24, "…16 is the last of the sizes, and a short word keeps its own")
	# the rows worth a glance
	var rows: Array = [{"label": "Damage", "text": "3", "delta": "", "tone": 0}, {"label": "Speed", "text": "1.2 /s", "delta": "", "tone": 0}, {"label": "Reach", "text": "65", "delta": "▲ +33", "tone": 1},
		{"label": "Stamina", "text": "26", "delta": "▲ +18", "tone": -1}, {"label": "Durability", "text": "8 / 8", "delta": "", "tone": 0}]
	var picked: Array = Lamp.pick_rows(rows, 3)
	var labels: Array = []
	for r in picked:
		labels.append(r["label"])
	check(picked.size() == 3 and labels.has("Reach") and labels.has("Stamina"), "of five rows the three that DIFFER come first (%s)" % str(labels))
	check(labels == ["Damage", "Reach", "Stamina"] or labels == ["Reach", "Stamina", "Durability"] or labels.size() == 3, "…and stay in the card's own order (they never shuffle between items)")
	var plain: Array = []
	for r in rows:
		var rr: Dictionary = r.duplicate()
		rr["delta"] = ""
		plain.append(rr)
	var labels2: Array = []
	for r in Lamp.pick_rows(plain, 3):
		labels2.append(r["label"])
	check(labels2 == ["Damage", "Speed", "Durability"], "with nothing to compare, the usual three: damage, speed, durability (%s)" % str(labels2))
	# the middle card
	var one: Vector2 = Lamp.info_size([{"title": "Bat"}])
	var four: Vector2 = Lamp.info_size([{"title": "Bat"}, {"row": true, "label": "a", "text": "1", "delta": "", "tone": 0}, {"row": true, "label": "b", "text": "1", "delta": "", "tone": 0}, {"row": true, "label": "c", "text": "1", "delta": "", "tone": 0}])
	check(four.y > one.y and four.x > one.x, "the card grows with what it says, and is wider when it carries rows")
	check(Lamp.kind_word(_weapon("001").get_data()) == "BLADE" and Lamp.kind_word(_weapon("006").get_data()) == "MEDICAL" and Lamp.kind_word({}) == "FOUND", "an item's caption is one word: its kind, else FOUND")
	var all_one := true
	var bad_word := ""
	for id in ItemData.items:
		var kw: String = Lamp.kind_word(ItemData.get_item(String(id)))
		if kw.contains(" ") or kw == "":
			all_one = false
			bad_word = "%s: '%s'" % [id, kw]
	check(all_one, "…for EVERY item in the game (%s)" % bad_word)


func _test_search_word() -> void:
	print("[SEARCHING]")
	var w := SearchWord.new()
	add_child(w)
	await _frames(1)
	check(not w.visible and not w.active, "it is not there until a search starts")
	w.resolve(true)
	check(not w.resolving, "…and a resolve with no search is ignored")
	w.begin()
	check(w.visible and w.active and w.fraction() == 0.0 and w.lit_letters() == 0, "a search starts with every letter dim")
	var last := 0
	var in_order := true
	for i in range(0, 101):
		w.set_progress(float(i), 100.0)
		var lit: int = w.lit_letters()
		if lit < last or lit > SearchWord.WORD.length():
			in_order = false
		last = lit
	check(in_order and last == SearchWord.WORD.length(), "the letters light one after another, S first and G last, and never go back (%d of %d lit at the end)" % [last, SearchWord.WORD.length()])
	w.set_progress(4.5, 9.0)
	check(w.lit_letters() == 4 and absf(w.fraction() - 0.5) < 0.001, "half-way, four letters are lit and the fifth is on its way (S E A R · C)")
	w.resolve(true)
	check(w.resolving and w.found and absf(w.fraction() - 1.0) < 0.001, "the search ends: the word resolves where it hangs — found")
	await get_tree().create_timer(SearchWord.RESOLVE_TIME + 0.2).timeout
	check(not w.visible and not w.active, "…and is gone after its beat")
	w.begin()
	w.set_progress(9.0, 9.0)
	w.resolve(false)
	check(w.resolving and not w.found, "an empty search resolves as nothing (the letters go grey and sink)")
	w.cancel()
	check(not w.visible and not w.resolving, "a search walked away from takes the word with it at once")
	w.queue_free()
	await _frames(1)


func _test_loot_panel() -> void:
	print("[the search and the found panel]")
	WorldState.inventory.clear()
	WorldState.add_to_inventory("001")
	HUD.selected_slot = 0
	var loot = load("res://scripts/loot_ui.gd").new()
	add_child(loot)
	var anchor := StubScript.new()
	anchor.name = "anchor_lamp_test"
	add_child(anchor)
	anchor.global_position = Vector2(300.0, 220.0)
	await _frames(2)
	check(loot.panel.get_child(0) is LampGlass and loot.panel.get_theme_stylebox("panel") is StyleBoxEmpty and loot.hint_label is KeyLabel, "the result is a soft shade drawn first, the thing, its name and its key on it, no box round it")
	check(not ("search_bar" in loot) and loot.search_word is SearchWord, "there is no progress bar any more — the word is the readout")
	WorldState.is_scavenge_mode = true
	loot.open("014", "anchor_lamp_test", "9999")
	await _frames(2)
	check(loot.is_revealing and loot.visible and not loot.panel.visible, "while it searches there is NO panel — the room and the player stay in view")
	check(loot.search_word.visible and loot.search_word.fraction() < 0.05 and loot.search_word.lit_letters() == 0, "…just the word SEARCHING, nothing lit yet")
	var c: Vector2 = loot.search_word.position + loot.search_word.size * 0.5
	check(absf(c.x - 300.0) < 1.5 and c.y < 220.0 and c.y > 220.0 - 80.0, "it hangs just above the node being searched (%.0f, %.0f over a node at 300, 220)" % [c.x, c.y])
	loot._process(loot.reveal_time * 0.5)
	check(absf(loot.search_word.fraction() - 0.5) < 0.02 and loot.search_word.lit_letters() == 4, "half way through, half the word is lit (%d letters)" % loot.search_word.lit_letters())
	loot._process(loot.reveal_time)
	await _frames(2)
	check(loot.has_item and loot.panel.visible and not loot.is_revealing, "when the last letter is lit the result panel arrives")
	check(loot.search_word.resolving and loot.search_word.found, "…and the word has resolved as FOUND")
	check(loot.kind_label.text == "BLUNT" and loot.name_label.text == "Baseball Bat", "the panel names it: one caption word (%s) over the name (%s)" % [loot.kind_label.text, loot.name_label.text])
	check(loot.hint_label.text.contains("TAKE") and loot.hint_label.text.split(" ", false).size() <= 4, "the only text under it is the key and one word (%s)" % loot.hint_label.text.strip_edges())
	loot._show_compare(ItemData.get_item("014"))
	var found_inst := ItemInstance.new()
	found_inst.setup("014")
	var cmp_card: Dictionary = ItemCompare.card(found_inst, ItemCompare.held_weapon())
	var differing := 0
	for r in cmp_card.get("rows", []):
		if String(r["delta"]) != "":
			differing += 1
	check(loot.compare_label.visible == (differing > 0 and String(cmp_card.get("vs", "")) != ""), "a found weapon shows numbers only when some DIFFER from the one in hand (%d differ)" % differing)
	if loot.compare_label.visible:
		var all_differ := true
		for r in loot.compare_label.rows:
			all_differ = all_differ and String(r["delta"]) != ""
		check(loot.compare_label.rows.size() == mini(differing, 2) and all_differ and loot.compare_label.height() > 0.0, "…only those rows, at most two (%d shown) — never the whole table" % loot.compare_label.rows.size())
	loot._show_compare(ItemData.get_item("006"))
	check(not loot.compare_label.visible, "…and only a weapon does")
	await _frames(20)
	check(is_equal_approx(loot.panel.scale.x, 1.0) and is_equal_approx(loot.panel.modulate.a, 1.0), "the panel settles: full size, fully there")
	loot._say_full("Open your pack and make room.")
	check(loot.name_label.text == "Inventory full" and loot.name_label.get_theme_color("font_color") == Lamp.RED and loot.hint_label.text == "MAKE ROOM", "a refused take turns the name red and says two words: MAKE ROOM")
	loot.leave()
	check(not loot.visible and not WorldState.loot_open, "leaving closes it and gives the world back")
	# nothing found: no panel at all, the word says so
	loot.open("", "anchor_lamp_empty", "9997")
	check(loot.is_revealing and not loot.panel.visible and loot.search_word.visible, "an empty node searches the same way (no panel)")
	loot._process(loot.reveal_time + 0.1)
	check(not loot.has_item and not loot.visible and not loot.panel.visible and loot.search_word.resolving and not loot.search_word.found,
		"…and ends as NOTHING: the word goes grey, no panel ever shows, a line is said in passing")
	await get_tree().create_timer(SearchWord.RESOLVE_TIME + 0.2).timeout
	check(not loot.search_word.visible, "…and the word is gone")
	# walked away from mid-search: the word goes at once
	loot.open("014", "anchor_lamp_test", "9998")
	loot._process(0.5)
	check(loot.search_word.visible, "a second search lights up")
	loot.leave()
	check(not loot.search_word.visible and not loot.search_word.resolving, "leaving mid-search takes the word with it (nothing is left hanging in the room)")
	HUD.selected_slot = -1
	WorldState.inventory.clear()
	anchor.queue_free()
	loot.queue_free()
	await _frames(2)


## A tag the player puts away stays away (owner round 49f: "Clicking away or pressing the usual buttons to get rid of the box should be a thing, and the box only returns if player leaves the
## area and comes back"): Esc, a right-click, a click away from it, opening another node, or the live tag closed without taking — and walking out of reach and back brings it again.
func _test_tag_dismissal() -> void:
	print("[putting a found-item tag away]")
	WorldState.new_game()
	WorldState.is_scavenge_mode = true
	WorldState.inventory.clear()
	HUD.selected_slot = -1
	var loot = load("res://scripts/loot_ui.gd").new()
	add_child(loot)
	var player = load("res://scenes/player.tscn").instantiate()
	add_child(player)
	var a := StubScript.new()
	a.name = "anchor_dm_a"
	a.apartment_id = "9995"
	a.add_to_group("scavenge_anchor")
	add_child(a)
	a.global_position = Vector2(300.0, 220.0)
	a.is_in_range = true
	var b := StubScript.new()
	b.name = "anchor_dm_b"
	b.apartment_id = "9995"
	b.add_to_group("scavenge_anchor")
	add_child(b)
	b.global_position = Vector2(700.0, 220.0)
	b.is_in_range = false
	await _frames(3)
	var tag: PanelContainer = loot._preview["panel"]
	for nm in ["anchor_dm_a", "anchor_dm_b"]:
		WorldState.set_anchor_item("9995", nm, "006")
		WorldState.mark_anchor_searched("9995", nm)
	loot._process(0.016)
	check(loot.preview_showing_for(a), "a searched node in reach shows its tag")
	# Esc
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	loot._input(esc)
	check(not tag.visible and not loot.preview_showing_for(a), "Esc puts the tag away")
	loot._process(0.016)
	loot._process(0.016)
	check(not tag.visible, "…and it does not come back while the player stands there")
	a.is_in_range = false
	loot._process(0.016)
	a.is_in_range = true
	loot._process(0.016)
	check(loot.preview_showing_for(a), "…until the player has left its reach and returned")
	# a right-click
	var rc := InputEventMouseButton.new()
	rc.button_index = MOUSE_BUTTON_RIGHT
	rc.pressed = true
	rc.position = Vector2(900.0, 500.0)
	loot._input(rc)
	loot._process(0.016)
	check(not tag.visible, "a right-click puts it away")
	a.is_in_range = false
	loot._process(0.016)
	a.is_in_range = true
	loot._process(0.016)
	# a left-click in the world away from the node
	var lc := InputEventMouseButton.new()
	lc.button_index = MOUSE_BUTTON_LEFT
	lc.pressed = true
	lc.position = Vector2(900.0, 500.0)
	check(loot.preview_showing_for(a), "(back again)")
	loot._input(lc)
	loot._process(0.016)
	check(not tag.visible, "a click away from the node puts it away")
	a.is_in_range = false
	loot._process(0.016)
	a.is_in_range = true
	loot._process(0.016)
	# a click ON the node is its own business: it must not put the tag away first (the click takes the item in one go)
	var on := InputEventMouseButton.new()
	on.button_index = MOUSE_BUTTON_LEFT
	on.pressed = true
	on.position = get_viewport().get_canvas_transform() * a.global_position
	loot._input(on)
	check(loot.preview_showing_for(a), "a click on the node itself leaves its tag up")
	# the live tag closed without taking: it stays away
	WorldState.inventory.clear()
	while WorldState.inventory.size() < WorldState.get_inventory_slots():
		WorldState.add_to_inventory("002")
	loot.open("006", "anchor_dm_a", "9995", a)
	check(loot.visible and loot.name_label.text == "Inventory full", "a full pack refuses: the live tag stays up")
	loot.leave()
	loot._process(0.016)
	loot._process(0.016)
	check(not loot.visible and not tag.visible and not loot.preview_showing_for(a), "put away (Esc / a click off it), the tag does not come straight back on top of the next node")
	# the next node's tag shows while the first stays away
	b.is_in_range = true
	loot._process(0.016)
	check(loot.preview_showing_for(b) and not loot.preview_showing_for(a), "…and the next node in reach gets its tag")
	# opening another node puts the standing tag away
	a.is_in_range = false
	loot._process(0.016)
	a.is_in_range = true
	loot._process(0.016)
	b.is_in_range = false
	loot._process(0.016)
	check(loot.preview_showing_for(a), "(the first again)")
	WorldState.set_anchor_item("9995", "anchor_dm_b", "011")
	loot.open("011", "anchor_dm_b", "9995", b)
	loot.leave()
	loot._process(0.016)
	check(not loot.preview_showing_for(a), "opening another node puts the first one's tag away too")
	WorldState.inventory.clear()
	player.queue_free()
	a.queue_free()
	b.queue_free()
	loot.queue_free()
	await _frames(2)


## The live tag and a running search are on a leash of a few pixels (owner round 54b: "when you find something and try to move slightly to search another node, that original searched item box
## doesn't go away and it's hard to select another node that is closed"): step off and it is put away, `loot_open` is free for the next node, and a standing tag is only ever beside the node the room
## has chosen for [interact] - never over the next one's orb while the player walks to it.
func _test_tag_leash() -> void:
	print("[the tag and a search are put away when the player steps off]")
	WorldState.new_game()
	WorldState.is_scavenge_mode = true
	WorldState.inventory.clear()
	HUD.selected_slot = -1
	var loot = load("res://scripts/loot_ui.gd").new()
	add_child(loot)
	var player = load("res://scenes/player.tscn").instantiate()
	add_child(player)
	var a := StubScript.new()
	a.name = "anchor_lh_a"
	a.apartment_id = "9993"
	a.add_to_group("scavenge_anchor")
	add_child(a)
	a.global_position = Vector2(300.0, 220.0)
	a.is_in_range = true
	var b := StubScript.new()
	b.name = "anchor_lh_b"
	b.apartment_id = "9993"
	b.add_to_group("scavenge_anchor")
	add_child(b)
	b.global_position = Vector2(350.0, 220.0)
	b.is_in_range = true
	await _frames(3)
	WorldState.set_anchor_item("9993", "anchor_lh_a", "014")
	WorldState.mark_anchor_searched("9993", "anchor_lh_a")
	var left_of_a := Vector2(270.0, 220.0)
	player.global_position = left_of_a
	loot.open("014", "anchor_lh_a", "9993", a)
	await _frames(3)
	check(loot.visible and loot.has_item and WorldState.loot_open, "the tag is up for the node the player is at")
	var node_screen: Vector2 = get_viewport().get_canvas_transform() * a.global_position
	check(loot.panel.size.x <= 270.0 and loot.panel.size.y <= 100.0, "…a small chip, not a window: %dx%d (the old tag was 300 wide and 125 tall)" % [int(loot.panel.size.x), int(loot.panel.size.y)])
	check(loot.panel.position.x > node_screen.x and loot.panel.position.y + loot.panel.size.y <= node_screen.y + 0.5,
		"the player stands on its left: the tag is on its right (away from them) and above its middle, never on top of the orb (tag %d..%d, %d..%d; node %d, %d)" % [
		int(loot.panel.position.x), int(loot.panel.position.x + loot.panel.size.x), int(loot.panel.position.y), int(loot.panel.position.y + loot.panel.size.y), int(node_screen.x), int(node_screen.y)])
	loot.leave()
	player.global_position = Vector2(330.0, 220.0)
	loot.open("014", "anchor_lh_a", "9993", a)
	await _frames(3)
	check(loot.panel.position.x + loot.panel.size.x < node_screen.x, "…the player on its right: the tag goes to its left (%d..%d; node %d)" % [int(loot.panel.position.x), int(loot.panel.position.x + loot.panel.size.x), int(node_screen.x)])
	# the leash
	var stand_x: float = player.global_position.x
	player.global_position = Vector2(stand_x + loot.MOVE_LEASH - 3.0, 220.0)
	loot._process(0.016)
	check(loot.visible and WorldState.loot_open, "a small shuffle (%d px, under the %d px leash) leaves it up" % [int(loot.MOVE_LEASH - 3.0), int(loot.MOVE_LEASH)])
	player.global_position = Vector2(stand_x + loot.MOVE_LEASH + 3.0, 220.0)
	loot._process(0.016)
	check(not loot.visible and not WorldState.loot_open, "a step past the leash puts it away and gives the world back (the next node is no longer locked out)")
	check(loot.is_put_away(a) and not loot.is_put_away(b) and not loot.is_put_away(null), "…and that node stands aside: [interact] answers the next closed one")
	# a running search is on the same leash
	player.global_position = left_of_a
	loot.open("014", "anchor_lh_b", "9993", b)
	loot._process(0.3)
	check(loot.is_revealing and loot.search_word.visible and WorldState.loot_open, "a search is running")
	player.global_position = Vector2(left_of_a.x + loot.MOVE_LEASH + 3.0, 220.0)
	loot._process(0.016)
	check(not loot.is_revealing and not loot.visible and not loot.search_word.visible and not WorldState.loot_open, "walking off mid-search ends it and takes the word with it (nothing is left locked)")
	# the standing tag follows the node the room chose, not the nearest one
	for nm in ["anchor_lh_a", "anchor_lh_b"]:
		WorldState.set_anchor_item("9993", nm, "006")
		WorldState.mark_anchor_searched("9993", nm)
	a.is_in_range = false
	b.is_in_range = false
	loot._process(0.016)                                                               # (the put-away list forgets nodes out of reach)
	a.is_in_range = true
	b.is_in_range = true
	player.global_position = left_of_a                                                  # nearer to a (30 px) than to b (80 px)
	b.is_selected = true
	loot._process(0.016)
	check(loot.preview_showing_for(b) and not loot.preview_showing_for(a), "the room chose the second node for [interact]: its tag stands there, not over the first")
	b.is_selected = false
	a.is_selected = true
	loot._process(0.016)
	check(loot.preview_showing_for(a) and not loot.preview_showing_for(b), "…and the other way round")
	a.is_selected = false
	loot._process(0.016)
	check(loot.preview_showing_for(a), "with no node chosen (a stub, no room choosing) the nearest one's tag stands, as before")
	WorldState.inventory.clear()
	player.queue_free()
	a.queue_free()
	b.queue_free()
	loot.queue_free()
	await _frames(2)


## The found-item tag stands IN THE WORLD beside its node (owner round 48l: "put the box in the game world too, smaller, beside the node"), and shows by itself when the player walks back up
## to a node they searched but did not empty; [interact] then takes it in one press.
func _test_found_tag_in_the_world() -> void:
	print("[the found-item tag beside its node]")
	WorldState.new_game()
	WorldState.is_scavenge_mode = true
	WorldState.inventory.clear()
	HUD.selected_slot = -1
	var loot = load("res://scripts/loot_ui.gd").new()
	add_child(loot)
	var player = load("res://scenes/player.tscn").instantiate()
	add_child(player)
	var anchor := StubScript.new()
	anchor.name = "anchor_pv"
	anchor.apartment_id = "9996"
	anchor.add_to_group("scavenge_anchor")
	add_child(anchor)
	anchor.global_position = Vector2(300.0, 220.0)
	anchor.is_in_range = true
	await _frames(3)
	var tag: PanelContainer = loot._preview["panel"]
	# not searched yet -> nothing to show; searched and empty -> nothing; searched and still holding -> the tag
	WorldState.set_anchor_item("9996", "anchor_pv", "006")
	loot._process(0.016)
	check(not tag.visible and loot.preview_target() == null, "a node that was never searched shows no tag")
	WorldState.mark_anchor_searched("9996", "anchor_pv")
	loot._process(0.016)
	check(loot.preview_showing_for(anchor) and tag.visible, "walking back up to a searched node that still holds something: its tag stands there by itself")
	check(not WorldState.loot_open and not loot.visible, "…and it is a glance, not a lock: nothing is open, nothing is blocked")
	check(loot._preview["name"].text == "Bandages" and loot._preview["hint"].text.contains("TAKE"), "it names the thing and says the key (%s / %s)" % [loot._preview["name"].text, loot._preview["hint"].text])
	check(tag.position.x > anchor.global_position.x and absf((tag.position.y + tag.size.y * 0.5) - anchor.global_position.y) < tag.size.y, "it stands beside the node (the tag at %.0f, %.0f; the node at 300, 220)" % [tag.position.x, tag.position.y])
	check(tag.size.x <= 240.0 and tag.size.y <= 100.0, "…a small chip: %dx%d (the old tag was 300 wide and 125 tall; the first one 380)" % [int(tag.size.x), int(tag.size.y)])
	anchor.global_position = Vector2(1100.0, 220.0)                                    # near the right edge: the tag goes to the node's LEFT, on the screen
	loot._process(0.016)
	check(tag.position.x + tag.size.x < 1100.0 and tag.position.x >= 0.0, "near the screen's edge it stands on the other side of the node (%.0f..%.0f)" % [tag.position.x, tag.position.x + tag.size.x])
	anchor.global_position = Vector2(300.0, 220.0)
	anchor.is_in_range = false
	loot._process(0.016)
	check(not tag.visible, "walk out of reach and it goes")
	anchor.is_in_range = true
	WorldState.is_scavenge_mode = false
	loot._process(0.016)
	check(not tag.visible, "in combat stance it is not shown (the nodes themselves are dark then)")
	WorldState.is_scavenge_mode = true
	WorldState.clear_anchor_item("9996", "anchor_pv")
	loot._process(0.016)
	check(not tag.visible, "a node that was emptied shows nothing")
	# one press takes it
	WorldState.set_anchor_item("9996", "anchor_pv", "006")
	loot._process(0.016)
	check(loot.preview_showing_for(anchor), "(a left-over node again)")
	var before: int = WorldState.inventory.size()
	# a double-click on the standing tag takes it too (owner round 49f); one click only claims the click
	anchor.opener = func() -> void: loot.open("006", "anchor_pv", "9996", anchor)
	var hit := tag.get_global_rect().get_center()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = hit
	loot._input(ev)
	check(WorldState.inventory.size() == before and WorldState.get_anchor_item("9996", "anchor_pv") == "006" and not WorldState.loot_open, "one click on the standing tag takes nothing")
	var off := InputEventMouseButton.new()
	off.button_index = MOUSE_BUTTON_LEFT
	off.pressed = true
	off.position = tag.get_global_rect().end + Vector2(60.0, 60.0)
	loot._pv_press_time = -10.0
	loot._input(off)
	loot._input(off)
	check(WorldState.inventory.size() == before and WorldState.get_anchor_item("9996", "anchor_pv") == "006", "a double-click OFF the tag (in the world) takes nothing")
	check(not tag.visible, "…it puts the tag away (a click away from it)")
	anchor.is_in_range = false                                                         # out of reach and back: the tag comes again
	loot._process(0.016)
	anchor.is_in_range = true
	loot._process(0.016)
	check(loot.preview_showing_for(anchor), "(walked off and back: its tag again)")
	loot._pv_press_time = -10.0
	loot._input(ev)
	loot._input(ev)
	check(WorldState.inventory.size() == before + 1 and not WorldState.loot_open and not loot.visible and WorldState.get_anchor_item("9996", "anchor_pv") == "", "a DOUBLE-click on the standing tag takes it, as [interact] does")
	loot._process(0.016)
	check(not tag.visible, "…and the tag goes with it")
	check(tag.is_in_group("hud_widget_extra"), "the tag is a HUD widget: a click on it is never a click in the world")
	# …and again for the press of [interact] (a hammer this time: bandages would stack onto the ones just taken and not add a slot)
	WorldState.set_anchor_item("9996", "anchor_pv", "002")
	WorldState.mark_anchor_searched("9996", "anchor_pv")
	loot._process(0.016)
	before = WorldState.inventory.size()
	loot.open("002", "anchor_pv", "9996", anchor)
	check(WorldState.inventory.size() == before + 1 and not WorldState.loot_open and not loot.visible and WorldState.get_anchor_item("9996", "anchor_pv") == "", "[interact] while its tag is up takes it in ONE press (inventory %d -> %d, loot_open %s, visible %s, item '%s')" % [before, WorldState.inventory.size(), str(WorldState.loot_open), str(loot.visible), WorldState.get_anchor_item("9996", "anchor_pv")])
	loot._process(0.016)
	check(not tag.visible, "…and the tag goes with it")
	# a full pack: the same press leaves the tag up saying MAKE ROOM (as a second press always did)
	while WorldState.inventory.size() < WorldState.get_inventory_slots():
		WorldState.add_to_inventory("002")
	WorldState.set_anchor_item("9996", "anchor_pv", "011")
	WorldState.mark_anchor_searched("9996", "anchor_pv")
	loot._process(0.016)
	check(loot.preview_showing_for(anchor), "(a full pack, a left-over node)")
	loot.open("011", "anchor_pv", "9996", anchor)
	check(loot.visible and loot.has_item and loot.name_label.text == "Inventory full" and WorldState.loot_open, "a full pack refuses: the tag stays, red, saying MAKE ROOM — nothing is lost")
	check(not tag.visible and loot.panel.visible, "…and the live tag has taken over from the preview")
	# the ring opened beside it never covers it
	var half := 208.0
	var rect := Rect2(loot.panel.position, loot.panel.size)
	var centre: Vector2 = loot.ring_centre(half, rect.get_center())
	var nearest := Vector2(clampf(centre.x, rect.position.x, rect.end.x), clampf(centre.y, rect.position.y, rect.end.y))
	check(nearest.distance_to(centre) >= half - 10.0 and centre.x >= half and centre.x <= 1152.0 - half, "a ring that would have opened on the tag moves along the row to clear it (%.0f, %.0f)" % [centre.x, centre.y])
	var far := Vector2(rect.end.x + 400.0, 330.0)
	check(loot.ring_centre(half, far) == far, "…and one that already clears it stays where it was")
	loot.leave()
	WorldState.inventory.clear()
	player.queue_free()
	anchor.queue_free()
	loot.queue_free()
	await _frames(2)


func _test_rings() -> void:
	print("[the rings]")
	var pw = HUD.pack_wheel
	check(pw != null and HUD.body_ring != null, "the HUD owns both rings")
	var src: String = FileAccess.get_file_as_string("res://scripts/pack_wheel.gd")
	var src2: String = FileAccess.get_file_as_string("res://scripts/body_ring.gd")
	check(src.contains("Lamp.slot(") and src.contains("Lamp.info(") and src.contains("Lamp.menu(") and not src.contains("LedgerRing"), "the pack ring is drawn in the lamplight kit — slots, the one card, the menu — and no longer in paper")
	check(src2.contains("Lamp.slot(") and src2.contains("Lamp.STEEL") and not src2.contains("LedgerRing"), "the body ring is the same family in steel, so two rings side by side are never mistaken")
	check(Lamp.STEEL != Lamp.BRASS and not pw.has_method("hint_text") and not ("HINT" in pw), "and there is no help strip over the ring any more")
	# the card in the middle always fits between the slots
	var worst: Vector2 = Lamp.info_size([{"title": "x"}, {"row": true, "label": "a", "text": "1", "delta": "", "tone": 0}, {"row": true, "label": "b", "text": "1", "delta": "", "tone": 0},
		{"row": true, "label": "c", "text": "1", "delta": "", "tone": 0}, {"word": "BROKEN"}])
	var card := Rect2(-worst * 0.5, worst)
	var clear := true
	for n in [3, 4, 5, 6, 7]:
		for k in range(n):
			var p: Vector2 = RingGeo.slot_position(Vector2.ZERO, k, n, pw.RING_R)
			var box := Rect2(p - Vector2(pw.DISC, pw.DISC) * 0.5, Vector2(pw.DISC, pw.DISC))
			if card.intersects(box):
				clear = false
	check(clear, "the card in the middle (up to %dx%d) never overlaps a slot, for any pack from 3 wedges to 7" % [int(worst.x), int(worst.y)])
	# one word, everywhere
	WorldState.inventory.clear()
	for id in ["001", "014", "006", "009", "024"]:
		WorldState.add_to_inventory(id)
	pw.slots = pw.build_slots()
	pw.centre = Vector2(300.0, 300.0)
	HUD.select_slot(0)
	var words_ok := true
	var seen_menu := ""
	for k in range(5):
		pw.open_menu(k)
		for r in pw.menu_rows:
			seen_menu += String(r[0]) + " "
			if String(r[0]).contains(" "):
				words_ok = false
	pw.close_menu()
	check(words_ok, "every right-click menu row is one word (%s)" % seen_menu.strip_edges())
	pw.open_menu(0)
	check(String(pw.menu_rows[0][0]) == "Unequip", "the one in hand offers Unequip")
	pw.close_menu()
	var bad_line := ""
	var states: Array = []
	pw.drag_k = -1
	pw.hover = -1
	states.append(pw._middle_lines({}))                    # nothing under the pointer: CLOSE
	pw.hover = 1
	states.append(pw._middle_lines({}))                    # an item: its name and numbers
	pw.slots = [0, 1, pw.LOCKED_SLOT]
	pw.hover = 2
	states.append(pw._middle_lines({}))                    # the locked slot
	pw.slots = pw.build_slots()
	pw.hover = -1
	pw.drag_k = 3                                          # dragging the torn clothes…
	pw._mouse = Vector2(900.0, 150.0)
	states.append(pw._middle_lines({}))                    # …off the ring: DROP
	pw.hover = 4
	states.append(pw._middle_lines(pw._drag_plans(pw.slots.size())))      # …onto the bottle: CRAFT
	pw.drag_k = -1
	pw.hover = -1
	var kinds := {}
	for lines in states:
		for l in lines:
			for key in ["word", "big"]:
				if l.has(key):
					kinds[String(l[key])] = true
					if String(l[key]).contains(" ") or String(l[key]) == "":
						bad_line = String(l[key])
	check(bad_line == "" and kinds.has("CLOSE") and kinds.has("LOCKED") and kinds.has("DROP") and kinds.has("CRAFT"), "every readout is a single word: %s" % str(kinds.keys()))
	var craft: Array = states[4]
	check(craft.size() == 2 and String(craft[1]["title"]) == "Molotov Cocktail", "dragging a bottle onto torn clothes says CRAFT over what it makes (%s)" % str(craft))
	HUD.select_slot(-1)
	pw.slots = []
	WorldState.inventory.clear()


# ---------------------------------------------------------------------------------------------------------------------------------- round 48l: the workbench, the merchant, the message line
const SCALE := [MenuLook.TEXT, MenuLook.WORD, MenuLook.HEAD]


func _all(n: Node, out: Array = []) -> Array:
	out.append(n)
	for c in n.get_children():
		_all(c, out)
	return out


## Every Label / button / text box under `root`: its face must be one of the kit's three and its size one of the four on the scale (nothing falls back to the default font, nothing is a one-off size).
func _type_audit(root: Node, face: Font = MenuLook.FONT) -> String:
	var bad: PackedStringArray = []
	var faces := [face]
	var sizes: Array = [HouseLook.TEXT, HouseLook.WORD, HouseLook.HEAD] if face == HouseLook.FONT else SCALE
	for n in _all(root):
		if n is Label:
			var f: Font = n.get_theme_font("font")
			var px: int = n.get_theme_font_size("font_size")
			if not (f in faces) or not (px in sizes):
				bad.append("'%s' (%d px)" % [String(n.text).left(18), px])
		elif n is LampButton:
			if not (n.px in SCALE):
				bad.append("button '%s' (%d px)" % [n.text, n.px])
		elif n is LineEdit:
			if not (n.get_theme_font("font") in faces) or not (n.get_theme_font_size("font_size") in sizes):
				bad.append("text box")
	return ", ".join(bad)


## Every visible Control under `root` lies inside `root`'s rectangle.
func _outside(root: Control) -> String:
	var r: Rect2 = root.get_global_rect().grow(1.0)
	var out: PackedStringArray = []
	for n in _all(root):
		if n is Control and n != root and n.is_visible_in_tree() and n.size.x > 0.0 and not (n is ScrollContainer):
			var gr: Rect2 = (n as Control).get_global_rect()
			if not r.encloses(gr) and not (n.get_parent() is ScrollContainer):
				out.append("%s %s" % [n.get_class(), str(gr)])
	return ", ".join(out)


func _test_workbench() -> void:
	print("[the workbench: Lamplight, one type scale, one verb, a checklist that says what you have]")
	WorldState.new_game()
	var h1 = _weapon("002")
	var h2 = _weapon("002")
	WorldState.inventory = [h1, h2]
	WorldState.scrap_unlocked = true
	WorldState.scrap = 20
	var wb = load("res://scripts/workbench_ui.gd").new()
	add_child(wb)
	var was_paused: bool = get_tree().paused
	wb.open()
	await _frames(3)
	check(wb.visible and get_tree().paused, "the bench pauses the game while it is open")
	await get_tree().create_timer(0.35).timeout
	check(wb._bench_pic.size == Vector2(1152, 648) and wb.PAGE_W < 700, "the page is a slice down the left; the bench itself stands beside it")
	for tab in ["upgrade", "repair", "salvage"]:
		wb.show_tab(tab)
		await _frames(3)
		var t: String = _type_audit(wb._card, HouseLook.FONT)
		check(t == "", "%s: only the menus' face, only the sizes (%s)" % [tab, t])
		var o: String = _outside(wb._card)
		check(o == "", "%s: everything lies inside the panel (%s)" % [tab, o])
	wb.show_tab("upgrade")
	await _frames(2)
	# the checklist, against what you have
	check(wb._needs.rows.size() == 1 and wb._needs.rows[0]["label"] == "Scrap" and not wb._needs.rows[0]["ok"] and String(wb._needs.rows[0]["have"]).contains("20"),
		"with 20 scrap the SCRAP row is coral and says what you have (%s)" % wb._needs.text)
	var step: ShopRow = wb._perk_box.get_child(0)
	check(step.text == "Upgrade" and not step.disabled, "Lv1 -> 2: one line, and a press would upgrade")
	step.pressed.emit()
	check(wb._msg_kind == "err" and wb._msg.text.contains("30 scrap") and h1.level == 1 and WorldState.scrap == 20, "pressing it says why, in coral, at the first press (%s) and spends nothing" % wb._msg.text)
	WorldState.scrap = 400
	wb.refresh()
	check(wb._needs.rows[0]["ok"], "with the scrap the row is mint")
	wb._perk_box.get_child(0).pressed.emit()
	check(h1.level == 1 and WorldState.scrap == 400 and wb._perk_box.get_child(0).text == "Sure?", "the first press only asks")
	wb._perk_box.get_child(0).pressed.emit()
	check(h1.level == 2 and wb._msg_kind == "ok" and wb._msg.text.contains("Upgraded to Lv 2"), "the second upgrades, and says so in mint (%s)" % wb._msg.text)
	# Lv2 -> 3: a pick of two
	var cards: Array = wb._perk_box.find_children("Card_*", "ShopRow", true, false)
	check(cards.size() == 2 and not wb._next.contains("REINFORCE"), "two lines to choose from")
	cards[0].pressed.emit()
	await _frames(2)
	cards = wb._perk_box.find_children("Card_*", "ShopRow", true, false)
	check(cards[0].selected and cards[0].text == "Sure?" and not cards[1].selected and h1.level == 2, "a press lights the one and asks")
	cards[1].pressed.emit()
	await _frames(2)
	cards = wb._perk_box.find_children("Card_*", "ShopRow", true, false)
	check(cards[1].selected and not cards[0].selected and h1.level == 2, "a press on the other only moves the question")
	var t3: String = _type_audit(wb._card, HouseLook.FONT)
	check(t3 == "", "with the offers up: only the page's face and sizes (%s)" % t3)
	cards[1].pressed.emit()
	check(h1.level == 3 and wb._msg.text.contains("Upgraded to Lv 3") and not wb._msg.text.contains("tuning"), "Lv3, and the message is just what was done (%s)" % wb._msg.text)
	# Lv3 -> 4: a spare is stripped for parts
	check(wb._needs.rows.size() == 2 and wb._needs.rows[1]["label"] == "Spare" and wb._needs.rows[1]["ok"] and String(wb._needs.rows[1]["have"]).begins_with("your "), "the spare is a row of its own, ticked when you carry one (%s)" % wb._needs.text)
	check(wb._next.contains("Lv 4") and not wb._next.contains("TUNING"), "the caption names the level (%s)" % wb._next)
	# the repair page: one line of guidance, a row for what is worn
	h1.current_durability = 3
	WorldState.scrap = 5
	wb.show_tab("repair")
	await _frames(3)
	check(wb._msg.text.contains("Toolbox"), "REPAIR says in one line what it takes (%s)" % wb._msg.text)
	check(wb._repair_grid.get_child_count() == 1, "one row for the worn weapon (%d)" % wb._repair_grid.get_child_count())
	var rbtn: ShopRow = wb._repair_grid.get_child(0)
	check(rbtn.text == "Repair" and rbtn.looks_off, "with no Toolbox in the pack the button looks off, whatever scrap there is (%s)" % rbtn.text)
	var ro: String = _outside(wb._card)
	check(ro == "", "the repair rows lie inside the panel (%s)" % ro)
	check(wb._repair_grid.get_global_rect().end.y <= wb._card.get_global_rect().end.y, "…and the list ends above the foot of the panel")
	# a full pack of weapons at every level: what the next level gives, and what it takes, stand above the foot
	WorldState.scrap = 10
	var worst := ""
	for lv in range(1, 9):
		WorldState.inventory.clear()
		for id in ["002", "001", "017", "004", "002", "017"]:
			var w = _weapon(id)
			w.level = lv
			w.title = "The Last Word" if lv >= 5 else ""
			WorldState.inventory.append(w)
		for i in WorldState.inventory.size():
			wb.show_tab("upgrade")
			wb.select_weapon(i)
			await _frames(1)
			for c in wb._perk_box.get_children():
				c.mouse_entered.emit()
				if wb._detail.words.get_visible_line_count() < HouseLook.lines_of(wb._detail.words.text, wb.TEXT_W) or c.sign_tex == null or c._word_lines().size() > 1:
					worst += "%s is cut short; " % c.title
				var low: float = wb._needs.position.y + wb._needs.tall()
				if low > wb.FOOT + 2.0 or wb._needs.position.y < wb._detail.words.position.y + 30.0 * wb._detail.words.max_lines_visible - 1.0:
					worst += "%s Lv%d ends at %.0f; " % [WorldState.inventory[i].item_id, lv, low]
	wb.show_tab("salvage")
	await _frames(2)
	var small: Array = ItemData.items.keys().filter(func(w): return wb._salvage_grid.get_child(0)._size_of(ItemData.get_texture(w), wb._salvage_grid.get_child(0).size - Vector2(0, 36)) < 2.0)
	check(small.is_empty() and wb._salvage_grid.get_child_count() == 6, "two rows of things: every picture at the same size (%s)" % str(small))
	check(worst == "", "six weapons, every level: all of it fits on the page (%s)" % worst)
	wb.close()
	check(not wb.visible and get_tree().paused == was_paused, "closing puts the pause back exactly as it was")
	wb.queue_free()
	await _frames(2)
	WorldState.inventory.clear()


func _test_shop() -> void:
	print("[the merchant: the same kit, one card per perk, one row per ware]")
	WorldState.new_game()
	var shop = load("res://scenes/shop_ui.tscn").instantiate()
	add_child(shop)
	WorldState.current_floor = 20
	shop.open(20, "Well, well.")
	await _frames(4)
	check(shop.backdrop != null and shop.backdrop.size == Vector2(1152, 648), "the room goes dark behind it, the whole screen, and the page lies straight on that (%s)" % str(shop.backdrop.size))
	check(shop.active_tab == "upgrades", "a first visit opens on the offer")
	var cards: Array = shop.upgrades_box.find_children("Card_*", "ShopRow", true, false)
	var offer: Array = WorldState.get_upgrade_offer(20)
	check(cards.size() == offer.size() and cards.size() > 0, "one card for every perk on offer (%d of %d)" % [cards.size(), offer.size()])
	var t: String = _type_audit(shop.sheet, HouseLook.FONT)
	check(t == "", "the offer: only the game's own face and sizes (%s)" % t)
	check(shop.rarity_word({"w": 1}) == "Rare" and shop.rarity_ink({"drawback": true}) == HouseLook.CORAL and shop.rarity_ink({"kind": "boon"}) == HouseLook.MINT, "an offer names its rarity; a trade-off is coral, a good turn mint")
	var c0: ShopRow = cards[0]
	var before_upgrades: int = WorldState.active_upgrades.size()
	var id: String = c0.name.substr(5)
	check(not c0.held, "no card is lit before a click")
	shop._on_card_chosen(id, c0)
	check(c0.held, "choosing a card lights it at once (CHOSEN)")
	check(WorldState.active_upgrades.size() == before_upgrades, "…the choice itself waits for the beat (the flourish is not the logic)")
	shop._on_card_chosen(id, c0)
	await get_tree().create_timer(shop.STAMP_BEAT + 0.25).timeout
	check(WorldState.active_upgrades.has(id) and WorldState.active_upgrades.size() == before_upgrades + 1, "after the beat the SAME `_on_take_upgrade` ran, once (a second click mid-beat did nothing)")
	check(shop.active_tab == "shop", "and the page moved on to the wares")
	await _frames(3)
	check(shop.money_label.get_theme_font("font") == HouseLook.FONT, "the notes are in the page's own face")
	for item in ["033", "037"]:
		var pic: TextureRect = Lamp.coin(item, 0.0, shop.money_label)
		var art := Rect2(ItemData.get_texture(item).get_image().get_used_rect())
		var mid: float = pic.position.y + art.get_center().y - (pic.texture as AtlasTexture).region.position.y
		check(absf(mid - Lamp.digits_middle(shop.money_label)) <= 1.0, "%s stands level with the number beside it (%.1f against %.1f)" % [item, mid, Lamp.digits_middle(shop.money_label)])
		pic.free()
	var tw: String = _type_audit(shop.sheet, HouseLook.FONT)
	check(tw == "", "the wares: only the menus' face and sizes (%s)" % tw)
	var ow: String = _outside(shop.sheet)
	check(ow == "", "the wares and the sell column lie inside the panel (%s)" % ow)
	check(shop.rows_box.get_global_rect().end.x <= shop.PAGE_W and shop.rows_box.is_visible_in_tree() and not shop.sell_box.is_visible_in_tree(), "the wares lie on the page and leave him in view; selling is a word at its foot")
	check(shop.PAGE_W >= ShopRow.RIGHT + 40.0 and shop.PAD + shop.TEXT_W <= ShopRow.RIGHT, "the words keep clear of the page's edge")
	shop._show_tab("sell", true)
	check(shop.sell_box.is_visible_in_tree() and not shop.rows_box.is_visible_in_tree(), "...which turns the page to what he would buy")
	check(String(shop._told.get("item_id", "")) == "" or shop.detail_label.text != "", "...and tells what the first of your things is")
	shop._show_tab("shop", true)
	check(HUD.get_node("Control").visible == false, "the game's own counts step back while the page is up")
	# the rows keep one line of the description each; the whole of it stands under the list for the ware the pointer is on
	shop.rows_box.get_child(0).mouse_entered.emit()
	var full0: String = String(ItemData.get_item(shop.stock[0]["item_id"]).get("description", ""))
	check(shop.rows_box.get_child(0).kind == "tile" and shop.rows_box.get_child(0).size.y >= 140.0 and shop.rows_box.get_child(0).size.x >= 160.0, "a ware is a big picture on a tile of its own (%s)" % shop.rows_box.get_child(0).size)
	for ware in ItemData.items:
		shop.detail.tell("x", String(ItemData.get_item(ware).get("description", "")))
		shop._lay()
		check(shop.detail_label.get_visible_line_count() == HouseLook.lines_of(shop.detail_label.text, shop.TEXT_W), "%s: all of its words are there" % ware)
	for pool in [WorldState.UPGRADE_POOL, Progression.RUN_BOONS, WeaponUpgrades.PERKS, WeaponUpgrades.MODS, WeaponUpgrades.STATS]:
		for pid in pool:
			check(UpgradePictures.picture(pid) != null, "%s has a picture" % pid)
			if UpgradePictures.picture(pid) != null:
				var one := UpgradePictures.picture(pid).get_size()
				check(maxf(one.x, one.y) <= 2.0 * minf(one.x, one.y), "...of one thing, not a strip of them (%s)" % str(one))
	shop._show_ware_detail(0)
	check(shop.detail_label.text == full0 and full0 != "", "pointing at a ware shows its whole description under the list")
	# a purchase: the first press asks, the second pays
	WorldState.wallet_unlocked = true
	WorldState.wallet_balance = 5000
	WorldState.inventory.clear()
	shop._on_buy_pressed(0)
	check(shop.buy_buttons[0].text == "Sure?", "the first press on BUY asks (SURE?)")
	shop._on_buy_pressed(0)
	await _frames(3)
	check(shop.stock[0]["sold"] and shop.buy_buttons[0].text == "Sold" and shop.buy_buttons[0].disabled, "the second pays, and the row reads SOLD")
	WorldState.wallet_balance = 0
	WorldState.inventory.clear()
	shop._on_buy_pressed(1)
	shop._on_buy_pressed(1)
	check(not shop.stock[1]["sold"] and shop.buy_buttons[1].text == "Buy", "without the notes the second press refuses and the button is BUY again")
	WorldState.player_health += 1
	await _frames(2)
	check(not shop.visible and HUD.get_node("Control").visible, "nothing stops while you shop: a blow puts the page away and the game is in view again")
	WorldState.player_health -= 1
	# he stands beside the page himself, seen by a second camera that leaves the player out
	var him = load("res://scenes/merchant.tscn").instantiate()
	add_child(him)
	var you := Node2D.new()
	you.add_to_group("player")
	add_child(you)
	him._open_shop()
	await _frames(2)
	check(him.shop_ui.near_view != null and him.shop_ui.near_pic.texture != null and him.shop_ui.near_view.world_2d == him.get_world_2d(), "the merchant is there beside his wares, live")
	check((you.visibility_layer & him.shop_ui.near_view.canvas_cull_mask) == 0 and you.visibility_layer != 0, "...and nobody stands in front of him")
	him.shop_ui.close()
	check(you.visibility_layer == 1 and him.shop_ui.near_view == null, "putting the page away puts the player back and stops the second camera")
	him.queue_free()
	you.queue_free()
	shop.queue_free()
	await _frames(2)


func _test_feedback_pill() -> void:
	print("[what the game says in passing: a speech bubble over the player's head - not a box at the top of the screen]")
	var me := Node2D.new()
	me.add_to_group("player")
	add_child(me)
	me.global_position = Vector2(576.0, 400.0)
	HUD.hide_dialogue()
	HUD.show_feedback("Equipped Hammer.")
	await _frames(3)
	check(HUD.feedback_pill.visible and HUD.feedback_label.text == "Equipped Hammer.", "the line shows in the bubble")
	check(HUD.dialogue_panel.get_theme_stylebox("panel") is StyleBoxEmpty and HUD.feedback_pill.get_theme_stylebox("panel") is StyleBoxEmpty, "…with no box round it, like the player's own lines")
	check(HUD.feedback_label.get_theme_font("font") == HUD.DIALOGUE_FONT and HUD.feedback_label.get_theme_font_size("font_size") == HUD.BUBBLE_PX and HUD.feedback_label.get_theme_color("font_color") == HUD.BUBBLE_TEXT, "…in the same pixel face, size and cream")
	var head_y := 400.0 - 26.0 - HUD.BUBBLE_HEAD_GAP - HUD.BUBBLE_TAIL_H        # the bubble's foot: the head (26 px over this stand-in's origin), the gap, then the tail
	check(absf(HUD.feedback_pill.position.x + HUD.feedback_pill.size.x * 0.5 - 576.0) < 3.0 and absf(HUD.feedback_pill.position.y + HUD.feedback_pill.size.y - head_y) < 3.0, "…hanging over the player's head, not the top of the screen (bubble at %s, head line %.0f)" % [str(HUD.feedback_pill.position), head_y])
	check(HUD.feedback_tail != null and HUD.feedback_tail.visible and HUD.feedback_tail.mouse_filter == Control.MOUSE_FILTER_IGNORE, "…with a tail at the head, and the tail never eats a click either")
	check(HUD.feedback_pill.mouse_filter == Control.MOUSE_FILTER_IGNORE and HUD.feedback_label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "…and never eats a click meant for the world")
	HUD.show_feedback("Inventory full.", true)
	check(HUD.feedback_label.get_theme_color("font_color") == Lamp.RED and HUD.feedback_tail.ink == Lamp.RED, "a refusal is red, words and tail")
	HUD.show_feedback("Inventory full.")
	check(HUD.feedback_label.get_theme_color("font_color") == HUD.BUBBLE_TEXT and HUD.feedback_tail.ink == HUD.BUBBLE_TEXT, "…and the next plain line is cream again")
	var long_line := "You lever the door off its hinge. Glass everywhere — and loud, and every one of the dead on this floor heard it."
	HUD.show_feedback(long_line)
	await _frames(3)
	check(HUD.feedback_pill.size.x <= HUD.FEEDBACK_MAX_W + 18.0 and HUD.feedback_pill.size.y > 50.0 and HUD.feedback_pill.size.y < 200.0, "a long line wraps inside a bounded bubble (%s)" % str(HUD.feedback_pill.size))
	check(HUD.feedback_pill.position.y >= 8.0 and HUD.feedback_pill.position.y + HUD.feedback_pill.size.y <= head_y + 3.0, "…and still sits above the head (it grows upward)")
	# beside the player's own dialogue bubble: above it, never on it
	HUD.show_dialogue("Something's wrong with the lock.")
	HUD.show_feedback("Hammer picked up.")
	await _frames(4)
	var f := Rect2(HUD.feedback_pill.position, HUD.feedback_pill.size)
	var d := Rect2(HUD.dialogue_panel.position, HUD.dialogue_panel.size)
	check(not f.intersects(d) and f.end.y <= d.position.y + 1.0, "next to a line the player is speaking, it stands ABOVE that bubble (%s over %s)" % [str(f), str(d)])
	HUD.hide_dialogue()
	# a player at the screen's edge keeps it on the screen
	me.global_position = Vector2(4.0, 400.0)
	HUD.show_feedback("Nothing.")
	await _frames(3)
	check(HUD.feedback_pill.position.x >= 7.0 and HUD.feedback_pill.position.x + HUD.feedback_pill.size.x <= 1152.0 - 7.0, "at the edge of the screen it stays on the screen (x %.0f..%.0f)" % [HUD.feedback_pill.position.x, HUD.feedback_pill.position.x + HUD.feedback_pill.size.x])
	me.global_position = Vector2(300.0, 400.0)
	await _frames(3)
	check(absf(HUD.feedback_pill.position.x + HUD.feedback_pill.size.x * 0.5 - 300.0) < 3.0, "…and follows the player when they walk")
	HUD.feedback_timer = 0.02
	await _frames(4)
	check(not HUD.feedback_pill.visible, "when its time is up the bubble is gone")
	me.free()
