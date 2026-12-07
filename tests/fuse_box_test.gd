extends Node
# THE FUSE BOX (docs/MAINTENANCE_ELEVATOR.md "The fuse box's look", round 53c). Owner 2026-12-07: "I'm not fond of how fuses look in the fuse box.
# I'd like them to look more designed and maybe add some crackles of electricity to show they are powering things up."
# The cabinet is baked into the maintenance art (tools/art/fuse_box.py, with the JSON the runtime reads); scripts/fuse_box_fx.gd is the live layer: fuses,
# pilot lamps, arcs, sparks, lights, sounds. Covers: the JSON agrees with the baked art; each state shows what it should (empty / standing by / live); nothing
# crackles while it only stands by; a fuse pushed home bursts; the power-on goes seat -> surge -> live idle in order; the bolts stay inside the recess; REDUCE
# FLASHING really calms it; the same seed gives the same crackle; the room drives it from the real fuse box ([interact]) and builds live with no burst when
# the lift is already powered.
# Run: godot --headless res://tests/fuse_box_test.tscn
const FuseFx := preload("res://scripts/fuse_box_fx.gd")
var fails := 0


func chk(c: bool, m: String) -> void:
	print(("  PASS  " if c else "  FAIL  ") + m)
	if not c:
		fails += 1


func _fx(seed_value: int) -> Node2D:
	var fx = FuseFx.new()
	add_child(fx)
	if not fx.setup(seed_value):
		return null
	fx.set_process(false)                         # the test steps the clock itself
	return fx


func _step(fx, secs: float, dt: float = 0.05, probe: Callable = Callable()) -> void:
	var t := 0.0
	while t < secs - 0.000001:
		fx.advance(dt)
		t += dt
		if probe.is_valid():
			probe.call()


func _ready() -> void:
	print("=== fuse box ===")
	var calm_before: bool = SettingsManager.reduce_flashing
	SettingsManager.reduce_flashing = false
	_data_checks()
	await _state_checks()
	await _calm_checks()
	await _room_checks()
	SettingsManager.reduce_flashing = calm_before
	print("=== %s (%d failures) ===" % ["ALL PASSED" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)


# --- the generator's JSON against the baked art ----------------------------------------------------------------------------------
func _data_checks() -> void:
	print("[the numbers the generator wrote, against the art it painted]")
	var g: Dictionary = FuseFx.geometry()
	chk(not g.is_empty() and g.has("slots") and (g["slots"] as Array).size() == 3, "the generator's JSON is there, with three slots")
	for n in ["fuse_cold", "fuse_ember_0", "fuse_ember_1", "fuse_hot_0", "fuse_hot_1", "fuse_hot_2", "fuse_flash", "bloom_ember", "bloom_hot", "lamp_off", "lamp_amber", "lamp_green"]:
		chk((g.get("frames", {}) as Dictionary).has(n), "the sheet has the frame '%s'" % n)
	var sheet := Image.load_from_file(ProjectSettings.globalize_path("res://assets/rooms/fuse_box_fx.png"))
	var frames_ok := sheet != null and not sheet.is_empty()
	if frames_ok:
		for k in (g["frames"] as Dictionary).keys():
			var r: Array = g["frames"][k]
			if float(r[0]) + float(r[2]) > float(sheet.get_width()) or float(r[1]) + float(r[3]) > float(sheet.get_height()):
				frames_ok = false
	chk(frames_ok, "every frame lies inside the sheet")
	var art := Image.load_from_file(ProjectSettings.globalize_path("res://assets/rooms/maintenance.png"))
	var op: Array = g["opening"]
	var box: Array = g["box"]
	var fsz: Array = g["fuse_size"]
	var pad: int = int(g["pad"])
	var lpad: int = int(g["lamp_pad"])
	var inside := true
	var centred := true
	var art_agrees := true
	var probs: Array = []
	for s in g["slots"]:
		var cx: int = int(s["cx"])
		var top: int = int(s["fuse"][1]) + pad
		var left: int = int(s["fuse"][0]) + pad
		if left < int(op[0]) or left + int(fsz[0]) - 1 > int(op[2]) or top < int(op[1]) or top + int(fsz[1]) - 1 > int(op[3]):
			inside = false
		if left + (int(fsz[0]) - 1) / 2 != cx:
			centred = false                                   # the cartridge's middle column is the holder's middle column
		if top - 2 > int(s["clip_top"][1]) or top < int(s["clip_top"][1]):
			centred = false                                   # and its top cap meets the clip above it
		var lamp: Array = s["lamp"]
		if int(lamp[0]) + lpad < int(op[0]) or int(lamp[0]) + int(g["lamp_size"][0]) > int(op[2]) or int(lamp[1]) + lpad < int(op[1]):
			inside = false
		for key in ["clip_top", "clip_bot", "bus_top"]:
			if int(s[key][0]) < int(box[0]) or int(s[key][0]) > int(box[2]) or int(s[key][1]) < int(box[1]) or int(s[key][1]) > int(box[3]):
				inside = false
		# the art: the empty well is dark, the clip over it is bright metal, the busbar is copper, the unlit lens is dark
		var well: Color = art.get_pixel(cx, top + int(fsz[1]) / 2)
		var clip: Color = art.get_pixel(cx - 2, int(s["clip_top"][1]))
		var bus: Color = art.get_pixel(cx, int(s["bus_top"][1]))
		var lens: Color = art.get_pixel(int(lamp[0]) + lpad + 2, int(lamp[1]) + lpad + 2)
		if well.get_luminance() > 0.12:
			art_agrees = false
			probs.append("well %d" % cx)
		if clip.get_luminance() < 0.3:
			art_agrees = false
			probs.append("clip %d" % cx)
		if not (bus.r > bus.b + 0.15):
			art_agrees = false
			probs.append("bus %d" % cx)
		if lens.get_luminance() > 0.25:
			art_agrees = false
			probs.append("lens %d" % cx)
	chk(inside, "every fuse, lamp and clip the JSON names lies inside the cabinet's recess")
	chk(centred, "each cartridge is centred on its holder and its top cap meets the clip above it")
	chk(art_agrees, "the baked art agrees with the JSON: an empty well, a metal clip, a copper bar, an unlit lens at each slot %s" % str(probs))
	# the unlit lamp frame, laid where the JSON says, must BE the lens the art painted: a lamp a single pixel off fails here
	var lamp_off: Array = (g["frames"] as Dictionary).get("lamp_off", [0, 0, 0, 0])
	var lamp_pixels := 0
	var lamp_bad := 0
	if frames_ok:
		for s in g["slots"]:
			var lp: Array = s["lamp"]
			for yy in range(int(lamp_off[3])):
				for xx in range(int(lamp_off[2])):
					var f: Color = sheet.get_pixel(int(lamp_off[0]) + xx, int(lamp_off[1]) + yy)
					if f.a < 0.99:
						continue
					lamp_pixels += 1
					var a: Color = art.get_pixel(int(lp[0]) + xx, int(lp[1]) + yy)
					if absf(a.r - f.r) + absf(a.g - f.g) + absf(a.b - f.b) > 0.02:
						lamp_bad += 1
	chk(lamp_pixels >= 3 * 6 and lamp_bad == 0, "each unlit lamp frame, laid at the JSON's position, covers exactly the lens the art painted (%d of %d pixels off)" % [lamp_bad, lamp_pixels])


# --- the live layer, state by state --------------------------------------------------------------------------------------------------
func _state_checks() -> void:
	print("[empty / standing by / live]")
	var fx = _fx(11)
	chk(fx != null and fx.slot_count() == 3, "the live layer builds with three slots")
	if fx == null:
		return
	var op: Array = FuseFx.geometry()["opening"]
	fx.set_state(0, false, false)
	_step(fx, 5.0)
	chk(not fx.is_slot_seated(0) and not fx.is_slot_seated(1) and not fx.is_slot_seated(2), "no fuses: nothing is showing")
	chk(fx.lamp_kind(0) == "off" and fx.lamp_kind(1) == "off" and fx.lamp_kind(2) == "off", "…and the three lamps are dark")
	chk(fx.fuse_frame_name(0) == "" and fx.active_arcs() == 0 and fx.light_energy() == 0.0 and fx.arc_light_energy() == 0.0, "…no arc, no light")
	# one fuse in, the lift not powered: an ember, an amber lamp — and it NEVER crackles
	fx.set_state(1, false, false)
	var acc := {"arcs": 0, "oob": 0, "sparks": 0}
	_step(fx, 30.0, 0.05, func() -> void:
		acc["arcs"] = maxi(int(acc["arcs"]), fx.active_arcs())
		acc["sparks"] = maxi(int(acc["sparks"]), fx.spark_count()))
	chk(fx.is_slot_seated(0) and not fx.is_slot_seated(1) and not fx.is_slot_seated(2), "one fuse in: slot 1 shows it, the others stay empty")
	chk(fx.fuse_frame_name(0).begins_with("fuse_ember"), "…as an ember (%s)" % fx.fuse_frame_name(0))
	chk(fx.lamp_kind(0) == "amber" and fx.lamp_kind(1) == "off", "…its lamp amber, the others dark")
	chk(int(fx.stats["arcs"]) == 0 and int(acc["arcs"]) == 0 and int(acc["sparks"]) == 0, "…and it never crackles while it only stands by (30 s: %d arcs, %d sparks)" % [int(fx.stats["arcs"]), int(fx.stats["sparks"])])
	chk(fx.light_energy() > 0.05 and fx.light_energy() < 0.35, "…its warm light is a faint one (%.2f)" % fx.light_energy())
	# live: white-hot, green, crackling, inside the recess
	fx.set_state(3, true, false)
	acc = {"arcs": 0, "oob": 0, "oob_sparks": 0, "sparks": 0, "flash": 0, "frames_ok": 0, "frames": 0}
	_step(fx, 40.0, 0.05, func() -> void:
		acc["arcs"] = maxi(int(acc["arcs"]), fx.active_arcs())
		for p in fx.arc_pixels():
			if p.x < float(op[0]) + 1.0 or p.x > float(op[2]) - 1.0 or p.y < float(op[1]) + 2.0 or p.y > float(op[3]) - 1.0:
				acc["oob"] = int(acc["oob"]) + 1
		for sp in fx.spark_positions():
			if sp.x < float(op[0]) + 1.0 or sp.x > float(op[2]) - 1.0 or sp.y < float(op[1]) + 2.0 or sp.y > float(op[3]) - 1.0:
				acc["oob_sparks"] = int(acc["oob_sparks"]) + 1
		for i in range(3):
			acc["frames"] = int(acc["frames"]) + 1
			if fx.fuse_frame_name(i).begins_with("fuse_hot_"):
				acc["frames_ok"] = int(acc["frames_ok"]) + 1
			if fx.fuse_frame_name(i) == "fuse_flash":
				acc["flash"] = int(acc["flash"]) + 1)
	chk(fx.is_live() and fx.lamp_kind(0) == "green" and fx.lamp_kind(1) == "green" and fx.lamp_kind(2) == "green", "live: three green lamps")
	chk(int(acc["frames_ok"]) == int(acc["frames"]) and int(acc["flash"]) == 0, "…all three fuses white-hot, none of them stuck on a flash (%d of %d frames)" % [int(acc["frames_ok"]), int(acc["frames"])])
	chk(int(fx.stats["arcs"]) >= 20, "…it crackles: %d arcs in 40 s" % int(fx.stats["arcs"]))
	chk(int(fx.stats["sparks"]) > 5, "…and spits sparks (%d)" % int(fx.stats["sparks"]))
	chk(int(acc["arcs"]) >= 1 and int(acc["arcs"]) <= FuseFx.MAX_ARCS, "…never more than %d bolts at once (most seen: %d)" % [FuseFx.MAX_ARCS, int(acc["arcs"])])
	chk(int(acc["oob"]) == 0, "…every bolt pixel stays inside the recess (%d outside)" % int(acc["oob"]))
	chk(int(acc["oob_sparks"]) == 0, "…and every spark (%d outside)" % int(acc["oob_sparks"]))
	chk(fx.light_energy() > 0.35, "…the warm light is up (%.2f)" % fx.light_energy())
	# a fuse pushed home bursts, then settles
	fx.set_state(0, false, false)
	fx.set_state(1, false, true)
	chk(fx.pending_events() == 1 and not fx.is_slot_seated(0), "a fuse being fitted is not showing until its moment")
	fx.advance(0.02)
	chk(fx.is_slot_seated(0) and int(fx.stats["seats"]) == 1, "…then it is in")
	chk(fx.fuse_frame_name(0) == "fuse_flash", "…flashing white as it goes home")
	chk(fx.active_arcs() >= 1 and fx.spark_count() > 0, "…an arc along it and sparks from its clips (%d arcs, %d sparks)" % [fx.active_arcs(), fx.spark_count()])
	chk(fx.arc_light_energy() > 0.5, "…the cool light flares (%.2f)" % fx.arc_light_energy())
	chk(int(fx.stats["sounds"]) >= 1, "…and it zaps (a sound played)")
	_step(fx, 0.8)
	chk(fx.fuse_frame_name(0).begins_with("fuse_ember") and fx.active_arcs() == 0 and not fx.is_live(), "…then it settles to an ember and goes quiet")
	# the whole power-on from empty: three seat one after another, then the surge, then the live idle
	fx.set_state(0, false, false)
	var before: int = int(fx.stats["arcs"])
	var bell := [0]                                   # how many times the lift's bell (`powered_up`) has rung
	fx.powered_up.connect(func() -> void: bell[0] += 1)
	fx.set_state(3, true, true)
	chk(fx.pending_events() == 4, "three fuses at once: three seats and the surge are queued (%d)" % fx.pending_events())
	_step(fx, 0.05)
	chk(fx.is_slot_seated(0) and not fx.is_slot_seated(1), "the first goes in at once, the second not yet")
	_step(fx, 0.3)
	chk(fx.is_slot_seated(1) and not fx.is_slot_seated(2) and not fx.is_surging(), "…then the second, the third still to come, no surge yet")
	_step(fx, 0.15)
	chk(fx.is_slot_seated(2) and not fx.is_surging(), "…the third, and only then the surge")
	var sur := {"arcs": 0, "cool": 0.0, "ripple": false}
	_step(fx, 0.1)
	chk(fx.is_surging() and fx.is_live(), "the power comes on: the surge begins")
	chk(fx.lamp_kind(0) == "amber" and fx.lamp_kind(2) == "amber", "…the lamps still amber at its first instant")
	_step(fx, 0.3, 0.05, func() -> void:
		sur["arcs"] = maxi(int(sur["arcs"]), fx.active_arcs())
		sur["cool"] = maxf(float(sur["cool"]), fx.arc_light_energy()))
	chk(fx.lamp_kind(0) == "green" and fx.lamp_kind(2) == "amber", "…they go green left to right: the first is green, the last not yet")
	_step(fx, 0.7, 0.05, func() -> void:
		sur["arcs"] = maxi(int(sur["arcs"]), fx.active_arcs())
		sur["cool"] = maxf(float(sur["cool"]), fx.arc_light_energy()))
	chk(fx.lamp_kind(2) == "green", "…and the last follows")
	chk(bell[0] == 0 and fx.is_surging(), "the lift's bell has not rung while the box is still surging")
	chk(int(sur["arcs"]) >= 3, "the surge runs arcs along several fuses at once (%d at most)" % int(sur["arcs"]))
	chk(float(sur["cool"]) > 0.5, "…and the cool light flares (%.2f)" % float(sur["cool"]))
	chk(int(fx.stats["arcs"]) - before >= 8, "…%d arcs struck since the power came on" % (int(fx.stats["arcs"]) - before))
	_step(fx, 1.5)
	chk(not fx.is_surging() and fx.is_live() and int(fx.stats["surges"]) >= 1, "then the surge is over and the box is live")
	chk(bell[0] == 1, "…and the lift's bell rings, once, as the surge ends (%d)" % bell[0])
	var idle_before: int = int(fx.stats["arcs"])
	_step(fx, 15.0)
	chk(int(fx.stats["arcs"]) > idle_before, "…and goes on striking now and then (%d arcs in 15 s)" % (int(fx.stats["arcs"]) - idle_before))
	chk(bell[0] == 1, "…without ringing the bell again")
	# reset: no animation = straight to the picture, nothing left over
	fx.set_state(0, false, false)
	fx.advance(0.05)
	fx.set_state(3, true, false)                      # a state set WITHOUT animating (a room built already powered) never rings the bell
	_step(fx, 3.0)
	chk(bell[0] == 1, "a box set live without animating does not ring the bell")
	fx.set_state(0, false, false)
	fx.advance(0.05)
	chk(fx.active_arcs() == 0 and fx.spark_count() == 0 and not fx.is_live() and fx.light_energy() == 0.0 and fx.arc_light_energy() == 0.0 and fx.pending_events() == 0, "taking it all out empties the box: no arc, no spark, no light, nothing queued")
	# the same seed, the same crackle; another seed, another
	var a = _fx(5)
	var b = _fx(5)
	var c2 = _fx(6)
	for n in [a, b, c2]:
		n.set_state(3, true, false)
		_step(n, 20.0)
	chk(a.stats == b.stats, "the same seed gives the same crackle (%s)" % str(a.stats))
	chk(a.stats != c2.stats, "…and a different seed a different one")
	for n in [fx, a, b, c2]:
		n.queue_free()
	await get_tree().process_frame


# --- REDUCE FLASHING --------------------------------------------------------------------------------------------------------------------
func _run_power_on(seed_value: int) -> Dictionary:
	var fx = _fx(seed_value)
	var acc := {"flash": 0, "cool": 0.0, "conc": 0, "shimmer_lo": 9.0, "shimmer_hi": 0.0}
	fx.set_state(0, false, false)
	fx.set_state(3, true, true)
	_step(fx, 8.0, 0.05, func() -> void:
		for i in range(3):
			if fx.fuse_frame_name(i) == "fuse_flash":
				acc["flash"] = int(acc["flash"]) + 1
		acc["cool"] = maxf(float(acc["cool"]), fx.arc_light_energy())
		acc["conc"] = maxi(int(acc["conc"]), fx.active_arcs()))
	# once the surge is over the warm light is steady in calm mode and shimmering otherwise
	_step(fx, 4.0, 0.05, func() -> void:
		acc["shimmer_lo"] = minf(float(acc["shimmer_lo"]), fx.light_energy())
		acc["shimmer_hi"] = maxf(float(acc["shimmer_hi"]), fx.light_energy()))
	fx.queue_free()
	return acc


func _calm_checks() -> void:
	print("[reduce flashing]")
	SettingsManager.reduce_flashing = false
	var normal: Dictionary = _run_power_on(21)
	SettingsManager.reduce_flashing = true
	var calm: Dictionary = _run_power_on(21)
	SettingsManager.reduce_flashing = false
	chk(int(normal["flash"]) > 0 and float(normal["cool"]) > 0.5 and int(normal["conc"]) > 3, "normally the power-on flashes white, flares the cool light and runs several bolts (%d flash frames, light %.2f, %d bolts)" % [int(normal["flash"]), float(normal["cool"]), int(normal["conc"])])
	chk(int(calm["flash"]) == 0, "reduce flashing: no fuse ever flashes white")
	chk(float(calm["cool"]) <= 0.31, "…the cool light never flares past a third (%.2f)" % float(calm["cool"]))
	chk(int(calm["conc"]) <= 3, "…and no more than three bolts at once (%d)" % int(calm["conc"]))
	chk(float(calm["shimmer_hi"]) - float(calm["shimmer_lo"]) < 0.01 and float(normal["shimmer_hi"]) - float(normal["shimmer_lo"]) > 0.05, "…the warm light holds steady (swing %.3f; %.3f when not calm)" % [float(calm["shimmer_hi"]) - float(calm["shimmer_lo"]), float(normal["shimmer_hi"]) - float(normal["shimmer_lo"])])
	await get_tree().process_frame


# --- the room drives it ----------------------------------------------------------------------------------------------------------------------
func _room_checks() -> void:
	print("[the maintenance room's fuse box]")
	WorldState.new_game()
	WorldState.tutorial_completed = true
	WorldState.is_first_run = false
	WorldState.inventory.clear()
	WorldState.elevator_powered = false
	WorldState.elevator_fuses_loaded = 0
	WorldState.current_floor = 21
	WorldState.is_scavenge_mode = true
	var m = load("res://scenes/maintenance.tscn").instantiate()
	add_child(m)
	for i in range(10):
		await get_tree().process_frame
	var art = m.get_node_or_null("MaintenanceArt")
	var fx = m.get_node_or_null("FuseBoxFx")
	chk(fx != null and m._fuse_fx == fx, "the room carries the live fuse box")
	if fx == null or art == null:
		m.free()
		return
	chk(fx.get_index() > art.get_index(), "…drawn over the art")
	chk(fx.position == m.MAINTENANCE_ART_POS, "…in the art's own pixels")
	chk(m._fuse_slots.is_empty(), "…and the old flat colour bars are gone")
	chk(fx.powered_up.is_connected(m._play_fuse_ding), "…the room rings the lift's bell from the box's own signal")
	chk(fx.slot_count() == 3 and fx.lamp_kind(0) == "off" and not fx.is_live(), "an empty box is dark")
	fx.set_process(false)
	WorldState.add_to_inventory("020")
	m._fit_fuses()
	chk(WorldState.elevator_fuses_loaded == 1, "one fuse is fitted at the box")
	_step(fx, 0.5)
	chk(fx.is_slot_seated(0) and not fx.is_slot_seated(1) and fx.lamp_kind(0) == "amber" and not fx.is_live(), "…and it shows: a fuse in the first slot, an amber lamp, nothing live")
	chk(int(fx.stats["seats"]) == 1 and int(fx.stats["arcs"]) >= 1, "…it bursts as it goes home")
	WorldState.add_to_inventory("020")
	WorldState.add_to_inventory("020")
	m._fit_fuses()
	chk(WorldState.elevator_powered, "the other two go in and the lift is powered")
	_step(fx, 0.2)
	chk(fx.is_slot_seated(1) and not fx.is_surging(), "…they go in one after the other")
	_step(fx, 3.0)
	chk(fx.is_live() and not fx.is_surging() and fx.lamp_kind(0) == "green" and fx.lamp_kind(1) == "green" and fx.lamp_kind(2) == "green", "…then the surge runs its course and the box is live, three green lamps")
	chk(int(fx.stats["surges"]) == 1, "…one surge")
	m.free()
	await get_tree().process_frame
	# coming back to a lift that is already powered: live at once, no burst
	var m2 = load("res://scenes/maintenance.tscn").instantiate()
	add_child(m2)
	for i in range(10):
		await get_tree().process_frame
	var fx2 = m2.get_node_or_null("FuseBoxFx")
	chk(fx2 != null and fx2.is_live() and fx2.lamp_kind(0) == "green" and fx2.lamp_kind(2) == "green", "a room built with the lift already powered comes up live")
	chk(fx2 != null and int(fx2.stats["surges"]) == 0 and int(fx2.stats["seats"]) == 0 and fx2.pending_events() == 0, "…with no burst and no surge to replay")
	m2.free()
	await get_tree().process_frame
