class_name HouseDetail
extends RefCounted

## The words of a HouseLook page (the merchant's, the workbench's), in ONE place under the pictures: the name of the thing you are on, what a press would do at its right, what it is, and a line of notes when there is room.

var head: Label = null
var verb: Label = null
var words: Label = null
var line: Control = null
var told: Dictionary = {}                  # {title, item_id, notes: [[words, colour]]}
var _x := 0.0
var _w := 0.0


func _init(page: Control, x: float, w: float) -> void:
	_x = x
	_w = w
	head = HouseLook.label("", HouseLook.WORD)
	head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	verb = HouseLook.label("", HouseLook.WORD, HouseLook.SALMON)
	verb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words = HouseLook.label("", HouseLook.TEXT, HouseLook.SOFT, w)
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line = Control.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(func(): HouseDetail.write_notes(line, Vector2(0, 21), told.get("notes", []), _w))
	for c in [head, verb, words, line]:
		page.add_child(c)


func clear() -> void:
	tell("", "", [])


func tell(title: String, about: String, notes: Array = [], does: String = "", ink: Color = HouseLook.SALMON) -> void:
	told = {"title": title, "notes": notes}
	head.text = title
	words.text = about
	verb.text = does
	verb.add_theme_color_override("font_color", ink)
	line.queue_redraw()


func show(on: bool) -> void:
	for c in [head, verb, words, line]:
		c.visible = on


## From `y` down to `foot`. Says where the words end.
func place(y: float, foot: float) -> float:
	var px := HouseLook.WORD if HouseLook.wide(head.text + "  " + verb.text, HouseLook.WORD) <= _w else HouseLook.TEXT      # (a long name is smaller, never cut)
	var does := HouseLook.wide(verb.text, px)
	var room := _w - (does + 24.0 if does > 0.0 else 0.0)
	for l in [head, verb]:
		l.add_theme_font_size_override("font_size", px)
	head.position = Vector2(_x, y)
	head.size = Vector2(room, 44)
	verb.position = Vector2(_x + _w - does, y)
	verb.size = Vector2(does, 44)
	var n := HouseLook.lines_of(words.text, _w) if words.text != "" else 0
	words.position = Vector2(_x, y + 42.0)
	words.max_lines_visible = clampi(int((foot + 8.0 - y - 42.0) / HouseLook.LINE), 1, maxi(1, n))
	words.size = Vector2(_w, HouseLook.LINE * words.max_lines_visible + 9.0)
	var end: float = y + 42.0 + HouseLook.LINE * float(mini(n, words.max_lines_visible))
	line.position = Vector2(_x, end)
	line.size = Vector2(_w, HouseLook.LINE)
	line.visible = head.visible and not told.get("notes", []).is_empty() and end + HouseLook.LINE <= foot + 2.0
	return end + (HouseLook.LINE if line.visible else 0.0)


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
