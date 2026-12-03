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

var main: AnimatedSprite2D
var feet_y: float = 0.0                        # the overlay's local y at rest: the 108 px cell's bottom edge 1 px over the collision feet (what the procedural rig did)


## Joe's hand-drawn SpriteFrames: the idle only so far (8 frames, 3 fps, the blink frame short).
static func joe_frames() -> SpriteFrames:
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
	return sf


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
	flip_h = main.flip_h
	modulate = main.modulate
	var s: float = main.scale.y / TEMPLATE_SCALE                # 1 at rest; the depth scaling (back spots, the balcony plane) multiplies it
	scale = main.scale / TEMPLATE_SCALE
	position = Vector2(main.position.x + 1.0, main.position.y + feet_y * s)    # (the template sits at x -1; the hand-drawn hips are on the cell's centre column)
