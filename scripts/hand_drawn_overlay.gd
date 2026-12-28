class_name HandDrawnOverlay
extends AnimatedSprite2D

## A HAND-DRAWN ANIMATION LAID OVER THE PROJECT'S ORIGINAL TEMPORARY SPRITE (owner 2026-12-03: "return all characters to their temporary asset... we will piecemeal this, and fit in animations one by one, for Joe starting off").
## The player's own AnimatedSprite2D (the template pack's 48 x 48 cells at scale 2) stays exactly as it was and keeps playing every animation; this child sprite draws a hand-drawn replacement for the animations it HAS
## (Joe's idle, his Pixel Lab WALK and RUN: assets/players/joe_v2/walk.json, and the rest of his moves: assets/players/joe_v2/clips.json) while the main sprite is playing that same name, and the main sprite goes invisible
## (self_modulate alpha 0, so the player script's own modulate / visible / flip logic is untouched) for those moments.
## It mirrors the main sprite every frame: flip, tint (the red hit flash), scale (the depth scaling at back spots / the balcony plane is a multiple of the template's 2), position, visibility (it is a child of the
## player, so the player's own visibility, hiding and tint apply) and MATERIAL (the stair pan's and the balcony pan's SLICE: they cut the player's own sprite, which this one hides while it draws Joe, so without the
## material the body went down a stairwell whole and in front of the art instead of being cut behind the floor's lip - round 53l). Adding the next hand-drawn animation = adding it to the SpriteFrames (`joe_frames`); nothing else changes.
## A POSE (`set_pose`) is how the player script asks for a drawing the template has NO animation of (moving up, the crouch-down, a crouched search, the dying walk, the pack's kneel): it names a clip of clips.json and it wins
## over whatever the template plays for as long as it is asked for (it lapses by itself a moment after the last ask, so a state that ends cannot leave Joe stuck in it).
## WHOSE DRAWINGS (round 61): each of the four has a folder of the same strips under the same file names (`folder_of`): Joe's are Pixel Lab's (tools/pixellab/), the other three are drawn on his own frames by tools/art/cast.py,
## so one walk.json and one clips.json, his, say how long every strip is, how fast it plays and what drives it. Vivianne's are her own from Pixel Lab since round 69e (tools/pixellab/cast_assemble.py): the same clips, and
## a walk.json of her own beside them (`_gaits_of`), because her walk is six frames. "Joe" in the notes below means whoever is being drawn.
## HOW A CLIP IS DRIVEN (clips.json `drive`): "own" = its own clock (a gait is played at |velocity| / the ground speed its feet are right for); "main" = scrubbed by how far the TEMPLATE's animation of that name has got
## (the hurt and the death keep the old sprite's timing, which the script's timers agree with); "scrub" = an exact fraction the player script gives (the pack's kneel, which runs forward as the bag opens and backward as they stand).

const TEMPLATE_SCALE := 2.0                    # the main sprite's rest scale (scenes/player.tscn)
const EnemyFeet := preload("res://scripts/enemy_feet.gd")
const DIR := "res://assets/players/joe_v2/"      # his own strips, and the two tables of times all four read (walk.json, clips.json)
const CELL := 108
const GAIT_MIN := 0.3                          # the playback limits every gait has (scripts/player.gd _sync_gait_cadence)
const GAIT_MAX := 1.8
const POSE_STEP_MAX := 0.05                    # a frame counts for at most this much of a pose's life: a pose asked for on every frame must not lapse because ONE frame was long (a hitch, a first draw of a new strip, a slow capture) - the wall clock did

var main: AnimatedSprite2D
var who: String = "joe"                        # whose strips these are (PlayerRig.KEYS): `set_gait` cuts the same person's again
var feet_y: float = 0.0                        # the overlay's local y at rest: the 108 px cell's bottom edge 1 px over the collision feet (what the procedural rig did)
var pose: StringName = &""                     # a clip the player script asked for (see `set_pose`); "" = play whatever the template plays
var _pose_left: float = 0.0                    # how long (seconds of ENGINE time, see POSE_STEP_MAX) the pose has left before it lapses
var _pose_scrub: float = -1.0                  # >= 0: show the pose at exactly this fraction of the clip (0..1)
var _last_want: StringName = &""
var _was_active: bool = false


## The folder of a character's strips (PlayerRig.KEYS: "joe" / "vivianne" / "alex" / "amina").
static func folder_of(key: String) -> String:
	return "res://assets/players/%s_v2/" % key


## A strip, or null when that character has no such file (asked for quietly: the template's own animation plays then).
static func _strip(key: String, file: String) -> Texture2D:
	var path := folder_of(key) + file
	return load(path) if file != "" and ResourceLoader.exists(path) else null


## The table of a character's walks and runs: their own walk.json when they have one, else Joe's.
static func _gaits_of(key: String) -> Variant:
	var own := folder_of(key) + "walk.json"
	return JSON.parse_string(FileAccess.get_file_as_string(own if FileAccess.file_exists(own) else DIR + "walk.json"))


## Joe's SpriteFrames (`frames_for` with his own strips).
static func joe_frames(walk: String = "", run: String = "", clips: bool = true) -> SpriteFrames:
	return frames_for("joe", walk, run, clips)


## A character's hand-drawn SpriteFrames: the idle (8 frames, 3 fps, the blink frame short) and, when `walk` names one of the Pixel Lab walks in assets/players/joe_v2/walk.json ("se2" = the stored-character 3/4 walk, "se" / "e"
## = the quick-look 3/4 and side-profile walks), a "walk", and, when `run` names one of its runs ("se"), a "run". "" = none drawn: the template's own plain walk / run plays. Every strip is built by
## tools/pixellab/walk_assemble.py and carries its own frame count, pace and the ground speed its drawn feet are right for (`design_speed`), which `_process` plays it by.
static func frames_for(key: String, walk: String = "", run: String = "", clips: bool = true) -> SpriteFrames:
	var strip: Texture2D = _strip(key, "idle.png")
	if strip == null:
		return null
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("idle")
	sf.set_animation_loop("idle", true)
	sf.set_animation_speed("idle", 3.0)
	for i in range(8):
		var at := AtlasTexture.new()
		at.atlas = strip
		at.region = Rect2(i * CELL, 0, CELL, CELL)
		sf.add_frame("idle", at, 0.4 if i == 3 else 1.0)         # frame 3 is the blink
	if walk != "":
		_add_gait(sf, key, "walk", "walks", walk)
	if run != "":
		_add_gait(sf, key, "run", "runs", run)
	if clips:
		_add_clips(sf, key)
		_add_gait(sf, key, "walk_side", "walks", "e")                     # the side-profile walk, kept beside the clips as a POSE: the stair pan's climb turns into it on the landing (round 53o)
		if walk != "":
			_add_gait(sf, key, "walk_down_diag", "walks", walk)           # ...and the plain walk's own strip (the front three-quarter view) as a POSE too: the descent's landing turn ends in it, scrubbed, not on the walk's clock (round 53o)
	return sf


## Every clip of clips.json (tools/pixellab/anim_assemble.py) as an animation under its own key: a one-shot stops on its last frame, a loop loops. What the overlay needs to drive each is kept on the SpriteFrames as
## metas: `design_speed` (a gait clip, px/s; merged with the walk's and the run's), `drive` ("own" / "main" / "scrub" per clip). A clip whose strip is missing adds nothing: the template's own plays.
static func _add_clips(sf: SpriteFrames, who_: String = "joe") -> void:
	var meta = JSON.parse_string(FileAccess.get_file_as_string(DIR + "clips.json")) if FileAccess.file_exists(DIR + "clips.json") else null
	if not (meta is Dictionary) or not (meta.get("clips") is Dictionary):
		return
	var speeds: Dictionary = sf.get_meta("design_speed") if sf.has_meta("design_speed") else {}
	var drives: Dictionary = {}
	var loop_froms: Dictionary = {}
	for key in meta["clips"]:
		var entry: Dictionary = meta["clips"][key]
		var sheet: Texture2D = _strip(who_, String(entry.get("file", "")))
		if sheet == null or sf.has_animation(String(key)):
			continue
		sf.add_animation(String(key))
		var intro: int = int(entry.get("loop_from", 0))                 # a clip with an intro plays its first `loop_from` frames ONCE, then repeats the rest (`_process` restarts it there)
		sf.set_animation_loop(String(key), bool(entry.get("loop", true)) and intro <= 0)
		sf.set_animation_speed(String(key), float(entry.get("fps", 8.0)))
		for i in range(int(entry.get("frames", 1))):
			var at := AtlasTexture.new()
			at.atlas = sheet
			at.region = Rect2(i * CELL, 0, CELL, CELL)
			sf.add_frame(String(key), at)
		speeds[String(key)] = float(entry.get("design_speed", 0.0))
		drives[String(key)] = String(entry.get("drive", "own"))
		if intro > 0 and bool(entry.get("loop", true)):
			loop_froms[String(key)] = intro
	sf.set_meta("design_speed", speeds)
	sf.set_meta("drive", drives)
	sf.set_meta("loop_from", loop_froms)


## One strip of walk.json (`group` "walks" / "runs", `key` its name) as the animation `anim`, with the ground speed its drawn feet are right for (px/s) kept on the SpriteFrames (`design_speed`).
## A strip the art does not have adds nothing, so the template's own plays.
static func _add_gait(sf: SpriteFrames, who_: String, anim: String, group: String, key: String) -> void:
	var meta = _gaits_of(who_)
	if not (meta is Dictionary) or not (meta.get(group) is Dictionary) or not (meta[group].get(key) is Dictionary):
		return                                                                    # (named in walk.json first: a name it does not know is never loaded)
	var entry: Dictionary = meta[group][key]
	var sheet: Texture2D = _strip(who_, String(entry.get("file", "")))
	if sheet == null:
		return
	sf.add_animation(anim)
	sf.set_animation_loop(anim, true)
	sf.set_animation_speed(anim, float(entry.get("fps", meta.get("fps", 9.0))))
	for i in range(int(entry.get("frames", meta.get("frames", 9)))):
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i * CELL, 0, CELL, CELL)
		sf.add_frame(anim, at)
	var speeds: Dictionary = sf.get_meta("design_speed") if sf.has_meta("design_speed") else {}
	speeds[anim] = float(entry.get("design_speed", 0.0))
	sf.set_meta("design_speed", speeds)


## Ask the overlay to draw the clip `name` (a key of clips.json) in place of whatever the template plays, for `ttl` seconds from now - and again each time this is called, so a script that asks every frame holds it and one that
## stops lets it lapse. `name` "" clears it at once. `scrub` >= 0 shows the clip at exactly that fraction of its length (0..1), paused. A name the overlay has no clip of is ignored (the template's own plays).
func set_pose(name: StringName, ttl: float = 0.2, scrub: float = -1.0) -> void:
	pose = name
	_pose_scrub = scrub
	_pose_left = ttl


## How long a clip plays through once, in seconds (its frame count over its pace); 0.0 for a clip the overlay does not have.
func clip_seconds(name: StringName) -> float:
	if sprite_frames == null or not sprite_frames.has_animation(name):
		return 0.0
	return float(sprite_frames.get_frame_count(name)) / maxf(0.1, sprite_frames.get_animation_speed(name))


## Switch a live player's overlay to another walk and run ("" = the template's own). False when the player has no overlay (their drawings are switched off).
static func set_gait(player: Node, walk: String, run: String) -> bool:
	var o = player.get_node_or_null("HandDrawnOverlay") if player != null else null
	if o == null:
		return false
	o.sprite_frames = frames_for(o.who, walk, run, PlayerRig.joe_clips)
	return o.sprite_frames != null


## The same for the walk alone: the run stays whatever PlayerRig.joe_run says.
static func set_walk(player: Node, walk: String) -> bool:
	return set_gait(player, walk, PlayerRig.joe_run)


## Add the overlay to `player` beside `main` (once: a player who has one already is given `key`'s drawings). Returns it, or null if there is no art.
static func attach(player: Node, main_sprite: AnimatedSprite2D, frames: SpriteFrames, key: String = "joe") -> HandDrawnOverlay:
	if player == null or main_sprite == null or frames == null:
		return null
	var existing = player.get_node_or_null("HandDrawnOverlay")
	if existing != null:
		if existing.who != key:
			existing.who = key
			existing.sprite_frames = frames
		return existing
	var o := HandDrawnOverlay.new()
	o.name = "HandDrawnOverlay"
	o.main = main_sprite
	o.who = key
	o.sprite_frames = frames
	o.centered = true
	o.feet_y = EnemyFeet.collision_bottom(player) - EnemyFeet.PLAYER_DRAWN_ABOVE_COLLISION - float(CELL) * 0.5
	o.visible = false
	player.add_child(o)
	player.move_child(o, main_sprite.get_index() + 1)           # drawn straight over the main sprite, under whatever was added after it
	return o


## Take the overlay off `player` again (their drawings are switched off): the template sprite under it is what is seen. Nothing happens when there is none.
static func detach(player: Node) -> void:
	var o = player.get_node_or_null("HandDrawnOverlay") if player != null else null
	if o == null:
		return
	if o.main != null and is_instance_valid(o.main):
		o.main.self_modulate.a = 1.0
	o.free()                                                      # (at once: whoever kept hold of it must not find it still there for the rest of the frame)


## The ground speed an animation's drawn feet are right for (px/s), or 0.0 for one that plays at its own rate (written onto the SpriteFrames by `_add_gait`).
func _design_speed(anim: StringName) -> float:
	if sprite_frames == null or not sprite_frames.has_meta("design_speed"):          # (has_meta first: get_meta with a null default prints an error for every missing key)
		return 0.0
	var ds = sprite_frames.get_meta("design_speed")
	return float(ds.get(String(anim), 0.0)) if ds is Dictionary else 0.0


## How fast the player is moving along the ground (px/s): the body this overlay is a child of.
func _ground_speed() -> float:
	var v = get_parent().get("velocity") if get_parent() != null else null
	return absf(v.x) if v is Vector2 else 0.0


## True while a script owns the body (a door approach, the walk out of a flat, the stair pan): it plays the walk and tweens the position, so `velocity` is zero and the feet cannot be matched to it.
func _scripted_move() -> bool:
	var p = get_parent()
	return p != null and (p.get("is_cutscene") == true or p.get("escaping") == true)


## How a clip is driven: "own" (its own clock), "main" (scrubbed by the template's animation of that name) or "scrub" (an exact fraction the script gives).
func _drive_of(anim: StringName) -> String:
	if sprite_frames == null or not sprite_frames.has_meta("drive"):
		return "own"
	var d = sprite_frames.get_meta("drive")
	return String(d.get(String(anim), "own")) if d is Dictionary else "own"


## One frame of one of a character's clips as a texture (the LAST by default; clips.json says where), or null when the clip or its strip is missing. A fallen character's body is their death clip's last frame (`PlayerCorpse`).
static func clip_frame(clip: String, frame: int = -1, key: String = "joe") -> AtlasTexture:
	var meta = JSON.parse_string(FileAccess.get_file_as_string(DIR + "clips.json")) if FileAccess.file_exists(DIR + "clips.json") else null
	if not (meta is Dictionary) or not (meta.get("clips") is Dictionary) or not meta["clips"].has(clip):
		return null
	var entry: Dictionary = meta["clips"][clip]
	var sheet: Texture2D = _strip(key, String(entry.get("file", "")))
	var n: int = int(entry.get("frames", 1))
	if sheet == null or n < 1:
		return null
	var at := AtlasTexture.new()
	at.atlas = sheet
	at.region = Rect2((n - 1 if frame < 0 else clampi(frame, 0, n - 1)) * CELL, 0, CELL, CELL)
	return at


## The frame a clip with an INTRO repeats from once it has played through (clips.json `loop_from`), or 0 for every other clip.
func _loop_from(anim: StringName) -> int:
	if sprite_frames == null or not sprite_frames.has_meta("loop_from"):
		return 0
	var lf = sprite_frames.get_meta("loop_from")
	return int(lf.get(String(anim), 0)) if lf is Dictionary else 0


## Take on the main sprite's material - whatever it is (null = none). A slice (StairPan.SHRED_SHADER, the balcony's) works in WORLD space (MODEL_MATRIX * VERTEX), so it cuts this sprite's own geometry at the same
## world line it cuts the template's. Called every frame by `_process` and, the moment a system sets or clears the main sprite's material, by PlayerRig.sync_material (so the cut is on the very frame it is armed).
func mirror_material() -> void:
	if main != null and is_instance_valid(main) and material != main.material:
		material = main.material


## Show `anim` at fraction `u` (0..1) of its length, paused.
func _show_at(anim: StringName, u: float) -> void:
	if animation != anim:
		animation = anim
	pause()
	var n: int = sprite_frames.get_frame_count(anim)
	frame = clampi(int(floor(clampf(u, 0.0, 1.0) * float(n))), 0, maxi(0, n - 1))


func _process(delta: float) -> void:
	if main == null or not is_instance_valid(main) or main.sprite_frames == null:
		return
	mirror_material()                                                                  # (before anything can return: a cut armed while the overlay is hidden still holds when it shows)
	if pose != &"":
		_pose_left -= minf(delta, POSE_STEP_MAX)
		if _pose_left <= 0.0:
			pose = &""                                                              # nobody has asked for it lately: the state it belonged to is over
	var want: StringName = main.animation
	if pose != &"" and sprite_frames != null and sprite_frames.has_animation(pose):
		want = pose
	var active: bool = sprite_frames != null and sprite_frames.has_animation(want) and main.visible
	visible = active
	main.self_modulate.a = 0.0 if active else 1.0
	if not active:
		_was_active = false
		return
	var drive: String = _drive_of(want)
	var main_has: bool = main.sprite_frames.has_animation(want) and main.animation == want and main.sprite_frames.get_frame_count(want) > 1
	if want == pose and _pose_scrub >= 0.0:
		_show_at(want, _pose_scrub)
	elif drive == "main" and main_has:
		var u: float = (float(main.frame) + clampf(main.frame_progress, 0.0, 1.0)) / float(main.sprite_frames.get_frame_count(want) - 1)
		_show_at(want, u)
	else:
		var fresh: bool = want != _last_want or not _was_active              # a clip that comes back (or starts) plays from its first frame, a one-shot included
		if fresh:
			play(want)
			set_frame_and_progress(0, 0.0)
		elif not is_playing() and sprite_frames.get_animation_loop(want):
			play(want)
		elif not is_playing() and _loop_from(want) > 0:
			play(want)
			set_frame_and_progress(_loop_from(want), 0.0)                       # the intro is over: the rest of the clip repeats
		var d: float = _design_speed(want)
		# a walk / run plays at the rate its drawn feet match the ground; any other animation at its own; and a script-driven walk (no velocity to match) at the steady pace the strip was drawn at
		speed_scale = 1.0 if d <= 0.0 or _scripted_move() else clampf(_ground_speed() / d, GAIT_MIN, GAIT_MAX)
	_last_want = want
	_was_active = true
	flip_h = main.flip_h
	modulate = main.modulate
	var s: float = main.scale.y / TEMPLATE_SCALE                # 1 at rest; the depth scaling (back spots, the balcony plane) multiplies it
	scale = main.scale / TEMPLATE_SCALE
	position = Vector2(main.position.x + 1.0, main.position.y + feet_y * s)    # (the template sits at x -1; the hand-drawn hips are on the cell's centre column)
