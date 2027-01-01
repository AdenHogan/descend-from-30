class_name Survivor
extends Area2D

# A SURVIVOR — one of the people the building still has (docs/NPC_AI.md). Who, where and with what: scripts/
# survivor_plan.gd (seeded, settled into WorldState.survivors, saved). How they THINK is here, and it is meant to
# be read: every frame the survivor perceives (the dead near it, the player), DECIDES one of a short list of NAMED
# behaviours by priority, and ACTS on it — and the behaviour it is in is shown as a tell (!, ?, …) and written in
# `behaviour`, so the player (and a test) can see exactly what it is doing and why.
#
#   DEFENDER (armed, corridor)      hold → alert → engage ⇄ help → (retreat → wounded) → return → hold
#   HIDER    (unarmed-ish, in a flat) hide → peek → trust ⇄ freeze → panic → relieved
#   WAITER   (by the lift)          wait (+ bangs in threes) → startle → calm ⇄ flee
#
# THEY FIGHT FOR SHOW (owner round 41: "NPCs are theatre dressing" — scripts/ally_combat.gd `performative`): their swings and
# shots flash the dead one white, the dead one's bites make them flinch, and NEITHER side loses a point; no gun runs dry. The
# player must still be the one who takes initiative, and what happens to a survivor is the PLAYER's doing: they die live only
# in a rescue they ignore (below), and which of them are still there in a later run is settled by whether the player stepped
# in. (With `AllyCombat.performative = false` the old half-damage fight comes back: real hits, real bites, finite rounds.)
# The dead still pick a survivor as prey when it is the nearer meal (AllyCombat / the zombie's _pick_prey).
#
# STANDING BY THEM (owner round 42): the player is what makes a survivor permanent. A defender the player backs up in a fight
# (`on_dead_down`: two of the dead put down near them while they are fighting) is HELPED — `SurvivorPlan.register_haven` remembers
# them, and from the next run the same person holds the same post on a floor with no dead (WorldState.havens). Someone saved from
# the dead (below) is remembered the same way, thanks the player with an item / scrap / money, and in later runs patches them up.
#
# A RESCUE is the one place a survivor can die (scripts/survivor_plan.gd `rescue_*`): they shout for help while three of the
# dead walk slowly at them; they fend them off for show, and only if the player lets it go on for too long are they overrun.
#
# SOFTLOCK-SAFE by construction, like a resident: an Area2D with NO collision layers — it never blocks or shoves
# the player, whatever it does. It is not in the "zombie" group, so no zombie system (memory, crowds, cans) treats
# it as one; zombies find it through the "survivor_prey" group instead.

const ENEMY_PLANE := preload("res://scripts/enemy_plane.gd")
const Tail := preload("res://scripts/bubble_tail.gd")
const GUNSHOT := preload("res://assets/audio/gunshot.wav")
const WALK := 42.0
const RUN := 150.0                 # flat out (round 60: people of Joe's own height - the 100 of the old, child-sized figures was a stroll on these legs)
const BACK_OFF := 80.0             # a gun-holder giving ground: backwards, the gun still up
const FEET_ROOM := 353.0           # room.ROOM_FEET_Y
const FEET_CORRIDOR := 419.0       # the corridor floor line (docs/Y_PLANES.md)
const BOUNDS_CORRIDOR := Vector2(150.0, 1190.0)

# --- shared timings / ranges ---
const HURT_TIME := 0.35
const WAVE_TIME := 1.6             # calling for help: this long with an arm up over the head
const BUBBLE_MIN := 1.6
const BUBBLE_GAP := 9.0           # SCREEN px between the drawn head and what they are saying: the tail and a sliver . It was 9 of the world's, 25 on screen
const TALK_RANGE := 66.0
const CORNERED_GAP := 52.0         # a zombie this close forces a fight, whatever the nerve
# --- defender ---
const SENSE := 340.0               # sees the dead this far along the lane
const LEASH := 250.0               # engages anything within this of its post …
const HELP_LEASH := 400.0          # … or this far when it is going to the player's aid
const HELP_NEAR_PLAYER := 330.0    # the player must be this close for it to bother
const REACT_TIME := 0.55           # from spotting one to committing (the "!" beat)
const WINDUP := 0.35
const RETREAT_FRAC := 0.35         # below this share of its health it falls back
const RECOVER_QUIET := 6.0         # calm for this long and a wounded one gets back up
const SCAN_MIN := 3.5
const SCAN_MAX := 6.0
const GUN_STAND_OFF := 150.0       # a gun-holder likes this much room, and backs off if closed on
const SHOT_NOISE := 900.0          # a survivor's REAL gunshot carries this far (the floor hears; other floors do not)
const SHOW_SHOT_NOISE := 420.0     # … a pretend one only a little way: the show must not drag the whole floor to a corridor post
const MELEE_NOISE := 120.0
const FLINCH_TIME := 0.25          # a bite they feel and shrug off (performative)
const SWARM_GAP := 64.0            # a dead one this close is ON a rescue survivor — the clock to being overrun runs
const HURT_SAY_GAP := 5.0          # …and they do not cry out at every one
const FIGHT_HOLD := {"defender": 40.0, "hider": 26.0, "waiter": 26.0}      # s of one of the dead being ON them (SWARM_GAP) before an unhelped fight is lost (owner round 58)
const FAILING_GAP := 7.0           # s between their calls once half of that is gone
const AID_KILLS := 2               # the dead put down near a fighting defender before it counts as the player standing by them
const AID_RANGE := 320.0           # …"near" being this far from the defender along the lane
const AID_FIGHTING := ["alert", "engage", "help", "retreat", "freeze", "panic", "cower", "flee"]     # behaviours that mean a fight is on (or that they are running from one)
# --- hider ---
const PEEK_RANGE := 170.0
const TRUST_NEAR := 84.0
const TRUST_TIME_SCAV := 1.4       # you came in with your weapon down
const TRUST_TIME_COMBAT := 3.2     # you came in with it drawn
const FREEZE_RANGE := 230.0
const PANIC_RANGE := 84.0
const SCREAM_NOISE := 380.0
const SCREAM_COOLDOWN := 7.0
# --- waiter ---
const BANG_MIN := 22.0
const BANG_MAX := 34.0
const BANG_GAP := 0.55
const BANG_NOISE := 300.0
const WORK_GAP := 84.0              # nearer than this somebody working (`_works`) turns round to you
const STARTLE_RANGE := 96.0
const CALM_TIME := 1.2
const FLEE_RANGE := 200.0

var rec: Dictionary = {}
var key: String = ""
var role: String = "hider"
var weapon: String = ""
var kind: String = "fists"            # AllyCombat.kind_of(weapon)
var ammo: int = 0
var current_hp: int = 3
var max_hp: int = 3
var is_dead: bool = false
var look: int = 1
var post: float = 0.0
var feet_y: float = FEET_ROOM
var scenery: bool = false              # a pan backdrop's frozen copy: visible, does nothing until wake()
var on_fire: bool = false              # (never set — fire code that asks finds a field)
# the balcony-plane fields every actor carries (scripts/enemy_plane.gd reads them) — a survivor is always on the floor
var on_balcony_plane: bool = false
var balcony_center_x: float = 0.0
@warning_ignore("unused_private_class_variable")
var _plane_climb: int = 0

var behaviour: String = ""             # the named behaviour it is in right now (tests, tells and the journal read this)
var target: Node2D = null              # whom it is fighting
var last_moment: String = ""
var last_line: String = ""

var animated_sprite: NeighbourRig = null           # the body (scripts/neighbour_rig.gd): poses, legs, what is in the hand
var tell: AiTell = null
var _bubble_layer: CanvasLayer = null
var _tail_x: float = 0.0           # where the head is under the words
var _bubble: PanelContainer = null
var _bubble_label: Label = null
var _bubble_t: float = 0.0
var _talk_pill := false
var _answers: SpeechAnswers = null
var _gun_player: AudioStreamPlayer2D = null
var _melee_player: AudioStreamPlayer2D = null
var _last_by_moment: Dictionary = {}

var _t: float = 0.0
var _b_t: float = 0.0                  # time in the current behaviour
var _cd: float = 0.0                   # attack cooldown
var _wind: float = -1.0                # >= 0 while winding up a strike
var _carry: float = 0.0                # the fraction of damage carried between swings (AllyCombat.take_swing)
var _react: float = 0.0                # defender: the alert beat
var _scan_t: float = 3.0
var _face: float = 1.0
var _beat: float = 1.0                 # (a patrol) which end they are walking to
var _turned: bool = false              # ... and whether they are standing at the other
var _quiet_t: float = 0.0              # time with no threat in sense
var _said: Dictionary = {}             # one-shot lines this encounter (reset when the threat clears)
var rescuing: bool = false             # a rescue is ON: shouting for help while the dead walk at them (SurvivorPlan.rescue_status)
var _peril: float = 0.0                # seconds of being swarmed left before they are overrun
var _shout_t: float = 1.2
var _nudge_t: float = 5.0
var _flail_t: float = 0.0
var _wave_t: float = 0.0                           # calling for help with an arm up, for this long yet
var _touched: bool = false             # one of the dead has been ON them in this fight
var _failing_t: float = 0.0
var _choices_list: Array = []          # what the answers under the line are (SurvivorWord.menu)
var _pick: int:                        # the answer lit for a controller
	get: return _answers.pick
var at_door: float = 0.0               # (quest 007) how long they have stood at their own door
var _coming: float = -1.0              # ... not out of the stairwell / the door yet: this long still
var _leaving: float = NAN              # ... on their way out of sight at this x
var _barred_t: float = 0.0             # ... stood at flames with you on the other side
var _aid_kills: int = 0                # the dead put down near this defender while it was fighting (AID_KILLS makes it helped)
var _hurt_t: float = 0.0
var _hurt_say_cd: float = 0.0
var _trust_t: float = 0.0
var _scream_cd: float = 0.0
var _bang_t: float = 12.0
var _bangs_left: int = 0
var _bang_gap: float = 0.0
var _calm_t: float = 0.0
var _retreat_x: float = 0.0
var _push_v: float = 0.0
var _fire := FireFear.new()
var _rng := RandomNumberGenerator.new()
var _talk_near: bool = false
var _met_logged: bool = false
var knocks: int = 0                    # how many times the waiter has knocked (tests count the threes)
## Set by a quest (scripts/quests.gd): when non-empty, talking to this person is the quest's conversation.
var quest_id: String = ""


## Lays a survivor into `parent` from its record. `feet` is the walking line of the place (353 in a flat, 419 in the
## corridor); `x` < 0 uses the record's own spot. `as_scenery` = a pan backdrop's frozen copy.
static func spawn(parent: Node, record: Dictionary, feet: float, x: float = -1.0, as_scenery: bool = false) -> Survivor:
	var n := Survivor.new()
	n.name = "Survivor_" + str(record.get("role", "x"))
	n.rec = record
	n.feet_y = feet
	var px: float = x if x >= 0.0 else float(record.get("x", -1.0))
	if px < 0.0:
		px = float(record.get("post", 600.0))
	n.position = Vector2(px, feet)
	n.scenery = as_scenery
	parent.add_child(n)
	return n


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
	z_index = 1
	add_to_group("survivor")
	add_to_group(InteractArbiter.GROUP)          # [Talk] is one of the things that can answer [interact]; the nearest answers (interact_ready)
	key = str(rec.get("key", ""))
	role = str(rec.get("role", "hider"))
	weapon = str(rec.get("weapon", ""))
	ammo = int(rec.get("ammo", 0))
	look = int(rec.get("look", 1))
	max_hp = int(rec.get("max_hp", 3))
	current_hp = int(rec.get("hp", max_hp))
	post = float(rec.get("post", global_position.x))
	quest_id = str(rec.get("quest", "")) if Quests.is_giver(rec) else ""
	if Quests.completed(quest_id) and str(Quests.def(quest_id).get("kind", "")) == "breach":
		quest_id = ""                                 # (Quests.choose: that one is over, they are somebody you saved)
	kind = AllyCombat.kind_of(weapon)
	if kind == "gun" and ammo <= 0 and not AllyCombat.performative:
		kind = "fists"
	_rng.seed = hash(key + str(WorldState.master_seed))
	_scan_t = _rng.randf_range(SCAN_MIN, SCAN_MAX)
	_bang_t = _rng.randf_range(BANG_MIN * 0.5, BANG_MAX * 0.5)
	_face = -1.0 if post > 600.0 else 1.0
	# a stand-in shape: drop_item_from reads the feet off it (like a resident). No layers, so it can touch nothing.
	var cs := CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = Vector2(16, 48)
	cs.shape = shape
	cs.position = Vector2(0, -24)
	add_child(cs)
	_build_sprite()
	_build_audio()
	_build_bubble()
	tell = AiTell.attach(self, NeighbourRig.TALL, animated_sprite)              # over the DRAWN head (the number is only the fallback for art that cannot be read)
	if bool(rec.get("dead", false)):
		_lie_dead()
		return
	if role != "patient" and not _is_safe() and not (role == "walker" and QuestWalk.is_home()):
		add_to_group("survivor_prey")                 # (a bitten man on his back is not a meal the dead go for)
	_set_behaviour({"hider": "hide", "waiter": "wait", "host": "plead", "patient": "lie", "walker": "beside"}.get(role, "hold"))
	match SurvivorPlan.rescue_status(rec):
		"open":
			rescuing = true                                # the event is on (a frozen backdrop copy starts when it wakes)
			_peril = float(rec.get("peril", SurvivorPlan.RESCUE_HOLD))
			_set_behaviour("shout")
		"saved":
			_set_behaviour("trust" if role == "hider" else "hold")      # they know who you are
	if scenery:
		add_to_group("pan_scenery")        # building_floors._make_inert keeps scenery processing (the idle animation)
		set_physics_process(false)
		set_process(false)


## A pan backdrop has committed: the frozen copy becomes a real survivor.
func wake() -> void:
	if not scenery:
		return
	scenery = false
	if not is_dead:
		set_physics_process(true)
		set_process(true)


# --- building the body ---------------------------------------------------------------------------

func _build_sprite() -> void:
	animated_sprite = NeighbourRig.make(look, weapon)
	add_child(animated_sprite)
	GroundShadow.attach_at_origin(self, animated_sprite, NeighbourRig.SHADOW)
	if bool(rec.get("baby", false)):
		take_baby()
	animated_sprite.face(_face)
	# how they already are when you come upon them (nobody is seen getting down into it)
	if role == "patient":
		_play("Sit", true)
	elif role == "host" and str(rec.get("mood", "")) == "mourn":
		_play("Kneel", true)
	elif role == "hider" and str(rec.get("rescue", "")) == "":
		_play("Crouch", true)
	elif role == "waiter" or _works():
		_face_lift()


func _build_audio() -> void:
	_gun_player = AudioStreamPlayer2D.new()
	_gun_player.name = "Gunshot"
	_gun_player.stream = GUNSHOT
	_gun_player.volume_db = -9.0
	_gun_player.max_distance = 900.0
	add_child(_gun_player)
	_melee_player = AudioStreamPlayer2D.new()
	_melee_player.name = "Melee"
	_melee_player.volume_db = -8.0
	_melee_player.max_distance = 500.0
	add_child(_melee_player)


func _build_bubble() -> void:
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
	_bubble_label = Words.spoken({"defender": Words.FRIEND, "hider": Words.PALE, "waiter": Words.TRADE}.get(role, Words.CREAM), 260.0)
	vb.add_child(_bubble_label)
	_answers = SpeechAnswers.new()
	_answers.chosen.connect(_on_choice)
	vb.add_child(_answers)
	_bubble.visible = false
	_bubble_layer.add_child(_bubble)
	_bubble.add_to_group("hud_widget_extra")          # HUD.pointer_over_widget: a click on a choice is not also a swing / a walk
	_bubble.add_to_group("speech_bubble")            # HUD._position_dialogue: the player's own bubble steps clear of it


# --- speech --------------------------------------------------------------------------------------

static var _lines: Dictionary = {}

## The dialogue (data/survivor_dialogue.json), loaded once. Owner-authored.
static func lines() -> Dictionary:
	if _lines.is_empty():
		var path := "res://data/survivor_dialogue.json"
		if FileAccess.file_exists(path):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				_lines = parsed
	return _lines


## Says a line for `moment` (this role's pool, else the shared one); never the same line twice running; "" = silent.
func say(moment: String, hold: float = 0.0) -> String:
	var pool = lines().get(role, {}).get(moment, null)
	if not (pool is Array) or pool.is_empty():
		pool = lines().get("all", {}).get(moment, [])
	if not (pool is Array) or pool.is_empty():
		return ""
	var i: int = _rng.randi() % pool.size()
	if pool.size() > 1 and i == int(_last_by_moment.get(moment, -1)):
		i = (i + 1) % pool.size()
	_last_by_moment[moment] = i
	return _show(moment, str(pool[i]).replace("{player}", WorldState.character_display_name(WorldState.current_character())), hold)


func say_once(moment: String) -> String:
	if _said.has(moment):
		return ""
	_said[moment] = true
	return say(moment)


## A line that is not from the pools (a quest's conversation).
func say_text(moment: String, text: String, hold: float = 0.0) -> String:
	return _show(moment, text.replace("{player}", WorldState.character_display_name(WorldState.current_character())), hold)


func _show(moment: String, line: String, hold: float) -> String:
	last_moment = moment
	last_line = line
	_bubble_label.text = line
	_bubble.visible = true
	_bubble.reset_size()
	_bubble_t = maxf(hold, BUBBLE_MIN + 0.05 * line.length())
	Babble.say(self, look, line, Babble.mood_of(moment, line))
	return line


func _update_bubble(delta: float) -> void:
	if not _bubble.visible:
		return
	if _answers.open:
		_bubble_t = maxf(_bubble_t, 0.5)               # an open question stays up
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


# --- perception ----------------------------------------------------------------------------------

func _player() -> Node2D:
	var p = get_tree().get_first_node_in_group("player")
	return p if p is Node2D and is_instance_valid(p) else null


func _player_gap() -> float:
	var p := _player()
	if p == null or ("is_dead" in p and p.is_dead):
		return INF
	return AiMind.gap(self, p)


## The living dead this survivor can see, nearest first: [{"z": node, "gap": px}], within `rng` along the lane.
func _threats(rng: float) -> Array:
	var out: Array = []
	for z in get_tree().get_nodes_in_group("zombie"):
		if not AiMind.present(z) or z.get("tutorial_scripted") == true:
			continue
		var g := AiMind.gap(self, z)
		if g <= rng:
			out.append({"z": z, "gap": g})
	out.sort_custom(func(a, b): return float(a["gap"]) < float(b["gap"]))
	return out


func _bounds() -> Vector2:
	var room = get_parent()
	if room != null:
		var l = room.get("wall_foot_left")
		var r = room.get("wall_foot_right")
		if l != null and r != null and float(r) > float(l) + 100.0:
			return Vector2(float(l) + 18.0, float(r) - 18.0)
	return BOUNDS_CORRIDOR


func _zombie_half(z: Node) -> float:
	var cs = z.get_node_or_null("CollisionShape2D")
	if cs != null and cs.shape != null:
		if cs.shape is RectangleShape2D:
			return cs.shape.size.x * 0.5
		if cs.shape is CapsuleShape2D or cs.shape is CircleShape2D:
			return cs.shape.radius
	return 10.0


# --- the frame -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_update_bubble(delta)
	_update_prompt()


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_t += delta
	_b_t += delta
	_cd = maxf(0.0, _cd - delta)
	_scream_cd = maxf(0.0, _scream_cd - delta)
	_hurt_say_cd = maxf(0.0, _hurt_say_cd - delta)
	if _between(delta):
		return
	if rescuing:
		_tick_peril(delta)                                 # (before the flinch below: bites must not buy them time)
	else:
		_tick_fight_clock(delta)
	if is_dead:
		return
	if not _met_logged:
		_met_logged = true
		var met: int = int(rec.get("met", 0))
		rec["met"] = met + 1
		WorldState.update_survivor(key, {"met": met + 1})
	if _push_v != 0.0:
		_move_by(_push_v * delta)
		_push_v = move_toward(_push_v, 0.0, 600.0 * delta)
	if _hurt_t > 0.0:
		_hurt_t -= delta
		_play("Hurt")
		if _hurt_t <= 0.0:
			_play("Idle", true)
		return
	var flames: float = _dare(_fire.tick(self, delta, _bounds()), delta) if FIGHT_HOLD.has(role) or role == "walker" else 0.0      # (Ethel will not leave him, and he cannot get up)
	if FIGHT_HOLD.has(role) and _fire.burns(self):
		_flinch()
	if flames != 0.0:
		_flee_fire(flames, delta)
	elif rescuing:
		_tick_rescue(delta)
	elif _answers.open and quest_id == "" and _threats(SENSE).is_empty():
		_play("Idle")                                      # in the middle of a conversation: they stand and look at you
		if _player() != null:
			_face = AiMind.facing(global_position.x, _player().global_position.x, _face)
	else:
		if quest_id == "":
			hide_choices()
		match role:
			"defender": _tick_defender(delta)
			"hider": _tick_hider(delta)
			"waiter": _tick_waiter(delta)
			"host": _tick_host(delta)
			"patient": _tick_patient(delta)
			"walker": QuestWalk.tick(self, delta)
			_: _set_behaviour("hold")
	_tick_choices()
	animated_sprite.face(_face)


## Fire comes before everything, the dead included: straight away from it, whatever they were doing.
func _flee_fire(dir: float, delta: float) -> void:
	_set_behaviour("flee")
	_wind = -1.0
	hide_choices()
	if _b_t > 0.2:
		say_once("fire")
	var b := _bounds()
	_walk_to(b.y if dir > 0.0 else b.x, RUN, delta)


## One named behaviour at a time; changing it resets its clock and sets the tell.
func _set_behaviour(b: String) -> void:
	if b == behaviour:
		return
	behaviour = b
	_b_t = 0.0
	match b:
		"alert", "startle":
			tell.show_mark("alert", 0.9)
		"retreat", "wounded", "freeze", "panic", "flee":
			tell.show_mark("fear", 1.6)
		_:
			pass


# =============================== DEFENDER ===============================================
#
# Pattern (what the player learns): it HOLDS its post and scans; the moment one of the dead is sighted it turns,
# marks "!" and calls it (a half-second beat), then goes at whatever is within its leash — preferring the one that is
# on someone (the player, another survivor) over the one that is merely standing there. It does not chase into the
# dark: beyond its leash it only watches, unless the player is in the fight, in which case the leash stretches to
# reach them. Below a third of its health it falls back from the dead and tends its wounds until things are quiet;
# it fights again only if something corners it. A gun-holder keeps its distance, backs off when closed on, and with
# no rounds left becomes a retreater.

func _tick_defender(delta: float) -> void:
	var threats := _threats(SENSE)
	var player_gap := _player_gap()
	var can_fight: bool = kind != "fists" and not (kind == "gun" and ammo <= 0 and not AllyCombat.performative)
	var wounded: bool = float(current_hp) <= float(max_hp) * RETREAT_FRAC
	var cornered: Dictionary = {}
	if not threats.is_empty() and float(threats[0]["gap"]) <= CORNERED_GAP:
		cornered = threats[0]
	if threats.is_empty():
		_quiet_t += delta
		_said.erase("spot")
		_said.erase("help")
	else:
		_quiet_t = 0.0

	# 1. SURVIVE — fall back when hurt or out of rounds (unless something has it pinned).
	if (wounded or not can_fight) and cornered.is_empty():
		_wind = -1.0
		if threats.is_empty():
			if wounded and _quiet_t < RECOVER_QUIET:
				_set_behaviour("wounded")        # tending its wounds until it has been quiet a while
				_show_weapon(false)
				_play("Wounded")
				return
			if behaviour in ["wounded", "retreat"]:
				say_once("recovered")
			_idle_at_post(delta, false)          # quiet again: back on its feet at the post
			return
		if behaviour != "retreat":
			_set_behaviour("retreat")
			if wounded:
				say_once("wounded")
		_retreat(threats, delta)
		return

	# …pinned with nothing to fight with: arms over the head, not swinging at the air.
	if not can_fight and not cornered.is_empty():
		_set_behaviour("cower")
		_face = AiMind.facing(global_position.x, cornered["z"].global_position.x, _face)
		_play("Cower")
		return

	# 2. FIGHT — choose a target inside the leash.
	var tgt := _pick_target(threats, player_gap, cornered)
	if tgt != null:
		target = tgt
		if behaviour not in ["engage", "help"]:
			# the "!" beat before it commits
			if behaviour != "alert":
				_set_behaviour("alert")
				_react = REACT_TIME
				_face = AiMind.facing(global_position.x, tgt.global_position.x, _face)
				say_once("spot")
				_show_weapon(true)
			_react -= delta
			if _react > 0.0 and cornered.is_empty():
				_stand(true)
				return
		var helping: bool = absf(tgt.global_position.x - post) > LEASH
		_set_behaviour("help" if helping else "engage")
		if helping:
			say_once("help")
		else:
			say_once("engage")
		_fight(tgt, delta)
		return
	target = null

	# 3. WATCH — something in sight but out of leash: face it, stay put.
	_wind = -1.0
	if not threats.is_empty():
		var z: Node2D = threats[0]["z"]
		_face = AiMind.facing(global_position.x, z.global_position.x, _face)
		if behaviour != "alert":
			_set_behaviour("alert")
			_react = REACT_TIME
			say_once("spot")
		_show_weapon(true)
		_stand(true)
		return

	# 4. RETURN / HOLD.
	if behaviour in ["engage", "help", "alert", "retreat", "wounded"]:
		if _quiet_t > 1.0:
			say_once("clear")
		_set_behaviour("return")
	if behaviour == "return":
		if absf(global_position.x - post) > 6.0:
			_face = AiMind.facing(global_position.x, post, _face)
			_walk_to(post, WALK * 1.4, delta)
			_show_weapon(false)
			return
		_set_behaviour("hold")
	_idle_at_post(delta, false)
	_hold_chatter()


func _idle_at_post(delta: float, hurt: bool) -> void:
	_set_behaviour("hold" if not hurt else "wounded")
	_show_weapon(false)
	if hurt:
		_play("Wounded")
		return
	if bool(rec.get("patrol", false)):
		_patrol(delta)
		return
	if absf(global_position.x - post) > 6.0:
		_walk_to(post, WALK, delta)
		return
	if _works() and not has_choices() and _player_gap() > WORK_GAP:
		_work(delta)
		return
	_play("Idle")
	if _works():
		_face = AiMind.facing(global_position.x, _player().global_position.x, _face)
		return
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = _rng.randf_range(SCAN_MIN, SCAN_MAX)
		_face = -_face                       # a slow look the other way: the "holding the post" pattern


## The parent on the floor they keep (quest 003): one end to the other and back, a stop and a look at each, the gun in the hand. They stand for you.
func _patrol(delta: float) -> void:
	_show_weapon(true)
	if _player_gap() < WORK_GAP or has_choices():
		_play("Idle")
		_face = AiMind.facing(global_position.x, _player().global_position.x, _face)
		return
	if _scan_t > 0.0 and _turned:
		_scan_t -= delta
		_play("Idle")
		return
	_turned = false
	if _walk_to(QuestBaby.PATROL.y if _beat > 0.0 else QuestBaby.PATROL.x, WALK * 0.8, delta):
		_beat = -_beat
		_turned = true
		_scan_t = _rng.randf_range(SCAN_MIN, SCAN_MAX)


## The baby goes onto their front.
func take_baby() -> void:
	BabyBundle.on_rig(animated_sprite)


## Somebody with a job in the wall behind them (quest 004's maintenance worker at the lift's wiring): back to us, a hand up to it now and then.
func _works() -> bool:
	return bool(rec.get("works", false))


func _work(delta: float) -> void:
	_face = 1.0
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = _rng.randf_range(SCAN_MIN, SCAN_MAX)
		_play("Knock", true)
	elif not (animated_sprite.animation == &"Knock" and animated_sprite.is_playing()):
		_play("Wait")


func _hold_chatter() -> void:
	# Say hello once when the player first comes close; a thanks if they have been fighting alongside.
	var g := _player_gap()
	if g < 120.0 and QuestBaby.steps_up(quest_id):
		_said["greet"] = true                      # (this IS their hello)
		talk()
		return
	if g < 140.0 and not _said.has("greet"):
		_said["greet"] = true
		var hail: String = str(Quests.def(quest_id).get("hail", "")) if quest_id != "" and not Quests.started(quest_id) else ""
		if hail != "":                                 # a quest's own first words, called across the corridor
			say_text("quest", hail)
			return
		say("haven" if bool(rec.get("patrol", false)) else "greet" if int(rec.get("met", 0)) <= 1 else "greet_again")
		_face = AiMind.facing(global_position.x, _player().global_position.x, _face)


## The threat to fight now, or null. Inside the leash only (stretched when it is helping the player); the dead that
## are on someone come first; a current target is kept while it stays reasonable (no flicker between two).
func _pick_target(threats: Array, player_gap: float, cornered: Dictionary) -> Node2D:
	if not cornered.is_empty():
		return cornered["z"]
	if kind == "fists":
		return null
	var best: Node2D = null
	var best_score := INF
	for t in threats:
		var z: Node2D = t["z"]
		var from_post: float = absf(z.global_position.x - post)
		var leash := LEASH
		if player_gap <= HELP_NEAR_PLAYER and _is_on_someone(z):
			leash = HELP_LEASH
		if from_post > leash:
			continue
		var score: float = float(t["gap"])
		if _is_on_someone(z):
			score -= 140.0
		if z.has_method("is_hurt") and z.is_hurt():
			score += 40.0                    # work through the unhurt first, like the player's own rule
		if z == target:
			score -= 40.0                    # sticky
		if score < best_score:
			best_score = score
			best = z
	return best


## Is this one of the dead currently going for the player or a survivor?
func _is_on_someone(z: Node) -> bool:
	var prey = z.get("prey")
	return prey != null and is_instance_valid(prey) and prey != self


func _fight(z: Node2D, delta: float, hold: bool = false) -> void:
	var g := AiMind.gap(self, z)
	_face = AiMind.facing(global_position.x, z.global_position.x, _face)
	_show_weapon(true)
	if _wind >= 0.0:
		_wind += delta
		if _wind >= WINDUP:
			_wind = -1.0
			_strike(z)
		return
	if kind == "gun":
		_gun_tactic(z, g, delta)
		return
	var reach := AllyCombat.reach(kind) + _zombie_half(z)
	if g > reach * 0.92:
		# Closing in. If the dead one is already coming and close, let it arrive: stand ground, strike first at reach.
		var coming: bool = z.get("prey") == self or (z.get("state") == "chase" and g < reach + 70.0)
		if hold or (coming and g < reach + 70.0):
			_stand(true)                           # (a rescue holds its ground: they stand and fend, they do not go out to meet them)
		else:
			_walk_to(z.global_position.x - signf(z.global_position.x - global_position.x) * (reach * 0.8), WALK * 1.5, delta, true)
	elif _cd <= 0.0:
		_draw_back()
	else:
		_stand(true)


## The swing (or the shot) starts: it lands WINDUP from now, and so does the drawing's.
func _draw_back() -> void:
	_wind = 0.0
	animated_sprite.swing(WINDUP, kind == "gun")


func _gun_tactic(z: Node2D, g: float, delta: float) -> void:
	if g < GUN_STAND_OFF * 0.55:
		_back_off(z, delta)                      # closed on: give ground, then shoot
		return
	if g > AllyCombat.GUN_RANGE:
		_walk_to(z.global_position.x - signf(z.global_position.x - global_position.x) * (AllyCombat.GUN_RANGE - 20.0), WALK * 1.4, delta, true)
		return
	if _cd <= 0.0:
		_draw_back()
	else:
		_stand(true)


func _back_off(z: Node2D, delta: float) -> void:
	var b := _bounds()
	var away := -signf(z.global_position.x - global_position.x)
	if away == 0.0:
		away = 1.0
	var wall: float = b.y if away > 0.0 else b.x
	if absf(wall - global_position.x) < 10.0:
		_stand(true)
		if _cd <= 0.0:
			_draw_back()
		return
	_walk_to(wall, BACK_OFF, delta, true, true)


## The moment the swing / shot lands.
func _strike(z: Node2D) -> void:
	if not AiMind.present(z):
		return
	_cd = AllyCombat.cooldown(kind)
	if kind == "gun":
		_shoot(z)
		return
	var g := AiMind.gap(self, z)
	_play_melee_sound()
	WorldState.emit_noise(global_position, MELEE_NOISE, 0.5, false)
	if g > AllyCombat.reach(kind) + _zombie_half(z) + 8.0:
		return                                   # it moved out of reach during the wind-up
	var s := AllyCombat.take_swing(_carry, kind)
	_carry = float(s["carry"])
	var amount: int = int(s["amount"])
	if AllyCombat.performative:
		if amount > 0 and z.has_method("show_hit"):
			z.show_hit()                             # the flash of a blow, none of its weight
		return
	if amount > 0 and z.has_method("receive_damage"):
		z.receive_damage(amount, AllyCombat.damage_type(kind))
		Foley.hit(z, kind, -10.0)


func _shoot(z: Node2D) -> void:
	var pretend: bool = AllyCombat.performative
	if not pretend:
		ammo -= 1
		rec["ammo"] = ammo
		WorldState.update_survivor(key, {"ammo": ammo})
	_gun_player.pitch_scale = _rng.randf_range(0.95, 1.05)
	_gun_player.play()
	MuzzleFlash.fire(animated_sprite.held)
	WorldState.emit_noise(global_position, SHOW_SHOT_NOISE if pretend else SHOT_NOISE, 4.0, false)
	var g := AiMind.gap(self, z)
	if AllyCombat.gun_hits(g, _rng.randf()):
		if pretend:
			if z.has_method("show_hit"):
				z.show_hit()                         # a hit that only LOOKS like one
		else:
			var s := AllyCombat.take_swing(_carry, "gun")
			_carry = float(s["carry"])
			if int(s["amount"]) > 0 and z.has_method("receive_damage"):
				z.receive_damage(int(s["amount"]), "bullet")
				Foley.hit(z, "bullet", -10.0)
	if ammo <= 0 and not pretend:
		kind = "fists"
		say("out_of_ammo")


func _retreat(threats: Array, delta: float) -> void:
	var b := _bounds()
	var z: Node2D = threats[0]["z"]
	var away := -signf(z.global_position.x - global_position.x)
	if away == 0.0:
		away = 1.0
	_retreat_x = b.y - 30.0 if away > 0.0 else b.x + 30.0
	_face = AiMind.facing(global_position.x, z.global_position.x, _face)    # (turns and runs, and faces it again once there is nowhere left to go)
	_show_weapon(false)
	if absf(_retreat_x - global_position.x) > 6.0:
		_walk_to(_retreat_x, RUN, delta)
	elif float(current_hp) <= float(max_hp) * RETREAT_FRAC:
		_play("Wounded")
	else:
		_crouch()


## Down low and quiet. (Cowering, with the arms over the head, is for somebody who has been found: _play("Cower").)
func _crouch() -> void:
	_play("Crouch")


## On their feet: just standing, or - with something to fight with and somebody to fight - with it raised.
func _stand(ready_to_hit: bool = false) -> void:
	if not ready_to_hit or weapon == "" or kind == "fists":
		_play("Idle")
	else:
		_play("Aim" if kind == "gun" else "Guard")


# =============================== HIDER ==================================================
#
# Pattern: it HIDES — crouched at the back of the flat. Walk in quietly and it PEEKS, then (the sooner the more
# harmless you look: weapon down) comes to TRUST you and will talk. If one of the dead gets within earshot it
# FREEZES, holding its breath — stillness is the clever thing and it knows it. Found (the dead one on it, or
# right on top of it) it PANICS: bolts for the far wall screaming, which the dead hear. Cornered it cowers, and
# a knife, if it has one, comes out. When the dead are gone it is RELIEVED, and trusts.

func _tick_hider(delta: float) -> void:
	var threats := _threats(FREEZE_RANGE * (1.25 if behaviour in ["freeze", "panic", "cower"] else 1.0))     # (hysteresis: no flicker at the edge)
	var player_gap := _player_gap()
	var near_dead: Dictionary = threats[0] if not threats.is_empty() else {}
	var frightened: bool = behaviour in ["freeze", "panic", "cower"]

	# Found: the dead one is on it, or has it as prey.
	var found := false
	if not near_dead.is_empty():
		var z: Node2D = near_dead["z"]
		# Once it has run it keeps running while the dead one is still near (no flicker between running and freezing).
		found = float(near_dead["gap"]) <= PANIC_RANGE or z.get("prey") == self \
			or behaviour in ["panic", "cower"]
	if found:
		_hider_panic(near_dead, delta)
		return
	if not near_dead.is_empty() and (float(near_dead["gap"]) <= FREEZE_RANGE or frightened):
		_set_behaviour("freeze")
		say_once("freeze")
		_face = AiMind.facing(global_position.x, near_dead["z"].global_position.x, _face)
		_crouch()
		return
	if frightened and near_dead.is_empty():
		_said.erase("freeze")
		_set_behaviour("relieved")
		say_once("relieved")
	if behaviour == "relieved":
		_play("Idle")
		if _b_t > 2.4:
			_set_behaviour("trust")
		return
	_said.erase("freeze")

	var scav: bool = WorldState.is_scavenge_mode
	if player_gap <= PEEK_RANGE:
		_face = AiMind.facing(global_position.x, _player().global_position.x, _face)
		if behaviour == "hide":
			_set_behaviour("peek")
			_trust_t = 0.0
			say_once("peek")
		if behaviour == "peek":
			_play("Idle")
			if player_gap <= TRUST_NEAR:
				_trust_t += delta
				if _trust_t >= (TRUST_TIME_SCAV if scav else TRUST_TIME_COMBAT):
					_set_behaviour("trust")
					say_once("trust")
			else:
				_trust_t = maxf(0.0, _trust_t - delta)
		elif behaviour == "trust":
			_play("Idle")
		return
	# the player left: back to hiding (a trusting one just waits)
	if behaviour == "peek":
		_set_behaviour("hide")
		_said.erase("peek")
	if behaviour == "hide":
		_crouch()
	elif behaviour == "trust":
		_play("Idle")


func _hider_panic(near: Dictionary, delta: float) -> void:
	var z: Node2D = near["z"]
	var b := _bounds()
	var away := -signf(z.global_position.x - global_position.x)
	if away == 0.0:
		away = 1.0
	var wall: float = b.y if away > 0.0 else b.x
	_face = AiMind.facing(global_position.x, z.global_position.x, _face)
	if absf(wall - global_position.x) > 8.0:
		_set_behaviour("panic")
		if _scream_cd <= 0.0:
			_scream_cd = SCREAM_COOLDOWN
			say("panic")
			WorldState.emit_noise(global_position, SCREAM_NOISE, 3.0, false)     # the dead hear a scream
		_walk_to(wall, RUN, delta)
		return
	# Cornered: cower — and use the knife if there is one.
	_set_behaviour("cower")
	say_once("cornered")
	if kind != "fists" and kind != "gun" and float(near["gap"]) <= CORNERED_GAP + 12.0:
		target = z
		_fight(z, delta)
	else:
		_play("Cower")


# =============================== WAITER =================================================
#
# Pattern: it WAITS at the lift, facing the doors, muttering — and every half-minute or so it BANGS on them, three
# knocks half a second apart, which the dead can hear (that is its danger, and its tragedy). Come near and it
# STARTLES (the "!"); stand easy for a moment — weapon down, not rushing — and it CALMS, stops banging, and will
# talk. Anything of the dead near it makes it FLEE for the far end of the corridor.

func _tick_waiter(delta: float) -> void:
	var threats := _threats(FLEE_RANGE * (1.5 if behaviour == "flee" else 1.0))     # runs until it is well clear, not one step
	if not threats.is_empty():
		var z: Node2D = threats[0]["z"]
		var b := _bounds()
		var away := -signf(z.global_position.x - global_position.x)
		if away == 0.0:
			away = -1.0
		_face = AiMind.facing(global_position.x, z.global_position.x, _face)
		_set_behaviour("flee")
		say_once("flee")
		var wall: float = b.y - 20.0 if away > 0.0 else b.x + 20.0
		if absf(wall - global_position.x) > 8.0:
			_walk_to(wall, RUN, delta)
		else:
			_play("Cower")
		return
	_said.erase("flee")
	if behaviour == "flee":
		_set_behaviour("wait" if not bool(rec.get("calm", false)) else "calm")
	var g := _player_gap()
	var calmed: bool = bool(rec.get("calm", false))
	if not calmed and g <= STARTLE_RANGE:
		_face = AiMind.facing(global_position.x, _player().global_position.x, _face)
		if behaviour in ["wait", "bang"]:
			_set_behaviour("startle")
			_bangs_left = 0
			_calm_t = 0.0
			say_once("startle")
		if behaviour == "startle":
			_play("Idle")
			var easy: bool = WorldState.is_scavenge_mode or _player_gap() > STARTLE_RANGE * 0.5
			_calm_t += delta if easy else -delta
			_calm_t = maxf(_calm_t, 0.0)
			if _calm_t >= CALM_TIME:
				_become_calm()
		return
	if behaviour == "startle":
		_set_behaviour("wait")
		_said.erase("startle")
	if calmed:
		_set_behaviour("calm")
		if g <= STARTLE_RANGE * 2.0:                       # somebody to talk to: round to face them
			_face = AiMind.facing(global_position.x, _player().global_position.x, _face)
			_play("Idle")
		else:
			_face_lift()
		return
	# waiting: face the lift, mutter now and then, bang in threes
	if _bangs_left > 0:
		_set_behaviour("bang")
		_bang_gap -= delta
		if _bang_gap <= 0.0:
			_bang_gap = BANG_GAP
			_bangs_left -= 1
			_bang_once()
		return                                            # (between knocks the arm stays up)
	_set_behaviour("wait")
	_face_lift()
	_bang_t -= delta
	if _bang_t <= 0.0:
		_bang_t = _rng.randf_range(BANG_MIN, BANG_MAX)
		_bangs_left = 3
		_bang_gap = 0.0
		say("bang")
	elif _b_t > 9.0 and not _said.has("mutter_%d" % int(_t / 12.0)):
		_said["mutter_%d" % int(_t / 12.0)] = true
		say("mutter")


## Back to us, at the lift: the doors are in the wall behind the corridor. The arm that knocks is the one nearer the middle of the doors.
func _face_lift() -> void:
	_face = 1.0 if SurvivorPlan.LIFT_X > global_position.x else -1.0
	animated_sprite.face(_face)
	_play("Wait")


func _bang_once() -> void:
	knocks += 1
	_play("Knock", true)
	_melee_player.stream = AllyCombat.melee_sounds("bat")[0]
	_melee_player.pitch_scale = 0.6
	_melee_player.play()
	WorldState.emit_noise(global_position, BANG_NOISE, 1.5, false)


func _become_calm() -> void:
	rec["calm"] = true
	rec["tips"] = maxi(int(rec.get("tips", 0)), SurvivorWord.TIPS_CALM)       # somebody sat with them: they will say what they know
	WorldState.update_survivor(key, {"calm": true, "tips": rec["tips"]})
	_set_behaviour("calm")
	say("calm")


# =============================== RESCUE (shouting for help) ==============================
#
# Pattern: they stand where they are and CALL — "Help!" every few seconds, the "!" over their head — while three of the dead
# walk slowly at them. When the dead reach them they fend them off for show (the swings and shots are the same pretend ones
# as everywhere). The clock: every second a dead one is ON them counts; at `SurvivorPlan.RESCUE_HOLD` seconds of that they are
# overrun, for real (the one place a survivor dies). It stops running while the dead are off them — pulled away by the player,
# or killed. Kill all three and they are SAVED: thanks, a gift on the next talk, and still there, alive, in every later run.
# Walk away and leave them to it, and the event's run ends in a body. Nothing else decides this — not who is shooting, not
# how long it took the player to get to a floor they were not on.

func _rescue_dead() -> Array:
	var out: Array = []
	var prefix := "rescue:%s:" % key
	for z in get_tree().get_nodes_in_group("rescue_dead"):
		if is_instance_valid(z) and AiMind.present(z) and str(z.get("spawn_key")).begins_with(prefix):
			out.append(z)
	return out


## The clock to being overrun: runs only while one of the three is ON them.
func _tick_peril(delta: float) -> void:
	for z in _rescue_dead():
		if AiMind.gap(self, z) <= SWARM_GAP:
			_peril = maxf(_peril - delta, 0.0)
			rec["peril"] = _peril
			if _peril <= 0.0:
				_overrun()
			return


func _tick_rescue(delta: float) -> void:
	var dead_ones := _rescue_dead()
	if dead_ones.is_empty():
		if SurvivorPlan.rescue_remaining(rec) == 0:
			_rescued()                                     # every one of the three is down: they are safe
		else:
			_set_behaviour("shout")
			_play("Idle")
		return
	_wave_t = maxf(0.0, _wave_t - delta)
	var nearest: Node2D = dead_ones[0]
	var best := AiMind.gap(self, nearest)
	for z in dead_ones:
		var g := AiMind.gap(self, z)
		if g < best:
			best = g
			nearest = z
	_nudge_t -= delta                                       # keep the dead coming: any that lost the thread are sent again
	if _nudge_t <= 0.0:
		_nudge_t = 5.0
		for z in dead_ones:
			if str(z.get("mind")) == "" and z.get("prey") == null and str(z.get("state")) != "chase":
				EnemyMind.hear(z, global_position.x)
	_shout_t -= delta
	if _shout_t <= 0.0:
		_shout_t = _rng.randf_range(4.5, 7.0)
		say("rescue_call", 2.2)
		_wave_t = WAVE_TIME
		tell.show_mark("alert", 0.9)
	_face = AiMind.facing(global_position.x, nearest.global_position.x, _face)
	_set_behaviour("fend" if best <= SWARM_GAP else "shout")
	if kind == "fists":
		_show_weapon(false)
		if best <= SWARM_GAP + 20.0:
			_flail(delta)                                  # bare-handed: they shove and flail
		else:
			_play("Shout" if _wave_t > 0.0 else "Idle")
		return
	var in_reach: bool = best <= (AllyCombat.GUN_RANGE if kind == "gun" else AllyCombat.reach(kind) + 90.0)
	if in_reach:
		_fight(nearest, delta, true)
	else:
		_show_weapon(true)
		if _wave_t > 0.0:
			_play("Shout")
		else:
			_stand(true)


func _flail(delta: float) -> void:
	_flail_t -= delta
	_play("Idle")
	if _flail_t <= 0.0:
		_flail_t = 0.9
		animated_sprite.swing(WINDUP)


# =============================== A FIGHT ENDS (owner round 58: "let's make them not forever") ================
#
# Any survivor the dead are ON (within SWARM_GAP) is on the same clock as someone shouting for help: `FIGHT_HOLD` seconds of it, counted only while
# one is on them, kept on their record (leaving the floor does not reset it). Half way they call out that they are losing. At the end they are
# overrun. End it for them first (`on_dead_down`) and they are SAVED, owe the player a favour (SurvivorWord), and nothing hunts them again.

## Nothing hunts them any more: stood by, saved, or the keeper of a quiet floor.
func _is_safe() -> bool:
	return bool(rec.get("helped", false)) or bool(rec.get("haven", false)) or str(rec.get("rescue", "")) == "saved"


func _on_the_clock() -> bool:
	return AllyCombat.performative and not _is_safe() and str(rec.get("quest", "")) == "" and FIGHT_HOLD.has(role) and not Quests.protects(rec)


func _tick_fight_clock(delta: float) -> void:
	if not _on_the_clock() or _threats(SWARM_GAP).is_empty():
		return
	_touched = true
	var hold: float = FIGHT_HOLD[role]
	var left: float = maxf(float(rec.get("peril", hold)) - delta, 0.0)
	rec["peril"] = left
	_failing_t -= delta
	if left <= hold * 0.5 and _failing_t <= 0.0:
		_failing_t = FAILING_GAP
		say("failing", 2.4)
		tell.show_mark("fear", 1.6)
	if left <= 0.0:
		HUD.show_feedback("They didn't make it.")
		_die()


func _overrun() -> void:
	if is_dead:
		return
	rescuing = false
	rec["rescue"] = "lost"
	rec["peril"] = 0.0
	HUD.show_feedback("They didn't make it.")
	_die()                                                 # the one place a survivor really dies


func _rescued() -> void:
	rescuing = false
	rec["rescue"] = "saved"
	rec["aided"] = true
	rec["saved_run"] = WorldState.current_run              # (they patch the player up in the runs AFTER this one)
	if not bool(rec.get("credited", false)):
		rec["credited"] = true
		WorldState.note_npc_aided()                        # +Valour, once
		WorldState.add_run_trace("Saved a stranger from the things.")
	remove_from_group("survivor_prey")
	SurvivorWord.owe(rec)
	QuestBreach.on_rescued(rec)
	SurvivorPlan.register_haven(rec, "rescue")             # a corridor post / a flat that is quiet from the next run on
	_wind = -1.0
	_show_weapon(false)
	say("rescue_saved", 3.0)
	_set_behaviour("trust" if role == "hider" else "hold")


# =============================== STANDING BY A DEFENDER =====================================
#
# Called (group "survivor") by every enemy that dies. A defender in the middle of a fight whose dead are being put down by someone else —
# in a theatre fight nothing they swing can kill — has been helped; two is enough. A quest giver, a rescue and a frozen backdrop copy
# never count (they have their own ways).

func on_dead_down(z: Node) -> void:
	if is_dead or scenery or rescuing or not FIGHT_HOLD.has(role) or quest_id != "" or str(rec.get("quest", "")) != "" or not is_instance_valid(z):
		return
	if bool(rec.get("helped", false)) or rec.has("rescue") or z.get_parent() != get_parent():
		return
	if not (behaviour in AID_FIGHTING):
		return
	if absf((z as Node2D).global_position.x - global_position.x) > AID_RANGE:
		return
	_aid_kills += 1
	# two of them - or the last one that was on them (the one just down is still in the group, but no longer "present")
	if _aid_kills >= AID_KILLS or (_touched and _threats(AID_RANGE).filter(func(t): return t["z"] != z).is_empty()):
		_helped()


func _helped() -> void:
	rec["helped"] = true
	rec["aided"] = true
	WorldState.update_survivor(key, {"helped": true, "aided": true})
	if not bool(rec.get("credited", false)):
		rec["credited"] = true
		WorldState.note_npc_aided()                        # +Valour, once
		WorldState.add_run_trace("Fought beside a stranger.")
	remove_from_group("survivor_prey")                     # nothing hunts them now
	SurvivorWord.owe(rec)
	if role != "defender":
		_wind = -1.0
		_show_weapon(false)
		if role == "waiter":
			rec["calm"] = true
			WorldState.update_survivor(key, {"calm": true})
		_set_behaviour("trust" if role == "hider" else "calm")
		say("rescue_saved", 3.5)
		return
	var kept := SurvivorPlan.register_haven(rec, "post")   # false in the last run (no run left) or on a floor a rescue / quest owns
	say("helped" if kept else "helped_last", 3.5)


# =============================== HOST + PATIENT (a quest's people) =============================
#
# Pattern: the HOST stays beside the one she will not leave — pleading, facing whoever comes near (or crouched
# and quiet when she mourns). The PATIENT lies where he is. Neither runs; the dead can still take the host.

func _tick_host(_delta: float) -> void:
	if str(rec.get("mood", "")) == "mourn":
		_set_behaviour("mourn")
		_play("Kneel")
		return
	_set_behaviour("plead")
	var g := _player_gap()
	if g < 280.0:
		_face = AiMind.facing(global_position.x, _player().global_position.x, _face)
	_play("Plead" if g < 280.0 else "Idle")


const ACHE_EVERY := Vector2(9.0, 15.0)
const ACHE_NEAR := 230.0
var _ache_t := 4.0
var _thanked := false


## He hurts, now and then, out loud; and when something has been given for him he says so, once, after whoever asked for it has (round 87). Never over somebody else's words.
func _tick_patient(delta: float) -> void:
	_set_behaviour("lie")
	_play("Sit")
	if _player_gap() > ACHE_NEAR or _somebody_talking():
		_ache_t = maxf(_ache_t, 1.2)
		return
	_ache_t -= delta
	if _ache_t > 0.0:
		return
	_ache_t = _rng.randf_range(ACHE_EVERY.x, ACHE_EVERY.y)
	var helped: bool = Quests.outcome(QUEST_OF_PATIENT) == "supplied"
	if not helped:
		say("ache")
	elif not _thanked:
		_thanked = true
		say("thanks")


const QUEST_OF_PATIENT := "ethel"


func _somebody_talking() -> bool:
	for b in get_tree().get_nodes_in_group("speech_bubble"):
		if b != _bubble and b is Control and b.is_visible_in_tree():
			return true
	return false


## Put an end to it (a quest choice): the patient dies without a fight, the way it was asked for.
func mercy_kill() -> void:
	if is_dead:
		return
	WorldState.add_run_trace("Ended a bitten man's suffering.")
	_die()


# --- a question with answers (a quest conversation) -------------------------------------------------

## Shows `list` ([{label, enabled, hint}]) as buttons under the line. Pressing one runs Quests.choose.
func show_choices(list: Array, columns: int = 1) -> void:
	_answers.offer(list, columns)
	if _answers.open:
		_bubble.visible = true
	_bubble.reset_size()


func hide_choices() -> void:
	if _answers == null or not _answers.open:
		return
	_answers.close()
	_bubble.reset_size()


## You have answered: what they said need not hang about.
func finish_line() -> void:
	_bubble_t = minf(_bubble_t, 0.6)


func has_choices() -> bool:
	return _answers.open


func _on_choice(i: int) -> void:
	if quest_id != "":
		Quests.choose(self, i)
	else:
		_choose_word(i)


func _input(event: InputEvent) -> void:
	if _answers.step_from(event):
		get_viewport().set_input_as_handled()


## Walk away and the question closes by itself.
func _tick_choices() -> void:
	if _answers.open and _player_gap() > TALK_RANGE * 2.6:
		hide_choices()
		_bubble_t = minf(_bubble_t, 1.0)


# --- talking -------------------------------------------------------------------------------------

func can_talk() -> bool:
	if is_dead or scenery or _coming >= 0.0 or not is_nan(_leaving):
		return false
	if quest_id != "":
		return behaviour in ["hold", "return", "plead", "mourn", "calm", "trust", "wait", "peek", "hide", "beside", "stay"]      # not mid-fight
	match role:
		"hider": return behaviour == "trust"
		"waiter": return bool(rec.get("calm", false)) and behaviour == "calm"
		"defender": return behaviour in ["hold", "return"]
	return false


## A door the player is at, and nearer to than to me, answers the press (a defender posts ~50 px from the door it holds: the talk claim
## used to eat the press at the door's OWN centre, so a player standing in front of the door got a greeting, over and over — found by the
## descent bot, round 44). Mirrors door.gd `_other_is_nearer`: where reaches overlap, the nearer answers.
func _door_answers_instead() -> bool:
	var p := _player()
	if p == null:
		return false
	var mine: float = absf(p.global_position.x - global_position.x)
	for d in get_tree().get_nodes_in_group("door_interact"):
		if is_instance_valid(d) and d.get("player_nearby") == true and absf(p.global_position.x - d.global_position.x) < mine:
			return true
	return false


## An [interact] member (InteractArbiter): [Talk], offered while the player is in range and no nearer door would take the press.
func interact_ready() -> bool:
	return can_talk() and _player_gap() <= (QuestWalk.TALK if _walks_with_you() else TALK_RANGE) and not WorldState.loot_open and not _door_answers_instead()


## Somebody walking with you is always near: whatever else is in reach answers first.
func interact_aside() -> bool:
	return _walks_with_you()


func _walks_with_you() -> bool:
	return role == "walker" and QuestWalk.with_you()


func interact_x() -> float:
	return global_position.x


func interact_rank() -> int:
	return InteractArbiter.RANK_TALK


func _update_prompt() -> void:
	# a fallen character's body, a loose drop, a scavenge node… nearer than I am answers the press instead (InteractArbiter)
	var near: bool = interact_ready() and InteractArbiter.answers(self, true)
	if near != _talk_near:
		_talk_near = near
	var pill: bool = near and not _answers.open and not (_bubble.visible and last_moment == "quest")      # (not under a conversation that is already going on)
	if pill != _talk_pill:
		_talk_pill = pill
		if not pill:
			HUD.hide_world_prompt(self)
	if pill:
		HUD.show_world_prompt(self, "[{interact}] Talk", animated_sprite.prompt_at())
	_answers.light_for_pad()
	if near:
		WorldState.claim_interact_for_talk()      # this press is mine — not the door's or the lift's behind me
		if Input.is_action_just_pressed("interact") and not TutorialManager.tutorial_guard_active() and InteractArbiter.take(self, true):
			if _answers.open and _pick != -1:
				_on_choice(_pick)
			else:
				talk()


## Talk to them. Returns the line said ("" = nothing). Whoever still owes the player something then asks what they want to know (SurvivorWord.menu).
func talk() -> String:
	if not can_talk():
		return ""
	if quest_id != "":
		return Quests.talk(self)
	var line := _talk_line()
	_open_menu("")
	return line


func _open_menu(page: String) -> void:
	_choices_list = SurvivorWord.menu(rec, page)
	show_choices(_choices_list, 3 if page == "ask" else 1)


## The player picked answer `i` of the menu on screen.
func _choose_word(i: int) -> void:
	if i < 0 or i >= _choices_list.size():
		return
	var id: String = str(_choices_list[i]["id"])
	var said := {}
	match id:
		"bye":
			hide_choices()
			_bubble_t = minf(_bubble_t, 0.6)
			return
		"ask":
			say("word_ask")
			_open_menu("ask")
			return
		"back":
			_open_menu("")
			return
		"spot": said = SurvivorWord.give_spot(rec)
		"tip": said = SurvivorWord.give_tip(rec)
		_: said = SurvivorWord.give_seen(rec, id.trim_prefix("item:"))
	hide_choices()
	if said.is_empty():
		return
	say_filled(str(said["moment"]), said)
	_open_menu("")


## A line from the pools with what was said put into it ({flat} {where} {floor} {item}).
func say_filled(moment: String, said: Dictionary) -> String:
	say(moment)
	return _show(moment, SurvivorWord.fill(last_line, said, int(rec.get("floor", WorldState.current_floor))), 6.0)


func _talk_line() -> String:
	if str(rec.get("rescue", "")) == "saved":
		if str(rec.get("gift", "")) != "" and not bool(rec.get("gave", false)):
			return _give_gift()                            # the thank-you they have been keeping
		if int(rec.get("saved_run", 99)) < WorldState.current_run:
			return _tend_player()                          # a run later: a safe place, and someone to patch you up
		return say("rescue_thanks")
	if SurvivorWord.owed(rec) and (str(rec.get("gift", "")) == "" or bool(rec.get("gave", false))):
		return say("word_owed")
	match role:
		"hider":
			if not bool(rec.get("gave", false)) and rec.get("gift", "") != "":
				return _give_gift()
			return say("thanks")
		"waiter":
			return say("thanks")
		"defender":
			if bool(rec.get("haven", false)):
				return say("haven")                       # the one you stood by, holding a quiet floor
			return say("thanks" if bool(rec.get("aided", false)) else "greet_again")
	return ""


func _give_gift() -> String:
	var id: String = str(rec.get("gift", ""))
	var n: int = int(rec.get("gift_n", 0))
	if not WorldState.add_to_inventory(id, n):
		HUD.show_feedback("No room to carry it.", true)
		return say_text("gift_full", "Come back when you can carry it.")
	rec["gave"] = true
	rec["aided"] = true
	WorldState.update_survivor(key, {"gave": true, "aided": true})
	WorldState.note_npc_aided()
	HUD.refresh_inventory()
	_play("Give", true)
	match id:
		"037": HUD.show_feedback("They give you %d scrap." % n)
		"033": HUD.show_feedback("They give you %d notes." % n)
		_: HUD.show_feedback("%s gives you %s." % ["They", str(ItemData.get_item(id).get("name", "something"))])
	return say("gift")


## A saved survivor in a LATER run: patch the player up (all the way — once a run) and say so. Healthy, or already patched this run:
## just a word. Never touches anything but health.
func _tend_player() -> String:
	var p = _player()
	if p == null or not p.has_method("heal") or WorldState.player_health <= 0:
		return say("haven_fine")
	if int(rec.get("tended_run", 0)) == WorldState.current_run:
		return say("haven_again")
	if not p.heal(5):
		return say("haven_fine")
	rec["tended_run"] = WorldState.current_run
	WorldState.update_survivor(key, {"tended_run": WorldState.current_run})
	_play("Give", true)
	HUD.show_feedback("They patch you up.")
	return say("haven_tend")


# --- being hurt ----------------------------------------------------------------------------------

func is_hurt() -> bool:
	return _hurt_t > 0.0


## The dead bite (and anything else hurts) — called by zombies as well as the world.
func receive_damage(amount: int, _damage_type: String = "") -> void:
	if is_dead:
		return
	if AllyCombat.performative:
		_flinch()                                   # felt and shrugged off: the show takes nothing from anyone
		return
	if Quests.protects(rec):
		amount = mini(amount, current_hp - 1)       # never finished before the first conversation (Quests.protects)
		if amount <= 0:
			return                                  # (already at 1 hp: further bites change nothing — no endless flinch)
	current_hp -= maxi(amount, 0)
	WorldState.update_survivor(key, {"hp": current_hp})
	if current_hp <= 0:
		_die()
		return
	say("hurt")
	_hurt_t = HURT_TIME
	_wind = -1.0
	_play("Hurt", true)


## The pretend bite: the hurt pose for a beat and, now and then, a cry — no damage, nothing changes.
func _flinch() -> void:
	_hurt_t = FLINCH_TIME
	_play("Hurt", true)
	if _hurt_say_cd <= 0.0:
		_hurt_say_cd = HURT_SAY_GAP
		say("hurt")


func receive_push(force: float) -> void:
	if is_dead:
		return
	_push_v = clampf(force, -260.0, 260.0)


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	current_hp = 0
	say("death", 2.5)
	Foley.fall(self)
	remove_from_group("survivor_prey")
	if _talk_near:
		HUD.hide_world_prompt(self)
	z_index = 0
	animated_sprite.fall(role == "patient")
	tell.clear()
	WorldState.update_survivor(key, {"dead": true, "hp": 0, "x": global_position.x})
	Quests.on_survivor_died(rec)
	if weapon != "":
		WorldState.drop_item_from(self, weapon)
	var gift: String = str(rec.get("gift", ""))
	if gift != "" and not bool(rec.get("gave", false)):
		WorldState.drop_item_from(self, gift, {"amount": int(rec.get("gift_n", 0))})


func _lie_dead() -> void:
	is_dead = true
	behaviour = "dead"
	z_index = 0
	animated_sprite.fall(role == "patient", true)


func _exit_tree() -> void:
	if _talk_near:
		HUD.hide_world_prompt(self)
	if not is_dead and key != "" and not scenery:
		WorldState.update_survivor(key, {"x": global_position.x, "hp": current_hp, "ammo": ammo})


# =============================== SOMEBODY WHO WALKS WITH YOU (quest 007, scripts/quest_walk.gd) ================

## They come after you through a door or up out of a stairwell, `wait` seconds from now.
func come_in(wait: float) -> void:
	if wait <= 0.0:
		return
	_coming = wait
	_set_behaviour("follow")                   # (they step off to their own place beside you first)
	modulate.a = 0.0
	set_prey(false)


## They walk to `x` and are gone into the dark of it.
func leave_by(x: float) -> void:
	_leaving = x
	set_prey(false)
	hide_choices()


## On their way in or out: nothing else happens to them. True = that was this frame.
func _between(delta: float) -> bool:
	if _coming >= 0.0:
		_coming -= delta
		if _coming < 0.0:
			create_tween().tween_property(self, "modulate:a", 1.0, QuestWalk.FADE)
			set_prey(true)
		return true
	if is_nan(_leaving):
		return false
	if absf(_leaving - global_position.x) > 3.0:
		var d := _leaving - global_position.x
		_face = signf(d)
		var step := signf(d) * minf(absf(d), RUN * delta)
		global_position.x += step                          # (a stairwell is outside the lane they keep to)
		animated_sprite.stride(step / maxf(delta, 0.001))
		animated_sprite.face(_face)
	else:
		_play("Idle")
	if absf(_leaving - global_position.x) < 40.0:
		modulate.a = move_toward(modulate.a, 0.0, delta / QuestWalk.FADE)
		if modulate.a <= 0.0:
			queue_free()
	return true


func set_prey(on: bool) -> void:
	if on and not is_dead:
		add_to_group("survivor_prey")
	elif is_in_group("survivor_prey"):
		remove_from_group("survivor_prey")


## Standing about: a word for you when you come near, and a look at you.
func _idle_and_greet(b: String, greet: bool = true) -> void:
	_set_behaviour(b)
	_play("Idle")
	if greet:
		_hold_chatter()
	if _player_gap() < 200.0:
		_face = AiMind.facing(global_position.x, _player().global_position.x, _face)


func call_out_failing(delta: float, badly: bool) -> void:
	_failing_t -= delta
	if badly and _failing_t <= 0.0:
		_failing_t = FAILING_GAP
		say("failing", 2.4)
		tell.show_mark("fear", 1.6)


## Flames between them and you: they hold back a while, then run through after you. Returns which way to flee (0 = not).
func _dare(flames: float, delta: float) -> float:
	if role != "walker" or not QuestWalk.with_you():
		return flames
	var near_fire: bool = not is_nan(_fire.fire_x) and absf(_fire.fire_x - global_position.x) < 120.0
	if near_fire and _player_gap() > QuestWalk.GAP + QuestWalk.SLACK:
		_barred_t = minf(_barred_t + delta, QuestWalk.DARE + 2.0)
	else:
		_barred_t = maxf(_barred_t - delta, 0.0)
	return 0.0 if _barred_t >= QuestWalk.DARE else flames


# --- helpers -------------------------------------------------------------------------------------

func _play(anim: String, restart: bool = false) -> void:
	if animated_sprite != null:
		animated_sprite.pose(anim, restart)


func _move_by(step: float) -> void:
	var b := _bounds()
	global_position.x = clampf(global_position.x + step, b.x, b.y)


## Walks toward x (clamped to the place). True once there. `ready_to_hit`: with the thing in the hand raised; `backwards`: without turning round.
func _walk_to(x: float, speed: float, delta: float, ready_to_hit: bool = false, backwards: bool = false) -> bool:
	var b := _bounds()
	var tx := clampf(x, b.x, b.y)
	var d := tx - global_position.x
	if absf(d) < 2.0:
		_stand(ready_to_hit)
		return true
	if _barred_t < QuestWalk.DARE and _fire.bars(self, signf(d)):
		_stand(ready_to_hit)                       # flames in the way: they wait
		return false
	if not backwards and absf(d) > 3.0:
		_face = signf(d)
	animated_sprite.face(_face)
	var step := signf(d) * minf(absf(d), speed * delta)
	_move_by(step)
	animated_sprite.stride(step / maxf(delta, 0.001), ready_to_hit, float(current_hp) <= float(max_hp) * RETREAT_FRAC)
	return false


## What they carry, out in the hand or put away (a thing too long for a pocket is in the hand anyway: NeighbourRig.TOO_BIG).
func _show_weapon(on: bool) -> void:
	animated_sprite.show_held(on)


func _play_melee_sound() -> void:
	Foley.swing(self, kind, -13.0)
