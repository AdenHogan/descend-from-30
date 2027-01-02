extends Node

# STAMINA IS A RESOURCE (owner round 54c; docs/STAMINA.md): spent by running, walking at the combat pace, swinging, shoving and the dive roll; refilled ONLY by rest, items and - in the
# SCAVENGE stance, in the reserve at the bottom of the bar - the reserve refill. Run it to ZERO and the character COLLAPSES. This suite pins:
#   • the table of numbers (scripts/stamina_rules.gd) and each of the four characters' own (push / swing / run / reserve);
#   • what moving costs (a combat walk, a run), what is free (the scavenge walk, a crouch, god mode), and that nothing comes back above the line;
#   • the reserve refill: scavenge stance only, from the first frame, up to the line and no further;
#   • the SLIVER: a swing, a shove or a roll needs its cost + 1 and can never be what empties the bar (checked shove by shove);
#   • the COLLAPSE: zero by moving = down for the collapse time, no movement, no shove, no stance change, the things can still hurt; up in the scavenge stance with what refilled;
#   • the bar always holds the reserve and one shove; a max-stamina perk hands over the points it adds; dropping a load no longer refills the bar; an Ice Pack is 25 and is not burned at a full bar;
#   • a flat door's boards: a price for bare hands that a full reserve always pays, nothing with a tool, paid as the work is done and never twice;
#   • the upgrades (stage C): the agreed numbers of every stamina perk, the reserve and its cap, Easy Pace / Brace / Cold Hands / Soft Landing on the live getters, ADRENALINE (the surge's
#     clock: free running in the reserve for 10 s, a 60 s cooldown, every other cost unchanged), LAST GASP (the first collapse after a rest does not happen), the Ice Pack's data.
# Every character has its own numbers, so a live-player check reads the getters (a random cast deals any of the four); the table checks deal each of the four on purpose.
# Run: godot --headless res://tests/stamina_test.tscn

const K := StaminaRules.COST_SCALE      # the fairness dial: every price below is its base times this, so turning the dial does not touch this suite

var failures: int = 0
var p = null


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== stamina test ===")
	await _setup()
	_test_table()
	_test_characters()
	await _test_costs()
	await _test_free_movement()
	await _test_refill()
	await _test_sliver_and_shoves()
	await _test_collapse()
	await _test_bar_and_items()
	await _test_door_boards()
	await _test_upgrades()
	await _test_adrenaline()
	await _test_last_gasp()
	_test_ice_pack_data()
	WorldState.dev_ramp_override = -1
	Input.action_release("move_right")
	Input.action_release("sprint")
	p.queue_free()
	await get_tree().process_frame
	WorldState.god_mode = false
	WorldState.is_scavenge_mode = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _setup() -> void:
	WorldState.new_game()
	WorldState.god_mode = false
	WorldState.is_scavenge_mode = false
	WorldState.inventory.clear()
	p = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	p.global_position = Vector2(300, 386)
	for i in range(3):
		await get_tree().physics_frame


## Run the physics for `sec` seconds; returns the time that really passed.
func _run(sec: float) -> float:
	var t := 0.0
	while t < sec:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return t


## Start a fresh measurement: this much stamina, on their feet, back at the start of the corridor.
func _reset(stam: float) -> void:
	p.is_exhausted = false
	p.exhaust_timer = 0.0
	p.is_pushing = false
	p.push_timer = 0.0
	p.is_attacking = false
	WorldState.stamina = stam
	p.global_position = Vector2(300, 386)
	p.velocity = Vector2.ZERO


## Deal a playthrough whose first run is `cid` (the cast is a seeded draw), with no upgrades.
func _play_as(cid: String) -> void:
	WorldState.new_game()
	WorldState.god_mode = false
	WorldState.is_scavenge_mode = false
	WorldState.active_upgrades.clear()
	WorldState.permanent_perks.clear()                      # (the sandbox profile may keep perks from another suite: exact numbers need a bare character)
	WorldState.quest_upgrades.clear()
	for sd in range(1, 5000):
		WorldState.master_seed = sd
		if WorldState.run_character(1) == cid:
			break
	WorldState.current_run = 1
	WorldState.stamina = WorldState.get_max_stamina()
	_reset(WorldState.stamina)


func _near(a: float, b: float, tol: float = 0.02) -> bool:
	return absf(a - b) <= tol


func _test_table() -> void:
	print("[the table of numbers]")
	var R = StaminaRules
	check(R.BAR == 100.0 and R.RESERVE_LINE == 20.0 and R.PUSH_COST == 16.0 * K and R.SLIVER == 1.0, "a bar of 100, a reserve of 20, a shove of 16 x the dial, a sliver of 1")
	check(K == 0.5, "the fairness dial is at a half (owner 2026-12-26: a test; a turn of it is made on purpose, here and in docs/STAMINA.md)")
	check(is_equal_approx(5.0 / K * R.PUSH_COST + R.RESERVE_LINE, R.BAR), "ten shoves above the reserve: 10 x 8 + 20 = 100")
	check(R.swing_base("knife") == 7.0 * K and R.swing_base("sword") == 10.0 * K and R.swing_base("bat") == 13.0 * K and R.swing_base("?") == 10.0 * K, "a swing is 7 / 10 / 13 x the dial (knife / sword / bat)")
	check(R.swing_base("bat") < R.PUSH_COST and R.swing_base("knife") < R.swing_base("sword") and R.swing_base("sword") < R.swing_base("bat"), "every swing is under a shove, and a bigger weapon costs more")
	check(R.WALK_DRAIN == 1.0 * K and R.RUN_DRAIN == 3.0 * K and R.REFILL_RATE == 4.0 and R.COLLAPSE_TIME == 3.0, "walk 1, run 3 (x the dial); the refill 4 and the collapse 3 s are not scaled")
	check(is_equal_approx(R.RUN_DRAIN / 300.0 / (R.WALK_DRAIN / 150.0), 1.5), "per distance a run costs half as much again as a combat walk (300 px/s against 150)")
	check(R.COLLAPSE_TIME * R.REFILL_RATE < R.RESERVE_LINE, "a collapse refills about 12, under the line: they get up still inside the reserve")
	# the pure rules can FAIL
	check(R.can_pay(10.0, 9.0) and not R.can_pay(10.0, 10.0) and not R.can_pay(10.0, 9.5) and R.can_pay(10.0, 9.0 - 0.00001), "a payment needs its cost + a sliver: 10 pays 9, not 9.5, not 10")
	check(is_equal_approx(R.pay(10.0, 9.0), 1.0) and R.pay(3.0, 9.0) == 0.0, "paying leaves the sliver (and never goes under zero)")
	check(R.in_reserve(20.0, 20.0) and R.in_reserve(3.0, 20.0) and not R.in_reserve(20.5, 20.0), "the line itself is in the reserve")
	check(R.can_pay_above_reserve(40.0, 16.0, 20.0) and R.can_pay_above_reserve(36.0, 16.0, 20.0) and not R.can_pay_above_reserve(35.9, 16.0, 20.0) and not R.can_pay_above_reserve(20.0, 16.0, 20.0),
		"optional work is payable only from ABOVE the reserve (36 pays 16 and lands on the line; 35.9 does not)")
	check(R.refill(5.0, 20.0, 4.0, 1.0) == 9.0 and R.refill(19.0, 20.0, 4.0, 1.0) == 20.0 and R.refill(20.0, 20.0, 4.0, 1.0) == 20.0 and R.refill(60.0, 20.0, 4.0, 1.0) == 60.0,
		"the refill climbs to the line, stops on it, and does nothing above it")
	check(R.drain(5.0, 3.0, 1.0) == 2.0 and R.drain(1.0, 3.0, 1.0) == 0.0, "a drain never goes under zero")
	check(R.is_collapse(0.0) and not R.is_collapse(0.01), "only an empty bar is a collapse")
	check(R.payments(100.0, 16.0) == 6 and R.payments(20.0, 16.0) == 1 and R.payments(17.0, 16.0) == 1 and R.payments(16.9, 16.0) == 0, "payments counts the shoves a bar holds with the sliver rule (100 holds six)")


func _test_characters() -> void:
	print("[the four characters' numbers]")
	# cid: [push, bat swing, run (all before the dial), reserve line]
	var rows := {
		"blond_man": [12.0, 13.0 * 0.85, 3.0, 20.0],
		"blond_woman": [16.0, 13.0, 2.4, 36.0],
		"bald_man": [18.0, 13.0 * 0.70, 3.0, 20.0],
		"dark_woman": [16.0, 13.0, 2.0, 20.0],
	}
	for cid in rows.keys():
		_play_as(cid)
		var r: Array = rows[cid]
		var line: float = WorldState.get_reserve_line()
		var push: float = WorldState.push_cost()
		var n: int = StaminaRules.payments(line, push)
		var left: float = line - float(n) * push
		check(WorldState.current_character() == cid, "(setup) dealt %s" % cid)
		check(_near(push, r[0] * K) and _near(WorldState.swing_cost("bat"), r[1] * K) and _near(WorldState.get_run_drain(), r[2] * K) and _near(line, r[3]),
			"%s: shove %.1f, bat swing %.2f, run %.2f a second, reserve %.0f" % [cid, push, WorldState.swing_cost("bat"), WorldState.get_run_drain(), line])
		check(n == floori((r[3] - 1.0) / (r[0] * K)) and n >= 1 and left >= 1.0, "%s: %d emergency shove%s out of a full reserve, leaving %.0f" % [cid, n, "" if n == 1 else "s", left])
		check(StaminaRules.payments(WorldState.get_max_stamina(), push) == floori(99.0 / (r[0] * K)), "%s: %d shoves in a full bar of %.0f" % [cid, StaminaRules.payments(WorldState.get_max_stamina(), push), WorldState.get_max_stamina()])
		check(_near(WorldState.get_walk_drain(), 1.0 * K) and _near(WorldState.get_refill_rate(), 4.0) and _near(WorldState.get_collapse_time(), 3.0) and _near(WorldState.get_ice_points(), 25.0),
			"%s: a combat walk 1 x the dial, the refill 4, a collapse 3 s, an Ice Pack 25" % cid)
	_play_as("blond_woman")
	check(WorldState.has_trait_flag("exact_hearing") == false and WorldState.get_stamina_regen_mult() == 1.0, "(Vivianne's old +15 % regen is gone: the refill is the same 4 a second for all)")
	_play_as("bald_man")
	check(WorldState.has_trait_flag("exact_hearing"), "(the Super keeps his exact hearing)")


func _test_costs() -> void:
	print("[what moving costs]")
	_play_as("blond_man")
	WorldState.active_upgrades.clear()
	var run_rate: float = WorldState.get_run_drain()
	var walk_rate: float = WorldState.get_walk_drain()
	WorldState.is_scavenge_mode = false
	p.is_crouching = false
	_reset(WorldState.get_max_stamina())
	Input.action_press("move_right")
	Input.action_press("sprint")
	var s0: float = WorldState.stamina
	var t: float = await _run(1.0)
	var rate: float = (s0 - WorldState.stamina) / t
	Input.action_release("sprint")
	Input.action_release("move_right")
	check(p.velocity.x > 200.0 or WorldState.stamina < s0, "it really ran")
	check(absf(rate - run_rate) <= run_rate * 0.08, "a run drains %.2f a second (expected %.2f)" % [rate, run_rate])
	# a walk at the combat pace
	_reset(WorldState.get_max_stamina())
	Input.action_press("move_right")
	s0 = WorldState.stamina
	t = await _run(2.0)
	rate = (s0 - WorldState.stamina) / t
	var moved: float = p.global_position.x - 300.0
	Input.action_release("move_right")
	check(moved > 150.0, "it walked at the combat pace (%.0f px in %.1f s)" % [moved, t])
	check(absf(rate - walk_rate) <= walk_rate * 0.10, "a combat walk drains %.2f a second (expected %.2f)" % [rate, walk_rate])
	# nothing comes back while it walks, even in the reserve
	_reset(15.0)
	Input.action_press("move_right")
	var prev: float = WorldState.stamina
	var never_up := true
	var elapsed := 0.0
	while elapsed < 1.5:
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		if WorldState.stamina > prev + 0.001:
			never_up = false
		prev = WorldState.stamina
	Input.action_release("move_right")
	check(never_up and WorldState.stamina < 15.0, "no stamina comes back while it walks in combat mode (15 → %.2f)" % WorldState.stamina)


func _test_free_movement() -> void:
	print("[the slow walk, a crouch, a stand and god mode cost nothing - and nothing refills above the line]")
	var line: float = WorldState.get_reserve_line()
	WorldState.is_scavenge_mode = true
	p.is_crouching = false
	_reset(60.0)
	Input.action_press("move_right")
	await _run(2.0)
	Input.action_release("move_right")
	check(absf(WorldState.stamina - 60.0) < 0.001, "walking in scavenge mode above the line costs nothing and refills nothing (60 → %.3f)" % WorldState.stamina)
	WorldState.is_scavenge_mode = false
	p.is_crouching = true
	_reset(60.0)
	Input.action_press("move_right")
	await _run(2.0)
	Input.action_release("move_right")
	check(absf(WorldState.stamina - 60.0) < 0.001, "crouch-walking in combat mode costs nothing (60 → %.3f)" % WorldState.stamina)
	_reset(60.0)
	await _run(2.0)
	check(absf(WorldState.stamina - 60.0) < 0.001, "standing still in combat mode above the line changes nothing (60 → %.3f)" % WorldState.stamina)
	p.is_crouching = false
	# ... and a stand in COMBAT mode inside the reserve refills nothing either: the refill is a scavenge-stance thing
	_reset(line - 8.0)
	await _run(2.0)
	check(absf(WorldState.stamina - (line - 8.0)) < 0.001, "standing in combat mode inside the reserve refills NOTHING (%.2f → %.3f)" % [line - 8.0, WorldState.stamina])
	WorldState.god_mode = true
	_reset(60.0)
	Input.action_press("move_right")
	await _run(1.5)
	Input.action_press("sprint")
	await _run(1.0)
	Input.action_release("sprint")
	Input.action_release("move_right")
	check(WorldState.stamina >= 59.99 and not p.is_exhausted, "god mode: walking and running in combat mode drain nothing (%.1f)" % WorldState.stamina)
	_reset(0.0)
	Input.action_press("move_right")
	await _run(0.5)
	Input.action_release("move_right")
	check(not p.is_exhausted, "god mode: not even an empty bar collapses")
	WorldState.god_mode = false


func _test_refill() -> void:
	print("[the reserve refill: scavenge stance, inside the reserve, from the first frame, to the line and no further]")
	var line: float = WorldState.get_reserve_line()
	var rate: float = WorldState.get_refill_rate()
	WorldState.is_scavenge_mode = true
	p.is_crouching = false
	_reset(3.0)
	var t: float = await _run(0.5)
	check(WorldState.stamina > 3.0 + rate * t * 0.7, "it starts at once - no pause (3 → %.2f in %.2f s)" % [WorldState.stamina, t])
	t += await _run(1.0)
	check(absf((WorldState.stamina - 3.0) - rate * t) <= rate * t * 0.1, "…at %.1f a second (3 → %.2f in %.2f s)" % [rate, WorldState.stamina, t])
	_reset(line - 2.0)
	await _run(2.0)
	check(absf(WorldState.stamina - line) < 0.001, "…and stops ON the line (%.3f of %.0f)" % [WorldState.stamina, line])
	_reset(line + 5.0)
	await _run(2.0)
	check(absf(WorldState.stamina - (line + 5.0)) < 0.001, "…and does nothing above it: stamina above the line only comes from rest and items (%.3f)" % WorldState.stamina)
	# walking in the scavenge stance refills too (the slow walk is free), a collapse-free way to recover on the move
	_reset(2.0)
	Input.action_press("move_right")
	await _run(1.5)
	Input.action_release("move_right")
	check(WorldState.stamina > 2.0 + rate * 1.5 * 0.7 and p.global_position.x > 330.0, "walking in scavenge mode inside the reserve refills as it goes (2 → %.2f)" % WorldState.stamina)
	# the refill rate is the regen stat: a perk that says +25 % speeds it up
	WorldState.active_upgrades = ["U_regen_s"]
	check(is_equal_approx(WorldState.get_refill_rate(), StaminaRules.REFILL_RATE * 1.25), "Quick Recovery speeds the refill up (%.2f a second)" % WorldState.get_refill_rate())
	WorldState.active_upgrades.clear()
	WorldState.is_scavenge_mode = false


func _shove() -> void:
	p.is_pushing = false
	p.push_timer = 0.0
	p._do_push()


func _test_sliver_and_shoves() -> void:
	print("[the sliver: nothing but running out of breath empties the bar]")
	_play_as("dark_woman")
	var push: float = WorldState.push_cost()
	WorldState.current_floor = 20
	WorldState.stamina = push
	_shove()
	check(WorldState.stamina == push and not p.is_pushing, "a bar holding exactly a shove's price will not shove (%.2f)" % WorldState.stamina)
	WorldState.stamina = push + 0.99
	_shove()
	check(WorldState.stamina == push + 0.99, "…nor one a hair short of cost + 1 (%.2f)" % WorldState.stamina)
	WorldState.stamina = push + 1.0
	_shove()
	check(_near(WorldState.stamina, 1.0, 0.001) and p.is_pushing, "cost + 1 shoves and leaves the sliver (%.3f)" % WorldState.stamina)
	# the same on every floor, whatever the descent ramp says (owner rounds 49q / 49r: baked in from the first floor)
	for ramp in [-1.0, 0.0, 1.0]:
		WorldState.dev_ramp_override = ramp
		for fl in [30, 29, 28, 27, 26, 25, 20, 5, 1]:
			WorldState.current_floor = fl
			WorldState.stamina = 100.0
			_shove()
			check(_near(WorldState.stamina, 100.0 - push, 0.001), "floor %d (ramp %s): a shove from a full bar costs exactly %.0f (%.2f left)" % [fl, str(ramp), push, WorldState.stamina])
			WorldState.stamina = push + 0.5
			var before: float = WorldState.stamina
			_shove()
			check(WorldState.stamina == before, "floor %d (ramp %s): …and nothing from a bar a shove short" % [fl, str(ramp)])
	WorldState.dev_ramp_override = -1
	# the bar says why
	WorldState.stamina = 3.0
	_shove()
	check(HUD.feedback_label.text == "I need my wind back to shove.", "a refused shove says why ('%s')" % HUD.feedback_label.text)
	# god mode pays nothing
	WorldState.god_mode = true
	WorldState.stamina = 3.0
	_shove()
	check(WorldState.stamina == 3.0 and p.is_pushing, "god mode shoves from anything, for nothing")
	WorldState.god_mode = false
	# the emergency shove, character by character: out of a FULL reserve, as many as the line holds, never to zero
	for cid in ["blond_man", "blond_woman", "bald_man", "dark_woman"]:
		_play_as(cid)
		WorldState.current_floor = 20
		var line: float = WorldState.get_reserve_line()
		WorldState.stamina = line
		var done := 0
		while done < 40:
			var b: float = WorldState.stamina
			_shove()
			if WorldState.stamina == b:
				break
			done += 1
			check(WorldState.stamina >= 1.0 - 0.001, "%s: shove %d out of the reserve leaves %.1f - never zero" % [cid, done, WorldState.stamina])
		check(done == StaminaRules.payments(line, WorldState.push_cost()), "%s: %d emergency shove%s from a full reserve of %.0f" % [cid, done, "" if done == 1 else "s", line])
	# a swing: paid in points, needs its cost + 1, leaves at least the sliver
	_play_as("dark_woman")
	WorldState.inventory.clear()
	WorldState.add_to_inventory("002")
	var inst = WorldState.get_instance_at(0)
	var wtype: String = p._get_weapon_type(inst.get_data())
	var cost: float = WorldState.swing_cost(wtype) * inst.perk_mult("stamina")
	check(cost > 0.0 and cost < WorldState.push_cost(), "(setup) a %s swing costs %.1f, under a shove (%.1f)" % [wtype, cost, WorldState.push_cost()])
	p.is_attacking = false
	WorldState.stamina = cost
	p._do_melee_attack(inst, 0)
	check(WorldState.stamina == cost and not p.is_attacking, "a bar holding exactly a swing's price will not swing (%.2f)" % WorldState.stamina)
	WorldState.stamina = cost + 1.0
	p._do_melee_attack(inst, 0)
	check(_near(WorldState.stamina, 1.0, 0.001) and p.is_attacking, "cost + 1 swings and leaves the sliver (%.3f)" % WorldState.stamina)
	p.is_attacking = false
	p.attack_cooldown_timer = 0.0
	WorldState.stamina = 100.0
	p._do_melee_attack(inst, 0)
	check(_near(100.0 - WorldState.stamina, cost, 0.001), "from a full bar a swing costs %.2f (%.2f)" % [cost, 100.0 - WorldState.stamina])
	p.is_attacking = false
	p.attack_cooldown_timer = 0.0
	WorldState.inventory.clear()
	_reset(WorldState.get_max_stamina())
	# the dive roll costs a shove's price and needs it + the sliver
	_play_as("dark_woman")
	WorldState.is_scavenge_mode = false
	Input.action_press("move_right")
	Input.action_press("sprint")
	WorldState.stamina = WorldState.push_cost()
	check(not p.can_start_roll(), "a roll needs a shove's price + 1: %.1f is not enough" % WorldState.stamina)
	WorldState.stamina = WorldState.push_cost() + 1.0
	check(p.can_start_roll(), "…and %.1f is" % WorldState.stamina)
	p._start_roll()
	check(_near(WorldState.stamina, 1.0, 0.001), "the roll took a shove's price (%.2f left)" % WorldState.stamina)
	p._end_roll()
	Input.action_release("sprint")
	Input.action_release("move_right")


func _fake_answerer() -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nfunc interact_ready() -> bool:\n\treturn true\nfunc interact_x() -> float:\n\treturn 300.0\n"
	s.reload()
	var n := Node2D.new()
	n.set_script(s)
	n.global_position = Vector2(300, 386)
	return n


func _test_collapse() -> void:
	print("[running out of breath: the collapse]")
	_play_as("blond_man")
	var rate: float = WorldState.get_refill_rate()
	var down_for: float = WorldState.get_collapse_time()
	WorldState.is_scavenge_mode = false
	p.is_crouching = false
	_reset(1.0)
	var t := 0.0
	Input.action_press("move_right")
	Input.action_press("sprint")
	while not p.is_exhausted and t < 2.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	Input.action_release("sprint")
	Input.action_release("move_right")
	check(p.is_exhausted, "running the last point out collapses the character (after %.2f s)" % t)
	check(WorldState.stamina < 1.0 + rate * 0.1, "…at an empty bar (%.2f)" % WorldState.stamina)
	var x0: float = p.global_position.x
	var timeline: float = 0.0
	# the arbiter: a press answers nothing while they are down
	var fake := _fake_answerer()
	add_child(fake)
	check(not InteractArbiter.answers(fake), "while they are down nothing answers an [interact] press")
	# on the floor: no movement, no shove, no stance change - and the things can still hurt
	Input.action_press("move_right")
	timeline += await _run(1.0)
	Input.action_release("move_right")
	check(absf(p.global_position.x - x0) < 1.0 and p.velocity.x == 0.0, "no movement while they are down, whatever is held (%.1f px)" % absf(p.global_position.x - x0))
	check(p.is_exhausted, "(still down at %.1f s)" % timeline)
	check(WorldState.stamina > rate * timeline * 0.7, "the reserve refills while they lie there (%.2f after %.1f s)" % [WorldState.stamina, timeline])
	var held: float = WorldState.stamina
	WorldState.stamina = 60.0                      # plenty in the bar: it is the collapse alone that stops a shove or a swing
	p.is_pushing = false
	p._do_push()
	check(not p.is_pushing and WorldState.stamina == 60.0, "no shove from the floor, whatever is in the bar (%.1f)" % WorldState.stamina)
	WorldState.inventory.clear()
	WorldState.add_to_inventory("002")
	HUD.selected_slot = 0
	p.is_attacking = false
	p._do_attack_action(false)
	check(not p.is_attacking and WorldState.stamina == 60.0, "…and no swing (%.1f)" % WorldState.stamina)
	WorldState.inventory.clear()
	HUD.selected_slot = -1
	WorldState.stamina = held
	check(not p.request_mode_toggle(), "no stance change from the floor")
	var hp: int = int(p.health_state)
	p.take_damage(1)
	check(int(p.health_state) > hp, "the things can still hurt them (health %d → %d)" % [hp, int(p.health_state)])
	p.health_state = hp
	WorldState.player_health = hp
	# up again after the collapse time, in the scavenge stance, with what came back
	var guard := 0.0
	while p.is_exhausted and guard < 5.0:
		await get_tree().physics_frame
		guard += get_physics_process_delta_time()
	timeline += guard
	check(not p.is_exhausted and absf(timeline - down_for) < 0.45, "they are up after about %.1f s (%.2f s)" % [down_for, timeline])
	check(WorldState.is_scavenge_mode, "…in the scavenge stance")
	check(absf(WorldState.stamina - minf(rate * down_for, WorldState.get_reserve_line())) < rate * 0.35, "…with what refilled while they were down (%.2f; about %.1f)" % [WorldState.stamina, rate * down_for])
	check(WorldState.stamina < WorldState.get_reserve_line(), "…still inside the reserve (%.2f of %.0f)" % [WorldState.stamina, WorldState.get_reserve_line()])
	check(InteractArbiter.answers(fake), "…and a press answers again")
	fake.free()
	# walking in combat mode at an empty bar collapses at once; standing at an empty bar does not
	WorldState.is_scavenge_mode = false
	_reset(0.0)
	await _run(1.0)
	check(not p.is_exhausted, "standing still at an empty bar is not a collapse: zero is reached by MOVING")
	Input.action_press("move_right")
	await _run(0.3)
	Input.action_release("move_right")
	check(p.is_exhausted, "…the first step at an empty bar is")
	p.is_exhausted = false
	# a collapse from a combat walk, not only a run
	_reset(0.5)
	Input.action_press("move_right")
	var t2 := 0.0
	while not p.is_exhausted and t2 < 2.0:
		await get_tree().physics_frame
		t2 += get_physics_process_delta_time()
	Input.action_release("move_right")
	check(p.is_exhausted and absf(t2 - 0.5 / WorldState.get_walk_drain()) < 0.15, "a combat walk can run the bar out too (%.2f s for 0.5 at %.1f a second)" % [t2, WorldState.get_walk_drain()])
	_reset(WorldState.get_max_stamina())
	WorldState.is_scavenge_mode = false


func _test_bar_and_items() -> void:
	print("[the bar's floor, the perks' points, the load, the Ice Pack]")
	# the bar always holds the reserve and one shove, however the drawbacks stack
	_play_as("blond_woman")
	WorldState.active_upgrades = ["U_db_slotstam", "U_db_glass", "U_db_magstam"]
	var floor_bar: float = WorldState.get_reserve_line() + WorldState.push_cost()
	check(_near(WorldState.get_max_stamina(), floor_bar, 0.001), "three drawbacks together cannot shrink the bar under its reserve + one shove (%.0f; the floor is %.0f)" % [WorldState.get_max_stamina(), floor_bar])
	WorldState.active_upgrades.clear()
	# a max-stamina perk hands over the points it adds (stamina only comes back by rest and items now)
	_play_as("dark_woman")
	WorldState.stamina = 40.0
	var sw_add: float = float(WorldState.UPGRADE_POOL["U_stam_s"]["mods"]["max_stamina"]["add"])          # (read off the pool: a re-cut of the perk must not need this test edited)
	WorldState.resolve_upgrade_offer(20, "U_stam_s")
	check(_near(WorldState.get_max_stamina(), 100.0 + sw_add, 0.001) and _near(WorldState.stamina, 40.0 + sw_add, 0.001), "+%.0f max stamina brings %.0f points with it (%.0f of %.0f)" % [sw_add, sw_add, WorldState.stamina, WorldState.get_max_stamina()])
	WorldState.stamina = 100.0 + sw_add
	WorldState.resolve_upgrade_offer(19, "U_db_glass")
	check(WorldState.stamina <= WorldState.get_max_stamina() + 0.001, "a drawback that shrinks the bar cuts what stood above it (%.1f of %.1f)" % [WorldState.stamina, WorldState.get_max_stamina()])
	WorldState.active_upgrades.clear()
	# putting a load down gives the bar its size back and NOTHING else (it used to refill to full)
	WorldState.packless_rule = true
	WorldState.new_game()
	WorldState.stamina = WorldState.get_max_stamina()
	WorldState.add_to_inventory("002")
	WorldState.add_to_inventory("006")
	HUD.refresh_inventory()
	check(WorldState.is_overloaded(), "(setup) overloaded")
	WorldState.stamina = 30.0
	WorldState.inventory.remove_at(1)
	HUD.refresh_inventory()
	check(not WorldState.is_overloaded() and absf(WorldState.stamina - 30.0) < 0.001, "putting the load down does NOT refill the bar (%.1f; it snapped back to full before)" % WorldState.stamina)
	WorldState.inventory.clear()
	WorldState.packless_rule = false
	# an Ice Pack: 25 a use, two uses, and not burned at a full bar
	_play_as("dark_woman")
	WorldState.inventory.clear()
	WorldState.add_to_inventory("011")
	WorldState.stamina = 30.0
	p.use_item(0)
	check(_near(WorldState.stamina, 55.0, 0.001), "an Ice Pack restores 25 (30 → %.1f)" % WorldState.stamina)
	WorldState.stamina = WorldState.get_max_stamina()
	var doses: int = int(WorldState.inventory[0].current_durability)
	p.use_item(0)
	check(WorldState.inventory.size() == 1 and int(WorldState.inventory[0].current_durability) == doses, "…and a use is not burned at a full bar")
	WorldState.inventory.clear()
	# a First Aid Kit heals AND gives back one shove (HEAL_BREATH); a bandage only heals; the kit is not spent at full health
	for row in [["007", 16.0], ["010", 8.0], ["006", 0.0]]:
		_play_as("dark_woman")
		WorldState.inventory.clear()
		WorldState.add_to_inventory(row[0])
		p.health_state = 4
		WorldState.player_health = 4
		WorldState.stamina = 30.0
		p.use_item(0)
		check(WorldState.player_health < 4 and _near(WorldState.stamina, 30.0 + float(row[1]), 0.001), "%s heals (4 to %d) and gives back %d stamina (30 to %.1f)" % [row[0], WorldState.player_health, int(row[1]), WorldState.stamina])
	WorldState.inventory.clear()
	WorldState.add_to_inventory("007")
	p.health_state = 0
	WorldState.player_health = 0
	WorldState.stamina = 30.0
	p.use_item(0)
	check(WorldState.inventory.size() == 1 and _near(WorldState.stamina, 30.0, 0.001), "a First Aid Kit is not spent at full health, winded or not (%.1f)" % WorldState.stamina)
	WorldState.inventory[0].heal_scale = 0.5
	check(_near(WorldState.inventory[0].heal_breath(), 8.0, 0.001), "a half-strength kit gives back half")
	check(str(HUD.item_tip_content(WorldState.inventory[0])["stats"]).contains("Restores 8 stamina"), "the pack's tooltip says so")
	WorldState.inventory.clear()
	# resting is still a full bar
	_play_as("dark_woman")
	WorldState.rest_available = true
	WorldState.stamina = 5.0
	p.do_rest()
	check(_near(WorldState.stamina, WorldState.get_max_stamina(), 0.001), "a rest is a full bar (%.0f)" % WorldState.stamina)
	# the balcony: a climb costs 12 and is safe only when it comes out of stamina above the reserve
	_play_as("dark_woman")
	var line: float = WorldState.get_reserve_line()
	WorldState.stamina = line + WorldState.BALCONY_STAMINA_COST
	check(WorldState.balcony_slip_chance() == 0.0, "a climb paid from above the reserve cannot slip")
	WorldState.stamina = line + WorldState.BALCONY_STAMINA_COST - 1.0
	check(is_equal_approx(WorldState.balcony_slip_chance(), WorldState.BALCONY_SLIP_CHANCE_MODERATE), "one that dips into the reserve can")
	WorldState.stamina = WorldState.BALCONY_STAMINA_COST
	check(is_equal_approx(WorldState.balcony_slip_chance(), WorldState.BALCONY_SLIP_CHANCE_HIGH), "one the bar cannot pay in full almost always does")
	check(WorldState.BALCONY_STAMINA_COST == StaminaRules.CLIMB_COST and StaminaRules.CLIMB_COST == 12.0 * K, "a climb costs 12 x the dial")
	WorldState.stamina = 30.0
	p._pay_climb()
	check(_near(WorldState.stamina, 30.0 - 12.0 * K, 0.001), "a rope climb from 30 leaves %.0f" % WorldState.stamina)
	WorldState.stamina = 12.0 * K + 0.5
	p._pay_climb()
	check(_near(WorldState.stamina, 1.0, 0.001), "…one that the bar can only just pay leaves the sliver, never zero (%.2f)" % WorldState.stamina)
	WorldState.stamina = 0.4
	p._pay_climb()
	check(_near(WorldState.stamina, 0.4, 0.001), "…and a bar already under the sliver loses nothing more (%.2f)" % WorldState.stamina)


## A flat door's boards (owner 2026-12-26): bare hands pay stamina, a full reserve is always enough; a weapon or a screwdriver pays wear instead. Never paid twice when the job is picked up again.
func _make_door(apt: String) -> Node:
	var door = load("res://scenes/door.tscn").instantiate()
	door.apartment_id = apt
	add_child(door)
	return door


func _boarded_door(apt: String) -> Node:
	WorldState.current_floor = 20
	WorldState.is_first_run = false
	WorldState.get_door_state(apt)                  # seed the floor FIRST (a gun cabinet's key room can make a door a breach and overwrite the state below)
	WorldState.set_door_state(apt, WorldState.DoorState.BARRICADED_FORCEABLE)
	WorldState.barricade_progress.erase(apt)
	var door = _make_door(apt)
	await get_tree().process_frame
	door.player_nearby = true
	return door


## Tick a started removal to its end (or until it stops); returns the ticks it took.
func _tear(door: Node, max_ticks: int = 600) -> int:
	var n := 0
	while door.is_removing_barricade and n < max_ticks:
		door._tick_barricade_removal(0.05)
		n += 1
	return n


func _test_door_boards() -> void:
	print("[a flat door's boards: 20 x the dial bare-handed (a full reserve always pays), nothing with a weapon or a screwdriver]")
	_play_as("dark_woman")
	WorldState.inventory.clear()
	HUD.selected_slot = -1
	var D = WorldState.DoorState
	var door = await _boarded_door("2003")
	check(door.removal_cost(false) == 20.0 * K and door.removal_cost(true) == 0.0, "20 x the dial with bare hands, nothing with a tool")
	WorldState.stamina = 100.0
	door._attempt_barricade_removal()
	check(door.is_removing_barricade, "nothing in the hand: the work starts")
	_tear(door)
	check(_near(WorldState.stamina, 100.0 - 20.0 * K, 0.01) and WorldState.get_door_state("2003") == D.OPEN, "...it costs that (100 -> %.1f) and the way is OPEN: nobody pays and then needs a weapon for the door behind" % WorldState.stamina)
	door.queue_free()
	await get_tree().process_frame
	# the emergency reserve pays for one door, and it is never a collapse
	for who in ["dark_woman", "blond_woman", "blond_man", "dark_man"]:
		_play_as(who)
		WorldState.inventory.clear()
		HUD.selected_slot = -1
		door = await _boarded_door("2004")
		WorldState.stamina = WorldState.get_reserve_line()
		check(door.can_afford_removal(), "%s, a full reserve and nothing else (%.0f): it can be done" % [who, WorldState.stamina])
		door._attempt_barricade_removal()
		_tear(door)
		check(WorldState.get_door_state("2004") == D.OPEN and WorldState.stamina >= StaminaRules.SLIVER and _near(WorldState.stamina, maxf(WorldState.get_reserve_line() - 20.0 * K, StaminaRules.SLIVER), 0.01), "...the boards come off and there is a breath left (%.1f)" % WorldState.stamina)
		door.queue_free()
		await get_tree().process_frame
	_play_as("dark_woman")
	WorldState.inventory.clear()
	HUD.selected_slot = -1
	door = await _boarded_door("2005")
	WorldState.stamina = 20.0 * K - 5.0
	check(not door.can_afford_removal() and door._get_prompt_text().contains("Catch your breath"), "short of the price: the prompt says to catch your breath")
	door._attempt_barricade_removal()
	check(not door.is_removing_barricade and WorldState.stamina == 20.0 * K - 5.0, "...and nothing is spent")
	# the reserve does not refill while the hands are on the boards, and does again after
	WorldState.stamina = 20.0
	WorldState.is_scavenge_mode = true
	door._attempt_barricade_removal()
	door._tick_barricade_removal(0.05)
	var held: float = WorldState.stamina
	p._stamina_tick(1.0, 0.0, false)
	check(WorldState.stamina == held, "no breath is caught while tearing (%.2f)" % held)
	door._pause_barricade_removal()
	held = WorldState.stamina
	await get_tree().create_timer(0.2).timeout
	WorldState.stamina = held
	p._stamina_tick(1.0, 0.0, false)
	check(WorldState.stamina > held, "...it comes back as soon as the work stops")
	door.queue_free()
	await get_tree().process_frame
	# stop and start: one price in all
	door = await _boarded_door("2006")
	WorldState.stamina = 100.0
	door._attempt_barricade_removal()
	for i in 100:
		door._tick_barricade_removal(0.05)
	door._pause_barricade_removal()
	door._attempt_barricade_removal()
	_tear(door)
	check(_near(WorldState.stamina, 100.0 - 20.0 * K, 0.01), "a stop and a restart still cost it once (%.2f)" % WorldState.stamina)
	door.queue_free()
	await get_tree().process_frame
	# a screwdriver: no stamina, one use a door, five doors
	WorldState.add_to_inventory("034")
	HUD.selected_slot = 0
	WorldState.stamina = 3.0
	var tool = WorldState.get_instance_at(0)
	var opened := 0
	for i in 5:
		door = await _boarded_door("210%d" % (i + 1))
		check(not tool.is_depleted and door._has_removal_tool(), "screwdriver, door %d: it has a use left" % (i + 1))
		door._attempt_barricade_removal()
		_tear(door)
		opened += 1 if WorldState.get_door_state("210%d" % (i + 1)) == D.OPEN else 0
		door.queue_free()
		await get_tree().process_frame
	check(opened == 5 and tool.is_depleted and WorldState.stamina >= 3.0, "five doors, no stamina, and it breaks with the fifth (%d open, broken %s, stamina %.0f)" % [opened, tool.is_depleted, WorldState.stamina])
	# a weapon: no stamina, two uses; one that breaks on the last board still clears the way
	WorldState.inventory.clear()
	WorldState.add_to_inventory("002")
	HUD.selected_slot = 0
	tool = WorldState.get_instance_at(0)
	var had: int = tool.current_durability
	door = await _boarded_door("2007")
	door._attempt_barricade_removal()
	_tear(door)
	check(had - tool.current_durability == 2 and WorldState.stamina >= 3.0, "a hammer: two uses, no stamina")
	door.queue_free()
	await get_tree().process_frame
	tool.current_durability = 2
	door = await _boarded_door("2008")
	door._attempt_barricade_removal()
	_tear(door)
	check(tool.is_depleted and WorldState.get_door_state("2008") == D.OPEN, "its last two uses: it breaks with the last board, and the way is clear")
	door.queue_free()
	await get_tree().process_frame
	# what is only called a tool is bare hands (and is not used up)
	for id in ["008", "018", "020", "035"]:
		WorldState.inventory.clear()
		WorldState.add_to_inventory(id)
		HUD.selected_slot = 0
		door = await _boarded_door("2009")
		WorldState.stamina = 100.0
		door._attempt_barricade_removal()
		_tear(door)
		check(_near(WorldState.stamina, 100.0 - 20.0 * K, 0.01) and WorldState.inventory.size() == 1 and not WorldState.get_instance_at(0).is_depleted, "%s in the hand: bare hands do it, and it is not spent" % ItemData.get_item(id).get("name", id))
		door.queue_free()
		await get_tree().process_frame
	# a lock behind the boards is still a lock
	WorldState.inventory.clear()
	HUD.selected_slot = -1
	door = await _boarded_door("2010")
	WorldState.door_states["2010"] = D.BARRICADED_LOCKED
	door._apply_door_state()
	WorldState.stamina = 100.0
	door._attempt_barricade_removal()
	_tear(door)
	check(WorldState.get_door_state("2010") == D.SHUT_LOCKED, "boards over a lock: the lock is still there")
	door.queue_free()
	await get_tree().process_frame
	WorldState.god_mode = true
	door = await _boarded_door("2011")
	WorldState.stamina = 0.0
	door._attempt_barricade_removal()
	_tear(door)
	check(WorldState.get_door_state("2011") == D.OPEN and WorldState.stamina == 0.0, "god mode: free")
	WorldState.god_mode = false
	door.queue_free()
	await get_tree().create_timer(0.2).timeout             # (the held refill is over before the next test ticks one)
	WorldState.inventory.clear()
	HUD.selected_slot = -1


# ---- ROUND 54c, STAGE C: THE UPGRADES --------------------------------------------------------------------------------------------------------------------------------------------

## One perk (a merchant upgrade or a run boon) and one number of its mods, read off the pool the way the stat fold reads them.
func _perk(id: String) -> Dictionary:
	if WorldState.UPGRADE_POOL.has(id):
		return WorldState.UPGRADE_POOL[id]
	return Progression.RUN_BOONS.get(id, {})


func _mod(id: String, stat: String, key: String, fallback: float) -> float:
	return float(_perk(id).get("mods", {}).get(stat, {}).get(key, fallback))


## One step of the player's physics for the adrenaline clock: it ticks the clock first, then the legs spend (the order `Player._physics_process` uses).
func _step(dt: float, direction: float, sprinting: bool) -> void:
	WorldState.tick_surge(dt)
	p._stamina_tick(dt, direction, sprinting)


func _test_upgrades() -> void:
	print("[the stamina upgrades: the agreed numbers, and what each does to the live getters]")
	# THE AGREED NUMBERS, pinned here on purpose: a re-cut is a deliberate edit of this block, docs/STAMINA.md and docs/PERKS.md together (the generated table is progression_test's).
	check(_mod("U_stam_s", "max_stamina", "add", 0.0) == 10.0 and _mod("U_stam_m", "max_stamina", "add", 0.0) == 20.0 and _mod("U_stam_l", "max_stamina", "add", 0.0) == 35.0
		and _mod("B_lungs", "max_stamina", "add", 0.0) == 25.0, "the bar's steps are +10 / +20 / +35 and Big Lungs +25 (a point is worth far more now it only comes back by rest and items)")
	check(_mod("U_reserve_s", "reserve_line", "add", 0.0) == 8.0 and _mod("U_reserve_m", "reserve_line", "add", 0.0) == 16.0, "Steady Breath deepens the reserve by 8, Deep Reserve by 16")
	check(_mod("U_walk", "walk_cost", "mult", 1.0) == 0.5 and _mod("U_brace", "push_cost", "mult", 1.0) == 0.75 and _mod("U_cold", "ice_potency", "mult", 1.0) == 1.5 and _mod("U_soft", "fall_ease", "add", 0.0) == 1.0,
		"Easy Pace x0.5, Brace x0.75, Cold Hands x1.5, Soft Landing one state")
	check(_mod("U_regen_s", "stamina_regen", "mult", 1.0) == 1.25 and _mod("U_regen_m", "stamina_regen", "mult", 1.0) == 1.5 and _mod("B_second_wind", "stamina_regen", "mult", 1.0) == 1.6,
		"the regen perks keep their multipliers - they only speed the RESERVE refill now, so they are worth less (desirability 1 / 2 / 2)")
	check(int(_perk("U_regen_s").get("d", 0)) == 1 and int(_perk("U_regen_m").get("d", 0)) == 2 and int(_perk("B_second_wind").get("d", 0)) == 2, "…and their desirability says so")
	check(_mod("U_db_regenslow", "adrenaline", "add", 0.0) == 1.0 and _mod("U_db_regenslow", "move_speed", "mult", 1.0) == 0.85 and bool(_perk("U_db_regenslow").get("drawback", false))
		and _mod("U_db_regenslow", "stamina_regen", "mult", 1.0) == 1.0, "Adrenaline Junkie is the surge for -15% move speed - still a drawback perk, no longer a regen perk")
	check(_mod("B_gasp", "last_gasp", "add", 0.0) == 1.0, "Last Gasp is a run boon")
	for id in ["U_reserve_s", "U_reserve_m", "U_walk", "U_brace", "U_cold", "U_soft", "B_gasp", "U_db_regenslow"]:
		var e: Dictionary = _perk(id)
		check(not e.is_empty() and str(e.get("name", "")) != "" and str(e.get("desc", "")) != "" and typeof(e.get("d", null)) == TYPE_INT and (id.begins_with("B_") or typeof(e.get("w", null)) == TYPE_INT),
			"%s is a whole perk: a name, a description, its desirability (and its rarity)" % id)
	# what the player READS agrees with what the fold does (the description is checked against the constants it quotes)
	var junkie: String = str(_perk("U_db_regenslow").get("desc", ""))
	check(junkie.contains("%d s" % int(StaminaRules.SURGE_TIME)) and junkie.contains("%d s" % int(StaminaRules.SURGE_COOLDOWN)) and junkie.contains("15%"), "Adrenaline Junkie's text quotes the real figures (%s)" % junkie)
	check(str(_perk("U_reserve_s").get("desc", "")).contains("+8") and str(_perk("U_reserve_m").get("desc", "")).contains("+16") and str(_perk("U_stam_s").get("desc", "")).contains("+10")
		and str(_perk("U_stam_m").get("desc", "")).contains("+20") and str(_perk("U_stam_l").get("desc", "")).contains("+35") and str(_perk("B_lungs").get("desc", "")).contains("+25"), "the stat text says what the numbers do")
	# --- the reserve: Steady Breath, Deep Reserve and the cap
	_play_as("dark_woman")
	check(WorldState.get_reserve_line() == 20.0, "(base) the Nurse's reserve line is 20")
	WorldState.active_upgrades = ["U_reserve_s"]
	check(_near(WorldState.get_reserve_line(), 28.0, 0.001), "Steady Breath: 20 -> %.0f" % WorldState.get_reserve_line())
	WorldState.active_upgrades = ["U_reserve_s", "U_reserve_m"]
	check(_near(WorldState.get_reserve_line(), 44.0, 0.001), "…with Deep Reserve as well: 44 (%.0f)" % WorldState.get_reserve_line())
	_play_as("blond_woman")
	WorldState.active_upgrades = ["U_reserve_s", "U_reserve_m"]
	check(_near(WorldState.get_reserve_line(), StaminaRules.RESERVE_MAX, 0.001), "the Neighbour's 36 + 24 would be 60: the reserve stops at half the bar (%.0f)" % WorldState.get_reserve_line())
	check(WorldState.get_max_stamina() >= WorldState.get_reserve_line() + WorldState.push_cost(), "…and the bar still holds the reserve and a shove (%.0f)" % WorldState.get_max_stamina())
	WorldState.is_scavenge_mode = true
	_reset(0.0)
	for i in 200:
		p._stamina_tick(0.1, 0.0, false)               # twenty seconds standing in the scavenge stance
	check(_near(WorldState.stamina, StaminaRules.RESERVE_MAX, 0.01), "the refill climbs to the deepened line and stops there (%.1f)" % WorldState.stamina)
	# --- Easy Pace: a combat walk costs half, a run is not touched
	_play_as("dark_woman")
	WorldState.is_scavenge_mode = false
	p.is_crouching = false
	_reset(60.0)
	for i in 20:
		p._stamina_tick(0.1, 1.0, false)
	check(_near(WorldState.stamina, 60.0 - 2.0 * StaminaRules.WALK_DRAIN, 0.001), "(base) two seconds of combat walking cost 2 x the dial (%.2f)" % WorldState.stamina)
	WorldState.active_upgrades = ["U_walk"]
	_reset(60.0)
	for i in 20:
		p._stamina_tick(0.1, 1.0, false)
	check(_near(WorldState.stamina, 60.0 - K, 0.001), "Easy Pace: the same walk costs half (%.2f)" % WorldState.stamina)
	check(_near(WorldState.get_run_drain(), 2.0 * K, 0.0001), "…and a run costs what it did (the Nurse's 2 a second x the dial)")
	# --- Brace: a shove, the roll and the boards cost a quarter less; it stacks with Brawler
	WorldState.active_upgrades = ["U_brace"]
	check(_near(WorldState.push_cost(), 12.0 * K, 0.001), "Brace: a shove costs a quarter less (%.2f)" % WorldState.push_cost())
	_reset(40.0)
	p._do_push()
	check(_near(WorldState.stamina, 40.0 - 12.0 * K, 0.001), "…a live shove from 40 pays that (%.2f)" % WorldState.stamina)
	_reset(40.0)
	p._start_roll()
	check(_near(WorldState.stamina, 40.0 - 12.0 * K, 0.001), "…the dive roll is priced the same (%.2f)" % WorldState.stamina)
	p._end_roll()
	var door = await _boarded_door("2010")
	HUD.selected_slot = -1
	check(door.removal_cost(false) == 20.0 * K, "…but a flat's boards are the same for everybody")
	door.queue_free()
	await get_tree().process_frame
	WorldState.active_upgrades = ["U_brace", "B_brawler"]
	check(_near(WorldState.push_cost(), 16.0 * K * 0.75 * 0.8, 0.001), "Brace stacks with Brawler (%.2f)" % WorldState.push_cost())
	# --- Cold Hands: Ice Packs restore half as much again
	_play_as("dark_woman")
	WorldState.active_upgrades = ["U_cold"]
	check(_near(WorldState.get_ice_points(), 37.5, 0.001), "Cold Hands: an Ice Pack restores 37.5 (%.1f)" % WorldState.get_ice_points())
	WorldState.inventory.clear()
	WorldState.add_to_inventory("011")
	WorldState.stamina = 30.0
	p.use_item(0)
	check(_near(WorldState.stamina, 67.5, 0.001), "…a live dose takes 30 to 67.5 (%.1f)" % WorldState.stamina)
	WorldState.inventory.clear()
	# --- Soft Landing: a drop hurts one state less
	_play_as("dark_woman")
	var plain := {}
	for i in 200:
		plain[p.jump_injury()] = true
	check(plain.size() == 2 and plain.has(1) and plain.has(2) and p.slip_injury() == 1, "a balcony jump hurts one or two states, a slip one (%s)" % str(plain.keys()))
	WorldState.active_upgrades = ["U_soft"]
	var soft := {}
	for i in 200:
		soft[p.jump_injury()] = true
	check(soft.size() == 2 and soft.has(0) and soft.has(1) and p.slip_injury() == 0, "Soft Landing: a jump hurts nothing or one state, a slip nothing (%s)" % str(soft.keys()))
	check(WorldState.fall_injury(0) == 0 and WorldState.get_fall_ease() == 1, "…and never under zero")
	# the balcony descent changes the scene, so a test cannot run it: its two injury lines are linted instead (the banister's live jump is banister_test's)
	var src: String = FileAccess.get_file_as_string("res://scripts/player.gd")
	var at: int = src.find("func _do_balcony_descent(")
	var body: String = src.substr(at, 2400) if at >= 0 else ""
	check(body.contains("injury = jump_injury()") and body.contains("injury = climb_line()") and src.contains("\treturn slip_injury()"), "the balcony descent takes its injury from jump_injury() and slip_injury()")
	WorldState.active_upgrades.clear()


func _test_adrenaline() -> void:
	print("[Adrenaline Junkie: in the reserve a run is free for 10 s, then it wears off, then 60 s before the next]")
	var R = StaminaRules
	# the clock and its rules on their own
	var st: Array = R.surge_step(10.0, 0.0, 4.0)
	check(_near(st[0], 6.0, 0.0001) and st[1] == 0.0, "a surge counts down (10 -> 6 after 4 s)")
	st = R.surge_step(1.0, 0.0, 1.5)
	check(st[0] == 0.0 and _near(st[1], R.SURGE_COOLDOWN, 0.0001), "a surge that runs out starts the cooldown in the same step")
	st = R.surge_step(0.0, 60.0, 15.0)
	check(st[0] == 0.0 and _near(st[1], 45.0, 0.0001), "the cooldown runs down while nothing is on")
	st = R.surge_step(5.0, 0.0, 1.0)
	check(st[1] == 0.0, "…and not while a surge is on")
	check(R.can_start_surge(0.0, 0.0, 10.0, 20.0) and not R.can_start_surge(5.0, 0.0, 10.0, 20.0) and not R.can_start_surge(0.0, 3.0, 10.0, 20.0)
		and not R.can_start_surge(0.0, 0.0, 50.0, 20.0) and not R.can_start_surge(0.0, 0.0, 0.0, 20.0), "it starts only with none running, off cooldown, in the reserve and with breath left")
	check(R.free_run(3.0, 10.0, 20.0) and not R.free_run(0.0, 10.0, 20.0) and not R.free_run(3.0, 30.0, 20.0), "running is free only while a surge is on AND the bar is in the reserve")
	check(R.SURGE_TIME == 10.0 and R.SURGE_COOLDOWN == 60.0 and R.SURGE_WARN == 2.0 and R.SURGE_WARN < R.SURGE_TIME, "ten seconds on, sixty off, the last two flicker")
	# a character WITHOUT the perk: a run in the reserve costs as ever and starts nothing
	_play_as("dark_woman")                              # run 2 x the dial a second, reserve line 20
	WorldState.is_scavenge_mode = false
	p.is_crouching = false
	_reset(10.0)
	check(not WorldState.has_adrenaline() and not WorldState.try_start_surge(), "(without the perk) nothing to start")
	_step(0.25, 1.0, true)
	check(_near(WorldState.stamina, 10.0 - 0.5 * K, 0.0001) and WorldState.surge_left == 0.0, "…a run in the reserve costs and starts no surge (%.2f)" % WorldState.stamina)
	# with it: the first run frame in the reserve starts the surge and is free; so is everything up to ten seconds
	WorldState.active_upgrades = ["U_db_regenslow"]
	check(WorldState.has_adrenaline(), "(with the perk)")
	_reset(10.0)
	for i in 40:
		_step(0.25, 1.0, true)
	check(_near(WorldState.stamina, 10.0, 0.0001), "ten seconds of running in the reserve cost nothing (%.2f)" % WorldState.stamina)
	check(_near(WorldState.surge_left, 0.25, 0.0001) and WorldState.surge_cooldown == 0.0, "(a quarter of a second of the surge is left)")
	_step(0.25, 1.0, true)
	check(WorldState.surge_left == 0.0 and _near(WorldState.surge_cooldown, R.SURGE_COOLDOWN, 0.0001), "at ten seconds it wears off and the cooldown starts (%.2f)" % WorldState.surge_cooldown)
	check(_near(WorldState.stamina, 10.0 - 0.5 * K, 0.0001), "…and the run costs again from that very step (%.2f)" % WorldState.stamina)
	# the cooldown: nothing starts while it runs; it runs down while they stand
	for i in 236:                                       # 59 s
		WorldState.tick_surge(0.25)
	check(_near(WorldState.surge_cooldown, 1.0, 0.0001), "(59 s on) the cooldown has a second left")
	_reset(10.0)
	_step(0.25, 1.0, true)
	check(WorldState.surge_left == 0.0 and _near(WorldState.stamina, 10.0 - 0.5 * K, 0.0001), "a run before the cooldown ends is not free and starts nothing (%.2f)" % WorldState.stamina)
	for i in 4:
		WorldState.tick_surge(0.25)
	check(WorldState.surge_cooldown == 0.0, "the cooldown is over")
	_reset(10.0)
	_step(0.25, 1.0, true)
	check(_near(WorldState.surge_left, R.SURGE_TIME, 0.0001) and _near(WorldState.stamina, 10.0, 0.0001), "…and the next run in the reserve starts a new surge")
	# above the reserve a run is no surge; one that carries on INTO the reserve starts it at the line
	WorldState.reset_surge()
	_reset(50.0)
	_step(0.25, 1.0, true)
	check(WorldState.surge_left == 0.0 and _near(WorldState.stamina, 50.0 - 0.5 * K, 0.0001), "above the reserve a run costs and starts no surge (%.2f)" % WorldState.stamina)
	_reset(20.0 + 1.0 * K)
	_step(0.25, 1.0, true)
	_step(0.25, 1.0, true)
	check(_near(WorldState.stamina, 20.0, 0.0001) and WorldState.surge_left == 0.0, "(setup) a run that has just reached the line (%.2f)" % WorldState.stamina)
	_step(0.25, 1.0, true)
	check(WorldState.surge_left > 0.0 and _near(WorldState.stamina, 20.0, 0.0001), "…carries on into the reserve: the surge starts and the run is free")
	# the surge only frees a run INSIDE the reserve: an Ice Pack that lifts the bar over the line ends the free running (the clock keeps counting)
	WorldState.stamina = 60.0
	check(not WorldState.run_is_free() and WorldState.surge_left > 0.0, "an Ice Pack over the line: not free any more, though the surge is still on")
	_step(0.25, 1.0, true)
	check(_near(WorldState.stamina, 60.0 - 0.5 * K, 0.0001), "…the run costs again (%.2f)" % WorldState.stamina)
	# everything else still costs mid-surge: a combat walk, a shove, the roll
	WorldState.reset_surge()
	WorldState.surge_left = 5.0
	_reset(10.0)
	p._stamina_tick(0.25, 1.0, false)
	check(_near(WorldState.stamina, 10.0 - 0.25 * WorldState.get_walk_drain(), 0.0001), "a combat walk still costs mid-surge (%.2f)" % WorldState.stamina)
	_reset(40.0)
	p._do_push()
	check(_near(WorldState.stamina, 40.0 - WorldState.push_cost(), 0.0001), "…a shove still costs (%.2f)" % WorldState.stamina)
	_reset(40.0)
	p._start_roll()
	check(_near(WorldState.stamina, 40.0 - WorldState.push_cost(), 0.0001), "…and so does the dive roll (%.2f)" % WorldState.stamina)
	p._end_roll()
	# the crash: ten free seconds on three points, then the surge is spent and the run dries them out
	WorldState.reset_surge()
	_reset(3.0)
	for i in 40:
		_step(0.25, 1.0, true)
	check(not p.is_exhausted and _near(WorldState.stamina, 3.0, 0.0001), "ten seconds on three points and no collapse (%.2f)" % WorldState.stamina)
	var ticks := 0
	while not p.is_exhausted and ticks < 200:
		_step(0.25, 1.0, true)
		ticks += 1
	check(p.is_exhausted and ticks == int(6.0 / K), "…then the surge is spent and they run dry: down after %d steps" % ticks)
	# the clock runs in EVERY state, not only while the legs move (a collapse, a hiding place, a switch of stance)
	_reset(10.0)
	WorldState.reset_surge()
	WorldState.surge_left = 5.0
	p.is_exhausted = true
	p.exhaust_timer = 30.0
	var passed: float = await _run(1.0)
	check(_near(WorldState.surge_left, 5.0 - passed, 0.05), "the clock keeps running while they lie on the floor (%.2f after %.2f s)" % [WorldState.surge_left, passed])
	_reset(10.0)
	# a rest settles the clock; a new game and a load start it at rest
	WorldState.surge_left = 4.0
	WorldState.surge_cooldown = 33.0
	WorldState.rest_available = true
	p.do_rest()
	check(WorldState.surge_left == 0.0 and WorldState.surge_cooldown == 0.0, "a rest settles the clock")
	WorldState.surge_left = 4.0
	WorldState.surge_cooldown = 33.0
	WorldState.new_game()
	check(WorldState.surge_left == 0.0 and WorldState.surge_cooldown == 0.0, "a new game starts it at rest")
	WorldState.active_upgrades.clear()


func _test_last_gasp() -> void:
	print("[Last Gasp: the first collapse after each rest does not happen]")
	_play_as("dark_woman")
	check(not WorldState.has_last_gasp() and not WorldState.take_last_gasp() and WorldState.last_gasp_armed, "without the boon there is no last gasp to take (and asking spends nothing)")
	WorldState.active_upgrades = ["B_gasp"]
	check(WorldState.has_last_gasp() and WorldState.last_gasp_armed, "with the boon it starts armed")
	WorldState.is_scavenge_mode = false
	p.is_crouching = false
	_reset(0.2)
	p.is_running = true
	p._stamina_tick(0.5, 1.0, true)                    # a run (2 a second) that would take the last 0.2 under zero
	check(not p.is_exhausted, "the breath runs out and the character does NOT go down")
	check(_near(WorldState.stamina, StaminaRules.SLIVER, 0.0001), "…they stay up on ONE point (%.2f)" % WorldState.stamina)
	check(WorldState.is_scavenge_mode and not p.is_running, "…out of the run and into the scavenge stance, so the reserve starts to refill")
	check(not WorldState.last_gasp_armed, "…and the boon is spent")
	check(HUD.feedback_label.text.contains("Last gasp"), "…and they are told (%s)" % HUD.feedback_label.text)
	p._stamina_tick(1.0, 0.0, false)
	check(_near(WorldState.stamina, 1.0 + StaminaRules.REFILL_RATE, 0.01), "the refill begins at once (%.2f)" % WorldState.stamina)
	# the second time, with no rest between, they go down
	WorldState.is_scavenge_mode = false
	_reset(0.2)
	p._stamina_tick(0.5, 1.0, true)
	check(p.is_exhausted, "a second time, with no rest between, they go down")
	# a rest arms it again
	_reset(10.0)
	WorldState.rest_available = true
	p.do_rest()
	check(WorldState.last_gasp_armed, "a rest arms it again")
	WorldState.is_scavenge_mode = false
	_reset(0.2)
	p._stamina_tick(0.5, 1.0, true)
	check(not p.is_exhausted and _near(WorldState.stamina, 1.0, 0.0001), "…and it works again")
	# an unarmed boon does nothing; a new game arms it
	WorldState.last_gasp_armed = false
	WorldState.new_game()
	check(WorldState.last_gasp_armed, "a new game arms it")
	# the NEXT character (the time skip) walks in fresh too: the boon armed again, and no adrenaline running or cooling down
	_play_as("dark_woman")
	WorldState.last_gasp_armed = false
	WorldState.surge_left = 4.0
	WorldState.surge_cooldown = 9.0
	var arc_over: bool = WorldState.advance_run()
	check(not arc_over and WorldState.last_gasp_armed, "the next character (advance_run) starts with the boon armed")
	check(WorldState.surge_left == 0.0 and WorldState.surge_cooldown == 0.0, "…and no adrenaline clock running or cooling down")
	# a save keeps it spent; the adrenaline clock is not saved at all
	_play_as("dark_woman")
	WorldState.active_upgrades = ["B_gasp"]
	WorldState.last_gasp_armed = false
	WorldState.surge_left = 4.0
	WorldState.surge_cooldown = 9.0
	WorldState.save_game("res://scenes/hallway.tscn")
	WorldState.last_gasp_armed = true
	WorldState.surge_left = 7.0
	WorldState.load_game()
	check(not WorldState.last_gasp_armed, "a spent Last Gasp is still spent after a save and a load")
	check(WorldState.surge_left == 0.0 and WorldState.surge_cooldown == 0.0, "the adrenaline clock is never saved: a load starts it at rest")
	WorldState.active_upgrades.clear()
	WorldState.last_gasp_armed = true


func _test_ice_pack_data() -> void:
	print("[the Ice Pack: turns up in every kind of room, and says what it does]")
	var missing: Array = []
	for r in ["bedroom", "kitchen", "bathroom", "study", "living_room", "dining_room"]:
		if not ItemData.get_spawn_pool_for_room(r).has("Ice Pack"):
			missing.append(r)
	check(missing.is_empty(), "an Ice Pack can turn up in every room type (missing from %s)" % str(missing))
	var d: Dictionary = ItemData.get_item("011")
	check(bool(d.get("is_speed_boost", false)) and int(d.get("max_durability", 0)) == 2, "it is still the two-dose stamina item")
	var raw: String = FileAccess.get_file_as_string("res://data/Items.json")
	check(raw.contains("restores %d stamina a use" % int(StaminaRules.ICE_PACK_POINTS)) and not raw.contains("restores run ability"), "its data says what it restores (%d), not the old 'run ability'" % int(StaminaRules.ICE_PACK_POINTS))
	check(ItemCodex.wear_text(d).contains("%d stamina" % int(StaminaRules.ICE_PACK_POINTS)) and not ItemCodex.wear_text(d).contains("third"), "the codex says so too (%s)" % ItemCodex.wear_text(d))
	for id in StaminaRules.HEAL_BREATH:
		var says := "restores %d stamina" % int(StaminaRules.HEAL_BREATH[id])
		check(raw.replace("states and", "state and").contains("state and " + says) and ItemCodex.wear_text(ItemData.get_item(id)).contains(says), "%s: its data and the codex say what it gives back (%s)" % [id, ItemCodex.wear_text(ItemData.get_item(id))])
	# what does ONE job (bandage: healing, Ice Pack: stamina) is found more often than what does both, in the rooms and on the things
	var share := {}
	for r in ["bedroom", "kitchen", "bathroom", "study", "living_room", "dining_room"]:
		var pool: Dictionary = ItemData.get_spawn_pool_for_room(r)
		var sum := 0.0
		for n in pool:
			sum += float(pool[n])
		for id in ["006", "011", "010", "007"]:
			share[id] = float(share.get(id, 0.0)) + float(pool.get(ItemData.get_item(id)["name"], 0.0)) / sum
	for one in ["006", "011"]:
		for both in StaminaRules.HEAL_BREATH:
			check(share[one] > share[both] and WorldState.ZOMBIE_LOOT_POOL.count(one) > WorldState.ZOMBIE_LOOT_POOL.count(both), "%s turns up more often than %s (rooms %.3f / %.3f, drops %d / %d)" % [one, both, share[one], share[both], WorldState.ZOMBIE_LOOT_POOL.count(one), WorldState.ZOMBIE_LOOT_POOL.count(both)])
	# the touch overlay's big button names what the hand does: an Ice Pack is USED (it is pressed on, not drunk)
	WorldState.inventory.clear()
	WorldState.add_to_inventory("011")
	HUD.selected_slot = 0
	var ctx: Dictionary = HUD.hand_context()
	check(ctx.get("label", "") == "USE" and ctx.get("action", "") == "item_use", "an Ice Pack in hand: the hand's verb is USE, on the use action (%s)" % str(ctx))
	WorldState.inventory.clear()
	HUD.selected_slot = -1
