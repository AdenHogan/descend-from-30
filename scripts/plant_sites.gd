class_name PlantSites
extends RefCounted

# WHERE THE BULB STANDS, AND WHAT LIES ON THE FLOOR FOR IT (round 51e / 51f; owner 2026-12-06, "Wire it all yeah": "Bulb only from floor 12 down"; "make sure that Molotov parts are on the floor, at least two
# of each part in case they are spawning in apartments on the other side of the large one ... obviously don't make it too easy to find and put together").
#
# A corridor floor from 12 down to 2 may be HELD by a Bulb (scripts/enemy_zombie_bulb.gd): a rooted plant that cannot be passed or pushed, so the way to the down stair is shut until it is dead. Whether this floor
# has one THIS run, and where, is decided once - the first time anything asks (the first build of the floor: a stair pan's backdrop or the live floor) - and kept in `WorldState.bulb_sites` (saved), so
# every later visit, a backdrop and its commit, a rest that shifts the building: all agree, and a rooted plant never walks. A floor that has one has the parts of a molotov lying on the corridor floor on the side
# you arrive from, laid once (the same record says so): 2 Empty Bottles (024) and 2 Torn Clothes (009), spread out and mixed - the dead apartments on the arrival side may hold more, those beyond the Bulb cannot be reached.
#
# THE RULES (every one a number below, tests/plant_site_test.gd checks each):
#   * `WorldState.plant_rule` (only the real New Game turns it on, like `survivor_rule`; every test starts without) - or `WorldState.dev_bulb` 1 (forces the chance and the rule, never the geometry), 0 (never).
#   * Floors TOP_FLOOR..BOTTOM_FLOOR. Floor 1 is the last step into the lobby: never a wall there (the corridor boss is exempt from it too).
#   * Not a haven (a floor the player helped a survivor on is quiet), not charred (a husk: it burned), no corridor boss, and no one else in the corridor (a survivor, a quest giver, a rescue treats every
#     "zombie" as a threat, and a Bulb never fights back at them).
#   * CHANCE per floor by run (the plant spreads as the day wears on).
#   * The spot is a MIDPOINT between two doors, never in front of one (a player stepping out of a flat is put at the door's x: nobody is ever born inside the body) and far enough from the stair you arrive by
#     that its ring of globs does not reach the arrival point (the descent arrives at 188 on a floor whose down stair is on the right, at 1162 otherwise).
# Nothing else may be born inside it either: `keeps_clear` is what the zombie spawner and the corridor boss ask.

const TOP_FLOOR := 12                              # the first floor that can hold one ("from floor 12 down")
const BOTTOM_FLOOR := 2
const CHANCE := [0.15, 0.25, 0.35]                 # per eligible floor, runs 1 / 2 / 3. A PLACEHOLDER: the owner's call (docs/ENEMY_MOVEMENT.md "The spitter - the plant")
# The corridor's door midpoints (doors at 316 / 444 / 570 / 696 / 829, building_floors.tscn): 380 / 507 / 633 / 762.5 (763). A spot must leave the arrival stair's end (188 / 1162) a whole fan away: the globs
# come down within ~197 px of the body and a parts window needs ~100 px of floor beyond that.
const SPOTS_FROM_LEFT := [633.0, 763.0]            # arriving at the LEFT stair (188): odd floors
const SPOTS_FROM_RIGHT := [380.0, 507.0, 633.0, 763.0]   # arriving at the RIGHT stair (1162): even floors. WHOLE pixels (763, not the 762.5 midpoint): the floor remembers a body to the pixel (world_state.gd `record_zombie` snaps x), so a Bulb that left and came back must stand where it was decided
const SETTLED_Y := 374.0                           # its origin (feet on the 419 line: the big rigs' measured plane, docs/Y_PLANES.md)
const KEEP_OUT := 90.0                             # nobody else is born within this of its centre (its body is 46 px each side, a Servant's another ~20)

# The molotov parts: an Empty Bottle (024: the recipe's `is_bottle`, never the Broken Bottle 023) and Torn Clothes (009) - scripts/crafting.gd "molotov". Two of EACH.
const BOTTLE := "024"
const CLOTH := "009"
const PARTS := [[BOTTLE, 2], [CLOTH, 2]]
const PART_Y := 412.0                              # the corridor's REST plane for a dropped item (world_state.gd `LEGACY_FLOAT["floor"]`)
const PART_GAP := 26.0                             # px between two parts on the floor (never a pile)
const PART_FROM_BULB := 217.0                      # no part nearer its centre: the globs come down within ~197 px, a part is picked up from outside the ring
const PART_DOOR_CLEAR := 18.0                      # nor on a door's own line (the lift, the maintenance door)
const SPAN_MIN := 265.0                            # the corridor's span for spawning (the zombies' own: `_spawn_zombies`): clear of both stairwells
const SPAN_MAX := 1105.0
const LIFT_X := 1029.5
const MAINTENANCE_X := 929.0


## Is the rule on at all?
static func rule_on() -> bool:
	if WorldState.dev_bulb == 0:
		return false
	return WorldState.dev_bulb == 1 or WorldState.plant_rule


## Could this floor hold one by its NUMBER alone?
static func in_band(floor_num: int) -> bool:
	return floor_num <= TOP_FLOOR and floor_num >= BOTTOM_FLOOR


static func site_key(floor_num: int) -> String:
	return "%d:%d" % [floor_num, WorldState.current_run]


## The key a Bulb on this floor is remembered under (killed_zombies / zombie_positions): one per (floor, run), like the corridor boss's.
static func spawn_key(floor_num: int) -> String:
	return "bulb:%d:%d" % [floor_num, WorldState.current_run]


## Which side the descent arrives on (the other end from the down stair).
static func arrives_left(floor_num: int) -> bool:
	return WorldState.canonical_stair_arrival_side(floor_num) == "left"


static func spots_for(floor_num: int) -> Array:
	return SPOTS_FROM_LEFT if arrives_left(floor_num) else SPOTS_FROM_RIGHT


## The Bulb's x on this floor THIS run: -1.0 = none. Decided and kept the first time it is asked (see the header).
static func bulb_x(floor_num: int) -> float:
	if not rule_on() or not in_band(floor_num):
		return -1.0
	var key := site_key(floor_num)
	var rec = WorldState.bulb_sites.get(key)
	if rec is Dictionary:
		return float(rec.get("x", -1.0))
	var x := _decide(floor_num)
	WorldState.bulb_sites[key] = {"x": x, "parts": false}
	return x


static func floor_has_bulb(floor_num: int) -> bool:
	return bulb_x(floor_num) >= 0.0


static func _decide(floor_num: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + "bulbsite" + str(floor_num) + str(WorldState.current_run))
	rng.randi()                                    # near-identical keys seed near-identical first draws (see SurvivorPlan._rng): skip one
	var roll: float = rng.randf()
	var pick: int = int(rng.randi())
	var chance: float = float(CHANCE[clampi(WorldState.current_run - 1, 0, CHANCE.size() - 1)])
	if WorldState.dev_bulb != 1 and roll >= chance:
		return -1.0
	if not site_free(floor_num):
		return -1.0
	var spots := spots_for(floor_num)
	return float(spots[pick % spots.size()])


## Is this floor one nothing else holds: no haven, no husk, no boss, nobody in the corridor?
static func site_free(floor_num: int) -> bool:
	if WorldState.haven_floor(floor_num):
		return false
	if WorldState.is_floor_charred(floor_num):
		return false
	if WorldState.floor_has_boss(floor_num):
		return false
	return SurvivorPlan.corridor_records(floor_num).is_empty()


## Is `x` outside the keep-out of this floor's Bulb (or has the floor none)? What the zombie spawner and the corridor boss ask before they place a body.
static func keeps_clear(floor_num: int, x: float) -> bool:
	var bx := bulb_x(floor_num)
	return bx < 0.0 or absf(x - bx) >= KEEP_OUT


# --- the parts of a molotov, on the floor -----------------------------------------------------------------------------------------------------------------------------------------

## The stretch of corridor floor the parts may lie on: the arrival side of the Bulb, from the stair end (SPAN_MIN / SPAN_MAX) to PART_FROM_BULB short of it. x = lo, y = hi.
static func parts_window(floor_num: int, bulb: float) -> Vector2:
	if arrives_left(floor_num):
		return Vector2(SPAN_MIN, bulb - PART_FROM_BULB)
	return Vector2(bulb + PART_FROM_BULB, SPAN_MAX)


## The x's a part may NOT lie on: a door's own line (the five flats', the lift, a maintenance floor's door).
static func door_lines(floor_num: int) -> Array:
	var out: Array = []
	for apt in WorldState.APARTMENT_X:
		out.append(float(WorldState.APARTMENT_X[apt]))
	out.append(LIFT_X)
	if WorldState.is_maintenance_floor(floor_num):
		out.append(MAINTENANCE_X)
	return out


## The x's a part may stand on: every pixel of the window that is `door_clear` from every door line.
static func _candidates(win: Vector2, lines: Array, door_clear: float) -> Array:
	var out: Array = []
	var x := ceilf(win.x)
	while x <= win.y:
		var ok := true
		for d in lines:
			if absf(x - float(d)) < door_clear:
				ok = false
				break
		if ok:
			out.append(x)
		x += 1.0
	return out


## `total` x's from the ascending candidates, each at least `gap` from the one before, chosen at random (seeded) but never into a corner: the furthest each pick may stand is worked out from the right
## first, so a pick can never leave the rest without room. [] when the candidates cannot hold `total` at this gap.
static func _spread(cands: Array, total: int, gap: float, rng: RandomNumberGenerator) -> Array:
	if cands.size() < total:
		return []
	var latest: Array = []
	latest.resize(total)
	var bound: float = INF
	for k in range(total - 1, -1, -1):
		var best: float = -INF
		for c in cands:
			if float(c) <= bound and float(c) > best:
				best = float(c)
		if best == -INF:
			return []
		latest[k] = best
		bound = best - gap
	var out: Array = []
	var from_x: float = -INF
	for k in range(total):
		var opts: Array = []
		for c in cands:
			if float(c) >= from_x and float(c) <= float(latest[k]):
				opts.append(c)
		if opts.is_empty():
			return []
		var pick: float = float(opts[rng.randi_range(0, opts.size() - 1)])
		out.append(pick)
		from_x = pick + gap
	return out


## Where the parts lie, as [{"id", "x"}] in the order they are laid. A pure function of the seed, the floor, the run and the Bulb's x: two bottles and two bits of cloth, mixed and spread, never a pile, never nearer
## the Bulb than PART_FROM_BULB, never on a door's line. (If a window were ever too tight for the full gap the gap relaxes - a floor with a Bulb must never be one without its parts - and the test says it never has to.)
static func parts_plan(floor_num: int, bulb: float) -> Array:
	var win := parts_window(floor_num, bulb)
	var total := 0
	for p in PARTS:
		total += int(p[1])
	var cands := _candidates(win, door_lines(floor_num), PART_DOOR_CLEAR)
	if cands.size() < total:
		cands = _candidates(win, [], 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + "bulbparts" + str(floor_num) + str(WorldState.current_run) + str(int(bulb)))
	rng.randi()
	var chosen: Array = []
	for gap in [PART_GAP, PART_GAP * 0.6, PART_GAP * 0.3, 0.0]:
		chosen = _spread(cands, total, gap, rng)
		if chosen.size() == total:
			break
	var ids: Array = []
	for p in PARTS:
		for _n in range(int(p[1])):
			ids.append(String(p[0]))
	for i in range(ids.size() - 1, 0, -1):             # the kinds are what is mixed: the places are left to right
		var j: int = rng.randi_range(0, i)
		var t = ids[i]
		ids[i] = ids[j]
		ids[j] = t
	var out: Array = []
	for n in range(mini(chosen.size(), ids.size())):
		out.append({"id": ids[n], "x": float(chosen[n])})
	return out


## Lay this floor's parts, ONCE (the site's record says so: a part taken is never laid again). Returns the drop keys it laid ([] = none to lay / already laid). `scene_path` is the scene the floor is built in.
static func lay_parts(floor_num: int, scene_path: String) -> Array:
	var bx := bulb_x(floor_num)
	if bx < 0.0:
		return []
	var rec: Dictionary = WorldState.bulb_sites[site_key(floor_num)]
	if bool(rec.get("parts", false)):
		return []
	rec["parts"] = true
	var keys: Array = []
	for part in parts_plan(floor_num, bx):
		keys.append(WorldState.add_world_drop(String(part["id"]), Vector2(float(part["x"]), PART_Y), floor_num, {"scene": scene_path, "apartment_id": ""}))
	return keys
