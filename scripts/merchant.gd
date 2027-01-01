extends Area2D

# The merchant squats in the jammed-open elevator on floors 25/20/15/10/5
# (docs/STORE_DESIGN.md). The scene renders its own elevator: two door
# sprites (left/right halves of Elevator.png) slide open when the player
# approaches, revealing the merchant inside. The static hallway Elevator
# sprite is hidden on merchant floors (see building_floors.gd).
# He is one of the building's drawn people (NeighbourRig, look 25), behind a stall, in the lift's own steel (tools/art/merchant_stall.py).
# TODO(store step 6): first interaction each visit must lead with the
# upgrade pair BEFORE the shop opens — blocked on the upgrade pool design.

const GREETINGS = [
	"Got wares, if you've got notes, friend.",
	"The lady on 22 cleaned me out of bandages, heh.",
	"Don't ask how the lift moves. Trade secret.",
	"Heh heh... always a pleasure, neighbour.",
	"Everything's for sale. Except the lift.",
]

const DOOR_OPEN_DISTANCE = 150.0
const DOOR_TWEEN_TIME = 0.35
const DOOR_CLOSED_X = 15.75
const DOOR_OPEN_X = 29.0
const DOOR_CLOSED_SCALE_X = 0.95454395
const DOOR_OPEN_SCALE_X = 0.06
const LOOK := 25                      # tools/art/neighbours.py PEOPLE
const BACK_SCALE := 0.74              # he stands at the back of the car, well behind the doorway: smaller than whoever is in the corridor
const STAND_Y := 27.5                 # his feet, just behind the crates' (merchant_stall.py STAND)
const PROMPT_Y := -62.0               # over the lift's doors

const DING_STREAM = preload("res://assets/audio/elevator_ding.wav")

var player_nearby: bool = false
var shop_ui: CanvasLayer = null
var doors_open: bool = false
var door_tween: Tween = null
var ding_player: AudioStreamPlayer2D = null

@onready var door_left: Sprite2D = $DoorLeft
@onready var door_right: Sprite2D = $DoorRight
var merchant_sprite: NeighbourRig = null


func _ready() -> void:
	add_to_group(InteractArbiter.GROUP)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	merchant_sprite = NeighbourRig.make(LOOK)
	merchant_sprite.name = "MerchantSprite"
	merchant_sprite.scale *= BACK_SCALE
	merchant_sprite.position = Vector2(0.0, STAND_Y)
	add_child(merchant_sprite)
	move_child(merchant_sprite, $Stall.get_index())          # in the car, behind his stall
	ding_player = AudioStreamPlayer2D.new()
	ding_player.stream = DING_STREAM
	ding_player.volume_db = -8.0
	ding_player.max_distance = 600.0
	add_child(ding_player)


func get_greeting() -> String:
	# Legendary-hold flavour takes priority — the doc's "Been saving this one
	# for you" is the player-facing signal that the savings goal is stable.
	var stock = WorldState.get_merchant_stock(WorldState.current_floor)
	for entry in stock:
		if entry["band"] == "legendary" and not entry["sold"]:
			if int(WorldState.legendary_hold.get("visits_left", 0)) < WorldState.LEGENDARY_HOLD_VISITS:
				return "Been saving this one for you."
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + "greeting" + str(WorldState.current_floor) + str(WorldState.current_run))
	return GREETINGS[rng.randi() % GREETINGS.size()]


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = true


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = false
		HUD.hide_world_prompt(self)
		if shop_ui != null and shop_ui.visible:
			shop_ui.close()


func _exit_tree() -> void:
	HUD.hide_world_prompt(self)


func _process(_delta: float) -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player != null:
		var near = global_position.distance_to(player.global_position) <= DOOR_OPEN_DISTANCE
		if near != doors_open:
			_set_doors_open(near)
		merchant_sprite.face(player.global_position.x - global_position.x)
	if player_nearby and not InteractArbiter.beaten(self) and (shop_ui == null or not shop_ui.visible):
		HUD.show_world_prompt(self, "Merchant [{interact}] Trade", global_position + Vector2(0.0, PROMPT_Y))
	else:
		HUD.hide_world_prompt(self)
	if player_nearby and Input.is_action_just_pressed("interact") and InteractArbiter.take(self):
		if shop_ui == null or not shop_ui.visible:
			_open_shop()


## The lift's [interact] reach (60 px) overlaps the staff door's on floor 15 and a fallen character's body can lie inside it (round 49n):
## where reaches overlap the NEAREST thing answers, and exactly one does (`InteractArbiter`). The name is what the tests use.
func _maintenance_door_is_nearer(_player = null) -> bool:
	return InteractArbiter.beaten(self)


## An [interact] member (InteractArbiter): the merchant's lift, the player in its reach.
func interact_ready() -> bool:
	return player_nearby


func interact_x() -> float:
	return global_position.x


func interact_rank() -> int:
	return InteractArbiter.RANK_LIFT


func _set_doors_open(open: bool) -> void:
	# Doors slide sideways while collapsing horizontally, so they read as
	# retracting into the frame's side pockets instead of overlapping the wall.
	doors_open = open
	ding_player.pitch_scale = 1.0 if open else 0.92
	ding_player.play()
	if door_tween != null:
		door_tween.kill()
	door_tween = create_tween().set_parallel(true) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var x = DOOR_OPEN_X if open else DOOR_CLOSED_X
	var sx = DOOR_OPEN_SCALE_X if open else DOOR_CLOSED_SCALE_X
	door_tween.tween_property(door_left, "position:x", -x, DOOR_TWEEN_TIME)
	door_tween.tween_property(door_right, "position:x", x, DOOR_TWEEN_TIME)
	door_tween.tween_property(door_left, "scale:x", sx, DOOR_TWEEN_TIME)
	door_tween.tween_property(door_right, "scale:x", sx, DOOR_TWEEN_TIME)


func _open_shop() -> void:
	if shop_ui == null:
		shop_ui = preload("res://scenes/shop_ui.tscn").instantiate()
		add_child(shop_ui)
	shop_ui.open(WorldState.current_floor, get_greeting())
