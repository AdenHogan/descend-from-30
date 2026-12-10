extends Node

# Headless test for WHICH scavenge node [interact] answers (owner round 54b: "when you find something and try to move slightly to search another node, that original searched item box doesn't go
# away and it's hard to select another node that is closed"). scripts/node_pick.gd is the arithmetic the room asks every frame:
#   * the nearest node in reach is selected;
#   * the one already selected keeps it unless another is `HOLD` px nearer (no flicker between two nodes at one distance);
#   * a node that was PUT AWAY stands aside while any other node is in reach - a lone put-away node is still offered;
#   * no candidate: -1.
# The second and third parts drive `follow` / `pin` over stub nodes and the REAL room's `_select_nearest` (scripts/room.gd, built without a scene): the choice follows the player, a put-away
# node stands aside, and a Tab choice is pinned until they walk on.
#   godot --headless res://tests/node_pick_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== node pick test ===")
	_test_pick()
	_test_follow()
	_test_room()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _node_at(x: float) -> Node2D:
	var n := Node2D.new()
	add_child(n)
	n.position = Vector2(x, 0.0)
	return n


func _ui_stub() -> Node:
	var ui := Node.new()
	ui.set_script(load("res://tests/_put_away_stub.gd"))
	add_child(ui)
	return ui


func _test_pick() -> void:
	print("[THE ARITHMETIC]")
	check(NodePick.pick([], [], -1) == -1, "no node in reach: -1")
	check(NodePick.pick([30.0], [false], -1) == 0, "one node: it")
	check(NodePick.pick([40.0, 12.0, 25.0], [false, false, false], -1) == 1, "the nearest of three wins")
	check(NodePick.pick([40.0, 12.0, 25.0], [false, false, false], 0) == 1, "…even when an older, farther one is selected (the old index kept it until Tab)")
	check(NodePick.pick([20.0, 22.0], [false, false], 1) == 1, "two nodes about level: the selected one keeps it (no flicker)")
	check(NodePick.pick([20.0, 22.0], [false, false], 0) == 0, "…whichever it is")
	check(NodePick.pick([20.0, 30.0], [false, false], 1) == 0, "…until the other is clearly nearer (%.0f px against HOLD %.0f)" % [10.0, NodePick.HOLD])
	# put away
	check(NodePick.pick([10.0, 40.0], [true, false], 0) == 1, "a put-away node stands aside for a farther one that is still closed")
	check(NodePick.pick([10.0, 40.0], [true, false], -1) == 1, "…with nothing selected yet")
	check(NodePick.pick([10.0, 40.0], [true, true], 0) == 0, "every node put away: the nearest is still offered (a lone node can be re-opened)")
	check(NodePick.pick([40.0, 10.0], [true, true], -1) == 1, "…the nearest of them")
	check(NodePick.pick([10.0, 14.0, 40.0], [true, false, false], 0) == 1, "a put-away current does not keep the selection when another is open")
	check(NodePick.pick([15.0, 12.0], [false, true], 1) == 0, "…and an open one beats a nearer put-away one")
	# bad input does not crash
	check(NodePick.pick([5.0, 9.0], [], -1) == 0, "no `away` list: nothing is put away")
	check(NodePick.pick([5.0, 9.0], [false, false], 7) == 0, "a current index out of range is ignored")


func _test_follow() -> void:
	print("[FOLLOWING THE PLAYER, AND A PINNED CHOICE]")
	var a := _node_at(100.0)
	var b := _node_at(160.0)
	var c := _node_at(220.0)
	var ui := _ui_stub()
	var nearby: Array = [a, b, c]
	var pk := NodePick.new()
	check(pk.follow([], Vector2.ZERO, ui, 0) == -1, "no node in reach: -1")
	check(pk.follow(nearby, Vector2(104.0, 0.0), ui, -1) == 0, "stood at the first node: it is the one selected")
	check(pk.follow(nearby, Vector2(104.0, 0.0), null, -1) == 0, "…and with no loot UI at all nothing is put away")
	check(pk.follow(nearby, Vector2(140.0, 0.0), ui, 0) == 1, "walked on toward the second: the selection goes with them (the old index kept the first)")
	# the node just searched is put away
	ui.away_ids[a.get_instance_id()] = true
	check(pk.follow(nearby, Vector2(104.0, 0.0), ui, 0) == 1, "the first node was put away: the next closed one answers even while the player still stands at the first")
	check(pk.follow([a], Vector2(104.0, 0.0), ui, 0) == 0, "…but a lone put-away node is still offered")
	# a Tab choice is pinned
	pk.pin(c, 104.0)
	check(pk.follow(nearby, Vector2(104.0, 0.0), ui, 1) == 2, "a Tab choice holds while the player stays where they chose it")
	check(pk.follow(nearby, Vector2(104.0 + NodePick.PIN_MOVE - 1.0, 0.0), ui, 2) == 2, "…and for a step shorter than PIN_MOVE (%.0f px)" % NodePick.PIN_MOVE)
	check(pk.follow(nearby, Vector2(104.0 + NodePick.PIN_MOVE + 2.0, 0.0), ui, 2) == 1, "…and is let go once they walk on (the nearest open node answers again)")
	check(pk.follow(nearby, Vector2(104.0, 0.0), ui, 2) == 1, "…for good: it does not come back when they step back")
	# a pinned node that left reach, or was freed
	pk.pin(c, 104.0)
	check(pk.follow([a, b], Vector2(104.0, 0.0), ui, 0) == 1, "a pinned node out of reach is forgotten")
	check(pk.follow(nearby, Vector2(104.0, 0.0), ui, 1) == 1, "…and not remembered when it comes back into reach")
	var gone := _node_at(300.0)
	pk.pin(gone, 104.0)
	gone.free()
	check(pk.follow(nearby, Vector2(104.0, 0.0), ui, 1) == 1, "a pinned node that was freed is let go (no crash)")
	for n in [a, b, c, ui]:
		n.free()


func _test_room() -> void:
	print("[THE ROOM'S OWN SELECTION]")
	var room = load("res://scripts/room.gd").new()
	var a := _node_at(100.0)
	var b := _node_at(160.0)
	var c := _node_at(220.0)
	var ui := _ui_stub()
	var nearby: Array = [a, b, c]
	room.selected_index = 0
	room._select_nearest(nearby, Vector2(104.0, 0.0), ui, 0)
	check(room.selected_index == 0, "the room selects the node the player stands at")
	room._select_nearest(nearby, Vector2(150.0, 0.0), ui, 0)
	check(room.selected_index == 1, "walking on, the selection goes with them")
	room._select_nearest(nearby, Vector2(150.0, 0.0), ui, 1)
	check(room.selected_index == 2, "Tab steps to the next node")
	room._select_nearest(nearby, Vector2(150.0, 0.0), ui, 0)
	check(room.selected_index == 2, "…and the Tab choice holds while the player stands still")
	room._select_nearest(nearby, Vector2(170.0, 0.0), ui, 0)
	check(room.selected_index == 1, "…until they walk on")
	room._select_nearest(nearby, Vector2(170.0, 0.0), ui, -1)
	check(room.selected_index == 0, "back-Tab steps to the previous node")
	room._select_nearest(nearby, Vector2(170.0, 0.0), ui, -1)
	check(room.selected_index == 2, "…and wraps round")
	room._select_nearest([], Vector2.ZERO, ui, 0)
	check(room.selected_index == 0, "nothing in reach: back to the first slot")
	# the owner's case: a find at the first node, a step toward the next, the first one's tag put away
	room._node_pick = NodePick.new()
	room.selected_index = 0
	ui.away_ids[a.get_instance_id()] = true
	room._select_nearest(nearby, Vector2(112.0, 0.0), ui, 0)
	check(room.selected_index == 1, "the node just searched is put away: [interact] answers the closed one, though the player is still nearer to the first")
	ui.away_ids.clear()
	room._select_nearest(nearby, Vector2(112.0, 0.0), ui, 0)
	check(room.selected_index == 0, "…and with nothing put away it is the nearest again")
	for n in [a, b, c, ui]:
		n.free()
	room.free()
