extends Node
# Maintenance room (maintenance.tscn) — a small SAFE room: no enemies, exactly two
# scavenge anchors (toolbox/fuse-weighted), reusing room.gd's scavenge/loot layer via
# its maintenance branch. Run: godot --headless res://tests/maintenance_test.tscn
var fails := 0
func chk(c: bool, m: String) -> void:
	print(("  PASS  " if c else "  FAIL  ") + m)
	if not c: fails += 1

func _ready() -> void:
	print("=== maintenance room ===")
	WorldState.new_game()
	WorldState.tutorial_completed = true
	WorldState.is_first_run = false
	WorldState.current_floor = 21
	WorldState.is_scavenge_mode = true
	var m = load("res://scenes/maintenance.tscn").instantiate()
	add_child(m)
	for i in range(10): await get_tree().process_frame
	chk(m.get_node_or_null("Player") != null, "maintenance room has a player")
	chk(m._is_maintenance(), "room.gd takes the maintenance branch")
	chk(m.interactables.size() == 2, "exactly two scavenge anchors (%d)" % m.interactables.size())
	var non_maint := false
	for a in m.interactables:
		if not str(a.apartment_id).begins_with("MAINT"):
			non_maint = true
	chk(not non_maint, "anchors are keyed to the maintenance room, not an apartment")
	# SAFE: no enemies ever.
	var zc := get_tree().get_nodes_in_group("zombie").size()
	chk(zc == 0, "no enemies spawn in the maintenance room (%d)" % zc)
	# Loot is toolbox/fuse/notes/empty only (never a random apartment item).
	var ok_items := true
	for a in m.interactables:
		var it: String = WorldState.get_anchor_item(a.apartment_id, a.name)
		if it != "" and not (it in ["019", "020", "033", "037"]):   # 037 = scrap bag (spare parts)
			ok_items = false
	chk(ok_items, "anchor loot is maintenance-appropriate (toolbox/fuse/notes/scrap/empty)")
	# The painted room (tools/art/maintenance.py) right above the tilemap, the stations where they
	# always were, and the fuse box's LIVE layer (its fuses, pilot lamps and electricity: scripts/fuse_box_fx.gd,
	# covered by fuse_box_test) on top of the art (the placeholder bench / fuse-box polygons and the flat slot
	# rects are gone).
	var art = m.get_node_or_null("MaintenanceArt")
	var tm = m.get_node_or_null("TileMapLayer")
	chk(art is Sprite2D and art.texture != null and tm != null and art.get_index() == tm.get_index() + 1,
		"the maintenance room art sits right above the tilemap")
	chk(m.get_node_or_null("Workbench") == null and m.get_node_or_null("FuseBox") == null, "no placeholder bench / fuse box polygons")
	chk(m._fuse_fx != null and m._fuse_fx.slot_count() == 3 and m._fuse_fx.get_index() > art.get_index(), "the fuse box's three live slots, drawn over the art")
	chk(m._fuse_slots.is_empty(), "...and no flat placeholder slot rects beside them")
	# The window (round 68d): its glass is a hole the city shows through, and what is hung behind it fills the hole and nothing else.
	var win = art.get_node_or_null("StairWindow") if art != null else null
	chk(win != null and win.view != null and win.view.texture != null and win.show_behind_parent, "the city stands behind the maintenance room's window")
	if win != null and win.view != null:
		var img: Image = art.texture.get_image()
		var hole := Rect2i()
		for y in range(img.get_height()):
			for x in range(img.get_width()):
				if img.get_pixel(x, y).a < 0.99:
					hole = Rect2i(x, y, 1, 1) if hole.size == Vector2i.ZERO else hole.merge(Rect2i(x, y, 1, 1))
		var hung := Rect2(win.position - win.glass_size * 0.5, win.glass_size)
		chk(hole.size.x > 40 and hung.encloses(Rect2(hole)), "the glass hung behind covers every see-through pixel (hole %s, hung %s)" % [hole, hung])
		chk(win.glass_size.x <= 72.0 and win.glass_size.y <= win.view.texture.get_height(), "the view and its rain are big enough for the glass %s" % win.glass_size)
	chk(m._workbench_pos == Vector2(190, 344) and m._fuse_box_pos == Vector2(312, 282), "the stations keep their positions")
	chk(m.ROOM_FEET_Y - m._workbench_pos.y >= 7.0 and m.ROOM_FEET_Y < m.MAINTENANCE_ART_POS.y + 160.0, "people walk in front of what stands in it, and on its floor")
	m.free()
	await get_tree().process_frame
	# The window lights the room in every run as a flat's does, under the actors, and only the night run has a storm to flash it.
	var was_run: int = WorldState.current_run
	var casts: Array = []
	for run in [1, 2, 3]:
		WorldState.current_run = run
		var r = load("res://scenes/maintenance.tscn").instantiate()
		add_child(r)
		for i in range(4): await get_tree().process_frame
		var a2 = r.get_node_or_null("MaintenanceArt")
		var lt = r.get_node_or_null("WindowLight")
		var w2 = a2.get_node_or_null("StairWindow") if a2 != null else null
		chk(lt is PointLight2D and lt.energy > 0.0 and w2 != null and lt.global_position.distance_to(w2.global_position) < 1.0, "run %d: light comes in at the glass" % run)
		var beam = r.get_node_or_null("WindowBeam")
		chk(beam != null and beam.get_index() > a2.get_index() and beam.get_index() < r.get_node("Player").get_index() or (beam != null and r.get_node("Player").z_index > beam.z_index), "run %d: a shaft on the wall, under whoever stands in it" % run)
		casts.append(lt.color if lt != null else Color.BLACK)
		var storms := 0
		for n in r.get_children():
			storms += 1 if n.is_in_group("apt_storm") else 0
		chk(storms == (1 if run == 3 else 0), "run %d: %d storm(s)" % [run, storms])
		r.free()
		await get_tree().process_frame
	chk(casts[0] != casts[1] and casts[1] != casts[2], "the light is a different colour by run %s" % [casts])
	WorldState.current_run = was_run
	print("=== %s (%d failures) ===" % ["ALL PASSED" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)
