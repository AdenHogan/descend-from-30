class_name ResidentWord
extends RefCounted

# TALKING TO WHOEVER LIVES BEHIND A LOCKED DOOR (owner round 58: "Helping an NPC should always be rewarding"; built round 64, docs/RESIDENTS.md "Talking to them").
# Everybody in there is short of ONE thing (`need_of`: seeded per flat and run, never something they already have). Ask and they tell you - it is written in the journal -
# bring it and they are a FRIEND: no more shouting, running or squaring up, you may go through their things, they owe you the same favour a survivor does
# (SurvivorWord: a flat worth the trip, or a thing you name), and in the next character's run they are still there, with the flat quiet round them.
# A trader's whole stock can be asked after from the same menu: pick what you want of theirs, then what of yours goes for it.

const NEEDS := {"006": 5, "010": 4, "005": 4, "021": 2, "011": 2, "015": 1}
const FAIR := 4                        # what you give may be worth this much less to them than what you get (resident_npc.WANT_SCORE)


static func need_of(rec: Dictionary, apt: String) -> String:
	if rec.has("need"):
		return str(rec["need"])
	var have: Array = Array(rec.get("goods", [])).map(func(g): return str(g.get("id", "")))
	have.append(str(rec.get("weapon", "")))
	var able := {}
	for id in NEEDS:
		if not (id in have):
			able[id] = NEEDS[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + "residentneed" + apt + str(WorldState.current_run))
	rng.randi()
	rec["need"] = SurvivorWord._weighted(able, rng)
	return str(rec["need"])


static func is_friend(rec: Dictionary) -> bool:
	return bool(rec.get("friend", false))


static func carried(id: String) -> ItemInstance:
	for inst in WorldState.inventory:
		if inst != null and inst.item_id == id and not inst.is_depleted:
			return inst
	return null


## The answers on offer, in SurvivorWord.menu's shape. `page` "" = the first question.
static func menu(rec: Dictionary, apt: String, page: String = "") -> Array:
	if page == "ask":
		return SurvivorWord.menu(rec, "ask")
	var out: Array = []
	if is_friend(rec):
		out = SurvivorWord.menu(rec).filter(func(c): return c["id"] != "bye")
	elif bool(rec.get("asked", false)):
		var need := need_of(rec, apt)
		out.append({"id": "give", "label": "Give %s" % ItemData.get_item(need).get("name", "it"), "enabled": carried(need) != null, "hint": "none on you"})
	else:
		out.append({"id": "need", "label": "What do you need?", "enabled": true, "hint": ""})
	if str(rec.get("temper", "")) == "trader" and not Array(rec.get("goods", [])).is_empty():
		out.append({"id": "trade", "label": "What have you got?", "enabled": true, "hint": ""})
	if not out.is_empty():
		out.append({"id": "bye", "label": "Take care" if is_friend(rec) else "I'm going", "enabled": true, "hint": ""})
	return out


## They have what they were short of: a friend from here on, and in the runs after this one. False = they already were.
static func befriend(rec: Dictionary, apt: String) -> bool:
	if is_friend(rec):
		return false
	rec["friend"] = true
	rec["violent"] = false
	rec["key"] = "resident:%s:%d" % [apt, WorldState.current_run]        # (what the favour's dice are thrown on)
	rec["floor"] = WorldState._apartment_floor(apt)
	SurvivorWord.owe(rec)
	credit(rec)
	WorldState.add_run_trace("Helped someone behind a locked door.")
	WorldState.note_haven(apt, {"kind": "resident", "floor": rec["floor"], "apt": apt})
	return true


## One resident counts once as somebody aided, whether by a swap or by a kindness.
static func credit(rec: Dictionary) -> void:
	if not bool(rec.get("credited", false)):
		rec["credited"] = true
		WorldState.note_npc_aided()


## The friend of an earlier run, as this run finds them ({} = nobody): the same person, their stock and whatever they still owe.
static func still_there(apt: String) -> Dictionary:
	if str(WorldState.haven_info(apt).get("kind", "")) != "resident" or not WorldState.haven_flat(apt):
		return {}
	var was: Dictionary = {}
	for run in range(WorldState.current_run - 1, 0, -1):
		var r = WorldState.residents.get("%s:%d" % [apt, run], {})
		if r is Dictionary and not r.is_empty() and not r.get("none", false):
			was = r
			break
	if was.is_empty() or bool(was.get("dead", false)) or not is_friend(was):
		return {}
	var rec: Dictionary = was.duplicate(true)
	rec["hp"] = int(WorldState.RESIDENT_HP.get(str(rec.get("temper", "")), 3))
	rec["x"] = -1.0
	rec["searches"] = 0
	rec["tips"] = maxi(int(rec.get("tips", 0)), SurvivorWord.TIPS_CALM)
	return rec


## What they would take for this of theirs, best first: [ItemInstance].
static func fair_for(good_id: String, wants: Dictionary, my_ids: Array) -> Array:
	var out: Array = []
	for inst in WorldState.inventory:
		if inst != null and not (inst.item_id in my_ids) and worth(inst, wants) > 0 and worth(inst, wants) >= int(wants.get(good_id, 5)) - FAIR:
			out.append(inst)
	out.sort_custom(func(a, b): return worth(a, wants) > worth(b, wants))
	return out


static func worth(inst: ItemInstance, wants: Dictionary) -> int:
	var data: Dictionary = ItemData.get_item(inst.item_id)
	if inst.is_depleted or data.get("is_key", false) or data.get("is_money", false):
		return 0
	return int(wants.get(inst.item_id, 5 if data.get("is_weapon", false) else 0))


## The journal's page: what people here have said they are short of, this run.
static func journal() -> Array:
	var out: Array = []
	var suffix := ":%d" % WorldState.current_run
	for k in WorldState.residents:
		var r = WorldState.residents[k]
		if str(k).ends_with(suffix) and r is Dictionary and bool(r.get("asked", false)) and not bool(r.get("dead", false)):
			out.append({"text": "Flat %s: someone needs %s" % [str(k).split(":")[0], SurvivorWord.ITEM_SAID.get(str(r.get("need", "")), "something")], "done": is_friend(r)})
	return out
