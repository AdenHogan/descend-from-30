extends Node2D

## THE FUSE BOX, ALIVE (owner 2026-12-07: "I'm not fond of how fuses look in the fuse box. I'd like them to look more designed and maybe add
## some crackles of electricity to show they are powering things up").
##
## The cabinet, its porcelain bases, clips, busbars and lamp sockets are baked into the maintenance room's art (tools/art/fuse_box.py). This
## node is the LIVE layer on top of it, in that art's local pixels (the room puts it at MAINTENANCE_ART_POS), and every coordinate it uses is
## read from assets/rooms/fuse_box.json, which the same generator writes — nothing is written down twice:
##   - the three CARTRIDGE FUSES (the inventory icon's glass, zig-zag wire and brass caps) once they are fitted: an EMBER while the box
##     stands by (a dull red wire, a faint warm glow), WHITE-HOT once the lift is powered (the glass warm, a bloom laid on additively);
##   - three PILOT LAMPS: dark, amber (a fuse is in), green (live — they come on left to right when the power does);
##   - the ELECTRICITY: arcs along the glass, hops from a clip to the busbar, crackles running along the bar, and sparks that spit and fall.
##     It is drawn here pixel by pixel in the room's own pixels, a different bolt every few hundredths of a second — a baked frame could not
##     do that. Nothing crackles until the box is live, apart from the burst when a fuse is pushed home;
##   - a warm PointLight2D (it stands by / it is live) and a cool one that flashes with the arcs; a hum while live; a zap when a fuse seats,
##     a rising whine + a relay clunk when the power comes on, a snap for every strike (tools/gen_fuse_audio.py).
##
## THE POWER-ON, in order: each fuse is pushed home (a thunk, a flash, sparks) — if several go in at once they go one after the other — then
## the SURGE (about 1.5 s): arcs run along all three fuses and the busbar, sparks spit, the light flares, the lamps go green left to right,
## then the hum settles and an arc strikes now and then (one slot at random every second or two). When the surge is over it emits `powered_up`:
## the room rings the lift's bell there, so the lift announces itself once the box has settled and not on top of the whine.
##
## REDUCE FLASHING (`SettingsManager.reduce_flashing`, an accessibility need): no white flash, the light flare is a third as strong and
## does not strobe, the warm light does not shimmer, strikes come half as often and last longer — a steady glow with the odd slow arc.
##
## It is driven by `set_state(fitted, powered, animate)` (the room calls it) and advanced by `advance(delta)` (`_process` calls that, so a test
## can step the clock itself). No timers, no coroutines: a fire-and-forget delay would leak when the room is freed mid-wait.

## Emitted once when a power-on has FINISHED (the surge is over, the lamps are green): the room rings the lift's bell here, so the lift announces itself
## once the box has settled and not on top of the whine. Never emitted by a state the room sets without animating (a room built already powered).
signal powered_up

const DATA_PATH := "res://assets/rooms/fuse_box.json"
const SHEET_PATH := "res://assets/rooms/fuse_box_fx.png"
const FLOOR_LIGHTING := preload("res://scripts/floor_lighting.gd")
const SND_SEAT := preload("res://assets/audio/room/fuse_seat.wav")
const SND_SURGE := preload("res://assets/audio/room/fuse_surge.wav")
const SND_HUM := preload("res://assets/audio/room/fuse_hum.wav")
const SND_CRACKLE: Array = [
	preload("res://assets/audio/room/fuse_crackle_0.wav"),
	preload("res://assets/audio/room/fuse_crackle_1.wav"),
	preload("res://assets/audio/room/fuse_crackle_2.wav"),
]

const SURGE_TIME := 1.5                      # seconds of arcing when the power comes on
const SEAT_GAP := 0.2                        # when several fuses go in at once, one after another this far apart
const SEAT_ARC := 0.22                       # the arc along a fuse as it seats
const SEAT_FLASH := 0.11                     # how long a freshly seated fuse is white
const REROLL := 0.045                        # a bolt keeps its shape this long, then jumps to a new one
const IDLE_GAP := Vector2(0.9, 3.4)          # seconds between one live slot's strikes
const ARC_LIFE := Vector2(0.09, 0.26)
const MAX_ARCS := 7
const MAX_SPARKS := 40
const MAX_SOUNDS := 6
const GRAVITY := 150.0                       # px/s^2, the sparks (art px)
const HOT_PERIOD := Vector2(0.05, 0.12)      # how long one white-hot frame holds
const EMBER_PERIOD := Vector2(0.35, 0.9)

const ARC_CORE := Color(1.0, 1.0, 1.0)
const ARC_MID := Color(0.76, 0.93, 1.0)
const ARC_EDGE := Color(0.32, 0.62, 1.0, 0.65)
const SPARK_COLS: Array = [Color(1.0, 0.97, 0.82), Color(1.0, 0.82, 0.38), Color(1.0, 0.52, 0.2), Color(0.62, 0.24, 0.14)]
const WARM := Color(1.0, 0.7, 0.4)
const COOL := Color(0.62, 0.8, 1.0)

static var _cache: Dictionary = {}

var fitted: int = 0                          # how many fuses are in (the logical state the room last gave)
var powered: bool = false
var stats := {"arcs": 0, "sparks": 0, "seats": 0, "surges": 0, "sounds": 0}   # what has happened, for the tests

var _g: Dictionary = {}
var _tex: Dictionary = {}                    # frame name -> AtlasTexture
var _fuse: Array = []                        # per slot, the Sprite2D nodes
var _bloom: Array = []
var _lamp: Array = []
var _seated: Array = []                      # per slot: is the fuse showing (its seat event has played)
var _seat_left: Array = []                   # per slot: seconds of white flash left
var _clock: Array = []                       # per slot: seconds until the white-hot / ember frame changes
var _idx: Array = []                         # per slot: which of that frame set is showing
var _next_strike: Array = []                 # per slot: seconds until the next idle strike
var _live: bool = false                      # the lift is powered and the surge has begun (the lamps' ripple, the hum, the strikes)
var _events: Array = []                      # [{"at": seconds from now, "kind": "seat"|"surge", "slot": i}]
var _surge_t: float = -1.0                   # seconds into the surge; < 0 = not surging
var _surge_feed: float = 0.0
var _arcs: Array = []                        # [{"kind", "slot", "left", "roll", "pts": PackedVector2Array}]
var _sparks: Array = []                      # [{"p": Vector2, "v": Vector2, "age": float, "life": float}]
var _flash: float = 0.0
var _t: float = 0.0
var _rng := RandomNumberGenerator.new()
var _layer: Node2D = null
var _light: PointLight2D = null
var _arc_light: PointLight2D = null
var _hum: AudioStreamPlayer2D = null
var _sounds: Array = []                      # [{"node": AudioStreamPlayer2D, "until": float}]
var _snap_gap: float = 0.0
var _centre: Vector2 = Vector2.ZERO


## The numbers the generator wrote (tools/art/fuse_box.py), read once. {} if the file is missing.
static func geometry() -> Dictionary:
	if _cache.is_empty():
		var f := FileAccess.open(DATA_PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_cache = parsed
	return _cache


func slot_count() -> int:
	return _fuse.size()


## Builds the nodes. False (and nothing built) if the generator's files are not there, so the room can fall back to plain slots.
func setup(seed_value: int = 0) -> bool:
	_g = geometry()
	var sheet = load(SHEET_PATH)
	if _g.is_empty() or not (sheet is Texture2D) or not _g.has("slots") or not _g.has("frames"):
		return false
	_rng.seed = hash("fusebox" + str(seed_value))
	var frames: Dictionary = _g["frames"]
	for k in frames.keys():
		var r: Array = frames[k]
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
		_tex[str(k)] = at
	var bx: Array = _g["box"]
	_centre = Vector2((float(bx[0]) + float(bx[2])) * 0.5, (float(bx[1]) + float(bx[3])) * 0.5)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for s in _g["slots"]:
		var fuse := _sprite("fuse_cold", Vector2(float(s["fuse"][0]), float(s["fuse"][1])))
		var bloom := _sprite("bloom_ember", Vector2(float(s["fuse"][0]), float(s["fuse"][1])))
		bloom.material = add
		var lamp := _sprite("lamp_off", Vector2(float(s["lamp"][0]), float(s["lamp"][1])))
		fuse.visible = false
		bloom.visible = false
		_fuse.append(fuse)
		_bloom.append(bloom)
		_lamp.append(lamp)
		_seated.append(false)
		_seat_left.append(0.0)
		_clock.append(0.0)
		_idx.append(0)
		_next_strike.append(_rng.randf_range(IDLE_GAP.x, IDLE_GAP.y))
	_layer = Node2D.new()
	_layer.name = "Electricity"
	add_child(_layer)                                    # last: drawn over the fuses
	_layer.draw.connect(_draw_electricity)
	_light = PointLight2D.new()
	_light.texture = FLOOR_LIGHTING.light_texture()
	_light.color = WARM
	_light.energy = 0.0
	_light.texture_scale = 0.62
	_light.position = _centre
	add_child(_light)
	_arc_light = PointLight2D.new()
	_arc_light.texture = FLOOR_LIGHTING.light_texture()
	_arc_light.color = COOL
	_arc_light.energy = 0.0
	_arc_light.texture_scale = 0.5
	_arc_light.position = _centre
	add_child(_arc_light)
	var hum_stream: AudioStreamWAV = (SND_HUM as AudioStreamWAV).duplicate()
	hum_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum_stream.loop_begin = 0
	hum_stream.loop_end = int(hum_stream.get_length() * float(hum_stream.mix_rate))
	_hum = AudioStreamPlayer2D.new()
	_hum.stream = hum_stream
	_hum.volume_db = -22.0
	_hum.max_distance = 330.0
	_hum.position = _centre
	add_child(_hum)
	set_process(true)
	return true


func _sprite(frame: String, pos: Vector2) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.centered = false
	sp.texture = _tex[frame]
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.position = pos
	add_child(sp)
	return sp


# --- state -------------------------------------------------------------------------------------------------------------------
## `fuses` fitted (0..3), the lift `powered` or not. `animate` plays what changed (a fuse pushed home, the power coming on); false jumps straight to
## the settled picture with no burst (the room has just been built).
func set_state(fuses: int, is_powered: bool, animate: bool = true) -> void:
	if _fuse.is_empty():
		return
	var n: int = _fuse.size()
	var was: int = fitted
	var was_powered: bool = powered
	fitted = n if is_powered else clampi(fuses, 0, n)
	powered = is_powered
	if not animate:
		_events.clear()
		_arcs.clear()
		_sparks.clear()
		_surge_t = -1.0
		_flash = 0.0
		for i in range(n):
			_seated[i] = i < fitted
			_seat_left[i] = 0.0
		_live = powered
		_apply_hum()
		return
	if fitted < was:                                      # fuses taken out (a test, a reset): they simply go
		for i in range(fitted, n):
			_seated[i] = false
		if not powered:
			_live = false
			_surge_t = -1.0
	var delay := 0.0
	for i in range(was, fitted):
		_events.append({"at": delay, "kind": "seat", "slot": i})
		delay += SEAT_GAP
	if powered and not was_powered:
		_events.append({"at": maxf(0.0, delay - SEAT_GAP) + 0.12, "kind": "surge", "slot": -1})
	_apply_hum()


func is_slot_seated(i: int) -> bool:
	return i >= 0 and i < _seated.size() and bool(_seated[i])


func is_live() -> bool:
	return _live


func is_surging() -> bool:
	return _surge_t >= 0.0


func active_arcs() -> int:
	return _arcs.size()


func spark_count() -> int:
	return _sparks.size()


func pending_events() -> int:
	return _events.size()


## The pixels every live bolt covers right now (art px), for the tests to hold inside the recess.
func arc_pixels() -> Array:
	var out: Array = []
	for a in _arcs:
		for p in (a["pts"] as PackedVector2Array):
			out.append(p)
	return out


func spark_positions() -> Array:
	var out: Array = []
	for sp in _sparks:
		out.append(sp["p"])
	return out


## "off" / "amber" / "green": what slot i's pilot lamp shows now (they go green left to right as the surge runs).
func lamp_kind(i: int) -> String:
	if not is_slot_seated(i):
		return "off"
	if _live and (_surge_t < 0.0 or _surge_t >= 0.3 + 0.26 * float(i)):
		return "green"
	return "amber"


## The name of the frame slot i's fuse shows ("" when it is empty).
func fuse_frame_name(i: int) -> String:
	if not is_slot_seated(i):
		return ""
	if _seat_left[i] > 0.0 and not _calm():
		return "fuse_flash"
	if _live:
		return "fuse_hot_%d" % int(_idx[i])
	return "fuse_ember_%d" % (int(_idx[i]) % 2)


func light_energy() -> float:
	return _light.energy if _light != null else 0.0


func arc_light_energy() -> float:
	return _arc_light.energy if _arc_light != null else 0.0


func _calm() -> bool:
	return SettingsManager.reduce_flashing


func _process(delta: float) -> void:
	advance(delta)


## One tick of the clock (the room's frame calls this; a test calls it to step the box deterministically).
func advance(delta: float) -> void:
	if _fuse.is_empty():
		return
	_t += delta
	var calm := _calm()
	_snap_gap = maxf(0.0, _snap_gap - delta)
	_flash = maxf(0.0, _flash - delta * (3.0 if calm else 5.0))
	# 1. the events (a fuse seats, the power comes on)
	var keep: Array = []
	for e in _events:
		e["at"] = float(e["at"]) - delta
		if float(e["at"]) <= 0.0:
			if str(e["kind"]) == "seat":
				_on_seat(int(e["slot"]))
			else:
				_begin_surge()
		else:
			keep.append(e)
	_events = keep
	# 2. the surge, then the live idle
	if _surge_t >= 0.0:
		_surge_t += delta
		_feed_surge(delta, calm)
		if _surge_t >= SURGE_TIME:
			_surge_t = -1.0
			powered_up.emit()
	elif _live:
		for i in range(_fuse.size()):
			if not bool(_seated[i]):
				continue
			_next_strike[i] = float(_next_strike[i]) - delta
			if float(_next_strike[i]) <= 0.0:
				var life := _rng.randf_range(ARC_LIFE.x, ARC_LIFE.y) * (1.7 if calm else 1.0)
				_strike(i, _pick_kind(), life, 0.55 if calm else 1.0)
				_next_strike[i] = _rng.randf_range(IDLE_GAP.x, IDLE_GAP.y) * (2.0 if calm else 1.0)
	# 3. the bolts keep their shape for a few frames, then jump to a new one; they die
	var live_arcs: Array = []
	for a in _arcs:
		a["left"] = float(a["left"]) - delta
		if float(a["left"]) <= 0.0:
			continue
		a["roll"] = float(a["roll"]) - delta
		if float(a["roll"]) <= 0.0:
			a["roll"] = REROLL * (2.2 if calm else 1.0)
			a["pts"] = _roll_path(str(a["kind"]), int(a["slot"]))
		live_arcs.append(a)
	_arcs = live_arcs
	# 4. sparks
	var ox: Array = _g["opening"]
	var live_sparks: Array = []
	for sp in _sparks:
		sp["age"] = float(sp["age"]) + delta
		if float(sp["age"]) >= float(sp["life"]):
			continue
		var v: Vector2 = sp["v"]
		v.y += GRAVITY * delta
		sp["v"] = v
		var p: Vector2 = sp["p"] + v * delta
		sp["p"] = p
		if p.x < float(ox[0]) + 1.0 or p.x > float(ox[2]) - 1.0 or p.y > float(ox[3]) - 1.0 or p.y < float(ox[1]) + 2.0:
			continue                                      # it hit the lip of the recess
		live_sparks.append(sp)
	_sparks = live_sparks
	# 5. what each slot shows
	for i in range(_fuse.size()):
		_show_slot(i, delta)
	# 6. the lights
	_update_lights(calm)
	# 7. the sounds that have run their length
	var live_sounds: Array = []
	for s in _sounds:
		if float(s["until"]) <= _t:
			if is_instance_valid(s["node"]):
				(s["node"] as Node).queue_free()
		else:
			live_sounds.append(s)
	_sounds = live_sounds
	if _layer != null:
		_layer.queue_redraw()


func _on_seat(i: int) -> void:
	if i < 0 or i >= _seated.size():
		return
	_seated[i] = true
	_seat_left[i] = SEAT_FLASH
	stats["seats"] = int(stats["seats"]) + 1
	_strike(i, "glass", SEAT_ARC, 1.0)
	var s: Dictionary = _g["slots"][i]
	_emit(Vector2(float(s["clip_top"][0]), float(s["clip_top"][1])), 4, true)
	_emit(Vector2(float(s["clip_bot"][0]), float(s["clip_bot"][1])), 3, false)
	_flash = maxf(_flash, 0.9)
	_play(SND_SEAT, -8.0, _rng.randf_range(0.95, 1.05))
	_apply_hum()


func _begin_surge() -> void:
	_live = true
	_surge_t = 0.0
	_surge_feed = 0.0
	stats["surges"] = int(stats["surges"]) + 1
	_flash = 1.0
	_play(SND_SURGE, -6.0)
	for i in range(_fuse.size()):
		_next_strike[i] = _rng.randf_range(IDLE_GAP.x, IDLE_GAP.y)
	_apply_hum()


## During the surge: every fuse keeps an arc along it, the busbar crackles, sparks spit.
func _feed_surge(delta: float, calm: bool) -> void:
	var life_mul := 1.7 if calm else 1.0
	var cap := 3 if calm else MAX_ARCS
	for i in range(_fuse.size()):
		if not bool(_seated[i]) or _arcs.size() >= cap:
			continue
		var has_glass := false
		for a in _arcs:
			if int(a["slot"]) == i and str(a["kind"]) == "glass":
				has_glass = true
		if not has_glass and _rng.randf() < (0.5 if calm else 0.9):
			_strike(i, "glass", _rng.randf_range(0.08, 0.2) * life_mul, 0.0)
	_surge_feed -= delta
	if _surge_feed <= 0.0:
		_surge_feed = (0.22 if calm else 0.09)
		var i := _rng.randi_range(0, _fuse.size() - 1)
		if _arcs.size() < cap:
			_strike(i, "bus" if _rng.randf() < 0.55 else "hop", _rng.randf_range(0.08, 0.18) * life_mul, 1.0)
		_flash = maxf(_flash, _rng.randf_range(0.4, 1.0))


func _pick_kind() -> String:
	var r := _rng.randf()
	if r < 0.5:
		return "glass"
	if r < 0.78:
		return "bus"
	return "hop"


## An arc strikes at slot i: of `kind` ("glass" along the fuse, "hop" from the busbar to its clip, "bus" along the bar), living `life` seconds.
## `fx` scales the sparks and the sound (0 = a quiet one, part of a continuous run).
func _strike(i: int, kind: String, life: float, fx: float) -> void:
	if _arcs.size() >= MAX_ARCS:
		return
	_arcs.append({"kind": kind, "slot": i, "left": life, "roll": REROLL, "pts": _roll_path(kind, i)})
	stats["arcs"] = int(stats["arcs"]) + 1
	if fx <= 0.0:
		return
	var s: Dictionary = _g["slots"][i]
	var at := Vector2(float(s["clip_top"][0]), float(s["clip_top"][1]))
	if kind == "bus":
		at = Vector2(float(s["bus_top"][0]), float(s["bus_top"][1]) - 1.0)
	if _rng.randf() < 0.6 * fx:
		_emit(at, _rng.randi_range(2, 4), true)
	_flash = maxf(_flash, 0.5 * fx)
	if _snap_gap <= 0.0 and fx >= 1.0:
		_snap_gap = 0.14
		_play(SND_CRACKLE[_rng.randi_range(0, SND_CRACKLE.size() - 1)], -10.0, _rng.randf_range(0.9, 1.12))


## A new jagged path (art px, whole pixels) for an arc of `kind` at slot i.
func _roll_path(kind: String, i: int) -> PackedVector2Array:
	var s: Dictionary = _g["slots"][i]
	var cx: float = float(s["cx"])
	var pts := PackedVector2Array()
	if kind == "glass":
		var g: Array = s["glass"]
		var x: float = cx + float(_rng.randi_range(-1, 1))
		for y in range(int(g[1]), int(g[2]) + 1):
			x = clampf(x + float(_rng.randi_range(-1, 1)), cx - 2.0, cx + 2.0)
			pts.append(Vector2(x, float(y)))
	elif kind == "hop":
		# from the busbar down to the clip, or across to the next clip's busbar
		var bus: Array = s["bus_top"]
		var clip: Array = s["clip_top"]
		var x0: float = float(bus[0]) + float(_rng.randi_range(-5, 5))
		var y: float = float(bus[1])
		var x: float = x0
		var y1: float = float(clip[1])
		while y <= y1:
			pts.append(Vector2(x, y))
			x += float(_rng.randi_range(-1, 1))
			x = clampf(x, float(clip[0]) - 5.0, float(clip[0]) + 5.0)
			y += 1.0
		pts.append(Vector2(float(clip[0]) + float(_rng.randi_range(-3, 3)), y1))
	else:
		var bus_row: Array = _g["bus_top"]
		var xa: float = float(s["bus_top"][0])
		var dir: float = 1.0 if (xa < float(bus_row[1]) - 8.0 and (_rng.randf() < 0.5 or xa <= float(bus_row[0]) + 6.0)) else -1.0
		var span: int = _rng.randi_range(6, 13)
		var y: float = float(bus_row[2]) - 1.0
		for k in range(span + 1):
			var x: float = clampf(xa + dir * float(k), float(bus_row[0]), float(bus_row[1]))
			y = clampf(y + float(_rng.randi_range(-1, 1)), float(bus_row[2]) - 3.0, float(bus_row[2]) - 1.0)
			pts.append(Vector2(x, y))
	return pts


## `count` sparks from `at`, spat upward (or down).
func _emit(at: Vector2, count: int, upward: bool) -> void:
	for k in range(count):
		if _sparks.size() >= MAX_SPARKS:
			return
		var ang: float = _rng.randf_range(-0.9, 0.9)
		var spd: float = _rng.randf_range(28.0, 75.0)
		var v := Vector2(sin(ang) * spd, -cos(ang) * spd * (1.0 if upward else -0.25))
		_sparks.append({"p": at, "v": v, "age": 0.0, "life": _rng.randf_range(0.28, 0.55)})
		stats["sparks"] = int(stats["sparks"]) + 1


func _show_slot(i: int, delta: float) -> void:
	var seated: bool = bool(_seated[i])
	var fuse: Sprite2D = _fuse[i]
	var bloom: Sprite2D = _bloom[i]
	var lamp: Sprite2D = _lamp[i]
	fuse.visible = seated
	bloom.visible = seated
	lamp.texture = _tex["lamp_" + lamp_kind(i)]
	if not seated:
		return
	_seat_left[i] = maxf(0.0, float(_seat_left[i]) - delta)
	_clock[i] = float(_clock[i]) - delta
	if float(_clock[i]) <= 0.0:
		if _live:
			_clock[i] = _rng.randf_range(HOT_PERIOD.x, HOT_PERIOD.y)
			_idx[i] = (int(_idx[i]) + _rng.randi_range(1, 2)) % 3
		else:
			_clock[i] = _rng.randf_range(EMBER_PERIOD.x, EMBER_PERIOD.y)
			_idx[i] = (int(_idx[i]) + 1) % 2
	var frame := fuse_frame_name(i)
	fuse.texture = _tex[frame]
	fuse.self_modulate = Color(1.7, 1.7, 1.7) if frame == "fuse_flash" else Color.WHITE
	bloom.texture = _tex["bloom_hot" if _live else "bloom_ember"]
	var pulse := 1.0
	if _live and not _calm():
		pulse = 0.8 + 0.2 * sin(_t * 17.0 + float(i) * 2.1)
	if _surge_t >= 0.0 and not _calm():
		pulse = 1.0 + 0.4 * (1.0 - _surge_t / SURGE_TIME)
	bloom.self_modulate = Color(pulse, pulse, pulse, 1.0)


func _update_lights(calm: bool) -> void:
	var seated := 0
	for b in _seated:
		if bool(b):
			seated += 1
	var warm := 0.0
	if _live:
		warm = 0.55
		if not calm:
			warm += 0.07 * sin(_t * 23.0) + 0.04 * sin(_t * 9.0 + 1.3)
		if _surge_t >= 0.0:
			warm += 0.5 * (1.0 - _surge_t / SURGE_TIME) * (0.35 if calm else 1.0)
	elif seated > 0:
		warm = 0.08 + 0.06 * float(seated)
	_light.energy = maxf(0.0, warm)
	_light.visible = _light.energy > 0.01
	_arc_light.energy = _flash * (0.3 if calm else 0.9)
	_arc_light.visible = _arc_light.energy > 0.01


func _apply_hum() -> void:
	if _hum == null or not _hum.is_inside_tree():
		return
	if _live and not _hum.playing:
		_hum.play(_rng.randf() * 1.5)
	elif not _live and _hum.playing:
		_hum.stop()


func _play(stream: AudioStream, volume_db: float, pitch: float = 1.0) -> void:
	if _sounds.size() >= MAX_SOUNDS or not is_inside_tree():
		return
	var p := AudioStreamPlayer2D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.max_distance = 420.0
	p.position = _centre
	add_child(p)
	p.play()
	_sounds.append({"node": p, "until": _t + stream.get_length() / maxf(0.1, pitch) + 0.1})
	stats["sounds"] = int(stats["sounds"]) + 1


# --- drawing -----------------------------------------------------------------------------------------------------------------
func _px(p: Vector2, col: Color) -> void:
	_layer.draw_rect(Rect2(p.floor(), Vector2.ONE), col)


func _draw_electricity() -> void:
	var calm := _calm()
	var fade := 0.7 if calm else 1.0
	for a in _arcs:                                       # glow first (a pixel off the bolt, every other one), then the bolt, then its white core
		var pts: PackedVector2Array = a["pts"]
		for k in range(0, pts.size(), 2):
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(0, 1)]:
				_px(pts[k] + d, Color(ARC_EDGE.r, ARC_EDGE.g, ARC_EDGE.b, ARC_EDGE.a * fade))
		for p in pts:
			_px(p, Color(ARC_MID.r, ARC_MID.g, ARC_MID.b, fade))
		for k in range(0, pts.size(), 2):
			_px(pts[k], Color(ARC_CORE.r, ARC_CORE.g, ARC_CORE.b, fade))
	for sp in _sparks:
		var u: float = float(sp["age"]) / float(sp["life"])
		var col: Color = SPARK_COLS[mini(int(u * float(SPARK_COLS.size())), SPARK_COLS.size() - 1)]
		_px(sp["p"], Color(col.r, col.g, col.b, 1.0 - u * 0.4))
