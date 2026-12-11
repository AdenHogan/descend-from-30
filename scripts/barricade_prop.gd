extends Node2D

# Visual cue for a barricaded stairwell: a small pile of crates/planks wedged
# across the opening. PURELY decorative — the pry action lives on the stairwell
# trigger behind it (stairwell.gd). Spawned by building_floors at each active
# stairwell and told its `choke_floor`; it then keeps itself visible ONLY while
# that stairwell is actually barricaded (is_stair_blocked), so the crates can
# never disagree with the block — they vanish the instant it's pried, and a dev
# F2 toggle shows/hides them live. z 0 (backdrop) so actors at z 1 pass in front.
#
# TEMPORARY ART: procedural crates. Keep the pile centred on x and rising from
# the origin (placed at floor level) so building_floors can keep placing it by
# the stairwell x. Size/tint/floor tunables are up top.

# A short, tidy pile — 2 crates wide, ~2 high with the top row offset — so it
# reads as "wedged in" without towering or sinking below the floor.
const CRATE_W := 46.0
const CRATE_H := 34.0
const COLS := 2

const CRATE := Color(0.40, 0.28, 0.16)
const CRATE_HI := Color(0.50, 0.36, 0.21)
const CRATE_LINE := Color(0.13, 0.09, 0.04)

# A DOWN stairwell has a banister beside its steps (stairwell.gd), and since round 54c a barricade must not hide it: the way over the
# pile is the jump (docs/STAIR_BARRICADES.md). So the pile there sits ON THE STEPS - stacked high and one crate wide instead of two wide,
# its centre STEPS_SHIFT px off the stair trigger toward the wall - leaving the banister's zone (24..56 px from the trigger) in plain view.
# The up stairwells have no banister and keep the wide pile.
const STEPS_ROWS := 3
const STEPS_SLIDE := [0.0, 4.0, -3.0]   # px each row of the heap sits off the column's centre, bottom row first (it was heaped, not set)
const STEPS_SHIFT := 4.0                # px the heap's centre sits off the stair trigger, toward the wall

var choke_floor: int = -1   # set by building_floors; -1 = always visible (tests)
var on_steps: bool = false  # the narrow heap on the steps of a down stairwell (set by building_floors)


func _ready() -> void:
	z_index = 0
	add_to_group("barricade_prop")
	_sync_visible()
	queue_redraw()


func _process(_delta: float) -> void:
	_sync_visible()


func _sync_visible() -> void:
	# Crates are shown iff this stairwell is really barricaded right now.
	visible = choke_floor < 0 or WorldState.is_stair_blocked(choke_floor)


## The crates in DRAW order (the top row first, the bottom row last = the front of the pile), each {rect (local), shade 0 = the light crate}.
## The pile RISES from the origin (placed at floor level): the bottom row sits at y=0 and the row above is nudged in and up so the lower
## crates half-cover it. ONE source for what is drawn and for `extent()` (the tests measure the pile against the banister).
func crates() -> Array:
	var out: Array = []
	var step := CRATE_H * 0.6                      # row overlap
	var rows := STEPS_ROWS if on_steps else 2
	for pass_i in range(rows):
		var r := rows - 1 - pass_i                 # the top row first
		var cols_here := 1 if on_steps else (COLS if r == 0 else COLS - 1)
		var base_x := -float(cols_here) * CRATE_W / 2.0
		if on_steps:
			base_x += float(STEPS_SLIDE[r])
		var top := -CRATE_H - float(r) * step
		for c in range(cols_here):
			out.append({"rect": Rect2(base_x + c * CRATE_W + 2.0, top + 2.0, CRATE_W - 4.0, CRATE_H - 4.0), "shade": (r + c) % 2})
	return out


## The pile's box in the prop's own coordinates (add `global_position` for the world's).
func extent() -> Rect2:
	var box := Rect2()
	var first := true
	for cr in crates():
		box = cr["rect"] if first else box.merge(cr["rect"])
		first = false
	return box


func _draw() -> void:
	for cr in crates():
		var rect: Rect2 = cr["rect"]
		draw_rect(rect, CRATE_HI if int(cr["shade"]) == 0 else CRATE)
		draw_rect(rect, CRATE_LINE, false, 2.0)
		draw_line(Vector2(rect.position.x, rect.position.y + rect.size.y),
			Vector2(rect.position.x + rect.size.x, rect.position.y), CRATE_LINE, 1.5)
