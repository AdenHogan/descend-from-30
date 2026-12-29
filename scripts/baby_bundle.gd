class_name BabyBundle
extends Sprite2D

# THE BABY ON SOMEBODY'S BACK (quest 003, scripts/quest_baby.gd), looking over their shoulder. Owner, round 77: "on the characters back poking out from the shoulder, sort of like banjo and kazooie... stick
# the baby behind the shoulder, clearly visible, and make it giggle and stuff even in combat. Make the player enjoy doing the quest because of the stamina trade off".
#
# One small drawing (tools/art/baby.py, a strip of faces) hung at the shoulder of whoever has them, UNDER a body that is not redrawn. It finds the shoulder from the frame on screen (the head is always the
# same size, so the shoulder is a fixed way under its top and behind the middle of the body there), so it leans, runs and crouches with them, and bounces a beat behind. Where a drawing shows somebody's back
# the baby is square on it, in front of the body (BACKS). They are having the time of their life: a giggle at every other blow, a shout of joy at a roll or a leap or when a thing goes down.
# When whoever carries them dies they come off and land a little way away, and sit and cry (scripts/baby_dropped.gd).
#
# On the player it copies the sprite's MATERIAL, as HandDrawnOverlay does: the stairs' cut takes the baby with the body and nothing of it crosses the stairwell's post (docs/Y_PLANES.md "THE POST").

const TEX := preload("res://assets/quest/baby.png")
const CELL := Vector2i(13, 20)
const FACES := {"content": 0, "blink": 1, "giggle": 2, "whee": 3, "fright": 4, "behind": 5, "ball": 6, "sat_0": 7, "sat_1": 8}      # tools/art/baby.py ORDER
const GRAIN := 1.75                             # what one drawn px of a person is on screen (neighbours.json `scale`, walk.json `scale`)
const UNDER_HEAD := 33.0                        # from the top of the drawn head to the middle of the chest, standing
const LOW := 0.57                               # ... and at most this share of the figure's height, when they are right down
const SHOULDER := Vector2(-17.0, -11.0)         # from there to the middle of the baby (px of the strips, facing right)
const LONG_HAIR := -4.0                         # ... and this much further out behind Vivianne's
const SPINE := Vector2(-3.0, -8.0)              # seen from behind
const TEMPLATE_CHEST := {"stand": 45.0, "crouch": 28.0}        # over the feet, on the template's own drawings (a weapon in hand): their highest px is often the weapon, not the head
const BACKS := ["walk_up", "walk_up_diag", "stairs_up", "vault_up", "grab_up", "crouch_grab_up"]
const LEAPS := ["roll", "vault_over", "vault_fall", "vault_land"]
const GIGGLES := [preload("res://assets/audio/baby/giggle_0.wav"), preload("res://assets/audio/baby/giggle_1.wav"), preload("res://assets/audio/baby/giggle_2.wav"),
		preload("res://assets/audio/baby/giggle_3.wav"), preload("res://assets/audio/baby/giggle_4.wav")]
const WHEES := [preload("res://assets/audio/baby/whee_0.wav"), preload("res://assets/audio/baby/whee_1.wav")]
const FRETS := [preload("res://assets/audio/baby/fret_0.wav"), preload("res://assets/audio/baby/fret_1.wav")]
const VOICE_DB := -9.0
const VOICE_GAP := 1.6                          # never one on top of another
const GIGGLE_IDLE := Vector2(12.0, 24.0)
const GIGGLE_RUN := Vector2(3.5, 7.0)
const GIGGLE_BLOW := 0.5                        # how many blows get one
const BOUNCE := 3.0                             # px: how far a bounce may leave them from their place

var player: Node2D = null                       # the player, or ...
var rig: NeighbourRig = null                    # ... a neighbour's body
var face := "content"
var _hold := 0.0                                # how long this face stays
var _giggle_t := 6.0
var _quiet := 0.0
var _blink := 3.0
var _was := {}                                  # what the player was doing last frame
var _y := NAN                                   # where the bounce has them (world), a beat behind the body
var _vy := 0.0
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
	b.hframes = FACES.size()
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.visible = false
	b.show_behind_parent = true
	return b


func _process(delta: float) -> void:
	if rig != null:
		_idle_face(delta)
		_follow_rig()
		return
	if not QuestBaby.carrying():
		visible = false
		_was = {}
		return
	_mood(delta)
	_follow_player(delta)


## `f` for `secs`, whatever it was.
func pull(f: String, secs: float) -> void:
	face = f
	_hold = secs


func say(pool: Array, sure: bool = false) -> bool:
	if _quiet > 0.0 and not sure:
		return false
	_quiet = VOICE_GAP
	Sfx.at(player, pool[randi() % pool.size()], player.global_position, VOICE_DB, randf_range(0.98, 1.05), 600.0)
	return true


func _idle_face(delta: float) -> void:
	_hold -= delta
	_blink -= delta
	if _hold > 0.0:
		return
	face = "blink" if _blink < 0.14 else "content"
	if _blink <= 0.0:
		_blink = randf_range(2.0, 5.0)


## What the player is doing, as the baby sees it.
func _mood(delta: float) -> void:
	_quiet = maxf(_quiet - delta, 0.0)
	_giggle_t -= delta
	_idle_face(delta)
	var anim := String(player.animated_sprite.animation) if player.animated_sprite != null else ""
	var now := {"hit": player.is_hit, "leap": player.is_rolling or anim in LEAPS, "blow": player.is_attacking or player.is_pushing, "kills": WorldState.killed_zombies.size()}
	if not _was.is_empty():
		if now["hit"] and not _was["hit"]:
			pull("fright", 0.7)
			say(FRETS)
		elif now["leap"] and not _was["leap"]:
			pull("whee", 0.9)
			say(WHEES)
		elif int(now["kills"]) > int(_was["kills"]):
			pull("whee", 1.1)
			say(GIGGLES)
		elif now["blow"] and not _was["blow"] and face != "whee":
			pull("giggle", 0.8)
			_vy = -60.0
			if randf() < GIGGLE_BLOW:
				say(GIGGLES)
	_was = now
	if _giggle_t <= 0.0 and not player.is_dying and not player.is_dead:
		var gap: Vector2 = GIGGLE_RUN if player.is_running else GIGGLE_IDLE
		_giggle_t = randf_range(gap.x, gap.y)
		if say(GIGGLES):
			pull("giggle", 1.2)
	elif player.is_running:
		_giggle_t = minf(_giggle_t, GIGGLE_RUN.y)


func _follow_player(delta: float) -> void:
	var main: AnimatedSprite2D = player.animated_sprite
	if main == null:
		return
	material = main.material
	modulate = main.modulate
	var ov = player.get_node_or_null("HandDrawnOverlay")
	var drawn: bool = ov is AnimatedSprite2D and ov.visible
	var spr: AnimatedSprite2D = ov if drawn else main
	visible = main.visible and not player.is_dead and String(spr.animation) != "death"
	if not visible:
		_y = NAN
		return
	var back: bool = String(spr.animation) in BACKS
	flip_h = spr.flip_h
	show_behind_parent = not back
	frame = FACES["behind" if back else face]
	var side := -1.0 if flip_h else 1.0
	var off: Vector2 = SPINE if back else SHOULDER + Vector2(LONG_HAIR if WorldState.current_character() == "blond_woman" else 0.0, 0.0)
	if drawn:
		var c := chest_of(spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)) + off
		scale = spr.scale * GRAIN
		position = spr.position + Vector2(c.x * side, c.y) * spr.scale
	else:
		var k: float = main.scale.y / HandDrawnOverlay.TEMPLATE_SCALE
		scale = Vector2(GRAIN, GRAIN) * k
		var up: float = float(TEMPLATE_CHEST["crouch" if player.is_crouching else "stand"]) * k
		position = Vector2(main.position.x + (1.0 + off.x) * side, player.feet_position().y - player.global_position.y - up + off.y)
	position.y += _bounce(delta)


## They ride a beat behind the body: a small spring toward their place, never further from it than BOUNCE.
func _bounce(delta: float) -> float:
	var at: float = global_position.y
	if is_nan(_y) or absf(_y - at) > 24.0:
		_y = at
		_vy = 0.0
	var dt: float = minf(delta, 0.05)
	_vy += ((at - _y) * 420.0 - _vy * 16.0) * dt
	_y = clampf(_y + _vy * dt, at - BOUNCE, at + BOUNCE)
	return _y - at


## The middle of the chest in one drawn frame, from the cell's middle (px, facing right). `k`: the frame's own px to a px of the player's strips (a neighbour's are drawn small and scaled up).
static func chest_of(tex: Texture2D, k: float = 1.0) -> Vector2:
	var key := ""
	if tex is AtlasTexture:
		key = "%s%s" % [tex.atlas.resource_path, tex.region]
	if key != "" and _chests.has(key):
		return _chests[key]
	var out := Vector2(0.0, -8.0) * k
	var img: Image = tex.get_image() if tex != null else null
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var used := img.get_used_rect()
		var half := Vector2(img.get_size()) * 0.5
		var y := used.position.y + minf(UNDER_HEAD * k, used.size.y * LOW)
		# Across: where the body is at the baby's own height (an arm held out hardly moves a median), drawn a third of the way toward the head, so it goes with somebody who leans.
		var x := (_middle(img, used, y - 6.0 * k, y + 7.0 * k) * 2.0 + _middle(img, used, used.position.y + 3.0 * k, used.position.y + 16.0 * k)) / 3.0
		out = Vector2(x - half.x, y - half.y)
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
	frame = FACES[face]
	var c := chest_of(rig.sprite_frames.get_frame_texture(rig.animation, rig.frame), 1.0 / GRAIN) + SHOULDER / GRAIN
	position = Vector2(c.x * (-1.0 if flip_h else 1.0), c.y) + rig.offset
