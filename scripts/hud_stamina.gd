extends Control

# THE STAMINA ARC - what the player reads their breath from. Rebuilt round 75 (the owner: "such an integral part of the game systems and it's this drab brownish thin looking line"; "an intuitive
# arc that wraps around our UI avatar"; "a bit closer to the head"; and against every earlier look: no frames, no boxes, nothing like a pressure gauge). Round 76 (of the arc over the head: "looks like
# clown hair"; "going down from the left side of the avatar and arc under past the shoulder... wider at the top and gradually as it becomes red have it become more slender until it eventually just
# peters out to one pixel about halfway across the avatar body"): a crescent in the game's own big pixels, thick and green beside the head, down round the shoulder and in front of it, to one red
# pixel under the middle of the chest. It dries up from the green end down toward the red as it is spent. Round 77 (of that: "limp and the arc itself is lopsided, it's not really a good arc... I still
# think of Viewtiful Joe, and other games that have very stylised UI bars with popping colour"): one true circle the figure stands IN, clear of the screen's edge all the way round, drawn at half the
# avatar's pixel (as the line round the figure is) so that it curves; lit like something solid - a gloss along it, a shaded inside - in clean bright colour, with a slanted end, a white-hot edge where the
# breath stands, sparks off that edge while it is being spent and a pop when it is full again.
#
# The red end is the RESERVE (the emergency section that refills by itself), measured off the character's real numbers every frame (`set_context`): a deep
# reserve is a longer red, whoever is playing and whatever perks they carry. (The old bar's shove-sized cells went: nicks in the arc looked like dirt on it.)
#
#   spending / filling .. the fill EASES toward the true value, a lighter TAIL trails behind what was just spent, and a highlight runs along it as it fills
#   in the reserve ...... the red deepens as the reserve empties
#   running it down ..... (in the reserve, the points still falling) the block PULSES hot
#   catching breath ..... (in the reserve, in the scavenge stance - or down on the floor - and refilling) the block BREATHES: a slow, calm swell
#   a collapse .......... one FLASH across the bar, then it sits dim with a red edge until they are up
#   ADRENALINE .......... (the Adrenaline Junkie surge: a run costs nothing in the reserve) a GLOW round the bar, FLICKERING for its last 2 seconds
#
# LOGIC and LOOK are apart on purpose, so a re-skin touches one function: what the bar is doing is decided by the static functions below and the `fx`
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
const EPS_PTS := 0.001

const PAD := Vector2i(2, 0)               # how far the crescent stands out past the avatar's own cell, to the left
const CELLS := Vector2i(30, 27)           # the avatar's cell (scripts/hud_avatar.gd) and PAD: one grid, so their pixels line up. It is drawn IN FRONT of the figure
const FINE := 2                           # its own pixels to one of the avatar's
const CENTRE := Vector2(17.5, 11.0)       # the middle of the circle, in the avatar's pixels
const RADIUS := 15.0                      # its outer edge: one true circle, from end to end; the thickness goes inward
const THIN := 0.5
const THICK := 6.0
const FROM := 78.0                        # degrees: under the middle of the chest ...
const TO := 236.0                         # ... round by the left to beside the top of the head
const SLANT := 0.10                       # its top is cut on a slant: the outer edge runs this much further along
const LEAD := 0.018                       # the white-hot edge where the breath stands
const POP_TIME := 0.35                    # full again: a pop of light this long

const INK := Color(0.07, 0.055, 0.08, 1.0)          # the thin dark line round it all
const EMPTY := Color(0.13, 0.11, 0.15, 0.88)        # where the colour has dried up
const EDGE_DOWN := Color(0.62, 0.17, 0.15, 1.0)     # down on the floor: a red edge
## The colour above the reserve, from its line to the full bar.
const RAMP := [Color(1.0, 0.47, 0.08), Color(1.0, 0.74, 0.08), Color(0.98, 0.91, 0.16), Color(0.67, 0.89, 0.16), Color(0.26, 0.80, 0.28)]
const BANKED := Color(0.93, 0.17, 0.19, 1.0)        # the reserve, untouched
const HOT := Color(0.66, 0.03, 0.12, 1.0)           # ... and nearly gone
const GLOSS := Color(1.0, 1.0, 0.94)
const LEAD_COL := Color(1.0, 1.0, 0.95)
const TAIL := Color(1.0, 0.95, 0.80, 0.62)
const GLOW := Color(1.0, 0.88, 0.52, 1.0)           # the Adrenaline glow

var target: float = 1.0                   # the true stamina fraction 0..1
var shown: float = 1.0                    # the eased fill
var tail: float = 1.0                     # the lagging "just spent" edge (>= shown)

# what the game last told the bar (set_values / set_context): the true points, the bar's size, the reserve line, the stance, the surge clock, whether they are down
var cur_pts: float = StaminaRules.BAR
var max_pts: float = StaminaRules.BAR
var line_pts: float = StaminaRules.RESERVE_LINE
var scavenging: bool = false
var surge_left: float = 0.0
var down: bool = false
var fx: Dictionary = {}                   # what the bar is doing right now (effects()): the look reads ONLY this

var _tail_wait: float = 0.0
var _fall_timer: float = 0.0              # > 0 for FALL_HOLD seconds after the points last dropped
var _flash: float = 0.0                   # 1 at the moment of a collapse, fading to 0
var _sweep: float = 0.0
var _pop: float = 0.0                     # 1 at the moment it is full again, fading to 0
var _t: float = 0.0                       # the bar's own clock (real time: it keeps flowing in the quick wheel's slow motion)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
	_refresh()


# ---- LOGIC: pure functions (tested) ---------------------------------------------------------------------------------------------------------------------------------------------

## The colour of the lit part of the reserve: a clear red while it is whole, deepening as `r` (the share of the reserve left, 0..1) runs out.
static func reserve_colour(r: float) -> Color:
	return HOT.lerp(BANKED, clampf(r, 0.0, 1.0))


## The colour at `u` (0..1 along the arc) above a reserve that ends at `lf`.
static func ramp_colour(u: float, lf: float) -> Color:
	var k: float = clampf((u - lf) / maxf(1.0 - lf, 0.001), 0.0, 0.9999) * RAMP.size()
	var i: int = int(k)
	return RAMP[i].lerp(RAMP[mini(i + 1, RAMP.size() - 1)], k - i)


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


## What the stamina's numbers MEAN right now - fed every frame by the HUD, because a free (Adrenaline) run changes no stamina and so fires no `set_values`: the reserve
## line, the stance, the surge clock, and whether the character is down. A collapse (down arriving) fires the one flash.
func set_context(line: float, scavenge: bool, surge: float, is_down: bool) -> void:
	line_pts = line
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
	return bool(fx.get("breathing", false)) or bool(fx.get("hot", false)) or bool(fx.get("glow", false)) or bool(fx.get("down", false)) or _flash > 0.0 or _pop > 0.0 or _spending()


## The points are going down right now, above the reserve (in it, the red has its own pulse).
func _spending() -> bool:
	return _fall_timer > 0.0 and not down and not bool(fx.get("hot", false)) and not bool(fx.get("glow", false))


func _process(delta: float) -> void:
	# Real time: it must keep flowing while the quick wheel slows the game down.
	var dt: float = delta / maxf(Engine.time_scale, 0.05)
	_t += dt
	var was: float = shown
	shown = lerpf(shown, target, clampf(dt * EASE_RATE, 0.0, 1.0))
	if absf(shown - target) < 0.0004:
		shown = target
	if was < 0.995 and shown >= 0.995 and target >= 1.0:
		_pop = 1.0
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
	if _pop > 0.0:
		_pop = maxf(_pop - dt / POP_TIME, 0.0)
	if is_recharging():
		_sweep = fposmod(_sweep + dt * 0.9, 1.0)
	_refresh()
	if absf(shown - was) > 0.00001 or tail > shown + 0.0005 or is_recharging() or _animating():
		queue_redraw()


# ---- LOOK: the only place a colour or a size is chosen -------------------------------------------------------------------------------------------------------------------------

func _calm() -> bool:
	return SettingsManager.reduce_flashing


## The pixels of the arc, once: {at (cell of the fine grid), u (0..1 along it), k (0 at the outer edge .. 1 at the inner), thick (its own thickness there, in fine pixels)}.
static var _arc: Array = []
static func arc_cells() -> Array:
	if not _arc.is_empty():
		return _arc
	var out: Array = []
	var have := {}
	var c0: Vector2 = CENTRE * FINE
	var rad: float = RADIUS * FINE
	for y in CELLS.y * FINE:
		for x in CELLS.x * FINE:
			var d := Vector2(x + 0.5, y + 0.5) - c0
			var u: float = (fposmod(rad_to_deg(d.angle()), 360.0) - FROM) / (TO - FROM)
			if u < 0.0 or u > 1.0:
				continue
			var t: float = lerpf(THIN, THICK, pow(u, 0.8)) * FINE
			var k: float = (rad - d.length()) / t
			if k < 0.0 or k >= 1.0 or u > 1.0 - SLANT * k:
				continue
			have[Vector2i(x, y)] = {"at": Vector2i(x, y), "u": u, "k": k, "thick": t}
	for c in have:                                             # no lone pixel off the edge (the thin end goes corner to corner)
		var n := 0
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				n += int(have.has(c + Vector2i(dx, dy)))
		if n >= 2:
			out.append(have[c])
	_arc = out
	return _arc


## How far along the bar a cell counts as: the slant of the top runs all the way down it, so what is lit ends on the same slant.
static func along(c: Dictionary) -> float:
	return minf(float(c["u"]) / (1.0 - SLANT * float(c["k"])), 1.0)


## `col` as this cell of something round and glossy shows it: a light runs along its outer side, its inner side is in shade. Too thin for either near the red end.
static func lit_as(col: Color, c: Dictionary) -> Color:
	if float(c["thick"]) < 4.5:
		return col
	var k: float = c["k"]
	if k >= 0.16 and k < 0.34:
		return col.lerp(GLOSS, 0.60)
	if k > 0.70:
		return Color(col.r * 0.68, col.g * 0.66, col.b * 0.70)
	return col


## The arc as a list of [Rect2, Color], back to front, for a control `w` x `h` whose grid is CELLS. Pure of the scene tree, so a test can read it - and a re-skin replaces this and nothing else.
func paint(w: float, _h: float) -> Array:
	var out: Array = []
	var px: float = w / float(CELLS.x * FINE)
	var one := Vector2(px, px)
	var calm: bool = _calm()
	var is_down: bool = bool(fx.get("down", false))
	var glow: bool = bool(fx.get("glow", false))
	var hot: bool = bool(fx.get("hot", false))
	var breathing: bool = bool(fx.get("breathing", false))
	var lf: float = clampf(line_pts / max_pts, 0.0, 0.9)           # the reserve, as a share of the bar
	var hot_wave: float = 0.5 + 0.5 * sin(TAU * _t / HOT_PERIOD)
	var glow_wave: float = 0.5 + 0.5 * sin(TAU * _t / GLOW_PERIOD)
	var cells: Array = arc_cells()
	# the Adrenaline glow: a gold rim, steady and throbbing slowly - or flickering in its last seconds
	if glow:
		var a: float = flicker(_t, calm) if bool(fx.get("flicker", false)) else 0.7 + 0.3 * glow_wave
		for c in cells:
			out.append([Rect2(Vector2(c["at"]) * px, one).grow(px * 2.0), Color(GLOW.r, GLOW.g, GLOW.b, 0.06 * a)])
	var edge: Color = EDGE_DOWN if is_down else (GLOW.darkened(0.25) if glow else (INK.lerp(BANKED, 0.6 * hot_wave) if hot else INK))
	for c in cells:
		out.append([Rect2(Vector2(c["at"]) * px, one).grow(px), edge])
	for c in cells:
		var u: float = along(c)
		var col: Color = EMPTY
		if u <= shown and shown > 0.0:
			if u <= lf:
				col = reserve_colour(1.0 if lf <= 0.0 else shown / lf)
				if glow:
					col = GLOW.lerp(Color.WHITE, 0.35 * glow_wave)
				elif hot:
					col = col.lerp(Color(1.0, 0.88, 0.82), 0.55 * hot_wave)
				if breathing:
					col = col.lerp(Color.WHITE, 0.30 * breath(_t))
			else:
				col = ramp_colour(u, lf)
			if is_recharging() and not breathing and absf(u - shown * _sweep) < 0.05:
				col = col.lerp(Color.WHITE, 0.55)              # the refill: a highlight running along it (an Ice Pack, a rest)
			col = lit_as(col, c)
			if shown > lf and shown < 0.995 and u > shown - LEAD and not is_down:
				col = LEAD_COL
			if _pop > 0.0:
				col = col.lerp(Color.WHITE, (0.35 if calm else 0.8) * _pop)
			if is_down:
				col = col.darkened(0.45)
		out.append([Rect2(Vector2(c["at"]) * px, one), col])
		if col == EMPTY and u <= tail:
			out.append([Rect2(Vector2(c["at"]) * px, one), TAIL])      # what was just spent, a beat behind
	if _spending() and shown > lf:
		out.append_array(_sparks(px))
	# the collapse flash, over everything
	if _flash > 0.0:
		for c in cells:
			out.append([Rect2(Vector2(c["at"]) * px, one), flash_wash(_flash, calm)])
	return out


## Four chips of light thrown off the edge where the breath stands, outward from the ring, while it is being spent.
func _sparks(px: float) -> Array:
	var out: Array = []
	var ang: float = deg_to_rad(lerpf(FROM, TO, shown))
	var col: Color = ramp_colour(shown, clampf(line_pts / max_pts, 0.0, 0.9)).lerp(Color.WHITE, 0.4)
	for i in 4:
		var life: float = fposmod(_t * 2.6 + float(i) * 0.25, 1.0)
		var a: float = ang + (0.05 + 0.09 * float(i % 3)) * (0.4 + life)
		var at: Vector2 = (CENTRE + Vector2.from_angle(a) * (RADIUS - 2.0 + life * (3.0 + float(i % 2)))) * FINE
		out.append([Rect2(at.floor() * px, Vector2(px, px) * (2.0 if life < 0.4 else 1.0)), Color(col.r, col.g, col.b, 1.0 - life * life)])
	return out


func _draw() -> void:
	for item in paint(size.x, size.y):
		draw_rect(item[0], item[1])
