extends Node

# The health portrait is a clickable BUTTON that opens a CHARACTER PROFILE panel (lore, with
# an NPC-stories tab). This locks the wiring: the portrait captures input + has the outline
# material, hover toggles the rim on/off, and open/close shows the panel for the RUN's current
# character and pauses/unpauses the tree. The LOOK (shimmer, bounce) needs an in-editor check.
# Run: godot --headless res://tests/character_panel_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


const CharPanel := preload("res://scripts/character_panel.gd")


func _ready() -> void:
	print("=== character panel test ===")
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep running even while open() pauses the tree
	await get_tree().process_frame
	WorldState.new_game()
	HUD.update_portrait(0)                     # ensure portraits + button are set up

	# 1. Portrait is a live button.
	check(HUD.portrait.mouse_filter == Control.MOUSE_FILTER_STOP, "portrait captures mouse input")
	check(HUD._portrait_outline_mat != null and HUD.portrait.material == HUD._portrait_outline_mat,
		"portrait carries the outline shader material")

	# 2. Hover toggles the rim.
	HUD._set_portrait_hover(true)
	check(float(HUD._portrait_outline_mat.get_shader_parameter("on")) > 0.5, "hover turns the rim ON")
	check(HUD._portrait_bounce != null and HUD._portrait_bounce.is_valid(), "hover starts the bounce tween")
	HUD._set_portrait_hover(false)
	check(float(HUD._portrait_outline_mat.get_shader_parameter("on")) < 0.5, "un-hover turns the rim OFF")
	check(HUD.portrait.scale == Vector2.ONE, "un-hover resets the bounce scale")

	# 3. Opening the panel shows it for the current character and pauses the tree.
	check(HUD.character_panel != null, "character panel exists")
	check(not HUD.character_panel.visible, "panel starts hidden")
	var was_paused := get_tree().paused
	HUD.open_character_panel()
	check(HUD.character_panel.visible, "click opens the panel")
	check(get_tree().paused, "opening the profile pauses the game")
	var cid: String = WorldState.current_character()
	var expected: String = WorldState.character_display_name(cid)
	var said := _said(HUD.character_panel)
	check(expected in said, "the first page has the character's name from the ONE name source (%s in %s)" % [expected, str(said)])
	check(not HUD.character_panel.CHAR_LORE.get(cid, {}).has("name"), "the journal keeps no second copy of the name")
	var sub: String = str(HUD.character_panel.CHAR_LORE[cid]["subtitle"]).to_lower()
	check(not ("morning" in sub or "afternoon" in sub or "night" in sub), "the subtitle never claims a time of day (the cast is random per run)")
	check("%d / %d" % [roundi(WorldState.stamina), roundi(WorldState.get_max_stamina())] in said and WorldState.health_word() in said, "health in words, stamina out of its most")
	check(HUD.character_panel.face(cid) != null, "the photograph has a face")
	check(JournalBook.TABS == ["You", "Quests", "Map", "Codex"], "four tabs")
	_test_you()
	_test_codex()
	_test_map()
	_test_learned()
	await _test_map_page()

	# 4. Closing restores the prior pause state.
	HUD.character_panel.close()
	check(not HUD.character_panel.visible, "close hides the panel")
	check(get_tree().paused == was_paused, "closing restores the prior pause state")

	# 5. The panel re-reads the character when the run's cast changes.
	cid = WorldState.current_character()
	expected = WorldState.character_display_name(cid)
	var advanced := false
	for i in range(3):
		if WorldState.advance_run():
			break
		if WorldState.current_character() != cid:
			advanced = true
			break
	check(advanced, "(a run with somebody else)")
	HUD.open_character_panel()
	check(WorldState.character_display_name(WorldState.current_character()) in _said(HUD.character_panel), "the next character's name is on the page")
	check(not CharPanel.chronicle_lines().is_empty() and str(CharPanel.chronicle_lines()[0][0]).begins_with(expected), "...and what became of the one before (%s)" % str(CharPanel.chronicle_lines()))
	HUD.character_panel.close()

	# 6. ESC with the journal open closes the JOURNAL — it must not open the pause menu on top
	#    (whose Resume would then unpause the game behind a still-open journal).
	HUD.visible = true
	get_tree().paused = false
	HUD.open_character_panel()
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	Game._input(esc)
	check(not HUD.character_panel.visible, "ESC closes the journal")
	check(not PauseMenu.visible, "ESC over the journal does NOT open the pause menu")
	check(not get_tree().paused, "the game is left unpaused, not stuck behind a menu")

	await _test_book()

	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _test_codex() -> void:
	print("[item codex]")
	var cp = HUD.character_panel
	cp._pick_tab(cp.CODEX)
	var seen: Dictionary = {}
	var rows := 0
	for turn in 10:
		for s in cp.book.spots:
			if str(s["id"]).begins_with("i:"):
				rows += 1
				seen[str(s["id"]).substr(2)] = true
		var was: int = cp.codex_page
		cp._turn(1)
		if cp.codex_page == was:
			break
	check(rows == ItemData.items.size() and seen.size() == rows, "turning the pages shows every item exactly once (%d / %d)" % [rows, ItemData.items.size()])
	check(CharPanel.codex_items().size() == rows, "...as many as the codex holds")
	# every durability line is DERIVED from the real data
	var bad: Array = []
	for id in ItemData.items:
		var d: Dictionary = ItemData.items[id]
		var line: String = ItemCodex.durability_line(d)
		var max_d: int = int(d.get("max_durability", -1))
		if max_d > 1 and not ItemCodex.is_gun(d) and not line.begins_with("%d uses" % max_d):
			bad.append(id)
		if line == "" or ItemCodex.wear_text(d) == "":
			bad.append(id)
	check(bad.is_empty(), "every item has a durability line + a wear rule, numbers from the item data %s" % str(bad))
	var hammer: Dictionary = ItemData.items["002"]
	check(ItemCodex.durability_line(hammer) == "%d uses" % int(hammer["max_durability"]), "hammer: %s" % ItemCodex.durability_line(hammer))
	check(ItemCodex.wear_text(hammer).contains("swing") and ItemCodex.wear_text(hammer).contains("barricade"), "a forcing weapon's rule names swings + barricades")
	check(ItemCodex.BARRICADE_COST == load("res://scripts/door.gd").BARRICADE_DURABILITY_COST, "the codex's barricade cost is the game's (%d)" % ItemCodex.BARRICADE_COST)
	var knife: Dictionary = ItemData.items["001"]
	check(not ItemCodex.wear_text(knife).contains("barricade"), "a weapon that can't force doesn't claim to")
	var gun: Dictionary = ItemData.items["004"]
	check(ItemCodex.durability_line(gun).contains("wear marks") and ItemCodex.wear_text(gun).contains(str(ItemInstance.GUN_SHOTS_PER_MARK)), "gun: marks + rounds per mark (%s)" % ItemCodex.durability_line(gun))
	check(ItemCodex.durability_line(ItemData.items["006"]) == "Single use" and ItemCodex.ending_text(ItemData.items["006"]).begins_with("Gone"), "bandages: single use, gone when used")
	check(ItemCodex.ending_text(hammer).contains("BROKEN") and ItemCodex.ending_text(hammer).contains("Toolbox"), "a weapon that runs out stays broken and repairable")
	check(ItemCodex.durability_line(ItemData.items["019"]) == "2 uses" and ItemCodex.wear_text(ItemData.items["019"]).contains("repair"), "toolbox: 2 uses, one per repair (%s)" % ItemCodex.durability_line(ItemData.items["019"]))
	var sd: Dictionary = ItemData.items["034"]
	check(ItemCodex.durability_line(sd) == "5 uses" and ItemCodex.wear_text(sd).contains("forced"), "screwdriver: 5 uses, one per forcing")
	var sections: Array = ItemCodex.sections()
	var total := 0
	for sec in sections:
		total += sec["items"].size()
	check(total == ItemData.items.size() and sections.size() >= 5, "sections cover every item (%d sections)" % sections.size())
	# DISCOVERY: unfound items read "???" until they are held / looted (profile state).
	WorldState.codex_seen = {}
	var page_of := func(id: String) -> Array:
		cp._pick_tab(cp.CODEX)
		cp.codex_page = CharPanel.codex_items().map(func(it): return it["id"]).find(id) / cp.PER_PAGE
		cp.item_on = id
		cp._write()
		return _said(cp)
	var hid: Array = page_of.call("002")
	check("Not found yet" in hid and not "Hammer" in hid and not "Damage" in hid, "an unfound item is a drawing with no name and no numbers (%s)" % str(hid))
	check(ItemCodex.found_counts()[0] == 0 and ItemCodex.found_counts()[1] == ItemData.items.size(), "nothing found yet: 0 of %d" % ItemData.items.size())
	WorldState.note_item_seen("not_an_item")
	check(ItemCodex.found_counts()[0] == 0, "an unknown id never counts")
	WorldState.inventory.clear()
	check(WorldState.add_to_inventory("002"), "the hammer goes in the pack")
	check(WorldState.item_discovered("002"), "picking an item up discovers it")
	var now: Array = page_of.call("002")
	check("Hammer" in now and "Damage" in now and not "Not found yet" in now, "a found item says its name and its numbers (%s)" % str(now))
	check("Not found yet" in page_of.call("001"), "the knife, never found, is still a drawing")
	page_of.call("002")
	cp._on_pressed("more")
	check(str(ItemData.items["002"]["description"]) in _said(cp), "'Read more' has the long words")
	cp._on_pressed("back")
	check("Damage" in _said(cp), "...and 'Back' puts them away")
	check(ItemCodex.found_counts()[0] == 1, "tally reads 1 found")
	var cfg := ConfigFile.new()
	check(cfg.load(WorldState.profile_path()) == OK and "002" in Array(cfg.get_value("codex", "seen", [])), "discovery is written to the profile")
	WorldState.codex_seen = {}
	WorldState.load_profile()
	check(WorldState.item_discovered("002"), "discovery survives a profile reload")
	WorldState.codex_seen = {}
	WorldState.inventory.clear()
	WorldState.save_profile()


## What the page "You" says is what the game applies: every trait of every character has its two words, its picture and the right sign.
func _test_you() -> void:
	print("[you]")
	for cid in WorldState.CHARACTERS:
		var t: Dictionary = WorldState.character_traits(cid)
		var got: Array = CharPanel.traits(cid)
		check(got.size() == t.get("mods", {}).size() + t.get("flags", []).size() and got.size() <= 6, "%s: every trait is on the page (%s)" % [cid, str(got)])
		for g in got:
			check(UpgradePictures.picture(CharPanel.TRAITS[g[0]][1]) != null, "%s: %s has a picture" % [cid, g[0]])
		check(got.filter(func(g): return not g[3]).size() == t.get("flaws", []).size(), "%s: as many bad ones as the traits have flaws" % cid)
	var hammer := ItemInstance.new()
	hammer.setup("002")
	var plain := CharPanel.in_your_hands(hammer)[0]["text"] as String
	WorldState.active_upgrades.append("U_melee_m")
	check(int(CharPanel.in_your_hands(hammer)[0]["text"]) == int(plain) + 2, "the weapon's damage counts the upgrades in (%s)" % plain)
	WorldState.active_upgrades.erase("U_melee_m")


# The journal is an open BOOK (round 95).
func _test_book() -> void:
	print("[journal book]")
	var cp = HUD.character_panel
	get_tree().paused = false
	cp.open()
	var book: JournalBook = cp.book
	check(not HUD.get_node("Control").visible, "the HUD steps back while the book is open")
	# the owner: "codex clips over the middle and onto the right page"
	for i in JournalBook.TABS.size():
		var r := JournalBook.tab_rect(i)
		check(r.position.x > JournalBook.SPINE - JournalBook.PW and r.end.x < JournalBook.SPINE - 20.0, "the tab %s lies over the left leaf (%s)" % [JournalBook.TABS[i], str(r)])
		_click(book, r.get_center())
		check(cp.page == i, "a click on %s opens it" % JournalBook.TABS[i])
	# a leaf's own px and the screen's are each other's inverse, bow and all
	for side in 2:
		for p in [Vector2(20, 30), Vector2(264, 260), Vector2(500, 500)]:
			var back := JournalBook.to_leaf(JournalBook.to_screen(side, p))
			check(back[0] == side and (back[1] as Vector2).distance_to(p) < 0.01, "where a finger lands is where it is drawn (%s -> %s)" % [str(p), str(back)])
	# every word is on its leaf, whoever is playing and however long the page
	var was: int = WorldState.cast_seed
	for cid in WorldState.CHARACTERS:
		for k in 300:
			WorldState.cast_seed = k
			if WorldState.current_character() == cid:
				break
		for pg in 4:
			cp._pick_tab(pg)
			for deep in [false, true]:
				cp.more = deep
				cp._write()
				for side in 2:
					for n in book.leaf[side].get_children():
						if n is Label:
							var r := Rect2(n.position, n.get_combined_minimum_size())
							if not Rect2(40, 0, 452, 536).encloses(r):
								check(false, "%s, page %d: '%s' is off its leaf (%s)" % [cid, pg, n.text, str(r)])
	WorldState.cast_seed = was
	check(true, "(every word of every page measured)")
	# the arrows, the pages and the way out
	cp._pick_tab(cp.YOU)
	_press(cp, "ui_page_down")
	check(cp.page == cp.QUESTS, "RB turns to the next tab")
	_press(cp, "ui_page_up")
	_press(cp, "ui_page_up")
	check(cp.page == cp.CODEX, "...and LB goes round")
	var first: String = cp.item_on
	_press(cp, "ui_right")
	_press(cp, "ui_right")
	check(cp.item_on != first, "the arrows walk the codex (%s -> %s)" % [first, cp.item_on])
	_click(book, JournalBook.CLOSE.get_center())
	check(not cp.visible and HUD.get_node("Control").visible and not get_tree().paused, "'Close' closes it, and the HUD and the game come back")


func _click(book: JournalBook, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	book._gui_input(e)


func _press(cp, action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	cp._unhandled_input(e)


## Every word on both leaves.
func _said(cp) -> Array:
	var out := []
	for l in cp.book.leaf:
		for n in l.get_children():
			if n is Label:
				out.append(n.text)
	return out


## The journal's MAP (owner round 48i): a scrollable page of the building, a row per floor, drawn from what the player has SEEN. `BuildingMap.row_model`
## is the deciding half (pure: reads the world's memory), so these checks prove what the map says; the drawing is judged by eye.
func _test_map() -> void:
	print("[the journal map: what has been seen, floor by floor]")
	WorldState.new_game()
	WorldState.master_seed = 4242
	# five floors a leaf, ten to the open book: every floor can be turned to, and the one you are on is on the page it opens at
	var can := {}
	var top := 30
	for turn in 12:
		for side in 2:
			for s in BuildingMap.spots(top, side):
				can[int(str(s["id"]).get_slice(":", 0))] = true
		top = BuildingMap.turned(top, 1)
	check(can.size() == 31 and top == 9, "turning the pages down shows all 30 floors and the lobby (%d, ending at %d)" % [can.size(), top])
	for turn in 12:
		top = BuildingMap.turned(top, -1)
	check(top == 30, "...and back up to the top")
	for f in range(0, 31):
		var t0 := BuildingMap.page_for(f)
		check(f <= t0 and f > t0 - 10 and (t0 % 5 == 0 or t0 == 9), "floor %d is on the page it opens at (%d)" % [f, t0])
	# fog: a floor never visited says nothing
	var fog: Dictionary = BuildingMap.row_model(12)
	check(not fog["visited"] and fog["doors"].is_empty() and fog["stairs"].is_empty() and fog["fire"].is_empty() and fog["dead"].is_empty(), "an unvisited floor is fog and nothing else")
	# a visited floor shows its five doors, its stairs (the way down on the side stair_down_side says), the lift
	WorldState.visited_floors["22"] = true
	var m: Dictionary = BuildingMap.row_model(22)
	check(m["visited"] and m["doors"].size() == 5 and m["stairs"].size() == 2 and m["lift"], "a visited floor: five doors, two stairwells, the lift")
	var down_side: String = WorldState.stair_down_side(22)
	var down_ok := true
	for s in m["stairs"]:
		down_ok = down_ok and (bool(s["down"]) == (String(s["side"]) == down_side))
	check(down_ok, "the way down is marked on the side the building says (%s)" % down_side)
	# doors as they are SEEN
	WorldState.door_states["2204"] = WorldState.DoorState.BREACHED
	WorldState.door_states["2202"] = WorldState.DoorState.BARRICADED_FORCEABLE
	WorldState.door_states["2201"] = WorldState.DoorState.SHUT_LOCKED
	WorldState.map_entered["2203"] = true
	m = BuildingMap.row_model(22)
	var kinds := {}
	for d in m["doors"]:
		kinds[int(d["idx"])] = d["kind"]
	check(kinds[4] == BuildingMap.D_BREACH and kinds[2] == BuildingMap.D_BOARDED, "a breached door shows its hole, a barricaded one its boards (%s)" % str(kinds))
	check(kinds[3] == BuildingMap.D_IN, "a flat you have stood inside shows as been-in")
	check(kinds[1] == BuildingMap.D_SHUT, "a locked door looks like any shut door — the map doesn't know what you haven't tried")
	# the lobby / floor 30 end pieces
	WorldState.visited_floors["0"] = true
	WorldState.visited_floors["30"] = true
	check(BuildingMap.row_model(0)["exit"] and BuildingMap.row_model(0)["stairs"].size() == 1 and BuildingMap.row_model(30)["stairs"].size() == 1, "the lobby shows its street door, the top floor its one stairwell")
	check(BuildingMap.row_model(30)["doors"].size() == 5 and BuildingMap.row_model(0)["doors"].is_empty(), "five doors on 30, none in the lobby")
	# maintenance + merchant floors
	WorldState.visited_floors["15"] = true
	WorldState.visited_floors["22"] = true
	check(BuildingMap.row_model(15)["maintenance"] and BuildingMap.row_model(15)["merchant"] and not BuildingMap.row_model(22)["maintenance"] and not BuildingMap.row_model(22)["merchant"], "floor 15 shows the staff door and the merchant's lift; 22 neither (a maintenance floor is every third: 21 would have the staff door)")
	# a barricaded stair
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_BARRICADE
	var blocked := false
	for s in BuildingMap.row_model(22)["stairs"]:
		blocked = blocked or (bool(s["down"]) and bool(s["blocked"]))
	WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_NONE
	check(blocked, "a barricaded way down is crossed through")
	# fire, last seen
	var cells: Array = []
	for i in 26:
		cells.append(1 if i in [9, 10] else (2 if i == 8 else 0))
	WorldState.fire_cells[str(22) + ":" + str(WorldState.current_run)] = {"stage": 1, "cells": cells}
	m = BuildingMap.row_model(22)
	check(m["fire"].size() == 2 and m["spent"].size() == 1 and is_equal_approx(float(m["fire"][0]), 150.0 + 9.5 * 42.0), "burning cells and burnt-out cells are where the fire field puts them (%s / %s)" % [str(m["fire"]), str(m["spent"])])
	WorldState.fire_cells.erase(str(22) + ":" + str(WorldState.current_run))
	WorldState.fire_scars["22"] = 1
	m = BuildingMap.row_model(22)
	check(m["fire"].is_empty() and not m["spent"].is_empty() and float(m["spent"].back()) < 115.0 + 1120.0 / 3.0, "an earlier run's fire leaves soot over the third that burned")
	WorldState.fire_scars.erase("22")
	# the dead and the living, last seen
	var root := Node2D.new()
	add_child(root)
	for x in [300.0, 620.0]:
		var z := Node2D.new()
		z.position = Vector2(x, 400)
		z.set("is_dead", false)
		z.add_to_group("zombie")
		root.add_child(z)
	var gone := Node2D.new()
	gone.position = Vector2(900, 400)
	gone.set_script(load("res://tests/_dead_stub.gd"))
	gone.set("is_dead", true)                                  # a corpse: the stub defaults to alive
	gone.add_to_group("zombie")
	root.add_child(gone)
	var elsewhere := Node2D.new()
	elsewhere.position = Vector2(150, 400)
	elsewhere.add_to_group("zombie")
	add_child(elsewhere)
	var person := Node2D.new()
	person.position = Vector2(480, 400)
	person.add_to_group("survivor")
	root.add_child(person)
	WorldState.note_floor_sight(22, root)
	m = BuildingMap.row_model(22)
	check(m["dead"].size() == 2 and m["people"].size() == 1, "the live dead and the living under the floor are remembered; a body and another floor's zombie are not (%s / %s)" % [str(m["dead"]), str(m["people"])])
	check(WorldState.floors_enemy_seen.has("22"), "…and the floor counts as having shown the dead")
	for n in [root, elsewhere]:
		n.queue_free()
	# one of your own, fallen
	WorldState.player_corpses["1"] = {"floor": 22, "scene": "res://scenes/building_floors.tscn", "apartment_id": "", "x": 700.0, "y": 419.0, "feet": true, "notes": 0, "scrap": 0, "items": []}
	check(BuildingMap.row_model(22)["corpses"].size() == 1, "a fallen character's body is on its floor")
	WorldState.player_corpses.clear()
	# memory persists: a save keeps it, the time skip keeps it, a new game forgets it
	WorldState.save_game("res://scenes/hallway.tscn", false)
	WorldState.map_sights = {}
	WorldState.map_entered = {}
	WorldState.load_game()
	check(WorldState.map_sights.has("22") and WorldState.map_entered.has("2203"), "a save keeps the map's memory")
	WorldState.advance_run()
	check(WorldState.map_sights.has("22") and WorldState.map_entered.has("2203"), "the next character inherits the map (the building is the same building)")
	WorldState.delete_save()
	WorldState.new_game()
	check(WorldState.map_sights.is_empty() and WorldState.map_entered.is_empty(), "a new game starts with a blank map")


## What pointing at the map says (round 95; the owner: "information that the player has learned, like if they listened and heard monsters inside, or what loot might still be there").
func _test_learned() -> void:
	print("[what the map has learned]")
	WorldState.new_game()
	WorldState.visited_floors["22"] = true
	var said := func(f: int, what: String) -> String: return " / ".join(BuildingMap.learned(f, what)["lines"].map(func(l): return str(l[0])))
	check((said.call(22, "2203") == "Not been in yet." or WorldState.get_door_state("2203") != WorldState.DoorState.SHUT_LOCKED), "a flat nobody has tried says so (%s)" % said.call(22, "2203"))
	# heard through the door
	WorldState.note_heard("2203", {"category": "few", "count": 3})
	check(said.call(22, "2203").contains("Heard ") and BuildingMap.things_in("2203"), "what a listen heard is kept (%s)" % said.call(22, "2203"))
	WorldState.note_heard("2202", {"category": "none", "count": 0})
	check(said.call(22, "2202").contains("Heard nothing in there.") and not BuildingMap.things_in("2202"), "...and so is a silence")
	WorldState.note_heard("2201", {"category": "none", "count": 0, "event": "hider"})
	check(said.call(22, "2201").contains("Heard somebody in there.") and not said.call(22, "2201").contains("nothing"), "...and a neighbour (%s)" % said.call(22, "2201"))
	WorldState.note_heard("below:21", {"category": "many", "count": 6})
	check(said.call(21, "floor").contains("down there") and said.call(22, "down").contains("down there"), "the floor below, by its number and at the stairs (%s)" % said.call(21, "floor"))
	# stood in it: what is left
	WorldState.note_flat("2203", ["a", "b"], 1)
	check(said.call(22, "2203").ends_with("1 thing in there. / 2 places left to search."), "seeing a flat is newer than hearing it (%s)" % said.call(22, "2203"))
	WorldState.mark_anchor_searched("2203", "a")
	WorldState.set_anchor_item("2203", "a", "006")
	check(BuildingMap.learned(22, "2203")["items"] == ["006"] and said.call(22, "2203").contains("1 place left"), "what was found and left is shown (%s)" % str(BuildingMap.learned(22, "2203")))
	WorldState.clear_anchor_item("2203", "a")
	WorldState.mark_anchor_searched("2203", "b")
	check(said.call(22, "2203").contains("Nothing left to search.") and BuildingMap.learned(22, "2203")["items"].is_empty(), "...until it is taken")
	WorldState.add_world_drop("013", Vector2(400, 300), 22, {"scene": "res://scenes/room.tscn", "apartment_id": "2203"})
	check(BuildingMap.learned(22, "2203")["items"] == ["013"], "what was dropped in there is shown too")
	# kept by a save and by the next character, who is told it is old
	WorldState.save_game("res://scenes/hallway.tscn", false)
	WorldState.map_heard = {}
	WorldState.map_flats = {}
	WorldState.load_game()
	check(WorldState.map_heard.has("2202") and WorldState.map_flats.has("2203"), "a save keeps what was learned")
	WorldState.advance_run()
	check(said.call(22, "2202").contains("That was in the morning."), "the next character knows it was the morning's (%s)" % said.call(22, "2202"))
	WorldState.delete_save()
	WorldState.new_game()
	check(WorldState.map_heard.is_empty() and WorldState.map_flats.is_empty(), "a new game has learned nothing")


func _test_map_page() -> void:
	print("[the journal's Map tab: a scrolling page, opened on your floor]")
	WorldState.new_game()
	WorldState.current_floor = 12
	WorldState.visited_floors["12"] = true
	var cp = HUD.character_panel
	cp.close()                                                 # (the caller left it open: open() remembers the pause state it finds, and the caller's close() must restore ITS own)
	cp.open()
	cp._pick_tab(cp.MAP)
	check(not cp.book.spot("12:floor").is_empty() and cp.book.spot("30:floor").is_empty(), "the Map opens where floor 12 is, not at the top (top %d)" % cp.top)
	_press(cp, "ui_down")
	check(cp.book.lit == "12:floor" and "Floor 12" in cp.book.slip.get_meta("words"), "the first press of an arrow points at your own floor (%s)" % cp.book.lit)
	var door: Dictionary = cp.book.spot("12:1203")
	var e := InputEventMouseMotion.new()
	e.position = JournalBook.to_screen(door["side"], (door["rect"] as Rect2).get_center())
	cp.book._gui_input(e)
	check(cp.book.lit == "12:1203" and "Flat 1203" in cp.book.slip.get_meta("words"), "the mouse over a door brings up what is known of it (%s)" % str(cp.book.slip.get_meta("words")))
	for turn in 40:
		_press(cp, "ui_up")
	check(cp.top == 30, "walking up the map turns its pages (top %d)" % cp.top)
