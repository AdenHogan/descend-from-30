class_name InteractArbiter
extends RefCounted

# ONE rule for "who answers this [interact] press" (round 49n, owner: "fix the other interact overlaps too").
#
# The press is read by every node that can answer it, each in its own _process, and until now each decided alone — so two things whose
# reaches overlapped BOTH answered: floor 15's shop + staff door (round 44), the merchant's shop + the last character's body (round 49n,
# the bot's two 150 s timeouts), a flat door + a body beside it, and the pairs nobody had hit yet (a body + a loose drop, a corridor body + a
# fallen character, the floor-30 backpack + a body, the lobby door + a body, a survivor's [Talk] + any of them, a scavenge node + a drop).
# The fixes were pairwise (`door._other_is_nearer`, `merchant._maintenance_door_is_nearer`, `survivor._door_answers_instead`…); this is the
# general rule they were all instances of:
#
#     of everything that would answer a press RIGHT NOW, the one nearest the player (by x) answers, and exactly one does.
#
# A member joins the group `GROUP` and implements three methods:
#     interact_ready() -> bool   would a press be taken by me right now (the player in my reach, my state allows it)?
#     interact_x() -> float      the world x of the thing the press would act on
#     interact_rank() -> int     the tie-break at equal distance (lower wins): RANK_*
#     interact_aside() -> bool   (optional) answering would only say NO: a loose drop the full pack cannot take. It stands aside for anything in reach that can do something, however near it lies (round 59: a hammer
#                                on the floor in front of a door took every press with "Inventory full." and the door did not open); alone, it still answers.
# and asks `take(self)` where it used to read the bare press. `take` is true for the nearest member only, and only once a frame (a winner
# that frees itself mid-frame — a drop picked up — must not hand the same press to the next node processed). Ties: a survivor's [Talk]
# first, then a fallen character's body, then a door, then a lift, then everything else; equal on all of those, the older node.
# `beaten(self)` is the read-only form ("would another member answer instead?") the tests and the older helper names use.

# TWO KEYS (round 84, owner: "when I have an item I want to search or take, but then it's right in front of a hiding spot... the game prioritises hide"). What is SEARCHED or TAKEN (a scavenge node, a drop, a
# body, the pack on the floor: a member whose `interact_searches()` is true) answers [search] (Space) while scavenging; everything else (hide, doors, talk, lifts, benches) answers [interact] (E). The two kinds no
# longer compete: nearest-wins is settled inside each. [interact] still searches when nothing of its own is in reach, so E alone beside a drop picks it up as it always did. In combat Space is the blow, so
# there both kinds are on [interact] and the one rule above holds over all of them; so it does when the player has bound both actions to one key.

const GROUP := "interact_answer"

const RANK_TALK := 0
const RANK_BODY := 1
const RANK_DOOR := 2
const RANK_LIFT := 3
const RANK_THING := 4

static var _taken_frame: int = -1
static var _claimed_msec: int = -100000
const CLAIM_MSEC := 50        # a press claimed by the player themself is spent for this long (one frame's physics step and idle step are a few ms apart; nobody presses twice in 50 ms)


## Are search and interact on different keys just now?
static func apart() -> bool:
	if not WorldState.is_scavenge_mode:
		return false
	if SettingsManager.last_device == "touch":
		return true
	for spec in SettingsManager.bindings.get("search", []):
		if spec != "" and spec in SettingsManager.bindings.get("interact", []):
			return false
	return true


## The action that searches and takes in the stance the player is in.
static func take_action() -> String:
	return "search" if WorldState.is_scavenge_mode else "interact"


static func searches(n: Node) -> bool:
	return n != null and n.has_method("interact_searches") and bool(n.call("interact_searches"))


## The action `me` answers (what its prompt names).
static func action_of(me: Node) -> String:
	return take_action() if searches(me) else "interact"


## A search / take member's press, polled: [search], or [interact] when no door / hiding place / person would have it.
static func take_pressed(me: Node) -> bool:
	var first: String = take_action()
	if Input.is_action_just_pressed(first) and take(me, false, first):
		return true
	return first != "interact" and Input.is_action_just_pressed("interact") and take(me, false, "interact")


## The thing a [search] press would go to in `player`'s world, or null (player.gd asks before the same key swings).
static func search_target(player: Node) -> Node:
	if player == null or not player.is_inside_tree() or not WorldState.is_scavenge_mode:
		return null
	for n in player.get_tree().get_nodes_in_group(GROUP):
		if is_instance_valid(n) and searches(n) and _world(n) == _world(player) and answers(n, false, "search"):
			return n
	return null


## The nearest ready member answers; true for `me` only (and only once a frame). `assume_ready` = `me` is the node a caller has already
## chosen (the Tab-selected scavenge node): its own readiness is not asked again.
static func take(me: Node, assume_ready: bool = false, action: String = "") -> bool:
	if not answers(me, assume_ready, action):
		return false
	var frame: int = Engine.get_process_frames()
	if _taken_frame == frame or Time.get_ticks_msec() - _claimed_msec < CLAIM_MSEC:
		return false
	_taken_frame = frame
	return true


## The PLAYER has used this press themself (the [interact] that brings them out of a hiding place): no member answers it too. Round 49t: the player polls the
## press in the physics step and the members poll it in the idle step of the same frame — by then the player was no longer hidden, so the hiding place hid them
## again and the door beside it opened, on the one press. Marked by frame AND by a few milliseconds, so it holds whichever step runs first.
static func claim() -> void:
	_taken_frame = Engine.get_process_frames()
	_claimed_msec = Time.get_ticks_msec()


## Would `me` be the one to answer right now? (Read-only: claims nothing.)
static func answers(me: Node, assume_ready: bool = false, action: String = "") -> bool:
	if me == null or not is_instance_valid(me):
		return false
	if WorldState.loot_open:
		return false                     # the loot panel is modal: its own [interact] takes the item, and nothing behind it answers too
	if player_hidden(me):
		return false                     # a hidden player's [interact] brings them OUT (player.gd); it must not also open the door beside the wardrobe
	if _player_down(me):
		return false                     # out of breath, on the floor (player.is_exhausted, docs/STAMINA.md): nothing answers a press until they are up
	if not assume_ready and not _ready(me):
		return false
	return _better_than(me, action) == null


## Is there another member that would answer instead of `me`? (`me` need not be ready itself — the helper names the tests use.)
static func beaten(me: Node) -> bool:
	return me != null and is_instance_valid(me) and _better_than(me) != null


## A member that outranks `me`, or null. Only members of the SAME world compete (a floor, a flat, the hallway…: the nearest ancestor with a Player child), each
## measured from that world's own player — a stair pan's backdrop floor, or a floor left in the tree, is another world and never answers for this one.
static func _better_than(me: Node, action: String = "") -> Node:
	var tree: SceneTree = me.get_tree()
	if tree == null:
		return null
	var world: Node = _world(me)
	var p: Node = _player_of(world, tree)
	if p == null or not is_instance_valid(p):
		return null
	var px: float = p.global_position.x
	var split: bool = apart()
	var mine_searches: bool = searches(me)
	var on_interact: bool = split and mine_searches and action == "interact"      # a searched thing asked about the OTHER key: anything of that key's own comes first
	# A BODY COMES BEFORE A DOOR (owner round 77: standing at a body beside flat 2905, [E] went into the flat). It is searched once and is then out of the way; the door is still there after. So while a body
	# would answer, no door counts as nearer than it. (One floor under every door's distance, not a rule between pairs: three things in reach can then never each lose to another.)
	var body_at := -1.0
	for n in tree.get_nodes_in_group(GROUP):
		if not split and is_instance_valid(n) and not n.is_queued_for_deletion() and n.is_inside_tree() and _rank(n) == RANK_BODY and _world(n) == world and _ready(n):
			var kb := _key(n, px, -1.0)
			if int(kb[0]) == 0 and (body_at < 0.0 or float(kb[1]) < body_at):
				body_at = float(kb[1])
	var mine := _key(me, px, body_at)
	for n in tree.get_nodes_in_group(GROUP):
		if n == me or not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_inside_tree():
			continue
		if _world(n) != world:
			continue
		if split and searches(n) != mine_searches and not on_interact:
			continue
		if not _ready(n):
			continue
		if on_interact and not searches(n):
			return n
		if _less(_key(n, px, body_at), mine):
			return n
	return null


static func _player_down(me: Node) -> bool:
	var tree: SceneTree = me.get_tree()
	if tree == null:
		return false
	var pl: Node = _player_of(_world(me), tree)
	return pl != null and (pl.get("is_exhausted") == true or pl.get("is_dead") == true or pl.get("escaping") == true)      # (the dead used to open doors in the death beat, and the freed player took the game over with them)


## What a press of the key asks, for the things that also answer a CLICK (round 59: the clicks never asked. Behind a loveseat, whose search point is a pixel from the hiding place, one click went through its cushions
## with the player still unseen; and one collapsed on the floor could take what lay beside them). True = the thing does not act and does not claim it: the click falls through to the player's own click-to-move,
## which brings a hidden player OUT and walks them there.
static func click_waits(me: Node) -> bool:
	return WorldState.loot_open or player_hidden(me) or _player_down(me)


static func player_hidden(me: Node) -> bool:
	var tree: SceneTree = me.get_tree()
	if tree == null:
		return false
	var pl: Node = _player_of(_world(me), tree)
	return pl != null and Stealth.conceal_of(pl) == Stealth.HIDDEN


## The world a node belongs to: itself or its nearest ancestor that carries the player (every floor, flat, hallway and lobby does); null for a node outside one.
static func _world(n: Node) -> Node:
	var a: Node = n
	while a != null:
		if a.has_node("Player"):
			return a
		a = a.get_parent()
	return null


## The world `n` belongs to (public form of `_world`, for the stealth spots: a hiding place only offers itself to the player of its OWN flat).
static func world_of(n: Node) -> Node:
	return _world(n)


static func _player_of(world: Node, tree: SceneTree) -> Node:
	if world != null:
		var wp: Node = world.get_node_or_null("Player")
		if wp != null:
			return wp
	return tree.get_first_node_in_group("player")


static func _ready(n: Node) -> bool:
	return n.has_method("interact_ready") and bool(n.call("interact_ready"))


## [stands aside, distance (a door's is never under `body_at`), rank, instance id]
static func _key(n: Node, px: float, body_at: float) -> Array:
	var x: float = float(n.call("interact_x")) if n.has_method("interact_x") else n.global_position.x
	var rank: int = _rank(n)
	var aside: int = 1 if n.has_method("interact_aside") and bool(n.call("interact_aside")) else 0
	var far: float = absf(px - x)
	if rank == RANK_DOOR:
		far = maxf(far, body_at)
	return [aside, far, rank, n.get_instance_id()]


static func _rank(n: Node) -> int:
	return int(n.call("interact_rank")) if n.has_method("interact_rank") else RANK_THING


static func _less(a: Array, b: Array) -> bool:
	for i in range(a.size()):
		if a[i] != b[i]:
			return a[i] < b[i]
	return false
