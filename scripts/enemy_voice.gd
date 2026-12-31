class_name EnemyVoice
extends RefCounted

# WHAT EACH OF THE THINGS SOUNDS LIKE (round 60; docs/AUDIO.md "The recorded sounds"). Until then all of them, the plants too, moaned with the same four synthesised moans at a different pitch, and a blow of theirs
# that landed on you made no sound at all. `SOUNDS` is the one list: kind (a row of data/enemy_kinds.json) -> moment -> the recordings it may use. The files are cut by tools/cut_recordings.py and all levelled
# there: 0 dB means the same loudness for every kind, so the numbers in `KINDS` are the mix and nothing else.
#
#   ONE MOUTH     a creature speaks through the AudioStreamPlayer2D it has always had ("MoanPlayer", made by `open`). `say(e, moment)` uses it and RANK says who may cut whom off: a cry of pain cuts off a moan,
#                 a moan never cuts off anything.
#   AT THE SPOT   what is not said with a mouth (a skin bursting, a glob landing, a lash through the air, a blow landing on somebody) is a sound of its own where it happens (`at`, `blow`): it plays out after the
#                 body that made it is gone, and it does not take the creature's mouth away from it.
#   NOT A CHOIR   IDLE_AT_ONCE of them moan at the same time and no more (the next one waits a moment), and when a whole floor sees you together only the first says so (SPOT_GAP).
#   PLANTS HAVE NO THROAT   the Pod and the Bulb creak, swell and spit. They are quieter and nearer than anything with a throat.

const D := "res://assets/audio/creatures/"

const SOUNDS := {
	"standard": {
		"idle": [preload(D + "standard_idle_1.wav"), preload(D + "standard_idle_2.wav"), preload(D + "standard_idle_3.wav"), preload(D + "standard_idle_4.wav"), preload(D + "standard_idle_5.wav")],
		"spot": [preload(D + "standard_spot_1.wav"), preload(D + "standard_spot_2.wav")],
		"strike": [preload(D + "standard_strike_1.wav"), preload(D + "standard_strike_2.wav"), preload(D + "standard_strike_3.wav")],
		"hurt": [preload(D + "standard_hurt_1.wav"), preload(D + "standard_hurt_2.wav"), preload(D + "standard_hurt_3.wav"), preload(D + "standard_hurt_4.wav")],
		"death": [preload(D + "standard_death_1.wav"), preload(D + "standard_death_2.wav")],
	},
	"overgrown": {
		"idle": [preload(D + "overgrown_idle_1.wav"), preload(D + "overgrown_idle_2.wav"), preload(D + "overgrown_idle_3.wav")],
		"spot": [preload(D + "overgrown_spot_1.wav")],
		"wake": [preload(D + "overgrown_wake_1.wav")],
		"strike": [preload(D + "overgrown_strike_1.wav"), preload(D + "overgrown_strike_2.wav")],
		"hurt": [preload(D + "overgrown_hurt_1.wav"), preload(D + "overgrown_hurt_2.wav")],
		"death": [preload(D + "overgrown_death_1.wav")],
	},
	"rotten": {
		"idle": [preload(D + "rotten_idle_1.wav"), preload(D + "rotten_idle_2.wav"), preload(D + "rotten_idle_3.wav")],
		"sniff": [preload(D + "rotten_sniff_1.wav")],                 # it has the scent of your blood
		"spot": [preload(D + "rotten_spot_1.wav")],
		"strike": [preload(D + "rotten_strike_1.wav"), preload(D + "rotten_strike_2.wav")],
		"hurt": [preload(D + "rotten_hurt_1.wav"), preload(D + "rotten_hurt_2.wav")],
		"death": [preload(D + "rotten_death_1.wav")],
	},
	"crawler_rotten": {
		"idle": [preload(D + "crawler_rotten_idle_1.wav"), preload(D + "crawler_rotten_idle_2.wav")],
		"spot": [preload(D + "crawler_rotten_spot_1.wav")],
		"strike": [preload(D + "crawler_rotten_strike_1.wav"), preload(D + "crawler_rotten_strike_2.wav")],
		"hurt": [preload(D + "crawler_rotten_hurt_1.wav")],
		"death": [preload(D + "crawler_rotten_death_1.wav")],
		"swell": [preload(D + "crawler_rotten_swell_1.wav")],
		"burst": [preload(D + "crawler_rotten_burst_1.wav")],
	},
	"big": {
		"idle": [preload(D + "big_idle_1.wav"), preload(D + "big_idle_2.wav"), preload(D + "big_idle_3.wav"), preload(D + "big_idle_4.wav")],
		"spot": [preload(D + "big_spot_1.wav")],
		"strike": [preload(D + "big_strike_1.wav"), preload(D + "big_strike_2.wav")],
		"hurt": [preload(D + "big_hurt_1.wav"), preload(D + "big_hurt_2.wav")],
		"death": [preload(D + "big_death_1.wav")],
	},
	"crawler": {
		"idle": [preload(D + "crawler_idle_1.wav"), preload(D + "crawler_idle_2.wav"), preload(D + "crawler_idle_3.wav")],
		"spot": [preload(D + "crawler_spot_1.wav")],
		"drop": [preload(D + "crawler_spot_1.wav")],                     # it lets go of the wall
		"strike": [preload(D + "crawler_strike_1.wav"), preload(D + "crawler_strike_2.wav")],
		"hurt": [preload(D + "crawler_hurt_1.wav"), preload(D + "crawler_hurt_2.wav")],
		"death": [preload(D + "crawler_burst_1.wav"), preload(D + "crawler_burst_2.wav")],          # its skin gives way
	},
	"crawler_half": {
		"idle": [preload(D + "crawler_half_idle_1.wav"), preload(D + "crawler_half_idle_2.wav")],
		"born": [preload(D + "crawler_half_born_1.wav"), preload(D + "crawler_half_born_2.wav")],
		"strike": [preload(D + "crawler_half_strike_1.wav"), preload(D + "crawler_half_strike_2.wav")],
		"death": [preload(D + "crawler_half_death_1.wav"), preload(D + "crawler_half_death_2.wav")],
	},
	"flyer": {
		"idle": [preload(D + "flyer_idle_1.wav"), preload(D + "flyer_idle_2.wav"), preload(D + "flyer_idle_3.wav")],
		"spot": [preload(D + "flyer_spot_1.wav")],
		"strike": [preload(D + "flyer_spot_1.wav")],                     # (a bite where it hangs; its dive shrieks)
		"shriek": [preload(D + "flyer_shriek_1.wav"), preload(D + "flyer_shriek_2.wav")],
		"hurt": [preload(D + "flyer_hurt_1.wav"), preload(D + "flyer_hurt_2.wav")],
		"slash": [preload(D + "flyer_slash_1.wav")],
		"slash_loop": [preload(D + "flyer_slash_loop.wav")],
	},
	"longarm": {
		"idle": [preload(D + "longarm_idle_1.wav"), preload(D + "longarm_idle_2.wav"), preload(D + "longarm_idle_3.wav")],
		"spot": [preload(D + "longarm_spot_1.wav")],
		"strike": [preload(D + "longarm_strike_1.wav"), preload(D + "longarm_strike_2.wav")],
		"lash_red": [preload(D + "longarm_lash_1.wav")],
		"lash_white": [preload(D + "longarm_lash_2.wav")],
		"hurt": [preload(D + "longarm_hurt_1.wav"), preload(D + "longarm_hurt_2.wav")],
		"death": [preload(D + "longarm_death_1.wav")],
	},
	"spitter": {
		"idle": [preload(D + "spitter_idle_1.wav"), preload(D + "spitter_idle_2.wav")],
		"strike": [preload(D + "spitter_strike_1.wav"), preload(D + "spitter_strike_2.wav")],
		"spit": [preload(D + "spitter_spit_1.wav"), preload(D + "spitter_spit_2.wav")],
		"splat": [preload(D + "spitter_splat_1.wav"), preload(D + "spitter_splat_2.wav")],
		"hurt": [preload(D + "spitter_hurt_1.wav"), preload(D + "spitter_hurt_2.wav")],
		"death": [preload(D + "spitter_death_1.wav")],
	},
	"bulb": {
		"idle": [preload(D + "bulb_idle_1.wav"), preload(D + "bulb_idle_2.wav")],
		"strike": [preload(D + "bulb_swell_1.wav")],
		"burst": [preload(D + "bulb_burst_1.wav")],
		"splat": [preload(D + "bulb_splat_1.wav"), preload(D + "bulb_splat_2.wav"), preload(D + "bulb_splat_3.wav")],
		"hurt": [preload(D + "bulb_hurt_1.wav"), preload(D + "bulb_hurt_2.wav")],
		"death": [preload(D + "bulb_death_1.wav")],
	},
}

# A blow of theirs that LANDS on somebody: the same thud whoever struck it, a deeper one from two stages of health up.
const BLOWS := [preload(D + "blow_1.wav"), preload(D + "blow_2.wav"), preload(D + "blow_3.wav")]
const BLOW_HEAVY := [preload(D + "blow_heavy_1.wav")]

# The mix: `db` on the mouth, `reach` = how far it carries (px), `pitch` = the range each body's own voice is dealt from (the recordings already have their size in them: this only keeps two of a kind apart),
# `every` = seconds between its idle sounds, `first` = when the first one may come.
const KINDS := {
	"standard": {"db": 0.0, "reach": 650.0, "pitch": [0.86, 1.18], "every": [3.0, 14.0], "first": [0.5, 9.0]},
	"overgrown": {"db": 0.0, "reach": 600.0, "pitch": [0.90, 1.10], "every": [4.0, 14.0], "first": [2.0, 9.0]},
	"rotten": {"db": 1.0, "reach": 700.0, "pitch": [0.96, 1.06], "every": [3.0, 12.0], "first": [0.5, 8.0]},
	"crawler_rotten": {"db": 0.0, "reach": 600.0, "pitch": [0.96, 1.06], "every": [4.0, 13.0], "first": [0.5, 9.0]},
	"big": {"db": 1.0, "reach": 800.0, "pitch": [0.94, 1.06], "every": [5.0, 12.0], "first": [2.0, 7.0]},
	"crawler": {"db": -1.0, "reach": 600.0, "pitch": [0.92, 1.10], "every": [4.0, 14.0], "first": [0.5, 9.0]},
	"crawler_half": {"db": -3.0, "reach": 500.0, "pitch": [0.92, 1.12], "every": [2.5, 8.0], "first": [1.5, 5.0]},
	"flyer": {"db": 0.0, "reach": 650.0, "pitch": [0.94, 1.08], "every": [4.0, 12.0], "first": [0.5, 7.0]},
	"longarm": {"db": 0.0, "reach": 700.0, "pitch": [0.94, 1.06], "every": [4.0, 13.0], "first": [1.0, 8.0]},
	"spitter": {"db": -1.0, "reach": 420.0, "pitch": [0.92, 1.12], "every": [6.0, 18.0], "first": [2.0, 14.0]},
	"bulb": {"db": 0.0, "reach": 480.0, "pitch": [0.95, 1.05], "every": [6.0, 18.0], "first": [2.0, 14.0]},
}

# Who may cut off whom: a moment takes the mouth from one of the same rank or a lower one. (An idle sound never cuts off anything, not even another idle sound.)
const RANK := {"idle": 0, "spot": 1, "sniff": 1, "wake": 1, "strike": 2, "shriek": 3, "hurt": 3, "born": 3, "drop": 3, "death": 4}
const LOUDER := {"shriek": 3.0}          # dB on top, for one moment: the shriek is the warning to get out of the way
const VARY := 0.04                       # each time it speaks, its voice sits up to this much higher or lower

const IDLE_AT_ONCE := 3                  # this many moans at the same time in one place...
const IDLE_WAIT := [0.8, 2.5]            # ...and one that found them all taken tries again this many seconds later
const SPOT_GAP := 1200                   # ms: "it has seen you" once, however many saw you
const STRIKES_AT_ONCE := 2

const BLOW_DB := 0.0
const BLOW_REACH := 700.0


## Which row of `SOUNDS` / `KINDS` a creature speaks with ("standard" for a body that is in no table: a test's stand-in).
static func kind_of(e: Object) -> String:
	var k := EnemyTraits.kind_of(e)
	return k if SOUNDS.has(k) else "standard"


## The recordings a kind may use for a moment ([] = that kind makes no such sound).
static func streams(kind: String, moment: String) -> Array:
	return (SOUNDS.get(kind, {}) as Dictionary).get(moment, [])


## Give a creature its mouth and its own voice. Called once, from its `_ready`.
static func open(e: Node2D) -> AudioStreamPlayer2D:
	var kind := kind_of(e)
	var row: Dictionary = KINDS[kind]
	var p := AudioStreamPlayer2D.new()
	p.name = "MoanPlayer"
	p.volume_db = float(row["db"])
	p.max_distance = float(row["reach"])
	# The enemies' own bus, so the climb up a stairwell can fade the floor's voices out without quieting the music (Game._ensure_enemy_bus).
	if AudioServer.get_bus_index(Game.ENEMY_BUS) != -1:
		p.bus = Game.ENEMY_BUS
	e.add_child(p)
	e.set("voice_kind", kind)
	e.set("voice_pitch", randf_range(float(row["pitch"][0]), float(row["pitch"][1])))
	e.set("moan_timer", randf_range(float(row["first"][0]), float(row["first"][1])))
	return p


## Its idle sounds, on their timer (every frame it is up and about).
static func tick(e: Node2D, delta: float) -> void:
	var t: float = float(e.get("moan_timer")) - delta
	if t <= 0.0:
		var row: Dictionary = KINDS[_kind(e)]
		t = randf_range(float(row["every"][0]), float(row["every"][1]))
		if speaking(e, "idle") >= IDLE_AT_ONCE:
			t = randf_range(float(IDLE_WAIT[0]), float(IDLE_WAIT[1]))
		else:
			say(e, "idle")
	e.set("moan_timer", t)


## It makes the sound of `moment` with its mouth. False when it does not: its kind makes none, its mouth is busy with something that matters more, or enough of the others are saying the same.
static func say(e: Node2D, moment: String, pitch: float = 1.0) -> bool:
	var p = e.get("moan_player")
	if p == null or not is_instance_valid(p) or not p.is_inside_tree():
		return false
	var pool := streams(_kind(e), moment)
	if pool.is_empty():
		return false
	var rank := int(RANK.get(moment, 0))
	if p.playing and (moment == "idle" or rank < int(RANK.get(str(e.get("voice_moment")), 0))):
		return false
	if moment == "spot" and _just_spotted(e):
		return false
	if moment == "strike" and speaking(e, "strike") >= STRIKES_AT_ONCE:
		return false
	p.stream = Sfx.pick(pool)
	p.pitch_scale = maxf(0.05, float(e.get("voice_pitch")) * pitch * randf_range(1.0 - VARY, 1.0 + VARY))
	p.volume_db = float(KINDS[_kind(e)]["db"]) + float(LOUDER.get(moment, 0.0))
	p.play()
	e.set("voice_moment", moment)
	e.set("voice_ms", Time.get_ticks_msec())
	return true


## It gets up off the floor, or comes out of a stairwell: you hear it before you see it, whoever else has just spoken.
static func arrive(e: Node2D, pitch: float = 1.0) -> void:
	if not say(e, "spot", pitch):
		say(e, "idle", pitch)


## It falls silent (it has taken root).
static func hush(e: Node2D) -> void:
	var p = e.get("moan_player")
	if p != null and is_instance_valid(p) and p.playing:
		p.stop()


## A sound of its own at a spot in `parent`, on the enemies' bus: it plays out whatever becomes of the creature. Null when the kind makes no such sound.
static func at(parent: Node, kind: String, moment: String, where: Vector2, db: float = 0.0, reach: float = 700.0, pitch: float = 1.0) -> AudioStreamPlayer2D:
	return _one(parent, streams(kind, moment), where, db, reach, pitch)


## One of a list of recordings, at a spot. (Nothing in a backdrop floor makes a sound: it is scenery until the player stands in it.)
static func _one(parent: Node, pool: Array, where: Vector2, db: float, reach: float, pitch: float = 1.0) -> AudioStreamPlayer2D:
	if parent == null or not is_instance_valid(parent) or pool.is_empty() or parent.get("passive") == true:
		return null
	return Sfx.at(parent, Sfx.pick(pool), where, db, pitch * randf_range(1.0 - VARY, 1.0 + VARY), reach, Game.ENEMY_BUS)


## A blow of one of the things has LANDED on `who`, for `damage` stages of health.
static func blow(who: Node2D, damage: int = 1) -> AudioStreamPlayer2D:
	if who == null or not is_instance_valid(who):
		return null
	return _one(who.get_parent(), BLOW_HEAVY if damage >= 2 else BLOWS, who.global_position, BLOW_DB, BLOW_REACH)


## How many of the things in the same place are saying `moment` right now.
static func speaking(e: Node2D, moment: String) -> int:
	var n := 0
	if not e.is_inside_tree():
		return 0
	for z in e.get_tree().get_nodes_in_group("zombie"):
		if z == e or not is_instance_valid(z) or str(z.get("voice_moment")) != moment:
			continue
		var p = z.get("moan_player")
		if p != null and is_instance_valid(p) and p.playing:
			n += 1
	return n


static func _just_spotted(e: Node2D) -> bool:
	var now := Time.get_ticks_msec()
	for z in e.get_tree().get_nodes_in_group("zombie"):
		if z != e and is_instance_valid(z) and str(z.get("voice_moment")) == "spot" and now - int(z.get("voice_ms")) < SPOT_GAP:
			return true
	return false


static func _kind(e: Node2D) -> String:
	var k := str(e.get("voice_kind"))
	return k if KINDS.has(k) else "standard"
