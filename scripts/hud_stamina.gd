extends Control

# The STAMINA BAR - what the player reads their breath from. Owner round 26 ("a single dynamic bar that depletes and fills"); rebuilt round 54d for stamina as a RESOURCE
# (docs/STAMINA.md "The bar"; the owner: no numbers, "we can certainly improve the stamina bar look").
#
# It reads in SHOVES. The bottom block of the bar is the RESERVE (the emergency section that refills by itself): a distinct brass block, set off from the rest by a notch. Above
# it the bar is cut into push-sized CELLS - one cell is one shove, so "five shoves from a full bar" is simply five cells (Joe's are narrower, his shove is cheaper; the Super's
# are wider). The notch and the cell dividers are measured off the character's real numbers every frame (`set_context`), so a perk, a boon or another character re-cuts them.
#
#   spending / filling .. the fill EASES toward the true value, a lighter TAIL trails behind what was just spent, and a highlight sweeps along it as it fills
#   in the reserve ...... the lit block warms from brass to amber to red as the reserve empties
#   running it down ..... (in the reserve, the points still falling) the block PULSES hot
#   catching breath ..... (in the reserve, in the scavenge stance - or down on the floor - and refilling) the block BREATHES: a slow, calm swell
#   a collapse .......... one FLASH across the bar, then it sits dim with a red edge until they are up
#   ADRENALINE .......... (the Adrenaline Junkie surge: a run costs nothing in the reserve) a GLOW round the bar, FLICKERING for its last 2 seconds
#
# LOGIC and LOOK are apart on purpose, because the owner will re-skin this with the Pixel Lab pass: what the bar is doing is decided by the static functions below and the `fx`
# flags (pinned in tests/stamina_bar_test.gd); `paint()` is the ONLY place a colour or a size is chosen - it turns that into a list of rectangles - and `_draw()` just draws the
# list. A re-skin replaces `paint()` (and keeps `set_values` / `set_context` / `fx`). Reduce flashing (SettingsManager.reduce_flashing) calms the flash and the flicker into slow fades.
# Pure display; never takes the mouse.

const EASE_RATE := 9.0                    # how fast the fill follows the true value (per second)
const TAIL_DELAY := 0.28                  # seconds a spent chunk stays lit before the tail catches up
const TAIL_RATE := 4.0                    # how fast the tail closes on the fill once its delay is over (per second)
const FALL_HOLD := 0.4                    # seconds after a drop that the bar still counts as "being run down"
const FLASH_TIME := 0.7                   # the collapse flash fades over this long
const BREATH_PERIOD := 3.2                # seconds one slow breath takes (refilling in the reserve)
const HOT_PERIOD := 0.55                  # seconds one hot pulse takes (running the reserve down)
const GLOW_PERIOD := 1.1                  # seconds one slow throb of the Adrenaline glow takes
const MIN_CELL_PX := 3.0                  # a cell narrower than this keeps no divider (a very deep bar)
const MAX_CELLS := 64
const EPS_PTS := 0.001

const TRACK := Color(0.09, 0.085, 0.10, 0.92)
const EDGE := Color(0.29, 0.275, 0.32, 1.0)
const EDGE_DOWN := Color(0.62, 0.17, 0.15, 1.0)     # down on the floor: a red edge
const DIV := Color(0.045, 0.043, 0.055, 1.0)        # the notch and the cell dividers
const CALM := Color(0.86, 0.80, 0.55, 1.0)          # the cells: a warm pale gold - not another green
const BANKED := Color(0.71, 0.52, 0.27, 1.0)        # the reserve, untouched: a deeper brass than the gold above it, so it reads as a different block
const WARM := Color(0.93, 0.58, 0.22, 1.0)
const HOT := Color(0.90, 0.26, 0.22, 1.0)
const TAIL := Color(1.0, 0.95, 0.80, 0.55)
const GLOW := Color(1.0, 0.88, 0.52, 1.0)           # the Adrenaline glow

var target: float = 1.0                   # the true stamina fraction 0..1
var shown: float = 1.0                    # the eased fill
var tail: float = 1.0                     # the lagging "just spent" edge (>= shown)

# what the game last told the bar (set_values / set_context): the true points, the bar's size, the reserve line, one shove, the stance, the surge clock, whether they are down
var cur_pts: float = StaminaRules.BAR
var max_pts: float = StaminaRules.BAR
var line_pts: float = StaminaRules.RESERVE_LINE
var push_pts: float = StaminaRules.PUSH_COST
var scavenging: bool = false
var surge_left: float = 0.0
var down: bool = false
var fx: Dictionary = {}                   # what the bar is doing right now (effects()): the look reads ONLY this

var _tail_wait: float = 0.0
var _fall_timer: float = 0.0              # > 0 for FALL_HOLD seconds after the points last dropped
var _flash: float = 0.0                   # 1 at the moment of a collapse, fading to 0
var _sweep: float = 0.0
var _t: float = 0.0                       # the bar's own clock (real time: it keeps flowing in the quick wheel's slow motion)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
	_refresh()


# ---- LOGIC: pure functions (tested) ---------------------------------------------------------------------------------------------------------------------------------------------

## Where each push-sized CELL ends, as a fraction of the bar, counting up from the reserve line (the last entry is always 1.0: a part-cell that tops the bar off, from perks, ends
## there). 100 points, a reserve of 20 and a shove of 16 give 36 / 52 / 68 / 84 / 100 - five cells; a cheaper shove (Joe's 12) cuts more, narrower ones.
static func segment_edges(maximum: float, line: float, push: float) -> PackedFloat32Array:
	var edges := PackedFloat32Array()
	var m: float = maxf(maximum, 0.001)
	var l: float = clampf(line, 0.0, m)
	if push <= 0.0 or l >= m:
		edges.append(1.0)
		return edges
	var at: float = l + push
	while at < m - 0.0001 and edges.size() < MAX_CELLS:
		edges.append(at / m)
		at += push
	edges.append(1.0)
	return edges


## The colour of the lit part of the reserve: brass while it is whole, warming to amber and then red as `r` (the share of the reserve left, 0..1) runs out.
static func reserve_colour(r: float) -> Color:
	r = clampf(r, 0.0, 1.0)
	if r >= 0.5:
		return WARM.lerp(BANKED, (r - 0.5) / 0.5)
	return HOT.lerp(WARM, r / 0.5)


## One slow breath, 0..1..0, over BREATH_PERIOD seconds (it starts at rest).
static func breath(t: float) -> float:
	return 0.5 - 0.5 * cos(TAU * t / BREATH_PERIOD)


## How bright the Adrenaline glow is at time `t` while it FLICKERS (its last SURGE_WARN seconds), 0..1. Normally a hard, irregular stutter; with reduce flashing a gentle 1.5 Hz fade
## that never goes dark.
static func flicker(t: float, calm: bool) -> float:
	if calm:
		return 0.6 + 0.4 * sin(TAU * 1.5 * t)
	var a: float = sin(t * 41.0) + 0.7 * sin(t * 17.0 + 1.3)
	return 1.0 if a > -0.15 else 0.15


## The wash laid over the whole bar at the moment of a collapse, `f` (1 -> 0) of the way through its fade. Reduce flashing swaps the white-hot flash for a soft red wash.
static func flash_wash(f: float, calm: bool) -> Color:
	if calm:
		return Color(0.85, 0.25, 0.22, 0.45 * f)
	return Color(1.0, 0.86, 0.80, 0.85 * f)


## WHAT THE BAR IS DOING, from the game's numbers - the whole of the look's decisions in five flags:
##   glow      the Adrenaline surge is on and the character is in the reserve (a run is free): not while down
##   flicker   ...and it is in its last SURGE_WARN seconds
##   hot       in the reserve and the points have just dropped (a run, a combat walk or an emergency shove is eating the reserve): not while down, not mid-surge
##   breathing the reserve is refilling: strictly under the line, and in the scavenge stance - or down on the floor, which refills whatever the stance
##   down      collapsed on the floor
static func effects(stamina: float, line: float, scavenge: bool, surge: float, is_down: bool, falling: bool) -> Dictionary:
	var inside: bool = StaminaRules.in_reserve(stamina, line)
	var below: bool = stamina < line - EPS_PTS
	var glow: bool = not is_down and StaminaRules.free_run(surge, stamina, line)
	var hot: bool = inside and falling and not is_down and not glow
	return {
		"down": is_down,
		"glow": glow,
		"flicker": glow and surge <= StaminaRules.SURGE_WARN,
		"hot": hot,
		"breathing": below and (scavenge or is_down) and not hot and not glow,
	}


# ---- LOGIC: the bar's state ------------------------------------------------------------------------------------------------------------------------------------------------------

## The stamina changed (the game calls this through HUD.update_stamina): the same numbers as ever.
func set_values(current: float, maximum: float) -> void:
	max_pts = maxf(maximum, 0.001)
	var t: float = clampf(current / max_pts, 0.0, 1.0)
	if t < target - 0.0005:
		_tail_wait = TAIL_DELAY                 # spending: hold the tail where it was
		_fall_timer = FALL_HOLD                 # ...and in the reserve the block pulses hot while it is being run down
	cur_pts = clampf(current, 0.0, max_pts)
	target = t
	_refresh()
	queue_redraw()


## What the stamina's numbers MEAN right now - fed every frame by the HUD, because a free (Adrenaline) run changes no stamina and so fires no `set_values`: the reserve line, one
## shove's cost, the stance, the surge clock, and whether the character is down. A collapse (down arriving) fires the one flash.
func set_context(line: float, push: float, scavenge: bool, surge: float, is_down: bool) -> void:
	line_pts = line
	push_pts = push
	scavenging = scavenge
	surge_left = surge
	if is_down and not down:
		_flash = 1.0
	down = is_down
	_refresh()
	queue_redraw()


func _refresh() -> void:
	fx = effects(cur_pts, line_pts, scavenging, surge_left, down, _fall_timer > 0.0)


func is_recharging() -> bool:
	return target > shown + 0.002


## In the reserve: at or under the line (the bar is down to its emergency section).
func in_reserve() -> bool:
	return StaminaRules.in_reserve(cur_pts, line_pts)


func _animating() -> bool:
	return bool(fx.get("breathing", false)) or bool(fx.get("hot", false)) or bool(fx.get("glow", false)) or bool(fx.get("down", false)) or _flash > 0.0


func _process(delta: float) -> void:
	# Real time: it must keep flowing while the quick wheel slows the game down.
	var dt: float = delta / maxf(Engine.time_scale, 0.05)
	_t += dt
	var was: float = shown
	shown = lerpf(shown, target, clampf(dt * EASE_RATE, 0.0, 1.0))
	if absf(shown - target) < 0.0004:
		shown = target
	if _tail_wait > 0.0:
		_tail_wait -= dt
	else:
		tail = lerpf(tail, shown, clampf(dt * TAIL_RATE, 0.0, 1.0))
	if tail < shown:
		tail = shown
	if _fall_timer > 0.0:
		_fall_timer = maxf(_fall_timer - dt, 0.0)
	if _flash > 0.0:
		_flash = maxf(_flash - dt / FLASH_TIME, 0.0)
	if is_recharging():
		_sweep = fposmod(_sweep + dt * 0.9, 1.0)
	_refresh()
	if absf(shown - was) > 0.00001 or tail > shown + 0.0005 or is_recharging() or _animating():
		queue_redraw()


# ---- LOOK: the only place a colour or a size is chosen -------------------------------------------------------------------------------------------------------------------------

func _calm() -> bool:
	return SettingsManager.reduce_flashing


## The bar as a list of [Rect2, Color], back to front, for a bar `w` x `h` (the rectangles may reach a pixel or two OUTSIDE it: the glow). Pure of the scene tree, so a test can
## read it - and a re-skin replaces this and nothing else.
func paint(w: float, h: float) -> Array:
	var out: Array = []
	var iw: float = maxf(w - 2.0, 1.0)
	var ih: float = maxf(h - 2.0, 1.0)
	var calm: bool = _calm()
	var is_down: bool = bool(fx.get("down", false))
	var glow: bool = bool(fx.get("glow", false))
	var hot: bool = bool(fx.get("hot", false))
	var lf: float = clampf(line_pts / max_pts, 0.0, 0.9)           # the reserve, as a share of the bar
	var hot_wave: float = 0.5 + 0.5 * sin(TAU * _t / HOT_PERIOD)
	var glow_wave: float = 0.5 + 0.5 * sin(TAU * _t / GLOW_PERIOD)
	# the Adrenaline glow: two thin rings just outside the bar, steady and throbbing slowly - or flickering in its last seconds
	if glow:
		var a: float = flicker(_t, calm) if bool(fx.get("flicker", false)) else 0.7 + 0.3 * glow_wave
		_ring(out, w, h, 0.0, 1.0, Color(GLOW.r, GLOW.g, GLOW.b, 0.60 * a))
		_ring(out, w, h, 1.0, 1.0, Color(GLOW.r, GLOW.g, GLOW.b, 0.26 * a))
	# the empty track, and what was just spent trailing the fill
	out.append([Rect2(0.0, 0.0, w, h), TRACK])
	var sx: float = 1.0 + iw * shown
	var tx: float = 1.0 + iw * tail
	if tx > sx + 0.5:
		out.append([Rect2(sx, 1.0, tx - sx, ih), TAIL])
	# the lit fill: the reserve's share (brass, warming as it empties), then the cells' (gold)
	var rc: Color = reserve_colour(1.0 if lf <= 0.0 else shown / lf)
	var cc: Color = CALM
	if is_down:
		rc = rc.darkened(0.45)
		cc = cc.darkened(0.45)
	elif glow:
		rc = GLOW.lerp(Color.WHITE, 0.35 * glow_wave)
	elif hot:
		rc = rc.lerp(Color(1.0, 0.88, 0.82), 0.55 * hot_wave)
	if bool(fx.get("breathing", false)):
		rc = rc.lerp(Color.WHITE, 0.30 * breath(_t))
	var reserve_end: float = minf(shown, lf)
	if reserve_end > 0.0:
		out.append([Rect2(1.0, 1.0, iw * reserve_end, ih), rc])
	if shown > lf:
		out.append([Rect2(1.0 + iw * lf, 1.0, iw * (shown - lf), ih), cc])
	if shown > 0.0:
		# a lighter top row and a darker bottom row give the lit part its volume without more colours; the leading edge catches the light
		out.append([Rect2(1.0, 1.0, iw * shown, 1.0), Color(1, 1, 1, 0.22)])
		out.append([Rect2(1.0, h - 2.0, iw * shown, 1.0), Color(0, 0, 0, 0.18)])
		if is_recharging() and not bool(fx.get("breathing", false)):
			# the refill sweep: a soft highlight travelling along the lit part (an Ice Pack, a rest)
			var cx: float = 1.0 + iw * shown * _sweep
			var x0: float = maxf(cx - 9.0, 1.0)
			var x1: float = minf(cx + 9.0, 1.0 + iw * shown)
			if x1 > x0:
				out.append([Rect2(x0, 1.0, x1 - x0, ih), Color(1, 1, 1, 0.22)])
		out.append([Rect2(sx - 1.0, 1.0, 1.0, ih), Color(1, 1, 1, 0.5)])
	# the notch at the reserve line, and a divider at the end of every cell
	if lf > 0.0:
		out.append([Rect2(floorf(1.0 + iw * lf) - 1.0, 1.0, 2.0, ih), DIV])
	if iw * push_pts / max_pts >= MIN_CELL_PX:
		var edges: PackedFloat32Array = segment_edges(max_pts, line_pts, push_pts)
		for i in range(edges.size() - 1):
			out.append([Rect2(floorf(1.0 + iw * edges[i]), 1.0, 1.0, ih), DIV])
	# the frame: grey, red while it is run down, gold while the surge lasts, dark red while down
	var edge: Color = EDGE
	if is_down:
		edge = EDGE_DOWN
	elif glow:
		edge = GLOW.darkened(0.25)
	elif hot:
		edge = EDGE.lerp(HOT, 0.4 + 0.5 * hot_wave)
	out.append([Rect2(0.0, 0.0, w, 1.0), edge])
	out.append([Rect2(0.0, h - 1.0, w, 1.0), edge])
	out.append([Rect2(0.0, 1.0, 1.0, h - 2.0), edge])
	out.append([Rect2(w - 1.0, 1.0, 1.0, h - 2.0), edge])
	# the collapse flash, over everything
	if _flash > 0.0:
		out.append([Rect2(0.0, 0.0, w, h), flash_wash(_flash, calm)])
	return out


## A rectangular ring `thick` wide, `gap` pixels outside the bar, as four rectangles.
static func _ring(out: Array, w: float, h: float, gap: float, thick: float, col: Color) -> void:
	var x0: float = -gap - thick
	var y0: float = -gap - thick
	var ww: float = w + 2.0 * (gap + thick)
	var hh: float = h + 2.0 * (gap + thick)
	out.append([Rect2(x0, y0, ww, thick), col])
	out.append([Rect2(x0, y0 + hh - thick, ww, thick), col])
	out.append([Rect2(x0, y0 + thick, thick, hh - 2.0 * thick), col])
	out.append([Rect2(x0 + ww - thick, y0 + thick, thick, hh - 2.0 * thick), col])


func _draw() -> void:
	for item in paint(size.x, size.y):
		draw_rect(item[0], item[1])
