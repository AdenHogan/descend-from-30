extends Node

# Autoload: seamless balcony descent (THREE_RUN_ARC balcony route), modeled on
# StairPan but vertical between two apartments:
#
#   * The apartment BELOW is built as a PASSIVE room.tscn backdrop (modules +
#     balcony art, no player/door/loot/enemies — room.gd passive mode) and
#     placed exactly ONE FLOOR down (STACK_OFFSET), so 2501 sits DIRECTLY above
#     2401 with the two contiguous — no grey void between them.
#   * The room camera rides the Player, so moving the player pans the view: over
#     the rail, down the rope (shimmy) or a fast fall, and off the lower balcony
#     onto its corridor line — the exact frame the fresh room.tscn "balcony"
#     spawn loads into, so the commit (change_scene) is invisible.
#   * THE SHRED: while the player passes the wall BETWEEN the two balconies they
#     must go BEHIND the scene, not in front of it. A band-discard shader clips
#     every pixel of the sprite between the two red lines (SHRED_TOP world Y down
#     to SHRED_BOTTOM), so they vanish behind the building wall and re-emerge at
#     the balcony below. No z tricks (StairPan proved those pop wrong).
#   * If anything is missing, callers fall back to the plain fade — a descent
#     must never soft-lock.

const ENABLED := true
# ONE apartment down: the room's visible interior is 160px tall (tilemap y
# 207..367, measured), so the lower apartment sits DIRECTLY beneath the upper one
# with the two contiguous — no grey seam. Nudge if a hairline shows.
const STACK_OFFSET := 160.0
# The balcony's own geometry (scripts/balcony_geo.gd — owner round 14: a loggia behind the back wall,
# its floor at the wall/floor seam; "the transition slice to go down to the floor below needs to be
# higher too"). All player ORIGINS here = a feet line − the player's feet offset.
const BalconyGeo = preload("res://scripts/balcony_geo.gd")
const PLANE_Y := BalconyGeo.FEET - BalconyGeo.PLAYER_FEET_OFF          # out on the balcony
const RAIL_Y := BalconyGeo.RAIL_TOP_Y - BalconyGeo.PLAYER_FEET_OFF     # up on the handrail
# THE SLICE (world Y). Over the rail the player is OUTSIDE the building: the sprite is clipped between
# the two lines — from the upper handrail (so they sink behind the railing as they climb down) to the
# lower balcony's LINTEL (so they come back into view at the top of the lower doorway, outside its
# railing) — and hops over the lower rail onto that balcony. Between the two lines is the rail, the
# balcony slab, the wall between the floors: nothing of the climber shows. Armed only AFTER the rail
# hop, so the player is never hidden while still on the balcony.
const SHRED_TOP := BalconyGeo.RAIL_TOP_Y                     # = 288
const SHRED_BOTTOM := STACK_OFFSET + BalconyGeo.LINTEL_Y     # = 404
const RAIL_HOP_TIME := 0.45
const ROPE_TIME := 1.6         # shimmying down one floor on a rope
const JUMP_TIME := 0.6         # a fall is fast
const OVER_RAIL_TIME := 0.35   # over the lower balcony's rail, onto its floor
const LAND_TIME := 0.3
const ModuleGeo = preload("res://scripts/module_geo.gd")
const LEFT_WALL_X := float(ModuleGeo.LEFT_WALL_X)
const MODULE_WIDTH := float(ModuleGeo.WIDTH)
# The apartment interior band (matches room.gd ROOM_BAND_*): the live room locks
# the camera to this; the descent extends the bottom by one floor.
const ROOM_BAND_TOP := 215.0   # == room.ROOM_BAND_TOP (checked by apartment_window_test)
const ROOM_BAND_H := 160.0

# THE JUMP, DRAWN (round 54a; the owner, after the banister vault: "That fall animation and drop down, can you implement it into the balcony drop too. We'll fit rope animations in another time"). A JUMP (no rope) is played by
# Joe's own drawings - the ones the banister vault wears (assets/players/joe_v2/clips.json) - in place of the hop onto the handrail and the plain slide: he steps up to the railing on his back-view walk (JUMP_STEP_POSE, its own
# clock), hauls himself onto and over it (JUMP_UP_POSE, scrubbed over JUMP_CLIMB_TIME with the BODY still: the strip's cells carry the rise, so moving the body as well would count it twice) and drops behind it (JUMP_OVER_POSE,
# scrubbed from the let-go to `jump_swap_y()`, the body y at which the upright figure he falls as lies wholly behind the railing: from there the slice hides him and he is the plain idle). The touchdown on the floor below
# is his landing: the fall onto his backside (JUMP_FALL_POSE) when the jump's injury is applied - every real jump - or the squat (JUMP_LAND_POSE) when it is not (god mode), the injury and its red flash landing on the
# first frame of it. All of it unmirrored (a balcony has no side to be on). THE ROPE IS UNTOUCHED (the owner: rope animations another time): a roped descent, and a jump by anyone without these drawings (another
# character; Joe with his clips off), keep the hop and the slide below exactly as they were. Own constants, not the stairs' (CLAUDE.md: split, don't share).
const JUMP_STEP_POSE := "walk_up"        # the step to the railing: his back-view walk, on its own clock
const JUMP_UP_POSE := "vault_up"         # the climb (9 frames, scrubbed over JUMP_CLIMB_TIME)
const JUMP_OVER_POSE := "vault_over"     # the drop behind the railing (5 frames, scrubbed from the let-go to `jump_swap_y()`)
const JUMP_LAND_POSE := "vault_land"     # the touchdown of a jump that does not hurt: the squat (9 frames)
const JUMP_FALL_POSE := "vault_fall"     # the touchdown of a jump that hurts: onto his backside, then up (9 frames)
const JUMP_STEP_TIME := 0.25
const JUMP_CLIMB_TIME := 0.56            # one pass of the climb's strip at the pace it was drawn at (9 frames at 16 fps)
const JUMP_FALL_TIME := 1.2              # the backside landing: its strip's own pace (0.56 s) is too quick to read a fall, a sit and a getting up (the stairs' pace)
const JUMP_SQUAT_TIME := 0.56            # the squat, at the pace it was drawn at
const JUMP_POSE_TTL := 0.5               # how long the overlay keeps a drawing nobody has asked for again (each beat asks on every frame of it)
const JUMP_CLIMB_FEET := 315.0           # the feet line he climbs from: a step in front of the railing's foot (EDGE_Y 310)
const JUMP_CLIMB_SCALE := 0.70           # his size there (the room's perspective: (315 - 224) / 129 = 0.705)
const JUMP_UPRIGHT_TOP := 48.0           # world px, at scale 1, from the body's origin up to the crown of his upright idle (the stairs' VAULT_UPRIGHT_TOP: stair_transition_test measures it on the live overlay)
const JUMP_GRAVITY := 2.0 * STACK_OFFSET / (JUMP_TIME * JUMP_TIME)    # the drop falls as fast as the old slide did (a quad ease-in over one floor in JUMP_TIME): 889 px/s²
# THE THUD (round 54a; the owner, asked whether the balcony fall should be heard like the banister vault's: "A thud yes"): the very sound the vault's touchdown makes (`StairPan._vault_land` - one of these five plank
# impacts, on the SFX bus, at the body), played as the injury lands. EVERY jump makes it - drawn or not, whoever jumps - and a rope does not. No stealth NOISE goes with it: the vault emits one the dead can hear
# (`WorldState.emit_noise`) and this pan never has - whether a balcony fall should be heard by them is a gameplay call the owner has not made.
const JUMP_THUDS := [
	preload("res://assets/audio/impacts/impactPlank_medium_000.ogg"),
	preload("res://assets/audio/impacts/impactPlank_medium_001.ogg"),
	preload("res://assets/audio/impacts/impactPlank_medium_002.ogg"),
	preload("res://assets/audio/impacts/impactPlank_medium_003.ogg"),
	preload("res://assets/audio/impacts/impactPlank_medium_004.ogg"),
]

const SHRED_SHADER := """
shader_type canvas_item;
uniform float band_top = -999999.0;
uniform float band_bottom = 999999.0;
varying float wy;
void vertex() { wy = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y; }
void fragment() { if (wy > band_top && wy < band_bottom) discard; }
"""

var panning := false
# The room the running pan belongs to — if it's torn down mid-pan (quit / load), the awaits never
# resume; can_pan() clears the stuck flag rather than fade every later descent (see StairPan).
var _pan_owner: Node = null

# PREFETCH: the lower apartment is built the instant the player steps ONTO the
# balcony (enter_balcony_plane), NOT when they commit to the drop — so the floor
# below is already visible under them "in motion" while they decide, and is
# torn down if they step back inside. pan_down reuses whatever prefetch built.
var _pref_lower: Node = null
var _pref_facade: ColorRect = null
var _pref_apartment := ""


func can_pan() -> bool:
	if panning and not is_instance_valid(_pan_owner):
		panning = false
	if not ENABLED or panning:
		return false
	var scene = get_tree().current_scene
	if scene == null or scene.scene_file_path != "res://scenes/room.tscn":
		return false
	return get_tree().get_first_node_in_group("player") != null


func _in_room() -> bool:
	var scene = get_tree().current_scene
	return scene != null and scene.scene_file_path == "res://scenes/room.tscn"


func prefetch(target_apartment: String, _slot: int) -> void:
	# Build (or re-use) the apartment ONE FLOOR down as a passive backdrop the
	# moment the player is out on the balcony, so the descent is already "in
	# motion" and the floor below is loaded before they commit — not popped in
	# on landing. Idempotent for the same target; called every plane refresh.
	if not ENABLED or target_apartment == "":
		return
	if _pref_apartment == target_apartment and is_instance_valid(_pref_lower):
		return
	clear_prefetch()
	if not _in_room():
		return
	var scene = get_tree().current_scene
	_pref_apartment = target_apartment

	# Fill any residual void with the building exterior, behind everything.
	_pref_facade = ColorRect.new()
	_pref_facade.color = Color(0.38, 0.37, 0.34)
	_pref_facade.position = Vector2(-120, -120)
	_pref_facade.size = Vector2(1320, STACK_OFFSET + 900)
	_pref_facade.z_index = -20
	scene.add_child(_pref_facade)

	# The lower apartment, ONE FLOOR down — directly beneath, contiguous.
	_pref_lower = load("res://scenes/room.tscn").instantiate()
	_pref_lower.passive = true
	_pref_lower.setup_apartment = target_apartment
	_pref_lower.position = Vector2(0, STACK_OFFSET)
	scene.add_child(_pref_lower)


func clear_prefetch() -> void:
	# The player stepped back inside without descending — deload the floor below.
	if is_instance_valid(_pref_lower):
		_pref_lower.queue_free()
	if is_instance_valid(_pref_facade):
		_pref_facade.queue_free()
	_pref_lower = null
	_pref_facade = null
	_pref_apartment = ""


## Whether a jump is drawn by Joe's own clips (round 54a): his overlay is on the body and carries the step, the climb and the drop. Anyone else - another character, or Joe with his clips off - keeps the hop and the slide.
static func jump_drawn(sprite: Node) -> bool:
	var o = PlayerRig.overlay_of(sprite)
	if o == null or o.sprite_frames == null:
		return false
	for pose in [JUMP_STEP_POSE, JUMP_UP_POSE, JUMP_OVER_POSE]:
		if not o.sprite_frames.has_animation(pose):
			return false
	return true


## The drawing the touchdown plays (round 54a): the fall onto his backside when the jump's injury is applied and his overlay carries it, else the squat when it carries that, else "" - no landing drawing, the touchdown the pan always had.
static func jump_land_pose(sprite: Node, hurts: bool) -> String:
	var o = PlayerRig.overlay_of(sprite)
	if o == null or o.sprite_frames == null:
		return ""
	if hurts and o.sprite_frames.has_animation(JUMP_FALL_POSE):
		return JUMP_FALL_POSE
	if o.sprite_frames.has_animation(JUMP_LAND_POSE):
		return JUMP_LAND_POSE
	return ""


## The body y (world) from which the drop's drawing is over (round 54a): the first y at which his upright idle, drawn on the body's origin at his climbing size, lies wholly below the railing's top line - inside the hidden band.
static func jump_swap_y() -> float:
	return SHRED_TOP + JUMP_UPRIGHT_TOP * JUMP_CLIMB_SCALE


## Whether the jump's injury is applied at touchdown (round 54a; the pan's own rule since the rope's slip): a pending injury, outside god mode.
static func jump_hurts() -> bool:
	return WorldState.balcony_pending_injury > 0 and not WorldState.god_mode


func pan_down(target_apartment: String, slot: int, roped: bool) -> void:
	# WorldState has ALREADY flipped to the target floor/apartment
	# (descend_from_balcony) — this is pure presentation; the commit reloads
	# room.tscn, whose "balcony" spawn matches the pan's final framing.
	panning = true
	var tree = get_tree()
	var scene = tree.current_scene
	_pan_owner = scene
	var player = tree.get_first_node_in_group("player") as Node2D
	var sprite = player.get_node_or_null("AnimatedSprite2D")

	# Re-use the backdrop prefetch already built when the player stepped onto the
	# balcony; only build now if the prefetch is missing (fell out of sync).
	if not (_pref_apartment == target_apartment and is_instance_valid(_pref_lower)):
		clear_prefetch()
		var lower = load("res://scenes/room.tscn").instantiate()
		lower.passive = true
		lower.setup_apartment = target_apartment
		lower.position = Vector2(0, STACK_OFFSET)
		scene.add_child(lower)

		var facade := ColorRect.new()
		facade.color = Color(0.38, 0.37, 0.34)
		facade.position = Vector2(-120, -120)
		facade.size = Vector2(1320, STACK_OFFSET + 900)
		facade.z_index = -20
		scene.add_child(facade)
	# The prefetch nodes belong to this scene and are freed with it on commit.
	_pref_lower = null
	_pref_facade = null
	_pref_apartment = ""

	var x := LEFT_WALL_X + slot * MODULE_WIDTH + BalconyGeo.CENTER_DX
	var shred := _shred_material()

	# The lashed rope, tied at the upper rail, hanging outside the building down past the lower
	# balcony's rail — clipped by the same slice as the climber, so it shows over the upper rail and
	# again in the lower doorway, never across the wall between.
	if roped:
		var rope := Line2D.new()
		rope.width = 1.0
		rope.default_color = Color(0.76, 0.64, 0.38)
		rope.add_point(Vector2(x + 5.0, BalconyGeo.RAIL_TOP_Y - 1.0))
		rope.add_point(Vector2(x + 5.0, STACK_OFFSET + BalconyGeo.EDGE_Y))
		rope.material = shred
		scene.add_child(rope)

	player.set("is_cutscene", true)

	# Open the camera for the descent: the live room locked it to the UPPER
	# apartment (room._frame_camera), which would clamp the view and leave the
	# player behind as they drop. Keep the horizontal wall limits (no grey beside
	# the apartment) and the upper ceiling as the top (no grey above), but extend
	# the bottom one whole floor so the camera rides the player down into the
	# lower apartment. The arrival scene re-locks to the lower apartment.
	var cam = player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		var view_h: float = 648.0 / maxf(cam.zoom.y, 0.01)
		cam.limit_top = int(ROOM_BAND_TOP)
		cam.limit_bottom = int(ROOM_BAND_TOP + STACK_OFFSET + ROOM_BAND_H + view_h)
		cam.limit_smoothed = false

	# (1) Back to the far edge and up onto the handrail (still fully visible, in front) — drawn a
	# touch smaller again, the rail is further back than the balcony line.
	var depth := player.has_method("_set_plane_depth")
	# A JUMP by a Joe who has his drawings (JUMP_* above): his step to the railing and his climb over it in place of the hop. A rope never is.
	var drawn: bool = not roped and jump_drawn(sprite)
	if drawn:
		if not await _jump_climb(player, sprite, scene, x, depth):
			panning = false
			return
	else:
		var hop = scene.create_tween().set_parallel(true)
		hop.tween_property(player, "global_position", Vector2(x, RAIL_Y), RAIL_HOP_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if depth:
			hop.tween_method(player._set_plane_depth, BalconyGeo.SCALE, BalconyGeo.RAIL_SCALE, RAIL_HOP_TIME)
		await hop.finished
		if not is_instance_valid(player):
			panning = false
			return

	# THE SLICE (armed now, up on the rail): everything of the sprite between the two lines is
	# discarded, so going down the outside they sink behind the railing and come back into view in
	# the lower doorway — never hidden while still standing on the balcony.
	if sprite != null:
		sprite.material = shred
		PlayerRig.sync_material(sprite)       # the hand-drawn Joe is cut too, on this frame (it is what is drawn; the sprite it hides carries the material alone)

	# (2) Down the outside of the building — a rope shimmy, or gravity when jumping — to the lower
	# balcony's handrail.
	var low_rail := Vector2(x, STACK_OFFSET + RAIL_Y)
	if drawn:
		if not await _jump_drop(player, sprite, scene, low_rail.y, depth):
			panning = false
			return
	else:
		var slide = scene.create_tween()
		if roped:
			slide.tween_property(player, "global_position", low_rail, ROPE_TIME).set_trans(Tween.TRANS_LINEAR)
		else:
			slide.tween_property(player, "global_position", low_rail, JUMP_TIME) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await slide.finished
		if not is_instance_valid(player):
			panning = false
			return
	# (2b) Over that rail and down onto the lower balcony's floor (in front of its railing again).
	var over = scene.create_tween().set_parallel(true)
	over.tween_property(player, "global_position", Vector2(x, STACK_OFFSET + PLANE_Y), OVER_RAIL_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if depth:
		over.tween_method(player._set_plane_depth, BalconyGeo.RAIL_SCALE, BalconyGeo.SCALE, OVER_RAIL_TIME)
	await over.finished
	if not is_instance_valid(player):
		panning = false
		return

	# (3) Land ON the lower balcony's plane (the slide already brought us here) and
	# settle the camera onto the lower apartment's locked framing — the exact
	# frame the fresh room re-locks to (room._frame_camera), so the held-frame
	# hand-off is seamless. The player stays out on the plane; the arrival scene
	# puts its player on the same plane (arrive_on_balcony_plane).
	var settle: Tween = null
	if cam != null:
		var view_h: float = 648.0 / maxf(cam.zoom.y, 0.01)
		var lock_center: float = ROOM_BAND_TOP + STACK_OFFSET + view_h / 2.0
		settle = scene.create_tween()
		settle.tween_property(cam, "position:y", lock_center - player.global_position.y, LAND_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# A drawn jump lands on his own drawing (JUMP_FALL_POSE when the injury is applied, JUMP_LAND_POSE when it is not): the injury and its flash land with the first frame of it, the
	# camera settles under it (`_jump_land`). Whoever has no landing drawing - and every rope - keeps the touchdown below.
	var land_pose: String = jump_land_pose(sprite, jump_hurts()) if drawn else ""
	if land_pose != "":
		if not await _jump_land(player, sprite, scene, settle, land_pose):
			panning = false
			return
	else:
		if settle != null:
			await settle.finished

		# A jump thuds as it lands, whoever jumped and however it is drawn (a rope does not): with the injury and its flash, the moment the body is down.
		if not roped:
			_jump_thud(player)
		# THE INJURY LANDS HERE — at touchdown, synced with the hurt flare, so the HP
		# and portrait drop exactly as the body hits (not early during the fall). We
		# flash the OLD player red too, so it's already in the held frame and the red
		# is continuous when the fresh (also-flashed) player is revealed.
		if WorldState.balcony_pending_injury > 0 and not WorldState.god_mode:
			player.take_damage(WorldState.balcony_pending_injury)
			if player.has_method("flash_hurt"):
				player.flash_hurt()
			WorldState.balcony_arrival_hurt = true
			WorldState.balcony_pending_injury = 0
	await _drawn()   # make sure the final pose/flare is on screen

	# HOLD THE LAST FRAME across the scene swap. change_scene_to_file frees the
	# old scene and instantiates the new one on the next idle frame, and that gap
	# renders one blank (grey) frame — the "flash" on arrival. We snapshot the
	# final pan frame (the lower apartment, framed exactly as the fresh room will
	# re-lock it) and hold it over the swap, dropping it only once the new scene
	# has rendered its first framed frame. No fade, no cut — just no blank.
	var cover := _hold_last_frame(scene)
	panning = false
	tree.change_scene_to_file("res://scenes/room.tscn")
	if cover != null:
		# Let the new scene build (_ready frames + locks its camera), then force
		# the fresh camera to its final position and paint a frame before reveal —
		# so there is no half-framed frame under the cover.
		await tree.process_frame
		await tree.process_frame
		var np = tree.get_first_node_in_group("player")
		if np != null:
			var ncam = np.get_node_or_null("Camera2D") as Camera2D
			if ncam != null:
				ncam.reset_smoothing()
				ncam.force_update_scroll()
		await _drawn()
		cover.queue_free()


## THE JUMP'S STEP AND CLIMB (round 54a): he faces the railing on his back-view walk, steps up to its foot (the feet line `JUMP_CLIMB_FEET`, a touch smaller as the room's perspective has it) and hauls himself onto and over it. The strip
## is scrubbed by time, an exact fraction on every frame; the body stays on its feet line for it, and the slice is NOT armed yet (his legs are below the railing's top line for the first half of it). False when the player was freed meanwhile.
func _jump_climb(player: Node2D, sprite: Node, scene: Node, x: float, depth: bool) -> bool:
	sprite.flip_h = false                                                  # (a balcony has no side to be on: the strips are drawn facing right, and the fresh Joe the scene swap brings is unmirrored too)
	PlayerRig.set_pose(sprite, JUMP_STEP_POSE, 3.0, -1.0)                  # his back-view walk, on its own clock
	var step := scene.create_tween().set_parallel(true)
	step.tween_property(player, "global_position", Vector2(x, JUMP_CLIMB_FEET - BalconyGeo.PLAYER_FEET_OFF), JUMP_STEP_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if depth:
		step.tween_method(player._set_plane_depth, BalconyGeo.SCALE, JUMP_CLIMB_SCALE, JUMP_STEP_TIME)
	await step.finished
	if not is_instance_valid(player):
		return false
	_jump_pose(0.0, sprite, JUMP_UP_POSE)
	var up := scene.create_tween()
	up.tween_method(_jump_pose.bind(sprite, JUMP_UP_POSE), 0.0, 1.0, JUMP_CLIMB_TIME)
	await up.finished
	return is_instance_valid(player)


## THE JUMP'S DROP (round 54a): gravity from where the climb let go to the lower balcony's handrail (the old slide's own pace, `JUMP_GRAVITY`), his drop drawing scrubbed for the stretch of it that can be seen - the slice (armed by now) takes
## every pixel below the railing's top line, and the moment he is wholly behind it (`jump_swap_y`) he is the upright idle he lands as. His size settles to the handrail's on the way, hidden, so the hop onto the floor below starts
## from where the old one did. False when the player was freed meanwhile.
func _jump_drop(player: Node2D, sprite: Node, scene: Node, low_y: float, depth: bool) -> bool:
	var top_y: float = player.global_position.y
	var t_land: float = sqrt(2.0 * maxf(low_y - top_y, 1.0) / JUMP_GRAVITY)
	var t_swap: float = minf(sqrt(2.0 * maxf(jump_swap_y() - top_y, 1.0) / JUMP_GRAVITY), t_land)
	var fall := scene.create_tween().set_parallel(true)
	fall.tween_property(player, "global_position:y", low_y, t_land).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if depth:
		fall.tween_method(player._set_plane_depth, JUMP_CLIMB_SCALE, BalconyGeo.RAIL_SCALE, t_land)
	_jump_drop_pose(0.0, sprite)
	fall.tween_method(_jump_drop_pose.bind(sprite), 0.0, 1.0, t_swap)
	await fall.finished
	return is_instance_valid(player)


## THE JUMP'S TOUCHDOWN (round 54a): the injury and its red flash land with the first frame of his landing drawing - the HP, the portrait and the figure agree, as the old touchdown's did - the drawing is scrubbed over its own
## time and the camera settles under it. He ends standing (its last frame is the idle's own), so the held frame and the fresh Joe the scene swap brings are the same figure; and the fresh Joe is NOT flashed again
## (`balcony_arrival_hurt` stays false: the flash was the drawing's, and it has worn off by the end of it). False when the player was freed meanwhile.
func _jump_land(player: Node2D, sprite: Node, scene: Node, settle: Tween, land_pose: String) -> bool:
	if jump_hurts():
		player.take_damage(WorldState.balcony_pending_injury)
		if player.has_method("flash_hurt"):
			player.flash_hurt()
		WorldState.balcony_pending_injury = 0
	_jump_thud(player)                                                     # (the vault's own thud, on the frame the body touches down - as the injury is)
	WorldState.balcony_arrival_hurt = false
	_jump_pose(0.0, sprite, land_pose)
	var land := scene.create_tween()
	land.tween_method(_jump_pose.bind(sprite, land_pose), 0.0, 1.0, JUMP_FALL_TIME if land_pose == JUMP_FALL_POSE else JUMP_SQUAT_TIME)
	await land.finished
	if not is_instance_valid(player):
		return false
	if settle != null and settle.is_running():
		await settle.finished
		if not is_instance_valid(player):
			return false
	_jump_idle(sprite)
	return true


## THE JUMP'S THUD (round 54a): one of the vault's five plank impacts, a one-shot at the body on the SFX bus (the Master bus if a layout has none), put on the player's own parent so it dies with the scene when the swap comes
## (the landing lasts longer than the sound, so it has finished by then). Nothing is heard by the dead: no `emit_noise` (see `JUMP_THUDS`).
func _jump_thud(player: Node2D) -> void:
	if player == null or not is_instance_valid(player) or player.get_parent() == null:
		return
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = JUMP_THUDS[randi() % JUMP_THUDS.size()]
	sfx.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	player.get_parent().add_child(sfx)
	sfx.global_position = player.global_position
	sfx.finished.connect(sfx.queue_free)
	sfx.play()


## Ask the overlay for one of the jump's drawings at the fraction `f` of its strip. A tween's method: it asks on every frame of its beat, so the pose never lapses and nothing plays on its own clock.
func _jump_pose(f: float, sprite, pose: String) -> void:
	if sprite != null and is_instance_valid(sprite):
		PlayerRig.set_pose(sprite, pose, JUMP_POSE_TTL, clampf(f, 0.0, 1.0))


## The drop's drawing over the stretch of the fall he can be seen in (`f` 0 -> 1 from the let-go to `jump_swap_y`); at the end - wholly behind the railing, hidden by the slice - the upright idle he lands as.
func _jump_drop_pose(f: float, sprite) -> void:
	if sprite == null or not is_instance_valid(sprite):
		return
	if f < 0.9999:
		_jump_pose(f, sprite, JUMP_OVER_POSE)
	else:
		_jump_idle(sprite)


## The plain idle, unmirrored, no drawing asked for: what the fresh Joe the scene swap brings is.
func _jump_idle(sprite) -> void:
	if sprite != null and is_instance_valid(sprite):
		sprite.play("idle")
		PlayerRig.set_pose(sprite, "")
		sprite.flip_h = false


## "The picture is on screen" — one rendered frame later. A HEADLESS run has no renderer and never emits `frame_post_draw`, so the pan
## used to hang for ever at touchdown there (found by the descent bot, round 44): wait a plain frame instead, and the whole drop can be
## driven by a test or a bot.
func _drawn() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw


func _shred_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHRED_SHADER
	mat.shader = sh
	mat.set_shader_parameter("band_top", SHRED_TOP)
	mat.set_shader_parameter("band_bottom", SHRED_BOTTOM)
	return mat


func _hold_last_frame(scene: Node) -> CanvasLayer:
	# Snapshot the current viewport into a top-most overlay parented to THIS
	# autoload, so it survives change_scene and masks the blank frame beneath it.
	var vp := scene.get_viewport()
	if vp == null:
		return null
	if DisplayServer.get_name() == "headless":
		return null                       # no renderer, no picture to hold (get_image() would only print an engine error and hand back null: a test or a bot drives a real drop)
	var img := vp.get_texture().get_image()
	if img == null:
		return null
	var layer := CanvasLayer.new()
	layer.layer = 128   # above the HUD and everything else
	var trect := TextureRect.new()
	trect.texture = ImageTexture.create_from_image(img)
	trect.set_anchors_preset(Control.PRESET_FULL_RECT)
	trect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	trect.stretch_mode = TextureRect.STRETCH_SCALE
	trect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(trect)
	add_child(layer)
	return layer
