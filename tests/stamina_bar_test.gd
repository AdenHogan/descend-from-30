extends Node

# THE STAMINA ARC (rebuilt round 75; docs/STAMINA.md "The arc"): a swipe of colour round the avatar's head, red (the reserve) over yellow to green, which dries up as it is spent and shows what
# the breath is doing. This suite pins:
#   • the arc's own shape: big pixels on the avatar's grid, none loose, none over the face;
#   • the reserve's colour and the five flags `effects()` decides - every flag's every condition, and who wins when two meet;
#   • the flicker and the collapse flash (and what reduce-flashing calms them to);
#   • its state (a drop makes the red pulse, one flash per collapse, the glow follows the surge clock) and its motion in TIME (eases, tail, highlight, real-time clock, when it asks for a redraw);
#   • the paint, SAMPLED like pixels: how much is lit at how many points, for whose reserve, and every look;
#   • the HUD's per-frame feed against the real characters, the surge clock, a collapse, and the points re-synced when nothing told it.
# Run: godot --headless res://tests/stamina_bar_test.tscn

const Bar = preload("res://scripts/hud_stamina.gd")
const Avatar := preload("res://scripts/hud_avatar.gd")

var failures: int = 0
var _made: Array = []


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== stamina bar test ===")
	_test_arc()
	_test_reserve_colour()
	_test_effects()
	_test_flicker_and_flash()
	_test_bar_state()
	_test_motion()
	_test_paint()
	_test_calm()
	await _test_hud_feed()
	_free_all()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# ---- helpers -----------------------------------------------------------------------------------------------------------------------------------------------------------------

## A bar of the real script at the HUD's size, at REST (no easing, no tail, no flash, nothing falling) with these numbers. `falling` / `flash` switch those on.
func _bar(cur: float, maxv: float = 100.0, line: float = 20.0, scav: bool = false, surge: float = 0.0, is_down: bool = false, falling: bool = false) -> Control:
	var b: Control = Bar.new()
	b.size = SIZE
	b.set_values(cur, maxv)
	b.set_context(line, scav, surge, is_down)
	b.shown = b.target
	b.tail = b.target
	b._flash = 0.0
	b._fall_timer = Bar.FALL_HOLD if falling else 0.0
	b._refresh()
	_made.append(b)
	return b


func _free_all() -> void:
	for b in _made:
		if is_instance_valid(b):
			b.free()
	_made.clear()


const FINE_PX := 3.0
const SIZE := Vector2(180, 162)           # its grid at the HUD's six screen px a big pixel


## The middle bristle's big pixel nearest `u` along the arc, and what the paint adds up to there (`off` big pixels outward from the head).
func _cell(u: float) -> Vector2:
	var best := Vector2.ZERO
	var gap := 9.0
	for c in Bar.arc_cells():
		var body: bool = (float(c["k"]) > 0.4 and float(c["k"]) < 0.66) if float(c["thick"]) >= 4.5 else true
		if body and absf(Bar.along(c) - u) < gap:
			gap = absf(Bar.along(c) - u)
			best = Vector2(c["at"]) + Vector2(0.5, 0.5)
	return best * FINE_PX


## Just outside the top of the arc: the dark line round it.
func _edge() -> Vector2:
	var out := Vector2(0.0, 999.0)
	for c in Bar.arc_cells():
		if c["at"].y * FINE_PX < out.y:
			out = Vector2(c["at"]) * FINE_PX
	return out + Vector2(1.5, -1.0)


func _at(b: Control, u: float) -> Color:
	var c: Vector2 = _cell(u)
	return _px(b.paint(SIZE.x, SIZE.y), c.x, c.y)


## What the painted rectangles add up to at one point: the list laid back to front with the usual alpha "over", like pixels.
func _px(list: Array, x: float, y: float) -> Color:
	var out := Color(0, 0, 0, 0)
	var at := Vector2(x, y)
	for item in list:
		var r: Rect2 = item[0]
		if not r.has_point(at):
			continue
		var c: Color = item[1]
		var a: float = c.a + out.a * (1.0 - c.a)
		if a <= 0.0:
			continue
		out = Color((c.r * c.a + out.r * out.a * (1.0 - c.a)) / a, (c.g * c.a + out.g * out.a * (1.0 - c.a)) / a, (c.b * c.a + out.b * out.a * (1.0 - c.a)) / a, a)
	return out


func _same(a: Color, b: Color, tol: float = 0.012) -> bool:
	return absf(a.r - b.r) <= tol and absf(a.g - b.g) <= tol and absf(a.b - b.b) <= tol


func _fx_is(fx: Dictionary, glow: bool, flicker: bool, hot: bool, breathing: bool, is_down: bool) -> bool:
	return fx.size() == 5 and bool(fx["glow"]) == glow and bool(fx["flicker"]) == flicker and bool(fx["hot"]) == hot and bool(fx["breathing"]) == breathing and bool(fx["down"]) == is_down


# ---- the colours -------------------------------------------------------------------------------------------------------

func _test_reserve_colour() -> void:
	print("[the reserve's colour]")
	check(_same(Bar.reserve_colour(1.0), Bar.BANKED) and _same(Bar.reserve_colour(0.0), Bar.HOT), "whole = a clear red, empty = a deep one")
	check(_same(Bar.reserve_colour(3.0), Bar.BANKED) and _same(Bar.reserve_colour(-1.0), Bar.HOT), "…and it never leaves that range")
	check(Bar.BANKED.r > 3.0 * Bar.BANKED.g and Bar.ramp_colour(0.21, 0.2).g > Bar.BANKED.g + 0.1, "the reserve is red and what lies above it starts orange: the line can be seen")
	check(Bar.ramp_colour(1.0, 0.2) == Bar.RAMP[-1] and Bar.ramp_colour(0.36, 0.36) == Bar.RAMP[0], "above the line it always runs orange to green, however deep the reserve")
	var steps := true
	var prev: Color = Bar.reserve_colour(0.0)
	for i in range(1, 21):
		var c: Color = Bar.reserve_colour(float(i) / 20.0)
		if absf(c.r - prev.r) > 0.1 or absf(c.g - prev.g) > 0.1 or absf(c.b - prev.b) > 0.1:
			steps = false
		prev = c
	check(steps, "…and it changes smoothly between (no jump larger than a tenth in any channel across 20 steps)")


# ---- what the bar is doing -----------------------------------------------------------------------------------------------------------------------------------------------

func _test_effects() -> void:
	print("[what the bar is doing: the five flags]")
	var E = Bar.effects
	# effects(stamina, line, scavenge, surge_left, down, falling)
	check(_fx_is(E.call(60.0, 20.0, false, 0.0, false, false), false, false, false, false, false), "plenty of breath, nothing happening: nothing")
	check(_fx_is(E.call(60.0, 20.0, true, 0.0, false, true), false, false, false, false, false), "above the reserve nothing pulses or breathes, whatever the stance or the spending")
	# breathing: the reserve refilling
	check(_fx_is(E.call(10.0, 20.0, true, 0.0, false, false), false, false, false, true, false), "in the reserve, in the scavenge stance: it BREATHES")
	check(_fx_is(E.call(10.0, 20.0, false, 0.0, false, false), false, false, false, false, false), "in the reserve in the combat stance nothing refills, so it just sits")
	check(_fx_is(E.call(20.0, 20.0, true, 0.0, false, false), false, false, false, false, false), "a reserve refilled to the line does not breathe (nothing is left to fill)")
	check(bool(E.call(19.9, 20.0, true, 0.0, false, false)["breathing"]), "…a breath under the line does")
	# hot: the reserve being run down
	check(_fx_is(E.call(10.0, 20.0, false, 0.0, false, true), false, false, true, false, false), "in the reserve with the points just falling: the block pulses HOT")
	check(bool(E.call(20.0, 20.0, false, 0.0, false, true)["hot"]) and not bool(E.call(20.5, 20.0, false, 0.0, false, true)["hot"]), "…from the line down, not above it")
	check(_fx_is(E.call(10.0, 20.0, true, 0.0, false, true), false, false, true, false, false), "hot beats breathing (an emergency shove in the scavenge stance is still a spend)")
	# the Adrenaline surge
	check(_fx_is(E.call(10.0, 20.0, false, 5.0, false, false), true, false, false, false, false), "a surge on, in the reserve: the GLOW")
	check(_fx_is(E.call(10.0, 20.0, false, StaminaRules.SURGE_WARN, false, false), true, true, false, false, false), "…flickering in its last SURGE_WARN seconds (the limit itself counts)")
	check(not bool(E.call(10.0, 20.0, false, StaminaRules.SURGE_WARN + 0.01, false, false)["flicker"]), "…and not before")
	check(_fx_is(E.call(30.0, 20.0, false, 5.0, false, false), false, false, false, false, false), "a surge still counting but the bar over the line (an Ice Pack): the run costs again, so no glow")
	check(_fx_is(E.call(10.0, 20.0, false, 0.0, false, false), false, false, false, false, false), "no surge, no glow")
	check(_fx_is(E.call(10.0, 20.0, true, 5.0, false, true), true, false, false, false, false), "the glow beats hot and breathing")
	# down
	check(_fx_is(E.call(0.0, 20.0, false, 0.0, true, false), false, false, false, true, true), "down on the floor: DOWN, and the reserve refills whatever the stance, so it breathes")
	check(_fx_is(E.call(5.0, 20.0, false, 5.0, true, true), false, false, false, true, true), "down beats the glow and the hot pulse")
	check(not bool(E.call(25.0, 20.0, false, 0.0, true, false)["breathing"]), "(down above the line has nothing to refill)")


func _test_flicker_and_flash() -> void:
	print("[the flicker, the flash, the breath]")
	var lo := 9.0
	var hi := -9.0
	var flips := 0
	var last: float = Bar.flicker(0.0, false)
	for i in range(1, 121):
		var v: float = Bar.flicker(float(i) / 60.0, false)
		lo = minf(lo, v)
		hi = maxf(hi, v)
		if absf(v - last) > 0.5:
			flips += 1
		last = v
	check(lo < 0.2 and hi >= 0.99 and flips >= 8, "the flicker is a hard stutter: it goes nearly dark and fully bright, %d times in two seconds (low %.2f, high %.2f)" % [flips, lo, hi])
	var clo := 9.0
	var chi := -9.0
	var smooth := true
	last = Bar.flicker(0.0, true)
	for i in range(1, 121):
		var v: float = Bar.flicker(float(i) / 60.0, true)
		clo = minf(clo, v)
		chi = maxf(chi, v)
		if absf(v - last) > 0.1:
			smooth = false
		last = v
	check(smooth and clo >= 0.19 and chi <= 1.01, "reduce flashing: the same cue as a gentle fade that never goes dark (%.2f..%.2f)" % [clo, chi])
	check(Bar.flash_wash(1.0, false).a > 0.8 and Bar.flash_wash(0.0, false).a == 0.0 and Bar.flash_wash(0.5, false).a < Bar.flash_wash(1.0, false).a, "the collapse flash fades from near-opaque to nothing")
	var calm: Color = Bar.flash_wash(1.0, true)
	check(calm.a <= 0.5 and calm.r > calm.g + 0.3 and Bar.flash_wash(1.0, false).g > 0.7, "reduce flashing: a soft red wash instead of the white-hot flash")
	check(Bar.breath(0.0) == 0.0 and absf(Bar.breath(Bar.BREATH_PERIOD * 0.5) - 1.0) < 0.0001 and absf(Bar.breath(Bar.BREATH_PERIOD)) < 0.0001, "one breath: calm, full, calm again over its period")


func _test_bar_state() -> void:
	print("[the bar's state]")
	# running the reserve down: a drop makes it pulse, and it stops a beat after the points stop falling
	var b: Control = _bar(50.0)
	b.set_values(15.0, 100.0)
	check(bool(b.fx["hot"]) and b.in_reserve(), "a drop into the reserve: it pulses hot")
	b._process(Bar.FALL_HOLD - 0.1)
	check(bool(b.fx["hot"]), "…and keeps pulsing while the points are still falling")
	b._process(0.2)
	check(not bool(b.fx["hot"]) and not bool(b.fx["breathing"]), "…and sits quietly once they stop (combat stance: nothing refills)")
	b.set_values(60.0, 100.0)
	check(not bool(b.fx["hot"]), "a RISE is never a pulse")
	b.set_values(50.0, 100.0)
	check(not bool(b.fx["hot"]), "a drop that stays above the reserve is not a pulse either")
	# refilling
	b = _bar(10.0)
	check(not bool(b.fx["breathing"]), "(setup) in the reserve, combat stance: still")
	b.set_context(20.0, true, 0.0, false)
	check(bool(b.fx["breathing"]), "switching to the scavenge stance starts the breath")
	b.set_context(20.0, false, 0.0, false)
	check(not bool(b.fx["breathing"]), "…and switching back stops it")
	# the surge clock paints a glow with NO change in the points (a free run spends nothing)
	b = _bar(10.0)
	b.set_context(20.0, false, 5.0, false)
	check(bool(b.fx["glow"]) and not bool(b.fx["flicker"]), "the surge clock alone (no stamina change) lights the glow")
	b.set_context(20.0, false, 1.5, false)
	check(bool(b.fx["glow"]) and bool(b.fx["flicker"]), "…and flickers it for the last seconds")
	b.set_values(60.0, 100.0)
	check(not bool(b.fx["glow"]), "an Ice Pack that lifts the bar over the line puts it out (the clock keeps counting, the run costs again)")
	b.set_values(10.0, 100.0)
	check(bool(b.fx["glow"]), "…and a bar back in the reserve brings it back")
	b.set_context(20.0, false, 0.0, false)
	check(not bool(b.fx["glow"]), "the surge wearing off puts it out")
	# the collapse: ONE flash per collapse
	b = _bar(10.0)
	b.set_context(20.0, false, 0.0, true)
	check(b._flash == 1.0 and bool(b.fx["down"]), "a collapse: the flash fires and the bar is down")
	b._process(0.35)
	check(absf(b._flash - 0.5) < 0.01, "the flash fades over FLASH_TIME (%.2f half-way)" % b._flash)
	b.set_context(20.0, false, 0.0, true)
	check(absf(b._flash - 0.5) < 0.01, "…and staying down does not set it off again")
	b._process(Bar.FLASH_TIME)
	check(b._flash == 0.0, "…it ends")
	b.set_context(20.0, true, 0.0, false)
	check(not bool(b.fx["down"]) and b._flash == 0.0, "getting up is not a flash")
	b.set_context(20.0, true, 0.0, true)
	check(b._flash == 1.0, "a second collapse flashes again")
	# the points and the size
	b = _bar(50.0)
	b.set_values(50.0, 200.0)
	check(is_equal_approx(b.target, 0.25) and b.max_pts == 200.0, "the same points on a bigger bar are a smaller share of it")
	b.set_values(500.0, 200.0)
	check(b.cur_pts == 200.0 and b.target == 1.0, "points over the bar's size are held at full")
	b = _bar(20.0)
	check(b.in_reserve(), "exactly on the line is in the reserve")
	b = _bar(60.0)
	check(not b.in_reserve(), "above it is not")
	_free_all()


# ---- the bar in time ---------------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_motion() -> void:
	print("[the bar in time]")
	# the fill EASES toward the points - it does not jump - and arrives exactly
	var b: Control = _bar(100.0)
	b.set_values(50.0, 100.0)
	b._process(0.02)
	check(b.shown < 0.98 and b.shown > 0.7, "a spend: the fill starts to follow the points, it does not jump (%.2f)" % b.shown)
	for i in 80:
		b._process(0.05)
	check(b.shown == b.target and b.shown == 0.5, "…and arrives exactly")
	# what was just spent stays lit for a beat (the tail), then closes on the fill
	b = _bar(68.0)
	b.set_values(52.0, 100.0)
	for i in 6:
		b._process(0.05)
	check(absf(b.tail - 0.68) < 0.0001 and b.tail > b.shown + 0.1, "the tail holds where the spent chunk was for a beat (%.2f over a fill at %.2f)" % [b.tail, b.shown])
	for i in 60:
		b._process(0.05)
	check(absf(b.tail - b.shown) < 0.001 and b.tail >= b.shown, "…then closes on the fill (%.4f over %.4f)" % [b.tail, b.shown])
	# a FILL carries the tail up with it: the tail only trails a spend
	b = _bar(30.0)
	b.set_values(60.0, 100.0)
	b._process(0.05)
	check(b.tail >= b.shown, "a fill takes the tail up with it (%.3f under a fill at %.3f)" % [b.tail, b.shown])
	check(b.is_recharging(), "…and the bar knows it is recharging")
	check(not _bar(60.0).is_recharging(), "a bar at rest is not recharging")
	var falling: Control = _bar(60.0)
	falling.set_values(30.0, 100.0)
	check(not falling.is_recharging(), "…nor is one being spent")
	# the refill sweep runs only while it refills
	b = _bar(30.0)
	b.set_values(60.0, 100.0)
	b._process(0.02)
	check(b._sweep > 0.0, "the highlight sweeps along a refill (%.3f)" % b._sweep)
	var rest: Control = _bar(60.0)
	rest._process(0.1)
	check(rest._sweep == 0.0, "…and sits still at rest")
	# the bar's clock is REAL time: the quick wheel's slow motion does not slow it
	b = _bar(100.0)
	var t0: float = b._t
	b._process(0.5)
	check(absf(b._t - t0 - 0.5) < 0.0001, "the bar keeps its own clock (%.3f s for a 0.5 s frame)" % (b._t - t0))
	var scale_was: float = Engine.time_scale
	Engine.time_scale = 0.25
	t0 = b._t
	b._process(0.05)
	Engine.time_scale = scale_was
	check(absf(b._t - t0 - 0.2) < 0.0001, "…in REAL time: slow motion at a quarter speed does not slow it (%.3f s for a 0.05 s frame)" % (b._t - t0))
	# which states keep asking for a redraw (a pulse, a breath, a glow, a collapse, a flash all move on their own)
	check(not _bar(60.0)._animating(), "a bar at rest is not asked to redraw")
	check(_bar(10.0, 100.0, 20.0, true)._animating(), "…a breathing one is")
	check(_bar(10.0, 100.0, 20.0, false, 0.0, false, true)._animating(), "…a hot one is")
	check(_bar(10.0, 100.0, 20.0, false, 5.0)._animating(), "…a glowing one is")
	check(_bar(0.0, 100.0, 20.0, false, 0.0, true)._animating(), "…a down one is")
	b = _bar(60.0)
	b._flash = 0.5
	check(b._animating(), "…and one mid-flash is")
	_free_all()



# ---- the painted rectangles ------------------------------------------------------------------------------------------------------------------------------------------------

func _test_arc() -> void:
	print("[the arc itself]")
	var cells: Array = Bar.arc_cells()
	check(cells.size() > 80, "it is drawn in big pixels (%d of them)" % cells.size())
	var lone := 0
	var in_grid := true
	var over_face := 0
	var at := {}
	var bands := [0, 0, 0, 0, 0]
	for c in cells:
		at[c["at"]] = true
		bands[mini(int(float(c["u"]) * 5.0), 4)] += 1
	for c in cells:
		var n := 0
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				n += int(at.has(c["at"] + Vector2i(dx, dy)))
		lone += int(n < 2)
		in_grid = in_grid and Rect2i(Vector2i.ZERO, Bar.CELLS * Bar.FINE).has_point(c["at"])
		over_face += int(((Vector2(c["at"]) + Vector2(0.5, 0.5)) / Bar.FINE).distance_to(Vector2(Bar.PAD) + Vector2(14.0, 12.0)) < 7.0)
	check(lone == 0 and in_grid and over_face == 0, "no loose pixel (%d), none outside its own grid, none over the face (%d)" % [lone, over_face])
	check(Bar.CELLS == Avatar.CELL + Bar.PAD, "it and the avatar share one grid")
	var lo: Vector2 = _cell(0.0)
	var hi: Vector2 = _cell(1.0)
	var side: Vector2 = _cell(0.6)
	check(absf(lo.x - (Bar.PAD.x + Bar.CELLS.x) * 3.0) < 36.0 and lo.y > SIZE.y * 0.85 and lo.y < SIZE.y - FINE_PX * 2.0, "its red tip is under the figure, clear of the edge of the screen (%s)" % str(lo))
	check(side.x < SIZE.x * 0.2 and hi.x < SIZE.x * 0.36 and hi.y < SIZE.y * 0.3, "…it goes round by the left (%s) to beside the top of the head (%s): nothing over the head, nothing on the right" % [str(side), str(hi)])
	check(bands[3] > bands[2] and bands[2] > bands[1] and bands[1] >= bands[0], "…and thins all the way down from the slanted end to the red (%s)" % str(bands))
	check(at.keys().filter(func(q): return q.x == int(lo.x / FINE_PX)).size() <= 2, "…to a point")
	# "lopsided, it's not really a good arc" (round 77): every pixel of its outer edge lies on ONE circle
	var off := 0.0
	for c in cells:
		if float(c["k"]) * float(c["thick"]) < 0.5:
			off = maxf(off, absf((Vector2(c["at"]) + Vector2(0.5, 0.5)).distance_to(Bar.CENTRE * Bar.FINE) - Bar.RADIUS * Bar.FINE))
	check(off <= 1.0, "its outer edge is one true circle, end to end (never %.2f of its pixels off)" % off)
	_free_all()


func _test_paint() -> void:
	print("[the paint: sampled like pixels]")
	var spent: Color = Bar.EMPTY
	var full: Control = _bar(100.0)
	check(_same(_at(full, 0.1), Bar.BANKED), "a full bar: the near end is the reserve, red (%s)" % str(_at(full, 0.1)))
	var mid: Color = _at(full, 0.55)
	var far: Color = _at(full, 0.98)
	check(mid.r > 0.6 and mid.g > 0.6 and mid.b < mid.g * 0.6, "…yellow down the side (%s)" % str(mid))
	check(far.g > far.r * 1.4 and far.g > far.b * 1.5, "…green at the far end (%s)" % str(far))
	var unlit := 0
	var all: Array = full.paint(SIZE.x, SIZE.y)
	for c in Bar.arc_cells():
		var q: Vector2 = (Vector2(c["at"]) + Vector2(0.5, 0.5)) * FINE_PX
		unlit += int(_same(_px(all, q.x, q.y), spent, 0.03))
	check(unlit == 0, "…and every one of its pixels is lit (%d are not)" % unlit)
	# part spent: it dries up from the green end
	var part: Control = _bar(50.0)
	check(_same(_at(part, 0.1), Bar.BANKED) and _at(part, 0.42).r > 0.7 and not _same(_at(part, 0.42), spent, 0.3), "50 points: the near half is lit")
	check(_same(_at(part, 0.6), spent, 0.06) and _same(_at(part, 0.95), spent, 0.06), "…the far half has dried up")
	var none: Control = _bar(0.0)
	var lit := 0
	for i in 21:
		lit += int(not _same(_at(none, i / 20.0), spent, 0.06))
	check(lit == 0, "nothing left: none of it is lit (%d samples are)" % lit)
	# the red is as long as THIS character's reserve
	var vivi: Control = _bar(100.0, 100.0, 36.0)
	check(_same(_at(vivi, 0.30), Bar.BANKED) and not _same(_at(full, 0.30), Bar.BANKED, 0.05), "a reserve of 36 is a longer red than one of 20")
	# what was just spent trails the fill, lighter than the dried part, then stops where the tail does
	var tl: Control = _bar(100.0)
	tl.shown = 0.40
	tl.tail = 0.60
	check(_at(tl, 0.5).get_luminance() > spent.get_luminance() + 0.3 and _same(_at(tl, 0.75), spent, 0.06), "the pale tail lies between the fill and where the spent part was, and nowhere past it")
	# a refill's highlight - but not while it is breathing (one motion at a time)
	var sw: Control = _bar(18.0)
	sw.set_values(60.0, 100.0)
	sw._sweep = 0.5
	var base: Color = _at(_bar(18.0), 0.09)
	check(sw.is_recharging() and _at(sw, 0.09).b > base.b + 0.1, "a refill in the combat stance: a highlight runs along it")
	var sb: Control = _bar(18.0, 100.0, 20.0, true)
	sb.set_values(19.5, 100.0)
	sb._sweep = 0.5
	sb._t = 0.0
	check(sb.is_recharging() and bool(sb.fx["breathing"]) and _same(_at(sb, 0.09), _at(sb, 0.04), 0.004), "…and refilling by the breath it breathes instead: no highlight over it")
	# in the reserve
	var low: Control = _bar(10.0)
	check(_same(_at(low, 0.03), Bar.reserve_colour(0.5)) and _same(_at(low, 0.17), spent, 0.06), "10 points in a reserve of 20: half the red, deeper (%s)" % str(_at(low, 0.03)))
	# down: dim, red edge
	var edge_at: Vector2 = _edge()
	check(_same(_px(full.paint(SIZE.x, SIZE.y), edge_at.x, edge_at.y), Bar.INK), "a thin dark line runs round it")
	var dn: Control = _bar(100.0, 100.0, 20.0, false, 0.0, true)
	check(_same(_at(dn, 0.1), Bar.BANKED.darkened(0.45)) and _same(_px(dn.paint(SIZE.x, SIZE.y), edge_at.x, edge_at.y), Bar.EDGE_DOWN), "down on the floor: it goes dim and its edge red")
	# hot: running the reserve down
	var hot: Control = _bar(10.0, 100.0, 20.0, false, 0.0, false, true)
	hot._t = Bar.HOT_PERIOD * 0.75
	var trough: Color = _at(hot, 0.03)
	hot._t = Bar.HOT_PERIOD * 0.25
	var crest: Color = _at(hot, 0.03)
	check(_same(trough, Bar.reserve_colour(0.5)) and crest.g > trough.g + 0.1 and crest.b > trough.b + 0.2, "run down: the red pulses between its own colour and a hot white (%.2f -> %.2f green)" % [trough.g, crest.g])
	check(_px(hot.paint(SIZE.x, SIZE.y), edge_at.x, edge_at.y).r > Bar.INK.r + 0.2, "…and its edge heats with it")
	# breathing
	var br: Control = _bar(10.0, 100.0, 20.0, true)
	br._t = 0.0
	var calm0: Color = _at(br, 0.03)
	br._t = Bar.BREATH_PERIOD * 0.5
	var deep: Color = _at(br, 0.03)
	check(_same(calm0, Bar.reserve_colour(0.5)) and deep.g > calm0.g + 0.08 and deep.b > calm0.b + 0.08, "refilling in the scavenge stance: it breathes (%.2f -> %.2f green)" % [calm0.g, deep.g])
	# the glow
	var halo: Vector2 = edge_at + Vector2(0, -3.0)
	var glow: Control = _bar(10.0, 100.0, 20.0, false, 5.0)
	check(_px(low.paint(SIZE.x, SIZE.y), halo.x, halo.y).a == 0.0 and _px(glow.paint(SIZE.x, SIZE.y), halo.x, halo.y).a > 0.08, "Adrenaline: a gold glow stands out round the arc, and only then")
	check(_at(glow, 0.03).r > 0.9 and _at(glow, 0.03).g > 0.8, "…and the lit part goes white-gold")
	var steady := _halo_range(glow, halo)
	check(steady.x > 0.05 and steady.y - steady.x > 0.01, "a steady surge throbs gently (%.2f..%.2f) and never goes dark" % [steady.x, steady.y])
	var fl := _halo_range(_bar(10.0, 100.0, 20.0, false, 1.0), halo)
	check(fl.x < steady.x * 0.6, "in its last seconds it FLICKERS: down to %.2f and back" % fl.x)
	# the collapse flash lies over everything
	var flash: Control = _bar(10.0, 100.0, 20.0, false, 0.0, true)
	flash._flash = 1.0
	var p: Array = flash.paint(SIZE.x, SIZE.y)
	check(p[p.size() - 1][1] == Bar.flash_wash(1.0, false), "the collapse flash is the last thing laid")
	flash._flash = 0.0
	p = flash.paint(SIZE.x, SIZE.y)
	check(p[p.size() - 1][1] != Bar.flash_wash(1.0, false), "…and gone when it has faded")
	_free_all()


## The lowest and highest the glow gets at one point over two seconds.
func _halo_range(b: Control, at: Vector2) -> Vector2:
	var out := Vector2(9.0, -9.0)
	for i in 60:
		b._t = float(i) / 30.0
		var a: float = _px(b.paint(SIZE.x, SIZE.y), at.x, at.y).a
		out = Vector2(minf(out.x, a), maxf(out.y, a))
	return out


func _test_calm() -> void:
	print("[reduce flashing]")
	var was: bool = SettingsManager.reduce_flashing
	var fl: Control = _bar(10.0, 100.0, 20.0, false, 1.0)
	var top: Vector2 = _edge() + Vector2(0, -3.0)
	SettingsManager.reduce_flashing = false
	var wild := _halo_range(fl, top)
	SettingsManager.reduce_flashing = true
	var calm := _halo_range(fl, top)
	check(wild.x > 0.0 and calm.x > wild.x, "the last-seconds flicker is a gentler fade with the option on (lowest %.3f, %.3f without it)" % [calm.x, wild.x])
	var f2: Control = _bar(10.0, 100.0, 20.0, false, 0.0, true)
	f2._flash = 1.0
	var p: Array = f2.paint(SIZE.x, SIZE.y)
	check(p[p.size() - 1][1] == Bar.flash_wash(1.0, true) and p[p.size() - 1][1].a < 0.5, "…and the collapse flash is the soft red wash")
	SettingsManager.reduce_flashing = was
	_free_all()


# ---- the HUD's feed ----------------------------------------------------------------------------------------------------------------------------------------------------------

## Deal a playthrough whose first run is `cid`, with no upgrades (the cast is a seeded draw, so find a seed that deals them).
func _play_as(cid: String) -> void:
	WorldState.new_game()
	WorldState.god_mode = false
	WorldState.is_scavenge_mode = false
	WorldState.active_upgrades.clear()
	WorldState.permanent_perks.clear()
	WorldState.quest_upgrades.clear()
	for sd in range(1, 5000):
		WorldState.master_seed = sd
		if WorldState.run_character(1) == cid:
			break
	WorldState.current_run = 1
	WorldState.stamina = WorldState.get_max_stamina()


func _test_hud_feed() -> void:
	print("[the HUD feeds the bar every frame]")
	var bar = HUD.stamina_bar
	check(bar != null and bar.get_script().resource_path.ends_with("hud_stamina.gd"), "the HUD's bar is this script")
	# each character's arc is measured off that character's OWN numbers
	for cid in ["blond_man", "blond_woman", "bald_man", "dark_woman"]:
		_play_as(cid)
		HUD._feed_stamina_bar()
		check(is_equal_approx(bar.line_pts, WorldState.get_reserve_line()) and is_equal_approx(bar.max_pts, WorldState.get_max_stamina()), "%s: the arc holds their reserve (%.0f) and their bar (%.0f)" % [cid, bar.line_pts, bar.max_pts])
	_play_as("dark_woman")
	WorldState.active_upgrades = ["U_reserve_s"]
	HUD._feed_stamina_bar()
	check(is_equal_approx(bar.line_pts, 28.0), "Steady Breath moves the notch (a reserve of 28)")
	WorldState.active_upgrades.clear()
	# a value set with no event is still shown (the bar cannot go stale)
	_play_as("dark_woman")
	WorldState.stamina = 12.0
	HUD._feed_stamina_bar()
	check(is_equal_approx(bar.cur_pts, 12.0) and is_equal_approx(bar.target, 0.12), "points set with no event are re-synced by the feed (%.1f)" % bar.cur_pts)
	WorldState.active_upgrades = ["U_stam_m"]
	WorldState.stamina = 12.0
	HUD._feed_stamina_bar()
	check(is_equal_approx(bar.max_pts, 120.0) and is_equal_approx(bar.target, 0.1), "…and a perk that changed the bar's size re-sizes it (12 of 120)")
	WorldState.active_upgrades.clear()
	# the stance and the surge clock, with no change in the points
	_play_as("dark_woman")
	WorldState.stamina = 12.0
	WorldState.is_scavenge_mode = true
	HUD._feed_stamina_bar()
	check(bool(bar.fx["hot"]), "(a drop the bar was never told about is still seen as a spend: the block pulses a beat)")
	bar._process(Bar.FALL_HOLD + 0.1)
	check(bar.scavenging and bool(bar.fx["breathing"]) and not bool(bar.fx["hot"]), "the stance reaches the bar: scavenge, in the reserve - once the pulse has passed it breathes")
	WorldState.is_scavenge_mode = false
	WorldState.surge_left = 5.0
	HUD._feed_stamina_bar()
	check(bool(bar.fx["glow"]) and not bool(bar.fx["breathing"]), "the Adrenaline clock reaches the bar with no change in the points: it glows")
	WorldState.surge_left = 1.0
	HUD._feed_stamina_bar()
	check(bool(bar.fx["flicker"]), "…and flickers at the end")
	WorldState.surge_left = 0.0
	HUD._feed_stamina_bar()
	check(not bool(bar.fx["glow"]), "…and goes out when it wears off")
	# the frame loop itself feeds it
	WorldState.surge_left = 5.0
	HUD._process(0.016)
	check(bool(bar.fx["glow"]), "HUD._process feeds the bar (a surge started elsewhere shows in the next frame)")
	WorldState.surge_left = 0.0
	HUD._process(0.016)
	check(not bool(bar.fx["glow"]), "…every frame")
	# a collapse: read off the real player
	WorldState.stamina = 60.0
	var p = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	p.global_position = Vector2(300, 386)
	for i in range(3):
		await get_tree().physics_frame
	WorldState.stamina = 60.0
	HUD._feed_stamina_bar()
	check(not bar.down, "a player on their feet: the bar is not down")
	p.is_exhausted = true
	p.exhaust_timer = 30.0
	HUD._feed_stamina_bar()
	check(bar.down and bool(bar.fx["down"]) and bar._flash > 0.0, "the player down on the floor: the bar is down, and flashed")
	p.is_exhausted = false
	p.exhaust_timer = 0.0
	HUD._feed_stamina_bar()
	check(not bar.down, "…and up again")
	Input.action_release("move_right")
	Input.action_release("sprint")
	p.queue_free()
	await get_tree().process_frame
	# a node in the "player" group that is not a Player (a test's stand-in, a cut-scene double) has no breath of its own: the feed reads it as "not down" and the rest still runs - it must never
	# error out and leave the bar stale (hud_prompt_test and lamp_test put such a stand-in in the group; the first version of the feed crashed on it)
	var stub := Node.new()
	stub.add_to_group("player")
	add_child(stub)
	WorldState.stamina = 12.0
	WorldState.is_scavenge_mode = true
	HUD._feed_stamina_bar()
	check(not bar.down and bar.scavenging, "a stand-in in the player group (no breath of its own) reads as 'not down', and the rest of the feed still runs")
	var odd := GDScript.new()
	odd.source_code = "extends Node\nvar is_exhausted = 1\n"
	check(odd.reload() == OK, "(setup) a stand-in whose is_exhausted is a number, not a bool")
	stub.set_script(odd)
	HUD._feed_stamina_bar()
	check(not bar.down, "…and a property that is not a bool is never read as down")
	stub.queue_free()
	await get_tree().process_frame
	WorldState.is_scavenge_mode = false
	WorldState.surge_left = 0.0
	WorldState.active_upgrades.clear()
	HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
