extends Area2D

@export var room_scene: String = "res://scenes/room.tscn"
@export var apartment_id: String = "3001"
# A maintenance-room door (docs/MAINTENANCE_ELEVATOR.md): always open, no lock/barricade,
# leads into maintenance.tscn. Set by building_floors._spawn_maintenance_door.
@export var is_maintenance: bool = false

var player_nearby: bool = false
var current_state: int = -1

# Barricade removal state.
# Progress is stored as a FRACTION complete (0.0–1.0) in WorldState.barricade_progress,
# NOT as elapsed seconds. This lets a tool→bare-hands switch rescale the remaining time
# correctly: 60% done with a tool stays 60% done when you resume bare-handed, it just
# maps onto the longer bare-hands duration.
var is_removing_barricade: bool = false
var removal_duration: float = 0.0      # seconds for a full 0→1 removal at the current tier
var removal_fraction: float = 0.0      # 0.0–1.0 progress

# Durability / stamina bookkeeping for the active removal
var removal_tool_instance: ItemInstance = null
var removal_uses_tool: bool = false
var removal_durability_spent: int = 0
var removal_stamina_total: float = 0.0     # the points a WHOLE removal costs at the current tier (removal_cost)

# Forcing a door / lock is a short CHANNELED action (not instant) so entries
# don't snap open the moment you press the key. Interrupted by walking away or
# taking any other action; the durability isn't spent until it completes.
const FORCE_TIME: float = 2.0
var is_forcing: bool = false
var force_timer: float = 0.0
var force_is_lock: bool = false          # true = forcing a lock, false = a door
var force_instance: ItemInstance = null

const BARRICADE_SPRITE_HEIGHT: float = 69.0

# ── Barricade tuning ────────────────────────────────────────────────────────
# Pre-upgrade durations. The upgrade tree will later swap these for the upgraded
# pair (TOOL 6.0 / BARE 9.0) — keep them here as the single source of truth.
const BARRICADE_TIME_TOOL: float = 9.0
const BARRICADE_TIME_BARE: float = 12.0
# Durability cost of a full tool-assisted removal (double a 1-use force/attack).
const BARRICADE_DURABILITY_COST: int = 2
# ...and of a screwdriver: one of its five uses a door.
const SCREWDRIVER_BOARDS_COST: int = 1
# Stamina: only bare hands pay it (StaminaRules.BOARDS_COST).
# ────────────────────────────────────────────────────────────────────────────

@onready var proximity_label: Label = $ProximityLabel
@onready var door_sprite: Sprite2D = $Sprite2D
@onready var barricade_sprite: Sprite2D = $BarricadeSprite2D
@onready var barricade_progress_overlay: ColorRect = $BarricadeProgressOverlay

const PLANK_STREAMS = [
	preload("res://assets/audio/impacts/impactPlank_medium_000.ogg"),
	preload("res://assets/audio/impacts/impactPlank_medium_001.ogg"),
	preload("res://assets/audio/impacts/impactPlank_medium_002.ogg"),
	preload("res://assets/audio/impacts/impactPlank_medium_003.ogg"),
	preload("res://assets/audio/impacts/impactPlank_medium_004.ogg"),
]
const FORCE_STREAMS = [
	preload("res://assets/audio/impacts/impactWood_heavy_000.ogg"),
	preload("res://assets/audio/impacts/impactWood_heavy_001.ogg"),
	preload("res://assets/audio/impacts/impactWood_heavy_002.ogg"),
]
const LATCH_STREAM = preload("res://assets/audio/doors/metalLatch.ogg")
const OPEN_STREAMS = [
	preload("res://assets/audio/doors/doorOpen_1.ogg"),
	preload("res://assets/audio/doors/doorOpen_2.ogg"),
]

# ── The door's LOOK (tools/art/doors.py) ─────────────────────────────────────
# Ten doors (four hotel, three residential, three institutional); each apartment's door is picked
# from its corridor section (now and then one from anywhere — residents replace doors), seeded by
# its id so it never changes. Each strip: frames 0 closed .. 4 open (the leaf swings in, the flat's
# dark hall showing), 5 torn off its hinges, 6 kicked through. The door swings open as you step up
# to enter and shut behind you when you come back out. A BREACHED door (owner round 21 — "a kool aid
# man style breached hole in the wall and then broken pieces of the door on the corridor floor") is
# always the WALL BURST THROUGH: a jagged hole wider than the doorway, blood inside, the door in
# pieces on the corridor floor in front (doorhole_<section>_<0..2>.png, seeded per door). It takes no
# tint (the wreck says it all). The other states keep their tint: the gameplay cue. (Strip frames 5
# and 6 — off its hinges / kicked through — are no longer used for a breach.)
const DOOR_FRAMES := 5                     # the swing: 0 closed .. 4 open
const DOOR_STRIP := 7
const BREACH_HANGING := 5
const BREACH_SMASHED := 6
const DOOR_OPEN_TIME := 0.38
const DOOR_CLOSE_TIME := 0.3
const AJAR_FRAME := 2                      # a door the player left open behind them (WorldState "DOORS LEFT AJAR"): the leaf swung in far enough to show the dark hall, about a third of the doorway of it (seen in a capture)
const DOOR_STYLES := {
	"high": ["oak", "walnut", "sage", "glazed"],
	"mid": ["cream", "white", "blue"],
	"low": ["fire", "steel", "grille"],
}
const HOLE_SIZE := Vector2(92, 128)        # tools/art/doors.py HOLE_W x (HOLE_WALL_H + HOLE_DEBRIS)
const HOLE_WALL_H := 102.0                   # its rows down to the wall's foot; the debris lies below
const HOLE_VARIANTS := 3
const DOOR_SIZE := Vector2(46, 84)
var _swing: Tween = null


static func door_section_for(id: String, maintenance: bool) -> String:
	# Match the corridor: the floor is the apartment id minus its 2-digit flat number.
	if maintenance:
		return "low"
	var f := int(id.substr(0, maxi(1, id.length() - 2))) if id.is_valid_int() else 30
	if f >= 21:
		return "high"
	if f >= 11:
		return "mid"
	return "low"


static func door_style_for(id: String, maintenance: bool) -> String:
	# Which of the ten doors this flat has — its section's, seeded per door; ~1 in 7 is an odd one
	# out from anywhere. Maintenance rooms always have the steel fire door.
	if maintenance:
		return "fire"
	var h := hash(str(WorldState.master_seed) + "door_style" + id)
	var pool: Array = DOOR_STYLES[door_section_for(id, false)]
	if posmod(h >> 8, 7) == 0:
		pool = DOOR_STYLES["high"] + DOOR_STYLES["mid"] + DOOR_STYLES["low"]
	return pool[posmod(h, pool.size())]


static func breach_look_for(_id: String) -> String:
	# How a breached door was broken: always "hole" now — the wall burst through (owner round 21).
	return "hole"


# Which of its section's burst holes this door is (seeded per door, stable).
static func breach_hole_path(id: String) -> String:
	var k := posmod(hash(str(WorldState.master_seed) + "door_breach" + id), HOLE_VARIANTS)
	return "res://assets/doors/doorhole_%s_%d.png" % [door_section_for(id, false), k]


func _breached() -> bool:
	return current_state == WorldState.DoorState.BREACHED and not is_maintenance


func _apply_door_style() -> void:
	var path := "res://assets/doors/door_%s.png" % door_style_for(apartment_id, is_maintenance)
	var frames := DOOR_STRIP
	var offset := Vector2.ZERO
	var look := breach_look_for(apartment_id) if _breached() else ""
	if look == "hole":
		path = breach_hole_path(apartment_id)
		frames = 1
		# the wall's foot on the door's floor line; the debris rows hang below it, on the corridor floor
		offset = Vector2(0, DOOR_SIZE.y / 2.0 - HOLE_WALL_H + HOLE_SIZE.y / 2.0)
	if not ResourceLoader.exists(path):
		return
	if door_sprite.texture == null or door_sprite.texture.resource_path != path:
		door_sprite.texture = load(path)
	door_sprite.hframes = frames
	door_sprite.scale = Vector2.ONE
	door_sprite.position = offset
	door_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _breached():
		door_sprite.modulate = Color.WHITE
		door_sprite.frame = {"hanging": BREACH_HANGING, "smashed": BREACH_SMASHED}.get(look, 0)
	elif _swing == null or not _swing.is_valid() or not _swing.is_running():
		door_sprite.frame = AJAR_FRAME if _left_ajar() else 0
	_sync_leaf()


## THE DOOR'S OWN MARKS (owner playtest: "the bullet holes on the door remain in place when the door swings open and closed"). A mark is a decal laid on the door's FACE
## (scripts/corridor_decals.gd, layer "door"), but the leaf is a strip of frames: frame 0 is the shut door, 1-4 the leaf swung in on the dark hall, so a mark left on
## the wall hung in mid-air over the opening. Each mark that sits on this door shows only while the door is SHUT (frame 0) and not wrecked.
var _marks: Array = []


## Set back in its frame (scripts/room_depth.gd, round 59): the shade over a SHUT leaf, gone with the leaf when it swings or is wrecked.
var _leaf_shade: Sprite2D = null
var _frame_cast: Sprite2D = null      # ...and the shadow its frame throws on the wall beside it (not round a burst hole: there is no frame left)


func _sync_leaf() -> void:
	if _leaf_shade == null:
		_leaf_shade = RoomDepth.add_leaf(door_sprite, DOOR_SIZE)
		_frame_cast = RoomDepth.add_door_cast(self, position - load("res://scripts/building_floors.gd").CORRIDOR_ART_POS, WorldState.current_run)
		door_sprite.frame_changed.connect(_sync_leaf)
	_leaf_shade.visible = door_sprite.frame == 0 and not _breached()
	_frame_cast.visible = not _breached()


func _bind_marks() -> void:
	var host := get_parent()
	if host == null or not is_instance_valid(door_sprite):
		return
	var layer := host.get_node_or_null("CorridorDoorDecals")
	if layer == null:
		return
	for m in layer.get_children():
		if not (m is Sprite2D) or m.texture == null or _marks.has(m):
			continue
		var cx: float = layer.global_position.x + m.position.x + m.texture.get_size().x * 0.5
		if absf(cx - global_position.x) <= DOOR_SIZE.x * 0.5 + 2.0:
			_marks.append(m)
	if _marks.is_empty():
		return
	if not door_sprite.frame_changed.is_connected(_sync_marks):
		door_sprite.frame_changed.connect(_sync_marks)
	_sync_marks()


func _sync_marks() -> void:
	var shut: bool = door_sprite.frame == 0 and not _breached()
	for m in _marks:
		if is_instance_valid(m):
			m.visible = shut


func _swing_to(frame_to: int, time: float) -> Tween:
	if _swing != null and _swing.is_valid():
		_swing.kill()
	_swing = create_tween()
	_swing.tween_property(door_sprite, "frame", frame_to, time).from(door_sprite.frame)
	return _swing


## Swing the door open (entering the flat). A wrecked (breached) door has nothing to swing.
func open_door() -> void:
	if _breached():
		return
	_play_sfx(OPEN_STREAMS.pick_random(), -4.0)
	_swing_to(DOOR_FRAMES - 1, DOOR_OPEN_TIME)


## Is this the door of a flat the player left open behind them (WorldState.doors_ajar)? Never a maintenance room's, never a wrecked door.
func _left_ajar() -> bool:
	return not is_maintenance and not _breached() and WorldState.door_is_ajar(apartment_id)


## Coming back out: the door starts open and swings shut behind you, latching. On the visits the player does not close it (WorldState.door_left_ajar) it drifts part-way back and stops: ajar, no latch.
func close_behind() -> void:
	if _breached():
		return
	door_sprite.frame = DOOR_FRAMES - 1
	if _swing != null and _swing.is_valid():
		_swing.kill()
	_swing = create_tween()
	_swing.tween_interval(0.3)
	if _left_ajar():
		_swing.tween_property(door_sprite, "frame", AJAR_FRAME, DOOR_CLOSE_TIME * 0.7).from(DOOR_FRAMES - 1)
		return
	_swing.tween_property(door_sprite, "frame", 0, DOOR_CLOSE_TIME).from(DOOR_FRAMES - 1)
	_swing.tween_callback(func(): _play_sfx(LATCH_STREAM, -6.0))


var sfx_player: AudioStreamPlayer2D = null
var rip_sfx_timer: float = 0.0

# State cues, SOFTENED (owner round 12) so the ten door designs show through: the old full-strength
# red (1.4, 0.4, 0.4) turned every locked door into the same red slab. Same meaning, same colours.
const TINT_OPEN                = Color(1.12, 1.1, 0.88, 1.0)
const TINT_SHUT_FORCEABLE      = Color(1.0, 1.0, 1.0, 1.0)
const TINT_SHUT_LOCKED         = Color(1.25, 0.74, 0.7, 1.0)
const TINT_BARRICADED_F        = Color(1.0, 1.0, 1.0, 1.0)
const TINT_BARRICADED_L        = Color(1.25, 0.74, 0.7, 1.0)
const TINT_BREACHED            = Color(0.9, 0.5, 1.3, 1.0)
const TINT_INACCESSIBLE        = Color(0.3, 0.3, 0.3, 1.0)


func _is_sealed() -> bool:
	return apartment_id == "3001" and WorldState.current_floor == 30


func _ready() -> void:
	add_to_group("door_interact")         # survivor.gd asks which doors the player is at (a Talk must not eat a door's own press)
	add_to_group(InteractArbiter.GROUP)   # the nearest thing that would answer [interact] answers it (scripts/interact_arbiter.gd)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	# LMB on the door mirrors the X-key action (force / unlock / barricade).
	input_event.connect(_on_click)
	proximity_label.visible = false
	barricade_sprite.visible = false
	_migrate_legacy_progress()
	_setup_progress_overlay()
	_apply_door_state()
	call_deferred("_bind_marks")           # the corridor's door marks are laid by the floor AFTER its doors are ready
	sfx_player = AudioStreamPlayer2D.new()
	sfx_player.max_distance = 700.0
	add_child(sfx_player)


func _play_sfx(stream: AudioStream, volume_db: float = 0.0) -> void:
	if sfx_player == null:
		return
	sfx_player.stream = stream
	sfx_player.volume_db = volume_db
	sfx_player.pitch_scale = randf_range(0.9, 1.1)
	sfx_player.play()


# One-time migration: older saves stored barricade_progress as elapsed SECONDS.
# Any value > 1.0 can only be legacy seconds (a fraction is 0–1), so convert it
# against the old bare-hands duration (the previous maximum) into a fraction.
func _migrate_legacy_progress() -> void:
	var saved = WorldState.barricade_progress.get(apartment_id, 0.0)
	if saved > 1.0:
		WorldState.barricade_progress[apartment_id] = clamp(saved / BARRICADE_TIME_BARE, 0.0, 1.0)


const BARRICADE_BOARDS := preload("res://scripts/barricade_boards.gd")
var _boards: Node2D = null      # the boards nailed across it (round 22 — replaces the crate sprite + black box)


func _setup_progress_overlay() -> void:
	# The old look (a placeholder crate sprite + a black box shrinking as you worked) is kept only as
	# the "barricade present" flag the state code toggles; what's DRAWN is the boards (barricade_boards.gd).
	barricade_sprite.self_modulate = Color(1, 1, 1, 0)
	_boards = BARRICADE_BOARDS.new()
	add_child(_boards)
	_boards.setup(str(WorldState.master_seed) + "boards" + apartment_id)
	barricade_progress_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	barricade_progress_overlay.visible = false
	barricade_progress_overlay.position = Vector2(-25, -35)
	barricade_progress_overlay.size = Vector2(50, BARRICADE_SPRITE_HEIGHT)


func _apply_door_state() -> void:
	_apply_door_state_tint()
	_apply_door_style()
	_sync_boards()
	_sync_plate()


const DOOR_PLATE := preload("res://scripts/door_plate.gd")


## The number plate beside the door (scripts/door_plate.gd): the apartment's number, STAFF on the
## maintenance door, none on a breached one (it went with the frame).
func _sync_plate() -> void:
	var plate = get_node_or_null("Plate")
	var text := "STAFF" if is_maintenance else apartment_id
	if text == "" or _breached():
		if plate != null:
			plate.queue_free()
		return
	var f: int = WorldState._apartment_floor(apartment_id) if not is_maintenance else WorldState.current_floor
	var sec: String = load("res://scripts/building_floors.gd").corridor_section(f)
	if plate == null:
		plate = DOOR_PLATE.new()
		add_child(plate)
		move_child(plate, 0)                    # under the door's own sprite / boards / prompt
	plate.setup(text, sec)


func _apply_door_state_tint() -> void:
	if is_maintenance:
		current_state = WorldState.DoorState.OPEN     # always enterable, no lock/barricade
		door_sprite.modulate = TINT_OPEN
		barricade_sprite.visible = false
		barricade_progress_overlay.visible = false
		return
	if _is_sealed():
		door_sprite.modulate = TINT_INACCESSIBLE
		barricade_sprite.visible = false
		barricade_progress_overlay.visible = false
		return

	current_state = WorldState.get_door_state(apartment_id)

	match current_state:
		WorldState.DoorState.OPEN:
			door_sprite.modulate = TINT_OPEN
			barricade_sprite.visible = false
			barricade_progress_overlay.visible = false

		WorldState.DoorState.SHUT_FORCEABLE:
			door_sprite.modulate = TINT_SHUT_FORCEABLE
			barricade_sprite.visible = false
			barricade_progress_overlay.visible = false

		WorldState.DoorState.SHUT_LOCKED:
			door_sprite.modulate = TINT_SHUT_LOCKED
			barricade_sprite.visible = false
			barricade_progress_overlay.visible = false

		WorldState.DoorState.BARRICADED_FORCEABLE:
			door_sprite.modulate = TINT_BARRICADED_F
			barricade_sprite.visible = true
			_sync_overlay_to_progress()

		WorldState.DoorState.BARRICADED_LOCKED:
			door_sprite.modulate = TINT_BARRICADED_L
			barricade_sprite.visible = true
			_sync_overlay_to_progress()

		WorldState.DoorState.BREACHED:
			door_sprite.modulate = TINT_BREACHED
			barricade_sprite.visible = false
			barricade_progress_overlay.visible = false


func _sync_boards() -> void:
	if _boards == null:
		return
	if barricade_sprite.visible:
		_boards.set_progress(clamp(WorldState.barricade_progress.get(apartment_id, 0.0), 0.0, 1.0), is_removing_barricade, false)
	else:
		_boards.clear_boards()


func _sync_overlay_to_progress() -> void:
	# Stored value is already a 0–1 fraction.
	var frac = clamp(WorldState.barricade_progress.get(apartment_id, 0.0), 0.0, 1.0)
	_sync_boards()
	if frac <= 0.0:
		barricade_progress_overlay.visible = false
		barricade_progress_overlay.size.y = BARRICADE_SPRITE_HEIGHT
		return
	var remaining_height = BARRICADE_SPRITE_HEIGHT * (1.0 - frac)
	barricade_progress_overlay.size.y = remaining_height
	barricade_progress_overlay.visible = remaining_height > 1.0


# Whether the currently selected item can serve as a barricade-removal tool.
# No is_melee flag exists, so "tool" = any equipped weapon/tool/force-lock item.
# Bare hands = nothing valid equipped.
func _has_removal_tool() -> bool:
	var slot = HUD.selected_slot
	if slot < 0 or slot >= WorldState.inventory.size():
		return false
	var inst = WorldState.get_instance_at(slot)
	if inst.is_depleted:
		return false  # a broken tool is no tool
	return pries_boards(inst.get_data())


## A weapon, or what forces locks (the screwdriver). NOT every `is_tool`: clothes, a rope and a fuse are "tools" too, and the crowbar is kept for a stairwell - with one of those in the
## hand the work is done bare-handed.
static func pries_boards(d: Dictionary) -> bool:
	return bool(d.get("is_weapon", false)) or bool(d.get("can_force_lock", false))


## How many of its uses a whole barricade costs it: a weapon BARRICADE_DURABILITY_COST, a screwdriver one (five uses, five doors - owner 2026-12-26).
static func boards_wear(d: Dictionary) -> int:
	return BARRICADE_DURABILITY_COST if d.get("is_weapon", false) else SCREWDRIVER_BOARDS_COST


## What the prompt over the door says. Never which flat it is: the plate beside the door does that (owner, round 76).
func _get_prompt_text() -> String:
	if is_maintenance:
		return "Maintenance  [{interact}] Enter"
	if _is_sealed():
		return "Sealed"
	return _base_prompt_text() + "  [{listen}] Listen"


func _base_prompt_text() -> String:
	match current_state:
		WorldState.DoorState.OPEN:
			return "[{interact}] Enter"
		WorldState.DoorState.SHUT_FORCEABLE:
			if is_forcing:
				return "Forcing door... %.1fs" % max(force_timer, 0.0)
			return "[{item_context}] Force door"
		WorldState.DoorState.SHUT_LOCKED:
			if is_forcing:
				return "Forcing lock... %.1fs" % max(force_timer, 0.0)
			var has_key = _find_key_for_apartment() >= 0
			var has_force = false
			var slot = HUD.selected_slot
			if slot >= 0 and slot < WorldState.inventory.size():
				var item_data = ItemData.get_item(WorldState.get_item_id_at(slot))
				has_force = item_data.get("can_force_lock", false)
			if has_key:
				return "[{item_context}] Use key"
			elif has_force:
				return "Locked  [{item_context}] Force lock"
			else:
				return "Locked  Needs key"
		WorldState.DoorState.BARRICADED_FORCEABLE:
			if is_removing_barricade:
				return "Tearing the boards off"
			var saved = WorldState.barricade_progress.get(apartment_id, 0.0)
			if not can_afford_removal():
				return _winded_text(saved, false)
			if saved > 0.0:
				return "Barricade damaged  [{item_context}] Continue removal"
			return "Barricaded  [{item_context}] Remove barricade"
		WorldState.DoorState.BARRICADED_LOCKED:
			if is_removing_barricade:
				return "Tearing the boards off"
			var saved = WorldState.barricade_progress.get(apartment_id, 0.0)
			if not can_afford_removal():
				return _winded_text(saved, true)
			if saved > 0.0:
				return "Barricade damaged  [{item_context}] Continue removal"
			return "Barricaded + Locked  [{item_context}] Remove barricade"
		WorldState.DoorState.BREACHED:
			return "Broken in  [{interact}] Enter"
	return ""


func _prompt_should_show() -> bool:
	# OPEN / BREACHED / sealed prompts always show (basic traversal). Force / lock /
	# barricade prompts only show in scavenge mode, matching where the action works.
	if is_maintenance:
		return true
	if _is_sealed():
		return true
	match current_state:
		WorldState.DoorState.OPEN, WorldState.DoorState.BREACHED:
			return true
		_:
			return WorldState.is_scavenge_mode


# The door prompt now renders through the crisp screen-space HUD system
# (HUD.show_world_prompt) instead of the world-space ProximityLabel, which the
# room camera magnified into big blurry text. The ProximityLabel node stays in
# the scene (hidden) purely as the authored anchor point above the door.
func _prompt_anchor() -> Vector2:
	return proximity_label.global_position


func _refresh_prompt() -> void:
	if player_nearby and _prompt_should_show():
		HUD.show_world_prompt(self, _get_prompt_text(), _prompt_anchor())
	else:
		HUD.hide_world_prompt(self)


func _on_body_entered(body: Node2D) -> void:
	if body.name == "Player":
		player_nearby = true
		if current_state == WorldState.DoorState.BARRICADED_FORCEABLE or \
		   current_state == WorldState.DoorState.BARRICADED_LOCKED:
			_sync_overlay_to_progress()
			if WorldState.current_floor < 30 and not WorldState.hazard_warned(0, "flat_barricade"):         # once a run: what a barricaded flat is worth (WorldState.DOOR_LOOT). PLACEHOLDER line
				WorldState.mark_hazard_warned(0, "flat_barricade")
				HUD.show_feedback("Somebody went to a lot of trouble over this door. Might be worth it.")      # (the strip, never the speech bubble: a bubble keeps the pack shut)
		_refresh_prompt()


func _on_body_exited(body: Node2D) -> void:
	if body.name == "Player":
		player_nearby = false
		HUD.hide_world_prompt(self)
		if is_removing_barricade:
			_pause_barricade_removal()
		if is_forcing:
			_cancel_force()  # walked away mid-heave — no progress banked


func _process(delta: float) -> void:
	if not player_nearby:
		return

	if _is_sealed():
		return

	if is_forcing:
		if _tick_force(delta):
			return
		# Just resolved this frame — fall through to refresh the prompt.

	if is_removing_barricade:
		# Any other player action interrupts the removal (playtest bug: you
		# could fight a zombie while the barricade kept tearing itself down).
		var player = get_tree().get_first_node_in_group("player")
		if _hands_taken(player) or (removal_tool_instance != null and not (removal_tool_instance in WorldState.inventory)):
			_pause_barricade_removal()
			HUD.show_feedback("Barricade removal interrupted.")
			return
		_tick_barricade_removal(delta)
		if not is_removing_barricade:
			return

	_refresh_prompt()

	if Input.is_action_just_pressed("interact") and not TutorialManager.interact_guarded():
		match current_state:
			WorldState.DoorState.OPEN, WorldState.DoorState.BREACHED:
				if InteractArbiter.take(self):
					_enter_apartment()

	# Listen works in BOTH modes — sound is a first-class read, not a
	# scavenge-only action (docs/SOUND_STEALTH.md).
	if Input.is_action_just_pressed("listen"):
		var player = get_tree().get_first_node_in_group("player")
		if player and player.has_method("start_listen"):
			var report = WorldState.get_listen_report_for_apartment(apartment_id)
			report["at"] = apartment_id
			player.start_listen(global_position, report)

	# Force / lock / barricade require scavenge mode — forces the player to commit
	# to a vulnerable stance to interact with doors.
	if not WorldState.is_scavenge_mode:
		return

	if Input.is_action_just_pressed("item_context") and not _hands_taken(get_tree().get_first_node_in_group("player")):
		match current_state:
			WorldState.DoorState.SHUT_FORCEABLE:
				_attempt_force()
			WorldState.DoorState.SHUT_LOCKED:
				_attempt_locked()
			WorldState.DoorState.BARRICADED_FORCEABLE, WorldState.DoorState.BARRICADED_LOCKED:
				_attempt_barricade_removal()


## The maintenance door (x 929) sits close to the lift (x 1029.5), and its reach overlaps the lift's on every maintenance floor: on
## floor 15 the MERCHANT's, on any other the elevator's [E] Ride once it is powered. One [interact] press there used to take BOTH — the
## shop opened (or the car was boarded) while the player was walked into the maintenance room (found by the descent bot, round 44).
## A fallen character's body beside a door did the same (round 49n). All of it is now one rule, `InteractArbiter`: of everything that would
## answer the press, the nearest does. `_other_is_nearer` stays as the name the tests (and the older callers) use.
func _other_is_nearer() -> bool:
	return InteractArbiter.beaten(self)


## An [interact] member (InteractArbiter): a door the press would ENTER (open or breached, not the sealed 3001, the player at it).
func interact_ready() -> bool:
	return player_nearby and not _is_sealed() \
			and (current_state == WorldState.DoorState.OPEN or current_state == WorldState.DoorState.BREACHED)


func interact_x() -> float:
	return global_position.x


func interact_rank() -> int:
	return InteractArbiter.RANK_DOOR


func _on_click(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	# Left-click on the door itself does what E/X would (playtest request).
	# Clicking a door you're NOT next to isn't consumed, so it falls through
	# to click-to-move and you walk over instead.
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not player_nearby or _is_sealed() or _hands_taken(get_tree().get_first_node_in_group("player")):
		return
	match current_state:
		WorldState.DoorState.OPEN, WorldState.DoorState.BREACHED:
			# Entering works in either mode, same as pressing E.
			get_viewport().set_input_as_handled()
			_enter_apartment()
		WorldState.DoorState.SHUT_FORCEABLE:
			if WorldState.is_scavenge_mode:
				get_viewport().set_input_as_handled()
				_attempt_force()
		WorldState.DoorState.SHUT_LOCKED:
			if WorldState.is_scavenge_mode:
				get_viewport().set_input_as_handled()
				_attempt_locked()
		WorldState.DoorState.BARRICADED_FORCEABLE, WorldState.DoorState.BARRICADED_LOCKED:
			if WorldState.is_scavenge_mode:
				get_viewport().set_input_as_handled()
				_attempt_barricade_removal()


func _hands_taken(player) -> bool:
	return player != null and player.has_method("hands_taken") and player.hands_taken()


func _enter_apartment() -> void:
	# (Never `WorldState.interaction_handled`: that is the SEARCH's flag. A character who died mid-search left it on, and no door opened for the next one - a playtest, round 65b.
	# A second press cannot enter twice: the first one's walk is a cutscene, and after it the screen is changing.)
	if Transition.busy and not Transition.revealing:
		return
	var who = get_tree().get_first_node_in_group("player")
	if who != null and (who.get("is_dead") == true or who.get("is_cutscene") == true or who.get("escaping") == true):
		return
	WorldState.current_apartment_id = apartment_id
	WorldState.spawn_source = "door"
	WorldState.exit_spawn_x = global_position.x
	# Step up to the door first (depth), then fade into the apartment.
	var player = get_tree().get_first_node_in_group("player")
	open_door()                                      # it swings in as you step up to it
	if player != null and player.has_method("approach_door"):
		player.approach_door(global_position, _step_through)
	else:
		_step_through()


## The moment the player is through the door: the dead that are chasing them and close enough may come in after them (WorldState "FLAT FOLLOWERS" -
## decided here, at the door, because this is when the corridor still shows who is on their heels), then the fade into the flat. A maintenance room
## takes nobody (it is a safe room). The list is cleared first so a stale one can never ride into the wrong room.
func _step_through() -> void:
	capture_followers_now()
	if not is_maintenance:
		WorldState.note_door_entry(apartment_id)      # does the player leave it open behind them? and if so, does something on the floor come in? (WorldState "DOORS LEFT AJAR")
	Transition.to_scene(room_scene)


## Who comes in after the player (WorldState.capture_flat_followers), asked of the corridor as it stands this instant. Split out so a test can ask it without
## the fade that follows.
func capture_followers_now() -> int:
	WorldState.flat_pending.clear()
	if is_maintenance:
		return 0
	return WorldState.capture_flat_followers(apartment_id, get_tree().get_first_node_in_group("player"))


func _is_gun_item(item_data: Dictionary) -> bool:
	var n = item_data.get("name", "").to_lower()
	return n.contains("gun") or n.contains("pistol") or n.contains("rifle")


# Forcing a door costs exactly ONE use — same as a combat swing — but takes
# FORCE_TIME to work through (channeled, not instant).
func _attempt_force() -> void:
	if is_forcing:
		return
	var slot = HUD.selected_slot
	if slot < 0 or slot >= WorldState.inventory.size():
		HUD.show_feedback("Equip a weapon to force the door.")
		return

	var instance = WorldState.get_instance_at(slot)
	var item_data = instance.get_data()

	if instance.is_depleted:
		HUD.show_feedback("It's broken — mend it at a workbench, with a toolbox.", true)
		return
	if not item_data.get("is_weapon", false) and not item_data.get("can_force_lock", false):
		HUD.show_feedback("Need a weapon or tool to force this.")
		return

	_begin_force(false, instance)


# Forcing a lock costs exactly ONE use — same as forcing a door / a combat
# swing — and now channels over FORCE_TIME. A key still opens instantly.
func _attempt_locked() -> void:
	if is_forcing:
		return
	var key_slot = _find_key_for_apartment()
	if key_slot >= 0:
		_use_key(key_slot)
		return

	var slot = HUD.selected_slot
	if slot < 0 or slot >= WorldState.inventory.size():
		HUD.show_feedback("Locked. Need a key or force-lock weapon.")
		return

	var instance = WorldState.get_instance_at(slot)
	var item_data = instance.get_data()

	if instance.is_depleted:
		HUD.show_feedback("It's broken — mend it at a workbench, with a toolbox.", true)
		return
	# Only a can_force_lock weapon or a gun can force a lock (a plain weapon
	# can't) — reject up front so the channel isn't started for nothing.
	if not item_data.get("can_force_lock", false) and not _is_gun_item(item_data):
		HUD.show_feedback("Need a key or a weapon that can force locks.")
		return

	_begin_force(true, instance)


func _begin_force(is_lock: bool, instance: ItemInstance) -> void:
	is_forcing = true
	force_is_lock = is_lock
	force_timer = FORCE_TIME
	force_instance = instance
	# Straining at the door is loud from the first heave (draws attention like
	# barricade work), not just on the pop.
	WorldState.emit_noise(global_position, WorldState.NOISE_RADIUS["door_work"], FORCE_TIME)
	_strain_t = 0.0
	_strains = 0
	_refresh_prompt()


# THE WORK IS HEARD, SEEN AND FELT (round 87, owner: "using a screwdriver to force a door should also have sound... the player didn't get anything tangible to indicate it had done anything except the timer"):
# four heaves in the two seconds, each with the tool's own sound, the door jumping in its frame, a kick of the screen and the pad, and the ring that says how far it carried; each harder than the last.
const STRAIN_EVERY := 0.5
var _strain_t := 0.0
var _strains := 0


func _strain() -> void:
	_strain_t = STRAIN_EVERY * randf_range(0.9, 1.1)
	_strains += 1
	var hard: float = minf(0.30 + 0.10 * float(_strains), 0.75)
	_play_sfx(FORCE_STREAMS.pick_random(), -7.0 + float(_strains))
	Foley.at(self, "creak", global_position, -8.0, 1.15)
	if force_is_lock or (force_instance != null and str(force_instance.get_data().get("name", "")).to_lower().contains("screwdriver")):
		Foley.later(self, 0.12, "ratchet", global_position, -9.0, 0.8)           # metal working in metal
	var hands := get_tree().get_first_node_in_group("player")
	if hands is Node2D and randf() < Foley.EFFORT_CHANCE:
		Foley.say(hands, "heave")
	_rattle(hard)
	Jolt.give(self, hard)
	if HUD.listen_overlay != null:
		HUD.listen_overlay.noise_ping(global_position)


## The leaf jumps in its frame.
func _rattle(hard: float) -> void:
	var tw := create_tween()
	for x in [1.0, -1.0, 0.5, 0.0]:
		tw.tween_property(door_sprite, "offset:x", roundf(x * (1.0 + hard)), 0.035)


func _tick_force(delta: float) -> bool:
	# Returns true while still forcing. Any other action (or walking away, via
	# body_exited) cancels — a force is a committed heave, no partial progress.
	var player = get_tree().get_first_node_in_group("player")
	if _hands_taken(player) or not (force_instance in WorldState.inventory):
		_cancel_force()
		HUD.show_feedback("Forcing interrupted.")
		return false
	force_timer -= delta
	_strain_t -= delta
	if _strain_t <= 0.0 and force_timer > 0.15:
		_strain()
	_refresh_prompt()
	if force_timer <= 0.0:
		_resolve_force()
		return false
	return true


func _cancel_force() -> void:
	is_forcing = false
	force_instance = null


func _resolve_force() -> void:
	var instance = force_instance
	is_forcing = false
	force_instance = null
	if instance == null or instance.is_depleted:
		# The tool broke/changed while channeling — abort without opening.
		_apply_door_state()
		_refresh_prompt()
		return

	var item_data = instance.get_data()
	if _force_damages_gun(instance, item_data):
		pass  # gun took damage instead of durability
	elif instance.has_perk_flag("free_force"):
		HUD.show_feedback("Lock forced." if force_is_lock else "Door forced open.")   # Door Breaker: no wear
	else:
		instance.use()
		if instance.is_depleted:
			# Broken weapon stays in inventory, repairable (item 12).
			var weapon_name = item_data.get("name", "Item")
			var slot = HUD.selected_slot
			if slot >= 0 and slot < WorldState.inventory.size() and WorldState.get_instance_at(slot) == instance:
				HUD.selected_slot = -1
			var verb = "lock" if force_is_lock else "door"
			HUD.show_feedback(weapon_name + " broke forcing the " + verb + " — mend it at a workbench, with a toolbox.")
		else:
			HUD.show_feedback("Lock forced." if force_is_lock else "Door forced open.")
		HUD.refresh_inventory()

	WorldState.set_door_state(apartment_id, WorldState.DoorState.OPEN)
	# Cross-run memory: a forced door is a mark this character leaves on the building.
	WorldState.add_run_trace("a forced door on floor %d" % WorldState.current_floor)
	WorldState.emit_noise(global_position, WorldState.NOISE_RADIUS["door_work"], 4.0)
	_play_sfx(LATCH_STREAM if force_is_lock else FORCE_STREAMS.pick_random(), -2.0)
	Foley.at(self, "crack", global_position, -5.0)                            # it gives
	_rattle(1.0)
	Jolt.give(self, 1.0)
	_apply_door_state()
	_refresh_prompt()


# Forcing with a gun doesn't spend durability — it DAMAGES the gun: worse
# accuracy and a 10-round magazine until repaired with a toolbox. Excess
# loaded rounds spill back into inventory (or onto the floor at your feet if it's full).
func _force_damages_gun(instance: ItemInstance, item_data: Dictionary) -> bool:
	var name_l = item_data.get("name", "").to_lower()
	if not (name_l.contains("gun") or name_l.contains("pistol") or name_l.contains("rifle")):
		return false
	if instance.has_perk_flag("no_force_damage"):
		return true   # Durable Hand Cannon: it's a gun (no durability spent) and it shrugs it off
	if not instance.is_damaged:
		instance.is_damaged = true
		var spill = instance.mag_count - instance.get_mag_cap()
		if spill > 0:
			instance.mag_count = instance.get_mag_cap()
			if not WorldState.add_to_inventory("016", spill):
				# No room: the rounds go on the floor at your feet, never silently lost.
				var holder = get_tree().get_first_node_in_group("player")
				if holder != null:
					WorldState.drop_item_from(holder, "016", {"amount": spill})
		HUD.refresh_inventory()
		HUD.show_feedback("The gun is damaged — accuracy will suffer.")
	else:
		HUD.show_feedback("Forced it — the gun's already beaten up.")
	return true


## What a WHOLE removal costs in stamina points (owner 2026-12-26, docs/STAMINA.md): 20 bare-handed, for everybody; nothing with a weapon or a screwdriver, which pay in wear instead.
func removal_cost(with_tool: bool) -> float:
	return 0.0 if with_tool else StaminaRules.BOARDS_COST


## What is still to PAY on this door: the part already torn off was paid for when it was done (a banked removal is never charged twice).
func _removal_left_to_pay(with_tool: bool) -> float:
	var banked: float = clampf(float(WorldState.barricade_progress.get(apartment_id, 0.0)), 0.0, 1.0)
	return removal_cost(with_tool) * (1.0 - banked)


## With a tool, always. Bare-handed, what is left of the job must be in the bar - or the reserve must be full, which always pays (StaminaRules.can_tear_boards). God mode is exempt.
func can_afford_removal() -> bool:
	if WorldState.god_mode:
		return true
	return _has_removal_tool() or StaminaRules.can_tear_boards(WorldState.stamina, _removal_left_to_pay(false), WorldState.get_reserve_line())


## The prompt when the character has not the wind for the boards (no key shown: there is nothing to press).
func _winded_text(saved: float, locked: bool) -> String:
	if saved > 0.0:
		return "Barricade damaged  Catch your breath first"
	return ("Barricaded + Locked" if locked else "Barricaded") + "  Catch your breath first"


func _attempt_barricade_removal() -> void:
	if is_removing_barricade or _hands_taken(get_tree().get_first_node_in_group("player")):
		return
	if not can_afford_removal():
		HUD.show_feedback("I need to catch my breath first.", true)
		return

	removal_uses_tool = _has_removal_tool()
	removal_duration = BARRICADE_TIME_TOOL if removal_uses_tool else BARRICADE_TIME_BARE
	removal_fraction = clamp(WorldState.barricade_progress.get(apartment_id, 0.0), 0.0, 1.0)

	# Capture the tool instance we'll debit. If bare-handed, none.
	removal_tool_instance = null
	removal_durability_spent = 0
	if removal_uses_tool:
		var slot = HUD.selected_slot
		removal_tool_instance = WorldState.get_instance_at(slot)
		removal_durability_spent = int(floor(removal_fraction * boards_wear(removal_tool_instance.get_data())))      # (the part already torn off was paid for then)

	# Stamina is paid as the work is done (_tick_barricade_removal): the share of the job done each frame is what it costs.
	removal_stamina_total = removal_cost(removal_uses_tool)

	is_removing_barricade = true
	_sync_overlay_to_progress()
	barricade_progress_overlay.visible = true
	_refresh_prompt()


func _tick_barricade_removal(delta: float) -> void:
	var before: float = removal_fraction
	var after: float = clampf(before + delta / removal_duration, 0.0, 1.0)
	# Stamina: pay for the share of the job done THIS frame. What an earlier try banked was paid for then, so a resumed removal is never charged twice.
	var pay: float = removal_stamina_total * (after - before)
	removal_fraction = after
	WorldState.barricade_progress[apartment_id] = removal_fraction
	if not WorldState.god_mode and pay > 0.0:
		WorldState.hold_refill()                     # (no breath is caught while both hands are on the boards, or the reserve would refill as fast as it is spent)
		WorldState.stamina = StaminaRules.after_boards(WorldState.stamina, pay)
		HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
	# Tearing a barricade apart is 10/10 loud, continuously.
	WorldState.emit_noise(global_position, WorldState.NOISE_RADIUS["door_work"], 1.0)
	rip_sfx_timer -= delta
	if rip_sfx_timer <= 0.0:
		rip_sfx_timer = randf_range(0.55, 0.85)
		_play_sfx(PLANK_STREAMS.pick_random(), -4.0)
		var hands := get_tree().get_first_node_in_group("player")
		if not removal_uses_tool and hands is Node2D and randf() < Foley.EFFORT_CHANCE:
			Foley.say(hands, "heave")            # bare hands: it is heard to be work
		# Every rip: the board you're on jolts and sheds splinters, and a sound wave goes out — the
		# "you're being LOUD" cue (listen_overlay.noise_ping).
		Jolt.give(self, 0.4)
		if _boards != null:
			_boards.heave()
		if HUD.listen_overlay != null:
			HUD.listen_overlay.noise_ping(global_position)

	# Durability — debit progressively so a full removal costs `boards_wear`.
	# target_spend grows with progress; we apply use() each time it crosses an integer.
	if removal_tool_instance != null and not removal_tool_instance.has_perk_flag("free_force"):
		var target_spend = int(floor(removal_fraction * boards_wear(removal_tool_instance.get_data())))
		while removal_durability_spent < target_spend:
			removal_tool_instance.use()
			removal_durability_spent += 1
			HUD.refresh_inventory()
			if removal_tool_instance.is_depleted:
				if removal_fraction >= 1.0:           # it went with the last board: the way is clear all the same
					HUD.show_feedback("%s broke, but the last board's off." % str(removal_tool_instance.get_data().get("name", "Your tool")))
					_finish_barricade_removal(false)
					return
				_break_tool_mid_removal()
				return

	# The boards come off one by one as the work goes on (barricade_boards.gd)
	if _boards != null:
		_boards.set_progress(removal_fraction, true)
	var remaining_height = BARRICADE_SPRITE_HEIGHT * (1.0 - removal_fraction)
	barricade_progress_overlay.size.y = remaining_height
	barricade_progress_overlay.visible = remaining_height > 1.0
	_refresh_prompt()

	if removal_fraction >= 1.0:
		_finish_barricade_removal()


# Player walked away (or otherwise interrupted) — bank progress, stop draining.
func _pause_barricade_removal() -> void:
	is_removing_barricade = false
	WorldState.barricade_progress[apartment_id] = removal_fraction
	removal_tool_instance = null
	if _boards != null:
		_boards.set_progress(removal_fraction, false)


# The tool snapped partway through. Removal halts; the barricade stays up with its
# current progress banked. The player must re-initiate — bare-handed or with another
# tool — and the saved fraction carries over (rescaled to the new duration).
func _break_tool_mid_removal() -> void:
	# The tool snaps but STAYS as a broken, repairable item (item 12) — just
	# deselect it so the player picks another tool / bare hands to continue.
	var weapon_name = "Your tool"
	if removal_tool_instance != null:
		weapon_name = removal_tool_instance.get_data().get("name", "Your tool")
	var slot = HUD.selected_slot
	if slot >= 0 and slot < WorldState.inventory.size() and WorldState.get_instance_at(slot) == removal_tool_instance:
		HUD.selected_slot = -1
	HUD.refresh_inventory()

	is_removing_barricade = false
	removal_tool_instance = null
	WorldState.barricade_progress[apartment_id] = removal_fraction

	_sync_overlay_to_progress()
	_refresh_prompt()
	HUD.show_feedback(weapon_name + " broke — barricade still standing. Mend it at a workbench, with a toolbox.")


## `say`: the plain "it's off" line (false = something better was just said). What stood behind the boards: a LOCK is still a lock; a door that was only shut opens with them (2026-12-26: it
## used to be left shut, "Need a weapon or tool to force this" - so somebody with nothing in their hands paid for the boards and still could not get in).
func _finish_barricade_removal(say: bool = true) -> void:
	is_removing_barricade = false
	removal_tool_instance = null
	WorldState.barricade_progress.erase(apartment_id)
	barricade_progress_overlay.visible = false
	barricade_sprite.visible = false
	# The final crash is the loudest moment: the last boards fly, and a burst of sound waves.
	if _boards != null:
		_boards.tear_all()
	Jolt.give(self, 0.9)
	if HUD.listen_overlay != null:
		for i in range(3):
			HUD.listen_overlay.noise_ping(global_position + Vector2(randf_range(-8, 8), randf_range(-8, 8)))

	var underlying_state = WorldState.DoorState.OPEN
	if current_state == WorldState.DoorState.BARRICADED_LOCKED:
		underlying_state = WorldState.DoorState.SHUT_LOCKED

	WorldState.set_door_state(apartment_id, underlying_state)
	_apply_door_state()
	_refresh_prompt()
	if say:
		HUD.show_feedback("The boards are off. The way's clear." if underlying_state == WorldState.DoorState.OPEN else "The boards are off. It's still locked.")


func _use_key(key_slot: int) -> void:
	WorldState.remove_from_inventory(key_slot)
	HUD.refresh_inventory()
	WorldState.consume_key_for_apartment(apartment_id)
	_apply_door_state()
	_refresh_prompt()
	HUD.show_feedback("Door unlocked.")


func _find_key_for_apartment() -> int:
	for i in range(WorldState.inventory.size()):
		var item_data = ItemData.get_item(WorldState.get_item_id_at(i))
		if item_data.get("is_key", false):
			var instance = WorldState.get_instance_at(i)
			if instance.target_apartment == apartment_id:
				return i
	return -1
