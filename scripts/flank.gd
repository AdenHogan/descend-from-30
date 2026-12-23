class_name Flank
extends RefCounted

# FLANKING (owner 2026-12-17: "enemies moving past the player when too many are on one side", and one going round "by the far stairwell"). docs/ENEMY_AI_TABLE.md "flank". Two traits in data/enemy_kinds.json:
#
#   swing_round   (Servant, Deep) CROWD_MIN or more of them stand on ONE side of the player and at least LEAD more than on the other: the NEAREST that can passes the player and takes the other side. It shows
#                 "!" and gathers itself for WIND seconds first, does not strike while it passes, and never starts without clear floor (no wall, no person, no fire) to stand on beyond the player.
#   long_way      (Servant) the player has HELD the same stretch of corridor against them for HELD_FOR seconds: the one at the BACK turns away, walks to the stairwell behind it, and comes out of the
#                 other one a while later. Both stairwells must be clear: NOTHING opens a door or removes a barricade, so a barricade shuts this off.
#
# One of these belongs to each creature that has the brain (the standard family and the Deep own a `flank`); a kind without the traits never leaves the first line of `tick`. A shove, a blow or a
# fire ends a move at once. A passing body uses the game's own way past (`make_way`): it is only solid again once it is clear of the player, so it can never lodge in them.
# It starts below the easy floors (WorldState.descent_ramp is 0 on 30 and 29). `EVERY` / `LONG_EVERY` are shared by the whole pack, so the player is not leapfrogged.

const Crowd := preload("res://scripts/enemy_crowd.gd")

const CROWD_MIN := 3               # this many on one side is "too many" ...
const LEAD := 3                    # ... if it is also this many more than on the other
const NEAR := 95.0                 # a creature starts its pass from this close
const WIND := 0.4                  # the tell: it stands, "!" over it, before it goes
const PASS_SPEED := 1.5            # x its own speed while it passes
const PASS_TIME := 5.0             # it gives the pass up after this long
const EVERY := 8.0                 # seconds between one pass and the next, for the whole pack
const BEYOND := 12.0               # it stops this far outside its own reach on the far side
const BODY := 35.0                 # half the widest body that does it (the Deep), for the room it needs
const HELD_FOR := 6.0              # the player has kept them off this long ...
const HELD_WITHIN := 90.0          # ... without moving further than this
const LONG_EVERY := 40.0
const LONG_CLEAR := 90.0           # the player coming after one that is walking off, this close, brings it back into the fight
const LONG_TIME := 40.0            # it gives the walk up after this long
const LONG_DELAY := Vector2(9.0, 15.0)    # seconds between going into one stairwell and coming out of the other
const SENSE_EVERY := 0.2

var mode := ""                     # "" | "wind" | "swing" | "long"
var side := 0.0                    # the side of the player a pass is going TO
var exit_x := 0.0                  # the stairwell the long way leaves by
var _t := 0.0
var _look := randf() * SENSE_EVERY
var _held := 0.0
var _anchor := NAN
var _clear := false


func stop() -> void:
	mode = ""


## Called just before move_and_slide, after the creature has decided this frame's walk: it overrides it while a move is on.
func tick(e: CharacterBody2D, delta: float) -> void:
	if mode == "":
		_look -= delta
		if _look > 0.0:
			return
		_look = SENSE_EVERY
		_consider(e)
		if mode == "":
			return
	var player = e.get("player")
	if not _able(e, player):
		stop()
		return
	_t -= delta
	match mode:
		"wind":
			_hold(e, player)
			if _t <= 0.0:
				mode = "swing"
				_t = PASS_TIME
		"swing":
			_pass(e, player)
		"long":
			_walk_off(e, player)


# --- may it? -----------------------------------------------------------------------------------------------------------------------------------

## Fighting the player on the floor they stand on, and free to move.
func _able(e: Node2D, player) -> bool:
	if not is_instance_valid(player) or player.get("is_dead") == true or player.get("is_dying") == true:
		return false
	if not (str(e.get("state")) in ["chase", "attack"]) or e.get("prey") != player or str(e.get("mind")) != "":
		return false
	if e.get("tutorial_scripted") == true or e.get("on_balcony_plane") == true or e.get("on_fire") == true or str(e.get("fire_mode")) not in ["", "<null>"]:
		return false
	return Crowd.engaged(e) and Crowd.ENEMY_PLANE.same_plane(e, player)


func _consider(e: CharacterBody2D) -> void:
	var player = e.get("player")
	if not _able(e, player):
		_held = 0.0
		return
	var kind := EnemyTraits.kind_of(e)
	var swings := EnemyTraits.has_trait(kind, "swing_round")
	var long_way := EnemyTraits.has_trait(kind, "long_way")
	if not swings and not long_way:
		return
	var hp_floor := int(e.get("hp_floor"))
	if WorldState.descent_ramp(hp_floor if hp_floor >= 0 else WorldState.current_floor) <= 0.0:
		return
	var px: float = player.global_position.x
	if is_nan(_anchor) or absf(px - _anchor) > HELD_WITHIN:
		_anchor = px
		_held = 0.0
	var c := count(e, player)
	if c["mine"] < CROWD_MIN:
		_held = 0.0
		return
	_held += SENSE_EVERY
	var my_side: float = 1.0 if e.global_position.x >= px else -1.0
	if swings and c["mine"] - c["other"] >= LEAD and c["nearest"] and absf(e.global_position.x - px) <= NEAR \
			and _due(player, "flank_pass_at") and room_beyond(e, player, -my_side):
		side = -my_side
		mode = "wind"
		_t = WIND
		_claim(player, "flank_pass_at", EVERY)
		EnemyMind.tell(e, "alert")
	elif long_way and c["last"] and _held >= HELD_FOR and _due(player, "flank_long_at") and way_round(e, my_side):
		mode = "long"
		_t = LONG_TIME
		_clear = false
		_held = 0.0
		_claim(player, "flank_long_at", LONG_EVERY)
		EnemyMind.tell(e, "search")


## Who is on which side: {mine, other, nearest: nothing that can swing round is nearer than I am, last: nobody on my side stands further back}.
static func count(e: Node2D, player: Node2D) -> Dictionary:
	var px := player.global_position.x
	var dx := e.global_position.x - px
	var out := {"mine": 1, "other": 0, "nearest": true, "last": true}
	for o in e.get_tree().get_nodes_in_group("zombie"):
		if o == e or not (o is Node2D) or not Crowd.engaged(o) or not Crowd.ENEMY_PLANE.same_plane(o, player):
			continue
		var odx: float = o.global_position.x - px
		if absf(odx) > Crowd.ENGAGE_RANGE or absf(o.global_position.y - e.global_position.y) > Crowd.PLANE_TOLERANCE:
			continue
		if (odx >= 0.0) != (dx >= 0.0):
			out["other"] += 1
			continue
		out["mine"] += 1
		var nearer: bool = absf(odx) < absf(dx) or (absf(odx) == absf(dx) and o.get_instance_id() < e.get_instance_id())
		if not nearer:
			out["last"] = false
		elif EnemyTraits.has_trait(EnemyTraits.kind_of(o), "swing_round"):
			out["nearest"] = false
	return out


static func _due(player: Node, key: String) -> bool:
	return Engine.get_physics_frames() >= int(player.get_meta(key, 0))


static func _claim(player: Node, key: String, seconds: float) -> void:
	player.set_meta(key, Engine.get_physics_frames() + int(seconds * Engine.physics_ticks_per_second))


## Is there floor to stand on past the player: nothing solid (a wall, a person) and no fire between them and the spot?
static func room_beyond(e: CharacterBody2D, player: Node2D, to: float) -> bool:
	var need: float = float(e.call("attack_reach")) + BEYOND + BODY
	var skip: Array[RID] = []
	for z in e.get_tree().get_nodes_in_group("zombie"):
		if z is CollisionObject2D:
			skip.append(z.get_rid())
	if player is CollisionObject2D:
		skip.append(player.get_rid())
	var from := Vector2(player.global_position.x, e.global_position.y)
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(to * need, 0.0), e.collision_mask, skip)
	if not e.get_world_2d().direct_space_state.intersect_ray(q).is_empty():
		return false
	var d := 0.0
	while d <= need:
		if FireSense.burning_at(e, from.x + to * d):
			return false
		d += FireSense.STEP
	return true


## Can it go round by the stairs: a live corridor, both stairwells clear, no fire on its way there? Remembers which one it leaves by.
func way_round(e: Node2D, my_side: float) -> bool:
	var bf: Node = WorldState.owning_scene_root(e)
	if bf == null or not bf.has_method("flank_stairs"):
		return false
	var stairs: Dictionary = bf.flank_stairs()
	if stairs.is_empty():
		return false
	exit_x = float(stairs["right"] if my_side > 0.0 else stairs["left"])
	if signf(exit_x - e.global_position.x) != my_side:
		return false                              # it already stands at (or past) the stairwell's mouth
	var x: float = e.global_position.x
	while absf(exit_x - x) > FireSense.STEP:
		if FireSense.burning_at(e, x):
			return false
		x += my_side * FireSense.STEP
	return true


# --- doing it ----------------------------------------------------------------------------------------------------------------------------------

func _walk(e: CharacterBody2D, vx: float) -> void:
	e.set("state", "chase")                       # (a swing it was about to begin is dropped: nothing strikes while it moves)
	e.velocity.x = vx
	var spr = e.get("animated_sprite")
	if spr != null:
		spr.flip_h = vx < 0.0
		spr.play("Walk")


func _hold(e: CharacterBody2D, player: Node2D) -> void:
	e.set("state", "chase")
	e.velocity.x = 0.0
	var spr = e.get("animated_sprite")
	if spr != null:
		spr.flip_h = player.global_position.x < e.global_position.x
		spr.play("Idle")


func _pass(e: CharacterBody2D, player: Node2D) -> void:
	var gone: float = (e.global_position.x - player.global_position.x) * side
	if _t <= 0.0 or gone >= float(e.call("attack_reach")) + BEYOND:
		stop()
		return
	if gone > 0.0 and e.is_on_wall():              # the player backed it up against something: this is far enough
		stop()
		return
	e.call("make_way")
	_walk(e, side * float(e.get("SPEED")) * PASS_SPEED)


func _walk_off(e: CharacterBody2D, player: Node2D) -> void:
	var gap := absf(player.global_position.x - e.global_position.x)
	_clear = _clear or gap > LONG_CLEAR + 20.0     # (it starts out in the crush: only a player who comes AFTER it brings it back)
	if _t <= 0.0 or (_clear and gap < LONG_CLEAR):
		stop()
		return
	var dx := exit_x - e.global_position.x
	e.set("alert_timer", maxf(float(e.get("alert_timer")), 1.0))     # it knows where they are as it goes (its own sight is shorter than the corridor), unless they hide
	e.set("_alert_positional", false)
	if absf(dx) > 6.0:
		_walk(e, signf(dx) * float(e.get("SPEED")))
		return
	stop()
	var bf: Node = WorldState.owning_scene_root(e)
	if bf != null and bf.has_method("take_long_way"):
		e.velocity.x = 0.0
		bf.take_long_way(e, exit_x)
