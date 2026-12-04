extends Node2D

# THE TITLE'S HANDPRINT DRIPS A LITTLE (owner 2026-12-03: "maybe make the blood drip from the hand too, just to see how it looks, the droplets you made I mean, if we can have one or two of those
# drip a little"). The two drips that hang in free air under the heel (the thumb's three run down behind the lettering, where a falling drop would cross the words) each let a drop swell at
# their foot, release it, and watch it fall a short way and fade - each on its own beat, never together. A child of the title's Logo sprite (scripts/title_screen.gd makes it), so it hides
# with the menu and scales with the picture. docs/logo/README.md "The drips".
#
# WHERE: assets/logo/logo_drips.json, written by tools/art/logo.py from the picture itself - the tip of each red drip, the half-width of its foot and the width of the black outline under it, in
# the pixels of logo_full_dark.png (the same picture as the Logo sprite's texture: setup() refuses a file that describes another size). A drop is drawn like the print it hangs from: its body,
# the pooled darker edge, the lit band, and a black outline (a bit thinner than the hand's: it is a small thing), in the drips' OWN tones (the data file carries them, from tools/art/logo_photo.py),
# into a mip-mapped texture so it stays smooth at the title's 0.185 scale.
# ONE SWITCH: ENABLED (the owner asked for it "just to see how it looks": false and the title is exactly what it was, no node made).

const ENABLED := true
const DATA := "res://assets/logo/logo_drips.json"

const WAIT_MIN := 3.0                    # seconds between one drop letting go and the next beginning to swell
const WAIT_MAX := 7.5
const FIRST_MIN := 0.5                   # the first drop of each, staggered so the two never begin together
const FIRST_SPREAD := 3.5
const GROW := 2.0                        # seconds a drop takes to swell at the foot before it lets go
const FALL := 0.62                       # seconds it falls (accelerating)
const FALL_PX := 190.0                   # how far, in the logo picture's px (about 35 px on the title screen, where the picture is drawn at 0.185)
const DROP_R := 0.8                      # the drop's red radius against the foot's (a drop hanging off a drip is about as wide as the drip)
const RING_SHARE := 0.7                  # its outline against the hand's
const SS := 4                            # sub-samples per axis when the drop is drawn into its texture (the whole set is ~30 ms, once, when the title is built)

var _emitters: Array = []
var _ring := 12.0
# the drop's tones are the DRIPS' own - read from the data file, which tools/art/logo.py writes from tools/art/logo_photo.py (LOOK['drip_colour'], DRIP_EDGE, DRIP_BAND, OUTLINE_RGB), so a drop is the same
# blood as the drip it hangs from whatever the print's look becomes. These are what is used if the file lacks them.
var _body := Color8(128, 17, 24)
var _edge := Color8(66, 7, 13)
var _shine := Color8(176, 36, 32)
var _ink := Color8(0, 0, 0)
var _drop_tex: Dictionary = {}           # radius -> {tex, w, h, top_x, top_y}


## Lay the drips on the title's logo sprite. false (nothing drawn, nothing running) when the data is missing or is not this picture's - a title without drips is still a title.
func setup(logo: Sprite2D) -> bool:
	_emitters.clear()
	set_process(false)
	if logo == null or logo.texture == null:
		return false
	var text := FileAccess.get_file_as_string(DATA)
	var parsed = JSON.parse_string(text) if text != "" else null
	if not (parsed is Dictionary) or not (parsed.get("drips") is Array):
		push_warning("title drips: %s is missing or unreadable - no drips" % DATA)
		return false
	var img: Array = parsed.get("image", [0, 0]) if parsed.get("image") is Array else [0, 0]
	if img.size() != 2 or int(img[0]) != int(logo.texture.get_width()) or int(img[1]) != int(logo.texture.get_height()):
		push_warning("title drips: %s describes a %s picture, the logo is %s - not used" % [DATA, str(img), str(logo.texture.get_size())])
		return false
	_ring = float(parsed.get("ring", 12.0))
	var tones = parsed.get("tones", {})
	if tones is Dictionary:
		_body = _tone(tones, "body", _body)
		_edge = _tone(tones, "edge", _edge)
		_shine = _tone(tones, "band", _shine)
		_ink = _tone(tones, "ink", _ink)
	# logo-picture px -> the sprite's own space (a centred sprite draws its picture from -size / 2)
	position = logo.offset - logo.texture.get_size() * 0.5 if logo.centered else logo.offset
	var i := 0
	for d in parsed["drips"]:
		if not (d is Dictionary) or not (d.has("x") and d.has("y") and d.has("r")):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 7919 + 104729 * i
		var e := {"x": float(d["x"]), "y": float(d["y"]), "r": float(d["r"]), "style": str(d.get("style", "")), "rng": rng, "phase": "wait", "t": 0.0,
			"wait": FIRST_MIN + FIRST_SPREAD * float(i) + rng.randf_range(0.0, 1.0), "drops": 0}
		_emitters.append(e)
		_texture_for(e)
		i += 1
	set_process(not _emitters.is_empty())
	return not _emitters.is_empty()


func _tone(d: Dictionary, key: String, fallback: Color) -> Color:
	var v = d.get(key, null)
	if v is Array and v.size() == 3:
		return Color8(int(v[0]), int(v[1]), int(v[2]))
	return fallback


## The drips (each {x, y, r, style, phase, t, wait, drops, rng}), in the logo picture's px.
func emitters() -> Array:
	return _emitters


## The black outline's width under a drip, in the logo picture's px (from the data file).
func ring() -> float:
	return _ring


## The picture a drip's drop is drawn from (its base level).
func drop_picture(e: Dictionary) -> Image:
	return (_texture_for(e)["tex"] as ImageTexture).get_image()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	step(delta)
	queue_redraw()


## Advance every drip by `delta` seconds: wait -> swell (GROW) -> fall (FALL) -> wait ... (a test drives this directly).
func step(delta: float) -> void:
	for e in _emitters:
		e["t"] = float(e["t"]) + delta
		match str(e["phase"]):
			"wait":
				if float(e["t"]) >= float(e["wait"]):
					e["phase"] = "grow"
					e["t"] = 0.0
			"grow":
				if float(e["t"]) >= GROW:
					e["phase"] = "fall"
					e["t"] = 0.0
			"fall":
				if float(e["t"]) >= FALL:
					e["phase"] = "wait"
					e["t"] = 0.0
					e["wait"] = (e["rng"] as RandomNumberGenerator).randf_range(WAIT_MIN, WAIT_MAX)
					e["drops"] = int(e["drops"]) + 1


func _ease(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## What one drip is showing now: {shown, top (the drop's top point, logo px), sx, sy (its scale), alpha}. The drop hangs from the foot (its top point just inside the black ring under the red tip),
## swells and lengthens, then falls, streaking as it speeds up, and fades over the last of the fall.
func drop_state(e: Dictionary) -> Dictionary:
	var top := Vector2(float(e["x"]), float(e["y"]) + _ring * 0.5)
	match str(e["phase"]):
		"grow":
			var k := _ease(float(e["t"]) / GROW)
			var s := lerpf(0.25, 1.0, k)
			var stretch := 1.0 + 0.35 * k * k
			return {"shown": true, "top": top, "sx": s, "sy": s * stretch, "alpha": 1.0}
		"fall":
			var u := clampf(float(e["t"]) / FALL, 0.0, 1.0)
			var stretch2 := 1.35 + 0.8 * u
			return {"shown": true, "top": top + Vector2(0.0, FALL_PX * u * u), "sx": 1.0 / sqrt(stretch2), "sy": stretch2, "alpha": 1.0 - _ease((u - 0.55) / 0.45)}
	return {"shown": false, "top": top, "sx": 1.0, "sy": 1.0, "alpha": 0.0}


## Where a drop in state `st` is drawn, in the logo picture's px.
func _drop_rect(e: Dictionary, st: Dictionary) -> Rect2:
	var d: Dictionary = _texture_for(e)
	var top: Vector2 = st["top"]
	var sx := float(st["sx"])
	var sy := float(st["sy"])
	return Rect2(Vector2(top.x - float(d["top_x"]) * sx, top.y - float(d["top_y"]) * sy), Vector2(float(d["w"]) * sx, float(d["h"]) * sy))


## Everything the drop of drip `e` ever covers, swelling and falling, in the logo picture's px (a test holds it clear of the lettering and of the menu).
func swept(e: Dictionary) -> Rect2:
	var out := Rect2()
	var first := true
	for phase in ["grow", "fall"]:
		var span: float = GROW if phase == "grow" else FALL
		for i in range(0, 21):
			var probe := {"x": e["x"], "y": e["y"], "r": e["r"], "phase": phase, "t": span * float(i) / 20.0}
			var r := _drop_rect(e, drop_state(probe))
			out = r if first else out.merge(r)
			first = false
	return out


func _draw() -> void:
	for e in _emitters:
		var st := drop_state(e)
		if not bool(st["shown"]) or float(st["alpha"]) <= 0.01:
			continue
		draw_texture_rect(_texture_for(e)["tex"], _drop_rect(e, st), false, Color(1, 1, 1, float(st["alpha"])))


# --- the drop's own picture ------------------------------------------------------------------------------------------------------------------------------------------------

## The shape of a drop: a circle of radius r whose centre is the origin, drawn up into a point `length` above it (a hanging drop). The half-width at height dy (up is negative), -1 outside it.
func _half_width(dy: float, r: float, length: float) -> float:
	if dy >= 0.0:
		return sqrt(maxf(r * r - dy * dy, 0.0)) if dy <= r else -1.0
	if dy >= -length:
		return r * pow(1.0 + dy / length, 1.6)
	return -1.0


## The picture of the drop for a drip whose foot is `e["r"]` wide: {tex (mip-mapped), w, h, top_x, top_y (where its top point is in it)}.
func _texture_for(e: Dictionary) -> Dictionary:
	var r: float = snappedf(float(e["r"]) * DROP_R, 0.1)
	if _drop_tex.has(r):
		return _drop_tex[r]
	var ring := maxf(4.0, _ring * RING_SHARE)
	var length := r * 2.0
	var big_r := r + ring
	var big_len := length + ring * 1.2
	var w := int(ceil(big_r * 2.0)) + 4
	var h := int(ceil(big_len + big_r)) + 4
	var cx := float(w) * 0.5
	var cy := 2.0 + big_len                                                   # the circle's centre; the top point is at (cx, 2)
	var image := Image.create(w, h, true, Image.FORMAT_RGBA8)
	var n := float(SS * SS)
	for py in range(h):
		for px in range(w):
			var acc := Color(0, 0, 0, 0)
			var cover := 0.0
			for sy in range(SS):
				for sx in range(SS):
					var x := float(px) + (float(sx) + 0.5) / float(SS) - cx
					var y := float(py) + (float(sy) + 0.5) / float(SS) - cy
					var outer := _half_width(y, big_r, big_len)
					if outer < 0.0 or absf(x) > outer:
						continue
					var c := _ink
					var inner := _half_width(y, r, length)
					if inner >= 0.0 and absf(x) <= inner:
						var rho: float = sqrt(x * x + y * y) / r if y >= 0.0 else absf(x) / maxf(inner, 0.001)
						c = _body.lerp(_edge, clampf((rho - 0.62) / 0.38, 0.0, 1.0) * 0.9)
						var hx := (x + r * 0.36) / (r * 0.15)
						var hy := (y - r * 0.12) / (r * 0.42)
						if hx * hx + hy * hy < 1.0:
							c = _shine
					acc += Color(c.r, c.g, c.b, 1.0)
					cover += 1.0
			if cover > 0.0:
				image.set_pixel(px, py, Color(acc.r / cover, acc.g / cover, acc.b / cover, cover / n))
	image.generate_mipmaps()
	var d := {"tex": ImageTexture.create_from_image(image), "w": w, "h": h, "top_x": cx, "top_y": 2.0}
	_drop_tex[r] = d
	return d
