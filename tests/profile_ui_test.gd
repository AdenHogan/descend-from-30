extends Node

# The profile-select LAYOUT is a real scene, so an art pass can restyle it
# freely. This guards the contract the script relies on: the nodes it fills in
# must exist under the names it looks for.
# Run:  godot --headless res://tests/profile_ui_test.tscn

var fails := 0

func chk(c: bool, m: String) -> void:
	print(("  PASS  " if c else "  FAIL  ") + m)
	if not c:
		fails += 1

func _ready() -> void:
	print("=== profile select scene ===")
	var s = load("res://scenes/profile_select.tscn").instantiate()
	chk(s != null, "profile_select.tscn loads")
	# Left navigation column carries the heading and every action.
	for nav in ["Nav/Heading", "Nav/Subheading", "Nav/ContinueButton",
			"Nav/NewGameButton", "Nav/DeleteButton", "Nav/BackButton", "Nav/Hint"]:
		chk(s.get_node_or_null(nav) != null, "%s exists" % nav)
	# Cards stay clean: header, emblem, current run, stats.
	for slot in range(1, WorldState.SLOT_COUNT + 1):
		var root := "Slot%d" % slot
		chk(s.get_node_or_null(root) != null, "%s exists" % root)
		for child in ["SelectBorder", "Card", "Name", "Place", "RunName", "Playtime", "RunsMade", "RunsWon", "SelectButton", "MoneyIcon", "Money", "ScrapIcon", "Scrap",
				"Survivor1", "Survivor2", "Survivor3"]:
			chk(s.get_node_or_null("%s/%s" % [root, child]) != null,
				"%s/%s exists" % [root, child])
	# Nothing in the scene may swallow world clicks the way HUD labels once did.
	var stop := 0
	var stack: Array[Node] = [s]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Label or n is Panel or n is ColorRect:
			if n.mouse_filter == Control.MOUSE_FILTER_STOP:
				stop += 1
		for c in n.get_children():
			stack.append(c)
	chk(stop == 0, "no decorative control swallows clicks (%d)" % stop)
	# DOUBLE-CLICK A CARD TO PLAY IT. Every card must be wired for it, or the
	# shortcut silently works on some slots and not others.
	add_child(s)
	await get_tree().process_frame
	for slot in range(1, WorldState.SLOT_COUNT + 1):
		var btn = s.get_node_or_null("Slot%d/SelectButton" % slot)
		chk(btn != null and btn.gui_input.get_connections().size() > 0,
			"slot %d card listens for the double click" % slot)
	chk(s.has_method("slot_action"), "the card's action is decidable without launching")

	# THE SAFETY RULE: double-click may resume a save, never overwrite one.
	# Getting this backwards silently destroys a playthrough.
	for slot in range(1, WorldState.SLOT_COUNT + 1):
		WorldState.delete_slot(slot)
	chk(s.slot_action(1) == "new", "empty slot: double click starts a new game")
	WorldState.use_slot(1)
	WorldState.new_game()
	WorldState.save_game("res://scenes/hallway.tscn")
	chk(s.slot_action(1) == "continue",
		"slot with a save: double click RESUMES it, never overwrites (%s)" % s.slot_action(1))
	s._refresh()
	var me := WorldState.current_character()
	var place = s.get_node("Slot1/Place")
	chk(place.shown == {"floor": 30, "run": 1, "who": me} and place.has_node("World/Player") and place.has_node("World/FloorSigns"), "the picture: floor 30, in the morning, whoever is being played (%s)" % [place.shown])
	chk(s.get_node("Slot1/Survivor1").get_meta("state") == "alive" and s.get_node("Slot1/Survivor1").get_meta("who") == me, "their box is the one being played")
	chk(s.get_node("Slot1/Survivor2").get_meta("state") == "", "...and the next is still to come")
	chk(s.get_node("Slot1/RunsMade").text == "Descents Made: 1" and s.get_node("Slot1/RunsWon").text == "Descents Completed: 0", "the two counts by their names")
	# every word fits its place
	for l in ["Name", "RunName", "RunsMade", "RunsWon"]:
		var n: Label = s.get_node("Slot1/" + l)
		chk(n.get_theme_font("font").get_string_size(n.text + ("0" if l.begins_with("Runs") else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, n.get_theme_font_size("font_size")).x <= n.size.x, "%s fits" % l)
	# deep in the afternoon, the first one dead, scrap in hand
	WorldState.set_run_outcome(1, "dead")
	WorldState.current_run = 2
	WorldState.current_floor = 14
	WorldState.scrap = 37
	WorldState.save_game("res://scenes/building_floors.tscn")
	s._refresh()
	chk(place.shown["floor"] == 14 and place.shown["run"] == 2 and place.shown["who"] == WorldState.run_character(2), "floor 14 in the afternoon, the second of them (%s)" % [place.shown])
	chk(s.get_node("Slot1/Survivor1").get_meta("state") == "dead" and s.get_node("Slot1/Survivor2").get_meta("state") == "alive", "the first is struck through, the second is on")
	chk(s.get_node("Slot1/Scrap").text == "37", "the scrap is counted")
	# A SLOT FROM BEFORE ROUND 87: its small file has last time's three deaths and no cast, seed or scrap. The save itself knows better.
	var want: Dictionary = WorldState.slot_summary(1)
	var cfg := ConfigFile.new()
	cfg.load(WorldState.profile_path(1))
	for k in ["cast", "seed", "scrap"]:
		cfg.erase_section_key("resume", k)
	cfg.set_value("resume", "survivors", ["dead", "dead", "dead"])
	cfg.set_value("stats", "run_outcomes", ["dead", "dead", "dead"])
	cfg.save(WorldState.profile_path(1))
	var got: Dictionary = WorldState.slot_summary(1)
	chk(got["survivors"] == ["dead", "alive", ""] and got["cast"] == want["cast"] and got["seed"] == want["seed"] and got["scrap"] == 37, "an old slot is read right (%s, %s)" % [got["survivors"], got["cast"]])
	WorldState.use_slot(1)
	WorldState.load_game()
	chk(WorldState.run_outcomes == ["dead", "", ""], "...and playing it puts it right for good (%s)" % [WorldState.run_outcomes])
	WorldState.run_outcomes = ["dead", "dead", "dead"]
	WorldState.new_game()
	chk(WorldState.slot_summary(1)["survivors"] == ["alive", "", ""], "a new game starts with nobody dead (%s)" % [WorldState.slot_summary(1)["survivors"]])
	s._refresh()
	chk(not String(s.get_node("Slot1/Money").text).contains("$"), "no dollars in Britain")
	WorldState.delete_slot(1)
	s.get_parent().remove_child(s)

	# Playtime formatting is what the card shows for time played.
	chk(WorldState.format_playtime(5064.0) == "01:24:24",
		"playtime formats as HH:MM:SS (%s)" % WorldState.format_playtime(5064.0))
	s.free()
	print("=== %s (%d failures) ===" % ["ALL PASSED" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)
