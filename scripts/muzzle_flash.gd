class_name MuzzleFlash
extends Node2D
## THE FLASH AT THE END OF THE BARREL (owner, round 91: "the gun flash is higher than the gun"). It hangs on the gun AS DRAWN (`held`, a turn of assets/neighbours/held.png) and is put back on its muzzle every
## frame from the turn that is showing, so it can never stand off it: the recoil takes it along. The player and the neighbours share it. Two drawings, a twentieth of a second each, and the light they throw.
## "Reduce flashing" keeps the drawing and takes the light away; a silencer shows only the small one.

const MUZZLE := Vector2(8.5, -2.5)              # from the fist along the gun lying flat, in held.png's own px (read off the drawing: gun_combat_test)
const EACH := 0.05
const TONE := {"o": Color("e8762a"), "y": Color("ffc64a"), "w": Color("fff6d8")}
const BIG := ["..o.........", "..oo........", "..oyo..o....", ".oyyyooo....", "wwwwyyyyyooo", ".oyyyooo....", "..oyo..o....", "..oo........", "..o........."]
const SMALL := ["..o....", ".oyo...", "wwyyyoo", ".oyo...", "..o...."]

var t := 0.0
var held: Sprite2D = null
var quiet := false
var light: PointLight2D = null


static func fire(on: Sprite2D, is_quiet: bool = false) -> MuzzleFlash:
	if on == null or not is_instance_valid(on):
		return null
	var old := on.get_node_or_null("MuzzleFlash")
	if old != null:
		old.free()
	var f := MuzzleFlash.new()
	f.name = "MuzzleFlash"
	f.held = on
	f.quiet = is_quiet
	on.add_child(f)
	return f


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	if not quiet and not SettingsManager.reduce_flashing:
		light = PointLight2D.new()
		light.texture = FLOOR_LIGHTING.light_texture()
		light.color = Color("ffb45c")
		add_child(light)
	_follow()


const FLOOR_LIGHTING := preload("res://scripts/floor_lighting.gd")


func big() -> bool:
	return t < EACH and not quiet


## Where the muzzle is in `of`'s own space, for the turn and the side it is showing.
static func muzzle_of(of: Sprite2D) -> Vector2:
	var turn := roundf(of.region_rect.position.x / of.region_rect.size.x) if of.region_rect.size.x > 0.0 else 0.0
	var turns := float(NeighbourRig.meta()["held"]["turns"])
	var over: bool = turn > turns * 0.25 and turn < turns * 0.75            # pointing backwards the gun is drawn the other way up, so that it is never upside down
	var at := Vector2(MUZZLE.x, -MUZZLE.y if over else MUZZLE.y).rotated(turn * TAU / turns)
	return Vector2(-at.x if of.flip_h else at.x, at.y)


func _follow() -> void:
	position = muzzle_of(held)
	scale.x = -1.0 if held.flip_h else 1.0
	if light != null:
		light.energy = 0.6 if big() else 0.3
		light.texture_scale = 1.1 if big() else 0.8
	queue_redraw()


func _process(delta: float) -> void:
	t += delta
	if t >= EACH * 2.0:
		queue_free()
		return
	_follow()


func _draw() -> void:
	var art: Array = BIG if big() else SMALL
	for y in art.size():
		for x in String(art[y]).length():
			var c: String = art[y][x]
			if TONE.has(c):
				draw_rect(Rect2(x, y - art.size() / 2 - 0.5, 1, 1), TONE[c])
