class_name StaminaRules
extends RefCounted

## THE STAMINA RULES - ONE table of numbers and the pure rules that read them (owner round 54c; the whole design is in docs/STAMINA.md).
##
## Stamina is a RESOURCE, like health, not a timer: running, walking at the combat pace, swinging, shoving and the dive roll SPEND it, and it comes back from only three
## places - REST (a full bar at a merchant floor's rest slot, and at the start of every run), ITEMS (an Ice Pack; a little from a First Aid Kit or Painkillers), and the RESERVE REFILL: the bottom 20 % of the bar is an
## emergency section that refills by itself, but ONLY while the character is in the SCAVENGE stance (slow, quiet, searching) - so "fight, back off, wait to full" is gone.
##
##   the bar            100   (the old scale, so a perk that said "+30 max" keeps its meaning)
##   the reserve line    20   (the emergency section: stamina at or under the line is "in the reserve")
##   a shove              8   (ten above the reserve + two emergency shoves; 16 before the dial)
##   a swing      3.5 / 5 / 6.5  (knife / sword / bat - all under a shove, so a fight keeps going)
##   walking, combat    0.5 a second     running   1.5 a second  (1.5 x a walk's cost per DISTANCE: it is twice as fast)
##   scavenge walking   free
##   the refill         4 a second, in the reserve, in the scavenge stance, from the first frame, up to the line and no further
##   a collapse         running or combat-walking can spend the reserve to ZERO; zero = COLLAPSE: 3 s on the floor, no movement, the things still reach you; you
##                      get up in the scavenge stance with whatever refilled meanwhile (about 12).
##   the sliver         a swing, a shove, a roll or a climb can NEVER take you to zero - it needs its cost + 1 point - so a collapse only ever comes from running out
##                      of breath, never from fighting.
##
## Every number the game spends is a DIAL here; `WorldState` folds a character's / upgrade's modifier on top (get_run_drain, push_cost, swing_cost...) and `player.gd` applies
## them per frame. Nothing outside this file re-types a figure - tests read the same constants, so a retune is one line and the tests follow it.

const BAR := 100.0
const RESERVE_LINE := 20.0

## THE FAIRNESS DIAL (owner 2026-12-26, after two playtests: stamina "ran out way too fast... something the player has in mind but not something that needs to be actively micromanaged...
## Let's run a test where we half the numbers on everything"). Every COST below is its base times this. What comes BACK (the reserve, its refill, rests, items) is not scaled, so 0.5 makes a bar last
## twice as long. 1.0 = the old game. Turn this one number when the next testers say too much or too little.
const COST_SCALE := 0.5

const PUSH_COST := 16.0 * COST_SCALE
const SWING_COST := {"knife": 7.0 * COST_SCALE, "sword": 10.0 * COST_SCALE, "bat": 13.0 * COST_SCALE}
const SWING_COST_OTHER := 10.0 * COST_SCALE          # a weapon type the table does not name (there is none today)
const WALK_DRAIN := 1.0 * COST_SCALE                 # per second of walking at the COMBAT pace (150 px/s)
const RUN_DRAIN := 3.0 * COST_SCALE                  # per second of running (300 px/s)
const REFILL_RATE := 4.0                # per second, in the reserve, scavenge stance only
const COLLAPSE_TIME := 3.0
const SLIVER := 1.0
const BOARDS_COST := 20.0 * COST_SCALE               # tearing the boards off a flat's door with BARE HANDS (owner 2026-12-26: "a full 20 points"): a whole reserve pays for one door (two since the dial). With a weapon or a screwdriver: nothing
const CLIMB_COST := 12.0 * COST_SCALE                # a balcony climb on a rope (a jump costs none: it costs injury)
const ICE_PACK_POINTS := 25.0           # one use of an Ice Pack (the item has two uses)
const HEAL_BREATH := {"007": 16.0, "010": 8.0}      # what a MEDICAL item gives back on top of its healing, by item id: a First Aid Kit, two shoves' worth; Painkillers, one a use. Another one needs a row here and its line in Items.json
const RESERVE_MAX := 50.0               # however many perks deepen the reserve (Vivianne 36 + Steady Breath 8 + Deep Reserve 16 would be 60), half the bar is the most that refills by itself

## ADRENALINE (the Adrenaline Junkie upgrade): in the reserve, a run costs nothing for SURGE_TIME seconds, then it wears off, then it needs SURGE_COOLDOWN before it can start again.
const SURGE_TIME := 10.0
const SURGE_WARN := 2.0                 # the last seconds of a surge: the bar flickers (it is about to wear off)
const SURGE_COOLDOWN := 60.0

const EPS := 0.0001


## What a swing of this weapon costs BEFORE any character / upgrade / workbench modifier.
static func swing_base(weapon_type: String) -> float:
	return float(SWING_COST.get(weapon_type, SWING_COST_OTHER))


## May `cost` be paid from `stamina` without reaching zero? (cost + the sliver: a swing, a shove, a roll or a climb can never be the thing that empties the bar.)
static func can_pay(stamina: float, cost: float) -> bool:
	return stamina + EPS >= cost + SLIVER


## The stamina a medical item gives back when it heals (0 for most of them).
static func heal_breath(item_id: String) -> float:
	return float(HEAL_BREATH.get(item_id, 0.0))


## What is left after paying `cost` (never under zero; `can_pay` is the gate, this is only arithmetic).
static func pay(stamina: float, cost: float) -> float:
	return maxf(stamina - cost, 0.0)


## At or under the reserve line: the emergency section of the bar. (A refill ends exactly ON the line, which counts as in the reserve.)
static func in_reserve(stamina: float, line: float) -> bool:
	return stamina <= line + EPS


## Can this be paid from above the reserve? (The balcony's slip chance: a climb paid from above the line cannot slip. A flat's boards read this too until 2026-12-26.)
static func can_pay_above_reserve(stamina: float, cost: float, line: float) -> bool:
	return stamina - cost >= line - EPS


## Bare hands on a flat's boards: `left` is what is still to pay. A full reserve is ALWAYS enough (owner 2026-12-26: "it can be used once with our emergency replenish stamina too, as a just
## in case"), so nobody without a weapon is ever locked out for good: they catch their breath first.
static func can_tear_boards(stamina: float, left: float, line: float) -> bool:
	return stamina + EPS >= minf(left, line)


## What the work leaves in the bar: it never takes it to zero (tearing boards off is not a collapse), it stops at the sliver.
static func after_boards(stamina: float, cost: float) -> float:
	return maxf(stamina - cost, minf(stamina, SLIVER))


## One frame of the reserve refill: up to the line and no further, and not at all above it.
static func refill(stamina: float, line: float, rate: float, dt: float) -> float:
	if stamina >= line:
		return stamina
	return minf(stamina + rate * dt, line)


## What a rope climb leaves in the bar: its cost is paid, but the climb is never what takes the bar to zero (a climb is not a collapse) - it leaves at least the sliver, or what little there was.
static func after_climb(stamina: float, cost: float) -> float:
	return maxf(stamina - cost, minf(stamina, SLIVER))


## One frame of a running / walking drain: never under zero.
static func drain(stamina: float, rate: float, dt: float) -> float:
	return maxf(stamina - rate * dt, 0.0)


## Out of breath: the bar is empty (the drain clamps at exactly zero).
static func is_collapse(stamina: float) -> bool:
	return stamina <= 0.0


## How many `cost`-sized payments in a row `stamina` can make with the sliver rule (the shoves left in the bar; also the bar's own segments).
static func payments(stamina: float, cost: float) -> int:
	if cost <= 0.0:
		return 0
	return maxi(0, floori((stamina - SLIVER + EPS) / cost))


## Free running: the surge is on and the character is in the reserve.
static func free_run(surge_left: float, stamina: float, line: float) -> bool:
	return surge_left > 0.0 and in_reserve(stamina, line)


## The reserve line once every modifier has folded in: never under zero, never over RESERVE_MAX.
static func clamp_line(line: float) -> float:
	return clampf(line, 0.0, RESERVE_MAX)


## One frame of the adrenaline clock: [left, cooldown] after `dt` more seconds. A surge that runs out starts its cooldown in the same step; a cooldown only runs down while no surge is on.
static func surge_step(left: float, cooldown: float, dt: float) -> Array:
	if left > 0.0:
		left -= dt
		if left <= 0.0:
			return [0.0, SURGE_COOLDOWN]
		return [left, cooldown]
	return [0.0, maxf(cooldown - dt, 0.0)]


## May a surge start now? None running, off cooldown, and a run under way in the reserve (an empty bar cannot run at all).
static func can_start_surge(left: float, cooldown: float, stamina: float, line: float) -> bool:
	return left <= 0.0 and cooldown <= 0.0 and stamina > 0.0 and in_reserve(stamina, line)


## SECOND WIND (the workbench proc): a kill gives back what the killing swing cost - a swing's worth, never more. This names the weapon whose swing is refunded: its own, except that a shot
## costs no stamina, so a gun's kill gives back a KNIFE's swing (the caller prices it - the character's trait and perks fold in there, as they do for a real swing).
static func wind_weapon(weapon_type: String) -> String:
	return "knife" if weapon_type == "gun" else weapon_type
