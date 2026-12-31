extends Node

# Headless test: ONE click does ONE thing (owner round 36e: "clicking a dropped / enemy drop item too close to a stairwell will
# result in the item being picked up and traversal of the stairwell happening in the same click"). A pickup that takes a click
# marks it handled, so a stairwell / door behind it (which act on the unhandled click) never also fire. Run:
#   godot --headless res://tests/click_claim_test.tscn

var failures: int = 0
var unhandled_clicks: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _unhandled_input(event: InputEvent) -> void:
	# stands in for the stairwell / door / click-to-move, all of which act on the click only if nothing claimed it
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		unhandled_clicks += 1


func _ready() -> void:
	print("=== click claim test ===")
	await _test_drop_claims_click()
	await _test_drop_yields_to_a_node()
	await _test_one_pickup_at_a_time()
	await _test_full_pack_pile()
	await _test_other_pickups_claim_click()
	await _test_drop_never_under_the_hud()
	await _test_a_click_from_hiding_only_brings_them_out()
	await _test_a_search_never_starts_from_hiding()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _corridor() -> Node:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = false
	WorldState.current_floor = 12
	WorldState.seed_floor_door_states(12)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z):
			z.free()
	return bf


## Click at a WORLD point, as the camera sees it.
func _click_world(p: Node, world: Vector2, tell_pointer: bool = false) -> void:
	var cam: Camera2D = p.get_node("Camera2D")
	var vp: Viewport = get_viewport()
	var screen: Vector2 = (world - cam.get_screen_center_position()) * cam.zoom + vp.get_visible_rect().size / 2.0
	if tell_pointer:                                 # a flat, and click-to-move, read the pointer's own place and not the click's: headless has no pointer, so Input is told where it is
		var mv := InputEventMouseMotion.new()
		mv.position = vp.get_final_transform() * screen
		mv.global_position = mv.position
		Input.parse_input_event(mv)
		Input.flush_buffered_events()
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = vp.get_final_transform() * screen
		vp.push_input(ev)
	await get_tree().process_frame
	await get_tree().process_frame


func _test_drop_claims_click() -> void:
	print("[a click on a drop is the drop's alone]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	p.global_position = Vector2(640, 386)
	await get_tree().physics_frame
	var drop = load("res://scenes/world_drop.tscn").instantiate()
	drop.item_id = "005"
	drop.global_position = Vector2(655, 412)
	bf.add_child(drop)
	for i in range(4):
		await get_tree().physics_frame
	check(drop.player_nearby, "the player is in reach of the drop")
	var before: int = WorldState.inventory.size()
	unhandled_clicks = 0
	await _click_world(p, drop.global_position)
	check(WorldState.inventory.size() == before + 1, "the click picked the item up")
	check(unhandled_clicks == 0, "…and nothing behind it (a stairwell, a door, click-to-move) got the same click (%d)" % unhandled_clicks)
	# control: a click on empty floor is still anyone's
	unhandled_clicks = 0
	await _click_world(p, Vector2(900, 412))
	check(unhandled_clicks == 1, "a click on bare floor still reaches the world (%d)" % unhandled_clicks)
	WorldState.inventory.clear()
	bf.free()
	await get_tree().process_frame


## OWNER ROUND 48i: "Cannot select the scavenge node because this baseball bat item is lower and has taken priority in the selection. Inventory is full so cannot take the bat.
## Scavenge node is unsearchable as a result." A drop reaches 40 px, a node's click circle is 10; the drop used to claim every click inside its 40 and, with a full bag, did nothing with it.
func _test_drop_yields_to_a_node() -> void:
	print("[a drop never eats a click it cannot use, and never outranks a node under the pointer]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	p.global_position = Vector2(640, 386)
	await get_tree().physics_frame
	var drop = load("res://scenes/world_drop.tscn").instantiate()
	drop.item_id = "017"                                                    # the baseball bat
	drop.global_position = Vector2(655, 412)
	bf.add_child(drop)
	for i in range(4):
		await get_tree().physics_frame
	check(drop.player_nearby, "(setup) the player is in reach of the bat")
	# 1. a FULL bag: the click is not the bat's, it goes on
	WorldState.inventory.clear()
	for i in range(WorldState.get_inventory_slots()):
		WorldState.add_to_inventory("002")
	var full: int = WorldState.inventory.size()
	unhandled_clicks = 0
	await _click_world(p, drop.global_position)
	check(WorldState.inventory.size() == full and is_instance_valid(drop) and not drop.is_queued_for_deletion(), "a full bag takes nothing: the bat stays on the floor")
	check(unhandled_clicks == 1, "...and the click was NOT swallowed - it reached whatever is behind (a node, click-to-move) (%d)" % unhandled_clicks)
	# 2. room in the bag, a scavenge node 4 px from the pointer and the bat 30 px away: the node has the click
	WorldState.inventory.clear()
	var node := Node2D.new()
	node.add_to_group("scavenge_anchor")
	bf.add_child(node)
	node.global_position = drop.global_position + Vector2(30, 0)
	unhandled_clicks = 0
	await _click_world(p, node.global_position + Vector2(-4, 0))
	check(WorldState.inventory.is_empty() and not drop.is_queued_for_deletion(), "a node under the pointer, nearer than the bat: the bat is NOT taken")
	check(unhandled_clicks == 1, "...the click went on to the node (%d)" % unhandled_clicks)
	# 3. the bat nearer to the pointer than the node: the bat is the click's
	unhandled_clicks = 0
	await _click_world(p, drop.global_position + Vector2(-2, 0))
	check(WorldState.inventory.size() == 1 and unhandled_clicks == 0, "the pointer on the bat (the node 30 px off): the bat is picked up, nothing else acts (%d, %d)" % [WorldState.inventory.size(), unhandled_clicks])
	WorldState.inventory.clear()
	bf.free()
	await get_tree().process_frame


## OWNER ROUND 48i: "too much clutter in text and choice" - three drops lying together posted three "[Click] Take" pills on top of one another, and one [interact] took them all.
func _test_one_pickup_at_a_time() -> void:
	print("[three pickups together: one prompt, one pickup]")
	SettingsManager.last_device = "kbm"
	var bf = await _corridor()
	var p = bf.get_node("Player")
	p.global_position = Vector2(640, 386)
	await get_tree().physics_frame
	var drops: Array = []
	for k in range(3):
		var d = load("res://scenes/world_drop.tscn").instantiate()
		d.item_id = ["005", "012", "017"][k]
		d.global_position = Vector2(628 + 14 * k, 412)
		bf.add_child(d)
		drops.append(d)
	for i in range(6):
		await get_tree().physics_frame
	for i in range(4):
		await get_tree().process_frame
	var shown := 0
	for d in drops:
		var pill = HUD.world_prompt_panel(d)
		if d.player_nearby and pill != null and pill.visible:
			shown += 1
	check(drops[0].player_nearby and drops[1].player_nearby and drops[2].player_nearby, "(setup) all three are in reach")
	check(shown == 1, "only ONE of the three shows its prompt (%d; focus %s, pills %s)" % [shown, str(world_drop_focus()), str(drops.map(func(d): return [HUD.world_prompt_panel(d) != null, HUD.world_prompt_panel(d) != null and HUD.world_prompt_panel(d).visible]))])
	# [interact] takes the one that has the prompt, not all three
	WorldState.inventory.clear()
	Input.action_press("interact")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("interact")
	await get_tree().process_frame
	check(WorldState.inventory.size() == 1, "[interact] takes exactly one pickup (%d)" % WorldState.inventory.size())
	# a click takes the one nearest the pointer
	var left: Array = []
	for d in drops:
		if is_instance_valid(d) and not d.is_queued_for_deletion():
			left.append(d)
	check(left.size() == 2, "(two are left)")
	if left.size() == 2:
		var target = left[1] if left[1].global_position.x > left[0].global_position.x else left[0]
		var before: int = WorldState.inventory.size()
		await _click_world(p, target.global_position + Vector2(2, 0))
		check(WorldState.inventory.size() == before + 1 and (not is_instance_valid(target) or target.is_queued_for_deletion()),
			"a click takes only the pickup nearest the pointer (%d -> %d, the clicked one is gone: %s)" % [before, WorldState.inventory.size(), str(not is_instance_valid(target) or target.is_queued_for_deletion())])
	WorldState.inventory.clear()
	bf.free()
	await get_tree().process_frame


## Round 59: a pile under a FULL pack. What the pack can take answers before what it cannot; and `has_room_for` says exactly what the real pickup does, for every item in the game.
func _test_full_pack_pile() -> void:
	print("[a full pack: the pickup that fits answers first, and has_room_for tells the truth]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	p.global_position = Vector2(500, 386)
	var had_wallet: bool = WorldState.wallet_unlocked
	WorldState.wallet_unlocked = true
	WorldState.inventory.clear()
	while WorldState.inventory.size() < WorldState.get_inventory_slots():
		var it := ItemInstance.new()
		it.setup("002")
		WorldState.inventory.append(it)
	var made: Array = []
	for spec in [["002", 503.0], ["033", 512.0]]:                      # a second hammer nearer than the notes
		var d = load("res://scenes/world_drop.tscn").instantiate()
		d.item_id = spec[0]
		d.amount = 9
		d.set("_hud_checked", true)
		d.global_position = Vector2(float(spec[1]), 412.0)
		bf.add_child(d)
		made.append(d)
	for i in range(6):
		await get_tree().physics_frame
	await get_tree().process_frame
	check(made[0].player_nearby and made[1].player_nearby, "(setup) both lie in reach")
	check(world_drop_focus() == made[1], "the notes answer, though the hammer lies nearer")
	var cash: int = WorldState.wallet_balance
	made[1]._try_pickup()
	await get_tree().process_frame
	await get_tree().process_frame
	check(WorldState.wallet_balance == cash + 9, "...and are taken (%d -> %d)" % [cash, WorldState.wallet_balance])
	check(world_drop_focus() == made[0], "...then the hammer has the focus again (it says the pack is full)")
	WorldState.inventory.pop_back()
	await get_tree().process_frame
	await get_tree().process_frame
	check(world_drop_focus() == made[0] and made[0].fits_now(), "...and with a slot free it fits")
	bf.free()
	await get_tree().process_frame
	# the truth of has_room_for: against the real thing, for every item and several packs
	var wrong: Array = []
	var asked := 0
	for wallet in [true, false]:
		for filler in ["002", "033", "007", "022", "012", "005", "036"]:
			for full in [true, false]:
				for id in ItemData.items.keys():
					WorldState.wallet_unlocked = wallet
					WorldState.inventory.clear()
					var n: int = WorldState.get_inventory_slots() if full else 1
					for i in range(n):
						var held := ItemInstance.new()
						held.setup(filler if i == 0 else "002")
						WorldState.inventory.append(held)
					var said: bool = WorldState.has_room_for(str(id), 1)
					var did: bool
					if ItemData.get_item(str(id)).get("is_ammo", false):
						did = int(WorldState.take_found_ammo(str(id), 1)["left"]) == 0
					else:
						did = WorldState.add_to_inventory(str(id), 1)
					asked += 1
					if said != did:
						wrong.append("%s over %s (%s, wallet %s): said %s, did %s" % [str(id), filler, "full" if full else "room", str(wallet), str(said), str(did)])
	check(asked > 500 and wrong.is_empty(), "has_room_for agrees with the pickup itself (%d asked, %d wrong%s)" % [asked, wrong.size(), "" if wrong.is_empty() else ": " + str(wrong.slice(0, 4))])
	WorldState.inventory.clear()
	WorldState.wallet_unlocked = had_wallet


func world_drop_focus():
	return load("res://scripts/world_drop.gd").focus_drop(get_tree())


func _test_other_pickups_claim_click() -> void:
	# Every click-to-take thing claims its click: the player's own body, the backpack on the floor, a body in a corridor.
	print("[the other click-to-take things claim their click too]")
	for f in ["res://scripts/world_drop.gd", "res://scripts/backpack_pickup.gd", "res://scripts/corridor_body.gd", "res://scripts/player_corpse.gd"]:
		var src: String = FileAccess.get_file_as_string(f)
		var at: int = src.find("func _input(")
		var body: String = src.substr(at, 1600) if at >= 0 else ""
		check(at >= 0 and body.contains("set_input_as_handled()"), "%s claims the click it acts on" % f.get_file())
		check(at >= 0 and body.contains("InteractArbiter.click_waits(self)"), "...and asks first whether the player is hidden or down (%s)" % f.get_file())


## OWNER ROUND 45: a drop at the far-left wall lay UNDER the portrait. The portrait hid it, and a click there was swallowed by the drop (with a
## full pack: "Inventory full", the press claimed) - the item could not be taken AND the portrait could not be pressed.
func _test_drop_never_under_the_hud() -> void:
	print("[a drop never rests under a HUD widget, and never eats a click on one]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	HUD.show_hud()
	p.global_position = Vector2(230, 386)
	for i in range(6):
		await get_tree().physics_frame
	var cam: Camera2D = p.get_node("Camera2D")
	var vp: Viewport = get_viewport()
	var half: Vector2 = vp.get_visible_rect().size / 2.0
	var port_screen: Vector2 = HUD.portrait.get_global_rect().get_center()
	var port_world: Vector2 = cam.get_screen_center_position() + (port_screen - half) / cam.zoom
	check(HUD.portrait.visible and HUD.pointer_over_widget(port_screen), "(setup) the portrait is a HUD widget at screen %s" % str(port_screen))
	# 1. a drop tossed into the left wall comes to rest clear of every widget
	var drop = load("res://scenes/world_drop.tscn").instantiate()
	drop.item_id = "005"
	bf.add_child(drop)
	drop.toss(Vector2(150.0, 370.0), 419.0, -1.0)
	drop._vel.x = -95.0
	for i in range(260):
		await get_tree().physics_frame
	check(not drop._tossing, "the toss comes to rest")
	check(drop.global_position.x > 128.0, "...in front of the wall (x %.0f)" % drop.global_position.x)
	var rest_screen: Vector2 = (drop.global_position - cam.get_screen_center_position()) * cam.zoom + half
	var covered := false
	for off in [Vector2.ZERO, Vector2(40, 0), Vector2(-40, 0), Vector2(0, -40)]:
		covered = covered or HUD.pointer_over_widget(rest_screen + off)
	check(not covered, "...and clear of every HUD widget (screen %s)" % str(rest_screen))
	var edge_drop_x: float = drop.global_position.x
	drop.queue_free()
	# 2. a drop that IS under the portrait (put there by hand, the nudge switched off) does not eat a click on the portrait
	var under = load("res://scenes/world_drop.tscn").instantiate()
	under.item_id = "005"
	under.set("_hud_checked", true)               # (the nudge switched off: this one is put under the portrait by hand)
	under.global_position = Vector2(port_world.x, 412.0)
	bf.add_child(under)
	p.global_position = Vector2(port_world.x + 20.0, 386.0)
	for i in range(6):
		await get_tree().physics_frame
	check(under.player_nearby, "(setup) the player is in reach of the drop that lies under the portrait")
	var before: int = WorldState.inventory.size()
	var tf: Transform2D = vp.get_final_transform()
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = tf * port_screen
		vp.push_input(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	check(WorldState.inventory.size() == before and is_instance_valid(under) and not under.is_queued_for_deletion(), "a click on the portrait is not a pickup")
	check(HUD.character_panel != null and HUD.character_panel.visible, "...it opens the journal, as the portrait should")
	if HUD.character_panel != null and HUD.character_panel.visible:
		HUD.character_panel.close()
	# 3. the interact key still takes it
	Input.action_press("interact")
	await get_tree().process_frame
	Input.action_release("interact")
	await get_tree().process_frame
	await get_tree().physics_frame
	check(WorldState.inventory.size() == before + 1, "...and [interact] still picks it up (%d items)" % WorldState.inventory.size())
	check(edge_drop_x > 128.0, "(the wall drop's rest x was %.0f)" % edge_drop_x)
	WorldState.inventory.clear()
	bf.free()
	await get_tree().process_frame


func _hide_here(p: Node, world: Node) -> Node2D:
	var nook := Node2D.new()                         # stands for a hiding place: enter_hide takes anything with a place in the world
	world.add_child(nook)
	nook.global_position = p.global_position
	check(p.enter_hide(nook), "(setup) hidden")
	for i in range(30):
		await get_tree().physics_frame
	return nook


## Round 59 (read out of the code while fixing what the random keys found). A press of [interact] has always asked whether the player is hidden; a CLICK never did, and acted from in there with the player still unseen.
func _test_a_click_from_hiding_only_brings_them_out() -> void:
	print("[hidden, or down on the floor: a click takes nothing, and W takes no stairs]")
	var bf = await _corridor()
	var p = bf.get_node("Player")
	WorldState.inventory.clear()
	WorldState.is_scavenge_mode = true
	p.global_position = Vector2(640, 386)
	var nook = await _hide_here(p, bf)
	var drop = load("res://scenes/world_drop.tscn").instantiate()
	drop.item_id = "005"
	drop.global_position = Vector2(655, 412)
	bf.add_child(drop)
	for i in range(4):
		await get_tree().physics_frame
	check(drop.player_nearby and p.hide_spot == nook, "(setup) a drop in reach of the hiding place")
	await _click_world(p, drop.global_position, true)
	check(WorldState.inventory.is_empty() and not drop.is_queued_for_deletion(), "a click on it takes nothing")
	for i in range(30):
		await get_tree().physics_frame
	check(p.hide_spot == null and p.conceal == Stealth.NONE, "...it brings them out")
	await _click_world(p, drop.global_position, true)
	check(WorldState.inventory.size() == 1, "...and the next one takes it")
	# collapsed on the floor, out of breath: the key does nothing, and nor does a click
	drop = load("res://scenes/world_drop.tscn").instantiate()
	drop.item_id = "005"
	drop.global_position = p.global_position + Vector2(12, 26)
	bf.add_child(drop)
	for i in range(4):
		await get_tree().physics_frame
	p.is_exhausted = true
	await _click_world(p, drop.global_position, true)
	check(drop.player_nearby and not drop.is_queued_for_deletion() and WorldState.inventory.size() == 1, "collapsed beside a drop, a click takes nothing")
	p.is_exhausted = false
	drop.free()
	# W beside the stairs
	var st: Node = null
	for n in bf.get_children():
		if n.has_method("_use_stairs") and n.get("direction") == "down" and n.process_mode != Node.PROCESS_MODE_DISABLED:
			st = n
	p._clear_move_target()
	p.global_position.x = float(st.auto_target_x())
	for i in range(6):
		await get_tree().physics_frame
	nook = await _hide_here(p, bf)
	check(st.player_nearby, "(setup) hidden on the steps")
	var from: int = WorldState.current_floor
	Input.action_press("move_up")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("move_up")
	for i in range(6):
		await get_tree().process_frame
	check(p.hide_spot == nook and WorldState.current_floor == from and not StairPan.panning and not Transition.busy, "hidden beside the stairs, W does nothing (floor %d, was %d)" % [WorldState.current_floor, from])
	await _click_world(p, st.global_position, true)
	for i in range(6):
		await get_tree().process_frame
	check(p.hide_spot == null and WorldState.current_floor == from and not StairPan.panning and not Transition.busy, "...and a click on them only brings the player out (floor %d, was %d)" % [WorldState.current_floor, from])
	WorldState.inventory.clear()
	bf.free()
	await get_tree().process_frame


## The one that mattered: a loveseat's search point lies a pixel from the hiding place behind it. One click on it searched the cushions with the player still unseen.
func _test_a_search_never_starts_from_hiding() -> void:
	print("[hidden, a click on a search point comes out first, then searches]")
	for set_back in [false, true]:
		var room = null
		var node = null
		for apt in ["2301", "2302", "2303", "2201", "2202", "2203"]:
			WorldState.new_game()
			WorldState.master_seed = 4242
			WorldState.is_first_run = false
			WorldState.tutorial_completed = true
			WorldState.current_run = 1
			WorldState.current_apartment_id = apt
			WorldState.current_floor = int(apt.substr(0, 2))
			WorldState.is_scavenge_mode = true
			room = load("res://scenes/room.tscn").instantiate()
			add_child(room)
			for i in range(10):
				await get_tree().physics_frame
			for z in get_tree().get_nodes_in_group("zombie"):
				if room.is_ancestor_of(z):
					z.free()
			for a in room.interactables:
				if is_instance_valid(a) and a.visible and not a.has_meta("ruin_scrap") and (a.get("back_spot") != null) == set_back and a.global_position.x > 200.0 and a.global_position.x < 700.0:
					node = a
					break
			if node != null:
				break
			room.free()
			await get_tree().process_frame
		check(node != null, "(setup) a flat with a search point %s" % ("set back on the furniture" if set_back else "on the floor's edge"))
		if node == null:
			continue
		var p = room.get_node("Player")
		p.global_position.x = node.global_position.x - 3.0
		p.animated_sprite.flip_h = false
		var lane: float = p.global_position.y
		var nook = await _hide_here(p, room)
		check(p.hide_spot == nook and not WorldState.loot_open, "(setup) hidden 3 px from it")
		await _click_world(p, node.global_position, true)
		var searched_unseen: bool = WorldState.loot_open and p.hide_spot != null
		for i in range(90):
			if WorldState.loot_open:
				break
			searched_unseen = searched_unseen or (WorldState.loot_open and p.hide_spot != null)
			await get_tree().physics_frame
		check(not searched_unseen, "the search never opens on a hidden player")
		check(WorldState.loot_open and p.hide_spot == null and p.conceal == Stealth.NONE, "the click brings them out and then searches it (open %s, hidden %s)" % [str(WorldState.loot_open), str(p.hide_spot != null)])
		check(absf(p.global_position.y - (lane - (float(node.back_spot.rise) if set_back else 0.0))) < 1.0, "...standing where it is searched from (%.1f px up)" % (lane - p.global_position.y))
		get_tree().call_group("loot_ui", "leave")
		for i in range(4):
			await get_tree().process_frame
		WorldState.loot_open = false
		room.free()
		await get_tree().process_frame
