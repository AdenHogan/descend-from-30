extends Node

# Autoload: seamless stair transition between two mid-building floors.
#
# The trick that removes BOTH the grey void and the hard cut:
#   * Every floor scene draws its floor at the SAME world coordinates, so a plain
#     change_scene() snaps the world back to origin — that snap IS the hard cut.
#   * We instead load the neighbour floor as a passive backdrop stacked EXACTLY
#     one floor-height away (contiguous, no gap → no grey between floors), then
#     move the player + a standalone camera RIGIDLY TOGETHER by one floor. The
#     player stays fixed on screen while the two stacked floors scroll past
#     (reads as descending/ascending).
#   * The pan ends on the precise framing the destination scene will load into,
#     so when we finally change_scene the first new frame is pixel-identical to
#     the last pan frame — the commit is invisible.
#
# ENABLED is THE switch. If anything is missing it falls back to a plain cut so a
# descent never soft-locks. Pace is tunable via STEP_TIME + STEP_HEIGHT (the
# camera's pan duration is derived from them, so it always matches the player).

const ENABLED := true
# THE FLUID HAND-OFF. When true, the pan does not reload the destination floor at
# the end — the backdrop it already built (and the player already walked onto) is
# ADOPTED as the live floor: promoted, woken, re-homed to origin, old floor freed.
# That removes the jarring re-instantiation cut on arrival. false falls back to
# change_scene_to_file (works, but with the cut) — the safety valve.
const ADOPT_ON_COMMIT := true
# Going UP, the floor's zombie moans should recede as the player climbs away and
# disappears up the stairs — without this they cut off hard the instant the old
# floor frees on arrival. Fade the ENEMY SFX bus down when the slice begins, back
# up once the new floor is live. Only enemy sound moves; the music is untouched.
const AUDIO_FADE_DB := -40.0
const AUDIO_FADE_OUT := 0.6
const AUDIO_FADE_IN := 0.5
const TURN_TIME := 0.40      # crossing the landing between flights (horizontal leg)
# Stairs are climbed STEP BY STEP at walking pace, not glided. One step per tile
# of height, each taking STEP_TIME — so the climb's duration follows the distance
# instead of being squeezed into a fixed budget, and every step is the same size.
# Stand-in for the real stair animation; it reads as footfalls.
const STEP_HEIGHT := 16.0          # one tile per step
const STEP_TIME := 0.13            # seconds per step
const STEP_MOVE_FRACTION := 0.6    # of each step spent moving; the rest is the beat between
# JOE'S OWN STAIRS CLIPS (round 53o; owner: "fit a sprite animation in there for traversing stairs", then "generate Joe's stairs walks"). Pixel Lab drew him going UP a flight in his back view and DOWN one
# in his front view (assets/players/joe_v2/clip_stairs_up.png / clip_stairs_down.png, 8 frames each). The pan moves the body in discrete steps (`_stagger_y`), so the clips are not played on a clock: the
# overlay is handed the exact fraction of the strip the body has reached (`stairs_cycle`) and his feet land on the steps however fast the pan goes (changing STEP_TIME cannot put them out of step).
# WHICH VIEW A FLIGHT SHOWS (round 53p; owner, of two screenshots on the UPPER floor's opening: "his appearance was backwards ... it only seems to affect the upper floor when going up or down, the lower floor looks fine"):
# the stairwell's opening is a doorway into the building, so the view follows the FLOOR and never the direction - on the floor he LEAVES he walks away from the camera into it (his BACK view), on the floor he ARRIVES
# on he comes out of it toward the camera (his FRONT view). The descent's first flight (the upper floor, and the approach to it) is the back view and its second (the lower floor) the front view; the climb's first
# (the lower floor) the back view and its second and third (the upper floor) the front view. Every flight names its view itself (`_play_walk`'s `flight_pose`, `_stagger_y`'s `pose`); `stairs_pose(mode)` knows only the
# landing walks. The strips are drawn climbing (back) and descending (front) but the scrub is by the distance travelled from the flight's start, so either plays forwards in either direction (what shows of the legs
# on the upper floor's flights is little: the figure is fed through the cut at the platform's edge).
# How many steps a pass of a strip is, is a fact of how it was DRAWN (measured off the strips, foot lift per frame): the back view alternates a right foot (frames 0-4, 16 px at most) and a left one (5-7), so
# a pass is TWO steps; the front view is ONE step - the left knee goes up 21 px and down, the right foot only shuffles 5 px - so a pass is one, and a flight in the front view mirrors every other step so the other foot leads.
# Another character has no overlay: a flight does not drive it at all (`_stagger_y`'s `drive`; round 53p - the front view's mirroring used to flip its sprite too) and the template's own stairs animation plays as it did before round 53o.
const STAIRS_BACK_CYCLE_STEPS := 2.0    # one pass of the back view's strip per this many steps
const STAIRS_FRONT_CYCLE_STEPS := 1.0   # ...and of the front view's
const STAIRS_FRONT_MIRROR := true       # the front view is mirrored on every other step of a flight (the strip is one foot's step: the other foot leads the next)
const STAIRS_POSE_TTL := 0.25           # how long the overlay keeps a stairs pose nobody has asked for again (the flight asks on every frame of a move)
const STAIRS_BACK_POSE := "stairs_up"      # the clip's key in assets/players/joe_v2/clips.json: drawn CLIMBING, seen from behind (N)
const STAIRS_FRONT_POSE := "stairs_down"   # ...and drawn DESCENDING, seen from the front (S)
# THE CLIMB'S LANDING TURN (round 53o; owner: "when going up stairs, we have the N rotation which is good, now when on the turn, the sprite should move to either NW or NE rotation then E or W rotation depending on which
# stairwell. This needs to be a relatively quick animation as player then in E or W rotation moves in the correct way to then clip behind and continue the animation transition for the next level up"). The back view climbs the
# flight; on the landing he turns - his back three-quarter view (NE; the sprite's flip makes it NW) for the first UP_TURN_DIAG_SHARE of the walk across it, then his side view (E / W) for the rest, which carries him behind the
# wall (the post's cut) to where the next flight begins in his back view again. Both are scrubbed by how far along the walk the body is (the walk's own tween moves the body, the same tween asks for the pose), and the
# spans say how much of each strip that stretch shows: the strips' own strides are what the distance is matched to (the side view's loop is ~52 px of ground, two steps; the landing is ~39 px).
# Ascent only (UP_*): the descent has its own turn (DOWN_TURN_*, below), and changing one must never move the other.
const UP_TURN_DIAG_POSE := "walk_up_diag"
const UP_TURN_SIDE_POSE := "walk_side"
const UP_TURN_DIAG_SHARE := 0.30       # of the landing walk, how much is spent in the back three-quarter view before the side view takes over
const UP_TURN_DIAG_SPAN := 0.25        # ...and how much of the three-quarter strip that stretch plays through (0..1; 0.25 = its first two frames of eight)
const UP_TURN_SIDE_SPAN := 0.50        # ...and of the side strip, over the rest of the walk (0.5 = its first four frames of nine: a step)
const UP_TURN_POSE_TTL := 0.25         # how long the overlay keeps a turn pose nobody has asked for again (the walk asks on every frame)
# THE DESCENT'S LANDING TURN (round 53o; owner: "When going down stairs, I believe we should have the inverse to up, so it needs to be the S rotation, not SE or SW when coming directly down"). The inverse of the climb's, in time:
# the flight above is his back view (N: he walks into the stairwell, away from the camera - round 53p; the 53o build had it front); on the landing he comes out from behind the stairwell's post walking in his SIDE view (W / E)
# for the first part of the walk across it, turns into his front three-quarter view (SW / SE: the plain walk's own strip, kept on the overlay as a pose) for the last DOWN_TURN_DIAG_SHARE of it, and the flight below takes
# him down in his front view (S: he has arrived and faces the camera). Scrubbed by the body's x along the walk, exactly like the climb's turn.
# Descent only (DOWN_*): split from the climb's constants on purpose (CLAUDE.md: one constant read by two features is two constants) - the strips differ (the front three-quarter walk is a 12 fps strip of eight frames, its loop
# ~66 px of ground; the side walk's 52), so the spans do too.
const DOWN_TURN_SIDE_POSE := "walk_side"
const DOWN_TURN_DIAG_POSE := "walk_down_diag"
const DOWN_TURN_DIAG_SHARE := 0.30     # of the landing walk, how much AT ITS END is spent in the front three-quarter view (the side view has the rest, from the start)
const DOWN_TURN_SIDE_SPAN := 0.50      # how much of the side strip the first stretch plays through (0..1; 0.5 = its first four frames of nine: a step)
const DOWN_TURN_DIAG_SPAN := 0.18      # ...and of the front three-quarter strip the last (0.18 = its first two frames of eight: the stretch is ~12 px of a loop of ~66)
const DOWN_TURN_POSE_TTL := 0.25       # how long the overlay keeps a turn pose nobody has asked for again (the walk asks on every frame)
# ===========================================================================
# PER-DIRECTION GEOMETRY. Down and up are MIRRORED IN DESIGN but SEPARATE IN
# CODE, on purpose.
#
# These four started as one constant each, shared by both directions, and that
# is exactly how a tweak to the ascent silently moved the descent and broke a
# descent the owner had already signed off. Every value below is placed by eye
# against the art for ONE direction; sharing them makes the two impossible to
# tune independently and turns every adjustment into a gamble on the other.
#
# So: identical values here mean "these happen to match", never "these must
# match". Change DOWN_* and only the descent moves. Change UP_* and only the
# ascent moves. Nothing needs to be kept in sync by hand.
#
# Deliberately NOT split, because they are genuinely one thing:
#   SHRED_TOP / SHRED_BOTTOM  — the sprite's extents, a fact about the art
#   STEP_HEIGHT / STEP_TIME / TURN_TIME — walking pace, which has no direction
# ===========================================================================

# The red line: how far above a floor's standing spot the stairs begin. The
# descent steps UP onto it before dissolving; the ascent steps DOWN off it on
# arrival. Small on purpose — the player was rising far too high before pressing
# into the stairwell.
const DOWN_STAIR_APPROACH := 10.0
const UP_STAIR_APPROACH := 10.0
# The dog-leg bend, measured above a floor's standing line. Descending you emerge
# and turn here on the floor below; ascending you turn here on your own floor
# before vanishing. It is the TOP OF THE YELLOW UP-STEPS: the art's step top (tools/art/stairwell.py STEP_TOP, design row 40 =
# world 331) above the feet line 419. Was 72 against the old, lower flight; the owner raised the flight to halfway up the opening
# (round 31f — "we might need to raise the staircase to half way up… adjusting how far up the player goes before stopping and
# moving into the slice transition"), so both follow it. stair_visuals_test measures the yellow top from the texture.
const DOWN_TURN_HEIGHT := 88.0
const UP_TURN_HEIGHT := 88.0
# Sprite extent above/below its origin, for sweeping the cut through the whole
# body when dissolving or rematerialising.
const SHRED_TOP := 52.0
const SHRED_BOTTOM := 40.0
# How far BELOW the red line the cut sits — where the player is sliced as the
# stairwell takes them. It must land on the YELLOW STEPS, not the floor below
# them, or it looks like clipping through the ground rather than walking into a
# stairwell. These two differ today: each is the value approved for its own
# direction against the art.
const DOWN_SHRED_FOOT := 20.0
const UP_SHRED_FOOT := 14.0
# THE CEILING ON ARRIVAL (owner round 53m, a marked screenshot of the descent: "the head should be cut off and not in front, when moving down then the full correct
# head comes into view"). Descending, the player comes down OUT OF the floor above into the floor below's UP opening, and the lintel and the slab over that opening
# are solid: nothing of him may draw above the opening's top edge until the steps have brought the head below it. World y on a floor's OWN plane (the stair sprite's top,
# just under the lintel); the descent adds the pan's floor offset. The same number as VAULT_OPENING_TOP and building_floors.STAIR_OPENING_TOP today - each is its own
# constant on purpose (split, never shared), and tests/stair_transition_test.gd measures THIS one against the art.
const DOWN_OPENING_TOP := 262.0
# THE CEILING ON THE CLIMB (owner round 53n: the yes to mirroring round 53m's ceiling on the ascent). Going UP the same opening is the player's OWN floor's: the flight runs up
# under its lintel, and at the top of it (the bend, UP_TURN_HEIGHT) and through the first of the turn the head of a tall figure (Joe's drawn one reaches 52 px over the origin, SHRED_TOP)
# stands 16 px over the opening's top edge, in front of the lintel and the slab. World y on this floor's own plane - the pan's frame going up IS that plane, so no floor offset. The
# descent's twin is DOWN_OPENING_TOP above; each is its own constant on purpose (split, never shared), and tests/stair_transition_test.gd measures both against the art.
const UP_OPENING_TOP := 262.0
# THE POST (round 53n). The up stairwell's art (Lobby_Right / Lobby_Left, 80 px wide) is a mouth 38 px wide with a newel post at one side of it and, beyond the post, the louvred wall and the alcove. The
# stairwell at a floor's RIGHT end has its mouth to the LEFT of the post, the one at the LEFT end has it to the RIGHT. Everything beyond the post is the building's (z 0) and the figure comes out of
# it, or goes back behind it, at the landing turn: the owner's second marked screenshot showed a trailing leg drawn over the wall ("the player should be coming from behind that staircase and then
# appearing as they walk left into view"). These are the post's INNER edges - the world x past which (right end) or before which (left end) nothing of him may be drawn. DOWN_* is the floor the descent
# arrives on, UP_* the climb's own floor: the same art on the same plane, each its own constant on purpose (split, never shared), and tests/stair_transition_test.gd measures all four against the art.
const DOWN_POST_X_RIGHT := 1177.0
const DOWN_POST_X_LEFT := 173.0
const UP_POST_X_RIGHT := 1177.0
const UP_POST_X_LEFT := 173.0
# How far either side of the stairwell's centre the shaft runs. The player sprite
# is 48px at scale 3 — 144 wide — while the shaft is barely 60, so a body standing
# dead centre in it still spills across the corridor wall on both sides. While the
# shredder is running, the sprite is clipped to this band as well, so nothing of
# them is ever drawn outside the stairwell. Widen to show more of them, narrow to
# crop tighter to the opening.
const UP_SHAFT_MARGIN := 0.0
# How long the cut takes to drop past the feet once the player is standing on the
# destination floor, so the last of them fades in rather than popping. Placed by
# eye — it cannot be checked headless.
const UP_ARRIVE_REVEAL := 0.12
# How far ABOVE a floor's standing line the stairwell opening ends. The bend is
# UP_TURN_HEIGHT (88) up, well past this, so the player turns behind solid wall —
# they must not be drawn there. THIS IS THE ONE NUMBER PLACED BY EYE: headless
# cannot see the art. Raise it to let more of the climb stay visible, lower it to
# swallow them sooner.
const UP_SHAFT_TOP := 44.0
# THE SHREDDER. Clips away every pixel of the player sprite below cut_y (world
# space). Descending through the stair line feeds them through it - feet first,
# sliced in staggered stages - no z tricks, no painted boxes, no art rebuild.
# It ALSO clips to the shaft's x band (see UP_SHAFT_MARGIN) — the sprite is wider
# than the stairwell, so without it a half-dissolved body shows on the wall
# beside the opening.
const SHRED_SHADER := """
shader_type canvas_item;
uniform float cut_y = 999999.0;
// +1 discards BELOW the line (descending: sliced away feet first)
// -1 discards ABOVE the line (ascending: sliced away head first)
uniform float clip_dir = 1.0;
// The stairwell's x band. Defaults are wide open, so a cut with no band set
// behaves exactly as before.
uniform float shaft_min = -999999.0;
uniform float shaft_max = 999999.0;
// The top of the stairwell opening. Above it is solid wall, so the player must
// not be drawn there — that is what "disappearing behind the bend" is.
uniform float shaft_top = -999999.0;
// A hidden BAND (the banister vault): nothing drawn between gap_top and gap_bottom — the stretch between one floor's handrail and
// the next floor's stair opening. The defaults (top below bottom) never discard, so every other slice is unchanged.
uniform float gap_top = 999999.0;
uniform float gap_bottom = -999999.0;
varying float world_y;
varying float world_x;
void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0);
	world_y = w.y;
	world_x = w.x;
}
void fragment() {
	if ((world_y - cut_y) * clip_dir > 0.0) {
		discard;
	}
	if (world_x < shaft_min || world_x > shaft_max) {
		discard;
	}
	if (world_y < shaft_top) {
		discard;
	}
	if (world_y > gap_top && world_y < gap_bottom) {
		discard;
	}
}
"""
# NOTE: hiding via z_index is deliberately NOT used any more. It left the player
# visible behind the corridor and then popped them in FRONT of it once past the
# floor divider. Both directions now hide by CLIPPING every pixel (the shredder),
# which cannot do either. Actors stay at their normal z throughout.
# DEPTH. A stairwell recedes away from the camera, so the player should read as
# stepping INTO the scene rather than sliding across a flat plane. Same idea as
# player.APPROACH_DEPTH at doors, with two more cues stacked on: they shrink a
# little (further away) and dim a little (the stairwell is unlit). Applied to the
# SPRITE, never the body — scaling a CharacterBody2D would scale its collision.
const DOWN_DEPTH_SCALE := 0.82   # size at the back of the stairwell (1.0 = no depth)
const UP_DEPTH_SCALE := 0.82
# The legs derive from the floor height and the destination spawn, so there is
# nothing to hand-tune here: half a floor up, across the landing, half a floor
# more. There is deliberately NO front-layer occluder sprite: one was tried and
# removed, because re-cutting the top of the stair art and drawing it at z 2 puts
# the DARK SHAFT over the corridor as a black box. The shredder does the hiding.
# Nudge only if two floors don't quite meet (a 1-tile seam): + pushes the next
# floor further away, − brings it closer. Should stay 0 (floors are FLOOR_BAND_H
# tall and stack exactly).
const SPACING_ADJUST := 0.0

# building_floors spawn points (must match building_floors.gd) — where the player
# lands on the destination floor, and therefore the exact frame we pan toward.
# Y 386 = the shared corridor plane origin (player feet on 419, level with enemies) —
# MUST match building_floors.PLAYER_PLANE_Y or the pan would land the player off-plane.
const SPAWN_LEFT_TOP := Vector2(148, 386)
const SPAWN_LEFT_BOTTOM := Vector2(188, 386)
const SPAWN_RIGHT_TOP := Vector2(1201, 386)
const SPAWN_RIGHT_BOTTOM := Vector2(1162, 386)

var panning := false   # true only WHILE a pan runs; if it starts true, can_pan() never fires
# The scene the running pan belongs to. If it's torn down mid-pan (quit to title / load from the
# pause menu), the pan's awaits never resume and `panning` stayed true for the rest of the session
# — every later crossing silently fell back to the fade. can_pan() clears it when the owner's gone.
var _pan_owner: Node = null


func _ready() -> void:
	panning = false   # defensive: never boot with the guard stuck on


func can_pan(target_floor: int, stair_side: String = "", direction: String = "") -> bool:
	if panning and not is_instance_valid(_pan_owner):
		panning = false
	if not ENABLED or panning:
		return false
	# Every floor of the building pans — 30 (the hallway) and 0 (the lobby) included, so
	# the whole descent from the top floor to the street reads as ONE continuous building
	# with no load between floors.
	if target_floor < 0 or target_floor > 30:
		return false
	var scene = get_tree().current_scene
	if scene == null:
		return false
	var p = scene.scene_file_path
	if not (p.contains("building_floors") or p.contains("hallway") or p.contains("lobby")):
		return false
	# The pan is a literal walk up/down ONE physical staircase, so it only works on the
	# staircase that really connects the two floors (the pure-function layout,
	# WorldState.stair_down_side). A stairwell that isn't that one — the lobby's LEFT
	# stairs, which floor 1 has no matching down-stair for — keeps the plain fade rather
	# than show the player walking across the screen to a stair that isn't there.
	if stair_side != "" and direction != "":
		var from_floor: int = target_floor + (1 if direction == "down" else -1)
		var down_side: String = WorldState.stair_down_side(from_floor)
		var want: String = down_side if direction == "down" \
			else ("left" if down_side == "right" else "right")
		if stair_side != want:
			return false
	return true


# Which scene IS a floor: the hallway at the top, the lobby at the bottom, and the shared
# corridor for everything between. The backdrop a pan builds is always the real thing.
func scene_for_floor(floor_num: int) -> String:
	if floor_num >= 30:
		return "res://scenes/hallway.tscn"
	if floor_num <= 0:
		return "res://scenes/lobby.tscn"
	return "res://scenes/building_floors.tscn"


func dest_spawn(target_floor: int, down: bool) -> Vector2:
	# Mirror building_floors.gd's stair-arrival spawn selection, which is now derived
	# PURELY from the destination floor (WorldState.stair_down_side), not from the
	# mutable stair_spawn_side. Descending, the player emerges at the UP stair (opposite
	# the down side), BOTTOM offset; ascending, at the DOWN stair, TOP offset. Keeping
	# this in lockstep with building_floors means the pan lands the player exactly where
	# the committed floor would place them, so the go_live adoption never jumps.
	var down_on_left: bool = WorldState.stair_down_side(target_floor) == "left"
	if down:
		return SPAWN_RIGHT_BOTTOM if down_on_left else SPAWN_LEFT_BOTTOM
	return SPAWN_LEFT_TOP if down_on_left else SPAWN_RIGHT_TOP


func pan_targets(spawn: Vector2, cam_offset: Vector2, floor_offset: float) -> Dictionary:
	# The destination scene will place the player at `spawn` with its camera at
	# `spawn + cam_offset`. During the pan the same floor lives one floor-offset
	# away (on the backdrop), so we drive player + camera to those points shifted
	# by the offset. Because both shift by the same delta, the player holds a
	# fixed screen position and the world scrolls; because the end framing equals
	# the destination framing (shifted), the change_scene is seamless.
	#
	# The stair spawn X differs between floors (left-down lands at x=188, not 148);
	# that difference becomes the HORIZONTAL leg of the dog-leg — the landing turn
	# — never a diagonal drift.
	var delta := Vector2(0, floor_offset)
	return {
		"player_target": spawn + delta,
		"cam_target": spawn + cam_offset + delta,
		"delta": delta,
	}


## `vault_injury` >= 0 = not the stairs but a JUMP over the DOWN stair's banister (stairwell.vault_banister): the player drops down
## the well and lands on the same arrival spot, taking that much damage at touchdown.
func pan_to_floor(target_floor: int, direction: String, vault_injury: int = -1, by_rope: bool = false) -> void:
	var scene = get_tree().current_scene
	var player = get_tree().get_first_node_in_group("player")
	var cam = player.get_node_or_null("Camera2D") if player != null else null
	if scene == null or player == null or cam == null:
		_commit(target_floor)   # can't pan — plain cut, never soft-lock
		return

	panning = true
	_pan_owner = scene
	player.is_cutscene = true   # freeze normal control during the pan
	# Drop any click-to-move target from walking INTO the stairwell. Adoption keeps
	# the same player instance, so without this the stale target survives the pan
	# and the player takes a stray step toward it the instant control returns — the
	# door approach/knock cutscenes already clear it the same way.
	if player.has_method("_clear_move_target"):
		player._clear_move_target()

	var down := direction == "down"

	# The neighbour floor as a passive backdrop, wrapped in a Node2D — building_
	# floors' root is a plain Node with no transform, so its CanvasItem children
	# inherit the holder's offset. Add first so its tilemap exists to measure.
	var holder := Node2D.new()
	scene.add_child(holder)
	var backdrop = load(scene_for_floor(target_floor)).instantiate()
	backdrop.setup_floor = target_floor
	backdrop.passive = true
	holder.add_child(backdrop)

	# Offset = ONE floor's height. Every floor's tilemap is exactly the shared band
	# (FLOOR_BAND_TOP..+FLOOR_BAND_H — locked by transition_seam_test), so floors stack
	# flush whichever two scenes meet: hallway over corridor, corridor over lobby.
	var spacing: float = FLOOR_BAND_H + SPACING_ADJUST
	var floor_offset := spacing * (1.0 if down else -1.0)
	holder.position = Vector2(0, floor_offset)

	# Standalone camera copies the live one exactly (same zoom!) and takes over.
	# It inherits the live camera's HORIZONTAL limits so the walls still stop the
	# view sideways, but its vertical limits are opened up — it has to travel a
	# whole floor, which the live camera's vertical clamp deliberately forbids.
	var cam_offset: Vector2 = cam.get_screen_center_position() - player.global_position
	var pan_cam := Camera2D.new()
	pan_cam.zoom = cam.zoom
	pan_cam.limit_left = cam.limit_left
	pan_cam.limit_right = cam.limit_right
	pan_cam.limit_top = -10000000
	pan_cam.limit_bottom = 10000000
	pan_cam.limit_smoothed = false
	pan_cam.global_position = player.global_position + cam_offset
	scene.add_child(pan_cam)
	pan_cam.make_current()

	var targets := pan_targets(dest_spawn(target_floor, down), cam_offset, floor_offset)

	# The camera NEVER moves horizontally. At a stairwell it is already clamped
	# hard against the end wall, and the destination floor clamps it to the exact
	# same X (same wall, same limits, player arriving at the same stair spawn) —
	# so holding X still is what makes the commit invisible. Sliding it sideways
	# with the player is what made the arrival jump and exposed the cut.
	var hold_x: float = pan_cam.global_position.x

	# A real staircase is a DOG-LEG: flight, landing, flight - three
	# AXIS-ALIGNED legs, never a diagonal. The bend sits TURN_HEIGHT above the
	# LOWER of the two floors' standing lines: descending you turn mid-staircase
	# on the floor below, ascending you turn at the top of your own flight.
	var turn_x: float = targets["player_target"].x
	var start_y: float = player.global_position.y
	var dest_y: float = targets["player_target"].y
	var turn_y: float = maxf(start_y, dest_y) \
		- (DOWN_TURN_HEIGHT if down else UP_TURN_HEIGHT)

	var sprite: Node = player.get_node_or_null("AnimatedSprite2D")
	var base_scale := Vector2.ONE
	var base_mod := Color(1, 1, 1, 1)
	if sprite != null:
		base_scale = sprite.scale
		base_mod = sprite.modulate
	var base_z: int = player.z_index

	if vault_injury >= 0:
		await _vault(player, sprite, pan_cam, base_scale, floor_offset, dest_y, vault_injury, by_rope)
	elif down:
		await _descend(player, sprite, pan_cam, base_scale, floor_offset,
			turn_x, turn_y, dest_y)
	else:
		await _ascend(player, sprite, pan_cam, base_scale, floor_offset,
			turn_x, turn_y, dest_y)

	# Never leave the player shredded, shrunk, or hidden - the destination scene
	# builds a fresh player, but an aborted pan must not strand this one.
	if is_instance_valid(pan_cam):
		pan_cam.global_position.x = hold_x
	if is_instance_valid(player):
		player.z_index = base_z
	if sprite != null and is_instance_valid(sprite):
		sprite.scale = base_scale
		sprite.modulate = base_mod
		_clear_shred(sprite)

	# Adopt the backdrop we already built, or fall back to a plain reload.
	if ADOPT_ON_COMMIT and is_instance_valid(backdrop) and is_instance_valid(player) \
			and is_instance_valid(scene) and backdrop.has_method("go_live"):
		_adopt(target_floor, backdrop, player, pan_cam, floor_offset, scene)
	else:
		_commit(target_floor)   # change_scene frees the old scene, backdrop, holder, pan_cam

	# Going up faded the enemy bus out as the player climbed away; now that the
	# new floor is live, bring it back so its moans come in rather than snap on.
	if not down:
		_fade_enemy_sfx(0.0, AUDIO_FADE_IN)


func _adopt(target_floor: int, backdrop: Node, player: Node2D, pan_cam: Camera2D,
		floor_offset: float, old_scene: Node) -> void:
	# THE MAGIC TRICK. The backdrop IS the destination floor — fully built, with
	# the player standing on it. Instead of tearing it down and rebuilding (the
	# jarring cut), promote it. Everything here runs in ONE synchronous block: no
	# await, so no frame renders mid-way and nothing can judder from ordering.
	panning = false
	WorldState.current_floor = target_floor
	WorldState.on_floor_arrived(target_floor)
	HUD.update_floor_label()

	var tree := get_tree()

	# Promote the backdrop to be the scene, with the live player (same instance —
	# no rebuild, no lost state) reparented into it. reparent keeps global position.
	backdrop.reparent(tree.root)
	tree.current_scene = backdrop
	player.reparent(backdrop)

	# Re-home to the design origin: the floor shifts by -floor_offset and the
	# player, being a child now, rides along — so the view does not move, but the
	# floor lands where a freshly loaded one would (no offset drift over 30 floors)
	# and the player sits on the real spawn. No frame renders during this block, so
	# the still-current pan_cam never shows the shifted world.
	backdrop.position += Vector2(0, -floor_offset)

	# Wake it: collision/triggers restored, scenery zombies made live, merchant
	# placed, stair art + triggers set for this arrival.
	backdrop.go_live()

	# Hand the camera back to the player's own, framed to the floor at its origin.
	var pcam = player.get_node_or_null("Camera2D")
	if pcam != null and backdrop.has_method("_frame_camera"):
		backdrop._frame_camera(player)
		pcam.make_current()
		pcam.reset_smoothing()
		pcam.force_update_scroll()
	if is_instance_valid(pan_cam):
		pan_cam.queue_free()

	player.is_cutscene = false

	# The old floor is detached now (player + backdrop left it). Its zombies record
	# their positions as it frees (enemy _exit_tree — Step 1's memory), and the
	# teardown lands AFTER control is back, off the arrival moment.
	if is_instance_valid(old_scene):
		old_scene.queue_free()


func _descend(player: Node2D, sprite: Node, pan_cam: Camera2D, base_scale: Vector2,
		floor_offset: float, turn_x: float, turn_y: float, dest_y: float) -> void:
	# (1) Walk up to the LINE where the stairs begin to go down (the red line) -
	#     whole and visible, stepping into the dark mouth of the stairwell.
	#     Round 53p (owner: the upper floor's views were backwards): he is walking away from the camera into the stairwell, so it is his BACK view from this very first frame - the first flight's own view - held at
	#     its first frame (Joe only: another character has no overlay and keeps the animation it had).
	_hold_stairs_pose(sprite, STAIRS_BACK_POSE)
	var line_center: float = player.global_position.y - DOWN_STAIR_APPROACH
	var approach := create_tween()
	approach.tween_property(player, "global_position:y", line_center, 0.3) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await approach.finished
	if not is_instance_valid(player) or not is_instance_valid(pan_cam):
		return

	# Camera covers the rest of the trip in one smooth move (it stayed put for
	# the approach - the player was still on this floor).
	var cross_est: float = maxf(_climb_time(absf(turn_x - player.global_position.x)), TURN_TIME)
	var total: float = _climb_time(absf(turn_y - player.global_position.y)) \
		+ cross_est + _climb_time(absf(dest_y - turn_y))
	var cam_tw := create_tween()
	cam_tw.tween_property(pan_cam, "global_position:y",
		pan_cam.global_position.y + floor_offset, total) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# (2) THE SHREDDER. The cut sits on the platform edge under their feet;
	#     dropping step by step feeds them through it - feet, legs, torso, head -
	#     until nothing is left above the line.
	_set_shred(sprite, line_center + DOWN_SHRED_FOOT)
	if sprite != null:
		var shrink := create_tween()
		shrink.tween_property(sprite, "scale", base_scale * DOWN_DEPTH_SCALE,
			_climb_time(absf(turn_y - player.global_position.y))) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	#     Round 53p: this flight is on the floor he LEAVES - his back view (see the consts).
	var flight1 := _stagger_y(player, player.global_position.y, turn_y, sprite, STAIRS_BACK_POSE)
	await flight1.finished
	if not is_instance_valid(player) or not is_instance_valid(pan_cam):
		return

	# (3) The landing turn, mid-staircase on the floor BELOW - and the shredder
	#     runs in reverse: the cut sweeps down through them as they cross, so
	#     they return to full form during the left/right move.
	# They must be seen WALKING into frame along the staircase, not simply
	# appearing there — that is what sells "came down the stairs and rounded the
	# bend". Linear, at walking pace, with the walk cycle actually playing.
	#     Round 53o (owner: "the inverse to up"): the walk is his side view (W / E) as he comes out from behind the post, then his front three-quarter view (SW / SE) - see DOWN_TURN_*; the walk's own tween below
	#     asks the overlay for each, and the first ask is made here so no frame of the plain walk shows before it.
	_play_walk(sprite, turn_x - player.global_position.x, "turn_down")
	var turn_from_x: float = player.global_position.x
	var cross_time: float = maxf(_climb_time(absf(turn_x - player.global_position.x)), TURN_TIME)
	# THE CEILING (round 53m). The sweep below shows the head first, and at the turn that head is ABOVE the floor below's opening (the figure's top is 16 px over the
	# lintel): it must be cut there, behind the wall and the slab, and come into view only as the steps carry it down (owner: the full head comes into view when moving down).
	# Armed HERE, while the cut is still above the whole figure and nothing of it is drawn - a line set any earlier would take the figure off the floor above.
	var ceiling_y: float = DOWN_OPENING_TOP + floor_offset
	# THE POST (round 53n). The walk across the landing comes out from BEHIND the stairwell's wall: he starts beyond the post (the top spawn) and ends in the mouth (the bottom spawn), and
	# whatever of him is still on the wall's side of the post's inner edge is cut, so a trailing leg never shows on the wall (owner's second marked screenshot). Armed with the ceiling, while
	# nothing of him is drawn yet, and carried through the hand-over below to the end of the last flight: the stand-in walk's wide stances are wider than the mouth (up to 6.5 px past the
	# post, measured), so he is still behind the post's plane while he steps down the first of those steps, not in front of it.
	var post: Vector2 = _post_band(turn_x, DOWN_POST_X_RIGHT, DOWN_POST_X_LEFT)
	if _shred_mat != null:
		_shred_mat.set_shader_parameter("shaft_top", ceiling_y)
		_shred_mat.set_shader_parameter("shaft_min", post.x)
		_shred_mat.set_shader_parameter("shaft_max", post.y)
	var leg2 := create_tween().set_parallel(true)
	leg2.tween_property(player, "global_position:x", turn_x, cross_time) \
		.set_trans(Tween.TRANS_LINEAR)
	if sprite != null:
		leg2.tween_method(_scrub_turn_pose.bind(sprite, player, turn_from_x, turn_x, true), 0.0, 1.0, cross_time)     # (after the move: it reads the body where the move just put it)
	if _shred_mat != null:
		leg2.tween_property(_shred_mat, "shader_parameter/cut_y",
			player.global_position.y + DOWN_SHRED_FOOT + 90.0, cross_time)
	if sprite != null:
		leg2.tween_property(sprite, "scale", base_scale, cross_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await leg2.finished
	if not is_instance_valid(player):
		return
	# The cut has swept past the feet and is done; the ceiling's job is not (the head is still over the lintel for the first steps of the flight): hand the body to the
	# ceiling-only clip, which stays on through beat (4) (it cuts nothing once the head is under the line) and comes off when the flight ends - with the post's limit.
	if sprite != null and is_instance_valid(sprite):
		_to_ceiling_clip(sprite, ceiling_y, post)

	# (4) The last visible steps down the lower flight to the arrival spot - the head coming into view under the ceiling as they go.
	#     (the floor he ARRIVES on: his front view)
	_play_walk(sprite, 0.0, "down", STAIRS_FRONT_POSE)
	var flight2 := _stagger_y(player, player.global_position.y, dest_y, sprite, STAIRS_FRONT_POSE)
	await flight2.finished
	if sprite != null and is_instance_valid(sprite):
		_clear_shred(sprite)
	_play_idle(sprite)


# THE BANISTER VAULT (owner round 31e). World Y planes (docs/Y_PLANES.md §stairs): the stair sprite's top is 291, its handrail's lit
# top edge 291 + RAIL_Y 66 = 357 (tools/art/stairwell.py; raised from 76 in owner round 31h). The player steps up to the banister, climbs onto the rail, drops behind it
# (cut at the rail: everything below it is hidden — they fall behind the handrail into the well), and — once wholly between the two
# floors — the cut flips to the floor below's stair opening top (291 + one floor; clip ABOVE it), so they drop into view feet first
# in front of that floor's up-stairs and land on its arrival spot. Own constants, not the stairs' (CLAUDE.md: split, don't share).
const VAULT_APPROACH := 10.0          # step toward the banister, like the stairs' first step
const VAULT_RAIL_TOP := 357.0         # world y of the handrail's top (feet stand on it)
const VAULT_OPENING_TOP := 262.0      # world y of a stair opening's top edge (the stair sprite's top, under the lintel)
const VAULT_FEET := 33.0              # player origin -> feet (collision bottom), docs/Y_PLANES.md
const VAULT_HOP := 6.0
const VAULT_DEPTH_SCALE := 0.92       # a step back toward the banister reads as a little further away
const VAULT_CLIMB_TIME := 0.32
const VAULT_ROPE_TIME := 1.5          # down a rope tied to the banister (the balcony's is 1.6)
const VAULT_HOP_TIME := 0.12
const VAULT_GRAVITY := 1500.0         # px/s² — the fall, so its pace follows its length
const VAULT_LAND_TIME := 0.42         # crouched on landing before standing

# THE VAULT, DRAWN (owner round 53q: "the animation for jumping over the balcony at the stairwell, the leap over the bannister next to the staircase. N rotation to move up, grab the top of the bannister and then vault over it,
# asset, now in NE or NW rotation depending on left or right stairwell, falls down behind the railing ... don't worry yet about the landing animation"). Joe's own drawings (Pixel Lab, assets/players/joe_v2/clips.json): his
# back-view walk for the step to the rail, VAULT_UP_POSE (N: both hands up to the rail, the haul, the body rolled over the top to the horizontal) and VAULT_OVER_POSE (NE at a right-hand stairwell; at a left-hand one the same strip
# mirrored, NW: that body going down behind the rail). Both are SCRUBBED by the pan, an exact fraction on every frame, never played on their own clock. The climb's strip is placed RAW - its own rise (the cells carry the
# whole climb onto and over the rail) is the figure's, so the BODY stays on its feet line for it, or the rise would be counted twice. The drop's strip is drawn only for the stretch of the fall that can be seen: the hidden
# band (`vault_gap`) takes every pixel below the rail's top line, and the moment he is wholly behind it (`vault_swap_y`) he is the upright idle he lands from - the landing is the old crouch (owner: "not yet").
# Whoever has no such drawings (another character; Joe with his clips off) keeps the crouch and the hop exactly as they were. Own constants, not the stairs' (CLAUDE.md: split, don't share).
const VAULT_STEP_POSE := "walk_up"        # the step to the banister: his back-view walk, on its own clock
const VAULT_UP_POSE := "vault_up"         # the climb (9 frames, scrubbed over VAULT_UP_TIME)
const VAULT_OVER_POSE := "vault_over"     # the drop behind the rail (5 frames, scrubbed from the body's let-go to its swap)
const VAULT_UP_TIME := 0.56               # one pass of the climb's strip at the pace it was drawn at (9 frames at 16 fps)
const VAULT_POSE_TTL := 0.5               # how long the overlay keeps a vault pose nobody has asked for again (each beat asks on every frame of it)
const VAULT_UPRIGHT_TOP := 48.0           # world px from the body's origin up to the top of his upright drawing (the hand-drawn idle's top row is 28 of its 108 px cell, the cell's bottom edge 32 below the origin: 76 - 28)

# THE LANDING, DRAWN (round 53r; the owner, after 53q: "Might as well try to tie up the stairs entirely while we're at it eh, and that's the leap"): the touchdown 53q left as the old crouch. His own drawing of it - VAULT_LAND_POSE:
# standing (the idle's own frame), the knees taking the impact, a low squat with a hand down and the head up, then straightening - is SCRUBBED over VAULT_LAND_DRAWN_TIME from the moment the fall ends. It is drawn in the view
# the idle is (south-east), unmirrored at either stairwell as the old landing was, and its last frame is the idle's own standing pose, so the hand-over to the live scene is seamless. The old crouch's squash (a stretch of the whole
# sprite) is not applied under it - the drawing carries the impact. Whoever has no such drawing (another character; Joe with the strip taken out) keeps the crouch, the squash and VAULT_LAND_TIME exactly as they were.
const VAULT_LAND_POSE := "vault_land"
const VAULT_LAND_DRAWN_TIME := 0.56       # one pass of the landing's strip at the pace it was drawn at (9 frames at 16 fps); the old crouch's VAULT_LAND_TIME is not shared (CLAUDE.md: split, don't share)

# THE LANDING OF A FALL THAT HURTS, DRAWN (round 53s; the owner, on the squat's back burner and then "Screw it, do the falling on the arse and getting up to idle. That sounds like a cute animation to have in place. Let's try it"): when the
# jump's injury is applied (`vault_hurts`: any injury outside god mode - every real jump) the touchdown is VAULT_FALL_POSE instead of the squat: he tips back off his feet, sits down hard with a hand behind him, then pushes himself up to the
# idle's own standing frame. Scrubbed over VAULT_FALL_DRAWN_TIME, in the idle's view and unmirrored at either stairwell like the squat. It is 66 px wide against the idle's 30 and the post's limit sits 15 px from the body, so the BODY is carried
# AWAY from the post while he sits (at most VAULT_FALL_SLIDE px, `vault_fall_slide`: out over the first quarter of the strip, back over the last third) and ends where it began, the live scene's arrival spot: nothing of the sitting figure is
# left on the wall's side of the post for the hard border to cut (`stair_transition_test` measures the strip and holds the slide to it). The squat remains the landing of a fall that does not hurt (none exists until a fall-mitigation upgrade
# does) and of a Joe without this strip; whoever has neither keeps the crouch, the squash and VAULT_LAND_TIME.
const VAULT_FALL_POSE := "vault_fall"
const VAULT_FALL_DRAWN_TIME := 1.2        # seconds: the strip's own pace (9 frames at 16 fps) is 0.56 s, too quick to read a fall, a sit and a getting up; at 1.2 each frame lasts 0.13 s
const VAULT_FALL_SLIDE := 22.0            # px the body is carried away from the post at most: the sitting figure reaches 36 px toward one side of the body (measured on the strip), the post's limit is 15 px from it, and one px is spare
const VAULT_FALL_SLIDE_OUT := 0.25        # the fraction of the strip by which the slide has reached its full amount (he is tipping back; the strip's frame 2, at 0.22, is the first that sits)
const VAULT_FALL_SLIDE_BACK := 0.68       # ...and the fraction at which it starts to come back, to nothing by the last frame (his standing frame is the live scene's idle, on the arrival spot)


func vault_gap(floor_offset: float) -> Vector2:
	# The band the falling player is hidden in: from this floor's handrail (they drop BEHIND it) to the floor below's stair opening
	# top (they drop out of its lintel, feet first). Nothing of them is drawn in between — the floor slab and ceiling.
	return Vector2(VAULT_RAIL_TOP, VAULT_OPENING_TOP + floor_offset)


## Whether the body is drawn by Joe's own vault clips (round 53q): his overlay is on it and carries all three drawings. Anyone else - another character, or Joe with his clips off - keeps the crouch and the hop.
static func vault_drawn(sprite: Node) -> bool:
	var o = PlayerRig.overlay_of(sprite)
	if o == null or o.sprite_frames == null:
		return false
	for pose in [VAULT_STEP_POSE, VAULT_UP_POSE, VAULT_OVER_POSE]:
		if not o.sprite_frames.has_animation(pose):
			return false
	return true


## Whether the touchdown is drawn by Joe's own landing (round 53r): his overlay carries the strip. Independent of the climb and the drop - one without the other is still drawn, and the rest is the old way.
static func vault_land_drawn(sprite: Node) -> bool:
	var o = PlayerRig.overlay_of(sprite)
	return o != null and o.sprite_frames != null and o.sprite_frames.has_animation(VAULT_LAND_POSE)


## Whether the jump's injury is applied (round 53s; `_vault_land` damages by exactly this rule): any injury at all, outside god mode.
static func vault_hurts(injury: int) -> bool:
	return injury > 0 and not WorldState.god_mode


## The drawing the touchdown plays (round 53s): `VAULT_FALL_POSE` when the fall hurts and his overlay carries it, else `VAULT_LAND_POSE` when it carries that (a fall that does not hurt, or no fall drawing), else "" - the old crouch and squash.
static func vault_land_pose_for(sprite: Node, injury: int) -> String:
	var o = PlayerRig.overlay_of(sprite)
	if o == null or o.sprite_frames == null:
		return ""
	if vault_hurts(injury) and o.sprite_frames.has_animation(VAULT_FALL_POSE):
		return VAULT_FALL_POSE
	if o.sprite_frames.has_animation(VAULT_LAND_POSE):
		return VAULT_LAND_POSE
	return ""


## The share (0 to 1) of `VAULT_FALL_SLIDE` the body is carried away from the post by at the fraction `f` of the backside landing: out over the first VAULT_FALL_SLIDE_OUT of it, held, back to nothing from VAULT_FALL_SLIDE_BACK on.
static func vault_fall_slide(f: float) -> float:
	return minf(smoothstep(0.0, VAULT_FALL_SLIDE_OUT, f), 1.0 - smoothstep(VAULT_FALL_SLIDE_BACK, 1.0, f))


## Whether a jump from the body's x is over a LEFT-hand stairwell's banister (his strips are drawn for a right-hand well - NE - and mirrored for a left-hand one - NW): the same side test as the post's (`_post_band`).
static func vault_at_left_end(x: float) -> bool:
	return x <= (SPAWN_LEFT_BOTTOM.x + SPAWN_RIGHT_BOTTOM.x) * 0.5


## The body's y at which the drop is over for the eye (round 53q): the first y at which the upright figure he lands as, drawn on the body's origin, lies wholly below the rail's top line - so wholly inside the hidden band.
## The drop's strip is drawn until then, and the swap to the idle is made behind the band, never in view.
static func vault_swap_y() -> float:
	return VAULT_RAIL_TOP + VAULT_UPRIGHT_TOP


func _vault(player: Node2D, sprite: Node, pan_cam: Camera2D, base_scale: Vector2,
		floor_offset: float, dest_y: float, injury: int, by_rope: bool = false) -> void:
	var drawn: bool = vault_drawn(sprite)                                     # Joe's own clips (round 53q), else the old crouch and hop
	var land_pose: String = vault_land_pose_for(sprite, injury)               # his own landing - the fall onto his backside when it hurts (53s), the squat when it does not (53r) - else the old crouch and squash ("")
	# (1) Step up to the banister.
	_play_walk(sprite, 0.0)
	if drawn:
		sprite.flip_h = vault_at_left_end(player.global_position.x)          # (the strips face a right-hand well; a left-hand one is their mirror)
		PlayerRig.set_pose(sprite, VAULT_STEP_POSE, 3.0, -1.0)               # his back-view walk, on its own clock
	var start_y: float = player.global_position.y
	var step := create_tween().set_parallel(true)
	step.tween_property(player, "global_position:y", start_y - VAULT_APPROACH, 0.22) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if sprite != null:
		step.tween_property(sprite, "scale", base_scale * VAULT_DEPTH_SCALE, 0.22)
	await step.finished
	if not is_instance_valid(player) or not is_instance_valid(pan_cam):
		return
	if drawn:
		# (2)+(3) Up, over the rail, and onto the top of it: his own drawing of it, scrubbed. The body stays on its feet line - the strip's cells carry the climb (VAULT_UP_POSE above).
		_vault_pose(0.0, sprite, VAULT_UP_POSE)
		var up := create_tween()
		up.tween_method(_vault_pose.bind(sprite, VAULT_UP_POSE), 0.0, 1.0, VAULT_UP_TIME)
		await up.finished
		if not is_instance_valid(player) or not is_instance_valid(pan_cam):
			return
	else:
		# (2) Up onto the rail: crouched, feet on the handrail.
		if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation("crouch_idle"):
			sprite.play("crouch_idle")
		var on_rail: float = VAULT_RAIL_TOP - VAULT_FEET
		var climb := create_tween()
		climb.tween_property(player, "global_position:y", on_rail, VAULT_CLIMB_TIME) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await climb.finished
		if not is_instance_valid(player) or not is_instance_valid(pan_cam):
			return
		# (3) Over: a little hop, then the drop behind the handrail. The camera follows the fall down one floor.
		_play_idle(sprite)
		var hop := create_tween()
		hop.tween_property(player, "global_position:y", on_rail - VAULT_HOP, VAULT_HOP_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await hop.finished
		if not is_instance_valid(player) or not is_instance_valid(pan_cam):
			return
	# The drop is seen below the lintel of the floor below's UP stairs, and the post's limit holds for all of it (round 53n: the rendered border check saw the idle arm 1.9 px over the
	# post on the last frames of the fall, before the landing's limit was armed). The hidden band is the gap; the post is the same x limit as the landing's. Joe's drawn drop is seen ABOVE the rail first,
	# in front of the open well of the floor he leaves (no louvred wall there, so no post to be behind): the limit waits until the strip is over and he is out of sight (`_vault_drop_pose`).
	var post: Vector2 = _post_band(player.global_position.x, DOWN_POST_X_RIGHT, DOWN_POST_X_LEFT)
	_set_shred(sprite, 999999.0, 1.0, Vector2(-999999.0, 999999.0) if drawn else post)
	var gap := vault_gap(floor_offset)
	if _shred_mat != null:
		_shred_mat.set_shader_parameter("gap_top", gap.x)
		_shred_mat.set_shader_parameter("gap_bottom", gap.y)
	var top_y: float = player.global_position.y
	var t_land: float = sqrt(2.0 * maxf(dest_y - top_y, 1.0) / VAULT_GRAVITY)
	if by_rope and injury <= 0:
		t_land = VAULT_ROPE_TIME              # hand over hand, not a fall (a slip is one)
	var cam_tw := create_tween()
	cam_tw.tween_property(pan_cam, "global_position:y", pan_cam.global_position.y + floor_offset, t_land + 0.12) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# (4) The drop: gravity, back to full size on the way (they arrive in front of the stairs below, not back by the banister).
	var fall := create_tween().set_parallel(true)
	if by_rope and injury <= 0:
		_hand_over_hand(t_land)
		fall.tween_property(player, "global_position:y", dest_y, t_land).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		fall.tween_property(player, "global_position:y", dest_y, t_land).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if sprite != null:
		fall.tween_property(sprite, "scale", base_scale, t_land)
	if drawn:
		# His drawing of the drop: its first frame is up the frame the body lets go, its last when the body is wholly behind the rail (`vault_swap_y`), where `_vault_drop_pose` hands him over to the idle.
		var t_swap: float = minf(sqrt(2.0 * maxf(vault_swap_y() - top_y, 1.0) / VAULT_GRAVITY), t_land)
		if by_rope and injury <= 0:                     # (when a body eased down the rope has gone that far: the sine's own inverse)
			t_swap = t_land / PI * acos(clampf(1.0 - 2.0 * (vault_swap_y() - top_y) / maxf(dest_y - top_y, 1.0), -1.0, 1.0))
		_vault_drop_pose(0.0, sprite, post)
		fall.tween_method(_vault_drop_pose.bind(sprite, post), 0.0, 1.0, t_swap)
	await fall.finished
	if not is_instance_valid(player):
		return
	if sprite != null and is_instance_valid(sprite):
		# The fall is over and he is crouched on the arrival spot, in front of the floor below's UP stairs. The crouch (and the hurt flash on it) is wider than the stairs' mouth: the rendered
		# border check (tools/stair_border_check.sh, round 53n) saw its arm reach 15 px over the newel post onto the louvred wall. The same limit as the stairs' landing turn holds
		# through the landing: no ceiling (the head is far below the opening's top), no slice (the contact shadow is back under him); the pan's end takes it off - when he stands again the
		# idle arm is 1.9 px wider than the mouth, so that is all the live scene shows over the post as it takes over (he stands in FRONT of the stairs there, as he always did).
		_to_ceiling_clip(sprite, -999999.0, post)
	# (5) Touchdown: the hurt lands WITH the body (as the balcony jump's), loud, crouched for a beat.
	_vault_land(player, sprite, base_scale, injury, land_pose)
	if land_pose == VAULT_FALL_POSE:
		# He tips back and sits (carried away from the post, `vault_fall_slide`), then gets up to stand on the arrival spot.
		var base_x: float = player.global_position.x
		var away: float = 1.0 if vault_at_left_end(base_x) else -1.0           # the post is on the left at a left-hand stairwell, so away is +x there
		var tumble := create_tween()
		tumble.tween_method(_vault_fall_step.bind(player, sprite, base_x, away), 0.0, 1.0, VAULT_FALL_DRAWN_TIME)
		await tumble.finished
		if is_instance_valid(player):
			player.global_position.x = base_x                                   # (the last step leaves it here already; a tween cut short must not leave him off the arrival spot)
	elif land_pose != "":
		var land := create_tween()
		land.tween_method(_vault_pose.bind(sprite, land_pose), 0.0, 1.0, VAULT_LAND_DRAWN_TIME)
		await land.finished
	else:
		await get_tree().create_timer(VAULT_LAND_TIME).timeout
	if is_instance_valid(sprite) and is_instance_valid(player):
		sprite.scale = base_scale
		_play_idle(sprite)


## The rope creaks and the hands slide on it, all the way down.
func _hand_over_hand(secs: float) -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p == null:
		return
	for k in 4:
		Foley.later(p, secs * (0.1 + 0.22 * float(k)), "cloth" if k % 2 == 0 else "creak", p.global_position, -11.0, 1.1)


## Ask the overlay for one of the vault's drawings at the fraction `f` of its strip. A tween's method: it asks on every frame of its beat, so the pose never lapses and nothing plays on its own clock.
func _vault_pose(f: float, sprite, pose: String) -> void:
	if sprite != null and is_instance_valid(sprite):
		PlayerRig.set_pose(sprite, pose, VAULT_POSE_TTL, clampf(f, 0.0, 1.0))


## One step of the backside landing (a tween's method): the strip at the fraction `f` of it, and the body carried away from the post by `vault_fall_slide(f)` of VAULT_FALL_SLIDE; `away` is -1 at a right-hand stairwell (the post is on
## the right) and +1 at a left-hand one.
func _vault_fall_step(f: float, player: Node2D, sprite, base_x: float, away: float) -> void:
	if player != null and is_instance_valid(player):
		player.global_position.x = base_x + away * VAULT_FALL_SLIDE * vault_fall_slide(f)
	_vault_pose(f, sprite, VAULT_FALL_POSE)


## The drop's drawing, scrubbed over the stretch of the fall he can be seen in (`f` 0 -> 1 as the body falls from where it let go to `vault_swap_y`). At the end - wholly behind the rail, hidden by the band - he is the upright
## idle he lands from: the pose cleared, unmirrored (the old vault never mirrored him), and the post's x limit goes on for the rest of the fall: the way out of the band, in the floor below's stairwell mouth.
func _vault_drop_pose(f: float, sprite, post: Vector2) -> void:
	if sprite == null or not is_instance_valid(sprite):
		return
	if f < 0.9999:
		_vault_pose(f, sprite, VAULT_OVER_POSE)
		return
	_play_idle(sprite)
	if sprite is AnimatedSprite2D:
		sprite.flip_h = false
	if _shred_mat != null and sprite.material == _shred_mat:
		_shred_mat.set_shader_parameter("shaft_min", post.x)
		_shred_mat.set_shader_parameter("shaft_max", post.y)


func _vault_land(player: Node2D, sprite: Node, base_scale: Vector2, injury: int, land_pose: String = "") -> void:
	if injury > 0 and not WorldState.god_mode and player.has_method("take_damage"):
		player.take_damage(injury)
		if player.has_method("flash_hurt"):
			player.flash_hurt()
	WorldState.emit_noise(player.global_position, WorldState.NOISE_RADIUS["run"], 1.0)
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = load("res://assets/audio/impacts/impactPlank_medium_00%d.ogg" % randi_range(0, 4))
	sfx.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	player.get_parent().add_child(sfx)
	sfx.global_position = player.global_position
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
	if sprite != null and is_instance_valid(sprite):
		if land_pose != "":
			_vault_pose(0.0, sprite, land_pose)            # his own landing, from its first frame, on the frame the body touches down; the tween in `_vault` takes it from here
			return
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation("crouch_idle"):
			sprite.play("crouch_idle")
		sprite.scale = Vector2(base_scale.x * 1.12, base_scale.y * 0.84)
		var squash := create_tween()
		squash.tween_property(sprite, "scale", base_scale, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _ascend(player: Node2D, sprite: Node, pan_cam: Camera2D, base_scale: Vector2,
		floor_offset: float, turn_x: float, turn_y: float, dest_y: float) -> void:
	# THE DESCENT, PLAYED BACKWARDS — nothing else. _descend above is correct and
	# signed off, so this invents no beats, no extra lines and no new constants:
	# it is _descend's four beats in reverse order, each undoing its partner, with
	# the same cut, the same clip direction (+1 throughout — the descent never
	# flips it), the same distances and the same easings.
	#
	#   descend (1) step UP onto the red line   <-> ascend (4) step DOWN off it
	#   descend (2) drop through the fixed cut  <-> ascend (3) climb up through it
	#   descend (3) turn, cut sweeps DOWN       <-> ascend (2) turn, cut sweeps UP
	#   descend (4) visible walk down           <-> ascend (1) visible walk up
	#
	# If you change a beat here, change its partner there — with ONE documented
	# exception, beat (2), which is explained at the beat itself. Every other
	# regression in this transition has been one side drifting from the other.
	var stand_y: float = player.global_position.y
	# The destination floor's own red line and cut — the SAME expressions the
	# descent uses for the floor it leaves.
	var line_center: float = dest_y - UP_STAIR_APPROACH
	var cut_y: float = line_center + UP_SHRED_FOOT

	var cross_est: float = maxf(_climb_time(absf(turn_x - player.global_position.x)), TURN_TIME)
	# Camera covers everything except the final step onto the floor — the mirror
	# of the descent, where it stays put for the opening step and moves for the
	# rest.
	var total: float = _climb_time(absf(turn_y - stand_y)) + cross_est \
		+ _climb_time(absf(line_center - turn_y))
	var cam_tw := create_tween()
	cam_tw.tween_property(pan_cam, "global_position:y",
		pan_cam.global_position.y + floor_offset, total) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# (1) The visible flight up the stairs, FRONT OF SCENE — whole and uncut, all
	#     the way to the blue line (turn_y). The player must NOT disappear here: a
	#     previous version clipped them against the stairwell opening's top edge
	#     and vanished them a few steps up, which is the bug this removes. The
	#     dematerialising happens in beat (2), as they cross behind the grey.
	#     (Round 53m: the descent's beat (3)/(4), this beat's partner, now cuts the head at
	#     the floor below's opening top - DOWN_OPENING_TOP - on the owner's marked
	#     screenshot, and the owner then asked for the same here: round 53n.)
	#     THE CEILING (round 53n): the only thing cut on this flight is what would be
	#     ABOVE the own floor's opening top, UP_OPENING_TOP - the last step's crown of a tall
	#     figure, in front of the lintel. It cuts nothing below that line, so he is still
	#     whole and visible on every step of the flight (the old clip, UP_SHAFT_TOP, sat 44 px
	#     over the standing line and vanished them a few steps up; this one is on the art's
	#     own top edge, 262, and tests/stair_transition_test.gd measures that).
	#     Armed from the first step: nothing of him is above the line until the last one.
	#     It is on a material with no cut_y (see _to_ceiling_clip) so the contact shadow
	#     stays under the boots, and beat (2)'s slice carries it on.
	#     THE POST (round 53n) is on from the first step too: he is inside the stairwell the whole
	#     of the climb, so nothing of him is ever on the wall's side of the post's inner edge (the
	#     back-view climb is drawn inside the mouth, so this cuts nothing on the flight itself),
	#     and the turn's slice carries it on as he walks back behind the wall.
	var post: Vector2 = _post_band(turn_x, UP_POST_X_RIGHT, UP_POST_X_LEFT)
	_clear_shred(sprite)
	_to_ceiling_clip(sprite, UP_OPENING_TOP, post)
	#     Round 53p: the floor he LEAVES - his back view (the second and third flights, on the floor above, are his front view).
	_play_walk(sprite, 0.0, "up", STAIRS_BACK_POSE)
	var flight1 := _stagger_y(player, stand_y, turn_y, sprite, STAIRS_BACK_POSE)
	await flight1.finished
	if not is_instance_valid(player) or not is_instance_valid(pan_cam):
		return

	# (2) The horizontal move past the grey, front of scene -> behind it. This is
	#     the exact MIRROR of the descent's landing turn (beat 3), which sweeps the
	#     cut down to REVEAL as they cross; this sweeps the same way to HIDE.
	#     clip_dir -1 discards ABOVE the cut, so starting the cut above their head
	#     (nothing clipped, fully visible on the blue line) and sweeping it DOWN
	#     past their feet eats the body head first, until they are wholly behind
	#     the scene by the end of the walk. Beat (3) then carries them up, hidden.
	#     Round 53o: the walk is his back three-quarter view (NE / NW), then his side view (E / W) - see UP_TURN_*;
	#     the walk's own tween below asks the overlay for each, and the first ask is made here so no frame of
	#     the plain walk (the 3/4 front view) shows before it.
	_play_walk(sprite, turn_x - player.global_position.x, "turn")
	var turn_from_x: float = player.global_position.x
	# The player is sliding out of view up the stairs now — let the floor's enemy
	# sound recede with them, instead of cutting off hard when it frees on arrival.
	_fade_enemy_sfx(AUDIO_FADE_DB, AUDIO_FADE_OUT)
	#     The ceiling goes on (round 53n): the cut starts at the head's top, which is over the
	#     opening's top, so for its first stretch the line - not the cut - is what hides the
	#     head, and the cut takes over below it. The mirror of the descent's beat (3), whose
	#     reveal runs under the same line. So does THE POST: he walks back BEHIND the stairwell's
	#     wall, so whatever of him is on the wall's side of the post's inner edge stays cut (the
	#     mirror of the descent's coming out from behind it).
	_set_shred(sprite, player.global_position.y - SHRED_TOP, -1.0, post, UP_OPENING_TOP)
	var leg2 := create_tween().set_parallel(true)
	leg2.tween_property(player, "global_position:x", turn_x, cross_est) \
		.set_trans(Tween.TRANS_LINEAR)
	if sprite != null:
		leg2.tween_method(_scrub_turn_pose.bind(sprite, player, turn_from_x, turn_x), 0.0, 1.0, cross_est)     # (after the move: it reads the body where the move just put it)
	if _shred_mat != null:
		leg2.tween_property(_shred_mat, "shader_parameter/cut_y",
			player.global_position.y + SHRED_BOTTOM, cross_est)
	if sprite != null:
		leg2.tween_property(sprite, "scale", base_scale * UP_DEPTH_SCALE, cross_est) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await leg2.finished
	if not is_instance_valid(player):
		return

	# (3) The climb into view on the new floor. The cut is PINNED to its step line
	#     and the player walks up through it — scalp, head, shoulders, a step at a
	#     time — to the red line.
	#
	#     The crop and the wall edge are dropped HERE, at the one moment nothing of
	#     the player is drawn: they are still far below the cut, so a release
	#     cannot be seen. Releasing them later snapped the sprite back to full
	#     width in front of the scene.
	#     Round 53p (owner: "backwards ... it only seems to affect the upper floor"): he comes OUT of the stairwell toward the camera now - the floor he ARRIVES on - so it is his FRONT view, not the back view that
	#     carried him up the lower floor's flight. The legs are all but out of sight here (he is fed through the cut at the platform's edge), so the strip drawn descending serves.
	_play_walk(sprite, 0.0, "up", STAIRS_FRONT_POSE)
	_set_shred(sprite, cut_y, 1.0)
	if sprite != null:
		var grow := create_tween()
		grow.tween_property(sprite, "scale", base_scale,
			_climb_time(absf(line_center - player.global_position.y))) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var flight2 := _stagger_y(player, player.global_position.y, line_center, sprite, STAIRS_FRONT_POSE)
	await flight2.finished
	if not is_instance_valid(player):
		return

	# (4) WALK DOWN off the red line onto the floor — the mirror of the descent
	#     stepping up onto it — and let the cut fall away past their feet AS THEY
	#     WALK. Sweeping it with the player standing still made them rematerialise
	#     on the spot; doing it during the step reads as walking out of the
	#     stairwell. By the time they land nothing is clipped, so taking the
	#     shader off is invisible.
	_play_walk(sprite, 0.0, "down", STAIRS_FRONT_POSE)
	var arrive_t: float = maxf(_climb_time(absf(dest_y - line_center)), UP_ARRIVE_REVEAL)
	if _shred_mat != null:
		var reveal := create_tween()
		reveal.tween_property(_shred_mat, "shader_parameter/cut_y",
			dest_y + SHRED_BOTTOM + 60.0, arrive_t)
	var flight3 := _stagger_y(player, line_center, dest_y, sprite, STAIRS_FRONT_POSE)
	await flight3.finished
	if sprite != null and is_instance_valid(sprite):
		_clear_shred(sprite)
	_play_idle(sprite)


func _fade_enemy_sfx(to_db: float, dur: float) -> void:
	# Tween the ENEMY SFX bus volume — enemy moans recede/return, music untouched.
	# Fire-and-forget; a later call just takes over. StairPan is an autoload, so
	# the tween survives the scene swap on arrival.
	var idx := AudioServer.get_bus_index(Game.ENEMY_BUS)
	if idx == -1:
		return
	var t := create_tween()
	t.tween_method(func(db: float): AudioServer.set_bus_volume_db(idx, db),
		AudioServer.get_bus_volume_db(idx), to_db, dur)


func _play_walk(sprite: Node, dir: float, mode: String = "", flight_pose: String = "") -> void:
	# The pan owns the body (is_cutscene), so the normal movement code is not
	# driving animation — play it explicitly, or the player slides/appears
	# without ever looking like they walked.
	if sprite == null or not is_instance_valid(sprite):
		return
	sprite.flip_h = dir < 0.0
	# `mode` "up" / "down": the climb or the descent of a flight has its own legs (knees lifted / careful steps), else the walk ("turn": the climb's landing walk, which has no template animation of its own: the walk).
	# The template's legs follow the DIRECTION of the flight; Joe's drawing follows the FLOOR (`flight_pose`, below)
	sprite.play(PlayerRig.stairs_anim(sprite, mode) if mode != "" else "walk")
	# Joe's flight clips (round 53o): held at frame 0 until the flight's driver (`_stagger_y`) scrubs them with the body. A flight names its view (round 53p: `flight_pose`, his back view on the floor he leaves, his front view
	# on the one he arrives on - see the consts); the landing walks ask by `mode` (the climb's starts in his back three-quarter view, the descent's in his side view, and their own driver, `_scrub_turn_pose`, carries
	# them on); the walks along the floor (mode "", no `flight_pose`) clear the pose and play as they did
	var pose: String = flight_pose if flight_pose != "" else stairs_pose(mode)
	PlayerRig.set_pose(sprite, pose, 3.0, 0.0 if pose != "" else -1.0)


## Joe's drawing for a beat that is not a flight yet (the descent's approach to the stairwell): `pose` held at its strip's first frame and unmirrored, for as long as it takes the flight to ask for it itself. Only Joe
## has a drawing to hold - another character has no overlay and keeps the animation it had (nothing changes for it). False when there was nothing to ask.
func _hold_stairs_pose(sprite: Node, pose: String) -> bool:
	if sprite == null or not is_instance_valid(sprite) or not PlayerRig.set_pose(sprite, pose, 3.0, 0.0):
		return false
	if sprite is AnimatedSprite2D:
		sprite.flip_h = false
	return true


func _play_idle(sprite: Node) -> void:
	if sprite != null and is_instance_valid(sprite):
		sprite.play("idle")
		PlayerRig.set_pose(sprite, "")


## The last flight that scrubbed Joe's drawing with the body: {serial, pose, from_y, to_y, steps} (empty before the first). Where its steps are, so the stair-transition test can check the strip and
## the facing against the steps the body REALLY took, frame by frame, from its height alone - a count of the rests it happened to see would break on any long frame.
var last_flight: Dictionary = {}
var _shred_mat: ShaderMaterial = null
var _shred_saved: Material = null
var _ceil_mat: ShaderMaterial = null   # the ceiling-only clip (see _to_ceiling_clip)


func shaft_band(a_x: float, b_x: float, margin: float) -> Vector2:
	# The stairwell's x extent, from the two stair positions the dog-leg runs
	# between (they sit either side of the shaft's centre). Returned as min/max so
	# the shader can crop the sprite to the opening.
	var centre: float = (a_x + b_x) * 0.5
	var half: float = absf(b_x - a_x) * 0.5 + margin
	return Vector2(centre - half, centre + half)


## The x limit the body wears for the walk ACROSS a landing (round 53n), as the shader's (shaft_min, shaft_max): at a stairwell on the corridor's RIGHT end (`turn_x` is the spawn x there) nothing is drawn
## beyond the post's inner edge `right_edge`, at one on the LEFT end nothing before `left_edge`; the other side is wide open. The edges are the caller's (DOWN_POST_X_* or UP_POST_X_*: split, never shared).
func _post_band(turn_x: float, right_edge: float, left_edge: float) -> Vector2:
	if turn_x > (SPAWN_LEFT_BOTTOM.x + SPAWN_RIGHT_BOTTOM.x) * 0.5:
		return Vector2(-999999.0, right_edge)
	return Vector2(left_edge, 999999.0)


func _set_shred(sprite: Node, cut_y: float, clip_dir: float = 1.0,
		band: Vector2 = Vector2(-999999.0, 999999.0),
		top: float = -999999.0) -> void:
	if sprite == null:
		return
	if _shred_mat == null:
		var sh := Shader.new()
		sh.code = SHRED_SHADER
		_shred_mat = ShaderMaterial.new()
		_shred_mat.shader = sh
	_remember_material(sprite)
	_shred_mat.set_shader_parameter("cut_y", cut_y)
	_shred_mat.set_shader_parameter("clip_dir", clip_dir)
	_shred_mat.set_shader_parameter("shaft_min", band.x)
	_shred_mat.set_shader_parameter("shaft_max", band.y)
	_shred_mat.set_shader_parameter("shaft_top", top)
	_shred_mat.set_shader_parameter("gap_top", 999999.0)
	_shred_mat.set_shader_parameter("gap_bottom", -999999.0)
	sprite.material = _shred_mat
	PlayerRig.sync_material(sprite)           # Joe's drawn figure is the hand-drawn overlay, not this sprite (which it hides): it is cut by the same material, on this very frame (round 53l)


## Put the body on the CEILING-ONLY clip (round 53m; the climb's flight too, 53n): the same shader on a second instance that sets `shaft_top` and never `cut_y`. Two materials, not one,
## because GroundShadow hides the contact shadow under ANY material that carries a `cut_y` (its feet are cut) - the stairs' own slice on a figure walking down (or up) the steps in
## full view would take the shadow from under his boots until the pan ended. The descent hands the body to it from the slice (beats 3 -> 4); the ascent starts on it (beat 1) and
## gives it to the slice at the turn (beat 2). `band` is the x limit it carries (`_post_band`; the default is wide open).
func _to_ceiling_clip(sprite: Node, line_y: float, band: Vector2 = Vector2(-999999.0, 999999.0)) -> void:
	if sprite == null or not is_instance_valid(sprite):
		return
	if _ceil_mat == null:
		var sh := Shader.new()
		sh.code = SHRED_SHADER
		_ceil_mat = ShaderMaterial.new()
		_ceil_mat.shader = sh
	_remember_material(sprite)
	_ceil_mat.set_shader_parameter("shaft_top", line_y)
	_ceil_mat.set_shader_parameter("shaft_min", band.x)               # (set EVERY time: this material outlives a pan, and a limit left on it would cut the next one's body)
	_ceil_mat.set_shader_parameter("shaft_max", band.y)
	sprite.material = _ceil_mat
	PlayerRig.sync_material(sprite)


## What the sprite wore before ANY of the pan's own materials went on, kept the first time and never replaced by one of them: `_clear_shred` gives it back whichever of the two the
## sprite ends on. (Each `_set_shred` used to save whatever the sprite wore at that moment, so a second slice on a sprite already wearing the first - the climb's - saved the pan's
## own material, and the climb now also starts on the ceiling clip, which would have been saved the same way.)
func _remember_material(sprite: Node) -> void:
	var worn: Material = sprite.material
	if worn == null or (worn != _shred_mat and worn != _ceil_mat):
		_shred_saved = worn


func _clear_shred(sprite: Node) -> void:
	if sprite != null and is_instance_valid(sprite) \
			and (sprite.material == _shred_mat or (_ceil_mat != null and sprite.material == _ceil_mat)):
		sprite.material = _shred_saved
		PlayerRig.sync_material(sprite)
	_shred_saved = null


func _climb_time(distance: float) -> float:
	# Walking pace: one step per tile of height. Duration follows distance, so a
	# taller floor simply takes longer rather than the steps getting faster.
	return maxf(_step_count(distance), 1) * STEP_TIME


func _step_count(distance: float) -> int:
	return maxi(int(round(absf(distance) / STEP_HEIGHT)), 1)


func _stagger_y(node: Node2D, from_y: float, to_y: float, sprite: Node = null, pose: String = "") -> Tween:
	# Climb in discrete steps instead of gliding: a short move, then a beat of
	# stillness, repeated — footfalls on stairs. With `sprite` and `pose` (Joe's
	# stairs clips, round 53o) the figure's own drawing is scrubbed with the body
	# for every move of the flight, so each step is a foot landing. The scrub runs
	# INSIDE this tween (a method tweener beside each move, after it, so it reads the
	# body where the move just put it): a second tween of its own could outlive the
	# flight by a frame and ask for the pose again after the walk / idle that follows
	# had cleared it.
	var tw := create_tween()
	var steps := _step_count(to_y - from_y)
	var dy: float = (to_y - from_y) / float(steps)
	var move_t: float = STEP_TIME * STEP_MOVE_FRACTION
	var hold_t: float = STEP_TIME - move_t
	# Only a figure with a hand-drawn overlay is DRIVEN (round 53p): another character's stairs are the template's own animation, which has both feet and is no business of a flight - the front view's
	# mirroring (the overlay's strip is ONE foot's step) used to reach their sprite too, flipping it on every other step of a descent from round 53o on.
	var drive: bool = pose != "" and sprite != null and PlayerRig.overlay_of(sprite) != null
	if drive:
		last_flight = {"serial": int(last_flight.get("serial", 0)) + 1, "pose": pose, "from_y": from_y, "to_y": to_y, "steps": steps}
	for i in range(steps):
		tw.tween_property(node, "global_position:y", from_y + dy * float(i + 1), move_t) \
			.set_trans(Tween.TRANS_LINEAR)
		if drive:
			tw.parallel().tween_method(_scrub_stairs_pose.bind(sprite, node, pose, from_y, to_y, steps), 0.0, 1.0, move_t)
		if hold_t > 0.0:
			tw.tween_interval(hold_t)
	if drive and pose == STAIRS_FRONT_POSE and STAIRS_FRONT_MIRROR:
		tw.tween_callback(_restore_flip.bind(sprite, sprite.flip_h))        # (the mirroring is the flight's: the facing the sprite came in with goes back when it is over)
	return tw


## Which of Joe's clips a `_play_walk` mode asks for: his back three-quarter view for the first stretch of the climb's landing walk ("turn", which the walk's own driver carries on into the side view), his side view for
## the first stretch of the descent's ("turn_down", which the same driver carries on into the front three-quarter view), none for a walk along the floor ("") - and none for a flight's direction ("up" / "down"): the view
## of a flight follows the FLOOR it is on, not the way it goes (round 53p), so each flight passes its own (`_play_walk`'s `flight_pose`).
static func stairs_pose(mode: String) -> String:
	if mode == "turn":
		return UP_TURN_DIAG_POSE
	if mode == "turn_down":
		return DOWN_TURN_SIDE_POSE
	return ""


## How many steps of the flight one pass of a stairs clip's strip is (see the consts' comment): 2 for the back view, 1 for the front view, and 1 for anything else (no strip of that name).
static func stairs_cycle_steps(pose: String) -> float:
	if pose == STAIRS_BACK_POSE:
		return STAIRS_BACK_CYCLE_STEPS
	if pose == STAIRS_FRONT_POSE:
		return STAIRS_FRONT_CYCLE_STEPS
	return 1.0


## How many steps a body at `y` has taken along the flight from `from_y` to `to_y` of `steps` steps: 0 at the top, `steps` at the end, the step in hand as a fraction. A body resting on a step is SNAPPED onto
## that whole step (float noise must not leave it a hair short of one, which would draw the strip's frame before the one it rests on).
static func stairs_steps_done(y: float, from_y: float, to_y: float, steps: int) -> float:
	if is_equal_approx(from_y, to_y) or steps < 1:
		return 0.0
	var done: float = clampf((y - from_y) / (to_y - from_y), 0.0, 1.0) * float(steps)
	if absf(done - roundf(done)) < 0.01:
		done = roundf(done)
	return done


## How far through his stairs strip a body at `y` is, 0..1 (the fraction the overlay is scrubbed to): `cycle_steps` steps of the flight are one pass of the strip, so the strip is back at its first frame (a foot down)
## each time a whole pass of steps is done. A flight of no length is at 0.
static func stairs_cycle(y: float, from_y: float, to_y: float, steps: int, cycle_steps: float = 2.0) -> float:
	return fposmod(stairs_steps_done(y, from_y, to_y, steps) / maxf(cycle_steps, 0.001), 1.0)


## Whether the front view is drawn mirrored for the step a body at `y` is on: every other step, the step IN HAND (a body resting at the end of step k is still on step k, so the figure does not flip while it
## stands; it flips the moment the next step begins). Always false for any other pose.
static func stairs_mirrored(pose: String, y: float, from_y: float, to_y: float, steps: int) -> bool:
	if pose != STAIRS_FRONT_POSE or not STAIRS_FRONT_MIRROR:
		return false
	var done: float = stairs_steps_done(y, from_y, to_y, steps)
	return int(maxf(ceilf(done - 0.0001) - 1.0, 0.0)) % 2 == 1


func _restore_flip(sprite, flip: bool) -> void:
	if sprite != null and is_instance_valid(sprite) and sprite is AnimatedSprite2D:
		sprite.flip_h = flip


var _step_heard := -1


func _scrub_stairs_pose(_t: float, sprite, body, pose: String, from_y: float, to_y: float, steps: int) -> bool:
	# Called on every frame of a step's move by the flight's own tween, once the body has moved: read where it IS and scrub Joe's drawing to match. Nothing asks for the pose in the beat between steps or
	# after the flight: it holds for STAIRS_POSE_TTL (longer than the beat), and the walk / idle that follows sets or clears it. True when it asked the overlay, false when the body or the sprite is gone.
	# (`sprite` and `body` are untyped on purpose: a typed parameter refuses an object that was freed after it was bound - an error in the engine's log for every frame of the move, before the guard below can say no.)
	if body == null or not is_instance_valid(body) or sprite == null or not is_instance_valid(sprite):
		return false
	var y: float = body.global_position.y
	# The facing is set BEFORE the frame is asked for, so a drawing is never asked for with the previous step's foot leading (the overlay mirrors the sprite in its own `_process`, after this tween, so the screen never
	# showed the other order - but nothing that reads the sprite from inside the ask should have to rely on that).
	if pose == STAIRS_FRONT_POSE and STAIRS_FRONT_MIRROR and sprite is AnimatedSprite2D:
		sprite.flip_h = stairs_mirrored(pose, y, from_y, to_y, steps)
	PlayerRig.set_pose(sprite, pose, STAIRS_POSE_TTL, stairs_cycle(y, from_y, to_y, steps, stairs_cycle_steps(pose)))
	var step := int(stairs_steps_done(y, from_y, to_y, steps))
	if step != _step_heard:                              # a foot on each step, as it is taken
		_step_heard = step
		Foley.at(body.get_parent(), "step_stair", body.global_position, -9.0)
	return true


## How far along a landing walk (the climb's, toward the wall; the descent's, out of it) a body at `x` is, 0..1 (0 where it starts, 1 where it ends). A walk of no length is at 0.
static func turn_progress(x: float, from_x: float, to_x: float) -> float:
	if is_equal_approx(from_x, to_x):
		return 0.0
	return clampf((x - from_x) / (to_x - from_x), 0.0, 1.0)


## Which of Joe's drawings the landing walk shows at progress `f`: his back three-quarter view (NE / NW) for the first UP_TURN_DIAG_SHARE of it, his side view (E / W) for the rest.
static func turn_pose(f: float) -> String:
	return UP_TURN_DIAG_POSE if f < UP_TURN_DIAG_SHARE else UP_TURN_SIDE_POSE


## The fraction of that drawing's strip (0..1) shown at progress `f`: each stretch plays from its strip's first frame through its span (UP_TURN_DIAG_SPAN / UP_TURN_SIDE_SPAN).
static func turn_scrub(f: float) -> float:
	var share: float = clampf(UP_TURN_DIAG_SHARE, 0.001, 0.999)
	if f < share:
		return clampf(f, 0.0, share) / share * UP_TURN_DIAG_SPAN
	return clampf(f - share, 0.0, 1.0 - share) / (1.0 - share) * UP_TURN_SIDE_SPAN


## Which of Joe's drawings the DESCENT's landing walk shows at progress `f`: his side view (W / E) from the start of it, his front three-quarter view (SW / SE) for the last DOWN_TURN_DIAG_SHARE.
static func down_turn_pose(f: float) -> String:
	return DOWN_TURN_SIDE_POSE if f < 1.0 - DOWN_TURN_DIAG_SHARE else DOWN_TURN_DIAG_POSE


## The fraction of that drawing's strip (0..1) shown at progress `f`: each stretch plays from its strip's first frame through its span (DOWN_TURN_SIDE_SPAN / DOWN_TURN_DIAG_SPAN).
static func down_turn_scrub(f: float) -> float:
	var side_share: float = clampf(1.0 - DOWN_TURN_DIAG_SHARE, 0.001, 0.999)
	if f < side_share:
		return clampf(f, 0.0, side_share) / side_share * DOWN_TURN_SIDE_SPAN
	return clampf(f - side_share, 0.0, 1.0 - side_share) / (1.0 - side_share) * DOWN_TURN_DIAG_SPAN


func _scrub_turn_pose(_t: float, sprite, body, from_x: float, to_x: float, down: bool = false) -> bool:
	# Called on every frame of a landing walk (`down`: the descent's, else the climb's) by the walk's own tween, once the body has moved (the same rule as the flights': a tween of its own could outlive the walk by a frame and
	# ask for the pose again after the next beat had set its own). Reads where the body IS and shows the drawing for that stretch. True when it asked the overlay, false when the body or the sprite is gone (untyped for the
	# reason above).
	if body == null or not is_instance_valid(body) or sprite == null or not is_instance_valid(sprite):
		return false
	var f: float = turn_progress(body.global_position.x, from_x, to_x)
	if down:
		PlayerRig.set_pose(sprite, down_turn_pose(f), DOWN_TURN_POSE_TTL, down_turn_scrub(f))
	else:
		PlayerRig.set_pose(sprite, turn_pose(f), UP_TURN_POSE_TTL, turn_scrub(f))
	return true


# --- floor geometry -------------------------------------------------------
# The corridor tilemap's TOP row is "junk": a handful of stray tiles (the yellow
# blocks) on an otherwise empty row, sitting above the real ceiling. Counting it
# made a floor measure taller than its solid content — that extra row was
# the dirty seam that showed between stacked floors. We strip those rows so a
# floor is exactly its solid content, then stack/frame against that.
const JUNK_ROW_FILL := 0.5   # a top row less than half-full is junk, not ceiling

# THE floor band, in world Y, shared by every corridor scene. building_floors'
# solid rows are 243..435 (12 tiles — the corridor was raised by two so the
# player has headroom to climb without clipping the ceiling); the hallway's tilemap is taller (243..483 — it carries
# blue filler above AND below the corridor), so deriving the band per-scene gave
# floor 30 a different zoom from floor 29 and showed that blue. Framing every
# corridor to this ONE band keeps the zoom identical across a stair trip and
# clips the filler.
const FLOOR_BAND_TOP := 243.0
const FLOOR_BAND_H := 192.0
# There is NO HUD bar any more (owner round 26c: "remove the bottom bar entirely"): the floor fills
# the whole 648px-tall screen and the HUD floats over it. (It was 120 while an opaque strip sat at
# y 528+; the parameter stays so a scene that ever needs a reserved band can still ask for one.)
const HUD_BAR_H := 0.0


func strip_junk_rows(tm: TileMapLayer) -> int:
	# Erase sparse rows off the TOP of the tilemap. Returns how many were removed.
	if tm == null or tm.tile_set == null:
		return 0
	var removed := 0
	while true:
		var r := tm.get_used_rect()
		if r.size.y <= 1 or r.size.x <= 0:
			break
		var row: int = r.position.y
		var filled := 0
		for col in range(r.position.x, r.position.x + r.size.x):
			if tm.get_cell_source_id(Vector2i(col, row)) != -1:
				filled += 1
		if float(filled) / float(r.size.x) >= JUNK_ROW_FILL:
			break   # a properly solid row — that's the real ceiling, stop
		for col in range(r.position.x, r.position.x + r.size.x):
			tm.erase_cell(Vector2i(col, row))
		removed += 1
	return removed


func clean_bounds(tm: TileMapLayer) -> Rect2:
	# The floor's solid extent in WORLD space (after junk rows are stripped).
	if tm == null or tm.tile_set == null:
		return Rect2()
	var r := tm.get_used_rect()
	var cell := tm.tile_set.tile_size
	var origin := tm.global_position
	var pos := Vector2(
		origin.x + r.position.x * cell.x * tm.scale.x,
		origin.y + r.position.y * cell.y * tm.scale.y)
	var size := Vector2(
		r.size.x * cell.x * tm.scale.x,
		r.size.y * cell.y * tm.scale.y)
	return Rect2(pos, size)


func floor_band(tm: TileMapLayer) -> Rect2:
	# Horizontal extent from the scene's own tilemap (corridors differ in width),
	# vertical extent from the SHARED band so every floor frames identically.
	var b := clean_bounds(tm)
	return Rect2(Vector2(b.position.x, FLOOR_BAND_TOP), Vector2(b.size.x, FLOOR_BAND_H))


func apply_floor_camera(cam: Camera2D, bounds: Rect2, hud_bar_h: float = HUD_BAR_H) -> void:
	# Scene-locked camera (the playtest ask): instead of the view floating freely
	# around the player, it is CLAMPED to the floor's own bounds — so walking to
	# either stairwell pushes the camera up against the end wall and it stops,
	# while the player keeps moving freely into the corner. No grey beside the
	# walls, none above the ceiling, none below the floor.
	#
	# Vertically the floor is framed EXACTLY into the area above the HUD bar, so
	# the limit range equals the view height and the camera simply cannot drift
	# up or down — which is also what keeps the stair pan clean.
	if cam == null or bounds.size.y <= 0.0:
		return
	var view := Vector2(1152.0, 648.0)
	var vp := cam.get_viewport()
	if vp != null:
		var vr := vp.get_visible_rect().size
		if vr.x > 1.0 and vr.y > 1.0:
			view = vr
	var play_h: float = maxf(view.y - hud_bar_h, 1.0)
	var z: float = play_h / bounds.size.y          # floor fills the play area
	cam.zoom = Vector2(z, z)
	var world_view_h: float = view.y / z           # includes the slice behind the HUD
	cam.limit_left = int(floor(bounds.position.x))
	cam.limit_right = int(ceil(bounds.position.x + bounds.size.x))
	cam.limit_top = int(floor(bounds.position.y))
	cam.limit_bottom = int(ceil(bounds.position.y + world_view_h))
	cam.limit_smoothed = false


func _floor_spacing(bf: Node) -> float:
	# One floor's world height, from its tilemap — the vertical distance between
	# equivalent points on adjacent (identical) floors. Junk rows are excluded
	# (they're stripped on build), so this is the SOLID height: floors stacked at
	# this pitch meet flush with no seam.
	var tm = bf.get_node_or_null("TileMapLayer")
	if tm == null or tm.tile_set == null:
		return 0.0
	var cell_y: float = float(tm.tile_set.tile_size.y)
	return tm.get_used_rect().size.y * cell_y * tm.scale.y


func _commit(target_floor: int) -> void:
	panning = false
	WorldState.current_floor = target_floor
	WorldState.on_floor_arrived(target_floor)
	HUD.update_floor_label()
	get_tree().change_scene_to_file(scene_for_floor(target_floor))
