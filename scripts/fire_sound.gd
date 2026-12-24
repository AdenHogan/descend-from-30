class_name FireSound
extends RefCounted

# WHAT FIRE SOUNDS LIKE (round 60; docs/AUDIO.md "The recorded sounds"): the one list of its recordings and the one place that says how loud a fire is. The files are cut from recordings of real fires by
# tools/cut_recordings.py; until then they were filtered noise (tools/gen_fire_audio.py), a burning flat made no sound at all, a body only made one when a Molotov lit it, and the extinguisher was silent.
#
#   A STANDING FIRE   `tend` keeps one loop going for a fire that has a `flame_near(x)` (the corridor's FireField, a flat's ApartmentFire): as loud as its nearest flame is near the player of the same place.
#                     A light fire crackles; a blaze is another recording, a roar.
#   A BODY ALIGHT     `caught` is the whoomph as it goes up; the flames that cling to it (scripts/enemy_fire.gd) crackle after it, CRACKLES_AT_ONCE of them at the most.
#   PUTTING IT OUT    the canister's jet (`jet`), and the hiss where it lands on flames (`doused`).

const F := "res://assets/audio/fire/"

const LOOPS := [preload(F + "fire_loop.wav"), preload(F + "blaze_loop.wav")]            # by stage: LIGHT, BLAZE (a charred place has no flame to hear)
const CATCH := [preload(F + "flame_catch_0.wav"), preload(F + "flame_catch_1.wav"), preload(F + "flame_catch_2.wav")]
const IGNITE := [preload(F + "molotov_ignite_0.wav"), preload(F + "molotov_ignite_1.wav")]
const DOUSE := [preload(F + "fire_douse_0.wav"), preload(F + "fire_douse_1.wav")]
const JET := [preload(F + "extinguisher_jet_0.wav"), preload(F + "extinguisher_jet_1.wav")]

const NEAR_DB := [-15.0, -9.0]          # standing by it, by stage
const REACH := 620.0                    # px from the nearest flame at which a standing fire can no longer be heard
const SWELL := 60.0                     # dB a second: how fast it follows the player's steps

const IGNITE_DB := 2.5
const CATCH_DB := -1.0
const DOUSE_DB := 2.0
const JET_DB := 1.0
const BURST_DB := -9.0                  # a Molotov's splash at full width (its own loop, scripts/molotov_fire.gd)
const CRACKLE_DB := -13.0
const CRACKLE_REACH := 380.0
const CRACKLES_AT_ONCE := 2

const CATCH_GAP := 220                  # ms: five bodies lit by one burst go up with one whoomph
const CATCH_AGAIN := 4000               # ms: ...and one that stumbles in and out of the flames does not go up again with every step
static var _caught_ms: int = -100000


## How loud a fire is, 0 (silent) to 1 (standing by it), `near` px from its nearest flame (INF: nothing burns).
static func loudness(near: float) -> float:
	return clampf(1.0 - near / REACH, 0.0, 1.0) if near < INF else 0.0


## Every frame, by a standing fire: the loop of its stage, as loud as its nearest flame is near the player of its own place. Give it the player node it handed back last time (null at first).
static func tend(fire: Node, loop: AudioStreamPlayer, stage: int, delta: float) -> AudioStreamPlayer:
	var root := fire.get_parent()
	var p = root.get_node_or_null("Player") if root != null else null
	if p == null or root.get("passive") == true:                  # (a backdrop's fire is scenery)
		return loop
	var loud := loudness(float(fire.call("flame_near", p.global_position.x))) if stage < LOOPS.size() else 0.0
	if loop == null or not is_instance_valid(loop):
		if loud <= 0.0:
			return null
		loop = AudioStreamPlayer.new()
		loop.name = "FireLoop"
		loop.volume_db = -60.0
		fire.add_child(loop)
	if loud > 0.0 and int(loop.get_meta("stage", -1)) != stage:       # (it has grown into a blaze, or this is the first time)
		loop.set_meta("stage", stage)
		loop.stream = Sfx.looped(LOOPS[stage])
		loop.play(randf() * 2.0)
	var want: float = float(NEAR_DB[clampi(stage, 0, NEAR_DB.size() - 1)]) + linear_to_db(maxf(loud * loud, 0.001))
	loop.volume_db = move_toward(loop.volume_db, want, delta * SWELL)
	return loop


## A body has caught light: the whoomph, once.
static func caught(body: Node2D) -> void:
	if body == null or not body.is_inside_tree():
		return
	var now := Time.get_ticks_msec()
	if now - _caught_ms < CATCH_GAP or now - int(body.get_meta("caught_ms", -100000)) < CATCH_AGAIN:
		return
	_caught_ms = now
	body.set_meta("caught_ms", now)
	Sfx.at(body.get_parent(), Sfx.pick(CATCH), body.global_position, CATCH_DB, randf_range(0.94, 1.08), 800.0)


## The flames on a burning body crackle with it, if there are not enough of them already.
static func crackle(flames: Node2D) -> AudioStreamPlayer2D:
	if flames.get_tree().get_nodes_in_group("body_crackle").size() >= CRACKLES_AT_ONCE:
		return null
	var p := AudioStreamPlayer2D.new()
	p.name = "Crackle"
	p.stream = Sfx.looped(LOOPS[0])
	p.volume_db = CRACKLE_DB
	p.max_distance = CRACKLE_REACH
	p.pitch_scale = randf_range(1.0, 1.15)
	p.add_to_group("body_crackle")
	flames.add_child(p)
	p.play(randf() * 6.0)
	return p


## The canister's jet, from the hands that hold it.
static func jet(who: Node2D) -> void:
	Sfx.at(who.get_parent(), Sfx.pick(JET), who.global_position, JET_DB, randf_range(0.97, 1.04), 900.0)


## The jet has landed on flames: they hiss.
static func doused(parent: Node, where: Vector2) -> void:
	Sfx.at(parent, Sfx.pick(DOUSE), where, DOUSE_DB, randf_range(0.95, 1.05), 900.0)
