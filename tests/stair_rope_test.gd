extends Node
# A ROPE ON THE BANISTER (round 87, owner: "rope should be able to be tied at stairwells too, not just balconies"): offered with something to tie, tied in the balcony's time, spent once, climbed unhurt with
# breath to spare, still there for the next time, drawn on both floors, saved.

var _fails := 0

func check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_fails += 1


func _well(down: bool) -> Node:
	for t in get_tree().get_nodes_in_group("stairwell"):
		if (t.direction == "down") == down and t.is_inside_tree() and t.get_node("Rope").floor_here() == WorldState.current_floor \
				and (t.stair_side == WorldState.stair_down_side(WorldState.current_floor)) == down:
			return t
	return null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	WorldState.new_game()
	WorldState.master_seed = 11
	WorldState.current_run = 1
	WorldState.current_floor = 15
	WorldState.stair_blocks_cleared["15"] = true
	WorldState.inventory.clear()
	var stub := Node.new()
	get_tree().root.add_child.call_deferred(stub)
	await get_tree().process_frame
	get_tree().current_scene = stub
	get_tree().change_scene_to_file("res://scenes/building_floors.tscn")
	for i in 30:
		await get_tree().process_frame
	var t := _well(true)
	var p = get_tree().get_first_node_in_group("player")
	check(t != null and p != null, "floor 15 has a down stairwell and somebody on it")
	for z in get_tree().get_nodes_in_group("zombie") + get_tree().get_nodes_in_group("enemies"):
		z.queue_free()
	p.global_position.x = t.banister_x()
	for i in 10:
		await get_tree().physics_frame
	check(t.player_on_banister and not t.can_rope() and t.wanted_hint() != t.HINT_ROPE, "with nothing to tie, no rope is offered")
	WorldState.add_to_inventory("018", 1)
	check(t.wanted_hint() == t.HINT_ROPE, "with a Rope in the pack it is")
	t._hide_hint()
	t._update_hint(0.1)
	check(HUD._world_prompts[t.banister.get_instance_id()]["raw"].contains("Tie a rope"), "...and the prompt says so")
	check(not t.get_node("Rope").tied(), "nothing is tied yet")
	WorldState.stamina = WorldState.get_max_stamina()
	var hp: int = p.health_state
	var breath: float = WorldState.stamina
	# a hit breaks the tying off and spends nothing
	t.vault_banister()
	await get_tree().process_frame
	check(p.is_lashing and WorldState.current_floor == 15, "the press starts the tying, no second press asked")
	p._lash_cancel = true
	for i in 4:
		await get_tree().process_frame
	check(not p.is_lashing and WorldState.has_descent_rope() and not WorldState.is_stair_roped(15), "a hit breaks it off: the Rope is still in the pack")
	t.vault_banister()
	var was := 0.0
	while not StairPan.panning and was < 6.0:
		await get_tree().process_frame
		was += get_process_delta_time()
	check(was > 2.0 and StairPan.panning, "tied in about the balcony's time (%.1f s), then over" % was)
	check(WorldState.is_stair_roped(15) and not WorldState.has_descent_rope(), "the Rope is spent and stays tied")
	was = 0.0
	while StairPan.panning and was < 10.0:
		await get_tree().process_frame
		was += get_process_delta_time()
	for i in 6:
		await get_tree().process_frame
	p = get_tree().get_first_node_in_group("player")
	check(WorldState.current_floor == 14 and p != null, "down on floor 14 (%.1f s)" % was)
	check(p.health_state == hp and WorldState.stamina < breath, "unhurt, and it cost breath (%.0f of %.0f)" % [WorldState.stamina, breath])
	var up := _well(false)
	check(up != null and up.get_node("Rope").tied(), "its end hangs in the mouth of the stairs up")
	check(WorldState.roped_balconies.has("stair:15"), "it is kept with the balconies' ropes (saved, and gone with the next character)")
	WorldState.current_floor = 15
	check(WorldState.is_stair_roped(15) and not WorldState.is_stair_roped(14), "floor 15's, and no other's")
	print("=== ALL PASSED ===" if _fails == 0 else "=== FAILED (%d failures) ===" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
