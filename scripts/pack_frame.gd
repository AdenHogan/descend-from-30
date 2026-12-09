class_name PackFrame
extends RefCounted

# THE PACK'S FRAME (owner 2026-12-09: "I'd like to reposition the item wheel when opening the pack to the side of the player… it would be nice to see
# the wheel to the left and the player rummaging to the side… a tidy camera pan when opening and closing the pack").
#
# The camera follows the player, so a kneeling player stands dead centre and the ring (436 px across on a 648 px screen) used to be squeezed down over their head. Now
# the camera STEPS ASIDE while the pack is open: the player is slid right of centre, the ring sits on their LEFT, and the whole picture — ring, gap, player and the
# bag they kneel at — is centred on the screen. This file is the arithmetic, all of it pure (no nodes, no tree) so a test can pin every number:
#
#   • damp()    a critically damped spring — the pan is driven by it, so it eases in, never overshoots, and an interruption (stand up half way through the kneel,
#               kneel again half way through the stand) turns round smoothly with no kink, which a restarted tween cannot do;
#   • plan()    where the camera should stand and where the ring goes, for a player at x with the camera's limits, zoom and offset: the ring on the LEFT when it fits
#               (the owner's wish), the right when it doesn't, as much pan as the room has slack for and NEVER more — a flat's end walls are drawn from where the
#               camera stands pinned at each end, so a pan that passed the limit would show the void behind them.
#
# The player drives the spring each frame (player.gd `_pack_cam_tick`) through the Camera2D's own `position.x`, NOT its `offset`: the engine clamps `position` to the
# limits (a pan can never leave the room) while `offset` is applied AFTER the clamp and is the channel the tutorial's look-at and the hide screen's push-in already use
# (docs/BACKPACK.md "The frame"). Measured in Godot 4.6: offset -100 pinned at the left limit shows 100 px beyond it; position -100 shows none.

## Spring stiffness (rad/s). 12 → half way in 0.14 s, 90 % in 0.32 s, 97 % at 0.45 s (the kneel is 0.45 s long, so the ring appears as the pan lands).
const OMEGA := 12.0
## Screen px between the ring's dark disc and the nearest thing of the player's (their leg, or the bag when they face the ring).
const GAP := 14.0
## How far (world px, from the player's origin) the kneeling body reaches on the side AWAY from the bag, and how far the bag does on its side (measured off the corridor capture, docs/BACKPACK.md).
const LEG_REACH := 22.0
const BAG_REACH := 38.0
## The ring's centre sits at this fraction of the screen's height: the MIDDLE (owner 2026-12-09, of the first try that put it level with the kneeling player's chest, 40 px below their origin:
## "It's still too low. I'd like the wheel to be in the centre of the screen and to the left. So not too high not too low"). It no longer follows the player's height at all.
const CENTRE_Y := 0.5
## Screen px the ring's dark disc keeps clear of the top and bottom edges.
const EDGE := 2.0
## A spring this close to its target, and this slow, is at rest (the camera is handed back exactly as it was).
const REST_X := 0.05
const REST_V := 0.5


## One step of a critically damped spring: x (position) and v (velocity) toward `target`; returns Vector2(x, v). Exact for ANY dt (no integration error, no blow-up at a long frame).
static func damp(x: float, v: float, target: float, omega: float, dt: float) -> Vector2:
	var d: float = x - target
	var e: float = exp(-omega * dt)
	var t: float = (v + omega * d) * dt
	return Vector2(target + (d + t) * e, (v - omega * t) * e)


static func at_rest(x: float, v: float, target: float) -> bool:
	return absf(x - target) < REST_X and absf(v) < REST_V


## Where Camera2D puts its centre for a follow target `target_x`: clamped to [lo, hi] (the limits, less half the view each side) — and in a room NARROWER than the view (lo > hi: the
## maintenance room is 416 wide, the view 419) it stands dead in the middle of the room whatever the target. Mirrors Godot 4.6 (tests/pack_frame_test.gd checks both cases against a
## real Camera2D, so a change in the engine fails there, not in a player's flat).
static func centre_for(target_x: float, lo: float, hi: float) -> float:
	if lo > hi:
		return (lo + hi) * 0.5
	return clampf(target_x, lo, hi)


## The centres the camera can stand at: [lo, hi], or the single point in the middle of a room narrower than the view (it cannot be moved there at all).
static func centre_range(lo: float, hi: float) -> Vector2:
	if lo > hi:
		var mid: float = (lo + hi) * 0.5
		return Vector2(mid, mid)
	return Vector2(lo, hi)


## Screen x of world x `px` for a camera centred at `centre_x` (+ its post-clamp `offset`), at zoom `z`, on a screen `w` wide.
static func screen_x(px: float, centre_x: float, off: float, z: float, w: float) -> float:
	return w * 0.5 + (px - (centre_x + off)) * z


## The ONE vertical rule for a pack ring in EVERY layout (the frame beside the player, the old place above the head, beside a found item's tag): the wanted centre, moved just far enough that the
## WHOLE dark disc is on the screen, top and bottom (owner 2026-12-09: "We don't want any clipping from the top or bottom of the camera"). A ring cut off by the edge reads as a mistake.
static func ring_y(want_y: float, ring_r: float, screen_h: float) -> float:
	var top: float = ring_r + EDGE
	var bottom: float = screen_h - ring_r - EDGE
	if bottom < top:
		return screen_h * 0.5                                   # a screen too short for the whole disc: cut it evenly, top and bottom, never only at the bottom
	return clampf(want_y, top, bottom)


## Where the frame puts the ring's centre, vertically: the middle of the screen (`CENTRE_Y`), whole disc on it.
static func frame_y(ring_r: float, screen_h: float) -> float:
	return ring_y(screen_h * CENTRE_Y, ring_r, screen_h)


## The frame for a player at world x `px`. `a` carries:
##   px, target_x   the player's x, and where the camera would follow to with NO pan (its unclamped target)
##   lo, hi         the camera centre's limits (limit_left + half the view, limit_right - half the view)
##   zoom, offset_x, screen_w   the camera's zoom, its post-clamp offset, the screen's width
##   facing         -1 / +1: the way the player kneels (the bag is on that side)
##   depth          0.5..1: how much smaller a set-back / balcony player is drawn (their reach shrinks with them)
##   ring_r, ring_half   the ring's dark disc radius (what must not touch the player), and its reach on screen (what must stay whole on the screen)
## Returns {ok, side, shift, cx, sx, ring_x} — side -1 = the ring on the player's LEFT; shift = how far the camera centre moves from where it stands with no pan (world px, always inside
## the slack: the camera never passes a limit); cx = where it ends up; sx = the player's screen x then; ring_x = the ring's screen centre x. {ok: false, shift: 0} = no frame fits (keep the old layout).
static func plan(a: Dictionary) -> Dictionary:
	var px: float = float(a.get("px", 0.0))
	var lo: float = float(a.get("lo", -1.0e9))
	var hi: float = float(a.get("hi", 1.0e9))
	var z: float = float(a.get("zoom", 1.0))
	var w: float = float(a.get("screen_w", 1152.0))
	var off: float = float(a.get("offset_x", 0.0))
	var facing: float = -1.0 if float(a.get("facing", 1.0)) < 0.0 else 1.0
	var depth: float = clampf(float(a.get("depth", 1.0)), 0.5, 1.0)
	var ring_r: float = float(a.get("ring_r", 246.0))
	var ring_half: float = float(a.get("ring_half", 218.0))
	if z <= 0.0 or w <= 0.0:
		return {"ok": false, "shift": 0.0}
	var span: Vector2 = centre_range(lo, hi)
	var cx0: float = centre_for(float(a.get("target_x", px)), lo, hi)
	for side in [-1.0, 1.0]:                                      # the LEFT first: the owner asked for the ring there; the right only when the left will not fit
		var near: float = (BAG_REACH if facing == side else LEG_REACH) * depth * z          # on the ring's side of the player: the bag, if they kneel toward the ring
		var far: float = (BAG_REACH if facing == -side else LEG_REACH) * depth * z
		var want_sx: float = w * 0.5 - side * (near + GAP + 2.0 * ring_r - far) * 0.5        # ring + gap + player + bag, centred on the screen
		var want_cx: float = px - (want_sx - w * 0.5) / z - off                                # the camera centre that puts the player there
		var cx: float = clampf(want_cx, span.x, span.y)                                       # as much as the room has slack for
		var sx: float = screen_x(px, cx, off, z, w)
		var ring_x: float = sx + side * (near + GAP + ring_r)
		if ring_x - ring_half >= 0.0 and ring_x + ring_half <= w:
			return {"ok": true, "side": int(side), "shift": cx - cx0, "cx": cx, "sx": sx, "ring_x": ring_x}
	return {"ok": false, "shift": 0.0}
