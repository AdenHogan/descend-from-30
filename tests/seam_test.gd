extends Node

# THE SEAM (round 50u; owner 2026-12-05: "For our flyer, I really like the Seam… bits of light or lightning flash from it, and when it gets close to player it opens that vertical slice in the middle, become wider
# and shriek. And it will be full of bright colour and light, this can play with our dynamic lighting… the Seam would potentially be the only light source, and could affect a player using stealth in the dark… we
# could actually use the flashlight as a weapon against the Seam… very damaging… more than a normal melee or gun shot"; "maybe explodes on death which gives the player an additional hazard to watch for").
# scripts/enemy_zombie_flyer.gd, scripts/seam_slash.gd, tools/art/creatures_seam.py, docs/ENEMY_MOVEMENT.md "The flyer", docs/TORCH_AND_DARK.md "The Seam as a light":
#   - art:   the slash's strips, the figures the game reads (data/seam_slash.json) and what hurts are ONE thing — its drawn length and width, frame by frame; its last fade frames hurt nothing;
#   - slash: ~6 s (form, stand, fade); it burns a player who STAYS in it on the fire's own numbers (WorldState.FIRE_BURN_INTERVAL), never one who sprints or walks through, never a crouched one under a high slash;
#   - light: the Seam is a real PointLight2D the stealth code counts (closed: a dim glow, shrieking: the bay), its colours go round (slower with "reduce flashing"), the dead are not lights, the sprite is unshaded;
#   - torch: the beam on it burns it (BEAM_DAMAGE every BEAM_TICK, a flinch, the dive broken) and the battery runs 3x as fast, by day as by night; no beam, no burn;
#   - death: it dies in the air, its kill is recorded as its own kind ("flyer"), a slash is left where it hung, its mark settles on the floor and is laid again, where it lay, from the record;
#   - calm:  "reduce flashing" slows the colours, halves the standing crackle and caps the burst of its death — and changes nothing else (the slash lives as long).
# Run: godot --headless res://tests/seam_test.tscn   (-- --only=art,slash,light,torch,death,calm)

const FLYER := "res://scenes/enemy_zombie_flyer.tscn"
const SLASH := preload("res://scenes/seam_slash.tscn")
const FL := preload("res://scripts/floor_lighting.gd")
const X0 := 380.0          # a stretch of corridor wall between two doors (316 and 444): nothing else there answers [interact]
const DT := 1.0 / 60.0

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== seam test ===")
	AllyCombat.performative = false
	SettingsManager.reduce_flashing = false
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	if _want(only, "art"):
		_test_art()
	if _want(only, "slash"):
		await _test_slash()
	if _want(only, "light"):
		await _test_light()
	if _want(only, "torch"):
		await _test_torch()
	if _want(only, "death"):
		await _test_death()
	if _want(only, "calm"):
		await _test_calm()
	SettingsManager.reduce_flashing = false
	WorldState.god_mode = false
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# --- helpers -----------------------------------------------------------------------------------------------------------------------------

func _want(only: Array, name: String) -> bool:
	return only.is_empty() or name in only


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()


## A corridor of the real building at `run` (1 morning / 3 night), emptied of the dead and of survivors, on a floor with no fire.
func _corridor(run: int) -> Node:
	WorldState.new_game()
	WorldState.current_run = run
	WorldState.is_scavenge_mode = false
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = true
	WorldState.dev_survivors = 0
	var quiet := 12
	for step in [0, 2, -2, 4, -4, 6, -6]:
		var f: int = 12 + step
		if f >= 2 and f <= 28 and WorldState.fire_intensity(f) < 0:
			quiet = f
			break
	WorldState.current_floor = quiet
	WorldState.seed_floor_door_states(quiet)
	var bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(bf)
	await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie"):
		if bf.is_ancestor_of(z):
			z.free()
	for s in get_tree().get_nodes_in_group("survivor"):
		if bf.is_ancestor_of(s):
			s.free()
	HUD.selected_slot = -1
	return bf


## Put every light of the floor out (the player's own stay): "when lighting may be out on a floor".
func _lights_out(bf: Node) -> void:
	var p = bf.get_node("Player")
	for l in bf.find_children("*", "PointLight2D", true, false):
		if not p.is_ancestor_of(l):
			l.enabled = false
	LightSense.forget(bf)
	Stealth.forget_light(p)


func _give(id: String) -> int:
	var inst := ItemInstance.new()
	inst.setup(id)
	WorldState.inventory.append(inst)
	return WorldState.inventory.size() - 1


## A Seam in `parent` at `x` on the corridor's floor, hovering level, its own AI off (the test drives it), tough enough to survive a few burns.
func _seam(parent: Node, x: float, hp: int = 9) -> Node:
	var f = load(FLYER).instantiate()
	parent.add_child(f)
	f.global_position = Vector2(x, 374.0)
	f.max_hp = hp
	f.current_hp = hp
	f.set_physics_process(false)
	f._phase = Vector2.ZERO
	f._t = 0.0
	f._twitch = Vector2.ZERO
	f._h = f.HOVER_BASE
	f._apply_height()
	f._light_tick(0.0)
	return f


## A stand-in for the player the slash looks for: in the "player" group, a capsule like the real one's, the two stances and the burn counter.
func _stub_player(parent: Node) -> Node2D:
	var src := GDScript.new()
	src.source_code = "extends Node2D\nvar is_crouching = false\nvar is_running = false\nvar burns = 0\nfunc receive_burn():\n\tburns += 1\n"
	check(src.reload() == OK, "(the stub player compiles)")
	var p := Node2D.new()
	p.set_script(src)
	parent.add_child(p)
	p.add_to_group("player")
	var cs := CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	var cap := CapsuleShape2D.new()
	cap.radius = 13.0
	cap.height = 62.0
	cs.shape = cap
	cs.position = Vector2(0.0, 2.0)
	p.add_child(cs)
	p.global_position = Vector2(500.0, 386.0)            # feet 419 (386 + 2 + 31)
	return p


## Drive a slash's own clock by hand (set_process(false) on it): `seconds` of its `_process`.
func _tick(s: Node, seconds: float) -> void:
	for i in range(int(round(seconds / DT))):
		s._process(DT)


## Put a slash back at the start of its standing phase: it stands for 4.5 s only, and a check that waits a few seconds (the burn takes 2.2) must not run it on into its fade by accident.
func _restand(s: Node) -> void:
	s._set_phase("stand")


func _frame_image(frames: SpriteFrames, an: String, i: int) -> Image:
	var img: Image = frames.get_frame_texture(an, i).get_image()
	if img.is_compressed():
		img.decompress()
	return img


## The first and last rows with an opaque pixel in the central band (cx +- 4 columns): the slash's drawn length (its lightning leaves it sideways, so the band keeps to the slash itself). (-1, -1) = nothing.
func _band_rows(img: Image, cx: int) -> Vector2i:
	var top := -1
	var bot := -1
	for y in range(img.get_height()):
		for x in range(cx - 4, cx + 5):
			if img.get_pixel(x, y).a > 0.5:
				if top < 0:
					top = y
				bot = y
				break
	return Vector2i(top, bot)


## The slash's drawn core width: the narrowest "longest run of opaque pixels in a row" over the middle of the slash (lightning and the dithered glow only ever ADD to a row, so the narrowest is the core itself).
func _core_width(img: Image, cx: int, rows: Vector2i) -> int:
	var lo: int = rows.x + int(float(rows.y - rows.x) * 0.35)
	var hi: int = rows.x + int(float(rows.y - rows.x) * 0.65)
	var best := 999
	for y in range(lo, hi + 1):
		var run := 0
		var longest := 0
		for x in range(cx - 6, cx + 7):
			if img.get_pixel(x, y).a > 0.5:
				run += 1
				longest = maxi(longest, run)
			else:
				run = 0
		if longest > 0:
			best = mini(best, longest)
	return best


func _opaque_in_band(img: Image, cx: int) -> int:
	var n := 0
	for y in range(img.get_height()):
		for x in range(cx - 4, cx + 5):
			if img.get_pixel(x, y).a > 0.5:
				n += 1
	return n


# --- the art, its figures and what hurts ---------------------------------------------------------------------------------------------------

func _test_art() -> void:
	print("[the slash's strips, the figures the game reads, and what hurts are one thing]")
	var m: Dictionary = SeamSlash.meta()
	check(m.has("len_px") and m.has("form") and m.has("loop_width_px") and m.has("fade_width_px") and m.has("cell") and m.has("centre") and m.has("fps") and m.has("frames") and m.has("glow_px"),
		"data/seam_slash.json carries the figures")
	var frames := load(SeamSlash.FRAMES_PATH) as SpriteFrames
	check(frames != null, "the slash's SpriteFrames loads")
	if m.is_empty() or frames == null:
		return
	var cx: int = int(m["centre"][0])
	var len_px: float = float(m["len_px"])
	for an in ["Form", "Slash", "Fade"]:
		check(frames.has_animation(an) and frames.get_frame_count(an) == int(m["frames"][an]), "%s: %d frames, as the figures say" % [an, int(m["frames"][an])])
		check(absf(frames.get_animation_speed(an) - float(m["fps"][an])) < 0.01 and frames.get_animation_loop(an) == (an == "Slash"),
			"%s: %.0f fps, %s" % [an, float(m["fps"][an]), "loops" if an == "Slash" else "plays once"])
		var tex: Texture2D = frames.get_frame_texture(an, 0)
		check(int(tex.get_width()) == int(m["cell"][0]) and int(tex.get_height()) == int(m["cell"][1]), "%s: a %dx%d cell" % [an, int(m["cell"][0]), int(m["cell"][1])])
	# FORM: it tears open, growing to its full length and width
	var form: Array = m["form"]
	var prev_len := 0
	for i in range(frames.get_frame_count("Form")):
		var img := _frame_image(frames, "Form", i)
		var rows := _band_rows(img, cx)
		var drawn: int = rows.y - rows.x + 1
		var want: float = len_px * float(form[i]["len_frac"])
		check(absf(float(drawn) - want) <= 2.5 and drawn > prev_len, "Form %d: %d px long drawn, %.1f in the figures, longer than the frame before" % [i, drawn, want])
		prev_len = drawn
		var w: int = _core_width(img, cx, rows)
		var ww: float = float(form[i]["width_px"])
		check(float(w) >= ww - 0.5 and float(w) <= ww + 3.5, "Form %d: %d px wide drawn, %.2f in the figures" % [i, w, ww])
	# STAND: the full slash, every frame of its loop
	for i in range(frames.get_frame_count("Slash")):
		var img2 := _frame_image(frames, "Slash", i)
		var rows2 := _band_rows(img2, cx)
		var drawn2: int = rows2.y - rows2.x + 1
		var w2: int = _core_width(img2, cx, rows2)
		var lw: float = float(m["loop_width_px"])
		check(absf(float(drawn2) - len_px) <= 2.5 and float(w2) >= lw - 0.5 and float(w2) <= lw + 3.5, "Slash %d: %d x %d px drawn, %.0f x %.1f in the figures" % [i, drawn2, w2, len_px, lw])
	# FADE: it thins and breaks up — the tell. What is drawn thins frame by frame, and what hurts shrinks with it
	var fw: Array = m["fade_width_px"]
	var counts: Array = []
	var cold: Array = []
	for i in range(frames.get_frame_count("Fade")):
		var img3 := _frame_image(frames, "Fade", i)
		counts.append(_opaque_in_band(img3, cx))
		cold.append(float(fw[i]) < SeamSlash.ZONE_MIN_W)
		if i > 0:
			check(float(fw[i]) < float(fw[i - 1]) and int(counts[i]) < int(counts[i - 1]), "Fade %d: thinner (%.2f px, was %.2f) and more broken up (%d drawn px, was %d)" % [i, float(fw[i]), float(fw[i - 1]), int(counts[i]), int(counts[i - 1])])
	check(int(counts[counts.size() - 1]) * 4 < int(counts[0]), "…the last frame is a quarter of the first (%d vs %d drawn px)" % [int(counts[counts.size() - 1]), int(counts[0])])
	check(not cold[0] and not cold[1] and not cold[2] and not cold[3] and cold[4] and cold[5], "…and only its first four frames hurt: the thin, broken ones at the end hurt nothing (%s)" % str(cold))
	check(float(m["loop_width_px"]) >= float(fw[0]) and float(form[form.size() - 1]["width_px"]) == float(m["loop_width_px"]), "the standing slash is as wide as the full form, and the fade starts at no more than that")


# --- the slash: its life, its reach, who it burns -----------------------------------------------------------------------------------------------

func _test_slash() -> void:
	print("[the slash: ~6 s, its phases, what it reaches, who it burns]")
	var host := Node2D.new()
	add_child(host)
	var p := _stub_player(host)
	var s: Node2D = SLASH.instantiate()
	host.add_child(s)
	s.global_position = Vector2(500.0, 359.0)                      # 60 px above the feet: the slash spans 339.5 .. 378.5
	s.set_process(false)
	s.begin(0.2)
	check(s.phase == "wait" and not s._spr.visible and not s.is_hot(), "it waits a beat while the burst whites out: nothing drawn, nothing hurts")
	_tick(s, 0.1)
	check(s.phase == "wait", "…still waiting a tenth of a second in")
	_tick(s, 0.15)
	check(s.phase == "form" and s._spr.visible and s._spr.animation == "Form", "then it tears open (Form)")
	_tick(s, s.FORM_TIME + 0.05)
	check(s.phase == "stand" and s._spr.animation == "Slash" and s.is_hot(), "…then it stands, crackling (Slash), and hurts")
	check(s._light.energy > 0.5 * s.LIGHT_ENERGY and s._light.visible, "…it is lit (a real light: %.2f)" % s._light.energy)
	# its reach: the player's body against what is drawn
	var half_w := 13.0
	var sh: Dictionary = s.shape_now()
	check(absf(float(sh["len"]) - 39.0) < 0.01 and absf(float(sh["w"]) - 5.7) < 0.01, "standing, it is %.1f px long and %.1f wide (the figures)" % [float(sh["len"]), float(sh["w"])])
	var reach: float = float(sh["w"]) * 0.5 + 2.0 + half_w
	check(s.overlaps(500.0, 357.0, 419.0, half_w), "a standing body at it is in it")
	check(s.overlaps(500.0 + reach - 0.5, 357.0, 419.0, half_w) and not s.overlaps(500.0 + reach + 0.5, 357.0, 419.0, half_w) and not s.overlaps(500.0 - reach - 0.5, 357.0, 419.0, half_w), "…the sides stop where it is drawn plus half its glow (%.1f px from its middle)" % reach)
	check(not s.overlaps(500.0, 420.0, 482.0, half_w) and not s.overlaps(500.0, 280.0, 338.0, half_w), "…and it is only as tall as it is drawn: a body wholly below or above it is not in it")
	# who it burns (the fire's own terms: WorldState.FIRE_BURN_INTERVAL of staying in it, nothing for sprinting, nothing for walking through)
	var tick_s: float = WorldState.FIRE_BURN_INTERVAL
	_tick(s, tick_s - 0.2)
	check(p.burns == 0, "standing in it for %.1f s: nothing yet (it is the fire's number, %.1f s)" % [tick_s - 0.2, tick_s])
	_tick(s, 0.3)
	check(p.burns == 1, "…the first burn lands after %.1f s of staying" % tick_s)
	_tick(s, tick_s - 0.3)
	check(p.burns == 1, "…and not again at once")
	_restand(s)
	_tick(s, 0.4)
	check(p.burns == 2 and s.phase == "stand", "…the second a full interval later (%d burns, still standing)" % p.burns)
	# a sprint takes none, and a run that ends inside it starts the count again
	_restand(s)
	p.burns = 0
	p.is_running = true
	_tick(s, 2.0)
	check(p.burns == 0, "sprinting through it takes none (%d)" % p.burns)
	p.is_running = false
	_tick(s, tick_s - 0.2)
	check(p.burns == 0, "…and when the sprint stops inside it the count starts from nothing")
	_restand(s)
	_tick(s, 0.4)
	check(p.burns == 1, "…then it burns")
	# walking THROUGH costs nothing: 150 px/s across the width of it
	_restand(s)
	p.burns = 0
	s._burn = 0.0
	for i in range(120):
		p.global_position.x = 440.0 + 150.0 * DT * float(i)
		s._process(DT)
	check(p.burns == 0 and s.phase == "stand", "walking across it at 150 px/s costs nothing (%d)" % p.burns)
	# a slash hanging HIGH passes over a crouched player (the body is only as tall as the stance) but not a standing one; a LOW one catches both
	p.global_position = Vector2(500.0, 386.0)
	s.global_position = Vector2(500.0, 355.0)                       # spans 335.5 .. 374.5: a standing head (357) is in it, a crouched one (379) is under it
	_restand(s)
	s._burn = 0.0
	p.burns = 0
	p.is_crouching = true
	_tick(s, tick_s + 0.5)
	check(p.burns == 0, "crouched under a slash that hangs high: nothing (%d)" % p.burns)
	p.is_crouching = false
	_restand(s)
	_tick(s, tick_s + 0.2)
	check(p.burns >= 1, "…standing up into it burns")
	s.global_position = Vector2(500.0, 395.0)                       # spans 375.5 .. 414.5: low, it catches a crouched body too
	_restand(s)
	s._burn = 0.0
	p.burns = 0
	p.is_crouching = true
	_tick(s, tick_s + 0.2)
	check(p.burns >= 1, "a low one catches a crouched player too")
	p.is_crouching = false
	# the fade: the same slash, frame by frame
	s.global_position = Vector2(500.0, 359.0)
	s._set_phase("fade")
	s._spr.pause()
	var hot: Array = []
	for i in range(6):
		s._spr.frame = i
		hot.append(s.is_hot())
	check(hot == [true, true, true, true, false, false], "fading: it hurts on the first four frames and not on the thin, broken last two (%s)" % str(hot))
	s._spr.frame = 0
	# the whole life, from the moment it tears open to the moment it is gone
	var s2: Node2D = SLASH.instantiate()
	host.add_child(s2)
	s2.global_position = Vector2(900.0, 359.0)
	s2.set_process(false)
	s2.begin(0.0)
	var t := 0.0
	var guard := 0
	var seen: Array = []
	while s2.phase != "gone" and guard < 1200:
		if seen.is_empty() or seen[seen.size() - 1] != s2.phase:
			seen.append(s2.phase)
		s2._process(DT)
		t += DT
		guard += 1
	check(seen == ["form", "stand", "fade"] and t > 5.7 and t < 6.5, "it lives ~6 s all told: %s over %.2f s" % [str(seen), t])
	check(s2._light.energy == 0.0 or not s2._light.visible or s2.phase == "gone", "…and its light goes out with it")
	host.queue_free()
	await get_tree().process_frame
	check(not is_instance_valid(s2), "…and it frees itself when it is gone")
	await get_tree().process_frame


# --- its light -------------------------------------------------------------------------------------------------------------------------------

func _test_light() -> void:
	print("[its light: counted by the stealth code, bigger when it shrieks, going round, gone when it is dead]")
	var host := Node2D.new()
	add_child(host)
	var grade := CanvasModulate.new()
	grade.name = "WorldGrade"
	grade.color = Color(0.07, 0.07, 0.09)
	host.add_child(grade)
	var f = _seam(host, 600.0)
	var amb: float = LightSense.ambient(host)
	var spr: AnimatedSprite2D = f.get_node("AnimatedSprite2D")
	check(spr.material is CanvasItemMaterial and (spr.material as CanvasItemMaterial).light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED, "the sprite is UNSHADED: it is the light, so the night's grade does not dim it")
	check(f._light != null and f._light.get_parent() == f and f._light.texture == FL.light_texture(), "it carries a real PointLight2D on the soft round cookie")
	var at: Vector2 = f._light.global_position
	check(at.distance_to(f.body_centre()) < 0.5, "…sitting on its body (the drawn mass, not the cell's middle)")
	LightSense.forget(host)
	var closed_near: float = LightSense.level_at(at + Vector2(40.0, 0.0), host)
	var closed_far: float = LightSense.level_at(at + Vector2(150.0, 0.0), host)
	check(closed_near > amb + 0.08 and closed_near < LightSense.LIT, "closed, it is a dim glow the stealth code counts: %.2f 40 px off, over the night's %.2f" % [closed_near, amb])
	check(closed_far < amb + 0.01, "…that does not reach 150 px (%.2f)" % closed_far)
	# the shriek swells it smoothly, to the whole bay
	f.dive = "scream"
	var steps: Array = []
	for i in range(16):
		f._light_tick(0.05)
		steps.append(f._light.energy)
	LightSense.forget(host)
	var open_near: float = LightSense.level_at(at + Vector2(40.0, 0.0), host)
	var open_far: float = LightSense.level_at(at + Vector2(150.0, 0.0), host)
	check(open_near >= LightSense.LIT and open_near > closed_near + 0.4, "shrieking, the bay is plainly lit: %.2f 40 px off (was %.2f)" % [open_near, closed_near])
	check(open_far > amb + 0.03, "…and it reaches 150 px (%.2f over the night's %.2f)" % [open_far, amb])
	var smooth := true
	for i in range(1, steps.size()):
		smooth = smooth and float(steps[i]) >= float(steps[i - 1]) - 0.0001 and float(steps[i]) - float(steps[i - 1]) < 0.35
	check(smooth and float(steps[0]) < float(steps[steps.size() - 1]), "…swelling in steps no bigger than %.2f a tick, never jumping (%.2f -> %.2f)" % [0.35, float(steps[0]), float(steps[steps.size() - 1])])
	f.dive = ""
	for i in range(20):
		f._light_tick(0.05)
	check(absf(f._light.energy - f.LIGHT_E_CLOSED) < 0.01, "…and it settles back when the shriek is over (%.2f)" % f._light.energy)
	# its colours go round: ice -> lilac -> mint, once in LIGHT_LAP, never jumping
	var lap: float = f.LIGHT_LAP
	f._t = 0.0
	f._light_tick(0.0)
	var c0: Color = f._light.color
	f._t = lap / 3.0
	f._light_tick(0.0)
	var c1: Color = f._light.color
	f._t = lap
	f._light_tick(0.0)
	var c2: Color = f._light.color
	check(absf(c0.r - c2.r) < 0.01 and absf(c0.g - c2.g) < 0.01 and absf(c0.b - c2.b) < 0.01 and (absf(c0.r - c1.r) + absf(c0.g - c1.g) + absf(c0.b - c1.b)) > 0.1, "its colour makes one lap in %.1f s and has moved a third of the way after a third of it" % lap)
	var worst := 0.0
	var prev: Color = c0
	for i in range(1, 121):
		f._t = lap * float(i) / 120.0
		f._light_tick(0.0)
		var c: Color = f._light.color
		worst = maxf(worst, absf(c.r - prev.r) + absf(c.g - prev.g) + absf(c.b - prev.b))
		prev = c
	check(worst < 0.12, "…through 120 steps of it the colour never jumps (the biggest step %.3f)" % worst)
	# the dead are not lights; the burst of its death is
	f._flash = 1.0
	f._light_tick(0.0)
	var burst: float = f._light.energy
	check(burst > f.LIGHT_E_CLOSED + 0.9, "the burst of its death lights the bay (%.2f)" % burst)
	f.is_dead = true
	f._flash = 0.0
	f._light_tick(0.0)
	LightSense.forget(host)
	check(f._light.energy == 0.0 and not f._light.visible and LightSense.level_at(at + Vector2(40.0, 0.0), host) < amb + 0.01, "a dead one is not a light: nothing is added to the night (%.2f)" % LightSense.level_at(at + Vector2(40.0, 0.0), host))
	host.queue_free()
	await get_tree().process_frame
	# THE STEALTH HOOK: a night corridor with its lights out is dark; a Seam beside the player makes it not
	var bf: Node = await _corridor(3)
	var pl = bf.get_node("Player")
	pl.global_position = Vector2(X0, 386.0)
	await _frames(4)
	_lights_out(bf)
	var dark_before: float = Stealth.light_on(pl)
	check(Stealth.in_the_dark(pl), "(a night corridor with its lights out is dark: %.2f)" % dark_before)
	var g = _seam(bf, X0 + 46.0)
	LightSense.forget(bf)
	Stealth.forget_light(pl)
	var closed_on: float = Stealth.light_on(pl)
	check(closed_on > dark_before + 0.05, "a Seam hovering 46 px off lights them: %.2f, was %.2f" % [closed_on, dark_before])
	g.dive = "scream"
	for i in range(16):
		g._light_tick(0.05)
	LightSense.forget(bf)
	Stealth.forget_light(pl)
	var open_on: float = Stealth.light_on(pl)
	check(open_on >= LightSense.LIT and not Stealth.in_the_dark(pl), "…and shrieking it lights them plainly: %.2f, no longer in the dark" % open_on)
	check(Stealth.sight_scale(pl) >= 0.99, "…so the dead see them as far as they do in a lit corridor (x%.2f)" % Stealth.sight_scale(pl))
	g.free()
	WorldState.god_mode = false
	bf.free()
	await get_tree().process_frame


# --- the torch is its weapon ------------------------------------------------------------------------------------------------------------------

func _test_torch() -> void:
	print("[the torch: the beam on it burns it, the battery runs 3x as fast, by day as by night; no beam, no burn]")
	var bf: Node = await _corridor(1)                                # MORNING: the torch is at its weakest and barely a light at all — a beam burns it all the same
	var p = bf.get_node("Player")
	p.global_position = Vector2(X0, 386.0)
	WorldState.inventory.clear()
	var ts := _give("015")
	var torch: ItemInstance = WorldState.inventory[ts]
	torch.charge = 80.0
	check(p.torch_beam() == null, "(no beam while the torch is off)")
	p.use_item(ts)
	await _frames(3)
	var beam: PointLight2D = p.torch_beam()
	check(beam != null and p.torch_lit() and WorldState.current_run == 1, "the torch is lit, by day (run %d)" % WorldState.current_run)
	p.animated_sprite.flip_h = false
	await _frames(2)
	var f = _seam(bf, X0 + 110.0)
	f.player = p
	var cookie: float = LightSense.cookie_at(beam, f.body_centre())
	check(cookie >= f.BEAM_MIN, "its body is inside the beam's shape 110 px ahead (the cookie there: %.2f, it needs %.2f)" % [cookie, f.BEAM_MIN])
	check(LightSense.contribution(beam, f.body_centre()) < 0.3, "…though by day that is hardly any LIGHT (%.2f): the burn is the beam's shape, not its strength" % LightSense.contribution(beam, f.body_centre()))
	# one burn: BEAM_DAMAGE after BEAM_TICK of beam; it flinches
	var hp0: int = f.current_hp
	var charge0: float = torch.charge
	var steps := int(round(f.BEAM_TICK / 0.05)) - 1                 # (nine steps of 0.05 add up to 0.4499…, not 0.45: the LAST step is made to cross the line, so float error cannot decide the check)
	for i in range(steps):
		f._beam_tick(0.05)
	check(f.in_beam() and f.current_hp == hp0, "in the beam it is not hurt at once (%d of %d)" % [f.current_hp, hp0])
	var last: float = f.BEAM_TICK - f._beam_t + 0.005
	f._beam_tick(last)
	var beam_s: float = float(steps) * 0.05 + last
	check(f.current_hp == hp0 - f.BEAM_DAMAGE and f.BEAM_DAMAGE > 1, "…a burn lands every %.2f s of it, worth %d (a normal blow is 1): %d -> %d" % [f.BEAM_TICK, f.BEAM_DAMAGE, hp0, f.current_hp])
	check(f.state == "hit" and f.hurt_timer > 0.0 and f.animated_sprite.animation == "Hit", "…and it flinches (the Hit frames, a stun)")
	var drained: float = charge0 - torch.charge
	check(absf(drained - (f.TORCH_DRAIN_X - 1.0) * beam_s) < 0.01, "…and the battery runs %.0fx as fast while it is on it: %.2f s taken over %.2f s of beam, on top of the second a second costs" % [f.TORCH_DRAIN_X, drained, beam_s])
	# the dive is broken, and none starts into a torch: a burn that lands in the middle of a shriek stops it, and the next step of its brain ends the dive instead of going on to the lunge
	f.hurt_timer = 0.0
	f.state = "chase"
	f.dive = "scream"
	f._dive_t = 0.5
	f.receive_damage(1, "light")
	check(f.hurt_timer > 0.0 and f._ai_override(150.0, 150.0, 220.0) == false and f.dive == "", "a hit in the beam breaks a shriek (it does not go on to lunge)")
	f.dive = ""
	f._dive_cd = 0.0
	f.hurt_timer = 0.0
	f.state = "chase"
	check(f._in_beam and f._ai_override(150.0, 150.0, 220.0) == false and f.dive == "", "…and it does not start one while the beam is on it")
	# real time: the drain, with the Seam's own physics running, against the same second with the beam off it
	f.max_hp = 99
	f.current_hp = 99
	f.set_physics_process(true)
	f.DETECTION_RANGE = 0.0
	torch.charge = 80.0
	await _seconds(1.0)
	var burned_on: float = 80.0 - torch.charge
	f.set_physics_process(false)
	f.global_position = Vector2(X0 - 120.0, 374.0)                   # behind them: the beam points right
	f._apply_height()
	torch.charge = 80.0
	await _seconds(1.0)
	var burned_off: float = 80.0 - torch.charge
	check(burned_on > 2.4 and burned_on < 3.6 and burned_off > 0.7 and burned_off < 1.5, "a real second: %.2f s of battery with it in the beam, %.2f s without (3x as fast)" % [burned_on, burned_off])
	# no beam, no burn: behind them, off, facing the other way, too far, too high
	f.max_hp = 9
	f.current_hp = 9
	f._beam_t = 0.0
	for i in range(20):
		f._beam_tick(0.05)
	check(not f.in_beam() and f.current_hp == 9, "behind the one who holds the torch it is not touched (%d)" % f.current_hp)
	f.global_position = Vector2(X0 + 110.0, 374.0)
	f._apply_height()
	p.animated_sprite.flip_h = true
	await _frames(3)
	for i in range(20):
		f._beam_tick(0.05)
	check(not f.in_beam() and f.current_hp == 9, "…nor when they face the other way")
	p.animated_sprite.flip_h = false
	await _frames(3)
	f.global_position = Vector2(X0 + 330.0, 374.0)
	f._apply_height()
	for i in range(20):
		f._beam_tick(0.05)
	check(not f.in_beam() and f.current_hp == 9, "…nor beyond the beam's reach")
	f.global_position = Vector2(X0 + 110.0, 374.0)
	f._h = 140.0
	f._apply_height()
	for i in range(20):
		f._beam_tick(0.05)
	check(not f.in_beam() and f.current_hp == 9, "…nor when it hangs far above the cone")
	f._h = f.HOVER_BASE
	f._apply_height()
	p.toggle_torch()
	await _frames(2)
	check(p.torch_beam() == null, "(the torch is put out)")
	for i in range(20):
		f._beam_tick(0.05)
	check(not f.in_beam() and f.current_hp == 9, "…and with the torch out there is no beam to burn it")
	# the lethal case: a Seam with 1-2 hp left goes up in one burn; it is a weapon, not a nuisance
	p.toggle_torch()
	await _frames(2)
	f.current_hp = 2
	f.spawn_key = ""
	f._beam_t = f.BEAM_TICK - 0.01
	f._beam_tick(0.05)
	check(f.is_dead, "a burn kills what has hp left to burn")
	WorldState.god_mode = false
	f.free()
	bf.free()
	await get_tree().process_frame


# --- it dies in the air --------------------------------------------------------------------------------------------------------------------

func _test_death() -> void:
	print("[its death: recorded as its own kind, a slash left where it hung, its mark where it lay]")
	var bf: Node = await _corridor(1)
	var p = bf.get_node("Player")
	p.global_position = Vector2(X0 + 60.0, 386.0)
	await _frames(3)
	var f = _seam(bf, X0 + 60.0)
	f.set_physics_process(true)
	f.DETECTION_RANGE = 0.0
	f.spawn_key = "t:seam"
	await _frames(3)
	var at: Vector2 = f.body_centre()
	var died_at: float = f.height()
	f.receive_damage(99, "melee")
	check(f.is_dead and f._death_hold and f.z_index == 1, "it dies, and hangs where it was (drawn over whoever stands under it)")
	var rec: Dictionary = WorldState.killed_zombies.get("t:seam", {})
	check(not rec.is_empty() and str(rec.get("type", "")) == "flyer", "its kill is recorded as a Seam's (type %s)" % str(rec.get("type", "none")))
	check(f.slash != null and is_instance_valid(f.slash), "a slash is left")
	check(f.slash != null and f.slash.global_position.distance_to(at) < 0.5 and f.slash.get_parent() == bf, "…where its body was in the air (%s vs %s), in the place it died in" % [str(f.slash.global_position), str(at)])
	check(f.slash != null and f.slash.phase == "wait", "…waiting out the white-out frame (%.2f s)" % f.DEATH_SLASH_DELAY)
	check(f._flash > 0.9, "…and the burst of its light is up")
	await _frames(20)
	check(absf(f.height() - died_at) < 0.5 and f.animated_sprite.animation == "Death", "it comes apart in the AIR: still %.0f px up a third of a second on, in its Death" % f.height())
	var down: bool = await _until(func(): return f.animated_sprite.animation == "Dead_Dead", 400)
	# (the corpse sorter owns a body's layer from then on: the floor layer, or just over a player level with it (CorpseDepth.Z) - never the actors' layer 1 the dying body hung at)
	check(down and f._h == 0.0 and not f._death_hold and f.z_index in [0, CorpseDepth.Z], "when the Death ends its mark settles on the floor (Dead_Dead, not at the actors' layer: z %d)" % f.z_index)
	check(f.slash != null and is_instance_valid(f.slash) and f.slash.phase in ["form", "stand"], "…and the slash is up (%s)" % (f.slash.phase if f.slash != null and is_instance_valid(f.slash) else "gone"))
	check(f.can_be_meleed() and f.target_height() == 0.0, "(it can be hit where it lies, like any body)")
	# the mark is laid again, where it lay, from the record
	await _seconds(0.7)
	var live: AnimatedSprite2D = f.animated_sprite
	var holder := Node2D.new()
	add_child(holder)
	var laid: AnimatedSprite2D = CorpseSprite.lay(holder, str(rec["type"]), Vector2(float(rec["x"]), float(rec["y"])))
	check(laid.sprite_frames == live.sprite_frames and laid.animation == "Dead_Dead" and laid.material == live.material, "laid again from its record it is the same mark, in the same light (unshaded)")
	check(absf(laid.global_position.x - live.global_position.x) < 0.51 and absf(laid.global_position.y - live.global_position.y) < 0.51, "…on the same row where it lay (%s vs %s)" % [str(laid.global_position), str(live.global_position)])
	check(laid.scale == live.scale, "…at the size it was")
	holder.free()
	# the integration: a slash left over a player who stays in it burns the real player, once, at the fire's pace
	WorldState.god_mode = false
	p.global_position = Vector2(f.slash.global_position.x, 386.0)
	p.burn_points = 0
	var hurt: bool = await _until(func(): return p.burn_points >= 1 or not is_instance_valid(f.slash), 420)
	check(hurt and p.burn_points == 1, "a real player left standing in it takes a burn (half a stage): burn_points %d" % p.burn_points)
	# …and one who rolls through takes none
	p.burn_points = 0
	p.is_rolling = true
	p.receive_burn()
	check(p.burn_points == 0, "(a rolling player is never touched)")
	p.is_rolling = false
	WorldState.god_mode = false
	f.free()
	bf.free()
	await get_tree().process_frame
	await get_tree().process_frame


# --- reduce flashing ----------------------------------------------------------------------------------------------------------------------

func _test_calm() -> void:
	print("[reduce flashing: slower colours, a half-speed crackle, a capped burst — and nothing else changes]")
	var host := Node2D.new()
	add_child(host)
	var f = _seam(host, 600.0)
	var lap: float = f.LIGHT_LAP
	SettingsManager.reduce_flashing = false
	f._t = lap * 0.4
	f._light_tick(0.0)
	var normal_c: Color = f._light.color
	f._flash = 1.0
	f._light_tick(0.0)
	var normal_burst: float = f._light.energy
	f._flash = 0.0
	SettingsManager.reduce_flashing = true
	f._t = lap * 0.4
	f._light_tick(0.0)
	var calm_c: Color = f._light.color
	f._t = lap * 0.4 * 2.5
	f._light_tick(0.0)
	var calm_c2: Color = f._light.color
	check(absf(normal_c.r - calm_c.r) + absf(normal_c.g - calm_c.g) + absf(normal_c.b - calm_c.b) > 0.05, "the colours go round slower (the same moment: %s against %s)" % [str(normal_c), str(calm_c)])
	check(absf(normal_c.r - calm_c2.r) + absf(normal_c.g - calm_c2.g) + absf(normal_c.b - calm_c2.b) < 0.02, "…2.5x slower: the colour it reaches in %.1f s, it reaches in %.1f" % [lap * 0.4, lap * 0.4 * 2.5])
	f._flash = 1.0
	f._light_tick(0.0)
	var calm_burst: float = f._light.energy
	check(calm_burst < normal_burst - 0.3 and calm_burst > f.LIGHT_E_CLOSED, "the burst of its death is capped: %.2f against %.2f (still a light)" % [calm_burst, normal_burst])
	f.free()
	# the slash: only the standing crackle slows, and it lives exactly as long
	var s: Node2D = SLASH.instantiate()
	host.add_child(s)
	s.global_position = Vector2(500.0, 359.0)
	s.set_process(false)
	s.begin(0.0)
	_tick(s, 0.05)
	check(s.phase == "form" and is_equal_approx(s._spr.speed_scale, 1.0), "tearing open and thinning are not slowed (x%.1f)" % s._spr.speed_scale)
	_tick(s, s.FORM_TIME)
	check(s.phase == "stand" and is_equal_approx(s._spr.speed_scale, 0.5), "…but the standing crackle runs at half speed (x%.1f)" % s._spr.speed_scale)
	var t: float = s.FORM_TIME + 0.05
	var guard := 0
	while s.phase != "gone" and guard < 1200:
		s._process(DT)
		t += DT
		guard += 1
	check(t > 5.7 and t < 6.5, "…and it lives as long as it does without it (%.2f s)" % t)
	SettingsManager.reduce_flashing = false
	var s3: Node2D = SLASH.instantiate()
	host.add_child(s3)
	s3.set_process(false)
	s3.begin(0.0)
	_tick(s3, s3.FORM_TIME + 0.1)
	check(s3.phase == "stand" and is_equal_approx(s3._spr.speed_scale, 1.0), "with it off, the crackle is at full speed")
	host.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
