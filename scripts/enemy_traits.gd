class_name EnemyTraits
extends RefCounted

# THE PER-KIND TABLE (docs/ENEMY_AI_TABLE.md; round 55a): `data/enemy_kinds.json` is the one place a kind's numbers and its named behaviours (`traits`) are written. This is its reader.
# Step 2 of the AI work: the rows hold the numbers the scripts carry TODAY and nothing reads them yet; `tests/enemy_kinds_test.gd` proves every row against the live creature, so a
# later step that moves a number into the data cannot change the game by accident. Never cache a Dictionary a caller could write into: every getter hands back a copy or a plain value.

const PATH := "res://data/enemy_kinds.json"
static var _kinds: Dictionary = {}


static func _load() -> void:
	if not _kinds.is_empty():
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary and parsed.get("kinds") is Dictionary:
		_kinds = parsed["kinds"]


static func kinds() -> Array:
	_load()
	return _kinds.keys()


static func has_kind(kind: String) -> bool:
	_load()
	return _kinds.has(kind)


## One number (or string) of a kind's row; `fallback` when the kind or the key is not in the table.
static func value(kind: String, key: String, fallback = null):
	_load()
	var row = _kinds.get(kind)
	if row is Dictionary and row.has(key):
		return row[key]
	return fallback


## Does this kind have the named behaviour?
static func has_trait(kind: String, trait_name: String) -> bool:
	var t = value(kind, "traits", [])
	return t is Array and t.has(trait_name)


## Which row a live creature is: the kind whose script it runs ("" for anything not in the table).
static func kind_of(node: Object) -> String:
	_load()
	var sc = node.get_script() if node != null else null
	if sc == null:
		return ""
	var path: String = str(sc.resource_path)
	for k in _kinds:
		if str(_kinds[k].get("script", "")) == path:
			return k
	return ""
