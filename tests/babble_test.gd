extends Node

# THE NEIGHBOURS' VOICES (scripts/babble.gd, tools/cut_voices.py, docs/VOICES.md). A suite cannot hear: it reads what WOULD be said and that the speaker says it. Run: godot --headless res://tests/babble_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== babble test ===")
	_test_everybody()
	_test_the_plan()
	_test_every_line()
	await _test_aloud()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _test_everybody() -> void:
	print("[EVERYBODY HAS A VOICE]")
	var people: Dictionary = NeighbourRig.meta().get("people", {})
	var without: Array = []
	var same := {}
	for k in people:
		var w: Array = Babble.WHO.get(int(k), [])
		if w.is_empty() or not Babble.voices().has(w[0]):
			without.append(k)
		else:
			same[str(w)] = int(same.get(str(w), 0)) + 1
	check(people.size() >= 15 and without.is_empty(), "all %d people drawn have one (without: %s)" % [people.size(), without])
	check(same.values().max() == 1, "no two of them the same")
	var gone: Array = []
	for v in Babble.voices():
		for p in Babble.voices()[v]["pieces"]:
			if not ResourceLoader.exists("res://assets/audio/voices/%s.wav" % p["f"]):
				gone.append(p["f"])
	check(gone.is_empty(), "every piece in the table is a sound the game has (%s)" % str(gone))


func _test_the_plan() -> void:
	print("[A LINE BECOMES NOISES]")
	check(Babble.beats("anybody") == 4 and Babble.beats("help") == 1 and Babble.beats("please") == 1 and Babble.beats("little") == 2, "a word has its beats (%s)" % [["anybody", "help", "please", "little"].map(Babble.beats)])
	var short := Babble.plan("Help me.", 1)
	var long := Babble.plan("Keep your voice down, they hear everything.", 1)
	check(short.size() == 2 and long.size() > short.size() + 5, "a longer line is a longer noise (%d and %d)" % [short.size(), long.size()])
	check(Babble.plan("Help me.", 1) == short and Babble.plan("Help me.", 2) != short, "the same person says it the same way; somebody else does not")
	check(Babble.plan("(holding their breath)", 1).is_empty() and Babble.plan("...", 1).is_empty(), "a stage direction and a silence are not spoken")
	check(Babble.plan("(whispers) Help me.", 1).size() == 2, "…only what is outside the brackets")
	var said := Babble.plan("You came back for me.", 3)
	var asked := Babble.plan("You came back for me?", 3)
	check(asked[-1]["pitch"] > said[-1]["pitch"] * 1.1 and asked[-1]["pitch"] > asked[0]["pitch"], "a question goes up at the end (%.2f, not %.2f)" % [asked[-1]["pitch"], said[-1]["pitch"]])
	var loud := Babble.plan("Help me.", 1, "shout")
	check(loud[0]["db"] > short[0]["db"] + 4.0 and loud[0]["pitch"] > short[0]["pitch"], "a shout is louder and higher")
	check(Babble.plan("Ah! That really hurt!", 1, "hurt").size() == 1, "a blow gets one noise, not a sentence")
	var stop := Babble.plan("Go. Now.", 1)
	var run := Babble.plan("Go now.", 1)
	check(stop[1]["at"] > run[1]["at"] + 0.15, "a full stop is a breath")
	var twice := 0
	for i in range(1, long.size()):
		twice += int(long[i]["f"] == long[i - 1]["f"])
	check(twice == 0, "no noise twice running")
	var endless := Babble.plan("word ".repeat(200), 1)
	check(endless[-1]["at"] < Babble.LONGEST + 0.1, "however long the line, it tails off by %.1f s" % Babble.LONGEST)
	check(Babble.mood_of("rescue_call", "x") == "shout" and Babble.mood_of("peek", "x") == "quiet" and Babble.mood_of("greet", "Stay back!") == "shout" and Babble.mood_of("greet", "Stay behind me.") == "talk", "the moment sets the mood")


func _test_every_line() -> void:
	print("[EVERY LINE IN THE GAME]")
	var n := 0
	var dumb: Array = []
	for src in [Survivor.lines(), WorldState.resident_lines()]:
		for who in src:
			if not (src[who] is Dictionary):
				continue
			for moment in src[who]:
				if not (src[who][moment] is Array):
					continue
				for line in src[who][moment]:
					if not (line is String):
						continue
					n += 1
					var bare := RegEx.create_from_string("\\([^)]*\\)").sub(line, "", true)
					var words := RegEx.create_from_string("[A-Za-z]").search(bare) != null
					for look in [1, 2]:
						if Babble.plan(line, look, Babble.mood_of(moment, line)).is_empty() == words:
							dumb.append(line)
	check(n > 150 and dumb.is_empty(), "%d lines: each with words in it is spoken, each without is not (%s)" % [n, str(dumb.slice(0, 3))])


func _test_aloud() -> void:
	print("[ALOUD: the bubble and the voice are one thing]")
	WorldState.new_game()
	var rec := {"key": "t:1", "role": "hider", "floor": 12, "apt": "", "look": 4, "weapon": "", "ammo": 0, "gift": "", "gift_n": 0, "hp": 4, "max_hp": 4, "dead": false, "x": -1.0, "post": 600.0,
		"post_kind": "", "spot": 0.5, "met": 0, "aided": false, "calm": false, "gave": false, "quest": ""}
	var s := Survivor.spawn(self, rec, 419.0, 600.0)
	await get_tree().process_frame
	s.say_text("quest", "I thought nobody was coming for me.")
	var b: Babble = s.get_node_or_null(Babble.NAME)
	check(b != null and b.speaking(), "a survivor who says something is heard")
	var first := b._plan.duplicate()
	for i in 200:
		await get_tree().process_frame
		if b._i >= 3:
			break
	check(b._i >= 3 and b.stream != null and b.stream.resource_path.contains("w1_"), "piece after piece, in their own voice")
	s.say_text("quest", "Oh.")
	check(b == s.get_node(Babble.NAME) and b._plan != first and b._plan.size() == 1 and b._i == 0, "a new line cuts off the old one")
	s.say_text("quest", "(nods)")
	check(not b.speaking() and not b.playing, "…and a nod is silent")
	s.queue_free()
	await get_tree().process_frame
	WorldState.current_floor = 18
	var r = load("res://scripts/resident_npc.gd")
	check(FileAccess.get_file_as_string("res://scripts/resident_npc.gd").count("Babble.say(") == 1 and FileAccess.get_file_as_string("res://scripts/survivor.gd").count("Babble.say(") == 1 and r != null,
		"residents and survivors each speak from the one place that shows the bubble")
	await get_tree().process_frame
