extends RefCounted

# DRAWN FEET ON THE PLAYER'S LINE (owner round 33 — "corpse bodies are below the player y plane. it needs adjusting").
# Every actor STANDS on the same collision line (353 in a flat, 419 in a corridor), but the enemy art drew its lowest pixels
# 2-3 px BELOW its collision feet while the player's rig draws 1 px above — so a standing zombie sat 3-4 px under the player,
# and a body lying flat (all its mass on that bottom row) read as lying in FRONT of the floor. lift_sprite() moves an enemy's
# sprite up so its drawn bottom is where the player's is: PLAYER_DRAWN_ABOVE_COLLISION over the collision feet. Measured from
# the Idle art once per SpriteFrames (cached); the death frames end on the same row (they lie where they stood).

const PLAYER_DRAWN_ABOVE_COLLISION := 1.0      # the player rig: collision bottom 353, drawn bottom 352

static var _bottom_rows: Dictionary = {}       # SpriteFrames -> lowest opaque row (texels) of Idle frame 0


static func collision_bottom(body: Node) -> float:
	var col := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col == null or col.shape == null:
		return 0.0
	if col.shape is RectangleShape2D:
		return col.position.y + (col.shape as RectangleShape2D).size.y * 0.5
	if col.shape is CapsuleShape2D:
		return col.position.y + (col.shape as CapsuleShape2D).height * 0.5
	if col.shape is CircleShape2D:
		return col.position.y + (col.shape as CircleShape2D).radius
	return col.position.y


## The sprite's drawn bottom in its body's space (the lowest opaque pixel of Idle frame 0).
static func drawn_bottom(spr: AnimatedSprite2D) -> float:
	if spr == null or spr.sprite_frames == null or not spr.sprite_frames.has_animation("Idle"):
		return 0.0
	var tex: Texture2D = spr.sprite_frames.get_frame_texture("Idle", 0)
	if tex == null:
		return 0.0
	var h: float = float(tex.get_height())
	var row: int = int(_bottom_rows.get(spr.sprite_frames, -1))
	if row < 0:
		var img: Image = tex.get_image()
		if img == null:
			return 0.0
		if img.is_compressed():
			img.decompress()
		row = int(h) - 1
		var found := false
		for y in range(img.get_height() - 1, -1, -1):
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.5:
					row = y
					found = true
					break
			if found:
				break
		_bottom_rows[spr.sprite_frames] = row
	var top_left: float = -h * 0.5 if spr.centered else 0.0
	return spr.position.y + (spr.offset.y + top_left + float(row + 1)) * spr.scale.y


# --- the drawn TOP (owner round 54b: "the ? is usually at the top of the screen, far from the head"; "text boxes… overlap the head of the player") ---------------------
# A mark, a bubble or a prompt that hangs over a head must stand on the head that is DRAWN, not on a number somebody measured once: the tells hung a hand-set 92 px over every
# Servant's origin (its head tops out ~34 px over it: the mark floated ~58 px above, at the top of the screen) and the speech bubble on a 59 px head (Joe is drawn 80). The highest
# opaque pixel of the art is read once per frame (cached by the SpriteFrames' instance id: no strong reference, and an ObjectID is never reused) and every marker asks it.

static var _top_cache: Dictionary = {}         # SpriteFrames instance id -> {"anim#frame" / "anim": Vector2(highest opaque row centred on the frame, highest opaque row from its top edge)}; INF = nothing opaque / unreadable

const STAND_PREFIXES := ["Idle", "Walk"]        # the stance a creature wears while it is thinking: its mark is read against these


## The highest opaque pixel of ONE frame, in texels: x = counted from the frame's centre (a centred sprite), y = from its top edge. (INF, INF) when the frame is empty or cannot be read.
static func _top_of_frame(sf: SpriteFrames, anim: StringName, i: int) -> Vector2:
	var cache: Dictionary = _top_cache.get(sf.get_instance_id(), {})
	var key := "%s#%d" % [anim, i]
	if cache.has(key):
		return cache[key]
	var v := Vector2(INF, INF)
	var tex: Texture2D = sf.get_frame_texture(anim, i)
	if tex != null:
		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			var found := false
			for y in img.get_height():
				for x in img.get_width():
					if img.get_pixel(x, y).a > 0.5:
						v = Vector2(float(y) - float(img.get_height()) * 0.5, float(y))
						found = true
						break
				if found:
					break
	cache[key] = v
	_top_cache[sf.get_instance_id()] = cache
	return v


## The highest opaque pixel over every frame of one animation (a step's nod, a breath's rise: the mark clears all of them).
static func _top_of_anim(sf: SpriteFrames, anim: StringName) -> Vector2:
	if sf == null or not sf.has_animation(anim):
		return Vector2(INF, INF)
	var cache: Dictionary = _top_cache.get(sf.get_instance_id(), {})
	var key := String(anim)
	if cache.has(key):
		return cache[key]
	var best := Vector2(INF, INF)
	for i in sf.get_frame_count(anim):
		var v := _top_of_frame(sf, anim, i)
		best = Vector2(minf(best.x, v.x), minf(best.y, v.y))
	cache = _top_cache.get(sf.get_instance_id(), {})
	cache[key] = best
	_top_cache[sf.get_instance_id()] = cache
	return best


## The animations a creature stands and walks in: "Idle" and every "Walk…" (art with neither: its first animation - Godot lists the names alphabetically).
static var _skylines: Dictionary = {}          # SpriteFrames instance id -> {"anim#frame": PackedVector2Array of (column, first opaque row), texels from the frame's centre}


const SOLID := 14                               # texels: a part of the body less deep or less wide than this (a raised claw, a finger) carries nothing


## Is the drawing at least SOLID texels across here? (an arm straight up is deep enough, and still only an arm)
static func _wide(img: Image, x: int, y: int) -> bool:
	var n := 1
	for way in [-1, 1]:
		var q: int = x + way
		while q >= 0 and q < img.get_width() and n < SOLID and img.get_pixel(q, y).a > 0.5:
			n += 1
			q += way
	return n >= SOLID


## The upper edge of the SOLID parts of the body in the frame `spr` is showing, one point a column, in texels from the frame's CENTRE (as drawn in the file, facing right). Empty when it cannot be read.
static func skyline(spr: AnimatedSprite2D) -> PackedVector2Array:
	var out := PackedVector2Array()
	if spr == null or spr.sprite_frames == null or not spr.sprite_frames.has_animation(spr.animation):
		return out
	var key := "%s#%d" % [spr.animation, spr.frame]
	var mine: Dictionary = _skylines.get_or_add(spr.sprite_frames.get_instance_id(), {})
	if mine.has(key):
		return mine[key]
	var tex: Texture2D = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	var img: Image = tex.get_image() if tex != null else null
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var mid := Vector2(img.get_width(), img.get_height()) * 0.5
		for x in img.get_width():
			var run := 0
			for y in img.get_height():
				run = run + 1 if img.get_pixel(x, y).a > 0.5 else 0
				if run >= SOLID and _wide(img, x, y - SOLID / 2):
					out.append(Vector2(x, y - (SOLID - 1 if run == SOLID else SOLID / 2)) - mid)
					break
	mine[key] = out
	return out


static func stance_animations(sf: SpriteFrames) -> Array:
	var out: Array = []
	if sf == null:
		return out
	var names: PackedStringArray = sf.get_animation_names()
	for a in names:
		for pre in STAND_PREFIXES:
			if String(a).begins_with(pre):
				out.append(a)
				break
	if out.is_empty() and not names.is_empty():
		out.append(names[0])
	return out


## The sprite's drawn TOP in its body's space (px; negative = above the origin): the highest opaque pixel over the frames it stands and walks in, through the sprite's own offset /
## centring / scale / position. INF when there is no art to read - the caller keeps the number it already had.
static func drawn_top(spr: AnimatedSprite2D) -> float:
	if spr == null or spr.sprite_frames == null:
		return INF
	var best := Vector2(INF, INF)
	for a in stance_animations(spr.sprite_frames):
		var v := _top_of_anim(spr.sprite_frames, a)
		best = Vector2(minf(best.x, v.x), minf(best.y, v.y))
	var t: float = best.x if spr.centered else best.y
	if not is_finite(t):
		return INF
	return spr.position.y + (spr.offset.y + t) * spr.scale.y


## Where the top of whatever `spr` is drawing RIGHT NOW sits, in WORLD px (INF when unreadable): a loop (an idle, a walk, a run) by its highest frame, so a bubble hung on it holds still
## through the step's bob; a one-shot (a kneel, a vault, a crouch-down) by the frame on screen, so the mark follows the head down.
static func drawn_top_world(spr: AnimatedSprite2D) -> float:
	if spr == null or spr.sprite_frames == null or not spr.sprite_frames.has_animation(spr.animation):
		return INF
	var sf: SpriteFrames = spr.sprite_frames
	var v: Vector2
	if sf.get_animation_loop(spr.animation):
		v = _top_of_anim(sf, spr.animation)
	else:
		v = _top_of_frame(sf, spr.animation, clampi(spr.frame, 0, maxi(0, sf.get_frame_count(spr.animation) - 1)))
	var t: float = v.x if spr.centered else v.y
	if not is_finite(t):
		return INF
	return spr.global_position.y + (spr.offset.y + t) * absf(spr.global_scale.y)


## Raise `spr` so its drawn feet sit where the player's do. Returns the lift applied (px, whole).
static func lift_sprite(body: Node, spr: AnimatedSprite2D) -> float:
	if body == null or spr == null:
		return 0.0
	var want: float = collision_bottom(body) - PLAYER_DRAWN_ABOVE_COLLISION
	var lift: float = roundf(drawn_bottom(spr) - want)
	if lift != 0.0:
		spr.position.y -= lift
	return lift
