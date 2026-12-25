class_name SurvivorWord
extends RefCounted

# WHAT A SURVIVOR YOU HELPED DOES FOR YOU (owner round 58: "Helping an NPC should always be rewarding"). Someone whose fight you ended in
# time owes you ONE favour, and you choose which by talking to them:
#   "Where should I look?"  - a flat worth the trip: `SPOT_GOOD` good pieces and some scrap are GUARANTEED in it from that moment.
#   "Have you seen...?"     - you name a thing off a list, and they name the flat they saw one in: that one thing is guaranteed there.
# Besides that they will tell you a true thing or two about the floors below ("tips"), which costs no favour.
#
# A promise is a RECORD (`WorldState.told`, saved, cross-run, cleared by new_game), never a seed: a rest re-rolls the building and must not
# break someone's word. It names a flat you can walk into (door open or forceable, nobody's home, no fire, not been in), it holds that door
# from being locked or boarded by the hours that pass (`keep_doors`), and the room lays the things when it is built (`lay`) - and lays them again if a
# rest dealt that flat's furniture anew - until each has been found. It is on the map and in the journal from the moment it is said.

const FLOORS_DOWN := 5                    # how far below they know about
const SPOT_GOOD := 2                      # good pieces in "somewhere worth a look"
const SPOT_SCRAP := 25                    # ...and this much scrap beside them
const THANKS_SCRAP := 40                  # there is no flat left to name: they give what they have
const TIPS_HELPED := 2                    # true things about the building, for someone you helped
const TIPS_CALM := 1                      # ...and for someone you only sat with
const SPOT_WEIGHTS := {"007": 3, "020": 3, "035": 2, "019": 2, "014": 2, "036": 2, "016": 2, "017": 1, "003": 1, "018": 1, "015": 1}
# What may be asked after, in the order of the list. No guns or blades: a favour is worth a find, not a run.
const ASK := ["006", "007", "010", "015", "021", "016", "002", "035", "036", "020", "019", "018"]
const ITEM_SAID := {"006": "bandages", "007": "a first aid kit", "010": "painkillers", "015": "a torch", "021": "a battery", "016": "bullets", "002": "a hammer",
	"035": "a crowbar", "036": "a fire extinguisher", "020": "a fuse", "019": "a toolbox", "018": "some rope", "005": "a tin of food", "011": "an ice pack"}
const AMOUNTS := {"016": 5}
const COUNT_WORDS := ["no", "one", "two", "three", "four", "five", "six"]


static func spots() -> Dictionary:
	if not WorldState.told.has("spots"):
		WorldState.told["spots"] = {}
	return WorldState.told["spots"]


static func notes() -> Dictionary:
	if not WorldState.told.has("notes"):
		WorldState.told["notes"] = {}
	return WorldState.told["notes"]


## The promise about this flat that is still to be found ({} = none).
static func pending(apt: String) -> Dictionary:
	var s: Dictionary = spots().get(apt, {})
	return s if not s.is_empty() and not is_done(s) else {}


static func is_done(s: Dictionary) -> bool:
	return Array(s.get("found", [])).size() >= Array(s.get("items", [])).size()


# --- the favour -----------------------------------------------------------------------------------

static func owe(rec: Dictionary) -> void:
	if str(rec.get("favour", "")) == "":
		rec["favour"] = "owed"
		rec["tips"] = TIPS_HELPED
		WorldState.update_survivor(str(rec.get("key", "")), {"favour": "owed", "tips": TIPS_HELPED})


static func owed(rec: Dictionary) -> bool:
	return str(rec.get("favour", "")) == "owed"


static func _pay_favour(rec: Dictionary) -> void:
	rec["favour"] = "paid"
	WorldState.update_survivor(str(rec.get("key", "")), {"favour": "paid"})


## The answers on offer: [{"id", "label", "enabled", "hint"}]. `page` "" = the first question, "ask" = the list of things. [] = nothing left to say.
static func menu(rec: Dictionary, page: String = "") -> Array:
	var out: Array = []
	if page == "ask":
		for id in ASK:
			out.append({"id": "item:" + str(id), "label": str(ItemData.get_item(id).get("name", id)), "enabled": true, "hint": ""})
		out.append({"id": "back", "label": "Never mind", "enabled": true, "hint": ""})
		return out
	if owed(rec):
		out.append({"id": "spot", "label": "Where should I look?", "enabled": true, "hint": ""})
		out.append({"id": "ask", "label": "Have you seen...", "enabled": true, "hint": ""})
	if int(rec.get("tips", 0)) > 0 and not facts(int(rec.get("floor", WorldState.current_floor))).is_empty():
		out.append({"id": "tip", "label": "What's below us?", "enabled": true, "hint": ""})
	if not out.is_empty():
		out.append({"id": "bye", "label": "Take care", "enabled": true, "hint": ""})
	return out


## "Where should I look?": names a flat and puts the promise on record. Returns {"moment", "apt", "floor", "item"} (moment "word_nowhere" = no flat to name: paid in scrap).
static func give_spot(rec: Dictionary) -> Dictionary:
	var rng := _rng(rec, "spot")
	var items: Array = []
	while items.size() < SPOT_GOOD:
		var id := _weighted(SPOT_WEIGHTS, rng)
		if not (id in items):
			items.append(id)
	items.append("037")
	return _promise(rec, "spot", items, rng)


## "Have you seen a ...?"
static func give_seen(rec: Dictionary, item_id: String) -> Dictionary:
	if not (item_id in ASK):
		return {}
	return _promise(rec, "seen", [item_id], _rng(rec, "seen"))


static func _promise(rec: Dictionary, kind: String, items: Array, rng: RandomNumberGenerator) -> Dictionary:
	if not owed(rec):
		return {}
	var from: int = int(rec.get("floor", WorldState.current_floor))
	var apt := pick_flat(from, rng)
	_pay_favour(rec)
	if apt == "":
		WorldState.add_scrap(THANKS_SCRAP)
		HUD.show_feedback("They give you %d scrap." % THANKS_SCRAP)
		return {"moment": "word_nowhere", "apt": "", "floor": from, "item": ""}
	spots()[apt] = {"kind": kind, "items": items, "nodes": {}, "found": [], "run": WorldState.current_run, "from": from}
	HUD.show_feedback("Flat %s is marked on your map." % apt)
	return {"moment": "word_" + kind, "apt": apt, "floor": WorldState._apartment_floor(apt), "item": str(items[0])}


## The flat they name: below them first (1-5 floors), then their own floor, then the three above. "" = none will do.
static func pick_flat(from: int, rng: RandomNumberGenerator) -> String:
	var below: Array = []
	for f in range(from - 1, from - 1 - FLOORS_DOWN, -1):
		below.append(f)
	for floors in [below, [from], [from + 1, from + 2, from + 3]]:
		var able: Array = []
		for f in floors:
			for i in range(1, 6):
				var apt := str(int(f) * 100 + i)
				if flat_ok(apt):
					able.append(apt)
		if not able.is_empty():
			return str(able[rng.randi() % able.size()])
	return ""


## A flat a person can be sent to: walk-in, nobody's home, no fire on it or in the corridor outside, never been in, not promised already.
static func flat_ok(apt: String) -> bool:
	var f: int = WorldState._apartment_floor(apt)
	if f < SurvivorPlan.FIRST_FLOOR or f > SurvivorPlan.LAST_FLOOR or spots().has(apt):
		return false
	if WorldState.map_entered.has(apt) or apt in WorldState.run_apartments_looted or WorldState.fire_intensity(f) >= 0:
		return false
	return SurvivorPlan.hider_flat_ok(apt)


# --- the promise kept -----------------------------------------------------------------------------

## A flat has been built (`room._after_modules_ready`): the promised things go into its search spots. `nodes` = [{"anchor": name, "node": Marker2D, "searched": bool}], every
## ordinary spot. Each thing keeps the spot it was given; one whose spot is gone (a rest dealt the flat again) is given another. A spot is used even when it
## was already searched, or burnt out, if there is no other: the promise is kept.
static func lay(apt: String, nodes: Array) -> int:
	var s := pending(apt)
	if s.is_empty() or nodes.is_empty():
		return 0
	var at: Dictionary = s["nodes"]                    # str(index into items) -> the spot's name
	var by_name := {}
	for n in nodes:
		by_name[str(n["anchor"])] = n
	var laid := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("word" + apt + str(WorldState.fire_seed()))
	for i in Array(s["items"]).size():
		var k := str(i)
		if k in s["found"]:
			continue
		if not by_name.has(str(at.get(k, ""))):
			var free: Array = nodes.filter(func(n): return not (str(n["anchor"]) in at.values()) and not n["searched"])
			if free.is_empty():
				free = nodes.filter(func(n): return not (str(n["anchor"]) in at.values()))
			if free.is_empty():
				continue                                   # (more things than spots: it waits for the ones before it to be taken)
			at[k] = str(free[rng.randi() % free.size()]["anchor"])
		var spot: Dictionary = by_name[at[k]]
		var id := str(s["items"][i])
		WorldState.clear_anchor_item(apt, at[k])
		WorldState.set_anchor_item(apt, at[k], id)
		if id == "037":
			WorldState.set_anchor_amount(apt, at[k], SPOT_SCRAP)
		elif AMOUNTS.has(id):
			WorldState.set_anchor_amount(apt, at[k], int(AMOUNTS[id]))
		WorldState.searched_anchors.erase(apt + ":" + at[k])
		var node = spot.get("node")
		if node != null and is_instance_valid(node):
			node.visible = true
			node.set_process(true)
		laid += 1
	return laid


## A spot has been searched (`WorldState.mark_anchor_searched`): what was promised there is found, whether or not it was taken.
static func note_searched(apt: String, anchor: String) -> void:
	var s := pending(apt)
	if s.is_empty():
		return
	for k in s["nodes"]:
		if str(s["nodes"][k]) == anchor and not (str(k) in s["found"]):
			s["found"].append(str(k))


## The hours between two runs lock and board doors (`mutate_door_states_for_new_run`): never one somebody sent you to.
static func keep_doors() -> void:
	for apt in spots():
		if not pending(apt).is_empty() and WorldState.get_door_state(apt) in [WorldState.DoorState.SHUT_LOCKED, WorldState.DoorState.BARRICADED_LOCKED, WorldState.DoorState.BARRICADED_FORCEABLE]:
			WorldState.door_states[apt] = WorldState.DoorState.SHUT_FORCEABLE


# --- what is below -------------------------------------------------------------------------------

## True things about the floors below `from` that have not been said and that the player has not seen, the most useful first: [{"floor", "what"}].
static func facts(from: int) -> Array:
	var out: Array = []
	for what in ["fire", "blocked", "growth", "big", "workshop", "trader"]:
		for f in range(from - 1, maxi(0, from - 1 - FLOORS_DOWN), -1):
			if not WorldState.visited_floors.has(str(f)) and not (what in notes().get(str(f), [])) and is_so(f, what):
				out.append({"floor": f, "what": what})
	return out


static func is_so(f: int, what: String) -> bool:
	match what:
		"fire": return WorldState.fire_intensity(f) >= 0 and not WorldState.is_floor_charred(f)
		"blocked": return WorldState.is_stair_blocked(f)
		"growth": return PlantSites.bulb_x(f) >= 0.0
		"big": return WorldState.floor_has_boss(f)
		"workshop": return WorldState.is_maintenance_floor(f)
		"trader": return f in WorldState.MERCHANT_FLOORS
	return false


## "What's below us?": the next true thing, noted on the map. {} = nothing they know that you do not.
static func give_tip(rec: Dictionary) -> Dictionary:
	var known := facts(int(rec.get("floor", WorldState.current_floor)))
	if known.is_empty() or int(rec.get("tips", 0)) <= 0:
		return {}
	var t: Dictionary = known[0]
	var key := str(t["floor"])
	if not notes().has(key):
		notes()[key] = []
	notes()[key].append(t["what"])
	rec["tips"] = int(rec["tips"]) - 1
	WorldState.update_survivor(str(rec.get("key", "")), {"tips": rec["tips"]})
	HUD.show_feedback("Noted on your map.")
	return {"moment": "tip_" + str(t["what"]), "apt": "", "floor": int(t["floor"]), "item": ""}


## What somebody said about a floor and is STILL so (a cleared barricade, a dead fire and a rest's changes drop off the map by themselves).
static func notes_for(f: int) -> Array:
	return Array(notes().get(str(f), [])).filter(func(w): return is_so(f, str(w)))


# --- words ---------------------------------------------------------------------------------------

static func where_words(from: int, to: int) -> String:
	var n := absi(from - to)
	if n == 0:
		return "on this floor"
	var count: String = COUNT_WORDS[n] if n < COUNT_WORDS.size() else str(n)
	return "%s %s %s" % [count, "floor" if n == 1 else "floors", "down" if to < from else "up"]


## Fills a line's {flat} {where} {floor} {item}.
static func fill(line: String, said: Dictionary, from: int) -> String:
	var item := str(ITEM_SAID.get(str(said.get("item", "")), ""))
	if line.begins_with("{item}"):
		line = item.left(1).to_upper() + item.substr(1) + line.trim_prefix("{item}")
	return line.replace("{flat}", str(said.get("apt", ""))).replace("{where}", where_words(from, int(said.get("floor", from)))) \
			.replace("{floor}", str(said.get("floor", ""))).replace("{item}", item)


## The journal's page: [{"text", "done"}], newest last.
static func journal() -> Array:
	var out: Array = []
	for apt in spots():
		var s: Dictionary = spots()[apt]
		var what := "worth a look" if str(s["kind"]) == "spot" else str(ITEM_SAID.get(str(s["items"][0]), "something"))
		out.append({"text": "Flat %s: %s" % [apt, what], "done": is_done(s)})
	return out


static func _rng(rec: Dictionary, what: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.fire_seed()) + "word" + what + str(rec.get("key", "")))
	rng.randi()
	return rng


static func _weighted(w: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0
	for k in w:
		total += int(w[k])
	var roll := rng.randi() % total
	for k in w:
		roll -= int(w[k])
		if roll < 0:
			return str(k)
	return str(w.keys()[0])
