extends Node

# MEASURE - what a flat holds by the door it had (WorldState.DOOR_LOOT; docs/STORE_DESIGN.md is the economy, docs/SCRAP_UPGRADES.md the scrap). Builds real flats.
#   godot --headless res://tools/door_loot_census.tscn [-- --n=80 --only=open]
# The "breached" row is the PLAIN odds: what every flat paid, whatever its door, before 2026-12-22 (the bodies' and the leader's own loot are not counted).


func _ready() -> void:
	var n := 80
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--only="):
			only = a.substr(7)
	print("%-11s %6s %7s %8s %5s %5s %7s   flats with a weapon / building item" % ["door", "found", "weapon", "building", "fuse", "junk", "medical"])
	for tier in ["breached", "open", "shut", "locked", "barricaded"]:
		if only != "" and only != tier:
			continue
		var t := {"found": 0, "weapon": 0, "build": 0, "fuse": 0, "junk": 0, "med": 0, "fw": 0, "fb": 0}
		for k in n:
			var floor_num: int = 3 + (k * 7) % 25
			var apt := "%d0%d" % [floor_num, 1 + k % 5]
			WorldState.new_game()
			WorldState.is_first_run = false
			WorldState.master_seed = 40000 + k
			WorldState.current_run = 1 + k % 3
			WorldState.get_door_state(apt)
			WorldState.door_was.erase(apt)
			WorldState.door_states[apt] = {"breached": WorldState.DoorState.BREACHED, "shut": WorldState.DoorState.SHUT_FORCEABLE, "locked": WorldState.DoorState.SHUT_LOCKED,
				"barricaded": WorldState.DoorState.BARRICADED_FORCEABLE}.get(tier, WorldState.DoorState.OPEN)
			if tier != "breached":
				WorldState.set_door_state(apt, WorldState.DoorState.OPEN)
			WorldState.current_apartment_id = apt
			WorldState.current_floor = floor_num
			WorldState.spawn_source = ""
			var room = load("res://scenes/room.tscn").instantiate()
			add_child(room)
			await get_tree().process_frame
			await get_tree().process_frame
			var w := 0
			var b := 0
			for key in WorldState.anchor_items:
				if not str(key).begins_with(apt + ":") or str(key).contains(":dead_") or str(WorldState.anchor_items[key]) == "":
					continue
				var id := str(WorldState.anchor_items[key])
				var d: Dictionary = ItemData.get_item(id)
				t["found"] += 1
				w += 1 if d.get("is_weapon", false) else 0
				b += 1 if WorldState.is_building_item(id) else 0
				t["fuse"] += 1 if id == "020" else 0
				t["junk"] += 1 if d.get("is_junk", false) else 0
				t["med"] += 1 if id in ["006", "007", "010", "011"] else 0
			t["weapon"] += w
			t["build"] += b
			t["fw"] += 1 if w > 0 else 0
			t["fb"] += 1 if b > 0 else 0
			room.queue_free()
			await get_tree().process_frame
		var f := float(n)
		print("%-11s %6.2f %7.2f %8.2f %5.2f %5.2f %7.2f   %3.0f%% / %3.0f%%" % [tier, t["found"] / f, t["weapon"] / f, t["build"] / f, t["fuse"] / f, t["junk"] / f, t["med"] / f, 100.0 * t["fw"] / f, 100.0 * t["fb"] / f])
	get_tree().quit()
