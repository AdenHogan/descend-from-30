extends Area2D

# Balcony descent trigger (THREE_RUN_ARC balcony route). Walk under a revealed
# balcony and a yellow up-arrow bobs — W (move_up) is otherwise unused in this
# side-on game, so this is one of the few places pressing UP does something.
# Press W to lash a rope and climb down into the apartment directly below; press
# R first to listen to what's down there. Mirrors the stairwell's arrow/prompt.
# ONCE OUT on the balcony the way down is a standing pill beside the player for as long as they stand there
# (owner round 49c: "I am not getting any prompts to jump this one") — the old one-off toast faded after two
# seconds and a landing from above showed nothing at all, so nobody was ever told W goes over the rail.
# room.gd instantiates one per revealed balcony and sets apartment_id + slot.

var apartment_id: String = ""
var slot: int = 0

const ARROW_FONT = preload("res://assets/fonts/menu/Jersey10.ttf")
const ARROW_BASE_Y = -85.0

const PLANE_PROMPT_RISE := 46.0          # the pill floats this far above the player's origin

var player_nearby := false
var _plane_prompt_up := false
var bounce_time := 0.0
var arrow: Label = null
var prompt: Label = null
var listen_label: Label = null


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	# Match the stairwell arrow exactly (building_floors.tscn): a "↑" in
	# PixelOperator8 at 38px, z 1, bobbing when the player is near.
	arrow = Label.new()
	arrow.text = "↑"
	arrow.add_theme_font_override("font", ARROW_FONT)
	arrow.add_theme_font_size_override("font_size", 38)
	arrow.z_index = 1
	arrow.position = Vector2(-17, ARROW_BASE_Y)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.visible = false
	add_child(arrow)
	prompt = _make_label(Vector2(-48, -48), 96, 12)
	listen_label = _make_label(Vector2(-56, -32), 112, 11)
	listen_label.text = SettingsManager.localize("[{listen}] Listen below")


func _make_label(pos: Vector2, width: float, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.position = pos
	l.size = Vector2(width, 18)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.visible = false
	# Never eat world clicks (click-to-move regression, see room.gd).
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


# A prompt (words and a drawn key, like a door's) the first time a session meets a balcony, for as long as they stand there (the ↑ arrow is tutorial-only now — see
# _refresh), so W is discoverable without a bobbing arrow in the doorway.
static var _hint_shown := false
var _hint_due := false


func _on_body_entered(body: Node2D) -> void:
	if body.name == "Player":
		player_nearby = true
		_refresh()
		if not _hint_shown and not TutorialManager.is_active() and not bool(body.get("on_balcony_plane")):
			_hint_due = true


func _on_body_exited(body: Node2D) -> void:
	if body.name == "Player":
		player_nearby = false
		if _hint_due:
			_hint_due = false
			_hint_shown = true
		arrow.visible = false
		prompt.visible = false
		listen_label.visible = false
		_hide_plane_prompt()


func _exit_tree() -> void:
	_hide_plane_prompt()


func _hide_plane_prompt() -> void:
	if _plane_prompt_up:
		HUD.hide_world_prompt(self)
	_plane_prompt_up = false


## What the prompt at a balcony says, "" for nothing: how to step out (the first one met), then what a player standing out on it can do. Pure of the world: a top balcony names its way
## down (a line to climb, or the jump, and after the first press the second one that commits it); the dead-end bottom of a pair says so.
func plane_prompt_text(player: Node) -> String:
	if player == null:
		return ""
	if not bool(player.get("on_balcony_plane")):
		return "Balcony [%s] Step out" % TutorialManager.key("move_up") if _hint_due else ""
	var back := "  [%s] Back in" % TutorialManager.key("move_down")
	if not WorldState.is_balcony_descendable(apartment_id, slot):
		return "I can see a balcony upstairs, but nothing below." + back
	var up := TutorialManager.key("move_up")
	if WorldState.is_balcony_roped(apartment_id, slot) or WorldState.has_descent_rope():
		return "[%s] Climb down" % up + back
	if player.has_method("balcony_jump_armed") and player.balcony_jump_armed():
		return "[%s] again to jump" % up
	return "[%s] Jump down" % up + back


func _update_plane_prompt(player: Node) -> void:
	var busy: bool = player == null or bool(player.get("is_dead")) or bool(player.get("is_dying")) or bool(player.get("is_cutscene")) \
		or bool(player.get("is_lashing")) or bool(player.get("is_listening"))
	var text := "" if busy else plane_prompt_text(player)
	if text == "":
		_hide_plane_prompt()
		return
	HUD.show_world_prompt(self, text, player.global_position + Vector2(0.0, -PLANE_PROMPT_RISE))
	_plane_prompt_up = true


func _refresh() -> void:
	# The bobbing arrow is the only cue — no key-prompt text (the tutorial will
	# teach W/S/R later). A descendable (top) balcony leads to the apartment
	# below; a bottom balcony is a viewpoint dead-end you can still step out on.
	var descendable := WorldState.is_balcony_descendable(apartment_id, slot)
	var player = get_tree().get_first_node_in_group("player")
	var on_plane: bool = player != null and player.get("on_balcony_plane")
	# Arrow invites stepping up; once out on the plane it only means "descend", so
	# keep it only where a descent still exists. TUTORIAL ONLY (owner round 14, as for the back plane:
	# "the movement up feels a little clunky with that arrow… keep it in the tutorial, remove it from
	# active game") — the doorway itself now reads as the way out.
	arrow.visible = (not on_plane or descendable) and TutorialManager.is_active()
	prompt.visible = false
	listen_label.visible = false


func _process(delta: float) -> void:
	if not player_nearby:
		return
	bounce_time += delta
	arrow.position.y = ARROW_BASE_Y - absf(sin(bounce_time * 4.0)) * 8.0
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if _hint_due and bool(player.get("on_balcony_plane")):
		_hint_due = false                                    # they have done it: never said again this session
		_hint_shown = true
	_refresh()   # live prompt: stepping out / back in changes the options
	_update_plane_prompt(player)
	var descendable := WorldState.is_balcony_descendable(apartment_id, slot)
	if Input.is_action_just_pressed("move_up"):
		if not player.get("on_balcony_plane"):
			# First W: walk UP into the balcony space (its own plane). Only a
			# descendable balcony prefetches the floor below (a dead-end one has
			# nothing to drop into).
			if player.has_method("enter_balcony_plane"):
				var below_for_prefetch := WorldState.balcony_below(apartment_id) if descendable else ""
				player.enter_balcony_plane(global_position.x, below_for_prefetch, slot)
		elif descendable and player.has_method("begin_balcony_descent"):
			# On the plane, W goes over the rail (top balconies only).
			player.begin_balcony_descent(apartment_id, slot, global_position)
	elif descendable and Input.is_action_just_pressed("listen") and player.has_method("start_listen"):
		var below := WorldState.balcony_below(apartment_id)
		if below != "":
			# From up here you also hear whether something's standing OUT on the balcony below —
			# where you'd land.
			var report: Dictionary = WorldState.get_listen_report_for_apartment(below)
			if WorldState.apartment_balcony_occupied(below):
				report["line"] = str(report.get("line", "")) + "\nSomething's shuffling right below — out on that balcony."
				report["balcony"] = true
			report["at"] = below
			player.start_listen(global_position, report)
