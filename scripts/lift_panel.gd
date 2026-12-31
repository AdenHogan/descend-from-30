extends Node2D

# The maintenance worker's open panel, on the wall between the lift and the stairwell (quest 004; scripts/quest_lift.gd). It is the SAME fuse box the staff rooms have (tools/art/fuse_box.py draws
# both), but let flat into the wall like the lift beside it, with the staff rooms' live layer over it: the fuses he has been given sit in it, and it lights when the lift runs.
# While he is alive it is his. Once he is dead the player can fit fuses here themself, exactly as at a staff room's box.

const FX := preload("res://scripts/fuse_box_fx.gd")
const TEX := "res://assets/rooms/lift_box.png"
const LOCAL := Vector2(877, 265)          # the staff-room art's (0, 0) in corridor space: the box's middle (215) at x 1092, its foot (108) at y 373
const REACH := 34.0
const X := 1092.0

var fx: Node2D = null
var floor_num: int = 0
var _shown: Dictionary = {}


static func add_to(root: Node, floor_n: int) -> void:
	if QuestLift.floor_of() != floor_n or root.get_node_or_null("LiftPanel") != null:
		return
	var p := new()
	p.name = "LiftPanel"
	p.floor_num = floor_n
	p.position = LOCAL
	root.add_child(p)


func _ready() -> void:
	var g: Dictionary = FX.geometry()
	var box := Sprite2D.new()
	box.texture = load(TEX)
	box.centered = false
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.position = Vector2(float(g["lift_box"][0]), float(g["lift_box"][1]))
	add_child(box)
	fx = FX.new()
	add_child(fx)
	if fx.setup(hash(str(WorldState.master_seed) + "liftpanel")):
		fx.powered_up.connect(_ding)
	add_to_group(InteractArbiter.GROUP)
	_show(false)


func _show(animate: bool) -> void:
	var s := QuestLift.panel_state()
	if s == _shown:
		return
	_shown = s
	fx.set_state(int(s["fuses"]), bool(s["live"]), animate)


func _process(_delta: float) -> void:
	_show(true)
	if not interact_ready() or not InteractArbiter.answers(self):
		HUD.hide_world_prompt(self)
		return
	var in_it := WorldState.elevator_fuses_loaded
	var carried := WorldState.fuse_count()
	HUD.show_world_prompt(self, "Fuse box (%d/3)  %s" % [in_it, "[{interact}] Fit fuse" if carried > 0 else "—  no fuses"], Vector2(X, 312.0))
	if Input.is_action_just_pressed("interact") and not TutorialManager.interact_guarded() and InteractArbiter.take(self):
		fit()


## Whatever fuses the player has go in, as many as it still wants.
func fit() -> void:
	var n := WorldState.fit_fuses_from_inventory()
	if n <= 0:
		HUD.show_feedback("The lift needs %d more." % (WorldState.ELEVATOR_FUSES_NEEDED - WorldState.elevator_fuses_loaded))
	elif WorldState.elevator_powered:
		HUD.show_feedback("The lift is powered.")
	else:
		HUD.show_feedback("Fitted %d (%d/3)." % [n, WorldState.elevator_fuses_loaded])


func interact_ready() -> bool:
	if get_parent().get("passive") == true or not QuestLift.is_lost() or WorldState.elevator_powered:
		return false
	var p = get_tree().get_first_node_in_group("player")
	return p != null and absf(p.global_position.x - X) < REACH


## Nothing in the hand to fit: whatever else is in reach answers first (his fuses on the floor, most of all).
func interact_aside() -> bool:
	return WorldState.fuse_count() <= 0


func interact_x() -> float:
	return X


func interact_rank() -> int:
	return InteractArbiter.RANK_THING


func _ding() -> void:
	Sfx.at(self, preload("res://assets/audio/elevator_ding.wav"), Vector2(QuestLift.POST_X, 360.0), -4.0)


func _exit_tree() -> void:
	HUD.hide_world_prompt(self)
