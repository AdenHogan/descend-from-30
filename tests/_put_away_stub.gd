extends Node

## A stand-in for loot_ui in tests/node_pick_test.gd: remembers which scavenge nodes were put away (the real one's `is_put_away`).
var away_ids: Dictionary = {}


func is_put_away(node: Node) -> bool:
	return node != null and is_instance_valid(node) and away_ids.has(node.get_instance_id())
