class_name NeighbourRig
extends AnimatedSprite2D
## A NEIGHBOUR'S BODY (round 60): everybody alive in the building who is not the player - the survivors of the corridors and the flats (survivor.gd), the people behind locked doors
## (resident_npc.gd), the quests' people. Drawn by tools/art/neighbours.py on Joe's own frames, so they are his size, on his pixel grid, and move the way he does. This node plays them:
## which pose, how fast the legs go for the speed over the ground, which way they face, and what is in the hand - a drawing of its own that follows the fist frame by frame.
##
## The body that owns it stands on its ORIGIN: the cell's bottom row is the floor. Nothing here decides anything about behaviour; the two scripts say what they are doing and this shows it.

const DIR := "res://assets/neighbours/"
const SHADOW := 32                           # the contact shadow's width (GroundShadow.attach_at_origin)
const TALL := 88.0                           # over the tallest of them, for whatever cannot read the art
const ACTS := ["Swing", "Shoot", "Knock", "Give"]                    # these play through before anything else takes over (being hurt and dying do not wait)
const LOW := ["Crouch", "Cower"]                                     # reached by going down, left by getting up: Down, forwards or backwards
const FLOORED := ["Sit", "Kneel", "Slump", "Death"]                  # … and these are nobody's way up or down
const LANDS := {"Swing": 3, "Shoot": 1}                              # the frame a blow / a shot lands on
const TOO_BIG := ["003", "012", "013", "014", "017"]                 # too long for a pocket: in the hand whenever a hand is free, whatever they are doing
const WALK_FROM := 72.0                      # px/s: below this a careful step, above it his own walk …
const RUN_FROM := 112.0                      # … and above this a run
const STILL := 7.0                           # slower than this is standing

static var _meta: Dictionary = {}

static var _made: Dictionary = {}            # look -> SpriteFrames, shared by everybody with that look

var look: int = 1
var item: String = ""                        # what they carry (an item id), "" = nothing
var held: Sprite2D = null
var _out := false                            # a pocket's thing is out in the hand
var _wanted := "Idle"
var _person: Dictionary = {}


static func meta() -> Dictionary:
	if _meta.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + "neighbours.json"))
		if d is Dictionary:
			_meta = d
	return _meta


## Is there a person with this look? (An old save's looks 1-6 are all still people.)
static func known(who: int) -> bool:
	return meta().get("people", {}).has(str(who))


## The looks anybody may be given; the rest belong to the quests.
static func pool() -> Array:
	var out: Array = []
	for k in meta().get("people", {}):
		if bool(meta()["people"][k]["pool"]):
			out.append(int(k))
	out.sort()
	return out if not out.is_empty() else [1]


static func frames_of(who: int) -> SpriteFrames:
	if _made.has(who):
		return _made[who]
	var m := meta()
	var tex: Texture2D = load("%s%d.png" % [DIR, who])
	var w := float(m["cell"][0])
	var h := float(m["cell"][1])
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for anim in m["anims"]:
		var a: Dictionary = m["anims"][anim]
		sf.add_animation(anim)
		sf.set_animation_speed(anim, 10.0)                  # a frame of duration 1.0 is 100 ms
		sf.set_animation_loop(anim, bool(a["loop"]))
		var ms: Array = a["ms"]
		for i in ms.size():
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(float(i) * w, float(a["row"]) * h, w, h)
			sf.add_frame(anim, at, float(ms[i]) / 100.0)
	_made[who] = sf
	return sf


## The body of somebody with this look, carrying `what` (an item id or "").
static func make(who: int, what: String = "") -> NeighbourRig:
	var rig := NeighbourRig.new()
	rig.name = "AnimatedSprite2D"
	rig.look = who if known(who) else 1
	rig._person = meta()["people"][str(rig.look)]
	rig.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var k := float(meta()["scale"])
	rig.scale = Vector2(k, k)
	rig.offset = Vector2(0.0, -float(meta()["cell"][1]) * 0.5)
	rig.sprite_frames = frames_of(rig.look)
	rig.animation_finished.connect(rig._on_finished)
	rig.frame_changed.connect(rig._place_held)
	rig.animation_changed.connect(rig._place_held)
	rig.carry(what)
	rig.play("Idle")
	return rig


# --- what is in the hand -------------------------------------------------------------------------

func carry(what: String) -> void:
	item = what
	if held != null:
		held.queue_free()
		held = null
	if what == "" or not meta()["held"]["items"].has(what):
		return
	held = Sprite2D.new()
	held.name = "Held"
	held.texture = load(DIR + "held.png")
	held.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	held.region_enabled = true
	add_child(held)
	_place_held()


## Out of the pocket (or back in it). A thing too long for a pocket is in the hand anyway.
func show_held(on: bool) -> void:
	if on != _out:
		_out = on
		_place_held()


func holding() -> bool:
	return held != null and held.visible


## A sword is held low and pointing ahead, like the player's (owner, round 90: "like a fencer"): on guard it is the arm-out stance a pistol is aimed in, and on the move the blade comes down to the same angle.
const LEVELLED := "003"
const LEVEL_TURN := 23                                                      # of the sheet's 24: 15 degrees up from straight ahead


func _turn_of(g: Array) -> int:
	return LEVEL_TURN if item == LEVELLED and String(animation) in ["Aim", "Guard", "Advance", "Charge"] else int(g[2])


func _place_held() -> void:
	if held == null:
		return
	var list: Array = _person["grips"].get(String(animation), [])
	var g = list[frame] if frame < list.size() else null
	held.visible = g != null and (_out or item in TOO_BIG)
	if not held.visible:
		return
	var side := -1.0 if flip_h else 1.0
	var cell: Array = meta()["cell"]
	var hc := float(meta()["held"]["cell"])
	held.position = Vector2((float(g[0]) + 0.5 - float(cell[0]) * 0.5) * side, float(g[1]) + 0.5 - float(cell[1]))
	held.flip_h = flip_h
	held.region_rect = Rect2(float(_turn_of(g)) * hc, float(meta()["held"]["items"].find(item)) * hc, hc, hc)


# --- which way, and what they are doing -----------------------------------------------------------

func face(dir: float) -> void:
	if dir == 0.0 or flip_h == (dir < 0.0):
		return
	flip_h = dir < 0.0
	_place_held()


## In the middle of a swing, a shot, a knock, handing something over?
func acting() -> bool:
	return String(animation) in ACTS and is_playing()


func pose(anim: String, restart: bool = false) -> void:
	if anim == "Guard" and item == LEVELLED:
		anim = "Aim"
	if not sprite_frames.has_animation(anim):
		return
	var at_once: bool = restart or anim in ["Hurt", "Death", "Slump"]
	if acting() and not at_once:
		return
	_wanted = anim
	var now := String(animation)
	if not at_once:
		if now == "Down" and is_playing():
			return                                                      # on the way down or up: _on_finished takes it from there
		if (anim in LOW) != (now in LOW) and not (anim in FLOORED) and not (now in FLOORED):
			speed_scale = 1.0
			if anim in LOW:
				play("Down")
			else:
				play_backwards("Down")
			return
	if restart or now != anim or (not is_playing() and sprite_frames.get_animation_loop(anim)):
		speed_scale = 1.0
		play(anim)
		if restart:
			set_frame_and_progress(0, 0.0)


func _on_finished() -> void:
	if String(animation) == "Down" and _wanted != "Down":
		speed_scale = 1.0
		play(_wanted)


## The arm comes back and the blow lands `lands_after` seconds from now (the shot goes off, for a gun).
func swing(lands_after: float, gun: bool = false) -> void:
	var anim := "Shoot" if gun else "Swing"
	pose(anim, true)
	speed_scale = lands_at(anim) / maxf(lands_after, 0.05)


## Seconds into the drawing that its blow lands.
static func lands_at(anim: String) -> float:
	var t := 0.0
	var ms: Array = meta()["anims"][anim]["ms"]
	for i in int(LANDS[anim]):
		t += float(ms[i]) / 1000.0
	return t


## Moving over the ground at `v` px/s (its sign is the way they go; facing the other way they step backwards). The legs keep time with the floor: a careful step, his own walk, a run.
## `ready_to_hit` keeps the thing in the hand raised; `hurt` is somebody dragging themselves.
func stride(v: float, ready_to_hit: bool = false, hurt: bool = false) -> void:
	if acting():
		return
	var s := absf(v)
	if s < STILL:
		pose("Guard" if ready_to_hit else "Idle")
		return
	var gait := gait_for(s, ready_to_hit, hurt)
	_wanted = gait
	if String(animation) != gait or not is_playing():
		play(gait)
	var pace := clampf(s / float(meta()["anims"][gait]["speed"]), 0.2, 2.0)
	speed_scale = -pace if (v < 0.0) != flip_h else pace


static func gait_for(s: float, ready_to_hit: bool = false, hurt: bool = false) -> String:
	if s >= RUN_FROM:
		return "Run"
	if s >= WALK_FROM:
		return "Charge" if ready_to_hit else "Walk"
	return "Advance" if ready_to_hit else ("Limp" if hurt else "Step")


## Gone: the way they fell (somebody sitting down already goes over where they sat). `found` = lying there when you come upon them.
func fall(sitting: bool = false, found: bool = false) -> void:
	var anim := "Slump" if sitting else "Death"
	if held != null:
		held.queue_free()                                               # (it is on the floor: the body's script drops it)
		held = null
	if not found:
		pose(anim)
		return
	speed_scale = 1.0
	animation = anim
	frame = sprite_frames.get_frame_count(anim) - 1
	pause()


## The top of the DRAWN head in the owner's space (px, negative = above the feet), whatever the arms are doing: what a speech bubble hangs from. A loop by its highest frame, so the
## bubble holds still through a step's bob.
## Where [Talk] / [Trade] hangs (world): just over the top of their head, whatever they are doing (round 87, owner: "it should be above the NPC not on them"). It hung at the belt, which on somebody
## crouching is their face. What they are saying keeps its place there and the prompt stands over that (HUD._separate_world_prompts).
func prompt_at() -> Vector2:
	return (get_parent() as Node2D).global_position + Vector2(0.0, head_top())


func head_top() -> float:
	var tops: Array = _person["tops"].get(String(animation), [])
	if tops.is_empty():
		return position.y - TALL
	var t := float(tops[clampi(frame, 0, tops.size() - 1)])
	if sprite_frames.get_animation_loop(animation):
		t = float(tops.min())
	return position.y + (t - float(meta()["cell"][1])) * scale.y
