class_name HandDrawnOverlay
extends AnimatedSprite2D

## A HAND-DRAWN ANIMATION LAID OVER THE PROJECT'S ORIGINAL TEMPORARY SPRITE (owner 2026-12-03: "return all characters to their temporary asset... we will piecemeal this, and fit in animations one by one, for Joe starting off").
## The player's own AnimatedSprite2D (the template pack's 48 x 48 cells at scale 2) stays exactly as it was and keeps playing every animation; this child sprite draws a hand-drawn replacement for the animations it HAS
## (today: Joe's idle) while the main sprite is playing that same name, and the main sprite goes invisible (self_modulate alpha 0, so the player script's own modulate / visible / flip logic is untouched) for those moments.
## It mirrors the main sprite every frame: flip, tint (the red hit flash), scale (the depth scaling at back spots / the balcony plane is a multiple of the template's 2), position and visibility (it is a child of the
## player, so the player's own visibility, hiding and tint apply). Adding the next hand-drawn animation = adding it to the SpriteFrames (`joe_frames`); nothing else changes.

const TEMPLATE_SCALE := 2.0                    # the main sprite's rest scale (scenes/player.tscn)
const EnemyFeet := preload("res://scripts/enemy_feet.gd")
const DIR := "res://assets/players/joe_v2/"
const CELL := 108
const GAIT_MIN := 0.3                          # the playback limits every gait has (scripts/player.gd _sync_gait_cadence)
const GAIT_MAX := 1.8

var main: AnimatedSprite2D
var feet_y: float = 0.0                        # the overlay's local y at rest: the 108 px cell's bottom edge 1 px over the collision feet (what the procedural rig did)


## Joe's hand-drawn SpriteFrames: the idle (8 frames, 3 fps, the blink frame short) and, when `walk` is "se" (the 3/4 view) or "e" (the side profile), a "walk": one of the two Pixel Lab walks
## (assets/players/joe_v2/walk_<walk>.png, built by tools/pixellab/walk_assemble.py; PlayerRig.joe_walk chooses). "" = no walk drawn: the template's own plain walk plays.
static func joe_frames(walk: String = "") -> SpriteFrames:
	var strip: Texture2D = load(DIR + "idle.png")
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
		_add_walk(sf, walk)
	return sf


## The nine frames of one Pixel Lab walk as the "walk" animation, with the ground speed its drawn feet are right for (px/s) kept on the SpriteFrames (`design_speed`), which `_process` plays it by.
## A walk the art does not have adds nothing, so the template's walk plays.
static func _add_walk(sf: SpriteFrames, walk: String) -> void:
	var meta = JSON.parse_string(FileAccess.get_file_as_string(DIR + "walk.json"))
	if not (meta is Dictionary) or not (meta.get("walks") is Dictionary) or not (meta["walks"].get(walk) is Dictionary):
		return                                                                    # (named in walk.json first: a name it does not know is never loaded)
	var sheet: Texture2D = load(DIR + String(meta["walks"][walk].get("file", "")))
	if sheet == null:
		return
	sf.add_animation("walk")
	sf.set_animation_loop("walk", true)
	sf.set_animation_speed("walk", float(meta.get("fps", 9.0)))
	for i in range(int(meta.get("frames", 9))):
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i * CELL, 0, CELL, CELL)
		sf.add_frame("walk", at)
	sf.set_meta("design_speed", {"walk": float(meta["walks"][walk].get("design_speed", 0.0))})


## Switch a live player's overlay to another walk ("" = the template's own). False when the player has no overlay (not Joe, or the hand-drawn Joe is off).
static func set_walk(player: Node, walk: String) -> bool:
	var o = player.get_node_or_null("HandDrawnOverlay") if player != null else null
	if o == null:
		return false
	o.sprite_frames = joe_frames(walk)
	return o.sprite_frames != null


## Add the overlay to `player` beside `main` (once). Returns it, or null if there is no art.
static func attach(player: Node, main_sprite: AnimatedSprite2D, frames: SpriteFrames) -> HandDrawnOverlay:
	if player == null or main_sprite == null or frames == null:
		return null
	var existing = player.get_node_or_null("HandDrawnOverlay")
	if existing != null:
		return existing
	var o := HandDrawnOverlay.new()
	o.name = "HandDrawnOverlay"
	o.main = main_sprite
	o.sprite_frames = frames
	o.centered = true
	o.feet_y = EnemyFeet.collision_bottom(player) - EnemyFeet.PLAYER_DRAWN_ABOVE_COLLISION - float(CELL) * 0.5
	o.visible = false
	player.add_child(o)
	player.move_child(o, main_sprite.get_index() + 1)           # drawn straight over the main sprite, under whatever was added after it
	return o


## The ground speed an animation's drawn feet are right for (px/s), or 0.0 for one that plays at its own rate (written onto the SpriteFrames by `_add_walk`).
func _design_speed(anim: StringName) -> float:
	if sprite_frames == null or not sprite_frames.has_meta("design_speed"):          # (has_meta first: get_meta with a null default prints an error for every missing key)
		return 0.0
	var ds = sprite_frames.get_meta("design_speed")
	return float(ds.get(String(anim), 0.0)) if ds is Dictionary else 0.0


## How fast the player is moving along the ground (px/s): the body this overlay is a child of.
func _ground_speed() -> float:
	var v = get_parent().get("velocity") if get_parent() != null else null
	return absf(v.x) if v is Vector2 else 0.0


func _process(_delta: float) -> void:
	if main == null or not is_instance_valid(main) or main.sprite_frames == null:
		return
	var want: StringName = main.animation
	var active: bool = sprite_frames != null and sprite_frames.has_animation(want) and main.visible
	visible = active
	main.self_modulate.a = 0.0 if active else 1.0
	if not active:
		return
	if animation != want or not is_playing():
		play(want)
	var d: float = _design_speed(want)
	speed_scale = clampf(_ground_speed() / d, GAIT_MIN, GAIT_MAX) if d > 0.0 else 1.0       # a walk plays at the rate its drawn feet match the ground; any other animation at its own
	flip_h = main.flip_h
	modulate = main.modulate
	var s: float = main.scale.y / TEMPLATE_SCALE                # 1 at rest; the depth scaling (back spots, the balcony plane) multiplies it
	scale = main.scale / TEMPLATE_SCALE
	position = Vector2(main.position.x + 1.0, main.position.y + feet_y * s)    # (the template sits at x -1; the hand-drawn hips are on the cell's centre column)
