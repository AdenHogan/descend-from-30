class_name KeyLabel
extends Label

## A Label whose "[E]" is drawn as a key, like a prompt at a door (prompt_line.gd). The text stays the Label's own; only how it is painted differs. One prompt a line.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_color_override("font_color", Color(0, 0, 0, 0))
	add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	add_theme_constant_override("line_spacing", 6)


func _draw() -> void:
	var rows: PackedStringArray = text.split("\n")
	var h: float = size.y / float(rows.size())
	for i in rows.size():
		HUD.PromptLine.paint(self, get_theme_default_font(), plain(rows[i]), 0.0, h * (float(i) + 0.5))


## The words in sentence case, as everywhere else ("[E]  TAKE" is drawn "[E]  Take"); the key keeps its own.
static func plain(row: String) -> String:
	var at: int = row.rfind("]") + 1
	return row.substr(0, at) + row.substr(at, row.length() - at - row.substr(at).strip_edges().length()) + MenuLook.said(row.substr(at).strip_edges())
