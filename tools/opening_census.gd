extends Node

# MEASURE - what a fresh character meets on the opening floors: the things in the flats and in the corridor, and the weapons behind the doors as they really stand.
#   godot --headless res://tools/opening_census.tscn [-- --n=20 --run=2 --floors=30,29,28,27,26]
# Builds the real flats of real buildings (a second a building or so). "things" are what stands, or lies waiting to rise, in one flat; `shut out` = floors with no weapon behind an open door.


func _ready() -> void:
	var n := 20
	var run := 2
	var floors: Array = [30, 29, 28, 27, 26]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--run="):
			run = int(a.substr(6))
		elif a.begins_with("--floors="):
			floors = Array(a.substr(9).split(",")).map(func(s): return int(s))
	print("run %d, %d buildings" % [run, n])
	print("%-6s %9s %9s %7s %7s %6s %11s %14s %10s" % ["floor", "corridor", "in flats", "a flat", "worst", "3+", "weapons", "in open flats", "shut out"])
	for f in floors:
		var corr := 0
		var things := 0
		var flats := 0
		var worst := 0
		var crowded := 0
		var weapons := 0
		var open_weapons := 0
		var none := 0
		for k in n:
			WorldState.new_game()
			WorldState.is_first_run = false
			WorldState.master_seed = 61000 + k
			for r in run - 1:
				WorldState.seed_floor_door_states(f)
				WorldState.advance_run()
			WorldState.current_floor = f
			WorldState.seed_floor_door_states(f)
			corr += WorldState.get_floor_zombie_count(f) if f < 30 else 0
			var here := 0
			for c in range(1, 6):
				var apt := "%d0%d" % [f, c]
				if f == 30 and c == 1:
					continue
				var st: int = WorldState.get_door_state(apt)
				WorldState.current_apartment_id = apt
				WorldState.spawn_source = ""
				var room = load("res://scenes/room.tscn").instantiate()
				add_child(room)
				await get_tree().process_frame
				await get_tree().process_frame
				var z := get_tree().get_nodes_in_group("zombie").size()
				things += z
				flats += 1
				worst = maxi(worst, z)
				crowded += 1 if z >= 3 else 0
				for key in WorldState.anchor_items:
					if str(key).begins_with(apt + ":") and ItemData.get_item(str(WorldState.anchor_items[key])).get("is_weapon", false):
						weapons += 1
						if st == WorldState.DoorState.OPEN:
							here += 1
				room.queue_free()
				await get_tree().process_frame
			open_weapons += here
			none += 1 if here == 0 else 0
		var m := float(n)
		print("%-6d %9.2f %9.2f %7.2f %7d %5.0f%% %11.2f %14.2f %9.0f%%" % [f, corr / m, things / m, float(things) / maxi(flats, 1), worst, 100.0 * crowded / maxi(flats, 1), weapons / m, open_weapons / m, 100.0 * none / m])
	get_tree().quit()
