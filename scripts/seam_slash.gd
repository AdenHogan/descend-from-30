class_name SeamSlash
extends Node2D

# THE SEAM'S SLASH (round 50u; owner 2026-12-05, of the Seam: "maybe explodes on death which gives the player an additional hazard to watch for"). A Seam that dies goes up in light where it hung and leaves the rift it carried
# TORN OPEN in the air: a standing slash of coloured light, ~6 s. It is a node of its own (the flyer's body is a corpse by then), spawned by `enemy_zombie_flyer.gd`'s `_die`:
#
#   form  - it tears open from the burst (`Form`, 4 frames, 0.4 s), growing to its full length and width;
#   stand - it stands, crackling, its colours going round (`Slash`, a 6-frame loop, STAND_TIME s);
#   fade  - it THINS and BREAKS UP (`Fade`, 6 frames, 1.2 s): that is the tell that it is nearly gone, and what hurts shrinks with what is drawn.
#
# WHAT IT DOES. It is light and it carries a real light (a PointLight2D the stealth code reads like any other: a dark corridor with a slash standing in it is a lit bay), and it BURNS whoever stands in it, on the
# fire's own terms - the SAME numbers (WorldState "FIRE DAMAGE", owner round 49d: "confined to a box directly within the fire... cut it by half and the speed of taking damage too... and running through takes none"):
# a tick lands every WorldState.FIRE_BURN_INTERVAL s of standing in it without a break (half a health stage, `Player.receive_burn`: a stage costs 4.4 s), so walking THROUGH it costs nothing, a sprint takes none, a roll
# lands nothing (`Player._begin_hit`), and a player who stays in it for its whole life pays one stage. The hurt is only INSIDE what is drawn: the player's body against the slash's real length and width this frame
# (plus half its glow). Crouching helps when it hangs high (the body is only as tall as the stance).
#
# The numbers the art and the hurt share (the slash's length and its width in each frame) are READ from `data/seam_slash.json`, written by `tools/art/creatures.py` with the strips: what the player sees and what hurts
# them are the same figures. `tests/seam_test.gd` pins it.

const META_PATH := "res://data/seam_slash.json"
const FRAMES_PATH := "res://assets/monsters/seam_slash_frames.tres"
const FLOOR_LIGHTING := preload("res://scripts/floor_lighting.gd")

const FORM_TIME := 0.4             # s it takes to tear open (the Form strip: 4 frames at 10 fps)
const STAND_TIME := 4.5            # s it stands at full width before it starts to thin
const FADE_TIME := 1.2             # s it takes to thin and break up (the Fade strip: 6 frames at 5 fps): form + stand + fade = 6.1 s
const CROUCH_BODY_H := 40.0        # px: how tall a crouched player is (the capsule does not change with the stance)
const ZONE_MIN_W := 2.4            # px: once the slash is thinner than this it hurts nothing (the last two Fade frames: the thin, broken one)
const LIGHT_ENERGY := 0.8
const LIGHT_REACH := 110.0         # px
const HUM_REACH := 420.0           # px: how far off its hum can be heard
const LIGHT_LAP := 2.4             # s for its light to go once round ice -> lilac -> mint
const HUES := [Color(0.62, 0.90, 1.0), Color(0.80, 0.62, 1.0), Color(0.55, 1.0, 0.82)]

static var _meta: Dictionary = {}

var phase: String = "wait"         # wait -> form -> stand -> fade -> gone
var _t := 0.0                      # seconds in the phase
var _clock := 0.0
var _delay := 0.0
var _burn := 0.0                   # seconds the player has stood in it without a break (WorldState.FIRE_BURN_INTERVAL of them is a burn)
var _spr: AnimatedSprite2D = null
var _light: PointLight2D = null
var _phase_hue := 0.0
var _hum: AudioStreamPlayer2D = null


static func meta() -> Dictionary:
	if _meta.is_empty() and FileAccess.file_exists(META_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
		if d is Dictionary:
			_meta = d
	return _meta


## The colour of its light a fraction `x` of the way round its three hues (smooth).
static func hue_at(x: float) -> Color:
	var f: float = fposmod(x, 1.0) * 3.0
	var i: int = int(f) % 3
	return (HUES[i] as Color).lerp(HUES[(i + 1) % 3], smoothstep(0.0, 1.0, f - float(int(f))))


## Start it: it waits `delay` s (the burst is white-ing out) and then tears open. Call after adding it to the tree.
func begin(delay: float = 0.0) -> void:
	_delay = maxf(0.0, delay)
	_phase_hue = randf()
	_build()
	_set_phase("wait" if _delay > 0.0 else "form")


func _build() -> void:
	z_index = 1
	_spr = AnimatedSprite2D.new()
	_spr.name = "Sprite"
	_spr.sprite_frames = load(FRAMES_PATH)
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED          # it is light: the night does not dim it
	_spr.material = m
	add_child(_spr)
	_light = PointLight2D.new()
	_light.name = "SlashLight"
	_light.texture = FLOOR_LIGHTING.light_texture()
	_light.texture_scale = LIGHT_REACH / 128.0
	_light.energy = 0.0
	_light.color = hue_at(_phase_hue)
	add_child(_light)
	_spr.visible = false


func _set_phase(p: String) -> void:
	phase = p
	_t = 0.0
	if _spr == null:
		return
	match p:
		"wait":
			_spr.visible = false
		"form":
			_spr.visible = true
			_spr.play("Form")
			_tear()
		"stand":
			_spr.play("Slash")
		"fade":
			_spr.play("Fade")
		"gone":
			queue_free()


## It tears open with a crack, and it hums for as long as it stands (scripts/enemy_voice.gd: the Seam's own recordings).
func _tear() -> void:
	EnemyVoice.at(get_parent(), "flyer", "slash", global_position, 0.0, 900.0)
	_hum = AudioStreamPlayer2D.new()
	_hum.name = "Hum"
	_hum.stream = Sfx.looped(Sfx.pick(EnemyVoice.streams("flyer", "slash_loop")))
	_hum.volume_db = -60.0
	_hum.max_distance = HUM_REACH
	if AudioServer.get_bus_index(Game.ENEMY_BUS) != -1:
		_hum.bus = Game.ENEMY_BUS
	add_child(_hum)
	_hum.play()


## The slash's length and width in px NOW, from the frame it is drawn at: {"len": px, "w": px}. 0 / 0 while nothing is drawn.
func shape_now() -> Dictionary:
	var m := meta()
	if m.is_empty() or phase == "wait" or phase == "gone" or _spr == null:
		return {"len": 0.0, "w": 0.0}
	var full_len: float = float(m.get("len_px", 0.0))
	match phase:
		"form":
			var f: Array = m["form"]
			var e: Dictionary = f[clampi(_spr.frame, 0, f.size() - 1)]
			return {"len": full_len * float(e["len_frac"]), "w": float(e["width_px"])}
		"stand":
			return {"len": full_len, "w": float(m["loop_width_px"])}
		"fade":
			var fw: Array = m["fade_width_px"]
			return {"len": full_len, "w": float(fw[clampi(_spr.frame, 0, fw.size() - 1)])}
	return {"len": 0.0, "w": 0.0}


## Does it hurt right now? It does while it is drawn wide enough to see (the thin, broken last frames of its fade hurt nothing).
func is_hot() -> bool:
	var s := shape_now()
	return float(s["w"]) >= ZONE_MIN_W and float(s["len"]) > 0.0


## Is a body, given as its centre column and its top and feet rows (world px), inside the slash as it is drawn this frame?
func overlaps(body_x: float, body_top: float, body_feet: float, half_w: float) -> bool:
	if not is_hot():
		return false
	var s := shape_now()
	var m := meta()
	var reach: float = float(s["w"]) * 0.5 + float(m.get("glow_px", 4.0)) * 0.5 + half_w          # (half the glow counts: the bright part and its near fringe)
	if absf(body_x - global_position.x) > reach:
		return false
	var half_len: float = float(s["len"]) * 0.5
	return body_feet >= global_position.y - half_len and body_top <= global_position.y + half_len


func _process(delta: float) -> void:
	_clock += delta
	var calm: bool = SettingsManager.reduce_flashing
	_t += delta
	match phase:
		"wait":
			if _t >= _delay:
				_set_phase("form")
		"form":
			if _t >= FORM_TIME:
				_set_phase("stand")
		"stand":
			if _t >= STAND_TIME:
				_set_phase("fade")
		"fade":
			if _t >= FADE_TIME:
				_set_phase("gone")
				return
	_spr.speed_scale = 0.5 if (calm and phase == "stand") else 1.0       # the standing crackle is the only part that goes round and round: half speed with "reduce flashing" (the lifetime does not change)
	# its light: it swells as the slash tears open, holds while it stands, and goes out with the fade
	var want := 0.0
	match phase:
		"form":
			want = LIGHT_ENERGY * clampf(_t / FORM_TIME, 0.0, 1.0)
		"stand":
			want = LIGHT_ENERGY
		"fade":
			want = LIGHT_ENERGY * clampf(1.0 - _t / FADE_TIME, 0.0, 1.0)
	_light.energy = want
	_light.visible = want > 0.01
	if _hum != null:
		_hum.volume_db = linear_to_db(maxf(want / LIGHT_ENERGY, 0.001))          # as loud as it is bright
	_light.color = hue_at(_phase_hue + _clock / (LIGHT_LAP * (2.5 if calm else 1.0)))
	_burn_tick(delta)


## The burn: the player's body against the slash, on the fire's terms (see the header).
func _burn_tick(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null or not is_instance_valid(p) or not p.has_method("receive_burn"):
		_burn = 0.0
		return
	var cs := p.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var half_w := 13.0
	var feet: float = p.global_position.y + 33.0
	if cs != null and cs.shape is CapsuleShape2D:
		half_w = (cs.shape as CapsuleShape2D).radius
		feet = p.global_position.y + cs.position.y + (cs.shape as CapsuleShape2D).height * 0.5
	var top: float = feet - (CROUCH_BODY_H if p.get("is_crouching") == true else 62.0)
	var running: bool = p.get("is_running") == true
	if running or not overlaps(p.global_position.x, top, feet, half_w):
		_burn = 0.0
		return
	_burn += delta
	if _burn >= WorldState.FIRE_BURN_INTERVAL:
		_burn = 0.0
		p.receive_burn()
