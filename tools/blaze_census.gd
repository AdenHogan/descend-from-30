extends Node

# MEASURE — how often a BLAZE shuts the way down, and what a player standing at its arrival stairs can do about it (docs/FIRE_SUPPRESSION.md "Measured").
#   godot --headless res://tools/blaze_census.tscn
# Part 1: seeds only (2000 buildings). Part 2: 60 real blaze floors built, and the doors reachable from the stairs with 0 / 1 / 2 / 3 canisters (5 perfect jets each).


func _ready() -> void:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.cast_seed = -1
	for run in [1, 2, 3]:
		var tot := [0, 0]
		var none := 0
		for s in 2000:
			WorldState.master_seed = 50000 + s
			WorldState.current_run = run
			var b := 0
			for f in range(2, 30):
				var st := WorldState.fire_intensity(f)
				if st == WorldState.FIRE_LIGHT:
					tot[0] += 1
				elif st == WorldState.FIRE_BLAZE:
					b += 1
			tot[1] += b
			none += 1 if b == 0 else 0
		print("run %d: %.2f light floors, %.2f blazes a building; no blaze at all in %.0f%% of buildings" % [run, tot[0] / 2000.0, tot[1] / 2000.0, none / 20.0])
	var doors := [0, 0, 0, 0]
	var any := [0, 0, 0, 0]
	var past := [0, 0, 0, 0]
	var built := 0
	for s in 60:
		var f: int = 3 + s % 24
		WorldState.new_game()
		WorldState.is_first_run = false
		WorldState.master_seed = 90000 + s
		WorldState.current_floor = f
		WorldState.current_run = 2
		WorldState.dev_hazard_mode = WorldState.DEV_HAZARD_FIRE2
		WorldState.dev_fire_origin = f
		var fl = load("res://scenes/building_floors.tscn").instantiate()
		fl.setup_floor = f
		fl.passive = true
		add_child(fl)
		await get_tree().process_frame
		var ff = fl._fire_field
		ff.set_process(false)
		built += 1
		var left: bool = WorldState.stair_down_side(f) == "left"
		var jet := 0
		for can in 4:
			if can > 0:
				for k in 5:
					if ff.walls().is_empty():
						break
					jet += 1
					var e: float = ff.walls()[-1].y if left else ff.walls()[0].x
					if left:
						ff.spray_span(e - 175.0, e + 85.0, jet)
					else:
						ff.spray_span(e - 85.0, e + 175.0, jet)
			var n := 0
			for a in WorldState.APARTMENT_X:
				var ax: float = float(WorldState.APARTMENT_X[a])
				var ok := true
				for w in ff.walls():
					ok = ok and not (w.y > ax if left else w.x < ax)
				n += 1 if ok else 0
			doors[can] += n
			any[can] += 1 if n > 0 else 0
			past[can] += 1 if ff.walls().is_empty() else 0
		fl.queue_free()
		await get_tree().process_frame
	for can in 4:
		print("%d canisters: %.1f of 5 doors in reach, at least one on %.0f%% of blazes, right through on %.0f%%" % [can, doors[can] / float(built), 100.0 * any[can] / built, 100.0 * past[can] / built])
	get_tree().quit()
