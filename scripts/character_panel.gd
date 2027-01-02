extends Control

# THE JOURNAL (round 95; the owner's third mock-up: "much better"): a well-used exercise book lying open over the paused game. Opened by the health portrait or the journal key. The book itself (paper,
# bowed leaves, tabs, what can be pointed at, the slip of paper) is scripts/journal_book.gd, its strokes scripts/pencil.gd; this file is what is WRITTEN in it. Few words, big ones; what is longer is a
# press away ("His story", "Read more").
#   You     who you are and what you have left in numbers, what you are good at, what is in your hand, the day so far
#   Quests  the people, as photographs; the one you are on is large, with what to do
#   Map     the building, ten floors to the open book; point at a part of it and it says what you have learned (BuildingMap.learned)
#   Codex   every item, a drawing until you find it
# Mouse, finger, arrow keys and pad all walk the same list of spots; PageUp / PageDown or LB / RB turn the tabs.

# Per-character lore. NAMES are NOT here — they live ONCE in WorldState.CHARACTER_NAMES (the title,
# status line and chronicle all read that), so a rename can never make this page disagree with
# itself. Subtitles must stay TIME-AGNOSTIC: the cast is drawn to runs at random, so any
# character can be the morning, afternoon or night run (the status header shows which).
const CHAR_LORE := {
	"blond_man": {"subtitle": "A resident of the building.",
		"lore": "Lore coming soon. (Owner: write this character's story here.)"},
	"dark_woman": {"subtitle": "A resident of the building.",
		"lore": "Lore coming soon. (Owner: write this character's story here.)"},
	"bald_man": {"subtitle": "A resident of the building.",
		"lore": "Lore coming soon. (Owner: write this character's story here.)"},
	"blond_woman": {"subtitle": "A resident of the building.",
		"lore": "Lore coming soon. (Owner: write this character's story here.)"},
}

# What each strength and weakness is in two words, with the picture it has in the shop. The numbers are read off the trait itself, so they can never disagree with what the game applies
# (character_panel_test: every trait is here).
const TRAITS := {
	"push_cost": ["Shoving", "B_brawler", "stamina"], "melee_cost": ["Swinging", "U_melee_s", "stamina"], "sprint_drain": ["Running", "U_sprint_s", "stamina"],
	"reserve_line": ["Reserve", "U_reserve_s", ""], "noise_mult": ["Footsteps", "U_quiet_s", "noise"], "sprint_speed": ["Sprint", "U_speed_s", "speed"],
	"listen_speed": ["Listening", "U_listen", "time"], "enemy_count": ["Luck", "U_fortune", "things"], "scavenge_bonus": ["Searching", "U_scav_s", "finds"],
	"loot_luck": ["Rare finds", "U_fortune", ""], "body_bonus": ["Aim", "U_head_s", "hits"], "exact_hearing": ["Hearing", "U_listen", ""]}
const LOWER_IS_BETTER := ["push_cost", "melee_cost", "sprint_drain", "noise_mult", "listen_speed", "enemy_count"]
const PER_PAGE := 12                      # items to a leaf of the codex
const YOU := 0
const QUESTS := 1
const MAP := 2
const CODEX := 3

var book: JournalBook = null
var page: int = YOU
var more: bool = false                    # the long words are out
var top: int = 30                         # the map's highest floor
var codex_page: int = 0
var quest_on: String = ""
var item_on: String = ""
var _prev_paused: bool = false
var _hushed: Array = []                  # speech bubbles put by while the journal is open


func _ready() -> void:
	name = "CharacterPanel"
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.70)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	book = JournalBook.new()
	add_child(book)
	book.tab_picked.connect(_pick_tab)
	book.closed.connect(close)
	book.spot_lit.connect(_on_lit)
	book.spot_pressed.connect(_on_pressed)


func open() -> void:
	get_tree().call_group("flat_memory", "note_for_map")          # the map knows the flat they are standing in as it is now
	_prev_paused = get_tree().paused
	get_tree().paused = true
	# what is being said (the player's bubble, a survivor's) does not lie across the page: put by while the journal is open
	# and the HUD steps back: all it says is in here
	_hushed = ([HUD.get_node("Control"), HUD.touch_overlay, HUD.dialogue_panel, HUD.dialogue_tail, HUD.feedback_pill, HUD.feedback_tail] + get_tree().get_nodes_in_group("speech_bubble")).filter(func(n): return is_instance_valid(n) and n.get("visible") == true)
	for n in _hushed:
		n.visible = false
	visible = true
	top = BuildingMap.page_for(WorldState.current_floor)
	item_on = ""
	quest_on = ""
	_pick_tab(YOU)


func close() -> void:
	visible = false
	for n in _hushed:
		if is_instance_valid(n):
			n.visible = true
	_hushed = []
	get_tree().paused = _prev_paused


func toggle() -> void:
	if visible: close()
	else: open()


func _pick_tab(i: int) -> void:
	if visible:
		Ledger.play("page")
	page = clampi(i, 0, JournalBook.TABS.size() - 1)
	more = false
	book.lit = ""
	_write()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var n := JournalBook.TABS.size()
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("ui_page_down"):
		_pick_tab((page + 1) % n)
	elif event.is_action_pressed("ui_page_up"):
		_pick_tab((page - 1 + n) % n)
	elif event.is_action_pressed("ui_accept"):
		if book.lit != "":
			_on_pressed(book.lit)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_turn(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	else:
		for d in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN],
				["move_left", Vector2.LEFT], ["move_right", Vector2.RIGHT], ["move_up", Vector2.UP], ["move_down", Vector2.DOWN]]:
			if event.is_action_pressed(d[0], true):
				_step(d[1])
				get_viewport().set_input_as_handled()
				return
		return
	get_viewport().set_input_as_handled()


## One step with the arrows or the stick: to the next spot that way, or over the page when there is none.
func _step(dir: Vector2) -> void:
	var at := book.lit
	if at == "" and page == MAP:
		at = "%d:floor" % WorldState.current_floor
		if not book.spot(at).is_empty():
			book.light(at)
			return
	var to := book.spot_beside(at, dir)
	if to != "":
		book.light(to)
	elif dir.y != 0.0 or page == CODEX:
		_turn(int(signf(dir.x + dir.y)))


func _turn(way: int) -> void:
	if page == MAP:
		var to := BuildingMap.turned(top, way)
		if to == top:
			return
		top = to
	elif page == CODEX:
		var pages := ceili(ItemData.items.size() / float(PER_PAGE))
		if codex_page + way < 0 or codex_page + way >= pages:
			return
		codex_page += way
		item_on = ""
	else:
		return
	more = false
	book.lit = ""
	Ledger.play("page")
	_write()


func _on_lit(id: String) -> void:
	if id == "":
		return
	match page:
		YOU:
			_slip_you(id)
		QUESTS:
			if id.begins_with("q:") and quest_on != id:
				quest_on = id
				more = false
			_write()
		MAP:
			_slip_map(id)
		CODEX:
			if id.begins_with("i:") and item_on != id.substr(2):
				item_on = id.substr(2)
				more = false
			_write()


func _on_pressed(id: String) -> void:
	match id:
		"more", "back":
			more = not more
			book.lit = ""
			Ledger.play("page")
			_write()
		"next":
			_turn(1)
		"prev":
			_turn(-1)


func _write() -> void:
	book.clear(page)
	match page:
		YOU: _you()
		QUESTS: _quests()
		MAP: _map()
		CODEX: _codex()
	book.redraw()


## Two arrows at the foot of the right leaf, for a page with more behind it.
func _arrows(up: bool, down: bool, sideways := false) -> void:
	for q in [["prev", up, 392.0, Vector2.LEFT if sideways else Vector2.UP], ["next", down, 440.0, Vector2.RIGHT if sideways else Vector2.DOWN]]:
		var c := Vector2(q[2], 506)
		var d: Vector2 = q[3]
		var can: bool = q[1]
		book.on(1, func(n): Pencil.arrow(n, c - d * 13, c + d * 13, 0.0, Color(Pencil.RUST, 1.0 if can else 0.25)))
		if can:
			book.add_spot(q[0], 1, Rect2(c - Vector2(23, 22), Vector2(46, 44)))


# ---------------------------------------------------------------------------------------------------------------- You
static func face(cid: String) -> Texture2D:
	return HUD.avatar.cell(cid, 0, "calm") if HUD.avatar != null else null


static func his(cid: String) -> String:
	return "His" if cid in ["blond_man", "bald_man"] else "Her"


## [[id, word, number, good]] for the run's character, off the trait data the game itself reads.
static func traits(cid: String) -> Array:
	var t: Dictionary = WorldState.character_traits(cid)
	var out := []
	for flag in t.get("flags", []):
		out.append([flag, TRAITS[flag][0], "exact", true])
	for id in t.get("mods", {}):
		var mod: Dictionary = t["mods"][id]
		var by: float = (float(mod["mult"]) - 1.0) * 100.0 if mod.has("mult") else float(mod["add"])
		var s := ""
		if id == "reserve_line":
			s = "+%d stamina" % int(by)
		elif id == "loot_luck":
			s = "likelier"
		else:
			if mod.has("add"):
				by *= 100.0
			s = "%s%d%% %s" % ["+" if by > 0.0 else "−", roundi(absf(by)), TRAITS[id][2]]
		out.append([id, TRAITS[id][0], s, (by < 0.0) == (id in LOWER_IS_BETTER)])
	out.sort_custom(func(a, b): return a[3] and not b[3])
	return out


func _you() -> void:
	var cid: String = WorldState.current_character()
	book.photo(0, face(cid), Vector2(156, 134), Vector2(214, 214), 7.0, -3.5, false, Color.WHITE, 2)
	var x := 290.0
	var who: String = WorldState.character_display_name(cid)
	book.words(0, who, Vector2(x, 24), 48)
	book.under_line(0, x - 2, 82, HouseLook.wide(who, 48) + 4)
	book.words(0, "Lobby" if WorldState.current_floor == 0 else "Floor %d" % WorldState.current_floor, Vector2(x, 96), 24, Pencil.SOFT)
	var hp: int = WorldState.player_health
	book.words(0, WorldState.health_word(), Vector2(x, 130), 24 if WorldState.health_word().length() > 11 else 36, Pencil.LEAF if hp == 0 else Pencil.RUST)
	book.words(0, "Stamina", Vector2(x, 176), 24, Pencil.SOFT)
	book.words(0, "%d / %d" % [roundi(WorldState.stamina), roundi(WorldState.get_max_stamina())], Vector2(x, 202), 36, Pencil.RUST if WorldState.stamina_in_reserve() else Pencil.INK)
	# what you are good at, and what you are not
	book.words(0, "Good at", Vector2(52, 262), 36)
	var k := 0
	for t in traits(cid).slice(0, 6):
		var at := Vector2(52 + (k % 2) * 222, 314 + (k / 2) * 56)
		book.thing(0, UpgradePictures.picture(TRAITS[t[0]][1]), at + Vector2(24, 24), 1.5)
		book.words(0, t[1], at + Vector2(56, -4), 24)
		book.words(0, t[2], at + Vector2(56, 22), 24, Pencil.LEAF if t[3] else Pencil.RUST)
		k += 1
	if traits(cid).size() <= 4:
		for q in [["A shove costs", "%d stamina" % roundi(WorldState.push_cost())], ["Always comes back", "%d stamina" % roundi(WorldState.get_reserve_line())]]:
			var at := Vector2(52, 434 + (0 if q[0].begins_with("A s") else 28))
			book.words(0, q[0], at, 24, Pencil.SOFT)
			book.words(0, q[1], at + Vector2(230, 0), 24)
	# what has been picked up on the way: point at one and it says itself
	var got: Array = WorldState.active_upgrades + WorldState.permanent_perks
	k = 0
	for id in got.slice(0, 9):
		var c := Vector2(74 + k * 48, 508)
		book.thing(0, UpgradePictures.picture(id), c, 1.0)
		book.add_spot("u:" + str(id) + ":%d" % k, 0, Rect2(c - Vector2(23, 23), Vector2(46, 46)))
		k += 1
	if more:
		_story(cid)
		return
	# in your hand
	var held = ItemCompare.held_weapon()
	book.words(1, "In your hand", Vector2(56, 20), 36)
	if held == null:
		book.words(1, "Nothing to fight with.", Vector2(56, 74), 24, Pencil.SOFT)
	else:
		var tex: Texture2D = ItemData.get_texture(held.item_id)
		book.thing(1, tex, Vector2(122, 132), _fit(tex, 120), 0)
		book.words(1, held.get_display_name(), Vector2(206, 68), 24)
		var i := 0
		for s in in_your_hands(held):
			var at := Vector2(206, 98 + i * 27)
			book.words(1, str(s["label"]), at, 24, Pencil.SOFT)
			book.words(1, str(s["text"]).to_lower().replace(" /s", " a second"), at + Vector2(132, 0), 24)
			i += 1
	# the day
	WorldState._ensure_chronicle()
	book.words(1, "Today", Vector2(56, 242), 36)
	for run in range(1, 4):
		var e: Dictionary = WorldState.chronicle_entry(run)
		var whose := str(e.get("character", ""))
		if whose == "":
			whose = WorldState.run_character(run)
		var c := Vector2(114 + (run - 1) * 146, 358)
		var now: bool = run == WorldState.current_run
		var met: bool = run <= WorldState.current_run
		if whose != "":
			book.photo(1, face(whose), c, Vector2(126, 124), 4.0, [-3.0, 2.0, -2.0][run - 1], now, Color.WHITE if met else Color(0.07, 0.09, 0.16))
		book.middle(1, ["Morning", "Afternoon", "Night"][run - 1], c.x, 428, Pencil.INK if now else Pencil.SOFT)
		if run < WorldState.current_run:
			book.middle(1, "Got out" if str(e.get("outcome", "")) == "escaped" else "Floor %d" % int(e.get("deepest_floor", 30)), c.x, 454, Pencil.LEAF if str(e.get("outcome", "")) == "escaped" else Pencil.RUST)
	book.link(1, "more", his(cid) + " story", 482, 478)


## The weapon's numbers in THIS character's hands: what they have learned and what they are good at counted in (the card on a shelf shows the weapon alone).
static func in_your_hands(held) -> Array:
	var p: Dictionary = ItemCompare.profile(held)
	if not ItemCompare.is_melee(String(p["kind"])):
		return p["stats"]
	for s in p["stats"]:
		if s["id"] == "damage":
			s["text"] = "%d" % maxi(1, int(s["value"]) + WorldState.get_melee_damage_bonus())
		elif s["id"] == "stamina":
			s["text"] = "%d" % roundi(WorldState.swing_cost(p["kind"]) * held.perk_mult("stamina"))
	return p["stats"]


func _story(cid: String) -> void:
	book.words(1, his(cid) + " story", Vector2(52, 20), 48)
	book.under_line(1, 50, 78, HouseLook.wide(his(cid) + " story", 48) + 4)
	var y := 100.0
	for p in [[str(CHAR_LORE.get(cid, {}).get("lore", "")), Pencil.INK]] + chronicle_lines():
		var h := HouseLook.lines_of(p[0], 424) * HouseLook.LINE
		if y + h > 476.0:
			break
		book.words(1, p[0], Vector2(52, y), 24, p[1], 424)
		y += h + 10.0
	book.link(1, "back", "Back", 482, 478)


## Who went before, a line or two each: what became of them, and their own story once their body has been found.
static func chronicle_lines() -> Array:
	WorldState._ensure_chronicle()
	var out := []
	for run in range(1, WorldState.current_run):
		var e: Dictionary = WorldState.chronicle_entry(run)
		var who := str(e.get("character", ""))
		if who == "":
			continue
		var depth := int(e.get("deepest_floor", 30))
		var s: String = WorldState.character_display_name(who)
		var place := "in the lobby" if depth == 0 else "on floor %d" % depth
		s += {"escaped": " got out.", "fell": " fell %s." % place}.get(str(e.get("outcome", "")), " was last seen %s." % place)
		var left: Array = e.get("traces", [])
		if not left.is_empty():
			s += " They left: %s." % ", ".join(left)
		out.append([s, Pencil.SOFT])
		for t in e.get("thoughts", []):
			out.append(["“%s”" % str(t), Pencil.SOFT])
		if bool(e.get("recovered", false)):
			out.append([str(CHAR_LORE.get(who, {}).get("lore", "")), Pencil.INK])
		elif str(e.get("outcome", "")) != "escaped":
			out.append(["Find their body to read their story.", Pencil.RUST])
	return out


func _slip_you(id: String) -> void:
	if id.begins_with("u:"):
		var info: Dictionary = Progression.perk_info(id.get_slice(":", 1))
		book.show_slip(id, str(info.get("name", "")), [[str(info.get("desc", "")), Pencil.INK]])
	else:
		_write()                                       # (a link is underlined while you are on it)


# ---------------------------------------------------------------------------------------------------------------- Quests
## Everything the page shows, in order: [{id, title, name, face, line (what to do), more, state: "open" / "done" / "failed"}].
static func quest_entries() -> Array:
	var out := []
	var cq: Dictionary = CharacterStory.current_quest()
	if not cq.is_empty():
		out.append({"id": "q:own", "title": str(cq["title"]), "name": str(cq["title"]), "face": face(WorldState.current_character()), "line": str(cq["objective"]),
			"more": "\n".join(cq["earlier"].map(func(s): return "Done: " + str(s))), "state": "open"})
	for e in Quests.journal_entries():
		var d: Dictionary = Quests.def(e["id"])
		var npc: Dictionary = d.get("npc", d.get("npcs", {}).get(str(d.get("giver", "")), {}))
		var look := int(npc.get("look", 0))
		if look == 0:
			look = {"baby": QuestBaby.look, "walk": QuestWalk.look, "breach": func(): return int(QuestBreach.record(e["id"]).get("look", 1))}.get(str(d.get("kind", e["id"])), func(): return 1).call()
		out.append({"id": "q:" + str(e["id"]), "title": str(e["title"]), "name": str(npc["name"]) if str(npc.get("name", "")).left(1) != str(npc.get("name", "")).left(1).to_lower() else str(e["title"]), "face": person(look), "line": Quests.brief(e["id"]), "more": str(e["objective"]),
			"state": "failed" if e["failed"] else "done" if e["done"] else "open"})
	var heard: Array = SurvivorWord.journal() + ResidentWord.journal()
	if not heard.is_empty():
		heard.sort_custom(func(a, b): return b["done"] and not a["done"])
		out.append({"id": "q:told", "title": "What people said", "name": "Said", "face": UpgradePictures.picture("U_listen"), "line": "", "more": "", "heard": heard, "state": "open"})
	return out


## Head and shoulders of somebody in the building, cut from their own standing frame.
static func person(look: int) -> Texture2D:
	var f := NeighbourRig.frames_of(look)
	if f == null or not f.has_animation("Idle"):
		return null
	var at := f.get_frame_texture("Idle", 0) as AtlasTexture
	if at == null:
		return null
	var im := at.atlas.get_image().get_region(Rect2i(at.region))
	var u := im.get_used_rect()
	return ImageTexture.create_from_image(im.get_region(Rect2i(u.position.x, u.position.y, u.size.x, 25)))


func _quests() -> void:
	var all := quest_entries()
	if all.is_empty():
		book.words(0, "Nobody has asked for anything yet.", Vector2(52, 66), 36, Pencil.SOFT, 420)
		return
	var on: Dictionary = all[0]
	for e in all:
		if e["id"] == quest_on:
			on = e
	quest_on = on["id"]
	var few := all.size() <= 4
	for k in mini(all.size(), 9):
		var e: Dictionary = all[k]
		var c := Vector2(150 + (k % 2) * 224, 120 + (k / 2) * 238) if few else Vector2(112 + (k % 3) * 150, 82 + (k / 3) * 164)
		var size_ := Vector2(178, 180) if few else Vector2(124, 120)
		var gone: bool = e["state"] != "open"
		book.photo(0, e["face"], c, size_, 5.0 if few else 3.0, [-3.0, 2.5, -2.0, 3.0][k % 4], e["id"] == quest_on, Color(1, 1, 1, 0.55) if gone else Color.WHITE, 1 + (k % 2))
		book.middle(0, _short(e["name"], size_.x + 30), c.x, c.y + size_.y * 0.5 + 6, Pencil.SOFT if gone else Pencil.INK)
		if gone:
			var mark := c + size_ * Vector2(0.36, -0.34)
			if e["state"] == "done":
				book.on(0, func(n): Pencil.tick(n, mark, 2.2))
			else:
				book.on(0, func(n):
					for q in [[-14, -14, 14, 14], [14, -14, -14, 14]]: Pencil.pen(n, [mark + Vector2(q[0], q[1]), mark + Vector2(q[2], q[3])], Pencil.RUST, 3.6, 5))
		book.add_spot(e["id"], 0, Rect2(c - size_ * 0.5, size_ + Vector2(0, 34)))
	if on.has("heard"):
		book.words(1, on["title"], Vector2(52, 20), 36)
		book.under_line(1, 50, 66, HouseLook.wide(on["title"], 36) + 4)
		var y := 86.0
		for h in on["heard"]:
			var lines := HouseLook.lines_of(str(h["text"]), 400) * HouseLook.LINE
			if y + lines > 512.0:
				break
			var at := Vector2(62, y + 14)
			if h["done"]:
				book.on(1, func(n): Pencil.tick(n, at, 0.8))
			else:
				book.on(1, func(n): Pencil.star(n, at))
			book.words(1, str(h["text"]), Vector2(84, y), 24, Pencil.SOFT if h["done"] else Pencil.INK, 400)
			y += lines + 8.0
		return
	if more:
		book.words(1, on["title"], Vector2(52, 20), 36)
		book.under_line(1, 50, 66, HouseLook.wide(on["title"], 36) + 4)
		book.words(1, on["more"], Vector2(52, 90), 24, Pencil.INK, 424)
		book.link(1, "back", "Back", 482, 478)
		return
	book.photo(1, on["face"], Vector2(262, 142), Vector2(290, 226), 8.0, 1.8, false, Color.WHITE, 3)
	book.words(1, on["title"], Vector2(52, 272), 36)
	book.under_line(1, 50, 318, HouseLook.wide(on["title"], 36) + 4)
	book.words(1, on["line"], Vector2(52, 336), 36, {"open": Pencil.INK, "done": Pencil.LEAF, "failed": Pencil.RUST}[on["state"]], 424)
	if str(on["more"]) != "":
		book.link(1, "more", "Read more", 482, 478)


static func _short(s: String, room: float) -> String:
	if HouseLook.wide(s) <= room:
		return s
	while HouseLook.wide(s + "…") > room and s.length() > 2:
		s = s.left(-1).strip_edges()
	return s + "…"


# ---------------------------------------------------------------------------------------------------------------- Map
func _map() -> void:
	for side in 2:
		book.on(side, func(n):
			BuildingMap.draw_leaf(n, top, side)
			BuildingMap.draw_key(n, side))
		for s in BuildingMap.spots(top, side):
			book.add_spot(s["id"], side, s["rect"], false)
	_arrows(top < 30, top > 9)


func _slip_map(id: String) -> void:
	if not id.contains(":"):
		return
	var l: Dictionary = BuildingMap.learned(int(id.get_slice(":", 0)), id.get_slice(":", 1))
	book.show_slip(id, l["title"], l["lines"], l["items"])


# ---------------------------------------------------------------------------------------------------------------- Codex
static func codex_items() -> Array:
	var out := []
	for sec in ItemCodex.sections():
		out.append_array(sec["items"])
	return out


static func _fit(tex: Texture2D, room: float) -> float:       # whole game pixels: as big as goes into `room`
	var a := HouseLook.art_of(tex)
	return clampf(floorf(room / maxf(a.size.x, a.size.y)), 1.0, 5.0)


func _codex() -> void:
	var all := codex_items()
	var here := all.slice(codex_page * PER_PAGE, (codex_page + 1) * PER_PAGE)
	var got := here.filter(func(it): return it["found"])
	var on: Dictionary = here[0] if got.is_empty() else got[0]
	for it in here:
		if it["id"] == item_on:
			on = it
	item_on = on["id"]
	for k in here.size():
		var it: Dictionary = here[k]
		var c := Vector2(92 + (k % 4) * 114 + [0, 4, -5, 3][(k * 3) % 4], 88 + (k / 4) * 146 + [0, 7, -5, 4][(k * 5 + k / 4) % 4])
		var tex: Texture2D = ItemData.get_texture(str(it["id"]))
		var z := minf(_fit(tex, 92), 3.0)
		if it["found"]:
			book.thing(0, tex, c, z, 0.0)
		else:
			book.on(0, func(n): Pencil.sketch(n, tex, c, z, k))
		if it["id"] == item_on:
			book.on(0, func(n): Pencil.ring(n, c, 55, 62, 3))
		book.add_spot("i:" + str(it["id"]), 0, Rect2(c - Vector2(55, 66), Vector2(110, 132)))
	var n_found: Array = ItemCodex.found_counts()
	book.words(0, "%d of %d found" % n_found, Vector2(52, 488), 24, Pencil.SOFT)
	var tex: Texture2D = ItemData.get_texture(str(on["id"]))
	var pages := ceili(all.size() / float(PER_PAGE))
	_arrows(codex_page > 0, codex_page < pages - 1, true)
	if not on["found"]:
		book.on(1, func(n): Pencil.sketch(n, tex, Vector2(262, 128), _fit(tex, 190), 5))
		book.words(1, "Not found yet", Vector2(52, 252), 48, Pencil.SOFT)
		return
	if more:
		book.words(1, on["name"], Vector2(52, 20), 36)
		book.under_line(1, 50, 66, HouseLook.wide(on["name"], 36) + 4)
		var y := 90.0
		for s in [[on["desc"], Pencil.INK], [on["wear"], Pencil.SOFT], [on["ending"], Pencil.SOFT]]:
			if str(s[0]) != "":
				book.words(1, str(s[0]), Vector2(52, y), 24, s[1], 424)
				y += HouseLook.lines_of(str(s[0]), 424) * HouseLook.LINE + 14.0
		_more_link("back", "Back")
		return
	book.thing(1, tex, Vector2(262, 128), _fit(tex, 190), 0)
	var px := 48 if HouseLook.wide(on["name"], 48) < 430.0 else 36
	book.words(1, on["name"], Vector2(52, 246), px)
	book.under_line(1, 50, 304, minf(HouseLook.wide(on["name"], px) + 4, 430))
	var y := 318.0
	for r in facts(str(on["id"])):
		book.words(1, r[0], Vector2(52, y), 24, Pencil.SOFT)
		book.words(1, r[1], Vector2(190, y), 24, Pencil.INK, 290)
		y += HouseLook.lines_of(r[1], 290) * HouseLook.LINE + 2.0
	_more_link("more", "Read more")


func _more_link(id: String, s: String) -> void:
	book.link(1, id, s, 52 + HouseLook.wide(s, 36), 478)


## The numbers of an item as it is found: [[what, how much]].
static func facts(id: String) -> Array:
	var inst := ItemInstance.new()
	inst.setup(id)
	var out := []
	for s in ItemCompare.profile(inst).get("stats", []):
		if s["id"] != "durability":
			out.append([str(s["label"]), str(s["text"]).replace(" /s", " a second")])
	var d: Dictionary = ItemData.items[id]
	if not d.get("is_money", false) and not d.get("is_scrap", false) and not d.get("is_ammo", false):
		out.append(["Lasts", ItemCodex.durability_line(d).to_lower()])
	return out
