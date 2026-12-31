extends Node

# THE PER-KIND TABLE EQUALS THE SCRIPTS (round 55a, step 2 of docs/ENEMY_AI_TABLE.md). `data/enemy_kinds.json` was written from the numbers the creatures carry today; this suite instantiates every kind and compares,
# so a row that drifts from its creature (or a creature changed without its row) fails here. The literals below are written out ON PURPOSE (not read from the table): a table edited to match a changed script would otherwise
# pass its own check.
# Run: godot --headless res://tests/enemy_kinds_test.tscn

var failures: int = 0

# kind: [speed, detection_range, attack_range, attack_damage, attack_wind, attack_rest (the pause after its own blow; 0 = a plant, which takes no turns: enemy_crowd.gd "TAKING TURNS")]
const WANT := {
	"standard": [40.0, 100.0, 30.0, 1, 0.8, 0.7], "big": [25.0, 130.0, 50.0, 2, 1.2, 0.6], "crawler": [26.0, 130.0, 30.0, 2, 0.8, 0.8], "crawler_half": [62.0, 150.0, 30.0, 1, 0.5, 0.6],
	"flyer": [56.0, 220.0, 34.0, 1, 0.8, 0.7], "longarm": [24.0, 190.0, 151.0, 1, 1.09, 0.6], "spitter": [30.0, 320.0, 300.0, 1, 0.8, 0.0], "bulb": [0.0, 300.0, 200.0, 1, 1.0, 0.0],
	"overgrown": [28.0, 70.0, 30.0, 2, 1.0, 0.8], "rotten": [32.0, 100.0, 30.0, 2, 0.9, 0.8], "crawler_rotten": [21.0, 130.0, 30.0, 2, 0.8, 0.8],
}


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== enemy kinds table test ===")
	await get_tree().process_frame
	WorldState.new_game()
	WorldState.current_floor = 12
	check(EnemyTraits.kinds().size() == WANT.size(), "the table holds exactly the %d kinds (%d)" % [WANT.size(), EnemyTraits.kinds().size()])
	check(not EnemyTraits.has_kind("zzz") and EnemyTraits.value("zzz", "speed", -7) == -7, "an unknown kind reads as the fallback")
	var traited: Array = []
	for k in EnemyTraits.kinds():
		if not EnemyTraits.value(k, "traits", []).is_empty():
			traited.append(k)
	check(not traited.has("bulb") and traited.size() == WANT.size() - 1, "every kind but the rooted Bulb carries a trait (%s)" % str(traited))
	check(EnemyTraits.value("standard", "traits") == ["fire_sense", "swing_round", "long_way"] and EnemyTraits.value("big", "traits") == ["fire_sense", "swing_round"], "the Servant has fire_sense and both flanks, the Deep fire_sense and the swing round")
	for kind in WANT:
		var w: Array = WANT[kind]
		check(EnemyTraits.has_kind(kind), "%s has a row" % kind)
		check(is_equal_approx(float(EnemyTraits.value(kind, "speed", -1.0)), w[0]), "%s: the row's speed is %s" % [kind, w[0]])
		check(is_equal_approx(float(EnemyTraits.value(kind, "detection_range", -1.0)), w[1]), "%s: the row's detection_range is %s" % [kind, w[1]])
		check(is_equal_approx(float(EnemyTraits.value(kind, "attack_range", -1.0)), w[2]), "%s: the row's attack_range is %s" % [kind, w[2]])
		check(int(EnemyTraits.value(kind, "attack_damage", -1)) == w[3], "%s: the row's attack_damage is %s" % [kind, w[3]])
		check(is_equal_approx(float(EnemyTraits.value(kind, "attack_wind", -1.0)), w[4]), "%s: the row's attack_wind is %s" % [kind, w[4]])
		check(is_equal_approx(float(EnemyTraits.value(kind, "attack_rest", -1.0)), w[5]), "%s: the row's attack_rest is %s" % [kind, w[5]])
		check(load(str(EnemyTraits.value(kind, "script", ""))) != null, "%s: the row's script loads" % kind)
		# ...and the live creature agrees with the literals (the rows are proved against the game, not against themselves).
		var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
		add_child(z)
		await get_tree().process_frame
		if kind != "flyer":                                                 # (the Seam's SPEED lurches every frame around its BASE_SPEED)
			check(is_equal_approx(float(z.get("SPEED")), w[0]), "%s: the creature's SPEED is %s (%s)" % [kind, w[0], z.get("SPEED")])
		else:
			check(is_equal_approx(float(z.get_script().get_script_constant_map().get("BASE_SPEED", -1.0)), w[0]), "flyer: BASE_SPEED is %s" % w[0])
		check(is_equal_approx(float(z.get("DETECTION_RANGE")), w[1]), "%s: the creature's DETECTION_RANGE is %s (%s)" % [kind, w[1], z.get("DETECTION_RANGE")])
		check(is_equal_approx(float(z.get("ATTACK_RANGE")), w[2]), "%s: the creature's ATTACK_RANGE is %s (%s)" % [kind, w[2], z.get("ATTACK_RANGE")])
		check(int(z.get("ATTACK_DAMAGE")) == w[3], "%s: the creature's ATTACK_DAMAGE is %s (%s)" % [kind, w[3], z.get("ATTACK_DAMAGE")])
		check(is_equal_approx(float(z.get("ATTACK_WIND")), w[4]), "%s: the creature's ATTACK_WIND is %s (%s)" % [kind, w[4], z.get("ATTACK_WIND")])
		check(is_equal_approx(float(z.get("BLOW_REST")), w[5]) and z.keeps_turn() == (w[5] > 0.0), "%s: the creature's BLOW_REST is %s (%s), and it %s" % [kind, w[5], z.get("BLOW_REST"), "takes turns" if w[5] > 0.0 else "takes none"])
		z.queue_free()
		await get_tree().process_frame
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)
