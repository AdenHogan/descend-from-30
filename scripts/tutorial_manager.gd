extends Node

# Autoload. Coordinates the first-run Floor 30 tutorial: player dialogue
# prompts, the gameplay-PAUSE teaching beats, and the stairwell descent gate.
# The 3003 encounter's frame-by-frame choreography lives in room.gd (it is
# scene-coupled); this singleton owns the cross-scene pieces — the dialogue
# UI hand-off, the paused "press-a-key" prompts, and whether the stairs are
# unlocked yet. See docs/TUTORIAL.md.
#
# PROCESS_MODE_ALWAYS so the prompt poll keeps ticking while the tree is paused
# (a paused beat waits here for the player's key, then resumes the game).

# The scripted zombies' fixed spawn keys. Both persist in killed_zombies, so
# the descent gate's milestones survive save/load and re-entry for free.
const TUTORIAL_ZOMBIE_KEY := "3003:tutorial"
const HALLWAY_ZOMBIE_KEY := "30hall:tutorial"

# ==========================================================================
# ALL TUTORIAL DIALOGUE LIVES HERE — this is the single place to edit the
# player's spoken lines. They are placeholders; rewrite the strings freely
# (keep the keys). Nothing else needs to change. Referenced as
# TutorialManager.LINES["<key>"] from hallway.gd / room.gd.
# ==========================================================================
const LINES := {
	# --- Opener: opener_1 is the black-screen title-card line; opener_4/5 play
	#     in the hallway as the player bangs on their own locked door (3001). ---
	"opener_1": "Huh? Who the hell is banging on the door!?",
	"opener_4": "Damn, I locked myself out! Wait, what happened out here?",
	"opener_5": "Whatever, I need the spare key. The lady in 3003 has it.",
	# Run 1 WITHOUT the tutorial (a returning player): same lockout, no spare-key errand.
	"opener_5_free": "No time to hunt for a spare key. I need to get out of this building.",
	# --- EVERY run opens with ITS character's own story (owner round 37; scripts/character_story.gd holds
	#     Alex's / Vivianne's / Amina's lines). Joe's are the opener_* lines above. These two are the nods a
	#     LATER run's lockout makes to how the PREVIOUS character's run ended (Joe and Amina, who knock). ---
	"run_after_fell": "I heard screaming on the stairs earlier. Whoever it was didn't make it.",
	"run_after_escaped": "I heard the lobby doors earlier. Somebody got out. So can I.",
	# --- Run END cards (the fade to black when a character's story ends) ---
	"end_died": "YOU DIED",
	"end_survived": "YOU SURVIVED",      # the white escape card (lobby door)
	# --- 3003 scripted encounter ---
	"3003_curiosity": "Mrs Delacroix…? you okay back there?",
	"3003_name": "Mrs Delacroix?",         # said again as the body gets up (the wake-up scene)
	"3003_push": "Mrs Delacroix, gah, no, not like this!!!",
	"3003_weapon": "That won't stop her... it. I need a weapon.",
	"3003_weapon_go": "She's getting closer! I need to hurry!",
	"3003_grab": "Get off me!",            # she caught up while they were still searching: the shove again
	"3003_combat": "A... golf club? She played golf? She was 88!",
	"3003_combat_ready": "Right. Come on, then.",
	"3003_combat_go": "What have I done? Two solid hits. I'm so sorry.",
	"3003_heal": "She scratched me up - I should patch up with those bandages.",
	"3003_key": "Wait... this isn't my spare key! This is for 3002.",
	# --- THE BACKPACK (packless rule): pockets only until it's picked up ---
	"3003_overloaded": "Her key... but I can't carry any more, and this load is wearing me out. There's a backpack by the door - I could take that.",
	"3003_backpack": "Her key's on the floor. I should take the backpack by the door too, I can't carry much like this.",
	"pack_intro": "That's better. Now I can carry a proper load.",
	# --- 3002 reward room ---
	"3002_entry": "No one is home. I feel bad stealing, but... what else can I do?",
	# --- Misc tutorial one-shots ---
	"first_cash": "I don't have my wallet.",
	"no_return": "No. I need to get to the lobby. Going home isn't an option any more.",
	# --- 3004 barricade beat ---
	"3004_hint": "This one's barricaded. I could tear it down, maybe faster if I pry at it with a weapon.",
	"hall_zombie": "Gah, this is so loud, I think something's coming!",
	"hall_choice": "That door lock is loose. I might could force it, but this club is pretty beat up. I could risk it, but what if that thing attacks and I don't have a weapon?",
	"hall_force_break": "Damnit, it broke. I gotta get inside, fast.",
	# --- Staged stairs gate ---
	"stairs_key": "Wait, 3003 isn't downstairs, I need the spare key.",
	"stairs_apts": "Hmmm, maybe I should search the other flats before I descend.",
	"stairs_choice": "That thing is dangerous. If I descend now, I might not be able to come back up. Should I leave these flats unsearched?",
}

var _awaiting: bool = false
var _await_action: String = ""
var _await_cb: Callable = Callable()
var _await_strict: bool = false
var _await_task: String = ""              # the instruction card a strict beat puts up (TutorialCard.TASKS)
var _await_hint: String = ""              # as written, with its {action} tokens: re-read when the player changes device
var _await_text: String = ""
var _queue: Array = []                    # beats waiting for the one on screen to be read: [text, action, cb, hint, strict, task, is_line]
var _shown_msec: int = 0
## A beat ignores presses this long after it appears, so a key already being hammered (running, swinging) cannot throw the words away unread.
var min_read_ms: int = 350
# The key that dismisses a paused prompt (usually E) is still "just pressed" the
# frame the game resumes, so polling handlers (door enter, stair use) would fire
# on that same press — a single tap doing two things. After a resume we mark a
# brief guard window that those handlers check.
var _interact_guard_msec: int = 0
const INTERACT_GUARD_MS := 300


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SettingsManager.device_changed.connect(func(_k): _refresh_words())
	SettingsManager.bindings_changed.connect(_refresh_words)


func _process(_delta: float) -> void:
	if not _queue.is_empty():
		_pump()


## The action a paused STRICT teaching beat is waiting for ("push" in the shove intro), or "" when none is. The touch
## overlay shows ONLY that button during a beat — a phone has no key to press, and a beat nobody can answer is a lock.
func strict_action() -> String:
	return _await_action if _awaiting and _await_strict else ""


func is_active() -> bool:
	# The scripted tutorial only runs on the very first character's Floor 30.
	return WorldState.is_first_run and WorldState.current_floor == 30


func stair_stage() -> String:
	# The Floor-30 descent is gated ONLY until the 3003 spare key is in hand:
	#   "key"  — 3003 not yet cleared: go get the key (hard block + herd).
	#   "open" — key in hand: the player MAY descend at any time. Descending is
	#            a ONE-WAY choice (end the tutorial early / leave apartments
	#            unsearched) — the stairwell confirms it; they're never hard-
	#            blocked for not "finishing".
	if not is_active():
		return "open"
	if not WorldState.killed_zombies.has(TUTORIAL_ZOMBIE_KEY):
		return "key"
	return "open"


func stairs_locked() -> bool:
	return stair_stage() != "open"


func stair_block_info() -> Dictionary:
	# What the stairwell says + where to herd, while the descent is hard-blocked
	# (only the "key" stage now). Empty dict = descent is allowed.
	if stair_stage() == "key":
		return {"line": LINES["stairs_key"], "target_x": 570.0}   # 3003's door
	return {}


# --- Dialogue -------------------------------------------------------------

func say(text: String, after: Callable = Callable()) -> void:
	# A first-person line. In the tutorial every one of them WAITS to be read (owner, after a first playtest: "many of the speech boxes disappeared too quickly
	# for her to read. All of those in the tutorial need to be click to continue"): the game stops, any press goes on. Anywhere else it is a passing line that
	# hides itself. `after` runs once it has been read (at once for a passing line).
	if is_active():
		if (_awaiting and _await_text == text) or _queue.any(func(b): return b[0] == text):
			return                                  # it is up already, or on its way: never the same words twice running
		_queue.append([text, "interact", after, "", false, "", true])
		_pump()
		return
	HUD.show_dialogue(text)
	if after.is_valid():
		after.call()


var _said_once: Dictionary = {}

func say_once(tag: String, text: String) -> void:
	# A one-shot line keyed by tag (first entry to a room, etc.). Resets per
	# app run — fine for placeholder dialogue.
	if _said_once.get(tag, false):
		return
	_said_once[tag] = true
	say(text)


func prompt(text: String, action: String, cb: Callable, hint: String = "", strict: bool = false, task: String = "") -> void:
	# A teaching beat: freeze the game, show the line + how to go on, and wait. `strict` beats (the shove, the two stance switches) accept ONLY `action`, and
	# `task` puts its instruction card up with the button drawn on it; loose beats take any press. One at a time: a beat asked for while another is up waits its turn.
	_queue.append([text, action, cb, hint, strict, task, false])
	_pump()


func _pump() -> void:
	while not _awaiting and not _queue.is_empty():
		if Transition.busy and not Transition.revealing:
			return                                  # behind the black cover nobody can read it: _process tries again
		if get_tree().paused:
			return                                  # the menu or the journal has the screen: it waits until they are put away
		var b: Array = _queue.pop_front()
		if bool(b[6]) and not is_active():
			continue                                # a tutorial line whose floor has been left
		_await_text = b[0]
		_await_action = b[1]
		_await_cb = b[2]
		_await_hint = b[3]
		_await_strict = b[4]
		_await_task = b[5]
		_awaiting = true
		_shown_msec = Time.get_ticks_msec()
		get_tree().paused = true
		_refresh_words()


func _refresh_words() -> void:
	if not _awaiting:
		return
	var hint: String = _await_hint
	if hint == "" and _await_task == "":
		hint = _default_hint(_await_action)
	hint = hint.replace("{continue}", SettingsManager.continue_text())
	if not _await_strict and hint != "" and not hint.contains(SettingsManager.continue_text()):
		hint += "\n" + SettingsManager.continue_text()          # every line that waits says how to go on
	HUD.show_dialogue(_await_text, hint, true)


func _default_hint(action: String) -> String:
	match action:
		"push", "attack":
			return "[%s]" % key(action)
		_: return SettingsManager.continue_text()


## Is a line up that is waiting to be read?
func is_waiting() -> bool:
	return _awaiting


## A fresh first run: its one-shot lines can be said again.
func begin() -> void:
	_said_once.clear()


func has_said(tag: String) -> bool:
	return bool(_said_once.get(tag, false))


## WHAT THE PLAYER SHOULD DO NOW, for the instruction card (scripts/tutorial_card.gd): {id: a TutorialCard.TASKS key, at: the world point its arrow points at (optional)}, or {}.
## A strict beat names its own; otherwise the place the player is in works it out afresh from what is true (group "tutorial_guide": hallway.gd, room.gd), so it is never out of date.
func current_task() -> Dictionary:
	if _awaiting:
		return {"id": _await_task} if _await_strict and _await_task != "" else {}
	if not is_active() or not HUD.visible or get_tree().paused or Transition.busy or WorldState.loot_open:
		return {}
	var pl = get_tree().get_first_node_in_group("player")
	if pl == null or not is_instance_valid(pl) or not pl.has_method("hold_for_scene") or pl.is_dead or pl.is_dying or pl.is_cutscene or pl.escaping or pl.pack_phase != "":
		return {}
	for g in get_tree().get_nodes_in_group("tutorial_guide"):
		if is_instance_valid(g) and g.is_inside_tree() and not g.is_queued_for_deletion() and g.get("passive") != true:
			return g.tutorial_task(pl)
	return {}


# The player's CURRENT key for an action, readable in a sentence ("Right-click", "Space",
# "E") — tutorial lines must never name a key the player has rebound away.
func key(action: String) -> String:
	return SettingsManager.action_text(action)


func _input(event: InputEvent) -> void:
	if not _awaiting:
		return
	if Time.get_ticks_msec() - _shown_msec < min_read_ms:
		if SettingsManager.is_any_press(event) or event.is_action_pressed(_await_action):
			get_viewport().set_input_as_handled()
		return
	var advance := false
	if _await_strict:
		# A teaching beat (the push intro) still needs its own action.
		if event.is_action_pressed(_await_action):
			advance = true
	else:
		# "Press-any-key" convenience: any key OR mouse click continues.
		if SettingsManager.is_any_press(event) or event.is_action_pressed("pause"):
			advance = true
	if advance:
		get_viewport().set_input_as_handled()
		_resume()


func _resume() -> void:
	_awaiting = false
	get_tree().paused = false
	HUD.hide_dialogue()
	_interact_guard_msec = Time.get_ticks_msec()
	var cb := _await_cb
	_await_cb = Callable()
	_await_task = ""
	if cb.is_valid():
		cb.call()
	_pump()


func guard_interact() -> void:
	# Public: start the brief interact-guard window (used by the opener so the
	# closing E doesn't drive a door/stair the frame control returns).
	_interact_guard_msec = Time.get_ticks_msec()


func interact_guarded() -> bool:
	# True briefly after a prompt resume: the dismissing key press must not also
	# drive a door/stair on the same frame. Also true while a survivor is offering
	# [Talk] — that press is theirs (WorldState.claim_interact_for_talk).
	return tutorial_guard_active() or WorldState.interact_claimed_by_talk()


## Just the tutorial's own window (a survivor asks THIS, not interact_guarded — it would be blocked by its own claim).
func tutorial_guard_active() -> bool:
	return Time.get_ticks_msec() - _interact_guard_msec < INTERACT_GUARD_MS


func cancel() -> void:
	# Safety: drop any pending prompt (e.g. if the scene is torn down).
	_awaiting = false
	_queue.clear()
	_await_task = ""
	_await_cb = Callable()
	if get_tree() != null:
		get_tree().paused = false
	HUD.hide_dialogue()
