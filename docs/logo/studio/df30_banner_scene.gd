extends Node
## DEV TOOL: a wide still of a floor with the cast and the things standing in it, for banners. -- --out=file.png --floor=18 --run=3 --seed=8 --x=220
const W := 792
const H := 198
var o := {"out": "/tmp/b.png", "floor": "18", "run": "3", "seed": "8", "x": "220", "gap": "0"}
var at := Vector2.ZERO

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var k := a.trim_prefix("--").split("=")
		if k.size() == 2: o[k[0]] = k[1]
	WorldState.new_game()
	WorldState.master_seed = int(o.seed)
	WorldState.current_run = int(o.run)
	WorldState.current_floor = int(o.floor)
	WorldState.set("arrival_mode", "stair")
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	for i in 40: await get_tree().process_frame
	for z in get_tree().get_nodes_in_group("zombie"): z.queue_free()
	var pl = bf.get_node_or_null("Player")
	pl.visible = false
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	var x0 := float(o.x)
	# the four of them, left to right (front of the group nearest the things)
	_person(bf, "amina", "torch_idle", 0, "torch", x0 + 184, true)
	_person(bf, "alex", "hold_idle", 0, "014", x0 + 226)
	_person(bf, "vivianne", "gun_shoot", 0, "004", x0 + 284)
	_person(bf, "joe", "hold2_idle", 0, "003", x0 + 338)
	_beam(bf, Vector2(x0 + 150, 362.0), PI + 0.55)
	_thing(bf, "flyer", "Attack", 3, x0 + 82, 330.0, 2)
	_thing(bf, "big", "Attack", 3, x0 + 738, 374.0, 0)
	_thing(bf, "standard", "Walk", 6, x0 + 640, 370.0, 0)
	_thing(bf, "rotten", "Walk", 2, x0 + 682, 0.0, 1)
	var sv := SubViewport.new()
	sv.size = Vector2i(W, H)
	sv.world_2d = get_viewport().world_2d
	sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	sv.canvas_transform = Transform2D(0.0, Vector2(-x0, -240.0))
	for i in 12: await get_tree().process_frame
	for sh in bf.find_children("*", "", true, false):
		if sh is GroundShadow and sh.get_parent().global_position.y < 340.0: sh.queue_free()
	var best := -1.0
	for n in 60:                                              # the lamps flicker: keep the frame with the most of them lit
		for i in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := sv.get_texture().get_image()
		var lit := 0.0
		for lx in [160, 287, 665]:
			lit += im.get_pixel(lx, 57).get_luminance()
		if lit > best:
			best = lit
			im.save_png(o.out)
	print("LIT ", best)
	get_tree().quit()

func _person(bf: Node, who: String, clip: String, f: int, item: String, x: float, back := false) -> void:
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/players/%s_v2/arms.json" % who))["clips"][clip]
	var s := Sprite2D.new()
	s.texture = load("res://assets/players/%s_v2/%s" % [who, c["file"]])
	s.region_enabled = true
	s.region_rect = Rect2(f * 108, 0, 108, 108)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.z_index = 1
	var b: float = {"joe": 1.9, "amina": 1.0, "alex": 1.25}.get(who, 1.0)
	s.modulate = Color(b, b, b)
	bf.add_child(s)
	s.global_position = Vector2(x, 419.0 - 54.0)
	var g = c["grips"][f]
	var held := Sprite2D.new()
	held.texture = load(NeighbourRig.DIR + "held.png")
	held.region_enabled = true
	var k: float = NeighbourRig.meta()["held"]["cell"]
	held.region_rect = Rect2(fposmod(float(g[2]) + (1.0 if item == "003" else (-1.0 if item == "torch" else 0.0)), 24.0) * k, NeighbourRig.meta()["held"]["items"].find(item) * k, k, k)
	held.scale = Vector2(1.75, 1.75)
	held.position = Vector2(float(g[0]) - 54.0, float(g[1]) - 54.0)
	held.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.add_child(held)
	if back: s.scale.x = -1.0

func _thing(bf: Node, kind: String, anim: String, f: int, x: float, y: float, up: int) -> void:
	var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
	bf.add_child(z)
	z.process_mode = Node.PROCESS_MODE_DISABLED
	z.global_position = Vector2(x, y)
	var a: AnimatedSprite2D = z.animated_sprite
	a.play(anim); a.pause(); a.frame = f; a.flip_h = up != 2
	z.modulate = Color(1.35, 1.35, 1.35)
	if up == 1:
		for c in z.get_children():
			if c != a and c is CanvasItem: c.visible = false
		a.flip_v = true
		z.global_position.y = 306.0

func _beam(bf: Node, at_: Vector2, turn: float) -> void:
	var l := PointLight2D.new()
	l.texture = load("res://scripts/floor_lighting.gd").torch_texture()
	l.color = Color(1.0, 0.93, 0.74)
	l.energy = 2.1
	l.rotation = turn
	bf.add_child(l)
	l.global_position = at_
	o["beam"] = l
