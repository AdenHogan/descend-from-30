extends Node

# Headless test for WHERE A MARK HANGS (owner round 54b: "when enemies have a questionable mark above their heads, that ? is usually at the top of the screen, far from the head of those enemies";
# "text boxes when the player is speaking, they usually overlap the head of the player, they need to be nearly to the side of above the player in a way that doesn't obstruct the character").
# Nothing that hangs over a head may stand on a hand-set number: it stands on the head that is DRAWN (scripts/enemy_feet.gd `drawn_top` / `drawn_top_world`). This suite scans the art with its OWN
# loop and its own transform maths - not the helper's - so it can disagree with it:
#   * the helper, on synthetic art whose top row is known (offset, centring, scale, position, the stance animations only, an empty frame, no art);
#   * every creature that thinks (a Servant, a Deep, a Bloated and its half, a Seam, a Chimera) and a survivor: the mark's foot stands AiTell.GAP px over the highest pixel of its Idle / Walk art;
#   * the player: the drawn head is read off the overlay (Joe 80 px, the body's number is 59), each of the four's their own; the temporary sprite's agrees with the old number; a crouch and a kneel carry it down;
#   * the speech bubble: its foot is over the DRAWN head, it never touches the figure, it leans off to the side the figure is not facing, somebody else's line (the merchant's) stays centred;
#   * the hide prompt hangs where the bubble does.
#   godot --headless res://tests/marker_place_test.tscn

var failures: int = 0
const EnemyFeet := preload("res://scripts/enemy_feet.gd")
const KINDS := ["standard", "big", "crawler", "crawler_half", "flyer", "longarm", "overgrown", "rotten", "crawler_rotten"]
var _n: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== marker placement test ===")
	await get_tree().process_frame
	_test_measure()
	await _test_creatures()
	await _test_survivor()
	await _test_player()
	await _test_bubble()
	await _test_hide_prompt()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# --- the test's own reading of the art ---------------------------------------------------------------------------------------------------------------------------------------------

## The first opaque row (alpha > 0.5) of a frame's pixels, -1 for an empty one.
func _first_row(tex: Texture2D) -> int:
	var img: Image = tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		return -1
	if img.is_compressed():
		img.decompress()
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				return y
	return -1


## The WORLD y of the highest opaque pixel over every frame of `anims` of `spr`, through the sprite's real global transform (INF when there is none).
func _world_top(spr: AnimatedSprite2D, anims: Array) -> float:
	var best := INF
	for a in anims:
		for i in spr.sprite_frames.get_frame_count(a):
			var tex: Texture2D = spr.sprite_frames.get_frame_texture(a, i)
			var row := _first_row(tex)
			if row < 0:
				continue
			var local_y: float = spr.offset.y + float(row) - (float(tex.get_height()) * 0.5 if spr.centered else 0.0)
			best = minf(best, spr.global_position.y + local_y * spr.global_scale.y)
	return best


## The animations a creature stands and walks in, found with this test's own rule: Idle and every Walk..., else the first.
func _stance(spr: AnimatedSprite2D) -> Array:
	var out: Array = []
	var names: PackedStringArray = spr.sprite_frames.get_animation_names()
	for a in names:
		if String(a) == "Idle" or String(a).begins_with("Walk"):
			out.append(a)
	if out.is_empty() and not names.is_empty():
		out.append(names[0])
	return out


## A texture of `size` px square whose opaque pixels start at row `top` (everything above it clear).
func _art(size: int, top: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(top, size):
		for x in range(size):
			img.set_pixel(x, y, Color(1, 1, 1, 1))
	return ImageTexture.create_from_image(img)


func _sprite_with(anims: Dictionary) -> AnimatedSprite2D:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	for a in anims:
		sf.add_animation(a)
		sf.add_frame(a, anims[a])
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = sf
	return spr


# --- the helper on art whose top is known ------------------------------------------------------------------------------------------------------------------------------------------

func _test_measure() -> void:
	print("[THE MEASURE: the highest opaque pixel, through the sprite's own offset / centring / scale / position]")
	var s := _sprite_with({"Idle": _art(32, 10)})
	s.scale = Vector2(2, 2)
	check(is_equal_approx(EnemyFeet.drawn_top(s), (10.0 - 16.0) * 2.0), "centred, scale 2: row 10 of 32 is 12 px over the origin (%.1f)" % EnemyFeet.drawn_top(s))
	s.position = Vector2(0, -5)
	s.offset = Vector2(0, -4)
	s.scale = Vector2(3, 3)
	check(is_equal_approx(EnemyFeet.drawn_top(s), -5.0 + (-4.0 + (10.0 - 16.0)) * 3.0), "…with a position, an offset and scale 3 (%.1f)" % EnemyFeet.drawn_top(s))
	s.centered = false
	check(is_equal_approx(EnemyFeet.drawn_top(s), -5.0 + (-4.0 + 10.0) * 3.0), "…and not centred (%.1f)" % EnemyFeet.drawn_top(s))
	s.free()
	var w := _sprite_with({"Idle": _art(32, 10), "Walk": _art(32, 6), "Attack": _art(32, 0)})
	check(is_equal_approx(EnemyFeet.drawn_top(w), (6.0 - 16.0)), "the stance is Idle and Walk (a lunge's reach does not lift the mark): the highest of THEM, row 6 (%.1f)" % EnemyFeet.drawn_top(w))
	w.free()
	var f := _sprite_with({"Fly": _art(32, 12), "Zap": _art(32, 0)})        # (Godot lists animation names alphabetically: Fly comes first)
	check(is_equal_approx(EnemyFeet.drawn_top(f), (12.0 - 16.0)), "art with neither Idle nor Walk is read by its first animation (%.1f)" % EnemyFeet.drawn_top(f))
	f.free()
	var e := _sprite_with({"Idle": _art(32, 32)})
	check(not is_finite(EnemyFeet.drawn_top(e)), "an empty frame (nothing opaque) has no top - the caller keeps its own number")
	e.free()
	var none := AnimatedSprite2D.new()
	check(not is_finite(EnemyFeet.drawn_top(none)) and not is_finite(EnemyFeet.drawn_top(null)), "no art, no sprite: no top")
	none.free()
	var holder := Node2D.new()
	add_child(holder)
	var attached := Node2D.new()
	holder.add_child(attached)
	var blank := AnimatedSprite2D.new()
	var tell := AiTell.attach(attached, 70.0, blank)
	check(is_equal_approx(tell.position.y, -70.0), "a tell with no readable art keeps the old hand-set lift (70 over the origin: %.1f)" % tell.position.y)
	blank.free()
	holder.free()


# --- the creatures that think ---------------------------------------------------------------------------------------------------------------------------------------------------

func _test_creatures() -> void:
	print("[THE DEAD'S MARKS: the foot of the mark stands AiTell.GAP over the highest pixel of the creature's Idle / Walk art]")
	for kind in KINDS:
		var holder := Node2D.new()
		add_child(holder)
		var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
		holder.add_child(z)
		z.global_position = Vector2(300.0, 370.0 if kind == "standard" else 374.0)
		await _frames(3)
		var t = z.get("ai_tell")
		var spr: AnimatedSprite2D = z.get("animated_sprite")
		if t == null or spr == null:
			check(false, "%s carries a tell and a sprite" % kind)
			holder.free()
			await get_tree().process_frame
			continue
		t.show_mark("search")
		var top := _world_top(spr, _stance(spr))
		var gap: float = top - t.global_position.y
		check(is_finite(top) and absf(gap - AiTell.GAP) < 0.75,
			"%s: the mark's foot is %.1f px over the drawn head (wants %.1f; head at y %.1f, mark at y %.1f)" % [kind, gap, AiTell.GAP, top, t.global_position.y])
		check(gap > 0.0 and gap < 12.0, "%s: …close over the head, not up the wall (%.1f px)" % [kind, gap])
		# The head MOVES (a Seam hovers and wobbles ~30 px over its body; a blob pulses; a stair squashes): the mark rides it while it shows.
		z.set_physics_process(false)               # (held: a Seam's own hover would move the head again between the mark's step and this look)
		spr.position.y -= 25.0
		await get_tree().process_frame
		await get_tree().process_frame             # (the mark follows in its own process step, which runs AFTER the signal this test resumes on)
		var top2 := _world_top(spr, _stance(spr))
		var gap2: float = top2 - t.global_position.y
		check(is_finite(top2) and absf(gap2 - AiTell.GAP) < 0.75,
			"%s: …and follows it when the sprite is lifted 25 px (%.1f px over the head, wants %.1f)" % [kind, gap2, AiTell.GAP])
		holder.free()
		await get_tree().process_frame


func _test_survivor() -> void:
	print("[A SURVIVOR'S MARK: the same]")
	var holder := Node2D.new()
	add_child(holder)
	var key := "marks:%d" % _n
	_n += 1
	var rec := {"key": key, "role": "hider", "floor": 12, "apt": "", "look": 3, "weapon": "", "ammo": 0, "gift": "", "gift_n": 0,
		"hp": 3, "max_hp": 3, "dead": false, "x": -1.0, "post": 300.0, "post_kind": "", "spot": 0.5, "met": 0, "aided": false,
		"calm": false, "gave": false, "quest": ""}
	WorldState.survivors[key] = rec
	var s: Survivor = Survivor.spawn(holder, rec, Survivor.FEET_CORRIDOR, 300.0)
	await _frames(3)
	s.tell.show_mark("alert")
	var top := _world_top(s.animated_sprite, _stance(s.animated_sprite))
	var gap: float = top - s.tell.global_position.y
	check(is_finite(top) and absf(gap - AiTell.GAP) < 0.75, "a survivor's mark's foot is %.1f px over the drawn head (wants %.1f)" % [gap, AiTell.GAP])
	WorldState.survivors.erase(key)
	holder.free()
	await get_tree().process_frame


# --- the player's drawn head -----------------------------------------------------------------------------------------------------------------------------------------------------

func _player(who: String) -> Node:
	PlayerRig.use_character_art = false
	PlayerRig.hand_drawn_joe = true
	PlayerRig.hand_drawn_cast = true
	var p = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	PlayerRig.apply(p, p.get_node("AnimatedSprite2D"), who)          # ("" = nobody the game has drawings of: the temporary sprite)
	p.set_physics_process(false)             # (held where it is: a bare player has no floor)
	p.global_position = Vector2(576.0, 386.0)
	return p


func _test_player() -> void:
	print("[THE PLAYER'S DRAWN HEAD: read off the sprite that is on screen]")
	for who in ["blond_woman", "dark_woman", "bald_man"]:
		var q = _player(who)
		await _frames(3)
		var o: HandDrawnOverlay = q.get_node_or_null("HandDrawnOverlay")
		check(o != null and o.visible and o.who == PlayerRig.key_for(who), "%s is drawn by their own overlay" % PlayerRig.key_for(who))
		if o != null:
			var top: float = q.drawn_head_top_position().y
			var art := _world_top(o, [o.animation])
			check(absf(top - art) < 0.75 and q.feet_position().y - top > 66.0, "…and the drawn head is the highest pixel of it (%.1f; a scan says %.1f; %.0f px over the floor)" % [top, art, q.feet_position().y - top])
		q.free()
		await get_tree().process_frame
	var p = _player("blond_man")
	await _frames(3)
	var ov: HandDrawnOverlay = p.get_node_or_null("HandDrawnOverlay")
	check(ov != null and ov.visible, "Joe is drawn by his overlay")
	if ov == null:
		p.free()
		return
	var drawn: Vector2 = p.drawn_head_top_position()
	var scan := _world_top(ov, [ov.animation])
	check(absf(drawn.y - scan) < 0.75, "his drawn head is where the art's own highest pixel is (%.1f; a scan of the idle strip says %.1f)" % [drawn.y, scan])
	var body: Vector2 = p.head_top_position()
	check(body.y - drawn.y > 15.0, "…20 px over the body's number (drawn %.1f, body %.1f): a bubble hung on the body's covered his face" % [drawn.y, body.y])
	check(absf(drawn.x - p.global_position.x) < 4.0, "…over him, not beside him (x %.1f, he stands at %.1f)" % [drawn.x, p.global_position.x])
	var stand := drawn.y
	ov.set_pose(&"crouch_idle", 5.0)
	await _frames(3)
	var crouch: float = p.drawn_head_top_position().y
	check(crouch - stand > 15.0, "crouched, the head comes down with him (%.1f -> %.1f)" % [stand, crouch])
	ov.set_pose(&"pack_kneel", 5.0, 0.0)
	await _frames(3)
	var up: float = p.drawn_head_top_position().y
	ov.set_pose(&"pack_kneel", 5.0, 1.0)
	await _frames(3)
	var down: float = p.drawn_head_top_position().y
	check(down - up > 8.0, "a one-shot clip is read by the frame on screen: the kneel's end is lower than its start (%.1f -> %.1f)" % [up, down])
	ov.set_pose(&"", 0.0)
	var anim_sprite: AnimatedSprite2D = p.get_node("AnimatedSprite2D")
	anim_sprite.flip_h = false
	check(p.facing_sign() == 1.0, "facing right is +1")
	anim_sprite.flip_h = true
	check(p.facing_sign() == -1.0, "facing left is -1")
	p.free()
	await get_tree().process_frame
	var t = _player("")
	await _frames(3)
	var drawn_t: float = t.drawn_head_top_position().y
	var body_t: float = t.head_top_position().y
	check(absf(drawn_t - body_t) < 4.0, "the temporary sprite's drawn head agrees with the number it was measured on (drawn %.1f, body %.1f)" % [drawn_t, body_t])
	t.free()
	await get_tree().process_frame


# --- the speech bubble --------------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_bubble() -> void:
	print("[THE BUBBLE: over the drawn head, clear of the figure, leaning off the side he is not facing]")
	var p = _player("blond_man")
	await _frames(3)
	var spr: AnimatedSprite2D = p.get_node("AnimatedSprite2D")
	var line := "This is a line long enough to wrap across a couple of rows of the bubble"
	for facing in [1.0, -1.0]:
		spr.flip_h = facing < 0.0
		HUD.show_dialogue(line, "", true)
		await _frames(2)
		HUD._position_dialogue()
		var rect: Rect2 = HUD.dialogue_panel.get_global_rect()
		var head: Vector2 = get_viewport().get_canvas_transform() * p.drawn_head_top_position()
		var feet: Vector2 = get_viewport().get_canvas_transform() * p.feet_position()
		var word := "right" if facing > 0.0 else "left"
		check(rect.end.y <= head.y - HUD.BUBBLE_HEAD_GAP - HUD.BUBBLE_TAIL_H + 0.5,
			"facing %s: the bubble's foot (%.0f) is over the drawn head (%.0f) with room for its tail" % [word, rect.end.y, head.y])
		var figure := Rect2(head.x - 14.0, head.y, 28.0, feet.y - head.y)
		check(not rect.intersects(figure), "facing %s: …and it touches no part of the figure (%s against %s)" % [word, str(rect), str(figure)])
		var centre: float = rect.position.x + rect.size.x * 0.5
		check((centre - head.x) * facing < -rect.size.x * 0.2,
			"facing %s: …leaning off to the other side (centre %.0f, head %.0f)" % [word, centre, head.x])
		check(HUD.dialogue_tail.visible and head.x > rect.position.x + 14.0 and head.x < rect.end.x - 14.0,
			"facing %s: …its tail still points down at the head from inside the box" % word)
	# the merchant's line (somebody else's) hangs where it always did: centred on them, no lean
	var at := Vector2(576.0, 386.0)
	HUD.show_dialogue("Somebody else speaking", "", true, 5.0, at)
	await _frames(2)
	HUD._position_dialogue()
	var rect2: Rect2 = HUD.dialogue_panel.get_global_rect()
	var tip: Vector2 = get_viewport().get_canvas_transform() * (at + Vector2(0, HUD.SPEAKER_HEAD_DY))
	check(absf(rect2.position.x + rect2.size.x * 0.5 - tip.x) < 1.0, "somebody else's line stays centred over them (centre %.1f, over %.1f)" % [rect2.position.x + rect2.size.x * 0.5, tip.x])
	HUD.hide_dialogue()
	p.free()
	await get_tree().process_frame


# --- the hide prompt --------------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_hide_prompt() -> void:
	print("[THE HIDE PROMPT: hangs over the drawn head, like the bubble]")
	var p = _player("blond_man")
	await _frames(3)
	var spot := StealthSpot.new()
	check(spot._over_head(p) == p.drawn_head_top_position(), "the pill's anchor is the drawn head (%s)" % str(spot._over_head(p)))
	check(spot._over_head(p).y < p.head_top_position().y - 15.0, "…not the body's number 59 px over the feet")
	# The HUD keeps a pill's anchor within PROMPT_MAX_RISE of the top of the head: read off the BODY's number it pulled a pill held for Joe 21 px down onto his face
	# (stealth_test caught it on a seed whose character was Joe). Through the real HUD: the pill's foot stands one gap over the drawn head.
	var cam := Camera2D.new()                                     # (a bare player has no camera: the world scenes bring theirs)
	cam.zoom = Vector2(3.3, 3.3)
	add_child(cam)
	cam.global_position = p.global_position + Vector2(0.0, -20.0)
	cam.make_current()
	await _frames(2)
	check(get_viewport().get_camera_2d() == cam, "(the fixture has a camera for the pill to be laid against)")
	HUD.show_world_prompt(spot, "Wardrobe   [E] Hide", spot._over_head(p))
	HUD._update_world_prompt()
	var pill := HUD.world_prompt_panel(spot)
	if cam != null and pill != null:
		var head_s: Vector2 = (p.drawn_head_top_position() - cam.get_screen_center_position()) * cam.zoom + Vector2(HUD.SCREEN_W, HUD.SCREEN_H) / 2.0
		var gap: float = head_s.y - (pill.position.y + pill.size.y)
		check(pill.visible and absf(gap - HUD.WORLD_PROMPT_GAP) <= 1.5, "…and the HUD hangs it there, not dragged down onto the face (the pill's foot is %.1f px over the head, wants %.1f)" % [gap, HUD.WORLD_PROMPT_GAP])
	HUD.hide_world_prompt(spot)
	cam.free()
	spot.free()
	p.free()
	await get_tree().process_frame
