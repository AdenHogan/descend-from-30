class_name BabyBundle
extends Sprite2D

# THE BABY ON SOMEBODY'S FRONT (quest 003, scripts/quest_baby.gd): one small drawing (tools/art/baby.py) hung on the chest of whoever has them, over a body that is not redrawn. It finds the chest from
# the frame on screen (the head is always the same size, so the chest is a fixed way under it, across the middle of the body there), so it leans, bobs and crouches with them. Where a drawing shows
# somebody's back, or has them upside down or on the floor, there is no front to hang it on and it is not drawn (BACKS).
#
# On the player it copies the sprite's MATERIAL, as HandDrawnOverlay does: the stairs' cut takes the baby with the body and nothing of it crosses the stairwell's post (docs/Y_PLANES.md "THE POST").

const TEX := preload("res://assets/quest/bundle.png")
const GRAIN := 1.75                             # what one drawn px of a person is on screen (neighbours.json `scale`, walk.json `scale`)
const UNDER_HEAD := 33.0                        # from the top of the drawn head to the middle of the baby, standing
const LOW := 0.57                               # ... and at most this share of the figure's height, when they are right down
const FORWARD := 2.0
const TEMPLATE_CHEST := {"stand": 45.0, "crouch": 28.0}        # over the feet, on the template's own drawings (a weapon in hand): their highest px is often the weapon, not the head
const BACKS := ["walk_up", "walk_up_diag", "stairs_up", "vault_up", "vault_over", "vault_land", "vault_fall", "grab_up", "crouch_grab_up", "death", "roll", "air_spin"]
const FRET := [preload("res://assets/audio/baby/fret_0.wav"), preload("res://assets/audio/baby/fret_1.wav")]
const FRET_GAP := Vector2(26.0, 55.0)

var player: Node2D = null                       # the player, or ...
var rig: NeighbourRig = null                    # ... a neighbour's body
var _fret_t: float = 9.0
static var _chests: Dictionary = {}             # a frame's texture and region -> where its chest is, from the middle of its cell


static func on_player(p: Node2D) -> BabyBundle:
	var b := _make()
	b.player = p
	p.add_child(b)
	return b


static func on_rig(r: NeighbourRig) -> BabyBundle:
	var have = r.get_node_or_null("Baby")
	if have != null:
		return have
	var b := _make()
	b.rig = r
	r.add_child(b)                              # (scaled with the body: one drawn px each)
	b._follow_rig()
	return b


static func _make() -> BabyBundle:
	var b := BabyBundle.new()
	b.name = "Baby"
	b.texture = TEX
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.visible = false
	return b


func _process(delta: float) -> void:
	if rig != null:
		_follow_rig()
		return
	if not QuestBaby.carrying():
		visible = false
		return
	_follow_player()
	_fret_t -= delta
	if _fret_t <= 0.0:
		_fret_t = randf_range(FRET_GAP.x, FRET_GAP.y)
		if not player.is_dead:
			Sfx.at(player, FRET[randi() % FRET.size()], player.global_position, -10.0, randf_range(0.97, 1.05), 500.0)


func _follow_player() -> void:
	var main: AnimatedSprite2D = player.animated_sprite
	if main == null:
		return
	material = main.material
	modulate = main.modulate
	var ov = player.get_node_or_null("HandDrawnOverlay")
	var drawn: bool = ov is AnimatedSprite2D and ov.visible
	var spr: AnimatedSprite2D = ov if drawn else main
	visible = main.visible and not (String(spr.animation) in BACKS) and not player.is_dead
	if not visible:
		return
	flip_h = spr.flip_h
	var side := -1.0 if flip_h else 1.0
	if drawn:
		var c := chest_of(spr.sprite_frames.get_frame_texture(spr.animation, spr.frame))
		scale = spr.scale * GRAIN
		position = spr.position + Vector2(c.x * side, c.y) * spr.scale
	else:
		var k: float = main.scale.y / HandDrawnOverlay.TEMPLATE_SCALE
		scale = Vector2(GRAIN, GRAIN) * k
		var up: float = float(TEMPLATE_CHEST["crouch" if player.is_crouching else "stand"]) * k
		position = Vector2(main.position.x + (1.0 + FORWARD) * side, player.feet_position().y - player.global_position.y - up)


## The middle of the chest in one drawn frame, from the cell's middle (px, facing right). `k`: the frame's own px to a px of the player's strips (a neighbour's are drawn small and scaled up).
static func chest_of(tex: Texture2D, k: float = 1.0) -> Vector2:
	var key := ""
	if tex is AtlasTexture:
		key = "%s%s" % [tex.atlas.resource_path, tex.region]
	if key != "" and _chests.has(key):
		return _chests[key]
	var out := Vector2(FORWARD, -8.0) * k
	var img: Image = tex.get_image() if tex != null else null
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var used := img.get_used_rect()
		var half := Vector2(img.get_size()) * 0.5
		var y := used.position.y + minf(UNDER_HEAD * k, used.size.y * LOW)
		# Across: where the body is at the baby's own height (an arm held out hardly moves a median), drawn a third of the way toward the head, so it goes with somebody who leans.
		var x := (_middle(img, used, y - 6.0 * k, y + 7.0 * k) * 2.0 + _middle(img, used, used.position.y + 3.0 * k, used.position.y + 16.0 * k)) / 3.0
		out = Vector2(x - half.x + FORWARD * k, y - half.y)
	if key != "":
		_chests[key] = out
	return out


## The median column of what is drawn between two rows.
static func _middle(img: Image, used: Rect2i, from: float, to: float) -> float:
	var cols: Array[int] = []
	for y in range(maxi(int(from), 0), mini(int(to), img.get_height())):
		for x in range(used.position.x, used.end.x):
			if img.get_pixel(x, y).a > 0.15:
				cols.append(x)
	if cols.is_empty():
		return used.get_center().x
	cols.sort()
	@warning_ignore("integer_division")
	return float(cols[cols.size() / 2])


func _follow_rig() -> void:
	visible = not (String(rig.animation) in ["Death", "Slump"])
	if not visible:
		return
	flip_h = rig.flip_h
	var c := chest_of(rig.sprite_frames.get_frame_texture(rig.animation, rig.frame), 1.0 / GRAIN)
	position = Vector2(c.x * (-1.0 if flip_h else 1.0), c.y) + rig.offset
