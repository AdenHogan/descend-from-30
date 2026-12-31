class_name Foley
extends RefCounted

# THE SOUNDS OF THINGS HAPPENING (round 78; docs/AUDIO.md "What a fight sounds like"): the swing, what it lands on, the body going down, people's own grunts and cries, feet, hands, and the building round
# them. Every recording is cut by tools/cut_recordings.py (assets/audio/body, fight, foley). Nothing here is heard by the things: the noise model is WorldState.emit_noise and is not touched.
# (Names no class that preloads a creature's scene: creatures' scripts use this one.)

const SETS := {
	"f_death": [preload("res://assets/audio/body/f_death_1.wav")],
	"f_effort": [preload("res://assets/audio/body/f_effort_1.wav"), preload("res://assets/audio/body/f_effort_2.wav"), preload("res://assets/audio/body/f_effort_3.wav"), preload("res://assets/audio/body/f_effort_4.wav"), preload("res://assets/audio/body/f_effort_5.wav")],
	"f_heave": [preload("res://assets/audio/body/f_heave_1.wav"), preload("res://assets/audio/body/f_heave_2.wav"), preload("res://assets/audio/body/f_heave_3.wav")],
	"f_hurt": [preload("res://assets/audio/body/f_hurt_1.wav"), preload("res://assets/audio/body/f_hurt_2.wav"), preload("res://assets/audio/body/f_hurt_3.wav"), preload("res://assets/audio/body/f_hurt_4.wav")],
	"f_pant": [preload("res://assets/audio/body/f_pant_1.wav"), preload("res://assets/audio/body/f_pant_2.wav")],
	"f_weak": [preload("res://assets/audio/body/f_weak_1.wav"), preload("res://assets/audio/body/f_weak_2.wav")],
	"m_death": [preload("res://assets/audio/body/m_death_1.wav")],
	"m_effort": [preload("res://assets/audio/body/m_effort_1.wav"), preload("res://assets/audio/body/m_effort_2.wav"), preload("res://assets/audio/body/m_effort_3.wav"), preload("res://assets/audio/body/m_effort_4.wav"), preload("res://assets/audio/body/m_effort_5.wav")],
	"m_heave": [preload("res://assets/audio/body/m_heave_1.wav"), preload("res://assets/audio/body/m_heave_2.wav"), preload("res://assets/audio/body/m_heave_3.wav")],
	"m_hurt": [preload("res://assets/audio/body/m_hurt_1.wav"), preload("res://assets/audio/body/m_hurt_2.wav"), preload("res://assets/audio/body/m_hurt_3.wav"), preload("res://assets/audio/body/m_hurt_4.wav")],
	"m_pant": [preload("res://assets/audio/body/m_pant_1.wav"), preload("res://assets/audio/body/m_pant_2.wav")],
	"m_weak": [preload("res://assets/audio/body/m_weak_1.wav"), preload("res://assets/audio/body/m_weak_2.wav")],
	"blade": [preload("res://assets/audio/fight/blade_1.wav"), preload("res://assets/audio/fight/blade_2.wav"), preload("res://assets/audio/fight/blade_3.wav")],
	"blunt": [preload("res://assets/audio/fight/blunt_1.wav"), preload("res://assets/audio/fight/blunt_2.wav"), preload("res://assets/audio/fight/blunt_3.wav"), preload("res://assets/audio/fight/blunt_4.wav")],
	"boot": [preload("res://assets/audio/fight/boot_1.wav"), preload("res://assets/audio/fight/boot_2.wav")],
	"break": [preload("res://assets/audio/fight/break_1.wav")],
	"bullet": [preload("res://assets/audio/fight/bullet_1.wav"), preload("res://assets/audio/fight/bullet_2.wav")],
	"claw": [preload("res://assets/audio/fight/claw_1.wav"), preload("res://assets/audio/fight/claw_2.wav"), preload("res://assets/audio/fight/claw_3.wav")],
	"crack": [preload("res://assets/audio/fight/crack_1.wav"), preload("res://assets/audio/fight/crack_2.wav")],
	"fall": [preload("res://assets/audio/fight/fall_1.wav"), preload("res://assets/audio/fight/fall_2.wav"), preload("res://assets/audio/fight/fall_3.wav"), preload("res://assets/audio/fight/fall_4.wav")],
	"fall_big": [preload("res://assets/audio/fight/fall_big_1.wav"), preload("res://assets/audio/fight/fall_big_2.wav")],
	"plant": [preload("res://assets/audio/fight/plant_1.wav"), preload("res://assets/audio/fight/plant_2.wav"), preload("res://assets/audio/fight/plant_3.wav")],
	"stab": [preload("res://assets/audio/fight/stab_1.wav"), preload("res://assets/audio/fight/stab_2.wav"), preload("res://assets/audio/fight/stab_3.wav")],
	"swing_bat": [preload("res://assets/audio/fight/swing_bat_1.wav"), preload("res://assets/audio/fight/swing_bat_2.wav"), preload("res://assets/audio/fight/swing_bat_3.wav"), preload("res://assets/audio/fight/swing_bat_4.wav")],
	"swing_knife": [preload("res://assets/audio/fight/swing_knife_1.wav"), preload("res://assets/audio/fight/swing_knife_2.wav"), preload("res://assets/audio/fight/swing_knife_3.wav")],
	"swing_sword": [preload("res://assets/audio/fight/swing_sword_1.wav"), preload("res://assets/audio/fight/swing_sword_2.wav"), preload("res://assets/audio/fight/swing_sword_3.wav"), preload("res://assets/audio/fight/swing_sword_4.wav")],
	"wet": [preload("res://assets/audio/fight/wet_1.wav"), preload("res://assets/audio/fight/wet_2.wav"), preload("res://assets/audio/fight/wet_3.wav")],
	"bandage": [preload("res://assets/audio/foley/bandage_1.wav")],
	"casing": [preload("res://assets/audio/foley/casing_1.wav"), preload("res://assets/audio/foley/casing_2.wav")],
	"cloth": [preload("res://assets/audio/foley/cloth_1.wav"), preload("res://assets/audio/foley/cloth_2.wav"), preload("res://assets/audio/foley/cloth_3.wav")],
	"creak": [preload("res://assets/audio/foley/creak_1.wav"), preload("res://assets/audio/foley/creak_2.wav"), preload("res://assets/audio/foley/creak_3.wav")],
	"drag": [preload("res://assets/audio/foley/drag_1.wav"), preload("res://assets/audio/foley/drag_2.wav"), preload("res://assets/audio/foley/drag_3.wav"), preload("res://assets/audio/foley/drag_4.wav")],
	"dry": [preload("res://assets/audio/foley/dry_1.wav")],
	"far_door": [preload("res://assets/audio/foley/far_door_1.wav"), preload("res://assets/audio/foley/far_door_2.wav")],
	"far_shout": [preload("res://assets/audio/foley/far_shout_1.wav"), preload("res://assets/audio/foley/far_shout_2.wav")],
	"far_steps": [preload("res://assets/audio/foley/far_steps_1.wav")],
	"far_thud": [preload("res://assets/audio/foley/far_thud_1.wav"), preload("res://assets/audio/foley/far_thud_2.wav"), preload("res://assets/audio/foley/far_thud_3.wav")],
	"grab": [preload("res://assets/audio/foley/grab_1.wav"), preload("res://assets/audio/foley/grab_2.wav")],
	"heavy_step": [preload("res://assets/audio/foley/heavy_step_1.wav"), preload("res://assets/audio/foley/heavy_step_2.wav")],
	"ice": [preload("res://assets/audio/foley/ice_1.wav")],
	"kit": [preload("res://assets/audio/foley/kit_1.wav")],
	"pills": [preload("res://assets/audio/foley/pills_1.wav")],
	"ratchet": [preload("res://assets/audio/foley/ratchet_1.wav")],
	"reload": [preload("res://assets/audio/foley/reload_1.wav")],
	"slither": [preload("res://assets/audio/foley/slither_1.wav"), preload("res://assets/audio/foley/slither_2.wav"), preload("res://assets/audio/foley/slither_3.wav")],
	"step_hard": [preload("res://assets/audio/foley/step_hard_1.wav"), preload("res://assets/audio/foley/step_hard_2.wav"), preload("res://assets/audio/foley/step_hard_3.wav"), preload("res://assets/audio/foley/step_hard_4.wav"), preload("res://assets/audio/foley/step_hard_5.wav")],
	"step_soft": [preload("res://assets/audio/foley/step_soft_1.wav"), preload("res://assets/audio/foley/step_soft_2.wav"), preload("res://assets/audio/foley/step_soft_3.wav"), preload("res://assets/audio/foley/step_soft_4.wav"), preload("res://assets/audio/foley/step_soft_5.wav")],
	"step_stair": [preload("res://assets/audio/foley/step_stair_1.wav"), preload("res://assets/audio/foley/step_stair_2.wav"), preload("res://assets/audio/foley/step_stair_3.wav"), preload("res://assets/audio/foley/step_stair_4.wav")],
	"step_wood": [preload("res://assets/audio/foley/step_wood_1.wav"), preload("res://assets/audio/foley/step_wood_2.wav"), preload("res://assets/audio/foley/step_wood_3.wav"), preload("res://assets/audio/foley/step_wood_4.wav"), preload("res://assets/audio/foley/step_wood_5.wav"), preload("res://assets/audio/foley/step_wood_6.wav")],
	"zip": [preload("res://assets/audio/foley/zip_1.wav")],
}

## Whose throat: which set, and how high (four people out of one man's and one woman's recordings).
const THROAT := {"blond_man": ["m", 1.04], "bald_man": ["m", 0.92], "blond_woman": ["f", 1.03], "dark_woman": ["f", 0.94]}
## moment -> [how much it matters, dB, the least time between two of the same]. What matters more cuts off what matters less.
const MOMENTS := {
	"weak": [0, -15.0, 6.0], "pant": [1, -10.0, 0.0], "effort": [2, -13.0, 0.5], "heave": [2, -11.0, 0.3], "hurt": [3, -8.0, 0.3], "death": [4, -6.0, 0.0],
}
const EFFORT_CHANCE := 0.55          # not every swing: a grunt on each one is a tennis match
const PLANTS := ["spitter", "bulb", "overgrown"]
const WET := ["crawler", "crawler_half", "crawler_rotten", "rotten"]
const FALL_AFTER := 0.42             # seconds from the killing blow to the floor

static var _last: Dictionary = {}    # a sound set -> the recording it used last (never the same twice running)


static func one(set_name: String) -> AudioStream:
	var pool: Array = SETS.get(set_name, [])
	if pool.is_empty():
		return null
	var i := randi() % pool.size()
	if pool.size() > 1 and i == int(_last.get(set_name, -1)):
		i = (i + 1) % pool.size()
	_last[set_name] = i
	return pool[i]


## One of a set, at a spot.
static func at(parent: Node, set_name: String, where: Vector2, db: float = -10.0, pitch: float = 1.0, reach: float = 800.0) -> AudioStreamPlayer2D:
	return Sfx.at(parent, one(set_name), where, db, pitch * randf_range(0.95, 1.05), reach)


## The same, a moment later: nothing if the place has gone by then.
static func later(parent: Node, secs: float, set_name: String, where: Vector2, db: float = -10.0, pitch: float = 1.0) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var tw := parent.create_tween()
	tw.tween_interval(secs)
	tw.tween_callback(at.bind(parent, set_name, where, db, pitch))


# --- a blow ---------------------------------------------------------------------------------------------

## The weapon going through the air (every swing, hit or miss).
static func swing(who: Node2D, weapon: String, db: float = -10.0) -> void:
	var s := "swing_knife" if weapon in ["knife", "screwdriver"] else ("swing_sword" if weapon in ["sword", "golf_club"] else "swing_bat")
	at(who.get_parent(), s, who.global_position, db)


## What it is made of, for the sound it makes when hit.
static func matter(target: Node) -> String:
	var kind: String = EnemyVoice.kind_of(target) if target.is_in_group("zombie") else ""
	if kind in PLANTS:
		return "plant"
	return "wet" if kind in WET else "flesh"


## A weapon lands on `target` (after the damage: a killing blow also cracks).
static func hit(target: Node2D, weapon: String, db: float = -7.0) -> void:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var place := target.get_parent()
	var m := matter(target)
	var s := "blunt"
	if weapon == "bullet":
		s = "bullet"
	elif m != "flesh":
		s = m
	elif weapon in ["knife", "screwdriver"]:
		s = "stab"
	elif weapon == "sword":
		s = "blade"
	at(place, s, target.global_position, db, 0.85 if target.is_in_group("big_zombie") else 1.0)
	if target.get("is_dead") == true and m == "flesh":
		at(place, "crack", target.global_position, db - 3.0)


## A body goes down.
static func fall(body: Node2D) -> void:
	var kind: String = EnemyVoice.kind_of(body) if body.is_in_group("zombie") else ""
	if kind == "bulb":
		return                                   # (it is rooted: it has nowhere to fall)
	var where := body.global_position
	if kind == "big":
		later(body.get_parent(), FALL_AFTER + 0.25, "fall_big", where, -5.0)
	elif kind in WET:
		later(body.get_parent(), 0.15, "wet", where, -13.0, 0.8)
	else:
		later(body.get_parent(), FALL_AFTER, "fall", where, -9.0)


# --- people ---------------------------------------------------------------------------------------------

## The player's own voice. Returns the player that speaks, or null when something that matters more has the breath.
static func say(p: Node2D, moment: String) -> AudioStreamPlayer2D:
	if p == null or not p.is_inside_tree():
		return null
	var spec: Array = MOMENTS[moment]
	var v: AudioStreamPlayer2D = p.get_node_or_null("Throat")
	if v == null:
		v = AudioStreamPlayer2D.new()
		v.name = "Throat"
		v.max_distance = 1200.0
		p.add_child(v)
	var now := Time.get_ticks_msec() / 1000.0
	if v.playing and int(v.get_meta("rank", 0)) > int(spec[0]):
		return null
	if now - float(v.get_meta("at_" + moment, -99.0)) < float(spec[2]):
		return null
	var throat := throat_of(WorldState.current_character())
	v.stream = one("%s_%s" % [throat[0], moment])
	v.pitch_scale = float(throat[1]) * randf_range(0.97, 1.03)
	v.volume_db = float(spec[1])
	v.set_meta("rank", int(spec[0]))
	v.set_meta("moment", moment)
	v.set_meta("at_" + moment, now)
	v.play()
	return v


## The grunt that goes with a swing: now and then.
static func effort(p: Node2D) -> void:
	if randf() < EFFORT_CHANCE:
		say(p, "effort")


static func throat_of(character: String) -> Array:
	return THROAT.get(character, ["m", 1.0])


# --- hands ----------------------------------------------------------------------------------------------

## What using something sounds like, by what it is called.
static func use_set(item_name: String) -> String:
	var n := item_name.to_lower()
	if "bandage" in n:
		return "bandage"
	if "aid" in n:
		return "kit"
	if "ice" in n:
		return "ice"
	return "pills"


# --- feet -----------------------------------------------------------------------------------------------

## The set a step makes: soft when they are going quietly; boards in a flat; the hard floor of the corridors.
static func step_set(gait: String, in_flat: bool) -> String:
	if gait in ["crouch", "scavenge"]:
		return "step_soft"
	return "step_wood" if in_flat else "step_hard"
