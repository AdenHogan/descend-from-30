extends Node

# The title screen is Play / Settings / Exit — new-vs-continue is the profile
# screen's job. Guards the node contract title_screen.gd wires to, and that the
# old duplicate entry points are really gone.
# Run:  godot --headless res://tests/title_test.tscn

var fails := 0

func chk(c: bool, m: String) -> void:
	print(("  PASS  " if c else "  FAIL  ") + m)
	if not c:
		fails += 1

func _ready() -> void:
	print("=== title screen ===")
	var s = load("res://scenes/title_screen.tscn").instantiate()
	chk(s != null, "title_screen.tscn loads")

	var expected := {"PlayButton": "PLAY", "SettingsButton": "SETTINGS", "ExitButton": "EXIT"}
	for nm in expected:
		var btn = s.get_node_or_null("Menu/Root/Buttons/%s" % nm)
		chk(btn != null, "Menu/Root/Buttons/%s exists" % nm)
		if btn != null:
			chk(btn is Button, "%s is a real Button (not a Label + hitbox)" % nm)
			chk(btn.text == expected[nm],
				"%s reads '%s' (got '%s')" % [nm, expected[nm], btn.text])
			chk(not btn.disabled, "%s starts enabled" % nm)
			# owner round 48i/48n: "make the font for play settings and exit match the logo font" - round 48n: the logo's WORDS are Aldrich (DESCEND FROM), so the menu is too
			var fnt: Font = btn.get_theme_font("font")
			var base: Font = (fnt as FontVariation).base_font if fnt is FontVariation else fnt
			chk(base is FontFile and base.resource_path == "res://assets/fonts/logo/Aldrich-Regular.ttf",
				"%s is set in the logo's words typeface (Aldrich) (got '%s')" % [nm, base.resource_path if base != null else "none"])

	# New Game / Continue moved to the profile screen — nothing may still offer
	# them here, or the player is asked the same question twice.
	var stale := []
	var stack: Array[Node] = [s]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var txt := ""
		if n is Button or n is Label:
			txt = String(n.text).to_lower()
		if txt.contains("new game") or txt.contains("continue"):
			stale.append(n.name)
		for c in n.get_children():
			stack.append(c)
	chk(stale.is_empty(), "no New Game / Continue left on the title %s" % str(stale))

	# The three buttons are the ONLY pressables — the old scene had invisible
	# Button rectangles floating over Labels, which drifted out of alignment.
	var buttons := []
	stack = [s]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button:
			buttons.append(n.name)
		for c in n.get_children():
			stack.append(c)
	chk(buttons.size() == 3, "exactly 3 buttons on the title (%s)" % str(buttons))

	# Every button carries its own text, so there is one source of truth for
	# where an entry sits.
	var blank := []
	for b in buttons:
		var node = s.find_child(b, true, false)
		if node != null and String(node.text).strip_edges() == "":
			blank.append(b)
	chk(blank.is_empty(), "no textless hitbox buttons %s" % str(blank))

	# The title carries the in-house logo (docs/logo/README.md), not a Label: a transparent PNG in the LEFT column (owner round 48g: "logo,
	# play, settings, exit on the left side, cleanly"), wholly on screen, over the menu's shade and clear of the three buttons below it.
	var logo = s.get_node_or_null("Menu/Logo")
	chk(logo is Sprite2D, "the title has a Logo sprite in the menu layer (it hides with the menu)")
	if logo is Sprite2D:
		chk(logo.texture != null and logo.texture.resource_path == "res://assets/logo/logo_full_dark.png",
			"the Logo is assets/logo/logo_full_dark.png (got '%s')" % (logo.texture.resource_path if logo.texture != null else "none"))
		var half: Vector2 = logo.texture.get_size() * logo.scale * 0.5
		var rect := Rect2(logo.position - half, half * 2.0)
		var shown := Rect2(Vector2.ZERO, Vector2(1152, 648))
		chk(shown.encloses(rect), "the Logo sits wholly on screen (rect %s)" % str(rect))
		chk(rect.end.x < 576.0, "the Logo is in the left half (ends at x %.0f)" % rect.end.x)
		var bx = s.get_node("Menu/Root/Buttons")
		var menu_rect := Rect2(Vector2(bx.offset_left, bx.offset_top), Vector2(bx.offset_right - bx.offset_left, bx.offset_bottom - bx.offset_top))
		chk(menu_rect.end.x < 576.0 and menu_rect.position.x < rect.position.x + 60.0, "the menu is the same left column (%s)" % str(menu_rect))
		chk(not rect.intersects(menu_rect), "the Logo %s keeps clear of the menu %s" % [str(rect), str(menu_rect)])
		# the menu's left edge is the logo's: DESCEND's first letter (the leftmost warm-white pixel of the picture) and the buttons' text start on one line
		var img: Image = logo.texture.get_image()
		var ink_x := -1
		for xx in range(img.get_width()):
			for yy in range(0, img.get_height(), 3):
				var px := img.get_pixel(xx, yy)
				if px.a > 0.9 and px.r > 0.8 and px.g > 0.75 and px.b > 0.65:
					ink_x = xx
					break
			if ink_x >= 0:
				break
		var ink_left: float = logo.position.x - logo.texture.get_size().x * logo.scale.x * 0.5 + float(ink_x) * logo.scale.x
		chk(ink_x >= 0 and absf(bx.offset_left - ink_left) <= 3.0,
			"the menu's left edge (%.1f) lines up with DESCEND's first letter (%.1f)" % [bx.offset_left, ink_left])
		chk(logo.get_index() > s.get_node("Menu/Root").get_index(), "the Logo draws OVER the left shade (it would be dimmed under it)")
		chk(logo.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
			"the Logo is drawn linear + mipmapped (a 2400 px image shrunk to ~400 px)")
	for b in ["PlayButton", "SettingsButton", "ExitButton"]:
		chk(int(s.get_node("Menu/Root/Buttons/" + b).alignment) == HORIZONTAL_ALIGNMENT_LEFT, "%s is left-aligned" % b)
	var old_title := []
	stack = [s]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Label and String(n.text).to_lower().contains("descend"):
			old_title.append(n.name)
		for c in n.get_children():
			stack.append(c)
	chk(old_title.is_empty(), "no placeholder title Label left %s" % str(old_title))
	chk(s.get_node_or_null("DescendFrom30PlaceholderTitleScreen") == null, "the painted placeholder is gone")
	chk(s.get_node_or_null("Backdrop") == null, "no exterior backdrop either — the opening already shows the outside")
	chk(s.get_node_or_null("Fallback/Dark") is ColorRect, "a plain dark Fallback sits under the hall (a title must always come up)")
	chk(s.get_node_or_null("Hall") != null and s.get_node_or_null("Profiles") is CanvasLayer, "the title hosts the Hall and the Profiles layer")
	chk(s.get_node_or_null("Menu/Root/LeftShade") is ColorRect, "a shade column keeps the left readable")

	await _test_words(s, logo)

	await _test_hall(s)

	# Settings is the same rebinding menu the pause screen uses.
	var sm = preload("res://scripts/settings_menu.gd").new()
	chk(sm.has_method("open") and sm.has_method("close"),
		"settings_menu exposes open()/close() for the title to drive")
	sm.free()

	s.free()
	print("=== %s (%d failures) ===" % ["ALL PASSED" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)


# THE MENU WORDS (owner round 54b: "I am not fond of the font of the play game settings and exit text on the title screen. They look too clean and modern and don't match with
# the font style of the games logo"): PLAY / SETTINGS / EXIT are the LOGO'S OWN lettering - compact, worn, warm cream, made by tools/art/title_menu.py from the logo's pipeline -
# painted by scripts/title_word.gd, a real Button that hides its own font behind the picture. Everything the picture's layout needs is in assets/title/menu_words.json.
func _test_words(s: Node, logo: Sprite2D) -> void:
	var WordScript: Script = load("res://scripts/title_word.gd")
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/title/menu_words.json"))
	chk(meta is Dictionary and meta.get("words", null) is Dictionary, "assets/title/menu_words.json reads - the sidecar says where the ink sits")
	if not (meta is Dictionary and meta.get("words", null) is Dictionary):
		return
	var scale := float(meta.get("scale", 0))
	chk(scale >= 1.0 and is_equal_approx(scale, roundf(scale)), "the pictures are drawn at a whole number of picture pixels per menu pixel (scale %s)" % str(scale))
	var rows := {}                                           # word -> [cap_top, baseline, h] - a set shares one geometry
	var origins_y := {}
	# the logo's cream, read off its own pixels (the same test as the ink edge above): DESCEND's solid warm letters
	var cream_sum := Vector3.ZERO
	var cream_n := 0
	if logo != null and logo.texture != null:
		var limg: Image = logo.texture.get_image()
		for yy in range(0, limg.get_height(), 5):
			for xx in range(0, limg.get_width(), 5):
				var lp := limg.get_pixel(xx, yy)
				if lp.a > 0.97 and lp.r > 0.85 and lp.g > 0.8 and lp.b > 0.7 and lp.r - lp.b < 0.25:
					cream_sum += Vector3(lp.r, lp.g, lp.b)
					cream_n += 1
	chk(cream_n > 200, "found the logo's cream to compare the words against (%d samples)" % cream_n)
	var cream := cream_sum / maxf(float(cream_n), 1.0)

	var words := {"PlayButton": "PLAY", "SettingsButton": "SETTINGS", "ExitButton": "EXIT"}
	for nm in words:
		var word: String = words[nm]
		var b: Button = s.get_node("Menu/Root/Buttons/" + nm)
		chk(b.get_script() == WordScript, "%s is a TitleWord (the Button that paints the logo-lettered picture)" % nm)
		if b.get_script() != WordScript:
			continue
		chk(b.prepare() and b.has_picture(), "%s found its picture (scripts/title_word.gd reads assets/title/menu_words.json)" % nm)
		var info = meta["words"].get(word, null)
		chk(info is Dictionary, "the sidecar lists %s" % word)
		if not (info is Dictionary) or b.picture() == null:
			continue
		chk(b.picture().resource_path == "res://assets/title/%s" % String(info["png"]),
			"%s paints %s (got '%s')" % [nm, String(info["png"]), b.picture().resource_path])
		chk(b.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "%s shrinks its picture smoothly (linear), not with the pixel-art filter" % nm)
		# the words are still the button's own text (the tests above, a screen reader, the fallback) - only its COLOURS are hidden behind the picture
		chk(b.text == word, "%s still reads '%s' to anything that asks" % [nm, word])
		var clear := true
		for c in WordScript.TEXT_COLOURS:
			if b.get_theme_color(c).a > 0.0:
				clear = false
		chk(clear, "%s draws no font of its own over the picture (every text colour is clear)" % nm)

		# the sidecar tells the truth about the picture the engine decoded
		var img: Image = b.picture().get_image()
		chk(img.get_width() == int(info["w"]) and img.get_height() == int(info["h"]),
			"%s's picture is the size the sidecar says (%dx%d vs %sx%s)" % [nm, img.get_width(), img.get_height(), str(info["w"]), str(info["h"])])
		var first := -1
		var solid_sum := Vector3.ZERO
		var solid_n := 0
		for xx in range(img.get_width()):
			for yy in range(img.get_height()):
				var p := img.get_pixel(xx, yy)
				if first < 0 and p.a8 > 8:
					first = xx
				if p.a8 > 250:
					solid_sum += Vector3(p.r, p.g, p.b)
					solid_n += 1
		chk(first == int(info["ink_x"]), "%s's ink starts at picture column %d, as the sidecar says (%s)" % [nm, first, str(info["ink_x"])])
		chk(solid_n > 200, "%s has real ink in it (%d solid pixels)" % [nm, solid_n])
		# the cream is the logo's: the same warm white, not the old cool grey
		var mine := solid_sum / maxf(float(solid_n), 1.0)
		chk(cream_n > 200 and absf(mine.x - cream.x) < 0.06 and absf(mine.y - cream.y) < 0.06 and absf(mine.z - cream.z) < 0.06,
			"%s is the logo's cream (%.2f %.2f %.2f vs the logo's %.2f %.2f %.2f)" % [nm, mine.x, mine.y, mine.z, cream.x, cream.y, cream.z])
		chk(mine.x > mine.z + 0.04, "%s is WARM (red above blue), not the old cool grey" % nm)

		# the layout: the first letter's ink on the button's left edge (the menu's left edge is DESCEND's), the capitals centred in the row, the picture inside the row
		b.size = Vector2(260.0, 42.0)
		var o: Vector2 = b.origin()
		chk(is_equal_approx(o.x + float(info["ink_x"]) / scale, 0.0), "%s's first letter starts on the button's left edge (origin x %.1f, ink %s/%s)" % [nm, o.x, str(info["ink_x"]), str(scale)])
		var top: float = o.y + float(info["cap_top"]) / scale
		var gap_below: float = b.size.y - (o.y + float(info["baseline"]) / scale)
		chk(absf(top - gap_below) <= 1.0, "%s's capitals are centred in the row (%.1f above, %.1f below)" % [nm, top, gap_below])
		chk(o.y >= 0.0 and o.y + float(info["h"]) / scale <= b.size.y and o.x + float(info["w"]) / scale <= b.size.x,
			"%s's picture stays inside its row (%s at %s)" % [nm, str(Vector2(float(info["w"]), float(info["h"])) / scale), str(o)])
		chk(o == o.round(), "%s sits on whole pixels (%s) so the shrink samples the same texels every frame" % [nm, str(o)])
		rows[word] = [int(info["cap_top"]), int(info["baseline"]), int(info["h"])]
		origins_y[word] = o.y
	# a set shares one geometry: the three words have the same capital height and sit on the same line
	var geo: Array = rows.values()
	chk(geo.size() == 3 and geo[0] == geo[1] and geo[1] == geo[2], "PLAY / SETTINGS / EXIT share one cap line, baseline and height (%s)" % str(rows))
	var ys: Array = origins_y.values()
	chk(ys.size() == 3 and ys[0] == ys[1] and ys[1] == ys[2], "the three words are drawn at one height in their rows (%s)" % str(origins_y))

	# the state -> tint rule: idle dim, hovered / focused lit, pressed blood (the old font's three colours, now on the picture)
	var idle: Color = WordScript.tint_for(false, false)
	var lit: Color = WordScript.tint_for(true, false)
	var down: Color = WordScript.tint_for(false, true)
	chk(lit.get_luminance() > idle.get_luminance() + 0.1, "a lit word is clearly brighter than an idle one (%.2f vs %.2f)" % [lit.get_luminance(), idle.get_luminance()])
	chk(idle.get_luminance() > 0.5, "an idle word is dim but still easy to read (%.2f)" % idle.get_luminance())
	chk(down.r > 2.0 * down.g and down.r > 2.0 * down.b, "a pressed word goes blood red %s" % str(down))
	chk(WordScript.tint_for(true, true) == down, "pressed wins over lit")

	# WIRED to the button's own state: a real TitleWord in the tree is lit while it has focus, dim once it lets go, and its picture is really painted
	var w := Button.new()
	w.set_script(WordScript)
	w.text = "PLAY"
	add_child(w)
	await get_tree().process_frame
	chk(w.has_picture(), "a TitleWord made in code loads its picture on entering the tree")
	chk(w.current_tint() == idle, "unfocused, un-hovered: idle %s" % str(w.current_tint()))
	w.grab_focus()
	chk(w.has_focus() and w.current_tint() == lit, "focused: lit (the title gives PLAY the focus on opening) %s" % str(w.current_tint()))
	w.release_focus()
	chk(not w.has_focus() and w.current_tint() == idle, "focus lost: back to idle")
	await get_tree().process_frame
	await get_tree().process_frame
	chk(w.draw_count >= 1, "the picture is actually painted (drawn %d times)" % w.draw_count)
	w.free()

	# no way to a blank menu: a word with no picture listed keeps the font the scene gave it (and says so), instead of vanishing
	var lost := Button.new()
	lost.set_script(WordScript)
	lost.text = "NOWHERE"
	lost.add_theme_color_override("font_color", Color(0.72, 0.72, 0.76, 1))
	add_child(lost)
	await get_tree().process_frame
	chk(not lost.has_picture(), "a word the sidecar does not list has no picture")
	chk(lost.get_theme_color("font_color").a > 0.9, "... and keeps its own font colour, so it still shows (a menu never goes blank)")
	lost.free()


# THE LIVE HALL (owner round 48g): built from the game's own pieces, in the dark, alive, and it never touches the player's state.
func _test_hall(s: Node) -> void:
	var Hall = preload("res://scripts/title_hall.gd")
	# pure functions of the clock
	var hall_script: Script = Hall
	var methods: Array = []
	for m in hall_script.get_script_method_list():
		methods.append(String(m["name"]))
	chk(methods.has("fade_alpha") and not methods.has("camera_x") and not hall_script.get_script_constant_map().has("CAM_SWAY"),
		"there is no camera drift any more (owner round 48h: a slow whole-pixel pan judders) — the script still lists its other statics (%s)" % str(methods.has("fade_alpha")))
	chk(is_equal_approx(Hall.fade_alpha(0.0), 1.0) and is_equal_approx(Hall.fade_alpha(Hall.FADE_IN), 0.0) and is_equal_approx(Hall.fade_alpha(99.0), 0.0),
		"it lifts from black once and stays up")

	# built in the tree: the real pieces are there
	var keep_seed: int = WorldState.master_seed
	var keep_run: int = WorldState.current_run
	WorldState.master_seed = 777001
	WorldState.current_run = 2
	var host := Node.new()
	add_child(host)
	host.add_child(s)
	var hall = s.get_node("Hall")
	chk(hall.build_ok, "the hall builds")
	chk(WorldState.master_seed == 777001 and WorldState.current_run == 2,
		"…and puts the player's seed + run back (%d / %d)" % [WorldState.master_seed, WorldState.current_run])
	if not hall.build_ok:
		host.remove_child(s)
		host.free()
		return
	chk(hall.get_node_or_null("CorridorArt") is Sprite2D and hall.get_node_or_null("CorridorDecals") != null, "the corridor's own art and dressing are in")
	chk(hall.get_node_or_null("WorldGrade") is CanvasModulate and hall.get_node("WorldGrade").color.v < 0.3, "the world is dark (a CanvasModulate near black)")
	chk(hall.lights != null and hall.lights._lamps.size() >= 2, "working sconces light it (%d lamps)" % hall.lights._lamps.size())
	var kinds := {}
	for e in hall.lights._lamps:
		kinds[e["mode"]] = true
	chk(kinds.has("blink") and kinds.has("flicker"), "some of them blink and some flicker (%s)" % str(kinds.keys()))
	chk(hall.dead.size() == 3, "three of the dead are in it")
	# owner 2026-11-14 ("still seeing classic enemies in opening"): they are the new monsters' own strips, one kind each, feet on the corridor's feet line
	var things_ok: bool = hall.dead.size() == 3
	var kinds_seen := {}
	for d in hall.dead:
		var sf: SpriteFrames = d.sprite.sprite_frames
		things_ok = things_ok and sf != null and sf.has_animation("Walk") and sf.get_frame_count("Walk") == 12 and sf.get_frame_count("Idle") == 6 \
			and not d.sprite.centered and is_equal_approx(d.position.y + d.sprite.offset.y + float((sf.get_frame_texture("Idle", 0) as AtlasTexture).region.size.y) - 1.0, 419.0)
		if sf != null and sf.has_animation("Idle"):
			kinds_seen[(sf.get_frame_texture("Idle", 0) as AtlasTexture).atlas.resource_path] = true
	chk(things_ok and kinds_seen.size() == 3, "…and they are three DIFFERENT new monsters, standing on the feet line (%d kinds)" % kinds_seen.size())
	chk(hall.camera is Camera2D and hall.camera.is_current() and is_equal_approx(hall.camera.zoom.x, 648.0 / 192.0), "its camera is the game's own corridor framing")
	var blood := 0
	for n in hall.get_node("CorridorDecals").get_children():
		if n.has_meta("decal"):
			blood += 1
	chk(blood >= 6, "the walls and floor are dressed (%d decals)" % blood)
	var doors := 0
	for n in hall.get_children():
		if String(n.name).begins_with("Door") and n.get_node_or_null("Plate") != null:
			doors += 1
	chk(doors == 5, "five numbered doors line it (%d)" % doors)

	# alive: the dead walk (and stay on their stretch), the lamps cut out and come back, the camera STAYS PUT, the fade lifts
	chk(hall.camera != null and hall.camera.position == Vector2(Hall.CAM_X, Hall.CAM_Y), "the camera stands at its fixed place from the first frame (%s)" % str(hall.camera.position if hall.camera != null else "none"))
	var moved := false
	var start_x: Array = []
	for z in hall.dead:
		start_x.append(z.position.x)
	var walked: Dictionary = {}
	var states_seen: Dictionary = {}
	for i in 4000:                                       # 400 s of game time
		hall._process(0.1)
		for k in range(hall.dead.size()):
			var z = hall.dead[k]
			states_seen[z.state] = true
			if absf(z.position.x - float(start_x[k])) > 30.0:
				walked[k] = true
	var on_stretch := true
	for z in hall.dead:
		on_stretch = on_stretch and z.position.x >= z.lo - 1.0 and z.position.x <= z.hi + 1.0
	chk(walked.size() >= 2, "the dead shamble about (%d of 3 went more than 30 px)" % walked.size())
	chk(states_seen.has("walk") and states_seen.has("idle") and states_seen.has("lunge"), "they walk, stand and lunge (%s)" % str(states_seen.keys()))
	chk(on_stretch, "each keeps to its own stretch of corridor")
	# the hall's bicycle is a WHOLE bicycle (no damaged one exists) and none of the dead can stand in front of it
	var bike_rect := Rect2()
	var bike_name := ""
	for n in hall.get_node("CorridorDecals").get_children():
		if n is Sprite2D and n.has_meta("decal") and str(n.get_meta("decal")).begins_with("bicycle") and n.texture != null:
			bike_rect = Rect2(n.global_position, n.texture.get_size())
			bike_name = str(n.get_meta("decal"))
	chk(bike_name != "" and not bike_name.contains("wreck"), "the hall carries a whole bicycle (%s)" % bike_name)
	var clear := true
	var worst := ""
	for z in hall.dead:
		if z.hi > bike_rect.position.x - Hall.BIKE_CLEAR and z.lo < bike_rect.end.x + Hall.BIKE_CLEAR:
			clear = false
			worst = "stretch %s..%s vs bike %s..%s" % [z.lo, z.hi, bike_rect.position.x, bike_rect.end.x]
	chk(clear, "no dead's stretch crosses the bicycle (%s)" % worst)
	chk(hall.blackouts >= 8, "the lights cut out now and then (%d blackouts in 400 s)" % hall.blackouts)
	chk(hall.fade.color.a < 0.01, "and the hall has faded up from black")
	chk(hall.camera.position == Vector2(Hall.CAM_X, Hall.CAM_Y), "…and 400 s later the camera has not moved an inch (%s)" % str(hall.camera.position))

	# a blackout really cuts every working lamp, and the power comes back
	hall._blackout_steps = []
	hall.lights.set_power(false)
	var all_dark := true
	for e in hall.lights._lamps:
		all_dark = all_dark and not e["light"].visible and not e["glow"].visible
	hall.lights.set_power(true)
	var all_lit := true
	for e in hall.lights._lamps:
		all_lit = all_lit and e["light"].visible and e["glow"].visible
	chk(all_dark and all_lit, "set_power(false) darkens every working lamp and set_power(true) lights them again")

	# the same hall every launch: another build (another player seed) gives the same lamps and the same dressing
	var second = Hall.new()
	WorldState.master_seed = 123456
	host.add_child(second)
	chk(second.build_ok and second.lights._lamps.size() == hall.lights._lamps.size(), "a second build has the same lamps")
	var names_a: Array = []
	var names_b: Array = []
	for n in hall.get_node("CorridorDecals").get_children():
		if n.has_meta("decal"):
			names_a.append(str(n.get_meta("decal")) + str(n.position))
	for n in second.get_node("CorridorDecals").get_children():
		if n.has_meta("decal"):
			names_b.append(str(n.get_meta("decal")) + str(n.position))
	chk(names_a == names_b and not names_a.is_empty(), "…and the same dressing, whatever the player's seed was (%d decals)" % names_a.size())
	second.queue_free()
	WorldState.master_seed = keep_seed
	WorldState.current_run = keep_run

	_test_drips(s)
	await _test_profiles(s)
	host.remove_child(s)
	host.free()


# THE HANDPRINT'S DRIPS (owner 2026-12-03; scripts/title_drips.gd, docs/logo/README.md "The drips"): the two free-hanging drips let a drop swell, fall and fade - on the logo, where the data says,
# through clear air (never across the lettering, another drip or the menu), on their own beats, drawn in the print's own blood with a pure black outline.
func _test_drips(s: Node) -> void:
	var Drips = preload("res://scripts/title_drips.gd")
	var logo: Sprite2D = s.get_node("Menu/Logo")
	var drips = logo.get_node_or_null("Drips")
	chk((drips != null) == Drips.ENABLED, "the drips are on the Logo exactly when TitleDrips.ENABLED says so (ENABLED %s)" % str(Drips.ENABLED))
	if drips == null:
		return
	chk(drips.get_parent() == logo and drips.is_visible_in_tree(), "…a child of the Logo (they hide with the menu and scale with the picture)")
	chk(drips.setup(logo), "…set up from assets/logo/logo_drips.json, which describes this very picture")
	var em: Array = drips.emitters()
	chk(em.size() == 2, "two drips let a drop go (%d)" % em.size())
	if em.size() != 2:
		return
	# visible, a frame of the clock moves them (setup() just put both back at the start)
	drips._process(0.1)
	chk(is_equal_approx(float(em[0]["t"]), 0.1) and is_equal_approx(float(em[1]["t"]), 0.1), "…and the clock moves them while the menu is up")
	var img: Image = logo.texture.get_image()
	var bx = s.get_node("Menu/Root/Buttons")
	var menu_rect := Rect2(Vector2(bx.offset_left, bx.offset_top), Vector2(bx.offset_right - bx.offset_left, bx.offset_bottom - bx.offset_top))
	var half: Vector2 = logo.texture.get_size() * 0.5
	for e in em:
		var tx := int(round(float(e["x"])))
		var ty := int(round(float(e["y"])))
		var tip := img.get_pixel(tx, ty - 4)
		chk(tip.a > 0.9 and tip.r > 0.3 and tip.g < 0.2, "the %s drip's tip (%d, %d) is on the print's blood" % [e["style"], tx, ty])
		# the drop's whole path is clear air: nothing of the picture (the lettering, another drip, the hand) lies under it below the black ring
		var sw: Rect2 = drips.swept(e)
		var first_row := int(ceil(float(e["y"]) + drips.ring() + 3.0))
		var blocked := 0
		for yy in range(first_row, mini(int(sw.end.y) + 1, img.get_height())):
			for xx in range(maxi(0, int(sw.position.x)), mini(int(sw.end.x) + 1, img.get_width()), 2):
				if img.get_pixel(xx, yy).a > 0.1:
					blocked += 1
		chk(blocked == 0, "the %s drop falls through clear air (picture rows %d .. %d, columns %d .. %d: %d inked pixels in the way)" % [e["style"], first_row, mini(int(sw.end.y), img.get_height() - 1), int(sw.position.x), int(sw.end.x), blocked])
		var on_screen := Rect2(logo.position + (sw.position - half) * logo.scale, sw.size * logo.scale)
		chk(Rect2(Vector2.ZERO, Vector2(1152, 648)).encloses(on_screen) and not on_screen.intersects(menu_rect), "…and stays on screen and clear of the menu (%s against %s)" % [str(on_screen), str(menu_rect)])
		# a drop begins as a speck, is full size when it lets go, has gone (faded out) when it has fallen, and never rises above its foot or falls further than FALL_PX
		var st0: Dictionary = drips.drop_state({"x": e["x"], "y": e["y"], "phase": "grow", "t": 0.0})
		var st1: Dictionary = drips.drop_state({"x": e["x"], "y": e["y"], "phase": "grow", "t": Drips.GROW})
		var st2: Dictionary = drips.drop_state({"x": e["x"], "y": e["y"], "phase": "fall", "t": Drips.FALL})
		chk(float(st0["sx"]) < 0.4 and is_equal_approx(float(st1["sx"]), 1.0), "a drop begins as a speck (x%.2f) and is full size when it lets go (x%.2f)" % [float(st0["sx"]), float(st1["sx"])])
		var fallen: float = float(st2["top"].y) - (float(e["y"]) + drips.ring() * 0.5)
		chk(float(st2["alpha"]) <= 0.01 and absf(fallen - Drips.FALL_PX) < 0.5, "…and has fallen %.0f px and faded out (alpha %.2f) when its fall ends - it does not pop" % [fallen, float(st2["alpha"])])
		# drawn like the print: blood inside a pure black outline
		var pic: Image = drips.drop_picture(e)
		var ink := 0
		var blood := 0
		for yy in range(pic.get_height()):
			for xx in range(pic.get_width()):
				var px := pic.get_pixel(xx, yy)
				if px.a > 0.95 and px.r < 0.02 and px.g < 0.02 and px.b < 0.02:
					ink += 1
				elif px.a > 0.95 and px.r > 0.25 and px.g < 0.2:
					blood += 1
		chk(ink >= 20 and blood >= 20, "the %s drop is drawn like the print: blood (%d px) inside a pure black outline (%d px)" % [e["style"], blood, ink])
	# the beats: a minute of the clock at 30 frames a second
	var starts := [-1.0, -1.0]
	var clock := 0.0
	var worst_up := 0.0
	var worst_down := 0.0
	var alpha_ok := true
	for i in range(60 * 30):
		drips.step(1.0 / 30.0)
		clock += 1.0 / 30.0
		for k in range(2):
			var e: Dictionary = em[k]
			if starts[k] < 0.0 and str(e["phase"]) != "wait":
				starts[k] = clock
			var st: Dictionary = drips.drop_state(e)
			var dy: float = float(st["top"].y) - (float(e["y"]) + drips.ring() * 0.5)
			worst_up = minf(worst_up, dy)
			worst_down = maxf(worst_down, dy)
			if float(st["alpha"]) < 0.0 or float(st["alpha"]) > 1.0:
				alpha_ok = false
	chk(starts[0] >= 0.0 and starts[1] >= 0.0 and absf(starts[0] - starts[1]) >= 1.0, "the two drips begin on their own beats (first swell at %.1f s and %.1f s)" % [starts[0], starts[1]])
	chk(int(em[0]["drops"]) >= 4 and int(em[1]["drops"]) >= 4, "each lets go drop after drop (%d and %d in a minute)" % [int(em[0]["drops"]), int(em[1]["drops"])])
	chk(worst_up >= -0.01 and worst_down <= Drips.FALL_PX + 0.01 and alpha_ok, "a drop never rises above its foot nor falls further than %d px (%.1f .. %.1f), and its alpha stays within 0 .. 1" % [int(Drips.FALL_PX), worst_up, worst_down])
	drips.setup(logo)                                           # (back to the start: nothing in the live title depends on where the minute left them)


# PLAY lays the profile screen over the hall (owner round 48g: "so no longer a black screen behind profiles").
func _test_profiles(s: Node) -> void:
	var hall = s.get_node("Hall")
	var menu = s.get_node("Menu")
	chk(menu.visible and s.profiles == null, "the menu is up and there is no profile screen yet")
	s.get_node("Menu/Root/Buttons/PlayButton").pressed.emit()
	chk(s.profiles != null and is_instance_valid(s.profiles), "PLAY opens the profile screen")
	if s.profiles == null:
		return
	chk(s.profiles.get_parent() == s.get_node("Profiles"), "…on the title's own Profiles layer (the scene does not change)")
	chk(s.profiles.embedded, "…embedded")
	chk(not menu.visible, "the menu + logo step aside")
	var drips = s.get_node_or_null("Menu/Logo/Drips")
	if drips != null:
		var t0: float = float(drips.emitters()[0]["t"])
		drips._process(0.3)
		chk(not drips.is_visible_in_tree() and float(drips.emitters()[0]["t"]) == t0, "…the handprint's drips with them (hidden, they neither run nor draw)")
	chk(is_instance_valid(hall) and hall.is_inside_tree(), "the same live hall is still there under it")
	var veil = s.profiles.get_node("Background")
	chk(veil.color.a < 0.9 and veil.color.a > 0.2, "the opaque black backdrop is a see-through veil now (alpha %.2f)" % veil.color.a)
	var slots := 0
	for n in range(1, WorldState.SLOT_COUNT + 1):
		if s.profiles.get_node_or_null("Slot%d/SelectButton" % n) != null:
			slots += 1
	chk(slots == 3, "all three profile slots are there (%d)" % slots)
	s._open_profiles()
	chk(s.get_node("Profiles").get_child_count() == 1, "opening twice does not stack a second screen")
	# Back returns to the menu without a scene change
	s.profiles.get_node("Nav/BackButton").pressed.emit()
	await get_tree().process_frame
	chk(s.profiles == null and menu.visible, "BACK closes it and the menu is back")
	chk(s.get_node("Profiles").get_child_count() == 0, "…and it is freed")
	# Esc closes it too
	s._open_profiles()
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	s._unhandled_input(esc)
	await get_tree().process_frame
	chk(s.profiles == null and menu.visible, "ui_cancel (Esc / B) closes it as well")
	# standalone it is what it was: opaque, and Back goes to the title scene
	var alone = load("res://scenes/profile_select.tscn").instantiate()
	add_child(alone)
	chk(not alone.embedded and is_equal_approx(alone.get_node("Background").color.a, 1.0), "opened on its own the profile screen keeps its opaque backdrop")
	alone.queue_free()
