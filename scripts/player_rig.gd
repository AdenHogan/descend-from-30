class_name PlayerRig
extends RefCounted

## The player's SPRITE, swapped for the new characters' art (owner 2026-11-14: "start on the core set"). assets/players/<joe|vivianne|alex|amina>_frames.tres, made
## by tools/art/player_rigs.py: every animation NAME the player script plays, posed on the people rig — a swing for each weapon with it in hand
## (`swing_bat` / `swing_sword` / `swing_knife`), the shove (`punch_jab` / `push`), hurt, death, a real crouch, the pistol aim and shot — each keeping the DURATION
## the old sprite had, so the script's timers and waits agree. If a character's art is missing the old template sprite is left alone.
## The cell's bottom edge sits 1 px over the collision feet (the way the old rig stood) and the body's hips are on the cell's centre column, so
## flip_h turns it about the body.

const EnemyFeet := preload("res://scripts/enemy_feet.gd")
const DIR := "res://assets/players/"
const KEYS := {"blond_man": "joe", "blond_woman": "vivianne", "bald_man": "alex", "dark_woman": "amina"}
## THE HAND-DRAWN JOE, UNDER TEST (owner 2026-12-03: "let's test it"): Joe's art is the new hand-drawn sprite in assets/players/joe_v2/ (tools/art/joe_sheet.py, docs/JOE_SPRITE.md): the 8-frame idle plays, and EVERY OTHER
## animation keeps its name, loop flag, speed and exact DURATION but shows the new standing frame (no walk / swing / hurt art has been drawn yet), so no timer or animation_finished wait changes. Set this to false to
## go back to the procedural Joe; the tests that assert on the procedural rig turn it off themselves.
static var hand_drawn_joe: bool = true
const HAND_DRAWN_DIR := "res://assets/players/joe_v2/"


static func key_for(character: String) -> String:
	return String(KEYS.get(character, ""))


## Swap `spr` (the player's AnimatedSprite2D) for `character`'s art. Returns true if it did.
static func apply(player: Node, spr: AnimatedSprite2D, character: String) -> bool:
	var key := key_for(character)
	if key == "" or spr == null or not ResourceLoader.exists(DIR + key + "_frames.tres") or not FileAccess.file_exists(DIR + "players.json"):
		return false
	var meta = JSON.parse_string(FileAccess.get_file_as_string(DIR + "players.json"))
	if not (meta is Dictionary) or not meta.has("cell"):
		return false
	var frames: SpriteFrames = load(DIR + key + "_frames.tres")
	if frames == null:
		return false
	if hand_drawn_joe and key == "joe":
		frames = _hand_drawn_joe_frames(frames)
	var cell := Vector2(float(meta["cell"][0]), float(meta["cell"][1]))
	spr.sprite_frames = frames
	spr.scale = Vector2.ONE
	spr.centered = true
	spr.offset = Vector2.ZERO
	spr.position = Vector2(0.0, EnemyFeet.collision_bottom(player) - EnemyFeet.PLAYER_DRAWN_ABOVE_COLLISION - cell.y * 0.5)
	spr.play("idle")
	return true


## Joe's SpriteFrames from the hand-drawn sheet, with the procedural Joe's animation NAMES, loop flags, speeds and total durations kept (every other animation repeats the standing frame once per old frame, so counts and durations match).
static func _hand_drawn_joe_frames(old: SpriteFrames) -> SpriteFrames:
	var idle_tex: Texture2D = load(HAND_DRAWN_DIR + "idle.png")
	var still_tex: Texture2D = load(HAND_DRAWN_DIR + "cell.png")
	if idle_tex == null or still_tex == null:
		return old                                              # (never a dead end: no new art, the old Joe)
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	for anim in old.get_animation_names():
		sf.add_animation(anim)
		sf.set_animation_loop(anim, old.get_animation_loop(anim))
		sf.set_animation_speed(anim, old.get_animation_speed(anim))
		if anim == "idle":
			sf.set_animation_speed(anim, 3.0)                   # 3 fps: a frame is 333 ms, the blink frame (x0.4) 133 ms; the cycle is ~2.4 s
			for i in range(8):
				var at := AtlasTexture.new()
				at.atlas = idle_tex
				at.region = Rect2(i * 108, 0, 108, 108)
				sf.add_frame(anim, at, 0.4 if i == 3 else 1.0)
		else:                                                   # the standing frame once per old frame: the same frame COUNT (scripts and tests read count / speed) and the same total duration
			for i in range(maxi(old.get_frame_count(anim), 1)):
				sf.add_frame(anim, still_tex, old.get_frame_duration(anim, i) if old.get_frame_count(anim) > 0 else 1.0)
	return sf


static var _gait_speed: Dictionary = {}
static var _gait_loaded := false


## The ground speed (px/s) an animation's drawn feet are right for (a walk / run / crouch-walk / gun walk...), or 0.0 for any other animation. Written by tools/art/player_rigs.py into
## assets/players/players.json, so the art and the game read ONE number: the player's walk is played at |velocity| / this, and its feet do not slide.
static func design_speed(anim: String) -> float:
	if not _gait_loaded:
		_gait_loaded = true
		var f := FileAccess.open("res://assets/players/players.json", FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary and parsed.get("design_speed") is Dictionary:
				_gait_speed = parsed["design_speed"]
	return float(_gait_speed.get(anim, 0.0))


## The lit torch held out, standing / walking / running: its own strip, else the pistol's pose the torch used before.
static func torch_anim(spr: AnimatedSprite2D, state: String) -> String:
	var n := "torch_" + state
	if spr != null and spr.sprite_frames != null and spr.sprite_frames.has_animation(n):
		return n
	return "gun_" + state


## The overhand throw (a can, a bottle, a Molotov): its own strip, else the old bat swing.
static func throw_anim(spr: AnimatedSprite2D) -> String:
	if spr != null and spr.sprite_frames != null and spr.sprite_frames.has_animation("throw"):
		return "throw"
	return "katana_attack_continuous"


## The pack's own kneel (scrubbed by how far into the kneel the player is) and its rummage, the reach into a shelf, the ear-cupping listen, and the climb / descent of a flight of stairs.
static func has(spr: AnimatedSprite2D, anim: String) -> bool:
	return spr != null and spr.sprite_frames != null and spr.sprite_frames.has_animation(anim)


static func stairs_anim(spr: AnimatedSprite2D, mode: String) -> String:
	var n := "stairs_" + mode
	return n if has(spr, n) else "walk"


## The weapon-held animation for a melee weapon type and a state ("idle" / "walk" / "run"): its own (hold_<type>_<state>), else the old shared katana_* one.
static func hold_anim(spr: AnimatedSprite2D, weapon_type: String, state: String) -> String:
	var n := "hold_%s_%s" % [weapon_type, state]
	if spr != null and spr.sprite_frames != null and spr.sprite_frames.has_animation(n):
		return n
	return "katana_" + state


## The swing animation for a melee weapon type ("knife" / "sword" / "bat"): its own if the sprite has one, else the old single swing.
static func swing_anim(spr: AnimatedSprite2D, weapon_type: String) -> String:
	var n := "swing_" + weapon_type
	if spr != null and spr.sprite_frames != null and spr.sprite_frames.has_animation(n):
		return n
	return "katana_attack_continuous"


## The hiding pose for a hiding place: wardrobe "inside", bath / curtain "in", sofa / armchair "behind", the dark, or flat to a wall beside a doorway (a spot you STAND in). "" = no special pose.
static func hide_anim(spot: Object) -> String:
	if spot == null or not is_instance_valid(spot):
		return ""
	var how: String = str(spot.get("how")) if spot.get("how") != null else ""
	match how:
		"inside":
			return "hide_inside"
		"in":
			return "hide_in"
		"behind":
			return "hide_behind"
		"dark":
			return "hide_dark"
	if spot.get("stands") == true:
		return "hide_flat"
	return ""
