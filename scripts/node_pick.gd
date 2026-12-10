class_name NodePick
extends RefCounted

# WHICH scavenge node [interact] answers (owner round 54b: "when you find something and try to move slightly to search another node, that original searched item box doesn't go away and it's
# hard to select another node that is closed").
#
# The room keeps the nodes in reach in a list and used to keep an INDEX into it: the node the player had just searched stayed selected while they walked to the next one, so [interact] took the old
# item again and Tab was the only way to the closed one. Now the choice FOLLOWS THE PLAYER (the room asks `pick` every frame):
#   * the NEAREST node in reach is the one selected - it is the one whose orb burns brightest and whose tag stands beside it;
#   * a node the player put away (walked off from its tag, Esc, a click off it) is not offered while any other node is in reach - it must not stand between them and the next drawer;
#   * a Tab / wheel choice is a deliberate one: the room pins it until the player walks on (`PIN_MOVE`).
# Pure arithmetic over distances, so a test can drive it without a flat (tests/node_pick_test.gd).

const HOLD := 4.0          # px: the node already selected keeps it unless another is at least this much nearer (two nodes at the same distance never flicker)
const PIN_MOVE := 6.0      # px the player may shift before a Tab / wheel choice is let go

var _pinned: Node = null   # the node a Tab / the wheel / a click chose, while the player stands where they chose it
var _pin_x: float = 0.0


## A deliberate choice (Tab, the wheel, a click on a node): it stands until the player walks `PIN_MOVE` px or the node leaves their reach.
func pin(node: Node, player_x: float) -> void:
	_pinned = node
	_pin_x = player_x


## The index into `nearby` (the nodes in reach, in the room's order) that [interact] answers now. `loot_ui` says which were put away (`is_put_away`); a pinned choice wins while it holds.
func follow(nearby: Array, player_pos: Vector2, loot_ui: Node, current: int) -> int:
	if nearby.is_empty():
		return -1
	if _pinned != null:
		var i: int = nearby.find(_pinned) if is_instance_valid(_pinned) else -1
		if i >= 0 and absf(player_pos.x - _pin_x) <= PIN_MOVE:
			return i
		_pinned = null
	var dists: Array = []
	var away: Array = []
	for n in nearby:
		dists.append((n as Node2D).global_position.distance_to(player_pos) if n is Node2D else 0.0)
		away.append(loot_ui != null and is_instance_valid(loot_ui) and loot_ui.has_method("is_put_away") and bool(loot_ui.is_put_away(n)))
	return pick(dists, away, current)


## `dists[i]` = how far candidate i is from the player; `away[i]` = it was put away; `current` = the index selected now (-1 for none). Returns the index to select, -1 when there is no candidate.
static func pick(dists: Array, away: Array, current: int) -> int:
	var n: int = dists.size()
	if n == 0:
		return -1
	var any_open := false
	for i in n:
		if not bool(away[i] if i < away.size() else false):
			any_open = true
			break
	var best := -1
	var best_d := INF
	for i in n:
		if any_open and bool(away[i] if i < away.size() else false):
			continue                                   # a put-away node stands aside while another is in reach (a lone one is still offered)
		var d: float = float(dists[i])
		if d < best_d:
			best_d = d
			best = i
	var cur_ok: bool = current >= 0 and current < n and (not any_open or not bool(away[current] if current < away.size() else false))
	if cur_ok and float(dists[current]) <= best_d + HOLD:
		return current
	return best
