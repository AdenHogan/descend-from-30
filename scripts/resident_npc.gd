extends Area2D

# A RESIDENT — a survivor still holed up behind a locked door (owner round 32: "shout at the player
# when inside demanding the player leaves, moving towards, running around, even threatening with
# weapons. If player scavenges items, NPCs can beg not to, might get violent, or offer to trade").
#
# Who lives where, their temper, weapon and pockets: WorldState "RESIDENTS" (seeded per flat + run,
# saved). Every word they say: data/npc_dialogue.json (owner-authored pools, picked at random).
#
# Three tempers:
#   SCARED  — keeps away from you, RUNS when you come close, cowers in a corner (and, cornered too
#             long, some lash out once or dash past you to the other side); begs when you search.
#   HOSTILE — armed; squares up at arm's length, paces, shouts, brandishes the weapon. Searching
#             gets ONE warning; a second search, taking anything, or crowding them = they attack.
#   TRADER  — wary, keeps its distance; speak to them and they offer a swap (never before you do)
#             (their goods for something in your pack) — [Trade] / [No] in its speech bubble, or the
#             interact key. Rob them after an offer and some turn on you.
# Hit any of them and they react (scared flee or snap, the others fight). They can die; they drop
# their weapon and what's in their pockets.
#
# SOFTLOCK-SAFE by construction: an Area2D with no collision layers — it never blocks or shoves the
# player, whatever it does. It is a melee / gun / push target through the "resident_target" group
# (player._combat_targets), never the "zombie" group, so no zombie system (memory, crowds, noise,
# cans) ever touches it.

const ENEMY_PLANE := preload("res://scripts/enemy_plane.gd")
const ModuleGeo := preload("res://scripts/module_geo.gd")
const Tail := preload("res://scripts/bubble_tail.gd")
const FEET_Y := 353.0              # room.ROOM_FEET_Y — the flat's walking line
const WALK := 40.0
const RUN := 142.0                 # bolting (round 60: people of Joe's own height; the old, child-sized figures ran at 95) …
const CHARGE := 95.0               # … and coming AT you, which is as fast as it ever was
const STANDOFF := 72.0             # a hostile resident squares up this far from you
const TRADER_KEEP := 92.0          # a trader keeps you this far off
const ZONE_HALF := 120.0           # a resident lives where it was found (owner round 49f: "we don't need NPCs walking fully left to right of their entire apartment"):
                                   # it backs off, paces, keeps away and cowers within this of its home spot
const ZONE_HALF_VIOLENT := 260.0   # one that has turned on you may come this far after you
const KEEP_AWAY := 150.0           # a scared one runs if you come nearer than this
const TOO_CLOSE := 44.0
const REACH := 30.0
const TALK_RANGE := 100.0          # a word can be had from here: a hostile one squares up at STANDOFF
const PRICE_ROWS := 6              # how many of your things a trader names for one of theirs
const SETTLE_TIME := 1.4           # stand off and keep still this long with your weapon down and a scared one settles (the hiders' own times, survivor.gd) …
const SETTLE_TIME_ARMED := 3.2     # … longer with it drawn
const SETTLE_NEAR := 70.0          # nearer than this is standing over them, not standing off
const SETTLE_FAR := 230.0
const RUSH := 120.0                # you, moving faster than this near them, undo it
const WINDUP := 0.45
const ATTACK_CD := 1.4
const CLOSE_GRACE := 1.6           # warned hostile: stay this long within TOO_CLOSE and it swings
const CORNER_TIME := 2.2           # a scared one cornered this long snaps (or dashes past)
const HURT_TIME := 0.4
const SHOUT_MIN := 4.5
const SHOUT_MAX := 7.5
const CALM_AFTER := 4              # this many "get out"s with nothing happening, then it goes quiet
const THREAT_MIN := 6.0
const THREAT_MAX := 9.0
const OFFER_RANGE := 140.0         # how close you must be to take a trade
const OFFER_NEAR := 56.0           # a trader with a deal on comes this close to make it
const BUBBLE_MIN_TIME := 1.8
const BUBBLE_GAP := Survivor.BUBBLE_GAP     # SCREEN px between the drawn head and what they are saying
const SHAKE_TIME := 1.1            # a threat: the thing in the hand shaken at you over the head, this long
const ENTER_DELAY := 0.45
const WANT_SCORE := {"007": 9, "006": 8, "016": 7, "010": 7, "005": 6, "011": 5, "036": 5, "035": 5,
	"009": 4, "021": 4, "019": 4, "020": 4, "034": 3, "018": 3, "015": 3, "008": 2, "039": 4, "024": 1}

var apartment_id: String = ""
var rec: Dictionary = {}
var temper: String = "scared"
var weapon: String = ""
var look: int = 1
var current_hp: int = 3
var is_dead: bool = false
var violent: bool = false
var state: String = "wary"          # wary | flee | cower | dash | windup | hurt | dead
var on_fire: bool = false           # (never set — kept so fire code that asks finds a field)
var settled: bool = false          # a scared one who has stopped being afraid of you (this visit)
var _settle_t: float = 0.0
var _fire := FireFear.new()
var _answers: SpeechAnswers = null
var _menu: Array = []
var _prompt: String = ""
var _good: Dictionary = {}          # the one of theirs being haggled over …
var _payable: Array = []           # … and what of yours they would take for it

var animated_sprite: NeighbourRig = null           # the body (scripts/neighbour_rig.gd): poses, legs, what is in the hand
var _shake_t: float = 0.0
var _set_alight_t: float = 0.0     # (they shout about a fire once, not every time it shifts)
var _bubble_layer: CanvasLayer = null
var _tail_x: float = 0.0           # where the head is under the words
var _bubble: PanelContainer = null
var _bubble_label: Label = null
var _offer_row: HBoxContainer = null
var _bubble_t: float = 0.0

var last_moment: String = ""       # the last moment it spoke (tests read these)
var last_line: String = ""
var _last_by_moment: Dictionary = {}

var _t: float = 0.0
var _state_t: float = 0.0
var _attack_cd: float = 0.0
var _shout_t: float = 3.0
var _shouts: int = 0
var _calmed: bool = false
var _threat_t: float = 5.0
var _close_t: float = 0.0
var _said_close: bool = false
var _corner_t: float = 0.0
var _said_corner: bool = false
var _lashing: bool = false
var _dash_to: float = 0.0
var _push_v: float = 0.0
var _enter_t: float = ENTER_DELAY
var offer: Dictionary = {}          # {"give": {id, amount}, "get": ItemInstance} while a swap is on the table
var _pace_phase: float = 0.0
var _home_x: float = -1.0          # where it was first found: its zone is centred here (saved in the record, so a resident that fled and was left stays put next visit)
var _met_before: int = 0
var _said_help_self: bool = false
var script_lines: Array = []        # the owner's scripted beats [enter, 1st search, 2nd search] — see say_script
const SCRIPT_KEEPS := ["hurt", "death"]   # the only pool moments a scripted resident still speaks


## Lays a resident into `room` from its record. `x` < 0 = its seeded spot, at the far end from the door.
static func spawn(room: Node, apt_id: String, record: Dictionary, entrance_side: String) -> Node:
	var n = load("res://scripts/resident_npc.gd").new()
	n.name = "Resident"
	n.apartment_id = apt_id
	n.rec = record
	n.position = Vector2(spawn_x(apt_id, record, entrance_side), FEET_Y)
	room.add_child(n)
	return n


## Where a resident is first laid: its recorded x, else the FAR module from the front door (they keep away from it), somewhere in its middle.
## (A two-room flat has no module 2: the far one is its last. This said `2` for every flat, which stood a resident in the street beyond a
## short flat's right wall — x 823..1003 against a wall at ~753; found when the gate met a two-room flat.)
static func spawn_x(apt_id: String, record: Dictionary, entrance_side: String) -> float:
	var x: float = float(record.get("x", -1.0))
	if x >= 0.0:
		return x
	var far_mod: int = (WorldState.apartment_span(apt_id) - 1) if entrance_side == "left" else 0
	return float(ModuleGeo.LEFT_WALL_X) + far_mod * float(ModuleGeo.WIDTH) + 70.0 + float(record.get("spot", 0.5)) * (float(ModuleGeo.WIDTH) - 140.0)


func _ready() -> void:
	add_to_group("resident_npc")
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
	z_index = 1
	temper = str(rec.get("temper", "scared"))
	script_lines = WorldState.resident_script_lines(rec)
	weapon = str(rec.get("weapon", ""))
	look = int(rec.get("look", 1))
	current_hp = int(rec.get("hp", WorldState.RESIDENT_HP.get(temper, 3)))
	violent = bool(rec.get("violent", false))
	_pace_phase = float(rec.get("spot", 0.0)) * TAU
	_home_x = float(rec.get("home_x", position.x))
	if not rec.has("home_x"):
		rec["home_x"] = _home_x
		WorldState.update_resident(apartment_id, {"home_x": _home_x})
	var cs := CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = Vector2(16, 48)
	cs.shape = shape
	cs.position = Vector2(0, -24)       # feet on the origin: drop_item_from reads the feet off this
	add_child(cs)
	_build_sprite()
	_build_bubble()
	if bool(rec.get("dead", false)):
		_lie_dead()
		return
	add_to_group("resident_target")
	add_to_group(InteractArbiter.GROUP)
	_met_before = int(rec.get("met", 0))
	WorldState.update_resident(apartment_id, {"met": _met_before + 1})


func _build_sprite() -> void:
	animated_sprite = NeighbourRig.make(look, weapon)
	add_child(animated_sprite)
	GroundShadow.attach_at_origin(self, animated_sprite, NeighbourRig.SHADOW)


func _build_bubble() -> void:
	# Speech in SCREEN space (crisp at any zoom), pinned over the resident's head every frame.
	_bubble_layer = CanvasLayer.new()
	_bubble_layer.name = "Speech"
	_bubble_layer.layer = 2
	add_child(_bubble_layer)
	_bubble = PanelContainer.new()
	_bubble.name = "Bubble"
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_theme_stylebox_override("panel", Words.bare(HUD.BUBBLE_PAD))
	_bubble.draw.connect(func(): if _tail_x > 4.0 and _tail_x < _bubble.size.x - 4.0: Tail.paint(_bubble, Vector2(_tail_x, _bubble.size.y + 5.0), _bubble_label.get_theme_color("font_color")))
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 6)
	_bubble.add_child(vb)
	_bubble_label = Words.spoken({"scared": Words.PALE, "hostile": Words.ANGRY, "trader": Words.TRADE}.get(temper, Words.CREAM), 280.0)
	vb.add_child(_bubble_label)
	_offer_row = HBoxContainer.new()
	_offer_row.name = "Offer"
	_offer_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_offer_row.add_theme_constant_override("separation", 10)
	_offer_row.visible = false
	vb.add_child(_offer_row)
	_answers = SpeechAnswers.new()
	_answers.chosen.connect(_on_choice)
	vb.add_child(_answers)
	for spec in [["Trade", accept_trade], ["No", decline_trade]]:
		var b := WordButton.new()
		b.name = spec[0]
		b.text = spec[0]
		b.pressed.connect(spec[1])
		_offer_row.add_child(b)
	_bubble.visible = false
	_bubble_layer.add_child(_bubble)
	_bubble.add_to_group("hud_widget_extra")        # HUD.pointer_over_widget: a click on it isn't a swing / a walk
	_bubble.add_to_group("speech_bubble")            # HUD._position_dialogue: the player's own bubble steps clear of it


# --- speech ------------------------------------------------------------------------------------

## Says a line for `moment` from the dialogue file (never the same line twice running). "" = silent.
## A SCRIPTED resident (the owner's three-line scripts) says nothing from the pools but SCRIPT_KEEPS.
func say(moment: String, hold: float = 0.0) -> String:
	var lines := WorldState.resident_lines()
	var pool = lines.get(temper, {}).get(moment, [])
	if not script_lines.is_empty() and not (moment in SCRIPT_KEEPS):
		pool = lines.get("quiet", {}).get(moment, [])                       # asked something, somebody with a script answers without words
	elif not lines.get(temper, {}).has(moment):
		pool = lines.get("any", {}).get(moment, Survivor.lines().get("all", {}).get(moment, []))
	if not (pool is Array) or pool.is_empty():
		return ""
	var i: int = randi() % pool.size()
	if pool.size() > 1 and i == int(_last_by_moment.get(moment, -1)):
		i = (i + 1) % pool.size()
	_last_by_moment[moment] = i
	return _show(moment, _fill(str(pool[i])), hold)


## Scripted beat `n`: 0 = walking in, 1 = the first search, 2 = the second.
func say_script(n: int) -> String:
	if n < 0 or n >= script_lines.size():
		return ""
	return _show("script_%d" % (n + 1), _fill(str(script_lines[n])), 0.0)


func _show(moment: String, line: String, hold: float) -> String:
	last_moment = moment
	last_line = line
	if ResidentWord.is_friend(rec):
		_bubble_label.add_theme_color_override("font_color", Words.FRIEND)            # a friend's words have the green of the survivors who stand with you
	_bubble_label.text = line
	_bubble.visible = true
	_bubble.reset_size()
	_bubble_t = maxf(hold, BUBBLE_MIN_TIME + 0.05 * line.length())
	Babble.say(self, look, line, Babble.mood_of(moment, line))
	return line


func _fill(line: String) -> String:
	line = line.replace("{player}", WorldState.character_display_name(WorldState.current_character()))
	if offer.is_empty():
		return line
	return line.replace("{give}", _item_name(offer["give"]["id"])).replace("{get}", _item_name(offer["get"].item_id))


func _item_name(id: String) -> String:
	return str(ItemData.get_item(id).get("name", "that"))


func _update_bubble(delta: float) -> void:
	if not _bubble.visible:
		return
	if not offer.is_empty() or _answers.open:
		_bubble_t = maxf(_bubble_t, 0.5)          # an open offer stays up
	_bubble_t -= delta
	if _bubble_t <= 0.0:
		_bubble.visible = false
		return
	var head := get_global_transform_with_canvas() * Vector2(0, animated_sprite.head_top()) - Vector2(0, BUBBLE_GAP)
	var sz := _bubble.size
	var vp := get_viewport().get_visible_rect().size
	_bubble.position = Vector2(clampf(head.x - sz.x * 0.5, 8.0, vp.x - sz.x - 8.0), clampf(head.y - sz.y, 8.0, vp.y - sz.y - 8.0))
	_tail_x = head.x - _bubble.position.x
	_bubble.queue_redraw()


# --- the frame ---------------------------------------------------------------------------------

func _player() -> Node:
	return get_tree().get_first_node_in_group("player")


func _bounds() -> Vector2:
	var room = get_parent()
	var lo := 150.0
	var hi := 1030.0
	if room != null and room.has_method("_x_hi"):
		hi = float(room._x_hi())          # before the walls' feet are known: the flat's own right limit (two rooms or three), not a three-room number
	if room != null:
		var l = room.get("wall_foot_left")
		var r = room.get("wall_foot_right")
		if l != null and r != null and float(r) > float(l) + 100.0:
			lo = float(l) + 18.0
			hi = float(r) - 18.0
	return Vector2(lo, hi)


## The parent of the baby nobody took (scripts/quest_baby.gd): out of their mind, the whole flat is theirs, and they never leave it.
func _lost_child() -> bool:
	return str(rec.get("quest", "")) != ""


## The stretch of the flat this resident moves in: its zone round home (wider once it has turned on you), inside the room.
func _leash() -> Vector2:
	var b := _bounds()
	if _lost_child():
		return b
	var half := ZONE_HALF_VIOLENT if violent else ZONE_HALF
	var lo := maxf(b.x, _home_x - half)
	var hi := minf(b.y, _home_x + half)
	if hi - lo < 60.0:
		return b                       # a home too near an end wall to leave room: the old whole-room clamp, never a zero-width pen
	return Vector2(lo, hi)


func _process(delta: float) -> void:
	_update_bubble(delta)
	if not is_dead:
		_update_prompt()


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_t += delta
	_state_t += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	var p = _player()
	if p == null or not is_instance_valid(p):
		_play("Idle")
		return
	if _enter_t > 0.0:
		_enter_t -= delta
		if _enter_t <= 0.0:
			_greet()
	var dx: float = p.global_position.x - global_position.x
	var dist := absf(dx)
	var p_ok: bool = _player_reachable(p)
	_face(signf(dx))
	if _push_v != 0.0:
		_move_by(_push_v * delta)
		_push_v = move_toward(_push_v, 0.0, 600.0 * delta)
	var flames := _fire.tick(self, delta, _bounds())
	if _fire.burns(self):
		receive_damage(1, "fire")
		if is_dead:
			return
	if flames != 0.0:                 # fire comes before you, their things and their temper
		_hush()
		_close_offer()
		if _set_alight_t <= 0.0:
			say("fire")
		_set_alight_t = 4.0
		_face(flames)
		var b := _bounds()
		global_position.x = clampf(global_position.x + flames * RUN * delta, b.x, b.y)
		animated_sprite.stride(flames * RUN)
		_set_state("wary")
		return
	_set_alight_t = maxf(0.0, _set_alight_t - delta)
	if _answers.open:
		if violent or not p_ok or dist > TALK_RANGE * 2.0:
			_hush()
			_bubble_t = minf(_bubble_t, 1.0)
		elif state != "hurt":
			_stand()                  # in the middle of a conversation: they stand and look at you
			return
	match state:
		"hurt":
			_play("Hurt")
			if _state_t >= HURT_TIME:
				_set_state("flee" if temper == "scared" and not violent else "wary")
			return
		"windup":
			_show_weapon(true)
			if _state_t >= WINDUP:
				_strike(p, dist, p_ok)
			return
	if violent:
		_violent_tick(p, dx, dist, p_ok, delta)
	elif ResidentWord.is_friend(rec) and offer.is_empty():
		_show_weapon(false)
		_set_state("wary")
		_stand()
	else:
		match temper:
			"hostile": _hostile_tick(dx, dist, delta)
			"scared":
				_tick_settling(p, dist, p_ok, delta)
				_scared_tick(dx, dist, delta)
			_: _trader_tick(dx, dist, delta)
		_shout_tick(delta, dist)
	if not offer.is_empty() and (violent or not WorldState.inventory.has(offer["get"])):
		_close_offer()                 # what they wanted has left your pack (used, dropped): the deal's off


func _player_reachable(p: Node) -> bool:
	if ("is_dead" in p and p.is_dead) or ("is_dying" in p and p.is_dying) or ("escaping" in p and p.escaping):
		return false
	return ENEMY_PLANE.same_plane(self, p)


func _greet() -> void:
	if _lost_child():
		return                         # (quest 003: they come at you without a word)
	if ResidentWord.is_friend(rec):
		say("friend_again")
		return
	if not script_lines.is_empty():
		if _met_before == 0:
			say_script(0)
		_shout_t = randf_range(SHOUT_MIN, SHOUT_MAX)
		return
	if _met_before > 0:
		say("enter_again")
	elif WorldState.was_key_opened(apartment_id):
		say("enter_key")
	else:
		say("enter")
	_shout_t = randf_range(SHOUT_MIN, SHOUT_MAX)


func _shout_tick(delta: float, dist: float) -> void:
	_shout_t -= delta
	if _shout_t > 0.0:
		return
	_shout_t = randf_range(SHOUT_MIN, SHOUT_MAX)
	if not offer.is_empty():
		say("trade_reminder")
	elif _shouts < CALM_AFTER:
		_shouts += 1
		say("leave_demand")
	elif not _calmed and dist > TOO_CLOSE:
		_calmed = true
		say("calm")
		_shout_t = randf_range(SHOUT_MAX * 2.0, SHOUT_MAX * 3.0)


## Stood off, in sight, keeping still: a scared one stops being afraid of you, and can be talked to. Rushing at them undoes it (so does anything that provokes them).
func _tick_settling(p: Node, dist: float, p_ok: bool, delta: float) -> void:
	var pace: float = absf(p.velocity.x) if "velocity" in p else 0.0
	if settled:
		if pace > RUSH and dist < KEEP_AWAY:
			settled = false
			_settle_t = 0.0
		return
	if not p_ok or dist < SETTLE_NEAR or dist > SETTLE_FAR or pace > 10.0 or state in ["flee", "dash"]:
		_settle_t = maxf(0.0, _settle_t - delta)
		return
	_settle_t += delta
	if _settle_t >= (SETTLE_TIME if WorldState.is_scavenge_mode else SETTLE_TIME_ARMED):
		settled = true
		say("settle")


## Something happened (a search, a hit, crowding): the shouting starts over.
func _provoked() -> void:
	settled = false
	_settle_t = 0.0
	_hush()
	_shouts = 0
	_calmed = false


func _hostile_tick(dx: float, dist: float, delta: float) -> void:
	# Squares up at arm's length on its own side of you and PACES there, brandishing the weapon now
	# and then. Crowd it after the warning and it swings.
	var side := -signf(dx) if dx != 0.0 else 1.0
	var tx: float = global_position.x + dx + side * STANDOFF + sin(_t * 1.7 + _pace_phase) * 18.0
	var far := absf(tx - global_position.x) > 120.0
	_show_weapon(true)
	_threat_t -= delta
	_shake_t = maxf(0.0, _shake_t - delta)
	if _threat_t <= 0.0 and dist < 200.0:
		_threat_t = randf_range(THREAT_MIN, THREAT_MAX)
		say("threaten")
		_shake_t = SHAKE_TIME
	if _shake_t > 0.0:
		_play("Shout")                 # stands and shakes it at you …
	else:
		_walk_to(tx, CHARGE if far else WALK, delta, true)
	if dist < TOO_CLOSE:
		_close_t += delta
		if not _said_close:
			_said_close = true
			_provoked()
			say("too_close")
		elif _close_t >= CLOSE_GRACE:
			go_violent("attack")
	else:
		_close_t = maxf(0.0, _close_t - delta)
		if dist > TOO_CLOSE * 2.2:
			_said_close = false


func _scared_tick(dx: float, dist: float, delta: float) -> void:
	var b := _leash()
	if state == "dash":
		# Bolting PAST you to the other side of the room (it passes through — never blocks).
		_face(signf(_dash_to - global_position.x))
		if _walk_to(_dash_to, RUN * 1.15, delta):
			_set_state("flee")
		return
	_show_weapon(dist < KEEP_AWAY and not settled)
	if dist >= KEEP_AWAY or settled:
		_corner_t = 0.0
		_said_corner = false
		_set_state("wary")
		_play("Idle")
		return
	var away := -signf(dx) if dx != 0.0 else 1.0
	var wall: float = b.y if away > 0.0 else b.x
	if absf(wall - global_position.x) > 6.0:
		_set_state("flee")
		_face(away)
		_walk_to(wall, RUN, delta)
		_corner_t = 0.0
		if dist < TOO_CLOSE and not _said_close:
			_said_close = true
			say("too_close")
		return
	# Backed against the wall.
	_set_state("cower")
	_play("Cower")
	if dist < TOO_CLOSE * 1.6:
		_corner_t += delta
		if not _said_corner:
			_said_corner = true
			_provoked()
			say("cornered")
		if _corner_t >= CORNER_TIME:
			_corner_t = 0.0
			if bool(rec.get("lash", false)):
				_lashing = true
				go_violent("lash_out")
			else:
				# Running around: makes a break for it, straight past you.
				_dash_to = clampf(global_position.x + dx + signf(dx) * 160.0, b.x, b.y)
				_set_state("dash")
	else:
		_corner_t = maxf(0.0, _corner_t - delta)


func _trader_tick(dx: float, dist: float, delta: float) -> void:
	# Keeps you at a careful distance; otherwise stands its ground and watches. With a deal on the
	# table it comes over to make it (to arm's length, never closer).
	_show_weapon(dist < TRADER_KEEP)
	if not offer.is_empty():
		if dist > OFFER_NEAR + 8.0:
			_walk_to(global_position.x + dx - signf(dx) * OFFER_NEAR, WALK * 1.5, delta)
		else:
			_play("Offer")             # a hand held out with it
		return
	if dist < TRADER_KEEP:
		var away := -signf(dx) if dx != 0.0 else 1.0
		_walk_to(global_position.x + away * (TRADER_KEEP - dist + 6.0), WALK, delta)
		if dist < TOO_CLOSE and not _said_close:
			_said_close = true
			say("too_close")
	else:
		_play("Idle")
		if dist > TOO_CLOSE * 2.2:
			_said_close = false


func _violent_tick(p: Node, dx: float, dist: float, p_ok: bool, delta: float) -> void:
	_show_weapon(true)
	if not p_ok:
		_play("Idle")
		return
	if dist > REACH:
		_walk_to(p.global_position.x - signf(dx) * (REACH - 6.0), CHARGE, delta, true)
	elif _attack_cd <= 0.0:
		_set_state("windup")
		animated_sprite.swing(WINDUP)              # the arm comes back: the blow lands with `_strike`
	else:
		_stand(true)


func _strike(p: Node, dist: float, p_ok: bool) -> void:
	if p_ok and dist <= REACH + 8.0 and p.has_method("receive_hit") and p.receive_hit(1):
		_blow_lands(p)
	_attack_cd = ATTACK_CD
	if _lashing:
		# A scared one only ever snaps ONCE, then it's running again.
		_lashing = false
		violent = false
		_set_state("flee")
		return
	_set_state("wary")


## Their blow landing on you: the sound of what they hit you with (the list the survivors use), a thud for a bare fist.
func _blow_lands(p: Node2D) -> void:
	var with := AllyCombat.kind_of(weapon)
	if with == "fists":
		EnemyVoice.blow(p)
	else:
		Foley.hit(p, with)


## Turns on the player (says `moment`, persisted).
func go_violent(moment: String = "attack") -> void:
	if is_dead:
		return
	if not violent:
		say(moment)
	violent = true
	_close_offer()
	if not _lashing:
		WorldState.update_resident(apartment_id, {"violent": true})


# --- the player going through their things ----------------------------------------------------

## loot_ui calls this for every search in this flat: "start" (opened a node) / "take" (took an item).
func on_scavenge(phase: String, apt_id: String) -> void:
	if is_dead or apt_id != apartment_id:
		return
	if ResidentWord.is_friend(rec):
		if phase == "start" and not _said_help_self:
			_said_help_self = true
			say("friend_search")
		return                        # what is theirs is yours
	_react_to_search(phase)
	# A scripted resident's beats 2 and 3: the first and second time you start searching (kept across re-entry).
	if phase == "start" and not script_lines.is_empty():
		var n: int = int(rec.get("searches", 0)) + 1
		rec["searches"] = n
		WorldState.update_resident(apartment_id, {"searches": n})
		if n <= 2:
			say_script(n)


func _react_to_search(phase: String) -> void:
	_provoked()
	match temper:
		"scared":
			if violent:
				return
			say("scavenge_beg" if phase == "start" else "item_taken")
		"hostile":
			if violent:
				return
			if phase == "take" or int(rec.get("warned", 0)) >= 1:
				go_violent("item_taken" if phase == "take" else "attack")
			else:
				rec["warned"] = 1
				WorldState.update_resident(apartment_id, {"warned": 1})
				say("scavenge_warn")
				_threat_t = 0.8
		_:
			if violent:
				return
			if phase == "take":
				if not offer.is_empty() or bool(rec.get("offered", false)):
					_close_offer()
					if bool(rec.get("turn", false)):
						go_violent("turned_hostile")
					else:
						say("trade_refused")
				return
			if bool(rec.get("traded", false)):
				say("leave_demand")
				return
			# A swap is something you talk about (round 87, the owner: "I don't think it should pop up until you speak to them"): going through their things only gets you told so, and the
			# first word with them after it is the swap they had in mind (`talk`).
			rec["offered"] = true                    # they've had their say: taking anything now is robbing them
			say("leave_demand")


## A trader puts a swap on the table: one of its goods for the best thing in your pack it wants.
func make_offer() -> bool:
	var goods: Array = rec.get("goods", [])
	var want = want_from_player()
	rec["offered"] = true                    # they've had their say: taking anything now is robbing them
	if goods.is_empty() or want == null:
		say("no_trade")
		return false
	offer = {"give": goods[0], "get": want}
	_offer_row.visible = true
	say("trade_offer", 6.0)
	return true


## The item in the player's pack this resident would take for its goods (null = nothing it wants).
func want_from_player():
	var goods: Array = rec.get("goods", [])
	if goods.is_empty():
		return null
	var in_hand = WorldState.get_instance_at(HUD.selected_slot) if HUD.selected_slot >= 0 else null
	var best = null
	var best_score := 0
	for inst in ResidentWord.fair_for(str(goods[0]["id"]), WANT_SCORE, goods.map(func(g): return str(g.get("id", "")))):
		var score: int = ResidentWord.worth(inst, WANT_SCORE) - (2 if inst == in_hand else 0)         # rather not the thing in your hand
		if score > best_score:
			best_score = score
			best = inst
	return best


func accept_trade() -> bool:
	if offer.is_empty() or is_dead:
		return false
	var p = _player()
	if p != null and absf(p.global_position.x - global_position.x) > OFFER_RANGE:
		HUD.show_feedback("Get closer to trade.")
		return false
	var inst = offer["get"]
	var idx: int = WorldState.inventory.find(inst)
	if idx < 0:
		_close_offer()
		return false
	var give: Dictionary = offer["give"]
	var held: int = HUD.selected_slot
	var had: int = inst.count
	var taken_n := _take_from_pack(inst)
	if not WorldState.add_to_inventory(str(give["id"]), int(give.get("amount", 0))):
		if WorldState.inventory.has(inst):
			inst.count = had
		else:
			WorldState.inventory.insert(idx, inst)          # never destroy the player's things
		HUD.selected_slot = held
		HUD.show_feedback("No room for it.")
		HUD.refresh_inventory()
		return false
	ResidentWord.credit(rec)          # a fair swap counts as helping them (the session's "NPCs aided" Valour, +4) — once each
	var goods: Array = rec.get("goods", [])
	for gi in goods.size():
		if goods[gi] is Dictionary and str(goods[gi].get("id", "")) == str(give["id"]):
			goods.remove_at(gi)
			break
	goods.append({"id": inst.item_id, "amount": taken_n if taken_n > 1 else 0})
	rec["goods"] = goods
	rec["traded"] = true
	WorldState.update_resident(apartment_id, {"goods": goods, "traded": true})
	WorldState.sync_overload()
	HUD.refresh_inventory()
	HUD.show_feedback("Traded your %s for %s." % [_item_name(inst.item_id), _item_name(str(give["id"]))])
	_close_offer()
	say("trade_done")
	return true


func decline_trade() -> void:
	if offer.is_empty():
		return
	_close_offer()
	say("trade_declined")


func _close_offer() -> void:
	offer = {}
	if _offer_row != null:
		_offer_row.visible = false
		_bubble.reset_size()


# --- talking (scripts/resident_word.gd) ----------------------------------------------------------

## Will they talk just now? Not while running, swinging or burning; a scared one only once you have stood off quietly (`settled`) or has nowhere left to run.
func can_talk() -> bool:
	if is_dead or violent or _enter_t > 0.0 or _fire.running or state in ["hurt", "windup", "dash", "flee"]:
		return false
	return temper != "scared" or ResidentWord.is_friend(rec) or settled or state == "cower"


func interact_ready() -> bool:
	var p = _player()
	if p == null or WorldState.loot_open or not can_talk() or not _player_reachable(p):
		return false
	return absf(p.global_position.x - global_position.x) <= (TALK_RANGE if offer.is_empty() else OFFER_RANGE)


func interact_x() -> float:
	return global_position.x


func interact_rank() -> int:
	return InteractArbiter.RANK_TALK


func _update_prompt() -> void:
	var near: bool = interact_ready() and InteractArbiter.answers(self, true)
	var word: String = "" if not near or _answers.open else ("[{interact}] Talk" if offer.is_empty() else "[{interact}] Trade")
	if word != _prompt:
		_prompt = word
		if word == "":
			HUD.hide_world_prompt(self)
	if word != "":
		HUD.show_world_prompt(self, word, animated_sprite.prompt_at())
	_answers.light_for_pad()
	if near:
		WorldState.claim_interact_for_talk()
		if Input.is_action_just_pressed("interact") and not TutorialManager.tutorial_guard_active() and InteractArbiter.take(self, true):
			if not offer.is_empty():
				accept_trade()
			elif _answers.open and _answers.pick != -1:
				_on_choice(_answers.pick)
			else:
				talk()


func _input(event: InputEvent) -> void:
	if _answers.step_from(event):
		get_viewport().set_input_as_handled()


## Talk to them: a line, and what you can say back.
func talk() -> String:
	if not can_talk():
		return ""
	settled = true                                 # you spoke, when you could have swung
	_set_state("wary")
	var line := ""
	if temper == "trader" and bool(rec.get("offered", false)) and not bool(rec.get("traded", false)) and not bool(rec.get("swap_put", false)) and want_from_player() != null:
		rec["swap_put"] = true                     # (once: turn it down and the next word is an ordinary one)
		make_offer()
		return last_line
	if ResidentWord.is_friend(rec):
		line = say("word_owed" if SurvivorWord.owed(rec) else "friend_chat")
	elif bool(rec.get("asked", false)):
		line = _say_item("need_again", _need())
	else:
		line = say("talk")
	_open_menu("")
	return line


func has_choices() -> bool:
	return _answers.open


func _need() -> String:
	return ResidentWord.need_of(rec, apartment_id)


func _open_menu(page: String) -> void:
	_menu = ResidentWord.menu(rec, apartment_id, page)
	_offer_answers(3 if page == "ask" else 1)


func _offer_answers(columns: int = 1) -> void:
	_answers.offer(_menu, columns)
	if _answers.open:
		_bubble.visible = true
	_bubble.reset_size()


func _hush() -> void:
	if _answers.open:
		_answers.close()
		_bubble.reset_size()


func _on_choice(i: int) -> void:
	if i < 0 or i >= _menu.size() or not bool(_menu[i]["enabled"]):
		return
	var id: String = str(_menu[i]["id"])
	var said := {}
	match id:
		"bye":
			_hush()
			_bubble_t = minf(_bubble_t, 0.6)
			return
		"back":
			_open_menu("")
			return
		"ask":
			say("word_ask")
			_open_menu("ask")
			return
		"need":
			rec["asked"] = true
			_say_item("need_ask", _need())
			HUD.show_feedback("Noted in your journal.")
			_open_menu("")
			return
		"give":
			give_need()
			return
		"trade":
			_menu_goods()
			return
		"spot": said = SurvivorWord.give_spot(rec)
		"tip": said = SurvivorWord.give_tip(rec)
		_:
			if id.begins_with("good:"):
				_menu_price(int(id.trim_prefix("good:")))
				return
			if id.begins_with("pay:"):
				_agree(int(id.trim_prefix("pay:")))
				return
			said = SurvivorWord.give_seen(rec, id.trim_prefix("item:"))
	_hush()
	if said.is_empty():
		return
	_say_filled(str(said["moment"]), said)
	_open_menu("")


## Hand over the one thing they are short of.
func give_need() -> bool:
	var inst := ResidentWord.carried(_need())
	if inst == null or is_dead or violent or ResidentWord.is_friend(rec):
		return false
	_take_from_pack(inst)
	WorldState.sync_overload()
	HUD.refresh_inventory()
	if temper != "trader":
		var goods: Array = rec.get("goods", [])
		goods.append({"id": inst.item_id, "amount": 0})
		rec["goods"] = goods
	ResidentWord.befriend(rec, apartment_id)
	_show_weapon(false)
	_hush()
	say("need_thanks", 3.5)
	_open_menu("")
	return true


## One of it out of the pack: a single unit of a stack of medicine (they stack), else the whole thing. Returns how many went.
func _take_from_pack(inst: ItemInstance) -> int:
	if inst.count > 1 and ItemData.get_item(inst.item_id).get("is_medical", false):
		inst.count -= 1
		return 1
	var idx: int = WorldState.inventory.find(inst)
	WorldState.remove_from_inventory(idx)
	if HUD.selected_slot == idx:
		HUD.selected_slot = -1
	elif HUD.selected_slot > idx:
		HUD.selected_slot -= 1
	return inst.count


func _menu_goods() -> void:
	say("goods")
	_menu = []
	var goods: Array = rec.get("goods", [])
	for i in goods.size():
		var n: int = int(goods[i].get("amount", 0))
		_menu.append({"id": "good:%d" % i, "label": _item_name(str(goods[i]["id"])) + (" x%d" % n if n > 1 else ""), "enabled": true, "hint": ""})
	_menu.append({"id": "back", "label": "Never mind", "enabled": true, "hint": ""})
	_offer_answers()


func _menu_price(i: int) -> void:
	var goods: Array = rec.get("goods", [])
	if i < 0 or i >= goods.size():
		return
	_good = goods[i]
	_payable = ResidentWord.fair_for(str(_good["id"]), WANT_SCORE, goods.map(func(g): return str(g.get("id", "")))).slice(0, PRICE_ROWS)
	say("price" if not _payable.is_empty() else "no_trade")
	_menu = []
	for k in _payable.size():
		_menu.append({"id": "pay:%d" % k, "label": "My %s" % _item_name(_payable[k].item_id), "enabled": true, "hint": ""})
	_menu.append({"id": "back", "label": "Never mind", "enabled": true, "hint": ""})
	_offer_answers()


func _agree(k: int) -> void:
	if k < 0 or k >= _payable.size():
		return
	_hush()
	offer = {"give": _good, "get": _payable[k]}
	if accept_trade():
		_open_menu("")
	else:
		_close_offer()


## A line with a thing's name in it ({item}).
func _say_item(moment: String, id: String) -> String:
	return _say_filled(moment, {"item": id, "floor": WorldState._apartment_floor(apartment_id)})


func _say_filled(moment: String, said: Dictionary) -> String:
	if say(moment) == "":
		return ""
	return _show(moment, SurvivorWord.fill(last_line, said, WorldState._apartment_floor(apartment_id)), 6.0)


# --- being hit ---------------------------------------------------------------------------------

func is_hurt() -> bool:
	return state == "hurt"


func receive_damage(amount: int, _damage_type: String = "") -> void:
	if is_dead:
		return
	current_hp -= maxi(amount, 0)
	WorldState.update_resident(apartment_id, {"hp": current_hp})
	if current_hp <= 0:
		_die()
		return
	say("hurt")
	_set_state("hurt")
	_hit_reaction()


func receive_hit_from_gun(outcome: String) -> void:
	match outcome:
		"headshot": receive_damage(99, "gun")
		"body": receive_damage(2, "gun")
		_: _hit_reaction()


func receive_push(force: float) -> void:
	if is_dead:
		return
	_push_v = clampf(force, -260.0, 260.0)
	_set_state("hurt")
	_hit_reaction()


func _hit_reaction() -> void:
	_provoked()
	_close_offer()
	rec["friend"] = false             # (hurt by you, or burnt: that is the end of it)
	if temper == "scared":
		if bool(rec.get("lash", false)) and not violent:
			_lashing = true
			violent = true
		return
	if not violent:
		violent = true
		if temper == "trader":
			say("turned_hostile")
		WorldState.update_resident(apartment_id, {"violent": true})


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	Foley.fall(self)
	current_hp = 0
	_close_offer()
	say("death", 2.5)
	remove_from_group("resident_target")
	remove_from_group(InteractArbiter.GROUP)
	_hush()
	HUD.hide_world_prompt(self)
	z_index = 0
	animated_sprite.fall()
	WorldState.update_resident(apartment_id, {"dead": true, "hp": 0, "x": global_position.x})
	if _lost_child():
		QuestBaby.on_parent_killed(self)
		return
	WorldState.add_run_trace("Killed someone still alive behind a locked door.")
	WorldState.note_resident_killed(apartment_id, global_position.x)   # they'll be back (a revenant, next run)
	# What they had: the weapon, then their pockets (what they traded you is in there too).
	if weapon != "":
		WorldState.drop_item_from(self, weapon)
	for g in rec.get("goods", []):
		WorldState.drop_item_from(self, str(g.get("id", "")), {"amount": int(g.get("amount", 0))})


func _lie_dead() -> void:
	is_dead = true
	state = "dead"
	z_index = 0
	animated_sprite.fall(false, true)


func _exit_tree() -> void:
	if _prompt != "":
		HUD.hide_world_prompt(self)
	if not is_dead and apartment_id != "":
		WorldState.update_resident(apartment_id, {"x": global_position.x, "hp": current_hp})


# --- helpers -----------------------------------------------------------------------------------

func _set_state(s: String) -> void:
	if s != state:
		state = s
		_state_t = 0.0


func _play(anim: String, restart: bool = false) -> void:
	if animated_sprite != null:
		animated_sprite.pose(anim, restart)


## On their feet: just standing, or - when they mean it - with the thing in the hand raised (bare hands: nothing to raise).
func _stand(ready_to_hit: bool = false) -> void:
	_play("Guard" if ready_to_hit and weapon != "" else "Idle")


func _face(dir: float) -> void:
	if animated_sprite != null:
		animated_sprite.face(dir)


func _move_by(step: float) -> void:
	var b := _leash()
	global_position.x = clampf(global_position.x + step, minf(b.x, global_position.x), maxf(b.y, global_position.x))      # (one outside their zone - a fire, a fight just over - walks back, never jumps)


## Walks toward x (clamped to the room). True once there. `ready_to_hit`: with the thing in the hand raised. Which way they FACE is not decided here: going the other way they step backwards.
func _walk_to(x: float, speed: float, delta: float, ready_to_hit: bool = false) -> bool:
	var b := _leash()
	var tx := clampf(x, b.x, b.y)
	var d := tx - global_position.x
	if absf(d) < 2.0:
		_stand(ready_to_hit)
		return true
	if _fire.bars(self, signf(d)):
		_stand(ready_to_hit)
		return false                   # flames in the way
	var step := signf(d) * minf(absf(d), speed * delta)
	_move_by(step)
	animated_sprite.stride(step / maxf(delta, 0.001), ready_to_hit and weapon != "")
	return false


## What they carry, out in the hand or put away (a thing too long for a pocket is in the hand anyway: NeighbourRig.TOO_BIG).
func _show_weapon(on: bool) -> void:
	animated_sprite.show_held(on)
