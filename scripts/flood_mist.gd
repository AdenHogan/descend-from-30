extends Node2D

# THE MIST ON A FLOODED FLOOR (owner 2026-12-22: "there should now be a suppressing mist on screen. Any present enemies should be masked and register as shadows in the mist. Player might
# have dealt with the fire, but there could still be danger lurking"). Two banks of drifting spray over the whole corridor, thinner in a small pocket round the player, and everything that
# walks in it - the things and the living alike, so the mist never tells you which - drawn as a dark shape until it is almost on you. Looks only: nothing sees less or hears less in it.
# Built by building_floors for any floor the sprinklers flooded this run, in the stair pan's backdrop too.

const AREA := Rect2(115.0, 243.0, 1120.0, 192.0)       # the corridor (docs/Y_PLANES.md)
const SHADOW := Color(0.085, 0.105, 0.125, 0.92)       # what a body is reduced to (its own colours are gone; its outline and its walk are not)
const SHADOW_NEAR := Color(0.40, 0.43, 0.46, 1.0)      # ...and what it comes to at arm's length
const NEAR := 46.0
const FAR := 120.0
const LOOP := preload("res://assets/audio/fire/mist_loop.wav")
const LOOP_DB := -17.0

const SHADER := "
shader_type canvas_item;
uniform vec2 area = vec2(1120.0, 192.0);
uniform float player_x = -1000.0;
uniform float seed = 0.0;
uniform float strength = 1.0;
varying vec2 at;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
float cloud(vec2 p) { return n(p) * 0.55 + n(p * 2.1 + 7.3) * 0.30 + n(p * 4.3 + 1.7) * 0.15; }

void fragment() {
	vec2 px = floor(UV * area / 2.0) * 2.0;                                   // drawn on the art's own coarse grid, not as a smooth gradient
	float a = cloud(vec2(px.x / 95.0 + TIME * 0.055, px.y / 42.0 - TIME * 0.02));
	float b = cloud(vec2(px.x / 48.0 - TIME * 0.085, px.y / 26.0 + TIME * 0.03) + 31.0);
	float d = 0.30 + 0.62 * smoothstep(0.25, 0.75, a) * 0.85 + 0.22 * b;
	d *= mix(0.80, 1.12, smoothstep(0.15, 1.0, px.y / area.y));               // it lies heavier along the floor
	d *= mix(0.62, 1.0, smoothstep(24.0, 130.0, abs(px.x - player_x)));       // a little air round the player
	d = floor(d * 14.0 + h(px) * 0.9) / 14.0;
	// the last of the spray, falling
	float col = floor(px.x / 2.0);
	float drop = step(0.982, h(vec2(col, floor((px.y - TIME * (150.0 + 70.0 * h(vec2(col, 3.0)))) / 10.0))));
	COLOR = vec4(mix(vec3(0.60, 0.66, 0.69), vec3(0.80, 0.86, 0.89), clamp(b + drop * 0.6, 0.0, 1.0)) * mix(1.25, 2.1, smoothstep(0.3, 0.7, a)),       // over-bright: the floor's own dim light is multiplied in after this
		 clamp(d * 0.80 + drop * 0.10, 0.0, 0.86) * strength);
}
"

var _rect: ColorRect = null
var _mat: ShaderMaterial = null
var _loop: AudioStreamPlayer = null


func setup(floor_num: int) -> void:
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	_mat.set_shader_parameter("area", AREA.size)
	_mat.set_shader_parameter("seed", float(posmod(hash("mist" + str(floor_num)), 97)))


func _ready() -> void:
	add_to_group("flood_mist")
	z_index = 2                          # over every actor (z 1)
	_rect = ColorRect.new()
	_rect.position = AREA.position
	_rect.size = AREA.size
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	shade_bodies()


func _exit_tree() -> void:
	if _loop != null:
		_loop.stop()


func _process(_delta: float) -> void:
	shade_bodies()
	if _loop == null and get_parent().get("passive") != true:
		var st: AudioStreamWAV = LOOP.duplicate()
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = int(st.get_length() * st.mix_rate)
		_loop = AudioStreamPlayer.new()
		_loop.stream = st
		_loop.volume_db = LOOP_DB
		add_child(_loop)
		_loop.play()


func _player_x() -> float:
	var p = get_parent().get_node_or_null("Player") if get_parent() != null else null
	return p.global_position.x if p != null else -100000.0


## Everything on this floor that walks, but the player: a shape in the mist.
func shade_bodies() -> void:
	var px := _player_x()
	_mat.set_shader_parameter("player_x", px - AREA.position.x)
	for g in ["zombie", "survivor"]:
		for b in get_tree().get_nodes_in_group(g):
			if WorldState.owning_scene_root(b) == get_parent():
				shade(b, px)


static func shade(body: Node, px: float) -> void:
	if not body.has_meta("mist_own"):
		body.set_meta("mist_own", body.modulate)              # a revenant's or a leader's own tint, kept
	var k := smoothstep(NEAR, FAR, absf(body.global_position.x - px))
	body.modulate = (body.get_meta("mist_own") as Color) * SHADOW_NEAR.lerp(SHADOW, k)
