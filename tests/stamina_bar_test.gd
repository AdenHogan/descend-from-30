extends Node

# THE STAMINA BAR (owner round 54d; docs/STAMINA.md "The bar"): it reads in SHOVES - a distinct reserve block, then push-sized cells counted up from the reserve line - and shows what the breath is
# doing: a hot pulse while the reserve is run down, a slow breath while it refills (scavenge stance, or down on the floor), one flash at a collapse, a glow round the bar while the Adrenaline
# surge frees the run, flickering for its last 2 seconds. This suite pins, in the order the bar is built:
#   • the cells: where each push-sized cell ends, for each character's shove and for a bigger bar, and the degenerate bars (no shove, no room above the reserve);
#   • the reserve's colour (brass while whole, red as it empties) and the five flags `effects()` decides - every flag's every condition, and who wins when two meet;
#   • the flicker and the collapse flash (and what reduce-flashing calms them to);
#   • the bar's state: a drop makes the reserve pulse, then it stops; the one flash per collapse; the glow follows the surge clock and the bar's own level;
#   • the bar in TIME: the fill eases and arrives exactly, the tail holds a beat then closes, the sweep runs only while it refills, the clock is real time (slow motion does not slow it), and which
#     states keep asking for a redraw;
#   • the painted rectangles, SAMPLED like pixels: the reserve block, the notch, the cells, the dividers, the unlit track, the dim down look, the red frame, the glow outside the bar;
#   • the HUD's per-frame feed against the real characters (their own shove and reserve cut their own cells), the surge clock, a collapse, and the points re-synced when nothing told the bar.
# Run: godot --headless res://tests/stamina_bar_test.tscn

const Bar = preload("res://scripts/hud_stamina.gd")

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
	_test_cells()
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
func _bar(cur: float, maxv: float = 100.0, line: float = 20.0, push: float = 16.0, scav: bool = false, surge: float = 0.0, is_down: bool = false, falling: bool = false) -> Control:
	var b: Control = Bar.new()
	b.size = Vector2(170, 5)
	b.set_values(cur, maxv)
	b.set_context(line, push, scav, surge, is_down)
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


func _edges_are(e: PackedFloat32Array, want: Array) -> bool:
	if e.size() != want.size():
		return false
	for i in e.size():
		if absf(e[i] - float(want[i])) > 0.00002:
			return false
	return true


func _fx_is(fx: Dictionary, glow: bool, flicker: bool, hot: bool, breathing: bool, is_down: bool) -> bool:
	return fx.size() == 5 and bool(fx["glow"]) == glow and bool(fx["flicker"]) == flicker and bool(fx["hot"]) == hot and bool(fx["breathing"]) == breathing and bool(fx["down"]) == is_down


# ---- the cells ---------------------------------------------------------------------------------------------------------------------------------------------------------------

func _test_cells() -> void:
	print("[the cells: one shove each, counted up from the reserve line]")
	var e: PackedFloat32Array = Bar.segment_edges(100.0, 20.0, 16.0)
	check(_edges_are(e, [0.36, 0.52, 0.68, 0.84, 1.0]), "100 points, a reserve of 20, a shove of 16: five cells ending at 36 / 52 / 68 / 84 / 100 (%s)" % str(e))
	check(Bar.segment_edges(StaminaRules.BAR, StaminaRules.RESERVE_LINE, StaminaRules.PUSH_COST).size() == int(ceil(80.0 / StaminaRules.PUSH_COST)), "the rules table's own bar is one cell a shove (ten since the fairness dial: 10 x 8 + 20 = 100)")
	check(_edges_are(Bar.segment_edges(100.0, 20.0, 12.0), [0.32, 0.44, 0.56, 0.68, 0.80, 0.92, 1.0]), "a cheaper shove (the Tenant's 12) cuts more, narrower cells: seven")
	check(_edges_are(Bar.segment_edges(100.0, 20.0, 18.0), [0.38, 0.56, 0.74, 0.92, 1.0]), "a dearer one (the Super's 18) cuts five, wider, with a part-cell on top")
	check(_edges_are(Bar.segment_edges(100.0, 36.0, 16.0), [0.52, 0.68, 0.84, 1.0]), "a deeper reserve (the Neighbour's 36) leaves four cells above it")
	check(_edges_are(Bar.segment_edges(120.0, 20.0, 16.0), [36.0 / 120.0, 52.0 / 120.0, 68.0 / 120.0, 84.0 / 120.0, 100.0 / 120.0, 116.0 / 120.0, 1.0]), "a bigger bar (+20) adds cells, and a part-cell tops it off")
	for bad in [Bar.segment_edges(100.0, 20.0, 0.0), Bar.segment_edges(100.0, 20.0, -4.0), Bar.segment_edges(100.0, 100.0, 16.0), Bar.segment_edges(100.0, 140.0, 16.0)]:
		check(_edges_are(bad, [1.0]), "no shove, or no room above the reserve: one whole cell, never a crash (%s)" % str(bad))
	check(_edges_are(Bar.segment_edges(100.0, -5.0, 16.0), [0.16, 0.32, 0.48, 0.64, 0.80, 0.96, 1.0]), "a (nonsense) negative reserve is read as none: the cells start at the bottom of the bar")
	var many: PackedFloat32Array = Bar.segment_edges(100.0, 20.0, 0.5)
	check(many.size() <= Bar.MAX_CELLS + 1 and many[many.size() - 1] == 1.0, "a tiny shove cannot make an endless list (%d)" % many.size())
	var asc := true
	var above := true
	for shove in [8.0, 12.0, 16.0, 18.0, 25.0]:
		var ee: PackedFloat32Array = Bar.segment_edges(110.0, 25.0, shove)
		for i in ee.size():
			if i > 0 and ee[i] <= ee[i - 1]:
				asc = false
			if ee[i] <= 25.0 / 110.0:
				above = false
	check(asc and above, "the edges always climb, and every one sits above the reserve")


func _test_reserve_colour() -> void:
	print("[the reserve's colour]")
	check(Bar.reserve_colour(1.0) == Bar.BANKED and Bar.reserve_colour(0.5) == Bar.WARM and Bar.reserve_colour(0.0) == Bar.HOT, "whole = brass, half = amber, empty = red")
	check(Bar.reserve_colour(3.0) == Bar.BANKED and Bar.reserve_colour(-1.0) == Bar.HOT, "…and it never leaves that range")
	check(_same(Bar.reserve_colour(0.75), Bar.WARM.lerp(Bar.BANKED, 0.5)) and _same(Bar.reserve_colour(0.55), Bar.WARM.lerp(Bar.BANKED, 0.1)) and _same(Bar.reserve_colour(0.25), Bar.HOT.lerp(Bar.WARM, 0.5)), "…a straight blend each side of amber (no jump at the half-way mark)")
	check(absf(Bar.BANKED.r - Bar.CALM.r) + absf(Bar.BANKED.g - Bar.CALM.g) + absf(Bar.BANKED.b - Bar.CALM.b) > 0.35, "the whole reserve is a visibly different block from the gold cells above it")
	check(Bar.reserve_colour(0.05).r > 2.0 * Bar.reserve_colour(0.05).g and Bar.reserve_colour(1.0).g > 0.4, "nearly empty it is red; whole it is not")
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
	b.set_context(20.0, 16.0, true, 0.0, false)
	check(bool(b.fx["breathing"]), "switching to the scavenge stance starts the breath")
	b.set_context(20.0, 16.0, false, 0.0, false)
	check(not bool(b.fx["breathing"]), "…and switching back stops it")
	# the surge clock paints a glow with NO change in the points (a free run spends nothing)
	b = _bar(10.0)
	b.set_context(20.0, 16.0, false, 5.0, false)
	check(bool(b.fx["glow"]) and not bool(b.fx["flicker"]), "the surge clock alone (no stamina change) lights the glow")
	b.set_context(20.0, 16.0, false, 1.5, false)
	check(bool(b.fx["glow"]) and bool(b.fx["flicker"]), "…and flickers it for the last seconds")
	b.set_values(60.0, 100.0)
	check(not bool(b.fx["glow"]), "an Ice Pack that lifts the bar over the line puts it out (the clock keeps counting, the run costs again)")
	b.set_values(10.0, 100.0)
	check(bool(b.fx["glow"]), "…and a bar back in the reserve brings it back")
	b.set_context(20.0, 16.0, false, 0.0, false)
	check(not bool(b.fx["glow"]), "the surge wearing off puts it out")
	# the collapse: ONE flash per collapse
	b = _bar(10.0)
	b.set_context(20.0, 16.0, false, 0.0, true)
	check(b._flash == 1.0 and bool(b.fx["down"]), "a collapse: the flash fires and the bar is down")
	b._process(0.35)
	check(absf(b._flash - 0.5) < 0.01, "the flash fades over FLASH_TIME (%.2f half-way)" % b._flash)
	b.set_context(20.0, 16.0, false, 0.0, true)
	check(absf(b._flash - 0.5) < 0.01, "…and staying down does not set it off again")
	b._process(Bar.FLASH_TIME)
	check(b._flash == 0.0, "…it ends")
	b.set_context(20.0, 16.0, true, 0.0, false)
	check(not bool(b.fx["down"]) and b._flash == 0.0, "getting up is not a flash")
	b.set_context(20.0, 16.0, true, 0.0, true)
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
	check(_bar(10.0, 100.0, 20.0, 16.0, true)._animating(), "…a breathing one is")
	check(_bar(10.0, 100.0, 20.0, 16.0, false, 0.0, false, true)._animating(), "…a hot one is")
	check(_bar(10.0, 100.0, 20.0, 16.0, false, 5.0)._animating(), "…a glowing one is")
	check(_bar(0.0, 100.0, 20.0, 16.0, false, 0.0, true)._animating(), "…a down one is")
	b = _bar(60.0)
	b._flash = 0.5
	check(b._animating(), "…and one mid-flash is")
	_free_all()



# ---- the painted rectangles ------------------------------------------------------------------------------------------------------------------------------------------------

func _test_paint() -> void:
	print("[the paint: sampled like pixels]")
	var y := 2.5                                                         # the body row of the 5 px bar (0 and 4 are the frame, 1 the highlight, 3 the shade)
	var full: Control = _bar(100.0)
	var p: Array = full.paint(170.0, 5.0)
	check(_same(_px(p, 17.0, y), Bar.BANKED), "a full bar: the reserve block is brass (%s)" % str(_px(p, 17.0, y)))
	check(_same(_px(p, 48.0, y), Bar.CALM) and _same(_px(p, 100.0, y), Bar.CALM) and _same(_px(p, 150.0, y), Bar.CALM), "…and every cell above it is gold")
	check(_same(_px(p, 33.5, y), Bar.DIV) and _same(_px(p, 34.5, y), Bar.DIV), "…a two-pixel notch marks the reserve line")
	var divs := 0
	for x in [61.5, 88.5, 115.5, 142.5]:
		if _same(_px(p, x, y), Bar.DIV):
			divs += 1
	check(divs == 4 and not _same(_px(p, 75.0, y), Bar.DIV), "…and a divider ends each of the first four cells (5 cells, the bar's own end closes the fifth)")
	check(_same(_px(p, 0.5, y), Bar.EDGE) and _same(_px(p, 80.0, 0.5), Bar.EDGE) and _same(_px(p, 80.0, 4.5), Bar.EDGE), "…inside a grey frame")
	check(_px(p, 100.0, 1.5).b > _px(p, 100.0, y).b + 0.05 and _px(p, 100.0, 3.5).r < _px(p, 100.0, y).r - 0.08, "…the lit part has a lighter top row and a darker bottom row (thickness, not a flat bar)")
	# every rectangle stays inside the bar when nothing glows
	var inside := true
	for item in p:
		var r: Rect2 = item[0]
		if r.position.x < -0.001 or r.position.y < -0.001 or r.end.x > 170.001 or r.end.y > 5.001:
			inside = false
	check(inside, "nothing is drawn outside the bar unless it glows")
	# part-lit: the cells light from the reserve up; the rest is the empty track
	var part: Control = _bar(45.0)
	p = part.paint(170.0, 5.0)
	check(_same(_px(p, 17.0, y), Bar.BANKED) and _same(_px(p, 48.0, y), Bar.CALM) and _same(_px(p, 68.0, y), Bar.CALM), "45 points: the reserve and the first cell are lit, and the second to its edge")
	check(_same(_px(p, 85.0, y), Color(Bar.TRACK.r, Bar.TRACK.g, Bar.TRACK.b)) and _same(_px(p, 150.0, y), Color(Bar.TRACK.r, Bar.TRACK.g, Bar.TRACK.b)), "…the rest of the bar is the empty track")
	check(_px(p, 76.0, y).b > _px(p, 70.0, y).b + 0.1, "…and the fill's leading edge catches the light")
	# what was just spent trails the fill, lighter than the empty track, then stops where the tail does
	var tl: Control = _bar(100.0)
	tl.shown = 0.40
	tl.tail = 0.60
	p = tl.paint(170.0, 5.0)
	var track_only := Color(Bar.TRACK.r, Bar.TRACK.g, Bar.TRACK.b)
	var want_tail: Color = _px([[Rect2(0, 0, 1, 1), Bar.TRACK], [Rect2(0, 0, 1, 1), Bar.TAIL]], 0.5, 0.5)
	check(_same(_px(p, 85.0, y), want_tail) and not _same(want_tail, track_only) and _same(_px(p, 119.0, y), track_only), "the tail lies between the fill and where the spent chunk was, and the track is bare beyond it")
	# a refill's sweep brightens the lit block - but not while the block is breathing (one motion at a time)
	var sw: Control = _bar(18.0)
	sw.set_values(19.5, 100.0)
	sw._sweep = 0.9
	p = sw.paint(170.0, 5.0)
	check(sw.is_recharging() and not bool(sw.fx["breathing"]) and _px(p, 25.0, y).b > _px(p, 8.0, y).b + 0.1, "an Ice Pack in the combat stance: a highlight sweeps along the block")
	var sb: Control = _bar(18.0, 100.0, 20.0, 16.0, true)
	sb.set_values(19.5, 100.0)
	sb._sweep = 0.9
	p = sb.paint(170.0, 5.0)
	check(sb.is_recharging() and bool(sb.fx["breathing"]) and _same(_px(p, 25.0, y), _px(p, 8.0, y), 0.004), "…and refilling by the breath it breathes instead: no sweep over it")
	# in the reserve: the lit part warms, and only the reserve block is lit
	var low: Control = _bar(10.0)
	p = low.paint(170.0, 5.0)
	check(_same(_px(p, 9.4, y), Bar.reserve_colour(0.5)), "10 points in a reserve of 20: half the block, in amber (%s)" % str(_px(p, 9.4, y)))
	check(_same(_px(p, 25.0, y), Color(Bar.TRACK.r, Bar.TRACK.g, Bar.TRACK.b)) and _same(_px(p, 48.0, y), Color(Bar.TRACK.r, Bar.TRACK.g, Bar.TRACK.b)), "…the unlit rest of the block and the cells are the track")
	var red: Control = _bar(3.0)
	check(_px(red.paint(170.0, 5.0), 3.0, y).r > 2.0 * _px(red.paint(170.0, 5.0), 3.0, y).g, "nearly out: red")
	# the cells are cut for THIS character's shove and reserve
	var joe: Control = _bar(100.0, 100.0, 20.0, 12.0)
	p = joe.paint(170.0, 5.0)
	var joe_divs := 0
	for item in p:
		var r: Rect2 = item[0]
		if item[1] == Bar.DIV and r.size.x == 1.0 and r.size.y == 3.0:
			joe_divs += 1
	check(joe_divs == 6, "a shove of 12 cuts seven cells: six dividers (%d)" % joe_divs)
	var deep: Control = _bar(100.0, 1000.0, 20.0, 16.0)
	var deep_divs := 0
	for item in deep.paint(170.0, 5.0):
		var r2: Rect2 = item[0]
		if item[1] == Bar.DIV and r2.size.x == 1.0:
			deep_divs += 1
	check(deep_divs == 0, "cells narrower than %d px keep no dividers (a very deep bar stays readable)" % int(Bar.MIN_CELL_PX))
	# the notch follows the reserve line
	var vivi: Control = _bar(100.0, 100.0, 36.0, 16.0)
	p = vivi.paint(170.0, 5.0)
	check(_same(_px(p, 61.5, y), Bar.DIV) and _same(_px(p, 20.0, y), Bar.BANKED) and _same(_px(p, 80.0, y), Bar.CALM), "a reserve of 36 puts the notch at 36 (x 61), brass before it and gold after")
	# down: dim, red frame
	var dn: Control = _bar(100.0, 100.0, 20.0, 16.0, false, 0.0, true)
	p = dn.paint(170.0, 5.0)
	check(_same(_px(p, 48.0, y), Bar.CALM.darkened(0.45)) and _same(_px(p, 0.5, y), Bar.EDGE_DOWN) and _same(_px(p, 80.0, 0.5), Bar.EDGE_DOWN), "down on the floor: the lit parts go dim and the frame goes red")
	check(_same(_px(p, 17.0, y), Bar.BANKED.darkened(0.45)), "…the reserve block too (%s)" % str(_px(p, 17.0, y)))
	# hot: the frame warms toward red
	var hot: Control = _bar(10.0, 100.0, 20.0, 16.0, false, 0.0, false, true)
	hot._t = Bar.HOT_PERIOD * 0.25                                      # the crest of the pulse
	p = hot.paint(170.0, 5.0)
	check(_px(p, 80.0, 0.5).r > Bar.EDGE.r + 0.2 and _px(p, 80.0, 0.5).g < Bar.EDGE.g, "run down: the frame heats to red")
	hot._t = Bar.HOT_PERIOD * 0.75
	var trough: Color = _px(hot.paint(170.0, 5.0), 9.0, y)
	hot._t = Bar.HOT_PERIOD * 0.25
	var crest: Color = _px(hot.paint(170.0, 5.0), 9.0, y)
	check(_same(trough, Bar.reserve_colour(0.5)) and crest.g > trough.g + 0.1 and crest.b > trough.b + 0.3, "…and the block itself pulses between its own colour and a hot white (%.2f -> %.2f green)" % [trough.g, crest.g])
	# breathing: the block's brightness swells and settles
	var br: Control = _bar(10.0, 100.0, 20.0, 16.0, true)
	br._t = 0.0
	var calm0: Color = _px(br.paint(170.0, 5.0), 9.0, y)
	br._t = Bar.BREATH_PERIOD * 0.5
	var deep_breath: Color = _px(br.paint(170.0, 5.0), 9.0, y)
	check(_same(calm0, Bar.reserve_colour(0.5)) and deep_breath.g > calm0.g + 0.08 and deep_breath.b > calm0.b + 0.15, "refilling in the scavenge stance: the block breathes (rests at its own colour, swells lighter: %.2f -> %.2f green)" % [calm0.g, deep_breath.g])
	# the glow: rings OUTSIDE the bar, throbbing - or flickering in the last seconds
	var glow: Control = _bar(10.0, 100.0, 20.0, 16.0, false, 5.0)
	p = glow.paint(170.0, 5.0)
	var outside := 0
	for item in p:
		var r3: Rect2 = item[0]
		if r3.position.x < 0.0 or r3.position.y < 0.0 or r3.end.x > 170.0 or r3.end.y > 5.0:
			outside += 1
	check(outside >= 8, "the Adrenaline glow is rings drawn outside the bar (%d rectangles out there)" % outside)
	check(_px(p, 80.0, -0.5).a > 0.1 and _px(p, 80.0, -1.5).a > 0.05 and _px(p, 80.0, -3.5).a == 0.0, "…two pixels deep, fading outward")
	check(_px(p, 9.0, y).r > 0.9 and _px(p, 9.0, y).g > 0.8, "…and the lit block goes white-gold")
	check(_same(_px(p, 0.5, y), Bar.GLOW.darkened(0.25)) and _same(_px(p, 80.0, 0.5), Bar.GLOW.darkened(0.25)), "…inside a gold frame")
	var seen := {}
	var steady_min := 9.0
	var steady_max := -9.0
	for i in 90:
		glow._t = float(i) / 60.0
		var a: float = _px(glow.paint(170.0, 5.0), 80.0, -0.5).a
		steady_min = minf(steady_min, a)
		steady_max = maxf(steady_max, a)
	check(steady_min > 0.35 and steady_max <= 0.61 and steady_max - steady_min > 0.03, "a steady surge throbs gently (%.2f..%.2f) and never goes dark" % [steady_min, steady_max])
	var fl: Control = _bar(10.0, 100.0, 20.0, 16.0, false, 1.0)
	for i in 120:
		fl._t = float(i) / 60.0
		seen[snappedf(_px(fl.paint(170.0, 5.0), 80.0, -0.5).a, 0.01)] = true
	check(seen.size() >= 2 and seen.keys().min() < 0.12, "in its last seconds the glow FLICKERS: it drops to almost nothing and back (%d levels, low %.2f)" % [seen.size(), float(seen.keys().min())])
	# no glow, nothing outside; and the collapse flash lies over everything
	var flash: Control = _bar(10.0, 100.0, 20.0, 16.0, false, 0.0, true)
	flash._flash = 1.0
	p = flash.paint(170.0, 5.0)
	check(p[p.size() - 1][1] == Bar.flash_wash(1.0, false) and p[p.size() - 1][0] == Rect2(0, 0, 170, 5), "the collapse flash is the last thing laid, across the whole bar")
	flash._flash = 0.0
	p = flash.paint(170.0, 5.0)
	check(p[p.size() - 1][1] != Bar.flash_wash(1.0, false), "…and gone when it has faded")
	_free_all()


func _test_calm() -> void:
	print("[reduce flashing]")
	var was: bool = SettingsManager.reduce_flashing
	SettingsManager.reduce_flashing = true
	var fl: Control = _bar(10.0, 100.0, 20.0, 16.0, false, 1.0)
	var lo := 9.0
	var smooth := true
	var last := -1.0
	for i in 120:
		fl._t = float(i) / 60.0
		var a: float = _px(fl.paint(170.0, 5.0), 80.0, -0.5).a
		lo = minf(lo, a)
		if last >= 0.0 and absf(a - last) > 0.07:
			smooth = false
		last = a
	check(smooth and lo >= 0.11, "the last-seconds flicker is a gentle fade with the option on (never darker than %.2f)" % lo)
	var f2: Control = _bar(10.0, 100.0, 20.0, 16.0, false, 0.0, true)
	f2._flash = 1.0
	var p: Array = f2.paint(170.0, 5.0)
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
	# each character's bar is cut from that character's OWN numbers
	var cells := {}
	for cid in ["blond_man", "blond_woman", "bald_man", "dark_woman"]:
		_play_as(cid)
		HUD._feed_stamina_bar()
		var maxv: float = WorldState.get_max_stamina()
		var line: float = WorldState.get_reserve_line()
		var push: float = WorldState.push_cost()
		check(is_equal_approx(bar.line_pts, line) and is_equal_approx(bar.push_pts, push) and is_equal_approx(bar.max_pts, maxv), "%s: the bar holds their reserve (%.0f), their shove (%.1f) and their bar (%.0f)" % [cid, line, push, maxv])
		var n: int = Bar.segment_edges(bar.max_pts, bar.line_pts, bar.push_pts).size()
		cells[cid] = n
		var want: int = ceili((maxv - line) / push - 0.000001)
		check(n == want, "%s: %d cells above the reserve (the room above it is %.0f, a shove %.1f)" % [cid, n, maxv - line, push])
	check(cells["blond_man"] > cells["dark_woman"] and cells["dark_woman"] > cells["blond_woman"], "the Tenant's cheaper shove cuts more cells than the Nurse's, and the Neighbour's deep reserve leaves her fewest (%s)" % str(cells))
	# a perk that changes the shove re-cuts the cells at once
	_play_as("dark_woman")
	var before: int = Bar.segment_edges(WorldState.get_max_stamina(), WorldState.get_reserve_line(), WorldState.push_cost()).size()
	WorldState.active_upgrades = ["U_brace"]
	HUD._feed_stamina_bar()
	check(is_equal_approx(bar.push_pts, WorldState.push_cost()) and bar.push_pts < 16.0 and Bar.segment_edges(bar.max_pts, bar.line_pts, bar.push_pts).size() > before, "Brace (a cheaper shove) cuts MORE cells")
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
