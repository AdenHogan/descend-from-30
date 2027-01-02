extends Area2D

# The merchant squats in the jammed-open elevator on floors 25/20/15/10/5
# (docs/STORE_DESIGN.md). The scene renders its own elevator: two door
# sprites (left/right halves of Elevator.png) slide open when the player
# approaches, revealing the merchant inside. The static hallway Elevator
# sprite is hidden on merchant floors (see building_floors.gd).
# He is drawn whole, at his own size, with his table and the lift behind him, by tools/art/merchant_stall.py.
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
const PROMPT_Y := -62.0               # over the lift's doors

const DING_STREAM = preload("res://assets/audio/elevator_ding.wav")

var player_nearby: bool = false
var shop_ui: CanvasLayer = null
var doors_open: bool = false
var door_tween: Tween = null
var ding_player: AudioStreamPlayer2D = null

@onready var door_left: Sprite2D = $DoorLeft
@onready var door_right: Sprite2D = $DoorRight
@onready var merchant_sprite: Sprite2D = $MerchantSprite
@onready var lamp: PointLight2D = $Lamp
@onready var tube: ColorRect = $Tube
var _t := 0.0
var _blink_in := 3.0
var _dark := 0.0                       # > 0 while the tube is out
var _dip_in := 4.0


func _ready() -> void:
	add_to_group(InteractArbiter.GROUP)
	add_to_group("merchant")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	lamp.texture = preload("res://scripts/floor_lighting.gd").light_texture()
	lamp.energy = 0.0
	lamp.range_z_max = 0                    # it lights him and the wall round the doors, not the face of whoever stands in front of them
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


# HIS LIGHT (round 87; owner: "definitely give him a bit more light... it might blink at times"): the tube over his head, on while the doors are open. Every few seconds it stutters: two short dips,
# each slower than a flash that can hurt (under three a second), or with "Reduce flashing lights" only a slow sag.
const LAMP_ENERGY := [0.42, 0.62, 0.85]          # morning / afternoon / night: what the building's own light leaves for it to do
const DIP := 0.13
const DIP_GAP := 0.42

static func tube_level(dark: float, calm: bool) -> float:
	if dark <= 0.0:
		return 1.0
	if calm:
		return 1.0 - 0.25 * sin(clampf(dark / (DIP_GAP + DIP), 0.0, 1.0) * PI)
	return 0.3 if fmod(dark, DIP_GAP) < DIP else 1.0


func _shine(delta: float) -> void:
	_dip_in -= delta
	_dark = maxf(0.0, _dark - delta)
	if _dip_in <= 0.0:
		_dip_in = randf_range(3.5, 9.0)
		_dark = DIP_GAP + DIP
	var shut: float = clampf(1.0 - inverse_lerp(DOOR_CLOSED_X, DOOR_OPEN_X, door_right.position.x), 0.0, 1.0)
	var level := tube_level(_dark, SettingsManager.reduce_flashing) * (1.0 - shut)
	lamp.energy = float(LAMP_ENERGY[clampi(WorldState.current_run - 1, 0, 2)]) * level
	lamp.visible = level > 0.01
	tube.color.a = level


## He holds still; he breathes, blinks, and his eyes go where you go.
func _watch_them(delta: float, to_them: float) -> void:
	_t += delta
	_blink_in -= delta
	if _blink_in < -0.13:
		_blink_in = randf_range(2.0, 6.0)
	var look: int = 0 if absf(to_them) < 14.0 else int(signf(to_them))
	merchant_sprite.frame = 6 if _blink_in < 0.0 else look + 1 + (3 if fmod(_t, 3.2) > 1.8 else 0)


func _process(delta: float) -> void:
	_shine(delta)
	var player = get_tree().get_first_node_in_group("player")
	if player != null:
		var near = global_position.distance_to(player.global_position) <= DOOR_OPEN_DISTANCE
		if near != doors_open:
			_set_doors_open(near)
		_watch_them(delta, player.global_position.x - global_position.x)
	if player_nearby and not InteractArbiter.beaten(self) and (shop_ui == null or not shop_ui.visible):
		HUD.show_world_prompt(self, "[{interact}] Talk", global_position + Vector2(0.0, PROMPT_Y))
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
