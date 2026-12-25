class_name EnemyVariants
extends RefCounted

# THE VARIANTS (docs/ENEMY_AI_TABLE.md section 4): a base kind changed by the part of the building it is in. A variant is a row of data/enemy_kinds.json with `variant_of` (the base slot it can take), `floors`
# ([top, bottom], inclusive) and `share` (the part of that kind's slots it takes, runs 1 / 2 / 3). The corridor spawner asks `dress` for every slot after the ordinary mix has been rolled, so the mix itself
# (WorldState.enemy_type_for) is what it always was. Pure functions of (seed, floor, run, slot key): a pan backdrop and its live commit agree, and nothing is saved.
#
# The Overgrown Servant also needs something GROWING: none on a floor with no growth on it (above 12, or burnt out), and `stand_x` moves it to the nearest plant on the floor within REACH.

const Growth := preload("res://scripts/overgrowth.gd")
const CorridorGrowth := preload("res://scripts/corridor_growth.gd")
const REACH := 90.0
const SPAN := Vector2(265.0, 1105.0)           # the corridor's span for spawning (building_floors `_spawn_zombies`)
const GROWS_ON_FLOOR := ["tuft", "flower", "fern", "roots"]
const APART := 34.0                            # two of them never share a plant

static var _plants_key: String = ""
static var _plants: Array = []


## The type a corridor slot really holds: `etype` ("zombie_standard"...), or the variant that has taken it.
## `green` < 0 = ask the corridor how much grows here; a flat says for itself (0 = nothing on its floor to stand by).
static func dress(floor_num: int, spawn_key: String, etype: String, green: float = -1.0) -> String:
	var base := etype.trim_prefix("zombie_")
	for k in EnemyTraits.kinds():
		if str(EnemyTraits.value(k, "variant_of", "")) != base:
			continue
		var floors = EnemyTraits.value(k, "floors", [0, 0])
		if floor_num > int(floors[0]) or floor_num < int(floors[1]):
			continue
		if bool(EnemyTraits.value(k, "needs_growth", false)) and (Growth.level(floor_num, WorldState.current_run) if green < 0.0 else green) <= 0.0:
			continue
		var share = EnemyTraits.value(k, "share", [0.0, 0.0, 0.0])
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(WorldState.master_seed) + "evariant" + k + spawn_key + str(WorldState.current_run))
		rng.randi()
		if rng.randf() < float(share[clampi(WorldState.current_run - 1, 0, 2)]):
			return "zombie_" + k
	return etype


## Where an overgrown one stands: by the nearest thing growing out of the floor within REACH of its slot (its slot's own x when there is none, or one of them is there already).
static func stand_x(floor_num: int, x: float, base_name: String, art_x: float, taken: Array) -> float:
	return _nearest(plants(floor_num, base_name, art_x).filter(func(px): return px >= SPAN.x and px <= SPAN.y and PlantSites.keeps_clear(floor_num, px)), x, taken)


## The same in a FLAT: `at` = what grows out of its floor (RoomGrowth.floor_plants), [lo, hi] the stretch its enemies are laid in.
static func stand_x_flat(at: Array, x: float, lo: float, hi: float, taken: Array) -> float:
	return _nearest(at.filter(func(px): return px >= lo and px <= hi), x, taken)


static func _nearest(at: Array, x: float, taken: Array) -> float:
	var best := x
	var gap := REACH
	for px in at:
		if taken.any(func(t): return absf(float(t) - px) < APART):
			continue
		if absf(px - x) < gap:
			gap = absf(px - x)
			best = px
	return best


## The world x of everything growing out of this corridor's floor this run.
static func plants(floor_num: int, base_name: String, art_x: float) -> Array:
	var key := "%d/%d/%d/%s/%.2f" % [WorldState.master_seed, floor_num, WorldState.current_run, base_name, Growth.level(floor_num, WorldState.current_run)]
	if key != _plants_key:
		_plants_key = key
		_plants = []
		for d in CorridorGrowth.plan(floor_num, WorldState.current_run, base_name):
			if d["kind"] in GROWS_ON_FLOOR:
				var tex: Texture2D = CorridorGrowth._tex(d["name"])
				_plants.append(roundf(art_x + float(d["pos"].x) + tex.get_size().x * 0.5))
	return _plants
