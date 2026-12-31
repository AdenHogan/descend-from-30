extends Node

# THE AVATAR'S FACE (round 75). Owner: "have them blink… breathe heavily when the player character is out of breath… wince when hurt… look scared or screaming when scavenging but an enemy is close…
# look determined when carrying a weapon or attacking". The portrait in the corner is the character's own in-game head (tools/art/avatars.py makes the sheets: a row a health stage, a column a face);
# ROUND 76, the owner: "I don't mind the face blinking and stuff, but when the body itself is sort of bouncing up and down too frequently, it's a little distracting. My inspiration here is the Doom guy…
# responding and reacting to events in the game". So the figure HOLDS STILL: the eyes blink and glance, and the face changes when something happens. Only a blow moves the head.
# this node looks at the player and the things round them every frame and shows the right cell. The arc of stamina round the head is hud_stamina.gd.
#
# LOGIC is static and pure (`mood`, `frame_of`), so tests/avatar_test.gd reads it without a scene; `watch()` is the only part that touches the game.

const CELL := Vector2i(28, 27)
## The columns of a sheet, in tools/art/avatars.py's own order (the test compares the two lists).
const FRAMES := ["calm", "calm_left", "calm_right", "blink", "tired_in", "tired_out", "wince", "scared", "scream", "grit", "grit_left", "grit_right", "grit_blink", "attack"]
const HIT_RED_TIME := 0.45
const ROW_SEVERE := 4                     # dying is this row, blinking red
const ROW_DEAD := 5
const SHEETS := {
	"blond_man": preload("res://assets/ui/avatar_blond_man.png"), "blond_woman": preload("res://assets/ui/avatar_blond_woman.png"),
	"dark_woman": preload("res://assets/ui/avatar_dark_woman.png"), "bald_man": preload("res://assets/ui/avatar_bald_man.png"),
}

const SCARED_AT := 190.0                  # world px: a thing this near while the weapon is away
const SCREAM_AT := 85.0                   # ...and this near
const LINGER := 0.7                       # seconds fear stays on the face after the thing is out of range
const WINCE := 0.45                       # seconds a blow stays on it
const LOOK_EVERY := 0.15                  # how often it looks round for things
const BLINK_TIME := 0.13
const PANT := 1.3                         # seconds one breath takes when they are out of it (the mouth and the eyes; the body is still)
const GLANCE := 0.8                       # seconds a look to one side lasts
const DYING_BLINK := 0.92                 # seconds one red blink takes: about once a second, well under the three a second that can harm
const DYING_RED := 0.62

var portrait: TextureRect = null
var character := ""
var stage := 0                            # 0..5: the player's HealthState
var shown_mood := "calm"
var shown_frame := "calm"
var _hit_red := 0.0                       # a blow just landed: one red flash of the picture, fading (the figure in the world is never tinted)
var _was_hit := false
var danger := 0.0                         # how red the picture is right now (the portrait's shader)

var _t := 0.0
var _blink_in := 3.0
var _glance_in := 5.0                     # until the next look to one side; below 0 they are looking
var _glance := 1
var _side := 0                            # which side the nearest thing is on
var _wince := 0.0
var _fear := 0.0                          # > 0 while fear lingers
var _fear_mood := "scared"
var _look := 0.0
var _near := INF
var _cells: Dictionary = {}


## The player's health changed (HUD.update_portrait). Getting worse hurts.
func set_health(cid: String, to: int) -> void:
	var same: bool = cid == character
	if same and to > stage:
		_wince = WINCE
	character = cid
	stage = clampi(to, 0, ROW_DEAD)
	refresh({})


## What the face shows, from what is true right now. The first that applies wins.
static func mood(s: Dictionary) -> String:
	if s.get("dead", false):
		return "dead"
	if s.get("hurt", false):
		return "wince"
	if s.get("attacking", false):
		return "attack"
	var near: float = s.get("near", INF)
	if s.get("weapon_away", true) and near <= SCARED_AT:
		return "scream" if near <= SCREAM_AT else "scared"
	if s.get("breathless", false):
		return "tired"
	return "calm" if s.get("weapon_away", true) else "grit"


## Which picture a mood is at time `t`; `blink` while the eyes are shut, `look` -1 / 1 while they are turned left / right.
static func frame_of(m: String, t: float, blink: bool, look: int = 0) -> String:
	match m:
		"dead": return "calm"
		"wince", "attack", "scared", "scream": return m
		"tired": return "tired_in" if fposmod(t, PANT) < PANT * 0.45 else "tired_out"
	if blink:
		return "blink" if m == "calm" else "grit_blink"
	return m if look == 0 else m + ("_left" if look < 0 else "_right")


## How red the picture is while they are dying: up fast, held a beat, away.
static func dying_red(t: float) -> float:
	var p: float = fposmod(t, DYING_BLINK) / DYING_BLINK
	return DYING_RED * clampf(minf((p - 0.5) / 0.08, (1.0 - p) / 0.08), 0.0, 1.0)


## The nearest thing that could frighten them, in world px. One that is dead, unseen, or still lying there like a body does not give itself away on their face.
func _nearest(pl: Node2D) -> float:
	var best := INF
	for z in get_tree().get_nodes_in_group("zombie"):
		if not (z is Node2D) or not z.is_visible_in_tree() or z.get("is_dead") == true or str(z.get("riser_phase")) == "lying":
			continue
		var d: Vector2 = (z.global_position - pl.global_position).abs()
		if d.y < 90.0:
			if d.x < best:
				best = d.x
				_side = 1 if z.global_position.x > pl.global_position.x else -1
	return best


func _state(delta: float) -> Dictionary:
	var pl = get_tree().get_first_node_in_group("player")
	if pl == null or not is_instance_valid(pl) or not (pl is Node2D) or not ("is_pushing" in pl and "is_hit" in pl):      # (a stand-in in the group, a test's or a cut-scene double, has no face to read)
		return {}
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_EVERY
		_near = _nearest(pl)
	var max_st: float = maxf(WorldState.get_max_stamina(), 1.0)
	return {
		"dead": pl.is_dead,
		"dying": pl.is_dying,
		"hurt": pl.is_hit or _wince > 0.0,
		"hit": pl.is_hit,
		"attacking": pl.is_attacking or pl.is_pushing,
		"near": _near,
		"weapon_away": WorldState.is_scavenge_mode,
		"breathless": pl.is_exhausted or StaminaRules.in_reserve(minf(WorldState.stamina, max_st), WorldState.get_reserve_line()),
	}


func _process(delta: float) -> void:
	var dt: float = delta / maxf(Engine.time_scale, 0.05)      # (real time, like the arc: the quick look at the bag does not slow their breath)
	_t += dt
	_wince = maxf(_wince - dt, 0.0)
	_hit_red = maxf(_hit_red - dt / HIT_RED_TIME, 0.0)
	_fear = maxf(_fear - dt, 0.0)
	_blink_in -= dt
	if _blink_in <= -BLINK_TIME:
		_blink_in = randf_range(2.2, 5.0)
	_glance_in -= dt
	if _glance_in <= -GLANCE:
		_glance_in = randf_range(4.0, 9.0)
		_glance = 1 if randf() < 0.5 else -1
	refresh(_state(dt))


func refresh(s: Dictionary) -> void:
	if portrait == null or not SHEETS.has(character):
		return
	var m: String = mood(s)
	if m in ["scared", "scream"]:
		_fear = LINGER
		_fear_mood = m
	elif _fear > 0.0 and m in ["calm", "tired"]:
		m = _fear_mood if _fear_mood == "scared" else "scared"      # it takes them a moment to believe it
	shown_mood = m
	var look: int = _glance if _glance_in <= 0.0 else 0
	if m == "grit" and s.get("near", INF) <= SCARED_AT:
		look = _side                          # with the weapon out they keep their eyes on it
	shown_frame = frame_of(m, _t, _blink_in <= 0.0, look)
	var row: int = ROW_DEAD if m == "dead" else mini(stage, ROW_SEVERE)
	portrait.texture = cell(character, row, shown_frame)
	var hit: bool = bool(s.get("hit", false))
	if hit and not _was_hit:
		_hit_red = 1.0
	_was_hit = hit
	if m == "dead":
		_hit_red = 0.0
	danger = maxf(DYING_RED * minf(_hit_red * 1.6, 1.0), dying_red(_t) if s.get("dying", false) or (m != "dead" and stage == 5) else 0.0)
	if portrait.material is ShaderMaterial:
		portrait.material.set_shader_parameter("danger", danger)


func cell(cid: String, row: int, frame: String) -> AtlasTexture:
	var key := "%s/%d/%s" % [cid, row, frame]
	if not _cells.has(key):
		var a := AtlasTexture.new()
		a.atlas = SHEETS[cid]
		a.region = Rect2(Vector2(FRAMES.find(frame) * CELL.x, row * CELL.y), CELL)
		_cells[key] = a
	return _cells[key]
