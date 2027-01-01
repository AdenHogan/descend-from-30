extends Node2D

# REAL corridor lighting (GL Compatibility PointLight2D). The light comes FROM THE WALL SCONCES
# (owner round 24 — "the lights are random globs of light at the top that don't seem to have a
# light source… the wall lamps… we need this to be the light source for the floors"): a fixture on
# the wall between each pair of doors, drawn in the section's style (tools/art/sconces.py — the
# hotel's brass arm + pleated shade, a residential coach lantern, a caged institutional
# bulkhead, the lobby's opal globe), and from each one a real light that washes the wall above and
# pools on the floor below. Some flicker, some BLINK (a failing tube), some are DEAD — more dead the
# deeper you go and the LATER the run (run 2 loses lamps, run 3 loses more), and deep down a dead
# one may be SMASHED — so the low/late building is genuinely dark and tense. At night the ambient is
# near-black (WorldState.ambient_color), so ONLY these — plus fire, the player aura, and the
# stairwell window daylight — light the scene, and enemies lurk unseen in the gaps until you walk
# into them. Deterministic per (floor, run, master_seed) so a floor looks the same on re-entry and
# a pan backdrop matches its live commit.
#
# building_floors installs one of these (live _ready, the passive backdrop, and go_live); the
# hallway (30) and lobby (0) pass their own sconce spots. Fire adds its own light (fire_field); the
# player carries a faint aura (player.gd); apartments add a balcony-window light (room.gd) via
# make_window_light().

# The sconces, world x (between the doors: the old picture spots, corridor.py SPOTS + 115, and one
# between apartment 01 and the extinguisher / maintenance door) — corridor.py + floor_signs keep
# their wall clear. The bulb sits a little above the door heads.
const SCONCE_X := [380.0, 507.0, 633.0, 762.0, 885.0]
const SCONCE_Y := 298.0
# the lobby hangs its own: either side of the mailboxes / notice board, a pair flanking the way out,
# one by the floor directory (its art: corridor.py lobby())
const LOBBY_SCONCE_X := [435.0, 553.0, 755.0, 851.0]
const COUNT := 5                              # SCONCE_X.size() — lighting_test counts them
const WARM := Color(1.0, 0.78, 0.45)          # a RICH cozy amber — warm pools vs a cool dark
const LAMP_SCALE := 0.62                      # the sconce cookie's reach (texture_scale): floor + up the wall
# ADDITIVE light energy per run. 2D lights ADD on top of the ambient. By DAY the ambient
# still carries the scene, but the pools are PUNCHY enough to read as cozy warm islands
# against a cooler dusk; at NIGHT the ambient is near-black so the lamps are bright, defined
# pools in the dark. (The budget: ambient + peak add ≈ 1.0 in the pool, no white blowout.)
const CLASSIC_ENERGY_BY_RUN := [0.15, 0.95, 1.9]   # the title hall's lamps stay exactly as the owner approved them (`classic`, below)
var classic: bool = false                          # true = the approved pre-round-50h behaviour: the old dead-lamp fraction, mode mix and gentle flicker, no stutter, no brownout, no colour shift (title_hall.gd sets it)
const LAMP_ENERGY_BY_RUN := [0.90, 1.25, 1.9]  # morning / afternoon / night (the morning was 0.15 - 'barely lit' - until the ambient was darkened, round 50h: now the lamps' pools are what you walk by)
const DEAD_BY_RUN := [0.04, 0.16, 0.50]       # how many are dead at the top of the building, and how many more at the bottom
const DEAD_DEEP_BY_RUN := [0.18, 0.26, 0.34]
const FAILING_BY_RUN := [0.35, 0.65, 1.0]     # how many of the working ones blink, flicker or stutter, against the night's
const SCONCE_DIR := "res://assets/corridor/sconces/sconce_"

# Stairwell windows — daylight spills in beside the stairs (moonlit at night).
const STAIR_WINDOW_LEFT_X := 171.0
const STAIR_WINDOW_RIGHT_X := 1179.0
const STAIR_WINDOW_Y := 300.0
# The DOWN stair's wide window (tools/art/stairwell.py, 66 px of glass vs the UP sash's 18): brighter, broader, two shafts.
const DOWN_WINDOW_ENERGY_SCALE := 1.6
const DOWN_WINDOW_SPREAD := 1.5
const DOWN_WINDOW_BEAM_GAP := 18.0

# Natural light through a window: cool DAYLIGHT (keeps the pane's blue), warm lower
# afternoon, dim blue MOONLIGHT at night. Energy is the ADDITIVE amount over the ambient —
# SMALL by day (the scene is already lit; a big value blows the pane to white) and modest
# at night. A soft, fairly tight pool so it reads as light through a window, not a floodlight.
const WINDOW_CAST := [Color(0.80, 0.88, 1.00), Color(1.00, 0.90, 0.76), Color(0.55, 0.68, 1.00)]
const WINDOW_ENERGY := [0.10, 0.28, 0.30]
const WINDOW_SCALE := 1.6

# --- Window / balcony LIGHT BEAMS (god-ray shafts) ------------------------------
# A visible sunbeam / moonbeam SLANTING in through a window or balcony door (the owner's
# "beams of light through these windows"). The sun's ANGLE + COLOUR come from the time of day:
# a warm morning beam slanting one way, a warm afternoon beam the other, a near-vertical cool
# MOONBEAM at night. window_beam.gd pairs a VISIBLE additive shaft (reads in ANY ambient) with
# a REAL PointLight2D (lights the floor + whatever passes through) + drifting dust motes.
const BEAM_SLANT_BY_RUN := [0.40, -0.40, 0.12]                                       # radians: morning →, afternoon ←, night ~vertical
const BEAM_TINT := [Color(1.00, 0.92, 0.70), Color(1.00, 0.80, 0.70), Color(0.60, 0.72, 1.00)]  # morning gold / sunset peach-pink / cool moon
const BEAM_ALPHA := [0.17, 0.16, 0.11]                                               # additive shaft strength (visible, never blown)
const BEAM_LIGHT_ENERGY := [0.12, 0.30, 0.34]                                        # the REAL cast light (modest, matches the window fill)

static var _cone: Texture2D = null
static var _radial: Texture2D = null
static var _beam: Texture2D = null
static var _sconce: Texture2D = null
static var _torch: Texture2D = null


static func beam_texture() -> Texture2D:
	# A soft SHAFT cookie: apex at the texture CENTRE (so a light/sprite placed at the window
	# has the beam ORIGINATE there and fall DOWNWARD), fanning a little wider with distance and
	# fading along its length + softly at the edges. The caller rotates it for the sun's slant.
	if _beam == null:
		var w := 176
		var h := 320
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var cx := float(w) * 0.5
		var apex_y := float(h) * 0.5
		var maxd := float(h) * 0.5
		var top_half := float(w) * 0.15          # beam half-width at the window
		var bot_half := float(w) * 0.44          # a gentle fan toward the floor
		for y in range(h):
			var d := float(y) - apex_y
			if d <= 0.0:
				continue
			var vf := d / maxd
			var half := lerpf(top_half, bot_half, vf)
			var vfall := clampf(1.0 - vf, 0.0, 1.0)
			vfall = pow(vfall, 1.3)               # fades gradually down the shaft
			for x in range(w):
				var dx := absf(float(x) - cx)
				var a := 0.0
				if dx <= half:
					var hf := dx / half
					a = vfall * pow(1.0 - hf * hf, 1.5)   # soft edges
				img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
		_beam = ImageTexture.create_from_image(img)
	return _beam

## A hand TORCH's beam: the lens at the texture CENTRE, a cone thrown along +X (the node is turned to the way the player faces), bright and narrow near the hand and
## opening out, with a crisp edge so it reads as a beam on the wall and floor and not a wash; a small round spill at the lens so whoever holds it is lit too.
static func torch_texture() -> Texture2D:
	if _torch == null:
		var w := 512
		var h := 288
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var cx := float(w) * 0.5
		var cy := float(h) * 0.5
		var reach := float(w) * 0.5
		for y in range(h):
			var dy := absf(float(y) - cy)
			for x in range(w):
				var d := float(x) - cx
				var a := 0.0
				if d > 0.0:
					var vf := d / reach
					var half := lerpf(7.0, cy - 8.0, pow(vf, 0.85))
					if dy <= half:
						var hf := dy / half
						a = pow(clampf(1.0 - vf, 0.0, 1.0), 1.15) * pow(1.0 - hf * hf, 1.5)
				var rd := sqrt(d * d + dy * dy)
				if rd < 30.0:
					a = maxf(a, (1.0 - rd / 30.0) * 0.5)
				img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
		_torch = ImageTexture.create_from_image(img)
	return _torch


var _lamps: Array = []


static func light_texture() -> Texture2D:
	# Soft ROUND cookie — fire, the player aura, and window fill.
	if _radial == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		gt.width = 256
		gt.height = 256
		_radial = gt
	return _radial


static func cone_texture() -> Texture2D:
	# A DOWNWARD cone/spotlight cookie, apex at the texture CENTRE — so a PointLight2D at
	# the fixture rotates the cone about the bulb when it sways. The top half is transparent
	# (no light above the bulb); the bottom half fans out and fades with depth + toward the
	# edges. Built once, shared by the apartments' pendant / flush lamps (apartment_lights.gd).
	if _cone == null:
		var w := 192
		var h := 384
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var cx := float(w) * 0.5
		var apex_y := float(h) * 0.5
		var max_depth := float(h) * 0.5
		var top_half := 10.0                  # cone half-width at the bulb
		var bot_half := cx - 6.0              # cone half-width at full reach
		for y in range(h):
			var d := float(y) - apex_y
			if d <= 0.0:
				continue                      # nothing above the bulb
			var vf := d / max_depth           # 0 at bulb .. 1 at full reach
			var half := lerpf(top_half, bot_half, vf)
			var vfall := clampf(1.0 - vf, 0.0, 1.0)
			vfall = vfall * vfall             # dims faster with distance
			for x in range(w):
				var dx := absf(float(x) - cx)
				var a := 0.0
				if dx <= half:
					# A CRISPER edge (pow 1.6) so the shaft reads as a defined pool, not a
					# fuzzy wash — more contrast between the cone and the dark beside it.
					var hf := dx / half       # 0 centre .. 1 edge
					a = vfall * pow(1.0 - hf * hf, 1.6)
				# A soft round glow right at the bulb so the source itself reads (kept in
				# check so the apex doesn't burn out to white when it adds over a lit scene).
				var rd := sqrt((float(x) - cx) * (float(x) - cx) + d * d)
				if rd < 24.0:
					a = maxf(a, (1.0 - rd / 24.0) * 0.6)
				img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
		_cone = ImageTexture.create_from_image(img)
	return _cone


# THE WASH (round 59, "make sure our backgrounds have that good depth again"): a lit shade also lights the wall round it, softly and wide, so a working lamp makes a lit STRETCH of hall with shape in it and a dead one a dark
# stretch, instead of a narrow cone on an even wall. By day and at dusk only: the night's lamps stay the tight pools they were (what the dark zones and the hiding are measured against), and so do the title hall's.
const WASH := 0.30                            # at the shade, falling to nothing at...
const WASH_REACH := Vector2(196.0, 230.0)     # ...(cookie px; x LAMP_SCALE = 122 x 143 world px): two lit neighbours (126 apart) just meet

static var _sconce_wide: Texture2D = null


static func sconce_wide_texture() -> Texture2D:
	if _sconce_wide == null:
		var narrow: Image = sconce_texture().get_image()
		var h := narrow.get_height()
		var w := 400
		var side: int = (w - narrow.get_width()) / 2
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			for x in range(w):
				var a := 0.0
				if x >= side and x < side + narrow.get_width():
					a = narrow.get_pixel(x - side, y).a
				var u: float = Vector2((float(x) - w * 0.5) / WASH_REACH.x, (float(y) - h * 0.5) / WASH_REACH.y).length()
				if u < 1.0:
					a = 1.0 - (1.0 - a) * (1.0 - WASH * (1.0 - u) * (1.0 - u * 0.4))
				img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
		_sconce_wide = ImageTexture.create_from_image(img)
	return _sconce_wide


static func sconce_texture() -> Texture2D:
	# A WALL SCONCE's light: the bulb at the CENTRE of a 256x512 cookie (so it sits on the fixture).
	# Below it the light falls down the wall and fans out; above it a softer wash up to the ceiling
	# (the top of the shade is open); a soft glow at the fixture so the source reads (kept low so a
	# pale wall never blows out white at night); and a POOL where it lands on the corridor floor
	# (feet line 419 = 121 world px under the bulb at LAMP_SCALE — FLOOR_POOL_ROW).
	if _sconce == null:
		var w := 256
		var h := 512
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var cx := 128.0
		var cy := 256.0
		var pool_row := cy + (419.0 + 8.0 - SCONCE_Y) / LAMP_SCALE
		for y in range(h):
			var d := float(y) - cy
			for x in range(w):
				var dx := absf(float(x) - cx)
				var a := 0.0
				if d > 0.0:                                     # down the wall
					var vf := d / (float(h) - cy)
					var half := lerpf(16.0, 118.0, pow(vf, 0.7))
					if dx <= half:
						var hf := dx / half
						a = 0.62 * (1.0 - pow(vf, 1.8)) * pow(1.0 - hf * hf, 1.4)
				else:                                           # up: the wash on the wall
					var uf := minf(1.0, -d / 110.0)
					var uhalf := lerpf(12.0, 60.0, uf)
					if dx <= uhalf:
						var hu := dx / uhalf
						a = 0.32 * (1.0 - uf) * (1.0 - uf) * pow(1.0 - hu * hu, 1.4)
				var rd := sqrt(dx * dx + d * d)
				if rd < 22.0:
					a = maxf(a, (1.0 - rd / 22.0) * 0.55)
				var pe := (dx / 112.0) * (dx / 112.0) + ((float(y) - pool_row) / 20.0) * ((float(y) - pool_row) / 20.0)
				if pe < 1.0:                                    # the pool on the floor
					a += 0.45 * (1.0 - pe)
				img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
		_sconce = ImageTexture.create_from_image(img)
	return _sconce


## Which fixture a floor's corridor uses (building_floors.corridor_section; the lobby has its own).
static func sconce_style(section: String) -> String:
	return section if section in ["high", "mid", "low", "lobby"] else "high"


static func make_window_light(pos: Vector2, energy_scale: float = 1.0) -> PointLight2D:
	# A broad, soft daylight pool from a window (stairwell / balcony / apartment wall). Bright
	# COOL daylight by day, warm afternoon, a dim blue MOONLIGHT at night. Uses the round cookie
	# (a window washes a whole area, it isn't a tight spotlight). `energy_scale` lets a caller
	# lift it a touch — apartment wall windows carry the room (no ceiling lamps in a flat), so
	# they run a bit stronger than the incidental stairwell/balcony spill.
	var i: int = clampi(WorldState.current_run - 1, 0, WINDOW_CAST.size() - 1)
	var lt := PointLight2D.new()
	lt.texture = light_texture()
	lt.color = WINDOW_CAST[i]
	lt.energy = WINDOW_ENERGY[i] * energy_scale
	lt.texture_scale = WINDOW_SCALE
	lt.position = pos
	lt.z_index = 0
	lt.set_meta(DarkZones.WINDOW_META, true)          # moonlight / daylight through glass: not a true light source (scripts/dark_zones.gd)
	return lt


# A FLAT'S daylight (owner round 49s: "improvements to lighting and colour"; round 49q: "so much of our colour palette looks so lifeless... we need lighting, shadows"). A room's
# window light used to be the corridor's broad wash at any hour - at the flat's closer zoom that is the whole screen, so by dusk and by night every wall was the same flat grey.
# By DAY it is still a wash (the morning is a bright day). At DUSK the light is a pool round the glass in the sunset's own colour, and by NIGHT a smaller pool of moonlight -
# so the room has a lit side and a dark side, and the dark between the windows belongs to the lamps and to the player's own light.
const ROOM_WINDOW_REACH := [1.8, 1.4, 1.0]            # texture_scale by run (the round cookie is 256 px: x1.6 = a 205 px radius, x0.9 = 115)
const ROOM_WINDOW_GAIN := [2.2, 2.3, 1.7]              # energy on top of the caller's scale: tighter, so brighter where it falls
const ROOM_WINDOW_CAST := [Color(1.00, 0.95, 0.84), Color(1.00, 0.72, 0.50), Color(0.48, 0.64, 1.00)]


static func make_room_window_light(pos: Vector2, energy_scale: float = 1.0) -> PointLight2D:
	var i: int = clampi(WorldState.current_run - 1, 0, 2)
	var lt := make_window_light(pos, energy_scale * float(ROOM_WINDOW_GAIN[i]))
	lt.texture_scale = float(ROOM_WINDOW_REACH[i])
	lt.color = ROOM_WINDOW_CAST[i]
	return lt


func setup(floor_num: int, window_sides: Array = ["left", "right"], style: String = "",
		xs: Array = SCONCE_X) -> void:
	# window_sides: which stairwells this floor actually HAS (the hallway at 30 has no up
	# stair on the right, the lobby no left stair) — a window light over a plain wall read
	# as a glow shining into nothing. style: the sconce look (sconce_style); xs: where they hang.
	z_index = 0
	if style == "":
		style = sconce_style(load("res://scripts/building_floors.gd").corridor_section(floor_num))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + "lights" + str(floor_num) + str(WorldState.current_run))
	# How many lamps are dead: a few up top in the morning, MANY deep at night. Run 2 loses
	# a fifth more, run 3 two-fifths more — the later building is failing.
	# (Round 87, owner: "it's day and morning run but it's so dark and gloomy": by day most of them still work, and hold steady.)
	var by: int = clampi(WorldState.current_run - 1, 0, 2)
	var dead_frac: float = clampf(DEAD_BY_RUN[by] + WorldState.infection_depth(floor_num) * DEAD_DEEP_BY_RUN[by], 0.0, 0.76)
	if classic:
		dead_frac = clampf(0.06 + WorldState.infection_depth(floor_num) * 0.30 + float(WorldState.current_run - 1) * 0.20, 0.0, 0.72)
	var lamp_energy: float = (CLASSIC_ENERGY_BY_RUN if classic else LAMP_ENERGY_BY_RUN)[clampi(WorldState.current_run - 1, 0, 2)]
	var off_tex: Texture2D = load(SCONCE_DIR + style + ".png")
	var lit_tex: Texture2D = load(SCONCE_DIR + style + "_lit.png")
	var broken_tex: Texture2D = load(SCONCE_DIR + style + "_broken.png")
	for i in range(xs.size()):
		var x: float = float(xs[i])
		var pos := Vector2(x, SCONCE_Y)
		var lamp := PointLight2D.new()
		lamp.texture = sconce_texture() if classic or WorldState.current_run >= 3 else sconce_wide_texture()
		lamp.position = pos
		lamp.color = WARM
		lamp.texture_scale = LAMP_SCALE
		lamp.energy = lamp_energy
		lamp.set_meta(DarkZones.DESIGN_META, lamp_energy)       # a lamp that flickers or blinks is still a lamp: what a dark zone reads is the energy it was made with
		add_child(lamp)
		# the fixture on the wall (lit by the world, like the wall) + what glows when it's on
		var fixture := Sprite2D.new()
		fixture.name = "Sconce%d" % i
		fixture.texture = off_tex
		fixture.position = pos
		fixture.add_to_group("corridor_sconce")
		add_child(fixture)
		var glow := Sprite2D.new()
		glow.texture = lit_tex
		var unshaded := CanvasItemMaterial.new()
		unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		glow.material = unshaded
		fixture.add_child(glow)
		var dead: bool = rng.randf() < dead_frac
		var smashed: bool = rng.randf() < 0.45
		if dead:
			lamp.visible = false
			glow.visible = false
			if smashed and WorldState.infection_depth(floor_num) + 0.25 * float(WorldState.current_run - 1) > 0.45:
				fixture.texture = broken_tex             # deep / late: somebody smashed it
			continue
		# Behaviour: mostly steady, some gently flicker, some BLINK (a failing tube).
		var roll: float = rng.randf()
		var mode: String = "steady"
		if classic:
			mode = "blink" if roll < 0.22 else ("flicker" if roll < 0.55 else "steady")
		elif roll < 0.24 * FAILING_BY_RUN[by]:
			mode = "blink"
		elif roll < 0.54 * FAILING_BY_RUN[by]:
			mode = "flicker"
		elif roll < 0.78 * FAILING_BY_RUN[by]:
			mode = "stutter"                     # steady for a while, then a burst of rapid on-offs (round 50h)
		_lamps.append({
			"light": lamp, "glow": glow, "base": lamp_energy, "mode": mode,
			"phase": rng.randf() * TAU, "speed": rng.randf_range(6.0, 12.0),
			"blink_t": rng.randf_range(1.5, 4.0), "on": true,
			"dip": 0.0, "stut": 0, "stut_t": 1.0 + float((i * 7) % 6),      # (NOT from `rng`: drawing here would shift the seeded sequence of every later lamp)
		})
	# Stairwell windows: natural light in from both stair shafts, plus a slanting sunbeam shaft. The DOWN stair's window is the
	# wide three-light one (owner round 31j — "bring more light to that area"): a stronger, broader pool and a shaft per side.
	var down_side: String = WorldState.stair_down_side(floor_num) if floor_num >= 1 else ""
	for side in ["left", "right"]:
		if not side in window_sides:
			continue
		var wx: float = STAIR_WINDOW_LEFT_X if side == "left" else STAIR_WINDOW_RIGHT_X
		var wide: bool = side == down_side
		var lt := make_window_light(Vector2(wx, STAIR_WINDOW_Y), DOWN_WINDOW_ENERGY_SCALE if wide else 1.0)
		if wide:
			lt.texture_scale *= DOWN_WINDOW_SPREAD
			lt.name = "StairWindowLightWide"
		add_child(lt)
		if wide:
			_add_window_beam(Vector2(wx - DOWN_WINDOW_BEAM_GAP, STAIR_WINDOW_Y), 1.25)
			_add_window_beam(Vector2(wx + DOWN_WINDOW_BEAM_GAP, STAIR_WINDOW_Y), 1.25)
		else:
			_add_window_beam(Vector2(wx, STAIR_WINDOW_Y), 1.25)
	# DARK ZONES (scripts/dark_zones.gd, owner 2026-12-06): where these lamps leave the wall really dark, by night, a stretch or two of it is a TRUE dark place — drawn black, the only
	# place the dark can be hidden in. The title hall's lamps (`classic`) stay exactly as approved.
	if not classic and get_parent() != null:
		DarkZones.build_corridor(get_parent(), floor_num, xs)


## Cut or restore every WORKING lamp at once (the title hall's blackouts — docs/OPENING.md "Title"): the light and the shade's glow go with it;
## a dead lamp was never in the list, so it stays dead. The per-lamp flicker / blink keeps running underneath and shows again on power.
func set_power(on: bool) -> void:
	for e in _lamps:
		var lt = e["light"]
		if is_instance_valid(lt):
			lt.visible = on
		var g = e["glow"]
		if is_instance_valid(g):
			g.visible = on


func _add_window_beam(pos: Vector2, length_scale: float = 1.0) -> void:
	# A slanting light shaft through the stairwell window (see window_beam.gd). load() (not
	# preload) avoids a cyclic const preload — window_beam.gd preloads THIS script.
	var beam = load("res://scripts/window_beam.gd").new()
	add_child(beam)
	beam.setup(pos, length_scale)


# THE BROWNOUT (owner 2026-11-29: "more flickering, more gloom"): every so often the whole floor's power sags - every working lamp falls to a fifth, then comes back guttering.
const BROWNOUT_EVERY := Vector2(14.0, 38.0)      # seconds between sags
const BROWNOUT_LENGTH := Vector2(0.4, 1.0)       # how long one lasts
var _brown_t: float = randf_range(8.0, 24.0)
var _brown_len: float = 0.0
var _brown_total: float = 1.0


func brownout_factor() -> float:
	if _brown_len <= 0.0:
		return 1.0
	var u: float = 1.0 - _brown_len / maxf(_brown_total, 0.01)                   # 0 at the sag, 1 as it comes back
	return clampf(0.2 + 0.8 * u * u + randf_range(-0.12, 0.12) * (1.0 - u), 0.05, 1.0)


func _process(delta: float) -> void:
	_brown_t -= delta
	if _brown_len > 0.0:
		_brown_len -= delta
	elif _brown_t <= 0.0:
		_brown_total = randf_range(BROWNOUT_LENGTH.x, BROWNOUT_LENGTH.y)
		_brown_len = _brown_total
		_brown_t = randf_range(BROWNOUT_EVERY.x, BROWNOUT_EVERY.y)
	var brown: float = 1.0 if classic else brownout_factor()
	for e in _lamps:
		var lt: PointLight2D = e["light"]
		if not is_instance_valid(lt):
			continue
		var energy: float = e["base"]
		match e["mode"]:
			"flicker":
				e["phase"] += delta * e["speed"]
				e["dip"] -= delta
				if e["dip"] <= 0.0 and not classic and randf() < 0.9 * delta:    # now and then it just drops (a loose connection)
					e["dip"] = randf_range(0.04, 0.16)
				if classic:
					energy = e["base"] * (0.82 + 0.18 * sin(e["phase"]) + randf_range(-0.05, 0.05))
				else:
					energy = e["base"] * (0.58 + 0.30 * sin(e["phase"]) + randf_range(-0.12, 0.12))
				if e["dip"] > 0.0:
					energy = e["base"] * 0.12
			"stutter":
				e["stut_t"] -= delta
				if e["stut_t"] <= 0.0:
					if e["stut"] > 0:
						e["stut"] -= 1
						e["on"] = not e["on"]
						e["stut_t"] = randf_range(0.03, 0.10)
						if e["stut"] == 0:
							e["on"] = true
							e["stut_t"] = randf_range(2.0, 7.0)
					else:
						e["stut"] = 2 * randi_range(2, 4)                          # an even number: it ends ON
						e["on"] = false
						e["stut_t"] = randf_range(0.03, 0.10)
				energy = e["base"] * (1.0 if e["on"] else 0.05)
			"blink":
				e["blink_t"] -= delta
				if e["blink_t"] <= 0.0:
					e["on"] = not e["on"]
					# On for a good while, then a short dark stutter.
					e["blink_t"] = randf_range(1.5, 4.5) if e["on"] else randf_range(0.05, 0.28)
				energy = e["base"] * (1.0 if e["on"] else 0.04)
		energy *= brown
		lt.energy = energy
		var dimness: float = 1.0 - clampf(energy / e["base"], 0.0, 1.0)
		if not classic:
			lt.color = WARM.lerp(Color(1.0, 0.50, 0.22), dimness * 0.8)            # a bulb on its way out goes orange as it falls
		if is_instance_valid(e["glow"]):
			# the shade glows with its lamp; by day (low energy) it still reads as ON
			e["glow"].modulate.a = clampf(energy / e["base"], 0.0, 1.0)
