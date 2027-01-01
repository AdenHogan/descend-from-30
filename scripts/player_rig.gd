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
## THE CHARACTERS' ART, SWITCHED OFF (owner 2026-12-03: "return all characters to their temporary asset, not the ones you made before. We will piecemeal this, and fit in animations one by one, for Joe starting off"):
## every character is back on the project's ORIGINAL temporary sprite (the 2D-Pixel-Art-Character-Template's 48 x 48 cells in scenes/player.tscn). The procedural rigs below (assets/players/*) stay on disk and
## `use_character_art = true` brings them back; the tests that assert on them turn it on themselves.
static var use_character_art: bool = false
## JOE'S HAND-DRAWN ANIMATIONS, laid over the template one at a time (scripts/hand_drawn_overlay.gd). Off = the plain template.
static var hand_drawn_joe: bool = true
## VIVIANNE, AMINA AND ALEX, drawn on Joe's own frames (round 61, tools/art/cast.py; owner 2026-12-25: "Maybe we can get you to try Amina Vivianne and Alex. See if you can make their assets" - a first pass, until Pixel Lab
## does the real one): the same strips as his, theirs. Off (THE WAY BACK is this one line) = the three are on the temporary sprite again.
static var hand_drawn_cast: bool = true
## WHICH OF JOE'S PIXEL LAB STRIPS the overlay plays in place of the template's plain walk and run (assets/players/joe_v2/walk.json, built by tools/pixellab/walk_assemble.py). Owner 2026-12-07: "a complete walking
## animation using SE rotation, and a run animation, again with SE ... Then we wire those into the game. If I can walk around and test this, it would be huge": ON by default, the 3/4 view the game plays
## standing (flipped for left). `joe_walk`: "se2" = the stored-character walk (default), "se" / "e" = the two quick-look walks (3/4 and side profile), "" = the template's own. `joe_run`: "se" = the run (default),
## "" = the template's own. THE WAY BACK is one line each (`joe_walk = ""`, `joe_run = ""`). A weapon, a gun or a torch in hand, crouch-walk and the stairs keep the template's poses.
## HandDrawnOverlay.set_gait / set_walk switch a live player. The three `joe_*` switches choose for all four: each plays their own strip of that name (the quick-look "se" walk is his alone; anyone else keeps the template's).
static var joe_walk: String = "se2"
static var joe_run: String = "se"
## JOE'S OTHER MOVES (assets/players/joe_v2/clips.json, built by tools/pixellab/anim_assemble.py from Pixel Lab's PixMiniMax clips of the stored character; owner 2026-12-07: moving up, searching, hurt, dying,
## death, dead on the floor, crouching down, crouch searching, the pack): ON by default. Off = the template's own for all of them (THE WAY BACK is this one line).
static var joe_clips: bool = true
static func key_for(character: String) -> String:
	return String(KEYS.get(character, ""))


## Whether this character ("joe" / "vivianne" / "alex" / "amina", see `key_for`) is drawn by the hand-drawn overlay: standing, moving and lying dead alike.
static func drawn(key: String) -> bool:
	if use_character_art or not (key in KEYS.values()):
		return false
	return hand_drawn_joe if key == "joe" else hand_drawn_cast


## Swap `spr` (the player's AnimatedSprite2D) for `character`'s art. Returns true if it did.
static func apply(player: Node, spr: AnimatedSprite2D, character: String) -> bool:
	var key := key_for(character)
	if drawn(key):
		HandDrawnOverlay.attach(player, spr, HandDrawnOverlay.frames_for(key, joe_walk, joe_run, joe_clips), key)      # their own idle, walk, run and clips (unless switched off) over the template
	else:
		HandDrawnOverlay.detach(player)
	if not use_character_art:
		return false                                                              # every character keeps the original temporary sprite under it
	if key == "" or spr == null or not ResourceLoader.exists(DIR + key + "_frames.tres") or not FileAccess.file_exists(DIR + "players.json"):
		return false
	var meta = JSON.parse_string(FileAccess.get_file_as_string(DIR + "players.json"))
	if not (meta is Dictionary) or not meta.has("cell"):
		return false
	var frames: SpriteFrames = load(DIR + key + "_frames.tres")
	if frames == null:
		return false
	var cell := Vector2(float(meta["cell"][0]), float(meta["cell"][1]))
	spr.sprite_frames = frames
	spr.scale = Vector2.ONE
	spr.centered = true
	spr.offset = Vector2.ZERO
	spr.position = Vector2(0.0, EnemyFeet.collision_bottom(player) - EnemyFeet.PLAYER_DRAWN_ABOVE_COLLISION - cell.y * 0.5)
	spr.play("idle")
	return true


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


## Play `template` on the player's own sprite and, when this character has a drawing called `drawn` (assets/players/<who>_v2/arms.json), show that instead for as long as the sprite stays on it. `seconds` > 0 = a blow or a
## shot: the drawing plays once, from its start, in exactly that long. The ONE way a held weapon, a gun, a torch, a swing, a throw, a shove or the listening lean is played (round 70).
static func play_as(spr: AnimatedSprite2D, drawn: String, template: String, seconds: float = 0.0, heavy := Vector2.ZERO) -> void:
	if spr == null:
		return
	spr.play(template)
	var o = overlay_of(spr)
	if o != null:
		o.stand_for(StringName(template), StringName(drawn), seconds, heavy)


## The drawing for a hiding place, or "" for none (crouched behind a sofa keeps the crouch: nobody may show over the back of it).
static func hide_pose(spot: Object) -> String:
	match hide_anim(spot):
		"hide_inside":
			return "hide_upright"
		"hide_in", "hide_dark":
			return "hide_curled"
		"hide_flat":
			return "hide_flat"
	return ""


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


## MOVING UP (owner 2026-12-07: "when moving toward apartment doors, into upper planes or balconies, or the stairwell, Joe should have the N or NE/NW rotation and movement"): which of Joe's drawings a scripted move
## that goes up the screen is shown with, by its angle off the lane - straight up (60 degrees and more) is his back view, 20-60 his back three-quarter (the sprite's flip turns it for the left), anything flatter, or
## any move that is not UP, is "" (the ordinary walk plays). The poses are clips of assets/players/joe_v2/clips.json (hand_drawn_overlay.gd `set_pose`).
const UP_STRAIGHT_DEG := 60.0
const UP_DIAG_DEG := 20.0


static func up_pose(d: Vector2) -> String:
	if d.y >= -0.5:
		return ""
	var a: float = atan2(-d.y, absf(d.x))
	if a >= deg_to_rad(UP_STRAIGHT_DEG):
		return "walk_up"
	if a >= deg_to_rad(UP_DIAG_DEG):
		return "walk_up_diag"
	return ""


## The hand-drawn overlay beside `node` (the player, or the player's own sprite), or null: the drawn figure, which hides the template sprite while it plays (hand_drawn_overlay.gd). ONE lookup for every caller.
static func overlay_of(node: Node) -> Node:
	if node == null or not is_instance_valid(node):
		return null
	var o = node.get_node_or_null("HandDrawnOverlay")
	if o == null and node.get_parent() != null:
		o = node.get_parent().get_node_or_null("HandDrawnOverlay")
	return o


## Ask the hand-drawn overlay beside `node` (the player, or the player's own sprite) for a pose from outside the player script (the stair pan owns the body for a flight); "" clears it. `scrub` >= 0 shows the clip at
## exactly that fraction of its length, paused (the stairs' clips, scrubbed by the height climbed - round 53o); the default plays it on its own clock. False when there is no overlay.
static func set_pose(node: Node, name: String, ttl: float = 0.5, scrub: float = -1.0) -> bool:
	var o = overlay_of(node)
	if o == null:
		return false
	o.set_pose(StringName(name), ttl, scrub)
	return true


## Make the hand-drawn overlay beside `node` take on the player's own sprite's material AT ONCE. Whatever CUTS the body (the stair pan's and the balcony pan's slice: a world-space shader that discards every pixel below / above
## a line) sets `material` on the player's own sprite, which is invisible while the overlay draws Joe: call this right after setting or clearing it, so the drawn figure is cut on the very frame the cut is armed (the overlay also
## mirrors it every frame). False when there is no overlay (the character's drawings are switched off: the player's own sprite is what is drawn and it carries the material itself).
static func sync_material(node: Node) -> bool:
	var o = overlay_of(node)
	if o == null:
		return false
	o.mirror_material()
	return true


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
