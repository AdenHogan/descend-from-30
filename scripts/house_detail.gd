class_name HouseDetail
extends RefCounted

## The foot of a HouseLook page (the merchant's, the workbench's): the thing you are on, at twice its size, with what it is beside it and a line of notes under that.
## Two controls on the page (`words`, `pic`), laid by `place`: a long list leaves the picture no room, and then only the words stand there.

const BIG := 112.0

var words: Label = null
var pic: Control = null
var told: Dictionary = {}                  # {item_id, notes: [[words, colour]]}
var _x := 0.0
var _w := 0.0


func _init(page: Control, x: float, w: float) -> void:
	_x = x
	_w = w
	words = HouseLook.label("", HouseLook.TEXT, HouseLook.CHALK, w)
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	page.add_child(words)
	pic = Control.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.draw.connect(_draw_pic)
	page.add_child(pic)


func clear() -> void:
	told = {}
	words.text = ""
	pic.queue_redraw()


func tell(item_id: String, notes: Array) -> void:
	told = {"item_id": item_id, "notes": notes}
	words.text = String(ItemData.get_item(item_id).get("description", ""))


func show(on: bool) -> void:
	words.visible = on
	pic.visible = on


## Between `y` and `foot`. The picture is never there at the price of the words.
func place(y: float, foot: float) -> void:
	var notes: float = HouseLook.LINE if not told.get("notes", []).is_empty() else 0.0
	var big := foot - y >= BIG + 12.0
	if big:
		_size(_w - BIG - 24.0)
		big = y + 10.0 + _tall() + notes <= foot
	if not big:
		_size(_w)
	var down := 10.0 if big else 0.0
	var lines: int = clampi(int((foot - y - down) / HouseLook.LINE), 1, 6)
	words.max_lines_visible = lines
	words.position = Vector2(_x + (BIG + 24.0 if big else 0.0), y + down)
	words.size.y = HouseLook.LINE * lines + 9.0
	pic.position = Vector2(_x, y)
	pic.size = Vector2(_w, BIG)
	pic.set_meta("big", big)
	pic.set_meta("notes_at", down + _tall() + 27.0 if y + down + _tall() + notes <= foot + 2.0 else -1.0)
	pic.queue_redraw()


func _size(wide: float) -> void:
	words.max_lines_visible = -1
	words.custom_minimum_size.x = wide
	words.size = Vector2(wide, 0)


func _tall() -> float:
	return HouseLook.LINE * float(words.get_line_count())


func _draw_pic() -> void:
	if not told.has("item_id"):
		return
	if pic.get_meta("big", false):
		Lamp.thing(pic, ItemData.get_texture(told["item_id"]), Vector2(BIG, BIG) * 0.5, BIG, Color.WHITE)
	var y: float = pic.get_meta("notes_at", -1.0)
	if y >= 0.0:
		write_notes(pic, Vector2(words.position.x - _x, y), told["notes"], _w)


## Notes [[words, colour]] on one line, as many as fit before `right`.
static func write_notes(ci: CanvasItem, at: Vector2, notes: Array, right: float) -> void:
	for n in notes:
		if at.x + HouseLook.wide(n[0]) > right:
			return
		HouseLook.write(ci, at, n[0], n[1])
		at.x += HouseLook.wide(n[0]) + 24.0


## A weapon (as made when `inst` is null) against the one in your hand, better in mint and worse in coral; with nothing to set it against, its first numbers. [] for anything else.
static func weapon_notes(item_id: String, inst = null) -> Array:
	var it = inst
	if it == null:
		it = ItemInstance.new()
		it.setup(item_id)
	var out: Array = []
	var held = ItemCompare.held_weapon()
	var card: Dictionary = ItemCompare.card(it, held)
	for r in card.get("rows", []):
		if String(card["vs"]) == "" or it == held:
			if out.size() < 2:
				out.append(["%s %s" % [r["label"], r["text"]], HouseLook.SAGE])
		elif int(r["tone"]) != 0:
			out.append(["%s %s" % [r["label"], String(r["delta"]).get_slice(" ", 1)], HouseLook.MINT if int(r["tone"]) > 0 else HouseLook.CORAL])
	return out
