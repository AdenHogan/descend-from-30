extends Area2D

@export var stair_side: String = "left"
@export var direction: String = "down"

var player_nearby = false
var bounce_time = 0.0
var arrow = null
var _herd_said = false
var _descend_confirm_time = 0.0
const DESCEND_CONFIRM_WINDOW = 8.0

# Heavy-horde crossing: a blocked down-stairwell is levered open with a Crowbar
# over a channeled PRY (loud from the first heave, so the current floor's dead
# come to investigate). Cancels on walking off the steps or any other action.
const PRY_TIME := 6.0   # long enough that the floor's roused dead can close in
# NO CROWBAR (owner round 45 softlock: both crowbars went on floor 29's gun cabinets and the barricade below had no way down): a blocked
# stairwell is NEVER a dead end. By hand it is three times as long, far louder, and spends the rest exactly like a crowbar crossing does
# (WorldState.cross_blocked_stair) - the crowbar stays the fast, cheap way.
const HAND_PRY_TIME := 18.0
const HAND_CONFIRM_WINDOW := 4.0    # the first press says what it costs; a deliberate second press inside this starts it
const HAND_CONFIRM_MIN := 0.35      # ...but not the SAME press twice (a touch walk calls the stairs on arrival and again a frame later)
const HAND_PRY_LINE := "No crowbar. I could tear it apart with my hands - it would take ages and wear me out, and everything on this floor would hear. Press {interact} again to start."
var is_prying: bool = false
var pry_by_hand: bool = false
var pry_timer: float = 0.0
const HEAVE_EVERY := 1.1           # s between the heaves that jolt the heap while it is worked at (barricade_prop.heave)
var _heave_t: float = 0.0
const PRY_MOVE_GRACE := 0.3        # s in which the walk that brought you here may still be ending
var _pry_age: float = 0.0          # s this go has lasted
var _fall_t: float = 0.0           # > 0: the last piece has given and is coming down; the crossing follows when it reaches 0
var _fall_by_hand: bool = false
var _hand_confirm_time := -100.0

func _ready() -> void:
	add_to_group("stairwell")          # the touch STAIRS button finds this floor's down stairwell by group (round 37)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	input_event.connect(_on_click)
	arrow = find_child("Label")
	if arrow:
		arrow.visible = false
	if direction == "down":
		_make_banister()
	var rope := StairRope.new()
	rope.name = "Rope"
	rope.down = direction == "down"
	rope.place(self, stair_side)
	add_child(rope)
	# Down-stairwells offer a listen read of the floor below (SOUND_STEALTH.md).
	# The prompt (and the pry countdown) render through the crisp screen-space HUD
	# system (HUD.show_world_prompt), same as door/loot prompts — no world-space
	# label the camera would magnify and blur.


# Float the pill just above the stairwell arrow (tune here if it sits wrong).
func _prompt_anchor() -> Vector2:
	return global_position + Vector2(0, -34)


# --- One-time stair hints (owner round 33) ------------------------------------
# "The text for listen and jump over overlap. This should be cleaner, we also don't need both texts to be there. Players can
# have it once in tutorial, one followed by the other. Doesn't always need both when descending." So: never both at once (each
# shows only in its own zone, and the two zones don't touch); LISTEN is taught first, at the steps; the JUMP only once listening
# has been taught, at the half-wall; each is taught for good (profile — WorldState.hint_taught) once used, or once it has been
# up HINT_TEACH_TIME. A hint that's up stays up until you step out of its zone. The keys always work, hint or not.
const HINT_LISTEN := "stair_listen"
const HINT_JUMP := "stair_jump"
const HINT_ROPE := "stair_rope"      # a line to climb by: said every time there is one to use or one in the pack
const HINT_TEACH_TIME := 3.0
# At a BARRICADED stairwell the pill says what the key will do, every time (as a flat door's does), and with what; it takes the listen hint's place there.
const HINT_PRY := "stair_pry"
const HINT_HANDS := "stair_hands"
var _hint_up := ""          # the hint showing now ("" = none)
var _hint_time := 0.0       # how long it has been up this visit
var _hint_kept := ""        # the hint that came up this visit — stays showable, taught or not, until you leave its zone


## The hint this stairwell should show right now ("" = none). Pure.
func wanted_hint() -> String:
	if player_nearby and WorldState.is_stair_blocked(_choke_floor()):
		return HINT_PRY if WorldState.has_crowbar() else HINT_HANDS
	if direction != "down":
		return ""
	if player_nearby:
		if _hint_kept == HINT_LISTEN or not WorldState.hint_taught(HINT_LISTEN):
			return HINT_LISTEN
	elif player_on_banister:
		if can_rope():
			var who = get_tree().get_first_node_in_group("player")
			return "" if StairPan.panning or who == null or who.is_cutscene or who.is_lashing else HINT_ROPE
		if _hint_kept == HINT_JUMP or (WorldState.hint_taught(HINT_LISTEN) and not WorldState.hint_taught(HINT_JUMP)):
			return HINT_JUMP
	return ""


func _update_hint(delta: float) -> void:
	var want := wanted_hint()
	if want != _hint_up:
		_hide_hint()
		_hint_up = want
		_hint_time = 0.0
		if want == HINT_LISTEN:
			HUD.show_world_prompt(self, "[%s] Listen below" % TutorialManager.key("listen"), _prompt_anchor())
		elif want == HINT_JUMP and banister != null:
			HUD.show_world_prompt(banister, "[%s] Jump over the wall" % TutorialManager.key("move_up"),
				Vector2(banister_x(), global_position.y - 34))
		elif want == HINT_ROPE:
			HUD.show_world_prompt(banister, "[%s] %s" % [TutorialManager.key("move_up"), "Climb down the rope" if WorldState.is_stair_roped(_my_floor()) else "Tie a rope and climb down"],
				Vector2(banister_x(), global_position.y - 34))
		elif want != "":
			var again: bool = WorldState.stair_pry_done(_choke_floor()) > 0.0
			var words: String = ("Keep prying" if again else "Pry it open") if want == HINT_PRY else ("Keep tearing at it" if again else "Tear it down by hand")
			HUD.show_world_prompt(self, "[%s] %s" % [TutorialManager.key("move_up"), words], _prompt_anchor())
		if want == HINT_LISTEN or want == HINT_JUMP:
			_hint_kept = want
	if _hint_up == HINT_LISTEN or _hint_up == HINT_JUMP:
		_hint_time += delta
		if _hint_time >= HINT_TEACH_TIME:
			WorldState.note_hint_taught(_hint_up)


func _hide_hint() -> void:
	if _hint_up == HINT_JUMP or _hint_up == HINT_ROPE:
		if banister != null:
			HUD.hide_world_prompt(banister)
	elif _hint_up != "":
		HUD.hide_world_prompt(self)
	_hint_up = ""

func _on_body_entered(body: Node2D) -> void:
	if body.name == "Player":
		player_nearby = true
		if arrow:
			arrow.visible = true
		if direction == "down":
			var warn: String = WorldState.take_fire_warning(WorldState.current_floor)   # smoke on the stairs, once
			if warn != "":
				HUD.show_feedback(warn)
		# Tutorial (first-run Floor 30): the descent is gated until the 3003
		# neighbour is dealt with — nudge the player back toward the apartments.
		if direction == "down" and TutorialManager.stairs_locked():
			_herd_back(body)

func _on_body_exited(body: Node2D) -> void:
	if body.name == "Player":
		player_nearby = false
		_herd_said = false
		if is_prying:
			_cancel_pry("You back off. What's down stays down.")   # walked away mid-pry
		if arrow:
			arrow.visible = false
		if _hint_kept == HINT_LISTEN:
			_hint_kept = ""
		if _hint_up != "" and _hint_up != HINT_JUMP and _hint_up != HINT_ROPE:
			_hide_hint()
		else:
			HUD.hide_world_prompt(self)

# --- The touch STAIRS button (owner round 37: "the left direction stick… it's hard to descend a staircase"; on even floors the down
# staircase is bottom-LEFT, under the stick and the thumb on it, and a corridor is 3 screens wide) — walk to the stairwell, then take it
# exactly as W would (so every gate in _use_stairs still applies). Cancelled by a second tap, by the player taking over (the stick / a
# click clears their move target), by the walk ending anywhere else, or after AUTO_MAX_TIME.
const AUTO_MAX_TIME := 14.0
var touch_auto: bool = false
var touch_uses: int = 0            # how many times a walk-here-and-descend ended in the stairs' own use (tests count it)
var _auto_age: float = 0.0


## The x the player walks to: the stairs' own centre (where they stand to use them).
func auto_target_x() -> float:
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	return cs.global_position.x if cs != null else global_position.x


func request_auto_descend() -> void:
	var pl = get_tree().get_first_node_in_group("player")
	if pl == null or not is_instance_valid(pl) or pl.is_dead or pl.is_cutscene:
		return
	if player_nearby:
		_use_stairs()               # already on the steps: this is just W
		return
	touch_auto = true
	_auto_age = 0.0
	pl.set_move_target(auto_target_x())


func cancel_auto_descend() -> void:
	if not touch_auto:
		return
	touch_auto = false
	var pl = get_tree().get_first_node_in_group("player")
	if pl != null and is_instance_valid(pl) and pl.has_method("_clear_move_target"):
		pl._clear_move_target()


func _tick_auto(delta: float) -> void:
	var pl = get_tree().get_first_node_in_group("player")
	_auto_age += delta
	if pl == null or not is_instance_valid(pl) or pl.is_dead or pl.is_cutscene or _auto_age > AUTO_MAX_TIME:
		touch_auto = false
		return
	if player_nearby and not pl.has_move_target:
		touch_auto = false          # arrived: take the stairs
		touch_uses += 1
		_use_stairs()
	elif not player_nearby and not pl.has_move_target and _auto_age > 0.3:
		touch_auto = false          # the walk ended somewhere else (the thumb took over, or something stopped them)


func _process(_delta: float) -> void:
	if arrow:
		arrow.visible = player_nearby and not StairPan.panning and _fall_t <= 0.0       # the bouncing arrow is for the one about to take the stairs: it goes the moment a crossing takes the body (it hung over the climbing player)
	if _fall_t > 0.0:
		_tick_fall(_delta)
		return
	if is_prying:
		_tick_pry(_delta)
		return
	if touch_auto:
		_tick_auto(_delta)
	_update_hint(_delta)
	# (hidden beside the steps, W does nothing: it is one of the walking keys, and none of them moves a hidden player - docs/STEALTH_SPACES.md)
	var w_pressed: bool = Input.is_action_just_pressed("move_up") and not TutorialManager.interact_guarded() and not InteractArbiter.player_hidden(self)
	# W at the BANISTER vaults it (round 31e). Standing between the two zones, the nearer one wins, so one press never
	# takes the stairs AND jumps.
	if player_on_banister and w_pressed:
		var pb = get_tree().get_first_node_in_group("player")
		if pb != null and prefers_banister(pb.global_position.x):
			vault_banister()
			return
	if player_nearby and arrow:
		bounce_time += _delta
		arrow.position.y = -80 + sin(bounce_time * 4.0) * 8.0
	if player_nearby and direction == "down" and Input.is_action_just_pressed("listen"):
		var player = get_tree().get_first_node_in_group("player")
		if player and player.has_method("start_listen"):
			var report = WorldState.get_listen_report_for_floor_below()
			WorldState.note_hint_taught(HINT_LISTEN)
			report["at"] = "below:%d" % (WorldState.current_floor - 1)
			player.start_listen(global_position, report)
			return
	# W (move_up) takes the stairs — same key as stepping up into a balcony, so
	# "up" is the one verb for every vertical transition. (E still opens doors.)
	if player_nearby and w_pressed:
		var ps = get_tree().get_first_node_in_group("player")
		if ps != null and player_on_banister and prefers_banister(ps.global_position.x):
			return   # nearer the banister — that W was the vault's
		_use_stairs()


# Clicking to change floors must be a DELIBERATE act: only the narrow column
# under the bouncing arrow counts. Clicking anywhere else in the stairwell —
# including just left or right of the steps — is ordinary click-to-move, so you
# can reposition without being yanked to another floor.
const CLICK_HALF_WIDTH := 16.0   # horizontal window, centred on the arrow
const CLICK_ABOVE := 70.0        # how far above the trigger still counts
const CLICK_BELOW := 40.0


func _on_click(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	# Area2D pick path. Kept, but NOT relied on — see _unhandled_input below.
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not player_nearby or InteractArbiter.click_waits(self):
		return
	get_viewport().set_input_as_handled()
	_use_stairs()


func _unhandled_input(event: InputEvent) -> void:
	# Left-click the stairwell to use it, same as E. This does NOT go through
	# Area2D input_event: physics picking depends on viewport settings and on
	# nothing else having eaten the click first, and it had stopped firing here
	# while E still worked. A plain distance test against the click's world
	# position is immune to all of that.
	if not player_nearby or InteractArbiter.click_waits(self):
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var world: Vector2 = get_global_mouse_position()
	if absf(world.x - global_position.x) > CLICK_HALF_WIDTH:
		return   # beside the steps: let the player walk there instead
	if world.y < global_position.y - CLICK_ABOVE or world.y > global_position.y + CLICK_BELOW:
		return
	get_viewport().set_input_as_handled()
	_use_stairs()


func _on_no_return() -> void:
	pass


func _herd_back(body: Node2D) -> void:
	# Say the stage's line once per approach, and steer the player toward the
	# apartment the tutorial wants them in next (no herding while the corridor
	# zombie is live — target_x < 0).
	var info = TutorialManager.stair_block_info()
	if info.is_empty():
		return
	if not _herd_said:
		TutorialManager.say(info["line"])
		_herd_said = true
	if info["target_x"] >= 0.0 and body.has_method("set_move_target"):
		body.set_move_target(info["target_x"])


func _use_stairs() -> void:
	# Only a player in control takes the stairs. A DEAD one (the 2s death beat), mid-cutscene
	# (a pan, a door approach), escaping, or lashing a rope used to be able to press W and change
	# floors — a death then lost its game-over (the old player was freed mid-await).
	var who = get_tree().get_first_node_in_group("player")
	if who == null or who.is_dead or who.is_cutscene or who.escaping or who.is_lashing:
		return
	# One crossing at a time. A second press (or the touch walk's arrival tick) landing while a fade or pan is already
	# running used to step `current_floor` down again while `Transition.to_scene` ignored the scene change — the floor
	# counter jumped a floor ahead of the floor that loaded (a crowbar pry then a stale touch walk skipped floor 27).
	if Transition.busy or StairPan.panning or get_tree().paused:      # (paused: the journal or the menu opened on this very frame - the crossing would start under it)
		return
	# Tutorial run: no going back UP to Floor 30 (its scripted rooms are a
	# one-way door — actions have consequences). Pause + refuse.
	if direction == "up" and WorldState.is_first_run and WorldState.current_floor == 29:
		TutorialManager.prompt(TutorialManager.LINES["no_return"], "interact", _on_no_return)
		return

	# Gate the first-run Floor-30 descent until the 3003 key is in hand.
	if direction == "down" and TutorialManager.stairs_locked():
		var player = get_tree().get_first_node_in_group("player")
		if player != null:
			_herd_back(player)
		return

	# After the key, descending Floor 30 is a ONE-WAY choice (end the tutorial
	# early / leave apartments unsearched). Warn once, then commit on a second
	# use of the stairs; walking away lets the warning lapse.
	if direction == "down" and WorldState.is_first_run and WorldState.current_floor == 30:
		var now = Time.get_ticks_msec() / 1000.0
		if now - _descend_confirm_time > DESCEND_CONFIRM_WINDOW:
			_descend_confirm_time = now
			# (read first, then the window opens: a slow reader must not have it lapse under the words)
			TutorialManager.prompt(TutorialManager.LINES["stairs_choice"], "interact", func(): _descend_confirm_time = Time.get_ticks_msec() / 1000.0,
				"{continue} - then use the stairs again to go down")
			return
		# second use within the window → confirmed, fall through and descend.

	# A barricaded stairwell blocks the crossing in EITHER direction until it's
	# levered open with a Crowbar — you can't slip up past it any more than down.
	if WorldState.is_stair_blocked(_choke_floor()):
		if is_prying:
			return   # already levering — don't restart the channel
		if WorldState.has_crowbar():
			_begin_pry(false)
			return
		# No crowbar: bare hands, after a deliberate second press (it is long, loud and spends the rest).
		var hand_now: float = Time.get_ticks_msec() / 1000.0
		var since: float = hand_now - _hand_confirm_time
		if since > HAND_CONFIRM_WINDOW:
			_hand_confirm_time = hand_now
			TutorialManager.say(HAND_PRY_LINE, func(): _hand_confirm_time = Time.get_ticks_msec() / 1000.0)
			return
		if since < HAND_CONFIRM_MIN:
			return
		_hand_confirm_time = -100.0
		_begin_pry(true)
		return

	# Enemies physically on the steps block the crossing (emergent — not a hazard): you
	# clear them or draw them off before the way is yours. Only ones still ON the stairs
	# count; once they step off onto the corridor the crossing is free (fight them there).
	if _stair_enemy_blocking():
		TutorialManager.say(blocked_line())
		return

	_perform_transition()


## The ONE line when something on the steps holds the crossing (owner round 33 — "I should have been blocked… that an enemy
## was below, and I should draw it upstairs with sound or jump down… condense the language to fit one clean bubble"). Going
## down there are two ways past: a noise draws it up onto this floor (any noise rouses a stair lurker), or the half-wall.
func blocked_line() -> String:
	if direction == "down":
		return "Something's on the stairs below. A noise would draw it up — or I jump the wall."
	return "Something's on the stairs above. I can't get past it."


# How far either side of the stair CENTRE a zombie still counts as "on the steps".
# This is deliberately TIGHT — the shaft itself is ~52px wide (owner-confirmed box
# x[120,172] around centre 146) and a body clustered in it, or standing right at
# the mouth, sits within this band. A zombie that has descended and chased off down
# the corridor (toward the merchant / apartments) leaves the band, so it no longer
# holds the crossing shut — which is the whole point: you're locked out only while
# something is PHYSICALLY in the stairwell, not merely somewhere on the floor.
const SHAFT_BLOCK_HALF_WIDTH := 52.0


func _stair_enemy_blocking() -> bool:
	# You're locked out ONLY while an enemy is on / coming up the stairs — i.e. still in
	# stairwell mode (lurking in the shaft or rising to emerge), within the shaft's
	# narrow x-band. The moment it has STEPPED OFF onto the corridor it's an ordinary
	# enemy and the crossing is free again: you can descend past it (you'll fight it on
	# the landing, but traversal isn't held hostage). This matches the descent rule —
	# blocked if something's coming up the stairs, open otherwise.
	for z in get_tree().get_nodes_in_group("zombie"):
		if z.is_dead:
			continue
		if not (("stair_mode" in z) and z.stair_mode):
			continue   # stepped off (or an ordinary zombie) — doesn't hold the stairs
		if absf(z.global_position.x - global_position.x) <= SHAFT_BLOCK_HALF_WIDTH:
			return true
	return false


# How close (X) to the stairwell a chasing enemy must be to follow you through. It has
# to be right behind you on the steps, not merely somewhere on the floor.
const FOLLOW_RANGE := 170.0


func _capture_follower(target_floor: int) -> void:
	# Find the nearest LIVE, actively-chasing enemy on your heels at the stairwell and take
	# THE SAME NODE with you: it's parked on the SceneTree root (begin_follow) so it
	# survives the scene change, then re-homed emerging from the arrival stairwell
	# (building_floors._spawn_follower). Only an aggro'd, off-the-steps standard enemy
	# follows, and only toward a real building floor (1..29 — not the lobby/hallway, which
	# don't spawn followers).
	if target_floor < 1 or target_floor > 29:
		WorldState.follower_streak = 0
		return
	var best = null
	var best_d := FOLLOW_RANGE
	for z in get_tree().get_nodes_in_group("zombie"):
		if z.is_dead:
			continue
		if not z.has_method("begin_follow"):
			continue   # only standard zombies can follow (bosses/others don't)
		if str(z.get("spawn_key")) == "":
			continue   # a keyless body (a Bloated's half) is not in the floor's record: it has no slot to be marked "left" and nothing to come back as, so it stays on its floor
		if ("stair_mode" in z) and z.stair_mode:
			continue   # still lurking on the steps — it isn't chasing you yet
		var aggro: bool = (("state" in z) and z.state in ["chase", "attack"]) \
			or (("alert_timer" in z) and z.alert_timer > 0.0)
		if not aggro:
			continue
		var d: float = absf(z.global_position.x - global_position.x)
		if d <= best_d:
			best = z
			best_d = d
	if best == null:
		WorldState.follower_streak = 0   # nobody on your heels — the chase chain ends
		return
	# Chain tracking: if the one following is ALREADY a follower, the chase continues
	# across another floor; otherwise a fresh chase begins.
	if ("is_follower" in best) and best.is_follower:
		WorldState.follower_streak += 1
	else:
		WorldState.follower_streak = 1
	# Its origin-floor slot must never re-spawn a duplicate: forget its remembered spot
	# and mark the seed slot as "left" (skipped by _spawn_zombies / _spawn_stair_enemies).
	WorldState.zombie_positions.erase(best.spawn_key)
	WorldState.followed_away[best.spawn_key] = true
	best.begin_follow(global_position.x)    # parks the SAME node on root, frozen, out of groups - and not hidden: it is seen shambling at these steps and going dark in the shaft (not blinking out while you are still on screen)
	WorldState.follower_node = best


func _choke_floor() -> int:
	# Which floor indexes the staircase this traversal uses. A choke sits on the
	# staircase BETWEEN two floors, keyed by the upper floor's down-stair: descending
	# from N uses N; ascending from N uses N+1 (the same steps, from below).
	return WorldState.current_floor if direction == "down" else WorldState.current_floor + 1


func _perform_transition(shift: bool = false) -> void:
	# Snap ONTO the stairwell before the transition takes over. Triggering from a
	# step or two off-centre used to leave the player half in the stairs and half
	# in the wall for the whole descent.
	var body = get_tree().get_first_node_in_group("player")
	if body != null:
		body.global_position.x = global_position.x

	WorldState.stair_spawn_side = stair_side
	WorldState.stair_direction = direction
	WorldState.spawn_source = "stair"
	var target_floor = WorldState.current_floor + (-1 if direction == "down" else 1)

	# An enemy right on your heels comes WITH you — the building is one connected space.
	# NOT on a pried crossing (`shift`): that's a heavy time-skip that re-rolls the world.
	if not shift:
		_capture_follower(target_floor)
	QuestWalk.see_off(self, global_position.x)

	# Seamless pan between two mid-building floors when enabled; it commits the
	# floor + scene change itself. Otherwise (and always, while disabled) the
	# plain fade cut below. A pried crossing (`shift`) always takes the fade path
	# so it can play the heavier time-skip caption.
	# >>> TO ENABLE THE STAIR PAN: set `const ENABLED := true` at the top of
	#     scripts/stair_pan.gd (that's the toggle — not here / not building_floors).
	if not shift and StairPan.can_pan(target_floor, stair_side, direction):
		StairPan.pan_to_floor(target_floor, direction)
		return

	WorldState.current_floor = target_floor
	WorldState.on_floor_arrived(WorldState.current_floor)
	HUD.update_floor_label()
	var scene := StairPan.scene_for_floor(WorldState.current_floor)
	if shift:
		# The crossing was real work — land on the floor you fought toward, after a
		# held "time passes / the building shifted" beat.
		Transition.to_scene_shift(scene, "You wrench the last of it aside.\nTime passes — the building has shifted, and you're spent.")
	else:
		Transition.to_scene(scene)


# --- Crowbar pry (heavy stairwell horde) ----------------------------------

func _pry_total() -> float:
	return HAND_PRY_TIME if pry_by_hand else PRY_TIME


func _begin_pry(by_hand: bool = false) -> void:
	is_prying = true
	pry_by_hand = by_hand
	touch_auto = false         # a touch walk that was still armed would fire the stairs again the moment the pry commits
	# What an earlier go pulled away stays away (WorldState.stair_pry): only the rest of the job is left, at the pace of whatever it is done with now.
	var done: float = WorldState.stair_pry_done(_choke_floor())
	pry_timer = _pry_total() * (1.0 - done)
	_pry_age = 0.0
	_heave_t = 0.0
	var who = get_tree().get_first_node_in_group("player")
	if who != null:
		who.velocity.x = 0.0
		who.has_move_target = false
	_hide_hint()
	# Loud from the first heave — draws the current floor's dead toward the steps
	# and snaps any can-distracted ones back (same door_work loudness as forcing).
	WorldState.emit_noise(global_position, WorldState.NOISE_RADIUS["door_work"], pry_timer)
	_show_pry()
	if done <= 0.0:
		TutorialManager.say("Fingers under the boards... pull. Don't stop." if by_hand else "Come on... get the claw in and heave. Almost through...")


func _show_pry() -> void:
	HUD.show_world_prompt(self, ("Tearing it apart... %.1fs" if pry_by_hand else "Prying... %.1fs") % maxf(pry_timer, 0.0), _prompt_anchor())


## Why the work must stop now ("" = it goes on). It needs both hands and your whole attention: a blow, a step away, a swing, the pack, a search, the crowbar leaving your hands.
func _pry_stopped(who) -> String:
	if who == null or who.is_dead or who.is_cutscene:
		return "gone"
	if not pry_by_hand and not WorldState.has_crowbar():
		return "I need the crowbar for this."
	if who.is_hit:
		return "Knocked off it. What's down stays down."
	if who.hands_taken() or (_pry_age > PRY_MOVE_GRACE and absf(who.velocity.x) > 1.0):
		return "It can wait. What's down stays down."
	return ""


func _tick_pry(delta: float) -> void:
	var stop: String = _pry_stopped(get_tree().get_first_node_in_group("player"))
	if stop != "":
		_cancel_pry("" if stop == "gone" else stop)
		return
	_pry_age += delta
	pry_timer = maxf(pry_timer - delta, 0.0)
	var done: float = 1.0 - pry_timer / _pry_total()
	WorldState.bank_stair_pry(_choke_floor(), done)
	var heap = _barricade_heap()
	if heap != null:
		_heave_t -= delta
		if _heave_t <= 0.0:
			_heave_t = HEAVE_EVERY
			heap.heave()
			Jolt.give(self, 0.4)
			if HUD.listen_overlay != null:
				HUD.listen_overlay.noise_ping(heap.global_position)
			var hands = get_tree().get_first_node_in_group("player")
			if hands is Node2D and randf() < Foley.EFFORT_CHANCE:
				Foley.say(hands, "heave")
		heap.set_progress(done)
	_show_pry()
	if pry_timer <= 0.0:
		_commit_pry(heap)


func _cancel_pry(reason: String) -> void:
	if not is_prying:
		return
	is_prying = false
	pry_by_hand = false
	pry_timer = 0.0
	HUD.hide_world_prompt(self)
	_hint_up = ""            # the countdown sat in the listen pill's place — let _update_hint put a hint back if one is due
	if reason != "":
		HUD.show_feedback(reason)


## The last piece has given. The crossing waits, the player held, until it is down; only then is anything paid (`_cross_barricade`): whoever never gets across pays nothing.
func _commit_pry(heap) -> void:
	is_prying = false
	_fall_by_hand = pry_by_hand
	pry_by_hand = false
	pry_timer = 0.0
	HUD.hide_world_prompt(self)
	_fall_t = heap.set_progress(1.0) if heap != null else 0.0
	if _fall_t <= 0.0:
		_cross_barricade()
		return
	var who = get_tree().get_first_node_in_group("player")
	who.velocity.x = 0.0
	who.is_cutscene = true
	who.untouchable = true             # held, with no way to answer a blow


func _tick_fall(delta: float) -> void:
	_fall_t -= delta
	if _fall_t > 0.0:
		return
	_fall_t = 0.0
	var who = get_tree().get_first_node_in_group("player")
	if who == null:
		return
	who.is_cutscene = false
	who.untouchable = false
	if not who.is_dead:
		_cross_barricade()


func _cross_barricade() -> void:
	# Commit the crossing (works either direction). A CROWBAR is spent and that is the whole price: the stairwell opens and the player takes the
	# ordinary stair crossing (a pan, a chaser may follow). BARE HANDS keep every cost (WorldState.cross_blocked_stair): the building shifts, a rest
	# slot goes, you arrive spent — through the heavy time-skip transition, whose held caption carries the "building shifted" beat.
	var arrival: int = WorldState.current_floor + (-1 if direction == "down" else 1)
	if not _fall_by_hand:
		WorldState.consume_crowbar()
	WorldState.cross_blocked_stair(_choke_floor(), arrival, _fall_by_hand)
	_perform_transition(_fall_by_hand)


## This stairwell's own heap (barricade_prop.gd), or null.
func _barricade_heap():
	for p in get_tree().get_nodes_in_group("barricade_prop"):
		if p.get_parent() == get_parent() and p.choke_floor == _choke_floor() and absf(p.global_position.x - global_position.x) < 20.0:
			return p
	return null


# --- The BANISTER (owner round 31e) ------------------------------------------
# "If it's a down stairwell rather than having a wall we should have a bannister that players can jump down just like with a
# balcony. If they jump down they can get hurt but their landing would be in the correct position for arrival on the next floor
# down." The DOWN stair art's other half is a banister over the open well (tools/art/stairwell.py). W there — pressed twice, like
# the balcony jump — vaults it: StairPan drops the player down the well, and they land on the floor below exactly where the stairs
# would have put them (that floor's up-stair arrival spot is straight under the well: 148+40 = 188, 1202-40 = 1162), hurt 1-2.
# Same gates as the stairs, except: a follower can't come with you (you jumped), and something on the steps doesn't stop you
# (you go over it). A BARRICADED stairwell does not stop it either (round 54c, owner: "the issue here is the potential for softlock"): the
# pile sits on the steps (barricade_prop.gd `on_steps`) and the banister beside it stays clear, so the jump is the way past it with no
# crowbar and no hands: it costs the fall (1-2 states, less with Soft Landing) instead of the pry's rest slot and building shift, and the
# barricade stays up - climbing back UP still needs a crowbar or hands.
const BANISTER_OFFSET := 40.0          # the banister half's centre, from the DOWN trigger toward the corridor
const BANISTER_HALF_W := 16.0
const BANISTER_TRIGGER_H := 43.0
const VAULT_CONFIRM_WINDOW := 4.0
const VAULT_INJURY_MIN := 1            # same as the balcony jump (player._do_balcony_descent)
const VAULT_INJURY_MAX := 2
var banister: Area2D = null
var player_on_banister := false
var _vault_confirm_time := -100.0


func banister_x() -> float:
	return global_position.x + (BANISTER_OFFSET if stair_side == "left" else -BANISTER_OFFSET)


func prefers_banister(px: float) -> bool:
	return absf(px - banister_x()) < absf(px - global_position.x)


func _make_banister() -> void:
	banister = Area2D.new()
	banister.name = "Banister"
	banister.collision_layer = collision_layer
	banister.collision_mask = collision_mask
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(BANISTER_HALF_W * 2.0, BANISTER_TRIGGER_H)
	shape.shape = rect
	var own := get_node_or_null("CollisionShape2D") as CollisionShape2D
	shape.position = Vector2(BANISTER_OFFSET if stair_side == "left" else -BANISTER_OFFSET, own.position.y if own != null else -11.5)
	banister.add_child(shape)
	add_child(banister)
	banister.body_entered.connect(_on_banister_entered)
	banister.body_exited.connect(_on_banister_exited)


func _on_banister_entered(body: Node2D) -> void:
	if body.name != "Player":
		return
	player_on_banister = true


func _on_banister_exited(body: Node2D) -> void:
	if body.name != "Player":
		return
	player_on_banister = false
	_vault_confirm_time = -100.0
	if _hint_kept == HINT_JUMP:
		_hint_kept = ""
	if _hint_up == HINT_JUMP or _hint_up == HINT_ROPE:
		_hide_hint()


## Why a vault is refused right now ("" = it may go). Pure checks, no side effects — the stairs' own gates, minus the ones a jump
## gets round (something on the steps; a follower).
func vault_refusal(who) -> String:
	if who == null or who.is_dead or who.is_dying or who.is_cutscene or who.escaping or who.is_lashing or who.is_listening:
		return "busy"
	if get_tree().paused:
		return "busy"
	if WorldState.current_floor <= 0:
		return "ground"
	if TutorialManager.stairs_locked():
		return "tutorial"
	# (No "barricade" refusal any more: the pile is on the steps, the banister is clear - see the header above.)
	if StairPan.panning:
		return "busy"
	return ""


## What the jump over the banister costs in injury states: one or two knocks, Soft Landing takes a state off, and god mode takes none.
func vault_injury() -> int:
	return 0 if WorldState.god_mode else WorldState.fall_injury(randi_range(VAULT_INJURY_MIN, VAULT_INJURY_MAX))


func vault_banister() -> bool:
	var who = get_tree().get_first_node_in_group("player")
	match vault_refusal(who):
		"busy", "ground":
			return false
		"tutorial":
			_herd_back(who)
			return false
	if can_rope():
		_rope_down(who)
		return true
	# A real drop: a DELIBERATE second press within the window, as at a balcony with no rope.
	var now := Time.get_ticks_msec() / 1000.0
	if now - _vault_confirm_time > VAULT_CONFIRM_WINDOW:
		_vault_confirm_time = now
		if WorldState.is_first_run and WorldState.current_floor == 30:
			TutorialManager.say(TutorialManager.LINES["stairs_choice"], func(): _vault_confirm_time = Time.get_ticks_msec() / 1000.0)
		if WorldState.is_stair_blocked(_choke_floor()):
			HUD.show_feedback("The stairs are choked, but the banister's clear. A long drop - press %s again to jump." % TutorialManager.key("move_up"))
		else:
			HUD.show_feedback("A long drop down the well — press %s again to jump." % TutorialManager.key("move_up"))
		return false
	_vault_confirm_time = -100.0
	_perform_vault(who)
	return true


## THE ROPE (round 87): tied here, or one to tie (a Rope, or three Clothes knotted: the balcony's own rule). Tying takes the same two and a half silent seconds and a hit breaks it off; the climb costs
## breath and hurts only if they were too tired to hold on. The rope stays for the rest of this character's run.
func can_rope() -> bool:
	return WorldState.is_stair_roped(_my_floor()) or WorldState.has_descent_rope()


func _my_floor() -> int:
	return WorldState.current_floor


func _rope_down(who) -> void:
	_hide_hint()
	var from: int = _my_floor()
	if not WorldState.is_stair_roped(from):
		who.velocity.x = 0.0
		who.global_position.x = banister_x()
		if not await who.tie_line("the banister") or not is_inside_tree() or WorldState.current_floor != from:
			return
		WorldState.rope_stair(from)
		if vault_refusal(who) != "":
			return
	_perform_vault(who, who.climb_line())


func _perform_vault(who, roped: int = -1) -> void:
	who.global_position.x = banister_x()
	if roped < 0:
		WorldState.note_hint_taught(HINT_JUMP)
	_hide_hint()
	HUD.hide_feedback()                     # the "press [W] again to jump" bubble was following the body down the well and fading after the landing
	if banister != null:
		HUD.hide_world_prompt(banister)
	HUD.hide_world_prompt(self)
	WorldState.stair_spawn_side = stair_side
	WorldState.stair_direction = "down"
	WorldState.spawn_source = "stair"
	WorldState.follower_streak = 0          # nothing follows you over a banister
	var target_floor: int = WorldState.current_floor - 1
	var injury: int = (0 if WorldState.god_mode else roped) if roped >= 0 else vault_injury()
	if StairPan.can_pan(target_floor, stair_side, "down"):
		StairPan.pan_to_floor(target_floor, "down", injury, roped >= 0)
		return
	# No pan (it can't run here): hurt now, then the plain fade — never a dead end.
	if injury > 0:
		who.take_damage(injury)
	WorldState.current_floor = target_floor
	WorldState.on_floor_arrived(WorldState.current_floor)
	HUD.update_floor_label()
	Transition.to_scene(StairPan.scene_for_floor(WorldState.current_floor))
