class_name FireSense
extends RefCounted

# FIRE INTELLIGENCE (owner 2026-12-17: "I don't think enemies should mindlessly stand in fire... a burning one should panic and run... even move back and away to avoid the fire after the molotov explodes. We want
# intelligence, rather than the mindless zombie archetype."). docs/ENEMY_AI_TABLE.md "fire_sense". A creature whose row in data/enemy_kinds.json lists the trait `fire_sense` (the Servant first):
#
#   KEEP CLEAR   it will not walk into flames, or stand beside them: it stops short (HOLD) of a fire in its way, and backs off (RETREAT) from one that is close, until it has CLEAR px of room again
#                (hysteresis, so it does not jitter at the edge). A fire the player lights between them - a Molotov - is therefore a wall for as long as it burns, and the splash that bursts out under
#                a creature's feet is backed away from as it spreads.
#   PANIC        a creature that is itself ALIGHT runs, away from the flames by the shortest way out of them (the nearer edge of the burning stretch it stands in), quicker than it walks, and does not
#                attack while it runs. It can still burn to death - it is not saved, only no longer stupid.
#   CORNERED     a creature with a wall behind it has nowhere to go: it stands and fights as it always did (never stranded in a dead end doing nothing).
#
# What it reads: every fire in the creature's own scene - the corridor's FireField and a flat's ApartmentFire (group "fire_field", `is_burning_at(x)`) and each Molotov splash (group "molotov_fire", `in_fire`).
# One question for all three: `burning_at(creature, x)`. Two hooks in enemy_zombie_standard._physics_process: `before` (sense, cancel an attack while panicking) and `after` (override this frame's walk).
# Fire does NOT fear the creature back out of an attack that is already landing on the player unless the creature is itself alight.
#
# EVERY KIND THAT CAN WALK HAS IT (round 59; the owner's "do the variant AI types", docs/ENEMY_AI_TABLE.md). The rules are the Servant's; what differs is data on the kind's row in enemy_kinds.json:
#   `fire_margin`  x HOLD / RETREAT / CLEAR (the Pod, which burns twice as fast, keeps the most room; the Deep is wide)      `fire_react`  seconds between looks (the Deep is slow to notice)
# A shove, a knock-down and a stagger are never overridden: a body pushed INTO the flames goes into them. The Bloated will not coil to spring, nor the Seam shriek to dive, across a fire (`path_clear`); once in
# the air they land where they land. The Pod does not back away from the player into flames: with fire behind it, it stands and spits.

const LOOK := 150.0                 # how far either side a creature feels for flames
const STEP := 14.0                  # the scan's step (a cell is 42 px, a spot's bed 34 either side)
const SENSE_EVERY := 0.1            # seconds between looks (the movement override still runs every frame)
const HOLD := 85.0                  # advancing toward a fire it stops this far short of its nearest burning sample
const RETREAT := 60.0               # nearer than this and it backs away
const CLEAR := 105.0                # ...until it has this much room (RETREAT < HOLD < CLEAR)
const RETREAT_SPEED := 0.65         # x its speed backing off
const PANIC_SPEED := 1.6            # x its speed when alight
const PANIC_LINGER := 0.6           # it keeps running a moment after the flames on it go out
const TRAIT := "fire_sense"
const SCORCH := 30.0                # flames this near its feet: it will not even begin a blow
const MEAL := 50.0                  # a player within this is fought at the fire's edge (further than SCORCH from it); a ranged kind backs off first
const HELD_STATES := ["hit", "knockdown", "recovering"]      # the body is not its own: a shove into the fire is a shove into the fire


static func enabled(e: Node) -> bool:
	if e.get("is_dead") == true or e.get("tutorial_scripted") == true or e.get("stair_mode") == true:
		return false
	var ph = e.get("riser_phase")
	if ph != null and str(ph) != "":
		return false
	if float(e.get("SPEED")) <= 0.0:
		return false
	var wall = e.get("wall_mode")
	if wall != null and str(wall) != "":
		return false
	return EnemyTraits.has_trait(EnemyTraits.kind_of(e), TRAIT)


## Is there fire at world x in the creature's own scene? The one question put to all three sources.
static func burning_at(e: Node2D, x: float) -> bool:
	var root: Node = WorldState.owning_scene_root(e)
	var tree := e.get_tree()
	for f in tree.get_nodes_in_group("fire_field"):
		if is_instance_valid(f) and f.has_method("is_burning_at") and WorldState.owning_scene_root(f) == root and f.is_burning_at(x):
			return true
	for m in tree.get_nodes_in_group("molotov_fire"):
		if is_instance_valid(m) and WorldState.owning_scene_root(m) == root and m.in_fire(x, m.global_position.y):
			return true
	return false


## The x of the nearest burning sample within LOOK of the creature (NAN = none).
static func nearest_fire_x(e: Node2D) -> float:
	var best := NAN
	var d := 0.0
	while d <= LOOK:
		for sgn in [-1.0, 1.0]:
			var x: float = e.global_position.x + sgn * d
			if burning_at(e, x):
				return x                      # scanning outward in both directions: the first hit is the nearest
		d += STEP
	return best


static func margin(e: Node) -> float:
	return float(EnemyTraits.value(EnemyTraits.kind_of(e), "fire_margin", 1.0))


## In the air (the Bloated's spring, the Seam's lunge): it cannot turn.
static func _airborne(e: Node) -> bool:
	return str(e.get("pounce")) == "leap" or str(e.get("dive")) == "spin"


## Is there no flame between the creature and `dist` px in direction `dir`? (What a spring or a lunge asks before it starts; a kind without the sense never looks.)
static func path_clear(e: Node2D, dir: float, dist: float) -> bool:
	if not enabled(e):
		return true
	var d := 0.0
	while d <= dist:
		if burning_at(e, e.global_position.x + dir * d):
			return false
		d += STEP
	return true


## Is the fire it is minding on this side of it? (The Pod asks before it backs away.)
static func fire_on_side(e: Node2D, dir: float) -> bool:
	var fx = e.get("_fire_x")
	if str(e.get("fire_mode")) == "" or fx == null or is_nan(float(fx)):
		return false
	return signf(float(fx) - e.global_position.x) == dir


## Which way out of the flames it stands in is shorter: -1 (left) or +1 (right); 0 when it is not in any. Ties go away from `away_from_x`.
static func way_out(e: Node2D, away_from_x: float) -> float:
	var x0: float = e.global_position.x
	if not burning_at(e, x0):
		return 0.0
	var dl := 0.0
	while dl < 400.0 and burning_at(e, x0 - dl):
		dl += STEP
	var dr := 0.0
	while dr < 400.0 and burning_at(e, x0 + dr):
		dr += STEP
	if absf(dl - dr) < STEP:
		return -1.0 if x0 >= away_from_x else 1.0
	return -1.0 if dl < dr else 1.0


static func before(e: Node2D, delta: float) -> void:
	if not enabled(e):
		if str(e.get("fire_mode")) != "":
			e.set("fire_mode", "")
		return
	e.set("_fire_swing", str(e.get("state")) == "attack")
	var t: float = float(e.get("_fire_t")) - delta
	e.set("_fire_t", t)
	var alight: bool = e.get("on_fire") == true
	if alight != (str(e.get("fire_mode")) == "panic") and (alight or float(e.get("_panic_t")) <= 0.0):
		t = 0.0                                    # it has just caught fire (or just stopped burning): look NOW, not at the next beat
	if alight:
		e.set("_panic_t", PANIC_LINGER)
	elif float(e.get("_panic_t")) > 0.0:
		e.set("_panic_t", float(e.get("_panic_t")) - delta)
	if t > 0.0:
		_cancel_attack_if_panicking(e)
		return
	e.set("_fire_t", float(EnemyTraits.value(EnemyTraits.kind_of(e), "fire_react", SENSE_EVERY)))
	var player = e.get("player")
	var px: float = player.global_position.x if player != null and is_instance_valid(player) else e.global_position.x
	var mode := ""
	if alight or float(e.get("_panic_t")) > 0.0:
		var dir := way_out(e, px)
		if dir == 0.0:                         # alight but out of the flames (a weapon's fire): away from where it was last scared, else away from the player
			var fx: float = float(e.get("_fire_x"))
			dir = signf(e.global_position.x - (fx if not is_nan(fx) else px))
			if dir == 0.0:
				dir = -1.0 if e.global_position.x >= px else 1.0
		e.set("_fire_dir", dir)
		mode = "panic"
	else:
		var fx := nearest_fire_x(e)
		e.set("_fire_x", fx)
		if not is_nan(fx):
			var dist: float = absf(fx - e.global_position.x)
			var prev := str(e.get("fire_mode"))
			var k := margin(e)
			if dist < RETREAT * k or (prev == "retreat" and dist < CLEAR * k):
				mode = "retreat"
			elif dist < HOLD * k:
				mode = "hold"
	e.set("fire_mode", mode)
	_cancel_attack_if_panicking(e)


static func _cancel_attack_if_panicking(e: Node2D) -> void:
	if str(e.get("fire_mode")) == "panic" and not _cornered(e) and str(e.get("state")) == "attack":
		e.set("state", "chase")


## A wall right behind the way it wants to go: nowhere to run, so it fights.
static func _cornered(e: Node2D) -> bool:
	if not (e is CharacterBody2D) or not e.is_on_wall():
		return false
	var dir: float = float(e.get("_fire_dir"))
	var mode := str(e.get("fire_mode"))
	if mode == "retreat":
		var fx: float = float(e.get("_fire_x"))
		dir = signf(e.global_position.x - fx) if not is_nan(fx) else dir
	return signf(e.get_wall_normal().x) == -signf(dir) and dir != 0.0


## Called just before move_and_slide: override this frame's walk by the creature's fire mode.
static func after(e: Node2D, _delta: float) -> void:
	var mode := str(e.get("fire_mode"))
	if mode == "" or not enabled(e) or str(e.get("state")) in HELD_STATES or _airborne(e):
		return
	var spr: AnimatedSprite2D = e.get("animated_sprite")
	var speed: float = float(e.get("SPEED"))
	match mode:
		"panic":
			if _cornered(e):
				return
			var dir: float = float(e.get("_fire_dir"))
			e.velocity.x = dir * speed * PANIC_SPEED
			if str(e.get("state")) in ["attack", "idle"]:
				e.set("state", "chase")
			_drop_tactics(e)
			if spr != null:
				spr.flip_h = dir < 0.0
				spr.play("Walk")
		"retreat":
			if _cornered(e):
				return
			var fx: float = float(e.get("_fire_x"))
			if is_nan(fx):
				return
			if str(e.get("state")) == "attack":
				# a blow under way is finished; a new one is begun only on a player right there, and never with the flames at its feet
				if e.get("_fire_swing") == true or (absf(fx - e.global_position.x) >= SCORCH and e.has_method("_reach_to_player") and e._reach_to_player() <= MEAL):
					return
				e.set("state", "chase")
			_drop_tactics(e)
			var away := signf(e.global_position.x - fx)
			if away == 0.0:
				away = 1.0
			e.velocity.x = away * speed * RETREAT_SPEED
			if spr != null:
				spr.flip_h = fx < e.global_position.x          # backs off still facing the flames
				spr.play("Walk")
		"hold":
			var fx: float = float(e.get("_fire_x"))
			if is_nan(fx):
				return
			var toward := signf(fx - e.global_position.x)
			if signf(e.velocity.x) == toward and toward != 0.0:        # only the step INTO the fire is refused
				e.velocity.x = 0.0
				if str(e.get("state")) != "attack" and spr != null:
					spr.flip_h = fx < e.global_position.x
					spr.play("Idle")


## Alight: the coil before a spring and the shriek before a lunge are off (no cooldown: it may try again once the flames are out).
static func _drop_tactics(e: Node2D) -> void:
	if str(e.get("pounce")) == "wind":
		e._end_pounce(false)
	if str(e.get("dive")) == "scream":
		e._end_dive(false)
