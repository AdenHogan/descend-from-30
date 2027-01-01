class_name SlotScene
extends Control

# WHERE A SAVE IS, AS A PICTURE (round 87; owner: "an image of the floor number and maybe the hallway, a visual indicator of where the player is"). A window onto the saved floor's own corridor: the wall
# that floor has in that save (tools/art/corridor.py's own picture, worn as it is by that run), its steel number plate, one of its doors, and the character being played standing in it. Lit by the time
# of day. Everything in it is the game's own art at SCALE, so a slot looks like the place it opens on.

const FloorSigns := preload("res://scripts/floor_signs.gd")
const SCALE := 2.0
const FEET := 419.0                       # the corridor's own lines (docs/Y_PLANES.md)
const DOOR_Y := 363.0
const ART_AT := Vector2(115.0, 243.0)     # building_floors.CORRIDOR_ART_POS
const DOORS := {"high": "oak", "mid": "cream", "low": "sage"}

## morning / afternoon / night: what the far corners keep, what the light reaches, how far it reaches
const LIGHT := [
	[Color(0.50, 0.52, 0.58), Color(1.0, 0.98, 0.94), 1.25],
	[Color(0.34, 0.27, 0.34), Color(1.0, 0.80, 0.56), 1.05],
	[Color(0.10, 0.12, 0.24), Color(0.96, 0.74, 0.46), 0.80],
]
const SHADER := """shader_type canvas_item;
render_mode blend_mul, unshaded;
uniform vec3 dark; uniform vec3 lit; uniform float reach; uniform vec2 at; uniform vec2 box;
void fragment() {
	vec2 p = floor(UV * box / 2.0) * 2.0;                    // in the picture's own pixels
	float d = distance(p / box.y, at) / reach;
	float k = clamp(1.0 - d, 0.0, 1.0);
	COLOR = vec4(mix(dark, lit, floor(smoothstep(0.0, 0.75, k) * 7.0 + 0.5) / 7.0), 1.0);
}"""

var shown := {}                           # what it was last asked to show (tests/profile_ui_test.gd)


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `who` "" = nobody is there (a slot between playthroughs): the corridor stands empty and dark.
func show_place(floor_num: int, run: int, of_seed: int, who: String) -> void:
	shown = {"floor": floor_num, "run": run, "who": who}
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var BF = load("res://scripts/building_floors.gd")
	var world := Node2D.new()
	world.name = "World"
	world.scale = Vector2(SCALE, SCALE)
	add_child(world)
	var wide: float = size.x / SCALE
	# which stretch of the corridor the window looks at: bare wall on a floor, the empty panels of the lobby
	var left: float = ART_AT.x + (478.0 if floor_num <= 0 else 126.0)
	world.position = Vector2(-left * SCALE, size.y - (FEET + 9.0) * SCALE)
	var base: String = "corridor_lobby" if floor_num <= 0 else ("corridor_hallway" if floor_num >= 30 else BF.corridor_base_name(floor_num, of_seed))
	var art := Sprite2D.new()
	art.name = "Corridor"
	art.texture = load(BF.corridor_art_named(base, run))
	art.centered = false
	art.position = ART_AT
	world.add_child(art)
	var stand: float = left + wide * 0.5
	if floor_num > 0:
		var door := Sprite2D.new()
		door.name = "Door"
		door.texture = load("res://assets/doors/door_%s.png" % ("oak" if floor_num >= 30 else DOORS[BF.corridor_section(floor_num)]))
		door.hframes = 7
		door.position = Vector2(left + 31.0, DOOR_Y)
		world.add_child(door)
		stand = left + 84.0
	if who != "" and floor_num > 0:
		var signs := FloorSigns.new()
		signs.wiped = true
		signs.setup(floor_num, BF.corridor_section(floor_num), ["left"], true)
		signs.front.visible = false
		signs.position = Vector2(stand - FloorSigns.FLOOR_PLATE_X["left"], 27.0)
		world.add_child(signs)
	elif who != "":
		world.add_child(_lobby_sign(stand))
	if who != "":
		_stand(world, who, stand)
	var l: Array = LIGHT[clampi(run - 1, 0, 2)]
	var shade := ColorRect.new()
	shade.name = "Light"
	shade.size = size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	var empty: bool = who == ""
	m.set_shader_parameter("dark", Color(0.10, 0.10, 0.14) if empty else l[0])
	m.set_shader_parameter("lit", Color(0.26, 0.26, 0.32) if empty else l[1])
	m.set_shader_parameter("reach", l[2])
	m.set_shader_parameter("box", size)
	m.set_shader_parameter("at", Vector2((stand - left) * SCALE / size.y, 0.42))
	shade.material = m
	add_child(shade)


func _stand(world: Node2D, who: String, x: float) -> void:
	var key := PlayerRig.key_for(who)
	var sf: SpriteFrames = HandDrawnOverlay.frames_for(key, "", "", false) if PlayerRig.drawn(key) else null
	if sf == null:
		return
	var body := AnimatedSprite2D.new()
	body.name = "Player"
	body.sprite_frames = sf
	body.position = Vector2(x, FEET - 1.0 - HandDrawnOverlay.CELL * 0.5)
	world.add_child(body)
	body.play("idle")


## The way out says so in letters: the lobby has no number on its wall.
func _lobby_sign(x: float) -> Node2D:
	var n := Node2D.new()
	n.name = "LobbySign"
	n.draw.connect(func():
		var r := Rect2(roundf(x) - 26.0, 308.0, 52.0, 22.0)
		n.draw_rect(Rect2(r.position + Vector2(1, 1), r.size), Color(0, 0, 0, 0.35))
		n.draw_rect(r, FloorSigns.STEEL.darkened(0.45))
		n.draw_rect(r.grow(-1.0), FloorSigns.STEEL.darkened(0.06))
		n.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2.0, 5.0)), FloorSigns.STEEL.lightened(0.25))
		n.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2.0, 1.0)), FloorSigns.STEEL.lightened(0.6))
		for c in [Vector2(3, 3), Vector2(r.size.x - 4, 3), Vector2(3, r.size.y - 4), Vector2(r.size.x - 4, r.size.y - 4)]:
			n.draw_rect(Rect2(r.position + c, Vector2.ONE), FloorSigns.STEEL.darkened(0.55))
		var w := MenuLook.FONT.get_string_size("Lobby", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		n.draw_string(MenuLook.FONT, Vector2(roundf(x - w * 0.5), r.end.y - 6.0), "Lobby", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, FloorSigns.ENGRAVE))
	return n
