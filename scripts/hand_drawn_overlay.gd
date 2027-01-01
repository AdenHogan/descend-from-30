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
const HELD_SCALE := 1.75                       # held.png is drawn in the strips' own native px, and they are shown at this (joe_v2/clips.json `scale`)
const BLOW_EASE := 0.6                         # a blow's drawing hurries through its wind-up and lingers on the follow-through: the hit itself lands on the press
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
var _as_for: StringName = &""                  # `stand_for`: while the template plays this animation ...
var _as: StringName = &""                      # ... this drawing is shown
var _as_secs: float = 0.0                      # > 0: once through in this long, then its last frame
var _as_t: float = 0.0
var _as_heavy := Vector2.ZERO                  # a heavy swing: [seconds of lift, seconds of strike]; what is left of it they stand there with the thing down, gathering themselves
const HEAVY_LANDS := 0.4                       # how far through the drawing the strike begins (the third frame of five)
var worn: Dictionary = {"back": "", "hip": ""}   # what is put away, by place (`wear`)
var _worn_sprites: Dictionary = {}
var _worn_arm: Sprite2D = null
static var _wear_of: Dictionary = {}          # each character's wear.json, read once

var item: String = ""                          # what is in the hand (`carry`): an item id of assets/neighbours/held.png, "torch", or "" for nothing
var held: Sprite2D = null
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
	var table: Dictionary = meta["clips"].duplicate()
	table.merge(_arms_of(who_), true)
	var grips: Dictionary = {}
	var speeds: Dictionary = sf.get_meta("design_speed") if sf.has_meta("design_speed") else {}
	var drives: Dictionary = {}
	var loop_froms: Dictionary = {}
	for key in table:
		var entry: Dictionary = table[key]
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
		if entry.get("grips") is Array:
			grips[String(key)] = entry["grips"]
		if intro > 0 and bool(entry.get("loop", true)):
			loop_froms[String(key)] = intro
	sf.set_meta("design_speed", speeds)
	sf.set_meta("drive", drives)
	sf.set_meta("grips", grips)
	sf.set_meta("loop_from", loop_froms)


## Their own clips with something in the hand, and the other moves with an arm in them (arms.json beside their strips, tools/pixellab/cast_assemble.py): a table of their own, because no two people's takes loop alike. With each
## comes `grips`, a frame at a time: where the fist is (px of the cell) and which of held.png's turns the thing points. Nobody without the file is any different: the template's own plays.
static func _arms_of(key: String) -> Dictionary:
	var path := folder_of(key) + "arms.json"
	var t = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return t["clips"] if t is Dictionary and t.get("clips") is Dictionary else {}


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


## While the template plays `template`, show the clip `drawn` (PlayerRig.play_as). `seconds` > 0 starts it again from its first frame and plays it once in that long.
func stand_for(template: StringName, drawn: StringName, seconds: float = 0.0, heavy := Vector2.ZERO) -> void:
	_as_for = template
	_as = drawn
	_as_secs = seconds
	_as_heavy = heavy
	if seconds > 0.0:
		_as_t = 0.0


## What is in the hand from now on ("" = nothing). It is seen in the frames that have a fist for it.
func carry(what: String) -> void:
	if what == item:
		return
	item = what
	if held == null and what != "":
		held = Sprite2D.new()
		held.name = "Held"
		held.texture = load(NeighbourRig.DIR + "held.png")
		held.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		held.region_enabled = true
		held.scale = Vector2(HELD_SCALE, HELD_SCALE)
		add_child(held)
	_place_held()


const HELD_BY_TYPE := {"knife": "001", "sword": "003", "bat": "014", "gun": "004"}       # for a weapon nobody has drawn yet


static func weapon_kind(item_data: Dictionary) -> String:
	var item_name = item_data.get("name", "").to_lower()
	if item_name.contains("knife") or item_name.contains("scalpel"):
		return "knife"
	elif item_name.contains("sword") or item_name.contains("katana") or item_name.contains("machete"):
		return "sword"
	elif item_name.contains("bat") or item_name.contains("club") or item_name.contains("wrench") or item_name.contains("hammer"):
		return "bat"
	elif item_name.contains("gun") or item_name.contains("pistol") or item_name.contains("rifle") or item_name.contains("shotgun"):
		return "gun"
	return ""


static func drawn_id(id: String, kind: String) -> String:
	return id if NeighbourRig.meta()["held"]["items"].has(id) else String(HELD_BY_TYPE.get(kind, ""))


## What somebody carrying these (item ids, in the order they carry them) wears, by place: the one they have out (`first`) in its own place, and in any other the first weapon that belongs there. The living and the dead both.
static func worn_of(ids: Array, first: String = "") -> Dictionary:
	var held_meta: Dictionary = NeighbourRig.meta()["held"]
	var on := {"back": "", "hip": ""}
	for id in ([first] if ids.has(first) else []) + ids:
		var data: Dictionary = ItemData.get_item(id)
		if not data.get("is_weapon", false):
			continue
		var drawn := drawn_id(id, weapon_kind(data))
		for place in on:
			if on[place] == "" and held_meta[place].has(drawn):
				on[place] = drawn
	return on


## Where worn things sit on one frame of a strip (`wear.json`): [x, y, turn on the back, x, y, turn on the hip, handle out of sight, over them], or null. `frame` -1 = the strip's last.
static func worn_row(key: String, file: String, frame_: int) -> Variant:
	if not _wear_of.has(key):
		var path := folder_of(key) + "wear.json"
		var t = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_wear_of[key] = t if t is Dictionary else {}
	var rows = _wear_of[key].get("strips", {}).get(file)
	return rows[frame_] if rows is Array and frame_ < rows.size() else null


## Where the handle of a worn thing is on that frame, in px of the cell. (Row 9, on a body flat on its face: a golf club is longer than the rest and its head hangs, so it has a seat of its own.)
static func worn_at(drawn: String, place: String, row: Array) -> Vector2:
	if place == "hip":
		return Vector2(row[3], row[4])
	return Vector2(row[8][0], row[8][1]) if drawn == "012" and row.size() > 8 else Vector2(row[0], row[1])


## The piece of stowed.png that shows a worn thing (drawn at HELD_SCALE about its handle): `row` from `worn_row`, null when the thing has no drawing.
static func worn_region(drawn: String, place: String, row: Array) -> Variant:
	var held_meta: Dictionary = NeighbourRig.meta()["held"]
	var n: int = held_meta["items"].find(drawn)
	var c := float(held_meta["cell"])
	if n < 0:
		return null
	return Rect2(float(row[2 if place == "back" else 5]) * c, float(n + (held_meta["items"].size() if place == "back" and row[6] == 1 else 0)) * c, c, c)


## What is put away from now on, on the back and on the hip (item ids of held.png, "" = nothing). It rides on the body frame by frame (`wear.json` beside their strips, tools/pixellab/cast_assemble.py);
## what is in the fist is not on the body as well. What is on the hip hangs BEHIND the near arm: `_worn_arm` is that arm where it passes, cut out of the same drawing.
func wear(on_back: String, on_hip: String) -> void:
	worn = {"back": on_back, "hip": on_hip}
	for place in worn:
		if _worn_sprites.has(place) or worn[place] == "":
			continue
		var s := Sprite2D.new()
		s.name = "Worn" + String(place).capitalize()
		s.texture = load(NeighbourRig.DIR + "stowed.png")
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.region_enabled = true
		s.scale = Vector2(HELD_SCALE, HELD_SCALE)
		add_child(s)
		if place == "hip":
			_worn_arm = Sprite2D.new()
			_worn_arm.name = "WornArm"
			_worn_arm.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_worn_arm.region_enabled = true
			add_child(_worn_arm)
		if held != null:
			move_child(held, -1)                                               # (what is in the fist is nearest)
		_worn_sprites[place] = s
	_place_worn()


func _place_worn() -> void:
	if _worn_sprites.is_empty():
		return
	var row = null
	var file := ""
	var i := 0
	if visible and sprite_frames != null and sprite_frames.has_animation(animation):
		var tex := sprite_frames.get_frame_texture(animation, frame) as AtlasTexture
		if tex != null and tex.atlas != null:
			file = tex.atlas.resource_path.get_file()
			i = int(tex.region.position.x) / CELL
			row = worn_row(who, file, i)
	var side := -1.0 if flip_h else 1.0
	for place in _worn_sprites:
		var s: Sprite2D = _worn_sprites[place]
		var region = worn_region(worn[place], place, row) if row != null else null
		s.visible = region != null and not (held != null and held.visible and item == worn[place])
		if not s.visible:
			continue
		s.show_behind_parent = place == "back" and row[7] == 0             # seen from the front, their back is behind them
		s.use_parent_material = true
		var at := worn_at(worn[place], place, row) - Vector2(CELL, CELL) * 0.5
		s.position = Vector2(at.x * side, at.y)
		s.flip_h = flip_h
		s.region_rect = region
	if _worn_arm != null:
		var hip: Sprite2D = _worn_sprites["hip"]
		_worn_arm.visible = hip.visible
		if hip.visible:
			var w := float(_wear_of[who]["window"])
			if _worn_arm.get_meta("who", "") != who:
				_worn_arm.texture = load(folder_of(who) + "wear_arm.png")
				_worn_arm.set_meta("who", who)
			_worn_arm.region_rect = Rect2(float(i) * w, float(_wear_of[who]["arm"][file]) * w, w, w)
			_worn_arm.position = hip.position
			_worn_arm.flip_h = flip_h
			_worn_arm.use_parent_material = true


## The fist in the frame that is showing, as [x, y, turn], or null.
func _grip() -> Variant:
	if not visible or sprite_frames == null or not sprite_frames.has_meta("grips"):
		return null
	var list = sprite_frames.get_meta("grips").get(String(animation))
	return list[frame] if list is Array and frame < list.size() else null


const LEVELLED := "003"                         # the sword: in the stance with both arms out it points ahead (15 degrees up) where a bat is carried at 30


## Which of held.png's turns this frame shows.
func turn_of(g: Array) -> int:
	return int(g[2]) + (1 if item == LEVELLED and String(animation).begins_with("hold2_") else 0)


func _place_held() -> void:
	if held == null:
		return
	var g = _grip()
	var row: int = NeighbourRig.meta()["held"]["items"].find(item)
	held.visible = g != null and row >= 0
	if not held.visible:
		return
	held.use_parent_material = true                                                   # (whatever cuts the body cuts what it holds)
	var side := -1.0 if flip_h else 1.0
	var c := float(NeighbourRig.meta()["held"]["cell"])
	held.position = Vector2((float(g[0]) - float(CELL) * 0.5) * side, float(g[1]) - float(CELL) * 0.5)
	held.flip_h = flip_h
	held.region_rect = Rect2(float(turn_of(g)) * c, float(row) * c, c, c)


## Where the end of what is held is, `reach` px along it from the fist, from the player's own origin; null when nothing is seen in the hand. (The torch's lens.)
func held_point(reach: float) -> Variant:
	if held == null or not held.visible:
		return null
	var a: float = float(_grip()[2]) * TAU / float(NeighbourRig.meta()["held"]["turns"])
	return position + (held.position + Vector2(cos(a) * (-1.0 if flip_h else 1.0), sin(a)) * reach * HELD_SCALE) * scale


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
	_as_t += delta
	var acting := false
	if pose != &"" and sprite_frames != null and sprite_frames.has_animation(pose):
		want = pose
	elif _as != &"" and want == _as_for and sprite_frames != null and sprite_frames.has_animation(_as):
		want = _as
		acting = _as_secs > 0.0
	var active: bool = sprite_frames != null and sprite_frames.has_animation(want) and main.visible
	visible = active
	main.self_modulate.a = 0.0 if active else 1.0
	if not active:
		_was_active = false
		return
	var drive: String = _drive_of(want)
	var main_has: bool = main.sprite_frames.has_animation(want) and main.animation == want and main.sprite_frames.get_frame_count(want) > 1
	if acting:
		if _as_heavy.y > 0.0:
			_show_at(want, HEAVY_LANDS * _as_t / _as_heavy.x if _as_t < _as_heavy.x else minf(1.0, HEAVY_LANDS + (1.0 - HEAVY_LANDS) * (_as_t - _as_heavy.x) / _as_heavy.y))
		else:
			_show_at(want, pow(clampf(_as_t / _as_secs, 0.0, 1.0), BLOW_EASE))
	elif want == pose and _pose_scrub >= 0.0:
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
	_place_held()
	_place_worn()
