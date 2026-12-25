extends RefCounted

## THE ROT (round 63; owner: "work on the rot floors and rot variants"): what is taking the building between the hotel's floors and the green ones. Floors 20 to 13 go off: damp climbs out of the skirting, mould
## opens over the wallpaper, slime ropes down from the ceiling and lies in the boards. From 12 down the plants feed on it: the rot thins out over three floors as the green comes in (scripts/overgrowth.gd).
##
## This file is the one place that says HOW MUCH, as overgrowth.gd is for the plants; corridor_growth.gd and room_growth.gd lay both, by the same rules (`theme` "rot" or "green"), from one drawn library each.
## Pure functions of (master_seed, floor[, apartment], run): nothing is saved, what was there in run 1 is still there in run 3, and fire has burnt it off where it burned.

const TOP_FLOOR := 20
const BOTTOM_FLOOR := 13
const BASE := 0.14                     # floor 20 on the first morning
const DEPTH_SPAN := 0.40               # ...and this much more by floor 13
const RUN_STEP := 0.12
const JITTER := 0.07
const FADE := {12: 0.55, 11: 0.32, 10: 0.15}      # what is left of floor 13's under the green
const APT_SPREAD := 0.20


static func _rng(purpose: String, a: int, b: int = 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(str(WorldState.master_seed) + "rot" + purpose + str(a) + "/" + str(b))
	return r


## How far gone floor `floor_num` is at `run` (1..3), 0..1. Nothing above floor 20, nothing below 10.
static func level(floor_num: int, run: int) -> float:
	if floor_num > TOP_FLOOR or floor_num < 10:
		return 0.0
	var f := maxi(floor_num, BOTTOM_FLOOR)
	var depth: float = float(TOP_FLOOR - f) / float(TOP_FLOOR - BOTTOM_FLOOR)
	var l: float = BASE + DEPTH_SPAN * depth + _rng("floor", f).randf_range(-JITTER, JITTER) + RUN_STEP * float(maxi(run, 1) - 1) * (1.0 + 0.5 * depth)
	l = clampf(l, 0.0, 1.0) * float(FADE.get(floor_num, 1.0))
	var fire: int = WorldState.fire_intensity(floor_num) if run == WorldState.current_run else -1
	if fire >= WorldState.FIRE_BLAZE:
		return 0.0
	if fire >= WorldState.FIRE_LIGHT:
		l *= 0.4
	return l


## One flat's: its floor's, moved by the flat itself - a few have stayed dry, a few have gone altogether.
static func room_level(floor_num: int, apartment_id: String, run: int, fire_stage: int = -1) -> float:
	if fire_stage >= WorldState.FIRE_BLAZE:
		return 0.0
	var l: float = level(floor_num, run)
	if l <= 0.0:
		return 0.0
	return clampf(l + _rng("apt", floor_num, hash(apartment_id)).randf_range(-APT_SPREAD, APT_SPREAD) * minf(1.0, l * 3.0), 0.0, 1.0)
