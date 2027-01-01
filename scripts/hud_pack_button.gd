extends Control

# The BACKPACK button (docs/BACKPACK.md): the pixel RUCKSACK from PackArt (shared with the floor prop). Click it (or press
# the pack key, default B) and the character kneels to open it. Hover lifts + lights it; while the pack
# is open the bag itself stands open, its lid thrown back (SHEET: tools/art/backpack_open.py, drawn on from PackArt). In
# whole "art pixels" of PX screen px so it stays crisp. The only clickable thing here is this button —
# everything else in the strip keeps ignoring the mouse (click-to-move).

signal pressed

const PX := 4.0
## The bag opening: columns = the opening, rows = nothing in it / something in it.
const SHEET := preload("res://assets/ui/backpack_open.png")
const CELL := Vector2i(16, 26)
const FRAMES := 7
const OPEN_TIME := 0.42                 # as long as the character takes to kneel to it (player.gd PACK_KNEEL_TIME)
const SHUT_TIME := 0.24
const AMBER := Color(0.89, 0.647, 0.247, 1.0)

var hovered: bool = false
var is_pack_open: bool = false          # set by the HUD each frame from the player's pack phase
var key_text: String = "B"
var opened: float = 0.0                 # 0 shut .. 1 open
var _t: float = 0.0
## Extra hit area added to the RIGHT and BELOW (the avatar and what is in hand are on its other side) under a touchscreen (owner round 37: "some feel too small especially for larger fingers") — the
## art stays where it is, the Control just grows.
const TOUCH_PAD := Vector2(28.0, 20.0)
var pad: Vector2 = Vector2.ZERO


## Grow (or shrink back) the hit area for touch. The drawn pack doesn't move.
func set_touch_pad(on: bool) -> void:
	var want: Vector2 = TOUCH_PAD if on else Vector2.ZERO
	if want == pad:
		return
	pad = want
	custom_minimum_size = Vector2(64, 96) + pad
	size = Vector2(64, 96) + pad
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(64, 96)
	size = Vector2(64, 96)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_entered.connect(func() -> void:
		hovered = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		hovered = false
		queue_redraw())


func _process(delta: float) -> void:
	_t += delta
	var was: float = opened
	opened = move_toward(opened, 1.0 if is_pack_open else 0.0, delta / (OPEN_TIME if is_pack_open else SHUT_TIME))
	if hovered or is_pack_open or opened != was:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
		accept_event()


## Which picture of the opening shows now.
func frame() -> int:
	return clampi(floori(opened * (FRAMES - 1) + 0.001), 0, FRAMES - 1)


func _has_things() -> bool:
	return WorldState.inventory.any(func(i): return i != null)


func _draw() -> void:
	var lift: float = (sin(_t * 5.0) * 0.5 + 0.5) * 2.0 if hovered else 0.0      # a small bob on hover
	var w: float = PackArt.W * PX
	var h: float = PackArt.H * PX
	var oy: float = -lift
	var ox: float = 0.0
	# a floor shadow so it sits rather than floats
	draw_rect(Rect2(Vector2(ox + 6, h - 2), Vector2(w - 12, 5)), Color(0, 0, 0, 0.35))
	var tint: Color = Color(1.12, 1.06, 0.94) if (hovered or is_pack_open) else Color(1, 1, 1)
	var up: float = (CELL.y - PackArt.H) * PX           # (the lid swings up past the top of the shut bag)
	draw_texture_rect_region(SHEET, Rect2(Vector2(ox, oy - up), Vector2(CELL) * PX), Rect2(Vector2(frame() * CELL.x, CELL.y if _has_things() else 0), CELL), tint)
	if pad != Vector2.ZERO:
		return                                     # a touchscreen: there is no key to name
	# the key hint under it
	var font: Font = get_theme_default_font()
	var col: Color = AMBER if (hovered or is_pack_open) else Color(0.64, 0.61, 0.53)
	var y: float = h + 15.0
	draw_string_outline(font, Vector2(ox, y), "[%s]" % key_text, HORIZONTAL_ALIGNMENT_CENTER, w, MenuLook.SMALL, 4, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(ox, y), "[%s]" % key_text, HORIZONTAL_ALIGNMENT_CENTER, w, MenuLook.SMALL, col)
