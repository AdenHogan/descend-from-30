extends Node

# PROGRESSION tiers 2 + 3 (docs/PROGRESSION.md):
#  - RUN BOONS: this character's first visit to each merchant (25/20/15/10/5) offers a pick-1-of-2
#    boon in the merchant's window, after the upgrade (round 33); it lasts until the time skip.
#  - Descent Valour: the end of a 3-run session scores each run's depth into Valour (profile) and
#    offers up to 3 perks ACQUIRED that session (random, unweighted); buy one to keep forever (max
#    10, tradeable). A permanent perk applies to every new game and leaves the temporary pools.
# Run: godot --headless res://tests/progression_test.tscn

var failures: int = 0
var _saved_slot := 1
var _saved := {}


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== progression test (the merchant's offer of three + descent valour) ===")
	_saved_slot = WorldState.active_slot
	_saved = {"valour": WorldState.valour, "perks": WorldState.permanent_perks.duplicate(),
		"offer": WorldState.valour_offer.duplicate(), "last": WorldState.last_valour.duplicate(true),
		"seed": WorldState._valour_scored_seed, "carry": WorldState.carry_items.duplicate(true)}
	_clear_valour()
	await _test_milestones()
	_test_boon_offer_and_fold()
	_test_seventh_slot()
	_test_boons_are_per_character()
	_test_valour_sources()
	_test_valour_maths()
	_test_session_perks()
	_test_finish_session_offer()
	_test_buy_and_permanence()
	_test_cap_and_trade()
	_test_quest_valour()
	_test_handoff_in_session()
	_test_handoff_next_game()
	await _test_handoff_shop_gift()
	await _test_handoff_ui()
	await _test_legacy_ui()
	await _test_game_over_screen()
	await _test_game_over_layout()
	_test_journal_line()
	_test_desirability_column()
	_test_perk_luck()
	# Leave the profile exactly as we found it — no test purchases leak into real play / other suites.
	WorldState.use_slot(_saved_slot)
	WorldState.valour = _saved["valour"]
	WorldState.permanent_perks = _saved["perks"]
	WorldState.valour_offer = _saved["offer"]
	WorldState.last_valour = _saved["last"]
	WorldState._valour_scored_seed = _saved["seed"]
	WorldState.carry_items = _saved["carry"]
	WorldState.save_profile()
	get_tree().paused = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _test_milestones() -> void:
	# Owner round 48i: "upgrades and boons are essentially the same… merge the two in game and offer three options, only one selectable".
	print("[the merchant makes ONE offer of three — no separate boon step, badge or tab]")
	WorldState.new_game()
	var root := Node.new()
	add_child(root)
	for f in [28, 27, 25, 22]:
		WorldState.note_floor_arrival(root, f)
	root.queue_free()
	check(not WorldState.has_method("note_boon_milestone") and not WorldState.has_method("boon_offer") and not WorldState.has_method("take_boon"),
		"the old boon machinery is gone from WorldState")
	check(not ("run_boons" in WorldState) and not ("pending_boon_floors" in WorldState), "…and its state")
	check(not ("boon_badge" in HUD) and not HUD.has_method("open_boon_offer"), "…and the HUD badge")
	check(Progression.MERCHANT_OFFER == 3, "an offer is three cards")
	var shop = load("res://scripts/shop_ui.gd").new()
	add_child(shop)
	shop.open(25, "Well, well.")
	check(shop.active_tab == "upgrades" and not ("tab_boon_btn" in shop) and not ("boon_box" in shop), "the first visit opens on the offer; there is no boon tab")
	var offer: Array = WorldState.get_upgrade_offer(25)
	check(offer.size() == 3 and offer[0] != offer[1] and offer[1] != offer[2] and offer[0] != offer[2], "three different perks on offer (%s)" % str(offer))
	var cards := 0
	for child in shop.upgrades_box.get_children():
		if child is ShopRow and child.kind == "tile":
			cards += 1
	check(cards == 3, "…three of them on the page (%d)" % cards)
	shop._on_take_upgrade(offer[1])
	check(offer[1] in WorldState.active_upgrades and WorldState.active_upgrades.size() == 1 and shop.active_tab == "shop", "taking one keeps just that one, on to the shop")
	check(WorldState.is_upgrade_offer_resolved(25), "the offer is settled")
	shop.close()
	shop.open(25, "Back again.")
	check(shop.active_tab == "shop", "coming back to 25 offers nothing more")
	shop.queue_free()
	await get_tree().process_frame
	# the merged pool: across games both the merchant's own upgrades and the former boons turn up
	var saw_u := false
	var saw_b := false
	for n in 60:
		WorldState.new_game()
		WorldState.master_seed = 4200 + n
		WorldState.upgrade_offers.clear()
		for id in WorldState.get_upgrade_offer(20):
			saw_u = saw_u or id.begins_with("U_") or not id.begins_with("B_")
			saw_b = saw_b or id.begins_with("B_")
	check(saw_u and saw_b, "the offer draws on both the upgrades and the former boons (%s / %s)" % [saw_u, saw_b])


func _test_boon_offer_and_fold() -> void:
	print("[pick one of three; it lifts the stats through the fold]")
	WorldState.new_game()
	var offer: Array = WorldState.get_upgrade_offer(20)
	check(offer.size() == 3, "three on offer (%s)" % str(offer))
	check(WorldState.get_upgrade_offer(20) == offer, "seeded — a reload offers the same three")
	var before := {"speed": WorldState.get_move_speed_mult(), "stam": WorldState.get_max_stamina(),
		"regen": WorldState.get_stamina_regen_mult(), "dmg": WorldState.get_melee_damage_bonus()}
	WorldState.resolve_upgrade_offer(20, "B_adrenaline")
	check("B_adrenaline" in WorldState.active_upgrades and "B_adrenaline" in WorldState.session_perks, "a former boon is an upgrade now: kept, and recorded for the session")
	check(is_equal_approx(WorldState.get_move_speed_mult(), before["speed"] * 1.20), "Adrenaline = ×1.20 move speed")
	WorldState.resolve_upgrade_offer(15, "B_rage")
	check(WorldState.get_melee_damage_bonus() == int(before["dmg"]) + 2, "Rage = +2 melee, folded like every other upgrade")
	WorldState.upgrade_offers.clear()
	check(not ("B_adrenaline" in WorldState.get_upgrade_offer(10)) and not ("B_rage" in WorldState.get_upgrade_offer(10)), "what you have is never offered again")
	# Everything kept permanently → nothing left to offer; two left → an offer of two.
	var kept := WorldState.permanent_perks.duplicate()
	WorldState.active_upgrades = []
	WorldState.permanent_perks = Progression.offer_pool()
	WorldState.upgrade_offers.clear()
	check(WorldState.get_upgrade_offer(5).is_empty(), "every perk kept for good → an empty offer (the merchant says so and moves on)")
	WorldState.permanent_perks = Progression.offer_pool().slice(2)
	WorldState.upgrade_offers.clear()
	check(WorldState.get_upgrade_offer(5).size() == 2, "two left → an offer of two")
	WorldState.permanent_perks = kept


# OWNER PLAYTEST: "I had already chosen a +1 inventory slot perk, giving me the full six slots. Pack Mule offered another with the stamina tradeoff, but I still only
# have 6 slots and now the -25% stamina debuff. If we are offering a seventh slot, we should give it. But this should be equally rare [sic]. I am getting both of
# these perks in a first run game."
func _test_seventh_slot() -> void:
	print("[the seventh slot is real, and the perk that gives it is the rarest kind]")
	WorldState.new_game()
	WorldState.has_backpack = true
	WorldState.active_upgrades = []
	check(WorldState.get_inventory_slots() == WorldState.MAX_INVENTORY_SLOTS, "no perks: the classic five (%d)" % WorldState.get_inventory_slots())
	WorldState.active_upgrades = ["U_slot"]
	check(WorldState.get_inventory_slots() == 6, "Deep Pockets: six (%d)" % WorldState.get_inventory_slots())
	WorldState.active_upgrades = ["U_slot", "U_db_slotstam"]
	check(WorldState.get_inventory_slots() == 7, "Deep Pockets AND Pack Mule: SEVEN — the offered slot is given (%d)" % WorldState.get_inventory_slots())
	WorldState.inventory.clear()
	var held := 0
	for i in 9:
		if WorldState.add_to_inventory("008"):
			held += 1
	WorldState.sync_overload()
	check(WorldState.inventory.size() == 7 and held >= 7, "…and seven things really fit in the pack (%d)" % WorldState.inventory.size())
	var with_mule: float = WorldState.get_max_stamina()
	WorldState.active_upgrades = ["U_slot"]
	var without_mule: float = WorldState.get_max_stamina()
	check(absf(with_mule - without_mule * 0.75) < 0.51, "…at the price the card promised: -25%% max stamina (%s vs %s)" % [str(with_mule), str(without_mule)])
	WorldState.active_upgrades = ["U_db_slotstam"]
	WorldState.active_upgrades = ["U_db_slotstam"]
	check(WorldState.get_inventory_slots() == 6, "Pack Mule alone is still just the sixth slot (%d)" % WorldState.get_inventory_slots())
	var mule_w: int = int(WorldState.UPGRADE_POOL["U_db_slotstam"]["w"])
	var lowest := 99
	for id in WorldState.UPGRADE_POOL:
		lowest = mini(lowest, int(WorldState.UPGRADE_POOL[id]["w"]))
	check(mule_w == lowest and mule_w < int(WorldState.UPGRADE_POOL["U_slot"]["w"]), "Pack Mule is in the rarest tier of the pool (w %d, the pool's lowest %d; Deep Pockets %d)" % [mule_w, lowest, int(WorldState.UPGRADE_POOL["U_slot"]["w"])])
	WorldState.active_upgrades = []
	WorldState.inventory.clear()


func _test_boons_are_per_character() -> void:
	print("[an upgrade is kept for the whole arc — a save keeps it, the time skip does not take it; an old save's boons become upgrades]")
	WorldState.new_game()
	WorldState.active_upgrades = ["B_rage"]
	WorldState.save_game("res://scenes/hallway.tscn", false)
	WorldState.active_upgrades = []
	WorldState.load_game()
	check(WorldState.active_upgrades == ["B_rage"], "a save keeps it")
	WorldState.advance_run()
	check(WorldState.active_upgrades == ["B_rage"], "the next character keeps it")
	# a save written before the merge carried `run_boons`: they come back as upgrades, once
	WorldState.save_game("res://scenes/hallway.tscn", false)
	var save_path: String = WorldState.slot_save_path()
	var jf := FileAccess.open(save_path, FileAccess.READ)
	var raw: String = jf.get_as_text() if jf != null else ""
	if jf != null:
		jf.close()
	var data = JSON.parse_string(raw) if raw != "" else null
	if data == null:
		check(false, "could not read the save back to age it (%s)" % save_path)
	else:
		data["run_boons"] = ["B_steady", "B_rage"]
		data["active_upgrades"] = ["U_slot"]
		var wf := FileAccess.open(save_path, FileAccess.WRITE)
		wf.store_string(JSON.stringify(data))
		wf.close()
		WorldState.active_upgrades = []
		WorldState.load_game()
		check("U_slot" in WorldState.active_upgrades and "B_steady" in WorldState.active_upgrades and "B_rage" in WorldState.active_upgrades
			and WorldState.active_upgrades.size() == 3, "an old save's boons are folded into the upgrades, none doubled (%s)" % str(WorldState.active_upgrades))
	WorldState.delete_save()


func _test_valour_sources() -> void:
	# Owner round 48i: Valour from "enemies felled, nodes scavenged, apartments investigated, quests, NPCs aided, successful descents, depth".
	print("[Valour is earned by what a descent is made of: the dead felled, things searched, flats looted — as well as depth, quests, residents, escaping]")
	check(Progression.valour_for_run(30, false, 0, 0, 0, 7, 0, 0) == 0 and Progression.valour_for_run(30, false, 0, 0, 0, 8, 0, 0) == 1, "eight of the dead = 1 Valour")
	check(Progression.valour_for_run(30, false, 0, 0, 0, 0, 4, 0) == 0 and Progression.valour_for_run(30, false, 0, 0, 0, 0, 5, 0) == 1, "five things searched = 1 Valour")
	check(Progression.valour_for_run(30, false, 0, 0, 0, 0, 0, 3) == 3 * Progression.VALOUR_PER_FLAT, "each flat looted adds %d" % Progression.VALOUR_PER_FLAT)
	check(Progression.valour_for_run(15, false, 0, 0, 0, 16, 10, 2) == 18 + 2 + 2 + 2 * Progression.VALOUR_PER_FLAT, "they add to depth, not replace it")
	check(Progression.valour_for_run(15, false, 2, 1) == 18 + 16 + 4, "the old call shape still scores the same")
	# the tallies are stamped into the chronicle when a run ends, and finish_session scores them
	WorldState.new_game()
	WorldState.run_kills = 40
	WorldState.run_scavenged = 25
	WorldState.run_apartments_looted = ["2901", "2902", "2803"]
	WorldState.set_run_outcome(1, "dead")
	var e: Dictionary = WorldState.run_chronicle[0]
	check(int(e["kills"]) == 40 and int(e["nodes"]) == 25 and int(e["flats"]) == 3, "the run's tallies are stamped when it ends (%s/%s/%s)" % [e["kills"], e["nodes"], e["flats"]])
	WorldState.advance_run()
	check(WorldState.run_kills == 0 and int(WorldState.run_chronicle[0]["kills"]) == 40, "the next character starts at zero; the dead one's tally stays")
	WorldState.run_chronicle[0]["deepest_floor"] = 20
	WorldState.run_chronicle[1]["outcome"] = "fell"
	WorldState.run_chronicle[2]["outcome"] = "fell"
	WorldState.run_chronicle[1]["deepest_floor"] = 30
	WorldState.run_chronicle[2]["deepest_floor"] = 30
	WorldState._valour_scored_seed = 0
	WorldState.last_valour = {}
	var res: Dictionary = WorldState.finish_session()
	var r0: Dictionary = res["runs"][0]
	check(int(r0["kills"]) == 40 and int(r0["valour"]) == Progression.valour_for_run(20, false, 0, 0, 0, 40, 25, 3), "finish_session scores them (%s)" % str(r0))
	var summ: Array = []
	WorldState.run_kills = 16
	WorldState.run_scavenged = 10
	WorldState.run_apartments_looted = ["1", "2"]
	for row in WorldState.run_summary():
		if String(row[0]) == "Descent Valour":
			summ = row
	check(not summ.is_empty() and String(summ[1]) == "+%d" % Progression.valour_for_run(0, true, 0, 0, 0, 16, 10, 2), "the escape card's Valour line counts them too (%s)" % str(summ))
	_clear_valour()


func _clear_valour() -> void:
	WorldState.valour = 0
	WorldState.permanent_perks = []
	WorldState.valour_offer = []
	WorldState.last_valour = {}
	WorldState._valour_scored_seed = 0
	WorldState.carry_items = []


func _test_valour_maths() -> void:
	print("[Valour per run: depth, weighted toward the bottom, + a bonus for walking out]")
	check(Progression.valour_for_run(30, false) == 0, "never left floor 30 → 0")
	check(Progression.valour_for_run(25, false) == 5, "5 floors → 5")
	check(Progression.valour_for_run(15, false) == 18, "15 floors → 15 + 3 = 18")
	check(Progression.valour_for_run(10, false) == 26, "20 floors → 20 + 6 = 26")
	check(Progression.valour_for_run(0, true) == 55, "escaped → 30 + 15 + 10 = 55")
	var prev := -1
	var mono := true
	for f in range(30, -1, -1):
		var v := Progression.valour_for_run(f, false)
		mono = mono and v > prev
		prev = v
	check(mono, "every floor deeper is worth strictly more")
	check(Progression.valour_for_run(15, false, 2, 1) == 18 + 16 + 4, "quests (+8 each) and NPCs aided (+4 each) add on")
	check(Progression.valour_for_run(0, true, 0, 0, 95) == 55 + 95, "the kit scrapped at the door adds on")
	check(Progression.valour_for_run(10, false, 0, 0, 95) == 26, "…only for a character who actually walked out")
	print("[THE DOOR: every weapon melts for its worth; leaving one forfeits it AND the brave bonus]")
	var lv4 := _hammer_lv3()
	lv4.level = 4
	var lv1 := ItemInstance.new()
	lv1.setup("001")
	lv1.level = 2                                   # an UPGRADED knife
	var plain := ItemInstance.new()
	plain.setup("014")                              # a Lv1 bat — not upgraded
	var junk := ItemInstance.new()
	junk.setup("024")
	var tool := ItemInstance.new()
	tool.setup("019")                               # a toolbox
	check(Progression.door_worth(lv4) == Progression.DOOR_WORTH[4] and Progression.door_worth(lv1) == Progression.DOOR_WORTH[2],
		"upgraded weapons are worth Valour by level")
	check(Progression.door_worth(plain) == 0 and Progression.door_worth(junk) == 0 and Progression.door_worth(tool) == 0,
		"a Lv1 weapon, junk or a tool melt for NOTHING (no stuffing pockets for Valour)")
	check(Progression.door_valour([plain, junk, tool, plain], -1) == 0, "a kit with no upgraded weapon earns nothing — not even the brave bonus")
	var kit := [lv4, lv1, junk, plain]
	var all_v: int = Progression.door_valour(kit, -1)
	check(all_v == Progression.DOOR_BRAVE_BONUS + Progression.DOOR_WORTH[4] + Progression.DOOR_WORTH[2], "scrap it all: bonus + every upgraded weapon (%d)" % all_v)
	check(Progression.door_valour(kit, 0) == Progression.DOOR_WORTH[2], "keep the legendary: only the knife melts (%d)" % Progression.door_valour(kit, 0))
	check(all_v - Progression.door_valour(kit, 0) == Progression.DOOR_BRAVE_BONUS + Progression.DOOR_WORTH[4],
		"the price of keeping it = its worth + the brave bonus")
	var heir := _hammer_lv3()
	heir.level = 5
	heir.forge_paid = 100
	check(Progression.door_worth(heir) == Progression.DOOR_WORTH[5] + 20, "an heirloom counts a share of the scrap already put in (+20)")
	var worths: Array = []
	for l in range(1, 8):
		worths.append(Progression.DOOR_WORTH[l])
	var rising := true
	for i in range(1, worths.size()):
		rising = rising and worths[i] > worths[i - 1]
	check(rising, "every level is worth more at the door")
	print("[the session score counts what each escape scrapped at the door]")
	_clear_valour()
	WorldState.new_game()
	for i in 3:
		WorldState.run_chronicle[i]["deepest_floor"] = 0
		WorldState.set_run_outcome(i + 1, "survived")
	WorldState.current_run = 2
	WorldState.inventory = [lv4, lv1]
	var door2: int = WorldState.note_door_scrap(true)
	check(door2 == all_v and WorldState.chronicle_entry(2)["braved"], "run 2 braved: its kit scrapped for %d" % door2)
	WorldState.current_run = 3
	WorldState.inventory = [lv1]
	check(WorldState.note_door_scrap(false) == Progression.DOOR_WORTH[2], "run 3 left something: the rest melts, no bonus")
	WorldState.current_run = 1
	WorldState.inventory = [plain, junk]
	check(WorldState.note_door_scrap(true) == 0, "run 1 had nothing upgraded: no choice, no Valour at the door")
	WorldState.current_run = 3
	var s: Dictionary = WorldState.finish_session()
	check(int(s.get("total", -1)) == 3 * 55 + door2 + Progression.DOOR_WORTH[2], "3 escapes + the door (got %s)" % str(s.get("total")))
	var old := WorldState._blank_chronicle_entry()
	old.erase("door_valour")
	old["braved"] = true
	check(WorldState._door_valour_of(old) == Progression.DOOR_BRAVE_BONUS, "an older save's braved escape scores the bonus")
	_clear_valour()
	WorldState.save_profile()


func _test_session_perks() -> void:
	print("[the session records every perk acquired — at any merchant, across all 3 runs]")
	WorldState.new_game()
	check(WorldState.session_perks.is_empty(), "a new game starts with none")
	WorldState.resolve_upgrade_offer(25, "U_slot")
	WorldState.resolve_upgrade_offer(20, "B_rage")
	check("U_slot" in WorldState.session_perks and "B_rage" in WorldState.session_perks, "both picks recorded")
	WorldState.advance_run()
	check("B_rage" in WorldState.session_perks and "B_rage" in WorldState.active_upgrades, "the time skip keeps them (they last the arc) and the session record")
	WorldState.save_game("res://scenes/hallway.tscn", false)
	WorldState.session_perks = []
	WorldState.load_game()
	check("U_slot" in WorldState.session_perks and "B_rage" in WorldState.session_perks, "saved with the game")
	WorldState.delete_save()
	WorldState.new_game()
	check(WorldState.session_perks.is_empty(), "…and a new game clears it")


func _finish(depths: Array, outcomes: Array, perks: Array) -> Dictionary:
	WorldState.new_game()
	for i in 3:
		WorldState.run_chronicle[i]["deepest_floor"] = depths[i]
		WorldState.set_run_outcome(i + 1, outcomes[i])
	for id in perks:
		WorldState.note_perk_acquired(id)
	return WorldState.finish_session()


func _test_finish_session_offer() -> void:
	print("[the session's end: Valour banked to the profile + up to 3 of ITS perks offered]")
	_clear_valour()
	var res := _finish([15, 10, 0], ["dead", "dead", "survived"], ["U_slot", "U_melee_s", "B_rage", "U_quiet_s", "B_eye"])
	check(int(res["total"]) == 18 + 26 + 55, "18 + 26 + 55 = %d" % int(res["total"]))
	check(WorldState.valour == 99, "banked")
	check(WorldState.valour_offer.size() == Progression.OFFER_COUNT, "3 offered")
	var ok := true
	for id in WorldState.valour_offer:
		ok = ok and id in ["U_slot", "U_melee_s", "B_rage", "U_quiet_s", "B_eye"]
	check(ok, "only perks acquired this session (%s)" % str(WorldState.valour_offer))
	check(WorldState.finish_session()["total"] == 99 and WorldState.valour == 99, "scoring twice never banks twice")
	WorldState.load_profile()
	check(WorldState.valour == 99 and WorldState.valour_offer.size() == 3, "Valour + the offer live in the PROFILE")
	# Uniform (no weighting): over many rolls every acquired perk turns up about equally often.
	var counts := {}
	for n in 300:
		WorldState._valour_scored_seed = 0
		WorldState.last_valour = {}
		WorldState.finish_session()
		for id in WorldState.valour_offer:
			counts[id] = int(counts.get(id, 0)) + 1
	var lo := 999
	var hi := 0
	for id in counts:
		lo = mini(lo, counts[id])
		hi = maxi(hi, counts[id])
	check(counts.size() == 5 and lo > 120 and hi < 240, "unweighted draw (each ≈180/300: %s)" % str(counts))
	_clear_valour()
	_finish([29, 30, 30], ["dead", "dead", "dead"], ["U_speed_s"])
	check(WorldState.valour_offer == ["U_speed_s"], "one perk acquired → one offered")
	_clear_valour()
	_finish([29, 30, 30], ["dead", "dead", "dead"], [])
	check(WorldState.valour_offer.is_empty() and WorldState.valour == 1, "nothing acquired → no offer, Valour still banked")
	_clear_valour()


func _test_buy_and_permanence() -> void:
	print("[buy one → it's on for every new game, and gone from the temporary pools]")
	_clear_valour()
	_finish([0, 0, 0], ["survived", "survived", "survived"], ["U_slot"])
	check(WorldState.valour == 165, "three escapes = 165")
	WorldState.valour = 165
	check(WorldState.buy_permanent("U_slot").contains("550"), "too poor: Deep Pockets costs 550 — a goal across games")
	WorldState.valour = 600
	check(WorldState.buy_permanent("U_melee_s") != "", "only what's on offer can be bought")
	check(WorldState.buy_permanent("U_slot") == "" and WorldState.valour == 50, "bought (600 − 550 = 50)")
	check(WorldState.valour_offer.is_empty(), "one purchase per session — the offer closes")
	WorldState.new_game()
	check(WorldState.get_inventory_slots() == WorldState.MAX_INVENTORY_SLOTS + 1, "a NEW game starts with the extra slot unlocked")
	var in_pool := false
	for f in [25, 20, 15, 10, 5]:
		in_pool = in_pool or "U_slot" in WorldState.get_upgrade_offer(f)
	for r in 3:
		WorldState.current_run = r + 1
		WorldState.upgrade_offers.clear()
		for f in [25, 20, 15, 10, 5]:
			in_pool = in_pool or "U_slot" in WorldState.get_upgrade_offer(f)
	check(not in_pool, "Deep Pockets never shows at the merchant again")
	WorldState.permanent_perks.append("B_rage")
	var boon_seen := false
	for f in WorldState.MERCHANT_FLOORS:
		WorldState.upgrade_offers.clear()
		boon_seen = boon_seen or "B_rage" in WorldState.get_upgrade_offer(f)
	check(not boon_seen, "a permanent boon leaves the merchant's pool too")
	check(WorldState.get_melee_damage_bonus() >= 2, "…and applies (Rage +2 melee)")
	WorldState.load_profile()
	check(WorldState.permanent_perks == ["U_slot"], "saved in the profile (the unsaved test add is gone)")
	# Never offered what you already keep.
	WorldState.last_valour = {}
	WorldState._valour_scored_seed = 0
	WorldState.note_perk_acquired("U_slot")
	WorldState.note_perk_acquired("U_heal")
	WorldState.finish_session()
	check(WorldState.valour_offer == ["U_heal"], "a perk you already keep is never offered")
	WorldState.decline_valour_offer()
	check(WorldState.valour_offer.is_empty() and WorldState.valour == 50, "declining keeps the Valour for later")
	_clear_valour()


func _test_cap_and_trade() -> void:
	print("[10 kept at most — a new one means trading one out; the collection trades out too]")
	_clear_valour()
	WorldState.permanent_perks = ["U_stam_s", "U_stam_m", "U_regen_s", "U_sprint_s", "U_speed_s",
		"U_melee_s", "U_push", "U_head_s", "U_acc", "U_listen"]
	WorldState.valour_offer = ["U_heal"]
	WorldState.valour = 1000
	check(WorldState.buy_permanent("U_heal").contains("full"), "full: must pick one to trade out")
	check(WorldState.buy_permanent("U_heal", "U_heal_nope") != "", "…one you actually hold")
	var refund := Progression.trade_refund("U_stam_s")
	check(WorldState.buy_permanent("U_heal", "U_stam_s") == "", "traded Second Wind for Field Medic")
	check(WorldState.permanent_perks.size() == 10 and "U_heal" in WorldState.permanent_perks and not ("U_stam_s" in WorldState.permanent_perks), "still 10, swapped")
	check(WorldState.valour == 1000 + refund - Progression.perk_cost("U_heal"), "refund %d, cost %d" % [refund, Progression.perk_cost("U_heal")])
	var before := WorldState.valour
	check(WorldState.trade_out_permanent("U_push") == Progression.trade_refund("U_push") and WorldState.valour > before, "trading out from the collection refunds part")
	check(WorldState.permanent_perks.size() == 9, "…and frees a slot")
	_clear_valour()


func _test_quest_valour() -> void:
	print("[quests completed + NPCs aided count toward the session's Valour]")
	_clear_valour()
	WorldState.new_game()
	WorldState.note_quest_completed()
	WorldState.note_npc_aided()
	WorldState.note_npc_aided()
	WorldState.current_run = 2
	WorldState.note_quest_completed()
	for i in 3:
		WorldState.run_chronicle[i]["deepest_floor"] = 30
		WorldState.set_run_outcome(i + 1, "dead")
	var res: Dictionary = WorldState.finish_session()
	check(int(res["total"]) == 8 + 4 + 4 + 8, "run 1: a quest + 2 aided, run 2: a quest → 24 (%d)" % int(res["total"]))
	check(int(res["runs"][0]["quests"]) == 1 and int(res["runs"][0]["npcs"]) == 2, "the breakdown carries the counts")
	_clear_valour()


func _hammer_lv3() -> ItemInstance:
	var h := ItemInstance.new()
	h.setup("002")
	h.level = 3
	h.perks = ["H_heavy", "H_sweep"]
	h.current_durability = 7
	return h


func _test_handoff_in_session() -> void:
	print("[THE DOOR: a left item is stashed for the NEXT GAME — never this session's next characters]")
	_clear_valour()
	WorldState.new_game()
	var key := ItemInstance.new()
	key.setup_key("022", "2903")
	var notes := ItemInstance.new()
	notes.setup("033")
	var h := _hammer_lv3()
	var plain := ItemInstance.new()
	plain.setup("014")
	var med := ItemInstance.new()
	med.setup("007")
	WorldState.inventory = [key, notes, h, plain, med]
	check(WorldState.handoff_candidates() == [2], "ONLY upgraded weapons can be left — not keys, cash, a Lv1 bat or a medkit (%s)" % str(WorldState.handoff_candidates()))
	check(WorldState.leave_for_next(3) == "" and WorldState.leave_for_next(4) == "", "…refused for the Lv1 bat and the medkit")
	WorldState.inventory = [key, notes, h]
	check(WorldState.leave_for_next(0) == "", "…refused for a key")
	check(WorldState.leave_for_next(2) == "Hammer Lv3" and WorldState.inventory.size() == 2, "the hammer is left behind")
	check(WorldState.chronicle_entry(1)["left_behind"] == "Hammer Lv3", "the chronicle remembers it")
	check(not WorldState.handoff_pending(), "NOT with this game's shopkeeper")
	check(WorldState.carry_items.is_empty() and WorldState.door_stash_pending.size() == 1,
		"not in the profile until the exit is committed (a quit mid-card can't duplicate it)")
	WorldState.set_run_outcome(1, "survived")
	WorldState.advance_run()
	WorldState.commit_door_stash()
	check(WorldState.door_stash_pending.is_empty() and WorldState.carry_items.size() == 1, "committed → the profile's stash")
	check(WorldState.inventory.is_empty() and not WorldState.handoff_pending(), "character 2 doesn't get it — not in pockets, not at the shop")
	WorldState.advance_run()
	check(not WorldState.handoff_pending(), "…nor character 3")
	WorldState.carry_items = []
	WorldState.load_profile()
	check(WorldState.carry_items.size() == 1, "the stash survives in the profile")
	WorldState.new_game()
	check(WorldState.handoff_pending() and WorldState.carry_items.is_empty(), "the NEXT game's shopkeeper has it")
	var res: Dictionary = WorldState.collect_handoff_gifts()
	check(res["given"] == ["Hammer Lv3"] and not WorldState.handoff_pending(), "collected from the shopkeeper")
	var got = WorldState.inventory[0]
	check(got.item_id == "002" and got.level == 3 and got.perks == ["H_heavy", "H_sweep"] and got.current_durability == 7,
		"same hammer: Lv3, its perks, its wear")
	check(WorldState.collect_handoff_gifts()["given"].is_empty(), "…only once")
	print("[full pockets: the shopkeeper keeps it — never lost]")
	WorldState.handoff_items = [WorldState.instance_to_dict(_hammer_lv3())]
	WorldState.inventory = []
	for i in WorldState.get_inventory_slots():
		var j := ItemInstance.new()
		j.setup("024")
		WorldState.inventory.append(j)
	res = WorldState.collect_handoff_gifts()
	check(res["given"].is_empty() and res["kept"] == ["Hammer Lv3"] and WorldState.handoff_pending(), "no room → kept for later")
	WorldState.inventory.remove_at(0)
	check(WorldState.collect_handoff_gifts()["given"] == ["Hammer Lv3"], "room made → handed over")
	print("[two escapes in a session → both stashed for the next game]")
	WorldState.carry_items = []
	WorldState.inventory = [_hammer_lv3(), _hammer_lv3()]
	WorldState.leave_for_next(0)
	WorldState.commit_door_stash()
	WorldState.leave_for_next(0)
	WorldState.commit_door_stash()
	check(WorldState.carry_items.size() == 2 and WorldState.handoff_items.is_empty(), "both stashed, none this game")
	print("[quit mid-card: an uncommitted stash is dropped on a load — the item is still in that save's pockets]")
	WorldState.carry_items = []
	WorldState.inventory = [_hammer_lv3()]
	WorldState.save_game("res://scenes/lobby.tscn", false)
	WorldState.leave_for_next(0)
	WorldState.load_game()
	WorldState.delete_save()
	check(WorldState.door_stash_pending.is_empty() and WorldState.carry_items.is_empty(), "not stashed")
	check(WorldState.inventory.size() == 1 and WorldState.inventory[0].item_id == "002", "still in the pockets — never duplicated, never lost")
	_clear_valour()
	WorldState.save_profile()


func _test_handoff_next_game() -> void:
	print("[escaping the THIRD run: the shopkeeper keeps it for the next game (and anything unclaimed)]")
	_clear_valour()
	WorldState.new_game()
	WorldState.current_run = 3
	WorldState.inventory = [_hammer_lv3()]
	WorldState.leave_for_next(0)
	WorldState.commit_door_stash()
	check(not WorldState.handoff_pending() and WorldState.carry_items.size() == 1, "it waits in the PROFILE, not this game")
	WorldState.carry_items = []
	WorldState.load_profile()
	check(WorldState.carry_items.size() == 1, "saved in the profile")
	WorldState.new_game()
	check(WorldState.inventory.is_empty() and WorldState.handoff_pending(), "the next game's shopkeeper has it (not the pockets)")
	check(WorldState.carry_items.is_empty(), "moved out of the profile…")
	WorldState.load_profile()
	check(WorldState.carry_items.is_empty(), "…for good (no second copy next game)")
	print("[an UNCLAIMED gift when the session ends goes to the next game — never lost]")
	for i in 3:
		WorldState.run_chronicle[i]["deepest_floor"] = 30
		WorldState.set_run_outcome(i + 1, "dead")
	WorldState.finish_session()
	check(not WorldState.handoff_pending() and WorldState.carry_items.size() == 1, "unclaimed → carried to the next game")
	WorldState.new_game()
	check(WorldState.handoff_pending(), "…and the next game's shopkeeper has it")
	WorldState.new_game()
	check(not WorldState.handoff_pending(), "a later new game has nothing (collected or not, it moved once)")
	_clear_valour()
	WorldState.save_profile()


func _test_handoff_shop_gift() -> void:
	print("[the shop: greeting hints at it; after the visit's upgrade pick, it's given free]")
	WorldState.new_game()
	WorldState.handoff_items = [WorldState.instance_to_dict(_hammer_lv3())]
	WorldState.inventory = []
	WorldState.current_floor = 25
	var shop = load("res://scenes/shop_ui.tscn").instantiate()
	add_child(shop)
	await get_tree().process_frame
	shop.open(25, "Well, look who it is.")
	check(shop.dialogue_label.text.contains("was left for you"), "the greeting hints something's waiting")
	check(WorldState.inventory.is_empty(), "…but nothing before the upgrade is settled")
	shop._show_tab("shop")                              # peeking at the shop first doesn't release it
	check(WorldState.inventory.is_empty() and WorldState.handoff_pending(), "no gift until the upgrade is resolved")
	var pair: Array = WorldState.get_upgrade_offer(25)
	shop._on_take_upgrade(pair[0])
	check(WorldState.inventory.size() == 1 and WorldState.inventory[0].level == 3, "after the upgrade pick: the hammer, free")
	check(shop.dialogue_label.text.contains("Free."), "the shop says so (%s)" % shop.dialogue_label.text)
	check(not WorldState.handoff_pending(), "nothing left waiting")
	shop.close()
	shop._show_tab("shop")
	check(WorldState.inventory.size() == 1, "re-opening doesn't hand out a second one")
	shop.queue_free()
	await get_tree().process_frame


func _test_handoff_ui() -> void:
	print("[the handoff panel: pick one, or leave nothing — it never leaves the exit waiting]")
	WorldState.new_game()
	WorldState.inventory = [_hammer_lv3()]
	var ui = preload("res://scripts/handoff_ui.gd").new()
	add_child(ui)
	var got := [-99]
	ui.decided.connect(func(s): got[0] = s)
	ui.open()
	check(ui.visible and get_tree().paused, "it opens and pauses")
	ui.close()                                   # ESC / ✕
	check(got[0] == -1 and not ui.visible and not get_tree().paused, "closing = take everything (-1), play resumes")
	ui.choose(0)
	check(got[0] == -1, "it answers only once")
	ui.queue_free()
	var ui2 = preload("res://scripts/handoff_ui.gd").new()
	add_child(ui2)
	ui2.decided.connect(func(s): got[0] = s)
	ui2.open()
	ui2.choose(0)
	check(got[0] == 0, "picking an item reports its slot")
	ui2.queue_free()
	get_tree().paused = false
	await get_tree().process_frame


func _test_legacy_ui() -> void:
	print("[the profile screen's LEGACY panel: collection + trade out]")
	var ps = load("res://scenes/profile_select.tscn").instantiate()
	add_child(ps)
	await get_tree().process_frame
	check(ps.get_node_or_null("Nav/LegacyButton") != null, "the profile screen has a LEGACY button")
	ps.set("_selected", _saved_slot)       # stay on the slot whose profile we restore at the end
	WorldState.permanent_perks = ["U_quiet_s", "B_eye"]
	WorldState.valour = 0
	WorldState.save_profile()
	ps.open_legacy()
	var ui = ps.get("_legacy_ui")
	check(ui != null and ui.visible and ui.tab == "collection", "it opens on the collection (no offer waiting)")
	check(ui.trade_out("B_eye") == 0 and "B_eye" in WorldState.permanent_perks, "first press only arms the trade")
	check(ui.trade_out("B_eye") > 0 and not ("B_eye" in WorldState.permanent_perks), "second press trades it out")
	ui.close()
	get_tree().paused = false
	ps.queue_free()
	_clear_valour()
	await get_tree().process_frame


func _test_game_over_screen() -> void:
	print("[the end-of-session screen shows the Valour and opens the offer]")
	_clear_valour()
	_finish([12, 20, 0], ["dead", "dead", "survived"], ["U_slot", "B_rage", "U_heal"])
	WorldState.valour = 2000
	var go = load("res://scenes/game_over.tscn").instantiate()
	add_child(go)
	await get_tree().process_frame
	var txt := ""
	for c in go.find_children("*", "Label", true, false):
		txt += c.text + "\n"
	check(txt.contains("Descent Valour") and txt.contains("+%d" % int(WorldState.last_valour["total"])), "the Valour total is on screen")
	go.open_legacy()
	var ui = go.legacy_ui
	check(ui != null and ui.visible and ui.tab == "offer", "the offer tab opens")
	var pick: String = WorldState.valour_offer[0]
	check(ui.buy(pick) == "" and pick in WorldState.permanent_perks and ui.tab == "collection", "buying from the screen keeps it (→ collection)")
	ui.close()
	get_tree().paused = false
	go.queue_free()
	_clear_valour()
	# Full collection from the UI: first press asks which to trade out, then trades.
	WorldState.permanent_perks = ["U_stam_s", "U_stam_m", "U_regen_s", "U_sprint_s", "U_speed_s",
		"U_melee_s", "U_push", "U_head_s", "U_acc", "U_listen"]
	WorldState.valour_offer = ["U_heal"]
	WorldState.valour = 1000
	var ui2 = preload("res://scripts/legacy_ui.gd").new()
	add_child(ui2)
	ui2.open()
	check(ui2.buy("U_heal") == "full" and not ("U_heal" in WorldState.permanent_perks), "full → asks for a trade first")
	check(ui2.buy("U_heal", "U_push") == "" and "U_heal" in WorldState.permanent_perks and not ("U_push" in WorldState.permanent_perks), "picking one trades it for the new perk")
	ui2.close()
	ui2.queue_free()
	get_tree().paused = false
	_clear_valour()
	await get_tree().process_frame


# What is wrong with the end screen's layout, as strings (empty = fine): a line or button that runs off the screen, is not centred on it,
# or a label whose text is not centred inside its own box.
func _screen_problems(go: Node, vp: Vector2) -> Array:
	var out: Array = []
	for c in go.find_children("*", "Control", true, false):
		if not (c is Label or c is Button):
			continue
		var r: Rect2 = c.get_global_rect()
		var tag := "%s [%s]" % [c.name, c.text.left(24)]
		if r.position.x < -0.5 or r.end.x > vp.x + 0.5:
			out.append("%s runs off the screen (%.0f..%.0f of %.0f)" % [tag, r.position.x, r.end.x, vp.x])
		if absf((r.position.x + r.end.x) * 0.5 - vp.x * 0.5) > 1.5:
			out.append("%s is centred on %.1f, not %.1f" % [tag, (r.position.x + r.end.x) * 0.5, vp.x * 0.5])
		if c is Label and c.horizontal_alignment != HORIZONTAL_ALIGNMENT_CENTER:
			out.append("%s is not centre-aligned" % tag)
		if c is Label and c.get_minimum_size().x > r.size.x + 0.5:
			out.append("%s is wider than its box (%.0f > %.0f)" % [tag, c.get_minimum_size().x, r.size.x])
	return out


func _test_game_over_layout() -> void:
	# Owner round 49d (a full-screen, fit-to-aspect window): the fixed-size, non-wrapping labels grew rightward from their left edge, so the
	# run lines ran off the screen and the block sat off-centre. Every line must now sit INSIDE the screen and be centred on it, however long
	# the tallies get.
	print("[the end screen: every line inside the screen and centred, even with huge tallies]")
	_clear_valour()
	_finish([27, 22, 22], ["dead", "dead", "dead"], [])
	var long := {"valour": 42, "deepest": 22, "kills": 142, "nodes": 99, "flats": 30, "quests": 12, "npcs": 15, "escaped": false}
	WorldState.last_valour = {"runs": [long.duplicate(), long.duplicate(), long.duplicate()], "total": 126}
	WorldState.valour = 106
	var go = load("res://scenes/game_over.tscn").instantiate()
	add_child(go)
	for i in 3:
		await get_tree().process_frame
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var col = go.find_child("Column", true, false)
	check(col != null, "the text column exists")
	var n := 0
	for c in go.find_children("*", "Control", true, false):
		if c is Label or c is Button:
			n += 1
	check(n >= 8, "the screen has its lines and buttons (%d)" % n)
	var probs: Array = _screen_problems(go, vp)
	check(probs.is_empty(), "every line and button is inside the screen and centred (%s)" % "; ".join(probs))
	var top := 1.0e9
	var bottom := -1.0e9
	for c in col.get_children():
		var r: Rect2 = c.get_global_rect()
		top = minf(top, r.position.y)
		bottom = maxf(bottom, r.end.y)
	check(top >= 0.0 and bottom <= vp.y + 0.5, "the content fits the screen height (%.0f..%.0f of %.0f)" % [top, bottom, vp.y])
	# The checker itself can fail: a line that does not wrap, and a left-aligned one, are each reported.
	var bad := Label.new()
	bad.text = "x".repeat(260)
	bad.autowrap_mode = TextServer.AUTOWRAP_OFF
	col.add_child(bad)
	var bad2 := Label.new()
	bad2.text = "left"
	bad2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(bad2)
	for i in 3:
		await get_tree().process_frame
	var seen: String = "; ".join(_screen_problems(go, vp))
	check(seen.contains("wider than its box") or seen.contains("runs off"), "(the check catches a line that does not wrap)")
	check(seen.contains("not centre-aligned"), "(…and a left-aligned one)")
	go.queue_free()
	_clear_valour()
	await get_tree().process_frame


func _test_journal_line() -> void:
	print("[the journal shows the merchant upgrades + the permanent boons]")
	WorldState.active_upgrades = ["B_rage"]
	WorldState.permanent_perks = ["U_heal"]
	HUD.character_panel.open()
	var words := []
	for s in HUD.character_panel.book.spots.map(func(x): return str(x["id"])).filter(func(id): return id.begins_with("u:")):
		HUD.character_panel.book.light(s)
		words.append(HUD.character_panel.book.slip.get_meta("words")[0])
	HUD.character_panel.close()
	check(words == ["Rage", "Field Medic"], "their pictures are on the first page, and pointing at one names it (%s)" % str(words))
	WorldState.active_upgrades = []
	WorldState.permanent_perks = []


func _test_desirability_column() -> void:
	print("[every perk carries a desirability 1-5; the perk table doc is generated and current]")
	var bad: Array = []
	for id in WorldState.UPGRADE_POOL:
		var d = WorldState.UPGRADE_POOL[id].get("d", null)
		if typeof(d) != TYPE_INT or d < 1 or d > 5:
			bad.append(id)
	for id in Progression.RUN_BOONS:
		var d = Progression.RUN_BOONS[id].get("d", null)
		if typeof(d) != TYPE_INT or d < 1 or d > 5:
			bad.append(id)
	check(bad.is_empty(), "no perk is missing its desirability (%s)" % str(bad))
	var f := FileAccess.open("res://docs/PERKS.md", FileAccess.READ)
	var doc: String = f.get_as_text() if f != null else ""
	check(doc == Progression.perk_table_markdown(),
		"docs/PERKS.md matches the data (stale → run godot --headless res://tools/perk_table.tscn)")
	check(doc.contains("`U_fortune`") and doc.contains("`B_rage`"), "…and lists both halves of the merchant's pool")


# Mean desirability of what a draw hands out, over many seeds.
func _mean_d(samples: Array) -> float:
	var t := 0.0
	for id in samples:
		t += Progression.desirability(id)
	return t / maxf(1.0, float(samples.size()))


func _test_perk_luck() -> void:
	print("[Fortune's Favour: offers lean toward desirable perks — still only ever what you selected]")
	check(is_equal_approx(Progression.desire_weight("U_slot", 0.0), 1.0) and is_equal_approx(Progression.desire_weight("U_db_headslow", 0.0), 1.0),
		"no luck → every perk weighs the same as before")
	check(Progression.desire_weight("U_slot", 1.0) > 2.0 and Progression.desire_weight("U_db_headslow", 1.0) < 0.5,
		"with luck a d5 perk is >2x likelier, a d1 <0.5x")
	# The MECHANISM's size, independent of the ratings: pit the highest-rated perk against the lowest
	# in a single draw; how often the high one wins must match the formula for whatever their d are.
	var ids: Array = WorldState.UPGRADE_POOL.keys()
	ids.sort_custom(func(a, b): return Progression.desirability(a) > Progression.desirability(b))
	var hi: String = ids[0]
	var lo: String = ids[ids.size() - 1]
	var expect: float = Progression.desire_weight(hi, 1.0) / (Progression.desire_weight(hi, 1.0) + Progression.desire_weight(lo, 1.0))
	var mrng := RandomNumberGenerator.new()
	mrng.seed = 11
	var wins := 0
	for n in 4000:
		if Progression.weighted_draw(mrng, [hi, lo], 1, 1.0)[0] == hi:
			wins += 1
	check(absf(wins / 4000.0 - expect) < 0.03, "the tilt matches its formula (%s d%d vs %s d%d: %.3f, expected %.3f)" % [hi,
		Progression.desirability(hi), lo, Progression.desirability(lo), wins / 4000.0, expect])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var two: Array = Progression.weighted_draw(rng, ["U_slot"], 3, 1.0)
	check(two == ["U_slot"], "a short pool gives what it has — no duplicates")
	var many: Array = Progression.weighted_draw(rng, ["U_slot", "U_heal", "U_push", "U_listen"], 4, 1.0)
	var uniq := {}
	for id in many:
		uniq[id] = true
	check(many.size() == 4 and uniq.size() == 4, "a full draw never repeats")
	WorldState.new_game()
	check(WorldState.get_perk_luck() == 0.0, "a fresh game has no perk luck")
	WorldState.active_upgrades = ["U_fortune"]
	check(is_equal_approx(WorldState.get_perk_luck(), 1.0), "Fortune's Favour gives 1")
	# Merchant pairs: across many games, luck lifts the average desirability offered.
	var plain: Array = []
	var lucky: Array = []
	for n in 150:
		for with_luck in [false, true]:
			WorldState.new_game()
			WorldState.master_seed = 9000 + n
			WorldState.active_upgrades = ["U_fortune"] if with_luck else []
			WorldState.upgrade_offers.clear()
			var offered: Array = WorldState.get_upgrade_offer(25)
			(lucky if with_luck else plain).append_array(offered)
	# Direction only: the SIZE of the lean depends on how the owner rates perks (design data that is
	# meant to change), so a fixed margin here would fail on a re-rating while the code is fine.
	check(_mean_d(lucky) > _mean_d(plain), "merchant offers lean desirable (d %.2f vs %.2f)" % [_mean_d(lucky), _mean_d(plain)])
	var dup := false
	var n_card := Progression.MERCHANT_OFFER
	for i in range(0, lucky.size() - n_card + 1, n_card):
		dup = dup or lucky[i] == lucky[i + 1] or lucky[i + 1] == lucky[i + 2] or lucky[i] == lucky[i + 2] or "U_fortune" in lucky.slice(i, i + n_card)
	check(not dup, "a lucky offer never repeats a card or offers what you already own")
	# The end-of-game offer: ONLY what you selected, tilted toward the coveted.
	_clear_valour()
	# The most coveted merchant perk (whatever the owner has rated highest) among five of the least.
	var by_d: Array = WorldState.UPGRADE_POOL.keys().filter(func(id): return id != "U_fortune")
	by_d.sort_custom(func(a, b): return Progression.desirability(a) > Progression.desirability(b))
	var star: String = by_d[0]
	var picked := [star]
	picked.append_array(by_d.slice(by_d.size() - 5))
	var hits_plain := 0
	var hits_lucky := 0
	for n in 200:
		for with_luck in [false, true]:
			WorldState.new_game()
			WorldState.offer_rng_seed = 3000 + n        # the same dice for both — only luck differs
			WorldState.active_upgrades = ["U_fortune"] if with_luck else []
			WorldState.session_perks = picked.duplicate()
			WorldState._valour_scored_seed = 0
			WorldState.last_valour = {}
			WorldState.finish_session()
			var ok := WorldState.valour_offer.size() == Progression.OFFER_COUNT
			for id in WorldState.valour_offer:
				ok = ok and id in picked
			if not ok:
				check(false, "the offer is only ever selected perks, 3 of them (%s)" % str(WorldState.valour_offer))
				_clear_valour()
				return
			if star in WorldState.valour_offer:
				if with_luck:
					hits_lucky += 1
				else:
					hits_plain += 1
	WorldState.offer_rng_seed = 0
	var low_max := 0
	for id in picked.slice(1):
		low_max = maxi(low_max, Progression.desirability(id))
	if Progression.desirability(star) <= low_max:
		check(true, "(the top-rated perk isn't rated above the rest — nothing for luck to favour)")
	else:
		check(hits_lucky > hits_plain, "the coveted perk (%s) turns up more with luck (%d vs %d of 200)" % [star, hits_lucky, hits_plain])
	WorldState.new_game()
	WorldState.active_upgrades = ["U_fortune"]
	WorldState.session_perks = ["U_slot"]
	WorldState._valour_scored_seed = 0
	WorldState.last_valour = {}
	WorldState.finish_session()
	check(WorldState.valour_offer == ["U_slot"], "one selected → one offered, even with luck (no padding)")
	WorldState.permanent_perks = ["U_fortune"]
	WorldState.active_upgrades = []
	check(is_equal_approx(WorldState.get_perk_luck(), 1.0), "kept forever, it works in every game")
	check(Progression.perk_cost("U_fortune") == 400, "…for 400 Valour")
	print("[a perk traded out of a full collection goes back into the pools]")
	_clear_valour()
	WorldState.new_game()
	var ten := ["U_slot", "U_stam_m", "U_regen_s", "U_sprint_s", "U_speed_s",
		"U_melee_s", "U_push", "U_head_s", "U_acc", "B_rage"]
	WorldState.permanent_perks = ten.duplicate()
	var in_merchant := func(id: String) -> bool:
		for r in 3:
			WorldState.current_run = r + 1
			WorldState.upgrade_offers.clear()
			for fl in [25, 20, 15, 10, 5]:
				for seed_n in 40:
					WorldState.master_seed = 500 + seed_n
					WorldState.upgrade_offers.clear()
					if id in WorldState.get_upgrade_offer(fl):
						return true
		return false
	check(not in_merchant.call("U_slot") and not in_merchant.call("B_rage"), "while kept: never offered in a run")
	WorldState.valour_offer = ["U_heal"]
	WorldState.valour = 1000
	check(WorldState.buy_permanent("U_heal", "U_slot") == "", "full collection: Field Medic in, Deep Pockets traded out")
	check(in_merchant.call("U_slot"), "…and Deep Pockets is back in the merchant's pool")
	check(WorldState.trade_out_permanent("B_rage") > 0 and in_merchant.call("B_rage"), "a boon traded out from the collection is back in the merchant's pool")
	WorldState.current_run = 1
	WorldState.session_perks = ["U_slot"]
	WorldState._valour_scored_seed = 0
	WorldState.last_valour = {}
	WorldState.finish_session()
	check(WorldState.valour_offer == ["U_slot"], "…and can be offered at a game's end again once you've picked it up")
	_clear_valour()
	WorldState.save_profile()
