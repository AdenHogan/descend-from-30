class_name FollowerExit
extends RefCounted

# THE WAY OUT (owner 2026-12-07, a playtest of the hiding places: "The enemy does successfully pass the player who is hidden but as it is close to the door to the apartment, the enemy just stops
# after slightly clearing the sofa. In situations like these, really, the enemy should leave the apartment through the door and go out into the hallway. When the player leaves the apartment, the
# enemy will be near but not right outside, it's not fair otherwise. A little clearance is required.").
#
#   WHO    only what CAME IN through the front door: a follower that chased the player in, an entrant a breach flat sends, a thing that wandered in through a door left ajar
#          (WorldState "DOORS LEFT AJAR"). A flat's own residents have nowhere to go, so they stand as before.
#   WHEN   it has nothing left to chase or look for (EnemyMind: no mind, on no one), is within NEAR of the door and has stood there PAUSE seconds. It is only ever asked on a frame the enemy is
#          idle (enemy_zombie_standard, after EnemyMind.idle_tick says it has nothing to do), so a player in its sight is chased, never left behind.
#   HOW    it walks to the door (mind "leave", EnemyMind.idle_tick -> step), fades into the doorway with the door's own creak, and is gone from the flat.
#   THEN   its corridor slot is open again and it is remembered standing FLAT_EXIT_CLEAR_MIN..MAX px along the corridor from that door (WorldState.record_flat_exit): near, but not right outside.
#          One that came from no corridor slot (a breach's) just goes back where it came from - its flat sends it in again on the next visit.
#
# Only with WorldState.follow_rule (the real New Game turns it on, like the followers themselves): the older suites' breach flats behave exactly as they did.

const NEAR := 260.0              # an entrant that gives up this close to its door goes back out through it (a flat is 480-720 px inside; a hiding place by the door is well within this)
const PAUSE := 1.6               # it stands there this long with nothing to do before it turns for the door
const FADE_AT := 80.0            # it starts to fade into the doorway this near the door (the wall stops its body a few strides short of the door's own x)
const FADE_TIME := 0.5
const WALK_SLACK := 3.0          # seconds beyond the walk itself before it gives up reaching the door (a jam)
const CREAK := preload("res://assets/audio/doors/doorOpen_2.ogg")

const M_IDLE_T := "exit_idle_t"          # meta: seconds it has stood idle near the door ...
const M_IDLE_F := "exit_idle_f"          # ... and the physics frame it was last counted on (a gap in the count starts it again)
const M_FADING := "exit_fading"          # meta: the fade into the doorway has begun
const M_TWEEN := "exit_tween"
const M_NO_ROOM := "exit_no_room"        # meta: nowhere in the corridor to stand it (it stays in the flat as before)


## The flat room an enemy stands in, or null (a corridor, a stairwell, a freed node).
static func room_of(e: Node) -> Node:
	var room: Node = e.get_parent() if is_instance_valid(e) else null
	return room if room != null and room.has_method("exit_walk_points") else null


## The room's front-door trigger (door_open.gd), which stands at the foot of the end wall the front door is drawn in.
static func door_of(e: Node) -> Node2D:
	var room := room_of(e)
	return room.get_node_or_null("Area2D") as Node2D if room != null else null


## Did it come in through the front door? (A follower, or a door entrant of a breach flat or a door left ajar.)
static func came_in_by_the_door(e: Node) -> bool:
	return e.get("is_follower") == true or e.has_meta("_door_entrant")


## The corridor slot it came from: its follow_origin, else (a follower left standing in the flat on an earlier visit) read back out of its own flat_in key
## (WorldState.flat_follow_key: `<floor>:flat_in:<flat>:<origin with ':' as '_'>:<kind>`), else "" (a breach's entrant has no slot).
static func origin_of(e: Node) -> String:
	var o := str(e.get("follow_origin"))
	if o != "":
		return o
	var key := str(e.get("spawn_key"))
	if key.contains(":flat_in:"):
		return key.get_slice(":", 3).replace("_", ":")
	return ""


## Is this origin a slot of THIS flat's own floor (`<floor>:<x>:<y>`)? Something from another floor's slot (a stair follower, a boss) has no corridor here to be set down in.
static func native(origin: String, apt_id: String) -> bool:
	var p := origin.split(":")
	return p.size() == 3 and p[0] == str(WorldState._apartment_floor(apt_id)) and p[1].is_valid_float() and p[2].is_valid_float()


## May this enemy go back out right now (everything but the PAUSE)?
static func may_leave(e: Node2D) -> bool:
	if not WorldState.follow_rule or WorldState.exit_spawn_x == 0.0 or e.has_meta(M_NO_ROOM):
		return false
	if not came_in_by_the_door(e) or not EnemyMind.can_think(e) or e.get("is_dead") == true or str(e.get("mind")) != "":
		return false
	var door := door_of(e)
	if door == null or WorldState.flat_follow_kind(e) == "":
		return false
	if absf(e.global_position.x - door.global_position.x) > NEAR:
		return false
	var origin := origin_of(e)
	return origin == "" or native(origin, str(room_of(e).get("apartment_id")))


## Called on every frame an enemy has nothing to do (EnemyMind.idle_tick returned false). True = it has turned for the door and owns the frame.
static func tick(e: Node2D, delta: float, speed: float) -> bool:
	if not may_leave(e):
		return false
	var now := Engine.get_physics_frames()
	var t: float = float(e.get_meta(M_IDLE_T, 0.0)) if now - int(e.get_meta(M_IDLE_F, -10)) <= 2 else 0.0
	t += delta
	e.set_meta(M_IDLE_T, t)
	e.set_meta(M_IDLE_F, now)
	if t < PAUSE:
		return false
	var origin := origin_of(e)
	if origin != "" and is_nan(WorldState.flat_exit_x(origin, WorldState.exit_spawn_x, WorldState._apartment_floor(str(room_of(e).get("apartment_id"))))):
		e.set_meta(M_NO_ROOM, true)          # no clear stretch of corridor to set it down in: it stays, as it did before this existed
		return false
	var door := door_of(e)
	var sp = e.get("SPEED")
	var walk: float = maxf(float(sp) if sp != null else 40.0, 10.0)
	e.set("mind", "leave")
	e.set("mind_x", door.global_position.x)
	e.set("mind_t", absf(door.global_position.x - e.global_position.x) / walk + WALK_SLACK)
	e.set("_seen_valid", false)
	e.remove_meta(M_IDLE_T)
	return step(e, delta, speed)


## One frame of the walk to the door (EnemyMind.idle_tick's "leave" arm). True = it owns the frame (velocity and animation set).
static func step(e: Node2D, delta: float, speed: float) -> bool:
	var door := door_of(e)
	var spr: AnimatedSprite2D = e.get("animated_sprite")
	if door == null or spr == null or not WorldState.follow_rule:
		_stop(e)
		return false
	var dx: float = door.global_position.x - e.global_position.x
	if not e.has_meta(M_FADING):
		if absf(dx) <= FADE_AT:
			_fade_out(e, door, spr)
		else:
			var budget: float = float(e.get("mind_t")) - delta
			e.set("mind_t", budget)
			if budget <= 0.0:                    # it cannot get there (a jam): it stands where it is, as before
				_stop(e)
				return false
	e.state = "idle"                             # (never "chase": that word means "on the player")
	e.velocity.x = signf(dx) * speed
	spr.flip_h = dx < 0.0
	spr.play("Walk")
	return true


static func _stop(e: Node) -> void:
	if str(e.get("mind")) == "leave":
		e.set("mind", "")


static func _fade_out(e: Node2D, door: Node2D, spr: AnimatedSprite2D) -> void:
	e.set_meta(M_FADING, true)
	var tw := e.create_tween()                   # bound to the enemy: it goes when the enemy does
	tw.tween_property(spr, "modulate:a", 0.0, FADE_TIME)
	tw.tween_callback(finish.bind(e))
	e.set_meta(M_TWEEN, tw)
	creak(door)


## The fade is over. Still on its way out (no chase, no noise has turned it round since): it is gone from the flat and the corridor keeps it where WorldState.record_flat_exit says.
static func finish(e: Node2D) -> void:
	if not is_instance_valid(e) or not e.is_inside_tree() or e.get("is_dead") == true:
		return
	if str(e.get("mind")) != "leave":            # something turned it round while it faded (it saw them, it heard a noise): it stays
		abort(e)
		return
	var room := room_of(e)
	var origin := origin_of(e)
	if room == null or WorldState.flat_follow_kind(e) == "":
		abort(e)
		return
	if origin != "":
		var stood := WorldState.record_flat_exit(origin, WorldState.flat_follow_kind(e), int(e.get("current_hp")), WorldState.exit_spawn_x, str(room.get("apartment_id")))
		if not stood:
			e.set_meta(M_NO_ROOM, true)
			abort(e)
			return
		WorldState.zombie_positions.erase(str(e.get("spawn_key")))      # (no memory of it in the flat: it is out there now)
	e.set("left_floor", true)                    # enemy_zombie_standard._exit_tree: it left this floor - leave no memory of it here
	e.queue_free()


## It stays after all: its colour back, the walk forgotten.
static func abort(e: Node2D) -> void:
	var tw = e.get_meta(M_TWEEN, null)
	if tw is Tween and tw.is_valid():
		tw.kill()
	var spr = e.get("animated_sprite")
	if spr != null:
		spr.modulate.a = 1.0
	for m in [M_FADING, M_TWEEN, M_IDLE_T, M_IDLE_F]:
		if e.has_meta(m):
			e.remove_meta(m)
	_stop(e)


## The door's own creak, where the door is (the same sound a follower makes coming in).
static func creak(door: Node2D) -> void:
	var host := door.get_parent()
	if host == null:
		return
	var p := AudioStreamPlayer2D.new()
	p.stream = CREAK
	p.pitch_scale = randf_range(0.85, 0.95)
	p.volume_db = -2.0
	p.max_distance = 1100.0
	host.add_child(p)
	p.global_position = door.global_position
	p.finished.connect(p.queue_free)
	p.play()
